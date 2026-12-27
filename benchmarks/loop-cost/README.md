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
