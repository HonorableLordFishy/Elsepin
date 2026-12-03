# Elsepin continuation checkpoint

Updated 3 December 2026. Read this first, then AGENTS.md and docs/CURRENT-WORK.md.
The user's goal is to finish the app fixes, integrate the new Rust route code into
the actual app, verify it, deliver an IPA, and preserve handoffs throughout.

## Current candidates and runs

| Candidate | Native run | Last observed state |
| --- | --- | --- |
| b26d359959ce7f2adda74527772d6568a53241ad, codex/rust-app-107 | [47190522031](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47190522031) | Production job 144554427105 passed. Functional job 144554427670 completed successfully: 747 Swift, 127 Python, 7 Rust unit tests, Rust host AND iOS simulator adapter verification, simulator compilation/live exports, and all 16/16 UI checks with zero failures or skips. |
| 88523db48a0616977a3c8d705dabcd2606fa0543, codex/rust-intel-107 | [47191427020](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47191427020) | Production job 144557675488 passed with all three live Rust exports (31,719,832-byte app executable). Functional job 144557675416 passed portable tests, Rust host/simulator adapter checks, production/simulator compilation and setup recovery. Functional job then failed during first XCTest launch (exit 65, runner_or_process_failure, no named test result); later UI batches were skipped. |

The verified app and latest handoff are also fast-forwarded to codex/closeout-107.
Later branch commits only update documentation; packaging remains pinned to b26d3599.

Both candidates have identical app and test code. Only workflow/handoff files differ.
The comparison branch uses standard free macos-15-intel (4 CPUs, 14 GB RAM); the
other uses standard macos-15 ARM (3 CPUs, 7 GB). Production remains on xcode-27.
Xcode 26.3 / iOS 26.2 / iPhone 17 are selected for functional validation. No paid
runner or billing change. Check live status before acting.

The Windows workspace reconnected and all four worktrees were fast-forwarded safely.
The original receiver key matches the committed public recipient; all 18 delivery
tests passed again locally. Encrypted package run
[47231181809](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47231181809)
is active from delivery controls 895f9f0174e13f3ff2739da09fdc703c0f6dd7ca.
The exact-source native gate and encryption checks passed; compilation is running.
No IPA delivery or ciphertext cleanup is complete yet.

Version remains **2.6.1 (107)** in app and extension; never packaged. Every subsequent
new packaged code revision needs a larger number. Do not publish a release.

## Rust integration now implemented

- Shared/RouteGeometry.swift is the production adapter. Supported routes default to
  an owned immutable Rust handle. The app requires its real C module at compile time.
  Constructor failure or more than 100,000 cleaned vertices uses the original Swift
  index. A foreign query error uses an allocation-free Swift scan; valid no-match
  remains nil. Both backends reject nonfinite preferred distances/ranges.
- PlannedRouteGeometry still coalesces detached construction and shares results across
  route copies, retaining cancellation and route-identity protections. Production
  marker candidates and along-route search now reach Rust through the existing API.
  MapKit screen refinement, widgets and Live Activities remain unchanged.
- Vendor/RouteIndex core/header are identical to benchmark d5873955, with MIT coverage,
  no external crate dependencies and Rust 1.100.0 pinned. Xcode prebuild compiles the
  requested Apple architectures into BUILT_PRODUCTS_DIR and atomically replaces the
  archive. Cargo is incremental; the phase reruns to prevent stale architecture slices.
- Validation keeps actual Rust geometry while stubbing only the device connection
  engine. Live-link checks require three C exports without forced linker anchors.
- Native verifier checks 7,115 nearest results against Swift AND fallback scan, 2,860
  candidate lists, C statuses, malformed input, oversized fallback, 256 concurrent reads
  and 16 release/recreate cycles. It also measures paired production-adapter construction
  and query latency. ARM host and iOS simulator adapter verification passed. Exact counts and paired timing are in docs/RUST-APP-VERIFICATION-107.md.
- Moving UI case checks that the real active route reuses and queries its shared Rust
  index. All 16 UI methods remain enabled.

Initial Rust source 2467dac2ca44d6534003a6cc6bb2c358299ca87b, run 47187986259:
production job 144545222917 **passed**, including all three live Rust exports in the
actual app executable (31,719,832 bytes). Functional job 144545223603 passed **747 Swift
and 127 Python checks**, then stopped because explicit Cargo toolchain selection had
not installed rustfmt. b26d3599 explicitly installs rustfmt and Clippy; host checks
have now passed. No production app changes were needed for that correction.

Local 127 Python, identity, appearance, whitespace, validation-generator configuration
and Rust provenance checks passed before publication. Windows has no local Swift/Xcode.

## Interaction verification and earlier failures

Completed Swift-only baseline ffe9fbfab950dbae2ea4164fcaac3294c9099984 /
[47182390553](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47182390553):
production job 144524935563 passed; functional job 144524935878 finished **14/16 UI passed**.
Large-text Map options, startup, navigation, search, performance and selective backup passed.

The failures were:
1. testMovingMarkerUsagePickerRoundTrip, source line 1161: returning to moving left the
   held segment selected and held caption visible even in the later failure snapshot.
