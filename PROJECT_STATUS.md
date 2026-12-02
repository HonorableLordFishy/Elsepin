# Elsepin project status

Updated: 2 December 2026. This file is the technical continuation checkpoint.
Read this file, `AGENTS.md`, and `docs/CURRENT-WORK.md` before changing code.
Preserve historical evidence; update this file after each meaningful change or test result.

## Active validation and delivery checkpoint

- Native validation [run 46957599177](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46957599177), exact source `a90f248c6043846979ba6a338c5236d847643468`, job 143736192534, completed with failure. All **745 Swift tests and 60 Python checks passed**, as did identity/appearance checks, fresh Release production app/extension compilation, Release simulator compilation and setup. **12 of 13 UI methods passed** on iPhone 17/iOS 27.2. Selective settings export/import/relaunch now passes (269.267 s); its missing receipt observer is resolved.
- All 60 local Python checks, app identity, appearance and packaged-helper integrity checks passed. [Helper run 46960660596](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46960660596), source `9e19d055ff59af6476d02c907c694164670a668a`, job 143747426930, passed: CloudFindMy 107/107; Companion 20 passed and its Windows-only protection check skipped on Linux. [Windows run 46961898704](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46961898704), source `3aee94e1fc6d2598901dd97a7c3038fccde413af`, job 143751978371, passed: 20 Companion tests including Windows account encryption, with only the POSIX-only file-permission test skipped. Together both platforms cover all 21 Companion cases. Both workflows pin app/helper source a90f248c. Initial Windows run 46961552248 failed only because its workflow incorrectly prohibited the expected POSIX skip; the rule now requires that exact skip and Windows platform, preserving all assertions.
- Rust combined-link probe [run 46958394363](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46958394363) passed at probe source `383eef8f3683a55d49be756c94e6e919d966127c`, job 143739124332. It combined production a90f248c with geometry `d5873955d1a65d0cef2eb3cb23ec8b98c03682a6` in a disposable unsigned ARM64 Release app. The link map confirms three anchored geometry exports, 17,665 live idevice symbols and 1,221 live geometry symbols. Eight local probe tests pass. This supersedes the earlier pending link-probe note; runtime integration, ownership/cancellation and physical-device gains remain separate work.
- Private delivery preparation passed a local encrypted relay round trip using dummy bytes, and recipient/receiver integrity checks passed. Cross-host probe [46965882225](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46965882225) failed on the Mac sender before generating a pickup receipt. The selected release binary omits the optional TLS support required by the chosen WSS relay. A pinned, locked native-TLS build is prepared at `0adf365a9bd29fa098ab684ed2f78f2a0e3cee3e` on inactive `codex/private-delivery-prep-107`. Its corrected sender and actual cross-host receipt still need verification. No IPA or raw artifact was uploaded. The computer receiver is currently offline; do not start a timed IPA transfer or substitute a public IPA upload.
- Build 107 is not yet packaged or delivered. Continue to the verified IPA once automated validation and receiver availability are established. Physical battery/heat and real-device session acceptance are still unmeasured.


### Latest focused outcome and next correction

[Run 46966161960](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46966161960) completed with failure at exact source `d3f4d1e008e7d229b79ac44637bf45b1d7662bd7`: 745 Swift tests and 65 Python checks passed, Release simulator compilation/setup passed, startup and the warm-launch UI method passed, and movement still failed at its shared state waiter (line 1089). The added wait alone did not fix the selector interaction.

