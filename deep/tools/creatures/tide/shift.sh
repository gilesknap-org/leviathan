#!/usr/bin/env bash
# From deep/. On a build machine, supply the original fitted host, masks and CC0
# human cache. Only the first stage requires Blender, the rest use NumPy and Pillow.
set -euo pipefail
dir=tools/creatures/tide
m=game/models/creatures
stage=${1:?prepare, base, wardrobe or install}
shift
folder=${CREATURE_CACHE:?use an isolated cache}/shift
mkdir -p "$folder"
export OPENBLAS_NUM_THREADS=1 OMP_NUM_THREADS=4
case "$stage" in
prepare)
    git show 05bd7d3b:deep/$m/host.glb > "$folder/blank.glb"
    for at in host_body host_parasite; do
        git show "05bd7d3b:deep/$m/${at}_living.png" > "$folder/${at}_living.png"
    done
    cp "$m/host.looks.json" "$folder/"
    ;;
base)
    test -f "$CREATURE_CACHE/base/body.npz"
    tools/run.sh blender "$dir/fitting.py"
    tools/run.sh blender "$dir/pressure.py" prepare
    tools/run.sh python python3 "$dir/shift_paint.py"
    tools/run.sh python python3 "$dir/shift.py" plain
    python3 "$dir/validate.py" "$folder/blank.glb" "$folder/host.glb"
    ;;
wardrobe)
    tools/run.sh python python3 "$dir/shift.py" "$@"
    ;;
install)
    cp "$folder/host.glb" "$m/"
    for at in host_body host_parasite; do
        cp "$folder/${at}_shift.png" "$m/${at}_living.png"
    done
    for id in "$@"; do cp "$folder/miner_$id.glb" "$m/"; done
    python3 "$dir/issue.py" "$@"
    ;;
*) exit 2 ;;
esac
