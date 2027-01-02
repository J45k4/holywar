#!/usr/bin/env bash
# No test sends audio to a real output device, including the interactive smoke tests.
set -euo pipefail
cd "$(dirname "$0")/.."
./tools/compiler.sh
export FLEXSCRIPT_LIB="$PWD/flexscript/libs"
build/flexc tests/simulation.flex -o build/check
build/check
echo 'Native simulation passed'
build/flexc --target wasm32 tests/simulation.flex -o build/check.wasm
node tests/check.mjs "$@"
./run.sh --capture build/check-enfeil.png enfeil 808 1280 720
./run.sh --capture build/check-cabin.png drop 48 1280 720
./run.sh --capture build/check-strike.png drop 96 1280 720
./run.sh --capture build/check-pierce.png drop 480 1280 720
./run.sh --capture build/check-breach.png drop 496 1280 720
./run.sh --capture build/check-smoke.png drop 528 1280 720
./run.sh --capture build/check-hatch.png drop 640 1280 720
./run.sh --capture build/check-team.png boarding 105 1280 720
./run.sh --capture build/check-open.png boarding 185 1280 720
./run.sh --capture build/check-guards.png boarding 660 1280 720
./run.sh --capture build/check-breaker-ready.png breaker 105 1280 720
./run.sh --capture build/check-breaker.png breaker 181 1280 720
./run.sh --capture build/check-salvo.png play 12 1280 720
./run.sh --capture build/check-play.png play 16 1280 720
./run.sh --capture build/check-aim.png aim 16 1280 720
./run.sh --capture build/check-shield.png play 64 1280 720
./run.sh --capture build/check-missiles.png play 100 1280 720
./run.sh --capture build/check-tracer.png tracer 35 1280 720
./run.sh --capture build/check-contact.png tracer 36 1280 720
./run.sh --capture build/check-splash.png tracer 48 1280 720
./run.sh --capture build/check-crater.png tracer 100 1280 720
./run.sh --capture build/check-crossing.png demo 562 1280 720
./run.sh --capture build/check-plant.png demo 875 1280 720
./run.sh --capture build/check-armed.png demo 905 1280 720
./run.sh --capture build/check-ignition.png demo 1327 1280 720
./run.sh --capture build/check-rise.png wreck 84 1280 720
./run.sh --capture build/check-crown.png wreck 138 1280 720
./run.sh --capture build/check-pit.png pit 190 1280 720
./run.sh --capture build/check-wreck.png demo 1401 1280 720
./run.sh --capture build/check-line.png drill 1 1280 720
./run.sh --capture build/check-climb.png drill 3650 1280 720
./run.sh --capture build/check-ridge.png drill 3900 1280 720
./run.sh --capture build/check-plain.png drill 4440 1280 720
./run.sh --capture build/check-knife.png drill 5370 1280 720
./run.sh --capture build/check-personal.png drill 5556 1280 720
./run.sh --capture build/check-parry.png drill 5591 1280 720
./run.sh --capture build/check-thrust.png drill 5674 1280 720
./run.sh --capture build/check-finish.png drill 5830 1280 720
# The plate lands on tick 74 of this take, on the missile-scarred field.
./run.sh --capture build/check-mud-before.png mud2 68 1280 720
./run.sh --capture build/check-mud.png mud2 95 1280 720
# Wait for the spray to clear the exposed depression.
./run.sh --capture build/check-rut.png mud2 225 1280 720
./run.sh --capture build/check-parked.png crash 53 1280 720
./run.sh --capture build/check-crash.png crash 75 1280 720
if [[ "${1:-}" == --all ]]; then
    python3 tests/cad.py
    python3 tests/window.py
    python3 tools/character.py --bundle
    if command -v glslangValidator >/dev/null; then node tests/shaders.mjs build/game.wasm; fi
    node tests/browser.mjs "$@" --workshop
    python3 tests/frames.py "$@"
    if [[ " $* " == *" --gpu "* ]]; then
        node tests/browser.mjs "$@" --webgpu
        python3 tests/frames.py "$@" --webgpu
    fi
elif command -v glslangValidator >/dev/null; then
    python3 -c 'from tools.web import compile_game; compile_game("build/check-gpu.wasm")'
    node tests/shaders.mjs build/check-gpu.wasm
fi
