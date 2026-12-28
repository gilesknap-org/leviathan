#!/usr/bin/env bash
# World pipeline.
#   build.sh setup            Python environment
#   build.sh textures         import settings, then import (run after adding pictures)
#   build.sh materials        write res://world/materials/*.tres from library.gd
#   build.sh kit              rebuild the station kit and props, then lay the artist's models over them
#   build.sh adopt            import, then only the second half: after new files arrive in res://models
#   build.sh scans <folder> [piece...]   the scanned pieces, over the kit's of the same name (scans.py fetch fills the folder)
#   build.sh apart [id]       sets faces that lie in one plane and would flicker a millimetre apart, in the kit or in a built level's geo.scn;
#                             a level up to five times, until nothing is left to do, or it fails
#   build.sh contact          the shade at the foot of furniture; the three above end with these two
#   build.sh pieces <out.png> <name[/degrees]>...   a picture of kit pieces side by side
#   build.sh level <id> [rock|dress]   whole level; "dress" reuses the last rock, which is most of the time
#   build.sh float <id>       find whatever hangs in the air (docs/FLOATING.md), into .tools/build/<id>/floating.json
#   build.sh look <id> [pattern]       a picture of each of those, into .tools/build/<id>/floating
#   build.sh mend <id>        set down, fix or brace whatever hangs in the air (rests.json); then build again with "dress"
#   build.sh check <id>       reach every mark on foot, headroom, leaks
#   build.sh views <id> [pattern]      render the views listed in layout.py to .tools/build/<id>/views
#   build.sh bench <id>       GPU and CPU frame times for those views at 1440p on each quality tier
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
run="$here/../run.sh"
py="$here/.tools/venv/bin/python"
cd "$here"
case ${1:?command} in
	setup) uv venv --allow-existing --python 3.12 .tools/venv && uv pip install --python "$py" numpy scipy scikit-image numba pillow meshoptimizer ;;
	textures) "$py" import_settings.py; "$run" import ;;
	materials) "$run" headless --script res://world/build/make_materials.gd ;;
	kit) "$here/build.sh" materials; "$py" -c "import export; export.write_kit()"; "$run" headless --script res://world/build/bake_kit.gd -- "$here/.tools/build/kit"; "$run" headless --script res://world/build/adopt_kit.gd; "$run" headless --script res://world/build/feet.gd; "$here/build.sh" apart; "$here/build.sh" contact ;;
	adopt) "$run" import; "$here/build.sh" materials; "$run" headless --script res://world/build/adopt_kit.gd; "$run" headless --script res://world/build/feet.gd; "$here/build.sh" apart; "$here/build.sh" contact ;;
	scans) "$py" scan_models.py "${@:2}" && "$here/build.sh" textures; "$here/build.sh" materials; "$run" headless --script res://world/build/adopt_scans.gd -- "$here/.tools/build/scans"; "$run" headless --script res://world/build/feet.gd; "$here/build.sh" apart; "$here/build.sh" contact ;;
	apart)
		if [ "${2:-kit}" = kit ]; then "$run" headless --script res://world/build/set_apart.gd -- kit; exit; fi
		# What steps back from one neighbour can come to lie level with the next
		for turn in 1 2 3 4 5; do
			said=$("$run" headless --script res://world/build/set_apart.gd -- "$2" 2>&1) || { echo "$said" >&2; exit 1; }; echo "$said" >&2
			case $said in *"to do: 0 meshes drawn apart, 0 pieces stepped back, 0 meshes"*) exit 0 ;; *"to do: 0 meshes drawn apart, 0 pieces stepped back"*) break ;; esac
		done
		echo "FAILED: $2 still has surfaces in one plane (see STUCK and APART above)" >&2; exit 1 ;;
	contact) "$run" headless --script res://world/build/contact.gd ;;
	pieces) "$run" render --script res://world/build/pieces.gd -- "$(realpath -m "$2")" "${@:3}" ;;
	level) "$run" python "$py" build.py "$2" "${3:-all}"; "$run" headless --script res://world/build/build_level.gd -- "$2" "$here/.tools/build/$2"; "$here/build.sh" apart "$2" ;;
	float) mkdir -p ".tools/build/$2"; LIST="$here/.tools/build/$2/floating.json" FLOATING=$2 "$run" test floating ;;
	look) out="$here/.tools/build/$2/floating"; mkdir -p "$out"; SIZE=${SIZE:-640x400} "$run" render --script res://world/build/look_at.gd -- "$2" "$out.json" "$out" "${3:-}" ;;
	mend) "$run" headless --script res://world/build/mend.gd -- "$2" ;;
	check) "$run" headless --script res://world/build/check_level.gd -- "$2" "$here/.tools/build/$2" ;;
	views) mkdir -p ".tools/build/$2/views"; SIZE=${SIZE:-1600x900} "$run" render --script res://world/build/views.gd -- "$2" "$here/.tools/build/$2" "${3:-}" ;;
	bench) SIZE=2560x1440 "$run" render --script res://world/build/bench.gd -- "$2" "$here/.tools/build/$2" "${3:-}" ;;
	*) echo "unknown command $1" >&2; exit 2 ;;
esac
