"""Mesh helpers for the seaside. Everything is built in level space from solids.Mesh and collected in a Bag."""
import math

import numpy as np

from palette import M
from solids import Mesh, euler, icosphere, look_basis, normals, yaw_matrix


class Bag:
    """Named meshes. The part of a name before "__" is the surface underfoot; heights.gd sorts the collision by it."""
    def __init__(self, L):
        self.L, self.meshes = L, {}

    def __call__(self, name, surface="wood", solid=True, far=0.0):
        key = f"{surface if solid else 'air'}__{name}"
        if key not in self.meshes:
            self.meshes[key] = (Mesh(), solid, far)
        return self.meshes[key][0]

    def done(self):
        for name, (m, solid, far) in self.meshes.items():
            if m.parts:
                self.L.mesh(m, solid=solid, name=name, far=far)
        for (i, k), m in RAILS.items():
            self.L.mesh(m, solid=False, name=f"air__rails_{i}_{k}".replace("-", "m"), far=70)
        for a, b, h in SPANS:
            self.L.slope(a + (0, h, 0), b + (0, h, 0), 0.08, h, surface="metal")
        RAILS.clear(); SPANS.clear()

    def near(self, x, z, far=55.0):
        """Small things that nobody bumps into, one mesh per 16 m square so that they can be dropped with distance."""
        return self(f"bits_{int(x // 16)}_{int(z // 16)}".replace("-", "m"), solid=False, far=far)

    def block(self, lo, hi, surface="wood"):
        """Unseen collision, for models that are placed as scenes."""
        lo, hi = np.array(lo, float), np.array(hi, float)
        self.L.ramps.append(dict(basis=np.eye(3), pos=(lo + hi) / 2, size=hi - lo, surface=surface))


def box(m, mat, lo, hi, bevel=0.02, **kw):
    return m.span(M(mat), lo, hi, bevel=bevel, **kw)


def rod(m, mat, a, b, r, seg=10):
    return m.rod(M(mat), a, b, r, seg, wear=0)


def ball(m, mat, r, pos, squash=(1, 1, 1), detail=2):
    v, idx = icosphere(detail)
    s = np.asarray(squash, float); n = v / s; n /= np.linalg.norm(n, axis=1, keepdims=True)
    return m.add(M(mat), v * r * s + np.asarray(pos, float), n, idx)


def quad(m, mat, pts, normal=None, both=False, **kw):
    p = [np.asarray(q, float) for q in pts]
    n = np.cross(p[1] - p[0], p[2] - p[0]); n /= max(np.linalg.norm(n), 1e-9)
    idx = [(0, 1, 2), (0, 2, 3)][:len(p) - 2]
    if normal is not None and n @ np.asarray(normal, float) < 0:
        n, idx = -n, [(a, c, b) for a, b, c in idx]
    m.add(M(mat), p, [n] * len(p), idx, **kw)
    if both:
        m.add(M(mat), p, [-n] * len(p), [(a, c, b) for a, b, c in idx], **kw)


def grid(m, mat, xs, zs, height, holes=None):
    """Ground from height(x, z). holes(x, z) -> True leaves a cell out."""
    X, Z = np.meshgrid(xs, zs, indexing="ij"); Y = height(X, Z)
    v = np.stack([X, Y, Z], -1).reshape(-1, 3); n_z = len(zs); idx = []
    for i in range(len(xs) - 1):
        for k in range(n_z - 1):
            if holes is not None and holes((xs[i] + xs[i + 1]) / 2, (zs[k] + zs[k + 1]) / 2):
                continue
            a = i * n_z + k; idx += [(a, a + 1, a + n_z + 1), (a, a + n_z + 1, a + n_z)]
    if idx:
        m.add(M(mat), v, normals(v, np.array(idx), np.tile([0, 1.0, 0], (len(v), 1))), idx)


