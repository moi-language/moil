#!/bin/sh
# Compare verified stack serialization against the untouched debug profile.
set -eu
cd "$(dirname "$0")/.."
compiler=${1:?usage: test-integer-folding.sh <compiler>}
work=$(mktemp -d "${TMPDIR:-/tmp}/fold.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
export MOIL_LIBRARY_ROOT="$PWD/bootstrap/library" MOIL_RUNTIME_ROOT="$PWD"

checkFold() {
    name=$1
    expected=$2
    delta=$3
    printf 'package fold\nimport moilang.library.io.Console\n' >"$work/Main.moi"
    cat >>"$work/Main.moi"
    for mode in debug balanced speed size; do
        image="$work/$mode.mlbc"
        "$compiler" build "$work/Main.moi" --opt "$mode" -o "$image"
        rc=0
        "$compiler" "$image" run >"$work/$mode.out" 2>&1 || rc=$?
        if [ "$rc" != "$expected" ]; then
            cat "$work/$mode.out" >&2
            echo "$name $mode exited $rc, expected $expected" >&2
            exit 1
        fi
        if [ "$mode" = debug ]; then continue; fi
        cmp "$work/debug.out" "$work/$mode.out"
        if [ "$delta" != skip ]; then
            actual=$(( $(wc -c <"$work/debug.mlbc") - $(wc -c <"$image") ))
            if [ "$actual" != "$delta" ]; then
                echo "$name $mode saved $actual bytes, expected $delta" >&2
                exit 1
            fi
        fi
    done
    "$compiler" build "$work/Main.moi" -o "$work/default.mlbc"
    cmp "$work/default.mlbc" "$work/balanced.mlbc"
    echo "PASS $name"
}

# Optimized profiles remove the unreachable two-byte default return.
# Each binary constant reduction removes an i64 literal and a one-byte operation.
checkFold nested 42 62 <<'MOI'
func main(): int {
    return ((10 + 2) * (9 - 2)) / 2 + (15 % 5)
}
MOI

checkFold boundary 42 22 <<'MOI'
func main(): int { return 2147483646 + 1 - 2147483605 }
MOI

checkFold overflow 42 2 <<'MOI'
func main(): int { return (2147483647 + 1) - 2147483606 }
MOI

checkFold product 42 2 <<'MOI'
func main(): int { return (65536 * 65536) % 43 + 26 }
MOI

checkFold zero 42 22 <<'MOI'
func main(): int { return 2147483647 * 0 + 42 }
MOI

checkFold effects 42 skip <<'MOI'
func observe(value: int): int {
    Console.printline(value)
    return value
}
func choose(flag: bool): int {
    if flag { return observe(2 + 3) * 0 + (20 + 1) }
    return observe(7 + 14)
}
func main(): int { return choose(true) + choose(false) }
MOI

checkFold divisionByZero 70 skip <<'MOI'
func main(): int { return 5 / (2 - 2) }
MOI

checkFold remainderByZero 70 skip <<'MOI'
func main(): int { return 5 % (1 - 1) }
MOI

# Constant suffixes cannot cross a target after the last match arm.
checkFold join 42 skip <<'MOI'
func ratio(selector: int): int {
    return (match selector { 0 -> 10, _ -> 20 }) + (2 * 3)
}
func main(): int { return ratio(0) + ratio(1) }
MOI

checkFold signed 42 2 <<'MOI'
func main(): int { return (1 - 7) + 48 }
MOI

checkFold typedLoop 42 skip <<'MOI'
func main(): int {
    var n = 0
    var sum = 0
    while n < 3 {
        sum = sum + (3 * 4 + 2)
        n = n + 1
    }
    return sum
}
MOI
