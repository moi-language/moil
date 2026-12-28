#!/bin/sh
set -eu
export MOIL_RUNTIME_ROOT=$PWD MOIL_LIBRARY_ROOT=$PWD/bootstrap/library
dest=$1
printf 'package moi.compiler\nimport moilang.library.io.Console\nimport moilang.library.runtime.Runtime\n\n' > "$dest.moi"
awk -F'|' '$3 == "native" || $4 == "native" { print $1 }' bootstrap/compiler-modules.list | while read -r source; do sed '/^package /d; /^import /d' "$source" >> "$dest.moi"; done
# Preview 15 reads the legacy self-build flag. New compilers read MOI_NATIVE_SELF_BUILD.
MOIS_NATIVE_SELF_BUILD=1 MOI_NATIVE_SELF_BUILD=1 "${2:?native seed required}" "$dest.moi" "$dest.s" native
sdk=$(xcrun --show-sdk-version)
linkCompiler() {
    as -arch arm64 "$1" -o "$dest.o"
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" -lSystem -e _main "$dest.o" -o "$dest"
}
linkCompiler "$dest.s"
MOI_NATIVE_SELF_BUILD=1 "$dest" "$dest.moi" "$dest.repeat.s" native
# Different seed backends may generate different first-stage instructions.
# Compare consecutive self-hosted generations before accepting the compiler.
if ! cmp -s "$dest.s" "$dest.repeat.s"; then
    linkCompiler "$dest.repeat.s"
    MOI_NATIVE_SELF_BUILD=1 "$dest" "$dest.moi" "$dest.final.s" native
    cmp "$dest.repeat.s" "$dest.final.s"
fi
