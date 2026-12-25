#!/bin/sh
# Starts Station Nine. Works from wherever this folder is.
fail() {
	text="$1 READ ME FIRST.txt has more help."
	echo "$text" >&2
	# Started with a double-click there is no terminal to read.
	[ -t 2 ] || zenity --error --title="Station Nine" --text="$text" 2>/dev/null ||
		kdialog --title "Station Nine" --error "$text" 2>/dev/null || notify-send "Station Nine" "$text" 2>/dev/null
	exit 1
}
cd "$(dirname "$(readlink -f "$0")")" || fail "Could not open the game folder."
[ -f StationNine.x86_64 ] && [ -f StationNine.pck ] || fail "Part of the game is missing. Extract the whole zip again."
chmod +x StationNine.x86_64 2>/dev/null
[ -x StationNine.x86_64 ] || fail "This folder does not allow programs to run. Move the game to your home folder and try again."
exec ./StationNine.x86_64 "$@"
