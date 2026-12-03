# Elsepin project status

Updated: 3 December 2026. Read this file, `AGENTS.md`, and `docs/CURRENT-WORK.md` before changing code. This is the current technical checkpoint; earlier revisions preserve the full investigation history.

## Live checkpoint

- Active native run: [47100117335](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47100117335), **attempt 2 / job 144248230895**, source **`f5e7ef56de741f2042073443ccd8b287d4c99255`**, on `codex/ios26-functional-107`. This is one fresh-host retry after attempt 1 passed compile/setup but failed in the XCTest runner before any app-level assertion/phase result was available. Continue through the actual outcome; if the same pre-test failure repeats, do not repeatedly rerun unchanged or weaken assertions.
- This run uses free `macos-15-intel`, Xcode 26.3, installed iOS 26.2 and iPhone 17. All 15 UI methods, assertions, case limits and process/job deadlines remain mandatory. Startup gates independent marker, navigation, data, performance and backup batches. Automatic screenshots replace continuous video; explicit/failure captures remain. Timing comparisons need matching capture settings and toolchains. iOS26.2 coverage does not establish iOS26.5/27 acceptance.
- This checkpoint makes native picker instrumentation opt-in (`ELSEPIN_MARKER_PICKER_PROBE=1`); ordinary generated validation uses untouched MapOptions code and excludes the observer. The diagnostic workflow explicitly enables it. These changes pass **100 Python checks**, but are not part of the active f5e7ef56 run and have not had native generation/compilation yet. Before final marker acceptance, set the flag to 0 and confirm the original journey plus both controls without the probe. Do not infer success from instrumentation alone.
- Application inputs remain **`a90f248c6043846979ba6a338c5236d847643468`**. Version/build **2.6.1 (107)** has not been packaged or delivered. Production app and Live Activity extension compiled under Xcode27.1 and27.2; later changes are validation/reporting/documentation only.
- Remaining functional evidence: active-route marker selector, original route-page swipe and both Files journeys. They must actually execute; earlier compile/setup successes do not prove them. Search/navigation/performance passes from earlier exact app inputs remain recorded below, with current rerun/report acceptance pending.
- Private delivery remains blocked: direct mailbox/relay is unreachable, and the owner has not answered whether temporary **encrypted-only** GitHub artifact pickup is permitted. No IPA has been uploaded. Keep the raw package off GitHub/Filebin; no paid runner/billing change is authorized. See the prepared controls below.

## Repository and continuation rules

