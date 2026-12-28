#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
compiler=${1:?expected compiler}
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-report.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
cat >"$work/Main.moi" <<'MOI'
package report
func main(): int { return (7 + 5) * 3 }
MOI
buildReport() {
    "$compiler" build "$work/Main.moi" "$@" -o "$work/report.mlbc"
}
checkProfile() {
    buildReport --opt "$2"
    cp "$work/report.mlbc" "$work/plain.mlbc"
    buildReport "$1" --optimization-report=json >"$work/result"
    cmp "$work/plain.mlbc" "$work/report.mlbc"
    size=$(wc -c <"$work/plain.mlbc" | tr -d ' ')
    test "$(wc -l < "$work/result")" -eq 1
    grep -Eq "^\\{\"schemaVersion\":1,\"profile\":$3,\"verifiedInstructions\":[1-9][0-9]*,\"foldedOperations\":$4,\"imageBytes\":$size,\"genericInstances\":[0-9]+,\"warnings\":\\[\\]\\}$" "$work/result"
    buildReport "$1" --optimization-report=json >"$work/repeat"
    cmp "$work/result" "$work/repeat"
}
checkProfile -O0 debug 0 0
checkProfile -O1 balanced 1 2
checkProfile -O2 balanced 1 2
checkProfile -O3 speed 2 2
checkProfile -Os size 3 2
emitNative() {
    "$compiler" build "$work/Main.moi" --emit-asm aarch64-apple-darwin "$@" -o "$work/report.s"
}
emitNative -O3
cp "$work/report.s" "$work/plain.s"
emitNative -O0 --opt balanced -O3 --optimization-report=json >"$work/native"
cmp "$work/plain.s" "$work/report.s"
test "$(wc -l < "$work/native")" -eq 1
grep -q '"profile":2,.*"imageBytes":[1-9]' "$work/native"
buildReport --stats >"$work/stats"
grep -qx 'Integer operations folded 2' "$work/stats"
cp "$work/report.mlbc" "$work/folded.mlbc"
buildReport --optimization-report --no-integer-folding >"$work/noFold"
grep -qx 'Integer operations folded 0' "$work/noFold"
test "$(wc -c < "$work/report.mlbc")" -gt "$(wc -c < "$work/folded.mlbc")"
for file in report folded; do
    status=0
    "$compiler" "$work/$file.mlbc" run || status=$?
    test "$status" -eq 36
done
status=0
buildReport --stats --optimization-report=json >"$work/invalid" || status=$?
test "$status" -eq 2
echo 'PASS profile aliases, JSON invariance, deterministic counters, disabling folding and report conflicts'
