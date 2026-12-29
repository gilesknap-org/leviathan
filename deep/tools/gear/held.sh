#!/usr/bin/env bash
# Run from deep. GAME selects a separate imported project for matched pictures.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
export GAME=$(realpath "${GAME:-$here/../../game}") SIZE=${SIZE:-3840x2160}
out="${1:?output folder}/$SIZE"
mkdir -p "$out"
while pgrep -x StationNine.x86 >/dev/null; do sleep 15; done
"${RUN:-$here/../run.sh}" render --fixed-fps 60 --disable-vsync --script "$here/held.gd" -- "$(realpath "$out")" "${2:-frames}" 2>&1 | tee "$out/log.txt"
grep -aq '^DONE hands' "$out/log.txt"
! grep -aEq '^SCRIPT ERROR|^SHADER ERROR' "$out/log.txt"
