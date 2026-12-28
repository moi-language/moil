#!/bin/sh
# macOS arm64. Build the benchmark with the current native stack ABI.
set -eu
cd "$(dirname "$0")/.."
: "${MOIL:?Set MOIL to the native compiler path}"
test "$(uname -sm)" = 'Darwin arm64'
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
out=build/coreaudio
mkdir -p "$out"
src=benchmarks/coreaudio
"$MOIL" build "$src/dsp/Main.moi" -O3 --emit-asm aarch64-apple-darwin -o "$out/dsp.s"
# Fail closed on function order / entry point changes.
grep -qx '    bl _mois_fn_1' "$out/dsp.s"
sed -n '/^_mois_fn_1:$/,/^_mois_fn_2:$/p' "$out/dsp.s" | grep -qx '    bl _mois_fn_0'
sed 's/_main$/_benchmarkMain/' "$out/dsp.s" | sed 's/^_main:$/_benchmarkMain:/' >"$out/kernel.s"
cat "$src/call.s" >>"$out/kernel.s"
clang -arch arm64 -O2 -Wall -Werror "$out/kernel.s" "$src/device.c" -framework CoreAudio -o "$out/device"
"$MOIL" build "$src/metrics/Main.moi" --emit-asm aarch64-apple-darwin -o "$out/metrics.s"
clang -arch arm64 "$out/metrics.s" -o "$out/metrics"
"$MOIL" build "$src/load/Main.moi" -O3 --emit-asm aarch64-apple-darwin -o "$out/load.s"
clang -arch arm64 "$out/load.s" -o "$out/load"
shasum -a 256 < "$MOIL" > "$out/compiler.sha256"
