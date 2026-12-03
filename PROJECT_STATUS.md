# Elsepin project status

Updated 3 December 2026. Read this first, then AGENTS.md and docs/CURRENT-WORK.md.
Earlier investigation checkpoints remain in Git history.

## Current runner comparison

The active comparison branch is `codex/rust-intel-107`, based on **b26d359959ce7f2adda74527772d6568a53241ad**.
Only workflow/hand-off files differ; production app, Rust adapter and all UI tests are
identical. The workflow selects standard free macos-15-intel (4 CPUs / 14 GB) on this
branch and compiles the simulator harness for the host architecture. Production
compilation remains on xcode-27. Official runner docs/image inventory confirm Xcode
26.3 and iOS 26.2 are present; no paid runner or billing change is involved.

ARM run **47190522031** on b26d3599: production job 144554427105 pending; functional
job 144554427670 has passed portable regressions, Rust core/production adapter host
verification, and project preparation. Simulator app/tests are compiling. Host results
include the 7,115 parity/fallback and 2,860 candidate cases and ownership checks; retrieve
completed logs for exact timings. The prior rustfmt setup failure is resolved.

Completed Swift baseline 47182390553: **14/16 UI methods passed**, including large text,
startup, navigation, search, performance and selective backup. Moving picker return
stayed held even in the later failure snapshot (line 1161); paged journey's swipe did not
reveal Search (line 1359), before reaching picker/Stop. This is not proof of merely slow
observation. The host had 3 CPUs / 7 GiB RAM, ~60 MB free, heavy compression and one-minute
load 376 just after simulator boot; pressure during the later taps was not measured.
The single-snapshot/async observer in b26d3599 is being verified, not assumed to fix these.

Next: observe both native runs, diagnose demonstrated failures without dropping cases,
then bind delivery to exact successful source/run. Build 107 remains uncreated.

## Earlier integration checkpoint

- User request: finish the app fixes and speed/efficiency work, integrate the new Rust route code into the actual app, test it, deliver a new IPA, and leave frequent durable handoffs. Do not stop at a plan.
- Active branch: `codex/rust-app-107`. App candidate **2467dac2ca44d6534003a6cc6bb2c358299ca87b**, based on closeout b2266a0d. All 20 published source/config/test/handoff files were compared with local content and matched.
- Native run: [47187986259](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47187986259). Production job **144545222917 passed**, including live export verification of all three geometry ABI functions in the actual app executable (31,719,832 bytes). Simulator job **144545223603 failed before adapter compilation** because explicit cargo toolchain selection auto-installed the compiler without rustfmt. Its 747 Swift and 127 Python tests passed. The workflow fix explicitly installs rustfmt and Clippy before checks; runtime app verification is still pending.
- Version/build **2.6.1 (107)**, still never packaged. Keep this candidate number until a package exists; later packaged code revisions need a larger number in app and extension together.
- No IPA or public release exists for this candidate. No paid runner/billing changes.

## Next verification candidate

Two verification-only corrections are staged after 2467dac2. Explicitly install pinned
rustfmt/Clippy before Cargo checks. Marker polling now uses one coherent accessibility
snapshot, requires unique controls and the opposite segment unselected, and uses the
main-actor async waiter. Both original taps, initial checks and five-second acceptance
limit remain. A failure-only snapshot never converts a timeout into success. Earlier
measured 0.5-2.1 second AX reads motivated removing serial remote reads; improvement is
not yet measured. All 127 local Python checks still pass. No production app code changed.

## Implemented and awaiting native verification

`Shared/RouteGeometry.swift` now selects an owned immutable Rust index by default for supported routes. The production app requires the real C module at compile time, preventing a silent Swift-only build. The original Swift index remains the constructor fallback for unsupported routes or a failed creation. A foreign query error uses an allocation-free Swift scan; valid no-match remains nil. Both backends reject nonfinite cursors/ranges.

The existing `PlannedRouteGeometry` cache still coalesces detached construction, shares the index across route copies, and drops canceled/stale consumers. MapKit screen refinement, widgets and Live Activities are unchanged. Production marker candidates and along-route search reach Rust through the existing index API. The benchmark's trapping adapter was not copied into production.

- `Vendor/RouteIndex`: core/header identical to benchmark d5873955; MIT, no external crate dependencies; Rust 1.100.0 pinned.
- `scripts/build-route-index.sh` and `project.yml`: build the requested Apple architectures into the app's products directory, atomically replace the archive, and link it. Cargo is incremental; the phase reruns to avoid stale architecture slices.
- Validation generator retains the actual Rust archive while stubbing only the device connection engine. Link checks require three live C exports without forced linker anchors.
- Native verifier: 7,115 nearest comparisons against Swift and the fallback scan, 2,860 candidate comparisons, C statuses, malformed inputs, oversized fallback, concurrent reads and release/recreate checks. Paired adapter timing measures construction and query latency, not full route readiness or battery.
- Moving UI case now also checks that the actual active route reuses and queries its shared Rust index. All 16 original/current UI methods and their existing assertions remain enabled.
- Local **127 Python checks**, identity and appearance checks pass. Disposable validation generation confirms Rust linkage and absence of device-only idevice linkage. Rust core/header provenance and whitespace checks pass. Swift/Rust compilation and runtime checks require the Mac run.

