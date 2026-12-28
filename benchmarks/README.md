# Native parity check

Run on an idle host with Clang, Rust, zsh, the native Moil compiler and
[Goose v2026.6](https://github.com/aardappel/goose/releases/tag/v2026.6).
Use the compiler from aardappel/goose, distinct from the database tool.
For macOS arm64 the archive SHA-256 is
`5630064dfe42fab06e43f198e3a37586cf7bdb66e75b3a0ba72c23c0ee1b0452`.

```sh
MOIL=/path/to/moil GOOSE=/path/to/goose RUNS=30 scripts/benchmark-parity.zsh
scripts/test-parity.zsh build/parity/check
```

The driver builds all programs before timing and checks 4211 after every
execution. It rotates starting positions and reverses direction every four
rounds. Each run includes process startup, the audioBlock integer filter
(32,768 blocks of 128 samples), checksum and exit. Output under
`build/parity` includes tool versions, Git state, hashes, Goose optimization
statistics and headerless rows of elapsed microseconds, ordered Moi, C,
Rust, Goose. Only use a clean Git state for qualification.

The Moi checker expects 30–1,000 complete newline-terminated rows, each
with four positive integers below ten million. It compares the median
Moi time to the fastest reference median. Within each of 10,000 paired
bootstrap draws it resamples rows and reselects the fastest reference.
The deterministic seed is 135. The two-sided percentile interval uses
ordered estimates 250 and 9,750. Ratios are rounded up to parts per
million and saturate at 2,000 times. A 5% margin allows 1,050,000 ppm.

| Exit | Meaning |
|---:|---|
| 0 | Upper bound within margin |
| 1 | Lower bound exceeds margin |
| 2 | Invalid measurement input |
| 3 | Interval overlaps margin |

Build and process errors also fail the driver. Check for a complete
three-line ratio report before interpreting its exit as a statistical
decision. The filter measures batch throughput. It cannot qualify
deadline compliance, worst-case callback latency or device I/O.
