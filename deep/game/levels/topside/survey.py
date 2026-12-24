"""Takes the island's shape from the set piece (deep/tools/setpieces/back.py) and keeps it as ground.npz, so that the island
seen from the sea and the one walked on are the same place. Run once, and again if back.py changes:
    deep/tools/world/.tools/venv/bin/python deep/game/levels/topside/survey.py
Rows run along x, columns along z (metres, 1 m apart), in Godot's axes: the model's +Y is our -Z."""
import sys
import types
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "tools/setpieces"))
for name in ("bpy", "mathutils"):       # only the arithmetic is wanted
    sys.modules.setdefault(name, types.ModuleType(name))
for name in ("Matrix", "Vector", "Euler", "Quaternion"):
    setattr(sys.modules["mathutils"], name, object)
import back  # noqa: E402

X, Z = np.arange(-130, 131, 1.0), np.arange(-170, 171, 1.0)
gx, gz = np.meshgrid(X, Z, indexing="ij")
h = back.height(gx.ravel(), -gz.ravel()).reshape(gx.shape)
np.savez_compressed(HERE / "ground.npz", h=h.astype(np.float16), x0=X[0], z0=Z[0])
print("ground", h.shape, h.min(), h.max())
