"""Broken concrete: pieces of slab and wall cut by planes, their old faces flat, their breaks rough, bars left in some of them.
settle.py (Blender) lets them fall into a heap and lays cloth over things; its result is kept in settled.npz.
"""
import math
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import ConvexHull, HalfspaceIntersection

from fittings import BARE, RUST, wave
from solids import Mesh, euler, normals, smooth_path

HERE = Path(__file__).resolve().parent


def noise3(p, seed, size, octaves=3):
    """Three smooth fields at points p, the same wherever the point is asked for, so that faces meet."""
    return np.stack([wave(p[:, 0] + p[:, 2] * .73 + k, p[:, 1] - p[:, 2] * .61, seed + k, size, octaves) for k in range(3)], 1)


def polyhedron(size, seed, cuts=6, flat=2):
    """Half-spaces (normal, offset) of a lump: `flat` old faces across y, the rest breaks."""
    rng, (w, t, d) = np.random.default_rng(seed), size
    h = [(0, 1, 0, -t / 2), (0, -1, 0, -t / 2)][:flat]
    for k in range(cuts):
        a = 6.283 * (k + rng.uniform(-.32, .32)) / cuts
        n = np.array([math.cos(a), rng.uniform(-.42, .42), math.sin(a)]); n /= np.linalg.norm(n)
        h.append((*n, -math.hypot(w * n[0], d * n[2]) / 2 * rng.uniform(.72, 1.0)))
    for _ in range(3 if flat == 2 else 5):  # knocked corners, and tops where there is no old face
        n = rng.normal(size=3) + (0, 0 if flat == 2 else .8 * rng.choice([-1, 1]), 0); n /= np.linalg.norm(n)
        h.append((*n, -np.abs(n * np.array(size)).sum() / 2 * rng.uniform(.62, .80)))
    if flat < 2:
        h.append((0, -1, 0, -t / 2)); h.append((0, 1, 0, -t / 2))
    return np.array(h)


def chunk(m, size, seed, mat, inner, flat=2, step=.055, rough=.016, cuts=6, bars=0, at=(0, 0, 0), rot=None, grime=.15):
    """Adds the lump to m; returns its corners, for whatever makes it fall."""
    h = polyhedron(size, seed, cuts, flat)
    pts = HalfspaceIntersection(h, np.zeros(3)).intersections
    pts = np.unique(pts.round(5), axis=0)
    rot = np.eye(3) if rot is None else rot
    t = size[1]
    for k, (nx, ny, nz, c) in enumerate(h):
        n = np.array([nx, ny, nz])
        on = pts[np.abs(pts @ n + c) < 1e-4]
        if len(on) < 3:
            continue
        mid = on.mean(0)
        u = on[0] - mid; u /= np.linalg.norm(u); v = np.cross(n, u)
        o = on[np.argsort(np.arctan2((on - mid) @ v, (on - mid) @ u))]
        old = k < flat
        # Rings from the middle out to the rim; every point on a shared edge is cut and shaken alike on both sides
        rim = []
        for a, b in zip(o, np.roll(o, -1, 0)):
            q = max(1, int(np.linalg.norm(b - a) / step + .5))
            a_, b_ = (a, b) if tuple(a) < tuple(b) else (b, a)
            s = [a_ + (b_ - a_) * i / q for i in range(q + 1)]
            s = s if a_ is a else s[::-1]
            rim += s[:-1]
        rim = np.array(rim); r = np.linalg.norm(rim - mid, axis=1).max()
        rings = max(1, int(r / (step * (2.2 if old else 1.0))))
        g = np.vstack([mid[None]] + [mid + (rim - mid) * (j / rings) for j in range(1, rings + 1)])
        # Old faces stay flat; breaks heave, less so near an old face
        near = np.clip((t / 2 - np.abs(g[:, 1])) / .03, 0, 1) if flat else 1
        g = g + noise3(g, seed, .26) * (rough * near)[:, None] if flat else g + noise3(g, seed, .26) * rough
        if not old:
            g = g + noise3(g, seed + 9, .07, 2) * (rough * .28 * near)[:, None] if flat else g + noise3(g, seed + 9, .07, 2) * rough * .28
        c_ = len(rim)
        i = [(0, 1 + (j + 1) % c_, 1 + j) for j in range(c_)]
        for q in range(rings - 1):
            a0, b0 = 1 + q * c_, 1 + (q + 1) * c_
            for j in range(c_):
                e = (j + 1) % c_
                i += [(a0 + j, a0 + e, b0 + e), (a0 + j, b0 + e, b0 + j)]
        i = np.array(i)
        nn = normals(g, i)
        if (nn @ n).mean() < 0:
            i, nn = i[:, ::-1], -nn
        edge = np.zeros(len(g)); edge[-c_:] = 1
        m.add(mat if old else inner, g @ rot.T + at, nn @ rot.T, i, edge * .5, grime)
    rng = np.random.default_rng(seed + 50)
    for b in range(bars):
        a = rng.uniform(0, 6.283); z = rng.uniform(-.25, .25) * size[2]; l = rng.uniform(.10, .34)
        p = np.array([(0, 0, z), (size[0] * .36, 0, z), (size[0] * .5 + l * .5, rng.uniform(-.02, .05), z + rng.uniform(-.03, .03)), (size[0] * .5 + l, rng.uniform(-.10, .16), z + rng.uniform(-.12, .12))]) * (1 if b % 2 else -1, 1, 1)
        q = smooth_path(p, .05)
        m.tube(RUST, q @ rot.T + at, .0072, 6, grime=.2)
    return pts


