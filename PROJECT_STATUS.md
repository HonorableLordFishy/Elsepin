# Elsepin project status

Updated: 3 December 2026. Read this first, then AGENTS.md and docs/CURRENT-WORK.md.
This file is the current handoff. Earlier investigation checkpoints remain in Git history.

## Active Rust integration checkpoint

The user explicitly requested the new Rust geometry code inside the app. Active local
branch is `codex/rust-app-107`, based on `b2266a0d`. Production bridge and build wiring
are written but **not compiled or verified yet**. Do not call this shipped or working.
`Shared/RouteGeometry.swift` now selects an owned immutable Rust index with explicit
result handling and Swift fallback. Existing detached route cache/cancellation stays
in place. The Rust source is copied from benchmark d5873955 into `Vendor/RouteIndex`.
Host/simulator verifier, portable regressions, workflow integration and the actual
shared route-cache assertion are written. All 127 local Python checks, identity and
appearance checks pass. Generator configuration and unchanged Rust provenance checks
pass. Native compilation, runtime verification and packaging remain.

The Swift baseline run 47182390553 passed production compilation, simulator setup,
startup and the previously failing large-text check. The marker batch failed again; its completed job log is not available yet. Other UI
batches continue so their independent evidence is preserved.
It does **not** qualify Rust delivery. Rebind encrypted delivery controls to the final
Rust source and successful native run before packaging; current ffe9fbfa binding is stale
for the expanded request. Private receiver key remains local/ignored in delivery worktree.

Next: publish the reviewed Rust candidate; require portable, Rust, native parity, both app builds and all 16 UI methods.
Update this checkpoint at each result. Build 107 still has no IPA.

## Previous closeout checkpoint

- User request: finish the app fixes, tests and speed/efficiency work, deliver a new IPA, explain why Rust remains experimental, and save handoffs throughout the work. Do not stop at a plan or lose progress between chats.
- Active continuation branch: `codex/closeout-107`, based on `a0ff1aca9331c538d71f0b892f351ce502e1b0b4` from `codex/ios26-functional-107`. The older integration ref `codex/responsiveness-107` was behind; preserve it until final verification/integration.
- Version/build: **2.6.1 (107)**, never packaged. Keep this candidate number until a package exists; every later packaged code revision needs a larger number.
- Latest completed validation: [47167751662](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47167751662), source `a0ff1aca`, production job `144472401011`, simulator job `144472401426`. Production app + Live Activity compile passed; **745 Swift and 127 Python checks passed; all 15 original UI methods passed**, zero skips. The newly added 16th large-text Map options method failed at line 1246, expecting menu interaction but finding a segmented control. This run was on standard Apple Silicon macOS 15, Xcode 26.3 / iOS 26.2; it does not establish iOS 27 simulator acceptance.
- Current candidate fix: MapOptionsMenu reads the effective Dynamic Type environment and passes it explicitly to its sheet, matching the existing directions-sheet presentation. Both previously passing marker-isolation changes from 07b2857/89f4bdf are preserved. Native confirmation is pending; do not call the large-text defect fixed yet.
- Full 16-method workflow now runs the large-text case immediately after startup so its result arrives earlier. All original assertions, cases, time limits and no-probe acceptance remain unchanged. Local 127 Python checks, identity/appearance and whitespace checks pass. A new native run is the next action after publication.
- Current native run: [47182390553](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47182390553), exact source `ffe9fbfab950dbae2ea4164fcaac3294c9099984`. Production app + Live Activity compilation passed. Simulator compilation is running; the portable regression stage passed. No new UI result yet. Production job `144524935563`; simulator job `144524935878`.
- The user explicitly approved pushing the reviewed source/workflow/handoff to this public repository and running tests. The four uploaded files were compared with local bytes and matched.
- No IPA exists for this candidate, no release was published, and no paid runner/billing change was made.

## Implemented product work to preserve

1. Background saved-route loading, explicit loading/error/retry states, guarded pre-load/stale-workspace writes, and stable route/widget identities.
2. Reused route geometry/checkpoint validation/search tokens and filtered lists; batched widget persistence with no-change suppression.
3. Setup monitoring stops in background; obsolete automatic network work is invalidated, while manual checks and session lifetimes remain supported.
4. Prior saved-path restoration, directions, Settings search, native navigation/Back, pairing and Live Activity improvements.
5. Map options isolates usage selection and sheet construction from unrelated moving-route updates; presentation and map-style snapshots remain in equality.
6. Stop and manual confirmation remain available. Do not weaken movement, backup, recovery, isolation or privacy semantics for speed.

## Verification ledger

