"""The camp on the beach, and what the storm left along the tide line. Everything here belongs to somebody."""
import math

import land
import numpy as np
import solids

X, Z = land.CAMP


def driftwood(L, x, z, length, yaw, seed, r=0.13):
    """A bleached trunk or branch, half sunk."""
    rng = np.random.default_rng(seed); t = np.linspace(0, 1, 9); a = math.radians(yaw); m = solids.Mesh()
    line = lambda ln, ang, o, up: np.stack([o[0] + np.cos(ang) * ln * t + rng.normal(0, 0.04, 9), o[1] + up * t + 0.10 * np.sin(t * 3), o[2] + np.sin(ang) * ln * t], 1)
    y = min(L.land.at(x, z), L.land.at(x + math.cos(a) * length, z + math.sin(a) * length)); p = line(length, a, (x, y + r * 0.55, z), 0.12)
    m.tube("wood", p, [r, r * 1.05, r * 0.8, r * 0.45], 9, bump=0.12, seed=seed)
    for k in range(3):
        i = 3 + 2 * k; m.tube("wood", line(length * rng.uniform(0.16, 0.3), a + rng.choice([-1, 1]) * rng.uniform(0.6, 1.1), p[min(i, 8)], rng.uniform(0.2, 0.7)), [r * 0.42, r * 0.12], 6, bump=0.1, seed=seed + k)
    L.mesh(m, solid=length > 1.6, name="Driftwood", far=110)


def float_(m, x, y, z, r, paint):
    m.lathe(paint, [(0, -r), (r * 0.7, -r * 0.72), (r, 0), (r * 0.7, r * 0.72), (0.05, r), (0.04, r * 1.25), (0, r * 1.25)], (x, y, z), solids.euler(38, x * 90, 20), 14, grime=0.4)


def net(L, x, z, yaw, seed, radius=1.1):
    """A heap of net with its floats still on."""
    rng = np.random.default_rng(seed); m = solids.Mesh(); y = L.land.at(x, z)
    for i in range(9):
        t = np.linspace(0, math.tau, 16); r = radius * (1 - 0.09 * i) * (1 + 0.16 * np.sin(t * 3 + i) + 0.1 * np.sin(t * 2 - i * 2))
        m.tube("rope", np.stack([x + r * np.cos(t), y + 0.035 + 0.035 * i + 0.05 * np.sin(t * 4 + i), z + r * 0.8 * np.sin(t)], 1), 0.03, 5, closed=False)
    for i in range(6):
        a = rng.uniform(0, math.tau); r = radius * rng.uniform(0.5, 1.15); px, pz = x + r * math.cos(a), z + r * 0.8 * math.sin(a); f = land.floor(L, px, pz); float_(m, px, y + 0.08 + 0.39 * (1 - r / radius) if r < radius * 0.8 and abs(y - f) < 0.12 else f + 0.09, pz, 0.12, rng.choice(["paint_orange", "paint_orange", "paint_yellow", "paint_teal"]))
    L.mesh(m, solid=False, name="Net", far=70)


