# Native performance artifacts (#135, #218)

[Native latency against C](../../.github/workflows/native-c.yml) measures
every branch and tag push, published release, and manual run. The five
levels are `-O0`, `-O1`, `-O2`, `-O3` and `-Os`. The targets are Darwin
ARM64, Linux ARM64 and Linux x86-64. Each comparison runs the three
workloads (scalar, array and audio) with four warmup pairs and 100 alternating
measured pairs per level. On revisions with only named profiles, the driver uses debug
for O0, balanced for both O1 and O2, speed for O3 and size for Os.
The producer records the actual Moi flags in each bundle. C always uses
the corresponding compiler flag. The checker uses its own
default profile. The hosted runner results are exploratory. They cannot
establish bare-metal parity, device deadlines or cross-version causality.

Push and unversioned manual runs use `dev-<commit>`. A published version
uses its exact `v` tag and resolved commit. The repository publisher uses
the built-in Actions token, so a publication can suppress the release
event. The selection job also checks completed CLI and CODEOWNER release
workflows for a non-draft publication during the run pointing to the
same SHA. It ignores unrelated merges and artifact-only builds without a
matching release. It consumes no artifacts from the publisher and needs
only repository contents read access. No custom credentials are required.

For a replay, select the benchmark workflow on the default branch, enter a
published `release_tag`, or use the CLI.

```sh
gh workflow run native-c.yml -R moislang/moil -f release_tag=v0.1.0-preview.1
```

Replace the example with a compatible release. The workflow checks out
the resolved SHA and bootstraps from the selected sources. It records
the harness revision independently. Older versions may lack the fixed
point builder, compatible checker, flags or workload corpus. Missing
inputs and unsupported builds produce errors. No measurements from the
current compiler are substituted. Multiple publications of the same SHA
within one release workflow require separate manual replays.

## Retrieve a run

```sh
gh run list -R moislang/moil --workflow native-c.yml
gh run download "$RUN_ID" -R moislang/moil --pattern 'native-c-*' --dir results
for dir in results/native-c-*; do
    (cd "$dir" && shasum -a 256 -c SHA256SUMS) || exit 1
done
awk 'NR==1 || FNR>1' results/native-c-*/analytics.csv > combined.csv
```

Each archive is named
`native-c-<version>-<target>-<level>-<run_id>-<attempt>`. The filename
uses `O2` while the CSV uses `-O2`. Expect 15 archives and 45 data rows
per complete attempt. Partial retries can contain fewer. A missing archive
or row is missing evidence. Group by run and attempt before computing
aggregates. Analytics artifacts request 90 days of retention, limited by
repository policy. The assembly bundle requests seven days. Archive them
separately for longer retention. SHA-256 verifies integrity, not provenance.

## CSV schema 1

`analytics.csv` contains a header and three unquoted rows. Fields use
ASCII identifiers, unsigned decimal integers or empty values.

| Fields | Meaning |
|---|---|
| `schema,version,revision,run_id,attempt` | Format version, measured version and commit, Actions run and attempt |
| `target,level,workload,qualification` | Target triple, compiler flag, `scalar`, `array` or `audio`, and `exploratory` |
| `status,pairs,checksum` | Verdict, complete measured pairs and expected stdout verified after each process |
| `moi_p50_us,moi_p95_us,moi_p99_us` | Nearest-rank Moi latencies in microseconds including process startup and exit |
| `c_p50_us,c_p95_us,c_p99_us` | Corresponding C latencies |
| `ratio_ppm,lower_ppm,upper_ppm` | Median time ratio Moi/C and its paired bootstrap 95% bounds in parts per million |
| `rss` | `unmeasured` |

A `pass` requires an upper bound at most 1,050,000. A `miss` has a
lower bound above it. Other valid intervals are `inconclusive`. Each
`error` row leaves numeric results empty. Exclude it from latency
calculations. Check `status.txt` for aggregate exits 0 (pass), 1 (miss),
2 (invalid or incomplete), or 3 (inconclusive). Verify both the artifact
manifest and the benchmark exit before trusting the run. Nonzero verdicts
remain visible as failed jobs. The workflow uploads after errors whenever
the runner is still available.

`metadata.txt` records the compiler, runner, target, toolchain and binary
digests. `inputs.sha256` identifies assembly and sources. `SHA256SUMS`
covers the packaged reports, metadata, log and raw samples. The original
workload `rows.csv` files remain in Moi,C order without a header. Compare
versions only across compatible sources, hardware classes and settings.
Use `scripts/test-native-c-analytics.sh` for the offline selection,
schema, integrity and negative tests.

## Pull request reporting

On completion of a push benchmark, a separate job reads only the default
branch's reporting code. It verifies artifact digests, parses bounded CSV
data, and comments on the PR matching the measured branch and head SHA.
It uses the PR creator from GitHub and reports each latency ratio and
missing coverage. Earlier revisions never replace a newer report.

## Dashboard delivery

After completion, the default branch's metrics-dispatch workflow sends only
the run ID, attempt and head SHA to moislang/mpkg (event `moil-metrics-v1`).
Configure `MPKG_DISPATCH_TOKEN` with Contents write on that repository only.
No benchmark job needs this credential. Install the mpkg receiver on its
default branch first. Replaying a delivery uses the same run and attempt.
