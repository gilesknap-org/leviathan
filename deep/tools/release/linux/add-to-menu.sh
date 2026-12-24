#!/bin/sh
# Puts Station Nine in the applications menu and on the desktop. Run it again if you move this folder.
here=$(dirname "$(readlink -f "$0")")
chmod +x "$here/play.sh" "$here/StationNine.x86_64"
menu="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
mkdir -p "$menu"
file="$menu/station-nine.desktop"
cat > "$file" <<END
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
	cp "$file" "$desk/"
	chmod +x "$desk/station-nine.desktop"
	gio set "$desk/station-nine.desktop" metadata::trusted true 2>/dev/null
	echo "Added to the desktop. If it will not open, right-click it and choose Allow Launching."
fi
