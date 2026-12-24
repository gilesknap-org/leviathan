"""Everything cut from or grown out of the rock."""
import math

import numpy as np

from cavekit import FILL
from parts import at, arc

SEA = 132.0
HOLE = (-66.0, -174.0)          # the blowhole


def slab(L, x, y, z, rx, rz, thick=2.0, yaw=0.0, **look):
    """A flat-topped fill whose top is at y."""
    L.hall((x, y - thick / 2, z), (rx, thick / 2, rz), yaw=yaw, round=min(0.9, thick * 0.4), op=FILL, **{"blend": 0.8, "rough": 0.3, "wet": 0.5, **look})


def ramp(L, pts, width, thick=1.4, rise=0.27, **look):
    """A worn, stepped way along points on its top."""
    look = {"blend": 0.35, "rough": 0.22, "wet": 0.5, **look}
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a, float), np.array(b, float); run = math.hypot(b[0] - a[0], b[2] - a[2]); n = max(1, math.ceil(max(abs(b[1] - a[1]) / rise, run / 2.2))); yaw = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
        for i in range(n):
            p = a + (b - a) * (i + 0.5) / n; L.hall((p[0], p[1] - thick / 2, p[2]), (run / n / 2 + 0.4, thick / 2, width / 2), yaw=yaw, round=0.3, op=FILL, **look)


def topside(X, Z):
    """The shoulder of the island she breathes through. West is the sea and the sun."""
    x, z = X - HOLE[0], Z - HOLE[1]; r = np.hypot(x, z)
    h = 167.0 + 1.6 * np.exp(-((r - 13) / 5) ** 2) - 6.5 * np.exp(-(r / 6.5) ** 2)
    west = np.clip((-x - 10) / 34, 0, 1); h -= 11.5 * west ** 1.25
    ridge = np.clip((x - 12) / 34, 0, 1) ** 1.3 * 9 + np.clip((np.abs(z) - 22) / 26, 0, 1) ** 1.4 * 9 * (1 - 0.75 * west); h += ridge
    h += 0.7 * np.sin(X * 0.21 + 1) * np.cos(Z * 0.17) + 0.35 * np.sin(X * 0.5 + Z * 0.33) + 1.3 * np.sin(z * 0.16) * np.exp(-((x + 30) / 9) ** 2)
    edge = -x - 45.5 - 2.5 * np.sin(z * 0.13) - 1.2 * np.sin(z * 0.37 + 2); cliff = np.clip(edge / 3.5, 0, 1); return h - cliff * cliff * (3 - 2 * cliff) * 30


