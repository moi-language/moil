# Native Moi and C comparison (#218)

The [driver](../../scripts/benchmark-native-c.zsh) separates assembly
production from target execution. This lets Linux hosts run the benchmark
without bootstrapping the compiler. Use a clean checkout at the same
revision on both machines and a compiler built from that revision.
Choose a target matching the execution host.

| Execution host | Target |
|---|---|
| macOS ARM64 | `aarch64-apple-darwin` |
| Linux ARM64 | `aarch64-unknown-linux-gnu` |
| Linux x86-64 | `x86_64-unknown-linux-gnu` |

## Generate a bundle

Run from the repository root on a machine with the native Moi compiler.

```sh
target=aarch64-unknown-linux-gnu
OPT=-O2 MOIL="$COMPILER" scripts/benchmark-native-c.zsh --emit "$target" "build/asm/$target"
```

The directory contains assembly for the checker, scalar recurrence,
independent array updates and stateful audio filter. It also contains the
target, compiler hash, producer information and a SHA-256 manifest covering
those files and the benchmark sources. Transfer the whole directory to
the target host using a trusted artifact channel. The manifest detects
mismatched inputs. It does not authenticate the producer.

## Execute on the target

Install zsh, a C compiler, the native assembler and linker, and either
`sha256sum` or `shasum`. macOS requires Xcode command-line tools. On Linux
use GNU binutils and a working native C development toolchain. Set
`CC=clang` or `CC=gcc` to choose a compiler. The default is `cc`.

```sh
target=aarch64-unknown-linux-gnu
OUT=build/check-c scripts/benchmark-native-c.zsh --check "build/asm/$target"
OUT=build/run-c RUNS=60 scripts/benchmark-native-c.zsh --run "build/asm/$target"
```

Repeat in a separate directory with `OPT=-O3` (the default). Both commands
verify target and manifest, assemble Moi, compile C at the recorded Moi
level, exercise the statistical checker
against known pass, fail, inconclusive and malformed inputs, and compare
the exact stdout of every workload against its [checksum](README.md).
`--check` stops there. Cross-build and emulation establish at most
correctness. They supply no hardware timing evidence.

Use `--run` on an idle native machine. The driver checks the reported
architecture and rejects detected translation or incompatible processor
information. These checks cannot prove that an arbitrary host is physical.
Confirm the host independently and retain the runner description. Treat
virtualized CI, unknown hardware, concurrent compilation, a dirty tree or
unverified compiler provenance as exploratory. Keep guest results separate
from bare-metal results.

Each workload runs four warmup pairs followed by 30 to 1,000 measured
pairs, alternating which executable starts first. A small POSIX adapter
uses CLOCK_MONOTONIC around posix_spawn and waitpid. Timings include process
startup, output redirection and exit. Checksum comparison is outside each
interval. Keep `metadata.txt` and the following files in each workload
directory.

- `rows.csv` contains integer elapsed microseconds in Moi,C order.
- `check.csv` repeats the same C time in all three reference columns of
  the [Moi checker](../parity/Main.moi). This preserves the number of
  observed pairs, the median ratio and every paired bootstrap draw.
- `report.txt` contains nearest-rank p50, p95 and p99 in microseconds for
  both programs, the Moi/C median time ratio and its 95% confidence
  interval in parts per million. The checker uses 10,000 whole-row
  resamples with seed 135.

Exit 0 requires every upper bound to be at most 1.05. Exit 1 means at
least one lower bound exceeded 1.05. Exit 3 means at least one interval
crossed the threshold without a confirmed miss. Exit 2 indicates invalid
input or a build or execution error. A checksum-only run has no parity
verdict. Only an upper bound strictly below 1 supports a faster median.
The interval does not apply to the tail percentiles. RSS, device deadlines
and non-loop workloads remain unmeasured.

## Guarded native loops

Explicit `-O2` adds loop lowering to the balanced profile. `-O3` and
`--opt speed` also enable it. The default, `-O1`, `--opt balanced`, size
and debug profiles keep ordinary loops. `--no-native-loops` always wins.
ARM64 uses NEON for eligible independent stores. Linux x86-64 keeps values
in registers during validated straight-line bodies with at most four
expression temporaries. Both targets keep the ordinary fallback.

On macOS ARM64 the workflow builds the candidate with
`scripts/build-native-benchmark-compiler.sh build/compiler "$SEED"` and
compares its self-generated assembly byte for byte. Run
`MOIL="$PWD/build/compiler" OPT=-O2 scripts/test-linux-loops.sh emit build/tests "$target"`
on the producer and `scripts/test-linux-loops.sh run build/tests "$target"`
on the Linux target. The test checks ordinary and optimized behavior,
including out-of-bounds indices and allocation reports. The correctness
test can use QEMU x86-64 on ARM64 with cross-binutils installed.
