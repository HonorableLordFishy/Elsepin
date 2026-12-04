"""Signing inspection reveals capability decisions only."""
from datetime import datetime
from pathlib import Path
import plistlib
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import check_tunnel_signing as checker


class TunnelSigningTests(unittest.TestCase):
    def test_capabilities_require_distinct_valid_entitlement_arrays(self):
        entitlements = {checker.PERSONAL_VPN: ['allow-vpn'],
                        checker.NETWORK_EXTENSION: 'packet-tunnel-provider'}
        self.assertEqual(checker.capabilities(entitlements), {'packet_tunnel': False, 'personal_vpn': True})
        entitlements[checker.NETWORK_EXTENSION] = ['packet-tunnel-provider']
        self.assertTrue(checker.capabilities(entitlements)['packet_tunnel'])

    def test_wildcard_comparison_stays_within_application_prefix(self):
        profile = {checker.APPLICATION_ID: 'TEAM.example.*'}
        for value, expected in [('TEAM.example.app', True), ('OTHER.example.app', False),
                                ('TEAM.exampleother.app', False), ('TEAM.example.*', False)]:
            with self.subTest(value=value):
                self.assertEqual(checker.profile_matches_signature(profile, {checker.APPLICATION_ID: value}), expected)

    def test_signed_provider_comparison_emits_only_fixed_decisions(self):
        with TemporaryDirectory() as temporary:
            bundle = Path(temporary) / 'provider.appex'
            bundle.mkdir()
            (bundle / 'Info.plist').write_bytes(plistlib.dumps({
                'NSExtension': {'NSExtensionPointIdentifier': checker.PROVIDER_POINT},
            }))
            (bundle / 'embedded.mobileprovision').touch()
            claims = {checker.APPLICATION_ID: 'SECRETTEAM.example.test',
                      checker.NETWORK_EXTENSION: ['packet-tunnel-provider']}
            profile = {'Entitlements': {**claims, checker.APPLICATION_ID: 'SECRETTEAM.*'},
                       'ExpirationDate': datetime(2090, 1, 1),
                       'ProvisionedDevices': ['SECRETDEVICE']}
            responses = [b'', plistlib.dumps(claims), plistlib.dumps(profile)]
            with patch.object(checker.subprocess, 'run', side_effect=[
                    subprocess.CompletedProcess([], 0, payload, b'PRIVATE STDERR') for payload in responses]):
                self.assertEqual(checker.inspect(bundle=bundle), {
                    'local_code_signature_valid': True,
                    'packet_tunnel_extension_point': True,
                    'signed_claims': {'packet_tunnel': True, 'personal_vpn': False},
                    'profile_inspected': True,
                    'profile_unexpired': True,
                    'profile_allowlist': {'packet_tunnel': True, 'personal_vpn': False},
                    'profile_matches_signed_app_id': True,
                })

    def test_cli_suppresses_inspection_errors_and_paths(self):
        with patch.object(sys, 'argv', ['checker', '--profile', 'SECRET.mobileprovision']), \
             patch.object(checker, 'inspect', side_effect=OSError('SECRET error')), \
             patch('builtins.print') as output:
            self.assertEqual(checker.main(), 2)
            output.assert_called_once_with('{"inspection": "unavailable"}')
