# Indexed integer stores and audio blocks

Tracking [#210](https://github.com/moislang/moil/issues/210), related to
[#208](https://github.com/moislang/moil/issues/208).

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
owner-count overflow because bounds and owner overflow share runtime
error code 13. This test checks termination independently of the wording.

Run the command from the repository root. Omit the last two arguments
to compare only Moi compilers. Each implementation warms up once. The
script reverses program order on even runs and reports one row per
process launch in [CSV format](audio-block.csv). RSS was not measured.

```sh
clang -O3 reference.c -o reference-c
rustc -C opt-level=3 reference.rs -o reference-rust
RUNS=15 scripts/benchmark-audio-block.zsh "$BASE_MOIL" "$NEW_MOIL" ./reference-c ./reference-rust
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
