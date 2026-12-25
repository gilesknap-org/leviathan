#!/bin/sh
# Puts Station Nine in the applications menu and on the desktop. Run it again if you move this folder.
fail() {
	echo "Could not add the shortcut. Start the game with sh ./play.sh in the game folder." >&2
	exit 1
}
here=$(dirname "$(readlink -f "$0")")
menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
file="$menu/station-nine.desktop"
[ -f "$here/play.sh" ] && chmod +x "$here/play.sh" && mkdir -p "$menu" || fail
cat > "$file" <<END || fail
[Desktop Entry]
Type=Application
Name=Station Nine
Exec="$here/play.sh"
Path=$here
Icon=applications-games
Categories=Game;
Terminal=false
PrefersNonDefaultGPU=true
END
echo "Added to the applications menu."
desk=$(xdg-user-dir DESKTOP 2>/dev/null)
if [ -n "$desk" ] && [ -d "$desk" ] && [ "$desk" != "$HOME" ]; then
	cp "$file" "$desk/" && chmod +x "$desk/station-nine.desktop" || fail
	gio set "$desk/station-nine.desktop" metadata::trusted true 2>/dev/null
	echo "Added to the desktop. If the icon won’t open, right-click it and choose Allow Launching if available."
fi
