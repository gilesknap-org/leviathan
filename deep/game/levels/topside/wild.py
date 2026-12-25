"""The open country: stones, walls, nests, and the things people have left on the hills, so that there is always
something within thirty metres that is worth walking up to. The big quiet view is the west cliff at (-70, -8): one bench."""
import math

import land
import numpy as np
import solids
from buildings import dry_wall, standing
from camp import driftwood, pole, float_


def cairn(L, x, z, seed=1, size=1.0):
    rng = np.random.default_rng(seed); m = solids.Mesh(); y = L.land.at(x, z); h = 0.0
    for k, n in enumerate((8, 7, 5, 4, 2, 1)):
        for i in range(n):
            a = math.tau * i / n + k * 0.7; r = (0.62 - 0.115 * k) * size if n > 1 else 0; m.rock("old_stone", 0.24 * size, (x + r * math.cos(a), y + h + 0.05, z + r * math.sin(a)), rng.uniform(0, 360), seed * 50 + k * 9 + i, squash=(1.15, 0.62, 0.95))
        h += 0.21 * size
    L.mesh(m, name="stone_Cairn", far=170)


def bench(L, x, z, yaw):
    """Two stones and a plank from a crate that says HALDEN DEEP on the underside."""
    m = solids.Mesh(); y = L.land.at(x, z); r = solids.yaw_matrix(yaw)
    for s in (-0.7, 0.7): p = r @ (s, 0, 0); m.rock("old_stone", 0.27, (x + p[0], y + 0.14, z + p[2]), yaw, int(abs(x) * 3 + s * 9 + 20), squash=(0.8, 0.95, 1.0))
    m.box("wood", (2.1, 0.07, 0.38), (x, y + 0.43, z), yaw, bevel=0.012); L.mesh(m, name="Bench", far=120)


def nest(L, m, x, z, seed, y=None):
    "Laid as the ground lies, on a mesh of its own first."
    rng = np.random.default_rng(seed); out, (at, up) = m, land.lie(L, x, z); m = solids.Mesh()
    if up[1, 1] < 0.7: return     # nobody nests on that
    at = at if y is None else np.array([x, y, z]); x = y = z = 0.0
    m.lathe("rope", [(0, 0.035), (0.17, 0.04), (0.21, 0.1), (0.25, 0.08), (0.27, -0.08)], (0, 0, 0), None, 16, grime=0.5)
    for i in range(16):
        t = np.linspace(0, 1.5, 6) + rng.uniform(0, math.tau); r = 0.21 + 0.05 * rng.random()
        m.tube("rope", np.stack([x + r * np.cos(t), y + 0.03 + 0.09 * rng.random() + 0.02 * np.sin(t * 4), z + r * np.sin(t)], 1), 0.012, 4)
    for i in range(3):
        a = 2.1 * i + seed; m.lathe("ceramic" if i else "bone", [(0, -0.045), (0.028, -0.025), (0.034, 0.0), (0.02, 0.035), (0, 0.045)], (x + 0.06 * math.cos(a), y + 0.07, z + 0.06 * math.sin(a)), solids.euler(80, a * 57, 0), 10)
    out.merge(m, at, up)


def fence_line(L, pts, seed=1, wires=2, gap=2.6):
    """Posts and slack wire; tufts of wool on it, though nobody has kept sheep here for ninety years."""
    rng = np.random.default_rng(seed); m = solids.Mesh(); p = np.array(pts, float); last = None
    for a, b in zip(p, p[1:]):
        n = max(1, round(np.linalg.norm(b - a) / gap))
        for i in range(n):
            q = a + (b - a) * i / n + rng.normal(0, 0.12, 2); y = L.land.at(*q); lean = rng.normal(0, 0.10, 2)
            if rng.random() < 0.1: last = None; continue
            top = np.array([q[0] + lean[0], y + 1.05, q[1] + lean[1]]); foot = np.array([q[0], y - 0.3, q[1]]); m.tube("wood", [foot, top], [0.055, 0.045], 7, bump=0.08, seed=seed + i)
            if last is not None:
                for w in range(wires):
                    o = np.array([0, 0.08 + 0.42 * w, 0]); t = np.linspace(0, 1, 6)[:, None]; p0, p1 = [a_ + (b_ - a_) * (o[1] / 1.35) for a_, b_ in (last, (top, foot))]; m.tube("rust", p0 + (p1 - p0) * t - np.array([0, 1, 0]) * 0.12 * 4 * t * (1 - t), 0.006, 4)
            last = top, foot
    L.mesh(m, solid=False, name="Fence", far=100)


