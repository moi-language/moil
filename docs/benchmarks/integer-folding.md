# Integer folding in verified stack plans

Tracking [#212](https://github.com/moi-language/moil/issues/212), related to
[#210](https://github.com/moi-language/moil/issues/210) and
[#208](https://github.com/moi-language/moil/issues/208).

Balanced, speed and size profiles evaluate adjacent integer literals after
stack verification and before byte offsets are calculated. The serializer
retains the original typed plan. A branch target or a nonconstant operation
clears the pending literal stack. Each input and intermediate must be in
the inclusive range 0 through 2147483647. Addition and multiplication check
bounds before evaluation. Negative results, wider products and zero divisors
keep the runtime instructions. The debug profile keeps the original plan.

## Reproduction

Use a compiler built from `783c74b2c19bcc0a24ba23ee298199bc4752197f` for
`BASELINE` and the same source with the folding change for `CANDIDATE`.
Run from the repository root on Darwin arm64.

```sh
scripts/test-integer-folding.sh "$CANDIDATE"
RUNS=15 scripts/benchmark-integer-folding.zsh "$BASELINE" "$CANDIDATE"
```

The differential test compares exit status and output with debug for
all optimized profiles. It checks the exact reduction for simple expressions,
including retention of overflow cases, and verifies that a default build
matches the balanced image. It also exercises match joins, calls, loops,
division by zero and remainder by zero.

## Native measurement

The fixture advances an integer phase four million times. Each update
uses fixed ratios and a variable phase. The harness verifies checksum
46380 on every launch, warms each binary once and alternates order.
[Raw timings](integer-folding.csv) include process startup and exit.

| Darwin 25.5.0 arm64 | MLBC bytes | Minimum ms | Median ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: |
| Baseline | 226 | 254.933 | 292.182 | 482.419 |
| Folding | 176 | 148.487 | 200.540 | 232.850 |

Five arithmetic operations disappeared from the loop body. Median wall
time improved by 1.46× under a variable host load. This workload deliberately
uses constant coefficients. It cannot establish performance for dynamic
coefficients or audio callback deadlines.
