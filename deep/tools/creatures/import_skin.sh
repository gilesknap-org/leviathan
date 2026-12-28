#!/usr/bin/env bash
# Reuse the rig and animation in the current GLB. Supply a reference GLB as
# the second argument to rebuild from an older revision and verify the fit.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
run=$here/../run.sh
file=$here/../../game/models/creatures/${1:?creature}.glb
"$run" blender "$here/reskin.py" "$@"
if [[ -n ${2:-} ]]; then
    "$run" blender "$here/fit.py" "$2" "$file"
fi
# The embedded files inherit their existing settings on scene reimport.
python3 "$here/compress.py" "$1"
"$run" import
python3 "$here/compress.py" "$1"
"$run" import
python3 "$here/inventory.py" "$1"
