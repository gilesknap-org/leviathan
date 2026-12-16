#!/usr/bin/env bash
set -eu
cd -- "$(dirname -- "$0")"
case "${1:-1}" in
    1) set -- --solo ;;
    2|3) set -- --solo "--chapter=$1" ;;
    *) echo "Usage: $0 [1|2|3]" >&2; exit 2 ;;
esac
if [[ -f ./Leviathan.x86_64 ]]; then
    if [[ ! -x ./Leviathan.x86_64 ]]; then
        echo "Run chmod +x Leviathan.x86_64 play-solo.sh and try again." >&2
        exit 1
    fi
    exec ./Leviathan.x86_64 -- "$@"
fi
exec "${GODOT:-godot}" --path game -- "$@"
