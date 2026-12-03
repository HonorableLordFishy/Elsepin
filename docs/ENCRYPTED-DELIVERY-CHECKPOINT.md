# Encrypted delivery checkpoint

3 December 2026. This is an inactive preparation branch; no IPA is being built.

The controls now bind to Rust application source b26d359959ce7f2adda74527772d6568a53241ad, branch codex/rust-app-107,
and native run 47190522031. That run is still pending, so the package workflow's
exact-source/two-job gate must not be bypassed. A separate Ubuntu workflow checks
the 18 dummy-data encryption/receipt/deletion tests after this binding change.
The package build additionally verifies all three live Rust exports before encryption.

The Windows execution workspace disconnected. The existing private receiver key is
local/ignored in the delivery worktree (.build/build107-private.pem); do not upload,
print, replace or rotate it. The public key is unchanged. Ask for workspace reconnection
only if still missing; the user has already been asked. Source and controls are on GitHub.

Activate codex/build107-encrypted-delivery only after native success and readiness to
receive/decrypt/verify. The workflow triggers on a reviewed public-key or build-workflow
change on that active branch. It never uploads the raw IPA; only authenticated ciphertext
is eligible. After receiving, verify the artifact digest, decrypt with the existing key,
verify IPA byte count/SHA-256, bundle version/build/IDs and embedded helper bytes, then
commit the exact verified receipt to delete its one ciphertext artifact and verify absence.

User consent covers encrypted temporary pickup with deletion afterward. It does not
authorize raw IPA GitHub/Filebin upload, paid runners, a public release or key disclosure.
Build 2.6.1 (107) still has no package. If source changes, update all control/test bindings
and exact native gate before activation. The main handoff is PROJECT_STATUS.md on
codex/rust-app-107, not older app notes inherited by this delivery-only branch.
