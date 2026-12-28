#!/bin/zsh
set -eu
cd "${0:A:h:h}"
: ${MOIL:?set MOIL to the native compiler}
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-pointers.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/app" "$work/sdk"
printf 'root.package = app\nsource.dir = .\nlibrary.paths = ../sdk\n' >"$work/app/moislang.properties"
printf 'root.package = bindings\nsource.dir = .\n' >"$work/sdk/moislang.properties"
generate() {
    if [[ -n ${MOI_FOREIGN:-} ]]; then "$MOI_FOREIGN" "$@"
    else "$MOIL" run tools/foreign/Main.moi "$@"; fi
}
cat >"$work/input.c" <<'C'
int add_to(int *p, int n) { if (!p) return -1; *p += n; return 7; }
int inspect(const int *p) { return p ? *p : -2; }
C
cat >"$work/input.cpp" <<'CPP'
int alter(int delta, int *p) { if (!p) return -3; *p -= delta; return 8; }
int inspect(int const *p) { return p ? *p : -4; }
CPP
cat >"$work/input.rs" <<'RS'
pub fn add_to(p: &mut i32, n: i32) -> i32 { *p += n; 9 }
pub fn inspect(p: &i32) -> i32 { *p }
RS
for language module ext in c Cell c cpp CppCell cpp rust RustCell rs; do
    generate native "$language" "$module" "$work/input.$ext" "$work/sdk/$module.moi" "$work/shim.$ext"
done
for bad in 'int f(int **p);' 'int f(int *p, int *q);' 'int f(int *p, int p);' 'int f(int *p); int f_null(int x);' 'int pointer(int *p);'; do
    print -r -- "$bad" >"$work/invalid.h"
    if generate native c Bad "$work/invalid.h" "$work/invalid.moi" "$work/invalid.c"; then exit 1; fi
    [[ ! -e "$work/invalid.moi" && ! -e "$work/invalid.c" ]]
done
if generate translate c Bad "$work/input.c" "$work/invalid.moi"; then exit 1; fi
[[ ! -e "$work/invalid.moi" ]]
cat >"$work/app/Main.moi" <<'MOI'
package app
import bindings.Cell
pulsar func accept<T>(value: T): int { return 0 }
func main(): int {
    let p = Cell.pointer(1)
    accept(p)
    accept(p.readOnly())
    return 0
}
MOI
if "$MOIL" build "$work/app/Main.moi" -o "$work/unsafe.mlbc" >"$work/check" 2>&1; then exit 1; fi
[[ $(grep -c 'error\[MOISL5003\]' "$work/check") == 2 ]] || { cat "$work/check"; exit 1; }
print 'PASS unsupported pointer syntax, collisions, translation and Pulsar capture rejection'
if [[ $(uname -sm) != 'Darwin arm64' ]]; then exit 0; fi
cat >"$work/app/Main.moi" <<'MOI'
package app
import bindings.Cell
import bindings.CppCell
import bindings.RustCell
func main(): int {
    let p = Cell.pointer(40)
    let view = p.readOnly()
    if Cell.addTo(p, 2) != 7 || Cell.inspect(view) != 42 { return 1 }
    if Cell.addToNull(1) != -1 || Cell.inspectNull() != -2 { return 2 }
    let q = CppCell.pointer(-40)
    if CppCell.alter(2, q) != 8 || CppCell.inspect(q.readOnly()) != -42 { return 3 }
    if CppCell.alterNull(1) != -3 || CppCell.inspectNull() != -4 { return 4 }
    let r = RustCell.pointer(-4)
    if RustCell.addTo(r, 2) != 9 || RustCell.inspect(r.readOnly()) != -2 { return 5 }
    if p.read() != 42 { return 6 }
    p.release()
    p.release()
    return 0
}
MOI
compile() {
    "$MOIL" build "$work/app/Main.moi" -O3 --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/app.s"
    clang++ "$work/app.s" "$work/c.o" "$work/cpp.o" "$work/rust.o" -o "$work/native"
}
clang -O3 -c "$work/shim.c" -o "$work/c.o"
clang++ -O3 -c "$work/shim.cpp" -o "$work/cpp.o"
rustc --edition 2021 -O --crate-type lib --emit=obj -C panic=abort "$work/shim.rs" -o "$work/rust.o"
compile
MOIS_MEMORY_REPORT=1 "$work/native" 2>"$work/memory"
grep -q 'live blocks 0, live bytes 0' "$work/memory"
print 'PASS native signed writeback, live aliases, explicit null and three language linkage'
cat >"$work/app/Main.moi" <<'MOI'
package app
import bindings.Cell
func main(): int {
    let p = Cell.pointer(1)
    let view = p.readOnly()
    p.release()
    return Cell.inspect(view)
}
MOI
compile
rc=0
"$work/native" >"$work/released" 2>&1 || rc=$?
[[ $rc == 70 ]] || { print "expected 70 on released pointer, got $rc"; exit 1; }
print 'PASS released alias rejected'