- Native `xcresulttool` launch metric queries both returned an empty array, including the exact-test query. This is absent native instrumentation data, not a parser alias mismatch.
- The next test revision explicitly generates the disposable Release test scheme without a debugger or coverage, following Apple's performance-test guidance. A separate `XCTClockMetric` records only the synchronous `app.launch()` call; termination, fixture seeding and UI assertions are outside its measured interval. The report requires three positive real samples and labels them **launch request to ready including XCTest automation**, not native first-frame or production cold-launch time. Native event availability remains reported separately and is never fabricated. This is an explicit measurement-contract change after repeated empty native exports, not a substituted whole-test duration.
- The movement case now identifies the owning segmented control, preserves the successful stopped tap, and sends one tap to the moving segment's actual center. Separate assertions still require selected state and the matching preview. Fixed boolean/normalized-coordinate diagnostics distinguish a hit-target issue from app-state or accessibility-state failures. No retry, skip, production UI change or weakened functional assertion was added.
- Mixed native TCP sender / Winden WASM WSS receiver verification passed in [run 46969803568](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46969803568) at `444bfdf2a473adb0f0bac64060d62cd9023865d0` using 48 synthetic bytes with matching digest. Corrected inactive delivery preparation is `9099797e1e6bb21cc1c29a8288216ce49850a0d7`. This proves the mixed transport on the Mac runner, not Windows availability. The computer receiver remains unavailable, and no IPA has been packaged.

### Previous focused follow-up

- Focused follow-up [run 46966161960](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46966161960), source `d3f4d1e008e7d229b79ac44637bf45b1d7662bd7`, job 143767565937, is in progress. Its 65 local Python checks passed; native portable checks and Release simulator compilation have passed. Production inputs match a90f248c and reuse that exact successful compile. Do not treat simulator setup or pending UI checks as passed.

- The sole UI failure is `testMovingPauseResumeAndStop` at `ElsepinFlowUITests.swift:1082`: immediate `moving.isSelected` after one picker tap. Source review found the expected SwiftUI `@State` binding. The test now waits up to five seconds for both selected state and preview text after each tap; it never retries the tap and retains all marker, Pause/Resume/Stop and cleared-session assertions. This synchronization correction needs native validation.
- The warm validation-launch test itself passes, but its actual native metric samples are still absent from the bounded report. Do not use whole-test duration as launch latency. The focused follow-up retains the strict sample gate and collects bounded launch-only structure diagnostics plus an exact-test metric query.
- Recheck startup, moving/Pause/Resume/Stop and launch metrics. Reuse the twelve completed cases only while production inputs remain exactly equal to a90f248c; a source change requires broader validation. Recompile simulator targets after changing UI tests.
- Latest matched 31-trial checkpoint p50: 2,000 points 241.792 -> 166.667 microseconds; 80,000 points 6,272.375 -> 3,131.292 microseconds. These are local computation timings, not end-to-end app loading.
- Three tab-journey samples averaged 10.311510 seconds of XCTest wall time (includes automation/waits) and 2.397013 seconds app CPU. Absolute memory grew across three iterations (121,068.480 / 146,709.440 / 164,600.768 kB); this is not proof of a leak or memory savings. No numeric launch result or physical battery gain is claimed.

## Finalization in progress

The current task includes fixing failed checks, verifying the speed and efficiency changes, and privately delivering a new IPA after validation. Build 107 has not yet been packaged. Preserve the earlier changes and existing local work. No public IPA upload or release is requested.

- Simulator setup now emits fixed safe error categories, without raw stderr. One fresh disposable-device retry is allowed for a timeout or the exact CoreSimulator 405 shutdown diagnostic. Exit 149 alone never permits a retry. Existing identity checks, cleanup boundaries and final readiness gate remain mandatory. All 32 isolated setup/reporting tests pass locally.
- Setup connection monitoring is stopped on background and restarted on foreground; pairing service lifetime remains separate. Queued automatic computer checks are invalidated by Stop/disable before starting network work. Manual connection checks keep their existing behavior. Native production compilation passed at a90f248c; the current UI result is recorded above.
- The selective-backup receipt correction passed natively. Complete the remaining moving-selector check and native launch-metric reporting before packaging.
- Energy changes remove source-confirmed redundant work. Physical battery, thermal and real-device session acceptance remain unmeasured; simulator timing is not battery-life evidence.
- Private IPA transport is being verified before a timed transfer starts. Package identity, app/extension versions, archive integrity and digest must be verified before delivery.

## Latest focused recheck outcome

[Run 46949553719](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46949553719), exact source `21c55f87136e7dc6894bd06696ba326d6da4eea6`, completed with failure in job `143706730454`.

