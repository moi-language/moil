# Typed codecs and Macros (preview)

## Choose the representation

| When the caller needs… | Entry point | What survives validation |
| --- | --- | --- |
| Original token order and spans | [`JsonReader(maxBytes, maxDepth).parse(bytes)`](../../bootstrap/library/serialization/json/reader/JsonReader.moi) | Half-open byte spans, repeated keys and raw numbers. Keep the original bytes for slicing. |
| Field lookup without a model | [`Json.parse(text)`](../../bootstrap/library/serialization/json/Json.moi) | A [`JsonValue`](../../bootstrap/library/serialization/json/JsonValue.moi) view. Use `field` and `at` for navigation and `raw()` for the original spelling. |
| A concrete Moi type | `Json.from<T>(text)` or `Json.decode<T>(bytes)` | A value checked against the schema of `T`, including integer widths and required fields. |
| A single comma-separated record | [`CsvRecord().decode(bytes)`](../../bootstrap/library/serialization/csv/CsvRecord.moi) | A string array. Supply one UTF-8 record without its terminator. Quoted fields can contain line breaks. |

For portable objects and compiled library dictionaries, see [MON](../mon.md).

## Round-trip a typed model

Import `moilang.library.serialization.json.Json`. The type argument to
`toString` comes from its value. For `from`, specify the desired type or
declare a local with its complete result type.

```moi
package example
import moilang.library.serialization.json.Json

@Codec
class User {
    public var id: int
    @Field(produce: "full_name", receive: "full_name")
    public var name: string
    private var password: string = ""
}

func main(): int {
    let user = User(42, "Yuri")
    let encoded = Json.toString(user)
    if encoded.isSuccess() == false { return 1 }
    let text = encoded.valueOr("")
    let decoded = Json.from<User>(text)
    if decoded.isSuccess() == false { return 2 }
    let restored = decoded.valueOr(User(0, ""))
    return restored.id
}
```

The text is `{"id":42,"full_name":"Yuri"}`. There is no implicit conversion
to a string. The caller can inspect failures before using the value.

| Call | Result |
| --- | --- |
| `Json.toString(value)` | `Result<string, EncodingError>` |
| `Json.from<User>(text)` | `Result<User, DecodingError>` |
| `Json.encode(value)` | `Result<int32[], EncodingError>` |
| `Json.decode<User>(bytes)` | `Result<User, DecodingError>` |

Import the result from `moilang.library.core.Result` and either error from
`moilang.library.serialization`. For example, a typed local can use
`let result: Result<User, DecodingError> = Json.from(text)`. A decoding
error includes a zero-based byte offset, a one-based line and a reason.
The low-level token reader preserves duplicate keys. The typed decoder
rejects them after unescaping, including keys inside skipped objects.

## Separate document errors from schema errors

Save this program as `Main.moi` and run `moil run Main.moi`. The first
record omits the zone. The second has a valid JSON number that cannot
be assigned to an integer field.

```moi
package example
import moilang.library.core.Result
import moilang.library.serialization.DecodingError
import moilang.library.serialization.json.Json
import moilang.library.io.Console

@Codec
@Strict
class Seat {
    public var id: int
    @Default
    public var zone: string = "A"
}

func main(): int {
    let seat = Json.from<Seat>("{\"id\":7}")
    if !seat.isSuccess() { return 1 }
    Console.printline(seat.valueOr(Seat(0, "")).zone)
    let text = "{\n  \"id\":1.5}"
    if !Json.parse(text).isSuccess() { return 2 }
    let result = Json.from<Seat>(text)
    match result {
        Result.Success(value) -> { return 3 },
        Result.Failure(problem) -> {
            Console.printline(problem.line)
            Console.printline(problem.offset)
            Console.printline(problem.reason)
        }
    }
    return 0
}
```

The output is `A`, `2`, `9` and `expected integer` on separate lines.
The second line of JSON starts at byte 2. The token `1.5` starts at byte
9 in the complete UTF-8 document. Display the line directly and use the
offset on the original input before reformatting or normalizing line endings.

Try these changes to the input of `Json.from<Seat>` independently.

| JSON | First check that fails | Why |
| --- | --- | --- |
| `{"id":7,}` | Syntax | An object key must follow the comma. |
| `{"id":7,"\u0069d":8}` | Document indexing | Both keys decode to `id`. |
| `{"id":7,"zone":null}` | Typed read | The field is present. Its initializer only applies when absent. |
| `{"id":7,"row":2}` | Strict record close | The model leaves `row` unconsumed. |

