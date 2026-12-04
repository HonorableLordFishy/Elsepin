# Current work

Updated 3 December 2026 (America/Los_Angeles). PROJECT_STATUS.md is authoritative.

**Elsepin 2.6.1 (107) is built and verified locally.** Rust is integrated in production.
Exact app source b26d359959ce7f2adda74527772d6568a53241ad passed native run 47190522031:
production app/extension, 747 Swift, 127 Python, 7 Rust tests, host/simulator adapter
checks and all 16 UI cases. The moving test verifies actual shared Rust index use.

Package run 47231181809 passed at controls 895f9f0174e13f3ff2739da09fdc703c0f6dd7ca.
Local ciphertext digest, authenticated decryption, IPA hash/size, both bundle
identities/builds and embedded helper checks passed. File Elsepin-2.6.1-build-107.ipa
is 20,331,691 bytes, SHA-256:
66f56f9c6b3f72e9b69e6549d7ca7cc06eab9b0e7a0d598bffaefa92c01d6560.

Cleanup run 47232341199 passed, deleting exact ciphertext artifact 15786542303 and
verifying absence. The artifact list is empty. No raw IPA/public release was uploaded.
The local deliverables folder has the verified IPA; exact paths and diagnostics are
in the private local checkpoint. Private chat upload failed without a success receipt;
no matching Library IPA was found. Do not falsely report a saved attachment or blindly retry.

Build 107 is now packaged: new packaged code requires 108 or higher in both targets.
The source and handoffs are on codex/closeout-107 and codex/rust-app-107.
The receiver key is local/ignored and must remain private. Earlier packages remain.

Physical iPhone signing/install, pairing, long sessions, location restoration and
battery/heat acceptance are outstanding. Built-in VPN is unimplemented; preserve
external LocalDevVPN. Intel comparison failed at XCTest startup without a named
assertion despite passing Rust/build checks; do not rerun unchanged diagnostics.
See docs/RUST-APP-VERIFICATION-107.md for measured performance and test scope.
