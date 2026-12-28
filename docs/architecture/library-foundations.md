# Foundation APIs in the 0.1 preview

All names below are relative to `moilang.library`. Import each type explicitly.
The linked projects are executable examples. Each returns 42 on success.
Use a compiler built from the same checkout. An older compiler may recognize
the loop syntax without implementing its iterator calls.

## Design and platform boundaries

The examples apply the SOLID principles described by Klaus Iglberger in
*The SOLID Principles*. Each rule has an observable consequence here.

| Principle | Contract to preserve |
| --- | --- |
| Single responsibility | `JsonDocument` indexes tokens once. Each `JsonInput` owns decoding progress and returns a copy of its error. A `JsonValue` lookup cannot move the decoding cursor. |
| Open/closed | A new collection provides its own iterator. Adding a source or a progression requires no edit to the compiler's collection list. |
| Liskov substitution | Readers share the same EOF, short-read and zero-length rules. A full writer can return zero without losing pending input in `StreamCopy`. |
| Interface segregation | A read-only traversal exposes `Iterator<T>`. Replacement needs `MutableIterator<T>`. A block destination need not support closing or flushing. |
| Dependency inversion | Benchmarks accept a monotonic clock. The reactor depends on a readiness queue. A transaction accepts a connection provided by the caller. |

| Environment | Scope of the evidence |
| --- | --- |
| Windows x86-64 bootstrap VM | All linked consumer projects. Directory and socket calls depend on the host capabilities. A missing capability has an explicit error path. |
| Linux x86-64 native preview | The [evidence log](../roadmap/evidence.md) identifies the executed consumers and memory measurements. |
| Other native targets and embedded boards | Portable imports are checked statically. Simulated devices exercise queue and clock behavior. Execution and memory use on these targets remain unverified for these additions. |

## Class initialization and optional fields

A class field needs a declaration initializer or a value supplied during
construction. With an explicit constructor, every successful path to the end
of the body must initialize the field. This includes each reachable arm
of an exhaustive enum match. A loop that may run zero times cannot establish
initialization alone. Assigning to a parameter with the same name leaves the
field unchanged. Use `this.name = name` to set it.

Before passing `this` or calling an instance method on it, complete the
required writes. MOISL4055 reports an incomplete construction. MOISL4056
identifies a direct read before the field has a value. Without an explicit
constructor, positional and named construction must supply all required fields.

An omitted `moilang.library.core.Option<T>` field (also spelled `T?`) starts
as an empty option. Each instance gets its own option. Other wrappers can
supply an empty state explicitly with a declaration initializer. A
`Result<T, E>` field needs a real success or failure.

### Fallible constructors

A constructor without an explicit return or fallible propagation produces the instance. A return inside
a nested callback belongs to that callback. Import `moilang.library.core.Error` to implement the error contract.
The compiler loads Result for fallible construction. Import
`moilang.library.core.Result` when naming it explicitly, including in patterns.
Each explicit return must supply an error instance (MOISL4057). Failure can
precede field initialization. Falling through wraps the initialized receiver
in `Result.Success`.

For a class named `Score`, the inferred type is `Result<Score, ScoreError>`.
The compiler creates one variant per distinct error type, such as
`ScoreError.Negative(reason)`. The enum forwards `code()` and `message()` to
the original payload. A propagated `!` adds the error type of the expression
to this same enum, even when the constructor has no explicit return. If the
constructor itself returns an existing `ScoreError`, its generated sum is
named `ScoreConstructionError`. Other naming collisions report MOISL4059.

## Results and error handling

The public enum `Result<T, E: Error>` has two variants, `Success(T)` and
`Failure(E)`. This closes the previous interface to external implementations.
`Success<T>` and `Failure<E>` remain available as narrowed types.
Use `Success()` for a completed operation without a payload. The compiler
rejects both old two-argument forms with MOISL4030. A function that can
return either variant declares `Result<T, E>`.

```moi
let math = Integers()
let low = -2147483647 - 1
math.abs(low).ifError(e -> {
    checks.assertErrorCode(1, e)
    checks.assertEqual("signed 32-bit integer overflow", e.message())
})
```

