#!/usr/bin/env bash
# Run from deep/. All save data written by the capture stays in the build cache.
set -euo pipefail
: "${CREATURE_CACHE:=$HOME/.cache/lev-scratch/new_skin/B}"
export XDG_DATA_HOME=$CREATURE_CACHE/data
kind=$1
out=$2
label=$3
mode=${4:-all}
while pgrep -x StationNine.x86; do sleep 20; done
SIZE=3840x2160 tools/run.sh render --disable-vsync --script "$PWD/tools/creatures/tide/proof.gd" -- "$kind" "$out/${kind}_$label" "$mode"
if [[ $label = new && $mode = all ]]; then
    tools/run.sh python python3 tools/creatures/tide/sheet.py "$kind" "$out"
fi