def post_pair(L, x, z, dx, dz, yaw):
    """A survey post, and the hole and painted stone where it used to stand. The posts have not moved. The ground has."""
    g = L.land; L.piece("survey_post", x, g.at(x, z) - 0.02, z, yaw, tilt=(4, -5)); m = solids.Mesh(); q = (x + dx, z + dz); y = land.floor(L, *q)
    y = land.floor(L, q[0] + 0.45, q[1]); m.rock("old_stone", 0.26, (q[0] + 0.45, y + 0.05, q[1]), 30, 5, squash=(1.2, 0.6, 1)); m.box("paint_orange", (0.26, 0.02, 0.07), (q[0] + 0.45, y + 0.215, q[1]), 40); m.box("paint_orange", (0.26, 0.02, 0.07), (q[0] + 0.45, y + 0.218, q[1]), -50)
    m.cyl("rubber", 0.07, 0.03, (*q[:1], land.floor(L, *q) + 0.01, q[1]), None, 12)
    n = 7
    for i in range(n):
        a, b = [(x + dx * t, land.floor(L, x + dx * t, z + dz * t), z + dz * t) for t in ((i + 0.1) / n, (i + 0.9) / n)]; m.beam("rope", a, b, (0.05, 0.03))     # paint, thick as rope
    L.mesh(m, solid=False, name="PostPair", far=60)


def pitch(L):
    """The day shift's football pitch. It was level, and its goals were parallel, in March."""
    g = L.land; m = solids.Mesh(); x, z = 26, 100
    for gx, yaw, lean in ((14.5, 82, 3), (37.0, 64, -5)):
        gz = 101 if gx < 20 else 97; r = solids.yaw_matrix(yaw); y = g.at(gx, gz); up = solids.euler(0, 0, lean)
        ends = [np.array([gx, y - 0.2, gz]) + r @ (s * 2.2, 0, 0) for s in (-1, 1)]; tops = [e + r @ up @ (0, 2.4, 0) for e in ends]
        for e, t in zip(ends, tops): m.rod("paint_cream", e, t, 0.05, 10)
        m.rod("paint_cream", *tops, 0.05, 10); back = [e + r @ (0, 0.1, 1.1 if gx > 20 else -1.1) for e in ends]
        for i in range(12):
            t = i / 11; a = tops[0] + (tops[1] - tops[0]) * t; b = back[0] + (back[1] - back[0]) * t; s = np.linspace(0, 1, 7)[:, None]; m.tube("rope", a + (b - a) * s - np.array([0, 1, 0]) * 0.35 * 4 * s * (1 - s), 0.008, 4)
        for i in range(6):
            t = (i + 0.5) / 6; m.tube("rope", [a_ + (b_ - a_) * t - (0, 0.35 * 4 * t * (1 - t), 0) for a_, b_ in ((tops[0], back[0]), (tops[1], back[1]))], 0.008, 4)
    bx, bz = 25, 107.5; y = g.at(bx, bz); m.box("paint_green", (2.2, 1.2, 0.06), (bx, y + 1.5, bz), 2, bevel=0.01)
    for s in (-0.9, 0.9): m.rod("wood", (bx + s, y - 0.3, bz + 0.06), (bx + s, y + 2.05, bz + 0.06), 0.05, 7)
    m.lathe("leather", [(0, -0.11), (0.06, -0.093), (0.1, -0.045), (0.11, 0), (0.1, 0.045), (0.06, 0.093), (0, 0.11)], (29.5, g.at(29.5, 95.0) + 0.09, 95.0), None, 18)
    L.mesh(m, solid=True, name="Pitch", far=200)
    feet = [(e, land.floor(L, e[0], e[2])) for gx, yaw in ((14.5, 82), (37.0, 64)) for s in (-1, 1) for e in [np.array([gx, g.at(gx, 101 if gx < 20 else 97) - 0.2, 101 if gx < 20 else 97]) + solids.yaw_matrix(yaw) @ (s * 2.2, 0, 0)]]
    L.bars("GoalFeet", *[("paint_cream", e + (0, 0.02, 0), (e[0], min(f, e[1]) - 0.2, e[2]), 0.05) for e, f in feet])
    L.piece("bench", 21, g.at(21, 107) - 0.02, 107, 4); L.piece("crate_wood_small", 29.0, g.at(29, 107.4), 107.4, 20)