# Biggest first: size, seed, old faces, bars
HEAP = [((.92, .17, .66), 3, 2, 3), ((.70, .17, .60), 5, 2, 2), ((.60, .17, .44), 8, 2, 2), ((.46, .38, .40), 11, 0, 0), ((.46, .17, .40), 12, 2, 1), ((.40, .30, .34), 14, 0, 0), ((.42, .13, .34), 17, 2, 1)] + \
       [((.18 + .022 * (k * 5 % 9), .09 + .012 * (k * 7 % 6), .16 + .02 * (k * 3 % 7)), 30 + k, (2, 0, 1)[k % 3], 0) for k in range(17)]


def lumps():
    return [chunk(Mesh(), s, seed, "a", "b", flat) for s, seed, flat, _ in HEAP]


def settled(name):
    return np.load(HERE / "settled.npz")[name]


def mound(m, mat, r, h, seed, at=(0, 0), squash=1.0, n=22, k=96, ragged=.22):
    """Grit and dust that came down with it: a low heap that thins out to nothing."""
    a = np.linspace(0, 2 * math.pi, k + 1)
    q = np.linspace(0, 1, n) ** .85
    A, Q = np.meshgrid(a, q, indexing="ij")
    edge = r * (1 + ragged * wave(np.cos(A) * 1.3, np.sin(A) * 1.3, seed, 1.6, 3) + ragged * .24 * wave(np.cos(A) * r, np.sin(A) * r, seed + 7, .30, 3) * Q ** 6)
    X, Z = at[0] + np.cos(A) * Q * edge, at[1] + np.sin(A) * Q * edge * squash
    top = h * np.clip(1 - Q ** 1.25, 0, 1) ** 1.25
    Y = top * (1 + .25 * wave(X, Z, seed + 2, .5, 3)) + .010 * wave(X, Z, seed + 3, .09, 2) * np.clip((1 - Q) * 5, 0, 1) + .004 - .008 * (Q > .985)
    P = np.stack([X, Y, Z], -1); P[-1] = P[0]
    v = P.reshape(-1, 3); c = (np.arange(k)[:, None] * n + np.arange(n - 1)).ravel()
    i = np.vstack([np.stack([c, c + 1, c + n + 1], 1), np.stack([c, c + n + 1, c + n], 1)])
    f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]]); i = i[np.linalg.norm(f, axis=1) > 1e-9]
    nn = normals(v, i, np.tile((0, 1., 0), (len(v), 1)))
    if (np.cross(v[i[0, 1]] - v[i[0, 0]], v[i[0, 2]] - v[i[0, 0]]))[1] < 0:
        i = i[:, ::-1]
    m.add(mat, v, nn, i, 0, .35 * Q.ravel())
    return lambda x, z: h * np.clip(1 - np.clip(np.hypot(x - at[0], (z - at[1]) / squash) / r, 0, 1) ** 1.25, 0, 1) ** 1.25


def crumbs(m, mats, count, r, seed, height=None, size=(.012, .05)):
    """Small stuff round about, each with a few faces."""
    rng = np.random.default_rng(seed)
    for k in range(count):
        a, d = rng.uniform(0, 6.283), r * rng.uniform(.15, 1) ** .7
        x, z, s = d * math.cos(a), d * math.sin(a), rng.uniform(*size) * (1.3 - .6 * d / r)
        v = rng.normal(size=(7, 3)); v = v / np.linalg.norm(v, axis=1, keepdims=True) * s * rng.uniform(.6, 1.2, (7, 1)) * (1, .7, 1)
        hull = ConvexHull(v); i = hull.simplices
        w = v[i]; f = np.cross(w[:, 1] - w[:, 0], w[:, 2] - w[:, 0]); f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
        out = (f * w.mean(1)).sum(1) < 0
        w[out] = w[out][:, ::-1]; f[out] = -f[out]
        y = (height(x, z) if height else 0) - v[:, 1].min() * .8
        m.add(mats[k % len(mats)], (w + (x, y, z)).reshape(-1, 3), np.repeat(f, 3, 0), np.arange(len(w) * 3).reshape(-1, 3), .3, .2)


if __name__ == "__main__":
    # broken.py lumps <out.npz>: what settle.py lets fall. broken.py join <npz>...: what came to rest, into settled.npz
    if sys.argv[1] == "lumps":
        np.savez(sys.argv[2], **{f"lump{k}": v for k, v in enumerate(lumps())})
    else:
        np.savez_compressed(HERE / "settled.npz", **{k: z[k].astype(np.float32) for z in map(np.load, sys.argv[2:]) for k in z.files})
