#!/usr/bin/env bash
# Two players: lets other PCs on your home network find and join a game on this one.
# Needed once, and only if this PC's firewall (ufw) is on. It asks for your password.
#   To undo:  bash allow-two-players.sh undo
set -euo pipefail
if ! command -v ufw > /dev/null; then
	echo "UFW is not installed. If you use another firewall, check its settings."
	exit
fi
card=$(ip -4 route show default | sed -n 's/.* dev \([^ ]*\).*/\1/p' | head -1)
home=$(ip -4 route show dev "${card:?No network found. Connect to your home network and try again.}" scope link | cut -d' ' -f1 | grep / | grep -v '^169\.254' | head -1)
: "${home:?No network found. Connect to your home network and try again.}"
undo=()
[ "${1:-}" = undo ] && undo=(delete)
# Hosting: others call on these two.
sudo ufw "${undo[@]}" allow proto udp from "$home" to any port 29470:29471
# Joining: a host's answer to "is there a game?" comes from this one.
sudo ufw "${undo[@]}" allow proto udp from "$home" port 29471 to any
echo "Firewall settings updated for your home network ($home)."
