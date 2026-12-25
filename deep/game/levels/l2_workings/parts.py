"""One-off meshes for the Workings, in level space unless stated. Angles round the Bore: phi in degrees, 0 is south
(+Z, the yard), 90 is east, -90 west, 180 north."""
import math

import numpy as np

import field
from solids import Mesh, euler, fillet, look_basis, normals, smooth_path, yaw_matrix

TOP, FLOOR = 26.0, -36.0
RIB_TOP, RIB_STEP, RIBS = 21.0, 5.5, 13


ARCH = "../../levels/l2_workings/materials/arch"


def bore_r(y):
    return 18.0 + 2.5 * (y - FLOOR) / (TOP - FLOOR)


def at(phi, r, y=0.0):
    a = math.radians(phi)
    return np.array([r * math.sin(a), y, r * math.cos(a)])


def face(m, mat, v, n, **kw):
    """One quad, wound to suit its normal."""
    v = [np.asarray(q, float) for q in v]
    n = np.asarray(n, float); n = n / np.linalg.norm(n)
    idx = [(0, 1, 2), (0, 2, 3)] if np.cross(v[1] - v[0], v[2] - v[0]) @ n > 0 else [(0, 2, 1), (0, 3, 2)]
    m.add(mat, v, [n] * 4, idx, **kw)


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


# ---- The arches -----------------------------------------------------------------------------
def rib_y(i):
    return RIB_TOP - RIB_STEP * i


def rib_size(i):
    return 1.0 - 0.042 * i


def rib_curve(i, side, n=72):
    """Centre line from the north wall round one side to its free tip. side: 1 east, -1 west."""
    u = np.linspace(0, 1, n)
    phi = 176 - 151 * u
    k = rib_size(i)
    y = rib_y(i) + 0.9 * np.sin(np.pi * np.minimum(u * 1.6, 1)) * k - 3.9 * u ** 1.7 * k
    if rib_y(i) > FLOOR:
        r = np.array([bore_r(v) for v in y]) - 0.55 * k
    else:
        r = np.full(n, min(8.1 + 0.65 * (i - 11), 8.8))        # their backs against the wall of the pit
    r = r - 1.5 * k * np.clip((u - 0.78) / 0.22, 0, 1) ** 2        # the tips lean in, clear of the wall
    return np.stack([r * np.sin(np.radians(phi)) * side, y, r * np.cos(np.radians(phi))], 1), u


def rib(i, side):
    p, u = rib_curve(i, side)
    k = rib_size(i)
    n, seg = len(p), 26
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    out = p * (1, 0, 1); out /= np.linalg.norm(out, axis=1, keepdims=True)
    up = np.cross(t, out) * (-side); up /= np.linalg.norm(up, axis=1, keepdims=True)
    up *= np.sign(up[:, 1:2])
    swell = k * (0.66 + 0.6 * np.clip(1 - u / 0.16, 0, 1) ** 1.5 + 0.12 * np.sin(np.pi * u))
    swell *= np.where(u > 0.86, np.sqrt(np.clip(1 - ((u - 0.86) / 0.145) ** 2, 0.02, 1)), 1.0)
    ang = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    c, s = np.cos(ang), np.sin(ang)
    v, seed = [], 40 + i * 2 + (side > 0)
    # Flat-backed, with a long groove low on the inner face
    for j in range(n):
        rad = 0.92 * np.sign(c) * np.abs(c) ** 0.8
        hgt = 1.12 * np.sign(s) * np.abs(s) ** 0.85
        groove = 0.20 * np.exp(-((ang - (math.pi + 0.55)) / 0.28) ** 2)
        shape = 1.0 - groove * (1 if 0.06 < u[j] < 0.9 else 0.3)
        v.append(p[j] + swell[j] * ((rad * shape)[:, None] * out[j] + (hgt * shape)[:, None] * up[j]))
    v = np.concatenate(v)
    idx = []
    for a in range(n - 1):
        for b in range(seg):
            q, w, e, z = a * seg + b, a * seg + (b + 1) % seg, (a + 1) * seg + (b + 1) % seg, (a + 1) * seg + b
            idx += [(q, w, e), (q, e, z)]
    base = len(v)
    v = np.vstack([v, p[:1], p[-1:]])
    idx += [(base, (b + 1) % seg, b) for b in range(seg)] + [(base + 1, (n - 1) * seg + b, (n - 1) * seg + (b + 1) % seg) for b in range(seg)]
    idx = np.array(idx)
    centre = np.concatenate([np.repeat(p, seg, 0), p[:1], p[-1:]])
    d = v - centre
    ln = np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-6)
    long = np.concatenate([np.repeat(np.arange(n) / n, seg), [0, 1]]) * 60
    bump = np.array([field.noise(*(q * 0.55), seed) * 0.13 + field.noise(*(q * 1.7), seed + 1) * 0.05 + field.noise(a * 0.35, b * 2.6, 0.3, seed + 2) * 0.035
        for q, a, b in zip(v, long, np.concatenate([np.tile(ang, n), [0, 0]]))]) * k
    v = v + d / ln * bump[:, None]
    f = np.cross(v[idx[:, 1]] - v[idx[:, 0]], v[idx[:, 2]] - v[idx[:, 0]])
    if (f * (v[idx[:, 0]] - centre[idx[:, 0]])).sum() < 0:
        idx = idx[:, ::-1]
    nn = normals(v, idx, d)
    wall = np.clip((d @ np.array([0, 0, 0]) * 0) + (np.linalg.norm(v * (1, 0, 1), axis=1) - np.linalg.norm(centre * (1, 0, 1), axis=1)) / k, 0, 1)
    grime = np.clip(0.25 + 0.75 * wall + 0.3 * np.array([field.noise(q[0] * 0.9, q[1] * 0.2, q[2] * 0.9, seed + 5) for q in v]), 0, 1)
    m = Mesh()
    # Rock shader masks: wetness, flesh, seam, cavity
    m.add(ARCH, v, nn, idx, wear=np.clip(grime * 0.9, 0, 1), cavity=np.clip(1 - 0.75 * wall, 0.25, 1))
    return m


