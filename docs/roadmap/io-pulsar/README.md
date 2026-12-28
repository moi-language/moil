# I/O and Pulsar measurements

These are development checkpoints for [Moil #208](https://github.com/moi-language/moil/issues/208),
[Moil #144](https://github.com/moi-language/moil/issues/144) and
[mpkg #15](https://github.com/moi-language/mpkg/issues/15). Qualification remains open.
The host was Darwin 25.5.0 arm64 with 8 GiB RAM. Concurrent compiler builds
increased scheduling noise. Use the raw samples in this directory to inspect
every round, including outliers. The experiments used different intermediate
builds. No row represents an end-to-end release comparison.

## Reproduce and evaluate

Build the same Moi fixture with both toolchains. Set the executable paths to
absolute paths. Keep the fixture and input sizes identical for each pair.

```sh
"$OLD_CLI" build bootstrap/fixtures/projects/ioThroughput/Main.moi --native -o "$OLD_IO"
"$NEW_CLI" build bootstrap/fixtures/projects/ioThroughput/Main.moi --native -o "$NEW_IO"
IO_CASES='file/1048576 small/4096 bytes/65536 capture/65536' \
  scripts/benchmark-io.sh "$OLD_IO" "$NEW_IO" > io.csv
IO_CASES='bytes/1048576 materialize/65536' \
  scripts/benchmark-io.sh "$OLD_IO" "$NEW_IO" > conversion.csv
PULSAR_CASES='pool/1000 pool/10000' \
  scripts/benchmark-pulsars.sh "$OLD_POOL" "$NEW_POOL" native > bounded.csv
awk -v gate=1 -f scripts/benchmark-percentiles.awk io.csv
awk -v goals=1 -f scripts/benchmark-percentiles.awk conversion.csv
```

The Darwin drivers alternate execution order and discard five warmups.
Without flags the summary reports p50/p95/p99, maximum RSS and mean CPU
and context switches where available. The gate requires at least 30 paired
samples per scenario, nonzero percentiles, an improvement in targeted
medians and at most 5% slowdown at each percentile. Goals mode additionally
checks 4× for bulk file and cold fetch, 6× for conversions, 10× for native
launches and a 60% time reduction for warm fetch. Exit 1 indicates a missed
threshold and exit 2 indicates insufficient or invalid samples. Treat a
miss as a reason to investigate and repeat on a quiet host. The gate does
not measure memory per suspended task, allocator calls or syscalls.

## Native I/O

Each table cell gives baseline → candidate wall seconds. In `io.csv` both
builds used the same bootstrap emitter with the baseline runtime and library
from moi-language/moil at 41bbeb9 and the working versions respectively. The
file case performs eight writes, reads and equality checks. The small case
reads the same cached file 1,000 times. Capture invokes cat eight times.
No disk flush is requested. These are application costs including startup,
allocation and comparison. Filesystem cache and equality speed affect them.

| Workload | p50 | p95 | p99 |
|---|---:|---:|---:|
| 1 MiB file | 1.50 → 0.08 | 2.99 → 0.16 | 3.65 → 0.18 |
| 4 KiB repeated reads | 0.46 → 0.12 | 0.83 → 0.26 | 0.86 → 0.35 |
| 64 KiB byte round trip | 0.28 → 0.10 | 0.45 → 0.21 | 0.49 → 0.33 |
| 64 KiB process capture | 0.51 → 0.20 | 0.98 → 0.39 | 1.32 → 0.40 |

At a later compiler checkpoint, `conversion.csv` compares both codegen
and runtime changes. Eight 1 MiB direct round trips fell from 3.29 s to
0.01 s at the timer's resolution. Some samples rounded to zero. The compiler
can remove the private intermediate array in `bytesText(textBytes(s))` for
a statically typed string. The separate materialization benchmark mutates
one byte, checks the changed text, restores it and verifies the original.
Its 64 KiB median fell from 0.23 s to 0.10 s, **2.3×**, below the 6× goal.

## Concurrency

The native `pulsarPool` fixture submits independent jobs and waits for
structured shutdown. `bounded.csv` measured 1,000 launches in 0.09 → 0.03 s
and 10,000 in 0.91 → 0.13 s at p50. The early `bounded100.csv` has only
five measured pairs. OS thread observations for the CPU-only case were
2, 3, 5 and 9 including the main thread for 1, 2, 4 and 8 workers.
I/O can add one reactor and up to four blocking workers.

See the [VM workload and build identities](../../../bootstrap/fixtures/projects/pulsarBench/README.md)
for `results-final.csv`, `confirm-final.csv` and `scale-final.csv`.
The VM parked and resumed 100,000 tasks. Its repeat mixed p99 regressed
from 1.73 to 2.57 s. Native submission counts do not establish native
suspension capacity. Neither a 90% saving per suspended task nor a general
10× creation gain has been established.

## Package fetch

`fetch.csv` records full CLI milliseconds for 10 small exports, 4 slots,
Apache loopback and curl 8.7.1. The mpkg baseline was 82bad4b with the
same member access compatibility adjustment. The candidate included
working changes to both repositories. The mpkg benchmark verifies blobs
and lock contents outside the timed region. Cold p50 fell from 647.24 to
143.06 ms, partial from 269.58 to 115.81 ms, warm from 42.42 to 33.08 ms
and locked offline from 27.43 to 18.66 ms. The cold goal passed on this
input. Warm improved 22%. Larger payloads, public network latency and
negotiated HTTPS multiplexing need their own trials.

## Integration checks

Build `pulsarIo`, `pulsarNetwork`, `pulsarHttp`, `pulsarTimer` and `standardInput` into
one directory using the native CLI and run
`scripts/test-pulsar-io.sh "$BIN_DIR"`. It requires loopback UDP ports
21000–21063, TCP port 18889, Perl for the watchdog and a POSIX host. The tests cover
exclusive creation, repeated barriers, failure to exec, binary stdin,
ordered UDP responses, 1,024 HTTP requests across 32 keep-alive clients,
timer interruption and shutdown accounting.
`scripts/test-native-pulsar-pool.sh` covers the CPU scheduler, isolation,
replay and cancellation. Run `scripts/test-pulsar-replay.sh` for VM replay.

Run `scripts/test-pulsar-isolation.sh "$EXECUTOR" "$NATIVE_CLI"` from the
checkout root. It checks rejection of local-only arguments, receivers and
results, inspects Linux cancellation instructions, and exercises snapshot
isolation, alias preservation and repeated cancellation. It runs four seeds
on both executors and 25 native repetitions each with 1, 2, 8 and 16
requested workers. The watchdog detects hangs and the memory report checks
live allocations after exit. Neither detects all concurrent accesses.

## Follow-up checkpoints

The compatibility split in mpkg was measured separately in
`fetch-round.csv` with the same workloads and five warmups followed by
30 pairs. Cold p50 was 469.74 → 101.17 ms (4.64×), partial 180.42 →
76.35 ms (2.36×), warm 23.69 → 16.45 ms (30.6% reduction), and offline
24.96 → 17.75 ms (28.9% reduction). Every p95 and p99 improved. These
samples still miss the warm goal. The portable entry point keeps older
SDKs usable and does not claim native concurrency.

An isolated bootstrap checkpoint based on 41bbeb9 passed architecture
and analysis identity checks, bytecode self-hosting and the three-stage
native fixed point. Stage 1 and 2 bytecode shared SHA-256
`dd4c177d44b602fb8e24366dd72af33c4f3d8b17f8bdcfa9524291c2950d47fa`.
This snapshot predates native typed handles and the separate reactor.
In the combined worktree, the ordinary architecture check still detects
41 pre-existing numeric categories and a forbidden dependency in ImageCode.
A first native comparison using different emitter versions failed. A fixed
point must be checked with identical compiler inputs, runtime and ABI.
After rebuilding the integrated compiler from a frozen source tree, three
consecutive native stages produced identical assembly with SHA-256
`442743e965bcbccb7f5a92d54b855b762ad08918ad58ce14119c90b0580cb57e`.
This checkpoint preceded the stale readiness fix in the runtime.

For `fetch-one.csv` the same harness ran 200 pairs with one export.
The cold p99 rose 4.7% (50.87 → 53.25 ms). All four medians improved.

`scale-native.csv` supersedes the five-pair launch trial for performance
decisions. With four workers and 30 measured pairs, 100,000 launches
took 3.31 → 0.89 s at p50 (3.72×), 4.48 → 1.02 s at p95 and 4.62 →
1.03 s at p99. The maximum RSS was 6,684,672 → 2,818,048 bytes. The
mean context switch count rose from 132,184 to 140,480. This remains a
launch and shutdown benchmark. It has no per-suspended-task memory data.

`vm-integrated.csv` uses the same image and reference executor as the
isolated VM run, but executes the integrated compiler's VM. All four
medians improved. Mixed p99 rose from 0.42 to 0.90 s under simultaneous
self-compilation. Creation p95 and p99 and mutex p99 also failed the 5%
threshold. Run this test in isolation before accepting the tail latency.

After the compiler builds stopped, the same integrated VM comparison
(`vm-quiet.csv`, 30 pairs) passed the 5% wall time gate. Mixed p99 was
0.15 → 0.13 s, creation p99 0.10 → 0.09 s, CPU p99 0.14 → 0.14 s and
mutex p99 0.03 → 0.03 s. These four cases do not qualify channel parking
under load. CPU, RSS and context switch samples are retained separately.

The final macOS integration suite passed five repetitions with 1, 2, 4
and 8 workers. Linux arm64 and x86-64 passed a total of 18 HTTP, UDP
and cancelled timer tests with 1, 2 and 8 workers. The x86-64 binaries ran
under translation in an arm64 container. All reported zero live blocks
at shutdown. This accounting is not a complete race or lifetime proof.

## Worker scaling on the new native runtime

The `network.csv` columns before and after represent **one and four
workers on identical executables**. These are scaling measurements,
independent of the comparisons with the earlier runtime. Each sample
includes process startup and shutdown. Five warmups precede 30 alternating
pairs. The timer has 10 ms resolution, so short samples are approximate.

```sh
PULSAR_CASES='http/32 udp/32 files/16' BEFORE_WORKERS=1 AFTER_WORKERS=4 \
  scripts/benchmark-pulsars.sh "$BIN_DIR" "$BIN_DIR" native > network.csv
```

| Workload | p50 seconds | p95 seconds | p99 seconds |
|---|---:|---:|---:|
| 32 clients × 32 HTTP requests | 0.10 → 0.06 | 0.22 → 0.11 | 0.26 → 0.16 |
| 32 UDP exchanges with staggered timeouts | 0.08 → 0.02 | 0.08 → 0.02 | 0.09 → 0.02 |
| 16 file jobs plus process I/O | 0.16 → 0.05 | 0.17 → 0.07 | 0.19 → 0.07 |

The HTTP p50 corresponds to approximately 10,240 → 17,067 completed
requests/s in the local harness. Extra workers also consumed more CPU
and raised maximum RSS in this test. UDP time includes deliberate timer
waits and does not estimate raw packet throughput.

The same command with `PULSAR_CASES='compute/32'` runs `pulsarCpu`.
In `compute.csv` the 32 independent tasks perform 150,000 arithmetic
steps each and verify a checksum after joining. The one-worker p50 was
0.13 s and the four-worker p50 was 0.03 s. Mean user plus system time
was 0.138 and 0.130 s respectively. CPU time exceeding elapsed time with
four workers is evidence of parallel execution. The coarse timer and
concurrent compilation limit the precision of the speedup estimate.

## Final native bootstrap

With the final runtime including the updated readiness drain, the integrated
compiler regenerated itself through three native stages. Both consecutive
byte comparisons passed. All three assembly files had SHA-256
`a2896a33ba1b0ab108be13e4c87e46feb1bb95016bfcc5060631bbbe3b2fe406`.
The native pool test passed using this compiler source and final runtime,
including the enum escape rejection, single-consumption and nested results,
cooperative cancellation, replay and 100 ordered failure runs.

The separate quiet VM parking repeat (`vm-park.csv`) used the same
integrated VM comparison and 30 paired trials at 1,000 parked tasks.
Wall p50 was 0.55 → 0.30 s, p95 0.84 → 0.31 s and p99 1.12 → 0.31 s.
Mean CPU was 0.58 → 0.291 s. Maximum RSS rose from 7,372,800 to
7,716,864 bytes. This repeat passed the timing gate.