On a `Result`, the callback receives the original error once, synchronously.
`ifError` returns true when the handler ran and false on success. A concrete
`Failure` can invoke it directly. A concrete `Success` has no such method.
Use `!` to propagate to a compatible caller and `errorOr` to supply a fallback.
A failure propagated out of `main` panics. Use adjacent `!!` to assert success
locally. It unwraps one result, adds no error to the enclosing signature and
panics immediately on failure. A panic reports the method, error code and
message, then terminates with status 70.

```moi
let checked = now.minusYears(18)!
let asserted = now.minusYears(18)!!
```

The observer overloads of `ifFailure` and `ifSuccess` pass the original `E`
or `T` and return a boolean indicating whether the callback ran. A failure
observer may omit the argument. When the callback returns the opposite
variant, the method returns a new `Result<T, E>` on the matching branch
and preserves the original result on the other branch.

```moi
let rejected: Result<int, HexError> = Result.Failure(HexError(7, 0, "invalid"))
let recovered = rejected.ifFailure((e) -> Success<int>(e.code() + 35))
let checked = recovered.ifSuccess((t) -> Failure<HexError>(HexError(t, 0, "rejected")))
```

For a `Result<Outcome, Error>` where
`Outcome` has the variants `Accepted` and `Rejected`, the handler can match the enum.

```moi
result.ifError(() -> { Console.printline("Erro!") })
result.ifSuccess((s) -> {
    let code = match s {
        Outcome.Accepted -> 42,
        Outcome.Rejected -> 1
    }
    Console.printline(code)
})
```

`ErrorGroup<E>` copies the input sequence and retains each error by
reference in insertion order, including duplicates. Use `ErrorGroup<Error>`
for multiple domains. Check the domain before interpreting a code.
`Assertions.assertFailureCode` rejects successes, even for expected code
zero. For a typed payload, `checks.assertFailureWhere(result, e -> e.offset == 7)`
records exactly one assertion and skips the predicate on success.
See [libraryErrors](../../bootstrap/fixtures/projects/libraryErrors/libraryErrors.test.moi)
and [integerMath](../../bootstrap/fixtures/projects/integerMath/Main.moi).
Run `make library-errors` with `LIBRARY_CLI` pointing to a built compiler.

## Inferred calls

Call arguments and the expected type can supply missing type arguments.
`let people: Array<User> = Array()` and `let people = Array<User>()`
are equivalent. An untyped `Array()` without context produces MOISL4031.
Inheritance and implementation declarations keep explicit type arguments.
The [inference project](../../bootstrap/fixtures/projects/inference/Main.moi)
shows nested calls and a typed JSON round trip with `@Codec`,
`let content = Json.encode(user)!` and `let decoded: User = Json.decode(content)!`.

## Optional values and variadic arguments

Import `moilang.library.core.Option`, `moilang.library.core.Some` and
`moilang.library.core.None`. The suffix `T?` denotes `Option<T>`.
Write `let count: int? = None()` or `let count = Some(0)`.
A bare value never becomes an option implicitly. `int?[]` holds optional
elements. `int[]?` can lack the entire array. Only a Result supports `!`.

Use `ifSome`, `ifNone`, `map`, `flatMap` or `valueOr` for non-consuming access.
A match binding `Some(value)` takes the payload. `Some(_)` checks presence
without taking it. Handle `None()` or include a catch-all. Use
`Option.owned(resource)` to arrange lexical cleanup of a Releasable,
as in [optionContracts](../../bootstrap/fixtures/projects/optionContracts/optionContracts.test.moi).
Calling `take()` requires a present value and transfers cleanup responsibility.

A final parameter such as `func collect<T>(values: T...): T[] { return values }`
receives a fresh array. The caller can mix values and spreads, for example
`collect(1, raw..., 4, wrapped...)` where raw is `int[]` and wrapped
is `Array<int>`. Each operand runs once in source order. Copies are shallow.
Spreads cannot duplicate exclusive owners. Zero arguments require type
information such as `collect<int>()`. Native nested arrays and external C
variadic calls are outside this contract. See the [varargs tests](../../bootstrap/fixtures/projects/varargs/varargs.test.moi).

## Iteration and comparison

[Deque](../../bootstrap/fixtures/projects/dequeContracts/Main.moi) reuses
bounded ring storage. Offers return false when full. Iterators read a
front-to-back snapshot taken when the iterator is created.

