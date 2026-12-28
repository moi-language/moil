# Maintaining released features

A feature ships with a named maintainer, its first release, a documented contract
and a consumer test that stays in CI for the lifetime of the supported line.
Record those details in the release issue. The repository maintainers own
unassigned regressions. Preview features follow the same regression process.
Label experiments explicitly and keep them outside stable exports.

## Deciding what can ship

| Change | Minimum release | Required evidence |
| --- | --- | --- |
| Restore documented behavior or fix a security defect compatibly | Patch | Reproducer failing before the fix and passing afterward |
| Add an opt-in feature or a compatible API | Minor | Existing consumers still pass, new positive and negative tests |
| Remove or narrow an API, alter documented behavior or invalidate existing inputs | Major | Deprecation record, migration example and old/new consumer results |

Apply these rules to language semantics, diagnostics promised to tools,
compiler options, library APIs, packages and serialized schemas. Version an
incompatible interface or trait separately when adding required methods.
Existing implementations must continue to satisfy the original contract. Version an
incompatible schema independently and keep the prior reader for supported
inputs. During 0.x previews, publish breaking changes only on a new minor
line with the same migration review. Never break a feature in the next preview
of the same line.

Announce a replacement in the reference and release notes. Keep the old path
working for at least two subsequent minor releases and six months, whichever
is longer. Removal also requires the version boundary above. Maintain the
latest minor line on master and backport critical fixes to the preceding
minor line for six months on its release branch. Apply this to each platform
listed as supported in the release manifest. No v1 platform is qualified by
this policy alone.

## Regression checks and recovery

1. Before merging, run the previous consumer unchanged. Add a success case
   and an invalid input with expected output, exit status or diagnostic and
   span. Keep fixtures for older features when adding coverage. For a compiler
   change, exercise each promised backend. For a library change, import the
   package from a consumer using the installed distribution.
2. The required Moi regression job checks the reference against source,
   the PR base and the pinned release. CLI and MSI release plans repeat the
   pinned comparison. Their distribution checks build and run the
   [installed example](../stdlib.md#installed-example) and reject a missing
   library. Declaration comparison cannot detect a change inside a method.
   Run the relevant behavior suites before publishing, including
   `make bootstrap-library` for library changes. Record revision, commands,
   hosts and results in the [evidence log](../roadmap/evidence.md).
3. After each successful release, advance `BASELINE` in
   [moidoks.py](../../scripts/moidoks.py) by reviewed PR to the published tag.
   Check against the previous tag first. A deliberate breaking release must
   separately review each removed signature, its replacement and migration
   tests before changing the gate. Never refresh a baseline to clear a failure.
4. On a regression, stop promotion. The release maintainer reproduces it on
   the affected tag and the last working tag, records affected platforms and
   assigns the fix. Report security defects privately via
   [security advisories](https://github.com/moi-language/moil/security/advisories/new).
   For critical failures, mark the release withdrawn, point users to the last
   verified compatible package and publish a signed patch through the
   [release workflow](releases.md) after rerunning the failed matrix.
   Keep old tags immutable and record recovery instructions in the release notes.

## Moidoks

Fixed-size native arrays changed five output parameters in the preview API
(#216). Use `Array<T>.appendInto(Array<T>)` in place of `appendTo(T[])`.
Pass a growable `Array<int32>` as the destination of `JsonString.appendQuoted`,
`DecimalDigits.append`, `Utf16.append` and `Utf8Encoder.append`. Input arrays
keep their original types. Moidoks checks these exact replacements and their
documentation when comparing earlier previews.

Write consecutive `///` lines directly above the declaration in
`bootstrap/library`. Describe the class responsibility and ownership, then
document each method's inputs, result, errors and side effects where applicable.
A blank line ends the comment block. For example, in
[Option](../../bootstrap/library/core/Option.moi) the class describes ownership
and `take()` describes the precondition and the transfer.

```moi
/// A single optional value. Reading and mapping leave the original intact.
/// Only owned() registers cleanup. Use take() to transfer a promoted handle.
public class Option<T> {
    // Other members omitted.
    /// Requires isSome(). Transfer the value and leave this option empty.
    public method take(): T { return values.pop() }
}
```

Use a checkout with release tags and the PR base available. Run from the root.

```sh
python3 scripts/moidoks.py --write
python3 scripts/test-moidoks.py
python3 scripts/moidoks.py --base origin/master
```

Commit the [generated reference](../stdlib.md) with its source. The extractor
reads the library's single-line declaration headers and keeps type parameters
and bounds. It lists legacy signatures even when prose is missing. New public
classes, constructors, methods, fields, functions, interfaces, traits and
enums require comments. Existing descriptions must remain present. The
example comes from [the distribution fixture](../../scripts/fixtures/installed.moi).
