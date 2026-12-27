#!/bin/sh
set -eu
compiler=$1
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
unset MOIS_MODULE_MANIFEST
printf 'root.package=client\nlibrary.paths=%s\n' "$2" > "$work/moislang.properties"
cat > "$work/Main.moi" <<'MOI'
package client
import mois.compiler.analysis.AnalysisApi
import mois.compiler.analysis.result.AnalysisResult
func main(): int32 {
    let api = AnalysisApi()
    let result = AnalysisResult()
    let status = api.analyze(textBytes("func main(): int32 { return 42 }"), result)
    if status == 0 && result.symbolStarts.len() > 0 { return 42 }
    return 1
}
MOI
status=0
"$compiler" run "$work/Main.moi" || status=$?
test "$status" = 42
"$compiler" index "$work/Main.moi" > "$work/exports"
grep -F 'export mois.compiler.analysis.AnalysisApi ' "$work/exports"
for type in AnalysisResult AnalysisSyntax AnalysisNames AnalysisTypes; do
    grep -F "export mois.compiler.analysis.result.$type " "$work/exports"
done
if grep -F 'export mois.compiler.analysis.result.EmissionCoverage ' "$work/exports"; then exit 1; fi
