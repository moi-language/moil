#!/bin/zsh
set -eu
cd "${0:A:h:h}"
if [[ $(uname -sm) != 'Darwin arm64' ]]; then
    print 'SKIP Darwin arm64 required for SIMD checks'
    exit 0
fi
compiler=${1:-${MOIL:?supply a native compiler}}
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-vector.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
fixture=benchmarks/workloads/verify/Main.moi
sdk=$(xcrun --show-sdk-version)
for mode in ordinary vector; do
    flags=()
    if [[ $mode == ordinary ]]; then flags=(--no-native-loops); fi
    "$compiler" build "$fixture" -O3 $flags --emit-asm aarch64-apple-darwin -o "$work/$mode.s"
    if [[ $mode == vector ]]; then
        grep -Eq '^Lmois_fast_loop_.*_vector:$' "$work/$mode.s"
    elif grep -q '^Lmois_fast_loop_' "$work/$mode.s"; then
        exit 1
    fi
    as -arch arm64 "$work/$mode.s" -o "$work/$mode.o"
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
        -lSystem -e _main "$work/$mode.o" -o "$work/$mode"
    MOIS_MEMORY_REPORT=1 "$work/$mode" 2>"$work/$mode.err"
    grep -q 'live blocks 0, live bytes 0' "$work/$mode.err"
done
print 'PASS scalar and vector stores, signed division, induction, 64-bit lanes and all tails'