[User-defined iteration](../../bootstrap/fixtures/projects/forIteration/Main.moi)
uses a collection with its own traversal policy.

```moi
func find(source: Iterable<User>): int {
    var value = 0
    for user: User in source {
        if user.name == "skip" { continue }
        if user.name == "stop" { break }
        value = value + user.id
    }
    return value
}
```

The compiler evaluates the source once before binding the immutable item.
An optional item type is checked against the element type (MOISL4001).
A native array yields elements in index order. A count `n` yields integers
from zero up to `n` exclusive. Other sources supply a synchronous, public
`iterator()` returning a cursor with `advance(): bool` and `value(): T`.
The loop calls `value` only after a successful advance. A continue jumps to
the next advance. A break makes no further cursor calls. A missing or
incompatible operation reports MOISL4012. Each cursor must stay exhausted
after its first false result. The caller owns the source and its resources.

The [collection consumer](../../bootstrap/fixtures/projects/collectionIteration/Main.moi)
exercises the following contracts.

| Package and operation | Ownership and limits |
| --- | --- |
| `collections.iteration.Iterable<T>.iterator(): Iterator<T>` | Each call starts a new traversal. `Array<T>` copies its slots once per iterator. The objects in the slots remain shared. |
| `Array<T>.mutableIterator(): MutableIterator<T>` | `replace(value)` changes the current slot. It returns false before or after traversal. Avoid inserts and removals until done. A length change detected at advance or replacement ends traversal. A removal followed by insertion can escape this check. |
| `collections.slice.Slice<T>(values, first, end)` and `Array<T>.section(first, end)` | Read-only shallow snapshot of a half-open interval. Negative starts and reversed intervals are empty. The upper limit clips to the length. Existing `slice` returns a copied array. |
| `collections.range.Range<T>(start, stop, progression)` | A `Progression<T>` supplies `before` and `step`. The lazy traversal stops at the excluded bound or on a step without strict progress. The provider must avoid overflow. |
| `flow.Flow.fromIterable(source)` | Materializes a finite input once. Pass an explicitly typed `Iterable<T>` for generic inference. A Flow cursor implements `Iterator<T>`. |

In `core.comparison`, `Comparable<T>.compareTo(other)` gives a natural order.
`Comparator<T>.compare(left, right)` gives a caller-selected order.
Negative, zero and positive results mean before, equivalent and after.
`algorithms.ordering.Ordering<T>` adapts an existing strict less-than callback.
`Equatable<T>.equals(other)` defines value equality and `Hashable.hashCode()`
provides a stable integer hash. Implementations must hash equal keys alike.
These contracts leave the built-in equality operator and existing hash
collection callbacks unchanged.

## Text and encoding

[Text examples](../../bootstrap/fixtures/projects/textFoundation/Main.moi)
use zero-based UTF-8 byte offsets. A scalar is a Unicode code point outside
the surrogate range. These operations do not normalize or segment graphemes.

| Type under `text` | Operation and failure behavior |
| --- | --- |
| [Strings](../../bootstrap/fixtures/projects/portableText/portableText.test.moi) | Exact `startsWith`, `endsWith`, `contains` and `indexOf`. The empty needle starts at zero. A missing needle gives −1. `trimAscii` handles space and codes 9 through 13. |
| `StringScanner` | `nextWord()` skips leading ASCII whitespace and consumes one separator after the word. `nextLine()` strips LF or CRLF. Both return `string?`. On absence check `errorOffset()` for malformed input. A final newline adds no extra line. |
| `StringBuilder`, `StringWriter` | `append(text)` is the minimal writer contract. Builder also supports `appendBytes`, `appendScalar`, `byteCount`, `clear` and `toString`. Rejected appends preserve the buffer. |
| `StringReader`, `StringView` | `read()` gives a scalar, −1 at EOF or −2 for bad input. `StringView(buffer, first, end)` shares an immutable byte buffer and validates the selected bytes. Check `errorOffset()` before using the view. |
| `StringTokenizer`, `StringJoiner` | `split(text, delimiter)` uses one scalar and retains empty fields. `join<T>(values, delimiter, render)` returns a typed result. `write<T>` may leave a prefix in the caller's writer on failure. |
| `conversion.IntegerParser`, `format.NumberFormatter` | `parse(text)` checks signed 32-bit decimal with one optional sign and no whitespace. `parseSpan` accepts byte bounds, width and signedness for codecs. The unsigned 64-bit limit is 2⁶³−1. `format(value)` emits canonical decimal. |
| `format.StringFormatter` | `format(pattern, values)` consumes one string per `{}`. Double braces escape braces. Malformed patterns and argument count mismatches return `TextError`. |
| `utf8.Utf8Decoder`, `utf8.Utf8Encoder` | Feed one unsigned byte at a time. A nonnegative result is a scalar, −1 denotes pending bytes and −2 a sticky error. Check `errorOffset()` at EOF, then `reset()` before reuse. `append(output, scalar)` leaves output intact on invalid input. |
| `utf16.Utf16` | `encode` and `decode` convert strings and UTF-16 code units. Unpaired surrogates fail. The caller chooses byte order and BOM policy. |

