#!/bin/sh
# Offline fixtures for tag resolution and the Actions analytics contract.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export PATH="$tmp:$PATH" GITHUB_REPOSITORY=example/project
export GITHUB_SHA=0000000000000000000000000000000000000001
export RELEASE_SHA=0000000000000000000000000000000000000002
export STARTED=2026-01-01T00:00:00Z FINISHED=2026-01-01T00:10:00Z
export RELEASE_TAG='' GITHUB_STEP_SUMMARY="$tmp/summary"
cat > "$tmp/gh" <<'MOCK'
#!/bin/sh
case "$*" in
    *--paginate*) cat <<'JSON'
[
  {"draft":true,"tag_name":"v1.0.0","published_at":"2026-01-01T00:05:00Z"},
  {"draft":false,"tag_name":"v1.0.1","published_at":"2025-12-31T23:59:00Z"},
  {"draft":false,"tag_name":"v1.0.2","published_at":"2026-01-01T00:01:00Z"},
  {"draft":false,"tag_name":"v1.0.3-rc.1","published_at":"2026-01-01T00:02:00Z"}
]
JSON
    ;;
    */commits/v1.0.2\ *) echo "$GITHUB_SHA" ;;
    */commits/v1.0.3-rc.1\ *) echo "$RELEASE_SHA" ;;
    */releases/tags/v1.0.3-rc.1\ *) echo v1.0.3-rc.1 ;;
    *) exit 1 ;;
esac
MOCK
chmod +x "$tmp/gh"
export GITHUB_EVENT_NAME=push
scripts/native-c-release.sh > "$tmp/selection"
grep -Fxq "version=dev-$GITHUB_SHA" "$tmp/selection"
grep -Fxq 'levels=["O0","O1","O2","O3","Os"]' "$tmp/selection"
export GITHUB_EVENT_NAME=workflow_run
scripts/native-c-release.sh > "$tmp/selection"
grep -Fxq 'version=v1.0.3-rc.1' "$tmp/selection"
grep -Fxq "revision=$RELEASE_SHA" "$tmp/selection"
STARTED=2026-01-01T00:04:00Z scripts/native-c-release.sh > "$tmp/selection"
test ! -s "$tmp/selection"
export GITHUB_EVENT_NAME=workflow_dispatch RELEASE_TAG=v1.0.3-rc.1
scripts/native-c-release.sh > "$tmp/selection"
grep -Fxq "revision=$RELEASE_SHA" "$tmp/selection"
if RELEASE_TAG='v1.0.0/bad' scripts/native-c-release.sh; then exit 1; fi
if GITHUB_EVENT_NAME=release scripts/native-c-release.sh; then exit 1; fi
GITHUB_EVENT_NAME=release GITHUB_SHA="$RELEASE_SHA" scripts/native-c-release.sh > "$tmp/selection"
echo 'PASS push, published SHA, manual replay, no release, wrong tag and moved tag'

export VERSION=v1.0.3-rc.1 REVISION="$RELEASE_SHA" RUNS=30 LEVEL=Os TARGET=aarch64-apple-darwin
out=$tmp/data
runReport() {
    rc=0
    scripts/native-c-report.sh "$out" "$1" > "$tmp/log" || rc=$?
    test "$rc" = "$2"
    awk -F, 'NF!=22 {exit 1} END {if (NR!=4) exit 1}' "$out/analytics.csv"
    (cd "$out"; if command -v sha256sum >/dev/null; then sha256sum -c SHA256SUMS; else shasum -a 256 -c SHA256SUMS; fi) > /dev/null
}
runReport 2 2
test "$(grep -c ',error,' "$out/analytics.csv")" = 3
cat > "$out/metadata.txt" <<META
producer_revision=$REVISION
runner_revision=$REVISION
moi=-Os checker=default target=$TARGET
mode=--run cc=cc c=-Os iterations=4194304 rss=unmeasured
runs=30 warmups=4 columns_us=moi,c
META
for scenario in scalar audio array; do
    dir="$out/$scenario"
    mkdir -p "$dir"
    case "$scenario" in scalar) echo 322638 ;; array) echo 809917188 ;; audio) echo 4211 ;; esac > "$dir/expected"
    cp "$dir/expected" "$dir/actual"
    awk 'BEGIN {for(i=0;i<30;i++) print "105,100"}' > "$dir/rows.csv"
    cat > "$dir/report.txt" <<'REPORT'
moi_p50_us=105
moi_p95_us=105
moi_p99_us=105
c_p50_us=100
c_p95_us=100
c_p99_us=100
ratio_ppm=1050000
lower_ppm=1050000
upper_ppm=1050000
REPORT
done
runReport 0 0
test "$(grep -c ',pass,' "$out/analytics.csv")" = 3
sed 's/upper_ppm=1050000/upper_ppm=1050001/' "$out/array/report.txt" > "$out/audio/report.txt"
runReport 3 3
grep -q ',audio,exploratory,inconclusive,' "$out/analytics.csv"
sed 's/1050000/1050001/g' "$out/array/report.txt" > "$out/scalar/report.txt"
runReport 1 1
grep -q ',scalar,exploratory,miss,' "$out/analytics.csv"
runReport 0 2
LEVEL=O2 runReport 1 2
test "$(grep -c ',error,' "$out/analytics.csv")" = 3
echo 55 > "$out/audio/actual"
echo "bad" >> "$out/array/rows.csv"
echo "bad" >> "$out/scalar/report.txt"
runReport 2 2
test "$(grep -c ',error,' "$out/analytics.csv")" = 3
echo 'PASS report shape, checksum integrity, gate outcomes and malformed input'
