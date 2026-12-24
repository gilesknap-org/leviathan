"""Low handmade rooms, for places the 4 m station grid is too big for: boarded floors, panelled walls, beams."""
import math

import numpy as np

from solids import Mesh, euler, yaw_matrix

RNG = np.random.default_rng(41)
OWN = "../../levels/kettle/materials/"   # see materials.gd
CLEAN = {"paint_cream": OWN + "cream", "paint_green": OWN + "green", "paint_red": OWN + "red", "paint_blue": OWN + "blue", "tile_white": OWN + "tile"}


def _solid_rects(a, b, y0, y1, holes):
    """The wall from a to b less its holes (u0, u1, v0, v1), as rectangles."""
    cuts = sorted({a, b, *[u for h in holes for u in h[:2] if a < u < b]})
    for u0, u1 in zip(cuts, cuts[1:]):
        mid = (u0 + u1) / 2
        spans = [(y0, y1)]
        for h in holes:
            if h[0] < mid < h[1]:
                spans = [p for lo, hi in spans for p in ((lo, min(hi, h[2])), (max(lo, h[3]), hi)) if p[1] - p[0] > 0.005]
        for lo, hi in spans:
            yield u0, u1, lo, hi


def wall(m, axis, at, a, b, y0, y1, inward, holes=(), lower="paint_green", upper="paint_cream", dado=1.05, thick=0.05, rail="wood", battens=0.55, grime=0.35, frame="wood_dark"):
    """One face of a wall. axis: the way it runs, "x" or "z". inward: +1 or -1, the side the room is on."""
    def put(mat, u0, u1, v0, v1, d0, d1, **kw):
        n0, n1 = sorted((at + inward * d0, at + inward * d1))
        lo, hi = ((u0, v0, n0), (u1, v1, n1)) if axis == "x" else ((n0, v0, u0), (n1, v1, u1))
        m.span(mat, lo, hi, **kw)
    lower, upper = CLEAN.get(lower, lower), CLEAN.get(upper, upper)
    top = y0 + dado
    for u0, u1, lo, hi in _solid_rects(a, b, y0, y1, holes):
        if lower and lo < top:
            put(lower, u0, u1, lo, min(hi, top), -thick, 0, grime=grime, bevel=0.004)
            if rail and hi >= top:
                put(rail, u0, u1, top - 0.02, top + 0.05, 0, 0.035, bevel=0.01)
            if lo <= y0 + 0.01:
                put(frame or "wood_dark", u0, u1, y0, y0 + 0.13, 0, 0.022, bevel=0.006, grime=0.5)
            if battens and hi >= top:
                n = max(1, round((u1 - u0) / battens))
                for i in range(n + 1):
                    u = u0 + (u1 - u0) * i / n
                    put(lower, max(u - 0.025, u0), min(u + 0.025, u1), max(lo, y0 + 0.13), top - 0.02, 0, 0.014, bevel=0.005, grime=grime)
        if not lower or hi > top:
            put(upper, u0, u1, max(lo, top) if lower else lo, hi, -thick, 0, grime=grime * 0.7, bevel=0.004)
    for u0, u1, v0, v1 in holes:
        if frame and v1 < y1 - 0.05:
            put(frame, u0 - 0.09, u1 + 0.09, v1, v1 + 0.1, -thick, 0.03, bevel=0.01)
        if frame:
            for u, s in ((u0, -1), (u1, 1)):
                put(frame, min(u, u + s * 0.09), max(u, u + s * 0.09), v0, min(v1, y1), -thick, 0.03, bevel=0.01)


def boards(m, x0, z0, x1, z1, y, along="x", width=0.185, mats=("wood_dark", "wood_dark", "wood"), thick=0.03):
    """Old floorboards, no two quite level."""
    a0, a1, c0, c1 = (x0, x1, z0, z1) if along == "x" else (z0, z1, x0, x1)
    n = max(1, round((c1 - c0) / width)); w = (c1 - c0) / n
    for i in range(n):
        u = a0
        while u < a1 - 0.01:
            l = min(RNG.uniform(1.8, 3.6), a1 - u)
            if a1 - u - l < 0.5:
                l = a1 - u
            c, d = c0 + i * w, RNG.uniform(0, 0.004)
            lo, hi = (u + 0.0015, y - thick, c + 0.002), (u + l - 0.0015, y - d, c + w - 0.002)
            if along == "z":
                lo, hi = (lo[2], lo[1], lo[0]), (hi[2], hi[1], hi[0])
            m.span(str(RNG.choice(mats)), lo, hi, bevel=0.004, grime=RNG.uniform(0.15, 0.5))
            u += l


