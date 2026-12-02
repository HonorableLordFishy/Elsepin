# Rust route-index benchmark results

## iOS-target and simulator verification

Run: https://github.com/HonorableLordFishy/Elsepin/actions/runs/46831031138
Source: `d5873955d1a65d0cef2eb3cb23ec8b98c03682a6`
Platform: Apple M1 virtual Mac, Xcode 27.1, Swift 6.4, Rust 1.100.0; iPhone 17 simulator with iOS 27.2.

The run passed:
- Rust formatting, seven unit/ABI tests, and Clippy.
- 7,115 Swift/Rust agreement checks on the host and another 7,115 inside iOS Simulator.
- Release Rust builds for ARM64 iOS devices and ARM64 iOS Simulator.
- The Swift caller linked to the simulator Rust library and executed successfully.
- All exhaustive-reference benchmark checks, with zero reported metre error.

This is a command-line geometry benchmark inside the simulator, not production app integration or a physical iPhone measurement. Device-target compilation is not a signed device execution test.

### Simulator construction

Medians of the three fresh-process trial medians, in milliseconds. Timing includes Swift input packing, Rust-owned storage construction, and the real C ABI boundary.

| Fixture | Swift | Rust | Swift / Rust |
| --- | ---: | ---: | ---: |
| Rolling 2,000 points | 0.39 | 0.13 | 3.00x |
| Rolling 80,000 points | 9.45 | 4.41 | 2.14x |
| Hairpins 80,000 points | 40.81 | 8.13 | 5.02x |
| Scattered 16,000 points | 11.33 | 2.23 | 5.08x |

Scattered-route 128-query batches: 9.49 ms Swift, 6.00 ms Rust. Median of the three off-route p95 measurements: 128.79 microseconds Swift, 64.12 microseconds Rust. This is not a pooled percentile. Each nearest-point query makes its own C ABI call.

The ordinary 2,000-point route's off-route p95 was 1.67 microseconds Swift versus 1.75 microseconds Rust; not every metric improved. The worst recorded scattered query in this simulator run was 1.875 ms Swift and 1.212 ms Rust. Neither backend establishes a universal sub-millisecond guarantee.

### Repeated host comparison

The second host run independently retained the construction gains: rolling 80,000 points 5.11 to 2.26 ms; hairpins 80,000 points 20.76 to 4.04 ms; scattered 16,000 points 7.66 to 1.89 ms. Scattered 128-query batches fell from 8.03 to 3.89 ms.

Both host runs used about 27.0 MB peak process RSS for Swift and 31.3 MB for Rust. The standalone executable sizes were again 142,200 bytes for Swift-only and 1,606,024 bytes for the combined benchmark. These are host process/binary measurements, not app RAM or IPA size measurements.

Raw per-trial values from this run are saved in [measurements.json](measurements.json). The first run remains below for comparison, including its unresolved tail outlier.

### Decision and integration gates

The geometry core is a credible Rust candidate: construction gains survived the Swift boundary on both the host and simulator. Keep it experimental until app-level evidence is available.

Before adopting it:
1. Link it in the actual app alongside the existing idevice Rust library; validate the combined runtime and symbol handling rather than assuming two Rust archives compose safely.
2. Preserve route cache ownership, background construction, cancellation, tie/window/date-line semantics, and existing Swift fallback behavior.
3. Measure end-to-end route readiness, main-thread adoption, app memory and packaged size. Kernel timings do not establish launch, search-provider, or map-rendering latency.
4. Run the affected route/UI regressions and signed physical-device checks. Investigate query tails and repeat representative workloads after simulator startup settles.
5. Compare any remaining algorithm/layout opportunity in Swift before accepting the maintenance cost of the additional boundary.

No production app source imports this benchmark. No release or IPA was published.

---

## First host comparison

Run: https://github.com/HonorableLordFishy/Elsepin/actions/runs/46830232875
Source: a9c9bd85b1c6819140d98c16c0174c2db5b4476b
Platform: Apple M1 virtual Mac, Xcode 27.1, Swift 6.4, Rust 1.100.0.

Seven Rust tests, Clippy, and 7,115 scalar Swift/Rust agreement checks passed. The exhaustive benchmark reported zero metre error. This is host evidence, not iPhone evidence.

Values below are medians of the three fresh-process trial medians. Construction includes Swift input packing and Rust ownership transfer.

| Fixture | Swift build ms | Rust build ms |
| --- | ---: | ---: |
| Rolling 2,000 points | 0.12 | 0.04 |
| Rolling 80,000 points | 4.89 | 2.26 |
| Hairpins 80,000 points | 25.00 | 5.75 |
| Scattered 16,000 points | 7.98 | 1.85 |

Scattered 128-query batches: Swift 10.01 ms, Rust 5.33 ms. Median reported off-route p95: Swift 133.00 microseconds, Rust 47.83 microseconds. This is a median of trial p95 values, not a pooled percentile.

Do not claim a sub-millisecond worst-case guarantee: one Rust trial recorded a 21.043 ms query. Scheduler interruption is a possibility, not an established explanation.

Peak process memory was about 27.0 MB for the Swift backend and 31.3 MB for Rust. The standalone executable grew from 142,200 to 1,606,024 bytes; this is not a measured app/IPA size change. The Rust static archive was 19,100,848 bytes.

Decision: the construction and scattered-query gains justify testing the iOS targets and simulator. No production integration or end-to-end app launch improvement is established. Investigate the tail outlier, memory cost, and whether comparable changes in Swift can recover part of the benefit.

