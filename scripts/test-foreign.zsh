#!/bin/zsh
set -eu
cd "${0:A:h:h}"
: ${MOIL:?set MOIL to the native compiler}
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-foreign.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/app" "$work/lib"
printf 'root.package = app\nsource.dir = .\nlibrary.paths = ../lib\n' > "$work/app/moislang.properties"
printf 'root.package = bindings\nsource.dir = .\n' > "$work/lib/moislang.properties"
cat > "$work/app/Main.moi" <<'MOI'
package app
import bindings.CMath
import bindings.CppMath
import bindings.RustMath
func main(): int {
    if CMath.mix(17, -9) != 42 { return 1 }
    if CMath.minus(2, 11) != -9 { return 2 }
    if CppMath.weighted(1, 2, 3, 4, 5, 6, 7, 8) != 64 { return 3 }
    if RustMath.shifted(-7) != -21 { return 4 }
    if RustMath.answer() != 42 { return 5 }
    return 0
}
MOI
cat > "$work/math.c" <<'C'
int mix(int x, int y) { return x * 3 + y; }
int minus(int a, int b) { return a - b; }
C
cat > "$work/math.h" <<'C'
int mix(int x, int y);
int minus(int a, int b);
C
cat > "$work/math.cpp" <<'CPP'
int weighted(int a, int b, int c, int d, int e, int f, int g, int h) {
    return a * h + b * g + c * f + d * e + 4;
}
CPP
cat > "$work/math.rs" <<'RS'
pub fn shifted(value: i32) -> i32 { (value + 0) * 3 }
pub fn answer() -> i32 { return 42; }
RS
generate() { "$MOIL" run tools/foreign/Main.moi "$@"; }
for lang module ext in c CMath c cpp CppMath cpp rust RustMath rs; do
    generate translate "$lang" "$module" "$work/math.$ext" "$work/lib/$module.moi"
done
"$MOIL" run "$work/app/Main.moi"
print 'PASS C, C++ and Rust translated to Moi'
for bad in 'int f(int *p);' 'int f(int x, int x);' 'int f(int a, int b, int c, int d, int e, int f, int g, int h, int i);' 'int f(int x); int f(int y);'; do
    print -r -- "$bad" > "$work/bad.h"
    if generate native c Bad "$work/bad.h" "$work/out.moi" "$work/out.c"; then exit 1; fi
    [[ ! -e "$work/out.moi" && ! -e "$work/out.c" ]]
done
for bad in 'int f(int x) { return x / 0; }' 'int f(int x) { return y; }' 'int f(int x) { return 011; }'; do
    print -r -- "$bad" > "$work/bad.c"
    if generate translate c Bad "$work/bad.c" "$work/out.moi"; then exit 1; fi
    [[ ! -e "$work/out.moi" ]]
done
if [[ $(uname -sm) != 'Darwin arm64' ]]; then exit 0; fi
generate native c CMath "$work/math.h" "$work/lib/CMath.moi" "$work/shim.c"
generate native cpp CppMath "$work/math.cpp" "$work/lib/CppMath.moi" "$work/shim.cpp"
generate native rust RustMath "$work/math.rs" "$work/lib/RustMath.moi" "$work/shim.rs"
if "$MOIL" build "$work/app/Main.moi" --foreign-abi -o "$work/invalid.mlbc"; then exit 1; fi
"$MOIL" build "$work/app/Main.moi" -O3 --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/app.s"
clang -O3 -c "$work/math.c" -o "$work/math.o"
ar rcs "$work/libmath.a" "$work/math.o"
clang -O3 -c "$work/shim.c" -o "$work/c.o"
clang++ -O3 -c "$work/shim.cpp" -o "$work/cpp.o"
rustc --edition 2021 -O --crate-type lib --emit=obj -C panic=abort "$work/shim.rs" -o "$work/rust.o"
clang++ "$work/app.s" "$work/c.o" "$work/cpp.o" "$work/rust.o" "$work/libmath.a" -o "$work/native"
MOIS_MEMORY_REPORT=1 "$work/native" 2>"$work/memory"
grep -q 'live blocks 0, live bytes 0' "$work/memory"
print 'PASS C archive, C++ and Rust native calls in one Moi executable'
