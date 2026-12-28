# C++ function templates in native SDKs

A template-only C++ source can export functions using one named type
parameter, one through eight named arguments of that type and a return
value of the same type. The generator accepts `typename` or `class`.
For example, save the following as `choices.cpp`.

```cpp
template<typename T>
T pick_larger(T x, T y) { return x < y ? y : x; }
```

On Darwin ARM64, build the native generator and install the module into
an existing Moi project with root package `app`. Run these commands from
the compiler repository with absolute paths in the variables.

```sh
"$MOIL" build tools/foreign/Main.moi --emit-asm aarch64-apple-darwin -o generator.s
clang generator.s -o foreign
./foreign install cpp Choices "$SOURCE/choices.cpp" "$PROJECT"
```

Import the generated module. Use its generic interface to keep the
specialization attached to each argument and to the result.

```moi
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
    return 0
}
```

Build the application with `--foreign-abi --emit-asm aarch64-apple-darwin`
and link its assembly with `$PROJECT/Choices_ffi.cpp.o` using `clang++`.
Run `scripts/test-foreign-templates.zsh` with `MOIL` set to validate
installation and native execution.

The generator emits `ChoicesSdk<T>`, `ChoicesInt32Client` and
`ChoicesBoolClient`. C++ resolves typed function pointers to the explicit
template arguments `int` and `bool`. Both instantiations must compile.
The ABI uses signed 32-bit scalar slots and transports booleans as 0 or 1.
A client cannot be substituted for one with a different type argument.
The generic interface itself remains implementable in Moi.

Only trusted sources are appropriate. Template bodies execute as C++.
Their arithmetic, memory access and synchronization are the responsibility
of the provider. Wrappers use `noexcept`, so a C++ exception escaping the
function terminates the process. Include complete definitions in one
template-only unit. Mixed declaration kinds, class templates, multiple
type parameters, references, pointers, preprocessor directives, normalized
name collisions and source translation are outside this subset.
