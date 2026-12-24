"""Takes the station, the lighthouse and the jetty from the set piece (deep/tools/setpieces/back.py) into buildings.npz, so
that what stands on the island is what you saw from the sea. Run once, and again if back.py changes:
    deep/tools/world/.tools/venv/bin/python deep/game/levels/topside/survey_buildings.py"""
import math
import sys
import types
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[2] / "tools/setpieces"))


class Matrix:
    "As much of Blender's Matrix as the kit uses."
    def __init__(self, m=None): self.m = np.eye(4) if m is None else np.asarray(m, float)
    def __matmul__(self, o): return Matrix(self.m @ o.m)
    def __array__(self, dtype=None, copy=None): return self.m if dtype is None else self.m.astype(dtype)
    def to_4x4(self): return self
    def to_matrix(self): return self
    @staticmethod
    def Translation(t): m = np.eye(4); m[:3, 3] = t; return Matrix(m)


def Euler(a, order="XYZ"):
    def turn(i, r):
        m = np.eye(4); j, k = (i + 1) % 3, (i + 2) % 3
        m[j, j] = m[k, k] = math.cos(r); m[k, j] = math.sin(r); m[j, k] = -math.sin(r)
        return m
    return Matrix(turn(2, a[2]) @ turn(1, a[1]) @ turn(0, a[0]))


for name in ("bpy", "mathutils"):
    sys.modules.setdefault(name, types.ModuleType(name))
for name, thing in dict(Matrix=Matrix, Euler=Euler, Vector=np.array, Quaternion=object).items():
    setattr(sys.modules["mathutils"], name, thing)
import back  # noqa: E402
from kit import Kit  # noqa: E402

SHARP = math.cos(math.radians(38))


def split(v, faces, uv, paint):
    """Triangles with their own corners, smoothed where faces meet at less than 38 degrees; grouped by paint."""
    tri = np.array([(f[0], f[i], f[i + 1]) for f in faces for i in range(1, len(f) - 1)])
    fn = np.cross(v[tri[:, 1]] - v[tri[:, 0]], v[tri[:, 2]] - v[tri[:, 0]])
    area = np.linalg.norm(fn, axis=1); keep = area > 1e-9
    tri, fn, area = tri[keep], fn[keep], area[keep]
    unit = fn / area[:, None]
    _, weld = np.unique(np.round(v, 3), axis=0, return_inverse=True); weld = weld.ravel()
    near = {}
    for t, corners in enumerate(weld[tri]):
        for c in corners: near.setdefault(c, []).append(t)
    n = np.empty((len(tri), 3, 3))
    for t, corners in enumerate(weld[tri]):
        for k, c in enumerate(corners):
            around = np.array(near[c]); around = around[unit[around] @ unit[t] > SHARP]
            s = fn[around].sum(0); n[t, k] = s / max(np.linalg.norm(s), 1e-9)
    names = np.array(paint)[tri[:, 0]]
    turn = lambda a: np.stack([a[..., 0], a[..., 2], -a[..., 1]], -1)
    for p in np.unique(names):
        m = names == p
        yield p, turn(v[tri[m]]).reshape(-1, 3), turn(n[m]).reshape(-1, 3), uv[tri[m]].reshape(-1, 2)


out = {}
lx, ly = back.LIGHTHOUSE
for name, build in dict(lighthouse=lambda k: back.lighthouse(k, lx, ly, 25.0), station=back.station, jetty=back.jetty).items():
    k = Kit(); build(k)
    count = 0
    for p, v, n, uv in split(np.vstack(k.v), k.f, np.vstack(k.uv), k.p):
        out[f"{name}/{p}/v"], out[f"{name}/{p}/n"], out[f"{name}/{p}/uv"] = v.astype(np.float32), n.astype(np.float32), uv.astype(np.float32)
        count += len(v) // 3
    print(name, count, "triangles", sorted({a.split("/")[1] for a in out if a.startswith(name)}))
np.savez_compressed(HERE / "buildings.npz", **out)
