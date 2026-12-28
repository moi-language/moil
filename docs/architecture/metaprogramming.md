# Static metadata and generated conversions

## Choosing a mechanism

| Task | Entry point | When the work happens |
| --- | --- | --- |
| Describe a concrete type | `Meta.fieldsOf<T>()` or `Meta.typeOf<T>()` | The compiler resolves the types. The program materializes the requested descriptors. |
| Read an object member | [Typed references and named reads](reflection-flow.md#specialization) | The compiler selects eligible members. The getter reads a live value. |
| Convert matching fields | [`@From`](#directional-keys) | The compiler checks the mapping. Each call constructs a destination. |
| Add methods to a declaration | [`@Processor`](#library-defined-macros) | The compiler checks a restricted template while building the application. |
| Produce a separate source file | [`MoiSource`](#generating-a-separate-source-file) | A running program builds text. A separate compilation checks the emitted declarations. |

## Following a metadata query

Import `moilang.library.meta.Meta` for static queries. Prefer the narrow
query when only one property matters. For example, `Meta.nameOf<Box<int>>()`
emits a text constant. `Meta.typeOf<Box<int>>()` constructs a `TypeInfo<Box<int>>`
including arrays for generic arguments, public fields, methods, Macros and
contracts. Field descriptors retain the resolved type, both wire keys and
whether an initializer exists. Size reports the value representation width.
The [Meta facade](../../bootstrap/library/meta/Meta.moi) builds the full
descriptor by calling the individual queries. The compiler recognizes its
`metaInspect()` calls in [EmitExpr](../../bootstrap/src/codegen/EmitExpr.moi).
In [Metadata](../../bootstrap/src/codegen/Metadata.moi), `emitMetadata` reads
the type arguments of the active specialization. For each visible field,
`metaFields` substitutes the concrete type before producing a
[`FieldInfo`](../../bootstrap/library/meta/members/FieldInfo.moi). A descriptor
contains the declaration metadata, so inspecting a field needs no instance.

### Check substitution and snapshot lifetime

Save this as `Main.moi` and run `moil run Main.moi`. Success returns zero.

```moi
package example

import moilang.library.meta.Meta

class Batch<T> {
    @Field(produce: "out", receive: "in")
    public var value: T
    private var count: int = 1
}

func main(): int {
    let info = Meta.typeOf<Batch<string>>()
    let fields = info.fields()
    if fields.len() != 1 { return 1 }
    if fields[0].typeName != "string" { return 2 }
    if fields[0].produce != "out" || fields[0].receive != "in" { return 3 }
    fields[0].name = "edited"
    if info.fields()[0].name != "edited" { return 4 }
    if Meta.fieldsOf<Batch<string>>()[0].name != "value" { return 5 }
    return 0
}
```

The first three checks distinguish visibility, type substitution and wire
keys. The last two expose an important boundary. [TypeInfo](../../bootstrap/library/meta/types/TypeInfo.moi)
returns its stored arrays on each access. Editing a descriptor is visible
through that snapshot. A new metadata query builds separate descriptors.
Callers that cache a snapshot should treat it as read-only.

## Generating a separate source file

[`MetaRecord.addField`](../../bootstrap/library/meta/MetaRecord.moi) accepts
one simple identifier for each field name and type. Check its boolean result
before continuing. A duplicate or a type expression such as `Box<int>`
leaves the record unchanged. Accepting a name does not establish that the
type exists. The generated program must still resolve it.

[`MoiSource.emitStruct`](../../bootstrap/library/meta/MoiSource.moi) emits a
struct in insertion order. An empty record or invalid struct name returns
an empty string. For string values use `MoiSource.quote`. It escapes quotes,
backslashes and interpolation starts. Check for an empty result before
inserting it into a program. A valid empty string literal contains two
quote characters.

Run the [generator fixture](../../bootstrap/fixtures/projects/meta/Main.moi)
from the repository root. Keep diagnostics separate from standard output.

```sh
work=$(mktemp -d)
moil run bootstrap/fixtures/projects/meta/Main.moi > "$work/Main.moi" &&
    moil check "$work/Main.moi" &&
    moil run "$work/Main.moi"
```

The generator returns zero. The generated program deliberately returns
42 after checking both an escaped string and a literal interpolation marker.

## Directional keys

```moi
package example

class User {
    @Field(produce: "name")
    public var fullName: string
}

@From(User)
@Implicit
@Codec
class UserDto {
    @Field(produce: "display", receive: "name")
    public var label: string
}

func main(): int {
    let user = User("Ana")
    let explicit = UserDto.from(user)
    let inferred: UserDto = user
    if explicit.label == inferred.label { return 42 }
    return 1
}
```

The compiler pairs the source's `produce` key with the destination's
`receive` key. Here both use `name`. JSON encoding the DTO writes
`{"display":"Ana"}`. Reading it expects `{"name":"Ana"}`. Omit either
argument to keep the declared field name for that direction. See
[typed codecs](codecs.md) for field selection and defaults.

`@From` checks a structural mapping even when there are no calls. The
generated expression evaluates the source once, reads its fields directly
and constructs the destination in declaration order. This is a shallow
mapping. Matching fields require compatible declared types. Generic
mappings such as `@From(Box<T>)` forward parameters in order. Private
source fields, ambiguous keys and custom destination constructors are
rejected. For missing destination keys use `@Default` and a scalar literal.

### Reusing the source of an implicit conversion

The released `0.1.0-preview.13` treats `let inferred: UserDto = user`
as a move. These lines after the declaration reproduce `MOISL5001` on
that release.

```moi
    var replacement = UserDto("Nobody")
    replacement = user
```

The [compiler change tracked in #170](https://github.com/moi-language/moil/issues/170)
allows the assignment above by borrowing the source for the duration of
a generated read-only projection. This applies to local initialization
and reassignment with a matching `@From` and `@Implicit` destination.
After generic substitution every destination field must be an integer,
boolean or string. An array on the source that is never projected does
not prevent the read. A projected array or object still requires a move.
An earlier move remains an error. This rule does not make custom
`@Convert` methods or ordinary assignments into borrows.

For compatibility with preview.13, explicitly call `UserDto.from(user)`
for each independent read of the scalar fields.

### Custom conversions

Use a public synchronous unary static method marked `@Convert` for custom
logic. Call it by its declared name. Implicit conversion requires a separate
`@Implicit` marker. Automatic custom conversions are restricted to a single
return of a one-field wrapper with the same parameter type and no custom
constructor. The compiler rejects external calls and additional statements.

## Library-defined macros

[Macros](../../bootstrap/src/codegen/Macros.moi) checks the declaration
and arguments. [Processor](../../bootstrap/src/codegen/Processor.moi)
handles field requirements and template methods. To inspect the generated
methods, build the complete example below with the flags in the next section.

```moi
package example

macro Table(name: string, version: int = 2) on class, struct
@Processor(Table)
class TableProcessor {
 public static method process(context: MacroContext): void {
    context.requireField("id")
    context.generate(template { public method tableName(): string { return context.arguments().name } })
    context.generate(template { public method revision(): int { return context.arguments().version } })
    context.generate(template { public method identifier(): int { return id } })
 }
}
@Table(name: "users")
class User { public var id: int }

func main(): int {
    let user = User(40)
    if user.tableName() != "users" { return 1 }
    if user.identifier() + user.revision() != 42 { return 2 }
    return 0
}
```

The compiler interprets this restricted processor syntax at compile time.
It accepts `context.requireField` and `context.generate` with a checked
template for a public, zero-argument method. The return expression can be a
public field or a typed argument of type `int`, `bool` or `string`. Processor
bodies have no access to I/O, application functions or compiler internals.
The compiler limits each declaration to 2,048 tokens and charges a shared
65,536-token expansion budget. It checks conflicting members, visibility
and return types before emitting the image. Diagnostic `MOISL4046` covers
invalid generation and unsafe conversions. General AST construction,
generation of new types and persistent processor caches remain outside
this preview.

## Inspecting a build

```sh
moil check Main.moi
moil build Main.moi --opt balanced --macro-report --codegen-report --emit-generated -o main.mlbc
```

Reports print Macro targets, retained function counts for optimized builds,
generic instance counts and MLBC size. `--emit-generated` prints expanded
processor methods. Intrinsic mappings and codecs lower directly to instructions.

| Profile | Application image |
| --- | --- |
| `debug` | Preserve all instructions, functions and constants |
| `balanced` (default) | Fold safe integer constants and drop unreachable instructions, functions and unused constants |
| `speed` | Also remove unconditional jumps to the next instruction |
| `size` | Additionally eliminate discarded literals when the pop has no incoming branch |

Short flags select these same application profiles. Use `-O0` for debug,
`-O1` or `-O2` for balanced, `-O3` for speed and `-Os` for size. The last
profile option wins. Both middle levels share the existing balanced
policy. The default is unchanged.

`--stats` and `--optimization-report` print a summary. For tools, request
`--optimization-report=json` alone and check that the build exited
successfully. It cannot be mixed with text, macro or generation reports.
Schema 1 reports the effective profile (0 debug, 1 balanced, 2 speed,
3 size), verified stack instructions and folded integer operations before
linking, linked image bytes, generic instances, and warnings with numeric
code and line. For native builds the image includes runtime code and its
size is measured before assembly. The instruction count measures compiler
work, not executed machine instructions. Use `--no-integer-folding` to
compare the same profile with this transformation disabled.

The application linker retains runtime roots, closures and possible virtual
receivers. The native emitter consumes the linked image. The compiler
bootstrap and Wasm role tables keep their original indices. MLBC stays at
version 1. Profiles select transformations and cannot guarantee a speedup
for every workload.

Run `python scripts/test-metaprogramming.py <compiler>` for behavior,
invalid declarations, generation reports and deterministic linking.
Build `bootstrap/fixtures/projects/codecBatch/Main.moi` in each revision
to compare serialization. Use `python scripts/benchmark-codec-batch.py a b`
for native executables or add `--vm <compiler>` for MLBC images. The script
alternates execution order and includes process startup. Set
`MOIS_MEMORY_REPORT=1` for a separate native allocator check.
