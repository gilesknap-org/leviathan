"""The way out: places seen before, now well. Meshes here; the winds, the raft and the sea behind are in play.py."""
import math

import numpy as np

import parts as P
from parts import MAT, at, solid
from rock import HOLE, SEA, topside
from solids import Mesh, euler, look_basis, smooth_path
from walls import end, ground, seat


LANDINGS = (22, 74, 130, 182)


def bore(phi, r, y):
    return at(phi, r, y) + (HOLE[0], 0, HOLE[1])


def build(L):
    garden(L); hall(L); bell(L); arches(L); shore(L)


# ---- Things that grow where she is well -------------------------------------------------------

def frond(rng, h, mat):
    """A stalk that uncurls at the tip, with leaves that glow at the edge."""
    m = Mesh(); a = rng.uniform(0, 6.28); lean = rng.uniform(0.15, 0.4); t = np.linspace(0, 1, 9); d = np.array([math.cos(a), 0, math.sin(a)])
    p = [d * lean * h * u ** 2 + (0, h * u, 0) for u in t]; c = p[-1]
    for k in range(1, 14):
        r = 0.16 * h * (1 - k / 15); q = k * 0.55; p.append(c + d * (r * math.sin(q) + 0.02 * k * h * 0.2) + (0, r * (math.cos(q) - 1) + 0.05 * h, 0))
    n = len(p); m.tube(mat, p, [0.030 * h * (1 - 0.7 * i / (n - 1)) for i in range(n)], 7, wear=0.03); s = np.cross(d, (0, 1, 0))
    for k in range(3, n - 1, 1):
        l = 0.22 * h * math.sin(math.pi * min(1, k / 11)) * (1 if k < 11 else 0.4)
        for e in (-1, 1):
            m.tube(mat, [p[k], p[k] + s * e * l * 0.6 + (0, 0.05 * h, 0), p[k] + s * e * l + (0, -0.02 * h, 0)], [0.018 * h, 0.034 * h, 0.004 * h], 5, squash=0.22, wear=0.20 + 0.75 * k / n)
    return m


def fan(rng, r, mat):
    """Coral, flat as a hand."""
    m = Mesh()
    def grow(p, a, l, w, depth):
        q = p + np.array([math.sin(a) * l, math.cos(a) * l, rng.uniform(-0.06, 0.06) * l]); m.tube(mat, [p, (p + q) / 2 + rng.uniform(-0.04, 0.04, 3) * l, q], [w, w * 0.8], 5, wear=max(0.0, 1.0 - depth / 4.0))
        if depth:
            for s in (-1, 1) if depth > 1 else (-1, 0, 1):
                grow(q, a + s * rng.uniform(0.25, 0.55), l * rng.uniform(0.62, 0.82), w * 0.72, depth - 1)
    grow(np.zeros(3), 0, r * 0.36, r * 0.035, 5); return m


def snail(rng, r):
    """Lantern-snail: a lit shell on a small foot."""
    m = Mesh(); t = np.linspace(0, 1, 40); p = [(0, r * (0.75 + 0.62 * (1 - u) * math.cos(u * 15)), r * 0.62 * (1 - u) * math.sin(u * 15) + 0) for u in t]
    for k in range(39):
        w = r * 0.42 * (1 - t[k]) ** 0.8 + 0.01; m.tube(MAT + "g_gold", [np.array(p[k]) + (0.3 * r * t[k], 0, 0), np.array(p[k + 1]) + (0.3 * r * t[k + 1], 0, 0)], w, 8, cap=k in (0, 38))
    m.tube("flesh_prop", [(0, 0.1 * r, -1.3 * r), (0, 0.16 * r, -0.4 * r), (0, 0.12 * r, 1.0 * r)], 0.2 * r, 8, wet=1.0)
    for s in (-1, 1):
        m.tube("flesh_prop", [(0, 0.2 * r, -1.2 * r), (0.12 * r * s, 0.6 * r, -1.5 * r)], 0.03 * r, 5)
    return m


