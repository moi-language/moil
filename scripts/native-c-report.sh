#!/bin/sh
# Package one target and level. Emit missing rows explicitly, even when a
# compiler or runner step failed. Leave the original parity verdict intact.
set -eu
export LC_ALL=C
dir=${1:?output directory}
result=${2:?benchmark exit status}
: "${VERSION:?}" "${REVISION:?}" "${TARGET:?}" "${LEVEL:?}" "${RUNS:?}"
runId=${GITHUB_RUN_ID:-0}
attempt=${GITHUB_RUN_ATTEMPT:-1}
case $TARGET in aarch64-apple-darwin|aarch64-unknown-linux-gnu|x86_64-unknown-linux-gnu) ;; *) exit 2 ;; esac
case $LEVEL in O[0123s]) ;; *) exit 2 ;; esac
printf '%s\n' "$VERSION $REVISION $RUNS $runId $attempt" |
    grep -Eq '^(v[0-9A-Za-z.-]+|dev-[a-f0-9]{40}) [0-9a-f]{40} [0-9]+ [0-9]+ [0-9]+$'
[ "$RUNS" -ge 30 ] && [ "$RUNS" -le 1000 ]
mkdir -p "$dir"
cd "$dir"
echo "benchmark_exit=$result" > status.txt
echo "workflow_revision=${GITHUB_SHA:-unknown}" >> status.txt
echo "repository=${GITHUB_REPOSITORY:-unknown}" >> status.txt
echo "event=${GITHUB_EVENT_NAME:-unknown}" >> status.txt
echo "ref=${GITHUB_REF:-unknown}" >> status.txt
echo "runner_image=${ImageOS:-unknown} ${ImageVersion:-unknown}" >> status.txt
echo "run_command=RUNS=$RUNS scripts/benchmark-native-c.zsh --run build/asm/$TARGET/$LEVEL" >> status.txt
echo "emit_command=OPT=-$LEVEL scripts/benchmark-native-c.zsh --emit $TARGET build/asm/$TARGET/$LEVEL" >> status.txt
echo "measured_utc=$(date -u +%Y-%m-%dT%H:%M:%SZ)" >> status.txt
echo 'schema,version,revision,run_id,attempt,target,level,workload,qualification,status,pairs,checksum,moi_p50_us,moi_p95_us,moi_p99_us,c_p50_us,c_p95_us,c_p99_us,ratio_ppm,lower_ppm,upper_ppm,rss' > analytics.csv
verified=false
if [ -f metadata.txt ] &&
   grep -qx "producer_revision=$REVISION" metadata.txt &&
   grep -qx "runner_revision=$REVISION" metadata.txt &&
   grep -qx "moi=-$LEVEL checker=default target=$TARGET" metadata.txt &&
   grep -qx "runs=$RUNS warmups=4 columns_us=moi,c" metadata.txt &&
   grep -q "^mode=--run .* c=-$LEVEL " metadata.txt; then verified=true; fi
overall=0
for workload in scalar array audio; do
    case "$workload" in scalar) checksum=322638 ;; array) checksum=809917188 ;; audio) checksum=4211 ;; esac
    printf '1,%s,%s,%s,%s,%s,-%s,%s,exploratory,' "$VERSION" "$REVISION" "$runId" "$attempt" "$TARGET" "$LEVEL" "$workload" >> analytics.csv
    if [ "$verified" = true ] && [ -s "$workload/report.txt" ] &&
       [ -s "$workload/rows.csv" ] && [ -s "$workload/expected" ] &&
       grep -qx "$checksum" "$workload/expected" &&
       cmp -s "$workload/expected" "$workload/actual" &&
       awk -F, -v n="$RUNS" 'NF != 2 || !/^[1-9][0-9]*,[1-9][0-9]*$/ {exit 1} END {if (NR != n) exit 1}' "$workload/rows.csv" &&
       fields=$(awk -F= -v n="$RUNS" '
           BEGIN {split("moi_p50_us moi_p95_us moi_p99_us c_p50_us c_p95_us c_p99_us ratio_ppm lower_ppm upper_ppm",keys," ")}
           NR==1 {if (!/^[0-9]+$/) exit 1; checksum=$0; next}
           NF!=2 || $2 !~ /^[0-9]+$/ || $1 in a {exit 1}
           {a[$1]=$2}
           END {
               if (NR!=10) exit 1
               for(i=1;i<=9;i++) {if (!(keys[i] in a)) exit 1; values=values "," a[keys[i]]}
               if (a["lower_ppm"]+0 > a["upper_ppm"]+0) exit 1
               verdict=(a["upper_ppm"]+0 <= 1050000 ? "pass" : (a["lower_ppm"]+0 > 1050000 ? "miss" : "inconclusive"))
               print verdict "," n "," checksum values ",unmeasured"
           }' "$workload/expected" "$workload/report.txt"); then
        echo "$fields" >> analytics.csv
        case "$fields" in
            miss,*) [ "$overall" = 2 ] || overall=1 ;;
            inconclusive,*) [ "$overall" != 0 ] || overall=3 ;;
        esac
    else
        echo 'error,,,,,,,,,,,,unmeasured' >> analytics.csv
        overall=2
    fi
done
if [ "$overall" != "$result" ]; then overall=2; fi
echo "report_exit=$overall" >> status.txt
# No executables in the analytics archive.
if command -v sha256sum >/dev/null; then hash() { sha256sum "$@"; }
else hash() { shasum -a 256 "$@"; }; fi
for file in *.txt *.csv *.log *.sha256 */*.txt */*.csv */expected */actual; do
    if [ -f "$file" ]; then hash "$file"; fi
done > SHA256SUMS
cat analytics.csv
if [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
    {
        printf '### %s %s -%s (exploratory, exit %s)\n\n' "$VERSION" "$TARGET" "$LEVEL" "$overall"
        echo '| Workload | Status | Pairs | Moi p50 µs | C p50 µs | Ratio ppm |'
        echo '|---|---|---:|---:|---:|---:|'
        awk -F, 'NR>1 {print "|" $8 "|" $10 "|" $11 "|" $13 "|" $16 "|" $19 "|"}' analytics.csv
    } >> "$GITHUB_STEP_SUMMARY"
fi
exit "$overall"
