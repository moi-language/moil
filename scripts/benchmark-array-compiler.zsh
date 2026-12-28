#!/bin/zsh
# Compile identical project entries with each revision's own standard library.
set -eu
setopt pipefail
: ${BASE_ROOT:?baseline checkout}
: ${BASE_MOIL:?baseline native compiler}
: ${MOIL:?candidate native compiler}
: ${OUT:?new output directory}
seconds=${DURATION:-300}
[[ $seconds == <1-86400> ]] || exit 2
root=${0:A:h:h}
base=${BASE_ROOT:A}
previous=${BASE_MOIL:A}
candidate=${MOIL:A}
out=${OUT:a}
[[ -x $previous && -x $candidate && ! -e $out ]] || exit 2
mkdir -p "$out"
cc -O2 -Wall -Wextra -Werror "$root/benchmarks/workloads/elapsed.c" -o "$out/timer"
projects=(genericCollections typedCollections foundation collectionIteration
          forIteration flow inference hashContracts dequeContracts binaryEncoding codec jsonReader)
for project in $projects; do
    entry=bootstrap/fixtures/projects/$project/Main.moi
    cmp "$root/$entry" "$base/$entry"
    cmp "${root}/${entry:h}/moislang.properties" "${base}/${entry:h}/moislang.properties"
done
typeset -A times
cycle=0
start=$SECONDS
while (( SECONDS - start < seconds )); do
    cycle=$((cycle+1))
    order=(candidate previous)
    if (( cycle % 2 )); then order=(previous candidate); fi
    for project in $projects; do
        (( SECONDS - start < seconds )) || break
        entry=bootstrap/fixtures/projects/$project/Main.moi
        for id in $order; do
            if [[ $id == previous ]]; then
                cd "$base"
                compiler=$previous
            else
                cd "$root"
                compiler=$candidate
            fi
            export MOIL_RUNTIME_ROOT=$PWD MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
            image="$out/$project-$id.mlbc"
            times[$id]=$("$out/timer" "$compiler" "$out/$project-$id.log" build "$entry" -O2 -o "$image") || exit 2
            [[ -s $image ]] || exit 2
        done
        print "$times[candidate],$times[previous]" >>"$out/$project.csv"
    done
    print "cycle $cycle elapsed $((SECONDS-start))"
done