def wall(m, mat, a, b, y0, y1, thick=0.25, holes=(), trim=None, **kw):
    """Upright wall from a to b (x, z) with rectangular holes (from, to, bottom, top) measured along it."""
    a, b = np.asarray(a, float), np.asarray(b, float); d = b - a; long = np.linalg.norm(d); d /= long
    rot = yaw_matrix(-math.degrees(math.atan2(d[1], d[0])))
    def bit(s0, s1, h0, h1, mat=mat, t=thick, grow=0.0):
        if s1 - s0 < 0.01 or h1 - h0 < 0.01:
            return
        c = a + d * (s0 + s1) / 2
        m.box(M(mat), (s1 - s0, h1 - h0, t + grow), (c[0], (h0 + h1) / 2, c[1]), rot, bevel=0.015, **kw)
    at = 0.0
    for s0, s1, h0, h1 in sorted(holes):
        bit(at, s0, y0, y1); bit(s0, s1, y0, y0 + h0); bit(s0, s1, y0 + h1, y1); at = s1
        if trim:
            w = 0.12
            bit(s0 - w, s0, y0 + h0, y0 + h1 + w, trim, thick, 0.1); bit(s1, s1 + w, y0 + h0, y0 + h1 + w, trim, thick, 0.1); bit(s0, s1, y0 + h1, y0 + h1 + w, trim, thick, 0.1)
            if h0 > 0.3:
                bit(s0 - w, s1 + w, y0 + h0 - 0.1, y0 + h0, trim, thick, 0.25)
    bit(at, long, y0, y1)


def awning(m, x0, x1, z, y, out=1.7, drop=0.75, a="coral", b="white", stripe=0.42, side=1):
    """Striped canvas on a frame over a front that faces side * +z."""
    n = max(2, round((x1 - x0) / stripe)); w = (x1 - x0) / n
    for i in range(n):
        c = a if i % 2 == 0 else b; p, q = x0 + i * w, x0 + (i + 1) * w; zz = z + side * out
        quad(m, c, [(p, y, z), (q, y, z), (q, y - drop, zz), (p, y - drop, zz)], (0, 1, 0.3 * side), both=True)
        mid = (p + q) / 2; low = y - drop - 0.3
        quad(m, c, [(p, y - drop, zz), (q, y - drop, zz), (q, low + 0.08, zz), (mid, low, zz)], (0, 0, side), both=True); quad(m, c, [(p, y - drop, zz), (mid, low, zz), (p, low + 0.08, zz)], (0, 0, side), both=True)
    for x in (x0, x1):
        rod(m, "white", (x, y - 0.95, z), (x, y - drop, z + side * out), 0.02, 6)


