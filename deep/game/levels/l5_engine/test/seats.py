"""Measures how far the built rock is from every place that asks for it (walls.seat) and writes seats.json. Run it after a rock build, then build
once more with "dress":   tools/world/.tools/venv/bin/python game/levels/l5_engine/test/seats.py      (from deep/)"""
import json
import sys
from pathlib import Path

import numpy as np
from numba import njit

HERE = Path(__file__).resolve().parents[1]; WORLD = HERE.parents[2] / "tools/world"
sys.path[:0] = [str(WORLD), str(HERE)]


@njit(fastmath=True)
def ray(A, U, V, o, d, far):
    best = far
    for t in range(len(A)):
        ux, uy, uz = U[t]; vx, vy, vz = V[t]; hx = d[1] * vz - d[2] * vy; hy = d[2] * vx - d[0] * vz; hz = d[0] * vy - d[1] * vx; det = ux * hx + uy * hy + uz * hz
        if abs(det) < 1e-12: continue
        f = 1 / det; sx, sy, sz = o - A[t]; u = f * (sx * hx + sy * hy + sz * hz)
        if u < -1e-6 or u > 1.000001: continue
        qx = sy * uz - sz * uy; qy = sz * ux - sx * uz; qz = sx * uy - sy * ux; v = f * (d[0] * qx + d[1] * qy + d[2] * qz)
        if v < -1e-6 or u + v > 1.000001: continue
        w = f * (vx * qx + vy * qy + vz * qz)
        if 0 < w < best: best = w
    return best


def rock():
    d = WORLD / ".tools/build/l5_engine/rock"; blob = (d / "data.bin").read_bytes(); out = []
    for c in json.loads((d / "level.json").read_text())["chunks"]:
        s = c["surface"]; v = np.frombuffer(blob, np.float32, s["v"][1] // 4, s["v"][0]).reshape(-1, 3) + c["org"]; out.append(v[np.frombuffer(blob, np.uint32, s["i"][1] // 4, s["i"][0]).reshape(-1, 3)])
    return np.concatenate(out).astype(np.float64)


if __name__ == "__main__":
    t = rock(); lo, hi = t.min(1), t.max(1); print(len(t), "triangles", t.min((0, 1)).round(1), t.max((0, 1)).round(1))
    import layout, walls
    layout.make()
    out, off = {}, []
    for key, (p, d, guess, far) in walls.asked.items():
        o, w = np.array(p), np.array(d); e = o + w * far; near = ((hi >= np.minimum(o, e) - 0.01) & (lo <= np.maximum(o, e) + 0.01)).all(1); q = t[near]
        r = ray(q[:, 0], q[:, 1] - q[:, 0], q[:, 2] - q[:, 0], o, w, far) if len(q) else far
        if r < far: out[key] = round(float(r), 3)
        else: print("no rock from", key, "guess", round(guess, 2))
        if r < far and abs(r - guess) > 1.2: print(f"{key}: {r:.2f}, guess {guess:.2f}")
        off.append(abs(r - guess))
    (HERE / "seats.json").write_text("{\n" + ",\n".join(f'"{k}": {v}' for k, v in sorted(out.items())) + "\n}\n"); print(len(out), "places; off the guess by", np.percentile(off, [50, 90, 99]).round(2))
