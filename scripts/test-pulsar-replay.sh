#!/bin/sh
# Run from the checkout root with an executor built from the sources under test.
set -eu
core=${1:?path to moil executor}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unset MOIL_PULSAR_SEED MOIL_PULSAR_TRACE
"$core" build bootstrap/fixtures/projects/pulsarBench/Main.moi -o "$work/bench.mlbc"
"$core" build bootstrap/fixtures/PulsarNestedFailure.moi -o "$work/error.mlbc"
printf pulsar > "$work/input"
"$core" "$work/bench.mlbc" run storage
for workload in create park cpu mixed mutex; do
    "$core" "$work/bench.mlbc" run "$workload" 12 "$work/input"
done
for seed in 0 1 2147483645; do
    for run in a b; do
        MOIL_PULSAR_SEED=$seed MOIL_PULSAR_TRACE=1 "$core" "$work/bench.mlbc" run park 12 \
            2>"$work/$seed.$run"
    done
    cmp "$work/$seed.a" "$work/$seed.b"
    grep -Fxq "pulsar seed $seed" "$work/$seed.a"
    grep '^pulsar run ' "$work/$seed.a" > "$work/$seed.ids"
done
if cmp -s "$work/0.ids" "$work/1.ids"; then echo 'seed did not change scheduling' >&2; exit 1; fi
for seed in -1 1.0 2147483646 42949672960; do
    status=0
    MOIL_PULSAR_SEED=$seed "$core" "$work/bench.mlbc" run create 1 >"$work/out" 2>"$work/err" || status=$?
    test "$status" = 70
    grep -q 'MOIL_PULSAR_SEED' "$work/err"
done
seed=0
while [ "$seed" -lt 100 ]; do
    status=0
    MOIL_PULSAR_SEED=$seed "$core" "$work/error.mlbc" run >"$work/out" 2>&1 || status=$?
    test "$status" = 70
    printf 'runtime error: pop from empty array\n' | cmp - "$work/out"
    seed=$((seed+1))
done
echo 'Pulsar VM replay and failure order passed'
