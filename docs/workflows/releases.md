# Manual releases

Before publishing, apply the [compatibility, deprecation and recovery policy](maintenance.md)
and verify the previous release's consumers on each supported platform.

## Mark the final pull request

An individual listed on the last global `*` rule in
[CODEOWNERS](../../.github/CODEOWNERS) with repository write access can
comment on an open PR targeting `master`. Send one command as a new
top-level comment, without a leading `v` in the version.

| Comment | Effect on merge |
| --- | --- |
| `/prerelease 1.2.3-rc.1` | Publish a preview with the supplied suffix |
| `/release 1.2.3` | Publish a stable version without a suffix |
| `/release cancel` | Clear the request before merge |

Wait for the Actions bot to confirm the version and head SHA before merging.
A new commit requires a fresh command. To change the request, post a new
comment instead of editing or deleting one. The last authorized command wins.
A path-specific owner or team entry alone does not authorize a release.

The comment job uses the default branch and never runs contributor code.
After merge, the `master` push checks the original comment, bot receipt,
PR head and merge SHA, write access and global ownership before and after
the merge. A normal merge without a valid request skips the candidate.
Closing without merge cannot start a release. If a push event is suppressed
or the confirmation was missing, inspect the run before using the manual
fallback. The candidate uses the exact merged commit and follows all
[consumer and packaging checks](#publish-cli-archives-and-msi-together).

## Manual fallback

In GitHub **Actions**, select **Moil CLI release** and **Run workflow**.
Choose the protected `master` branch or the matching tag for publication.
Enter a version **without `v`** and choose a mode:

| Mode | Example version | Result |
| --- | --- | --- |
| `artifacts` (default) | `0.1.0-preview.1` | Build/test and retain Actions artifacts; no tag or release |
| `prerelease` | `0.1.0-preview.1` | Publish a GitHub prerelease with checksummed assets |
| `release` | `0.1.0` | Publish a regular GitHub release with checksummed assets |
| `release` | `0.1.0-preview.5` | Detect the suffix and publish a GitHub prerelease |

A version suffix always selects the prerelease channel, including when `release`
was selected. Explicit `prerelease` mode requires a suffix. The resolved channel
also controls publication flags and excludes previews from winget. Invalid
versions fail before packaging. Tag-triggered runs still publish automatically,
with the channel inferred from the tag suffix. Pull requests only build artifacts.

Both workflows pass the validated version as `MOIL_BUILD_VERSION` during
compilation. The default for local builds is `0.0.0-dev`. To reproduce a
version check locally, run `make bootstrap-cli-options MOIL_BUILD_VERSION=1.2.3-rc.1`.
The shell harness captures command output and exit codes. The Moi
[`TestRunner` suite](../../bootstrap/fixtures/projects/cliOptions/cliOptions.test.moi)
checks those results from both source and bytecode. The CLI workflow repeats
the same suite on the unpacked ZIP or tarball.
The MSI workflow verifies that the installed `moil --version` prints the
full release version, including the suffix, independently of the numeric
WiX version. It runs and uninstalls the packaged compiler before publication.
Publication requires `contents: write`; the build uses the repository's
configured toolchain credentials. Repository tag rules still apply.

## Moi SDK format v1

[moi-language/packaging](https://github.com/moi-language/packaging) owns the
[SDK format](https://github.com/moi-language/packaging/blob/main/FORMAT.md),
launchers and MSI/winget templates. CI checks out the version recorded
in `bootstrap/packaging.revision` only for distribution jobs. A standard
compiler build requires no packaging checkout. For local installer tests
or release staging, start from the compiler root and run

```sh
git clone https://github.com/moi-language/packaging.git packaging
git -C packaging checkout --detach "$(cat bootstrap/packaging.revision)"
cmp packaging/mpkg.revision bootstrap/mpkg.revision
export MOIL_REPO="$PWD"
```

Run `bash packaging/scripts/moi-sdk.sh` with the arguments in the format
guide. Keep the compiler checkout and client revision consistent when
advancing the packaging pin. The signed-in release workflow can attach
SDKs to Moil releases. Set `MOIL_DOWNLOAD_BASE` for compiler archives,
`MOI_SDK_BASE` for SDK archives in the packaging downloader. The updated
native mpkg client sets `MPKG_PROXY` and `MOIL_REGISTRY` to
`https://mpkg.aggitech.com` independently of the archive locations.

## Using the bundled library

Extract the entire archive. Keep `moil` or `moil.exe` beside
`moil-dist/<version>/`. The launcher selects the matching compiler and
sets `MOIL_LIBRARY_ROOT` to its bundled `library` directory unless the
caller supplies an override. Explicit domain overrides still take precedence.
The launcher needs a POSIX shell on Linux and macOS, or .NET Framework 4.x
on Windows. The Windows packaging step builds the AnyCPU launcher with the
framework's `csc.exe`. Compiler and library behavior remain in Moi.

For the older standalone CLI and MSI, the [staging script](../../scripts/stage_cli.py) generates
`moil-dist/<version>/manifest.json` with schema version, host, compiler
version and SHA-256, library version, root package and per-file SHA-256
values. The `directIntrinsics` object maps library-relative source paths to
sorted, unique names of known compiler and runtime calls. For example,
`time/SystemClock.moi` calls `wallClock`. Paths without detected calls are
omitted. The [scanner](../../scripts/library_intrinsics.py) skips comments,
string literals and declarations. This lexical inventory cannot resolve
shadowing, expressions inside interpolated strings or transitive imports.
It grants no privileges and makes no guarantee of host support.

The [distribution test](../../scripts/test-distribution.py) verifies
the extracted contents against the checkout, then compiles and runs an
isolated consumer with no project file or root overrides. It also checks
that an invalid override fails. Versions identify host distributions.
They do not certify native code generation for that host.

The shell and PowerShell installers copy the complete version directory
before switching launchers. They preserve older versions and reject conflicting
files when reinstalling an existing version. A standalone archive from an
older release still installs as a single executable. Set
`MOIL_NO_MODIFY_PATH=1` for a Windows installation without PATH changes.
Run `sh scripts/test-install.sh` and `pwsh -File scripts/test-install.ps1`
on their respective hosts to exercise these paths using local fixtures.
See [#95](https://github.com/moi-language/moil/issues/95) and
[#97](https://github.com/moi-language/moil/issues/97) for release qualification.

## Publish CLI archives and MSI together

A confirmed final PR merge, a `v*` tag push or a manual CLI request starts the release graph.
The five CLI and SDK builds run alongside the Windows MSI workflow.
The standalone **Windows MSI build** only produces test artifacts.

After the CLI matrix passes, the catalog job and two consumer suites can run
in parallel. GitHub invokes the workflows owned by
[mpkg](https://github.com/moi-language/mpkg/blob/main/.github/workflows/moil-candidate.yml)
and [packaging](https://github.com/moi-language/packaging/blob/main/.github/workflows/moil-candidate.yml)
through `workflow_call`. They run under the Moil run ID with read-only
permissions, no release secrets and the same Linux x86_64 archive. Each
checks its checksum and executable version and exercises source and bytecode.
When updating a consumer, change both the workflow SHA and its test revision
in `release-consumers.yml` to the same reviewed commit.

The consumer gate rejects missing or different digests. After every required
job succeeds, a final `workflow_call` invokes `release-publish.yml` for
publication modes only. It checks the tested digest and all twelve files
and their checksums before creating or updating a release. No rebuild occurs.
Failed or cancelled prerequisites block this call. Rerun failed jobs on the
same revision, or start a fresh run if the artifacts have expired.

Missing tags are created at the exact checked-out commit, not the branch's
later head. An existing lightweight or annotated tag must resolve to that
commit. A conflicting tag, draft release or different prerelease classification
fails instead of silently republishing another revision or changing channels.
Publication is serialized per version. Rerunning a failed
upload on the same revision replaces same-named assets and retains other assets.

If asset upload fails after release creation, the release may be incomplete
until the successful rerun. No second dispatch is needed for the MSI.

Only regular Windows releases can submit winget manifests, and only when
`WINGET_TOKEN` is configured. Prereleases and artifact-only runs never submit
to winget. Microsoft reviews submissions separately.

Publication mode describes GitHub's release classification. It does not certify
completion of the [stable language milestones](../roadmap/stable-release-milestones.md).
The historical seed workflow is separate from these product release workflows.

## Validation

Run `python3 scripts/test-release-workflow.py` to test modes, malformed versions,
event boundaries, exact-commit publication, annotated tags, reruns and failures
without contacting GitHub. The Release controls workflow runs this suite on
changes to the release scripts or workflows. Both packaging workflows also run
it before building. Real release publication is intentionally not part of these
offline tests.

Release controls also replays the two consumer calls against a public,
checksum-pinned preview without permission to publish. Use the CLI
`artifacts` mode to test a newly built version on all release hosts.

Implementation and validation tracking: [issue #191](https://github.com/moi-language/moil/issues/191) and [issue #152](https://github.com/moi-language/moil/issues/152).