[`binary.MutableByteBuffer`](../../bootstrap/fixtures/projects/portableBlocks/portableBlocks.test.moi)
stores `uint8[]` so the entire octet range fits. `at(index)` returns `uint8?`.
`set`, `append` and `appendBlock(values, offset, count)` reject invalid
input before mutation. `snapshot()` copies into the existing immutable
`ByteBuffer`. The VM still stores numbers in full slots.

[Binary examples](../../bootstrap/fixtures/projects/binaryEncoding/Main.moi)
use immutable `binary.ByteBuffer` and `Result` with `encoding.BinaryError`.
`encoding.base64.Base64` accepts the standard alphabet with canonical padding
and zero unused bits. Whitespace is invalid. `encoding.binary.IntegerCodec`
takes a `ByteOrder` and checks width (1–8 bytes), signedness and bounds.
`decode(buffer, offset, width, signed)` and `encode(value, width, signed)`
use a signed 64-bit carrier. Values above its positive limit fail.

[JSON navigation](../../bootstrap/fixtures/projects/jsonNavigation/Main.moi)
starts with `Json.parse(text)`, returning `Result<JsonValue, DecodingError>`.
Use `field(name)` and `at(index)` to descend through a document. A missing
value propagates through further lookups and has `exists() == false`.
JSON null exists and has kind `"null"`. The `raw()` method preserves the
original numeric spelling. Use `textOr(fallback)` to decode a string.
Handles share one validated index and keep the document alive. Direct
callers of `JsonDocument(data)` must keep the supplied bytes unchanged.
Limits are 1 MiB, 64 nesting levels and 1,024 unique keys per object.
Duplicate decoded keys fail. See [typed codecs](codecs.md) for model binding.

[Incremental checksums](checksums.md) accept immutable byte blocks.
The [ustar reader](archive.md) validates uncompressed archives in memory
and returns entries subject to caller-supplied size and count limits.

## Block streams and paths

[StreamCopy.pumpResult](../../bootstrap/fixtures/projects/streamErrors/streamErrors.test.moi)
returns a count or a `StreamError` for invalid buffers, reads and writes.
The legacy `pump()` maps failures to -2. Pending writes survive retries.

[Block examples](../../bootstrap/fixtures/projects/streamBlocks/Main.moi)
exercise `io.stream.Reader<T>.readBlock` and `Writer<T>.writeBlock`.
Both receive an existing array, an offset and a count. Validate the whole
range before transfer. A zero count returns zero. Endpoints borrow the
buffer only during the call.

| Result | Read | Write |
| --- | --- | --- |
| Positive | Slots filled | Prefix accepted |
| 0 on nonempty request | Invalid source behavior | Retry after making space |
| −1 | End of input | Invalid destination behavior |
| −2 | Bad bounds or failure | Bad bounds or failure |

`MemoryStream` owns a bounded FIFO. Empty means EOF for the current read.
`BufferedReader(source, capacity)` fills from at most one upstream request
per call. Its `available()` counts unread buffered bytes. Flush
`BufferedWriter` explicitly. Byte destinations can accept a prefix before a
later invalid octet. The FIFO transfers blocks across wraparound directly.
`BufferedWriter(sink, capacity)` accepts the original `ByteWriter` contract
and adapts it internally. For a `Writer<int>` use
`BufferedBlockWriter(sink, capacity)` to submit whole blocks. A flush snapshots the
queue once and submits blocks until it drains or encounters backpressure,
failure or an invalid count. Only the acknowledged prefix leaves the queue.
Existing stream contracts keep signed counts and integer slots for checked
input, EOF and failures.