- All **745 Swift tests and 56 Python checks passed**, including the corrected Unicode fixture. Identity/appearance checks passed.
- Verified production compilation evidence was reused after the source comparison. Release simulator app/test compilation and boot passed.
- The actual `simctl install` command exited **149** after **8.919 seconds**. Despite the outer installation step's continue-on-error display, the recorded setup result was `command_failed`, not ready. The mandatory readiness check correctly failed and prevented every UI batch from starting.
- Recovery was correctly skipped because the current helper retries recorded timeouts only, not unclassified nonzero command failures.
- The bounded log did not retain an underlying installation-error category. Exit149 alone does not identify the cause or prove an application defect. Next diagnose installation stderr through fixed safe categories and the disposable simulator's state before changing app code or blindly repeating the run.
- No UI recheck result was produced. The earlier 10/11 UI evidence remains; selective backup receipt handling and numeric launch-metric reporting are still unverified on the corrected workflow.

This supersedes the earlier queued-run wording. No additional rerun was launched during this status check.

## Most recent verification correction

[Run 46941552416](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46941552416) at `2d75541965cbdeba5f827eba1c53dbbed17830ba` failed its portable checks: 55 of 56 Python cases passed, and simulator checks did not start. The launch-identifier negative fixture contained ASCII `c` after console transfer, although the locally passing file contained non-ASCII U+010D. ASCII `c` is correctly accepted by the parser, so the uploaded negative test was wrong.

The fixture now constructs its non-ASCII character with `chr(0x010D)`, preserving the rejection test across console encodings. All 28 isolated setup/reporting tests passed again, and the exact local file was compared with the intended remote file using ASCII-escaped JSON. Future file transfers must preserve Unicode rather than relying on the shell's default output encoding. No production code or UI assertion changed.

The earlier 10/11 passing UI results remain valid. Backup receipt handling and launch-metric reporting still need the focused native recheck; this correction is not a claim that final validation passed.

## Current source and boundaries

