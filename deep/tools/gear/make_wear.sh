#!/usr/bin/env bash
# From deep. Optionally pass just the items that changed.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../.."
export OPENBLAS_NUM_THREADS=1
if (( $# )); then
    tools/run.sh blender tools/gear/wear.py "$@"
else
    tools/run.sh blender tools/gear/wear.py arms rivet breacher spanner
    tools/run.sh blender tools/gear/wear.py arc grapple injector flare
fi
tools/run.sh import
python3 tools/gear/use_wear.py
tools/run.sh import