`LimitedReader<T>(source, limit)` takes an explicitly typed `Reader<T>`.
It caps each request at `remaining()` and consumes only reported progress.
A positive request at the limit returns −1 without reading ahead. A negative
limit, invalid interval, zero progress or over-report returns −2.

Use explicitly typed `Reader<T>` and `Writer<T>` variables when constructing
`StreamCopy<T>(input, output, scratch)`. Supply a nonempty scratch array.
`pump()` attempts one transfer. `copy()` repeats until EOF, backpressure
or failure. Keep the instance and scratch intact while `pending() > 0`.
The caller owns retries, flushing and closing.

`io.path.Path` uses slash-separated lexical paths. Backslash is an ordinary
character. `normalize("")` is dot. NUL and malformed UTF-8 yield an empty
result. A rooted child replaces its base in `join`. Lexical normalization
cannot enforce filesystem containment through links. `io.fs.Directory`
passes the original path to the host. `exists` and `list` return typed file
results. Listing order follows the provider. A bootstrap host without the
required capability returns `FileError` code 5.

## Numbers, time and cancellation

- [Integer operations](../../bootstrap/fixtures/projects/integerMath/Main.moi)
  use `math.integer.Integers` for checked 32-bit arithmetic, powers, gcd and
  lcm. `fromInt64` checks the full signed range before narrowing to `int`.
  Errors distinguish overflow, zero divisors, inverted limits and
  negative exponents. `math.bits.Bits` treats the low 32 bits as a word and
  reduces rotation counts modulo 32. Both rely on 64-bit execution slots.
- [Time arithmetic](../../bootstrap/fixtures/projects/foundation/Main.moi)
  uses signed 64-bit milliseconds. `time.Duration` stores elapsed time.
  `time.Instant` stores Unix time. `plus`, duration subtraction and
  `Instant.until` report overflow via `TimeError`. Whole seconds truncate
  toward zero. Applications inject `Clock.now()` for wall time.
- [Civil dates](../../bootstrap/fixtures/projects/calendar/Main.moi) use
  `LocalDate(year, month, day)` and `LocalTime(hour, minute, second, millisecond)`.
  Check `isValid()` after construction. The Gregorian range is 1–9999.
  Day zero is 1970-01-01. ISO weekdays run Monday 1 through Sunday 7.
  Invalid dates give weekday zero. Conversion and addition return typed
  errors. A day has 86,400,000 milliseconds. `LocalDateTime` pairs a date and
  a wall time. `OffsetDateTime.fromInstant(value, offset)` and `toInstant()`
  use a fixed `time.timezone.ZoneOffset` in minutes east of UTC (−1080 to
  1080). The calendar range applies after shifting into local time.
- Typed components in `moilang.library.time` expose `value()`, `isValid()`,
  `equals(other)` and `compareTo(other)`. Import each component you use.

  ```moi
  let year = Year(2024)
  let month = Month(2)
  let day = Day(29)
  let date = LocalDate.of(year, month, day)
  let whole = LocalTime.of(Hour(23), Minute(59), Second(58))
  let time = LocalTime.of(Hour(23), Minute(59), Second(58), Millisecond(7))
  ```

  Both factories return a Result with CalendarError. Omitting the last
  component defaults milliseconds to zero, including in `LocalTime(23, 59, 58)`.
  The final parameter is variadic. More than one millisecond component
  produces InvalidTime in the factory and an invalid value in the constructor.
  Day accepts 1 through
  31. Use `day.isValidFor(year, month)` to check a specific date. The year
  exposes `isLeapYear()` and `daysInYear()`. For invalid arguments,
  `daysInYear()` and `month.daysInMonth(year)` return zero.
  On a LocalDate or LocalTime, use `yearPart()`, `monthPart()`, `dayPart()`,
  `hourPart()`, `minutePart()`, `secondPart()` or `millisecondPart()` for
  typed components. Existing numeric accessors still return int32.
