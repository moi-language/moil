#!/bin/zsh
# Compare one checksum-verified native workload. The Moi checker sets the exit code.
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
out=${OUT:-build/parity}
mkdir -p "$out"
out=${out:A}
export MOIL_RUNTIME_ROOT="$root" MOIL_LIBRARY_ROOT="$root/bootstrap/library" GOOSE_HOME="$out/goose-cache"
compileMoi() {
    local src=$1 dst=$2
    if [[ $(uname -sm) == 'Darwin arm64' ]]; then
        local sdk=$(xcrun --show-sdk-version)
        "$MOIL" build "$src" --emit-asm aarch64-apple-darwin -o "$dst.s"
        as -arch arm64 "$dst.s" -o "$dst.o"
        ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
            -lSystem -e _main "$dst.o" -o "$dst"
    else
        "$MOIL" build "$src" --native -o "$dst"
    fi
}
compileMoi benchmarks/parity/Main.moi "$out/check"
compileMoi bootstrap/fixtures/projects/audioBlock/Main.moi "$out/moi"
clang -O3 benchmarks/audio/reference.c -o "$out/c"
rustc -C opt-level=3 benchmarks/audio/reference.rs -o "$out/rust"
"$GOOSE" build benchmarks/audio/reference.goose -O2 --stats -o "$out/goose" >"$out/goose.log" 2>&1
names=(moi c rust goose)
{
    git rev-parse HEAD
    git status --porcelain --untracked-files=normal
    uname -smr
    clang --version | head -1
    rustc --version
    "$GOOSE" --version
    print "runs=$runs warmups=1 samples=4194304 rss=unmeasured"
    shasum -a 256 < "$MOIL"
    for name in $names; do
        print -n "$name "
        shasum -a 256 < "$out/$name"
    done
} > "$out/metadata.txt"
for name in $names; do
    [[ $("$out/$name") == 4211 ]] || exit 2
done
: > "$out/rows.csv"
for ((round=0; round<runs; round++)); do
    # Rotate the starting implementation, reverse the direction every four rounds.
    typeset -a row
    for ((j=0; j<4; j++)); do
        k=$((1 + (round + (round / 4 % 2 ? 4 - j : j)) % 4))
        name=$names[k]
        start=$EPOCHREALTIME
        "$out/$name" > "$out/actual"
        end=$EPOCHREALTIME
        [[ $(<"$out/actual") == 4211 ]] || exit 2
        row[k]=$((int((end-start)*1000000+0.5)))
    done
    print -r -- "${(j:,:)row}" >> "$out/rows.csv"
done
"$out/check" "$out/rows.csv"