def bath(L, x, z, yaw):
    """Somebody carried a bath a mile uphill, for the view. It has primroses in it now."""
    m = solids.Mesh(); y = L.land.at(x, z); prof = [(0.0, 0.10), (0.26, 0.10), (0.33, 0.18), (0.37, 0.50), (0.43, 0.56), (0.43, 0.59), (0.36, 0.585), (0.32, 0.46), (0.28, 0.24), (0, 0.22)]
    part = solids.Mesh(); part.lathe("ceramic", prof, seg=28, grime=0.25); part.lathe("mat_growth", [(0.0, 0.47), (0.33, 0.47)], seg=20)
    m.merge(part, (x, y, z), yaw, (1.0, 1.0, 2.1))
    for a, b in ((-0.2, -0.38), (0.2, -0.38), (0.2, 0.38), (-0.2, 0.38)): p = solids.yaw_matrix(yaw) @ (a, 0, b); f = min(land.floor(L, x + p[0], z + p[2]) - 0.02, y); m.lathe("brass", [(0.05, 0), (0.03, 0.05), (0.03, y + 0.07 - f), (0.05, y + 0.15 - f)], (x + p[0], f, z + p[2]), None, 10)
    p = solids.yaw_matrix(yaw) @ (0, 0, 0.93); m.tube("brass", [(x + p[0], y, z + p[2]), (x + p[0], y + 0.78, z + p[2]), (x + p[0] * 0.98, y + 0.85, z + p[2] * 0.985), (x + p[0] * .96, y + 0.76, z + p[2] * .97)], 0.018, 8)
    parts = m.parts.pop("mat_growth"); m.parts["cardboard"] = parts; L.mesh(m, name="Bath", far=120)


def puffins(L):
    """Burrows on the north cliff. The birds themselves are topside_birds.gd."""
    m = solids.Mesh(); rng = np.random.default_rng(9)
    for i in range(14):
        x, z = 32 + rng.uniform(-9, 9), -121 + rng.uniform(-4, 5); y = L.land.at(x, z)
        if y > 24: p, up = land.lie(L, x, z, 0.15); m.lathe("rubber", [(0, 0.012), (0.10, 0.012), (0.12, -0.03)], p, up, 12); m.rock("cardboard", 0.13, (x + 0.05, land.floor(L, x + 0.05, z - 0.2) - 0.01, z - 0.2), i * 50, i, squash=(1.5, 0.4, 0.9))
    for i in range(9):
        x, z = 38 + rng.uniform(-6, 8), -119 + rng.uniform(-3, 5); nest(L, m, x, z, i)
    L.mesh(m, solid=False, name="Burrows", far=60)


def jawbone(L, x, z, yaw):
    """The settlers' gate. Everybody has always called it a whale's jaw."""
    y = L.land.at(x, z); r = solids.yaw_matrix(yaw); m = solids.Mesh()
    for s in (-1, 1):
        t = np.linspace(0, 1, 16); p = np.stack([s * (1.9 * np.cos(t * 1.45) + 0.05), -0.6 + 4.9 * np.sin(t * 1.5) ** 0.9, 0.5 * t ** 2 * s * 0.4], 1); m.tube("bone", p @ r.T + (x, y, z), [0.34, 0.30, 0.22, 0.12], 12, bump=0.06, seed=3 + s, grime=0.3)
    m.tube("rope", (np.stack([np.linspace(-0.88, 0.88, 9), 3.95 - 0.35 * (1 - np.linspace(-1, 1, 9) ** 2), np.linspace(-0.11, 0.11, 9)], 1)) @ r.T + (x, y, z), 0.02, 6)
    for i, c in enumerate(("paint_red", "paint_yellow", "paint_teal")): float_(m, *(np.array([-0.25 + 0.25 * i, 3.55, 0]) @ r.T + (x, y, z)), 0.10, c)
    L.mesh(m, name="stone_Jaw", far=220)


