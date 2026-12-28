#!/bin/sh
# Measure the same prebuilt Moi workload with two executors on Darwin.
# To run a stress case without a quadratic baseline, set PULSAR_VARIANTS=after.
set -eu
before=${1:?baseline executor}
after=${2:?candidate executor}
image=${3:?pulsarBench.mlbc or native}
cases='create/1000 park/1000 mutex/1000 cpu/1000 mixed/1000'
if [ "$image" = native ]; then cases='pool/1000'; fi
export LC_ALL=C
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf pulsar > "$work/input"
printf 'mode,tasks,round,variant,seconds,user,system,rssBytes,voluntary,involuntary\n'
for spec in ${PULSAR_CASES:-$cases}; do
    mode=${spec%/*}
    count=${spec#*/}
    fixture=
    if [ "$image" = native ]; then
        case "$spec" in
            pool/1000) set -- one ;;
            pool/10000) set -- ten ;;
            pool/100000) set -- hundred ;;
            compute/32) fixture=pulsarCpu ;;
            http/32) fixture=pulsarHttp ;;
            udp/32) fixture=pulsarNetwork ;;
            files/16) fixture=pulsarIo ;;
            *) echo "invalid native workload $spec" >&2; exit 2 ;;
        esac
    else
        set -- "$image" run "$mode" "$count" "$work/input"
    fi
    i=$((1 - ${PULSAR_WARMUPS:-5}))
    while [ "$i" -le "${PULSAR_SAMPLES:-30}" ]; do
        order='before after'
        if [ $((i % 2)) -eq 0 ]; then order='after before'; fi
        for variant in ${PULSAR_VARIANTS:-$order}; do
            case "$variant" in
                before) executor=$before ;;
                after) executor=$after ;;
                *) echo "invalid variant $variant" >&2; exit 2 ;;
            esac
            result=0
            if [ -n "$fixture" ]; then
                case "$executor" in /*) ;; *) echo "absolute fixture directories required" >&2; exit 2;; esac
                dir="$work/$mode-$i-$variant"
                mkdir "$dir"
                (
                    cd "$dir" || exit 1
                    if [ "$variant" = before ] && [ -n "${BEFORE_WORKERS:-}" ]; then
                        export MOIL_PULSAR_WORKERS=$BEFORE_WORKERS
                    elif [ "$variant" = after ] && [ -n "${AFTER_WORKERS:-}" ]; then
                        export MOIL_PULSAR_WORKERS=$AFTER_WORKERS
                    fi
                    /usr/bin/time -lp "$executor/$fixture"
                ) 2>"$work/stats" >"$work/output" || result=$?
                if [ "$result" != 42 ]; then
                    cat "$work/output" "$work/stats" >&2
                    exit 1
                fi
            else
                /usr/bin/time -lp "$executor" "$@" \
                    2>"$work/stats" >"$work/output" || {
                    cat "$work/output" "$work/stats" >&2
                    exit 1
                }
                if [ "$image" = native ]; then printf '42\n' | cmp - "$work/output"; fi
            fi
            if [ "$i" -gt 0 ]; then
                awk -v prefix="$mode,$count,$i,$variant" '
                $1 == "real" { real = $2 }
                $1 == "user" { user = $2 }
                $1 == "sys" { sys = $2 }
                /maximum resident set size/ { rss = $1 }
                / voluntary context switches/ { vol = $1 }
                / involuntary context switches/ { invol = $1 }
                END { if (real == "" || rss == "") exit 2
                      print prefix "," real "," user "," sys "," rss "," vol "," invol }' "$work/stats"
            fi
        done
        i=$((i + 1))
    done
done
