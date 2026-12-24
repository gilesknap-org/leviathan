#!/usr/bin/env bash
# Import the people into a small throwaway Godot project and play every clip. check.sh [id...]
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd)
godot=${GODOT:-$HOME/.local/bin/godot}
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/people"
printf 'config_version=5\n[application]\nconfig/name="check"\n' >"$work/project.godot"
src=$here/../../game/models/people
files=()
for f in "$src"/*.glb; do
	id=$(basename "$f" .glb)
	[[ -f $src/$id.json ]] || continue
	(($#)) && [[ " $* " != *" $id "* ]] && continue
	cp "$f" "$src/$id.json" "$work/people/"; files+=("res://people/$id.glb")
done
cp "$here/check_people.gd" "$work/"
timeout 300 "$godot" --headless --path "$work" --import 2>&1 | grep -iE "error|warn" || true
timeout 300 "$godot" --headless --path "$work" --script res://check_people.gd -- "${files[@]}"
