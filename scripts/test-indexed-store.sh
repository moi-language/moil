#!/bin/sh
# Exercise the same source through the VM and native task completion paths.
set -eu
compiler=${1:-moil}
root=$(CDPATH= cd "$(dirname "$0")/.." && pwd)
fixture=$root/bootstrap/fixtures/projects/indexedStore/Main.moi
work=$(mktemp -d "${TMPDIR:-/tmp}/indexed-store.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export MOIL_RUNTIME_ROOT=$root MOIL_LIBRARY_ROOT=$root/bootstrap/library
if [ "$(uname -sm)" = "Darwin arm64" ]; then
    "$compiler" build "$fixture" --emit-asm aarch64-apple-darwin -o "$work/check.s"
    as -arch arm64 "$work/check.s" -o "$work/check.o"
    sdk=$(xcrun --show-sdk-version)
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
        -lSystem -e _main "$work/check.o" -o "$work/check"
else
    "$compiler" build "$fixture" --native -o "$work/check"
fi
checkBounds() {
    mode=$1
    index=$2
    shift 2
    result=0
    "$@" "$mode" > "$work/output" || result=$?
    if [ "$result" != 70 ]; then
        echo "expected status 70 for $mode, received $result" >&2
        exit 1
    fi
    printf 'runtime error: array index out of bounds: %s\n' "$index" | cmp - "$work/output"
}
for engine in vm native; do
    if [ "$engine" = vm ]; then set -- "$compiler" run "$fixture"
    else set -- "$work/check"
    fi
    "$@"
    "$@" childValid
    checkBounds negative -1 "$@"
    checkBounds past 3 "$@"
    checkBounds empty 0 "$@"
    checkBounds childNegative -42 "$@"
    checkBounds childPast 300 "$@"
    checkBounds childMinimum -2147483648 "$@"
    checkBounds childMaximum 2147483647 "$@"
    echo "PASS $engine indexed stores"
done
MOIS_MEMORY_REPORT=1 "$work/check" 2>"$work/memory"
grep -q 'live blocks 0, live bytes 0' "$work/memory"
