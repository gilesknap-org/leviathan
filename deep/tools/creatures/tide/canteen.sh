#!/usr/bin/env bash
set -eu
export XDG_DATA_HOME="${CREATURE_CACHE:?set CREATURE_CACHE}/data"
while pgrep -x StationNine.x86; do sleep 20; done
dir="$PWD/tools/creatures/tide"
SIZE=3840x2160 tools/run.sh render --fixed-fps 60 --disable-vsync --script "$dir/canteen.gd" -- "$dir/portraits.gd" "$@"
