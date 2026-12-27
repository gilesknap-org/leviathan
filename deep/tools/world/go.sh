#!/usr/bin/env bash
# Build, render and lay out: go.sh <level> <all|dress|no> [pattern/options] [columns] -> scratch sheet
cd "$(dirname "$0")"; out=${SHEET:-.tools/sheet.jpg}
if [[ $2 != no ]]; then ./build.sh level "$1" "$2" 2>&1 | grep -E "^(rock|geom|navi|links|level|LEAK|FAILED|STUCK|$1:)|no property|No kit|No world|Error|rror:.*world/|File \"" | head -30; fi
rm -f ".tools/build/$1/views/"*.png
LIMIT=${LIMIT:-500} ./build.sh views "$1" "${3:-}" 2>&1 | grep -E "VIEW|world/" | head -60
.tools/venv/bin/python sheet.py "$1" "$out" "${4:-2}"
