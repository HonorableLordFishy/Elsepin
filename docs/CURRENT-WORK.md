# Current work

## Build 108 checkpoint · 3 December 2026

Candidate branch `codex/build108-phone-feedback` starts at `e58154e`. The separate 107 IPA was rehashed locally and matches the recorded 66f56f9c…d6560 digest. Older dirty worktrees remain in place. Build 108 is a development candidate.

The first integrated source `7989811b35222eb8365e8de20a96237a37b47531` passed 131 Python checks, app/extension identity, icon and helper archive checks on Windows. [Native verification](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47242770806) is in progress. Do not package from this checkpoint.

All twelve original build 107 screenshots were reviewed. Stage `cf6472d` removed the standalone collapsed chevron row and tied the scale bar to the projected horizontal width. Its production compile passed in [run 47244902446](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47244902446). Stage `14cffcb` renamed the remaining Swift appearance symbols and files. [Mac generation 47245773209](https://github.com/HonorableLordFishy/Elsepin/actions/runs/47245773209) supplied the matching Xcode project. Stage `29f5252` added per-zoom CPU and memory readings to the paired simulator captures. The 131 Python checks, identity and appearance passed locally. Nine website checks passed locally and the symlink test requires a host that permits creating symlinks.

Main stages include explicit Stop and relaunch evidence (`6a1b167`), Drive 200 mph (`0fdbb34`, `9719d9b`), map controls and gestures (`220eed9`), route provenance and jumps (`0c8abb9`), pin favorites, labels and joystick rendering (`56c3e95`), target identity (`405a7af`) and signing/pairing checks (`7989811`). See the [17-part checklist](BUILD-108-CHECKLIST.md). The [transport report](BUILD108-TRANSPORT-SIGNING.md) explains FlareStore Basic and the outstanding signed-device/transport decision.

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
