#!/usr/bin/env bash
# Reuse the finished skitter mesh and textures. Animation stays on the base.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
run=$here/../run.sh
: "${CREATURE_CACHE:?use the same cache as make_skin.sh skitter}"
test -s "$CREATURE_CACHE/skitter.blend"
export OPENBLAS_NUM_THREADS=1
time "$run" blender "$here/skitter_cases.py" "$@"
if [[ -n "${SKITTER_REFERENCE:-}" ]]; then
    time "$run" blender "$here/check_cases.py" "$SKITTER_REFERENCE" "$@"
fi
time "$run" import
python3 "$here/compress.py" case_shared
time "$run" import
time "$run" test skitter_cases creature_skins creature_looks
