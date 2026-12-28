#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
sdk=$(cat flexscript.lock)
if [[ ! -e flexscript ]]; then
    git clone --no-checkout https://github.com/J45k4/flexscript.git flexscript
    git -C flexscript checkout --detach "$sdk"
fi
if [[ "$(git -C flexscript rev-parse HEAD)" != "$sdk" ]]; then
    echo "Expected SDK $sdk under flexscript/. Existing checkout left untouched." >&2
    exit 1
fi
mkdir -p build
if [[ -x build/flexc && "$(cat build/sdk 2>/dev/null || true)" == "$sdk" ]] &&
   [[ -z "$(find flexscript/{compiler,vm} -name '*.flex' -newer build/flexc -print -quit)" ]]; then exit 0; fi
out="$PWD/build"
seed=$(command -v "${FLEXSCRIPT_COMPILER:-flexscript}")
export FLEXSCRIPT_LIB="$PWD/flexscript/libs"
"$seed" flexscript/scripts/bootstrap.flex -o build/bootstrap
(cd flexscript && "$out/bootstrap" --emit-core-source "$out/core.flex")
"$seed" build/core.flex -o build/core
build/core flexscript/compiler/main.flex -o build/flexc.tmp
mv build/flexc.tmp build/flexc
printf '%s\n' "$sdk" > build/sdk