def rib_top(i, side, phi, extra=0.0):
    """Point on the crest of an arch at an angle round the Bore (0 to 176, same side)."""
    p, u = rib_curve(i, side, 300)
    a = np.degrees(np.arctan2(np.abs(p[:, 0]), p[:, 2]))
    j = int(np.argmin(np.abs(a - phi)))
    return p[j] + (0, rib_size(i) * 0.83 + extra, 0)


# ---- Steelwork ------------------------------------------------------------------------------
def gantry(half=3.3, y0=FLOOR, y1=TOP + 2):
    """Four lattice legs and their bracing. Collision comes from plain boxes instead."""
    m = Mesh()
    corners = [(x, z) for x in (-half, half) for z in (-half, half)]
    ys = np.arange(y0, y1 + 0.1, 4.0)
    for x, z in corners:
        for a, b in zip(ys, ys[1:]):
            m.beam("paint_yellow" if (round((a - y0) / 4) % 4) == 0 else "rust", (x, a, z), (x, b, z), (0.26, 0.26), grime=0.4, bevel=0.03)
            m.box("steel_dark", (0.5, 0.07, 0.5), (x, a + 0.04, z), grime=0.4)
    for k, (a, b) in enumerate(zip(ys, ys[1:])):
        for s in (-1, 1):
            open_ns = a < y0 + 1 or abs(a - 0) < 0.6                  # doors at the arena floor and at the yard
            m.beam("rust", (-half, b, s * half), (half, b, s * half), (0.16, 0.2), grime=0.3)
            m.beam("rust", (s * half, b, -half), (s * half, b, half), (0.16, 0.2), grime=0.3)
            if a >= y0 + 1:
                m.beam("rust", (s * half, a, -half * (-1) ** k), (s * half, b, half * (-1) ** k), (0.09, 0.09), grime=0.3)
                if not open_ns:
                    m.beam("rust", (-half * (-1) ** k, a, s * half), (half * (-1) ** k, b, s * half), (0.09, 0.09), grime=0.3)
    # Guide rails
    for s in (-1, 1):
        m.beam("steel", (s * (half - 0.32), y0, 0), (s * (half - 0.32), y1, 0), (0.12, 0.16), wear=1)
        m.beam("steel_dark", (s * half, y0, 0), (s * half, y1, 0), (0.12, 0.2))
    # Ties to the wall, every eleven metres
    for y in (y0 + 12, y0 + 24, y0 + 53):
        for phi in (45, -45, 135, -135):
            a = np.array([half * np.sign(math.sin(math.radians(phi))), y, half * np.sign(math.cos(math.radians(phi)))])
            m.beam("rust", a, at(phi, bore_r(y) + 1.0, y + 1.5), (0.16, 0.2), grime=0.5)
            m.beam("rust", a - (0, 2.6, 0), at(phi, 11, y + 0.6), (0.09, 0.09), grime=0.5)
    return m


