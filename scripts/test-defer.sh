#!/usr/bin/env bash
set -euo pipefail
compiler=${1:-moil}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export TEMP="$tmp"
if command -v cygpath >/dev/null; then export TEMP="$(cygpath -w "$tmp")"; fi
fixture=bootstrap/fixtures/Defer.moi
checkTrace() {
    local status=0
    "$@" >"$tmp/trace" || status=$?
    if [[ $status != 42 ]]; then cat "$tmp/trace"; echo "defer returned $status" >&2; exit 1; fi
    printf '42\ndone\n' >"$tmp/expected"
    tr -d '\r' <"$tmp/trace" | cmp "$tmp/expected" -
}
checkTrace "$compiler" run "$fixture"
for mode in debug balanced speed size; do
    "$compiler" build "$fixture" --opt "$mode" -o "$tmp/$mode.mlbc"
    checkTrace "$compiler" "$tmp/$mode.mlbc" run
done
reject() {
    printf 'package example\nfunc finish() {}\nfunc take(n: int) {}\nfunc main(): int { defer %s; return 42 }\n' "$1" >"$tmp/Invalid.moi"
    if "$compiler" check "$tmp/Invalid.moi" >"$tmp/error" 2>&1; then
        echo "accepted invalid defer $1" >&2
        exit 1
    fi
    grep -Fq "error[MOISL$2]" "$tmp/error" || { cat "$tmp/error"; exit 1; }
}
reject 'finish()' 4048
"$compiler" analyze "$tmp/Invalid.moi" >"$tmp/analysis" || test "$?" = 1
grep -Fq '"code":4048' "$tmp/analysis"
reject 'take(1)' 4048
reject 'take' 4006
reject '42' 4048
reject '{}' 4048
reject '{ finish() finish() }' 4048
if [[ ${2:-} == --linux ]]; then
    "$compiler" build "$fixture" --emit-asm x86_64-unknown-linux-gnu -o "$tmp/defer.s"
    as "$tmp/defer.s" -o "$tmp/defer.o"
    ld -static -e _start "$tmp/defer.o" -o "$tmp/defer"
    MOIS_MEMORY_REPORT=1 checkTrace "$tmp/defer" 2>"$tmp/report" || { cat "$tmp/report"; exit 1; }
    grep -Fq 'live blocks 0, live bytes 0' "$tmp/report"
fi
echo 'PASS defer'
