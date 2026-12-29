#!/usr/bin/env bash
# Bring in both original skins with their old import settings for a matched GPU run.
# Only the temporary symlink lives in the checkout. Keep it out of commits.
set -euo pipefail
: "${CREATURE_CACHE:=$HOME/.cache/lev-scratch/new_skin/B}"
export CREATURE_CACHE XDG_DATA_HOME=$CREATURE_CACHE/data
folder=$CREATURE_CACHE/donors
dest=game/tide_donors
case ${1:?prepare, run or clean} in
prepare)
    mkdir -p "$folder"
    for kind in host skitter; do
        git archive 6e9fbf4b "game/models/creatures/$kind.glb" "game/models/creatures/$kind.glb.import" "game/models/creatures/${kind}_*.jpg*" | tar -x -C "$folder" --strip-components=3
    done
    sed -i '/^uid=/d;s@res://models/creatures/@res://tide_donors/@g' "$folder"/*.import
    ln -sT "$folder" "$dest"
    echo 'Run tools/run.sh import before timing.'
    ;;
run)
    test "$(readlink "$dest")" = "$folder"
    while pgrep -x StationNine.x86 || [[ $(nvidia-smi --query-gpu=utilization.gpu --format=csv,noheader,nounits|head -1) -gt 30 ]]; do sleep 5; done
    SIZE=3840x2160 tools/run.sh render --disable-vsync --script "$PWD/tools/creatures/tide/proof.gd" -- "${2:?host or skitter}" "$folder" paired
    ;;
clean)
    test "$(readlink "$dest")" = "$folder" && unlink "$dest"
    ;;
*) exit 2 ;;
esac