def garden(L):
    rng = np.random.default_rng(4); m = Mesh()
    path = [(15, -69), (15, -78), (13, -86), (10, -92)]
    def clear(x, z):
        return min(math.hypot(x - a, z - b) for a, b in path) > 2.0
    hue = ("g_teal", "g_coral", "g_violet", "g_rose", "g_gold")
    n = 0
    while n < 150:
        a, r = rng.uniform(0, 6.28), math.sqrt(rng.random()); x, z = 22 + 17 * r * math.cos(a), -84 + 13.5 * r * math.sin(a)
        if not clear(x, z): continue
        near = 50.0 if math.hypot(x - 30, z + 78) > 7.5 else 49.3; c = hue[int((x * 0.13 + z * 0.09 + rng.uniform(-0.8, 0.8)) % 5)]; k = rng.random()
        o = frond(rng, rng.uniform(0.7, 2.6), MAT + c) if k < 0.55 else (fan(rng, rng.uniform(0.6, 1.9), MAT + c) if k < 0.86 else snail(rng, rng.uniform(0.12, 0.3)))
        m.merge(o, (x, ground(x, z, near) - 0.05, z), rng.uniform(0, 360)); n += 1
    L.mesh(m, solid=False, name="GardenGrowth", far=70)
    m = Mesh()                                          # a low sward of blades in beds, thick at the foot of the tall things
    for k in range(46):
        a, r = rng.uniform(0, 6.28), math.sqrt(rng.random()); cx, cz = 22 + 16 * r * math.cos(a), -84 + 12.5 * r * math.sin(a); c = hue[int((cx * 0.13 + cz * 0.09) % 5)]
        for i in range(16):
            x, z = cx + rng.normal(0, 0.7), cz + rng.normal(0, 0.7)
            if not clear(x, z): continue
            y = ground(x, z, 50.0 if math.hypot(x - 30, z + 78) > 7.5 else 49.3) - 0.04; h = rng.uniform(0.12, 0.42)
            for b in range(3):
                f = rng.uniform(0, 6.28); d = np.array([math.cos(f), 0, math.sin(f)]); m.tube(MAT + c, [(x, y, z), (x, y + h * 0.7, z) + d * h * 0.2, (x, y + h, z) + d * h * 0.6], [0.018, 0.022, 0.004], 4, squash=0.3, wear=0.25)
    L.mesh(m, solid=False, name="GardenSward", far=32)


def hall(L):
    """Bell-ropes: long stalks from the vault, each with a lit bud. The draught up the middle stays clear."""
    rng = np.random.default_rng(6); m, stalks = Mesh(), Mesh()
    for k in range(26):
        a, r = k * 137.5, 8.0 + 9.0 * rng.random(); x, _, z = at(a, r, 0) * (1.05, 1, 0.95) + (-28, 0, -128); y = rng.uniform(66, 92); c = ("g_gold", "g_gold", "g_rose", "g_violet")[k % 4]; s = rng.uniform(0.7, 1.35)
        if x < -34 and abs(z + 130) < 3.2: continue       # the way across to the ledge
        d = rng.uniform(-0.5, 0.5, (3, 2)); v = 86 + seat((x, 86, z), (0, 1, 0), 18, 24) + 0.09; p = [(x, v, z), (x + d[0, 0], y + (v - y) * 0.6, z + d[0, 1]), (x + d[1, 0], y + (v - y) * 0.25, z + d[1, 1]), (x, y, z)]
        stalks.tube(MAT + c, smooth_path([np.array(q, float) for q in p], 2.0), 0.035 * s, 5, wear=0.12); m.tube(MAT + c, [(x, y + 0.1, z), (x, y - 0.12 * s, z), (x, y - 0.5 * s, z), (x, y - 0.95 * s, z), (x, y - 1.15 * s, z)], [0.04 * s, 0.20 * s, 0.34 * s, 0.22 * s, 0.03 * s], 10, wear=0.9)
        for j in range(5):
            f = j * 1.2566 + k; e = np.array([math.cos(f), 0, math.sin(f)]); m.tube("flesh_prop", [np.array((x, y + 0.05, z)) + e * 0.10 * s, np.array((x, y - 0.35 * s, z)) + e * 0.42 * s, np.array((x, y - 0.95 * s, z)) + e * 0.36 * s], [0.07 * s, 0.10 * s, 0.015], 5, squash=0.35)
    L.mesh(m, solid=False, name="HallLanterns"); L.mesh(stalks, solid=False, name="HallCords")


