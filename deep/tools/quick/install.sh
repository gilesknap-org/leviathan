#!/usr/bin/env bash
# Puts `quick` and its clock on this machine and on the others that help (names as arguments; nuc1 and nuc2 without).
set -euo pipefail
cd -- "$(dirname -- "$0")"
put='mkdir -p ~/.cache/quick ~/.local/bin; cd ~/.cache/quick; tar x; gcc -O2 -shared -fPIC -o quickclock.new quickclock.c -ldl; mv quickclock.new quickclock.so; install -m 755 quick ~/.local/bin/quick.new; mv ~/.local/bin/quick.new ~/.local/bin/quick; echo "$(hostname): $(~/.local/bin/quick free)"'
tar c quick quickclock.c whole.list | bash -c "$put"
for host in ${@:-nuc1 nuc2}; do tar c quick quickclock.c whole.list | ssh "$host" "bash -c '$put'"; done
