#!/bin/zsh
set -eu
cd "${0:A:h:h}"
: ${MOIL:?set MOIL to a compiler with --foreign-abi}
export MOIL_RUNTIME_ROOT=$PWD MOIL_LIBRARY_ROOT=$PWD/bootstrap/library
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-templates.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/project/src"
print 'root.package = app\nsource.dir = src' >"$work/project/moislang.properties"
generate() { "$MOIL" run tools/foreign/Main.moi "$@"; }
cat >"$work/ops.cpp" <<'CPP'
template<typename T> T pick_larger(T x, T y) { return x < y ? y : x; }
template<class Value> Value echo_value(Value x) { return x; }
CPP
generate native cpp Choices "$work/ops.cpp" "$work/Choices.moi" "$work/shim.cpp"
grep -q 'public interface ChoicesSdk<T>' "$work/Choices.moi"
grep -q 'pick_larger<int>' "$work/shim.cpp"
grep -q 'pick_larger<bool>' "$work/shim.cpp"
for bad in \
    'template<typename T, typename U> T f(T x, U y) { return x; }' \
    'template<typename T> T f(T* x) { return *x; }' \
    'template<class T> T f(T x, T x) { return x; }' \
    'template<typename T> T f(T x);' \
    'template<class T> T choose_it(T a) { return a; } template<class T> T chooseIt(T b) { return b; }'; do
    print -r -- "$bad" >"$work/bad.cpp"
    if generate native cpp Invalid "$work/bad.cpp" "$work/invalid.moi" "$work/invalid.cpp"; then exit 1; fi
    [[ ! -e "$work/invalid.moi" && ! -e "$work/invalid.cpp" ]]
done
if generate translate cpp Choices "$work/ops.cpp" "$work/translated.moi"; then exit 1; fi
[[ ! -e "$work/translated.moi" ]]
print 'PASS generic template generation, invalid signatures and normalized collisions'
if [[ $(uname -sm) != 'Darwin arm64' ]]; then exit 0; fi
"$MOIL" build tools/foreign/Main.moi --emit-asm aarch64-apple-darwin -o "$work/generator.s"
clang "$work/generator.s" -o "$work/foreign"
"$work/foreign" install cpp Choices "$work/ops.cpp" "$work/project"
"$work/foreign" install cpp Choices "$work/ops.cpp" "$work/project"
cmp "$work/Choices.moi" <(sed '1s/^package app$/package bindings/' "$work/project/src/Choices.moi")
cmp "$work/shim.cpp" "$work/project/Choices_ffi.cpp"
entry=$work/project/src/Main.moi
cat >"$entry" <<'MOI'
package app
import app.Choices

func pick<T>(sdk: ChoicesSdk<T>, x: T, y: T): T {
    return sdk.pickLarger(x, y)
}

func main(): int {
    let numbers = Choices.int32Client()
    let flags = Choices.boolClient()
    if pick<int32>(numbers, -9, 42) != 42 { return 1 }
    if !pick<bool>(flags, false, true) { return 2 }
    if flags.echoValue(false) { return 3 }
    if numbers.echoValue(-19) != -19 { return 4 }
    return 0
}
MOI
"$MOIL" build "$entry" -O3 --foreign-abi --emit-asm aarch64-apple-darwin -o "$work/app.s"
clang++ "$work/app.s" "$work/project/Choices_ffi.cpp.o" -o "$work/app"
MOIS_MEMORY_REPORT=1 "$work/app" 2>"$work/memory"
grep -q 'live blocks 0, live bytes 0' "$work/memory"
sed -i '' 's/pick<int32>(numbers/pick<int32>(flags/' "$entry"
if "$MOIL" check "$entry" > "$work/mismatch" 2>&1; then exit 1; fi
grep -q 'MOISL4007' "$work/mismatch"
print 'PASS native C++ int/bool instantiations, generic dispatch, reinstall and wrong type rejection'