def rock(L):
    deep = dict(flesh=0.72, wet=0.65); mixed = dict(flesh=0.35, wet=0.5); stone = dict(flesh=0.08, wet=0.3)
    # ---- The chamber. Flesh to the west, rock where they cut it back in the east.
    L.chamber((0, 22, 0), (44, 36, 44), floor=0, rough=1.3, **deep)
    L.chamber(at(-120, 14, 26), (34, 24, 32), floor=0, rough=1.0, **deep)
    L.chamber(at(82, 14, 20), (33, 20, 32), floor=0, rough=1.2, blend=0.6, **stone)
    L.chamber((0, 0.2, 0), (10.5, 3.6, 10.5), floor=-3.0, wet=1.0, flesh=0.6)
    # Costal arches up the walls: what holds the room open
    for phi in (-152, -118, -64, -32, 28, 128, 157):
        pts = [(*at(phi, r, y), w) for y, r, w in ((-2, 34.5, 2.3), (6, 39.5, 1.9), (16, 42.6, 1.6), (26, 43.4, 1.5), (36, 40.6, 1.4), (45, 34, 1.3), (53, 24, 1.6), (59, 12, 2.4))]
        L.tunnel(pts, floor=None, stretch=1.0, op=FILL, blend=1.4, rough=0.4, flesh=0.15, wet=0.6)
    # Lower ring: outer shelf in the north, a smaller one in the west; stumps to stand behind
    ramp(L, [at(84, 29, 0.0), at(94, 30.5, 2.2)], 7, flesh=0.1); ramp(L, arc(94, 200, 31.5, 2.2, step=7), 8.0, thick=3.0, flesh=0.2); ramp(L, [at(200, 31, 2.2), at(212, 29, 0.0)], 6, flesh=0.4)
    ramp(L, [at(-52, 28.5, 0.0), at(-64, 30.5, 2.2)], 6, flesh=0.6); ramp(L, arc(-64, -112, 32, 2.2, step=7), 7.5, thick=3.0, flesh=0.6); ramp(L, [at(-112, 31, 2.2), at(-124, 28.5, 0.0)], 6, flesh=0.6)
    for phi, r, h, w in ((24, 21, 3.4, 1.25), (97, 20.5, 3.0, 1.2), (142, 21.5, 3.8, 1.35), (-38, 22.5, 3.2, 1.25), (-94, 21, 3.6, 1.3), (-150, 20, 3.0, 1.15), (2, 28, 4.4, 1.4)):
        x, _, z = at(phi, r); L.pillar(x, z, -1, h - 0.6, radius=w, waist=0.85, rough=0.6, flesh=0.3, wet=0.8); slab(L, x, h, z, w * 1.15, w * 1.15, thick=1.2, yaw=phi, flesh=0.3)

    # ---- Balcony and the way in
    L.chamber((0, 27.6, 50), (10.5, 6.8, 9), floor=24, **mixed); slab(L, 0, 24, 43.2, 6.5, 4.2, thick=2.6, flesh=0.5); slab(L, 0, 24, 40.4, 4.0, 2.6, thick=1.8, flesh=0.5)
    L.tunnel([(0, 24, 56), (1.4, 24, 62), (0.6, 24, 69), (-2, 24.1, 77)], radius=2.5, stretch=1.2, flesh=0.95, wet=0.5)
    L.chamber((-3, 26.6, 80), (6, 4.5, 6.5), floor=24.1, flesh=0.95, wet=0.4)

    # ---- East: gallery, mud house, yard
    L.tunnel([(7, 24, 50), (13, 24, 49), at(20, 45, 23.9), at(23, 41.5, 23.8)], radius=2.1, **stone); ramp(L, [(12.5, 23.95, 48.6), at(19, 45.4, 23.9), at(23, 41.0, 23.76)], 3.6, thick=2.0, **{**stone, "rough": 0.12})
    L.hall((36.5, 20.6, 13.5), (8.6, 5.0, 14.0), floor=16.8, round=2.5, rough=0.7, **stone)
    L.hall((25.5, 20.4, 34.0), (3.4, 3.0, 4.0), floor=17.8, round=1.0, **stone)
    # Lost property, behind the mud house
    L.tunnel([(41, 17.95, 34), (44.5, 18, 34.5), (47, 18, 32)], radius=1.35, stretch=1.0, **stone); L.chamber((49.5, 19.8, 29.5), (4.2, 3.0, 4.0), floor=18, **stone)

    # ---- The vein from the control deck to the crown
    L.tunnel([(46, 20, -20.5), (46.2, 22, -28), (40.5, 27, -36.5), (30.5, 33, -41.5), (21.5, 38.3, -42.6), (17.6, 39.7, -37.0), (16.6, 39.55, -33.0)], radius=2.15, stretch=1.2, flesh=0.85, wet=0.7)
    L.chamber((33, 32.8, -46), (3.4, 2.4, 3.2), floor=31.4, flesh=0.9)

    # ---- North ledge, and the separator's porch below it
    ramp(L, [at(161, 40.5, 28.2), at(150, 41.5, 26.8), at(140, 41.8, 25), at(131, 41.6, 22.6), at(123, 40.8, 20.2)], 3.6, thick=1.8, flesh=0.4)
    L.hall((13.5, 7.0, -37), (6.5, 3.4, 3.8), floor=3.9, round=1.2, **stone); slab(L, 13.2, 3.95, -34.0, 6.5, 3.8, thick=4.4, flesh=0.1); ramp(L, [at(176, 33.0, 2.2), at(166, 33.5, 3.95)], 5, flesh=0.2)
    L.tunnel([(4, 3.9, -50), (-3, 3.7, -49.5), (-10, 2.8, -44), at(199, 38, 2.2), at(197, 34, 2.2)], radius=2.1, **mixed); ramp(L, [at(199.5, 39.5, 2.4), at(198, 33.5, 2.25)], 4.0, flesh=0.3)

    # ---- West: ledges, the vein in the wall, the wardens' shelf
    L.tunnel([(-7, 24, 50), (-13, 24.2, 48.5), at(-21, 44, 25), at(-26, 41.6, 25.8)], radius=2.2, **deep)
    ramp(L, [at(-15.5, 48.0, 24.2), at(-17, 46.0, 24.6), at(-24, 42.0, 25.4), at(-32, 40.4, 26.8), at(-42, 41.2, 28.4), at(-53, 42.0, 29.4), at(-58, 46.0, 30.0)], 4.2, thick=2.2, flesh=0.85)
    L.tunnel([at(-51, 41.5, 29.4), at(-57, 46.5, 30), at(-68, 53, 31.5), at(-83, 53.5, 33), at(-94, 48.5, 34), at(-101, 42.5, 34.2)], radius=2.3, stretch=1.15, flesh=1.0, wet=0.8)
    L.tunnel([at(-70, 53, 31.7), at(-71, 59, 32), at(-76, 64, 32.6)], radius=1.7, stretch=1.0, flesh=1.0); L.chamber(at(-79, 67.5, 34.4), (4.2, 3.0, 4.2), floor=32.8, flesh=1.0)
    L.chamber(at(-107, 45, 37.2), (8.5, 5.4, 8.0), floor=34.2, **deep); slab(L, *at(-107, 39.5, 34.2), 5.2, 7.0, thick=3.2, yaw=17, flesh=0.8); ramp(L, [at(-90, 50.5, 33.6), at(-93, 49.0, 33.85), at(-98, 45.5, 34.1), at(-105, 41.5, 34.2)], 4.2, thick=2.2, flesh=0.9)

    # ---- The auricle, and the vein that breathes up to the shelf
    ramp(L, [at(-75, 38.5, 8.0), at(-88, 38.8, 8.0)], 5.2, thick=3.0, flesh=0.8); ramp(L, [at(-88, 37.5, 8.0), at(-104, 34.5, 2.2)], 3.2, thick=2.2, flesh=0.8)
    L.tunnel([at(-82, 39.5, 8.0), (-46, 8.0, 5.6), (-52, 7.8, 5.0)], radius=2.3, stretch=1.2, flesh=1.0, wet=1.0)
    L.chamber((-65, 11.2, 2), (15, 8.5, 13), floor=5.4, flesh=1.0, wet=0.9)
    slab(L, -53.4, 7.8, 5, 3.2, 3.4, flesh=0.9); slab(L, -61, 8.0, 6.5, 2.6, 2.4, yaw=20, flesh=0.9); slab(L, -66.5, 8.3, 1.0, 2.9, 2.6, yaw=-15, flesh=0.9); slab(L, -60, 8.1, -4.2, 2.4, 2.2, yaw=40, flesh=0.9); slab(L, -73.5, 8.4, 5.5, 3.2, 3.4, yaw=10, flesh=0.9); slab(L, -68, 8.4, -7.4, 2.6, 2.2, flesh=0.9)
    ramp(L, [(-59.4, 5.35, -0.6), (-54.0, 7.8, 1.2)], 2.6, thick=2.4, flesh=0.9); ramp(L, [(-75.6, 5.35, -2.2), (-70.4, 8.4, -6.6)], 2.6, thick=2.4, flesh=0.9)          # two ways out of the brine for whoever falls in
    L.shaft(-68.5, -11.5, 2.5, 8.2, 36, flesh=1.0, wet=0.8); L.tunnel([(-68.4, 34.2, -12.5), (-62, 34.2, -14.5), (-54, 34.2, -14.5), at(-107, 47, 34.2)], radius=2.0, stretch=1.2, flesh=1.0)

    # ---- Under the balcony, seen only when you look back from the bridge
    L.chamber((0.5, 16.0, 45.5), (4.6, 2.9, 4.2), floor=14.2, **mixed); slab(L, 0.5, 14.2, 41.6, 3.0, 1.6, thick=1.4, flesh=0.4)


