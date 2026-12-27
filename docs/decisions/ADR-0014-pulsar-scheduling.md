# ADR-0014 · Pulsar execution, ownership and I/O

Status: incremental implementation under #144 and #208. This document specifies
the target contract. Only capabilities with execution evidence are qualified.

## Context

The native emitter associates x28 with one task's allocator, arguments, child
list and error state. The initial implementation maps a 16 KiB packet on
Darwin and reserves an additional 8 MiB stack on Linux for every launch.
A parent owns child packets until completion and joins descendants before
publishing its result. VM fibers store instruction and frame offsets and
support operations (including typed handles) which the native checker can
reject with MOISL5008. Target selection must retain this diagnostic until
the corresponding lifetime and wakeup paths exist.

## Representation and lifecycle

Separate a logical task from its executor. Keep the packet and its isolated
captures owned by the task. A worker may install that state only while it
has exclusive execution rights. Copy reachable captures according to their
transfer rules, never the entire allocator. Do not move a running stack.
Keep pointer-bearing frames pinned through suspension, or reject the escape
before emission. A task publishes terminal state with release semantics after
all children and cleanup, and the consuming join acquires it before reclaim.
Failure of a parent wins, then the earliest submitted failing child. Each
typed result is consumed once.

The compiler checks argument, receiver and typed result transfers on both
executors. Traverse enum payloads as well as fields, array elements and
closure environments. A wrapper around a `LocalOnly` value cannot make
it transferable. Within a copied graph two references to the same mutable
array must remain aliases. Across ordinary task boundaries each snapshot
has its own array. Explicit synchronization endpoints follow their own
executor-specific transfer rules.

The direct parent owns the growable handle table. Child records have stable
addresses independent of table growth. The pool mutex serializes completion,
consumption and cancellation requests. Loop safe points can read the
cancellation word outside that mutex. Operation 12 publishes the first
request with a 64-bit release store paired with a 64-bit acquire load.
The x86-64 lowering preserves the aligned word width while mutex and futex
operations remain 32-bit. Older emitters without operation 12 retain their
previous store under the mutex. Rebuild the emitter to get the release store.

Prefer continuations at explicit safe points for parked tasks. VM frame
offsets are already resumable. Native code can use run-to-completion jobs
on reusable stacks for calls without suspension. Segmented stacks would
require probes at each generated and foreign call, plus stable references
across segments. Demand-mapped stacks avoid copying but reserve address
space per suspended task. Neither stack copying nor migration of raw stack
addresses is permitted. A bounded worker pool alone does not implement
suspension or guarantee a particular suspended-task footprint.

## Scheduling contract

Bound admission and auxiliary blocking work separately. Prefer local work,
periodically sample the global queue, steal older runnable work and park
idle workers on a condition protected by the queue predicate. Under saturation
a worker must make progress on dependent children before waiting for space.
Do not hold a queue lock while invoking user code, joining or doing I/O.
Cancellation is cooperative at safe points. Dequeue or invalidate outstanding
registrations before releasing a cancelled task. A completion, deadline and
cancellation racing for the same wait must produce a single wakeup.

For deterministic testing choose from a stable runnable set with a seed and
record the input, build, seed and external event order. A seed alone cannot
reproduce external timing. Production side effects may interleave. Consumers
requiring order associate each result with its submission index.

## I/O and portability

Use level-triggered epoll on Linux and kqueue on Darwin. Nonblocking reads and
writes preserve short progress and return would-block to the readiness layer.
Keep one owner of each descriptor. Rearm interest after changes, and discard
stale readiness before reusing a descriptor. Blocking file operations, DNS,
processes and foreign TLS providers require a separately bounded executor
before they can be described as scheduler-aware. io_uring is deferred until
cancellation and completion ownership are equivalent. IOCP requires a Windows
native backend. No backend may advertise a reactor solely from VM coverage.

## Evidence required

Record task creation, live threads, peak RSS, latency distributions, cancellation,
nested progress, channel behavior, resource cleanup, reproducibility and
1k/10k/100k scale separately. Distinguish launches over time from simultaneous
suspension. Keep lock order independent of network completion order and verify
cold, partial, warm and offline package caches with identical inputs.

## Implementation boundary

The current native scheduler uses one shared mutex for bounded admission,
local queues, stealing and completion. A worker samples the global queue
after eight local selections. The worker count defaults to online CPUs or
Linux affinity, capped at 16. An explicit `MOIL_PULSAR_WORKERS` accepts
1–16. The shared admission limit is 64 ready packets. Idle workers wait
on pthread conditions on Darwin and sequence-based futexes on Linux.
A packet contains a 16 KiB mapping including isolated state and inline
allocation space. Large mappings are tracked separately. Results keep
their source packet alive when needed until a consuming join copies the
reachable value graph into parent storage. The root drains descendants
before unmapping the pool.

An active native frame remains on its worker. It can execute ready work
during bounded assistance and join descendants. The depth guard limits
stack consumption and can reject deeply nested workloads. A blocked
frame cannot migrate or resume ahead of its nested assist. The local
selection budget does not preempt a running CPU loop. Managed Pulsar
loops have cancellation checks that return through normal cleanup.
Native shared channels and leases still require an isolation protocol.
Channel parking and full frame resumption remain VM capabilities.

Readiness and deadline waits from native workers register with a single
lazy poller. It multiplexes up to 256 worker-owned epoll or kqueue
descriptors with poll/ppoll and a wake pipe. A monotonically timed wait
uses the nearest deadline. Registration, removal and cancellation share
the scheduler mutex. The poller drains events into the owner's pinned
buffer before waking it. An empty drain preserves the deadline and
registration. The owner alone can close the queue. A cancelled wait returns
an interruption. Four lazy helpers handle blocking work separately.
Synchronous fallbacks remain for the root, deterministic mode and
unavailable host facilities. Neither DNS nor TLS provider work is
individually cancellable within a running external process.

`MOIL_PULSAR_SEED` selects a serial replay executor with decimal seeds
from 0 to 2147483645. `MOIL_PULSAR_TRACE=1` logs choices. Compare traces
only within a given backend and build. The seed does not model OS races.
See the [measurements and limitations](../roadmap/io-pulsar/README.md).
