#!/bin/sh
# Synthetic only. No device access, no changes to the system audio setup.
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
bin=build/coreaudio
"$bin/device" synthetic "$work/trace"
check() {
    expected=$1
    shift
    actual=0
    "$bin/metrics" "$@" >"$work/report" || actual=$?
    if test "$actual" != "$expected"; then cat "$work/report"; exit 1; fi
}
status=0
"$bin/metrics" synthetic "$work/trace" >"$work/timing" || status=$?
cat "$work/timing"
grep -qx 'moi_heap_used=0' "$work/timing"
grep -qx 'checksum=15478' "$work/timing"
grep -qx 'blocks=675000' "$work/timing"
check 2 physical "$work/trace"
head -c 24 "$work/trace" >"$work/short"
check 2 synthetic "$work/short"
# Inject a missed deadline, a skipped sample, an overload and heap usage.
printf '\377\377\377\177' | dd of="$work/trace" bs=1 seek=24 conv=notrunc 2>/dev/null
for offset in 12 20 36; do
    printf '\001' | dd of="$work/trace" bs=1 seek=$offset conv=notrunc 2>/dev/null
done
check 1 synthetic "$work/trace"
grep -qx 'discontinuities=1' "$work/report"
grep -qx 'overloads=1' "$work/report"
grep -qx 'moi_heap_used=1' "$work/report"
grep -Eq '^misses=[1-9][0-9]*$' "$work/report"
echo 'PASS synthetic checksum, heap check, trace integrity and fault reporting'
exit "$status"
