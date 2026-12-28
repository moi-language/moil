#!/bin/sh
set -eu
export MOIL_RUNTIME_ROOT=$PWD MOIL_LIBRARY_ROOT=$PWD/bootstrap/library
dest=$1
printf 'package mois.compiler\nimport moilang.library.io.Console\nimport moilang.library.runtime.Runtime\n\n' > "$dest.moi"
awk -F'|' '$3 == "native" || $4 == "native" { print $1 }' bootstrap/compiler-modules.list | while read -r source; do sed '/^package /d; /^import /d' "$source" >> "$dest.moi"; done
MOIS_NATIVE_SELF_BUILD=1 "${2:?native seed required}" "$dest.moi" "$dest.s" native
as -arch arm64 "$dest.s" -o "$dest.o"
sdk=$(xcrun --show-sdk-version)
ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" -lSystem -e _main "$dest.o" -o "$dest"
MOIS_NATIVE_SELF_BUILD=1 "$dest" "$dest.moi" "$dest.repeat.s" native
cmp "$dest.s" "$dest.repeat.s"
