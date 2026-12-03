# Current work

Updated 3 December 2026. PROJECT_STATUS.md is the authoritative continuation checkpoint.

Rust app source and tests are published. ARM candidate b26d3599 is running 47190522031;
Intel comparison 88523db4 is running 47191427020, with identical app/test code. ARM host and iOS simulator
Rust adapter verification, both production builds, startup and large text have passed;
marker and remaining UI results are pending.
Initial production app+extension compile with live Rust exports passed at 2467dac2.
Swift baseline ffe9fbfa finished 14/16; moving picker return and route swipe failed.
Do not attribute both failures solely to AX latency or assume the new observer fixes them.

The Windows execution workspace disconnected. Source/handoffs are safe on GitHub and
remote tests continue, but the delivery private key is local/ignored on that workspace.
The user has been asked to reconnect. No IPA/artifact exists. Preserve the existing key.
Delivery consent covers encrypted pickup with deletion afterward, never raw public IPA.
Controls on codex/delivery-closeout-107 still require final Rust source/run bindings.
Version/build 2.6.1 (107) has never been packaged. No paid billing or public release.

Continue tests, inspect concrete failures, update handoffs, then finish verified delivery.
Physical-device/battery and built-in VPN limits remain; do not call the whole app accepted.