def bulbs(m, path, step=0.45, r=0.055, mat="bulb", sag=0.0):
    """Lamps along a line of points."""
    p = np.asarray(path, float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    v, idx = icosphere(1)
    for s in np.linspace(0, d[-1], max(2, int(d[-1] / step) + 1)):
        q = np.array([np.interp(s, d, p[:, k]) for k in range(3)]); u = s / d[-1]; q[1] -= sag * 4 * u * (1 - u)
        m.add(M(mat), v * r + q, v, idx)


def string(m, a, b, sag=0.8, step=0.6, colours=("coral", "butter", "mint", "sky", "pink"), kind="flags", size=0.26):
    """Bunting or fairy lights hung from a to b."""
    a, b = np.asarray(a, float), np.asarray(b, float); long = np.linalg.norm(b - a); n = max(4, int(long / step))
    at = lambda u: a + (b - a) * u - np.array([0, sag * 4 * u * (1 - u), 0])
    m.tube(M("white"), [at(u) for u in np.linspace(0, 1, max(8, n // 2))], 0.012, 4)
    side = np.cross((b - a) / long, (0, 1.0, 0)); side /= np.linalg.norm(side)
    for i in range(n):
        q = at((i + 0.5) / n)
        if kind == "flags":
            along = (b - a) / long * size * 0.5
            quad(m, colours[i % len(colours)], [q - along, q + along, q + (0, -size * 1.3, 0)], side, both=True)
        else:
            v, idx = icosphere(1); m.add(M(["bulb", "neon_pink", "neon_blue", "neon_yellow", "neon_green"][i % 5] if kind == "party" else "bulb"), v * 0.07 + q - (0, 0.09, 0), v, idx)


RAILS = {}        # (column, row) of 24 m squares -> mesh, emptied by Bag.done
SPANS = []


def rail(m, pts, mat="white", h=1.0, post=1.6, top="mint"):
    """Seaside railing with ball finials. Drawn per 24 m square; what you bump into is one thin box per span."""
    p = np.asarray(pts, float)
    for a, b in zip(p, p[1:]):
        mid = (a + b) / 2; r = RAILS.setdefault((int(mid[0] // 24), int(mid[2] // 24)), Mesh())
        n = max(1, round(np.linalg.norm(b - a) / post))
        for i in range(n + 1):
            q = a + (b - a) * i / n
            r.cyl(M(mat), 0.045, h, q, seg=6); ball(r, "butter", 0.075, q + (0, h + 0.05, 0), detail=1)
        for y in (h * 0.92, h * 0.5, h * 0.16):
            rod(r, top if y > h * 0.8 else mat, a + (0, y, 0), b + (0, y, 0), 0.028, 5)
        SPANS.append((a, b, h))


def steps(m, mat, lo, hi, up, n=None):
    """Flight of steps filling the box from lo to hi. up: "n s e w", the way it climbs."""
    lo, hi = np.array(lo, float), np.array(hi, float); rise = hi[1] - lo[1]; n = n or max(2, round(rise / 0.17))
    axis = 2 if up in "ns" else 0
    for i in range(n):
        a, b = lo.copy(), hi.copy(); span = (hi[axis] - lo[axis]) / n
        if up in "se":
            a[axis] = lo[axis] + i * span
        else:
            b[axis] = hi[axis] - i * span
        a[1] = lo[1] + (i - 1 if i else 0) * rise / n; b[1] = lo[1] + (i + 1) * rise / n
        box(m, mat, a, b, 0.012)


def cone(m, mat, r, h, pos, seg=16, r1=0.0):
    return m.lathe(M(mat), [(0, 0), (r, 0), (r1, h)] + ([(0, h)] if r1 else []), pos, seg=seg, wear=0)


def drum(m, mats, r, y0, y1, pos, seg=24, r1=None):
    """Round wall in vertical stripes of the given materials."""
    r1 = r if r1 is None else r1; x, _, z = pos
    for i in range(seg):
        a, b = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
        p = [(x + r * math.cos(a), y0, z + r * math.sin(a)), (x + r * math.cos(b), y0, z + r * math.sin(b)), (x + r1 * math.cos(b), y1, z + r1 * math.sin(b)), (x + r1 * math.cos(a), y1, z + r1 * math.sin(a))]
        quad(m, mats[i % len(mats)], p, (math.cos((a + b) / 2), 0.01, math.sin((a + b) / 2)))


def lamp_post(m, x, z, y=0.0, h=3.6, a="mint", b="white"):
    m.lathe(M(a), [(0, 0), (0.2, 0), (0.2, 0.12), (0.12, 0.2), (0.09, 0.6), (0.055, 0.7), (0.045, h), (0, h)], (x, y, z), seg=10, wear=0.2)
    for s in (-1, 1):
        m.tube(M(b), [(x, y + h - 0.3, z), (x + 0.35 * s, y + h - 0.05, z), (x + 0.55 * s, y + h - 0.25, z)], 0.025, 6); ball(m, "bulb", 0.16, (x + 0.55 * s, y + h - 0.42, z), detail=2)
    ball(m, "bulb", 0.19, (x, y + h + 0.17, z), detail=2)
