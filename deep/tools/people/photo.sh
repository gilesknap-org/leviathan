#!/usr/bin/env bash
# Photograph a person in Godot. photo.sh <id> <out.png> [clip=idle t=1 views=az,dist,height,look;... mouth=.4]; SIZE=900x1200; CHECK=1 plays every clip as check.sh does, first
set -euo pipefail
here=$(cd -- "$(dirname -- "$0")" && pwd); id=$1; out=$(realpath -m "$2"); shift 2
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
mkdir "$work/people"; cp "$here/../../game/models/people/$id".{glb,json} "$work/people/"
printf 'config_version=5\n[application]\nconfig/name="photo"\n[rendering]\ntextures/vram_compression/import_etc2_astc=false\n' >"$work/project.godot"
cp "$here/photo.gd" "$work/"; cp "$here/../../game/world/textures/mat_timber/albedo.jpg" "$work/wood.jpg"
"$here/../run.sh" headless --path "$work" --import 2>&1 | grep -iE "error" || true
if [[ -n ${CHECK:-} ]]; then cp "$here/check_people.gd" "$work/"; "$here/../run.sh" headless --path "$work" --script res://check_people.gd -- "res://people/$id.glb" || true; fi
"$here/../run.sh" render --path "$work" --script res://photo.gd -- "res://people/$id.glb" "$out" "wood=$work/wood.jpg" "$@" 2>&1 | grep -E "PHOTO|ERROR|error|at:" || true
