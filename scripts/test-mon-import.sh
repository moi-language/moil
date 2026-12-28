#!/bin/sh
# Use a fresh project with no producer source or generated .moi siblings.
set -eu
cli=${1:-moil}
# Properties and index output use native paths even under Git Bash.
absolute() { (cd "$1" && (pwd -W 2>/dev/null || pwd -P)); }
work=$(absolute "$(mktemp -d)")
export TEMP="$work" TMP="$work"
trap 'rm -rf "$work"' EXIT
fixture=bootstrap/fixtures/projects/mon
mkdir "$work/contracts"
printf 'root.package=example\nsource.dir=.\nlibrary.paths=%s/bootstrap/library\n' "$(absolute .)" > "$work/moislang.properties"
frame="$work/contracts/Rate.mon"
entry="$work/Main.moi"
"$cli" run "$fixture/Producer.moi" "$frame"
"$cli" run "$fixture/PolicyProducer.moi" "$work/contracts/Policy.mon"
cp "$fixture/Typed.moi" "$entry"
"$cli" check "$entry"
"$cli" index "$entry" > "$work/index"
grep -F "export example.contracts.Rate $frame" "$work/index"
"$cli" build "$entry" -o "$work/app.mlbc"
if [ "${2:-}" = --native ]; then
    "$cli" build "$entry" --emit-asm aarch64-apple-darwin -o "$work/app.s"
    clang -arch arm64 "$work/app.s" -o "$work/app"
fi
test ! -e "$work/contracts/Rate.moi"
mv "$frame" "$work/saved"
mv "$work/contracts/Policy.mon" "$work/policy"
expect42() {
    status=0
    "$@" || status=$?
    test "$status" -eq 42 || { echo "expected 42, got $status"; exit 1; }
}
expect42 "$cli" "$work/app.mlbc" run
if [ "${2:-}" = --native ]; then
    MOIS_MEMORY_REPORT=1 expect42 "$work/app" 2>"$work/report"
    grep -q 'live blocks 0, live bytes 0' "$work/report"
fi
reject() {
    status=0
    "$cli" check "$entry" > "$work/errors" 2>&1 || status=$?
    test "$status" -eq 1 && grep -F "$1" "$work/errors" || { cat "$work/errors"; exit 1; }
}
cp "$work/saved" "$frame"
mv "$work/policy" "$work/contracts/Policy.mon"
sed 's/scale(7)/scale(true)/' "$fixture/Typed.moi" > "$entry"
reject MOISL4007
grep -F 'Main.moi:19:' "$work/errors"
sed 's/scale(7)/scale(32768)/' "$fixture/Typed.moi" > "$entry"
reject MOISL4047
cp "$fixture/Typed.moi" "$entry"
head -c 30 "$work/saved" > "$frame"
reject MOISL6021
printf '\077' >> "$frame"
reject MOISL6021
cp "$work/saved" "$frame"
printf '\077' >> "$frame"
reject MOISL6021
sed 's/Rate/Cost/g' "$fixture/Typed.moi" > "$entry"
cp "$work/saved" "$work/contracts/Cost.mon"
reject MOISL6021

# The same identity expression retains a checked API. Compact MON v1 needs no
# support-library imports when every method is proven safe.
printf 'MON\001\004Echo\001\000\001\004echo\001\001\001\001\000' > "$work/contracts/Echo.mon"
printf '%s\n' 'package example' 'import example.contracts.Echo' \
    'func main(): int { return Echo().echo(42).valueOr(0) }' > "$entry"
expect42 "$cli" run "$entry"
printf 'MON\001\104Echo\001\000\001\004echo\201\001\000' > "$work/contracts/Echo.mon"
printf '%s\n' 'package example' 'import example.contracts.Echo' \
    'func main(): int { return Echo().echo(42) }' > "$entry"
expect42 "$cli" run "$entry"
"$cli" index "$entry" > "$work/direct"
if grep -F 'moilang.library.' "$work/direct"; then exit 1; fi
printf 'MON\001\104Echo\001\000\001\004echo\301\002\001\000' > "$work/contracts/Echo.mon"
reject MOISL6021
echo "MON imports passed"
