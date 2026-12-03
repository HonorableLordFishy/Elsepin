# Current work

Updated 3 December 2026. PROJECT_STATUS.md is the authoritative continuation checkpoint.

Rust is integrated into the production app. ARM source b26d3599 / run 47190522031
has passed production compilation, 747 Swift checks, 127 Python checks, Rust host AND
iOS simulator adapter verification, and 15/16 UI checks. All three marker journeys pass,
including the actual app's shared Rust cache assertion. The final selective backup case
is running. Fetch completed logs for exact adapter timing and final UI evidence.

Intel comparison 88523db4 / run 47191427020 has identical app/test code. Production,
portable/host checks and simulator compilation pass; bounded simulator setup recovery
is running. Swift-only baseline ffe9fbfa finished 14/16. Do not attribute the historical
picker/swipe failures solely to AX latency or infer a universal fix from one passing run.

The Windows execution workspace disconnected. Source/handoffs are safe on GitHub;
the delivery private key is local/ignored on that workspace. The user has already been
asked to reconnect. No IPA/artifact exists. Preserve the existing key.

Delivery controls 83fb103b on codex/delivery-closeout-107 bind to b26d3599 and native
run 47190522031. All 18 encryption/receipt/deletion checks passed in 47195832009.
Activate only after full native success and receiver access. Consent covers encrypted
pickup with deletion afterward, never raw public IPA. Version/build 2.6.1 (107) has
never been packaged. No paid billing or public release.

Continue tests, update handoffs, then finish verified delivery. Physical-device/battery
and built-in VPN limits remain; do not call the whole app accepted.
