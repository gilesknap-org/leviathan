#!/usr/bin/env bash
# From deep/. Run one stage (or all of them serially), using only run.sh slots.
set -euo pipefail
: "${CREATURE_CACHE:=$HOME/.cache/lev-scratch/new_skin/B}"
export CREATURE_CACHE OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
mkdir -p "$CREATURE_CACHE"
kind=$1
stage=${2:-all}
here=tools/creatures/tide
case $kind in
    host) atlases=(host_body host_parasite); size=4096 ;;
    skitter) atlases=(skitter); size=2048 ;;
    *) exit 2 ;;
esac
run_stage() {
    local tag=$1
    shift
    if [[ $stage == all || $stage == "$tag" ]]; then
        echo "Starting $tag at $(date -Iseconds)"
        time tools/run.sh blender "$here/forge.py" "$kind" "$@"
    fi
}
for at in "${atlases[@]}"; do
    if [[ $at == host_parasite ]]; then
        run_stage "$at-first" sculpt "$at" first
        run_stage "$at" sculpt "$at" continue
    else
        run_stage "$at" sculpt "$at"
    fi
done
for at in "${atlases[@]}"; do
    run_stage "$at-colour" bake "$at" "${RES:-$size}" albedo orm
    if [[ $at == host_body ]]; then
        run_stage "$at-relief" bake "$at" "${RES:-$size}" normal
    else
        run_stage "$at-relief" bake "$at" "${RES:-$size}" normal emit
    fi
done
run_stage finish finish
if [[ $stage == all || $stage == finish ]]; then
    path=game/models/creatures/$kind.glb
    cp "$path" "$CREATURE_CACHE/new_$kind.glb"
    time tools/run.sh python python3 "$here/tailor.py" "$kind" "$CREATURE_CACHE/new_$kind.glb" "$path"
fi
if [[ $stage == all || $stage == masks ]]; then
    for at in "${atlases[@]}"; do
        time tools/run.sh blender "$here/masks.py" "$at"
    done
    time tools/run.sh python python3 "$here/pack_masks.py" "${atlases[@]}"
fi
