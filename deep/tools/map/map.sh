#!/usr/bin/env bash
# The maps the player opens, baked from the levels as they are built. Run it again after building a level.
#   map.sh all | <level>...      into game/levels/<id>/plan.res
#   map.sh again all | <level>... draws them again without reading the levels
#   map.sh body                  the creature under the view of all places, into game/ui/map/body_*.png; only when she changes
# Needs the Python of tools/world (tools/world/build.sh setup), or PY=<python with numpy, scipy, scikit-image>.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
py=${PY:-$here/../world/.tools/venv/bin/python}
again=
[[ ${1:-} != again ]] || { again=1; shift; }
levels=(l1_station kettle heights l2_workings l3_cisterns topside l4_fever garden l5_engine)
[[ ${1:?which level?} == all ]] || levels=("$@")
mkdir -p "$here/.tools"
godot() { nice -n 15 "$here/../run.sh" headless --script "res://world/build/$1.gd" -- "$here/.tools" "${levels[@]}" 2>&1 | grep -aE "^plan:|SCRIPT ERROR|^ERROR: Fail" || true; }
[[ $again ]] || godot plan_dump
[[ $1 != body ]] || { exec nice -n 15 "$py" "$here/body.py"; }
pids=()
for id in "${levels[@]}"; do nice -n 15 "$py" "$here/plan.py" "$id" & pids+=($!); done
for p in "${pids[@]}"; do wait "$p"; done
godot plan_pack