- `LocalDate.now()`, `LocalTime.now()`, `LocalDateTime.now()` and
  `OffsetDateTime.now()` return `Result<T, ClockError>`. Each call samples
  the instant and its local offset together. Read one offset date-time if
  several fields must agree across midnight. Use `nowWith(clock)` with a
  `WallClock` for deterministic tests. See the dateTimeNow project for
  propagation with `!` and handling with `ifError`.
  Native Linux and Darwin use `/etc/localtime` or a supported `TZ` name.
  Seasonal offsets beyond the last explicit TZif transition and leap-second
  tables are unsupported. Windows bootstrap bundles built with `make bootstrap-build`
  and the pinned compatibility patch sample UTC once and project it through the
  Windows dynamic time-zone rules. This uses the system zone regardless of `TZ`.
  Earlier seeds and hosts without that conversion report `UnsupportedPlatform`.
  Selecting a zone or querying transitions is outside the `now()` contract.
- Create signed intervals with `Duration.seconds(n)`, `minutes(n)`, `hours(n)`,
  `days(n)` or `weeks(n)`. Each takes an int32 count. A day is exactly 24 hours.
  Inside a function returning a result with `ClockError`, read the clock first.

  ```moi
  let current = LocalDateTime.now()!
  let previous = current.minus(Duration.days(7))
  ```

  Handle `previous` as a `Result<LocalDateTime, CalendarError>`. Both `plus`
  and `minus` accept a duration. Local times wrap at midnight. Local dates
  require whole days (error 5 for a fractional day). LocalDate exposes
  `isLeapYear()` and `daysInMonth()`. Calendar shifts with `plusYears(n)` and
  `minusYears(n)` clamp February 29 to February 28 in a common year. They
  preserve the local time and any fixed offset. Use `start.until(end)` for
  the signed duration between local date-times or offset date-times.
  Instant arithmetic uses `TimeError` for overflow.
- `Duration.years(n)` and `Duration.decades(n)` accept signed int32 counts
  and return a `CalendarPeriod`. A decade shifts ten Gregorian years.
  LocalDate, LocalDateTime and OffsetDateTime accept both CalendarPeriod
  and Duration through DateSpan. The target year is calculated in one step
  before the day is clamped. February 29, 2024 plus four years is February
  29, 2028. Adding a year to March 1, 2023 crosses 366 days.
  Years outside 1–9999 return an error. LocalTime and Instant accept only
  elapsed durations. To shift an instant by calendar years, first project
  it into an OffsetDateTime with the desired offset.

  ```moi
  let sevenYearsAgo = current.minus(Duration.years(7))
  let later = current.plus(Duration.decades(7))
  ```
- Subtracting two local dates returns signed whole calendar years. The
  anniversary of February 29 falls on February 28 in common years.
  Subtracting two local date-times or two offset date-times returns elapsed
  duration. A date span still shifts the receiver.

  ```moi
  let now = LocalDate(2025, 2, 28)
  let birthDate = LocalDate(2000, 2, 29)
  let age = match now.minus(birthDate) {
      Result.Success(years) -> years,
      Result.Failure(_) -> -1
  }
  ```

- Import `moilang.library.time.DateTimeFormatter` to format civil values.

  ```moi
  let fmt = DateTimeFormatter.ofPattern("dd/MM/yyyy 'às' HH:mm:ss")
  let text = fmt.format(current)
  ```

  Use `format` for LocalDateTime, `formatDate` for LocalDate, `formatTime`
  for LocalTime and `formatOffset` for OffsetDateTime. All return
  `Result<string, TextError>`. A malformed pattern reports its zero-based
  byte offset. Invalid values and missing fields also return failures.

  | Pattern | Meaning |
  | --- | --- |
  | `yyyy`, `yy` | Four-digit year or its last two digits |
  | `M`, `d`, `H`, `m`, `s` | Month, day, 24-hour clock hour, minute, second. Double the letter to pad with zero. |
  | `S`, `SS`, `SSS` | First one, two or three fractional second digits |
  | `X`, `XX`, `XXX` | Offset as ±HH with optional minutes, ±HHmm or ±HH:mm. UTC renders as Z. |
  | `'text'`, `''` | Literal text or a single apostrophe |

  Formatting is numeric and locale independent. Quote literal ASCII letters,
  including the T in `yyyy-MM-dd'T'HH:mm:ss.SSSXXX`.
