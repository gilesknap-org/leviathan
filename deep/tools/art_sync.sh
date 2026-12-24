#!/usr/bin/env bash
# Copy the newest pushed work of the remote artists into this checkout and commit it.
# Safe while others work here: it touches only the artists' own paths.
set -euo pipefail
cd -- "$(dirname -- "$0")/../.."
exec 7>"${XDG_RUNTIME_DIR:-/tmp}/deep-art-sync"; flock 7
declare -A paths=(
	[creatures-a]="deep/tools/creatures deep/game/models/creatures deep/docs/art"
	[creatures-b]="deep/tools/creatures_b deep/game/models/creatures deep/docs/art"
	[gear]="deep/tools/gear deep/game/models/gear deep/docs/art"
	[kit]="deep/tools/kit deep/game/models/kit deep/game/models/props deep/game/world/textures deep/docs/KIT.md deep/docs/art"
	[audio]="deep/tools/audio deep/game/audio/sfx deep/game/audio/music deep/docs/AUDIO.md"
	[setpieces]="deep/tools/setpieces deep/game/models/setpieces deep/docs/art"
)
for name in "${!paths[@]}"; do
	ref=refs/remotes/origin/art/$name
	timeout 300 git fetch -q --no-filter origin "+refs/heads/art/$name:$ref" </dev/null 2>/dev/null || { echo "$name: nothing pushed yet"; continue; }
	base=$(git merge-base HEAD "$ref")
	# Only files this artist changed, so two artists can share a folder.
	mapfile -t files < <(git diff --name-only --diff-filter=ACMR "$base" "$ref" -- ${paths[$name]})
	((${#files[@]})) || { echo "$name: nothing yet"; continue; }
	mark=.git/art-$name
	head=$(git rev-parse "$ref")
	[[ -f $mark && $(<"$mark") == "$head" ]] && { echo "$name: up to date"; continue; }
	printf '%s\0' "${files[@]}" | git restore --source="$ref" --worktree --pathspec-from-file=- --pathspec-file-nul
	printf '%s\0' "${files[@]}" | git add --pathspec-from-file=- --pathspec-file-nul
	printf '%s\0' "${files[@]}" | git commit -q --pathspec-from-file=- --pathspec-file-nul \
		-m "Bring in $name art at ${head:0:8}" -m "Co-Authored-By: Claude Code <noreply@anthropic.com>" || true
	echo "$head" >"$mark"
	echo "$name: ${#files[@]} files from ${head:0:8}"
done