def mast(L):
    """The aerial from the yard. The storm carried it up here, across the only way in to the crater, and on to somebody."""
    x, z = land.SADDLE; g = L.land; m = solids.Mesh(); a = np.array([x - 9.0, g.at(x - 9, z + 7) + 0.35, z + 7.0]); b = np.array([x + 6.6, g.at(x + 6.6, z - 1.0) + 1.15, z - 1.0])
    d = (b - a) / np.linalg.norm(b - a); up = np.array([0, 1.0, 0]); side = np.cross(up, d); side /= np.linalg.norm(side); up = np.cross(d, side); l = np.linalg.norm(b - a); n = 13
    for i in range(n):
        for s, t in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            w = 0.42 - 0.012 * i; w2 = 0.42 - 0.012 * (i + 1); bend = lambda k: up * 0.30 * math.sin(k / n * math.pi) ; p = a + d * l * i / n + side * s * w + up * t * w + bend(i); q = a + d * l * (i + 1) / n + side * s * w2 + up * t * w2 + bend(i + 1)
            m.rod("paint_red" if i % 4 < 2 else "paint_cream", p, q, 0.045, 6); s2, t2 = -t if s == t else s, s if s != t else t
            nxt = {(-1, -1): (1, -1), (1, -1): (1, 1), (1, 1): (-1, 1), (-1, 1): (-1, -1)}[(s, t)]; r = a + d * l * (i + 1) / n + side * nxt[0] * w2 + up * nxt[1] * w2 + bend(i + 1); m.rod("steel_galv", p, r, 0.02, 5)
    # Where it struck: two of its legs are bent down to the ground, and carry it
    for t in (0.66, 0.93):
        for s in (-1, 1):
            w = 0.42 - 0.012 * n * t; p = a + d * l * t + side * s * w - up * w + bend(n * t); q = p + side * s * 0.45; q[1] = land.floor(L, q[0], q[2], p[1] - 0.6, 2.0) - 0.25; m.tube("paint_red", [p, (p + q) / 2 + side * s * 0.2, q], 0.045, 6)
    e = a + d * l * 0.86 + up * 0.6; m.lathe("paint_cream", [(0, -0.25), (0.9, 0.1), (1.15, 0.35), (1.1, 0.36), (0.86, 0.16), (0, -0.18)], e + side * 0.7, solids.euler(70, 40, 0), 22, grime=0.4)
    for k, (dx, dz) in enumerate(((-6, 3), (5, 4), (3, -7))): t = np.linspace(0, 1, 12)[:, None]; p = a + d * l * 0.7 + up * 0.31 + side * 0.31 + bend(n * 0.7); q = np.array([x + dx, land.floor(L, x + dx, z + dz) - 0.03, z + dz]); c = solids.Mesh(); c.tube("steel_dark", p + (q - p) * t - np.array([0, 0.5, 0]) * 4 * t * (1 - t) * (0.4 + 0.2 * k), 0.016, 5); L.mesh(c, solid=False, name="Cable", group="fallen_mast", far=120)
    L.mesh(m, solid=False, name="FallenMast", group="fallen_mast")     # topside.gd gives it a body it can take away


