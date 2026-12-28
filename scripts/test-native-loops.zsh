#!/bin/zsh
# Differential execution of the Darwin arm64 native loop emitter.
set -eu
root=${0:A:h:h}
cd "$root"
if [[ $(uname -sm) != 'Darwin arm64' ]]; then
    print 'SKIP native loop checks require Darwin arm64'
    exit 0
fi
compiler=${1:-${MOIL:?set MOIL or supply the candidate compiler}}
export MOIL_RUNTIME_ROOT="$root" MOIL_LIBRARY_ROOT="$root/bootstrap/library"
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-loops.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
sdk=$(xcrun --show-sdk-version)
sdkRoot=$(xcrun --show-sdk-path)

buildVariant() {
    local source=$1 dest=$2
    shift 2
    "$compiler" build "$source" "${OPT:--O3}" "$@" --emit-asm aarch64-apple-darwin -o "$dest.s"
    as -arch arm64 "$dest.s" -o "$dest.o"
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$sdkRoot" \
        -lSystem -e _main "$dest.o" -o "$dest"
}

compareCase() {
    local name=$1 expected=$2 mode=$3 index=$4 variant rc
    local -a args
    args=()
    if [[ -n $mode ]]; then args=("$mode"); fi
    for variant in ordinary optimized; do
        rc=0
        MOIS_MEMORY_REPORT=1 "$work/$variant" "${args[@]}" >"$work/$variant.out" 2>"$work/$variant.err" || rc=$?
        if (( rc != expected )); then
            cat "$work/$variant.out" "$work/$variant.err" >&2
            print -u2 "$name $variant $mode expected $expected, received $rc"
            exit 1
        fi
        if (( expected == 70 )); then
            printf 'runtime error: array index out of bounds: %s\n' "$index" | cmp - "$work/$variant.out"
        else
            grep -q 'live blocks 0, live bytes 0' "$work/$variant.err"
        fi
    done
    cmp "$work/ordinary.out" "$work/optimized.out"
    print "PASS $name ${mode:-result}"
}

for name in nativeLoopSum nativeLoopGuards; do
    fixture=bootstrap/fixtures/projects/$name/Main.moi
    buildVariant "$fixture" "$work/ordinary" --no-native-loops
    buildVariant "$fixture" "$work/optimized"
    if grep -q 'Lmois_fast_loop_' "$work/ordinary.s"; then
        print -u2 "unexpected optimized loop with --no-native-loops in $name"
        exit 1
    fi
    if [[ $name == nativeLoopSum ]]; then
        header=$(sed -n 's/^Lmois_fast_loop_\(Lsn[0-9]*_[0-9]*\):$/\1/p' "$work/optimized.s")
        if [[ -z $header ]] || ! grep -Eq " (cbz|cbnz) x[0-9]+, ${header}_entry$" "$work/optimized.s"; then
            print -u2 "missing forward jump to the optimized loop in $name"
            exit 1
        fi
        grep -q " b ${header}$" "$work/optimized.s"
    fi
    compareCase "$name" 42 '' ''
done
compareCase nativeLoopGuards 70 negative -1
compareCase nativeLoopGuards 70 past 2
compareCase nativeLoopGuards 70 empty 0

# Compare signed values, wide intermediates, unaligned starts, zero trips
# and every vector tail with the ordinary lowering.
if [[ ${OPT:--O3} == -O2 || ${OPT:--O3} == -O3 ]]; then
    for variant in ordinary optimized; do
        flags=()
        if [[ $variant == ordinary ]]; then flags=(--no-native-loops); fi
        buildVariant benchmarks/workloads/verify/Main.moi "$work/$variant" "${flags[@]}"
    done
    grep -q '_vector:$' "$work/optimized.s"
    if grep -q '_vector:$' "$work/ordinary.s"; then
        print -u2 'unexpected vector group with native loops disabled'
        exit 1
    fi
    compareCase vectorTails 0 '' ''
fi
