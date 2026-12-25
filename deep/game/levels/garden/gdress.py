"""What grows in the Garden and the light it gives. gbody.py carves the ground behind it, gbloom.py makes the plants."""
import math

import numpy as np

import gbloom
import gbody
import membranes
import solids
from gbloom import LAMP, PETAL, RIB, STALK, VEIL, ours
from membranes import Walls, curtain, strand
from tissue import ring_at

OWN = "../../levels/garden/props/"
GAIN = 0.60                     # all fill lights at once
SKYSHEET = "../../levels/l4_fever/materials/sky"


def tint(p):
    """The colour of a place as the shader mixes it, half way to white: light is paler than what gives it, or everything it falls on turns one colour."""
    c, all_ = np.zeros(3), 1e-6
    for at, r, h in gbody.GLADES:
        d = (np.asarray(p, float) - at) / r; w = math.exp(-1.6 * float(d @ d)); c += w * np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]); all_ += w
    c = np.clip(c / all_ * 0.55 + 0.45, 0, 1)
    return "".join(f"{int(v * 255):02x}" for v in c)


def glow(L, x, y, z, energy=3.0, reach=12.0, color=None, style="breathe", **kw):
    L.light("fill", x, y, z, energy=energy * GAIN, reach=reach, color=color or tint((x, y, z)), style=style, **kw)


def floor(W, x, z, y, far=9.0):
    """Ground below (x, y, z)."""
    hit = W.ray((x, y, z), (0, -1, 0), far)
    return hit[0] if hit else None


def tree(L, W, x, z, y, height, spread, seed, petals=9, rings=4, solid=True, light=3.4):
    """A flower as tall as a tree, with a trunk one can lean on and a lamp under its petals."""
    p = floor(W, x, z, y)
    if p is None:
        print("no ground for a tree at", x, z); return
    def ground(gx, gz):                  # for its roots; no further down than they are long
        q = floor(W, gx, gz, p[1] + height * 0.25)
        return max(q[1], p[1] - height * 0.25) if q is not None else p[1]
    m = solids.Mesh(); top = gbloom.flower(m, p, height, spread, petals, rings, seed, seg=(8, 14), lean=0.10, ground=ground)
    L.mesh(m, solid=False, name=f"Tree{seed}", far=130)
    if solid:                            # a plain core is what one bumps into and what enemies walk round
        core = solids.Mesh(); core.tube(STALK, np.array([p - (0, 0.1, 0), p * 0.6 + top * 0.4, top]), np.array([0.075, 0.045, 0.05]) * height ** 0.85, 8, cap=False, wear=0.2, grime=0.0, wet=0.4); L.mesh(core, solid=True, name=f"Trunk{seed}", far=60)
    if light:
        glow(L, top[0], top[1] - height * 0.12, top[2], light, spread * 2.6 + 3)


def sill(L):
    """Between the duct's floor and the duet's own lies a gap 40 cm deep; a flat stone bridges it, just under both."""
    x, y, z = gbody.DUET
    m = solids.Mesh(); m.box(RIB, (1.5, 0.6, 3.0), (x + 0.65, y - 0.315, z), bevel=0.04, wear=0.4, wet=0.3)
    L.mesh(m, solid=True, name="DuetSill", far=60)


def bunch(m, W, top, n, spread, drop, size, seed):
    """The Fever's cluster of lamps, but every thread goes up to the roof above itself: this roof is no ceiling, it climbs and falls by metres."""
    g = np.random.default_rng(seed); out = []
    for i in range(n):
        a, q = i * 2.399 + g.uniform(-.3, .3), math.sqrt((i + 0.5) / n) * spread
        d = drop * g.uniform(0.45, 1.0); end = top + (math.cos(a) * q, -d, math.sin(a) * q); r = size * g.uniform(0.6, 1.15)
        x, z = top[0] + math.cos(a) * q * 0.55, top[2] + math.sin(a) * q * 0.55; hit = W.ray((x, max(top[1] - 3.0, end[1] + r * 1.4), z), (0, 1, 0), 20)
        tone = g.uniform(0, 1)
        if hit is None:
            continue
        root = hit[0] + (0, 0.35, 0); t = np.linspace(0, 1, 7)[:, None]
        path = root + (end + (0, r * 1.05, 0) - root) * t + np.array([math.cos(a), 0, math.sin(a)]) * np.sin(t * math.pi) * q * 0.10
        m.tube(membranes.VESSEL, path, [0.05, 0.03, 0.05], 5, cap=False, wear=0.5, grime=0.3, wet=0.4); membranes.bulb(m, end, r, membranes.LAMP, tone=tone); out.append(end)
    return out


