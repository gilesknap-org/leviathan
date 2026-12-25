"""Shapes and helpers for the Engine, in level space unless stated. The heart's axis is the origin; angles phi in degrees:
0 is south (+Z, the balcony), 90 east (the rig), 180 north, -90 west."""
import math

import numpy as np

from solids import Mesh, euler, fillet, look_basis, smooth_path, yaw_matrix

MAT = "../../levels/l5_engine/materials/"


def at(phi, r, y=0.0):
    a = math.radians(phi)
    return np.array([r * math.sin(a), y, r * math.cos(a)])


def solid(L, pair, name="", far=0.0):
    """Draw one mesh and collide with a plainer one, which the level hides."""
    drawn, plain = pair
    L.mesh(drawn, solid=False, name=name, far=far)
    L.mesh(plain, solid=True, name="Solid_" + name, far=0.01)


def face(m, mat, v, n, **kw):
    """One quad, wound to suit its normal."""
    v = [np.asarray(q, float) for q in v]
    n = np.asarray(n, float); n = n / np.linalg.norm(n)
    idx = [(0, 1, 2), (0, 2, 3)] if np.cross(v[1] - v[0], v[2] - v[0]) @ n > 0 else [(0, 2, 1), (0, 3, 2)]
    m.add(mat, v, [n] * 4, idx, **kw)


