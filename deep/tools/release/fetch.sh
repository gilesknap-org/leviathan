#!/usr/bin/env bash
# Brings a finished release here from the machine that made it, and makes "Leviathan" in the applications menu play it:
#
#   deep/tools/release/fetch.sh nuc1 [version]      without a version, that machine's latest
#   KEEP=1 deep/tools/release/fetch.sh nuc1 [version]      only bring it: the menu goes on playing what it plays now
#
# It goes to deep/build/<version>/ of the main checkout, whichever worktree this is run from: the Linux game as a
# folder, the Windows one as a zip. The menu entry points at deep/build/latest, so it never has to be made again.
# Afterwards, warm.sh readies the shaders here, so that the first New game does not stand still.
set -euo pipefail
from=${1:?which machine?}
there=${THERE:-code/leviathan/.claude/worktrees/release/deep/build}
version=${2:-$(ssh -o BatchMode=yes "$from" "readlink '$there/latest'")}
here=$(cd -- "$(dirname -- "$0")" && pwd)
build=$(dirname "$(git -C "$here" rev-parse --path-format=absolute --git-common-dir)")/deep/build
mkdir -p "$build/$version"
rsync -a "$from:$there/$version/StationNine-linux" "$from:$there/$version/StationNine-$version-windows.zip" "$build/$version/"
[ "$(cat "$build/$version/StationNine-linux/version.txt")" = "$version" ] || { echo "that is not $version" >&2; exit 1; }
unzip -tq "$build/$version/StationNine-$version-windows.zip"
if [ -n "${KEEP:-}" ]; then
	echo "$version is here. The menu still plays $(readlink "$build/latest")."
	exit
fi
ln -sfn "$version" "$build/latest"

game="$build/latest/StationNine-linux"
menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
# Tests on a machine where the game is made write to the usual place, save.json included. Keep the player's apart.
saves="${XDG_DATA_HOME:-$HOME/.local/share}/leviathan-play"
mkdir -p "$menu" "$saves"
cat > "$menu/leviathan.desktop" <<END
[Desktop Entry]
Type=Application
Name=Leviathan
Exec=env "XDG_DATA_HOME=$saves" "$game/play.sh"
Icon=$game/icon.png
Categories=Game;
Terminal=false
PrefersNonDefaultGPU=true
END
echo "Leviathan in the applications menu now plays $version."
echo "Its saves, settings and log: $saves/godot/app_userdata/Station Nine"
echo "For the other PC: $build/$version/StationNine-$version-windows.zip"