def way_out(L):
    well = dict(flesh=0.95, wet=0.45)
    L.tunnel([(0, 43, -32.5), (0, 43.4, -42), (4, 46, -52.5), (11, 49.4, -62), (15, 50, -69)], radius=2.6, stretch=1.2, **well)
    # The Garden's edge
    L.chamber((22, 56, -84), (21, 14, 17), floor=50, rough=0.8, flesh=0.9, wet=0.3); L.chamber((30, 53, -78), (9, 9, 8), floor=49.2, flesh=0.9, wet=0.8)
    slab(L, 29, 51.6, -92, 4.6, 3.6, yaw=25, flesh=0.8); slab(L, 33, 53.0, -88, 3.0, 3.2, flesh=0.8); slab(L, 9.0, 51.4, -74.5, 2.6, 2.0, yaw=60, flesh=0.8)
    L.arch((9, 49, -76), (17, 49.5, -97), 9, radius=1.1, flesh=0.7); L.arch((31, 49, -70), (39, 50, -88), 8, radius=0.9, flesh=0.7)
    L.tunnel([(11, 50, -90), (6, 50.6, -96.5), (0, 53.4, -103), (-7, 57, -109.5), (-14, 58, -115), (-20, 58, -121)], radius=2.6, stretch=1.2, **well)
    # The breathing hall
    L.chamber((-28, 78, -128), (22, 26, 20), floor=58, rough=0.5, **well)
    for k in range(5):          # vaults
        a = -70 + k * 35; c, s = math.sin(math.radians(a)), math.cos(math.radians(a)); L.arch((-28 + 23 * c, 60, -128 + 21 * s), (-28 - 23 * c, 60, -128 - 21 * s), 40, radius=1.0, flesh=0.9, blend=1.6)
    slab(L, -45.5, 84, -130, 5.0, 4.2, thick=3.0, flesh=0.9); slab(L, -38, 70, -140, 3.0, 2.4, thick=2.0, flesh=0.9); slab(L, -17, 76, -119, 3.0, 2.6, thick=2.0, flesh=0.9)
    L.tunnel([(-46, 84, -130), (-54, 84.4, -131), (-61, 85, -132), (-66.5, 85, -132)], radius=2.6, stretch=1.2, **well)
    # The bell
    L.shaft(-80, -132, 15, 80, 118, top_radius=11, rough=0.8, flesh=0.25, wet=1.0, mineral=0.4); L.chamber((-80, 117, -132), (11, 7, 11), wet=1.0, flesh=0.2)
    slab(L, -66.6, 85, -132, 2.6, 3.6, thick=4.0, flesh=0.2, wet=1.0)
    for x, z, y, r in ((-88, -124, 92, 1.5), (-90, -139, 99, 1.6), (-79, -143, 90, 1.3)):
        L.pillar(x, z, 79, y, radius=r, waist=0.8, rough=0.6, wet=0.9)
    slab(L, -72.8, 108, -140.6, 3.4, 3.4, thick=2.6, wet=0.9)
    L.tunnel([(-72.6, 108, -141), (-72.4, 108.6, -148), (-70.5, 110, -155), (-69.5, 110, -159)], radius=2.4, stretch=1.2, flesh=0.2, wet=0.5)
    # The arches of the Workings
    x, z = HOLE
    L.shaft(x, z, 16, 104, 149, top_radius=13.5, rough=0.9, flesh=0.10, wet=0.35, mineral=0.5); L.chamber((x, 148, z), (13.5, 7, 13.5), flesh=0.35, wet=0.4)
    slab(L, -69.5, 110, -160.5, 4.0, 3.2, thick=3.0)
    L.shaft(x, z, 5.0, 150, 169, top_radius=7.5, floor=False, rough=0.6, flesh=0.8, wet=0.8)
    L.terrain((-128, -230, -12, -118), topside, rough=0.8, flesh=0.0, wet=0.15)