- [Cooperative cancellation](../../bootstrap/fixtures/projects/cancellationContext/Main.moi)
  uses `concurrency.context.CancellationSource.token()`, `Deadline(clock, ms)`
  and `Context(parent, deadline)`. Poll `check()` at interruptible boundaries.
  Parent cancellation takes priority (code 1) over local expiry (code 2).
  Nonpositive budgets expire immediately. These objects are local.
  Pulsar snapshots do not propagate later changes. Use `Pulsar.cancel()`
  for a task handle.

## Tests and application adapters

- [Property<T>](../../bootstrap/fixtures/projects/propertyChecks/propertyChecks.test.moi)
  takes a generator from zero-based index to sample and a predicate over that
  sample. `check(count)` returns the tested count or a typed `PropertyError`.
  Match `error.kind()` against `PropertyErrorKind.Counterexample` and use
  `property.replay(error.argument())` to run just the failing case. Provide a
  deterministic generator and predicate for reproducibility. Invalid counts
  and negative replay indices fail before either callback runs. The runner
  retains no samples and requires no host, clock or random source.
- [TestRunner](../../bootstrap/fixtures/projects/foundation/Main.moi) registers
  named functions accepting `testing.assertions.Assertions`. Empty and
  duplicate names fail registration. `run()` uses registration order and
  `runMatching(name)` selects an exact name. No matching tests, invalid
  counters or assertion failures prevent success. Each run gets fresh
  counters. The caller chooses reporting and exit status.
- [Benchmark<T>](../../bootstrap/fixtures/projects/calendar/Main.moi) takes
  a monotonic clock and an operation. `measure(input, iterations)` returns
  an iteration count and total elapsed milliseconds. Nonpositive counts are
  invalid. A zero elapsed time may reflect clock resolution.
- [Structured logs](../../bootstrap/fixtures/projects/structuredLogging/Main.moi)
  compose `Logger`, `logging.structured.JsonLogSink<T>` and
  `JsonLogEncoder<T>`. Levels TRACE through ERROR have values 0–4.
  Filtering precedes formatting. Supply a typed `Map<string,T>` and a
  renderer. Context order follows the map. Rejected events increment
  `failureCount()` without reaching the destination.
- [Database transactions](database-contracts.md) use a provider supplied by
  the application. [HTTP readiness](../../bootstrap/library/net/http/ReadinessQueue.moi)
  is borrowed from the queue owner for one poll cycle. The existing socket
  owner retains responsibility for descriptor cleanup.

## Running tests

Each `*.test.moi` file is a program with its own `main`. For a project whose
root package is `example`, save this as `math.test.moi`.

```moi
package example
import moilang.library.cli.TestApplication
import moilang.library.testing.TestRunner
import moilang.library.testing.TestSuite
import moilang.library.testing.assertions.Assertions

func addition(checks: Assertions): void {
    checks.assertEqual(42, 20 + 22)
}

func main(): int {
    let runner = TestRunner()
    let suite = TestSuite(runner, "math")
    suite.add("addition", addition)
    let app = TestApplication()
    return app.runChecked(runner, 1)
}
```

```sh
moil test math.test.moi
moil test math.test.moi --filter math/addition --report json
```

The runner owns registration order. A suite prefixes each case with its
group and a slash. A [fixture](../../bootstrap/fixtures/projects/suiteContracts/suiteContracts.test.moi)
receives the same assertion counters during setup, execution and teardown.
Failed setup skips the body. Teardown runs after ordinary assertion failures,
including setup failures. A VM trap aborts the program. Both implementations
of `TestReporter` return strings, so portable consumers can choose their own
output destination. The CLI adapter reads the selection and prints the report.
Use `runChecked` to validate the number of registered cases before filtering,
or `run` when the count is dynamic.