def no_crumbs(m, least=60):
    """A sculpted mesh without the little islands that came loose from it: fewer triangles than that."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    for lots in m.parts.values():
        for k, (v, n, c, uv, idx) in enumerate(lots):
            same = np.unique(np.round(v, 3), axis=0, return_inverse=True)[1].reshape(-1); t = same[idx]; g = coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), shape=(same.max() + 1,) * 2)
            part = connected_components(g, directed=False)[1][t[:, 0]]; lots[k] = (v, n, c, uv, idx[np.bincount(part)[part] >= least])
    return m


def both(m, mat, v, n):
    face(m, mat, v, n); face(m, mat, v, -np.asarray(n, float))


def slab(m, mat, v, n, thick):
    """Collision: a quad with a body below it."""
    low = [np.asarray(q, float) - (0, thick, 0) for q in v]
    face(m, mat, v, n); face(m, mat, low, -np.asarray(n, float))
    c = sum(np.asarray(q, float) for q in v) / 4
    for a in range(4):
        b = (a + 1) % 4; e = (np.asarray(v[a], float) + v[b]) / 2 - c
        face(m, mat, [v[a], v[b], low[b], low[a]], e * (1, 0, 1))


def rail_run(m, pts, h=1.05, mat="paint_yellow", post=2.0, kick=True):
    """Handrail along points on the walking surface."""
    p = np.asarray(pts, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for s in np.linspace(0, d[-1], max(2, int(d[-1] / post) + 1)):
        q = np.array([np.interp(s, d, p[:, k]) for k in range(3)])
        m.beam(mat, q - (0, 0.1, 0), q + (0, h, 0), (0.05, 0.05), grime=0.3)
    for y, r in ((h, 0.028), (h * 0.55, 0.02)):
        m.tube(mat, p + (0, y, 0), r, 8, wear=0.5, grime=0.2)
    if kick:
        for a, b in zip(p, p[1:]):
            m.beam("steel_dark", a + (0, 0.07, 0), b + (0, 0.07, 0), (0.02, 0.14))
    return m


def walkway(pts, width=1.6, rails="lr", plank=False, gaps=(), brackets=None, thick=0.09):
    """Deck along a path of points on its surface. rails: which sides, looking along the path. gaps: (from, to) metres left open on both rails.
    Returns (drawn mesh, plain mesh for collision)."""
    p = smooth_path(pts, 0.9) if len(pts) > 2 else smooth_path(pts, 1.0)
    t = np.gradient(p, axis=0) * (1, 0, 1); t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.stack([-t[:, 2], np.zeros(len(t)), t[:, 0]], 1)          # right hand
    l, r = p - side * width / 2, p + side * width / 2
    m, c = Mesh(), Mesh()
    rng = np.random.default_rng(int(abs(p[0][0] * 7 + p[0][2])) + 1)
    for j in range(len(p) - 1):
        v = [l[j], r[j], r[j + 1], l[j + 1]]
        n = np.cross(v[1] - v[0], v[3] - v[0]); n = n / np.linalg.norm(n); n = n if n[1] > 0 else -n
        slab(c, "steel", v, n, 0.14)
        if plank:
            steps = max(2, int(np.linalg.norm(p[j + 1] - p[j]) / 0.26))
            for k in range(steps):
                f = (k + 0.5) / steps; a = l[j] + (l[j + 1] - l[j]) * f; b = r[j] + (r[j + 1] - r[j]) * f
                if rng.random() < 0.05:
                    continue
                a = a - side[j] * rng.uniform(0, 0.12); b = b + side[j] * rng.uniform(0, 0.12)
                m.beam(["wood_wet", "wood", "wood_dark"][rng.integers(3)], a - (0, 0.03, 0), b - (0, 0.03, 0), (0.05, 0.22), up=t[j], grime=0.35)          # flat, not on edge: up is the way along
        else:
            uv = lambda q: ((q @ side[j]) * 4, (q @ t[j]) * 4)
            face(m, "grate", v, n, uv=[uv(q) for q in v])
            face(m, "grate", [q - (0, 0.035, 0) for q in v], -n, uv=[uv(q) for q in v])
            m.beam("steel_dark", l[j] - (0, 0.05, 0), r[j] - (0, 0.05, 0), (0.06, 0.1))
    for e in (l, r):
        for a, b in zip(e, e[1:]):
            m.beam("wood_dark" if plank else "steel_dark", a - (0, 0.1, 0), b - (0, 0.1, 0), (0.07, 0.16), grime=0.3)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for name, e in (("l", l), ("r", r)):
        if name not in rails:
            continue
        run = []
        for j in range(len(e)):
            shut = not any(g0 <= d[j] <= g1 for g0, g1 in gaps)
            if shut:
                run.append(e[j])
            if (not shut or j == len(e) - 1) and len(run) > 1:
                rail_run(m, run, mat="wood" if plank else "paint_yellow", kick=not plank)
                for a, b in zip(run, run[1:]):
                    both(c, "steel", [a, b, b + (0, 1.0, 0), a + (0, 1.0, 0)], side[j])
            if not shut:
                run = []
    if brackets:
        for j in range(1, len(p) - 1, 3):
            m.beam("rust", p[j] - (0, 0.15, 0), brackets(p[j]), (0.12, 0.16), grime=0.5)
    return m, c


def steps(a, b, width=1.6, rails="lr", rise=0.2, lip=0.35):
    """Straight steel stair from a (foot) to b (head). Collision is a ramp. lip: a flat bit at the head that runs in under the deck it serves."""
    a, b = np.array(a, float), np.array(b, float)
    m, c = Mesh(), Mesh()
    n = max(2, int(round(abs(b[1] - a[1]) / rise)))
    f = (b - a) * (1, 0, 1); f /= np.linalg.norm(f); s = np.array([-f[2], 0, f[0]])
    rot = look_basis((0, 1, 0), f)
    yaw = math.degrees(math.atan2(-f[0], -f[2]))
    for i in range(n):
        q = a + (b - a) * (i + 0.5) / n; q[1] = a[1] + (b[1] - a[1]) * (i + 1) / n
        m.box("floor_plate", (width, 0.05, 0.30), q - (0, 0.025, 0), yaw, bevel=0.008)
    for e in (-1, 1):
        o = s * e * width / 2
        m.beam("paint_yellow", a + o, b + o, (0.05, 0.28), up=s, grime=0.4)
        if ("l" if e < 0 else "r") in rails:
            g = a + (b - a) * min(1.1 / np.linalg.norm(b - a), 0.35)          # not from the first step: nobody hooks a hip on it coming round the foot
            rail_run(m, [g + o, b + o], kick=False)
            both(c, "steel", [g + o, b + o, b + o + (0, 1, 0), g + o + (0, 1, 0)], s)
    o = s * width / 2
    foot = a - f * 0.05
    v = [foot - o, foot + o, b + o, b - o]; up = np.cross(v[1] - v[0], v[3] - v[0]); up = up / np.linalg.norm(up) * np.sign(up[1])
    slab(c, "steel", v, up, 0.15)
    if lip:
        h = b - (0, 0.012, 0)
        for mm in (m, c):
            slab(mm, "grate" if mm is m else "steel", [h - o, h + o, h + o + f * lip, h - o + f * lip], (0, 1, 0), 0.06)
    return m, c


def pipe_run(pts, r=0.14, mat="paint_red", bend=0.5, flange=3.0):
    p = fillet(pts, bend); m = Mesh(); m.tube(mat, p, r, 14, wear=0.25, grime=0.3)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    t = np.gradient(p, axis=0)
    for s in np.arange(flange * 0.6, d[-1], flange):
        q = np.array([np.interp(s, d, p[:, k]) for k in range(3)]); j = min(int(np.searchsorted(d, s)), len(t) - 1)
        m.lathe("steel_dark", [(r, -0.05), (r + 0.06, -0.05), (r + 0.06, 0.05), (r, 0.05)], q, look_basis(t[j]), 14)
    return m


def cable(a, b, sag=0.6, r=0.022, mat="rubber", n=9):
    a, b = np.array(a, float), np.array(b, float); u = np.linspace(0, 1, n)[:, None]
    return Mesh().tube(mat, a + (b - a) * u - np.array([0, 1, 0]) * sag * 4 * u * (1 - u), r, 6, cap=False)


def bars(a, b, h, y, spacing=0.22, r=0.03, mat="rust"):
    """Upright grating from a to b (x, z)."""
    a, b = np.array(a, float), np.array(b, float); m = Mesh(); n = int(np.linalg.norm(b - a) / spacing)
    for i in range(n + 1):
        q = a + (b - a) * i / n; m.rod(mat, (q[0], y, q[1]), (q[0], y + h, q[1]), r, 8, grime=0.3)
    for k in (0.05, 0.36, 0.68, 0.98):
        m.beam(mat, (a[0], y + h * k, a[1]), (b[0], y + h * k, b[1]), (0.06, 0.1), grime=0.3)
    return m


def arc(p0, p1, r, y0, y1=None, step=5):
    """Points along the wall from angle p0 to p1."""
    y1 = y0 if y1 is None else y1; n = max(2, int(abs(p1 - p0) / step) + 1)
    r0, r1 = r if hasattr(r, "__len__") else (r, r)
    return [at(p0 + (p1 - p0) * t, r0 + (r1 - r0) * t, y0 + (y1 - y0) * t) for t in np.linspace(0, 1, n)]


def plate(corners, y, mat="floor_plate", thick=0.22, hole=None, rails=(), frame=True):
    """Flat steel deck over a convex outline of (x, z), anticlockwise or not. hole: (x, z, r) left open. rails: edge numbers that get a handrail."""
    m, c = Mesh(), Mesh(); q = [np.array([x, y, z], float) for x, z in corners]; n = len(q); mid = sum(q) / n
    tris = []
    if hole is None:
        tris = [(mid, q[i], q[(i + 1) % n]) for i in range(n)]
    else:
        hx, hz, hr = hole; k = 40; o = np.array([hx, y, hz])
        ang = sorted(set([2 * math.pi * i / k for i in range(k)] + [math.atan2(p[2] - hz, p[0] - hx) % (2 * math.pi) for p in q]))
        def out(a):
            d = np.array([math.cos(a), 0, math.sin(a)]); best = 1e9
            for i in range(n):
                p, e = q[i] - o, q[(i + 1) % n] - q[i]; den = d[0] * e[2] - d[2] * e[0]
                if abs(den) > 1e-9:
                    t = (p[0] * e[2] - p[2] * e[0]) / den; s = (p[0] * d[2] - p[2] * d[0]) / den
                    if t > 0 and -1e-6 <= s <= 1 + 1e-6: best = min(best, t)
            return o + d * best
        for a, b in zip(ang, ang[1:] + [ang[0] + 2 * math.pi]):
            i0, i1 = o + hr * np.array([math.cos(a), 0, math.sin(a)]), o + hr * np.array([math.cos(b), 0, math.sin(b)])
            tris += [(i0, out(a), out(b)), (i0, out(b), i1)]
            face(m, "paint_stripe", [i0, i1, i1 - (0, thick, 0), i0 - (0, thick, 0)], o - (i0 + i1) / 2)
            face(c, "steel", [i0, i1, i1 - (0, thick, 0), i0 - (0, thick, 0)], o - (i0 + i1) / 2)
    for t in tris:
        v = np.array(t); nn = np.cross(v[1] - v[0], v[2] - v[0]); v = v if nn[1] > 0 else v[::-1]
        uv = v[:, [0, 2]] * (4 if mat == "grate" else 0.5)
        for mm, mt in ((m, mat), (c, "steel")):
            mm.add(mt, v, [(0, 1, 0)] * 3, [(0, 1, 2)], uv=uv, grime=0.35, wear=0.2)
            mm.add("steel_dark" if mm is m and mat != "grate" else mt, v[::-1] - (0, thick if mat != "grate" else 0.05, 0), [(0, -1, 0)] * 3, [(0, 1, 2)], uv=uv[::-1])
    for i in range(n):
        a, b = q[i], q[(i + 1) % n]
        if frame:
            m.beam("steel_dark", a - (0, 0.14, 0), b - (0, 0.14, 0), (0.12, 0.28), grime=0.3)
        o = np.cross(b - a, (0, 1, 0)); o = o if o @ (a - mid) > 0 else -o; face(c, "steel", [a, b, b - (0, thick, 0), a - (0, thick, 0)], o)
        if i in rails:
            rail_run(m, [a, b]); both(c, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], o)
    # Joists
    lo, hi = np.min(q, 0), np.max(q, 0)
    if frame:
        for s in np.arange(lo[0] + 1.0, hi[0], 2.0):
            zs = []
            for i in range(n):
                a, b = q[i], q[(i + 1) % n]
                if (a[0] - s) * (b[0] - s) < 0: zs.append(a[2] + (b[2] - a[2]) * (s - a[0]) / (b[0] - a[0]))
            if len(zs) == 2 and (hole is None or abs(s - hole[0]) > hole[2]):
                m.beam("steel_dark", (s, y - 0.24, min(zs)), (s, y - 0.24, max(zs)), (0.1, 0.24), grime=0.3)
    return m, c


def truss(m, a, b, w=1.2, bays=None, mat="paint_yellow", t=0.12):
    """Square lattice column or boom between two points."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; l = np.linalg.norm(d); d /= l
    s = np.cross(d, (0, 1, 0) if abs(d[1]) < 0.9 else (1, 0, 0)); s /= np.linalg.norm(s); u = np.cross(s, d)
    k = [(s * i + u * j) * w / 2 for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]; n = bays or max(1, round(l / (w * 1.4)))
    for e in k:
        m.beam(mat, a + e, b + e, (t, t), grime=0.45, wear=0.5)
    for i in range(n):
        p, q = a + d * l * i / n, a + d * l * (i + 1) / n
        for j in range(4):
            e, f = k[j], k[(j + 1) % 4]
            m.beam(mat, p + e, q + f, (t * 0.55, t * 0.55), grime=0.45); m.beam(mat, q + e, q + f, (t * 0.6, t * 0.6), grime=0.45)
    return m