def hangers(L, W, spots, name, n=7, spread=1.7, drop=5.0, size=0.42, light=3.0):
    """Lamp organs from the roof over each (x, y, z)."""
    m = solids.Mesh()
    for i, (x, y, z) in enumerate(spots):
        hit = W.ray((x, y, z), (0, 1, 0), 45)
        if hit:
            ends = bunch(m, W, hit[0], n, spread, drop * (0.8 + 0.15 * (i % 4)), size, i * 7 + 3); low = min(e[1] for e in ends)
            if light:
                glow(L, x, low + 0.6, z, light, 9 + drop * 0.7)
    L.mesh(ours(m), solid=False, name=name, far=140)


def curtains(L, W, lines, name, seed=1):
    """Veils from the roof. lines: (two or more points, how far they hang)."""
    m = solids.Mesh()
    for i, (pts, drop) in enumerate(lines):
        top = W.hang(pts, 30)
        if top:
            curtain(m, top, drop, folds=3 + i % 3, seed=seed + i, lit=1.1)
    L.mesh(ours(m), solid=False, name=name, far=110)


def lamps(L, W, centre, y, angles, energy=2.6, reach=11.0, out=2.0, up=0.05):
    """Light close to the wall all round a glade, so that everything stands against something bright."""
    for i, a in enumerate(angles):
        hit = W.ray((centre[0], y, centre[-1]), ring_at((0, 0), 1, a, up), 60)
        if hit:
            glow(L, *(hit[0] + hit[1] * out), energy, reach)


def ground(L, lo, hi, k=1.0, tall=1.0, far=34):
    """The usual cover of a floor."""
    box = dict(lo=lo, hi=hi); s = lambda name, d, **kw: L.scatter(OWN + name, d * k, **box, **kw)
    s("grass", 1.6, up=(0.72, 1), scale=(0.45, 1.0), align=0.4, sink=0.04, cluster=0.56, clear=0.9, far=far)
    s("grass_tall", 0.22 * tall, up=(0.72, 1), scale=(0.5, 1.0), align=0.3, sink=0.04, cluster=0.62, clear=1.6, far=far + 8)
    s("beads", 0.22, up=(0.3, 1), scale=(0.6, 1.6), align=0.9, cluster=0.58, clear=1.0, far=24)
    s("star", 0.20, up=(0.7, 1), scale=(0.7, 1.7), align=0.5, cluster=0.52, clear=0.9, far=28)
    s("tubes", 0.05, up=(0.6, 1), scale=(0.6, 1.3), align=0.4, clear=1.6, edge=0.5, far=45)
    s("tubes_tall", 0.022 * tall, up=(0.7, 1), scale=(0.7, 1.4), align=0.3, clear=2.2, edge=0.7, far=60)
    s("brain", 0.05, up=(0.6, 1), scale=(0.5, 2.2), align=0.7, sink=0.1, clear=1.8, edge=0.4, far=50)
    s("fan", 0.045, up=(0.5, 1), scale=(0.6, 1.3), align=0.4, clear=1.5, edge=0.6, far=45)
    s("fan_big", 0.014 * tall, up=(0.6, 1), scale=(0.7, 1.3), align=0.2, clear=2.4, edge=0.7, far=70)
    s("fern", 0.075, up=(0.6, 1), scale=(0.6, 1.4), align=0.4, cluster=0.5, clear=1.4, far=40)
    s("fern_big", 0.018 * tall, up=(0.7, 1), scale=(0.7, 1.3), align=0.2, clear=2.4, edge=0.4, far=60)
    s("bloom_a", 0.050, up=(0.65, 1), scale=(0.6, 1.4), align=0.3, clear=2.2, far=50)
    s("bloom_b", 0.020 * tall, up=(0.7, 1), scale=(0.6, 1.3), align=0.2, clear=3.6, far=75)
    s("kelp", 0.016 * tall, up=(0.7, 1), scale=(0.45, 1.1), align=0.1, clear=2.6, cluster=0.5, edge=0.3, far=75)


