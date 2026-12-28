#!/bin/sh
# Run against a native CLI, or --prebuilt DIR for cross-linker output.
set -eu
cli=${1:?path to native Moil driver}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unset MOIL_PULSAR_SEED MOIL_PULSAR_TRACE MOIL_PULSAR_WORKERS
runFixture() {
    perl -e 'alarm 15; exec @ARGV or die $!' "$@"
}
if [ "$cli" = --prebuilt ]; then
    bin=$(cd "${2:?missing fixture directory}" && pwd)
    for fixture in pool cancel pulsarTransfer pulsarJoin pulsarGroup PulsarLarge PulsarNestedFailure PulsarAlias diagnostic; do
        ln -s "$bin/$fixture" "$work/$fixture"
    done
else
    # An enum payload must not smuggle a parent-scoped handle to another arena.
    mkdir "$work/escape"
    printf 'project.name = escape\nproject.version = 0.1.0\nroot.package = example\nsource.dir = .\nlibrary.paths = %s/bootstrap/library\n' "$PWD" >"$work/escape/moislang.properties"
    cat >"$work/escape/Main.moi" <<'EOF'
package example
import moilang.library.concurrency.pulsar.Pulsar
enum Envelope { Handle(Pulsar<int>) }
pulsar func calculate(): int { return 42 }
pulsar func escape(): Envelope { return Envelope.Handle(calculate()) }
func main(): int {
    let job = escape()
    return 0
}
EOF
    status=0
    "$cli" build "$work/escape/Main.moi" --native -o "$work/invalid" >"$work/diagnostic" 2>&1 || status=$?
    test "$status" = 1
    "$cli" build bootstrap/fixtures/projects/pulsarPool/Main.moi --native -o "$work/pool"
    "$cli" build bootstrap/fixtures/projects/pulsarCancellation/Main.moi --native -o "$work/cancel"
    for fixture in pulsarTransfer pulsarJoin pulsarGroup; do
        "$cli" build "bootstrap/fixtures/projects/$fixture/Main.moi" --native -o "$work/$fixture"
    done
    for fixture in PulsarLarge PulsarNestedFailure PulsarAlias; do
        "$cli" build "bootstrap/fixtures/$fixture.moi" --native -o "$work/$fixture"
    done
fi
grep -q MOISL5003 "$work/diagnostic"
for fixture in pulsarTransfer pulsarJoin pulsarGroup; do
    status=0
    runFixture env MOIL_PULSAR_SEED=233 MOIS_MEMORY_REPORT=1 "$work/$fixture" >"$work/out" 2>"$work/err" || status=$?
    test "$status" = 42
    grep -q 'live blocks 0, live bytes 0' "$work/err"
done
for workers in 1 2 8; do
    mkdir "$work/case$workers"
    status=0
    (cd "$work/case$workers" && runFixture env MOIL_PULSAR_WORKERS=$workers MOIS_MEMORY_REPORT=1 "$work/cancel") >"$work/out" 2>"$work/err" || status=$?
    test "$status" = 42
    printf 'released\n' | cmp - "$work/out"
    grep -q 'live blocks 0, live bytes 0' "$work/err"
    status=0
    runFixture env MOIL_PULSAR_WORKERS=$workers MOIS_MEMORY_REPORT=1 "$work/pulsarTransfer" >"$work/out" 2>"$work/err" || status=$?
    test "$status" = 42
    grep -q 'live blocks 0, live bytes 0' "$work/err"
    runFixture env MOIL_PULSAR_WORKERS=$workers MOIS_MEMORY_REPORT=1 "$work/pool" ten > "$work/out" 2> "$work/err"
    printf '42\n' | cmp - "$work/out"
    grep -q 'live blocks 0, live bytes 0' "$work/err"
    runFixture env MOIL_PULSAR_WORKERS=$workers "$work/PulsarLarge" > "$work/out"
    printf '42\n' | cmp - "$work/out"
    status=0
    runFixture env MOIL_PULSAR_WORKERS=$workers "$work/PulsarLarge" fail > "$work/out" || status=$?
    test "$status" = 70
    printf 'runtime error: pop from empty array\n' | cmp - "$work/out"
    status=0
    runFixture env MOIL_PULSAR_WORKERS=$workers "$work/PulsarAlias" > "$work/out" || status=$?
    test "$status" = 7
    printf '42\n' | cmp - "$work/out"
done
for seed in 0 1 2147483645; do
    for run in a b; do
        runFixture env MOIL_PULSAR_SEED=$seed MOIL_PULSAR_TRACE=1 "$work/pool" one > "$work/out" 2>"$work/$seed.$run"
        printf '42\n' | cmp - "$work/out"
    done
    cmp "$work/$seed.a" "$work/$seed.b"
    grep -Fxq "pulsar seed $seed" "$work/$seed.a"
    awk '/^pulsar run / { if ($3 < 1 || $3 > 1000 || seen[$3]++) exit 1; print $3; n++ }
         END { if (n != 1000) exit 1 }' "$work/$seed.a" > "$work/$seed.ids"
done
if cmp -s "$work/0.ids" "$work/1.ids"; then echo 'seed did not change scheduling' >&2; exit 1; fi
for setting in MOIL_PULSAR_WORKERS=0 MOIL_PULSAR_WORKERS=17 MOIL_PULSAR_SEED=-1 MOIL_PULSAR_SEED=2147483646; do
    status=0
    env "$setting" "$work/pool" one > "$work/out" 2> "$work/err" || status=$?
    test "$status" = 70
    grep -q 'MOIL_PULSAR' "$work/err"
done
round=0
while [ "$round" -lt 100 ]; do
    status=0
    runFixture env MOIL_PULSAR_WORKERS=$((1 + round % 8)) "$work/PulsarNestedFailure" >"$work/out" || status=$?
    test "$status" = 70
    printf 'runtime error: pop from empty array\n' | cmp - "$work/out"
    round=$((round + 1))
done
echo 'Native Pulsar pool, task ownership, replay and ordered failures passed'