def dead_ropes(y1=TOP + 2):
    """What is left of the winding ropes, over the edge of the winch house's floor."""
    m = Mesh(); rng = np.random.default_rng(3)
    for j in range(5):
        x, z = rng.uniform(-2.6, 2.6, 2); d = rng.uniform(8, 20)
        top = (math.copysign(2.7, x), y1 - 0.03, z) if abs(x) > abs(z) else (x, y1 - 0.03, math.copysign(2.7, z))        # over the edge of the winch house's floor
        m.tube(["rubber", "cable_red", "cable_yellow"][j % 3], smooth_path([top, (x + 0.4, y1 - d / 2, z - 0.3), (x + 0.2, y1 - d, z)], 1.0), 0.035, 6)
    return m


def head_gear(y):
    """Winch house at the top of the gantry."""
    m = Mesh()
    m.span("floor_plate", (-4.6, y - 0.12, -4.6), (4.6, y, -2.6)); m.span("floor_plate", (-4.6, y - 0.12, 2.6), (4.6, y, 4.6))
    m.span("floor_plate", (-4.6, y - 0.12, -2.6), (-2.6, y, 2.6)); m.span("floor_plate", (2.6, y - 0.12, -2.6), (4.6, y, 2.6))
    for s in (-1, 1):
        m.lathe("rust", [(1.25, -0.12), (1.55, -0.16), (1.55, -0.08), (1.42, 0), (1.55, 0.08), (1.55, 0.16), (1.25, 0.12)], (s * 1.6, y + 2.6, 0), euler(z=90) , 32)
        for a in range(0, 180, 45):
            m.box("rust", (0.08, 2.7, 0.12), (s * 1.6, y + 2.6, 0), euler(x=a))
        for z in (-1, 1):
            m.beam("paint_yellow", (s * 1.6 + 0.35 * s, y - 0.05, z * 2.72), (s * 1.6 + 0.2 * s, y + 2.7, 0), (0.2, 0.2), grime=0.4)
    m.rod("steel", (-2.3, y + 2.6, 0), (2.3, y + 2.6, 0), 0.11)
    m.cyl("paint_green", 0.75, 2.2, (0.0, y + 0.75, 3.6), euler(z=90)); m.box("paint_green", (2.6, 0.5, 1.3), (-1.0, y + 0.25, 3.6))
    for x in (-2.15, -1.72, -1.3, -0.88, -0.46, -0.04):
        m.lathe("steel_dark", [(0.72, -0.03), (0.84, -0.03), (0.84, 0.03), (0.72, 0.03)], (x, y + 0.75, 3.6), euler(z=90), 32)
    m.rod("steel", (-0.05, y + 0.75, 3.6), (0.62, y + 0.75, 3.6), 0.09); m.lathe("rust", [(0.085, -0.1), (0.5, -0.1), (0.5, 0.1), (0.085, 0.1)], (0.5, y + 0.75, 3.6), euler(z=90), 24)
    m.box("rust", (0.5, 0.36, 0.4), (-0.4, y + 1.6, 3.6))
    return m


