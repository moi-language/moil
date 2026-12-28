#!/bin/sh
# Compile the Moi installer with the compiler from this revision.
set -eu
cd "$(dirname "$0")/.."
: "${MOIL:?set MOIL to a matching native compiler}"
test "$(uname -sm)" = "Darwin arm64" || { echo 'Darwin ARM64 required' >&2; exit 2; }
export MOIL_RUNTIME_ROOT="$PWD" MOIL_LIBRARY_ROOT="$PWD/bootstrap/library"
mkdir -p build
work=$(mktemp -d build/foreign.XXXXXXXX)
trap 'rm -rf "$work"' EXIT
"$MOIL" build tools/foreign/Main.moi --emit-asm aarch64-apple-darwin -o "$work/installer.s"
clang -arch arm64 "$work/installer.s" -o "$work/moi-foreign"
mv -f "$work/moi-foreign" build/moi-foreign
printf '%s\n' "$PWD/build/moi-foreign"
