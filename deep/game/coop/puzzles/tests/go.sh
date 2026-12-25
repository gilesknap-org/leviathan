#!/usr/bin/env bash
# go.sh line:hang+haul,solve   the two-player checks, in one process so that the queue is joined once.
cd "$(dirname "$0")/../../../.." || exit 1
LIMIT=${LIMIT:-600} tools/run.sh headless --fixed-fps "${FPS:-60}" --script res://coop/puzzles/tests/run.gd -- "test=${1:-line,solve,break}" 2>&1 \
	| grep --line-buffered -vE '^$|^Godot|leaked|still in use|PagedAlloc|at: (cleanup|clear|~Paged)|RID alloc' \
	| awk '/^ok|^FAIL|^      \. |^      [A-Za-z]/ {print; fflush(); next} !seen[$0]++ {print; fflush()}'
