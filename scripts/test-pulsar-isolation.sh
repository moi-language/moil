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
# An annotation is not evidence for an unresolved helper result. Cover both
# launch syntaxes and late worker declarations, including alias laundering.
cat >"$work/unsafe/Main.moi" <<'EOF'
package example
import moilang.library.memory.contract.LocalOnly
class PrivateState { public var id: int }
impl LocalOnly for PrivateState {}
func main(): int {
    expose()
    pulsar alias()
    reassigned()
    wrapped()
    argument()
    writeField()
    writeArray()
    payload()
    return 0
}
func hidden() { return PrivateState(42) }
pulsar func expose(): string { return hidden() }
func alias(): string { let value: string = hidden(); return value }
pulsar func reassigned(): string { var value = "safe"; value = hidden(); return value }
class Box { public var value: string }
enum Message { Text(string) }
func identity(value: string): string { return value }
pulsar func wrapped(): Box { return Box(hidden()) }
pulsar func argument(): string { return identity(hidden()) }
pulsar func writeField(): Box { let box = Box("ok"); box.value = hidden(); return box }
pulsar func writeArray(): string[] { var list = ["ok"]; list[0] = hidden(); return list }
pulsar func payload(): Message { return Message.Text(hidden()) }
EOF
checkUnknownResults() {
    rejectTransfer "$@"
    test "$(grep -c 'error\[MOISL5003\]' "$work/log")" = 8
    for line in 6 7 8 9 10 11 12 13; do grep -q "Main.moi:$line:" "$work/log"; done
}
checkUnknownResults
checkUnknownResults --emit-asm aarch64-apple-darwin
# Preserve unproven conversions through ordinary direct calls, generic
# instances and mutually recursive helpers. Only the unsafe launches fail.
cat >"$work/unsafe/Main.moi" <<'EOF'
package example
import moilang.library.memory.contract.LocalOnly
class PrivateState { public var id: int }
impl LocalOnly for PrivateState {}
func main(): int {
    indirect()
    pulsar recursive()
    genericWorker()
    unrelated()
    return 0
}
func hidden() { return PrivateState(42) }
func annotated(): string { return hidden() }
func helper(): string { return annotated() }
pulsar func indirect(): string { return helper() }
func recursive(): string { return first(2) }
func first(n: int): string { if n == 0 { return annotated() } return second(n - 1) }
func second(n: int): string { return first(n) }
func genericHelper<T>(value: T): string { return helper() }
pulsar func genericWorker(): string { return genericHelper<int>(3) }
pulsar func unrelated(): string { return safe(2) }
func safe(n: int): string { if n == 0 { return "ok" } return safe(n - 1) }
EOF
checkIndirectResults() {
    rejectTransfer "$@"
    test "$(grep -c 'error\[MOISL5003\]' "$work/log")" = 3
    for line in 6 7 8; do grep -q "Main.moi:$line:" "$work/log"; done
}
checkIndirectResults
checkIndirectResults --emit-asm aarch64-apple-darwin
# A discarded scalar and a worker with no return remain valid.
cat >"$work/unsafe/Main.moi" <<'EOF'
package example
func main(): int {
    pulsar scalar()
    pulsar empty()
    checked()
    return 0
}
func scalar() { return 42 }
func empty() {}
func text(): string { return "safe" }
pulsar func checked(): string { let value: string = text(); return value }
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