def bell(L):
    m = Mesh(); rng = np.random.default_rng(8)          # the raft: a flat cap of the old rock with a skin of light round it
    m.rock("rock_wet", 1.0, (0, -0.75, 0), None, seed=5, detail=3, squash=(3.1, 0.8, 3.1)); m.cyl("rock_wet", 2.75, 0.32, (0, -0.32, 0), seg=22, bevel=0.1, wet=1.0)
    for k in range(26):
        a = k * 0.2417; m.tube(MAT + "g_teal", [(2.7 * math.cos(a), -0.25, 2.7 * math.sin(a)), (3.0 * math.cos(a), -0.9, 3.0 * math.sin(a)), (2.9 * math.cos(a), -1.1 - 0.85 * rng.random(), 2.9 * math.sin(a))], 0.03, 5)
    out = Mesh(); out.merge(m, (-71.95, 85.0, -132.6)); L.mesh(out, solid=False, name="Raft")


def arches(L):
    # The Workings: pairs of arches, boards up the wall, the lift, one round window lit
    for i in range(6):
        y = 107.8 + i * 7.0; r = 16.2 - (y - 104) / 45 * 2.4
        for s in (-1, 1):
            m = Mesh(); t = np.linspace(0, 1, 26); p = [bore(180 - s * (8 + 142 * u), r - 0.2 - 0.5 * math.sin(math.pi * u), y + 1.8 * math.sin(math.pi * u) - 2.2 * u ** 2) for u in t]
            for a, b, w in zip(p, p[1:], 1.45 - 1.05 * t): m.tube(MAT + "rib", [a, b], w, 12, cap=False, squash=0.85, grime=0.5, wear=0.2)
            L.mesh(m, solid=False, name=f"Arch{i}{'E' if s > 0 else 'W'}")
    r = 11.6
    legs = [(-8, 40, 110.05, 113.4), (47, 98, 113.4, 117.2), (105, 152, 117.2, 121.0), (158, 205, 121.0, 125.0)]
    for i, (p0, p1, y0, y1) in enumerate(legs):
        pts = [bore(p0 + (p1 - p0) * t, r, y0 + (y1 - y0) * t) for t in np.linspace(0, 1, 9)]
        solid(L, P.walkway(pts, width=2.5, rails="r" if i % 2 else "", plank=True), f"Boards{i}")
        k = Mesh()
        for q in pts[::2]:
            d = (q - (HOLE[0], 0, HOLE[1])) * (1, 0, 1); d = d / np.linalg.norm(d); k.beam("wood_dark", q + d * 1.1 - (0, 0.1, 0), q + d * 4.0 - (0, 2.6, 0), (0.18, 0.18)); k.beam("wood_dark", q - d * 1.2 - (0, 0.12, 0), q + d * 3.6 - (0, 0.12, 0), (0.18, 0.16))
        L.mesh(k, solid=False, name="BoardProps")
    for i, p in enumerate(LANDINGS):         # the old working platforms, between the boards and the wall
        y = 109.96 + (p + 8) / 213 * 15; pts = [bore(p + d, 14.0, y) for d in (-10, -5, 0, 5, 10)]; solid(L, P.walkway(pts, width=2.5, rails="", plank=True), f"Landing{i}"); k = Mesh()
        for d in (-9, 0, 9): k.beam("wood_dark", bore(p + d, 12.9, y - 0.15), bore(p + d, 16.0, y - 2.6), (0.2, 0.2)); k.beam("wood_dark", bore(p + d, 12.8, y - 0.2), bore(p + d, 15.6, y - 0.2), (0.18, 0.16))
        L.mesh(k, solid=False, name="LandingProps")
    q = bore(205, 9.8, 125.0); solid(L, P.walkway([bore(204, 11.6, 125.0), bore(204, 5.5, 125.2)], width=1.6, rails="", plank=True), "LastBoard")
    k = Mesh()                               # it goes out over nothing on two struts, and hangs on to the boards behind it
    side = lambda r: math.degrees(0.76 / r)          # under the board's two edges
    for s in (-1, 1): a = bore(204 + s * side(7.6), 7.6, 124.93); d = bore(204 + s * side(16.2), 16.2, 119.6) - a; k.beam("wood_dark", a, end(a, d, np.linalg.norm(d), 0.3, 18), (0.3, 0.3)); k.beam("wood_dark", bore(204 + s * side(11.2), 11.2, 122.5), bore(204 + s * side(11.2), 11.2, 124.9), (0.2, 0.2))
    L.mesh(k, solid=False, name="LastProps")
    # The canteen's round window, seen across the shaft
    w = bore(66, 14.6, 121.6); k = Mesh(); k.lathe("brass", [(1.25, -0.2), (1.55, -0.2), (1.55, 0.25), (1.25, 0.25)], (0, 0, 0), euler(x=90), 36, wear=0.5); k.cyl("window_lit", 1.27, 0.06, (0, 0, 0.02), euler(x=90), 30)
    for a in (0, 90): k.beam("brass", (-1.27 if a == 0 else 0, 0 if a == 0 else -1.27, -0.1), (1.27 if a == 0 else 0, 0 if a == 0 else 1.27, -0.1), (0.08, 0.08))
    m = Mesh(); m.merge(k, w, 66); L.mesh(m, solid=False, name="KettleWindow"); L.light("fill", *bore(66, 12.5, 121.6), reach=13, energy=5.0, color="ffb060")