| Environment | Discovery and execution |
| --- | --- |
| All test-capable VM drivers | Accept a file or a directory, defaulting to the current directory. An explicit file bypasses discovery. |
| Hosts with directory enumeration | Discover direct children ending in `.test.moi`, without recursion. |
| Windows PowerShell driver | The installed `moil.ps1` enumerates direct children and passes a private temporary list to the bootstrap. The driver removes the list after execution. |
| Direct Windows `moil.exe` and hosts without directory enumeration | Use an explicit file or supply `tests.list`. This also works when the PowerShell execution policy blocks scripts. |
| Installed POSIX driver | `moil test --native` compiles, links and runs each selected file in a temporary directory using the host toolchain. It accepts `--filter` and console reporting. |

If present, [tests.list](../../tests.list) takes precedence over enumeration.
Use one relative path per line with forward slashes. LF and CRLF work.
Empty lines are ignored. Missing files, duplicates, absolute paths and
`.` or `..` segments invalidate the selection. Files execute in UTF-8 byte
order, each with fresh VM state. The repository manifest selects standalone
test programs. The CLI integration suite requires the process captures from
`scripts/test-cli-options.sh` and runs separately.

`--filter` matches a complete, case-sensitive name. A file without a match
is skipped. If nothing matches, the command fails. Existing programs returning
0 or 42 work unfiltered. Use `TestApplication` for exact selection and
per-case reporting. A legacy entry may execute before the driver detects an
unsupported filter. The command returns 0 for success, 1 for a failure or
empty selection and 2 for invalid arguments.

`--report console` is the default. `--report json` writes one object with
file counts `passed` and `failed` plus a `files` array. Each entry has a path
in `file`, a `status` and, for participating suites, a `result` with test and
assertion counts and failed names. Console mode provides compiler diagnostics.

`--list` prints one selected path per line without compiling or running code.
It is exclusive with filtering, coverage and report selection. The native
driver consumes this listing. A native filter requires `TestApplication`.
An unsupported native flag combination exits with 2.

`--coverage` measures distinct decoded VM instruction positions visited
in each image. The denominator includes the test harness and imported
library code, including uncalled functions. Repeating a loop does not
increase the count after the first visit. This is bytecode coverage.
Source lines, branch coverage and native instrumentation remain outside
this metric. Pulsar workers with isolated VM snapshots do not merge their
private counters into the parent.

`--report junit` emits one XML document with a suite for each file,
named test cases and failure elements. Compile errors and legacy entries
use a synthetic case. With coverage enabled, JUnit properties and the JSON
`coverage` object expose `executedInstructions` and `totalInstructions`.
Use the process status to distinguish a fully skipped selection from success.

## Fixed arrays and list mutation (#216)

In application source, an array literal determines the length of its
`T[]`. Indexed writes replace existing elements. A zero-length array
has no writable slots. The compiler reports MOISL4061 for attempted
`push` or `pop` calls. The same restriction applies through a read-only
`List<T>` reference, even when the concrete object is mutable.

```moi
package example
import moilang.library.collections.array.Array
import moilang.library.collections.list.ArrayList
import moilang.library.collections.list.MutableList

func main(): int {
    let samples = Array.filled(128, 0)
    samples[127] = 42
    let pending: MutableList<int> = ArrayList<int>()
    pending.push(samples[127])
    let snapshot = pending.snapshot()
    let last = pending.pop()
    if snapshot.len() != 1 || pending.count() != 0 { return 1 }
    return last
}
```

Use `MutableList<T>` with `ArrayList<T>` or `LinkedList<T>` for a
variable number of elements. Both implementations push at the tail.
Calling pop on an empty list fails with runtime status 70. Check
`isEmpty()` before calling pop when underflow is expected. Implementers
of MutableList must now supply both methods. Existing stack APIs are
unchanged. A list snapshot copies the slots and retains element references.

The generic library collection `Array<T>` remains a growable builder.
For JSON quoting, decimal formatting and UTF-8 or UTF-16 encoding,
replace the former output array with an `Array<int32>`. Call
`takeElements()` to hand off the completed buffer and empty the builder.
The compiler uses a private appendTo hook for variadic arguments.

This is a source-level change. The bootstrap compiler, runtime and
standard library still use internal resizable storage opcodes. The
physical slot representation is unchanged. A compiler must not use
this surface restriction alone to eliminate bounds checks across unknown
calls. Rebuild dependents with the matching library and migrate resizing
calls before adopting this revision.
