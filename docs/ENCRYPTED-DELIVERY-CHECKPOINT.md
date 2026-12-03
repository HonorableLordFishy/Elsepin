# Encrypted delivery checkpoint

3 December 2026. This is an inactive preparation branch; no IPA has been built.

Controls 83fb103b bind to Rust app source b26d359959ce7f2adda74527772d6568a53241ad,
branch codex/rust-app-107, and native run 47190522031. That run completed successfully:
both required jobs passed, including 747 Swift / 127 Python / 7 Rust tests, host and
simulator adapter checks, and all 16 UI cases. Do not bypass its exact-source gate.

All 18 dummy-data encryption/receipt/deletion checks passed in run 47195832009,
job 144573536673. The package build verifies all three live Rust exports before
encryption. Later documentation-only commits do not change the pinned app source.

The Windows execution workspace disconnected. The existing private receiver key remains
local and ignored in the delivery worktree. Never upload, print, replace or rotate it.
The public key is unchanged. The user has already been asked to reconnect; do not infer
an answer. Source and controls are preserved on GitHub.

Native verification is complete. Activate codex/build107-encrypted-delivery only when
the receiver workspace can download/decrypt/verify. The workflow triggers on a reviewed
public-key or build-workflow change on that active branch. Never upload the raw IPA;
only authenticated ciphertext is eligible. Verify the artifact digest, decrypt with
the existing key, verify IPA byte count/SHA-256, app and extension versions/IDs and
embedded helper bytes, then commit the exact verified receipt to delete the one
ciphertext artifact and verify absence.

Consent covers temporary encrypted pickup with deletion afterward. It does not authorize
raw IPA GitHub/Filebin upload, paid runners, a public release or key disclosure.
Build 2.6.1 (107) still has no package. If source changes, update all control/test
bindings and exact native verification before activation.

The verified app and current handoff are also on codex/closeout-107.
Read PROJECT_STATUS.md there or on codex/rust-app-107; older app notes inherited by
this delivery-only branch are historical. On reconnection, cleanly fast-forward local
worktrees while preserving the ignored private key and other local work.
