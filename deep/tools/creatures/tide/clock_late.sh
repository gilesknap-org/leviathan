#!/usr/bin/env bash
# LATER. Run from deep with an isolated cache. Set RENDER_RUNNER to the
# common exclusive copy of tools/run.sh on the shared workstation.
set -euo pipefail
T=tools/creatures/tide
out=${1:?absolute LATER timing output directory}
export CREATURE_CACHE=${CREATURE_CACHE:?use an isolated scratch directory}
export XDG_DATA_HOME="$CREATURE_CACHE/data" XDG_CACHE_HOME="$CREATURE_CACHE/glcache"
export GAME="$PWD/game"
runner=${RENDER_RUNNER:-"$PWD/tools/run.sh"}
mkdir -p "$out"
test ! -e game/tide_donors
"$T/paired.sh" prepare
trap '"$T/paired.sh" clean' EXIT
while pgrep -x StationNine.x86; do sleep 5; done
tools/run.sh import > "$out/import.log" 2>&1
while pgrep -x StationNine.x86; do sleep 5; done
SIZE=3840x2160 "$runner" render --fixed-fps 60 --disable-vsync \
    --script "$PWD/$T/canteen.gd" -- "$PWD/$T/bench_late.gd" "$out" > "$out/gpu.log" 2>&1
python3 "$T/clock_late.py" "$out/gpu.log" | tee "$out/summary.txt"
