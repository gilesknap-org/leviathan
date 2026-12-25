#!/usr/bin/env bash
# hidden.sh <command...>: runs it with a screen nobody sees, drawn in software. The shader baker needs one: with
# --headless Godot leaves it out without a word. A machine without Xvfb can have it unpacked, no root needed:
#   mkdir -p ~/tools/xvfb && cd ~/tools/xvfb && apt-get download xvfb && dpkg -x xvfb*.deb .
set -euo pipefail
PATH="$PATH:$HOME/tools/xvfb/usr/bin"
export VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json
unset WAYLAND_DISPLAY
exec xvfb-run -a -s "-screen 0 1280x720x24" "$@"
