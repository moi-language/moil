#!/bin/zsh
set -eu
root=${0:A:h:h}
cd "$root"
: ${MOIL:?set MOIL to the candidate compiler}
export MOIL_RUNTIME_ROOT="$root" MOIL_LIBRARY_ROOT="$root/bootstrap/library"
work=$(mktemp -d "${TMPDIR:-/tmp}/moi-local-transfer.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
fixture=bootstrap/fixtures/projects/localTransfer/Main.moi
"$MOIL" run "$fixture"
if [[ $(uname -sm) == 'Darwin arm64' ]]; then
    "$MOIL" build "$fixture" --emit-asm aarch64-apple-darwin -o "$work/test.s"
    as -arch arm64 "$work/test.s" -o "$work/test.o"
    sdk=$(xcrun --show-sdk-version)
    ld -arch arm64 -platform_version macos "$sdk" "$sdk" -syslibroot "$(xcrun --show-sdk-path)" \
        -lSystem -e _main "$work/test.o" -o "$work/test"
else
    "$MOIL" build "$fixture" --native -o "$work/test"
fi
MOIS_MEMORY_REPORT=1 "$work/test" 2>"$work/memory"
grep 'live blocks 0, live bytes 0' "$work/memory"
