# Rust device link probe

The workflow checks out production app and extension source at `a90f248c6043846979ba6a338c5236d847643468`. It uses the original `project.yml`, vendored idevice archive, and notices from that source, then appends one library search path and the device-only link flags to the disposable project definition. Live `_idevice_error_free` and three live `ep_index_*` C ABI exports must resolve to members of their respective archives in the ARM64 app link map.

The geometry archive builds from `d5873955d1a65d0cef2eb3cb23ec8b98c03682a6` with the crate's locked dependencies, Rust `1.100.0`, release unwind profile, and the iOS 18.0 deployment target. The workflow runs an unsigned Release build of the production `Locus` scheme for generic iOS. Logs and maps stay on the runner. The job reports fixed status labels and counts of live symbols contributed by each archive. On an app build failure it counts lines that mention duplicate symbols, undefined symbols, and recognized Rust panic symbols.

Only a push to `codex/rust-link-probe-107` that changes probe files triggers the workflow. Adding the probe to that branch and pushing it will start the native check. Local validation of the helper uses `node --test scripts/rust-link-probe/inspect.test.mjs`.

The native check is pending. A successful build would establish that the pinned archives linked in this configuration. It would leave runtime behavior, Swift integration, package size, and physical-device measurements unverified.