def walls(L, lo, hi, k=1.0, far=60, long=1.0, high=99.0):
    """high: above this the long hanging things may grow; under a lower roof they would hang in people's faces."""
    box = dict(lo=lo, hi=hi); s = lambda name, d, **kw: L.scatter(OWN + name, d * k, **{**box, **kw}); top = dict(lo=(lo[0], high, lo[2])); mid = dict(lo=(lo[0], min(high - 3.0, 90.0), lo[2]))
    s("plate", 0.045, up=(-0.3, 0.45), scale=(0.6, 1.9), align=1.0, sink=0.05, clear=0.0, cluster=0.45, far=far)
    s("beads", 0.12, up=(-0.8, 0.3), scale=(0.8, 2.2), align=1.0, clear=0.0, cluster=0.62, far=26)
    s("fan", 0.02, up=(-0.2, 0.5), scale=(0.7, 1.7), align=0.8, clear=0.0, cluster=0.5, far=far)
    s("bloom_a", 0.022, up=(-0.3, 0.5), scale=(0.6, 1.6), align=0.75, clear=0.0, cluster=0.5, far=far)
    s("threads", 0.030, up=(-1, -0.6), scale=(0.6, 1.3), align=1.0, clear=0.0, far=far)
    s("threads_long", 0.012 * long, **top, up=(-1, -0.7), scale=(0.7, 1.4), align=1.0, clear=0.0, far=far + 30)
    s("lanterns", 0.012, **mid, up=(-1, -0.55), scale=(0.7, 1.3), align=1.0, clear=0.0, far=far + 20)
    s("lanterns_big", 0.0035 * long, **top, up=(-1, -0.7), scale=(0.7, 1.3), align=1.0, clear=0.0, far=far + 50)


def tear(L, W):
    # Dark behind, light ahead: the last of the drill's work, and her own colours leaning in at its end
    glow(L, 2.6, 2.6, 19, 1.3, 9, "ff9a70"); glow(L, 1.4, 2.8, 10, 2.2, 9, "ffb088"); glow(L, 0.3, 2.6, 2.5, 4.0, 11, fog=1.0)
    m = solids.Mesh()
    for i, (x, drop) in enumerate(((-2.4, 1.8), (-1.2, 1.0), (0.4, 0.8), (1.8, 1.4), (2.6, 2.2))):
        top = W.hang([(x - 0.5, 1.6, 1.4 + 0.2 * i), (x, 1.6, 1.3), (x + 0.5, 1.6, 1.4)], 7)
        if top:
            curtain(m, top, drop, folds=2, seed=90 + i, lit=1.3, ragged=0.5, depth=0.15)
    L.mesh(ours(m), solid=False, name="TornVeils", far=60)
    box = dict(lo=(-6, -2, -1), hi=(8, 6, 11))
    for name, d, s in (("grass", 0.5, (0.4, 0.9)), ("star", 0.35, (0.6, 1.2)), ("beads", 0.5, (0.6, 1.4))):      # her first steps back into it
        L.scatter(OWN + name, d, up=(0.0, 1), scale=s, align=0.7, cluster=0.55, clear=0.6, far=30, **box)


def edge(L, W):
    ground(L, (-30, -1.5, -27), (18, 3, -0.5), 1.15); walls(L, (-30, 0.5, -27), (18, 15, 1), 1.4, high=8.0)
    for i, (x, z, h, s) in enumerate(((-7.6, -12.5, 6.4, 3.3), (8.4, -19.0, 7.0, 3.6), (12.6, -9.4, 4.8, 2.5), (-11.5, -21, 4.2, 2.3), (5.2, -6.0, 2.6, 1.5))):
        tree(L, W, x, z, 4, h, s, 101 + i, light=3.6)
    hangers(L, W, [(-2, 6, -15), (5, 6, -11), (-9, 5, -16), (1, 6, -21)], "EdgeLamps", 7, 1.6, 3.4, 0.36, 3.2)
    lamps(L, W, gbody.EDGE, 2.4, (40, 75, 110, 250, 285, 320), 2.6, 10)
    curtains(L, W, [([(-6, 4, -22.5), (-4, 4, -24), (-1.8, 4, -24.5)], 3.0), ([(8, 4, -3.5), (10, 4, -5), (11, 4, -7)], 2.6)], "EdgeVeils", 11)
    L.light("spot", 0, 11.5, -13, energy=9.0, reach=17.0, angle=46.0, color="ffe6c4", fog=1.6, style="breathe", shadow="on", priority=4.0)
    glow(L, -24, 2.6, -14, 3.4, 8.5, gbody.GOLD)
    m = solids.Mesh(); top = W.hang([(-17.0, 1.6, -17.4), (-17.2, 1.6, -16.2), (-17.4, 1.6, -15.0)], 5) or [(-17.0, 2.9, -17.4), (-17.2, 3.1, -16.2), (-17.4, 2.9, -15.0)]
    curtain(m, top, 2.6, folds=4, seed=77, lit=1.4, ragged=0.08); L.mesh(ours(m), solid=False, name="LarderVeil", far=40)
    along(L, W, [(0, 0, -22), (-2, 0.3, -30), (-3, 0.6, -38)], 5.0)


