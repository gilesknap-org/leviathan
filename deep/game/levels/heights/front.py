"""The front: promenade, beach, lake bed, pier with the arcade on it, the tunnel of love, the turnstile."""
import math

import numpy as np

from make import awning, ball, box, bulbs, cone, drum, grid, lamp_post, quad, rail, rod, steps, string, wall
from palette import M
from signs import sign
from sky import dome, edge
from solids import euler

BED = -1.6
WATER = -0.75
DECK = 0.6                    # the pier and the arcade
AX0, AZ0, AX1, AZ1 = 6.0, 22.0, 38.0, 42.0
ISLE = (-12.0, 29.0)          # the lifeguard's sandbank
GATE = 59.6                   # the gate in the turnstile
TX0, TZ0, TX1, TZ1 = -50.0, 25.0, -24.0, 44.0     # tunnel of love


def seabed(x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); ease = lambda a, b: np.clip((x - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((x - a) / (b - a), 0, 1))
    sea = z; z = z - 9.0 * ease(41, 46) - 3.6 * ease(-10, -6) * (1 - ease(10, 14)) - 9.5 * ease(21, 23) * (1 - ease(28, 30))      # where the sand runs further out
    y = np.interp(z, [5.0, 6.5, 14.0, 20.0], [-0.12, -0.12, -0.72, BED])
    y = y + 0.05 * np.sin(x * 0.9 + z * 0.4) * np.cos(z * 0.7 - x * 0.3) + 0.04 * np.sin(x * 2.3) * np.sin(z * 1.9)
    d = np.hypot(x - ISLE[0], (sea - ISLE[1]) * 1.1)
    return np.maximum(y, BED + 1.35 * np.clip(1.35 - d / 4.2, 0, 1) ** 0.8)


def build(L, B):
    ground(L, B); beach(L, B); turnstile(L, B); furniture(L, B); jetty(L, B); pier(L, B); arcade(L, B); tunnel(L, B)


def ground(L, B):
    p = B("prom", "stone"); low = -2.3
    for lo, hi in (((-54, -7), (62, 6)), ((-34, 6), (-14, 13)), ((-54, -15), (-34, -7)), ((-54, 6), (-34, 13)), ((44, 6), (62, 9.5)), ((-14, 6), (-9.6, 9))):
        box(p, "paving", (lo[0], low, lo[1]), (hi[0], 0, hi[1]), 0.01)
    # Coral kerb along the sea side
    for a, b, z in ((-9.6, 14, 6), (22, 28, 6), (42, 44, 6), (-34, -14, 13)):
        box(p, "coral", (a, -0.3, z), (b, 0.1, z + 0.3), 0.04)
    # Compass set in the prom before the cable car
    for i in range(16):
        a, b = math.pi * i / 8, math.pi * (i + 1) / 8; mid = (a + b) / 2; r = 2.6 if i % 2 == 0 else 1.7
        quad(p, ["coral", "sky", "butter", "jade"][i % 4], [(6, 0.012, 1), (6 + r * math.cos(b) * 0.4, 0.012, 1 + r * math.sin(b) * 0.4), (6 + r * math.cos(mid), 0.012, 1 + r * math.sin(mid)), (6 + r * math.cos(a) * 0.4, 0.012, 1 + r * math.sin(a) * 0.4)], (0, 1, 0))
    # Dodgem rink on the beach
    d = B("rink", "metal"); box(d, "navy", (28, low, 6), (42, 0.24, 17), 0.02); box(d, "steel", (28.5, 0.24, 6.6), (41.5, 0.3, 16.5), 0.01)
    r = B("rink_roof", "wood")
    for x in (28.4, 35, 41.6):
        for z in (6.4, 16.6):
            drum(r, ["red", "white"], 0.16, 0.24, 4.4, (x, 0, z), 10)
    box(r, "red", (27.6, 4.4, 5.6), (42.4, 4.7, 17.4), 0.05); box(r, "white", (27.4, 4.7, 5.4), (42.6, 4.95, 17.6), 0.05)
    for k in range(4):
        box(r, ["red", "white"][k % 2], (29 + k * 1.6, 4.95 + k * 0.3, 7 + k * 1.2), (41 - k * 1.6, 5.25 + k * 0.3, 16 - k * 1.2), 0.05)
    w = B("rink_mesh", "metal", solid=False)
    for x in np.arange(28.6, 41.5, 0.8):
        rod(w, "steel", (x, 4.3, 6.6), (x, 4.3, 16.4), 0.012, 4)
    for z in np.arange(6.8, 16.5, 0.8):
        rod(w, "steel", (28.6, 4.3, z), (41.4, 4.3, z), 0.012, 4)
    for x in np.arange(28.6, 41.5, 3.2):
        for z in np.arange(6.8, 16.5, 3.2):
            rod(w, "steel", (x, 4.3, z), (x, 4.42, z), 0.02, 5)
    for z in (5.4, 17.6):
        bulbs(w, [(27.6, 4.82, z), (42.4, 4.82, z)], 0.5)
    # Low bumpers, open at the middle of each side
    for a, b in (((28.4, 6.5), (33.2, 6.5)), ((36.8, 6.5), (41.6, 6.5)), ((28.4, 16.5), (33.2, 16.5)), ((36.8, 16.5), (41.6, 16.5)), ((28.4, 6.5), (28.4, 9.6)), ((28.4, 13.4), (28.4, 16.5)), ((41.6, 6.5), (41.6, 9.6)), ((41.6, 13.4), (41.6, 16.5))):
        wall(d, "butter", a, b, 0.24, 0.72, 0.3)


def beach(L, B):
    s = B("sand", "sand")
    xs, zs = np.arange(-62, 62.1, 1.0), np.concatenate([[4.5, 5.5], np.arange(6.5, 52, 1.0)])
    grid(s, "sand", xs, zs, seabed, holes=lambda x, z: z > edge(x=min(abs(x), 63), y=0) + 3.0 if abs(x) < 63 else True)
    L.water(-63, 9.5, 63, 52, WATER, "water", depth=0.9, shallow="74b8ae", deep="1d6079", clarity=0.6, foam_color="d4d8cc", foam=0.6, ripple=0.4, caustic_energy=0.3)
    for x0, x1 in ((-8.4, -4.8), (24, 27)):          # steps down to the sand
        steps(B("beach_steps", "stone"), "cream", (x0, -0.9, 6), (x1, 0, 8.2), "n", 4)


def turnstile(L, B):
    g = B("gate", "wood"); f = B("gate_trim", solid=False)
    # Hall between the staff passage and the light
    wall(g, "mint", (68, -2.2), (60, -2.2), 0, 4.2, 0.3); wall(g, "mint", (68, 2.2), (60, 2.2), 0, 4.2, 0.3); box(g, "cream", (59.8, 4.2, -2.6), (68, 4.5, 2.6)); box(g, "chequer", (59.8, -0.2, -2.2), (68.4, 0.005, 2.2))
    box(g, "coral", (60, 0, -2.07), (68, 0.9, -2.0)); box(g, "coral", (60, 0, 2.0), (68, 0.9, 2.07))
    # Arch over the way in, seen from the prom and passed under
    for s in (-1, 1):
        drum(g, ["coral", "white"], 0.55, 0, 6.2, (59.6, 0, s * 4.0), 16); ball(g, "butter", 0.75, (59.6, 6.8, s * 4.0))
        wall(g, "cream", (59.6, s * 2.3), (59.6, s * 3.6), 0, 5.4, 0.5); wall(g, "cream", (59.6, s * 4.4), (59.6, s * 9.4), 0, 5.0, 0.4)
        wall(g, "coral", (59.35, s * 4.4), (59.35, s * 9.4), 0, 0.9, 0.12)
    box(g, "butter", (59.2, 5.0, -4.2), (60.0, 6.6, 4.2), 0.06); box(g, "cream", (59.35, 4.4, -2.3), (59.85, 5.0, 2.3))
    for x in (59.12, 60.06):
        bulbs(f, [(x, 5.12, -3.4), (x, 6.48, -3.4), (x, 6.48, 3.4), (x, 5.12, 3.4), (x, 5.12, -3.4)], 0.34)
    box(g, "red", (56.4, 0, -4.2), (58.4, 1.0, -2.6)); box(g, "white", (56.3, 1.0, -4.3), (58.5, 1.08, -2.5))      # ticket desk
    awning(f, 56.3, 58.5, -2.55, 3.0, 1.1); [(rod(f, "white", (x, 1.06, -2.56), (x, 3.0, -2.56), 0.03, 8), rod(f, "white", (x, 2.98, -2.56), (x, 2.98, -4.2), 0.025, 6)) for x in (56.4, 58.4)]; wall(g, "red", (56.3, -4.2), (58.5, -4.2), 1.0, 3.2, 0.12)
    # The turnstile itself: one gap, one lane roped off
    for z in (-1.55, 0.95):
        box(g, "red", (58.6, 0, z), (59.8, 1.05, z + 0.6), 0.05); box(g, "brass", (58.55, 1.05, z - 0.04), (59.85, 1.1, z + 0.64), 0.02)
    # Bars from the counters up to the beam. Between them hangs the gate that lets in and not out (rides.gate, gate.gd)
    for s in (-1, 1):
        z0, z1 = sorted((s * 0.97, s * 2.04)); lattice(f, GATE, z0, z1, 1.1, 4.4); B.block((GATE - 0.06, 1.1, z0), (GATE + 0.06, 4.4, z1), "metal")
        sign(f, "no_exit", (GATE - 0.085, 1.85, s * 1.52), yaw=90, back="butter")


def lattice(m, x, z0, z1, y0, y1, step=0.17):
    """A folding gate's bars, across the way in: uprights, and crosses riveted to them."""
    n = max(2, round((z1 - z0) / step)); zs = np.linspace(z0, z1, n + 1)
    for z in zs:
        rod(m, "brass", (x, y0, z), (x, y1, z), 0.014, 6)
    rows = max(1, round((y1 - y0) / 0.62)); ys = np.linspace(y0 + 0.06, y1 - 0.06, rows + 1)
    for a, b in zip(ys, ys[1:]):
        for z, w in zip(zs, zs[1:]):
            rod(m, "steel", (x - 0.012, a, z), (x - 0.012, b, w), 0.007, 5); rod(m, "steel", (x + 0.012, b, z), (x + 0.012, a, w), 0.007, 5)
    for y in (y0 + 0.02, y1 - 0.02):
        box(m, "brass", (x - 0.02, y - 0.02, z0), (x + 0.02, y + 0.02, z1), 0.004)


def furniture(L, B):
    f = B("front_rails", "metal"); a = B("front_air", solid=False)
    rail(f, [(-9.7, 0, 6.15), (-9.7, 0, 9)]); rail(f, [(-9.6, 0, 6.15), (-8.5, 0, 6.15)]); rail(f, [(-4.7, 0, 6.15), (1, 0, 6.15)]); rail(f, [(11, 0, 6.15), (13.8, 0, 6.15)]); rail(f, [(22.2, 0, 6.15), (23.8, 0, 6.15)]); rail(f, [(42.2, 0, 6.15), (43.9, 0, 6.15), (43.9, 0, 9.4)])
    rail(f, [(-34, 0, 12.9), (-28.6, 0, 12.9)]); rail(f, [(-19.4, 0, 12.9), (-14.1, 0, 12.9)]); rail(f, [(-54, 0, 12.9), (-51.6, 0, 12.9)]); rail(f, [(-48.2, 0, 12.9), (-34, 0, 12.9)])
    for x in (-33, -20, -7, 13, 26, 39, 52):
        lamp_post(f, x, 5.0 if not 1 < x < 11 else 4.6)
        lamp_post(f, x + 5, -5.6)
    for i, x in enumerate((-33, -20, -7, 13, 26, 39)):
        string(a, (x, 3.9, 5.0), (x + 5, 3.9, -5.6), 1.1); string(a, (x + 5, 3.9, -5.6), (x + 13 if x != -7 else 13, 3.9, 5.0), 1.3)
    string(a, (52, 3.9, 5.0), (57, 3.9, -5.6), 1.1)
    planters(B, [(-37.6, -8.6), (-15, -5.9), (-3, 4.4), (15.6, -6.0), (26, -6.3), (38.6, -6.3), (46.6, -6.3), (45.4, 4.4)])
    for x, z, y in ((-27, 3.6, 0), (-5, -3.6, 180), (21, 3.2, 0), (35, -3.2, 180), (47, 3.4, 0)):
        bench(B, x, z, y)
    kiosk(B, 24.8, 3.0)
    bandstand(B, 6.0, 10.2)
    helter(B, 50.0, 14.5)


def planters(B, spots):
    p = B("planters", "stone"); g = B("palms", solid=False)
    for i, (x, z) in enumerate(spots):
        drum(p, ["coral", "white"], 0.85, 0, 0.7, (x, 0, z), 16, 1.0); p.lathe(M("white"), [(0, 0.55), (0.98, 0.62), (1.08, 0.7), (1.0, 0.76), (0, 0.72)], (x, 0, z), seg=20, wear=0.1)
        # Tin palm: the trunk is painted pipe, the fronds are pressed sheet
        lean = 0.35 * math.sin(i * 2.1); path = [(x, 0.6, z), (x + lean * 0.4, 2.2, z), (x + lean, 3.9, z + 0.1)]
        g.tube(M("timber"), path, [0.17, 0.11], 10); top = np.array(path[-1])
        p.rod(M("timber"), (x, 0.6, z), (x + lean, 3.9, z + 0.1), 0.12, 6)
        for k in range(9):
            t = 2 * math.pi * k / 9 + i; d = np.array([math.cos(t), 0, math.sin(t)]); w = np.array([-math.sin(t), 0, math.cos(t)]) * 0.27
            a, b, c = top, top + d * 1.0 + (0, 0.32, 0), top + d * 2.0 - (0, 0.55, 0)
            quad(g, "jade" if k % 2 else "green", [a - w * 0.3, b - w, b + (0, 0.12, 0), a], (0, 1, 0), both=True); quad(g, "jade" if k % 2 else "green", [a, b + (0, 0.12, 0), b + w, a + w * 0.3], (0, 1, 0), both=True)
            quad(g, "green" if k % 2 else "jade", [b - w, c, b + (0, 0.12, 0)], (0, 1, 0), both=True); quad(g, "green" if k % 2 else "jade", [b + (0, 0.12, 0), c, b + w], (0, 1, 0), both=True)
        for k in range(3):
            ball(g, "orange", 0.14, top + (0.2 * math.cos(k * 2.1), -0.16, 0.2 * math.sin(k * 2.1)), detail=1)


def bench(B, x, z, yaw):
    m = B("benches", "wood"); r = euler(y=yaw)
    at = lambda p: r @ np.array(p, float) + (x, 0, z)
    for i in range(4):
        m.box(M(["coral", "white"][i % 2]), (2.2, 0.05, 0.12), at((0, 0.47, -0.2 + i * 0.14)), r)
    for i in range(3):
        m.box(M(["white", "coral"][i % 2]), (2.2, 0.12, 0.05), at((0, 0.66 + i * 0.15, 0.32 + i * 0.03)), r)
    for s in (-0.95, 0.95):
        m.box(M("jade"), (0.08, 0.47, 0.6), at((s, 0.235, 0.07)), r); m.box(M("jade"), (0.08, 0.6, 0.06), at((s, 0.75, 0.33)), r)


def kiosk(B, x, z):
    """The ice-cream kiosk: a cornet four metres high."""
    m = B("kiosk", "wood"); a = B("kiosk_air", solid=False)
    drum(m, ["rose", "white"], 1.7, 0, 1.05, (x, 0, z), 20); m.lathe(M("white"), [(0, 1.05), (1.95, 1.05), (1.95, 1.13), (0, 1.13)], (x, 0, z), seg=24, wear=0.1)
    for k in range(6):
        t = 2 * math.pi * k / 6 + 0.5; rod(m, "white", (x + 1.55 * math.cos(t), 1.1, z + 1.55 * math.sin(t)), (x + 1.55 * math.cos(t), 2.6, z + 1.55 * math.sin(t)), 0.06, 8)
    drum(a, ["pink", "white"], 2.3, 2.45, 3.0, (x, 0, z), 20, 1.5)
    m.lathe(M("cream"), [(0, 2.55), (1.6, 2.6), (1.5, 2.95), (0, 3.0)], (x, 0, z), seg=20, wear=0)
    m.lathe(M("orange"), [(0.25, 3.0), (0.75, 4.6), (0.85, 4.65), (0.8, 4.8), (0, 4.8)], (x, 0, z), seg=18, wear=0)
    for k, (c, r, y) in enumerate((("rose", 0.85, 5.15), ("mint", 0.7, 6.0), ("butter", 0.5, 6.65))):
        ball(a, c, r, (x, y, z), (1, 0.85, 1)); bulbs(a, [(x + (r + 0.02) * math.cos(t), y - 0.1, z + (r + 0.02) * math.sin(t)) for t in np.linspace(0, 6.1, 14)], 0.6, 0.04)
    ball(a, "red", 0.2, (x, 7.2, z)); m.box(M("timber"), (0.18, 1.7, 0.18), (x + 0.75, 5.9, z), euler(z=-24))


def bandstand(B, x, z):
    m = B("bandstand", "wood"); a = B("bandstand_air", solid=False); r = 3.7
    m.lathe(M("jade"), [(0, -1.4), (r, -1.4), (r, 0.42), (0, 0.42)], (x, 0, z), seg=8, wear=0.1); m.lathe(M("deck"), [(0, 0.42), (r - 0.12, 0.42), (r - 0.12, 0.46), (0, 0.46)], (x, 0, z), seg=8, wear=0)
    steps(m, "cream", (x - 1.2, 0, z - r - 0.9), (x + 1.2, 0.46, z - r + 0.4), "s", 3)
    pts = [np.array([x + (r - 0.25) * math.cos(2 * math.pi * k / 8), 0.44, z + (r - 0.25) * math.sin(2 * math.pi * k / 8)]) for k in range(8)]
    for k, p in enumerate(pts):
        m.cyl(M("white"), 0.09, 3.15, p, seg=10); q = pts[(k + 1) % 8]
        if k not in (5, 6):
            rail(m, [p, q], top="coral", h=0.85, post=0.9)
        string(a, p + (0, 2.9, 0), q + (0, 2.9, 0), 0.25, 0.35, kind="flags", size=0.18)
    for k in range(8):
        t0, t1 = 2 * math.pi * k / 8, 2 * math.pi * (k + 1) / 8; c = ["coral", "cream"][k % 2]
        ring = lambda R, y, t: (x + R * math.cos(t), y, z + R * math.sin(t))
        for (ra, ya), (rb, yb) in (((r + 0.5, 3.3), (2.0, 4.1)), ((2.0, 4.1), (0.5, 5.3)), ((0.5, 5.3), (0, 5.8))):
            quad(m, c, [ring(ra, ya, t0), ring(ra, ya, t1), ring(rb, yb, t1), ring(rb, yb, t0)] if rb else [ring(ra, ya, t0), ring(ra, ya, t1), ring(0, yb, 0)], (math.cos((t0 + t1) / 2), 1, math.sin((t0 + t1) / 2)), both=True)
        quad(m, "white", [ring(r + 0.5, 3.3, t0), ring(r + 0.5, 3.3, t1), ring(r + 0.5, 3.05, t1), ring(r + 0.5, 3.05, t0)], (math.cos((t0 + t1) / 2), 0, math.sin((t0 + t1) / 2)), both=True)
    ball(a, "gold", 0.28, (x, 6.0, z)); bulbs(a, [(x + (r + 0.52) * math.cos(t), 3.18, z + (r + 0.52) * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 9)], 0.42)


SLIDE = []         # the chute's centre line, for the ride script
HELTER_LADDER = [] # its foot and yaw, for play.py


def helter(B, x, z):
    """Helter-skelter: stairs inside, chute outside. The chute's line goes to the ride script."""
    m = B("helter", "wood"); a = B("helter_air", solid=False); top = 7.2; r0, r1 = 2.5, 1.7; n = 20
    base = -1.6
    door = 14                                                            # panel left out, facing the prom
    for i in range(n):
        t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; mid = (t0 + t1) / 2
        lo = 2.6 if i in (door, door + 1) else base
        R = lambda y: r0 + (r1 - r0) * max(y, 0) / top
        p = [(x + R(lo) * math.cos(t0), lo, z + R(lo) * math.sin(t0)), (x + R(lo) * math.cos(t1), lo, z + R(lo) * math.sin(t1)), (x + r1 * math.cos(t1), top, z + r1 * math.sin(t1)), (x + r1 * math.cos(t0), top, z + r1 * math.sin(t0))]
        quad(m, ["coral", "butter", "sky", "white"][i % 4], p, (math.cos(mid), 0, math.sin(mid)), both=True)
    m.lathe(M("cream"), [(0, base), (r0, base), (r0, 0.02), (0, 0.02)], (x, 0, z), seg=20, wear=0)
    # Way in from the prom
    box(m, "deck", (x - 1.6, -0.3, 9.3), (x + 1.6, 0.02, z - 1.9))
    # Ladder well is a node; the top deck has a hole for it
    # It faces the middle of its hole squarely and stands off the wall far enough that both rails clear the slope up to the top, held by brackets
    u = math.radians(198); o, s = np.array([math.cos(u), 0, math.sin(u)]), np.array([-math.sin(u), 0, math.cos(u)]); c = np.array([x, 0, z])
    HELTER_LADDER[:] = [tuple((c + o * 1.42 + (0, 0.02, 0)).tolist()), math.degrees(math.atan2(-o[0], -o[2]))]
    for y in (0.65, 2.55, 4.45, 6.35):
        for e in (-0.26, 0.26):
            rod(a, "steel", c + o * 1.5 + s * e + (0, y, 0), c + o * (r0 + (r1 - r0) * y / top - 0.03) + s * e + (0, y, 0), 0.018, 6)
    for i in range(n):
        t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n
        ring = lambda R, t, y: (x + R * math.cos(t), y, z + R * math.sin(t))
        if 9 <= i <= 12:                                                  # hole for the ladder, with a lip to step off on to
            for yy, nn in ((top, 1), (top - 0.1, -1)):
                quad(m, "deck", [ring(1.62, t0, yy), ring(1.62, t1, yy), ring(2.3, t1, yy), ring(2.3, t0, yy)], (0, nn, 0))
            continue
        quad(m, "deck", [ring(2.3, t0, top), ring(2.3, t1, top), ring(0.0, 0, top)], (0, 1, 0)); quad(m, "white", [ring(2.3, t0, top - 0.1), ring(2.3, t1, top - 0.1), ring(0.0, 0, top - 0.1)], (0, -1, 0))
    for i in range(8):
        t = 2 * math.pi * i / 8 + 0.2; p = np.array([x + 2.2 * math.cos(t), top, z + 2.2 * math.sin(t)]); m.cyl(M("white"), 0.07, 2.6, p, seg=8)
        if i not in (0, 7):
            q = np.array([x + 2.2 * math.cos(t + math.pi / 4), top, z + 2.2 * math.sin(t + math.pi / 4)]); rail(m, [p, q], h=0.9, post=0.9, top="coral")
    for i in range(16):
        t0, t1 = 2 * math.pi * i / 16, 2 * math.pi * (i + 1) / 16
        quad(m, ["red", "white"][i % 2], [(x + 2.7 * math.cos(t0), top + 2.2, z + 2.7 * math.sin(t0)), (x + 2.7 * math.cos(t1), top + 2.2, z + 2.7 * math.sin(t1)), (x, top + 4.6, z)], (math.cos(t0), 1, math.sin(t0)), both=True)
    ball(a, "gold", 0.3, (x, top + 4.8, z)); bulbs(a, [(x + 2.72 * math.cos(t), top + 2.15, z + 2.72 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 17)], 0.42)
    # Chute: two turns out on to the sand
    turns, steps_ = 2.0, 90; line = []
    for i in range(steps_ + 1):
        u = i / steps_; t = 0.0 - 2 * math.pi * turns * u; y = top + 0.05 - (top + 0.5) * u; R = r0 + (r1 - r0) * max(y, 0) / top + 0.62
        line.append((x + R * math.cos(t), y, z + R * math.sin(t), t))
    for (ax, ay, az, t0), (bx, by, bz, t1) in zip(line, line[1:]):
        o0, o1 = np.array([math.cos(t0), 0, math.sin(t0)]), np.array([math.cos(t1), 0, math.sin(t1)]); p, q = np.array([ax, ay, az]), np.array([bx, by, bz])
        quad(m, "butter", [p - o0 * 0.55, q - o1 * 0.55, q + o1 * 0.5, p + o0 * 0.5], (0, 1, 0), both=True)
        quad(m, "coral", [p + o0 * 0.5, q + o1 * 0.5, q + o1 * 0.62 + (0, 0.45, 0), p + o0 * 0.62 + (0, 0.45, 0)], -o0, both=True)
    SLIDE.clear(); SLIDE.extend([[round(float(c), 3) for c in p[:3]] for p in line[::3]])


def jetty(L, B):
    """Where the swans call. The far end is a step lower, to match the boats."""
    d = B("jetty", "wood"); box(d, "deck", (-14, -0.25, 9), (-9.6, 0, 15)); box(d, "deck", (-14, -0.5, 15), (-9.6, -0.22, 17.3))
    for x in (-13.8, -9.8):
        for z in (10, 13.5, 17.0):
            d.cyl(M("jade"), 0.13, 2.6 if z > 14 else 2.0, (x, -1.75, z), seg=8); ball(d, "white", 0.17, (x, 0.9 if z > 14 else 0.3, z))
    rail(d, [(-13.9, 0, 13.2), (-13.9, 0, 15)]); rail(d, [(-9.7, 0, 9), (-9.7, 0, 15)])


def pier(L, B):
    d = B("pier", "wood")
    steps(d, "deck", (14, -0.2, 6), (22, DECK, 7.6), "s", 4)
    box(d, "deck", (14, DECK - 0.3, 7.6), (22, DECK, AZ0)); box(d, "deck_z", (3, DECK - 0.3, AZ0), (AX1 + 1, DECK, AZ1 + 1.5))
    for x in (14.3, 21.7):
        for z in np.arange(9, 22, 4.2):
            d.cyl(M("jade"), 0.17, 2.4, (x, -2.1, z), seg=10)
    for x in np.arange(3.6, 39, 5.7):
        for z in np.arange(22.6, 43.6, 5.1):
            if not (7.5 < x < 12 and z > 36):
                d.cyl(M("jade"), 0.19, 2.4, (x, -2.1, z), seg=10)
    for z in np.arange(9, 22, 4.2):
        d.beam(M("jade"), (14.3, -1.4, z), (21.7, 0.2, z), (0.1, 0.1))
    r = B("pier_rails", "metal"); rail(r, [(14.1, DECK, 7.8), (14.1, DECK, AZ0 - 0.1), (3.2, DECK, AZ0 + 0.1), (3.2, DECK, 30)]); rail(r, [(21.9, DECK, 7.8), (21.9, DECK, AZ0 - 0.1)]); rail(r, [(3.2, DECK, 34), (3.2, DECK, AZ1 + 1.3), (AX1 + 0.8, DECK, AZ1 + 1.3), (AX1 + 0.8, DECK, AZ0 + 0.1), (AX1, DECK, AZ0 + 0.1)])
    for x in (14.1, 21.9):
        for z in (10, 15, 20):
            lamp_post(r, x, z, DECK, 3.0, "coral")
    a = B("pier_air", solid=False)
    for z in (10, 15, 20):
        string(a, (14.22, DECK + 3.2, z), (21.78, DECK + 3.2, z), 0.55, kind="party")
    steps(d, "deck", (0.6, WATER - 0.9, 30.6), (3.2, DECK, 33.4), "e", 8)            # down to the water, west side


def arcade(L, B):
    w = B("arcade", "wood"); a = B("arcade_air", solid=False); y0, y1 = DECK, DECK + 5.0
    y = y0
    # Outside walls: door on the pier, side door to the west deck
    wall(w, "butter", (AX0, AZ0), (AX1, AZ0), y0, y1, 0.4, [(9.5, 14.5, 0, 3.2)], "coral"); wall(w, "butter", (AX0, AZ1), (AX1, AZ1), y0, y1, 0.4)
    wall(w, "butter", (AX0, AZ0), (AX0, AZ1), y0, y1, 0.4, [(8.8, 11.2, 0, 2.6)], "coral"); wall(w, "butter", (AX1, AZ0), (AX1, AZ1), y0, y1, 0.4)
    # Black lining, carpet, ceiling
    for p, q in (((AX0 + 0.27, AZ0 + 0.27), (AX0 + 9.5, AZ0 + 0.27)), ((AX0 + 14.5, AZ0 + 0.27), (AX1 - 0.27, AZ0 + 0.27)), ((AX0 + 0.27, AZ1 - 0.27), (AX1 - 0.27, AZ1 - 0.27)), ((AX1 - 0.27, AZ0 + 0.27), (AX1 - 0.27, AZ1 - 0.27)), ((AX0 + 0.27, AZ0 + 0.27), (AX0 + 0.27, 30.7)), ((AX0 + 0.27, 33.3), (AX0 + 0.27, AZ1 - 0.27))):
        wall(w, "plum", p, q, y0, y1, 0.08)
    hole = (9, 39, 11, 41)                                                # trapdoor to the piles
    for lo, hi in (((AX0, AZ0), (AX1, hole[1])), ((AX0, hole[1]), (hole[0], AZ1)), ((hole[2], hole[1]), (AX1, AZ1)), ((hole[0], hole[3]), (hole[2], AZ1))):
        box(w, "carpet", (lo[0], y0, lo[1]), (hi[0], y0 + 0.03, hi[1]), 0.005)
    box(w, "ink", (AX0, y1, AZ0), (AX1, y1 + 0.3, AZ1))
    # Gallery wall with its wide mouth, and the cashier's wall
    wall(w, "ink", (26, AZ0 + 0.2), (26, AZ1 - 0.2), y0, y1, 0.3, [(1.4, 6.0, 0, 3.4), (18.0, 19.4, 0, 2.4)], "gold")
    wall(w, "ink", (AX0 + 0.2, 37), (26, 37), y0, y1, 0.3, [(8.6, 10.6, 0, 2.5)], "gold")
    for x in (12, 18):                                                    # mirrored columns: cover
        box(w, "gold", (x - 0.45, y0, 28.6), (x + 0.45, y1, 29.5), 0.05); box(w, "ink", (x - 0.4, y0 + 0.4, 28.55), (x + 0.4, y1 - 0.4, 29.55), 0.02)
    # Shooting gallery: counter, side cheeks, stage steps
    box(w, "red", (26.6, y0, 28.2), (37.4, y0 + 0.95, 28.7), 0.04); box(w, "gold", (26.4, y0 + 0.95, 28.1), (37.5, y0 + 1.03, 28.85), 0.03)
    for i in range(3):
        box(w, ["navy", "jade", "navy"][i], (26.6, y0, 33.5 + i * 2.2), (37.4, y0 + 0.5 + i * 0.75, 35.7 + i * 2.2), 0.03)
        for k in range(18):
            x = 26.7 + k * 0.6; ball(a, ["sky", "white"][i % 2], 0.32, (x + 0.3, y0 + 0.5 + i * 0.75, 33.45 + i * 2.2), (1, 0.7, 0.2), 1)
    # Front: the great sign and three arches of bulbs
    f = AZ0 - 0.25
    wall(w, "coral", (AX0 + 4, AZ0), (AX1 - 4, AZ0), y1, y1 + 3.0, 0.5); wall(w, "butter", (AX0 + 7, AZ0), (AX1 - 7, AZ0), y1 + 3.0, y1 + 4.2, 0.5)
    for s in (AX0 + 2, AX1 - 2):
        drum(w, ["coral", "butter"], 1.9, y0, y1 + 1.6, (s, 0, AZ0), 20); a.lathe(M("jade"), [(2.1, y1 + 1.6), (2.0, y1 + 2.6), (1.3, y1 + 3.6), (0.2, y1 + 4.4), (0.12, y1 + 5.6), (0, y1 + 5.7)], (s, 0, AZ0), seg=20, wear=0); ball(a, "gold", 0.3, (s, y1 + 5.8, AZ0))
        bulbs(a, [(s + 2.05 * math.cos(t), y1 + 1.55, AZ0 + 2.05 * math.sin(t)) for t in np.linspace(math.pi, 2 * math.pi, 9)], 0.4)
    for h in (y1 + 0.2, y1 + 2.8):
        bulbs(a, [(AX0 + 4.2, h, f), (AX1 - 4.2, h, f)], 0.42)
    for c in (18.0,):
        bulbs(a, [(c + 2.9 * math.cos(t), y0 + 0.2 + 3.7 * math.sin(t), f) for t in np.linspace(0, math.pi, 20)], 0.36, 0.07)
    # Neon on the lining
    n = B("arcade_neon", solid=False)
    for c, h, x0, x1 in (("neon_pink", 3.9, AX0 + 0.6, 25.6), ("neon_blue", 4.1, AX0 + 0.6, 25.6)):
        rod(n, c, (x0, y0 + h, AZ0 + 0.34), (x1, y0 + h, AZ0 + 0.34), 0.035, 6); rod(n, c, (x0, y0 + h, 36.82), (x1, y0 + h, 36.82), 0.035, 6); rod(n, c, (25.82, y0 + h, AZ0 + 0.34), (25.82, y0 + h, 36.82), 0.035, 6)
    rod(n, "neon_yellow", (26.1, y0 + 3.6, 28.1), (37.7, y0 + 3.6, 28.1), 0.04, 6); [rod(n, "steel", (x, y0 + 3.6, 28.1), (x, y1 + 0.02, 28.1), 0.012, 5) for x in (28.4, 31.0, 33.6, 36.2)]; rod(n, "neon_green", (37.65, y0 + 3.6, 28.2), (37.65, y0 + 3.6, 41), 0.035, 6)


def tunnel(L, B):
    """A plaster castle on piles in the lake. A channel goes in at one gate, round an island, and out at the other."""
    w = B("castle", "stone"); a = B("castle_air", solid=False); low, top = -2.2, 4.6
    gates = [(2.6, 6.4, low + 0.0, 5.4), (13.6, 17.4, low + 0.0, 5.4)]           # along the east front, from z = 25
    wall(w, "rose", (TX1, TZ0), (TX1, TZ1), low, top + 1.4, 0.5, [(s, e, 0, 5.0) for s, e, _, _ in gates], "white")
    wall(w, "rose", (TX0, TZ0), (TX1, TZ0), low, top, 0.5, [(5.4, 7.0, 2.2, 4.6)], "white"); wall(w, "rose", (TX0, TZ0), (TX0, TZ1), low, top, 0.5); wall(w, "rose", (TX0, TZ1), (TX1, TZ1), low, top, 0.5)
    box(w, "ink", (TX0, top, TZ0), (TX1, top + 0.3, TZ1))
    for k in range(9):
        z = TZ0 + 0.6 + k * 2.12; box(w, "rose", (TX1 - 0.3, top + 1.4, z), (TX1 + 0.3, top + 2.2, z + 1.1))
    for x, z, h in ((TX1, TZ0, 8.4), (TX1, TZ1 - 0.2, 8.4), (TX1, 34.5, 10.0), (TX0 + 11, TZ0 + 0.4, 7.4)):
        drum(w, ["pink", "rose"], 1.5, low, h, (x, 0, z), 18); cone(w, "lilac", 2.0, 3.2, (x, h, z), 18); ball(a, "gold", 0.24, (x, h + 3.3, z)); w.lathe(M("white"), [(1.5, h - 0.5), (1.8, h - 0.4), (1.8, h), (1.5, h)], (x, 0, z), seg=18, wear=0)
    # Lining and the island
    for p, q in (((TX0 + 0.3, TZ0 + 0.3), (TX0 + 5.4, TZ0 + 0.3)), ((TX0 + 7.0, TZ0 + 0.3), (TX1 - 0.3, TZ0 + 0.3)), ((TX0 + 0.3, TZ0 + 0.3), (TX0 + 0.3, TZ1 - 0.3)), ((TX0 + 0.3, TZ1 - 0.3), (TX1 - 0.3, TZ1 - 0.3)), ((TX1 - 0.3, 31.8), (TX1 - 0.3, 38.2))):
        wall(w, "ink", p, q, low, top, 0.08)
    box(w, "lilac", (-41, low, 32.4), (-27, 0.15, 37.4), 0.05); box(w, "carpet", (-40.9, 0.15, 32.5), (-27.1, 0.19, 37.3), 0.01)
    # Scenery on the island: screens to lose a hunter behind
    for x0, x1, z in ((-39.5, -36.4, 35.8), (-33.4, -30.6, 34.0)):
        wall(w, "ink", (x0, z), (x1, z), 0.15, 3.6, 0.2)
    # Service ledge round the outside, a step above the water
    box(w, "timber", (TX0 + 0.3, -0.5, TZ0 + 0.3), (TX1 - 0.3, -0.2, TZ0 + 1.9)); box(w, "timber", (TX0 + 0.3, -0.5, TZ0 + 1.9), (TX0 + 1.9, -0.2, TZ1 - 0.3)); box(w, "timber", (TX0 + 1.9, -0.5, TZ1 - 1.9), (TX1 - 0.3, -0.2, TZ1 - 0.3))
    # Slipways, so that whatever falls in can walk out: two for the island, one for the ledge
    for a_, b_, wide in (((-27.05, 0.15, 34.9), (-24.7, -1.65, 34.9), 2.6), ((-40.95, 0.15, 34.9), (-43.3, -1.65, 34.9), 2.6), ((-30, -0.18, 26.93), (-30, -1.65, 28.85), 2.4)):
        a_, b_ = np.array(a_), np.array(b_); d_ = (b_ - a_) / np.linalg.norm(b_ - a_); s_ = np.cross((0, 1.0, 0), d_) * wide / 2; up = (0, 0.0, 0)
        quad(w, "timber", [a_ - s_, a_ + s_, b_ + s_, b_ - s_], (0, 1, 0), both=True); L.slope(a_, b_, wide, 0.15, "wood")
    # Staff way in: boardwalk along the sky from the wheel
    box(w, "deck", (-51.4, -0.35, 13.0), (-48.4, 0.0, 22.2)); box(w, "deck", (-51.4, -0.35, 22.2), (-42.6, 0.0, TZ0 - 0.2)); rail(B("castle_rails", "metal"), [(-48.3, 0, 13), (-48.3, 0, 22.1), (-42.8, 0, 22.1), (-42.8, 0, 24.6)])
    for k in range(7):                                                    # the rail stands on brackets at the edge of the boards
        box(a, "mint", (-48.45, -0.2, 13 + 9.1 * k / 6 - 0.05), (-48.25, 0.03, 13 + 9.1 * k / 6 + 0.05), 0.01)
    for k in range(4):
        x = -48.3 + 5.5 * k / 3; box(a, "mint", (x - 0.05, -0.2, 22.05), (x + 0.05, 0.03, 22.25), 0.01)
    steps(w, "timber", (-44.6, -0.6, TZ0 - 0.2), (-43.0, 0.0, TZ0 + 0.5), "n", 2)
    for z in (15, 19, 23):
        w.cyl(M("jade"), 0.15, 2.0, (-48.6, -2.1, z), seg=8)
    n = B("castle_neon", solid=False)
    for i, (x, z, r) in enumerate(((-30, 25.37, 0.7), (-36, 25.37, 0.5), (-41, 25.37, 0.8), (-49.63, 29, 0.6), (-49.63, 34.8, 0.9), (-49.63, 40, 0.5), (-42, 43.63, 0.7), (-35, 43.63, 0.9), (-29, 43.63, 0.6), (-38, 35.67, 0.9), (-32, 33.87, 0.8))):
        heart(n, "neon_pink" if i % 2 else "neon_red", x, 2.4, z, r, 90 if x < -49 else 0)
    # East front: a heart over each gate, bulbs along the battlements
    for z in (29.5, 40.5):
        heart(n, "neon_pink", TX1 + 0.28, 4.6, z, 1.0, 90)
        bulbs(a, [(TX1 + 0.36, 0.2 + 3.0 * math.sin(t), z + 2.2 * math.cos(t)) for t in np.linspace(0, math.pi, 14)], 0.4)
    bulbs(a, [(TX1 + 0.36, top + 1.3, TZ0 + 1.6), (TX1 + 0.36, top + 1.3, TZ1 - 1.6)], 0.5)


def heart(m, mat, x, y, z, r, yaw):
    t = np.linspace(0, 2 * math.pi, 26); p = np.stack([16 * np.sin(t) ** 3, 13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)], 1) * r / 16
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    m.tube(M(mat), [(x + a * c, y + b, z + a * s) for a, b in p], 0.04, 6)
