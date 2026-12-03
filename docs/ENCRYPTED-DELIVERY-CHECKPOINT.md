# Encrypted delivery checkpoint

3 December 2026. Receiver workspace is reconnected. Existing private/public recipient
keys match, and all 18 delivery tests passed again locally. Private key remains local
and ignored. Do not upload, print or rotate it.

Activation packages exact Rust source b26d359959ce7f2adda74527772d6568a53241ad,
verified by successful native run 47190522031 (production app/extension, 747 Swift,
127 Python, 7 Rust and all 16 UI tests, plus host/simulator adapter verification).
The workflow independently requires that exact successful source and both jobs.

Only authenticated encrypted bytes may be uploaded temporarily. After the packaging
run passes, retain its run/head, artifact ID/digest and trusted IPA size/SHA-256.
Download and verify the ciphertext artifact, decrypt with the existing receiver key,
verify IPA hash/size, both bundle identities/builds and embedded helper bytes, then
commit the exact verified receipt to delete the one ciphertext artifact and verify
absence. Do not create a receipt before these checks pass.

Build 2.6.1 (107) has no package as of activation. Preserve earlier packages until
the replacement is complete. No raw IPA public upload, paid runner or public release
is authorized. The owner already approved encrypted pickup with deletion afterward.

The authoritative app handoff is PROJECT_STATUS.md on codex/closeout-107 or
codex/rust-app-107. Older app notes inherited by this delivery branch are historical.