def along(L, W, path, step=5.0, energy=2.4, reach=9.0, height=1.8):
    """A passage: lamps on alternate walls, and what grows in it."""
    p = solids.smooth_path(np.array(path, float), 0.5); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); m = solids.Mesh()
    for i, s in enumerate(np.arange(step * 0.4, d[-1], step)):
        k = min(int(np.searchsorted(d, s)), len(p) - 2); f = p[k + 1] - p[k]; side = np.array([-f[2], 0, f[0]]) / np.linalg.norm(f) * (1 if i % 2 else -1); hit = None
        for q in range(4):
            hit = W.ray(p[k] + (0, height + 0.25 * q, 0), side + f * (q - 1.5) * 0.5 + (0, 0.12 * q - 0.15, 0), 9)
            if hit:
                gbloom.ball(m, hit[0] + hit[1] * 0.1, 0.13 + 0.05 * (q % 3), LAMP, 12, 8, tone=0.2 * q)
        if hit:
            glow(L, *(hit[0] + hit[1] * 1.0), energy, reach)
    L.mesh(m, solid=False, name="WayLamps", far=60)
    q = np.array(path, float); lo, hi = q.min(0) - (4, 1.2, 4), q.max(0) + (4, 6, 4)
    ground(L, tuple(lo), (hi[0], hi[1] - 3, hi[2]), 0.7, 0.35, 28); walls(L, tuple(lo + (0, 1.5, 0)), tuple(hi), 1.3, 40, 0.0)


