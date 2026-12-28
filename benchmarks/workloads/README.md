# Native workload parity (#135, #210)

Run from a clean checkout on an idle Darwin ARM64 host using the
[reference toolchain](../README.md).

```sh
export MOIL="$COMPILER" GOOSE="$GOOSE_COMPILER"
RUNS=60 OUT=build/workloads scripts/benchmark-workloads.zsh
scripts/test-parity.zsh build/workloads/check
```

Each implementation runs 4,194,304 inner iterations. All intermediate
values fit signed 32-bit arithmetic. Every invocation checks stdout.

| Workload | Operations | Expected output |
|---|---|---:|
| scalar | Signed recurrence, multiplication and division by a power of two | 322638 |
| array | 32,768 passes of 128 independent updates, one probe per pass and final weighted sum | 809917188 |
| audio | Existing [stateful audio filter](../../bootstrap/fixtures/projects/audioBlock/Main.moi) with cross-element dependencies | 4211 |

Compilation completes before timing. The driver rotates order and reverses
direction after every four rounds, with four warmups per implementation.
Timings include process startup and exit. Each workload directory contains
rows.csv (microseconds, Moi/C/Rust/Goose) and report.txt (paired bootstrap
time ratios in parts per million). Metadata records host, revision, working
tree state, compiler and executable hashes. RSS remains unmeasured.

The [Moi checker](../parity/Main.moi) compares each workload to its fastest
reference using 10,000 bootstrap draws of paired rows with seed 135.
An upper 95% confidence bound of 1.05 or less passes. The script returns 0
only when every workload passes. Exit 1 indicates a confirmed miss, 2 an
invalid run and 3 an inconclusive result without a confirmed miss. Timing
from a dirty tree is exploratory. These three cases cover integer loops
only and do not establish broader application or device latency guarantees.

## Exploratory Darwin ARM64 run

The isolated compiler used the native self-build source at 2d2496b with
only NativeLoop.moi replaced. Other work was in progress on the host.
[Tool and artifact hashes](exploratory/metadata.txt) identify these runs.
Times are medians in microseconds over 60 paired rounds.

| Case | Moi | C | Rust | Goose | Ratio to fastest (95% CI) |
|---|---:|---:|---:|---:|---:|
| [scalar](exploratory/scalar.csv) | 17726.5 | 17264.5 | 17384 | 18101 | 1.026761 [0.990038, 1.081580] |
| [array](exploratory/array.csv) | 7533 | 3755.5 | 4202 | 4397.5 | 2.005859 [1.910061, 2.150344] |
| [audio](exploratory/audio.csv) | 15132.5 | 14417.5 | 14963 | 15161 | 1.049593 [1.013855, 1.074663] |

Scalar and audio were inconclusive. The independent array workload missed
the 5% threshold. Clang used four 32-bit lanes. Moi retained two 64-bit
lanes per vector and validated the tags of all eight elements before
each group of updates. This preserves the existing integer and array ABI.

A separate [before/after run](exploratory/vector.csv) alternated the two Moi
array binaries for four warmups and 100 timed pairs. The median changed from
9298.5 to 7642 µs. The time ratio was 0.821853 [0.775947, 0.862433].
The checker accepts four columns, so the baseline time is repeated in the
last three columns of each row. All runs verified checksum 809917188.
Replay any CSV with the compiled checker. Run
`scripts/test-native-vector.zsh "$COMPILER"` to exercise nonzero start
indices, every tail length, wide intermediate values and signed division.

## Integrated run on Darwin ARM64

[Revision and toolchain hashes](integrated/metadata.txt) identify the
clean build at 2a56259. The same driver ran 100 paired rounds per workload
with four warmups. All checksums passed. The last column divides the Moi
median by the fastest reference median and reports the paired 95% interval.

| Workload | Moi µs | C µs | Rust µs | Goose µs | Ratio and interval |
|---|---:|---:|---:|---:|---:|
| [Scalar](integrated/scalar.csv) | 11715.5 | 11476 | 11750.5 | 12013.5 | 1.020870 [0.997222, 1.040566] |
| [Array](integrated/array.csv) | 6370 | 3343.5 | 3703 | 3721 | 1.905190 [1.856769, 1.950062] |
| [Audio](integrated/audio.csv) | 12426.5 | 12278 | 12515.5 | 12733.5 | 1.012095 [0.997791, 1.049903] |

Scalar and audio passed the 5% gate. Array failed. This measurement
predates the transitive Pulsar proof and SDK installation changes.
