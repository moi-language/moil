#!/bin/zsh
# Each capture is validated in Moi. Only physical mode can qualify.
set -eu
setopt pipefail
unsetopt bgnice
cd "${0:A:h:h}"
mode=${1:-}
if [[ $mode != physical && $mode != smoke && $mode != synthetic ]] ||
   (( $# > 2 )) || { (( $# == 2 )) && [[ ${2:-} != --negotiate || $mode == synthetic ]]; }; then
    print -u2 'usage: scripts/qualify-coreaudio.zsh synthetic | (smoke | physical) [--negotiate]'
    exit 2
fi
bin=build/coreaudio
work=$(mktemp -d "$bin/$mode.XXXXXXXX")
print "results=$work"
typeset -a children deviceArgs
children=()
deviceArgs=()
if (( $# == 2 )); then deviceArgs=(--negotiate); fi
stopWorkers() {
    local child
    for child in "${children[@]}"; do
        kill -TERM "$child" 2>/dev/null || true
        wait "$child" 2>/dev/null || true
    done
    children=()
}
trap stopWorkers EXIT
trap 'exit 2' INT HUP TERM
workers=$(getconf _NPROCESSORS_ONLN)
[[ $workers == <1-1024> ]] || exit 2
{
    git rev-parse HEAD
    uname -smr
    print "mode=$mode cpu_workers=$workers io_workers=1 negotiate=${#deviceArgs}"
    print 'compiler SHA-256'
    cat "$bin/compiler.sha256"
    shasum -a 256 "$bin/device" "$bin/metrics" "$bin/load"
} >"$work/metadata.txt"
if [[ $mode != synthetic ]]; then
    code=0
    "$bin/device" probe >"$work/before.txt" || code=$?
    cat "$work/before.txt"
    if (( code != 0 && (code != 3 || !${#deviceArgs}) )); then exit "$code"; fi
fi
if [[ $mode != smoke ]]; then
    dd if=/dev/zero bs=1048576 count=1 2>/dev/null | LC_ALL=C tr '\000' x >"$work/source"
fi
startWorker() {
    local kind=$1 ready="$work/$scenario.${#children}.ready"
    "$bin/load" "$kind" "$work/source" "$ready" &
    children+=($!)
    for tick in {1..100}; do
        if [[ -s $ready && $(<"$ready") == "$kind" ]]; then return 0; fi
        sleep 0.05
    done
    print -u2 "$kind worker failed to start"
    exit 2
}
scenarios=(idle cpu io mixed)
if [[ $mode == smoke ]]; then scenarios=(idle); fi
failed=0
for scenario in $scenarios; do
    print "scenario=$scenario"
    if [[ $scenario == cpu || $scenario == mixed ]]; then
        for ((i=0;i<workers;i++)); do startWorker cpu; done
    fi
    if [[ $scenario == io || $scenario == mixed ]]; then startWorker io; fi
    trace="$work/$scenario.bin"
    code=0
    "$bin/device" "$mode" "$trace" "${deviceArgs[@]}" >"$work/$scenario.capture" || code=$?
    cat "$work/$scenario.capture"
    for child in "${children[@]}"; do
        if ! kill -0 "$child" 2>/dev/null; then
            print -u2 "worker stopped during $scenario"
            code=2
        fi
    done
    stopWorkers
    if [[ $mode != synthetic ]]; then
        probe=0
        "$bin/device" probe >"$work/$scenario.after" || probe=$?
        if (( probe != 0 && probe != 3 )) || ! cmp "$work/before.txt" "$work/$scenario.after"; then
            print -u2 'output settings changed'
            exit 2
        fi
    fi
    if (( code )); then exit "$code"; fi
    "$bin/metrics" "$mode" "$trace" >"$work/$scenario.metrics" || code=$?
    cat "$work/$scenario.metrics"
    if (( code == 1 )); then failed=1
    elif (( code )); then exit "$code"; fi
    shasum -a 256 "$trace" >>"$work/traces.sha256"
done
if (( failed )); then exit 1; fi
if [[ $mode == physical ]]; then print 'PASS physical matrix'
else print "PASS $mode only"; fi
