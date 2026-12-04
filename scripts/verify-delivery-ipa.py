import hashlib
import json
import plistlib
import struct
import sys
import zipfile
from pathlib import Path


def verify_device_executable(binary, name):
    if len(binary) < 32:
        raise ValueError(f"Truncated executable: {name}")
    magic, cpu, _, file_type, command_count, command_bytes = struct.unpack_from("<6I", binary)
    commands_end = 32 + command_bytes
    if (magic, cpu, file_type) != (0xFEEDFACF, 0x0100000C, 2) or commands_end > len(binary):
        raise ValueError(f"Expected an arm64 iOS device executable: {name}")
    offset = 32
    for _ in range(command_count):
        if offset + 8 > commands_end:
            break
        command, size = struct.unpack_from("<2I", binary, offset)
        if size < 8 or offset + size > commands_end:
            break
        if command == 0x32 and size >= 24:  # LC_BUILD_VERSION
            platform, minimum_os, sdk = struct.unpack_from("<3I", binary, offset + 8)
            if platform == 2 and minimum_os <= sdk and sdk >> 16 >= 26:
                return
        offset += size
    raise ValueError(f"Missing iOS device SDK metadata: {name}")


def verify_tunnel_info(package, app, bundles):
    names = package.namelist()
    apps = {name for name in names if name.startswith("Payload/") and name.count("/") == 2
            and name.endswith(".app/Info.plist")}
    plugins = {name.split("/")[3] for name in names if name.startswith(app + "PlugIns/")
               and name.split("/")[3]}
    if apps != {app + "Info.plist"} or plugins != {"ElsepinActivity.appex", "ElsepinTunnelCheckProvider.appex"}:
        raise ValueError("VPN package must contain one host and its two expected extensions")
    activity = plistlib.loads(package.read(app + "PlugIns/ElsepinActivity.appex/Info.plist"))
    provider = plistlib.loads(package.read(app + "PlugIns/ElsepinTunnelCheckProvider.appex/Info.plist"))
    if activity.get("NSExtension", {}).get("NSExtensionPointIdentifier") != "com.apple.widgetkit-extension":
        raise ValueError("Unexpected Live Activity extension point")
    extension = provider.get("NSExtension", {})
    if (extension.get("NSExtensionPointIdentifier"), extension.get("NSExtensionPrincipalClass")) != (
        "com.apple.networkextension.packet-tunnel", "ElsepinTunnelCheckProvider.PacketTunnelProvider"
    ):
        raise ValueError("Unexpected packet tunnel extension point or principal class")
    for path in bundles:
        directory = path.removesuffix("Info.plist")
        executable = Path(path).parent.name.split(".")[0]
        verify_device_executable(package.read(directory + executable), executable)
        if package.getinfo(directory + "_CodeSignature/CodeResources").file_size == 0:
            raise ValueError(f"Missing staged code signature: {executable}")


def verify(package_path, expected_version, expected_build, source_root=None):
    app = "Payload/Elsepin.app/"
    bundles = {
        app + "Info.plist": "com.n3mostudio.shift",
        app + "PlugIns/ElsepinActivity.appex/Info.plist": "com.n3mostudio.shift.activity",
    }
    vpn_package = expected_build in {"109", "110", "111"}
    if vpn_package:
        bundles[app + "PlugIns/ElsepinTunnelCheckProvider.appex/Info.plist"] = "com.n3mostudio.shift.tunnelcheck"
    with zipfile.ZipFile(package_path) as package:
        names = package.namelist()
        if len(names) != len(set(names)):
            raise ValueError("IPA contains duplicate member names")
        if package.testzip() is not None:
            raise ValueError("IPA integrity check failed")
        for path, bundle_id in bundles.items():
            plist = plistlib.loads(package.read(path))
            binary = Path(path).parent.name.split('.')[0]
            if plist.get("CFBundleExecutable") != binary or path.removesuffix("Info.plist") + binary not in names:
                raise ValueError(f"Unexpected bundle executable: {path}")
            actual = (
                plist.get("CFBundleShortVersionString"),
                plist.get("CFBundleVersion"),
                plist.get("CFBundleIdentifier"),
            )
            if actual != (expected_version, expected_build, bundle_id):
                raise ValueError(f"Unexpected bundle identity: {path}")
        if vpn_package:
            verify_tunnel_info(package, app, bundles)
        if source_root is not None:
            resources = Path(source_root) / "Elsepin" / "Resources"
            for filename in ("Elsepin-Windows-Helper.zip", "Elsepin-FindMy-Cloud.zip"):
                bundled = package.read(app + filename)
                if bundled != (resources / filename).read_bytes():
                    raise ValueError(f"Embedded helper differs from verified source: {filename}")

    with package_path.open("rb") as file:
        digest = hashlib.file_digest(file, "sha256").hexdigest()
    return {"bytes": package_path.stat().st_size, "sha256": digest}


if __name__ == "__main__":
    print(json.dumps(verify(Path(sys.argv[1]), *sys.argv[2:])))
