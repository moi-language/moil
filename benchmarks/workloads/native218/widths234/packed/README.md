# Frame-private signed integer arrays (#234)

The native backend specializes a dominating integer literal bound to
a fresh local at function entry. Only length, immediate or local indexed
reads, and in-range literal stores qualify. Each possible stored value
must fit the chosen signed stride. A wide value widens the whole buffer.
The copy lives below the locals in an aligned frame region of at most
512 bytes. A read restores the ordinary payload and tag. An invalid
read returns void, as in the tagged emitter. No packed pointer escapes.

A branch into a fused use, back edge, second binding, dynamic store,
alias, ownership transfer, growth, slice or serialization via a call
keeps the original representation. The limit is a stack budget, not
an array length restriction. -O0, -O1, -Os and --no-native-loops retain
the original backend. Run scripts/test-native-loops.zsh on Darwin ARM64
with a native compiler to exercise both paths.

## Exploratory measurement

Darwin 25.5.0 arm64 at -O2. CPU and VM identity unavailable. Main.moi
performs 40000 calls, checks the sum 330000 and exits zero. Build with
the candidate and control 51faeb1b, then assemble and link on Darwin.
Each paired.csv row records candidate and control process times in
microseconds measured with Python monotonic_ns around check_output.
Four warmup pairs precede 100 measured pairs with alternating order.
The native checker used 10000 paired resamples. Median ratio 0.212916
[0.198167, 0.222028]. Runtime peak heap fell from 320 to 0 bytes,
with zero live bytes on exit. This excludes stack storage and RSS.

The scalar, array and audio benchmarks still use their existing paths
and produce identical -O2 and -O3 assembly to cf6057d. This measurement
does not establish C parity. Linux ARM64 and x86-64 were cross-assembled
only. Both native compiler generations matched byte for byte.
