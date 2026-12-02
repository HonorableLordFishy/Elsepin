# First host comparison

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
