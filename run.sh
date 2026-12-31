#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
./tools/compiler.sh
export FLEXSCRIPT_LIB="$PWD/flexscript/libs"
if [[ ! -x build/rain || build/flexc -nt build/rain ||
      -n "$(find game flexscript/libs -name '*.flex' -newer build/rain -print -quit)" ]]; then
    build/flexc game/native.flex -o build/rain.tmp
    mv build/rain.tmp build/rain
fi
export FLEX_GUI_BACKEND=sdl2
exec build/rain "$@"
