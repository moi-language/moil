#!/bin/zsh
# Pass the checker produced by benchmark-parity.zsh.
set -eu
checker=${1:-build/parity/check}
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-parity.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
verifyCase() {
    local expected=$1 ratio=$2 result=0
    "$checker" "$work/rows" > "$work/out" || result=$?
    [[ $result == $expected ]] || { cat "$work/out"; exit 1; }
    if [[ $expected != 2 ]]; then grep -qx "ratio_ppm=$ratio" "$work/out"; fi
}
{ repeat 30 print '105,110,100,103'; } > "$work/rows"
verifyCase 0 1050000
{ repeat 30 print '106,110,103,100'; } > "$work/rows"
verifyCase 1 1060000
{ repeat 15 print '91,100,110,111'; } > "$work/rows"
{ repeat 15 print '119,100,110,111'; } >> "$work/rows"
verifyCase 3 1050000
if grep -q '^moi_p50_us=' "$work/out"; then
    grep -qx 'moi_p50_us=91' "$work/out"
    grep -qx 'moi_p95_us=119' "$work/out"
    grep -qx 'moi_p99_us=119' "$work/out"
    grep -qx 'c_p99_us=100' "$work/out"
fi
{ repeat 29 print '100,100,100,100'; } > "$work/rows"
verifyCase 2 0
print '99,100,100' >> "$work/rows"
verifyCase 2 0
print 'PASS parity boundary, regression, inconclusive, short and malformed input'
