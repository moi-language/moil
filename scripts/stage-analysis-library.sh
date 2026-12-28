#!/bin/sh
# Package the in-process API without the CLI, seed I/O shim or native runtime.
# Use file imports so consumers do not need directory listing or a manifest.
set -eu
out=$1
result="$out/analysis/result"
mkdir -p "$result"
cp bootstrap/src/moilang.properties "$out/"
{
    echo 'package moi.compiler.analysis'
    echo 'import moi.compiler.analysis.result.AnalysisResult'
    echo 'import moi.compiler.analysis.result.compileSource'
    sed '/^package /d; /^import /d' bootstrap/src/analysis/AnalysisApi.moi
} > "$out/analysis/AnalysisApi.moi"

# Keep each public result class in its own named source file. All phases
# share the same project-local types. The host provides text conversions.
for source in bootstrap/src/analysis/result/*.moi; do
    {
        echo 'package moi.compiler.analysis.result'
        echo 'import moi.compiler.analysis.result.compileSource'
        sed '/^package /d; /^import /d' "$source"
    } > "$result/${source##*/}"
done
{
    echo 'package moi.compiler.analysis.result'
    echo 'import moilang.library.io.Console'
    for source in bootstrap/src/analysis/result/*.moi; do
        name=${source##*/}
        echo "import moi.compiler.analysis.result.${name%.moi}"
    done
    for phase in core ir frontend semantic codegen diagnostics pipeline; do
        for source in bootstrap/src/"$phase"/*.moi; do
            sed '/^package /d; /^import /d' "$source"
            echo
        done
    done
    sed '/^package /d; /^import /d' bootstrap/src/vm/VmText.moi
    sed -n '/^public func invalidUtf8/,$p' bootstrap/src/runtime/Runtime.moi
} > "$result/compileSource.moi"
