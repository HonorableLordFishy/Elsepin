# Elsepin project status

Updated: 2 December 2026. This file is the technical continuation checkpoint.
Read this file, `AGENTS.md`, and `docs/CURRENT-WORK.md` before changing code.
Preserve historical evidence; update this file after each meaningful change or test result.

## Current source and boundaries

- Repository: [HonorableLordFishy/Elsepin](https://github.com/HonorableLordFishy/Elsepin).
- Responsiveness work starts from exact revision `80c7085050d7b86db98cfd96a67f1be09e7f42cf` on `codex/performance-prep-107`. The integration branch is `codex/responsiveness-107`.
- Build configuration remains 107. No new IPA, signing, release, or publication of official downloads is part of this work.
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

[Run 46930795966](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46930795966) tests exact candidate `2e05b115cc07c909104822a39f6e9dea47bc99d9`. Its 745 Swift and 38 Python checks, identity/appearance checks, Release production app/extension compilation, Release simulator compilation and simulator boot passed. The installation/privacy setup step hit its four-minute outer timeout before UI tests started. Its old output did not distinguish the two setup commands. A bounded setup helper with explicit phases and one timeout-only disposable-device recovery is being prepared; ordinary nonzero setup errors remain failures. The removed naming experiment also removes its four now-unused helper tests; no existing baseline test or selected UI assertion was dropped.

The earlier comment-only revision `8d62df6` also ran as [46929961717](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46929961717). It confirmed the same compile error and naming regression. Checkpoint median reductions remained roughly one half; text-filter timings were noisier. Do not present the first run's text-filter percentage as a universal or end-to-end speedup.

## Active simulator rerun

[Run 46933355505](https://github.com/HonorableLordFishy/Elsepin/actions/runs/46933355505), revision `eb150cedb9d94878cb697c9dfbbbfe280a1de663`, includes the bounded setup helper and 31-trial query measurements. Production app sources match `2e05b1` exactly. Portable checks and production compilation have passed again; simulator compilation/setup and UI checks are pending.

The 24 new setup/reporting Python tests also passed locally in an isolated copy of the exact `eb150ced` files. This tests recovery decisions and diagnostic handling, not actual simulator recovery.

## Validation needed for this change

- [x] Complete portable tests, identity/appearance checks and Release production app/extension compilation.
- [x] Compile the Release simulator app and tests and boot a disposable iPhone 17.
- [ ] Complete bounded simulator setup and run the selected UI checks.
- [ ] Resolve the native tab preservation timeout with phase evidence; preserve native Back and drill-down state.
- [ ] Verify actual deferred file loading leaves Map/Library/Settings usable, blocks premature writes, preserves original file bytes and widget IDs, then displays the existing route.
- [ ] Run cache/cancellation, marker action, saved-pin address, settings backup/selective import, unreadable-file export and performance journeys.
- [ ] Retain actual launch and tab metric samples, and matched checkpoint/search benchmark values. The removed naming experiment and its same-latitude regression remain documented above. Query timing now uses 31 paired trials to reduce sensitivity to runner noise.
- [ ] Inspect failures before changing behavior or selecting focused reruns. Do not replace failures with skips.
- [ ] Update this document with the exact tested revision, run, counts, measurements and remaining limits.

## Decisions and remaining work

- Optimize measured work controlled by Elsepin. Cached computation can be below one millisecond; MapKit provider latency, system rendering and end-to-end interactions are separate measurements.
- Do not broadly replace observable state, add persistent caches, or rewrite geometry in Rust without an attributable measured gain and correctness coverage.
- Rust feasibility still requires production static-library compatibility/linking, ownership and cancellation checks, licensing review, and device measurements before integration. Passing standalone benchmarks is not an app rewrite.
- In-app local developer tunnel/VPN remains a feasibility task. It requires a supported networking design, entitlements/signing and extension lifecycle proof; it is not implemented.
- Physical iPhone acceptance remains open: pairing, holding/travelling, Pause/Resume/Stop and verified return to real location, connectivity changes, real Files providers, signing/installation and energy measurements.
- Simulator and source evidence cannot prove physical battery savings, real pairing, or provider account behavior.

## Continuation procedure

1. Inspect current branch/head and pending edits before making changes.
2. Read the most recent workflow conclusion and this file; distinguish implemented, compiled, UI-tested and device-tested work.
3. Continue from the newest verified source; preserve failed-run evidence and unrelated improvements.
4. Keep the workflow selection focused after the first combined run. Record exact revisions and results here.
