#!/bin/sh
# Starts Station Nine. Works from wherever this folder is.
cd "$(dirname "$(readlink -f "$0")")" || exit 1
chmod +x StationNine.x86_64 2>/dev/null
exec ./StationNine.x86_64 "$@"
