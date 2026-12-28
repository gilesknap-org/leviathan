#!/usr/bin/env bash
# Start with a fresh CREATURE_CACHE. Reuse a sculpt only while its shape and masks are unchanged.
# A second argument selects the shipped GLB for a full check of all animated surfaces.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
run=$here/../run.sh
id=${1:?supply the creature id}
: "${CREATURE_CACHE:?choose a fresh directory for the sculpt and bakes}"
export SHEETS=${SHEETS:-"$CREATURE_CACHE"}
export OPENBLAS_NUM_THREADS=1
mkdir -p "$CREATURE_CACHE"
bake() {
    while pgrep -x StationNine.x86 >/dev/null; do sleep 15; done
    time CREATURE_CUDA=1 "$run" blender "$here/$id.py" cache "$@"
}
case $id in
    skitter)
        time "$run" blender "$here/$id.py" cache sculpt
        bake uv normal albedo orm emit finish
        ;;
    *) echo "No recipe for $id" >&2; exit 2 ;;
esac
time "$here/import_skin.sh" "$@"
