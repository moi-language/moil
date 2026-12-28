# MON v1 · Moilang Object Notation

## Choose a reader

| Producer | Consumer | What happens |
| --- | --- | --- |
| `Mon().encode(object)` | `Mon().decode(bytes)` | Validates scalar state and method programs. Only an explicit `invoke` evaluates a method. |
| A scalar object under the package path | Named type import in Moi | The compiler builds a typed declaration and emits checked or direct operations. |
| `moil mon pack` | Compiler source import | The archive contains reversible source units. |
| `moil build --emit-mon` | `mpkg install` and the compiler linker | The dictionary describes the companion MlBC image. Both artifacts are required for installation. |

For a failing read, inspect the frame before changing the model. After
`4D 4F 4E 01`, a zero descriptor selects a library frame. The
[scalar decoder](../bootstrap/library/serialization/mon/Mon.moi) rejects it.
The object revision belongs to the application and is independent of
the wire version. For a worked example see the
[MON chapter](book/serializacao/mon/README.md).

## Distribute a compiled library

These commands require the MON-enabled compiler and the
[native mpkg client](https://github.com/moi-language/mpkg/tree/2f4f213).
The VM client in the preview.12 desktop SDK predates compiled library installation.

The MON dictionary describes classes, fields, type parameters, imports,
visibility, signatures and their positions in a companion MlBC function
table. The compiler reads the declarations as ordinary Moi units and
links the bytecode into the program. No native library download or source
checkout is needed.

In the producer project, create an entry that imports each public unit.
The entry selects the dependency closure and stays outside the dictionary.
Keep it free of application logic and secrets because the producer's
MlBC includes this entry, even though the consumer has its own main.

```moi
package example
import example.Shop.Cart
import example.Shop.Box

func main(): int { return 0 }
```

```sh
moil build Exports.moi --emit-mon example.Shop -o Shop.mlbc
moil mon inspect Shop.mon
```

Ship both output files together. In the consuming project with a
`moislang.properties` file, use the matching mpkg client and Moil SDK.

```sh
mpkg install /path/to/Shop.mon
mpkg run Main.moi
moil build Main.moi --native -o shop
```

```moi
package customer
import example.Shop.Cart

func main(): int {
    let cart = Cart()
    cart.item.price = 8
    return cart.total(7, 2).valueOr(0)
}
```

- **mpkg** verifies the image digest, installs `libs/<dictionary-sha256>.mon`
  under the project, records one lowercase SHA-256 per line in `libs/mon.lock`
  and stores `~/.moilang/mlbc/<image-sha256>.mlbc` in the user's cache.
  The installer accepts a local pair. Reinstalling the identical pair
  restores missing files. Multiple pins for the same package conflict.
  `mpkg run` builds a native executable and forwards arguments and exit status.
- **moil** reads the pins offline, checks the dictionary hash and validates
  the referenced images on compilation. It verifies method names, arity and
  index ranges, relocates calls and constants, then runs the application
  linker. `moil build` emits standalone MlBC or a native executable.
  `moil run` rejects applications that import paired libraries.
- **moi-lsp** reads the project dictionaries for completion without
  requiring a local MlBC. `moil index` also works without the image.

Use trusted packages. Digests detect changes relative to a pin. They do
not establish publisher identity or sandbox executable code. The producer
checks method bodies. A consumer cannot reconstruct those proofs from
MlBC. Field initializers, comments outside methods and other declarations
remain recoverable. Generic methods share the producer's erased body.
The current ABI does not support Wasm linking or guarantee compatibility
between different compiler releases. Dependencies named in the dictionary
must be resolvable in the consumer project.

See the [Moi example](../bootstrap/fixtures/projects/monLibrary/Main.moi)
and run `sh scripts/test-mon-library.sh /path/to/moil /path/to/mpkg` on
a native SDK host. Omit the second argument for the portable compiler test.
Missing or corrupt pins produce MOISL6024, invalid images MOISL6023 and
inconsistent method tables MOISL6025.

### Library frame

All library frames begin with hex `4D 4F 4E 01 00`, a codec byte, the
uncompressed length (u24) and Adler-32 (u32). Integers are big-endian.
Bit 1 of the codec indicates a paired dictionary and adds 64 lowercase
hexadecimal bytes containing the SHA-256 of the MlBC. Bit 0 enables
compression. Other bits are reserved. A control below 128 copies the next
control + 1 literal bytes. Higher values copy control − 128 + 4 bytes
from a following nonzero u16 backward distance. Copies can overlap.

The payload contains a length-prefixed package root, a u16 unit count
and one record per unit. Each record contains a length-prefixed file stem,
the first function index (u24) and function count (u16) for paired units,
then a u24 byte length and UTF-8 declarations. Package and stem lengths
are u8. The limits are 1,024 units and 4 MiB decompressed.

For explicit source distribution, `moil mon pack example.Shop Shop/*.moi
-o Shop.mon` embeds the full, reversible units instead. Place this archive
under its package path or list it in `library.paths`. The compiler parses
it with the normal Moi frontend. The mpkg installer requires paired files.

## Import a small scalar object at compile time

The separate data codec in `moilang.library.serialization.mon` supports
portable state and optional bounded expressions. Decoding never runs
expressions and rejects library frames.


Place `contracts/Rate.mon` under the source directory of a project with
`root.package=example`. Use an explicit type import and the ordinary Moi
constructor and member syntax.

```moi
package example
import example.contracts.Rate

func main(): int {
    let rate = Rate()
    return rate.scale(7).valueOr(0)
}
```

`moil check`, `moil build`, `moil run` and `moil index Main.moi` resolve
the import. A matching `Rate.moi` takes precedence. The name inside the
frame must match the filename, including case. A malformed frame produces
`MOISL6021` with the path and reader position. Use Moi identifiers that
are valid in class and member declarations. The compiler checks the
revision is nonzero but does not pin a particular revision.

The compiler creates a source unit in memory. It emits typed operations
directly, with range checks. There is no generated sibling file, interpreter
dispatch or runtime read of the contract. Each instance starts with the
encoded field values. Only named imports discover frames, so arbitrary data files in the
same directory stay out of package imports.

### Direct and checked methods

The compact layout uses `int16` for integer fields and parameters, `int32` for arithmetic
and integer outputs, and `bool` for booleans. Every arithmetic intermediate
must fit in a signed 16-bit value. The compiler and editor infer the return
type from the entire expression. No sender-supplied flag bypasses checks.

| Expression | Typed return | Reason |
| --- | --- | --- |
| `x * 1` | `int32` | Every input fits |
| `enabled == flag` | `bool` | Both operands are booleans |
| `x * factor` | `Result<int32, MonError>` | The mutable field and argument can overflow the product |
| `(x * 2) * 0` | `Result<int32, MonError>` | The first product can overflow |
| Declaration only | `Result<T, MonError>` | Calling it returns error 5 |

The proof starts with the full range of each input and mutable field, and
the exact value of each literal. Addition and subtraction combine endpoint
bounds. Multiplication considers all four endpoint products. If an
intermediate might overflow, the compiler emits a check at that instruction
and keeps the method fallible. This conservative analysis can miss relations
between values such as the two occurrences of `x` in `x - x`. A safe call
with a particular literal does not change the method signature.

For the [example policy](../bootstrap/fixtures/projects/mon/PolicyProducer.moi)
these calls use the inferred signatures.

```moi
let policy = Policy()
let same: bool = policy.matches(true)
let n: int32 = policy.identity(42)
let checked = policy.negate(-32768)  // failure, code 7
```

Classes with exclusively direct methods require no Result or MON support
imports. Dynamic `invoke` always returns a Result because names, argument
counts and scalar tags are resolved at runtime. Checked frames keep
their `int32` inputs and checked methods. Changing a body can change the compact
return type. Bump the application revision for incompatible API changes.

Build the Moi language server against the matching Moil sources. Both
tools use the same [class generator](../bootstrap/src/project/MonSource.moi).
In a file-backed workspace, typing `rate.` offers `factor` and `scale`.
The server resolves sibling and descendant package imports and refreshes
on watched `.mon` file changes. The server also loads library dictionaries from `libs/mon.lock` and `library.paths`. The wire format carries positional types, so parameter names
start at `arg0`.

The [typed example](../bootstrap/fixtures/projects/mon/Typed.moi) consumes
two independent frames. Run `sh scripts/test-mon-import.sh moil` with the
updated compiler. On macOS ARM64, add `--native` to check a linked program
as well. The test moves both frames away before running the artifacts.

## Ship a small method

The [producer](../bootstrap/fixtures/projects/mon/Producer.moi) describes
`Rate.scale(x) = x * factor` in Moi. Each operation takes one byte.
The complete object occupies 31 bytes in compact form and 35 in checked form, including identifiers and state.

```moi
let factor = MonField("factor", MonValue(1, 6))
let body = [MonOp.argument(0), MonOp.field(0), MonOp.multiply()]
let scale = MonMethod("scale", [1], 1, body)
let rate = MonObject("Rate", 1, [factor], [scale])
let encoded = Mon().encode(rate)
```

For a signature alone use `MonMethod("scale", [1], 1, [])`. This saves
four bytes in compact form and preserves the argument and scalar result types. Calling the
declaration returns an error. There is no automatic fetching or linking.

The [consumer](../bootstrap/fixtures/projects/mon/Consumer.moi) checks
the contract identity and revision, passes a typed argument and checks
the result type. Decode once and reuse the object for subsequent calls.

```moi
let rate = Mon().decode(bytes).valueOr(MonObject("", 0, [], []))
if rate.name != "Rate" || rate.version != 1 { return 2 }
let result = rate.invoke("scale", [MonValue(1, 7)])
```

Use the standard `Result<T, MonError>` to handle failures. Treat decoded
members as read-only. After editing a contract, call `validate()` again.
A publisher must bump its revision for incompatible changes. Field order
matters because expressions use zero-based indices. Identity and revision
are claims made by the sender. Verify provenance separately before
relying on results for decisions.

## Try it

From the repository root with a Moil CLI on PATH, use a fresh output file.

```sh
project=bootstrap/fixtures/projects/mon
moil run "$project/Producer.moi" rate.mon
moil run "$project/Consumer.moi" rate.mon  # exits 42
sh scripts/test-library-contracts.sh moil --case mon --native
```

The [benchmark](../bootstrap/fixtures/projects/mon/Benchmark.moi) encodes
and decodes once, then checks one million invocations with reused arguments.
With a native SDK launcher, build it separately from the timed run.

```sh
moil build "$project/Benchmark.moi" --native -o mon-bench
time ./mon-bench
```

## Binary layout

`Mon.encode` writes the compact layout. `Mon.encodeChecked` writes the checked layout. Both use version 1. Bit 6 of the name length selects compact encoding.

Each item below is one unsigned octet unless specified. A block is a
length byte followed by exactly that many bytes. Names are blocks of
1–63 ASCII bytes matching `[A-Za-z_][A-Za-z0-9_]*`. Members share one
case-sensitive namespace. All names in that namespace must be unique.

### Compact scalar layout

Start with hex `4D 4F 4E 01`, the object name (length plus 64), revision 1–255, field count
0–32, the fields, method count 0–32 and the methods. Preserve declaration
order. No padding, trailing data or redundant widths are permitted.

- A field starts with a byte whose low six bits encode name length. The
  top two bits encode the payload after the name. Binary `00` means one
  signed byte, `01` means two big-endian signed bytes for values outside
  −128…127, and `10` and `11` encode false and true with no payload.
- A method starts with a name block and one descriptor byte. Bits 0–4
  give arity 0–16. Bit 5 selects a boolean result. Bit 6 announces a
  nonzero boolean parameter bitmap, one byte for up to eight parameters
  or two little-endian bytes otherwise. Bit zero of the bitmap refers
  to argument zero. Unused bits must be zero. Unmarked types are integers.
  Bit 7 announces a nonempty expression block after the optional bitmap.
  A declaration omits the entire expression block.

The example's `scale` signature and behavior after the name are hex
`81 03 00 10 32`. They encode one integer argument, an integer result
and three instructions that load the argument, load field zero and multiply.

### Checked scalar layout

| Part | Encoding in order |
| --- | --- |
| Header | Hex `4D 4F 4E 01`, object name, revision 1–255 |
| State | Count 0–32, then each field name, tag and payload |
| Methods | Count 0–32, then each name, parameter tag block (0–16 tags), result tag and expression block (0–255 bytes) |

Tag 1 carries a big-endian signed two’s-complement 16-bit integer.
Tag 2 carries one byte, 0 or 1. No padding or trailing data is allowed.
The library uses `int32[]` for octets in memory. Wire size measures the
serialized bytes only.

### Instructions shared by both profiles

Nonempty expressions use a stack. Binary operators consume the previous
two entries in source order. Exactly one value of the declared type must
remain. The verifier checks references, types and stack depth in a linear
pass. Invocation checks actual inputs and rejects arithmetic overflow at
each step.

| Decimal byte | Effect |
| --- | --- |
| 0–15 | Push argument at that index |
| 16–47 | Push field at index byte minus 16 |
| 48, 49, 50 | Add, subtract, multiply signed integers |
| 51 | Signed less-than, producing bool |
| 52 | Same-type equality, producing bool |
| 53–63 | Reserved and rejected |
| 64–255 | Push integer equal to byte minus 64 |

Scalar expressions have no branches, recursion, external calls, filesystem access or
native payloads. Authors define expressions explicitly. The preview does
not extract arbitrary Moi methods, encode nested objects or implement
Go Gob wire compatibility.

Error codes 1 and 2 indicate header and framing failures at the reader
cursor. Code 3 covers invalid contracts or limits, 4 expression errors,
5 missing behavior, 6 arguments and 7 overflow. Expression offsets are
relative to the body. Member and argument indices start at zero.
