#!/usr/bin/env python3
"""Inspect local iOS VPN provisioning without printing signing or device identity."""
import argparse
from datetime import datetime, timezone
import json
from pathlib import Path
import plistlib
import subprocess
from xml.parsers.expat import ExpatError

NETWORK_EXTENSION = 'com.apple.developer.networking.networkextension'
PERSONAL_VPN = 'com.apple.developer.networking.vpn.api'
APPLICATION_ID = 'application-identifier'
PROVIDER_POINT = 'com.apple.networkextension.packet-tunnel'


def read_tool_plist(command):
    # Both streams can contain identifying values. Keep them in memory and
    # report only decisions, including when the tool or parser fails.
    result = subprocess.run(command, capture_output=True, check=True, timeout=15)
    payload = plistlib.loads(result.stdout)
    if not isinstance(payload, dict):
        raise ValueError('Expected a property list dictionary')
    return payload


def capabilities(entitlements):
    packet_tunnel = entitlements.get(NETWORK_EXTENSION)
    personal_vpn = entitlements.get(PERSONAL_VPN)
    return {
        'packet_tunnel': isinstance(packet_tunnel, list) and 'packet-tunnel-provider' in packet_tunnel,
        'personal_vpn': isinstance(personal_vpn, list) and 'allow-vpn' in personal_vpn,
    }


def profile_matches_signature(profile, signed):
    allowed = profile.get(APPLICATION_ID)
    identifier = signed.get(APPLICATION_ID)
    if not isinstance(allowed, str) or not isinstance(identifier, str) or '*' in identifier:
        return False
    if allowed.endswith('.*') and allowed.count('*') == 1:
        prefix = allowed[:-1]
        return identifier.startswith(prefix) and len(identifier) > len(prefix)
    return '*' not in allowed and allowed == identifier


def inspect(bundle=None, profile_path=None):
    decisions = {}
    signed = None
    if bundle is not None:
        subprocess.run(['/usr/bin/codesign', '--verify', '--strict', str(bundle)],
                       capture_output=True, check=True, timeout=15)
        signed = read_tool_plist(['/usr/bin/codesign', '--display', '--entitlements', '-', '--xml', str(bundle)])
        with (bundle / 'Info.plist').open('rb') as file:
            info = plistlib.load(file)
        decisions['local_code_signature_valid'] = True
        decisions['packet_tunnel_extension_point'] = (
            info.get('NSExtension', {}).get('NSExtensionPointIdentifier') == PROVIDER_POINT
        )
        decisions['signed_claims'] = capabilities(signed)
        if profile_path is None:
            embedded = bundle / 'embedded.mobileprovision'
            if embedded.is_file():
                profile_path = embedded

    decisions['profile_inspected'] = profile_path is not None
    if profile_path is not None:
        payload = read_tool_plist(['/usr/bin/security', 'cms', '-D', '-i', str(profile_path)])
        profile = payload.get('Entitlements')
        if not isinstance(profile, dict):
            raise ValueError('Expected a profile with entitlements')
        expiry = payload.get('ExpirationDate')
        if isinstance(expiry, datetime) and expiry.tzinfo is None:
            expiry = expiry.replace(tzinfo=timezone.utc)
        decisions['profile_unexpired'] = isinstance(expiry, datetime) and expiry > datetime.now(timezone.utc)
        decisions['profile_allowlist'] = capabilities(profile)
        if signed is not None:
            decisions['profile_matches_signed_app_id'] = profile_matches_signature(profile, signed)
    return decisions


class CapabilityParser(argparse.ArgumentParser):
    def error(self, message):
        self.exit(2, 'invalid_arguments\n')


def main():
    parser = CapabilityParser(description=__doc__)
    parser.add_argument('--profile', type=Path, help='Local .mobileprovision file')
    parser.add_argument('--bundle', type=Path, help='Local signed .app or .appex bundle')
    args = parser.parse_args()
    if args.bundle is None and args.profile is None:
        parser.error('Specify a bundle or profile')
    try:
        decisions = inspect(
            args.bundle.resolve() if args.bundle is not None else None,
            args.profile.resolve() if args.profile is not None else None,
        )
    except (OSError, ValueError, AttributeError, RuntimeError, ExpatError,
            subprocess.SubprocessError, plistlib.InvalidFileException):
        print('{"inspection": "unavailable"}')
        return 2
    print(json.dumps(decisions, indent=2, sort_keys=True))
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
