#!/usr/bin/env bash
# See portrait.gd for modes and custom locations. Output may live outside the checkout.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
out=${2:?output root}/${1:?creature}/${3:?old or new}
mkdir -p "$out"
out=$(realpath "$out")
while pgrep -x StationNine.x86 >/dev/null; do sleep 15; done
SIZE=3840x2160 "$here/../run.sh" render --fixed-fps 60 --disable-vsync \
    --script "$here/portrait.gd" -- "$1" "$out" "${@:4}" 2>&1 | tee "$out/log.txt"
grep -q "^DONE $1" "$out/log.txt"
! grep -aEq 'SCRIPT ERROR|SHADER ERROR' "$out/log.txt"
