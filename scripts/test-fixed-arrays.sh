#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
compiler=${1:?expected compiler}
export MOIL_LIBRARY_ROOT=$PWD/bootstrap/library MOIL_RUNTIME_ROOT=$PWD
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf 'project.name = fixed\nproject.version = 0.1.0\nroot.package = example\nsource.dir = .\nlibrary.paths = %s\n' "$MOIL_LIBRARY_ROOT" >"$work/moislang.properties"
reject() {
    status=0
    "$compiler" build "$work/Main.moi" "$@" -o "$work/out" >"$work/log" || status=$?
    if [ "$status" != 1 ] || ! grep -q 'MOISL4061' "$work/log"; then
        cat "$work/Main.moi" "$work/log" >&2
        exit 1
    fi
}
for kind in 'let items = [1, 2]' 'var items: int[] = []' 'let items: List<int> = ArrayList<int>()'; do
    for operation in 'push(3)' 'pop()'; do
        cat >"$work/Main.moi" <<SRC
package example
import moilang.library.collections.list.List
import moilang.library.collections.list.ArrayList
func main(): int {
    $kind
    items.$operation
    return 0
}
SRC
        reject
        reject --emit-asm aarch64-apple-darwin
    done
done
cat >"$work/Main.moi" <<'SRC'
package example
func main(): int {
    let items = [1, 2]
    let alias = items
    alias[1] = 40
    if alias.len() != 2 || alias[1] != 40 { return 1 }
    return 0
}
SRC
"$compiler" run "$work/Main.moi"
"$compiler" build "$work/Main.moi" --emit-asm aarch64-apple-darwin -o "$work/valid.s"
echo 'PASS fixed arrays and read-only lists'
