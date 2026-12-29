#!/usr/bin/env bash
# From deep, pass the two imported game directories with identical capture scripts
# and a private output directory. Use a copy of main with the harness installed.
set -eu
main=${1:?main game directory}
combined=${2:?main with engine game directory}
out=${3:?absolute output directory}
mkdir -p "$out"
export XDG_DATA_HOME="$out/data" XDG_CACHE_HOME="$out/cache"
for i in 1 2 3; do
    for name in main combined; do
        key=$name$i
        # Prefer an idle GPU. Record jobs which start during our own run too.
        until_time=$((SECONDS+40))
        while ((SECONDS < until_time)) && pgrep -f '^[^ ]*/godot --path ' >/dev/null; do sleep 1; done
        while pgrep -x StationNine.x86 >/dev/null; do sleep 5; done
        GAME=${!name} SIZE=3840x2160 LIMIT=490 tools/run.sh render --fixed-fps 60 --disable-vsync \
            --script res://tests/creature_film.gd -- "$out/$key" arena > "$out/$key.log" 2>&1 &
        job=$!
        while kill -0 "$job" 2>/dev/null; do
            echo "$(date +%T) $(pgrep -fc '^[^ ]*/godot --path ' || true) $(grep -c '^SAMPLE ' "$out/$key.log" || true)"
            sleep 1
        done > "$out/$key.usage"
        wait "$job"
        grep '^CROWD_US' "$out/$key.log"
    done
done
python3 tools/creatures/arena_runs.py "$out"