def shore(L):
    """Topside, enough of it: tussocks, stones, the survey posts, a path down to the rope."""
    rng = np.random.default_rng(12); m = Mesh(); g = lambda x, z: float(topside(np.array(x), np.array(z)))
    for k in range(420):
        x, z = rng.uniform(-110, -28), rng.uniform(-214, -134)
        if math.hypot(x - HOLE[0], z - HOLE[1]) < 9 or x < -109 or (abs(z + 174) < 2.4 and x < -70): continue
        y = min(ground(x + i, z + j, g(x, z)) for i, j in ((0, 0), (0.12, 0), (-0.12, 0), (0, 0.12), (0, -0.12))); s = rng.uniform(0.35, 0.9)
        for b in range(14):          # stalks that thin to nothing and hang over
            a = rng.uniform(0, 6.28); l = s * rng.uniform(0.55, 1.25); d = np.array([math.cos(a), 0, math.sin(a)]); side = np.array([-d[2], 0, d[0]]) * rng.uniform(-0.25, 0.25); lean, droop = rng.uniform(0.3, 0.85), rng.uniform(0.15, 0.55)
            t = np.linspace(0, 1, 5)[:, None]; m.tube(MAT + "grass", np.array([x, y - 0.2, z]) + d * 0.02 + (l + 0.15) * (d * lean * t ** 1.8 + side * t ** 2 + np.array([0, 1, 0]) * (t - droop * t ** 2.6)), [0.017, 0.016, 0.012, 0.007, 0.0008], 3, cap=False, squash=0.45)
    L.mesh(m, solid=False, name="Tussocks", far=90)
    for x, z, yaw in ((-84, -166, 20), (-96, -181, 200), (-60, -150, 100)):
        L.piece("survey_post", x, g(x, z) - 0.05, z, yaw, tilt=(6, -5))
    for k in range(16):
        x, z = rng.uniform(-108, -40), rng.uniform(-210, -138)
        if math.hypot(x - HOLE[0], z - HOLE[1]) > 11 and abs(z + 174) > 3: L.piece(("rock_a", "rock_c", "boulder")[k % 3], x, g(x, z) - 0.1, z, rng.uniform(0, 360), rng.uniform(0.7, 1.6)); L.pieces[-1]["drop"] = True
    # Posts and rope down the cliff
    x, z = -109.0, -174.0; y = g(x + 1.5, z); k = Mesh()
    for s in (-0.5, 0.5):
        k.beam("wood_wet", (x, y - 0.6, z + s), (x, y + 1.35, z + s), (0.14, 0.14), grime=0.3); way = smooth_path([(x, y + 1.2, z + s), (x - 1.5, y + 0.7, z + s), (x - 2.6, y - 1.5, z + s), (x - 3.0, y - 9, z + s)], 0.4); k.tube("rope", way, 0.03, 6)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])          # the rungs sit on the two ropes, however these run
    for d in np.arange(2.2, far[-1] - 1.6, 0.38): q = [float(np.interp(d, far, way[:, j])) for j in range(2)]; k.beam("wood_wet", (*q, z - 0.56), (*q, z + 0.56), (0.05, 0.07))
    L.mesh(k, solid=False, name="RopeWay"); L.settings["rope"] = [x, y, z]
