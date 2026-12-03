# Elsepin project status

Updated: 3 December 2026. Read this file, `AGENTS.md`, and `docs/CURRENT-WORK.md` before changing code. This is the current technical checkpoint; earlier revisions preserve the full investigation history.

## Current state

- Integration branch: `codex/responsiveness-107` in [HonorableLordFishy/Elsepin](https://github.com/HonorableLordFishy/Elsepin).
- Production application inputs are unchanged from **`a90f248c6043846979ba6a338c5236d847643468`**. Fresh Release device app and Live Activity extension compilation passed under both Xcode 27.1 and Xcode 27.2. Later commits change validation tests, reports, workflow configuration and documentation. Full 15-method UI verification remains required; compilation is not interaction acceptance.
- Version/build remains **2.6.1 (107)**. Build 107 is **not packaged or delivered**.
- Native check [46972079875](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46972079875), source `d17a3abdb5fe97023942995b342c7cd4161727a1`, job `143789263421`, completed with failure: 745 Swift / 68 Python passed, Release simulator build passed, setup recovered after an install timeout, and startup passed. The warm-launch UI method and required real clock samples passed. The original moving-selector journey failed its selection assertion and hit the case time allowance; it is not resolved.
- Final report-only corrections are `f2ae304662b50450a2c090a905366edaa2864639`. All **70 Python checks**, identity and appearance checks passed in [46973789765](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46973789765), verification source `5190d20aedee37cc55ef444d58b62501b5770a55`, job `143795508648`.
- Marker comparison [46979920629](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46979920629), exact source `a0e5753b0d275e1caa6ef1000280389e33f3d38f`: attempt 1/job `143817788272` passed 745 Swift / 71 Python, scheme checks and Release simulator compilation, but produced **no UI results**. Install exited 149 with the exact CoreSimulator Shutdown diagnostic. Recovery installed successfully in 138.336 s; its privacy command timed out at 32.992 s, and both cleanup commands timed out. Readiness correctly failed. An unchanged fresh-runner retry (attempt 2) was requested after inspecting these infrastructure failures. Startup plus three marker methods remain required; do not claim them passed.
- The last complete native suite passed **745 Swift tests and 12 of 13 UI methods**. Selective settings backup/export/import/relaunch and launch-clock reporting are resolved. The next marker comparison retains the original combined flow and adds short active-route/idle controls; its new test/report changes await verification.
- Marker comparison attempt 2/job `143830660251` also failed before any UI methods ran: install passed in 33.372 s, privacy timed out at 25.555 s, and recovery inventory timed out at 22.321 s. Release simulator compilation and all 745 Swift / 71 Python checks passed. This is simulator infrastructure failure, not a passing or failing result for the new marker comparison.
- A runtime-image readiness gate now runs before simulator selection and again before boot. The exact runner image (`xcode-27-arm64/20261123.0387.2`) has an [upstream report](https://github.com/actions/runner-images/issues/14946#issuecomment-7243044940) of image recycling while device registrations remain available. It requires a matching Ready iOS image with an accessible absolute mount path and no transitioning iOS image. It waits at most 120 s with commands bounded to 20 s, performs no host mutations, and publishes only fixed counts/status. Existing boot, setup and UI limits are unchanged. All 79 Python checks plus identity/appearance pass locally, including eight new runtime-state/deadline/privacy cases. Native verification is pending; this mitigation does not establish the cause of the two setup failures or prevent a later unmount.
- Runtime-gated run [47065059759](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47065059759), source `5b43cc8c428aa551f2439cb0a5253ad4c3b833f0`, job `144109819909`, failed before any UI case. All 745 Swift / 79 Python checks and Release simulator compilation passed; both runtime gates reported Ready images with accessible paths and no transitions. Boot passed. Install timed out at 133.875 s, followed by recovery inventory timeout at 20.291 s. The readiness gate alone did not resolve the infrastructure failure. The next run uses Xcode 27.2 and adds bounded numerical host-health observations before/after boot and after setup failure to distinguish resource pressure from runtime-image symptoms. All 86 Python checks plus identity/appearance pass locally, including seven host-observer parser, deadline and privacy cases. Diagnostic failures never turn setup or UI failures into success.
- The Windows workspace is available again. All 620 tracked files in a new independent verification copy were checked against the recovered GitHub tree; older dirty checkouts are preserved.
- Xcode 27.2 run [47068733199](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47068733199), source `e64f2e83a83b320b7db6b6f157eb5d91897c112e`, job `144122379281`, completed with failure before any UI method. All 745 Swift / 86 Python checks, fresh production app/extension and Release simulator compilation passed. Runtime gates and boot passed. Initial install passed in 112.046 s; privacy timed out at 21.211 s. One fresh recovery booted, but its install timed out at 183.026 s. Readiness failed and all UI batches were skipped.
- Numeric host evidence shows severe pressure during that simulator boot: 3 CPUs, 7 GiB RAM; free memory changed from 2,364,686,336 to 78,561,280 bytes, and one-minute load from 4.73 to 251.00. After cleanup free memory recovered to 3,364,192,256 bytes; swap used was 619,121,213 bytes. Aggregate process RSS double-counts shared pages and is not unique physical memory. These observations do not identify a specific app/process defect. No production code was changed to mask this infrastructure failure.
- Next verification has two distinct scopes: full unchanged 15-method functional coverage on the free 14 GB Intel runner with Xcode 26.6/iOS 26.5 and the existing simulator-only SDK26 compatibility adapter; a separate iOS 27.2 attempt with Apple's bounded `simctl runtime dyld_shared_cache update --all` preparation and booted-device counts. The cache step may be a no-op, not a proven fix. Intel results cannot establish iOS 27.2 acceptance; Xcode 27 requires Apple silicon. No paid runner, arbitrary service shutdown, test skip or relaxed assertion is authorized by this change.
- Private transfer passed synthetic compatibility checks, but the local receiver currently cannot connect to the configured mailbox/relay. Do not start a timed IPA transfer until connectivity is verified; do not substitute a public package upload. Encrypted pickup controls are prepared on inactive branch `codex/encrypted-delivery-prep-107`, source `8315d8f1e583d9c670720092ddbbaa859889bd33`; 18 Node checks pass. No package has been produced or uploaded. The explicit delivery decision remains pending before uploading any encrypted IPA. The prepared workflow pins Xcode 27.2; match packaging to the verified production toolchain.
- Physical battery/heat, signing/installation and real-device session acceptance are unmeasured. Simulator/source evidence cannot establish these.

## Implemented and preserved

1. Saved routes load/decode asynchronously off MainActor through a root-owned library. Loading, ready, failure and retry states are explicit; existing synchronous fixtures/tools retain their contract.
2. Library writes reject pre-load, failed-read and stale-workspace mutations. Retry preserves original bytes; explicit clear invalidates in-flight reads. Settings, search and shortcuts respect readiness. Widget IDs and linked saved-route data survive early settings access/import/rename.
3. Checkpoint validation reuses the already validated track. Bounds and invalid-data rejection are preserved.
4. Saved-name filtering prepares tokens once and reuses filtered lists. A latitude-based naming prefilter was removed after matched benchmarks regressed; the original ordered exact-distance scan remains.
5. Widget ID dictionaries are read once and written at most once per batch, preserving workspace isolation, stable IDs, no-change suppression and manual movement confirmation.
6. Setup connection monitoring stops in the background and restarts in the foreground, avoiding unnecessary 1 Hz interface checks and path monitoring. Pairing service lifetime is separate. Queued automatic computer checks recheck generation/enabled/requested state before network work, so Stop/disable invalidates obsolete work; manual checks remain supported.
7. Preserve prior route/index/projection caches, background geometry work, route-path restoration at the new speed, directions UI, word-prefix Settings search, native Back/navigation, pairing and readable Live Activity improvements. Do not restart these features or overwrite unrelated work. Detailed UI decisions and older closeout evidence remain in `docs/CURRENT-WORK.md`.
8. Production app/widget remain Swift. The Rust experiment is not integrated. Built-in developer tunnel/VPN feasibility is separate and unimplemented.

## Verification ledger

| Evidence | Result and scope |
| --- | --- |
| [46957599177](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46957599177), app `a90f248c`, job 143736192534 | 745 Swift / 60 Python passed; identity/appearance, fresh production Release compile, Release simulator compile/setup passed. 12/13 UI passed on iPhone 17 / iOS 27.2. Movement assertion failed; native launch samples absent. |
| Same full UI run | Passed startup, deferred library loading/write protection, native navigation/Back, unreadable trips/settings-only export, setup/save pin, cached search, marker action, stale cancellation, saved-pin address, tab journey, warm launch method and selective settings export/import/relaunch. Backup took 269.267 s including automation. |
| [46966161960](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46966161960), `d3f4d1e0`, job 143767565937 | 745 Swift / 65 Python passed; compile/setup passed. Startup and warm-launch method passed. Movement still failed at line 1089 after adding a waiter; both native metric exports were empty arrays. |
| [46972079875](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46972079875), `d17a3abd` | 745 Swift / 68 Python passed; Release simulator build passed. First install timed out at 122.452 s; one fresh simulator recovered (install 163.208 s, privacy 2.911 s). Startup passed 85.350 s. Moving-selector assertion at line 1138 failed and the case hit its allowance. Warm-launch UI passed 87.476 s with three real clock samples. Production compile reused only after exact a90 input comparison. |
| [46973789765](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46973789765), `5190d20a` | 70 Python cases plus identity/appearance passed. Tests cover strict sample requirements, targeted metric recovery, safe diagnostics and continued failure when required data is missing. |
| [46960660596](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46960660596), `9e19d055` | Linux helper checks pinned to a90: CloudFindMy 107/107; Companion 20 passed, only Windows-specific case skipped; embedded helper archive integrity passed. |
| [46961898704](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46961898704), `3aee94e1` | Windows Companion 20 passed including account encryption; only POSIX-specific permissions case skipped. Together both platforms cover all 21 cases. |
| [46958394363](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46958394363), `383eef8f` | Disposable unsigned ARM64 Release link of production a90 plus Rust geometry `d5873955` passed; three geometry exports anchored, 17,665 live idevice symbols and 1,221 geometry symbols. Eight portable probe checks passed. No production integration/runtime gain claim. |
| [46969803568](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46969803568), `444bfdf2` | Native Rust TCP sender to pinned Winden WASM WSS receiver passed on Mac, 48 synthetic bytes with matching digest. This is not Windows receipt or IPA delivery. |

## Current test corrections and measurement contract

- Movement: neither an added waiter nor a physical center tap resolved the original failure. In d17, stopped selection and preview passed, but both stayed held after the moving tap; slow snapshot queries also contributed to the case allowance failure. The next revision removes repeated diagnostic snapshots, uses scoped native taps and retains both-direction selected-state/preview assertions after the same route paging. Two short tests compare direct active-route and idle picker round trips. Fixed phase timestamps identify where time is spent. No production change, retry, skip or timeout increase is justified yet.
- Launch: repeated bundle and exact-test exports contained no native launch metrics. The disposable scheme now explicitly uses Release with debugger and coverage off; generated XML is checked.
- A separate real `XCTClockMetric` surrounds only synchronous `app.launch()`. Fixture seeding, termination and assertions are outside measurement. It is labeled **launch request to ready including XCTest automation**, never native first-frame or production cold-launch time.
- Passing requires the exact expected UI count, zero skips/failures, xcodebuild exit 0 and at least three finite positive clock samples from one real metric record. Native launch sample completeness is reported separately. The reporter queries the exact test when either native samples or required clock samples are incomplete; partial records are never pooled and whole-test duration is never substituted.
- The complete workflow contains the original 13 UI methods plus two new marker comparisons (15 total). The focused marker batch contains the unchanged original combined behavior and both short comparisons. Reuse the twelve existing passes and launch-clock evidence only while production inputs match a90. Production changes require broader validation; simulator test changes always require a fresh build.
- Setup uses bounded phases, fixed safe error categories and at most one fresh disposable-device recovery for a timeout or confirmed CoreSimulator 405 shutdown. Exit 149 alone is not retryable. Original device identity/cleanup checks remain.
- Raw logs, screenshots and xcresults remain on the disposable runner; public output contains only bounded synthetic diagnostics.

## Measured performance

| Work | Previous | Candidate | Scope |
| --- | ---: | ---: | --- |
| Checkpoint, 2,000 points | 241.792 µs | 166.667 µs | Matched p50, 31 trials in a90 run |
| Checkpoint, 80,000 points | 6,272.375 µs | 3,131.292 µs | Same matched process/fixture |
| Saved-name filter, 1,000 rows | 5.684 ms | 4.290 ms | Earlier run 46935428354; 31 paired trials, median batch divided by three filters |

- Prepared filtering won all 31 pairs in that run; median paired reduction 24.5%. Runner/run timings vary. These are local computations, not app startup or network latency.
- a90 tab journey: three wall-time samples 10.233008 / 10.540898 / 10.160624 s (mean 10.311510 s), including XCTest automation/waits. Mean app CPU 2.397013 s.
- Memory samples rose across three iterations: 121,068.480 / 146,709.440 / 164,600.768 kB. This alone establishes neither a leak nor memory savings.
- d17 launch-request-to-ready clock samples: 13.976899631 / 11.856427519 / 11.805591660 s; mean 12.546306270 s, median 11.856427519 s. This measures the synchronous XCTest launch call in a seeded validation host, including automation. Native event samples are still absent; these are not native first-frame or production cold-launch times and have no matched earlier clock baseline.
- No physical battery improvement is quantified. Optimize measured work; MapKit/provider/system rendering latency is separate. Do not promise every operation finishes below 1 ms.
- A bounded tab-path source review found no clear accumulating app-owned task/observer/cache. Longer allocation profiling with warm-up, matched repeated-tab versus Map-idle controls and settled post-idle samples is needed to explain the rising simulator memory observations; do not claim either a leak or a leak-free app from these three measurements.

## Private build delivery

- Reviewed inactive preparation branch: `codex/private-delivery-prep-107`, **`9099797e1e6bb21cc1c29a8288216ce49850a0d7`**. No IPA has been generated by it.
- Sender source is pinned to `13e1cf7ba61e1fee72e66dedc86e29bdf7cae304`, built with locked dependencies and native TLS. Mailbox uses WSS; native sender transit uses the relay's supported TCP endpoint, bridged to the receiver's WSS endpoint. File content remains encrypted by the transfer protocol.
- A GitHub check carries only an RSA-OAEP encrypted pickup receipt bound to exact run/head/source, fixed filename, version/build, byte count and SHA-256. No raw pickup phrase or private key is published.
- Receiver verifies receipt binding, byte count/digest, ZIP integrity, duplicate names and both bundle IDs/versions before accepting a fixed-name file. Sender additionally verifies embedded helpers byte-for-byte against the tested source.
- Delivery currently pins app source a90, version 2.6.1/build 107. If source changes, update both sender and receiver bindings and revalidate before transfer.
- Build script packages app + Live Activity with ad-hoc entitlement placeholders. SideStore must sign for the device. Do not claim Apple distribution signing or installation success.
- Existing `build-ipa.yml` uploads a raw package; do not run it for this private-delivery request. No public release or raw GitHub/Filebin IPA is authorized. Do not replace an older delivered Elsepin package until its replacement is complete and verified.

## Remaining work and decisions

- [x] Obtain real launch-clock samples and verify the reporting gate.
- [ ] Run the focused marker comparison, inspect phase/state evidence and fix any demonstrated defect without dropping the original failing journey.
- [x] Complete final reporting regression tests; integrate the reviewed correction while preserving active native evidence.
- [ ] Package and verify build 107 after automated software validation passes and a private receiver is available.
- [ ] Receive the verified IPA privately and record exact source, build and digest.
- [ ] Physical iPhone: signing/install, pairing, held/travelling sessions, Pause/Resume/Stop and return to real location, connectivity changes, real Files providers, and energy/thermal comparison.
- Profiling candidate, not an established bug or battery saving: Map Home gates camera and real-location annotation updates while covered/hidden, but still supplies current simulated coordinates to the moving MapKit annotation. Before changing it, measure input/render activity; any snapshot must affect presentation only, keep confirmed device writes running, resume the latest point immediately, and preserve successful Clear, failed Clear/last-known, and Stop Route/held-location semantics. This has not been linked to the selector failure.
- [ ] Rust: passing combined link supersedes the earlier pending linker task, but ownership, cancellation, licensing/provenance and physical-device performance still precede integration. Vendored idevice build inputs are not fully pinned.
- [ ] Built-in developer tunnel/VPN: supported networking design, entitlements/signing and extension lifecycle proof remain feasibility work.
- Preserve `codex/elsepin-closeout`, original dirty checkouts and unrelated edits. Do not reset or clean local work to match remote.
- Inspect branch HEAD and pending edits when the computer reconnects; local isolated checkouts may lag the remote corrections. Never claim a remote commit was already applied locally.

## Earlier failure history

- 46979685841 (`b9ed6a36`): preflight passed 71/72 Python cases; the existing exact full-suite expectation still listed 13 methods after adding two marker controls. Its expected list and actual marker CLI-selection coverage were corrected before any simulator work; the redundant newly added selection-only test was consolidated into that existing CLI test. No app input changed.
- 46949553719 (`21c55f87`): simulator install exited 149; readiness gate correctly blocked UI. Later diagnostic/recovery work and successful setup supersede this blocker.
- 46941552416 (`2d755419`): one Python negative fixture was corrupted by console encoding; constructing U+010D explicitly resolved it.
- 46935428354 (`0b328be2`): 10/11 UI passed; selective backup lacked its observer. a90 subsequently passed the complete backup journey.
- 46933355505 (`eb150ced`): first XCTest launch timed out before library assertions; separating startup preserved ordinary case limits.
- 46930795966 (`2e05b115`): combined install/privacy timeout lacked phase diagnosis; bounded setup helper replaced it.
- 46929798742 (`390969f`): production compile caught a shadowed error assignment; `self.error` fixed it. Matched benchmarking rejected the naming prefilter.
- 46838011068 (`80c7085`): original responsiveness baseline, 725 Swift/28 Python passed and 5/6 UI; later runs resolved native Back/drill-down and strengthened loading coverage.
- Initial private probes 46965882225 and 46968799793 exposed missing optional TLS and unsupported native WSS transit respectively. Mixed transport run 46969803568 passed after correcting both.

## Continuation

Check the latest run conclusion before changing code. Keep implemented, compiled, simulator-tested, delivered and device-tested states separate. Update this file with exact revisions/results after each meaningful outcome; do not leave stale pending statements as the current status.
