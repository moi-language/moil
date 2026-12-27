#!/bin/zsh
# Five-way version of benchmark-parity.zsh. Compare one optimization at a
# time and use the very same candidate observations for both paired gates.
set -eu
zmodload zsh/datetime
zmodload zsh/mathfunc
root=${0:A:h:h}
cd "$root"
: ${MOIL:?set MOIL to the native compiler executable}
: ${GOOSE:?set GOOSE to the aardappel/goose executable}
runs=${RUNS:-30}
[[ $runs == <30-1000> ]] || exit 2
[[ $("$GOOSE" --version) == "goose v2026.6 "* ]] || { print -u2 'expected aardappel/goose v2026.6'; exit 2; }
out=${OUT:-build/native-loops}
mkdir -p "$out"
out=${out:A}
export MOIL_RUNTIME_ROOT="$root" MOIL_LIBRARY_ROOT="$root/bootstrap/library" GOOSE_HOME="$out/goose-cache"
compileMoi() {
    local src=$1 dst=$2
    shift 2
    if [[ $(uname -sm) == 'Darwin arm64' ]]; then
        local sdk=$(xcrun --show-sdk-version)
        "$MOIL" build "$src" "$@" --emit-asm aarch64-apple-darwin -o "$dst.s"
        as -arch arm64 "$dst.s" -o "$dst.o"
        ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
            -lSystem -e _main "$dst.o" -o "$dst"
    else
        "$MOIL" build "$src" "$@" --native -o "$dst"
    fi
}
fixture=bootstrap/fixtures/projects/audioBlock/Main.moi
compileMoi benchmarks/parity/Main.moi "$out/check"
compileMoi "$fixture" "$out/previous" -O3 --no-native-loops --optimization-report=json > "$out/previous.json"
compileMoi "$fixture" "$out/moi" -O3 --optimization-report=json > "$out/moi.json"
if [[ $(uname -sm) == "Darwin arm64" ]]; then
    grep -q "^Lmois_fast_loop_" "$out/moi.s" || exit 2
    if grep -q "^Lmois_fast_loop_" "$out/previous.s"; then exit 2; fi
fi
clang -O3 benchmarks/audio/reference.c -o "$out/c"
rustc -C opt-level=3 benchmarks/audio/reference.rs -o "$out/rust"
"$GOOSE" build benchmarks/audio/reference.goose -O2 --stats -o "$out/goose" >"$out/goose.log" 2>&1
names=(moi previous c rust goose)
{
    git rev-parse HEAD
    git status --porcelain --untracked-files=normal
    uname -smr
    clang --version | head -1
    rustc --version
    "$GOOSE" --version
    print "runs=$runs warmups=5 samples=4194304 rss=unmeasured"
    print 'columns_us=moi,previous,c,rust,goose'
    print 'moi=-O3 previous=-O3,--no-native-loops'
    print -n 'compiler '
    shasum -a 256 < "$MOIL"
    for name in check $names; do
        print -n "$name "
        shasum -a 256 < "$out/$name"
    done
} > "$out/metadata.txt"
: > "$out/rows.csv"
for ((round=-5; round<runs; round++)); do
    # Balance each position and reverse direction every five timed rounds.
    typeset -a row
    for ((j=0; j<5; j++)); do
        k=$((1 + (round + 5 + (round / 5 % 2 ? 5 - j : j)) % 5))
        name=$names[k]
        start=$EPOCHREALTIME
        "$out/$name" > "$out/actual"
        end=$EPOCHREALTIME
        [[ $(<"$out/actual") == 4211 ]] || { print -u2 "invalid checksum for $name"; exit 2; }
        row[k]=$((int((end-start)*1000000+0.5)))
    done
    if (( round >= 0 )); then print -r -- "${(j:,:)row}" >> "$out/rows.csv"; fi
done
# The Moi checker picks the fastest of three reference medians in every
# bootstrap draw. Repeat the single previous column without adding rows.
awk -F, 'BEGIN { OFS="," } { print $1,$2,$2,$2 }' "$out/rows.csv" > "$out/previous.csv"
cut -d, -f1,3,4,5 "$out/rows.csv" > "$out/fastest.csv"
result=0
for ref in previous fastest; do
    code=0
    "$out/check" "$out/$ref.csv" >"$out/$ref.txt" || code=$?
    print "candidate_vs_$ref"
    cat "$out/$ref.txt"
    [[ $code == [013] ]] || exit 2
    for key in ratio lower upper; do
        grep -Eq "^${key}_ppm=[0-9]+$" "$out/$ref.txt" || exit 2
    done
    # Require measurable improvement over the previous build as well as
    # parity within 5% of the fastest external reference.
    if [[ $ref == previous ]]; then
        lower=$(sed -n 's/^lower_ppm=//p' "$out/$ref.txt")
        upper=$(sed -n 's/^upper_ppm=//p' "$out/$ref.txt")
        if (( lower >= 1000000 )); then code=1
        elif (( upper >= 1000000 )); then code=3
        fi
    fi
    print "gate=$code"
    if (( code == 1 || result == 0 )); then result=$code; fi
done
exit "$result"
