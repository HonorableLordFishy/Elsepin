# Experimental Rust route-index comparison

This directory is a benchmark-only experiment. The app and its Swift package do not import it. No production Rust replacement is implied.

The Rust core mirrors the Swift candidate at 2c69bd9d844cacd0b4217a76a82708099552d1b7: block/scatter selection, stable spatial partitioning, eight-segment leaves, contiguous segment storage, cached child bounds, strict ties, inclusive distance windows, and date-line world copies. Original segment identifiers must match.

The Swift owner packs cached projection/cumulative data, lends the buffer only during construction, owns the returned handle, makes one actual C ABI call per nearest-point query, and frees the handle exactly once. Construction timing includes packing and copying. Queries do not use a batched shortcut.

Validation order:
1. Rust unit/ABI tests and Clippy.
2. Compile the real Swift caller and compare seven fixture families against the Swift implementation.
3. Run the existing exhaustive-reference benchmark through both backends.
4. Alternate backend order in three fresh-process trials, recording compiler versions, architecture, construction time, individual query tails, process memory and linked executable size.

The driver is temporarily concatenated with RouteGeometry.swift to access cached fileprivate projectedY without changing a production API. Input packing and ownership transfer still count. Ordinary Swift uses the same backend dispatch wrapper as Rust. The separately compiled Swift-only executable supplies a binary-size comparison.

A host Mac result does not establish iPhone performance. Before any production integration, a repeatable benefit must survive the Swift bridge and a Release simulator/device comparison. Separately measure worker construction, scheduling/await delay, and main-thread adoption. The prior cold-load harness included scheduling and cannot be interpreted as pure geometry time.

Decision rule: prefer the existing Swift implementation unless the experiment produces a repeatable, useful end-to-end improvement beyond noise, without material ordinary-route, correctness, memory or package-size regressions. Investigate any gain that could instead be achieved through the same layout/algorithm in Swift.

The C header defines supported inputs and caller obligations. Invalid/dangling pointers cannot be made safe by defensive checks. Unwinding panics are contained; allocation aborts are not recoverable. No concurrent destruction is allowed.

Sources consulted:
- https://doc.rust-lang.org/stable/rustc/platform-support/apple-ios.html
- https://doc.rust-lang.org/stable/nomicon/ffi.html
- https://github.com/full-stack-skills/rust-skills/tree/main/skills/rust-unsafe-ffi
- https://mozilla.github.io/uniffi-rs/latest/swift/overview.html

No external skill scripts or new app runtime dependencies were installed.

The workflow also builds both ARM64 iOS targets, links the Swift caller to the simulator library, and repeats correctness checks and three alternating measurement trials inside iPhone 17 Simulator. See [RESULTS.md](RESULTS.md) for verified results and the remaining app-integration gates.
