# Current work

## Open build 108 handoff, 4 December 2026

Build 108 app source `f7868e7` passed compilation and 38/39 UI methods. Backup selection is the sole failed method. The exported data was valid. Native Files stayed open before Elsepin received the selection on both iPhone 17 models tested. The same app code passed the complete restore in the earlier run. The next discriminating check is a signed iPhone restore. Hold the IPA pending that verification or owner approval for a clearly marked phone-test package. [Full iOS 26.2 run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47309018758) · [Earlier restore run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47289271849) · [iPhone 17 Pro Max reproduction](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47328093856).

For development tunnel work, continue on `codex/development-tunnel-settings`. Settings → Connection → Development tunnel contains the external transport choice and the optional signed provider launch check. The app and extension built, and both simulator Settings tests passed. The next check is actual provider launch on a signed phone. LocalDevVPN supplies location transport. [Development tunnel build and Settings tests](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47300075527).

## Build 108 pickup candidate

Continue on `codex/build108-phone-feedback`. The loaded-map joystick check passed with all three target speeds on the implementation at `34a1333`. The candidate retains all native coordinate acknowledgements, updates app-wide joystick status at second resolution, and combines visually subpoint motion until the map marker moves a full screen point. Lock screen, network transitions and physical motion remain signed-phone checks. Require production and the full iOS 26.2 suite on the same source before activating the encrypted delivery binding. [Focused evidence](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47286704677) · [Checklist](BUILD-108-CHECKLIST.md).

## Build 108 verification handoff · 3 December 2026

Continue from `codex/build108-phone-feedback` at `d4afdcb7079926c0afd0f260e143075b4ac79c99`. The previous full candidate passed 34 of 37 UI methods. Its two marker failures came from a readiness check on the native segmented control. Six direct user taps now pass on the marker confirmation branch. An independent XCTest method for each map workload retains the first and repeat results within the original time limit. All three still run in full verification. [Earlier full result](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47264128853) · [Focused result](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47273246446) · [Current full run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47274934273).

The joystick now uses the native acknowledgement time for elapsed movement and discards timing debt after a stall. With the real map open and a synthetic adapter, the two post-fix 200 mph observations were 199.72 and 198.83 mph. Both recorded 11 updates against a minimum of 12. Preserve this failure in the performance handoff. Signed-iPhone cadence, apparent motion, heat, force-quit and network transitions still require the phone checks. [Timing fix trial](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47271725124) · [Render cleanup trial](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47274300548).

## Build 108 native checkpoint · 3 December 2026

Continue from `codex/build108-phone-feedback`. Source `6ecbcf5be24ff4926ee924714a76041d452cd94c` passed production verification. Its iOS 26.2 functional job reported marker and map-zoom failures after successful startup. Independently, the launch/tab benchmark and selective settings backup passed. Compare the failing assertions with the passive control-event and zoom diagnostics before changing either control. The local screenshot-coverage commit `6376644` adds synthetic evidence for the held label, width setting, restored route and active map at two zoom levels. The working build 107 IPA and empty encrypted-pickup binding remain available. [Full run](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47255364137) · [Focused diagnostic](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47260463219).

## Historical checkpoint · Build 108 · 3 December 2026

`codex/build108-phone-feedback` source `4e0236d2e970df4b01b99012208afb9e4d72a68c`
passes 131 local Python checks, identity, generated-project appearance and helper
archive checks. The earlier native diagnostic at `7989811` passed production and
the live Rust-link check, 757 Swift, 131 Python, seven Rust and host/simulator adapter
checks. On iPhone 17/iOS 26.2, 30 UI methods passed and two named assertions failed.
See the [change ledger](CHANGE-LEDGER.md) for the failure locations and repairs.
[Native diagnostic 47242770806](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47242770806).

The focused map recheck uses `1bb00b5` on a separate branch. Its status was in
progress at this checkpoint. Packaging requires both native jobs on the exact
candidate source. The independent encrypted pickup controls are prepared at
`31a3d65` with an empty source/run binding. The candidate has no verified IPA.
[Focused recheck 47251029370](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47251029370).

Track the remaining native, simulator and signed-phone work in the
[Build 108 checklist](BUILD-108-CHECKLIST.md). The [map measurement plan](BUILD-108-MAP-VALIDATION.md)
defines the timing and process metrics. The [transport evidence](BUILD108-TRANSPORT-SIGNING.md)
records the external LocalDevVPN fallback and signing boundary.

## Verified local fallback · Build 107

The 20,331,691-byte `Elsepin-2.6.1-build-107.ipa` is locally verified and remains
available. SHA-256 `66f56f9c6b3f72e9b69e6549d7ca7cc06eab9b0e7a0d598bffaefa92c01d6560`.
Its ciphertext pickup was deleted after the verified receipt. Preserve this IPA
until its replacement is verified. [Package, receipt and cleanup record](../PROJECT_STATUS.md#last-verified-package--build-107).
