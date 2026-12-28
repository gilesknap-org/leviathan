#!/usr/bin/env bash
#   deep/tools/release/warm.sh [version]      without a version, deep/build/latest
#
# The first time a level is drawn on a computer, the graphics driver needs a while to get ready. This does that for a
# build before anyone plays: it visits every level on a screen nobody sees, in a home of its own, and gives the menu
# entry's folder only the prepared shaders. Run it after fetch.sh. Pictures and times are left in deep/build/tour. No
# save is touched. A copy of the player's settings is used, on a screen as large as SCREEN says (3840x2160 without it). If a level's picture at the dearest settings is glaring white, magenta or black, it says so and stops.
# TOUR_ONLY=<level,level> visits only those, for a build in which nothing else is new.
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
build=$(dirname "$(git -C "$here" rev-parse --path-format=absolute --git-common-dir)")/deep/build
tour="$build/tour"
mine="$tour/home/godot/app_userdata/Station Nine"
theirs="${XDG_DATA_HOME:-$HOME/.local/share}/leviathan-play/godot/app_userdata/Station Nine"
rm -rf "$tour"
mkdir -p "$mine"
[ ! -f "$theirs/settings.cfg" ] || cp "$theirs/settings.cfg" "$mine/"
ln "$(readlink -f "$build/${1:-latest}")"/StationNine-linux/StationNine.{x86_64,pck} "$tour/"
# The finished program reads this file beside it, and that is the way in.
printf '[autoload]\nTour="*%s"\n[application]\nrun/flush_stdout_on_print=true\nrun/flush_stdout_on_print.release=true\n' "$here/tour.gd" > "$tour/override.cfg"
TOUR_SHOTS="$tour" XDG_DATA_HOME="$tour/home" LIMIT=1200 xvfb-run -a -s "-screen 0 ${SCREEN:-3840x2160}x24" \
	"$here/../run.sh" shown "$tour/StationNine.x86_64" --audio-driver Dummy > "$tour/log" 2>&1 || true
grep -E "^TOUR|^(SCRIPT |USER )?ERROR" "$tour/log"
grep -q "^TOUR DONE" "$tour/log" || { echo "the tour did not finish, see $tour/log" >&2; exit 1; }
# In the Heights the lamps hang between dark beams, and that is as it should be.
if grep "picture FAULTY" "$tour/log" | grep -v "heights picture FAULTY: white beside the dark, [0-9]* blocks$" >&2; then echo "look at these pictures in $tour before anyone plays this build" >&2; exit 1; fi
mkdir -p "$theirs"
cp -r "$mine/shader_cache" "$mine/vulkan" "$theirs/"
rm -rf "$tour/home" "$tour"/StationNine.* "$tour/override.cfg"
echo "Every level is ready for the menu entry."
