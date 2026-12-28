#!/bin/zsh
# Time checksum-verified native batches. Optional additional arguments are
# independently compiled reference executables with the same stdout contract.
set -eu
zmodload zsh/datetime
if (( $# < 2 )); then
    print -u2 "usage: $0 baseline-moil candidate-moil [reference-executable ...]"
    exit 2
fi
root=${0:A:h:h}
work=$(mktemp -d "${TMPDIR:-/tmp}/audioBlock.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export MOIL_RUNTIME_ROOT=$root MOIL_LIBRARY_ROOT=$root/bootstrap/library
compileBlock() {
    local compiler=$1 executable=$2 fixture=$root/bootstrap/fixtures/projects/$3/Main.moi
    if [[ $(uname -sm) == 'Darwin arm64' ]]; then
        local sdk=$(xcrun --show-sdk-version)
        "$compiler" build "$fixture" --emit-asm aarch64-apple-darwin -o "$executable.s"
        as -arch arm64 "$executable.s" -o "$executable.o"
        ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
            -lSystem -e _main "$executable.o" -o "$executable"
    else
        "$compiler" build "$fixture" --native -o "$executable"
    fi
}
compileBlock "$2" "$work/check" indexedStore >&2
MOIS_MEMORY_REPORT=1 "$work/check" 2>"$work/memory"
grep -q 'live blocks 0, live bytes 0' "$work/memory"
for mode in negative past; do
    rc=0
    "$work/check" "$mode" > "$work/error" || rc=$?
    [[ $rc == 70 ]] || { print -u2 "missing bounds trap for $mode"; exit 1; }
    grep -q 'runtime error:' "$work/error"
done
compileBlock "$1" "$work/baseline" audioBlock >&2
compileBlock "$2" "$work/candidate" audioBlock >&2
shift 2
programs=("$work/baseline" "$work/candidate" "$@")
runs=${RUNS:-15}
[[ $runs == <1-> ]] || exit 2
print -u2 "revision=$(git -C "$root" rev-parse HEAD) host=$(uname -smr) warmups=1 runs=$runs"
for program in "$programs[@]"; do
    shasum -a 256 "$program" >&2
    [[ $("$program") == 4211 ]] || { print -u2 "wrong warmup checksum for $program"; exit 1; }
done
print 'run,program,seconds,checksum'
for ((round=1;round<=runs;round++)); do
    for ((j=1;j<=${#programs};j++)); do
        # Reverse on even trials to balance process launch order.
        k=$j
        if (( round % 2 == 0 )); then k=$(( ${#programs} + 1 - j )); fi
        program=${programs[k]}
        start=$EPOCHREALTIME
        "$program" > "$work/out"
        stop=$EPOCHREALTIME
        result=$(<"$work/out")
        [[ $result == 4211 ]] || { print -u2 "wrong checksum for $program"; exit 1; }
        printf '%d,%s,%.6f,%s\n' "$round" "${program:t}" "$(( stop - start ))" "$result"
    done
done
