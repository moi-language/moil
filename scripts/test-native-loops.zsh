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
        MOI_MEMORY_REPORT=1 "$work/$variant" "${args[@]}" >"$work/$variant.out" 2>"$work/$variant.err" || rc=$?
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
    if grep -q 'Lmoi_fast_loop_' "$work/ordinary.s"; then
        print -u2 "unexpected optimized loop with --no-native-loops in $name"
        exit 1
    fi
    if [[ $name == nativeLoopSum ]]; then
        header=$(sed -n 's/^Lmoi_fast_loop_\(Lsn[0-9]*_[0-9]*\):$/\1/p' "$work/optimized.s")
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

# A packed local cannot escape into the tagged runtime. Both element
# widths must preserve signed values and the ordinary memory contract.
if [[ ${OPT:--O3} == -O2 || ${OPT:--O3} == -O3 ]]; then
    for fixture in bootstrap/fixtures/projects/nativePacked/Main.moi bootstrap/fixtures/TypedCfgArrayWidths.moi; do
        buildVariant "$fixture" "$work/ordinary" --no-native-loops
        buildVariant "$fixture" "$work/optimized"
        if grep -Eq '_packed[48]:$' "$work/ordinary.s"; then exit 1; fi
        if [[ $fixture == *nativePacked* ]]; then
            grep -q '_packed4:$' "$work/optimized.s"
            grep -q '_packed8:$' "$work/optimized.s"
            compareCase packed 0 '' ''
        else
            # The array is passed to a mutating function.
            if grep -Eq '_packed[48]:$' "$work/optimized.s"; then exit 1; fi
            compareCase escaped 42 '' ''
        fi
    done
fi

if [[ ${OPT:--O3} == -O2 || ${OPT:--O3} == -O3 ]]; then
    fixture=bootstrap/fixtures/projects/nativeArrayTags/Main.moi
    buildVariant "$fixture" "$work/ordinary" --no-native-loops
    buildVariant "$fixture" "$work/optimized"
    # Inspect only the three packed functions, excluding runtime code.
    # The overwritten and dynamic cases must both keep their guards.
    awk '
        /_packed4:$/ { active = 1; functions++ }
        active && /cmp x3, #1$/ { tags++ }
        active && /cmp x2, #3$/ { bounds++; active = 0 }
        END { exit !(functions == 3 && tags == 2 && bounds == 3) }
    ' "$work/optimized.s"
    compareCase arrayTags 0 '' ''
fi