def along_ways(L):
    g = L.land
    cairn(L, 81, -46, 1); cairn(L, 52, 73, 2); cairn(L, -39, -44, 3, 0.8); cairn(L, 9.5, 24.5, 4, 0.7); cairn(L, -50, 47, 5); cairn(L, 24, -118, 6, 0.8); cairn(L, 49.5, 101, 7, 1.1)
    bench(L, 80.5, -41, -90); bench(L, -72, -8, 90); bench(L, 7.8, 17.0, -78); bench(L, 46.0, 103, -115); bench(L, 55, -103.5, -60)
    post_pair(L, 70, -26, 2.6, 1.8, 30); post_pair(L, -35.5, -14, -2.4, 2.2, 100); post_pair(L, 58, 60, -2.0, 2.6, 60); post_pair(L, 96, 30, 0.6, 3.4, 10); post_pair(L, -52, 60, 3, -1, 0)
    dry_wall(L, [(40, -106), (38, -112), (33, -112.5), (27, -114)], 1.0, seed=30, ruin=0.8); dry_wall(L, [(-52, -70), (-53, -62), (-51, -54)], 0.9, seed=31, ruin=0.8); dry_wall(L, [(-60, -14), (-66, -13.5), (-72, -15)], 0.8, seed=32, ruin=0.9)
    dry_wall(L, [(0, 114.5), (-8, 116), (-17, 113)], 1.0, seed=33, ruin=0.7); dry_wall(L, [(54, 40), (57, 47), (56, 53)], 0.9, seed=34, ruin=0.85)
    fence_line(L, [(70, -19), (77, -30), (81.5, -39)], 1); fence_line(L, [(56, 72), (50, 82), (47, 90)], 2); fence_line(L, [(34, 111), (20, 114.5), (4, 116)], 3); fence_line(L, [(-46, -44), (-42, -30), (-40, -18)], 4); fence_line(L, [(-54, 50), (-50, 38), (-44, 28)], 5)
    bath(L, -14.5, 109.5, 160); pitch(L); puffins(L); jawbone(L, -32.5, -106.0, -40); mast(L)
    # Halden Deep's idea of a picnic: a table by the pitch road, and everything on it weighed down
    s = L.spot(68, g.at(68, 47), 47, -60, seed=3, ground=True); s.piece("table_mess", 0, 0, 0); s.piece("crate_wood_small", 1.6, 0.6, 20); s.piece("sign_no_flame", -1.9, 0.4, 0, y=0.2, tilt=(-20, 0), collide=False)
    px, py, pz = L.pieces[-1]["pos"]; back = solids.yaw_matrix(L.pieces[-1]["yaw"]) @ (0, 0, 0.022); L.bars("SignStake", ("wood", (px + back[0], land.floor(L, px, pz) - 0.35, pz + back[2]), (px + back[0], py + 0.12, pz + back[2]), 0.03))
    # Lighthouse cottage garden
    s = L.spot(54.6, g.at(54.6, -95), -95, 12, seed=8, ground=True); s.piece("plant_pots", 1.4, 0.2, 170); s.piece("chair", -0.4, 0.6, 200); s.piece("barrel_teal", -1.7, -0.4); s.piece("boots", 0.5, -0.4, 30); L.piece("washing_line", 54.4, g.at(54.4, -98.5) + 1.9, -98.5, 20, collide=False)
    m = solids.Mesh()
    for dx in (-1.45, 1.45): pole(m, 54.4 + dx, g.at(54.4 + dx, -98.5), -98.5 - dx * 0.36, 2.1)
    # Signpost where the road from the jetty meets the hill ways
    x, z = 65.5, -10.5; y = g.at(x, z); m.tube("wood", [(x, y - 0.4, z), (x, y + 2.7, z)], 0.07, 8)
    for h, yaw, c in ((2.45, 25, "paint_cream"), (2.1, -160, "paint_cream"), (1.75, 80, "paint_yellow")): r = solids.yaw_matrix(yaw); q = r @ (0, 0, -0.55); m.box(c, (0.03, 0.24, 1.1), (x + q[0], y + h, z + q[2]), yaw, bevel=0.006)
    L.mesh(m, solid=True, name="Signpost", far=140)
    # The rope hand-line up the gate, on iron pins somebody drove in and then apologised for
    m = solids.Mesh(); pts = [(-25.6, 10.6), (-22.6, 13.4), (-19.6, 15.4), (-16.8, 16.6), (-14.0, 17.0)]; tops = []
    for px, pz in pts: y = g.at(px, pz); m.rod("rust", (px, y - 0.45, pz), (px, y + 0.95, pz), 0.025, 7); tops.append(np.array([px, y + 0.9, pz]))
    for a, b in zip(tops, tops[1:]): t = np.linspace(0, 1, 8)[:, None]; c = solids.Mesh(); c.tube("rope", a + (b - a) * t - np.array([0, 0.6, 0]) * t * (1 - t), 0.02, 6); L.mesh(c, solid=False, name="HandCords", far=90)
    L.mesh(m, solid=False, name="HandLine", far=90)
    for i, (x, z, ln, yaw) in enumerate(((-60, -84, 2.0, 40), (47, 44, 1.6, 100))): driftwood(L, x, z, ln, yaw, 90 + i)


