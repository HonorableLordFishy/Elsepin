# Runner comparison checkpoint

3 December 2026: codex/rust-intel-107 compares the identical b26d3599 app/test source
on the free 14 GB Intel runner; only workflow and handoff differ. ARM run 47190522031
has passed Rust host adapter parity/ownership and is compiling simulator tests. Keep it
for ARM runtime evidence. Original Swift baseline finished 14/16, failing moving-picker
return and route-page swipe. Single-snapshot observation is not yet proven to fix either.
Read PROJECT_STATUS.md for exact sources/jobs and delivery restrictions. No IPA exists.

# Current work

Updated 3 December 2026. **PROJECT_STATUS.md is the detailed resumption checkpoint.**

Active branch codex/rust-app-107, app candidate 2467dac2ca44d6534003a6cc6bb2c358299ca87b.
Rust integration is written/published, not yet natively verified. Run 47187986259:
production 144545222917 passed with all three live Rust exports; simulator 144545223603
stopped before adapter compilation because rustfmt was missing. 747 Swift and 127 Python
checks passed. Explicit component installation is staged, together with single-snapshot
async marker observation retaining all behaviors and the original five-second limit. Existing 16 UI cases
remain; moving-route case additionally checks the real shared Rust cache. Host/simulator
adapter parity, ownership and paired timing checks are included. Local 127 Python,
identity, appearance, configuration and provenance checks pass. No local Swift/Xcode.

Swift baseline ffe9fbfa/run 47182390553 passed large-text Map options and production
compilation; marker batch failed again. Wait for complete job 144524935878 log to identify
the assertion. Do not treat that Swift run as Rust verification or package from it.

User approval persists for public source/test publication and encrypted temporary IPA
pickup with deletion afterward. Raw IPA public uploads, paid runners and publishing a
release are not authorized. Keep the ignored receiver private key local. Delivery controls
on codex/delivery-closeout-107/a2bb6ca1 still need the final Rust source/run binding.
Build 107 remains uncreated. App and extension versions are 2.6.1 (107).

Preserve earlier route loading/persistence/performance work, manual confirmation and Stop.
Physical phone, battery and built-in VPN acceptance remain separate unresolved limits.
Continue native verification, fix demonstrated issues, deliver verified IPA and record
exact source/run/deletion evidence. Update handoffs throughout.

Older detailed work history: git show a0ff1aca:docs/CURRENT-WORK.md.
