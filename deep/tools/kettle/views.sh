#!/bin/bash
# The Kettle's pictures for judging its look, always from the same places: tools/kettle/views.sh <folder>
# Run it on a computer with an Nvidia card: other graphics chips draw the light wrongly. For "before" and "after" alike.
#   visit1_*.png   the player's own eyes at High, 1920x1080. door is the first sight; no_lamp the same with the lamp out
#   scene_*.png    the first look into the room as cs_kettle shows it
#   visit2_, visit3_   the first sight's place on the later visits
#   visit1_board*.png   at Kit's charts: all of the sheets have to be seen, from Marlow's height and from Moss's
#   cost.txt       milliseconds of the graphics card at 3840x2160, High (the limit is 15)
set -euo pipefail
[ $# = 1 ] || { sed -n 2,9p "$0"; exit 2; }
mkdir -p "$1"; out=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd); run=$here/../run.sh
eyes() { SIZE=1920x1080 "$run" render --fixed-fps 60 --script res://levels/kettle/test/views.gd -- out="$out" "$@" | grep '^VIEW'; }
eyes
eyes only=door lamp=0
eyes only=door visit=2
eyes only=door visit=3
SIZE=1920x1080 "$run" cut id=cs_kettle level=kettle quality=2 at=14.9,15.8,17.0 out="$out/scene" | grep ' shot '
SIZE=3840x2160 "$run" render --script res://levels/kettle/test/views.gd -- cost=1 | grep '^COST' | tee "$out/cost.txt"
ls "$out"
