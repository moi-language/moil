#!/bin/sh
# Usage from repository root: test-pulsar-isolation.sh EXECUTOR NATIVE_CLI
set -eu
core=${1:?missing executor}
cli=${2:?missing native CLI}
export MOIL_LIBRARY_ROOT="$PWD/bootstrap/library" MOIL_RUNTIME_ROOT="$PWD"
unset MOIL_PULSAR_SEED MOIL_PULSAR_TRACE MOIL_PULSAR_WORKERS
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/unsafe"
printf 'project.name = isolation\nproject.version = 0.1.0\nroot.package = example\nsource.dir = .\nlibrary.paths = %s\n' "$MOIL_LIBRARY_ROOT" >"$work/unsafe/moislang.properties"
rejectTransfer() {
    result=0
    "$core" build "$work/unsafe/Main.moi" "$@" -o "$work/invalid" >"$work/log" 2>&1 || result=$?
    if [ "$result" != 1 ] || ! grep -q MOISL5003 "$work/log"; then
        cat "$work/unsafe/Main.moi" "$work/log" >&2
        exit 1
    fi
}
for boundary in argument result receiver; do
    cat >"$work/unsafe/Main.moi" <<'EOF'
package example
import moilang.library.concurrency.pulsar.Pulsar
import moilang.library.memory.contract.LocalOnly
class PrivateState { public var id: int }
impl LocalOnly for PrivateState {}
enum Envelope { Item(PrivateState) }
EOF
    case "$boundary" in
        argument) cat >>"$work/unsafe/Main.moi" <<'EOF'
pulsar func consume(value: Envelope): int { return 1 }
func main(): int {
    let h = consume(Envelope.Item(PrivateState(42)))
    return h.join().valueOr(0)
}
EOF
        ;;
        result) cat >>"$work/unsafe/Main.moi" <<'EOF'
pulsar func produce(): PrivateState { return PrivateState(42) }
func main(): int { let h = produce(); return 0 }
EOF
        ;;
        receiver) cat >>"$work/unsafe/Main.moi" <<'EOF'
class Box<T> {
    public var entries: T[]
    public pulsar method read(): int { return 1 }
}
func main(): int {
    let box = Box<Envelope>([Envelope.Item(PrivateState(42))])
    let h = box.read()
    return h.join().valueOr(0)
}
EOF
        ;;
    esac
    rejectTransfer
    rejectTransfer --emit-asm aarch64-apple-darwin
done
# Neither discarding the handle nor omitting the result annotation permits
# a LocalOnly value to cross a task boundary. Check forward declarations too.
cat >"$work/unsafe/Main.moi" <<'EOF'
package example
import moilang.library.memory.contract.LocalOnly
class PrivateState { public var id: int }
impl LocalOnly for PrivateState {}
func main(): int {
    produce()
    pulsar infer()
    return 0
}
pulsar func produce(): PrivateState { return PrivateState(42) }
func infer() { return PrivateState(43) }
EOF
checkDetached() {
    rejectTransfer "$@"
    test "$(grep -c 'error\[MOISL5003\]' "$work/log")" = 2
    grep -q 'LocalOnly' "$work/log"
    grep -q 'Main.moi:6:' "$work/log"
    grep -q 'Main.moi:7:' "$work/log"
}
checkDetached
checkDetached --emit-asm aarch64-apple-darwin
# A discarded scalar and a worker with no return remain valid.
cat >"$work/unsafe/Main.moi" <<'EOF'
package example
func main(): int {
    pulsar scalar()
    pulsar empty()
    return 0
}
func scalar() { return 42 }
func empty() {}
EOF
"$core" build "$work/unsafe/Main.moi" -o "$work/valid.mlbc"
"$core" build "$work/unsafe/Main.moi" --emit-asm aarch64-apple-darwin -o "$work/valid.s"

fixture=bootstrap/fixtures/projects/pulsarIsolation/Main.moi
# A successful cancellation on a strong memory model alone cannot detect
# a missing release or a truncated store in the generated code.
"$core" build bootstrap/fixtures/projects/pulsarCancellation/Main.moi --emit-asm aarch64-unknown-linux-gnu -o "$work/arm.s"
grep -Fq 'ldar x0, [x0]' "$work/arm.s"
grep -A1 '^Lmois_pool_12:' "$work/arm.s" | grep -Fq 'stlr x1, [x0]'
"$core" build bootstrap/fixtures/projects/pulsarCancellation/Main.moi --emit-asm x86_64-unknown-linux-gnu -o "$work/x64.s"
grep -A3 '^Lmois_pool_12:' "$work/x64.s" | grep -Fq 'movq %rax, (%rsi)'
grep -A3 '^Lmois_pool_2:' "$work/x64.s" | grep -Fq 'movl %eax, (%rsi)'
"$core" build "$fixture" -o "$work/test.mlbc"
"$cli" build "$fixture" --native -o "$work/test"
checkIsolation() {
    result=0
    perl -e 'alarm 15; exec @ARGV or die $!' "$@" || result=$?
    test "$result" = 42
}
for seed in 0 1 233 2147483645; do
    checkIsolation env MOIL_PULSAR_SEED=$seed "$core" "$work/test.mlbc" run
    checkIsolation env MOIL_PULSAR_SEED=$seed "$work/test"
done
for workers in 1 2 8 16; do
    repeat=0
    while [ "$repeat" -lt 25 ]; do
        checkIsolation env MOIL_PULSAR_WORKERS=$workers MOIS_MEMORY_REPORT=1 "$work/test" 2>"$work/memory"
        grep -q 'live blocks 0, live bytes 0' "$work/memory"
        repeat=$((repeat + 1))
    done
done
echo 'Pulsar isolation checks passed'