def infection(L):
    """What the drill let in, round the rig and creeping towards the saddle."""
    g = L.land; x, z = land.RIG
    for n, dx, dz, yaw, s in (("growth_large", 0.4, 0.5, 20, 1.3), ("growth_medium", -3.6, 2.0, 80, 1.1), ("growth_medium", 3.2, 3.6, 150, 1.0), ("growth_medium", 2.8, -3.2, 220, 1.2), ("growth_medium", -2.2, -4.0, 300, 1.0), ("eggs_large", -8.6, 0.2, 40, 0.8), ("eggs_medium", 4.8, 7.4, 10, 1.0), ("eggs_medium", -3.4, 8.0, 200, 1.0),
            ("eggs_small", 7.6, 1.0, 70, 1.0), ("eggs_small", -6.4, -9.0, 130, 1.2), ("growth_small", 6.4, -7.6, 30, 1.6), ("growth_small", -10, 4.2, 100, 1.5), ("growth_small", 1.4, 10.4, 60, 1.4), ("growth_medium", 8.8, -9.8, 0, 0.8)): L.piece(n, x + dx, g.at(x + dx, z + dz) - 0.02, z + dz, yaw, s, collide=n.startswith("eggs"))
    for n, wx, wz, yaw, s in (("growth_small", -47, 40, 10, 1.4), ("growth_small", -40, 27, 100, 1.2), ("eggs_small", -37, 13.5, 50, 1.0), ("growth_medium", -36, 14.5, 200, 0.8), ("growth_small", 45, -10, 30, 1.3), ("eggs_small", 51, -13.5, 30, 1.1), ("growth_medium", 50, -12.5, 90, 0.9)): L.piece(n, wx, g.at(wx, wz) - 0.02, wz, yaw, s, collide=False)


def scatters(L):
    top = dict(lo=(-130, 14, -170), hi=(130, 80, 170)); shore = dict(lo=(60, -5, -80), hi=(125, 6, 120))
    for n, d, more in (("rock_a", 0.0055, dict(scale=(0.5, 1.8), sink=0.3, collide=True, far=120)), ("rock_c", 0.004, dict(scale=(0.5, 1.7), sink=0.3, collide=True, far=120)), ("rock_b", 0.018, dict(scale=(0.4, 1.4), sink=0.12, far=60)), ("boulder", 0.0014, dict(scale=(0.5, 1.5), sink=0.5, collide=True, far=260))): L.scatter(n, d, up=(0.72, 1), align=0.85, cluster=0.75, **top, **more)
    for n, d, more in (("boulder", 0.010, dict(scale=(0.4, 1.1), sink=0.4, collide=True, far=200, edge=0.9)), ("rock_a", 0.05, dict(scale=(0.4, 1.5), sink=0.15, collide=True, far=90, edge=0.8)), ("pebbles", 0.16, dict(scale=(0.5, 1.3), align=0.9, far=45, edge=0.4)), ("shell_cluster", 0.05, dict(scale=(0.4, 1.0), align=0.9, far=40, edge=0.5))): L.scatter(n, d, up=(0.6, 1), cluster=0.6, **shore, **more)
    L.scatter("rock_a", 0.03, lo=(-130, -6, -170), hi=(130, 14, 170), up=(0.5, 1), scale=(0.6, 2.0), sink=0.2, far=150, cluster=0.6)


def build(L):
    along_ways(L); infection(L); scatters(L)