## Separate Swift baseline

Run [47182390553](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47182390553), source **ffe9fbfab950dbae2ea4164fcaac3294c9099984**, branch codex/closeout-107:
production job 144524935563 passed; simulator job 144524935878 is still running.
Startup, previously failing large-text Map options and navigation passed. The marker
batch failed again; its completed job log is not available yet. Other batches continue.
Inspect the completed log for the exact failing assertion before changing code.
This is a Swift-only baseline and cannot qualify Rust delivery.

The large-text fix explicitly passes the effective Dynamic Type size into the Map
options sheet. Both earlier Equatable isolation changes remain. Do not lose the
saved-route loading guards, cached geometry/search tokens/checkpoint validation,
reduced persistence writes, background setup-monitoring changes, directions, Settings
search, navigation and Live Activity improvements from the earlier development pass.

## Evidence carried forward

| Evidence | Result and scope |
| --- | --- |
| 47167751662 / a0ff1aca | 745 Swift / 127 Python passed; production and simulator builds passed; all 15 original UI methods passed. New large-text method failed. |
| 46960660596 / 9e19d055 | CloudFindMy 107/107; Companion 20 passed, Windows-only case skipped; embedded helper integrity passed. |
| 46961898704 / 3aee94e1 | Windows Companion 20 passed, POSIX-only case skipped. Together both platforms cover all 21 cases. |
| 46958394363 / 383eef8f | Production a90 + geometry d5873955 link probe passed. Link compatibility only, not runtime app use. |
| 46831031138 / d5873955 | 7,115 standalone Swift/Rust agreements on host and iOS 27.2 simulator; 7 Rust tests and Clippy passed. |

Measured earlier computation improvements: Swift checkpoint work at 80k points
6.272 to 3.131 ms; saved-name filtering improved 24.5%. Standalone Rust construction
80k rolling 9.45 to 4.41 ms and hairpins 40.81 to 8.13 ms, with an off-route p95
regression 1.67 to 1.75 microseconds and larger host binary/RSS. These are not current
app/device measurements or measured battery savings. New adapter results are pending.

Existing idevice is a separate prebuilt Rust dependency (SHA-256
05e6f58f082ee9f866a60763debe9b016e003005d424ac227b8d459686a2b575). Its exact upstream
revision/build recipe remains undocumented; this is a reproducibility gap.

## Delivery and remaining limits

The user explicitly approved public source/handoff publication and native tests, and
separately approved temporary **encrypted GitHub pickup and deletion afterward**.
Raw IPA GitHub/Filebin upload remains prohibited. Do not run normal build-ipa.yml.

Inactive delivery controls are at **a2bb6ca1c018835ba1d36af967f0841d18fcd431** on
`codex/delivery-closeout-107`. All 18 encryption/receipt/deletion tests passed locally.
A fresh recipient private key is local and ignored; only its public counterpart is
committed. **Current controls still bind to ffe9fbfa/run 47182390553: update every source,
branch and run gate to the final successful Rust candidate before packaging.**
Do not trigger active codex/build107-encrypted-delivery until exact-source verification
passes. Verify downloaded ciphertext digest, authenticated metadata and IPA identity;
then delete its exact artifact with the verified receipt. Preserve older packages until
the replacement is complete. Current sandbox cannot write the old desktop destination.

Ad-hoc packaging requires SideStore signing for the phone. Physical installation,
pairing, sessions, real-location restoration, Files providers and battery/heat acceptance
remain unmeasured. Built-in VPN is unimplemented: entitlement/provisioning and a signed
device prototype remain required (docs/BUILT-IN-TUNNEL.md). Keep external LocalDevVPN
working. Do not claim force-quit session continuity or full product completion.

## Next actions

1. Inspect both current runs; obtain Swift baseline marker failure details when its job completes.
2. Resolve demonstrated Rust build/adapter/UI failures, preserve all coverage, and require successful production + simulator jobs on the final source.
3. Record exact results and performance scope here. Rebind reviewed delivery controls, package, receive/decrypt/verify IPA, delete temporary ciphertext artifact, then deliver.
4. Update this handoff after each meaningful result and before any pause. Never upload private keys, raw IPA, personal route data or raw simulator captures.
