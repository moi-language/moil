# Pulsar VM benchmark

Build the workload once and pass the same image to both executors. The
Darwin driver runs five warmups and thirty alternating samples per variant.
It times the entire invocation including loading and result checks.

```sh
"$AFTER" build bootstrap/fixtures/projects/pulsarBench/Main.moi -o "$IMAGE"
scripts/test-pulsar-replay.sh "$AFTER"
scripts/benchmark-pulsars.sh "$BEFORE" "$AFTER" "$IMAGE" > samples.csv
awk -f scripts/benchmark-percentiles.awk samples.csv
PULSAR_WARMUPS=0 PULSAR_SAMPLES=1 PULSAR_VARIANTS=after \
  PULSAR_CASES='park/1000 park/10000 park/100000' \
  scripts/benchmark-pulsars.sh "$BEFORE" "$AFTER" "$IMAGE"
```

The supported workloads are `create` (submit, join, check ordered results),
`park` (each task signals on one channel and parks on a second channel
until the coordinator closes it), `cpu` (integer work), `mutex` (shared
counter) and `mixed` (file reads plus integer work). Counts are 1–100000.
The mixed workload requires a third argument naming a file containing
exactly the six ASCII bytes `pulsar`. The driver creates it automatically.

The reported RSS includes the host, guest objects, results and a channel
backlog. Peak RSS divided by task count is not a measurement of stack
size. CPU and context switch counters apply to the process. Guest task
dispatches can be inspected separately in a replay run.

For the separate native `pulsarPool` fixture, pass its two compiled
executables as the first arguments and `native` instead of an image.
The driver checks exit status and output. Its default case is `pool/1000`.
Run `pool/10000` and `pool/100000` with `PULSAR_VARIANTS=after` on a host
whose original runtime cannot safely launch that many threads. These cases
measure submissions and shutdown, not simultaneous suspended tasks.

With `MOIL_PULSAR_SEED` set to a decimal value from 0 through 2147483645,
the VM shuffles each cooperative round using a reproducible sequence.
`MOIL_PULSAR_TRACE=1` also prints the seed and task IDs to stderr. Repeat
with the same image, executor, inputs and seed to replay the choices.
External events must be controlled separately. Tracing adds I/O overhead
and should be disabled when collecting timings.

## VM checkpoint for #144 and #208

Darwin 25.5.0 arm64, 8 GiB RAM. The baseline used moi-language/moil
`71a43dab7f35e0d6e0274b71113289e293a821ca`. The candidate used that
source tree with this change's VmExec, VmFast, VmFrame, VmLoad and
VmValue modules. Both ran the same bytecode. These measurements cover
the cooperative VM. Native worker-pool behavior needs separate tests.

| Artifact | SHA-256 |
|---|---|
| Baseline | `0e0b9fc7a41f56044d83bf7d84ab2c441d11dad92a3866ce2c75440a0f9e68cd` |
| Candidate | `76e9000c4aebe81e2b63ad7d88026f3d50cb2e266293f59c48ea4aa654e2d44f` |
| Benchmark image | `59ba9789c685e14215b652a49eec380b3f28f1b8e40218493397db89064b2903` |

The replay checks passed for seeds 0, 1 and 2147483645. The same nested
error won in 100 seeded runs. The existing join, group, channel, MPMC and
synchronization fixtures each passed with seeds 0, 1, 13, 777 and 2147483645.

One candidate stress run per scale passed all ordered result checks.

| Parked tasks | Wall seconds | User + system seconds | Maximum RSS bytes |
|---:|---:|---:|---:|
| 1,000 | 0.85 | 0.66 | 7,618,560 |
| 10,000 | 23.89 | 7.60 | 39,108,608 |
| 100,000 | 193.18 | 75.21 | 103,284,736 |

Concurrent compiler builds caused significant scheduling and memory
pressure. The 100,000-task workload also reached 329,613,312 bytes RSS
during a preliminary run. The stress results establish completion only.
At 1,000 parked tasks the runtime heap counters reported 4,977,408 peak
bytes before and 5,108,352 after, with no live blocks on either exit.

For a paired comparison the driver used
`PULSAR_CASES='park/1000 create/1000 cpu/100 mixed/100 mutex/100'`.
Each cell shows baseline then candidate, in seconds. The wall percentiles
use nearest rank over 30 samples after five warmups. The CPU column is
the mean of user plus system time.

| Workload | Wall p50 | Wall p95 | Wall p99 | CPU |
|---|---:|---:|---:|---:|
| Park 1,000 | 2.77 → 1.35 | 7.23 → 8.87 | 8.92 → 10.51 | 1.310 → 0.779 |
| Create 1,000 | 0.31 → 0.34 | 0.73 → 0.59 | 0.75 → 0.76 | 0.215 → 0.220 |
| CPU 100 | 0.38 → 0.45 | 0.69 → 0.65 | 0.69 → 0.69 | 0.273 → 0.276 |
| Mixed 100 | 0.42 → 0.43 | 0.75 → 0.57 | 0.76 → 0.62 | 0.305 → 0.298 |
| Mutex 100 | 0.12 → 0.13 | 0.31 → 0.33 | 0.31 → 0.40 | 0.062 → 0.064 |

A repeat with `PULSAR_CASES='create/1000 cpu/100 mutex/100 mixed/100'`
did not reproduce the median slowdowns above 5%. The four p50 pairs were
0.28 → 0.28, 0.35 → 0.36, 0.09 → 0.09 and 0.52 → 0.52 seconds.
The mixed p99 moved from 1.73 to 2.57 seconds on this repeat. Tail
latency needs a quiet host and a larger sample. Only the channel-heavy
park case showed a substantial reduction in measured CPU time. Neither a
tenfold creation speedup nor a 90% reduction in task memory is established.
