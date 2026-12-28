#!/bin/zsh
# Cross-language native parity per workload. Report all outcomes even if
# one confidence interval misses the threshold.
set -eu
trap 'print -u2 "workload build or execution failed"; exit 2' ZERR
zmodload zsh/datetime
zmodload zsh/mathfunc
root=${0:A:h:h}
cd "$root"
: ${MOIL:?set MOIL to the native compiler executable}
: ${GOOSE:?set GOOSE to the aardappel/goose executable}
runs=${RUNS:-60}
[[ $runs == <30-1000> ]] || exit 2
[[ $(uname -sm) == 'Darwin arm64' ]] || { print -u2 'requires native Darwin arm64'; exit 2; }
[[ $("$GOOSE" --version) == "goose v2026.6 "* ]] || { print -u2 'expected aardappel/goose v2026.6'; exit 2; }
out=${OUT:-build/workloads}
mkdir -p "$out"
out=${out:A}
export MOIL_RUNTIME_ROOT="$root" MOIL_LIBRARY_ROOT="$root/bootstrap/library" GOOSE_HOME="$out/goose-cache"
sdk=$(xcrun --show-sdk-version)
sdkRoot=$(xcrun --show-sdk-path)
compileMoi() {
    local src=$1 dst=$2
    shift 2
    "$MOIL" build "$src" "$@" --emit-asm aarch64-apple-darwin -o "$dst.s"
    as -arch arm64 "$dst.s" -o "$dst.o"
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$sdkRoot" \
        -lSystem -e _main "$dst.o" -o "$dst"
}
names=(moi c rust goose)
cases=(scalar array audio)
typeset -A checks
checks=(scalar 322638 array 809917188 audio 4211)
{
    git rev-parse HEAD
    git status --porcelain --untracked-files=normal
    uname -smr
    clang --version | head -1
    rustc --version
    "$GOOSE" --version
    print "runs=$runs warmups=4 iterations=4194304 rss=unmeasured"
    print 'columns_us=moi,c,rust,goose'
    print 'moi=-O3 c=-O3 rust=-Copt-level=3 goose=-O2'
    print -n 'compiler '
    shasum -a 256 < "$MOIL"
} > "$out/metadata.txt"
compileMoi benchmarks/parity/Main.moi "$out/check"
for scenario in $cases; do
    dir="$out/$scenario"
    mkdir -p "$dir"
    src=benchmarks/workloads/$scenario
    fixture=$src/Main.moi
    if [[ $scenario == audio ]]; then
        fixture=bootstrap/fixtures/projects/audioBlock/Main.moi
        src=benchmarks/audio
    fi
    compileMoi "$fixture" "$dir/moi" -O3
    clang -O3 "$src/reference.c" -o "$dir/c"
    rustc -C opt-level=3 "$src/reference.rs" -o "$dir/rust"
    "$GOOSE" build "$src/reference.goose" -O2 --stats -o "$dir/goose" >"$dir/goose.log" 2>&1
    for name in $names; do
        print -n "$scenario/$name " >>"$out/metadata.txt"
        shasum -a 256 < "$dir/$name" >>"$out/metadata.txt"
    done
done
result=0
for scenario in $cases; do
    dir="$out/$scenario"
    : > "$dir/rows.csv"
    for ((round=-4; round<runs; round++)); do
        typeset -a row
        for ((j=0; j<4; j++)); do
            k=$((1 + (round + 4 + (round / 4 % 2 ? 4 - j : j)) % 4))
            name=$names[k]
            start=$EPOCHREALTIME
            "$dir/$name" >"$dir/actual"
            end=$EPOCHREALTIME
            [[ $(<"$dir/actual") == "$checks[$scenario]" ]] || { print -u2 "invalid checksum for $scenario/$name"; exit 2; }
            row[k]=$((int((end-start)*1000000+0.5)))
        done
        if (( round >= 0 )); then print -r -- "${(j:,:)row}" >>"$dir/rows.csv"; fi
    done
    code=0
    "$out/check" "$dir/rows.csv" >"$dir/report.txt" || code=$?
    print "$scenario gate=$code"
    cat "$dir/report.txt"
    [[ $code == [013] ]] || exit 2
    for key in ratio lower upper; do
        grep -Eq "^${key}_ppm=[0-9]+$" "$dir/report.txt" || exit 2
    done
    if (( code == 1 || result == 0 )); then result=$code; fi
done
exit "$result"