def meadow(L, W):
    ground(L, (-52, -9, -106), (40, 3.5, -40), 1.0); walls(L, (-52, -4.5, -108), (42, 28, -38), 0.85, 75, high=9.0)
    for i, (x, z, h, s) in enumerate(((9, -83, 12.5, 6.4), (-11, -90, 9.6, 5.0), (14, -59, 8.0, 4.2), (-15, -65, 7.2, 3.8), (-28, -71, 6.4, 3.3), (21, -92, 9.0, 4.6), (3.4, -57.5, 4.6, 2.5), (-21, -57, 5.4, 2.9), (15.5, -80, 5.6, 3.0), (-6.5, -99, 6.6, 3.4), (26.5, -86.5, 5.4, 2.8), (-13.5, -44.6, 3.8, 2.1), (9.6, -44.4, 4.4, 2.3))):
        tree(L, W, x, z, 3.0, h, s, 121 + i, light=4.2 if h > 7 else 2.8)
    spots = [ring_at((0, -74), r, a, 8) for a, r in ((0, 6), (62, 15), (120, 21), (175, 13), (235, 19), (300, 15), (28, 22), (335, 23), (90, 28), (270, 28))]
    hangers(L, W, spots, "MeadowLamps", 9, 2.8, 7.5, 0.62, 5.0)
    lamps(L, W, gbody.MEADOW, -2.5, range(10, 370, 30), 3.4, 14, 2.6); lamps(L, W, gbody.MEADOW, 6.0, range(25, 385, 40), 3.2, 15, 3.0, 0.15)
    curtains(L, W, [([ring_at((0, -74), 27, a + k * 3, 8) for k in range(5)], 6 + (a % 5)) for a in (15, 48, 140, 200, 232, 262, 318, 345)], "MeadowVeils", 21)
    # Light from the crown, broad and warm: the nearest thing to a sun in here
    L.light("spot", -4, 24, -70, energy=30.0, reach=46.0, angle=44.0, color="ffe2b8", fog=1.6, style="breathe", shadow="on", priority=5.0)
    L.light("spot", 12, 22, -88, 0, 0, energy=16.0, reach=40.0, angle=32.0, color="ffc8d8", fog=1.4, style="breathe", shadow="on", priority=3.0)
    glow(L, 0, 12, -72, 6.0, 26, "ffd9b4"); glow(L, -20, 6, -84, 4.0, 18); glow(L, 20, 6, -64, 4.0, 18)
    m = solids.Mesh()
    for i in range(12):                       # tendons across the vault
        o = ring_at((0, -74), 14 + 3 * (i % 3), i * 30 + 8, 9); a = math.radians(i * 30 + 8); up, dn = W.ray(o, (0.3 * math.sin(a), 1, -0.3 * math.cos(a)), 25), W.ray(o, (math.sin(a), 0.12 * (i % 3), -math.cos(a)), 40)
        if up and dn:
            strand(m, up[0] - up[1] * 0.4, dn[0] - dn[1] * 0.4, 0.10, 1.2, seed=i)        # both ends well into the wall
    L.mesh(ours(m), solid=False, name="MeadowCords", far=120)
    # The stream, the fall and the pool
    L.water(-34, -102, 32, -62, gbody.WATER, "water", 1.4, shallow="5cc8c0", deep="12607c", clarity=2.6, glow="3fc4d8", glow_energy=0.22, foam=0.35, caustic_energy=1.6)
    L.effect("waterfall", -28.4, 2.6, -94.4, size=(2.2, 8.6, 1.0), yaw=-40); glow(L, -26, -3.4, -91, 4.0, 11, gbody.SKY); glow(L, -42.5, -2.6, -101, 3.4, 8.5, gbody.SEA)
    for k, (x, z) in enumerate(gbody.STREAM[::2]):
        glow(L, x, -5.2, z, 1.8, 6.5, "9fe8ff")
    along(L, W, [(-29, -6, -74), (-35, -6, -74)], 3.0); along(L, W, [(0, -6, -104), (1, -5.6, -112), (3, -4.6, -121), (1, -4, -128)], 5.0)
    # The cut: her blood through the scorched wall, and cold work light nowhere. Enough to read it by
    for x, y, z in ((33, -2.6, -58), (33.5, -2.6, -68), (33.5, -2.6, -80), (32, -2.4, -92)):
        glow(L, x, y, z, 2.0, 9, "ff8a6a")


