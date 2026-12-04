---
name: swift-concurrency-expert
description: Review async ownership, cancellation, actor isolation and Sendable diagnostics in Elsepin.
---

# Swift Concurrency Expert

Start by checking the Swift language mode, deployment target, actor isolation and exact compiler diagnostic. Trace who creates, owns and cancels each task, what data crosses the actor boundary, and where its result is committed. Prefer the smallest isolation change that preserves behavior. Check generation or identity again after suspension before committing a result. Use explicit cancellation for retries and superseded requests. Test stale completion, cancellation during a write and the production build. Use Swift 6.2 features only when supported by the project toolchain.

[Upstream sources and license](../../../docs/SKILL-PROVENANCE.md).