- Repository: [HonorableLordFishy/Elsepin](https://github.com/HonorableLordFishy/Elsepin).
- Responsiveness work starts from exact revision `80c7085050d7b86db98cfd96a67f1be09e7f42cf` on `codex/performance-prep-107`. The integration branch is `codex/responsiveness-107`.
- Build configuration remains 107. A verified new IPA is now requested for private delivery. Do not publish a release or upload the raw package publicly.
- Keep existing geometry/projection caches, route restoration, Settings search, native navigation, pairing, and widget improvements. This is an incremental change, not a restart.
- Keep `codex/elsepin-closeout` and other branches intact. Do not reset or overwrite unrelated local edits.
- Production app and widget remain Swift. The Rust benchmark is experimental, not linked into the application.

## Implemented in this responsiveness change

1. Root-owned saved-route loading reads and decodes asynchronously off MainActor. Loading, ready and failed states are explicit. Other synchronous fixtures/tools retain their existing initialization contract.
2. Library mutation guards reject pre-load, failed-read and stale-workspace writes. Retry preserves the original file; explicit clear invalidates in-flight reads so deleted data cannot reappear.
3. Library/search/widget settings show loading or retry states rather than a false empty list. Route shortcuts wait for readiness. Widget selections must survive opening settings before routes finish loading. Imports and linked pin renames protect dependent saved-route state.
4. Checkpoint validation reuses the already validated route track instead of constructing it twice. Bounds and invalid-data rejection remain unchanged.
5. Saved-name filtering prepares query tokens once per list evaluation and reuses filtered lists within the view. Saved-pin naming keeps its existing ordered exact-distance scan; an experimental latitude filter was removed after matched benchmarks regressed.
6. Widget ID dictionaries are read once and written at most once per batch. Existing IDs, no-change suppression, workspace isolation and manual movement confirmation remain intact.
7. A separate Release validation workflow retains bounded test phases, outcomes and numeric performance samples. Navigation/startup/loading checks run before the longer regression group; failure evidence is printed even when tests fail. Raw screenshots, logs and result bundles stay on the disposable runner.

## Last completed baseline evidence

[Baseline run 46838011068](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46838011068), source `80c7085`:

- 725 Swift XCTest cases and 28 Python checks passed; identity and appearance checks passed.
- Release simulator app/test compilation and boot passed.
- Five of six UI checks passed: cached place lookup, route marker action, stale-search cancellation, repeated tab journey, and warm validation launch.
- Native tab drill-down preservation timed out. The old run did not retain its failing phase; its cause is still unresolved until the instrumented rerun.
- Mac cached lookup: 500 samples, p50 5.459 microseconds and p95 8.791 microseconds.
- Three automated tab journeys averaged 12.253 seconds of XCTest wall time, including automation waits; CPU mean was 4.142 seconds. These are not single-tab latency or battery measurements.
- Numeric application-launch samples were not retained. The launch test's total duration is not a launch-latency measurement.

## First combined run and correction

[Run 46929798742](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46929798742), source `390969f`, passed **749 Swift tests and 38 Python tests**, plus identity/appearance checks. Production compilation caught a shadowed `error` assignment in the new library mutation guard. The correction qualifies all three catch assignments with `self.error`; simulator checks still need the corrected build.

Matched Release measurements from the same Mac process:

| Work | Previous | Candidate | Interpretation |
| --- | ---: | ---: | --- |
| Checkpoint validation, 2,000 points, p50 of 31 | 161.208 µs | 78.792 µs | Track reuse retained |
| Checkpoint validation, 80,000 points, p50 of 31 | 7,553.000 µs | 3,688.125 µs | Track reuse retained |
| Text filtering, 1,000 rows, median of three batches/trial | 20.763 ms | 15.294 ms | Each sample contains 3 full filters; preparation retained |
| Naming, 40 results against 1,000 pins | 1.679 ms | 4.638 ms | Each sample contains 3 pages; latitude filter removed |
| Naming, same-latitude worst case | 1.624 ms | 6.672 ms | Each sample contains 3 pages; latitude filter removed |

Text/naming arrays contain only three batch-duration trials, not individual-operation p95 data. These measurements do not establish application launch, tab latency, network speed or battery savings. The validation host also performs its own fixture setup, so its future launch samples must be labeled as validation-harness measurements.

## Current corrected run

[Run 46930795966](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46930795966) tests exact candidate `2e05b115cc07c909104822a39f6e9dea47bc99d9`. Its 745 Swift and 38 Python checks, identity/appearance checks, Release production app/extension compilation, Release simulator compilation and simulator boot passed. The installation/privacy setup step hit its four-minute outer timeout before UI tests started. Its old output did not distinguish the two setup commands. The following rerun adds a bounded setup helper with explicit phases and one timeout-only disposable-device recovery; ordinary nonzero setup errors remain failures. The removed naming experiment also removes its four now-unused helper tests; no existing baseline test or selected UI assertion was dropped.

The earlier comment-only revision `8d62df6` also ran as [46929961717](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46929961717). It confirmed the same compile error and naming regression. Checkpoint median reductions remained roughly one half; text-filter timings were noisier. Do not present the first run's text-filter percentage as a universal or end-to-end speedup.

## Completed simulator diagnostics and current follow-up

Completed follow-up: [run 46935428354](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46935428354), exact validation-support revision `0b328be2a873a5b414d3dc9e12e09262df5ba366`. Its overall result is failure, with 10 of 11 UI methods passing; details below.

[Run 46933355505](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46933355505), revision `eb150cedb9d94878cb697c9dfbbbfe280a1de663`, passed **745 Swift and 52 Python tests**, identity/appearance checks, production app/extension compilation, Release simulator compilation, boot and setup. Install took 85.235 seconds and privacy setup 19.096 seconds; recovery was not needed.

The UI batch passed **2 of 3** checks: native tab drill-down and native Back completed in 61.098 seconds; the startup control completed in 16.034 seconds. The deferred-library check exceeded its allowance before any loading/write-protection assertions. Its first `XCUIApplication.launch()` took 192.960 seconds and the banner was ready at 198.113 seconds; subsequent launches took about 12 seconds. This is evidence of a launch-stage delay, not proof of a data-loading defect or proof of fresh-simulator overhead. The seven other regression methods and the selective-backup journey did not run.

The follow-up runs the existing startup control separately first with a 240-second case allowance and 480-second process deadline. Navigation and ordinary regressions retain 180-second default/240-second maximum allowances. This distinguishes initial XCTest startup from the held-load fixture without dropping its assertions. The full selective-backup journey has its own 900-second maximum, matching its existing Swift request and historical passing durations of 243.718 and 304.340 seconds; other cases keep their shorter limits. All 11 distinct selected methods remain required exactly once in the full workflow.

The 25 setup/reporting tests passed locally after these CI changes. The workflow reuses production compilation evidence only if every tracked input outside the six explicitly named CI-support/technical-document paths matches compiled revision `eb150ced`; any other change or comparison error triggers a normal production compile. Simulator app/test compilation always runs again. No application source changed in this follow-up.

## Latest completed outcome and narrow recheck

**Earlier failed recheck:** [run 46941552416](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46941552416), exact source `2d75541965cbdeba5f827eba1c53dbbed17830ba`. Its portable checks failed before simulator setup; see the most recent verification correction above. Preserve the 10 passing UI methods from `0b328be` and diagnose the remaining backup/reporting evidence before any further edits.

Run `46935428354` passed **745 Swift and 53 Python tests**, reused the verified production compile after its exact-input comparison, and compiled the Release simulator targets. Setup passed without recovery.

- Startup control passed (59.943 s, including 50.111 s inside XCTest launch).
- Deferred library loading passed (69.927 s, launch 19.860 s): loading UI, tab usability, pre-load write rejection, original file/widget ID preservation and displaying the existing route all passed.
- Native tab drill-down and Back passed (47.066 s).
- All seven selected regression methods passed: repeated search/cache, cancellation, marker action, saved-pin address refresh, unreadable-trip export/settings-only export, tab metrics and warm validation launch.
- The full selective-backup method failed at `ElsepinBackupUITests.swift:624` after export. The workflow had omitted `scripts/stage_validation_backup.py`, which creates the simulator-local `ValidationSettingsExport.json` receipt consumed by this assertion. Missing `export`/`valid` fields therefore fail the test; this does not establish invalid exported JSON. The native workflow already uses this observer. Its addition around only this journey passed a local filesystem smoke check without modifying the exported file.
- The regression evidence report also failed because launch samples were not projected, despite the warm-launch UI method passing. The reporter now retains bounded Apple application-launch duration variants for the selected launch test and preserves explicit units; exact variant interpretation still needs the native output.
- The 28 isolated setup/reporting Python checks and the observer filesystem smoke check passed locally. No native pass is claimed for these final CI corrections.
- Next run is a focused check of startup, two performance methods and selective backup. Full feature evidence above is reused only while every other tracked input matches the compiled source. Any other app/UI-test/input change returns push runs to the complete workflow. No production app code changes in this recheck.
- Prepared Rust combined-link experiment remains local and unrun natively; eight portable probe checks and exact-project patch verification passed. It does not integrate Rust into the app.

Three tab-journey clock samples were 11.1532, 11.8146 and 11.0026 seconds (mean 11.3235 s), including XCTest waits; app CPU mean was 3.6472 s. Absolute memory samples averaged 121,570.9 kB and peak samples 122,488.4 kB. These are three validation-host trials, not single-tab latency, an established performance delta or physical battery evidence. Actual launch metric samples remain unverified.

The latest matched 31-trial checkpoint medians were 145.333 → 72.792 µs at 2,000 points and 5,825.375 → 2,910.625 µs at 80,000 points. Prepared filtering won all 31 pairs: median batch-derived per-filter average for 1,000 rows was 5.684 → 4.290 ms, with median paired reduction 24.5%. Earlier run measurements are retained below.

## Latest matched Release measurements

Measured in run `46933355505`, with 31 paired trials:

| Local work | Previous | Candidate | Scope |
| --- | ---: | ---: | --- |
| Checkpoint validation, 2,000 points, p50 | 167.292 µs | 79.625 µs | Same process, same fixture |
| Checkpoint validation, 80,000 points, p50 | 17,436.583 µs | 5,737.708 µs | Same process, same fixture |
| Saved-name filtering, 1,000 rows | 9.657 ms | 7.114 ms | Median batch time divided by 3 complete filters |

Prepared filtering was faster in all 31 pairs; median paired reduction was 27.1%. Each query sample contains three complete filters, so the table reports a batch-derived per-filter average, not individual-interaction p95. Absolute timings vary across runners/runs. These measurements do not establish app launch, tab-rendering or battery improvements.

## Validation needed for this change

- [x] Complete portable tests, identity/appearance checks and Release production app/extension compilation.
- [x] Compile the Release simulator app and tests and boot a disposable iPhone 17.
- [x] Complete bounded simulator setup.
- [ ] Complete all selected UI checks: 10/11 passed in run 46935428354; selective backup needs recheck with its receipt observer.
- [x] Verify native Back and drill-down preservation with phase evidence: passed in run 46933355505.
- [x] Verify actual deferred file loading leaves Map/Library/Settings usable, blocks premature writes, preserves original file bytes and widget IDs, then displays the existing route.
- [x] Run cache/cancellation, marker action, saved-pin address, unreadable-file export and performance journeys.
- [ ] Complete selective backup/import/relaunch with its existing observer.
- [ ] Retain actual launch and tab metric samples, and matched checkpoint/search benchmark values. The removed naming experiment and its same-latitude regression remain documented above. Query timing now uses 31 paired trials to reduce sensitivity to runner noise.
- [ ] Inspect failures before changing behavior or selecting focused reruns. Do not replace failures with skips.
- [ ] Update this document with the exact tested revision, run, counts, measurements and remaining limits.

## Decisions and remaining work

- Optimize measured work controlled by Elsepin. Cached computation can be below one millisecond; MapKit provider latency, system rendering and end-to-end interactions are separate measurements.
- Do not broadly replace observable state, add persistent caches, or rewrite geometry in Rust without an attributable measured gain and correctness coverage.
- Rust feasibility still requires production static-library compatibility/linking, ownership and cancellation checks, licensing review, and device measurements before integration. Passing standalone benchmarks is not an app rewrite.
- Rust link inventory: production `project.yml` links `Vendor/idevice/libidevice_ffi.a`, a device-only ARM64 archive. Its blob `1ff0cf88fcd35ae2feee3882982c10015414b946` matches the original Locus snapshot; embedded compiler metadata identifies Rust 1.97.1 and panic-abort objects. The geometry experiment uses pinned Rust 1.100.0 and unwind. The vendored idevice source revision, Cargo resolution/features and original build flags are not pinned by tracked metadata.
- Next Rust experiment: keep both existing archives in a throwaway unsigned Release `Locus` build for generic iOS, force a reference to `_ep_index_create`, and inspect the link map and panic/personality symbols. The validation simulator excludes production idevice and cannot prove this combination. No combined link test or app integration has run; a passing link would still not prove runtime ownership, cancellation or device performance.
- In-app local developer tunnel/VPN remains a feasibility task. It requires a supported networking design, entitlements/signing and extension lifecycle proof; it is not implemented.
- Physical iPhone acceptance remains open: pairing, holding/travelling, Pause/Resume/Stop and verified return to real location, connectivity changes, real Files providers, signing/installation and energy measurements.
- Simulator and source evidence cannot prove physical battery savings, real pairing, or provider account behavior.

## Continuation procedure

1. Inspect current branch/head and pending edits before making changes.
2. Read the most recent workflow conclusion and this file; distinguish implemented, compiled, UI-tested and device-tested work.
3. Continue from the newest verified source; preserve failed-run evidence and unrelated improvements.
4. Keep the workflow selection focused after the first combined run. Record exact revisions and results here.
