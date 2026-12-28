# Indexed integer stores and audio blocks

Tracking [#210](https://github.com/moi-language/moil/issues/210), related to
[#208](https://github.com/moi-language/moil/issues/208).

The Moi fixture reuses 128 signed samples for 32,768 iterations. It updates
a low-pass state and subtracts it in place, accumulating a checksum from
intermediate samples, the filter state and the final weighted buffer.
All 60 measured runs produced 4211. The measured wall time includes startup,
allocation, 4,194,304 sample updates, verification output and process exit.

| Program | Minimum ms | Median ms | Maximum ms |
| --- | ---: | ---: | ---: |
| Moi before | 504.676 | 887.164 | 1561.505 |
| Moi after | 144.328 | 257.905 | 462.056 |
| Apple clang 21.0.0 -O3 | 16.799 | 27.261 | 55.162 |
| Rust 1.100.1 -C opt-level=3 | 17.563 | 28.448 | 102.533 |

This is a 3.44× median speedup over the previous backend. The optimized
batch still took 9.46× as long as C and 9.07× as long as Rust. The machine
was under concurrent load and the variance was high. These are throughput
measurements. They cannot establish callback deadlines, audio-device
latency, worst-case pause time or language-wide performance.

## Reproduction

Build two native compilers with the same seed and runtime, from
`0b1221815179a365d44574fd737bee76b4dde8c9` and that revision plus the
`NativeValueEmitter.moi` change in this branch. Both were compiled with the
same bootstrap host on Darwin 25.5.0 arm64. The benchmark uses this
checkout's runtime and library for both programs. The script exercises
integer and string stores, checks for zero live blocks and verifies
negative and upper-bound traps before timing. Both compilers exited 70
for both invalid accesses in separate checks. Both reported a misleading
owner-count overflow because those versions shared runtime error code 13
for bounds and owner overflow. The benchmark checks termination independently
of the wording. The follow-up [#213](https://github.com/moi-language/moil/issues/213)
separates these failures. Run `scripts/test-indexed-store.sh "$NEW_MOIL"`
to check the exact index reported by the VM and native runtime for direct
and Pulsar stores, including both signed 32-bit extremes.

Run the command from the repository root. Omit the last two arguments
to compare only Moi compilers. Each implementation warms up once. The
script reverses program order on even runs and reports one row per
process launch in [CSV format](audio-block.csv). RSS was not measured.

```sh
clang -O3 reference.c -o c
rustc -C opt-level=3 reference.rs -o rust
RUNS=15 scripts/benchmark-audio-block.zsh "$BASE_MOIL" "$NEW_MOIL" ./c ./rust
```

The recorded executable SHA-256 digests were

| Program | SHA-256 |
| --- | --- |
| Moi before | 786ba6d980322118d5955cbd7dc921c696bda04cad478a66f1d10f72ab6e60d1 |
| Moi after | 090acea27f93011a90b8c79b9858b170cc55511597605fbffa534814ecbc61b1 |
| C | 6b34a49f441d2f190cab454c29681ac3cb4f842d203b25c92d4be9fb815dfef1 |
| Rust | a2b2370a22ec29291c0e74c362996ed600dab062a55043c7f80b6081e0285e80 |

### Optional independent reference programs

These are standalone external controls for the comparison. Neither is
linked to the compiler, runtime or Moi benchmark.

#### reference.c

```c
#include <stdio.h>
int main(void) {
    int samples[128];
    for (int i = 0; i < 128; ++i) samples[i] = i * 257 - 16384;
    int state = 0, checksum = 0;
    for (int block = 0; block < 32768; ++block) {
        int input = block % 113 - 56;
        for (int i = 0; i < 128; ++i) {
            int sample = samples[i] + input;
            state = (state * 3 + sample) / 4;
            samples[i] = sample - state;
        }
        checksum += samples[block % 128] + state;
    }
    for (int i = 0; i < 128; ++i) checksum += samples[i] * (i + 1);
    printf("%d\n", checksum);
}
```

#### reference.rs

```rust
fn main() {
    let mut samples = [0i32;128];
    for i in 0..128 { samples[i] = (i as i32) * 257 - 16384; }
    let (mut state, mut checksum) = (0, 0);
    for block in 0..32768 {
        let input = block % 113 - 56;
        for slot in &mut samples {
            let sample = *slot + input;
            state = (state * 3 + sample) / 4;
            *slot = sample - state;
        }
        checksum += samples[(block % 128) as usize] + state;
    }
    for i in 0..128 { checksum += samples[i] * ((i + 1) as i32); }
    println!("{}", checksum);
}
```

## Second checkpoint with register forwarding

The backend now forwards a value in x0/x1 directly to an immediately
following stack consumer. Every jump target still gets an assembly label,
so forwarding stops at control-flow joins. Borrowed array and index operands
allow GET_INDEX to return its retained element through x0/x1 without
saving an array for release. The native filter assembly including the
runtime has 3,619 x0/x1 pair pushes, down from 5,491 before both changes.

A [second series](audio-forwarding.csv) compared all five executables on
the same host, again under varying concurrent load. Each ran one warmup
and 15 trials with alternating order. All 75 checksums were 4211.

| CSV column value | Build | Minimum ms | Median ms | Maximum ms |
| --- | --- | ---: | ---: | ---: |
| baseProgram | Original backend | 916.929 | 1181.777 | 2005.334 |
| baseline | Checked stores only | 179.460 | 318.459 | 413.997 |
| candidate | Checked stores and register forwarding | 125.844 | 213.256 | 323.243 |
| c | Apple clang | 25.831 | 33.122 | 57.252 |
| rust | Rust | 27.040 | 34.442 | 69.874 |

The ratio of medians within this series was 5.54× against the original
and 1.49× against checked stores alone. C was still 6.44× faster. The
host load changed between series, so comparisons across series are unreliable.

To rerun on macOS ARM64, set BASE_MOIL to the original compiler,
STORE_MOIL to the compiler at 783c74b and NEW_MOIL to this branch.
Use the same C and Rust sources above.

```sh
export MOIL_RUNTIME_ROOT=$PWD MOIL_LIBRARY_ROOT=$PWD/bootstrap/library
"$BASE_MOIL" build bootstrap/fixtures/projects/audioBlock/Main.moi --emit-asm aarch64-apple-darwin -o baseProgram.s
as -arch arm64 baseProgram.s -o baseProgram.o
sdk=$(xcrun --show-sdk-version)
ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" -lSystem -e _main baseProgram.o -o baseProgram
RUNS=15 scripts/benchmark-audio-block.zsh "$STORE_MOIL" "$NEW_MOIL" ./baseProgram ./c ./rust
```

The C and Rust executable hashes matched the first series. The Moi
executables had these SHA-256 digests.

| Program | SHA-256 |
| --- | --- |
| baseProgram | 951d248b9e859934d79a49ac3dd7d6f3bf3b14d1b665f5312084ed7b4e217bfb |
| baseline | 2dd4c4a357d9a08d5a3d4778412ccfbecca8bfcac4caadabb6979042c3293ed9 |
| candidate | 62ac59fee4604cd5cc3dbfa6a638ecedb9f573dfa520f8ccaedb3687adbddbfb |

### Additional checks

The bootstrap toolchain compiled the staged root project. Compiler
architecture and numeric-category checks passed. The following
fixtures matched VM output and exit status on Darwin ARM64, with
`MOIS_MEMORY_REPORT=1` confirming zero live blocks and bytes.

- VmComposite, TypedCfgFlow, TypedIrWhileReturn, VmEquality
- VmArraySet, VmArrayPopString, VmEnumMatch, TypedCfgArrayOwnership
- TypedCfgReferences, TypedCfgGenericConstructor, GenericIndexedReceiver
- Defer and PulsarAlias

The indexedStore fixture also assembled to ELF objects for AArch64 and
x86-64 Linux. These objects were not executed on Linux.

### Consuming local assignments (#210)

The native emitter can transfer ownership from an expression directly
into a local when the next instruction discards that expression and
cannot be reached by a jump. Borrowed inputs retain their owner first.
Using the same runtime and the compiler at 7617513 to build both
compilers, 30 alternating [paired launches](local-transfer.csv) on
Darwin arm64 produced checksum 4211 every time.

| Compiler | Median ms | p95 ms | Maximum ms |
|---|---:|---:|---:|
| Before | 136.5355 | 218.551 | 249.080 |
| With transfer | 105.446 | 193.351 | 210.289 |

This run measured a 1.29x speedup. Do not compare absolute times across
sessions with different machine loads. Reproduce with
`RUNS=30 scripts/benchmark-audio-block.zsh "$BASE_MOIL" "$NEW_MOIL"`.
Run `MOIL="$NEW_MOIL" scripts/test-native-local-transfer.zsh` for VM and
native assignment, alias, loop and memory checks.