def hollow(L, W):
    ground(L, (-46, -26, -226), (46, -9.5, -120), 0.62, 1.5, 44); ground(L, (-46, -9.5, -226), (46, 12, -126), 1.0, 0.25, 50); walls(L, (-46, -22, -228), (46, 28, -124), 0.62, 95, 1.4, high=7.0)
    for i, (x, z, h, s) in enumerate(((-17, -160, 13, 6.4), (16.5, -165, 11, 5.4), (-17, -197, 14, 6.8), (16, -200, 12, 5.8), (-29, -176, 9, 4.6), (29, -178, 9.5, 4.8), (-6, -148, 7, 3.6), (27, -148, 6, 3.2))):
        tree(L, W, x, z, -16, h, s, 151 + i, light=5.0)
    for i, (x, y, z, h, s) in enumerate(((-6.6, -1, -129.5, 4.6, 2.4), (6.4, -1, -130, 5.2, 2.7), (-6.4, -1, -222.6, 4.8, 2.5), (6.6, -1, -221.8, 4.4, 2.3), (-33, 3, -168, 6.0, 3.1), (33.4, -3, -180, 6.2, 3.2), (34, 9, -161, 5.0, 2.7), (-31.6, 12, -193, 5.4, 2.8))):
        tree(L, W, x, z, y, h, s, 171 + i, light=3.6)
    spots = [ring_at((0, -176), r, a, 9) for a, r in ((0, 8), (45, 20), (90, 14), (135, 26), (180, 18), (225, 26), (270, 16), (315, 24), (12, 33), (170, 36), (200, 34), (345, 36))]
    hangers(L, W, spots, "HollowLamps", 11, 3.4, 12.0, 0.8, 6.0)
    lamps(L, W, gbody.HOLLOW, -19, range(0, 360, 36), 4.0, 16, 3.0); lamps(L, W, gbody.HOLLOW, -4, range(18, 378, 36), 4.4, 19, 3.6); lamps(L, W, gbody.HOLLOW, 10, range(0, 360, 45), 4.4, 20, 4.0)
    curtains(L, W, [([ring_at((0, -176), 30, a + k * 3, 6) for k in range(5)], 9 + a % 7) for a in (20, 60, 100, 150, 205, 245, 290, 330)], "HollowVeils", 41)
    L.light("spot", 0, 24, -160, energy=48.0, reach=62.0, angle=34.0, color="cfe4ff", fog=1.8, style="breathe", shadow="on", priority=5.0)
    L.light("spot", 6, 24, -196, energy=48.0, reach=62.0, angle=34.0, color="ffe0b4", fog=1.8, style="breathe", shadow="on", priority=5.0)
    # The lake, lit from below, so that everything over it has a bright underside
    L.water(-22, -204, 24, -156, gbody.LAKE, "water", 1.6, shallow="66c4e0", deep="1c4c8c", clarity=3.0, glow="58a8f0", glow_energy=0.30, foam=0.3, caustic_energy=1.6)
    for a in range(0, 360, 60):
        x, _, z = ring_at((1, -180), 9, a, 0); glow(L, x, -22.4, z, 4.2, 12, "8fe0ff")
    glow(L, 0, -10, -150, 5.0, 20); glow(L, 0, -8, -178, 6.0, 26, "b8dcff"); glow(L, 0, -8, -204, 5.0, 20)
    along(L, W, [(-12, -24, -156), (-23, -23, -150), (-34, -20, -145), (-41, -16.5, -135), (-36, -12.8, -123), (-24, -9, -117), (-13, -6, -120), (-6, -4, -127)], 6.0)
    glow(L, -51, -13.8, -129, 3.4, 8.5, gbody.ROSE)


