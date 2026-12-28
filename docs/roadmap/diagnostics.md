# Diagnostic correspondence

The seed keeps its own diagnostic namespace: `MOIL1xxx` for lexical errors,
`MOIL2xxx` for parse errors, `MOIL3xxx` for lowering, `MOIL4xxx` for semantic and
type errors, and `MOIL5xxx` for borrow and capture errors. The implemented
borrow and capture codes are `MOIL5001` (use after move; SPEC-0002,
corresponds to `MOIL0240`), `MOIL5002` (move out of a field or element;
corresponds to `MOIL0251`), `MOIL5003` (pulsar capture), `MOIL5004`
(direct calls to the appended native runtime) and `MOIL5005` (pointer loans).
`MOIW0xxx` codes are warnings. `MOIL4013` and `MOIL4014` are reserved below
and are not produced: a duplicate top-level function sets phase 16, and the
formatter prints `MOIL3001`. `MOIL6017` is produced by the project formatter.
Seed messages report a 1-based line and a byte
span in the single input buffer. `moil check` reports `MOILnnnn` codes with
line and column.

A differential against the reference compares two things: the
correspondence in this table, and the position (same line, and the seed span
starts at the reference column's byte). The literal codes are not compared.
Established rows are backed by a fixture and a probe recorded in
[evidence.md](evidence.md). `MOIL4013` and `MOIL4014` are reserved names in
this catalog, not current formatter output. `MOIL6017` is emitted and still
needs a recorded regression probe.

| Seed code | Meaning | Reference code (`moil check` v0.3.0) | Seed position | Fixture |
|---|---|---|---|---|
| `MOIL1001` | Lexical error | Lexer diagnostics (no single code) | Whole line | `invalidLex` |
| `MOIL2001` | Parse error; names an expected delimiter or identifier when known, otherwise shows the nearby token | Parser diagnostics, e.g. `MOIL0106` | Failing token | `invalidParse` |
| `MOIL3001` | Unsupported construct or invalid lowering, with a hint to check the supported subset | No counterpart (seed subset limit) | Line and function index; project builds map the location back to a file | `invalidRuntimeArity`, `invalidStaticCall` |
| `MOIL4001` | `let`/`var` annotation does not match initializer | `MOIL0138` | Binding name | `invalidTypedLet` |
| `MOIL4002` | Assignment type does not match local binding | `MOIL0132` | Binding name | `invalidTypedAssignment` |
| `MOIL4003` | Assignment type does not match field | `MOIL0132` | Field name | `invalidFieldAssignment` |
| `MOIL4004` | Non-exhaustive `match` on an enum | `MOIL0205` | `match` keyword | `invalidMatchExpression`, `invalidMatchStatement` |
| `MOIL4005` | Assignment to an immutable binding (`let`, parameter, `for` or `match` binding) | `MOIL0047` | Binding name in the assignment | `invalidImmutableLet`, `invalidImmutableParam`, `invalidImmutableFor` |
| `MOIL4006` | Call argument count differs from the parameter count (function, static or instance method, `pulsar` call or nonzero-arity `defer` function), or a constructor receives more arguments than the class has fields | `MOIL0131` | Called name | `invalidCallArity`, `invalidMethodArity`, `invalidConstructorArity` |
| `MOIL4007` | Argument type does not match the parameter (function, static or instance method, positional constructor field, or `push` element type) | `MOIL0132` | Opening `(` of the call | `invalidArgType`, `invalidMethodArgType`, `invalidConstructorType`, `invalidPushType` |
| `MOIL4008` | Binary, comparison or logical operator applied to known incompatible operand types | `MOIL0133` | Operator token | `invalidBinaryType`, `invalidCompareType`, `invalidStringOrder`, `invalidBoolOrder`, `warnMismatch` |
| `MOIL4009` | Unary operand of a known incompatible type, or a known non-`int` index | `MOIL0134` | Operator or opening `[` | `invalidUnaryNeg`, `invalidUnaryNot`, `invalidIndexType` |
| `MOIL4010` | `if`/`while` condition of a known non-`bool` type | `MOIL0135` | Start of the condition expression | `invalidIfCondition`, `invalidWhileCondition` |
| `MOIL4011` | Returned type does not match the function's declared return type (including a value returned from `void`, or a bare `return` from a non-`void` function) | `MOIL0136` | `return` keyword (or the expression of a function shorthand) | `InvalidReturnType`, `InvalidReturnInVoid`, `InvalidBareReturn`, `InvalidMethodReturnType` |
| `MOIL4015` | Binding has neither an explicit type nor an initializer | `MOIL0100` | Binding name | `InvalidUninitializedBinding` |
| `MOIL4016` | Inferred or explicit type argument does not satisfy a declared trait bound, including an additional bound | No reference differential: the pinned `moil` rejects the generic declaration | Opening `(` of the call or the type name in an annotation | `InvalidGenericTraitBound`, `InvalidGenericExplicitBound`, `InvalidGenericMultiBound`, `InvalidGenericMultiBoundForward`, `InvalidRepeatedBounds` |
| `MOIL4030` | Wrong number of explicit type arguments in a call | Self-hosted | Call site | `InvalidGenericCallArity` |
| `MOIL4031` | Type arguments cannot be determined from inputs | Self-hosted | Opening `(` of the call | `InvalidGenericMissingType` |
| `MOIL4017` | Method call through a generic type parameter without a trait bound | No reference differential: the pinned `moil` rejects the generic declaration | Method name | `InvalidGenericUnboundMethod` |
| `MOIL4018` | Duplicate implementation of the same trait for one class, including a mixed `:`/`impl` declaration | No reference differential: the pinned `moil` does not check this compiler subset | Trait name in the later declaration | `InvalidDuplicateImpl`, `InvalidMixedImpl` |
| `MOIL4019` | A function with an explicit non-`void` return type can finish without a value; loops may run zero times and both `if` arms must return | `MOIL0142` | Function name | `InvalidMissingReturn` |
| `MOIL4020` | Duplicate method name in one type, including a class method repeated in an `impl` | No reference differential for this compiler subset | Later method name | `InvalidDuplicateGenericMethod`, `InvalidClassImplMethod` |
| `MOIL4021` | A top-level call names multiple imported functions with no local-package winner | No reference differential for package-scoped function lookup | Called name, mapped to its file | `homonyms/AmbiguousMain.moi` |
| `MOIL4022` | Method name appears in more than one trait bound of a type parameter | No reference differential for this compiler subset | Method name at the call | `InvalidGenericAmbiguousBoundMethod` |
| `MOIL4023` | Private field access from outside its type | Self-hosted subset | Field name | `PointerPrivate`, bytes 138..145 |
| `MOIL5001` | Use of a moved value | `MOIL0240` | Used binding | `InvalidUseAfterMove`, `InvalidConditionalMove` |
| `MOIL5002` | Cannot move a value out of a field or array element | `MOIL0251` | `.` of a field, or `[` of an index | `InvalidFieldMove`, `InvalidElementMove` |
| `MOIL5003` | Pulsar capture cannot be proved isolated | No reference differential | Span recorded by phase 35 | phase 35 in `DiagnosticFormatter.moi`; JSON uses the same code |
| `MOIL5004` | Direct native runtime access bypasses memory isolation | Native compilation with runtime declarations appended | Called method name, phase 36 | `InvalidPulsarAddress`, line 4, bytes 68..73 |
| `MOIL5005` | Incompatible access or escaping pointer loan | Self-hosted subset | Owner or view name | `PointerOverlap`, `PointerEscape`, `PointerOwnerWrite` |
| `MOIL4012` | Type does not satisfy its declared interface or trait contract (missing method, wrong arity or signature) | None: `moil check` v0.3.0 accepts the interface fixtures and rejects the trait fixtures earlier with `MOIL0102` | Contract name in the declaration | `InterfaceMissingMethod`, `InterfaceWrongSignature`, `TraitMissingMethod`, `TraitWrongArity` |
| `MOIL4036` | Expected `:` before a class contract | New | Obsolete declaration keyword | `test-reflection-flow.py` |
| `MOIL4038` | Invalid class or property reference, inaccessible member or missing descriptor import | New | Referenced member | `test-reflection-flow.py` |
| `MOIL4037` | Unsafe capture of an exclusive, pointer or releasable value in a lambda | New | Captured identifier | `test-reflection-flow.py` |
| `MOIL4048` | Invalid `defer` operand. Use a zero-parameter function name without parentheses or a block containing one statement | Self-hosted | Operand | `test-defer.sh` |
| `MOIL4049` | A local may be read before initialization | Self-hosted | Local name | `LanguageRejections` |
| `MOIL4050` | Indexed read or write on a non-array | Self-hosted | Opening bracket | `LanguageRejections` |
| `MOIL4051` | Invalid or duplicate variant, wrong enum qualifier or incompatible payload pattern | Self-hosted | Variant, qualifier or payload | `LanguageRejections` |
| `MOIL4052` | Repeated pattern or binding, or arm following a catch-all | Self-hosted | Pattern or binding | `LanguageRejections` |
| `MOIL4053` | Incompatible arm result, block in a match expression or literal of the wrong type | Self-hosted | Pattern or arm | `LanguageRejections` |
| `MOIL4054` | Empty match or incomplete boolean match | Self-hosted | Match keyword | `LanguageRejections` |
| `MOIL4055` | Required class field missing on a construction path | Self-hosted | Field or construction site | `resultMatch` |
| `MOIL4056` | Class field read before initialization | Self-hosted | Field use | `resultMatch` |
| `MOIL4043` | Compiler-only operation used in application code | Self-hosted | Operation token | `test-reflection-flow.py` |
| `MOIL4013` | Reserved for a missing, duplicated, or parameterized entry. Not emitted | No seed diagnostic | â€” | none |
| `MOIL4014` | Reserved for a duplicate top-level function. Not emitted: phase 16 prints `MOIL3001` | `MOIL0120` | Duplicate name | none |
| `MOIL6017` | Nested library dependencies exceed the 16-level limit | No reference diagnostic | Project properties path | nested library graph |
| `MOIL6018` | Duplicate type export with the same package-qualified name | No reference differential for the project index | Type name in the later file | `homonyms/Duplicate.moi` |
| `MOIL6019` | Invalid mod.deps or stale mod.lock | Preview package resolver | Manifest or lock | Run `mpkg update` |
| `MOIL6020` | Missing or corrupt locked source | Preview package cache | Cached file | Run `mpkg fetch` |
| `MOIL7001` | Unsupported WebAssembly signature or instruction | Preview Wasm target | Function name and optional bytecode opcode | Use the [Wasm subset](../webassembly.md) |
| `MOIW0001` | (unused) Was a warning for `==`/`!=` between known, different types; those cases are now `MOIL4008` | `MOIL0133` rejects them as errors | â€” | â€” |

In native mode the Moi runtime is appended to the user source. Line
numbers and the `invalidArgType` span stay relative to the user file
(`user_end` / `sourceLine`); the Linux gate compiles `Hello.moi` to
`.s` with `native` and rechecks that fixture in native mode.

Known divergences, all recorded in [evidence.md](evidence.md):

- `MOIL4004`: `moil check` v0.3.0 compares qualified pattern names
  (`Color.Red`) with bare member names. Because of that it also rejects
  complete qualified matches, and it accepts bare variant names, which it
  treats as bindings. The seed follows the documented rule.

## Gap inventory against `moil check` v0.3.0

Probe corpus: 41 single-function negative programs inside the seed subset,
each with a single error, checked with `moil check` (and `moil build` when check
passes) and with the seed. Recorded in [evidence.md](evidence.md) on
2026-11-21. "Seed now" is the seed's behavior on that date, including
`MOIL4004`/`MOIL4005` and statement lines for `MOIL3001`. Do not treat a
gap row as the current compiler when the correspondence table records a later
fact. Return checking is `MOIL4011`. Borrow checking is `MOIL5001` and
`MOIL5002`. The duplicate-function row below names `MOIL4014`; the current
formatter prints `MOIL3001` for phase 16.

| Case | Reference | Seed now | Gap | Priority |
|---|---|---|---|---|
| Call with the wrong argument count | `MOIL0131` | `MOIL4006` (it used to emit an invalid image) | Closed | â€” |
| Constructor with extra argument | `MOIL0131` | `MOIL4006` (it used to be accepted) | Closed | â€” |
| Argument of known wrong type (function, constructor, method, `push`) | `MOIL0132` | `MOIL4007` | Closed | â€” |
| `if`/`while` condition of known non-`bool` type | `MOIL0135` | `MOIL4010` | Closed | â€” |
| Unary `-` on `string`, `!` on `int` | `MOIL0134` | `MOIL4009` | Closed | â€” |
| Binary or ordering operator on known different types, or `<`/`>`/`<=`/`>=` on strings or bools | `MOIL0133` | `MOIL4008` (it used to warn with `MOIW0001` only for `==`/`!=`) | Closed | â€” |
| Index of known non-`int` type | `MOIL0134` | `MOIL4009` | Closed | â€” |
| `return` type mismatch, value returned from `void` function | `MOIL0136` | Accepted | Function return types are not tracked | 3 |
| Initializer from a call of known return type | `MOIL0138` | Accepted | Same: return types; also blocks `match f()` in `MOIL4004` | 3 |
| Missing return on some path | `MOIL0142` | `MOIL4019` | Closed for explicit non-`void` functions with blocks and `if` branches; loops conservatively may finish | â€” |
| Undefined name or function | `MOIL0023` | `MOIL3001` at the statement line | Generic code | 4 |
| Unknown field, method or enum member | `MOIL0028` | `MOIL3001` (field, method); enum member accepted | Generic code; enum member missing | 4 |
| Call of a non-function | `MOIL0137` | `MOIL3001` at the statement line | Generic code | 4 |
| `break`/`continue` outside a loop | `MOIL0139`/`MOIL0140` | `MOIL3001` at the statement line | Generic code | 4 |
| Duplicate top-level function | `MOIL0120` | `MOIL4014` | Closed | â€” |
| Private field read outside its class | `MOIL0143` | Accepted | Missing check | 4 |
| Unknown type in an annotation | `MOIL0027` | Accepted (unknown type) | Missing check | 4 |
| `var x` with no type and no initializer | `MOIL0100` | `MOIL4015` | Closed; seed points to the binding name | â€” |
| Array literal with mixed element types | `MOIL0149` | Accepted | Array element types not tracked | 5 |
| `for x: T` with the wrong element type | `MOIL0150` | Accepted | Same | 5 |
| Empty `while true {}` (warning) | `MOIL0216` | No warning | Warning not implemented | 5 |
| Move out of an array element (`let cell = cells[0]`) | `MOIL0251` at the index expression | `MOIL3001` on the next statement that uses `cell` (the field access on an unknown type), not on the move | Borrow checker: future `MOIL5002` (SPEC-0002) | Borrow checker |
| Method call through a local alias of a field (`let local = counter; local.bump()`) | Accepted by `moil check`; `moil build` fails with `MOIL0400` (cannot lower call to SnBC) | Accepted and lowered | Not a seed gap: `MOIL0400` is a reference back-end limit. The ownership side belongs to the borrow checker (SPEC-0002) | Borrow checker |
| Instance method called through its type | Accepted by `moil check`; `moil build` fails with `MOIL0400` | `MOIL3001` at the statement line | Seed rejects earlier; a specific code is optional | 5 |
| Duplicate `let` in one scope | Accepted | Accepted | None | â€” |

Reference borrow codes found in `moi-toolchain` `src/sema/borrow.h` (tag `v0.3.0`),
for SPEC-0002: `MOIL0240` use after move, `0241` use after drop, `0242`
exclusive borrow conflict, `0243` mutation while shared, `0244` send while
borrowed, `0245` null dereference, `0246` index out of bounds (static), `0247`
unsound `defer`, `0248` ownership-checker capacity exceeded (locals, active
borrows or task captures), `0249` reference rebound to different places across
branches, `0250` reference rebound across a loop iteration (loop-carried
borrows unsupported), `0251` move out of an array element or field.
`MOIL0400` means the reference
SnBC emitter cannot lower a construct.
