# Current work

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