def basket(L, W):
    """Olwen's basket, a hand's breadth off the ground: that was all her rope. Gives back where the rope is tied."""
    a, b, h = 0.40, 0.27, 0.26; o = W.ray((-9, 0, -249), (0, -1, 0), 9)[0] + (0, 0.1, 0); R = solids.yaw_matrix(24)
    hull, m = solids.Mesh(), solids.Mesh(); q = np.linspace(0, 2 * math.pi, 65)[:-1]
    hull.lathe("wood_dark", [(0.0, 0.0), (a * 0.86, 0.0), (a * 0.96, h - 0.04), (a * 0.92, h - 0.04), (a * 0.82, 0.03), (0.0, 0.03)], o, R, seg=32, squash=b / a, grime=0.5)
    ring = lambda k, y, w=0.0: np.stack([np.cos(q) * (a * k + w), np.full(64, y), np.sin(q) * (b * k + w)], 1) @ R.T + o
    for i in range(11):                                          # withies, in and out of the uprights by turns
        m.tube("rope", ring(0.88 + 0.12 * i / 10, 0.012 + i * 0.0205, 0.006 * np.sin(q * 16 + i * math.pi)), 0.0125, 6, closed=True, cap=False, grime=0.35 + 0.2 * (i % 2))
    for k in (0.99, 1.02):
        m.tube("wood", ring(k, h - 0.035), 0.013, 7, closed=True, cap=False, grime=0.3)
    t = np.linspace(0, math.pi, 26)
    for w in (-0.013, 0.013):                                    # the handle, two withies twisted
        m.tube("wood", np.stack([w * np.cos(t * 9), h - 0.05 + 0.33 * np.sin(t) ** 0.8, np.cos(t) * b * 1.02 + w * np.sin(t * 9)], 1) @ R.T + o, 0.013, 7, grime=0.3)
    top = o + (0, h + 0.30, 0)
    for y in (-0.03, 0.0, 0.035):
        m.tube("rope", [top + (-0.03, y, 0), top + (0.03, y + 0.012, 0)], 0.027, 8)
    # A checked cloth, laid in and hanging over the rim
    nx, nz = 26, 20; u, v = np.meshgrid(np.linspace(-1.32, 1.32, nx + 1), np.linspace(-1.36, 1.36, nz + 1), indexing="ij"); d = np.maximum(np.hypot(u, v), 1e-6)
    over = np.clip(d - 0.93, 0, None); k = np.where(d > 0.93, (1.10 + 0.10 * over + 0.03 * np.sin(np.arctan2(v, u) * 9) * np.minimum(over * 4, 1)) / d, 1.0)
    y = h - 0.075 + 0.012 * np.sin(u * 7 + v * 3) * np.cos(v * 6) + 0.115 * np.clip((d - 0.7) / 0.23, 0, 1) ** 2 * (d <= 0.93)
    y = np.where(d > 0.93, h + 0.045 - over * 0.30, y); P = np.stack([u * k * a, y, v * k * b], -1)
    N = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9)
    for name, odd in (("fabric_white", 0), ("fabric_blanket", 1)):
        V, M, F = [], [], []
        for i in range(nx):
            for j in range(nz):
                if (i + j) % 2 == odd:
                    c = len(V); F += [(c, c + 1, c + 2), (c, c + 2, c + 3)]
                    for e in ((i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)):
                        V.append(P[e]); M.append(N[e])
        V, M, F = np.array(V) @ R.T + o, np.array(M) @ R.T, np.array(F)
        m.add(name, V, M, F); m.add(name, V - M * 0.003, -M, F[:, ::-1])
    # Four sandwiches in paper and string, and the flask
    put = lambda x, y, z, turn: (o + R @ np.array([x, h - 0.05 + y, z]), R @ solids.yaw_matrix(turn))
    for x, y, z, turn in ((0.17, 0.0, 0.07, 8), (0.18, 0.0, -0.08, -6), (0.17, 0.05, 0.0, 84), (0.27, 0.0, 0.0, 95)):
        c, r = put(x, y, z, turn); m.box("paper", (0.15, 0.05, 0.11), c, r, bevel=0.012, grime=0.15)
        m.box("rope", (0.153, 0.053, 0.004), c, r, bevel=0.001); m.box("rope", (0.004, 0.053, 0.113), c, r, bevel=0.001)
    c, r = put(0.01, 0.02, -0.17, 0); lay = r @ solids.euler(z=90)
    m.lathe("paint_mint", [(0.0, -0.13), (0.042, -0.13), (0.044, -0.12), (0.044, 0.07), (0.030, 0.09)], c, lay, seg=20, grime=0.2); m.lathe("steel", [(0.034, 0.075), (0.036, 0.145), (0.030, 0.155), (0.0, 0.155)], c, lay, seg=20)
    L.mesh(hull, name="Basket"); L.mesh(m, solid=False, name="Picnic")
    return top


def rope(L, W):
    along(L, W, [(0, -4, -222), (-2, -4, -228), (-4, -4, -237)], 4.5)
    ground(L, (-24, -5.5, -258), (8, 0, -234), 1.2); walls(L, (-24, -3, -258), (8, 9, -234), 1.2, high=4.5)
    for i, (x, z, h, s) in enumerate(((-14.5, -240, 4.6, 2.5), (0.5, -240.5, 5.0, 2.7), (-14.4, -251.5, 3.4, 1.9))):
        tree(L, W, x, z, -1, h, s, 191 + i, light=3.0)
    lamps(L, W, gbody.ROPE, -1.8, (20, 70, 200, 250, 300), 2.8, 10, 1.8)
    # Daylight, and the rope in it
    m = solids.Mesh(); q = np.linspace(0, 2 * math.pi, 25)[:-1]; v = np.array([[-9, 49.5, -249]] + [[-9 + math.cos(k) * 2.6, 49.5, -249 + math.sin(k) * 2.6] for k in q])
    f = np.array([[0, 1 + i, 1 + (i + 1) % 24] for i in range(24)]); m.add(SKYSHEET, v, np.tile([0, -1, 0], (25, 1)), f); m.add(SKYSHEET, v, np.tile([0, -1, 0], (25, 1)), f[:, ::-1])
    at = basket(L, W); t = np.linspace(0, 1, 40)
    L.mesh(m, solid=False, name="Daylight"); m = solids.Mesh()
    m.tube("rope", np.stack([-9 + 0.05 * np.sin(t * 9) * (1 - t), 49.6 + (at[1] - 49.6) * t, -249 + 0.05 * np.cos(t * 7) * (1 - t)], 1), 0.024, 7, cap=True, grime=0.3)
    L.mesh(m, solid=False, name="Rope")
    L.light("shaft", -9, 30, -249, energy=70.0, reach=40.0, angle=8.0, color="fff0d2", fog=2.4, priority=4.0)
    L.light("spot", -9, 9, -249, energy=11.0, reach=17.0, angle=22.0, color="fff0d2", fog=1.8, shadow="on", priority=4.0)
    L.effect("shaft", -9, 16, -249, size=(1.5, 20.0, 3.4), color="fff0d2", amount=2.2)
    glow(L, -9, 4, -249, 6.0, 12, "fff0d8"); glow(L, -9, -1.8, -249, 1.6, 7, "ffe9c8")
    along(L, W, [(1, -4, -254), (5, -4.3, -261), (4, -5, -270)], 5.0)


