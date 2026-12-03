# Current work

Updated 3 December 2026. PROJECT_STATUS.md is the authoritative checkpoint.

Rust source b26d359959ce7f2adda74527772d6568a53241ad passed native run 47190522031:
production app/extension, 747 Swift, 127 Python, 7 Rust unit checks, host and simulator
adapter verification, and all 16 UI checks with no failures/skips. The actual moving
route test verifies shared Rust index reuse and queries. Measurements are recorded
in docs/RUST-APP-VERIFICATION-107.md. Keep this exact source pinned for packaging.

The Windows workspace reconnected. All four worktrees were fast-forwarded, the existing
receiver key matches its committed public counterpart, and all 18 delivery checks
passed again locally. Keep the private key local and ignored.

Encrypted package run 47231181809 is active on codex/build107-encrypted-delivery at
895f9f0174e13f3ff2739da09fdc703c0f6dd7ca. Exact-source verification and encryption checks
passed; app/extension compilation is running. No IPA delivery is complete yet.
After success, retain trusted IPA size/hash, run/head and exact ciphertext artifact
ID/digest; download, verify, decrypt locally, verify both bundle identities/builds
and embedded helper bytes, then commit the exact verified receipt for bounded
artifact deletion and confirm absence. Never upload the raw IPA publicly.

Version/build 2.6.1 (107) has never been packaged as of this checkpoint. Preserve
previous packages until replacement is verified. No paid runner or public release.
The optional Intel comparison failed during XCTest startup (exit 65, no named
assertion); its portable/Rust/build checks passed. Do not chase unchanged diagnostic
runs. Physical-phone battery/heat, pairing and session acceptance remain unmeasured;
built-in VPN is unimplemented.
