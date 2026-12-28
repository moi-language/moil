# Signed array widths in typed CFG (#234)

Exploratory Darwin 25.5.0 arm64 measurements against cf6057d with Apple
Clang 21.0.0. CPU model and virtualization were unavailable. The compiler
was built with scripts/build-native-benchmark-compiler.sh. Successive
self-hosted assembly files matched. Both compiler binaries are 9107688
bytes. Tagged storage and the bytecode format are unchanged.

Each CSV row contains candidate and reference wall time in microseconds
including process launch. Each series discards four warmup pairs and
alternates order starting with the candidate. The parity checker uses
10000 paired resamples with the second column repeated as all three
references. The results file uses c_* for the reference, including the
control compiler. The measurements ran from the worktree root
after preparing build/control, build/verified and build/check-O{2,3}
with the native C benchmark script in --check mode. The pilot uses
100 pairs. The follow-up uses 1000 pairs for compile.csv. Python subprocess.check_output
and time.monotonic_ns bracket each launch. Output checks are outside the
timer. The compiler receives the source and a fresh .mlbc path.

The pilot interval was 0.946257–1.045465. The follow-up ratio was
1.013885 [1.003930, 1.020682]. This is within the provisional 3% budget
but shows a small slowdown on this input. Investigate before merging.
Physical layout changes and tag removal remain out of scope for this step.

For compilation the input is TypedCfgArrayWidths.moi. Each compiler
must reproduce its own bytecode on every invocation. The bytecode differs
between routes. Both VMs return 42. Mixed widths stay on the general path.
For execution each file has 100 pairs against C. The scalar, array and
audio checksums are 322638, 809917188 and 4211. Control and candidate
produce byte-identical assembly for all six cases. This does not establish
performance for other programs, bootstrap latency, peak RSS or Linux.
