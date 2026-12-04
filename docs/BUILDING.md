# Build Elsepin

Updated 3 December 2026. Read [PROJECT_STATUS.md](../PROJECT_STATUS.md) and
[current work](CURRENT-WORK.md) before starting. The current source repository is
HonorableLordFishy/Elsepin; historical branch and hosting instructions are superseded
by the current handoff and the owner's instructions.

## Build 108 development and verified build 107

Source b26d359959ce7f2adda74527772d6568a53241ad passed
[native run 47190522031](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47190522031):
production app/Live Activity extension, portable checks, Rust host/simulator checks,
and all 16 UI cases. See [verification and measurements](RUST-APP-VERIFICATION-107.md).
The previous packaged app and extension are 2.6.1 (107). Package run 47231181809 passed, local receipt was
verified, and temporary ciphertext was deleted. The current source candidate sets 2.6.1 (108) in both targets.

For build 108, the delivery controls bind an exact source commit to a successful
run of both the production and iOS 26.2 functional jobs on
`codex/build108-phone-feedback`. The encrypted pickup branch is
`codex/build108-encrypted-delivery`. It checks the app and extension identities,
embedded helper bytes, and production Rust exports before sealing the IPA.
Verify the local decrypted IPA and receipt before deleting its one temporary
ciphertext artifact. The previous 107 delivery is recorded on
`codex/delivery-closeout-107`. Preserve the verified local 107 IPA.

Every newly packaged code revision needs a higher CURRENT_PROJECT_VERSION in both
targets. An exact-source retry may retain its candidate number. Verify the actual
IPA metadata before any separately authorized release; see AGENTS.md.

## Local Mac build

Use Xcode 27.2 and XcodeGen for the current production candidate. project.yml is
authoritative; regenerate Elsepin.xcodeproj after configuration/source changes.
The native workflow compares generation with the tracked project. Run `xcodegen generate` and include the regenerated project when changing the spec or source membership.

```sh
brew install xcodegen
swift test
python3 -m unittest discover -s scripts/tests -v
python3 scripts/check_app_identity.py
python3 scripts/check_appearance.py
python3 scripts/package_helpers.py --check
bash scripts/build-ipa.sh
python3 scripts/check-route-index-link.py build/DerivedData/Build/Products/Release-iphoneos/Elsepin.app/Elsepin
```

Install rustup before the native build. The Xcode prebuild phase uses pinned Rust
1.100.0 and scripts/build-route-index.sh to compile Vendor/RouteIndex for the requested
Apple platform/architectures. Generated archives belong in build output, not Git.
Cargo caches intermediate work. Production requires the real C module and cannot
silently build a Swift-only route-index configuration.

Output is build/Elsepin 2.6.1.ipa. The packaging script checks the Live Activity
extension, required resources, appearance and ad-hoc signatures. The owner’s signing tool must
sign the app and extension for the intended device; no Apple signing credentials
are included. Keep diagnostic files outside the delivery folder and preserve prior
packages until the replacement is fully verified.

The route-index crate is distinct from Vendor/idevice, the existing prebuilt device
engine. This work does not claim an exact source rebuild of that vendor binary.
Retain all required third-party notices.

## Native and helper checks

The current full-flow workflow is .github/workflows/validate-ios26-functional.yml.
It compiles production using Xcode 27.2 and runs the isolated iOS 26.2 validation app
with Xcode 26.3. The validation app exercises the real Rust route geometry while
stubbing device connectivity. Neither portable nor simulator tests establish actual
pairing, physical-device battery life, real sessions or Files-provider acceptance.
See [native validation](NATIVE-VALIDATION.md) and the current verification record.

For helper changes, use an isolated Python environment:

```sh
python3 -m venv .venv
.venv/bin/python -m pip install -r CloudFindMy/requirements.txt
.venv/bin/python -m unittest discover -s Companion -p 'test_*.py' -v
.venv/bin/python -m unittest discover -s CloudFindMy -p 'test_*.py' -v
```

On Windows use the environment's Scripts/python.exe instead. Regenerate bundled
downloads with scripts/package_helpers.py only after helper source/docs change,
then check their integrity again. Preserve existing real credentials and data.

## Compatibility and release boundaries

App sources remain under Elsepin/, widgets/Live Activities under ElsepinActivity/,
portable models/tests under Shared/ and Tests/, and optional helpers under Companion/
and CloudFindMy/. The app bundle ID is com.n3mostudio.shift, its extension is
com.n3mostudio.shift.activity, and both share group.com.n3mostudio.shift. Existing
defaults, Keychain, backup and internal Shift compatibility identifiers remain valid.
Do not rename them merely to match visible Elsepin branding.

Official release publication is a separate authorized step after device acceptance.
Historical native/package results remain in [build history](BUILD-HISTORY.md);
they do not establish current account quota, signing or runner availability.
Preserve existing remotes, do not enable paid billing, and do not retry unchanged
quota restrictions. Follow the latest handoff rather than an obsolete build number.
