# Borrowing an integer for one foreign call

For Darwin ARM64, use `native` or `install` with a small declaration unit
or definitions. Import the generated module by its file name. Example C
input for the module `Cell` follows.

```c
int add_to(int *p, int n) {
    if (!p) return -1;
    *p += n;
    return 7;
}
int inspect(const int *p) { return p ? *p : -2; }
```

```moi
package app
import bindings.Cell

func main(): int {
    let cell = Cell.pointer(40)
    let view = cell.readOnly()
    if Cell.addTo(cell, 2) != 7 { return 1 }
    if Cell.inspect(view) != 42 { return 2 }
    if Cell.inspectNull() != -2 { return 3 }
    cell.release()
    return 0
}
```

The factory returns a typed `CellPointer`. The alias `CellReadPointer`
exposes only `read()` and observes later updates. Both are `LocalOnly`.
Releasing the owner is idempotent and invalidates its aliases. Reading
or writing a released cell fails before a new native call. Ordinary Moi
ownership reclaims the objects, even without an explicit release.

## Native contract and limits

- Use named parameters and one borrowed integer per function. C and C++
  accept `int *`, `const int *` and `int const *`. Rust accepts `&mut i32`
  and `&i32`. Other parameters and the return type must be signed
  32-bit integers. At most seven parameters are supported. Scalar
  functions can share the input. Overloads in pointer units, multiple
  pointers, pointer results and translation of borrowing code are
  unsupported.
- Each call copies one value to a native stack cell. Mutable calls read
  the result and updated value separately through the scalar ABI. The
  second return slot is thread-local to that shim and cleared on read.
  Releasing a Moi cell also resets its stored value. The generated caller
  reads it immediately on the same worker without an intervening
  suspension. Native addresses never cross the Moi boundary. Aliases
  preserve Moi identity. Native addresses have no identity across calls.
- C and C++ generate `nameNull(...)` only for a Clang `_Nullable` pointer
  (such as `int * _Nullable p`) or either literal null exit shown above.
  For other signatures the shim always passes a non-null cell, including
  direct calls to the low-level entry. Keep the `Null` suffix reserved for
  future nullable contracts. Rebuild both the SDK and the native object
  when migrating older bindings. Rust references are always non-null.
  Borrowing units reject explicit Rust `unsafe` blocks.
- Use only trusted synchronous code. It must access a single integer,
  honor constness, avoid retaining or freeing the pointer, avoid concurrent
  access and complete without unwinding. The generator cannot check
  arbitrary foreign bodies or enforce C pointer lifetimes. Do not use
  these bindings for arrays, callbacks, asynchronous retention or
  interrupt-driven reentry. Keep generated source and object files
  together and rebuild them after ABI changes.

Run `MOIL="$COMPILER" scripts/test-foreign-pointers.zsh` to check a
combined C, C++ and Rust executable, stale aliases, task capture
diagnostics and invalid signatures.
