# Current Rust app integration

Updated 3 December 2026. Read PROJECT_STATUS.md first. Active work is on
`codex/rust-app-107`, based on b2266a0d; bridge/build/test files are local and unverified.
The user's request now includes shipping the new geometry Rust in the real app, with
Swift fallback. Baseline run 47182390553 has passed large-text Map options; it is Swift
only. Final Rust native results must replace the delivery source/run gate before packaging.
No IPA has been made. Preserve the local receiver private key and never upload it.

# Current continuation - 3 December 2026

Read [PROJECT_STATUS.md](../PROJECT_STATUS.md) first for the current branch, exact
results, local checkout, remaining work and delivery restrictions. It is updated
after each meaningful result and supersedes older pending statements.

Active branch: `codex/closeout-107`, based on `a0ff1aca` from the newer
`codex/ios26-functional-107`. Run 47167751662 passed 745 Swift / 127 Python checks,
production app/extension and simulator builds, and all 15 original UI checks.
The new large-text Map options case failed. The candidate explicitly forwards
the current text size into that sheet and awaits native validation. All 16 cases
remain. Local 127 Python tests, identity/appearance and whitespace checks pass.
Native run 47182390553 is running at source ffe9fbfa. Production app and Live
Activity compilation passed; simulator compilation is running. The user approved this public
source/checkpoint push and temporary encrypted IPA pickup followed by deletion;
raw IPA uploads remain prohibited. All 18 encrypted-delivery tests pass locally.

Version/build 2.6.1 (107) is not packaged or delivered. Rust standalone benchmarks
and combined linking passed, but a production bridge and app/device measurements
are missing. Built-in VPN remains feasibility work. No battery gain is measured.
The user requests completion and durable handoffs throughout this continuation.

## Preserve earlier decisions

- UI/interaction constraints: [UI-POLISH.md](UI-POLISH.md).
- Storage/workspace isolation: [DEV-MODE.md](DEV-MODE.md) and [BACKUPS.md](BACKUPS.md).
- Energy evidence: [ENERGY-REVIEW.md](ENERGY-REVIEW.md).
- Tunnel feasibility: [BUILT-IN-TUNNEL.md](BUILT-IN-TUNNEL.md).
- Building and earlier delivery evidence: [BUILDING.md](BUILDING.md) and
  [BUILD-HISTORY.md](BUILD-HISTORY.md); current PROJECT_STATUS overrides old instructions.
- The complete earlier current-work history is preserved at
  [a0ff1aca](https://github.com/HonorableLordFishy/Elsepin/blob/a0ff1aca9331c538d71f0b892f351ce502e1b0b4/docs/CURRENT-WORK.md).
  Read relevant historical decisions before altering an existing feature.

## Handoff discipline

Keep implemented, compiled, simulator-tested, packaged, delivered and phone-tested
states distinct. Save exact source/run/result after each meaningful outcome;
record the next executable action. Commit and sync checkpoints so a replacement
chat can resume even if the local session is lost. Never store credentials in them.