| Evidence | Result and scope |
| --- | --- |
| 47167751662 / a0ff1aca | 745 Swift / 127 Python; fresh production and simulator compilation; all 15 original UI methods passed. New large-text method failed. |
| 46960660596 / 9e19d055, helpers pinned to a90 | CloudFindMy 107/107; Companion 20 passed, Windows-only case skipped; embedded helper archive integrity passed. |
| 46961898704 / 3aee94e1 | Windows Companion 20 passed including account encryption, POSIX-only case skipped. Together both platforms cover all 21 cases. |
| 46958394363 / 383eef8f | Disposable unsigned ARM64 Release link of production a90 + Rust geometry d5873955 passed; all three geometry exports and live symbols from both archives. Not runtime app integration. |
| 46831031138 / d5873955 | Rust benchmark: 7,115 Swift/Rust agreements each on host and iOS 27.2 Simulator; 7 Rust tests and Clippy passed. |

Raw logs/screenshots/xcresults stay on disposable runners. Public workflow output is bounded synthetic evidence. Do not upload raw IPA or private data.
Windows has no local Swift/Xcode. Use the environment-provided Python runtime and Git. Native compilation and UI verification use the configured GitHub Mac workflows.

## Performance and Rust

- Measured Swift checkpoint work at 80,000 points: 6.272 ms to 3.131 ms. Saved-name filtering improved 24.5% in paired measurements. These are computation results, not measured startup/battery gains.
- Rust geometry is on `codex/rust-index-benchmark-107`; combined-link probe on `codex/rust-link-probe-107`. It passed linking, so the probe README's older pending wording is superseded.
- Rust standalone simulator construction: 80k rolling 9.45 to 4.41 ms; 80k hairpins 40.81 to 8.13 ms. Ordinary off-route query p95 regressed 1.67 to 1.75 microseconds. The host probe also observed a larger binary and process RSS. Do not promise universal speedups.
- Before the active integration above, production Swift callers did not use the new Rust index. The benchmark bridge traps on construction/errors and merges invalid queries with genuine no-match. Integration needs explicit result handling, Swift fallback for unsupported inputs, a lifetime-owned immutable handle, and preservation of the shared detached route cache, cancellation and route identity checks.
- Active integration preserves MapKit screen refinement, widgets and Live Activities. The new production wrapper replaces the trapping benchmark bridge and runs paired adapter measurements on the separate branch. Signed-device acceptance remains outstanding.
- The existing idevice dependency is itself a prebuilt Rust library, with MIT notice and SHA-256 `05e6f58f082ee9f866a60763debe9b016e003005d424ac227b8d459686a2b575`. Its exact upstream revision/build recipe remains undocumented. This is a reproducibility gap, not a demonstrated license violation.
- Physical battery/heat measurements are unavailable. Source improvements and simulator checks do not prove battery savings.

## Delivery and product limits

- User previously required private delivery and no raw IPA on GitHub/Filebin. Direct mailbox/relay failed in the prior session. Prepared inactive branch `codex/encrypted-delivery-prep-107` contains encrypted-only temporary artifact pickup and 18 passing Node checks; its source binding/key must be reviewed/updated for this candidate before use.
- On 3 December the user explicitly approved **encrypted GitHub pickup and deletion afterward**. Raw IPA uploads remain prohibited. The receiver controls now bind to ffe9fbfa; all 18 delivery tests pass locally. Prepared controls are saved at `a2bb6ca1c018835ba1d36af967f0841d18fcd431` on inactive `codex/delivery-closeout-107`, with a prerequisite gate for successful run 47182390553 and both required jobs. A fresh RSA recipient keypair is prepared; only the public key is eligible for upload. Private key is local/ignored. Start packaging only after the pinned native run passes; verify/decrypt the received IPA and delete its exact ciphertext artifact.
- Existing build-ipa.yml uploads raw IPA: do not run it for this private delivery request. Preserve prior packages until replacement is complete and verified. The current sandbox cannot write to the previously requested desktop destination. A permitted deliverable location or user move may be necessary.
- Packaging uses ad-hoc placeholders; SideStore must sign for the physical device. Do not claim installation/signing acceptance.
- Built-in developer VPN is unimplemented: see docs/BUILT-IN-TUNNEL.md. Entitlement/provisioning support and a signed-device prototype remain required. Current external LocalDevVPN path stays available. Do not promise that force-quitting preserves session execution.
- Physical iPhone acceptance: installation, pairing, held/travelling sessions, Pause/Resume/Stop and real-location restoration, connectivity changes, real Files providers, energy/thermal comparison.

## Next actions

1. Native run 47182390553 is running; production compilation passed. Local 127 Python/identity/appearance/whitespace checks and remote file comparison passed.
2. Observe large-text first, then all 15 original cases and production build. Fix demonstrated failures without dropping coverage. Update this file with exact commit/run/results immediately.
3. Delivery consent is granted. Complete the prepared encrypted delivery branch with the final verified source binding; package, verify/decrypt, then delete the exact ciphertext artifact. Keep the local private key out of Git and tool output.
4. Record delivery result and remaining physical-device/Rust/VPN boundaries candidly. Sync handoff after each meaningful result and before any pause.
