# Current work

Updated 3 December 2026. PROJECT_STATUS.md is the authoritative continuation checkpoint.

Rust is integrated into the production app. Exact source b26d359959ce7f2adda74527772d6568a53241ad
passed native run 47190522031: production app/extension, 747 Swift, 127 Python, 7 Rust
unit tests, host AND iOS simulator adapter checks, and all 16 UI checks (zero failures
or skips). The moving UI case verifies actual shared Rust index reuse and queries.
See docs/RUST-APP-VERIFICATION-107.md for counts and measured performance.

Intel comparison 88523db4 / run 47191427020 has identical app/test code. Production,
portable/host and simulator adapter checks passed; first XCTest launch failed with exit
65 and runner_or_process_failure, no named assertion, after bounded setup recovery.
The exact startup cause is unresolved. Later UI batches were skipped. This diagnostic
run is not the package source. The old
Swift-only baseline ffe9fbfa finished 14/16. Its historical root causes are not proven.

The verified app and handoff are also fast-forwarded to codex/closeout-107. Subsequent
branch commits only change docs; packaging stays pinned to the verified b26d3599.

The Windows execution workspace disconnected. All source/handoffs are safe on GitHub;
the existing private receiver key remains local/ignored in the delivery worktree.
The user was already asked to reconnect. No IPA/artifact exists. Preserve that key.

Delivery controls 83fb103b on codex/delivery-closeout-107 bind to verified source
b26d3599 and successful run 47190522031. All 18 encryption/receipt/deletion checks
passed in 47195832009. Activate only when receiver access returns. Consent covers
encrypted pickup with deletion afterward, never raw public IPA. Version/build
2.6.1 (107) has never been packaged. No paid billing or public release.

After reconnection, cleanly fast-forward local worktrees without deleting ignored keys;
build, receive/decrypt/verify, delete the exact ciphertext artifact, and deliver.
Physical-device battery/heat and built-in VPN remain unverified/unimplemented.
