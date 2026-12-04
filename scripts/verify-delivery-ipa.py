import hashlib
import json
import plistlib
import sys
import zipfile
from pathlib import Path


def verify(package_path, expected_version, expected_build, source_root=None):
    bundles = {
        "Payload/Elsepin.app/Info.plist": "com.n3mostudio.shift",
        "Payload/Elsepin.app/PlugIns/ElsepinActivity.appex/Info.plist": "com.n3mostudio.shift.activity",
    }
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
        if source_root is not None:
            resources = Path(source_root) / "Elsepin" / "Resources"
            for filename in ("Elsepin-Windows-Helper.zip", "Elsepin-FindMy-Cloud.zip"):
                bundled = package.read(f"Payload/Elsepin.app/{filename}")
                if bundled != (resources / filename).read_bytes():
                    raise ValueError(f"Embedded helper differs from verified source: {filename}")

    with package_path.open("rb") as file:
        digest = hashlib.file_digest(file, "sha256").hexdigest()
    return {"bytes": package_path.stat().st_size, "sha256": digest}


if __name__ == "__main__":
    print(json.dumps(verify(Path(sys.argv[1]), *sys.argv[2:])))