def checker(m, x0, z0, x1, z1, y, size=0.5, a="lino_cream", b="lino_dark"):
    nx, nz = max(1, round((x1 - x0) / size)), max(1, round((z1 - z0) / size))
    sx, sz = (x1 - x0) / nx, (z1 - z0) / nz
    for i in range(nx):
        for k in range(nz):
            m.span(a if (i + k) % 2 else b, (x0 + i * sx, y - 0.02, z0 + k * sz), (x0 + (i + 1) * sx, y, z0 + (k + 1) * sz), bevel=0.0015, grime=RNG.uniform(0.2, 0.5))


def ceiling(m, x0, z0, x1, z1, y, beams=(), along="z", mat="paint_cream", size=(0.2, 0.2), board=0.32):
    """Boarded and painted, with timber beams at the given places across it."""
    n = max(1, round((x1 - x0) / board)); w = (x1 - x0) / n
    for i in range(n):
        m.span(CLEAN.get(mat, mat), (x0 + i * w + 0.002, y, z0), (x0 + (i + 1) * w - 0.002, y + 0.04, z1), bevel=0.006, grime=RNG.uniform(0.35, 0.65))
    for at in beams:
        if along == "z":
            m.span("wood_dark", (at - size[0] / 2, y - size[1], z0), (at + size[0] / 2, y + 0.01, z1), bevel=0.018, grime=0.4)
        else:
            m.span("wood_dark", (x0, y - size[1], at - size[0] / 2), (x1, y + 0.01, at + size[0] / 2), bevel=0.018, grime=0.4)


def porthole(m, x, y, z, r=0.62, half=0.82, thick=0.14, seg=40):
    """A square plate with a round window in it, in a wall running along z. The glass is separate."""
    for i in range(seg):
        a, b = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
        ring = [np.array([math.cos(t), math.sin(t)]) for t in (a, b)]
        edge = [p * half / max(abs(p[0]), abs(p[1])) for p in ring]
        poly = [ring[0] * r, edge[0], edge[1], ring[1] * r]
        v = [(x + s * thick / 2, y + p[1], z + p[0]) for s in (-1, 1) for p in poly]
        n = [(s, 0, 0) for s in (-1, 1) for _ in poly]
        m.add(OWN + "cream", v, n, [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7)], grime=0.3)
        inner = [np.array([x - thick / 2, y + ring[0][1] * r, z + ring[0][0] * r]), np.array([x + thick / 2, y + ring[0][1] * r, z + ring[0][0] * r]),
                 np.array([x + thick / 2, y + ring[1][1] * r, z + ring[1][0] * r]), np.array([x - thick / 2, y + ring[1][1] * r, z + ring[1][0] * r])]
        nn = [(0, -p[1], -p[0]) for p in (ring[0], ring[0], ring[1], ring[1])]
        m.add("brass", inner, nn, [(0, 1, 2), (0, 2, 3), (0, 2, 1), (0, 3, 2)])
    side = euler(0, 0, 90)
    m.lathe("brass", [(r - 0.01, -0.03), (r + 0.09, -0.03), (r + 0.1, 0.0), (r + 0.09, 0.03), (r - 0.01, 0.03), (r - 0.01, -0.03)], (x - thick / 2 - 0.02, y, z), side, seg=48)
    for i in range(10):
        t = 2 * math.pi * (i + 0.5) / 10
        m.lathe("brass", [(0.0, 0.0), (0.02, 0.0), (0.02, 0.014), (0.0, 0.024)], (x - thick / 2 - 0.05, y + math.sin(t) * (r + 0.05), z + math.cos(t) * (r + 0.05)), side, seg=6)


__all__ = ["wall", "boards", "checker", "ceiling", "porthole", "Mesh", "euler", "yaw_matrix", "RNG"]
