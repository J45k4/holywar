#!/usr/bin/env bash
# The .pcad is the editable source. Rebuild it from the design recipe only on request.
set -euo pipefail
cd "$(dirname "$0")/.."
pc="${PUPPYCAD:-../puppycad/workdir/flexscript/puppycad}"
if [[ ! -x "$pc" ]]; then
    pc="$(command -v "${PUPPYCAD:-puppycad}")" || { echo "Set PUPPYCAD to the PuppyCAD executable" >&2; exit 1; }
fi
mkdir -p cad assets view build
work=$(mktemp -d build/cad-XXXXXX)
trap 'rm -rf "$work"' EXIT
source=cad/spire.pcad
if [[ "${1:-}" == --design ]]; then
    python3 cad/design.py
    "$pc" --pack build/spire.json "$work/spire.pcad"
    source="$work/spire.pcad"
elif [[ $# != 0 ]]; then
    echo "Use cad/export.sh [--design]" >&2
    exit 2
fi
"$pc" --project "$source" check-requirements cad/spire.requirements.json
"$pc" --ir "$source" "$work/spire.pcad.ir"
"$pc" --unpack "$source" "$work/project.json"
"$pc" --export "$source" "$work/spire.3mf" --assembly "Rain Spire"
"$pc" --export "$source" "$work/spire.step" --assembly "Rain Spire"
"$pc" --render "$source" "$work/puppycad.png" --studio --no-planes --no-sketches \
    --zoom 107 --width 825 --height 1400 --yaw 85 --pitch 5
python3 tools/import_cad.py "$work"
if [[ $source != cad/spire.pcad ]]; then mv "$source" cad/; fi
mv "$work"/spire.{pcad.ir,step,3mf} cad/
mv "$work"/spire.mesh assets/
mv "$work"/puppycad.png view/
