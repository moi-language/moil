#!/bin/sh
# Run the same compiled Moi workload with two different SDKs on Darwin.
# Pass absolute executable paths. All input generation happens before timing.
set -eu
export LC_ALL=C
before=${1:?baseline executable}
after=${2:?candidate executable}
case "$before:$after" in /*:/*) ;; *) echo 'absolute paths required' >&2; exit 2;; esac
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
printf 'mode,bytes,round,variant,seconds,user,system,rssBytes,voluntary,involuntary\n'
for spec in ${IO_CASES:-small/4096 file/65536 file/1048576 file/67108864 bytes/65536 bytes/1048576 bytes/2097152 materialize/65536 materialize/1048576 capture/4096 capture/65536}; do
    mode=${spec%/*}
    size=${spec#*/}
    yes '0123456789abcdefghijklmnopqrstuvwxyz' | head -c "$size" >input
    i=-4
    while [ "$i" -le "${IO_SAMPLES:-30}" ]; do
        order='before after'
        if [ $((i % 2)) -eq 0 ]; then order='after before'; fi
        for variant in $order; do
            exe=$before
            if [ "$variant" = after ]; then exe=$after; fi
            /usr/bin/time -lp "$exe" "$mode" 2>stats || { cat stats >&2; exit 1; }
            if [ "$mode" = file ]; then cmp input output; fi
            if [ "$i" -gt 0 ]; then
                awk -v prefix="$mode,$size,$i,$variant" '
                $1 == "real" { real = $2 }
                $1 == "user" { user = $2 }
                $1 == "sys" { sys = $2 }
                /maximum resident set size/ { rss = $1 }
                / voluntary context switches/ { vol = $1 }
                / involuntary context switches/ { invol = $1 }
                END { if (real == "" || rss == "") exit 2
                      print prefix "," real "," user "," sys "," rss "," vol "," invol }' stats
            fi
        done
        i=$((i+1))
    done
done
