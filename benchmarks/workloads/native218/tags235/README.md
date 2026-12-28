# Proven local indices (#235)

Only the contiguous prefix after a dominating integer-local initialization
can use the untagged index load. A different slot, another assignment,
an intervening call or a branch invalidates the proof. Every packed read
retains the unsigned bounds check. Escaping storage and loops keep the
existing tagged lowering.

Run scripts/test-native-loops.zsh at -O2 and -O3 on Darwin ARM64 with
the candidate compiler. The three packed functions have two dynamic tag
guards and three bounds checks. The case with a reassigned local needs
the same guard as the unknown argument. None of this changes the VM.

## Timing

Darwin 25.5.0 arm64, -O2. Each CSV pair gives candidate and prior packed
backend times in microseconds, including launch. Four warmup pairs, then
alternating order starting with the candidate. The native checker uses
10000 paired resamples. Both processes checked their sum and exited
zero on each launch. Runtime live bytes and peak heap were zero.

| CSV | Calls per launch | Pairs | Ratio | Paired 95% interval |
|---|---:|---:|---:|---:|
| pilot.csv | 40000 | 100 | 1.000351 | 0.970148–1.028204 |
| short.csv | 40000 | 1000 | 1.000144 | 0.971101–1.025649 |
| packed.csv | 400000 | 500 | 0.995140 | 0.987257–1.000382 |

For the shorter workload divide the loop bound and expected sum by ten.
The two short runs did not resolve the 1% budget. Increasing work per
launch reduced the effect of startup jitter. The longer run fits the
budget, with no statistically established speedup. Control was built
from c6fdc966. The follow-up boolean spelling change for bootstrap
compatibility does not change the condition. Samples are exploratory,
with unknown host CPU model, virtualization and RSS. No C comparison.
