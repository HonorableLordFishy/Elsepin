#!/bin/bash
set -euo pipefail

cd "$1"
work="$2"
build="${3:-109}"
case "$build" in
  109|110|111) ;;
  *) echo "Unsupported VPN package build: $build" >&2; exit 1 ;;
esac
ipa="$work/Elsepin-2.6.1-build-$build.ipa"
python3 scripts/check_app_identity.py
python3 scripts/package_helpers.py --check
xcodegen generate --spec project.tunnel-check.yml
python3 scripts/check_appearance.py --project ElsepinTunnelCheck.xcodeproj/project.pbxproj

xcodebuild -project ElsepinTunnelCheck.xcodeproj -scheme Elsepin -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath "$work/DerivedData" \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY='' build

product="$work/DerivedData/Build/Products/Release-iphoneos/Elsepin.app"
python3 scripts/check-route-index-link.py "$product/Elsepin"
test -s "$product/OpenSourceNotices.txt"
/usr/libexec/PlistBuddy -c 'Print :NSSupportsLiveActivities' "$product/Info.plist" | /usr/bin/grep -qx true

mkdir -p "$work/stage/Payload"
app="$work/stage/Payload/Elsepin.app"
activity="$app/PlugIns/ElsepinActivity.appex"
provider="$app/PlugIns/ElsepinTunnelCheckProvider.appex"
ditto "$product" "$app"

# Leave ad hoc entitlement placeholders for device signing with FlareStore.
codesign --force --sign - --generate-entitlement-der \
  --entitlements ElsepinActivity/ElsepinActivity.entitlements "$activity"
codesign --force --sign - --generate-entitlement-der \
  --entitlements DevelopmentTunnelCheck/Provider.entitlements "$provider"
# iOS distribution needs only the app group and packet tunnel in this host.
# The provider plist contains exactly those claims; keep debugger access out of the IPA.
codesign --force --sign - --generate-entitlement-der \
  --entitlements DevelopmentTunnelCheck/Provider.entitlements "$app"
codesign --verify --deep --strict "$app"

python3 - "$app" "$activity" "$provider" <<'PY'
from pathlib import Path
import plistlib
import subprocess
import sys

group = 'com.apple.security.application-groups'
vpn = 'com.apple.developer.networking.networkextension'
requirements = [
    ('DevelopmentTunnelCheck/Provider.entitlements', ['packet-tunnel-provider']),
    ('ElsepinActivity/ElsepinActivity.entitlements', None),
    ('DevelopmentTunnelCheck/Provider.entitlements', ['packet-tunnel-provider']),
]
for bundle, (entitlements, tunnel) in zip(sys.argv[1:], requirements, strict=True):
    signed = plistlib.loads(subprocess.check_output(['/usr/bin/codesign', '-d', '--entitlements', '-', '--xml', bundle]))
    expected = plistlib.loads(Path(entitlements).read_bytes())
    allowed = {group, vpn} if tunnel else {group}
    if (signed != expected or set(signed) != allowed
            or signed.get(group) != ['group.com.n3mostudio.shift'] or signed.get(vpn) != tunnel):
        raise SystemExit(f'Unexpected signed entitlements for {Path(bundle).name}')
PY

(cd "$work/stage" && /usr/bin/zip -qry "$ipa" Payload)
python3 scripts/check_ipa_appearance.py "$ipa"
