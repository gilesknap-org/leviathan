#!/usr/bin/env bash
set -eu
cd -- "$(dirname -- "$0")"
if [[ -x ./Leviathan.x86_64 ]]; then
    exec ./Leviathan.x86_64 -- --solo
fi
exec "${GODOT:-godot}" --path game -- --solo
