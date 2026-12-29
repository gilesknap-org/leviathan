#!/usr/bin/env bash
# Reuse the rig and animation in the current GLB. Supply a reference GLB as
# the second argument to rebuild from an older revision and verify the fit.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
run=$here/../run.sh
# Keep the export and the animated comparison in one Blender process.
"$run" blender "$here/reskin.py" "$@"
# The embedded files inherit their existing settings on scene reimport.
python3 "$here/compress.py" "$1"
"$run" import
shopt -s nullglob
maps=("$here"/../../game/models/creatures/"$1"_{*.jpg,*living.png}.import)
if grep -q '"vram_texture": false' "${maps[@]}"; then
    python3 "$here/compress.py" "$1"
    "$run" import
fi
python3 "$here/inventory.py" "$1"