2. testMovingPauseResumeAndStop, line 1359: the swipe did not reveal Search. It failed
   before reaching the picker, Pause/Resume/Stop assertions.

Do not describe these failures as proven observation delays. At simulator boot the
runner had about 60 MB free, heavy compression and a one-minute load of 376 on 3 CPUs;
pressure during the later gestures was not measured. The Intel comparison tests
whether a less constrained environment changes the outcome, not a controlled RAM-only
experiment.

b26d3599 improves test observation: one coherent AX snapshot, unique controls, target
selected/opposite unselected, exactly one preview containing the intended caption and
not the opposite caption. Main-actor async waiters retain both original taps, initial
checks and the original five-second acceptance limit. A post-timeout diagnostic capture
never changes a failure into success. The new selection_ms includes capture/walk and
preview_ms is local evaluation; these are not directly comparable with old per-read times.
All three marker journeys now pass on the ARM candidate, including the prior picker and swipe failures and the real-app shared Rust cache assertion. One passing run does not establish a universal flake rate or prove the historical root cause.

Intel comparison evidence: before boot, 4.54 GB free and one-minute load 7.12; after
boot, 16.9 MB free and load 496.32 on 4 CPUs, with simulator inventory timing out.
After bounded recovery setup and the Rust simulator harness passed, but XCTest exited
65 before a named test result. More RAM alone did not remove the setup/startup problem.
This does not prove the precise runner/process failure cause or a Rust app regression.

The large-text product fix passes effective Dynamic Type into the Map options sheet.
Earlier Equatable picker/sheet isolation changes remain. Preserve saved-route loading
guards, cache/search/checkpoint reuse, reduced writes, background setup-monitor changes,
directions, Settings search, native navigation, manual confirmation, Stop and Live Activity
work from the earlier development pass.

## Performance interpretation

Earlier Swift checkpoint work at 80k points improved 6.272 to 3.131 ms; saved-name
filtering improved 24.5%. Standalone Rust construction was 9.45 to 4.41 ms (80k rolling)
and 40.81 to 8.13 ms (80k hairpins), with off-route p95 regressing 1.67 to 1.75 microseconds
and larger host binary/RSS. These are individual computations, not whole-app or battery
gains. New paired simulator adapter construction medians: rolling 2k 0.301 to 0.099 ms;
rolling 80k 23.221 to 13.299 ms (42.7% less time); hairpins 80k 40.806 to 10.904 ms
(73.3% less time). Simulator query p95: 1.500 to 0.459, 6.042 to 5.584, and 7.584 to
7.458 microseconds respectively. These are same-process fixture comparisons, not a
physical-phone energy study or a promise of whole-app acceleration.

The user asked whether Rust will be noticeably faster, more efficient and reliable.
Answer candidly: large-route preparation may improve, ordinary use may feel similar,
and even 2x for a millisecond-scale operation can be modest overall. Caching/reduced
background work may matter more for energy. No physical battery/heat improvement is
measured. Production, host/simulator adapter and all 16 UI checks pass. Device acceptance remains unmeasured.

## Delivery controls and limits

The user explicitly approved public source/handoff publication and native tests,
and separately approved temporary encrypted GitHub pickup with deletion afterward.
Raw IPA GitHub/Filebin upload remains prohibited. Do not run normal build-ipa.yml.

Inactive controls are at 83fb103b22857d0b965f5681ff16d63f0b2557ef on
codex/delivery-closeout-107. All 18 encryption/receipt/deletion tests passed in
[47195832009](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47195832009),
job 144573536673, with zero failures.
The delivery worktree retains the ignored private receiver key, which must never be uploaded
or printed. Only its public counterpart is committed. Do not rotate the key just because
the workstation disconnected.

Controls now bind to b26d3599 / codex/rust-app-107 / run 47190522031. The package
workflow requires that exact source and both native jobs to succeed, and rechecks all
three live Rust exports before sealing. Its trigger accepts a reviewed public-key OR
build-workflow change. Do not activate codex/build107-encrypted-delivery until native
success AND receiver workspace/key access are available; never bypass the gate. After encrypted pickup:
verify ciphertext digest, authenticated metadata, decrypted IPA byte count/hash, both
bundle identities and embedded helpers; delete the exact ciphertext artifact with the
verified receipt. Preserve prior packages until the replacement is complete.

Ad-hoc packaging requires SideStore device signing. Physical installation/pairing,
sessions, real-location restoration, Files providers and battery/heat acceptance are
unmeasured. Built-in VPN remains unimplemented; entitlement/provisioning and a signed
device prototype are required (docs/BUILT-IN-TUNNEL.md). Keep external LocalDevVPN working.
The sandbox could not write the old desktop destination even before disconnect.

## Next actions

1. The ARM candidate is fully verified; preserve b26d3599 as the packaging source.
2. Intel comparison completed with a startup runner/process failure, without a named
   failing assertion. Its exact cause is unresolved; do not rerun unchanged merely to
   chase a green diagnostic run. The ARM suite fully passed on the package source.
3. Save exact source/run/results here after each meaningful result.
4. Once native verification and workstation access are available, activate the prepared
   delivery controls, build, receive/decrypt/verify IPA, delete temporary ciphertext,
   and deliver. Rebind/retest controls only if the candidate changes.
