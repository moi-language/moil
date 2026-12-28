# Foreign functions from Moi

[Issue #217](https://github.com/moislang/moil/issues/217) covers the importer.
Run the tool from the repository root with a matching Moi compiler.
It reads one trusted declaration unit and generates a class in package
`bindings`. Use the same import and call site for either mode.

```sh
mkdir -p build/example/lib build/example/app
cd build/example
printf 'root.package = bindings\nsource.dir = .\n' > lib/moislang.properties
printf 'root.package = app\nsource.dir = .\nlibrary.paths = ../lib\n' > app/moislang.properties
printf 'int mix(int x, int y) { return x * 3 + y; }\n' > math.c
cat > app/Main.moi <<'MOI'
package app
import bindings.MathApi
import moilang.library.io.Console

func main(): int {
    Console.printline(MathApi.mix(17, -9))
    return 0
}
MOI
cd ../..
```

## Translate a definition into Moi

```sh
d=build/example
"$MOIL" run tools/foreign/Main.moi translate c MathApi "$d/math.c" "$d/lib/MathApi.moi"
"$MOIL" run "$d/app/Main.moi"
```

The result is 42. The generated file runs without foreign libraries. The
translation accepts a single return expression per function with parameters,
decimal literals up to nine digits, parentheses, addition, subtraction and
multiplication. Keep every intermediate result within signed 32-bit range.
The tool makes no equivalence claim for overflow, language-specific traps
or undefined behavior. Rust also accepts an implicit final expression.

## Call native code on Darwin ARM64

```sh
d=build/example
"$MOIL" run tools/foreign/Main.moi native c MathApi "$d/math.c" "$d/lib/MathApi.moi" "$d/shim.c"
"$MOIL" build "$d/app/Main.moi" -O3 --foreign-abi --emit-asm aarch64-apple-darwin -o "$d/app.s"
clang -O3 "$d/app.s" "$d/shim.c" -o "$d/main"
"$d/main"
```

The generated shim contains the supplied source followed by C ABI entry
points. With C or C++ declarations alone, link the implementing archive or
library as well. With definitions, compile the shim once. Select `cpp` and
use clang++ for C++ functions. Select `rust` for Rust `pub fn` definitions
and compile the generated .rs with `rustc --edition 2021 -C panic=abort
--crate-type staticlib`. Link the resulting archive and its required system
libraries. Existing Rust libraries with C exports can use C declarations.
The importer does not execute a foreign compiler.

The native switch reserves classes starting with `MoiForeign`. Only use
this switch with trusted packages. The bridge validates integer tags and
sign extension, passes zero to eight arguments in w0 through w7, and
returns a sign-extended tagged integer. A bad tag or range exits with 70.
The module, method and arity identify the linker symbol. Missing shims
fail at link time. Generated native methods trap if executed without the
native switch. Never let exceptions or panics unwind across the boundary.
Foreign libraries remain responsible for thread safety and side effects.

## Input contract

Use named parameters, alphanumeric module names starting with a letter,
and simple identifiers valid in both languages. C and C++ use plain
`int` functions. Rust uses `pub fn name(x: i32) -> i32`. Supply a minimal
unit with no directives, attributes, block comments, templates, overloads,
pointers, references, variadics or aggregates. Native bodies are copied
for the foreign compiler. Use a separate declarations file for complex
C or C++ implementations. Keep input and outputs distinct and regenerate
both native files together. Run `MOIL="$COMPILER" scripts/test-foreign.zsh`
for a complete C archive, C++ and Rust example and rejection tests.