For an untyped view, use `exists()` before `textOr(fallback)` when absence
matters. A missing key gives `exists() == false`. A JSON null exists and
has kind `"null"`. Both lookups return the same fallback from `textOr`.

## Defining a schema

- `@Codec` enables both directions. Choose `@Encode` or `@Decode` for one.
- Public fields appear in declaration order. Use `@Include` for a private
  field. Use `@Ignore`, `@IgnoreEncode` or `@IgnoreDecode` to omit fields.
- `@Field(produce: "name", receive: "full_name")` writes `name` and reads
  `full_name`. An omitted direction uses the declared field name. Keys
  must be unique per direction. Replace an old `@Name` with both keys set
  to the old wire name.
- Fields are required by default. `@Default` uses the field initializer
  when the key is absent. `@Strict` on the model rejects extra keys.
- An explicit constructor must accept every decoded field by its Moi name
  and type. The compiler calls this constructor directly.
- `@Use(Change)` selects a field adapter. For an integer field, provide
  public static methods `encode(writer: Writer, data: int): void` and
  `decode(reader: Reader): int` for the enabled directions.

## Trace a generated codec

1. [`emitCodecIntrinsic`](../../bootstrap/src/codegen/CodecEmit.moi)
   chooses the traversal for the closed type. For a record, `codecObject`
   substitutes generic field types, resolves directional keys and emits
   the constructor call or the writer operations. When adding a field rule,
   check both directions. A field that writes `name` and reads `full_name`
   needs separate input and output fixtures.
2. [`JsonDocument`](../../bootstrap/library/serialization/json/JsonDocument.moi)
   validates the input before model construction. It indexes the position
   after each container so a traversal can skip its contents. Key comparison
   uses unescaped names, including those in objects the model never visits.
3. [`JsonInput`](../../bootstrap/library/serialization/json/JsonInput.moi)
   records selected keys per traversal. `closeRecord(true)` rejects unseen
   keys. A scalar reader can return a placeholder after recording the first
   error. `Json.decode` checks `canBuild()` again after traversal to prevent
   publishing that value.

The format-independent entry points are `Codec.write(writer, value)` and
`Codec.read<T>(reader)`. They traverse fields using the Reader and Writer
interfaces. Check `reader.canBuild()` or `writer.isValid()` after traversal
when using these APIs directly. The compiler specializes closed types in
its existing instance cache. Generated code accesses fields directly.
The JSON encoder reuses a frame per nesting level. `Json.encode` takes
ownership of the completed output buffer. Low-level users can choose
`writer.bytes()` for a snapshot or `writer.takeBytes()` to transfer the
buffer and invalidate the writer until `initialize()`.

Library authors can declare typed metadata in Moi. For example,
`macro Table(name: string, archived: bool = false) on class, struct`
allows `@Table("users")` on a model. Arguments are named or positional
constants of type string, int or bool. A declaration ends at the end of
its line. See [static metadata](metaprogramming.md) for typed processors,
mapping and generated method inspection.
Legacy bare markers still work. Diagnostic `MOISL4044` covers malformed
Macros, targets and duplicates. `MOISL4045` covers missing directions,
incompatible fields, adapters and constructors. Single-file analysis
validates local Macro definitions and applications. Use a project build to
check imported types and generated codecs.

## Preview boundaries

The JSON implementation handles strings, booleans, integers, simple enums,
annotated records, closed generic models, arrays, `Array<T>` and
`LinearMap<string, T>`. The integer reader checks the requested width and
sign with a signed 64-bit upper bound. Fractional and exponential notation
cannot populate integer fields. JSON null has no implicit default.
The codec limits input and output to 1 MiB and nesting to 64 levels.
Typed input allows up to 1,024 keys per object. Recursive values fail at
the nesting limit. Object identity is not preserved.

[HttpSockets](../research/pulsar-http.md) uses the same encoding for models.
Strings and byte buffers are sent raw. Use `Json.toString` first to send
a quoted JSON string. A socket write adds no HTTP headers or delimiters.

## Verify a change

The [codec project](../../bootstrap/fixtures/projects/codec/Main.moi)
prints the public fields and returns 42 on success. The
[codec regression suite](../../scripts/test-codecs.py) also exercises
rejection paths, constructor checks and writer reuse.
Run `python3 scripts/test-codecs.py <compiler>` and
`sh scripts/test-library-contracts.sh <compiler> --case codec --case jsonReader --case jsonNavigation`.
On Linux run `python scripts/test-http-sockets.py <httpCodec-binary> --codec`
in an isolated network namespace for the backpressure test.
