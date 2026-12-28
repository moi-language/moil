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
for bad in 'int f(int **p);' 'int f(int x, int x);' 'int f(int a, int b, int c, int d, int e, int f, int g, int h, int i);' 'int f(int x); int f(int y);'; do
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

# Project installation produces one import, a typed interface and a linkable
# object per library. Keep a space in the project path to exercise argv.
project="$work/sdk project"
mkdir -p "$project/src"
printf 'root.package = sample\nsource.dir = src\n' >"$project/moislang.properties"
printf 'int add_values(int a, int b) { return a + b; }\n' >"$work/add.c"
cat >"$work/mul.cpp" <<'CPP'
class Operations {
public:
    static int multiply_by_two(int a) { return a * 2; }
    static int set_value(bool x) { return x ? 3 : 4; }
    static int set_value(int x, int y) { return x + y; }
    static int set_value() { return 1; }
    static int set_value(int x) { return x + 2; }
};
CPP
printf 'pub fn get_answer() -> i32 { 42 }\n' >"$work/answer.rs"
"$MOIL" build tools/foreign/Main.moi --emit-asm aarch64-apple-darwin -o "$work/generator.s"
clang "$work/generator.s" -o "$work/foreign"
for lang module src in c CApi add.c cpp CppApi mul.cpp rust RustApi answer.rs; do
    "$work/foreign" install "$lang" "$module" "$work/$src" "$project"
    "$work/foreign" install "$lang" "$module" "$work/$src" "$project"
    grep -q "public interface ${module}Sdk" "$project/src/$module.moi"
done
printf 'int add_values(int x); int addValues(int y);\n' >"$work/collision.h"
if "$work/foreign" install c Collision "$work/collision.h" "$project" >"$work/err"; then exit 1; fi
grep -q 'duplicate SDK method.*addValues' "$work/err"
printf 'int read_value(int x); int read_value(int y);\n' >"$work/duplicate.hpp"
if "$work/foreign" install cpp Collision "$work/duplicate.hpp" "$project" >"$work/err"; then exit 1; fi
grep -q 'duplicate SDK method.*readValueWithInt32' "$work/err"
[[ ! -e "$project/src/Collision.moi" && ! -e "$project/Collision_ffi.c" ]]
printf 'user file\n' >"$project/src/Existing.moi"
if "$work/foreign" install c Existing "$work/add.c" "$project"; then exit 1; fi
grep -qx 'user file' "$project/src/Existing.moi"
cat >"$project/src/Main.moi" <<'MOI'
package sample
import sample.CApi
import sample.CppApi
import sample.RustApi
func calculate(c: CApiSdk, cpp: CppApiSdk, rust: RustApiSdk): int {
    if cpp.setValueNoArgs() != 1 { return 2 }
    if cpp.setValueWithInt32(40) != 42 { return 3 }
    if cpp.setValueWithBool(true) != 3 || cpp.setValueWithBool(false) != 4 { return 4 }
    if cpp.setValueWithInt32AndInt32(20, 22) != 42 { return 5 }
    return cpp.multiplyByTwo(c.addValues(10, 11)) - rust.getAnswer()
}
func main(): int {
    if CApi.addValues(21, 21) != 42 { return 1 }
    return calculate(CApiClient(), CppApiClient(), RustApiClient())
}
MOI
"$MOIL" build "$project/src/Main.moi" --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/sdk.s"
clang++ "$work/sdk.s" "$project"/*_ffi.*.o -o "$work/sdk"
"$work/sdk"
print 'PASS camelCase SDK interfaces, installed objects, reinstall and collision checks'
