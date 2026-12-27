#!/bin/sh
# Exercise the installed native CLI or a freshly built compiler.
set -eu
compiler=${1:-moil}
dir=$(mktemp -d "${TMPDIR:-/tmp}/moil-imports.XXXXXXXX")
trap 'rm -rf "$dir"' EXIT
entry="$dir/Main.moi"
mkdir "$dir/lib"

reject() {
    code=$1
    if "$compiler" build "$entry" --root-package demo -o "$dir/$code.mlbc" > "$dir/diagnostic"; then
        echo "Unexpected successful build for $entry" >&2
        exit 1
    fi
    test ! -e "$dir/$code.mlbc"
    grep -F "$code" "$dir/diagnostic" || { cat "$dir/diagnostic"; exit 1; }
}

printf 'package demo\nfunc main() {\n    Console.printline("Olá!")\n}\n' > "$entry"
reject MOISL4025
if "$compiler" "$entry" "$dir/raw.mlbc" > "$dir/raw.log"; then exit 1; fi
grep -F 'MOISL4025' "$dir/raw.log"
"$compiler" analyze "$entry" --schema-version 4 > "$dir/analysis.json" || test "$?" = 1
python3 - "$dir/analysis.json" "$entry" <<'PY'
import json,sys
diagnostic, = json.load(open(sys.argv[1]))['diagnostics']
assert diagnostic['code'] == 4025 and diagnostic['line'] == 3
assert open(sys.argv[2], 'rb').read()[diagnostic['start']:diagnostic['end']] == b'Console'
PY
printf 'package demo\nimport moilang.library.io.Console\nfunc main() { Console.printline("Olá!") }\n' > "$entry"
"$compiler" run "$entry" --root-package demo | grep -Fx 'Olá!'
printf 'package demo\nfunc main(): int { return Runtime.argumentCount() }\n' > "$entry"
reject MOISL3001
printf 'package demo\nfunc main() { printline("no") }\n' > "$entry"
reject MOISL4025
printf 'package demo\nimport moilang.library.io.Console\nfunc main() { Fake.printline("no") }\n' > "$entry"
reject MOISL3001
printf 'package demo\nfunc printline(a: int): int { return a }\nfunc main(): int { return printline(0) }\n' > "$entry"
"$compiler" build "$entry" --root-package demo -o "$dir/local.mlbc"

cat > "$dir/lib/Printer.moi" <<'MOI'
package demo.lib
class Printer {
    public method show(): void { Console.printline("ok") }
}
MOI
printf 'package demo\nimport moilang.library.io.Console\nimport demo.lib.Printer\nfunc main() { let p = Printer()\n p.show() }\n' > "$entry"
reject MOISL4025
sed '1a\
import moilang.library.io.Console
' "$dir/lib/Printer.moi" > "$dir/lib/imported"
mv "$dir/lib/imported" "$dir/lib/Printer.moi"
"$compiler" run "$entry" --root-package demo | grep -Fx 'ok'

for kind in class struct interface trait; do
    printf 'package demo.lib\n%s Hidden {}\n' "$kind" > "$dir/lib/Hidden.moi"
    printf 'package demo\nfunc consume(value: Hidden): int { return 0 }\nfunc main(): int { return 0 }\n' > "$entry"
    reject MOISL4027
    printf 'package demo\nimport demo.lib.Hidden\nfunc consume(value: Hidden): int { return 0 }\nfunc main(): int { return 0 }\n' > "$entry"
    "$compiler" build "$entry" --root-package demo -o "$dir/$kind.mlbc"
done
printf 'package demo.lib\npublic func answer(): int { return 0 }\n' > "$dir/lib/answer.moi"
printf 'package demo\nfunc main(): int { return answer() }\n' > "$entry"
reject MOISL3001
printf 'package demo\nimport demo.lib.answer\nfunc main(): int { return answer() }\n' > "$entry"
"$compiler" build "$entry" --root-package demo -o "$dir/function.mlbc"
# A retired import is an error even when unused or alongside a valid import.
for name in builtin builtin.io.console builtin.runtime builtin.memory.pointer.SoloPointer builtin.unknown; do
    printf 'package demo\nimport %s\nimport moilang.library.io.Console\nfunc main(): int { return 0 }\n' "$name" > "$entry"
    reject MOISL4033
    if "$compiler" "$entry" "$dir/retired.mlbc" > "$dir/raw.log"; then exit 1; fi
    grep -F MOISL4033 "$dir/raw.log"
    "$compiler" analyze "$entry" --schema-version 4 > "$dir/analysis.json" || test "$?" = 1
    python3 - "$dir/analysis.json" "$entry" "$name" <<'CHECK'
import json, sys
issue, = json.load(open(sys.argv[1]))["diagnostics"]
assert issue["code"] == 4033 and issue["line"] == 2
assert open(sys.argv[2], "rb").read()[issue["start"]:issue["end"]] == sys.argv[3].encode()
CHECK
done
printf 'package demo\nimport builtinTools.io\nfunc main(): int { return 0 }\n' > "$entry"
"$compiler" "$entry" "$dir/near.mlbc"
# A package spelling alone grants no declarations and hides none. Project
# resolution diagnoses missing imports. Raw analysis has no project graph.
printf 'package demo\nimport mois.compiler.analysis.AnalysisApi\nfunc main(): int { return 0 }\n' > "$entry"
reject MOISL6009
"$compiler" "$entry" "$dir/raw.mlbc"
"$compiler" analyze "$entry" --schema-version 4 > "$dir/analysis.json"
python3 -c 'import json,sys; assert not json.load(open(sys.argv[1]))["diagnostics"]' "$dir/analysis.json"

# The same visibility rules apply to the compiler and a user-defined library.
case "$compiler" in /*) ;; *) compiler=$(command -v "$compiler"); case "$compiler" in /*) ;; *) compiler="$PWD/$compiler";; esac;; esac
mkdir -p "$dir/client/src" "$dir/provider/analysis"
printf 'root.package=demo\nsource.dir=src\nlibrary.paths=../provider\n' > "$dir/client/moislang.properties"
for prefix in mois.compiler sample.tools; do
    printf 'root.package=%s\n' "$prefix" > "$dir/provider/moislang.properties"
    printf 'package %s.analysis\nclass Helper { public method value(): int { return 42 } }\n' "$prefix" > "$dir/provider/analysis/Helper.moi"
    printf 'package %s.analysis\nimport %s.analysis.Helper\npublic class Api { public method value(): int { return Helper().value() } }\n' "$prefix" "$prefix" > "$dir/provider/analysis/Api.moi"
    entry="$dir/client/src/Main.moi"
    printf 'package demo\nimport %s.analysis.Api\nfunc main(): int { return Api().value() }\n' "$prefix" > "$entry"
    (cd "$dir/client" && "$compiler" build)
    "$compiler" build "$entry" -o "$dir/explicit.mlbc"
    cmp "$dir/client/src/Main.mlbc" "$dir/explicit.mlbc"
    "$compiler" index "$entry" > "$dir/exports"
    grep -F "export $prefix.analysis.Api " "$dir/exports"
    if grep -F 'Helper' "$dir/exports"; then exit 1; fi
    printf 'package demo\nimport %s.analysis.Helper\nfunc main(): int { return 0 }\n' "$prefix" > "$entry"
    reject MOISL6009
done
echo 'PASS required imports'
