"""Walks the routes over the uncut rock field and the steel, before anything is meshed (a minute instead of ten):
python test/floor.py [route ...]   prints steps over 0.4 m, holes, low roofs and narrow places."""
import json
import os
import sys
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent; sys.path[:0] = [str(HERE.parent), str(HERE.parents[3] / "tools/world")]
import layout
from cavekit import Level

L = layout.make() if not os.environ.get("ROCK") else None
if L is None:
    import rock
    L = layout.Engine("l5_engine", "", seed=55, voxel=0.5); rock.rock(L); rock.way_out(L)
STEP = 0.1; verbose = "-v" in sys.argv; want = [a for a in sys.argv[1:] if a != "-v"]
tris = []
for c in L.custom:
    if c["solid"]:
        m = c["mesh"] if not isinstance(c["mesh"], tuple) else c["mesh"][1]
        tris += [v[i] for _, v, _, _, _, i in m.surfaces()]
T = np.concatenate(tris) if tris else np.zeros((0, 3, 3)); A, B, C = T[:, 0], T[:, 1], T[:, 2]
D = (B[:, 0] - A[:, 0]) * (C[:, 2] - A[:, 2]) - (C[:, 0] - A[:, 0]) * (B[:, 2] - A[:, 2]); keep = np.abs(D) > 1e-7; A, B, C, D = A[keep], B[keep], C[keep], D[keep]
near = lambda x, z: np.flatnonzero((np.minimum(np.minimum(A[:, 0], B[:, 0]), C[:, 0]) <= x) & (np.maximum(np.maximum(A[:, 0], B[:, 0]), C[:, 0]) >= x) & (np.minimum(np.minimum(A[:, 2], B[:, 2]), C[:, 2]) <= z) & (np.maximum(np.maximum(A[:, 2], B[:, 2]), C[:, 2]) >= z))


def steel(x, z):
    k = near(x, z); u = ((x - A[k, 0]) * (C[k, 2] - A[k, 2]) - (C[k, 0] - A[k, 0]) * (z - A[k, 2])) / D[k]; w = ((B[k, 0] - A[k, 0]) * (z - A[k, 2]) - (x - A[k, 0]) * (B[k, 2] - A[k, 2])) / D[k]
    ok = (u >= -1e-6) & (w >= -1e-6) & (u + w <= 1 + 1e-6); y = A[k, 1] + u * (B[k, 1] - A[k, 1]) + w * (C[k, 1] - A[k, 1]); return y[ok]


def column(x, y, z):
    """Floors (height, what) and roofs near y."""
    n = int(6 / STEP) + 1; lo = y - 2.5; g = L.sample((x, lo, z), (1, n, 1), STEP)[0][0, :, 0]; fl, roof = [], []
    for i in range(n - 1):
        if (g[i] > 0) != (g[i + 1] > 0):
            h = lo + STEP * (i + g[i] / (g[i] - g[i + 1])); (fl if g[i] > 0 else roof).append((h, "rock"))
    for h in steel(x, z):
        if lo < h < lo + 6: fl.append((h, "steel")); roof.append((h - 0.02, "steel"))
    for r in L.rooms:
        if r["x0"] < x < r["x1"] and r["z0"] < z < r["z1"] and abs(r["y"] - y) < 2.4: fl.append((r["y"], "room"))
    return sorted(fl), sorted(roof)


if __name__ == "__main__":
    import subprocess
    subprocess.run([sys.executable, str(HERE / "routes.py")], check=True)
    for name, way in json.loads((HERE / "routes.json").read_text()).items():
        if want and name not in want: continue
        print("ROUTE", name); prev = None
        for a, b in zip(way, way[1:]):
            a, b = np.array(a), np.array(b); n = max(1, int(np.ceil(np.linalg.norm(b - a) / 0.5)))
            for i in range(n):
                q = a + (b - a) * i / n; fl, roof = column(*q); y0 = q[1] if prev is None else prev; cand = [f for f in fl if f[0] <= y0 + 0.45 or prev is None]
                # stand on the highest floor within a step of the last one
                best = max(cand, default=None, key=lambda f: f[0]); msg = ""
                if best is None or abs(best[0] - q[1]) > 1.5:
                    alt = min(fl, default=None, key=lambda f: abs(f[0] - q[1])); msg = f"no floor (nearest {alt[0]:.2f} {alt[1]})" if alt else "nothing"; prev = alt[0] if alt and abs(alt[0] - q[1]) < 1.5 else None
                else:
                    if prev is not None and prev - best[0] > 0.45: msg = f"drop {prev - best[0]:.2f}"
                    head = min((r[0] for r in roof if r[0] > best[0] + 0.05), default=1e4) - best[0]
                    if head < 1.95: msg += f" head {head:.2f}"
                    prev = best[0]
                if verbose or msg: print(f"  ({q[0]:6.1f} {q[1]:5.1f} {q[2]:6.1f}) floor {best[0] if best else float('nan'):6.2f} {best[1] if best else ''} {msg}")
