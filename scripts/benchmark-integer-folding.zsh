#!/bin/zsh
# Compare identical integer-phase loops from two native compilers.
set -eu
zmodload zsh/datetime
if (( $# != 2 )); then
    print -u2 "usage: $0 baseline-moil candidate-moil"
    exit 2
fi
root=${0:A:h:h}
work=$(mktemp -d "${TMPDIR:-/tmp}/integerFold.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export MOIL_RUNTIME_ROOT=$root MOIL_LIBRARY_ROOT=$root/bootstrap/library
sourceFile=$root/bootstrap/fixtures/projects/integerFold/Main.moi
buildLoop() {
    local compiler=$1 program=$2
    "$compiler" build "$sourceFile" --opt balanced -o "$program.mlbc"
    if [[ $(uname -sm) == 'Darwin arm64' ]]; then
        local sdk=$(xcrun --show-sdk-version)
        "$compiler" build "$sourceFile" --opt balanced --emit-asm aarch64-apple-darwin -o "$program.s"
        as -arch arm64 "$program.s" -o "$program.o"
        ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
            -lSystem -e _main "$program.o" -o "$program"
    else
        "$compiler" build "$sourceFile" --opt balanced --native -o "$program"
    fi
    [[ $("$program") == 46380 ]] || exit 1
    print -u2 "${program:t} bytes=$(wc -c <"$program.mlbc")"
}
buildLoop "$1" "$work/baseline" >&2
buildLoop "$2" "$work/candidate" >&2
runs=${RUNS:-15}
[[ $runs == <1-> ]] || exit 2
print 'run,program,seconds,checksum'
for ((round=1;round<=runs;round++)); do
    programs=(baseline candidate)
    if (( round % 2 == 0 )); then programs=(candidate baseline); fi
    for name in $programs; do
        start=$EPOCHREALTIME
        "$work/$name" >"$work/out"
        stop=$EPOCHREALTIME
        result=$(<"$work/out")
        [[ $result == 46380 ]] || exit 1
        printf '%d,%s,%.6f,%s\n' "$round" "$name" "$((stop - start))" "$result"
    done
done
