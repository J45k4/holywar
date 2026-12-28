#!/usr/bin/env bash
# No test sends audio to a real output device, including the interactive smoke tests.
set -euo pipefail
cd "$(dirname "$0")/.."
./tools/compiler.sh
build/flexc tests/simulation.flex -o build/check
build/check
echo 'Native simulation passed'
build/flexc --target wasm32 tests/simulation.flex -o build/check.wasm
node tests/check.mjs "$@"
./run.sh --capture build/check-tracer.png tracer 35 1280 720
./run.sh --capture build/check-contact.png tracer 36 1280 720
./run.sh --capture build/check-splash.png tracer 48 1280 720
./run.sh --capture build/check-crater.png tracer 100 1280 720
./run.sh --capture build/check-plant.png demo 680 1280 720
./run.sh --capture build/check-ignition.png demo 1012 1280 720
./run.sh --capture build/check-rise.png wreck 84 1280 720
./run.sh --capture build/check-crown.png wreck 118 1280 720
./run.sh --capture build/check-pit.png pit 190 1280 720
./run.sh --capture build/check-wreck.png demo 1086 1280 720
./run.sh --capture build/check-finish.png demo 1450 1280 720
./run.sh --capture build/check-mud-before.png mud2 72 1280 720
./run.sh --capture build/check-mud.png mud2 91 1280 720
# Wait for the neighboring plate to clear the left edge of the spray.
./run.sh --capture build/check-rut.png mud2 225 1280 720
if command -v glslangValidator >/dev/null; then
    for shader in game/shaders/*.{vert,frag}; do
        { printf '#version 300 es\nprecision highp float;\nprecision highp int;\nprecision highp sampler2D;\n'; cat game/shaders/common.glsl "$shader"; } |
            glslangValidator --stdin -S "${shader##*.}"
    done
    echo 'All WebGL2 shaders compiled'
fi
if [[ "${1:-}" == --all ]]; then
    python3 tests/cad.py
    python3 tests/window.py
    python3 tools/web.py
    node tests/browser.mjs
    python3 tests/frames.py
fi