def last(L, W):
    ground(L, (-26, -7, -303), (28, -1, -268), 1.0); walls(L, (-26, -4, -304), (28, 15, -268), 1.0, high=4.5)
    for i, (x, z, h, s) in enumerate(((-8, -281, 6.6, 3.4), (13, -294, 7.4, 3.8), (-12, -297.5, 5.6, 2.9), (17.5, -279, 5.0, 2.7), (-3.4, -273.6, 3.6, 2.0))):
        tree(L, W, x, z, 0, h, s, 201 + i, light=3.6)
    hangers(L, W, [ring_at((2, -288), r, a, 2) for a, r in ((0, 9), (70, 10), (140, 9), (210, 11), (285, 10))], "LastLamps", 7, 1.9, 5.0, 0.44, 3.8)
    lamps(L, W, gbody.LAST, -2.0, (30, 80, 115, 150, 210, 240, 280, 325), 3.0, 12, 2.0)
    L.light("spot", 2, 10, -285, energy=16.0, reach=24.0, angle=46.0, color="ffd8c0", fog=1.4, style="breathe", shadow="on", priority=4.0)
    curtains(L, W, [([ring_at((2, -288), 15, a + k * 4, 0) for k in range(5)], 4.5) for a in (45, 130, 225, 300)], "LastVeils", 61)
    # The thin wall throws its own light up the passage
    x, y, z = gbody.PAPER
    paper(L)
    glow(L, x, y + 1.0, z + 5.0, 4.0, 14, "ff9a5c", fog=1.2); glow(L, x, y, z - 5, 5.0, 12, "ff7a4c", fog=1.0)
    glow(L, 26, -2.4, -280, 1.2, 7, "ff8a6a"); glow(L, -23, -2.6, -298, 1.2, 7, "ff8a6a")


def paper(L):
    x, y, z = gbody.PAPER; n = 28
    X, Y = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n), indexing="ij"); r = 5.3; P = np.stack([x + X * r, y + Y * r, np.full(X.shape, z) - 0.5 * (1 - X ** 2 - Y ** 2)], -1)
    m = solids.Mesh(); i = np.arange((n - 1) * n).reshape(n - 1, n)[:, :-1].ravel(); idx = np.concatenate([np.stack([i, i + n, i + 1], 1), np.stack([i + 1, i + n, i + n + 1], 1)])
    m.add(gbloom.MAT + "paper", P.reshape(-1, 3), np.tile([0, 0, 1.0], (n * n, 1)), idx, 0, 0, 0, 1, np.stack([X.ravel(), Y.ravel()], 1)); L.mesh(m, solid=False, name="Paper", far=160)


def build(L):
    W = Walls(L)
    for part in (tear, edge, meadow, hollow, rope, last):
        part(L, W)
    sill(L)
    # What stands singly is drawn in wide batches: a third fewer calls for the same plants
    for s in L.scatters:
        if s["name"].rsplit("/", 1)[-1] not in ("grass", "grass_tall", "beads", "star"):
            s["cell"] = 28; s["far"] = min((28, 34, 45, 60, 80, 110, 145), key=lambda f: abs(f - s["far"]))
    # Motes everywhere, thick over the hollow
    for x, y, z, s in ((0, 4, -13, (24, 8, 22)), (0, 1, -74, (60, 16, 56)), (0, -8, -176, (70, 34, 90)), (-6, 0, -246, (22, 8, 20)), (2, 0, -288, (38, 12, 34))):
        L.effect("spores", x, y, z, size=s)
