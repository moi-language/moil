#!/bin/sh
# Cross-build with a self-hosted compiler, then run against the target ABI.
set -eu
mode=${1:?expected emit or run}
dir=${2:?expected artifact directory}
triple=${3:?expected target triple}
case "$triple" in
    aarch64-unknown-linux-gnu|x86_64-unknown-linux-gnu) ;;
    *) exit 2 ;;
esac
cases="nativeLoopSum nativeLoopGuards verify"
if [ "$mode" = emit ]; then
    : "${MOIL:?set MOIL to the native compiler}"
    export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
    mkdir -p "$dir"
    for caseName in $cases; do
        source="bootstrap/fixtures/projects/$caseName/Main.moi"
        if [ "$caseName" = verify ]; then source=benchmarks/workloads/verify/Main.moi; fi
        for variant in ordinary speed; do
            set --
            if [ "$variant" = ordinary ]; then set -- --no-native-loops; fi
            "$MOIL" build "$source" "${OPT:--O3}" "$@" --emit-asm "$triple" -o "$dir/$caseName-$variant.s"
        done
    done
    grep -q 'Lmois_fast_loop_' "$dir/nativeLoopSum-speed.s"
    if grep -q 'Lmois_fast_loop_' "$dir/nativeLoopSum-ordinary.s"; then exit 1; fi
    if [ "$triple" = aarch64-unknown-linux-gnu ]; then
        grep -q 'Lmois_fast_loop_.*_vector:' "$dir/verify-speed.s"
    fi
    exit 0
fi
[ "$mode" = run ] || exit 2
cd "$dir"
case "$(uname -sm):$triple" in
    'Linux aarch64:aarch64-unknown-linux-gnu'|'Linux x86_64:x86_64-unknown-linux-gnu')
        assemble=as; link=ld; emulator= ;;
    'Linux aarch64:x86_64-unknown-linux-gnu')
        assemble=x86_64-linux-gnu-as; link=x86_64-linux-gnu-ld; emulator=qemu-x86_64 ;;
    *) exit 2 ;;
esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
compare() {
    name=$1
    expected=$2
    shift 2
    for variant in ordinary speed; do
        rc=0
        MOIS_MEMORY_REPORT=1 timeout 20 $emulator "$work/$name-$variant" "$@" >"$work/$variant.out" 2>"$work/$variant.err" || rc=$?
        if [ "$rc" != "$expected" ]; then
            cat "$work/$variant.out" "$work/$variant.err" >&2
            echo "$name $variant $* expected $expected got $rc" >&2
            exit 1
        fi
        if [ "$expected" = 70 ]; then
            case "$1" in negative) index=-1 ;; past) index=2 ;; empty) index=0 ;; esac
            printf 'runtime error: array index out of bounds: %s\n' "$index" | cmp - "$work/$variant.out"
        else
            grep -q 'live blocks 0, live bytes 0' "$work/$variant.err"
        fi
    done
    cmp "$work/ordinary.out" "$work/speed.out"
    echo "PASS $triple $name $* status $expected"
}
for caseName in $cases; do
    for variant in ordinary speed; do
        base="$caseName-$variant"
        "$assemble" "$base.s" -o "$work/$base.o"
        "$link" -static -e _start "$work/$base.o" -o "$work/$base"
    done
done
compare nativeLoopSum 42
compare nativeLoopGuards 42
for fail in negative past empty; do compare nativeLoopGuards 70 "$fail"; done
compare verify 0