- Source: [HonorableLordFishy/Elsepin](https://github.com/HonorableLordFishy/Elsepin). Integration branch `codex/responsiveness-107` remains at `b9c21be3f1b06da6145ce76dbf8716cbed04f6fc`; the diagnostic branch can contain later checkpoints than the active run's f5e7ef56. Inspect refs and local changes before integration; do not reset older dirty checkouts.
- The isolated working copy was recovered from 620 tracked files and verified. Production/helper source inputs were independently compared with a90. The new opt-in controls must not be mistaken for the published native run's inputs.
- Windows has no local Xcode/simulator. Native evidence comes from explicitly pinned Mac runs. An unchanged iOS27.2 retry is not justified after repeated setup stalls; no test skip, invented metric, paid-host switch or arbitrary service shutdown is a fix.
- The SDK26 validation adapter generates only existing legacy resource/MetricKit paths. Production source stays unchanged; SDK27-specific diagnostics are not exercised on26. The alternative host is documented in [installed tools/runtimes](https://github.com/actions/runner-images/blob/main/images/macos/macos-15-Readme.md) and [runner specifications](https://docs.github.com/en/actions/how-tos/write-workflows/choose-where-workflows-run/choose-the-runner-for-a-job). Both Intel labels have4CPUs/14GB; no hardware or speed advantage is assumed.
- Preserve UTF-8 and LF during connector publication. Verify uploaded Git blob hashes against local bytes and run the changed-file whitespace check before triggering CI. The energy-document CRLF failure below was corrected without changing app/tests.
- Detailed older checkpoint: [f5e7ef56 status](https://github.com/HonorableLordFishy/Elsepin/blob/f5e7ef56de741f2042073443ccd8b287d4c99255/PROJECT_STATUS.md). Historical UI requirements and decisions also remain in [CURRENT-WORK](docs/CURRENT-WORK.md), [UI-POLISH](docs/UI-POLISH.md), [ENERGY-REVIEW](docs/ENERGY-REVIEW.md) and [BUILT-IN-TUNNEL](docs/BUILT-IN-TUNNEL.md).

## Recent native results

| Run / source | Verified outcome | Remaining interpretation |
| --- | --- | --- |
| [47100117335](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47100117335), f5e7ef56, attempt 1/job 144231351067, iOS 26.2 | 745 Swift / 98 Python, Release simulator compile, runtime gates, boot, install 47.963 s and privacy 8.885 s passed. | Startup xcodebuild exited 65 without the process watchdog firing. Counts 0/1/0; category runner_or_process_failure, unknown selected test. No app-level assertion/phase evidence, so later batches were skipped. Post-boot load 464.825/free 17,649,664 bytes; device query timed out. One fresh-host retry requested. |
| [47099717850](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47099717850),109d94f6,job144229972614 | Initial diff check rejected CRLF in the energy document; no compile/UI. | Corrected in f5e7ef56; three uploaded blobs matched local LF bytes. |
| [47095803115](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47095803115),14ea4ff5,job144216301805 | 745Swift/98Python, Release simulator compile, runtime gates and boot passed; cancelled about28s into install. No UI. | Cancellation cause unknown; four-minute install deadline was not reached. Post-boot load483.858; other host observations timed out. |
| [47088241420](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47088241420),e24d09da,job144189973159 | 745Swift/98Python, compile/setup/startup passed; navigation0/2 hit case allowances, exit65. Later batches skipped. | Deferred loading reached usable Map at56.344s. Native Back completed assertions/captures, but Routes selection took141.557s and final terminate stalled60s. Probe and Files helper compiled but never ran. |
| [47075985062](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47075985062),e871e69a,job144147221717,iOS26.5 | 745Swift/91Python, compile/setup;11 of15 distinct UI methods passed. | Active picker and original swipe failed; two backup methods failed in Files navigation. All11 regression methods finished but their xcodebuild process hit1200s watchdog, so no successful numeric report. Idle picker passed both directions. |
| [47076000643](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47076000643),e871e69a,job144147273721,iOS27.2 | 745Swift/91Python, fresh production/simulator compile; cache preparation Ready2.730s; both installs passed. | Both location-always grants timed out24.935/32.779s; no UI.7GiB/3CPU host had74,203,136free bytes/load295.39 after boot. Cache preparation did not resolve setup. |
| [47068733199](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47068733199),e64f2e83,job144122379281,iOS27.2 | 745Swift/86Python, fresh production/simulator compile, runtime gate/boot passed. | Install112.046s passed, privacy21.211s timed out; recovery install183.026s timed out. No UI. |
| [47065059759](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47065059759),5b43cc8c,job144109819909 | 745Swift/79Python, Release simulator compile and Ready runtime gates passed. | Install133.875s and recovery inventory20.291s timed out; no UI. |
| [46979920629](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46979920629),a0e5753b,attempt2/job143830660251 | 745Swift/71Python and compile passed; install33.372s passed. | Privacy25.555s and recovery inventory22.321s timed out; no UI. Attempt1 had confirmed CoreSimulator shutdown then a recovery privacy timeout. |

Host free memory alone does not establish available memory; aggregate RSS counts shared pages more than once. Severe host contention is observed, but no particular process/app defect or cancellation cause is established. No UI result exists for a batch that never ran.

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
- [ ] Built-in developer tunnel/VPN: recovered [feasibility notes](docs/BUILT-IN-TUNNEL.md) from the preserved old checkout and rechecked Apple deployment/use-case guidance. A provider extension and the intended signing profile need physical-device proof before replacement of LocalDevVPN; no provider is implemented and no paid capability/billing change was made.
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
