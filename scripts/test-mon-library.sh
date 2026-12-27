#!/bin/sh
# Run from the Moil root. Optional argument 2 exercises the standalone mpkg.
set -eu
cli=$1
case "$cli" in /*|?:/*) ;; *) cli="$PWD/$cli" ;; esac
mpkg=${2:-}
case "$mpkg" in /*|?:/*|'') ;; *) mpkg="$PWD/$mpkg" ;; esac
# Properties and index output use native paths even under Git Bash.
absolute() { (cd "$1" && (pwd -W 2>/dev/null || pwd -P)); }
work=$(absolute "$(mktemp -d)")
export TEMP="$work" TMP="$work"
trap 'rm -rf "$work"' EXIT
export HOME="$work/home" MOIL="$cli" MOIL_LIBRARY_ROOT="$(absolute bootstrap/library)"
mkdir -p "$HOME/.moilang/mlbc" "$work/app" "$work/src"
cp -R bootstrap/fixtures/projects/monLibrary/. "$work/src/"
printf 'root.package=example\nlibrary.paths=%s\n' "$MOIL_LIBRARY_ROOT" > "$work/src/moislang.properties"
printf 'root.package=customer\nlibrary.paths=%s\n' "$MOIL_LIBRARY_ROOT" > "$work/app/moislang.properties"
sed 's/^package example$/package customer/' "$work/src/Main.moi" > "$work/app/Main.moi"
expect() {
    expected=$1
    shift
    status=0
    "$@" || status=$?
    test "$status" -eq "$expected" || { echo "expected $expected, got $status from $*"; exit 1; }
}
reject() {
    expect 1 "$cli" check "$work/app/Main.moi" > "$work/log" 2>&1 || { cat "$work/log"; exit 1; }
    grep -q "$1" "$work/log" || { cat "$work/log"; exit 1; }
}
expect 42 "$cli" run "$work/src/Main.moi"
"$cli" mon pack example.Shop "$work"/src/Shop/*.moi -o "$work/app/Shop.mon"
"$cli" mon inspect "$work/app/Shop.mon" | grep -q 'example.Shop.Cart'
printf 'root.package=customer\nlibrary.paths=Shop.mon,%s\n' "$MOIL_LIBRARY_ROOT" > "$work/app/moislang.properties"
expect 42 "$cli" run "$work/app/Main.moi"
printf 'root.package=customer\nlibrary.paths=%s\n' "$MOIL_LIBRARY_ROOT" > "$work/app/moislang.properties"
mv "$work/app/Shop.mon" "$work/archive"
expect 1 "$cli" mon pack other "$work/src/Shop/Cart.moi" -o "$work/wrong.mon"
expect 1 "$cli" mon pack example.Shop "$work/src/Shop/Cart.moi" "$work/src/Shop/Cart.moi" -o "$work/duplicate.mon"
# The distribution entry imports the API but does not use it or run in the consumer.
printf 'package example\nimport example.Shop.Cart\nimport example.Shop.Box\nfunc main(): int { return 99 }\n' > "$work/src/Exports.moi"
for stem in Shop again; do
    "$cli" build "$work/src/Exports.moi" --emit-mon example.Shop -o "$work/$stem.mlbc"
done
cmp "$work/Shop.mon" "$work/again.mon"
cmp "$work/Shop.mlbc" "$work/again.mlbc"
test "$(wc -c < "$work/Shop.mon")" -lt "$(wc -c < "$work/archive")"
head -c 80 "$work/Shop.mon" > "$work/short.mon"
expect 1 "$cli" mon inspect "$work/short.mon"
mv "$work/src" "$work/hidden"
if test -n "$mpkg"; then
    (
        cd "$work/app"
        "$mpkg" install "$work/Shop.mon"
        "$mpkg" install "$work/Shop.mon"
        test "$(wc -l < libs/mon.lock)" -eq 1
        printf broken > "$work/again.mlbc"
        expect 1 "$mpkg" install "$work/again.mon"
        expect 42 "$mpkg" run
        # A second pair with overlapping local function IDs and its own pool.
        mkdir "$work/hidden/Tax"
        printf '%s\n' 'package example.Tax' 'public class Fee {' \
            '    public constructor() {}' \
            '    public method add(n: int32): int32 { return n + 3 }' '}' > "$work/hidden/Tax/Fee.moi"
        printf '%s\n' 'package example' 'import example.Tax.Fee' \
            'func main(): int { return 13 }' > "$work/hidden/Fees.moi"
        "$cli" build "$work/hidden/Fees.moi" --emit-mon example.Tax -o "$work/Fee.mlbc"
        "$mpkg" install "$work/Fee.mon"
        printf '%s\n' 'package customer' 'import example.Shop.Cart' 'import example.Tax.Fee' \
            'import moilang.library.runtime.process.ProcessArguments' \
            'func main(): int {' \
            '    if ProcessArguments.count() != 2 { return 1 }' \
            '    if ProcessArguments.at(0) != "a b" || ProcessArguments.at(1) != "--x" { return 2 }' \
            '    return Fee().add(Cart().total(7, 0).valueOr(0))' '}' > Both.moi
        mv build/mpkg-run build/shop
        expect 38 "$mpkg" run Both.moi "a b" --x
        mv build/shop build/mpkg-run
        # Leave only the original dependency for the single-pair corruption tests.
        head -n 1 libs/mon.lock > "$work/first"
        mv "$work/first" libs/mon.lock
    )
else
    # The offline compiler suite needs no package client.
    hash() {
        if command -v sha256sum >/dev/null; then sha256sum "$1"; else shasum -a 256 "$1"; fi | cut -d' ' -f1
    }
    mkdir "$work/app/libs"
    hash "$work/Shop.mon" > "$work/app/libs/mon.lock"
    cp "$work/Shop.mon" "$work/app/libs/$(hash "$work/Shop.mon").mon"
    cp "$work/Shop.mlbc" "$HOME/.moilang/mlbc/$(hash "$work/Shop.mlbc").mlbc"
fi
entry="$work/app/Main.moi"
expect 2 "$cli" run "$entry"
"$cli" build "$entry" -o "$work/app.mlbc"
cp "$entry" "$work/original"
sed 's/total(7, 2)/total(true, 2)/' "$work/original" > "$entry"
reject MOISL4007
printf '\nfunc missing(): int {}\n' >> "$work/original"
cp "$work/original" "$entry"
reject MOISL4019
sed 's/^package example$/package customer/' "$work/hidden/Main.moi" > "$entry"
imageId=$(dd if="$work/Shop.mon" bs=1 skip=13 count=64 2>/dev/null)
set -- "$HOME/.moilang/mlbc/$imageId.mlbc"
mv "$1" "$work/saved"
"$cli" index "$entry" > "$work/exports"
grep -q "example.Shop.Cart" "$work/exports"
reject MOISL6023
printf broken > "$1"
reject MOISL6023
mv "$work/saved" "$1"
set -- "$work/app/libs/$(cat "$work/app/libs/mon.lock").mon"
printf broken > "$1"
reject MOISL6024
mv "$HOME/.moilang" "$work/cache"
mv "$work/app/libs" "$work/dictionaries"
expect 42 "$cli" "$work/app.mlbc" run
if test -n "$mpkg"; then
    MOIS_MEMORY_REPORT=1 expect 42 "$work/app/build/mpkg-run" 2>"$work/memory"
    grep -q 'live blocks 0, live bytes 0' "$work/memory"
fi
echo 'MON v1 library linking passed'
