#!/usr/bin/env bash
# The only way to launch Godot or Blender here. Caps how many run at once and
# renders on a hidden display with the real GPU.
#
#   run.sh import                        import assets (exclusive)
#   run.sh headless <godot args...>      no rendering, e.g. --script res://tests/foo.gd
#   run.sh render <godot args...>        real renderer on a hidden display
#   run.sh shot <scene> <out.png> [k=v]  screenshot; see game/tests/shot.gd
#   run.sh blender <script.py> [args...] background Blender
#   run.sh film [k=v ...]               play and save frames; see game/tests/film.gd
#   run.sh cut id=<id> level=<level> out=<path> [k=v]  a cutscene in frames; see game/tests/cut.gd
#   run.sh python <program> [args...]    heavy Python, in a slot like the rest
#   run.sh bake <scene>                  bake and save a level's navigation
#   run.sh render --fixed-fps 60 --disable-vsync --script res://tests/first.gd -- out=<dir> part=arrive|bite|gun [pad=1]
#                                        the first ten minutes on film; see game/tests/first.gd
#   run.sh check                         compile every script
#   run.sh balance [k=v ...]             bot fights and a report; see game/tests/balance.gd
#   run.sh test [names...]               headless checks
#   run.sh export <preset> <file>        make a build; release.sh does the whole job
#   run.sh exported <binary> [args...]   start a finished build without rendering
#   run.sh shown <binary> [args...]      start a finished build on $DISPLAY, which must be a hidden one
# GAME=<folder> uses another checkout's project.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
game=${GAME:-$here/../game}
godot=${GODOT:-$HOME/.local/bin/godot}
blender=${BLENDER:-$HOME/.local/bin/blender}
limit=${LIMIT:-600}
locks=${XDG_RUNTIME_DIR:-/tmp}/deep-locks
mkdir -p "$locks"
size=${SIZE:-1600x900}
slots=$(cat "$HOME/.config/deep-slots" 2>/dev/null || echo 3)
tree="$locks/$(printf %s "$game" | cksum | cut -d' ' -f1)"

# Take a slot: three, or the number in ~/.config/deep-slots. Blender may only have two, so a long artwork job
# never keeps a build or a test waiting.
slot() {
	while true; do
		for i in ${1:-$(seq "$slots" -1 1)}; do
			exec 9>"$locks/slot$i"
			flock -n 9 && { room "$(cat "$HOME/.config/deep-room" 2>/dev/null || echo 6)"; return; }
		done
		sleep 1
	done
}
# Holds the slot until this many GB are free, so that jobs wait instead of running the computer out of memory: six, or
# the number in ~/.config/deep-room.
room() { until awk -v g="$1" '/MemAvailable/ {exit $2 < g * 1048576}' /proc/meminfo; do sleep 3; done; }
# An export takes some 15 GB of memory, so it runs with no other job beside it. It waits in the kernel's queue, which wakes it
# before those who only look once a second. Always from the lowest up: two that went different ways would wait for each other.
all_slots() {
	local i fd
	for i in $(seq 1 "$slots"); do exec {fd}>"$locks/slot$i"; flock "$fd"; done
	room 16
}
# Imports write this checkout's .godot, so nothing else may read it meanwhile.
# Everyone passes the gate, so a waiting import is next instead of last.
shared() { exec 7>"$tree.gate"; flock -x 7; exec 8>"$tree.import"; flock -s 8; exec 7>&-; }
exclusive() { exec 7>"$tree.gate"; flock -x 7; exec 8>"$tree.import"; flock -x 8; exec 7>&-; }
hidden() {
	# The display is never smaller than the window.
	local w=${size%x*} h=${size#*x} chip=()
	# Without an Nvidia card, the processor's own graphics chip draws, some ten times faster than the processor. Mesa
	# offers a hidden display to it only when asked to.
	if [ ! -e /dev/nvidiactl ] && [ -w /dev/dri/renderD128 ]; then export MESA_VK_WSI_DEBUG=sw; chip=(--gpu-index 0); fi
	timeout "$limit" xvfb-run -a -s "-screen 0 $((w > 2560 ? w : 2560))x$((h > 1440 ? h : 1440))x24" "$godot" --path "$game" \
		--audio-driver Dummy --resolution "$size" "${chip[@]}" "$@" 2> >(grep -vE 'xic|display_server_x11' >&2)
}

# If memory runs out, our job goes, not somebody's desktop or server. Kubernetes gives its pods up to 999.
echo 1000 2>/dev/null > /proc/self/oom_score_adj || true
cmd=${1:?command}; shift
# Two-player runs side by side must not find each other's games. A finished build keeps the port it ships with.
case $cmd in exported|shown) ;; *) export COOP_FIND_PORT=${COOP_FIND_PORT:-$((10000 + $$ % 2900 * 2))} ;; esac
case $cmd in
	import) exclusive; slot; timeout "${LIMIT:-3000}" "$godot" --headless --path "$game" --import "$@" ;;
	headless) shared; slot; timeout "$limit" "$godot" --headless --path "$game" "$@" ;;
	render) shared; slot; hidden "$@" ;;
	shot) shared; slot; hidden --script res://tests/shot.gd -- "$@" ;;
	bake) shared; slot; timeout "$limit" "$godot" --headless --path "$game" --script res://tests/bake.gd -- "$@" ;;
	film) shared; slot; hidden --script res://tests/film.gd -- "$@" ;;
	cut) shared; slot; hidden --fixed-fps 30 --disable-vsync --script res://tests/cut.gd -- "$@" ;;
	check) shared; slot; timeout "$limit" "$godot" --headless --path "$game" --script res://tests/check.gd ;;
	balance) shared; slot; timeout "${LIMIT:-3600}" "$godot" --headless --fixed-fps 60 --path "$game" --script res://tests/balance.gd -- "$@" ;;
	blender) slot "1 2"; script=$1; shift; timeout "$limit" "$blender" --background --factory-startup \
		--python-exit-code 1 --python "$script" -- "$@" ;;
	python) slot; "$@" ;;
	test) shared; slot; timeout "$limit" "$godot" --headless --path "$game" --script res://tests/run_all.gd -- "$@" ;;
	export) exclusive; all_slots; "$here/release/hidden.sh" timeout "$limit" "$godot" --audio-driver Dummy --verbose --path "$game" --export-release "$@" ;;
	exported) slot; binary=$1; shift; timeout "$limit" "$binary" --headless "$@" ;;
	shown) slot; binary=$1; shift; timeout "$limit" "$binary" "$@" ;;
	*) echo "unknown command $cmd" >&2; exit 2 ;;
esac
