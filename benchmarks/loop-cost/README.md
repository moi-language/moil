# Native loop cost (#210)

Run from the repository root with an absolute path to a native compiler.

```sh
MOIL="$COMPILER" RUNS=36 scripts/benchmark-loop-cost.zsh > rounds.csv
```

One binary dispatches once per block. Every measured invocation runs
32,768 blocks × 128 iterations and prints a verified checksum. The scalar
sum is 32,768 × (127 × 128 / 2) = 266,338,304. The integer filter carries
its state across blocks and sums to 265,780,887. The write case also
checks all 128 destination elements. The driver warms each mode once,
rotates the first mode and reverses direction every six rounds.

## Darwin 25.5.0 arm64, compiler built from 2680a70

[36 complete rounds](rounds.csv), 216 successful checks. Median cost per
iteration is the median of paired elapsed-time differences in microseconds
multiplied by 1,000 and divided by 4,194,304. Process times include startup,
initialization, block dispatch, verification and exit. Shorter differences
are especially sensitive to host load.

| Mode | Change from control | Control | Median µs | Paired median Δ µs | Δ ns/iteration |
|---|---|---|---:|---:|---:|
| scalar | Loop index and checksum | — | 41281.5 | — | — |
| arithmetic | Stateful multiply, add, divide and assignment | scalar | 97853.5 | 51069 | 12.18 |
| read | Replace index value with checked array read | scalar | 43747 | 2939 | 0.70 |
| write | Add checked destination store | read | 53417 | 10381.5 | 2.48 |
| guard | Add explicit lower and upper guards with length lookup | read | 61614.5 | 17059.5 | 4.07 |
| length | Read length in loop test instead of literal 128 | read | 46181 | 1846 | 0.44 |

All modes retain compiler-generated checks. The guard delta measures
additional source checks and branches. Internal bounds checks are included
in the read and write paths and cannot be isolated by this comparison.
These differences do not sum to the duration of the audio filter. Use the
separate audio parity workload for end-to-end throughput.

SHA-256

```text
compiler 534a1b157950b9902685b4f7022d1d0553238f90dfd9d29f4be5dab7f3c56156
executable 0b1721210be773d0fad1c65da5daadc317e22fc8930dfbed98b2cf4df095a24a
```

## Fixed array surface at 528df8d (#216)

Darwin 25.5.0 arm64. The [repeat](fixed.csv) passed 216 checks in
36 rounds with the same order and timer. Compiler SHA-256 was
`fe7a92a0c1c7fa1f8f9909261c4b4153bd8ddacd0536cb4f9bffb3e3fdc085fc`.
The loop executable hash was identical to the previous run. Differences
between these two tables reflect measurement variability.

| Mode | Control | Median µs | Paired median Δ µs | Δ ns/iteration |
|---|---|---:|---:|---:|
| scalar | — | 39278.5 | — | — |
| arithmetic | scalar | 87385 | 47911.5 | 11.42 |
| read | scalar | 42163.5 | 2926.5 | 0.70 |
| write | read | 52698 | 10614.5 | 2.53 |
| guard | read | 58435 | 17716.5 | 4.22 |
| length | read | 43127.5 | 2126.5 | 0.51 |

The separate [30 audio pairs](../../docs/benchmarks/audio-parity-fixed.csv)
used an initialized fixed array. Median times in µs were 79668.5 for
Moi, 17318.5 for C, 17922 for Rust and 18055 for Goose. Checksum 4211
passed. The fastest-reference ratio of 4.600197 with 95% interval
[4.532577, 4.656430] failed the 1.05 limit. All checker controls passed.

## Darwin ARM64 speed profile, revision 1d5b320 (#210, #214, #208)

The native emitter versions straight-line integer loops with a unit step,
a nonnegative starting index and a literal or array length limit. It
keeps up to eight locals and six expression temporaries in registers.
Forward branches can enter the guarded path. Slow back edges go directly
to the original header. Type and range guards precede the first effect.
A failed element tag check commits completed iterations and resumes at
the current index. Calls, internal branches, unsupported operations and
excess register demand keep the original implementation. The layout
remains a 16-byte tagged slot. The compiler and runtime skip this pass.

Use a native compiler built from this revision and aardappel/goose
v2026.6. Run each command separately on an idle Darwin ARM64 host.

```sh
export MOIL="$COMPILER" GOOSE="$GOOSE_COMPILER"
scripts/test-native-loops.zsh "$MOIL"
RUNS=60 scripts/benchmark-native-loops.zsh
RUNS=36 scripts/benchmark-loop-cost.zsh -O3 > native.csv
RUNS=36 scripts/benchmark-loop-cost.zsh -O3 --no-native-loops > ordinary.csv
```

[Audio samples in µs](audio-native.csv) and [tool versions and hashes](audio-native.txt)
cover five warmups and 60 measured rounds with rotating order. Each
invocation processes 4,194,304 samples and verifies checksum 4211.
The measurements include startup and exit.

| Build | Median µs |
|---|---:|
| Moi -O3 | 14451 |
| Moi -O3 --no-native-loops | 65139 |
| Clang -O3 | 14112.5 |
| Rust opt-level 3 | 14680 |
| Goose -O2 | 14652 |

The paired bootstrap in `benchmarks/parity/Main.moi` resamples complete
rows 10,000 times with seed 135 and selects the fastest reference median
on each draw. The time ratio to that reference was 1.023986 with 95%
interval [1.006328, 1.043743]. The upper endpoint passed the 1.05 gate.
The time ratio to the same compiler with the pass disabled was 0.221849
[0.215880, 0.225235], a 4.51× median speedup.

| Mode | [Disabled µs](ordinary.csv) | [Enabled µs](native.csv) |
|---|---:|---:|
| scalar | 31450 | 5875.5 |
| arithmetic | 69576.5 | 15230.5 |
| read | 33939.5 | 6900 |
| write | 42805 | 8032 |
| guard | 49116.5 | 45605 |
| length | 35732.5 | 6895.5 |

The two mode runs used separate series of 36 rounds with checksum
verification. The explicit branch in guard prevents specialization.
Treat its timing difference as host variation. These data do not
establish parity on other workloads or targets.

The native self-build produced identical consecutive assembly files
(SHA-256 `a3fc75d25f9a033880b0d0a2139c18f7cd86e5379759846c0159050a5709512b`).
The synthetic CoreAudio test with the DSP compiled at -O3 processed
675,000 blocks with checksum 15478, p99 584 ns, maximum 145459 ns,
zero missed deadlines and zero Moi heap usage. Physical device
validation at 48 kHz and 128 frames remains open.
