"""Bakes the Garden's plants into props/*.res. From deep/tools/world:
.tools/venv/bin/python ../../game/levels/garden/gprops.py && ../run.sh headless --script res://levels/garden/bake_props.gd"""
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE), str(HERE.parents[2] / "tools/world")]
import export
import gbloom

out = export.BUILD / "garden/props.bin"
out.parent.mkdir(parents=True, exist_ok=True)
blob = export.Blob(out)
table = {}
for name, make in gbloom.ALL.items():
    m = make(); table[name] = blob.mesh(m); print(name, m.count(), "triangles")
blob.f.close()
(out.parent / "props.json").write_text(json.dumps(table))
