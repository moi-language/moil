# Foreign functions from Moi

[Issue #217](https://github.com/moi-language/moil/issues/217) covers the importer.
Run the tool from the repository root with a matching Moi compiler.
It reads one trusted declaration unit. Standalone generation uses package
`bindings`. Installation uses the project's root package.

## Install a native SDK

Build the installer once on Darwin ARM64 and use a version of mpkg
with [native installation](https://github.com/moi-language/mpkg/issues/16).

```sh
scripts/build-foreign.sh
export MOI_FOREIGN="$PWD/build/moi-foreign"
mpkg install --native cpp Operations api.cpp "$PROJECT"
```

The equivalent standalone command is
`"$MOI_FOREIGN" install cpp Operations api.cpp "$PROJECT"`.
Use `c` or `rust` to select another source language. The installer
uses clang, clang++ or rustc on PATH. Install trusted inputs only.
It writes Operations.moi under the existing source.dir and writes
Operations_ffi.cpp and Operations_ffi.cpp.o in the project root. Pass
the object and any implementing libraries to the linker alongside the
assembly produced by `--foreign-abi --emit-asm aarch64-apple-darwin`.
Repeated identical installs reuse the files. Conflicting files stop the
install. No project configuration or lock file is rewritten.

### C++ overloads

The importer accepts free functions or a single class or struct with
public static methods. For example, api.cpp may contain

```cpp
class Engine {
public:
    static int set_value(int x) { return x + 2; }
    static int set_value(bool x) { return x ? 3 : 4; }
    static int set_value(int x, int y) { return x + y; }
};
```

With root package `sample`, importing the generated module makes its
typed contract, concrete client and static facade available together.

```moi
package sample
import sample.Operations

func exercise(api: OperationsSdk): int {
    if api.setValueWithBool(true) != 3 { return 1 }
    if api.setValueWithInt32(40) != 42 { return 2 }
    return api.setValueWithInt32AndInt32(20, 22)
}

func main(): int { return exercise(OperationsClient()) }
```

Non-overloaded `add_values` becomes `addValues`. Overloaded names receive
the ordered parameter types or `NoArgs`. Declaration order does not select
a preferred overload. Adding an overload to a previously unique name changes
its SDK spelling. Duplicate signatures and colliding generated names are
errors. Each C++ shim casts the address of the original symbol to the exact
function pointer type before calling it. Native bool inputs travel as 0 or 1.

## Generate standalone bindings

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
Standalone generation leaves compilation to the caller.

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
unit with no directives, attributes, block comments,
variadics or by-value aggregates. Native bodies are copied
for the foreign compiler. Use a separate declarations file for complex
C or C++ implementations. Keep input and outputs distinct and regenerate
both native files together. Run `MOIL="$COMPILER" scripts/test-foreign.zsh`
for a complete C archive, C++ and Rust example and rejection tests.

## Native ownership and generic SDKs

Choose one input family per source unit. The following models apply to
native binding generation and installation. Translation remains restricted
to the scalar expression subset.

- [C++ function templates](templates.md) generate a Moi interface with a
  type parameter, with separate C++ instantiations for int32 and bool.
- A free function borrowing one int through a C or C++ pointer or a Rust
  i32 reference receives a call-scoped cell. A mutable borrow copies its
  result back. The callee must never retain the address.
- A C++ class with instance methods has one owning Moi object per successful
  construction. The native registry stores the object in a unique_ptr.
  Handles are process-local non-recycled IDs. The generated owner and its
  borrowed views implement LocalOnly. Use defer for deterministic cleanup.

For example, install this file with `mpkg install --native cpp Counter counter.cpp`.

```cpp
class Counter {
    int value;
public:
    explicit Counter(int start) : value(start) {}
    int add_value(int delta) { value += delta; return value; }
    int *cell() { return &value; }
    const int *view() const { return &value; }
};
```

```moi
package sample
import sample.Counter

func main(): int {
    let counter = Counter(40)
    defer { counter.close() }
    let cell = counter.cell()
    if !cell.write(41) { return 1 }
    let answer = counter.addValue(1)
    if cell.isValid() { return 2 }
    return answer
}
```

The C++ destructor runs when close removes the owner. A second close
returns false. A later borrow, a non-const method call or close invalidates
the previous pointer. Read-only views omit write. Null and expired views
can be tested with isNull and isValid. readOr returns its fallback on
either, and write rejects invalid leases. Only aligned int subobjects
inside the owner are supported. A returned pointer must refer to a live
int for the lifetime of the borrow. External storage, aliasing through
unrelated libraries, exceptions and reentrant callbacks are unsupported.
The bridge does not prove the native implementation safe.

Use one public constructor with up to seven named int parameters or a
default constructor. Public instance methods accept up to seven named
int parameters and return int, void, int* or const int*. The parser
supports simple private int fields, public destructors and a single
class per unit. Keep static functions in a separate unit. Templates of
classes, inheritance and virtual dispatch remain outside the importer.
Run `scripts/test-foreign-objects.zsh` after `scripts/build-foreign.sh`.
