#!/usr/bin/env bash
# Export the saved PuppyCAD assemblies. --design explicitly replaces the source.
set -euo pipefail
cd "$(dirname "$0")/.."
pc="${PUPPYCAD:-../puppycad/workdir/flexscript/puppycad}"
if [[ ! -x "$pc" ]]; then
    pc="$(command -v "${PUPPYCAD:-puppycad}")" || { echo "Set PUPPYCAD to the native PuppyCAD executable" >&2; exit 1; }
fi
mkdir -p cad assets view build
work=$(mktemp -d build/infantry-XXXXXX)
trap 'rm -rf "$work"' EXIT
source=cad/infantry.pcad
if [[ $# == 1 && "$1" == --design ]]; then
    python3 cad/infantry.py "$work/design.json"
    source="$work/infantry.pcad"
    "$pc" --pack "$work/design.json" "$source"
elif [[ $# != 0 ]]; then
    echo "Use cad/infantry.sh [--design]" >&2
    exit 2
fi
"$pc" --ir "$source" "$work/infantry.pcad.ir"
python3 tools/import_infantry.py "$work" "$source" "$pc"
python3 tools/armoury.py "$work"
for name in Atreides Fremen; do
    "$pc" --export "$source" "$work/$name.step" --assembly "$name"
    test -s "$work/$name.step" && grep -q '^END-ISO-10303-21;' "$work/$name.step" || exit 1
done
# Only overwrite outputs after all configurations and both game rigs succeed.
if [[ $source != cad/infantry.pcad ]]; then mv "$source" cad/; fi
mv "$work"/infantry.pcad.ir "$work"/{Atreides,Fremen}.step cad/
mv "$work"/{squad,crew,crew-far,gauntlet,rifle,sleeve}.mesh assets/
mv "$work"/Infantry.html build/
