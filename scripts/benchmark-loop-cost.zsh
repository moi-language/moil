#!/bin/zsh
set -eu
zmodload zsh/datetime
zmodload zsh/mathfunc
root=${0:A:h:h}
cd "$root"
: ${MOIL:?set MOIL to the native compiler}
runs=${RUNS:-36}
[[ $runs == <30-1000> ]] || exit 2
work=$(mktemp -d "${TMPDIR:-/tmp}/moil-loop.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export MOIL_RUNTIME_ROOT=$root MOIL_LIBRARY_ROOT=$root/bootstrap/library
fixture=benchmarks/loop-cost/Main.moi
if [[ $(uname -sm) == 'Darwin arm64' ]]; then
    sdk=$(xcrun --show-sdk-version)
    "$MOIL" build "$fixture" "$@" --emit-asm aarch64-apple-darwin -o "$work/loop.s" >&2
    as -arch arm64 "$work/loop.s" -o "$work/loop.o"
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
        -lSystem -e _main "$work/loop.o" -o "$work/loop"
else
    "$MOIL" build "$fixture" "$@" --native -o "$work/loop" >&2
fi
print -u2 "revision=$(git rev-parse HEAD) host=$(uname -smr) runs=$runs warmups=1"
shasum -a 256 < "$MOIL" >&2
shasum -a 256 < "$work/loop" >&2
modes=(scalar arithmetic read write guard length)
checks=(266338304 265780887 266338304 266338304 266338304 266338304)
for ((k=1;k<=6;k++)); do
    [[ $("$work/loop" "$modes[k]") == "$checks[k]" ]] || exit 2
done
print 'round,mode,iterations,microseconds,checksum'
for ((r=0;r<runs;r++)); do
    for ((j=0;j<6;j++)); do
        k=$((1+(r+(r/6%2 ? 6-j : j))%6))
        start=$EPOCHREALTIME
        "$work/loop" "$modes[k]" > "$work/out"
        stop=$EPOCHREALTIME
        actual=$(<"$work/out")
        [[ $actual == "$checks[k]" ]] || exit 2
        us=$((int((stop-start)*1000000+0.5)))
        (( us > 0 )) || exit 2
        print "$((r+1)),$modes[k],4194304,$us,$actual"
    done
done
