#!/bin/bash
# What burns Kit's charts out, and what cures it: tools/kettle/charts.sh <folder>. Takes some five minutes.
# Run it on a computer with an Nvidia card: other graphics chips draw the light wrongly.
#   charts_board_*.png   from where one works them, at High, 1920x1080: as it was, each light taken away, darker paper
#   charts_kit_*.png     the same from the middle of the snug
#   charts.txt           how much of the sheets is burnt out in each
set -euo pipefail
[ $# = 1 ] || { sed -n 2,6p "$0"; exit 2; }
mkdir -p "$1"; out=$(cd "$1" && pwd); here=$(cd "$(dirname "$0")" && pwd)
SIZE=1920x1080 "$here/../run.sh" render --fixed-fps 60 --script res://levels/kettle/test/views.gd -- out="$out" only=kit,board tries=1 | grep '^TRY' | tee "$out/charts.txt"
