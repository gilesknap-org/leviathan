#!/usr/bin/env bash
# Start with a fresh CREATURE_CACHE. Reuse a sculpt only while its shape and masks are unchanged.
# A second argument selects the shipped GLB for a full check of all animated surfaces.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
run=$here/../run.sh
id=${1:?supply the creature id}
: "${CREATURE_CACHE:?choose a fresh directory for the sculpt and bakes}"
export SHEETS=${SHEETS:-"$CREATURE_CACHE"}
export OPENBLAS_NUM_THREADS=1 CREATURE_CUDA=${CREATURE_CUDA:-1}
mkdir -p "$CREATURE_CACHE"
bake() {
    while pgrep -x StationNine.x86 >/dev/null; do sleep 15; done
    time "$run" blender "$here/$id.py" cache "$@"
}
case $id in
    skitter)
        time "$run" blender "$here/$id.py" cache sculpt
        if [[ $CREATURE_CUDA == 1 ]]; then
            bake uv normal albedo orm emit finish
        else
            bake uv normal
            bake albedo
            bake orm emit finish
        fi
        ;;
    host)
        if [[ ! -s "$CREATURE_CACHE/base/skull.npz" || ! -s "$CREATURE_CACHE/base/body.npz" ]]; then
            time "$run" blender "$here/base_extract.py" "${HUMAN_BASE:?path to the CC0 Human Base Meshes bundle blend}"
        fi
        time "$run" blender "$here/host.py" cache drape
        for batch in body,hand_l head,para claw,hook,dead; do
            time "$run" blender "$here/host.py" cache sculpt "only=$batch"
        done
        for atlas in body parasite; do
            bake "atlas=$atlas" uv normal
            bake "atlas=$atlas" albedo
            bake "atlas=$atlas" orm emit finish
        done
        time "$run" blender "$here/host.py" join
        ;;
    *) echo "No recipe for $id" >&2; exit 2 ;;
esac
while pgrep -x StationNine.x86 >/dev/null; do sleep 15; done
time "$run" blender "$here/living.py" "$id"
if [[ $id == skitter ]]; then
    time "$run" blender "$here/skitter_finish.py"
fi
time "$here/import_skin.sh" "$@"
