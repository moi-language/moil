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
