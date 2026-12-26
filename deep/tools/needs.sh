#!/usr/bin/env bash
# needs.sh [level...]: writes down in game/core/needs.json what the scripts of each level ask for as it starts, so that it is read ahead
# behind the loading screen, and in game/core/paints the kinds of paint they make. Run it after a level is built with new models; without names, for every level there is.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
list=$here/../game/core/needs.json
out=$(mktemp -d)
trap 'rm -r "$out"' EXIT
[ $# -gt 0 ] || set -- $(cd "$here/../game/levels" && for l in */; do l=${l%/}; [ -f "$l/$l.tscn" ] && [[ $l != example && $l != coop_test ]] && echo "$l"; done)
# A level each, for what one has read is there for the next. run.sh sees to it that not too many run at once.
for level in "$@"; do
	"$here/run.sh" headless --script res://tests/loading.gd -- "levels=$level" "write=$out" 2>&1 | grep -E "^NEEDS|SCRIPT ERROR" &
done
wait
mkdir -p "$here/../game/core/paints"
for level in "$@"; do
	[ ! -f "$out/$level.res" ] || cp "$out/$level.res" "$here/../game/core/paints/"
done
python3 - "$list" "$out" "$@" <<'P'
import json, os, sys
path, out, levels = sys.argv[1], sys.argv[2], sys.argv[3:]
have = json.load(open(path)) if os.path.exists(path) else {}
for level in levels:
    have[level] = json.load(open(f"{out}/{level}.json"))
json.dump(have, open(path, "w"), indent="\t", sort_keys=True)
open(path, "a").write("\n")
P
