#!/usr/bin/env bash
# Makes the Linux and Windows builds people play, from a commit:
#
#   deep/tools/release.sh <git ref> [name]      for example  deep/tools/release.sh origin/staging "Build 12"
#
# The name stands before the date and commit on the title screen, and the folder in the zips is called after it, so that
# two computers can be compared at a glance and an old copy is not started by mistake.
# Out comes deep/build/<date>-<commit>/ with a folder and a zip for each system, and deep/build/latest points at it.
# To play it on another machine, run deep/tools/release/fetch.sh there. The commit is checked out in a
# worktree of its own (.claude/worktrees/release-build), so unfinished work here never gets in. The export settings,
# the launchers and the notes for players come from this checkout. Needs the export templates of this Godot.
set -euo pipefail
ref=${1:?which git ref?}
here=$(cd -- "$(dirname -- "$0")" && pwd)
main=$(dirname "$(git -C "$here" rev-parse --path-format=absolute --git-common-dir)")
tree="$main/.claude/worktrees/release-build"
commit=$(git -C "$here" rev-parse --short=8 "$ref^{commit}")
name=${2:-}
version=$(git -C "$here" show -s --format=%cd --date=format:%Y-%m-%d "$commit")-$commit
out="$here/../build/$version"
linux="$out/StationNine-linux"
windows="$out/StationNine-windows"
export LIMIT=${LIMIT:-3000}
say() { echo "[$(date +%T)] $*"; }
die() { echo "RELEASE FAILED: $*" >&2; exit 1; }

exec 5>"$main/.claude/worktrees/release-build.lock"
flock -n 5 || die "another release is being made"

# ---- the commit, clean ----
if [ -e "$tree/.git" ]; then
	git -C "$tree" checkout -q --force --detach "$commit"
	git -C "$tree" clean -fdq
else
	git -C "$here" worktree add -q --detach "$tree" "$commit"
fi
export GAME="$tree/deep/game"
# A first import takes many minutes; this checkout's finished one saves most of it.
if [ ! -d "$GAME/.godot" ] && [ -d "$here/../game/.godot/imported" ]; then
	mkdir "$GAME/.godot"
	cp -a --reflink=auto "$here/../game/.godot/imported" "$GAME/.godot/"