def pots(L, x, z, yaw, n=4):
    """Lobster pots, stacked by somebody tidy."""
    m = solids.Mesh(); y = L.land.at(x, z); r = solids.yaw_matrix(yaw)
    for i in range(n):
        c = np.array([(i % 2) * 0.62 - 0.31, (i // 2) * 0.42, 0.04 * i]); m.box("wood", (0.56, 0.04, 0.86), (x, y + 0.03, z) + r @ c, yaw)
        for k in range(4):
            a = np.linspace(0, math.pi, 8); m.tube("wood_dark", (x, y + 0.04, z) + (c + np.stack([0.26 * np.cos(a), 0.36 * np.sin(a), np.full(8, -0.39 + 0.26 * k)], 1)) @ r.T, 0.014, 5)
        for a in (0.4, 0.9, 1.57, 2.2, 2.75):
            p = c + (0.26 * math.cos(a), 0.36 * math.sin(a), 0); m.rod("rope", (x, y + 0.04, z) + r @ (p - (0, 0, 0.4)), (x, y + 0.04, z) + r @ (p + (0, 0, 0.4)), 0.011, 5)
    L.mesh(m, solid=True, name="Pots", far=80)


def pole(m, x, y, z, h, r=0.045):
    m.tube("wood", [(x, y - 0.4, z), (x + 0.03, y + h * 0.5, z), (x, y + h, z)], [r, r * 0.8], 7, bump=0.05)


def shelter(L, x, z, yaw, w=3.6, d=2.8):
    """The Nellie's spare sail over four oars and a boathook."""
    m = solids.Mesh(); g = L.land; r = solids.yaw_matrix(yaw); y = g.at(x, z); hs = [2.25, 2.35, 1.35, 1.25]; c = [(-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2)]
    for (a, b), h in zip(c, hs):
        p = np.array([x, 0, z]) + r @ (a, 0, b); f = min(land.floor(L, p[0], p[2]), y); pole(m, p[0], f, p[2], y + h - f, 0.06)
    n = 12; u, v = np.meshgrid(np.linspace(0, 1, n + 1), np.linspace(0, 1, n + 1), indexing="ij")
    top = (hs[0] * (1 - u) + hs[1] * u) * (1 - v) + (hs[3] * (1 - u) + hs[2] * u) * v; sag = 0.34 * np.sin(np.pi * u) * np.sin(np.pi * v) + 0.03 * np.sin(u * 19) * v
    p = np.stack([(u - 0.5) * (w + 0.5), top - sag, (v - 0.5) * (d + 0.5)], -1).reshape(-1, 3) @ r.T + (x, y, z)
    i = np.arange(n * (n + 1)).reshape(n, n + 1)[:, :-1].ravel(); idx = np.concatenate([np.stack([i, i + 1, i + n + 2], 1), np.stack([i, i + n + 2, i + n + 1], 1)])
    nn = solids.normals(p, idx, np.tile((0, 1.0, 0), (len(p), 1))); uv = np.stack([u.ravel() * 3, v.ravel() * 3], 1)
    m.add("fabric_white", p, nn, idx, grime=0.3, uv=uv); m.add("fabric_white", p - (0, 0.012, 0), -nn, idx[:, ::-1], grime=0.6, uv=uv)
    L.mesh(m, solid=False, name="Shelter", far=160)


def camp(L):
    g = L.land; y = g.at(X, Z); s = L.spot(X, y, Z, 0, seed=5, ground=True)
    # Olwen's kitchen: the stove first, everything else within reach of it
    s.piece("vance_stove", -0.6, -2.2, 60, loose=0.1); s.piece("crate_wood", -2.1, -2.7, 14); s.piece("crate_wood_small", -2.0, -1.6, -20); s.piece("barrel_teal", -2.9, -1.9)
    s.piece("table_mess", 1.6, -0.6, 78, loose=0.2); s.piece("bench", 0.2, 1.9, 8); s.piece("chair", 3.4, 1.0, 230); s.piece("chair", -1.2, 1.6, 150); s.piece("chair_fallen", 4.2, -2.4, 40)
    L.node("Marker3D", (X - 0.6, y + 1.0, Z - 2.25), name="Stove"); campfire(L, X - 0.1, Z + 3.8)
    L.effect("steam", X - 0.55, y + 2.0, Z - 2.2, size=(0.25, 1.4, 0.25), amount=0.8)
    shelter(L, X - 3.7, Z - 5.8, 20); s.piece("vance_cot", -4.3, -5.8, 20); s.piece("vance_cot", -3.0, -5.4, 26); s.piece("tarp_covered", -5.4, -3.6, 70); s.piece("sketchbook", -3.4, -4.2, 20)
    shelter(L, X - 2.0, Z + 6.6, 158, 4.2, 3.0); s.piece("vance_rug", -2.0, 6.2, 70); s.piece("vance_cot", -3.0, 7.0, 74); s.piece("crate_wood_small", -0.8, 6.8, 12); s.piece("fork_box", 0.2, 7.3, 50)
    # Lights on oars, from the door to the table to the sea
    m = solids.Mesh(); posts = [(-6.0, 0.8), (-2.2, 0.2), (1.7, 1.9), (4.6, -1.8), (5.2, 4.6)]
    for a, b in posts: pole(m, X + a, g.at(X + a, Z + b), Z + b, max(2.7, y + 2.68 - g.at(X + a, Z + b)))
    L.mesh(m, solid=True, name="LampPoles", far=150)
    for (a, b), (c, d) in zip(posts, posts[1:-1]):
        l = math.dist((a, b), (c, d)); L.piece("string_lights", X + a, y + 2.6, Z + b, -math.degrees(math.atan2(d - b, c - a)), scale=(l / 4.0, 1, 1), collide=False)
    L.bars("LampArm", ("wood", (X - 2.35, y + 2.36, Z + 0.2), (X - 0.3, y + 2.36, Z + 0.2), 0.03), ("wood", (X - 2.2, y + 1.7, Z + 0.2), (X - 1.4, y + 2.36, Z + 0.2), 0.02))
    L.light("caged", X - 0.4, y + 2.3, Z + 0.2, energy=1.3, reach=7, color="ffb066", shadow="off")
    L.piece("washing_line", X + 5.0, y + 1.95, Z + 1.4, 82, collide=False); L.piece("washing_line", X + 5.35, y + 1.9, Z + 8.0, 96, collide=False)
    m = solids.Mesh(); pole(m, X + 5.45, g.at(X + 5.5, Z + 9.6), Z + 9.6, 2.2); L.mesh(m, solid=True, name="WashingPole")
    # What they carried up, and what they were asked to leave behind and did not
    s.piece("crate_stack", -5.6, 3.4, 100); s.piece("toolbox", -4.4, 3.0, 40); s.piece("radio_transmitter", -5.2, 5.6, 96, loose=0.1); s.piece("plant_pots", 2.4, -4.6, 170); s.piece("gas_bottles", -6.2, -0.6, 80)
    s.piece("pallet", 3.2, -5.6, 24); s.piece("sandbags", 4.8, -6.6, 118); s.piece("flashcards_line", 1.5, 2.6, 6, y=1.7)
    # Kit's cards hang between two canes
    c, k = math.cos(math.radians(6)), math.sin(math.radians(6)); L.bars("CardCanes", *[("wood", (X + 1.5 + s * c, land.floor(L, X + 1.5 + s * c, Z + 2.6 - s * k) - 0.3, Z + 2.6 - s * k), (X + 1.5 + s * c, y + 1.8, Z + 2.6 - s * k), 0.032) for s in (-0.86, 0.86)])
    # Kit's castle: the island in sand, with an eye. Nobody told Kit to put an eye on it.
    m = solids.Mesh(); cx, cz = X + 4.6, Z + 12.5; cy = g.at(cx, cz)
    for dx, dz, r, h in ((0, 0, 0.62, 0.36), (0.62, 0.2, 0.42, 0.26), (-0.6, 0.12, 0.44, 0.24), (1.05, 0.42, 0.28, 0.14), (-1.02, 0.3, 0.26, 0.12)):
        m.lathe("cardboard", [(r, -0.1), (r * 0.9, h * 0.4), (r * 0.6, h * 0.8), (r * 0.2, h), (0, h)], (cx + dx, cy, cz + dz), None, 18, grime=0.3)
    m.rock("bone", 0.10, (cx - 0.95, cy + 0.12, cz + 0.12), 0, 3); m.rod("wood", (cx, cy + 0.3, cz), (cx, cy + 0.9, cz), 0.012); m.box("paint_red", (0.24, 0.15, 0.01), (cx + 0.12, cy + 0.82, cz), 10)
    m.cyl("paint_red", 0.13, 0.22, (cx + 1.4, land.floor(L, cx + 1.4, cz - 0.6) + 0.06, cz - 0.6), solids.euler(80, 30, 0), 14); m.box("paint_blue", (0.13, 0.02, 0.18), (cx - 1.3, cy + 0.03, cz - 0.5), 30); m.rod("wood", (cx - 1.3, cy + 0.03, cz - 0.42), (cx - 1.2, cy + 0.05, cz - 0.1), 0.014)
    L.mesh(m, solid=False, name="Castle", far=60)
    L.set(lamb_chair, X + 7.4, g.at(X + 7.4, Z - 6.2), Z - 6.2, -80)


def campfire(L, x, z):
    """Lit for the smoke more than for the warmth: somebody else might be looking for them."""
    y = L.land.at(x, z); rng = np.random.default_rng(8); m = solids.Mesh()
    m.lathe("rubber", [(0.62, -0.06), (0.50, 0.035), (0.2, 0.06), (0, 0.06)], (x, y, z), None, 18)
    for i in range(11):
        a = math.tau * i / 11 + rng.normal(0, 0.05); m.rock("rock_prop", rng.uniform(0.11, 0.17), (x + 0.62 * math.cos(a), y + 0.05, z + 0.62 * math.sin(a)), 0, 20 + i)
    for i in range(6):
        a = math.tau * i / 6 + rng.normal(0, 0.15); p = np.array([math.cos(a), 0, math.sin(a)]); m.tube("wood" if i % 2 else "wood_dark", [(x, y, z) + p * 0.55 + (0, 0.06, 0), (x, y, z) - p * 0.05 + (0, 0.42, 0)], [0.05, 0.035], 7, bump=0.1, seed=i)
    L.mesh(m, solid=False, name="Campfire", far=120)
    L.node("TopsideFire", (x, y + 0.08, z), name="Fire")


def lamb_chair(s):
    """Lamb's shoes, together, and Lamb's chair, facing the water. The clipboard is under a stone."""
    s.piece("chair", 0, 0, 0, loose=0); s.piece("boots", 0.55, -0.15, 0, loose=0); s.piece("papers", 0.6, 0.45, 10); s.piece("rock_b", 0.6, 0.45, 40, y=0.01, scale=0.28)


def wreckage(L):
    """The Nellie's deck cargo, and the sea's own things, along the lines where the water stopped."""
    g = L.land; rng = np.random.default_rng(12)
    for i, (x, z, ln, yaw) in enumerate(((94, 24, 3.2, 70), (99, 5, 2.4, 20), (92, 36, 4.0, 100), (90, 63, 2.8, 60), (87, 74, 3.6, 95), (105, -34, 2.2, 40), (95, -46, 3.0, 80), (96, 66, 1.4, 10), (101, -1, 1.2, 130), (108, 12, 1.5, 60), (85, 84, 2.0, 30), (92, 51, 1.8, 140))): driftwood(L, x, z, ln, yaw, 40 + i, 0.09 + 0.02 * (ln > 2.5) + 0.03 * (ln > 3.1))
    for i, (x, z) in enumerate(((104, 30), (93, 8), (91, 70), (104, -9))): net(L, x, z, 0, 60 + i, 1.2 - 0.15 * i)
    pots(L, 87.8, 21.2, 80, 6); pots(L, 90.0, 23.4, 20, 3); pots(L, 101.5, -31.5, 130, 4)
    for n, x, z, yaw, tilt in (("crate_wood_broken", 105, 34, 30, None), ("crate_wood", 101, 27.5, 70, (18, 6)), ("barrel", 109, 38, 10, (88, 0)), ("crate_wood_small", 107.5, 21, 50, (12, -9)), ("barrel_teal", 98, 65.5, 120, (86, 0)), ("crate_wood_small", 101.8, 58.2, 12, (0, 14)),
            ("pallet", 103, 63, 60, (6, 4)), ("cable_reel", 95, 12.5, 30, None), ("sandbags", 88.5, 3.5, 100, None), ("crate_steel", 86, 20.2, 95, None), ("barrel_group", 82, 13.6, 10, None), ("minecart_tipped", 88.5, 13.5, 35, None)):
        L.piece(n, x, g.at(x, z) - (0.10 if tilt else 0.02) + (0.28 if tilt and tilt[0] > 80 else 0), z, yaw, tilt=tilt)
    m = solids.Mesh()
    for i in range(26):
        z = rng.uniform(-50, 88); x = 96 + 4 * math.sin(z / 14) + rng.uniform(-6, 9); y = g.at(x, z)
        if -2.3 < y < 1.0: float_(m, x, land.floor(L, x, z) + 0.07, z, rng.uniform(0.09, 0.2), rng.choice(["paint_orange", "paint_red", "paint_yellow", "glass_green"]))
    L.mesh(m, solid=False, name="Floats", far=90)
    # Wrack along the two high-water lines, last night's and this morning's
    for lo, hi, n in ((-0.10, 0.25, 34), (-1.9, -1.3, 60)):
        k = 0
        while k < n:
            z = 13 * round(rng.uniform(-4, 7)) + rng.normal(0, 1.8); x = rng.uniform(86, 114); y = g.at(x, z)
            if lo < y < hi:
                L.piece("kelp", x, land.floor(L, x, z) + 0.01, z, rng.uniform(0, 360), rng.uniform(0.3, 0.75), collide=False); k += 1
    for i in range(46):
        z = rng.uniform(-50, 90); x = rng.uniform(90, 112); y = g.at(x, z)
        if -2.4 < y < 0.5: L.piece(("pebbles", "pebbles", "shell_cluster", "rock_b")[i % 4], x, land.floor(L, x, z) - 0.03, z, rng.uniform(0, 360), rng.uniform(0.4, 1.0), collide=False)


def pools(L):
    for (x, z, a, b, _), y in zip(land.POOLS, L.land.pool):
        if y > land.SEA + 0.9: L.node("Marker3D", (x, float(y), z), name=f"Pool_{x}_{z}", groups=["tide_pool"], meta=dict(rx=a, rz=b))


def build(L):
    pools(L)
    camp(L); wreckage(L)
