# Elsepin route index

This is the app's immutable route geometry index, derived without algorithm
changes from the Elsepin benchmark at commit d5873955. It uses the repository's
MIT license; no external Rust dependencies are required. Rust 1.100.0 is pinned
in rust-toolchain.toml, and Cargo.lock is committed.

The Xcode prebuild phase calls scripts/build-route-index.sh to compile the requested
Apple architectures and link the archive into the app. It runs every build so an
architecture change cannot reuse stale slices; Cargo performs incremental work.
The Live Activity extension does not link this library. Rust/rustup must be installed.

Shared/RouteGeometry.swift owns each handle until its final retained reader exits.
Supported routes default to Rust. Construction failure or more than 100,000 cleaned
vertices uses the original Swift index. Query errors use an allocation-free Swift
scan; a valid no-match remains nil. Both paths reject nonfinite cursors/ranges.
PlannedRouteGeometry keeps coalesced construction off the main actor and shares the
result across route copies. MapKit screen refinement is unchanged.

scripts/route-index-app-check/main.swift exercises the production adapter, explicit
Swift backend, fallback scan, C statuses, boundaries, ownership and concurrent reads.
Native UI validation additionally checks the active route's shared Rust cache. These
checks do not measure physical-phone battery life or pairing success.