fi
cp "$here/../game/export_presets.cfg" "$GAME/"
echo "${name:+$name, }$version" > "$GAME/build.txt"
mkdir -p "$out"
rm -rf "$linux" "$windows" "$out"/*.zip "$out"/zip-*
mkdir "$linux" "$windows"

say "importing $version"
"$here/run.sh" import > "$out/import.log" 2>&1 || die "import, see $out/import.log"

python3 "$here/release/missing.py" "$GAME" || die "the files above are not in $commit"

# Godot keeps the scenes it has converted for a pack, and takes them again although a script they use has changed.
rm -rf "$tree/deep/game/.godot/exported"

# ---- both builds ----
build() { # preset, file, log
	say "building for $1"
	"$here/run.sh" export "$1" "$2" > "$3" 2>&1 || die "$1 export, see $3"
	[ -s "$2" ] && [ -s "${2%.*}.pck" ] || die "$1 export wrote nothing, see $3"
	grep -q "Storing File: .*core/script.json" "$3" || die "$1: script.json was left out"
	# Without these the first New game stands still for much longer.
	grep -q "Storing File: .*shader_cache/SceneForward.*vulkan" "$3" || die "$1: no ready-made shaders in the pack"
	if grep -E "Storing File: res://(([^ ]*/)?tests?/|world/build/)|Storing File: .*\.(py|pem|key|env)\b" "$3"; then
		die "$1: something that is not for players was packed"
	fi
	if LC_ALL=C grep -aqE "$HOME|/home/[a-z]+/|PRIVATE KEY" "${2%.*}.pck"; then
		die "$1: a private path or key is in the pack"
	fi
}
build Linux "$linux/StationNine.x86_64" "$out/linux.log"
build Windows "$windows/Station Nine.exe" "$out/windows.log"
# The two packs hold the same game, but Godot leaves most of the ready-made shaders out of the second one it makes.
# Nothing in a pack belongs to one system, so Windows gets the first.
cp "$linux/StationNine.pck" "$windows/Station Nine.pck"
cmp "$linux/StationNine.pck" "$windows/Station Nine.pck" || die "the two packs differ"
cp "$here"/release/linux/* "$linux/"
cp "$here/../docs/PLAYER_GUIDE.md" "$linux/PLAYER GUIDE.txt"
cp "$here/../docs/WHATS_NEW.md" "$linux/WHAT IS NEW.txt"
sed 's/$/\r/' "$here/release/windows/READ ME FIRST.txt" > "$windows/READ ME FIRST.txt"
sed 's/$/\r/' "$here/../docs/PLAYER_GUIDE.md" > "$windows/PLAYER GUIDE.txt"
sed 's/$/\r/' "$here/../docs/WHATS_NEW.md" > "$windows/WHAT IS NEW.txt"
echo "$version" | tee "$linux/version.txt" > "$windows/version.txt"

# ---- does the pack hold what the scenes say? ----
say "comparing the pack with the project"
stored() { # name, run.sh's arguments
	local name=$1; shift
	XDG_DATA_HOME="$out/stored" "$here/run.sh" "$@" --audio-driver Dummy --script "$here/release/stored.gd" -- "$out/stored/$name" > "$out/stored/$name.log" 2>&1
}
mkdir -p "$out/stored"
stored project headless & one=$!
stored pack exported "${GODOT:-$HOME/.local/bin/godot}" --main-pack "$linux/StationNine.pck" & two=$!
wait $one && wait $two || die "the values could not be read, see $out/stored"
python3 "$here/release/stored.py" "$GAME" "$out/stored/project" "$out/stored/pack" || die "the pack lacks the values above"
rm -rf "$out/stored"

# ---- does it start? In a home of its own, so no save or setting is touched ----
say "starting the Linux build"
home=$(mktemp -d)
trap 'rm -rf "$home"' EXIT
# play.sh would show its complaint in a window; here it belongs in the log.
env -u DISPLAY -u WAYLAND_DISPLAY -u DBUS_SESSION_BUS_ADDRESS XDG_DATA_HOME="$home" "$here/run.sh" exported "$linux/play.sh" --verbose --quit-after 600 > "$out/boot.log" 2>&1 ||
	die "the Linux build did not run, see $out/boot.log"
grep -q "res://ui/title.tscn" "$out/boot.log" || die "the title screen never loaded, see $out/boot.log"
# Being stopped in the middle of the music leaves that music behind, which is harmless.
# So does the node for Automatic resolution, which only a start with a screen puts to use; naming it is what fails.
# And scripts that refer to each other in a circle are not let go at the end, with the menu's fonts and styles in them.
if grep -E "^(SCRIPT |USER )?ERROR" "$out/boot.log" | grep -vE "resources still in use at exit|RID allocations of type .* were leaked at exit|Cannot get path of node as it is not in a scene tree"; then die "errors at the start, see $out/boot.log"; fi
# The notes for players say the log is here.
[ -s "$home/godot/app_userdata/Station Nine/logs/godot.log" ] || die "the log is not where READ ME FIRST.txt says"

say "zipping"
pack() { # linux or windows. A folder of its own holds the link that gives the folder in the zip its name
	mkdir "$out/zip-$1" && cd "$out/zip-$1"
	ln -s "../StationNine-$1" "Station Nine${name:+ $name}"
	zip -qr "../StationNine-$version-$1.zip" "Station Nine${name:+ $name}"
	cd .. && rm -r "zip-$1"
}
(pack linux) & one=$!
(pack windows) & two=$!
wait $one && wait $two || die "zip"
ln -sfn "$version" "$out/../latest"
say "done: $(cd "$out" && pwd). The Windows build has not been run."
du -sh "$linux" "$windows" "$out"/*.zip
