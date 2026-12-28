# Guarded loop measurements for #218

The [measurement protocol](../native-c.md) records the elapsed time of
whole programs in microseconds. Each row is one pair. All programs produced
the expected checksum. The bootstrap uses the median of the two central
values for even sample counts. The p50 field uses the lower nearest rank.

The macOS ARM64 measurements use the clean e90e3d7 source tree and Apple
Clang 21.0.0. The Linux ARM64 run used the same candidate binary on an
in-progress tree before commit, in an Ubuntu guest with GCC 13.3. These
are exploratory measurements on a shared machine. CPU identification was
unavailable to the Darwin script. The Linux guest had an unstable wall
clock. Only CLOCK_MONOTONIC data appears here. The AMD64 emulation checks
provide no latency evidence.

| Host | Tier | Workload | Moi / C median | 95% interval | 5% threshold |
|---|---|---|---:|---|---|
| macOS | O2 | Scalar | 1.001 | 0.947–1.095 | Inconclusive |
| macOS | O2 | Array | 2.145 | 2.117–2.168 | Miss |
| macOS | O2 | Audio | 1.029 | 1.024–1.036 | Pass |
| macOS | O3 | Scalar | 1.020 | 1.003–1.040 | Pass |
| macOS | O3 | Array | 2.312 | 2.262–2.360 | Miss |
| macOS | O3 | Audio | 1.036 | 1.026–1.119 | Inconclusive |
| Linux guest | O2 | Scalar | 1.005 | 0.965–1.053 | Inconclusive |
| Linux guest | O2 | Array | 2.492 | 2.365–2.677 | Miss |
| Linux guest | O2 | Audio | 1.039 | 0.993–1.079 | Inconclusive |

Every Moi,C file has 100 pairs after four warmups in alternating order.
No comparison established a lower median than C at 95% confidence.
The array loop still processes 64-bit tagged values and checks element
tags in groups. The C reference stores contiguous 32-bit integers.

The previous directory compares two Moi builds on macOS at explicit -O2.
Its columns are candidate and previous Moi in microseconds. The previous
compiler had SHA-256 a2ac366c7a8e0ba89b396acc71014dd46f4b587502a66b4f919e3eb65ce082e1.
These 30 pairs used the same timer, checksum checks and alternating order
after four warmup pairs. Previous median divided by candidate median was
3.85 for scalar, 7.49 for array and 5.20 for audio. These measurements
cover neither time per audio callback nor system-wide performance.
