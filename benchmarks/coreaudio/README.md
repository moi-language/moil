# CoreAudio deadline measurements on macOS arm64

Tracked by [#215](https://github.com/moi-language/moil/issues/215). This harness uses
a 128-sample recursive integer filter in Moi. It retains the low-pass state between
calls. Input is generated in the kernel to avoid microphone access. Physical output
buffers are filled with silence. The probe and default modes leave audio settings unchanged.

Build from the repository root with a native compiler matching the checkout.

```sh
MOIL=/absolute/path/to/moil scripts/build-coreaudio.sh
scripts/test-coreaudio.sh
build/coreaudio/device probe
```

The synthetic test runs 675,000 calls back to back without a device. Exit 1
indicates a timing or safety failure even if all fault detection tests pass.
The read-only probe returns 2 for unavailable hardware or API errors, 3 for an
incompatible default output and 0 for a built-in PCM output at 48 kHz and 128
frames. A sandbox can hide devices. The probe and physical run require host access.

For outputs with a different quantum, append `--negotiate` to the device
command to temporarily request 128 frames. This affects other applications
using that output. Restoration is checked after normal completion, API
errors and handled INT, TERM and HUP signals. An uncatchable termination
or device removal can prevent restoration. Verify with the probe afterward.

Run a one-second physical smoke check before qualification.

```sh
build/coreaudio/device smoke build/coreaudio/short.bin --negotiate &&
    build/coreaudio/metrics smoke build/coreaudio/short.bin
```

On a compatible device run one test under each of idle, CPU, I/O and mixed
loads. Use a fresh destination for each run. Keep the device, OS, hardware,
load recipes and compiler revision with the traces.

```sh
trace=build/coreaudio/idle.bin
build/coreaudio/device physical "$trace" &&
    build/coreaudio/metrics physical "$trace"
```

The ABI adapter bridges CoreAudio, the Mach clock and the Moi entry point.
It prefaults the trace before starting and writes it after stopping. A change
in sample rate, stream format or quantum invalidates the run. The arm64
shim expects the first function to be the two-integer kernel and the second
to be its test caller. Recheck the ABI after compiler or runtime changes.

The physical Moi checker requires all 675,000 blocks (30 minutes at nominal rate),
expected final filter state, zero overloads, zero discontinuities, zero Moi
heap use and zero deadlines missed. Callback duration includes output clearing
and DSP. Reported delay starts at the host timestamp supplied as CoreAudio's
current time. The duration plus positive start delay must fit in 2,666,666 ns.
Jitter measures absolute deviation of consecutive start intervals from the
rounded period. The kernel's private peak heap counter includes warmup and
detects transient Moi allocations. It cannot detect OS allocations or prove
device latency. Do not use a synthetic pass as physical qualification.

## Development evidence

On Darwin arm64 with compiler aac5763, the built-in stereo output reported
48 kHz and 512 frames. The probe exited 3 as expected. A silent smoke run
negotiated 128 frames and the subsequent probe verified restoration of 512.
The 375 calls had a median of 6,334 ns, p95 of 7,709 ns, p99 of 8,625 ns
and maximum of 10,375 ns. No Moi heap use or duration-based misses were
observed. One overload and one discontinuity between the first two callbacks
(38,332,209 ns interval) failed the smoke gate. The physical checker also
rejected this short trace as qualification data. The four 30-minute runs
remain outstanding.

The synthetic run recorded 675,000 blocks, final state 15478, no Moi heap
use, median 4,250 ns, p95 4,667 ns, p99 5,459 ns, p99.9 20,875 ns and
maximum 280,084 ns. An earlier build recorded a 3,734,875 ns outlier
and failed. Truncated input, mismatched mode and injected faults were detected.

### Startup isolation

Waiting for 20 consecutive 50 ms stable output probes before starting
alone still gave a 25.815 ms first interval on a quiet host. Requesting
a future start directly on an inactive output failed. The current adapter
starts the device timebase without a callback and requests the nearest
supported future output time before starting the Moi IOProc. Overload
observation spans both phases. No callback or overload is discarded.
Timing support is required from the device.

The repeated 375-block run at 128 frames had zero sample discontinuities,
zero DSP misses, zero Moi heap usage, p50 2,750 ns, p95 3,375 ns,
p99 8,667 ns, maximum 9,125 ns and maximum jitter 31,542 ns. The one
overload arrived before the first callback completed. It still counts
against the gate, which exited 1. The output returned to 512 frames.

The final synthetic repeat under variable host load reported p50 3,542 ns,
p95 5,709 ns, p99 6,834 ns, p99.9 59,959 ns, max 4,617,292 ns and six
deadline misses. All trace fault checks passed. The earlier zero-miss
synthetic result is not reproducible under all loads.

## Reproducible load matrix

The build script uses the speed profile for the DSP and load generator.
Run the following commands separately after the build. The first runs
the synthetic matrix without touching audio devices. The second checks
375 silent physical callbacks. The last records four 30-minute runs.
The physical commands use the existing device settings by default.

```sh
scripts/qualify-coreaudio.zsh synthetic
scripts/qualify-coreaudio.zsh smoke
scripts/qualify-coreaudio.zsh physical
```

Only append `--negotiate` to smoke or physical when a temporary change
of device quantum is acceptable. The script compares the post-run probe
with the initial probe after each physical capture. Check the output
settings manually if a capture is interrupted.

The idle case launches no background workers. The CPU case launches
one independent Moi integer recurrence per logical CPU. The I/O case
repeatedly reads a 1 MiB file through Moi's whole-file API, allowing
OS caching. The mixed case runs both. A worker signals readiness after
a successful iteration. Premature worker exit invalidates the run.
The script stores device probes, tool hashes, Git revision, per-load
traces, checksums and reports in a fresh directory under `build/coreaudio`.
Timing failures are retained through the remaining cases and return 1.
Missing hardware, an incompatible format or incomplete traces abort
qualification. Only a complete physical run can report physical success.

### Development check with the 2d2496b compiler

Darwin 25.5.0 arm64, eight logical CPUs, compiler SHA-256
`9e18d41f379c864b6ea7e52fc02fb2aefa99bb01a80876bec2f8be4ffbee8b54`.
The built-in output reported stereo at 48 kHz and 512 frames outside
the sandbox. The default smoke check refused that configuration (exit 3).
The synthetic matrix returned 1. All four 675,000-block traces had
checksum 15478 and zero Moi heap use.

| Synthetic load | p99 ns | Maximum ns | Missed deadlines |
|---|---:|---:|---:|
| Idle | 375 | 315584 | 0 |
| CPU | 584 | 23592917 | 16 |
| I/O | 542 | 150459 | 0 |
| Mixed | 584 | 16900750 | 8 |

These are back-to-back wall-clock durations on a normal process thread,
including time when that thread was descheduled. The physical callback
runs under a different scheduling policy and still requires measurement.