def rail_run(m, pts, h=1.05, mat="paint_yellow", post=2.0, kick=True):
    """Handrail along points on the walking surface."""
    p = np.asarray(pts, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for s in np.linspace(0, d[-1], max(2, math.ceil(d[-1] / post - 0.05) + 1)):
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
                m.beam(["wood_wet", "wood", "wood_dark"][rng.integers(3)], a - (0, 0.03, 0), b - (0, 0.03, 0), (0.22, 0.05), up=t[j], grime=0.35)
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
            q = brackets(p[j])
            if q is not None:
                m.beam("rust", p[j] - (0, 0.15, 0), q, (0.12, 0.16) if np.linalg.norm(q - p[j]) < 3.4 else (0.2, 0.24), grime=0.5)
    return m, c


def steps(a, b, width=1.6, rails="lr", rise=0.2):
    """Straight steel stair from a (foot) to b (head). Collision is a ramp."""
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
            rail_run(m, [a + o, b + o], kick=False)
            both(c, "steel", [a + o, b + o, b + o + (0, 1, 0), a + o + (0, 1, 0)], s)
    o = s * width / 2
    foot = a - f * 0.05
    v = [foot - o, foot + o, b + o, b - o]; up = np.cross(v[1] - v[0], v[3] - v[0]); up = up / np.linalg.norm(up) * np.sign(up[1])
    slab(c, "steel", v, up, 0.15)
    return m, c


def track(pts, gauge=0.62, sleepers=0.75, bed=0.02):
    """Narrow railway along points on the ground."""
    p = smooth_path(pts, 0.8)
    m = Mesh(); rng = np.random.default_rng(len(p))
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
    side = np.stack([-t[:, 2], np.zeros(len(t)), t[:, 0]], 1); side /= np.linalg.norm(side, axis=1, keepdims=True)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for s in np.arange(0.3, d[-1], sleepers):
        q = np.array([np.interp(s, d, p[:, k]) for k in range(3)]); j = min(int(np.searchsorted(d, s)), len(t) - 1)
        o = side[j] * (gauge / 2 + 0.22 + rng.uniform(-0.05, 0.05))
        m.beam("wood_dark", q - o + (0, bed + 0.03, 0), q + o + (0, bed + 0.03, 0), (0.17, 0.09), up=t[j], grime=0.6)
    for e in (-1, 1):
        q = p + side * e * gauge / 2 + (0, bed + 0.075, 0)
        for a, b in zip(q, q[1:]):
            m.beam("steel", a + (0, 0.03, 0), b + (0, 0.03, 0), (0.05, 0.03), wear=1); m.beam("rust", a, b, (0.022, 0.07)); m.beam("rust", a - (0, 0.03, 0), b - (0, 0.03, 0), (0.09, 0.02))
    return m


def timber_set(m, pos, yaw, w=3.0, h=2.6, r=0.13, seed=0, lagging=True, broken=False):
    """Portal of round props and a cap across a gallery. yaw: the way the gallery runs."""
    rng = np.random.default_rng(seed * 13 + 5)
    k = Mesh(); mats = ["wood", "wood_dark", "wood_wet"]
    mat = mats[rng.integers(3)]
    for s in (-1, 1):
        lean = rng.uniform(-0.05, 0.05)
        top = (s * (w / 2 - 0.12) + lean, h - 0.02, rng.uniform(-0.04, 0.04))
        if broken and s > 0:
            k.rod(mat, (s * (w / 2 - 0.05), 0, 0), (s * (w / 2 - 0.3), h * 0.42, 0.1), r, 10, grime=0.3)
            k.rod(mat, (0.3, 0.12, 0.5), (s * (w / 2 - 0.2), 0.3, -0.3), r, 10, grime=0.3)
            continue
        k.rod(mat, (s * (w / 2), -0.05, 0), top, r, 10, grime=0.35)
        k.box("wood_dark", (0.34, 0.08, 0.34), (s * (w / 2), 0.03, 0))
        # Knee brace
        k.beam(mats[rng.integers(3)], (s * (w / 2 - 0.05), h - 0.62, 0), (s * (w / 2 - 0.62), h, 0), (0.1, 0.1), grime=0.3)
    tilt = 0.32 if broken else rng.uniform(-0.03, 0.03)
    k.rod(mat, (-w / 2 - 0.15, h + 0.1 + tilt * 0.2, 0), (w / 2 + 0.15, h + 0.1 - tilt * 2, 0), r * 1.1, 10, grime=0.3)
    if lagging:
        for j in range(5):
            x = -w / 2 + 0.25 + j * (w - 0.5) / 4 + rng.uniform(-0.08, 0.08)
            k.beam(mats[rng.integers(3)], (x, h + 0.24, -rng.uniform(0.7, 1.15)), (x + rng.uniform(-.1, .1), h + 0.24 - tilt * x * 0.8, rng.uniform(0.7, 1.15)), (0.2, 0.045), up=(1, 0, 0), grime=0.45)
    m.merge(k, pos, yaw)
    return m


def props_along(pts, spacing=2.6, w=3.0, h=2.6, seed=0, broken=()):
    """Timber sets along a straight-sided path."""
    p = np.asarray(pts, float); m = Mesh(); n = 0
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for s in np.arange(spacing / 2, d[-1], spacing):
        q = np.array([np.interp(s, d, p[:, k]) for k in range(3)]); j = min(int(np.searchsorted(d, s, side="right")) - 1, len(p) - 2)
        f = p[j + 1] - p[j]
        timber_set(m, q, math.degrees(math.atan2(-f[0], -f[2])), w, h, seed=seed + n, broken=n in broken); n += 1
    return m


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


# ---- Machines -------------------------------------------------------------------------------
def drill_rig(x, y, z, yaw):
    """Tracked face drill, 5 m long, boom towards its front. The bit is a separate mesh so it can turn."""
    m = Mesh()
    for s in (-1, 1):
        m.prism("rubber", [(-1.7, 0.1), (-1.4, 0), (1.4, 0), (1.7, 0.1), (1.75, 0.45), (1.4, 0.78), (-1.4, 0.78), (-1.75, 0.45)], 0.5, (s * 0.95, 0, 0.6), 90, grime=0.7)
        for k in range(5):
            m.cyl("steel_dark", 0.25, 0.54, (s * 0.95 - 0.27, 0.36, 0.6 - 1.2 + k * 0.6), euler(z=-90), 14)
        for k in range(12):
            m.box("steel_dark", (0.54, 0.04, 0.12), (s * 0.95, 0.80, 0.6 - 1.5 + k * 0.27))
    m.span("paint_orange", (-0.95, 0.55, -0.9), (0.95, 1.25, 2.3), bevel=0.06, grime=0.35)
    m.span("steel_dark", (-0.85, 1.25, 0.2), (0.85, 1.32, 2.2)); m.span("paint_orange", (-0.8, 1.3, 1.1), (0.8, 2.05, 2.25), bevel=0.08, grime=0.35)
    for k in range(6):
        m.box("steel_dark", (1.3, 0.04, 0.05), (0, 1.45 + k * 0.09, 2.27))
    m.span("paint_stripe", (-0.97, 0.62, -0.4), (0.97, 0.8, 2.0), bevel=0.004)
    # Operator's place, left of the boom
    m.box("leather", (0.5, 0.12, 0.45), (-0.55, 1.45, 0.55)); m.box("steel_dark", (0.3, 0.12, 0.3), (-0.55, 1.36, 0.55)); m.box("leather", (0.5, 0.6, 0.1), (-0.55, 1.72, 0.8), euler(x=-8))
    for k in range(4):
        m.rod("steel", (-0.85 + k * 0.13, 1.22, -0.08), (-0.85 + k * 0.13, 1.68, -0.18), 0.012, 6); m.lathe("rubber", [(0, -0.03), (0.03, 0), (0, 0.03)], (-0.85 + k * 0.13, 1.7, -0.18), seg=8)
    for a in ((-0.92, 0.15), (-0.92, 1.05), (0.92, 0.15), (0.92, 1.05)):
        m.rod("steel_dark", (a[0], 1.25, a[1]), (a[0], 2.55, a[1]), 0.035, 8)
    m.span("steel_dark", (-1.0, 2.52, 0.05), (1.0, 2.6, 1.15), bevel=0.02)
    # Boom, slide and hoses
    m.box("steel_dark", (0.7, 0.7, 0.7), (0.15, 1.35, -1.0)); m.beam("paint_orange", (0.15, 1.35, -1.0), (0.15, 1.55, -2.5), (0.34, 0.42), grime=0.3)
    m.rod("steel", (0.15, 0.95, -0.95), (0.15, 1.25, -2.1), 0.08); m.span("steel_dark", (-0.12, 1.55, -3.6), (0.42, 1.78, -0.6), bevel=0.02)
    m.span("paint_orange", (-0.17, 1.78, -2.1), (0.47, 2.25, -1.1), bevel=0.05, grime=0.3); m.cyl("steel", 0.17, 0.5, (0.15, 2.0, -2.1), euler(x=-90))
    for k in range(3):
        m.tube(["rubber", "cable_red", "rubber"][k], smooth_path([(-0.3 + k * 0.1, 1.2, -0.6), (-0.45 + k * 0.08, 1.9, -0.9), (0.0 + k * 0.1, 2.25, -1.3)], 0.15), 0.03, 6)
    out = Mesh(); out.merge(m, (x, y, z), yaw); return out


def drill_bit():
    """Auger centred on the origin, along z, tip towards -z, 2.0 m long."""
    m = Mesh(); m.cyl("steel_dark", 0.09, 1.9, (0, 0, 0.95), euler(x=-90), 12)
    n = 56; t = np.linspace(0, 1, n); ang = t * 2 * math.pi * 4
    rr = 0.46 * np.clip((1.03 - t) * 6, 0.25, 1)
    for off in (0, math.pi):
        inner = np.stack([0.08 * np.cos(ang + off), 0.08 * np.sin(ang + off), 0.8 - 1.7 * t], 1); outer = np.stack([rr * np.cos(ang + off), rr * np.sin(ang + off), 0.74 - 1.7 * t], 1)
        v = np.concatenate([inner, outer]); idx = []
        for k in range(n - 1):
            idx += [(k, k + 1, n + k + 1), (k, n + k + 1, n + k)]
        idx = np.array(idx); nn = normals(v, idx)
        m.add("steel", v, nn, idx, wear=0.6, grime=0.2); m.add("steel", v, -nn, idx[:, ::-1], wear=0.6, grime=0.2)
    m.lathe("steel", [(0, -0.35), (0.10, -0.1), (0.13, 0.15), (0.0, 0.15)], (0, 0, -0.98), euler(x=90), 10)
    return m


def skip_load():
    """Ore skip on chains; the origin is the top of the chains, 9 m up."""
    m = Mesh(); y = -9.0
    m.prism("rust", [(-0.95, y), (0.95, y), (1.35, y + 1.7), (-1.35, y + 1.7)], 2.2, wear=0.9)
    m.span("steel_dark", (-1.45, y + 1.55, -1.2), (1.45, y + 1.75, 1.2), bevel=0.03); m.span("paint_stripe", (-1.4, y + 1.1, -1.13), (1.4, y + 1.3, 1.13), bevel=0.005)
    rng = np.random.default_rng(6)
    for i in range(16):
        m.rock("rock_prop" if i % 4 else "amber", rng.uniform(0.25, 0.42), (rng.uniform(-.95, .95), y + 1.75, rng.uniform(-.8, .8)), euler(*rng.uniform(0, 360, 3)), seed=i, detail=1)
    for x in (-1.3, 1.3):
        for z in (-1.0, 1.0):
            m.rod("steel_dark", (x, y + 1.7, z), (0, y + 4.0, 0), 0.03, 6)
    m.box("paint_yellow", (0.5, 0.6, 0.4), (0, y + 4.2, 0)); m.rod("steel", (0, y + 4.4, 0), (0, 0, 0), 0.045, 8, wear=0.4)
    return m


def fuse_board():
    """Where three fuses go. Origin at the foot, front towards -z."""
    m = Mesh(); m.span("steel_dark", (-0.95, 0, -0.12), (0.95, 0.5, 0.25), bevel=0.03); m.span("paint_green", (-0.95, 0.5, -0.2), (0.95, 2.1, 0.25), bevel=0.05, grime=0.3)
    m.span("steel_dark", (-0.8, 0.9, -0.24), (0.8, 1.65, -0.18), bevel=0.02); m.span("paint_stripe", (-0.9, 1.78, -0.215), (0.9, 1.95, -0.19), bevel=0.004)
    for x in (-0.5, 0, 0.5):
        for y in (1.02, 1.53):
            m.span("copper", (x - 0.09, y - 0.05, -0.36), (x + 0.09, y + 0.05, -0.22), bevel=0.012)
    for x in (-0.6, 0.6):
        m.rod("steel_galv", (x, 2.05, 0.05), (x, 4.2, 0.05), 0.06, 10)
    return m


def fuse():
    """Ceramic mine fuse, 0.5 m, standing on its foot."""
    m = Mesh(); m.cyl("ceramic", 0.075, 0.34, (0, 0.08, 0), seg=16, grime=0.2); m.cyl("copper", 0.085, 0.09, (0, 0, 0), seg=16); m.cyl("copper", 0.085, 0.09, (0, 0.41, 0), seg=16)
    m.cyl("cable_red", 0.077, 0.05, (0, 0.23, 0), seg=16)
    return m


def pump_four(x, y, z):
    """The great pump, taken to pieces years ago: casing open, rotor on trestles, bolts in a bucket."""
    m = Mesh()
    m.span("concrete", (-2.6, -0.02, -1.7), (2.6, 0.5, 1.7), bevel=0.06, grime=0.6)
    # Lower half of the casing, a bowl standing open
    prof = [(0.55, 0.0), (1.45, 0.15), (1.7, 0.75), (1.72, 1.15), (1.95, 1.15), (1.95, 1.27), (1.5, 1.27), (1.45, 0.8), (1.1, 0.35), (0.3, 0.3)]
    m.lathe("rust", prof, (-0.6, 0.5, 0), None, 36, grime=0.5)
    for k in range(14):
        a = 2 * math.pi * k / 14
        if k not in (3, 4, 9):
            m.cyl("rust", 0.035, 0.16, (-0.6 + 1.83 * math.cos(a), 1.72, 1.83 * math.sin(a)), seg=6)
    m.tube("rust", fillet([(1.0, 1.0, 0), (2.2, 1.0, 0), (2.2, 3.4, 0), (2.2, 3.9, 0)], 0.5), 0.42, 20, grime=0.6); m.lathe("rust", [(0.42, 0), (0.62, 0), (0.62, 0.1), (0.42, 0.1)], (2.2, 3.85, 0), None, 20)
    # Upper half, lifted off and leant on the plinth
    m.lathe("paint_green", [(1.95, 0), (1.95, 0.12), (1.72, 0.12), (1.65, 0.6), (1.2, 1.05), (0.4, 1.2), (0.4, 1.4), (0.3, 1.4)], (-3.9, 1.35, 0.4), euler(z=62), 32, grime=0.7, wear=1.0)
    # Rotor across trestles
    for px in (3.4, 5.4):
        for s in (-1, 1):
            m.beam("wood_wet", (px, 0, s * 0.55 + 0.2), (px, 0.95, s * 0.1 + 0.2), (0.1, 0.1), grime=0.5)
        m.beam("wood_wet", (px, 0.97, -0.35), (px, 0.97, 0.75), (0.14, 0.12), grime=0.5)
    m.rod("rust", (2.9, 1.12, 0.2), (6.0, 1.12, 0.2), 0.1, 14); m.cyl("rust", 0.75, 0.12, (4.7, 1.12, 0.2), euler(z=-90), 26)
    for k in range(7):
        a = 2 * math.pi * k / 7
        m.box("rust", (0.4, 0.62, 0.05), (4.5, 1.12 + 0.42 * math.cos(a), 0.2 + 0.42 * math.sin(a)), euler(x=math.degrees(a) + 22), grime=0.4)
    # The rest is in that bucket
    m.lathe("steel_galv", [(0.0, 0.0), (0.14, 0.0), (0.19, 0.32), (0.17, 0.32), (0.13, 0.03), (0, 0.03)], (2.55, 0.0, -2.1), None, 18, grime=0.4)
    rng = np.random.default_rng(2)
    for k in range(12):
        m.cyl("rust", 0.025, 0.16, (2.55 + rng.uniform(-.09, .09), 0.2, -2.1 + rng.uniform(-.09, .09)), euler(rng.uniform(-50, 50), rng.uniform(0, 360), rng.uniform(-40, 40)), 6)
    m.quad("sign_pump4", 1.2, 0.6, (-0.6, 0.27, -1.73))
    # Hung from the flange, square to whoever comes in
    m.box("steel_dark", (1.9, 0.68, 0.05), (0.42, 0.86, -1.8), euler(y=-30), grime=0.4); m.quad("../../levels/l2_workings/materials/w_pump4", 1.8, 0.6, (0.435, 0.86, -1.825), euler(y=-30))
    out = Mesh(); out.merge(m, (x, y, z)); return out


def bars(a, b, h, y, spacing=0.22, r=0.03, mat="rust"):
    """Upright grating from a to b (x, z)."""
    a, b = np.array(a, float), np.array(b, float); m = Mesh(); n = int(np.linalg.norm(b - a) / spacing)
    for i in range(n + 1):
        q = a + (b - a) * i / n; m.rod(mat, (q[0], y, q[1]), (q[0], y + h, q[1]), r, 8, grime=0.3)
    for k in (0.05, 0.36, 0.68, 0.98):
        m.beam(mat, (a[0], y + h * k, a[1]), (b[0], y + h * k, b[1]), (0.06, 0.1), grime=0.3)
    return m


def lift_deck(half=2.75):
    """The platform that rides the gantry. Origin at the middle of its floor."""
    m = Mesh(); m.span("steel_dark", (-half, -0.32, -half), (half, -0.06, half), bevel=0.03)
    for i in range(4):
        for k in range(4):
            s = half / 2; m.span("floor_plate", (-half + i * s + 0.01, -0.07, -half + k * s + 0.01), (-half + (i + 1) * s - 0.01, 0, -half + (k + 1) * s - 0.01), bevel=0.01, grime=0.3)
    for s in (-1, 1):
        rail_run(m, [(s * (half - 0.08), 0, -half + 0.1), (s * (half - 0.08), 0, half - 0.1)])
    rail_run(m, [(-half + 0.1, 0, -half + 0.08), (-1.3, 0, -half + 0.08)]); rail_run(m, [(1.3, 0, -half + 0.08), (half - 0.1, 0, -half + 0.08)])
    for x in (-half + 0.1, half - 0.1):
        for z in (-half + 0.1, half - 0.1):
            m.beam("paint_yellow", (x, 0, z), (x, 3.1, z), (0.12, 0.12), grime=0.3)
        m.beam("paint_yellow", (x, 3.1, -half + 0.1), (x, 3.1, half - 0.1), (0.12, 0.16), grime=0.3)
    for z in (-half + 0.1, half - 0.1):
        m.beam("paint_yellow", (-half + 0.1, 3.1, z), (half - 0.1, 3.1, z), (0.12, 0.16), grime=0.3)
    m.beam("steel_dark", (-half, 3.2, 0), (half, 3.2, 0), (0.25, 0.3)); m.rod("steel", (0, 3.3, 0), (0, 4.4, 0), 0.05)
    for s in (-1, 1):                                # shoes that run on the guide rails
        for y in (-0.19, 3.2):
            m.span("steel_dark", (min(s * (half - 0.05), s * 2.94), y - 0.13, -0.16), (max(s * (half - 0.05), s * 2.94), y + 0.13, 0.16), bevel=0.01)
    m.span("paint_grey", (half - 0.55, 0.0, 0.7), (half - 0.15, 1.15, 1.2), bevel=0.03, grime=0.3)
    return m


def collar(y, half, r, legs=True):
    """Square-holed deck over a round shaft."""
    m, c = Mesh(), Mesh(); n = 32
    ang = np.linspace(0, 2 * math.pi, n + 1)
    for a, b in zip(ang, ang[1:]):
        def inner(t):
            k = half / max(abs(math.cos(t)), abs(math.sin(t))); return np.array([k * math.sin(t), y, k * math.cos(t)])
        v = [inner(a), at(math.degrees(a), r, y), at(math.degrees(b), r, y), inner(b)]
        for mm, mat in ((m, "floor_plate"), (c, "steel")):
            face(mm, mat, v, (0, 1, 0), wear=0.3, grime=0.4); face(mm, mat, [q - (0, 0.25, 0) for q in v], (0, -1, 0))
            face(mm, "paint_stripe" if mm is m else mat, [v[0], v[3], v[3] - (0, 0.25, 0), v[0] - (0, 0.25, 0)], -(v[0] + v[3]) * (1, 0, 1))
    return m, c


def husks(n, spread, seed=1, tall=1.0):
    """A heap of dead skitters, legs curled in, stacked as if someone had tidied."""
    m = Mesh(); rng = np.random.default_rng(seed)
    for i in range(n):
        t = i / n; r = spread * math.sqrt(rng.random()) * (1 - 0.75 * t); a = rng.uniform(0, 2 * math.pi)
        k = Mesh(); s = rng.uniform(0.8, 1.15)
        k.lathe("leather", [(0, -0.30), (0.13, -0.22), (0.20, -0.02), (0.17, 0.18), (0.07, 0.30), (0, 0.32)], (0, 0, 0), euler(x=90), 10, squash=0.8)
        k.lathe("bone", [(0, -0.13), (0.10, -0.06), (0.12, 0.05), (0, 0.12)], (0, -0.04, -0.32), euler(x=90), 8)
        for side in (-1, 1):
            for j in range(4):
                z = -0.18 + j * 0.13; c = rng.uniform(0.7, 1.2)
                k.tube("leather", smooth_path([(side * 0.14, 0.02, z), (side * 0.36 * c, 0.20, z + 0.03), (side * 0.30, 0.42 * c, z), (side * 0.08, 0.40 * c, z - 0.04)], 0.12), 0.024, 5, cap=False)
        m.merge(k, (r * math.cos(a), 0.14 + tall * t * 0.9, r * math.sin(a)), euler(rng.uniform(-40, 220), rng.uniform(0, 360), rng.uniform(-40, 40)), s)
    return m
