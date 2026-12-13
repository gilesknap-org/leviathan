#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p dist
engine="${GODOT:-godot}"
"$engine" --headless --path game --import
for target in Linux Windows; do
    "$engine" --headless --path game --export-release "$target"
done
