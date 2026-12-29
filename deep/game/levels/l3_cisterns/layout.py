"""Level 3, the Cisterns. Read deep/docs/levels/l3_cisterns.md first: it has the plan, heights and tide marks.

The bell stands at the origin, lower pool y 0, middle pool y 16.4, upper pool y 31.9. Tide is +-1.25 m on 36 s.
South: the lift wreck and, high up, the gallery, laboratory, passage and black lake. West: the drowned stair and rib
stair. East: the choir. North: the middle terrace and Vance's boat camp.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import camps
import play
import reef
import solids
from cavekit import FILL, Level

TIDE = 1.25


class Cisterns(Level):
    def sample(self, lo, shape, step, detail=True):
        grid, prop = super().sample(lo, shape, step, detail)
        return (np.full(shape, 9.0, np.float32), np.zeros((4, *shape), np.float32)) if grid is None else (grid, prop)

    # Boxes kept free of stalactites, fungi and stones: what the eye must reach undisturbed
    KEEP = [((23, 32, 28), (34, 40, 38)), ((14, 34.5, 20), (24, 41, 34)), ((-60, 20, 82), (60, 24.6, 170)), ((-44, 20, 112), (44, 80, 170)), ((-16, 17, -33), (-7, 22, -27))]

    def build_rock(self, out):
        super().build_rock(out)
        for s, bag in zip(self.scatters, self.samples):
            if s["name"] == "kelp":
                bag[:] = [q for q in bag if not (q[0][2] > 82 and (q[0][1] < 33 or q[0][2] > 118))]
            elif s["name"] != "pebbles":
                bag[:] = [q for q in bag if not any(np.all(q[0] > lo) and np.all(q[0] < hi) for lo, hi in self.KEEP)]


def steps(L, a, b, width, rise=0.28, thick=1.6, **look):
    """A worn natural stair from a to b, top to top, that feet and the navigation mesh both like."""
    a, b = np.array(a, float), np.array(b, float)
    n = max(1, int(math.ceil(abs(b[1] - a[1]) / rise)))
    yaw = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
    run = math.hypot(b[0] - a[0], b[2] - a[2]) / n
    for i in range(n):
        p = a + (b - a) * (i + 0.5) / n
        L.hall((p[0], p[1] - thick / 2, p[2]), (run / 2 + 0.35, thick / 2, width / 2), yaw=yaw, round=0.3, op=FILL,
            **{"blend": 0.35, "rough": 0.25, "wet": 0.6, **look})


def slab(L, x, y, z, rx, rz, thick=2.0, yaw=0.0, **look):
    """A flat-topped fill whose top is at y."""
    L.hall((x, y - thick / 2, z), (rx, thick / 2, rz), yaw=yaw, round=min(0.9, thick * 0.4), op=FILL, **{"blend": 0.8, "rough": 0.3, "wet": 0.5, **look})


def lip(L, points, y, high=.65, **look):
    """A mineral rim along an edge: nobody backs over it in a fight, and whoever wants to can jump it."""
    for (x0, z0), (x1, z1) in zip(points, points[1:]):
        L.hall(((x0 + x1) / 2, y + high / 2 - .5, (z0 + z1) / 2), (math.hypot(x1 - x0, z1 - z0) / 2 + .2, high / 2 + .5, .3), yaw=-math.degrees(math.atan2(z1 - z0, x1 - x0)), round=.22, op=FILL,
            **{"blend": .25, "rough": .2, "wet": .9, "mineral": .5, **look})


def rock(L):
    dark = dict(wet=0.45)
    lit = dict(wet=0.6, mineral=0.5)
    # ---- The bell: a wide foot, a long narrowing throat
    L.shaft(0, 0, 24, 2.0, 21, top_radius=18, **lit)
    L.shaft(0, 0, 18.5, 19, 47, top_radius=8.5, floor=False, **lit)
    L.chamber((0, 46, 0), (10, 6, 10), **lit)
    L.chamber((0, 0.4, -7), (19, 5.0, 17.5), floor=-1.7, wet=1.0, mineral=0.3)
    # Beaches where the tide comes and goes
    L.tunnel([(15, 2.0, 13), (9, 0.1, 6), (5, -1.7, 1)], radius=4.2, wet=0.9)
    L.tunnel([(-15.5, 2.0, 12), (-10, 0.2, 6), (-6, -1.7, 2)], radius=3.4, wet=0.9)

    # ---- Lift wreck and the way in
    L.shaft(-14, 64, 3.6, 5.0, 36, wet=0.5)
    L.chamber((-14, 7.5, 60), (8.5, 5.5, 8), floor=5.0, wet=0.5)
    L.chamber((-6.5, 1.8, 34.5), (6.5, 4.8, 6), floor=-1.2, wet=1.0, mineral=0.4)
    L.tunnel([(-14, 5.0, 55), (-14, 4.3, 50), (-12.6, 3.0, 45.5), (-10, 1.4, 41.5), (-7.6, -0.6, 37.5), (-6.6, -1.2, 35)], radius=1.95, wet=0.8)
    # The balcony
    slab(L, 0, 6.0, 20.5, 6.0, 3.6, thick=2.4)
    steps(L, (5.4, 6.0, 20.2), (15.5, 2.05, 16.2), 2.8)
    steps(L, (-5.4, 6.0, 20.2), (-15.5, 2.05, 15.6), 2.8)
    L.tunnel([(-5.5, -1.2, 33.5), (-3, -0.2, 31), (0.8, 1.5, 29.6), (3.4, 3.1, 27.4), (3.6, 4.6, 24.6), (2.6, 5.6, 22.2), (1.5, 6.0, 20)], radius=2.1, wet=0.8)
    # S1: the low door, under the balcony
    L.tunnel([(1.0, -1.7, 9.5), (2.0, -1.7, 14), (4.5, -1.6, 20), (9, -0.8, 26), (14, 1.0, 31), (18, 2.4, 34)], radius=1.5, stretch=1.0, wet=1.0, rough=0.5)
    L.chamber((20.5, 4.4, 37), (4.6, 3.4, 4.6), floor=2.4, wet=0.8, mineral=0.6)
    # S2: a hollow in the north wall, one arm's reach above high water
    L.chamber((13.5, 3.0, -21.5), (3.4, 2.4, 3.4), floor=1.75, wet=0.8)

    # ---- The threads: broken columns out in the void
    L.pillar(-8.5, -13, -3, 1.6, radius=1.7, waist=0.85, rough=0.6, wet=0.7)
    slab(L, -8.5, 5.2, -13, 2.3, 2.3)
    L.pillar(10, -9.5, -3, 6.7, radius=1.8, waist=0.8, rough=0.6, wet=0.7)
    slab(L, 10, 10.4, -9.5, 2.5, 2.4)
    L.pillar(-12.2, -0.5, -3, 8.6, radius=2.2, waist=0.8, rough=0.6, wet=0.6)
    slab(L, -12.2, 12.9, -0.5, 3.1, 3.0)
    # S3: the spire the light falls on
    L.pillar(0, 0, -3, 21.8, radius=1.75, waist=0.6, rough=0.7, wet=0.8, mineral=0.6)
    slab(L, 0, 25.4, 0, 2.0, 2.0, thick=1.6)
    # Alcoves for things that spit
    L.chamber((21, 9.6, -7), (4, 2.6, 3.2), floor=8.4, wet=0.6)
    L.chamber((-18.5, 14.0, -9), (3.6, 2.4, 3), floor=12.9, wet=0.6)

    # ---- The middle terrace and pool
    L.chamber((0, 20.5, -26), (20, 9, 12.5), floor=17.8, wet=0.7, mineral=0.5)
    L.chamber((5, 16.5, -26.5), (10.5, 2.8, 6.4), floor=14.8, wet=1.0, mineral=0.3)
    L.tunnel([(1.5, 16.9, -21), (-0.5, 16.9, -17.5), (-1.5, 16.8, -13)], radius=1.5, wet=1.0)       # the spillway
    L.tunnel([(17, 17.8, -28), (11.5, 16.4, -28), (6, 14.8, -27)], radius=2.4, wet=0.9)               # its beach
    steps(L, (16.6, 17.8, -28.6), (8.6, 14.9, -27.2), 3.2, wet=0.9)
    for edge in ([(-12.9, -16.0), (-11.4, -16.7), (-10.4, -17.35), (-8.8, -18.0), (-7.4, -18.8), (-6.0, -19.7)], [(8.3, -19.9), (9.6, -18.2), (11.3, -16.9), (12.8, -15.8)]):
        lip(L, edge, 17.8)
    # Stumps of stone across the pool's lip: the water runs out between them and a swimmer does not
    for x, z, r, top in ((-1.5, -20.1, .40, 17.9), (-.35, -20.0, .34, 17.6), (.75, -19.75, .42, 18.1), (1.9, -19.7, .34, 17.7), (3.0, -19.75, .40, 18.0), (4.1, -19.6, .36, 17.7), (5.2, -19.7, .42, 18.0), (6.2, -19.3, .38, 17.8)):
        L.hall((x, top - 1.5, z), (r, 1.5, r), round=.25, op=FILL, blend=.2, rough=.2, wet=.9, mineral=.5)
    # Boat camp
    L.tunnel([(1, 17.8, -36), (2, 17.9, -40)], radius=1.7, **dark)
    L.chamber((2.5, 19.6, -46), (8, 4.6, 6.4), floor=17.9, wet=0.25)

    # ---- The drowned stair
    L.tunnel([(-20.5, 2.0, 4), (-25.5, 3.0, 5), (-30, 3.8, 6)], radius=2.0, **dark)
    L.shaft(-35.5, 6, 5.6, 0.2, 13.5, top_radius=4.6, wet=1.0, mineral=0.6)
    # Whoever falls back into the first lock can walk out at any tide; and no hollow under the lip to be caught in
    steps(L, (-29.6, 3.4, 6.6), (-32.8, 0.3, 10.4), 2.8, thick=4.0, wet=1.0)
    slab(L, -30.0, 2.9, 5.1, 1.0, 2.0, thick=3.4, wet=1.0); slab(L, -29.4, 3.4, 7.7, 0.7, 0.7, thick=3.4, wet=1.0)
    L.tunnel([(-39.4, 5.5, 2.8), (-44, 7.4, -0.5), (-46, 9.8, -7)], radius=1.9, **dark)
    L.shaft(-46, -13.5, 6.4, 6.3, 18, top_radius=5.0, wet=1.0, mineral=0.6)
    L.tunnel([(-50.5, 6.3, -12.5), (-54.5, 5.8, -11.5), (-58.5, 7.4, -9.5), (-62, 9.9, -8)], radius=1.35, stretch=1.0, wet=1.0)
    L.chamber((-66, 12.2, -7), (5.6, 4.2, 5.2), floor=9.9, wet=0.5, mineral=0.7)
    L.tunnel([(-46, 10.2, -18.8), (-46.5, 11.2, -25), (-41, 13.4, -32.5), (-31, 15.8, -35), (-22, 17.6, -32), (-15, 17.8, -29)], radius=2.0, wet=0.7)

    # ---- The choir
    L.tunnel([(20.5, 2.0, 5), (27, 2.7, 6), (31, 3.4, 5)], radius=2.1, **dark)
    L.chamber((38, 8.5, 4), (11, 9.5, 9.5), floor=3.4, wet=0.35)
    for x, z, r in ((34.5, 7.5, 0.9), (41, 7, 1.1), (36, 0, 1.0), (43.5, 0.5, 0.8)):
        L.pillar(x, z, 2.4, 17, radius=r, waist=0.8, rough=0.5)
    # None before the door: from the shore you see who walks the nave
    L.tunnel([(40, 3.4, -4), (45.5, 5.0, -12), (42, 7.6, -21), (36, 10.2, -27)], radius=2.3, stretch=1.35, wet=0.3)
    L.tunnel([(32, 3.5, -3), (27.6, 5.8, -10), (28.4, 8.4, -18), (31, 10.8, -25)], radius=2.0, stretch=1.4, wet=0.3)
    L.tunnel([(43, 6.7, -17.5), (36, 7.4, -15), (28.3, 7.8, -16)], radius=1.6, stretch=1.2, wet=0.3)
    L.chamber((34.5, 14, -31), (9.5, 7, 8), floor=11.0, wet=0.4)
    for x, z, r in ((32, -29, 0.8), (37.5, -33, 0.9)):
        L.pillar(x, z, 10, 20, radius=r, waist=0.8, rough=0.5)
    L.tunnel([(37, 11.0, -36.5), (34, 12.4, -43), (25, 15.0, -45), (18, 17.0, -38.5), (14.5, 17.8, -32)], radius=2.1, stretch=1.25, wet=0.5)
    # S4: the pipe that sounds a fifth lower
    L.tunnel([(45.5, 5.0, -12), (50, 5.2, -11), (55, 5.8, -13), (58, 6.2, -17)], radius=1.35, stretch=1.1, wet=0.2)
    L.chamber((59, 7.6, -20.5), (3.6, 3.0, 3.6), floor=6.2, wet=0.2, flesh=0.15)

    # ---- The rib stair
    L.tunnel([(-15.5, 17.8, -24), (-23, 19.3, -18.5), (-28.5, 21.8, -8), (-28.6, 24.4, 4), (-24, 27.2, 15), (-16.5, 30.4, 22.5), (-15.0, 31.8, 26.0), (-11.6, 33.2, 28.8)], radius=2.5, stretch=1.3, wet=0.45, flesh=0.08)
    L.tunnel([(-28, 21.9, -7), (-20, 21.6, -5), (-13, 21.5, -4)], radius=1.7, **lit)
    L.tunnel([(-24.5, 27.1, 14), (-17, 27.0, 9), (-10, 27.0, 5)], radius=1.7, **lit)
    slab(L, -14.4, 26.95, 7.5, 2.0, 2.2, yaw=32)
    slab(L, -15.6, 21.5, -4.4, 2.9, 2.0, thick=1.8, yaw=-8)

    # ---- The upper gallery, pool and laboratory
    L.chamber((0, 36, 21.5), (17.5, 7.5, 11), floor=33.2, wet=0.6, mineral=0.4)
    L.chamber((-3, 32.4, 22), (7.6, 2.4, 5.2), floor=30.5, wet=1.0)
    L.tunnel([(4.5, 33.2, 20.5), (1, 31.4, 21.5), (-2, 30.5, 22)], radius=2.2, wet=0.9)
    # S5: the drain
    L.shaft(-7.0, 24.0, 1.15, 26.0, 31.4, floor=False, wet=1.0)
    L.tunnel([(-7.0, 26.0, 24.0), (-4, 26.3, 28.5), (0, 27.0, 32)], radius=1.5, wet=0.8, flesh=0.2)
    L.chamber((3, 28.6, 35), (4.4, 3.0, 3.8), floor=27.0, wet=0.3, flesh=0.35)
    # The way out of it: the water came down 6 m of smooth pipe, so nobody climbs back. It leaves above the ledge in the bell
    L.tunnel([(-7.0, 26.0, 24.0), (-9.6, 26.2, 20.0), (-11.6, 27.4, 15.8), (-12.6, 28.8, 11.8), (-13.3, 28.9, 8.4)], radius=1.45, wet=0.8, flesh=0.1)
    L.tunnel([(12, 33.2, 23.5), (16, 33.4, 25.5)], radius=2.2, wet=0.3)
    L.chamber((21, 35.4, 28.2), (8.1, 4.2, 6.6), floor=33.4, wet=0.15)

    L.chamber((30.2, 34.7, 32.2), (2.6, 2.4, 2.2), floor=33.4, rough=0.4, wet=0.3, flesh=0.4)
    L.hall((31.2, 34.6, 34.93), (1.35, 1.9, 0.95), op=FILL, round=0.25, blend=0.35, rough=0.12, wet=0.5, flesh=0.6)      # the wall under her hand

    # The two quiet puzzles (docs/PUZZLES.md): her card room behind the laboratory, and the small locks behind her camp
    L.tunnel([(23, 33.4, 24), (23, 33.4, 17.8)], radius=1.7, wet=0.1)
    L.tunnel([(1.8, 17.9, -49.8), (1.8, 17.9, -54.4)], radius=1.65, wet=0.7)

    # ---- The passage and the black lake
    L.tunnel([(26.5, 33.4, 32.5), (30, 32.6, 40), (28, 30.4, 50), (20.5, 27.6, 58), (15, 25.0, 67), (10, 23.6, 77), (8, 23.2, 86)], radius=2.3, stretch=1.2, rough=0.5, wet=0.8, flesh=0.75)
    # Her corner of the laboratory, walled off by the rock but for one opening. See cistern_veil.gd
    vx, vz, vyaw = VEIL
    L.hall((vx, 36, vz), (5.0, 4.4, 0.5), yaw=vyaw, op=FILL, round=0.2, blend=0.4, rough=0.35, wet=0.4, flesh=0.35)
    nx, nz = math.sin(math.radians(vyaw)), math.cos(math.radians(vyaw))
    L.tunnel([(vx - nx * 1.7, 33.4, vz - nz * 1.7), (vx + nx * 1.7, 33.4, vz + nz * 1.7)], radius=1.6, stretch=1.2, rough=0.3, wet=0.4, flesh=0.35)
    # Rock round the wall she died against, so that it closes the passage like a lid and shows no edge. See camps.WALL
    L.hall((31.2, 34.8, 34.93), (1.35, 2.2, 0.95), op=FILL, round=0.25, blend=0.3, rough=0.12, wet=0.5, flesh=0.6)
    L.hall((27.55, 35.7, 35.56), (3.0, 2.9, 0.34), yaw=205, op=FILL, round=0.15, blend=0.4, rough=0.35, wet=0.5, flesh=0.6)
    L.tunnel([(27.3, 33.4, 34.1), (28.5, 33.3, 36.7)], radius=1.75, stretch=1.25, rough=0.25, wet=0.6, flesh=0.7)
    L.chamber((0, 30, 106), (32, 20, 27), floor=23.2, rough=1.0, wet=0.9, flesh=0.55)
    L.chamber((0, 22.8, 114), (31, 5.0, 19.5), floor=19.5, wet=1.0, flesh=0.5)
    L.chamber((0, 38, 136), (37, 29, 25), floor=19.5, wet=0.9, flesh=0.8, rough=0.7)
    for side in (-1, 1):
        L.tunnel([(side * 27, 23.2, 96), (side * 35, 23.6, 98), (side * 43, 24.4, 105)], radius=2.6, flesh=0.6, wet=0.7)
    L.pillar(-13, 88, 22, 46, radius=1.7, waist=0.7, flesh=0.5, wet=0.8)
    L.pillar(14, 91, 22, 46, radius=1.4, waist=0.7, flesh=0.5, wet=0.8)
    slab(L, -23, 25.4, 89.5, 4.0, 3.0, thick=3.0, flesh=0.4)
    steps(L, (-19.5, 25.3, 88.5), (-14.5, 23.25, 85.5), 2.2, flesh=0.4)


# Pools: name, mean level, bed, ellipse centre and radii for the glowing tide line, wading box. See cistern_pool.gd.
VEIL = (26.8, 31.9, 47.7)      # x, z, yaw of the opening between the laboratory and her corner of it
POOLS = [
    ("LowerPool", 0.0, -1.7, (0, -4), (26, 28), (-22, -26, 22, 20)),
    ("DipPool", 0.0, -1.2, (-6.5, 36), (9, 10), (-14, 30, 1, 46)),
    ("MiddlePool", 16.4, 14.8, (4, -26.5), (13, 9.5), (-7, -34, 17, -18.0)),
    ("StairPool", 2.2, 0.2, (-35.5, 6), (7, 7), (-41.6, 0, -29.4, 12)),
    ("WellPool", 8.3, 5.8, (-51, -12.5), (14, 9), (-60, -20.4, -39.5, -6.8)),
    ("UpperPool", 31.9, 30.5, (-3, 22), (9.5, 7), (-11.5, 16, 5.5, 28)),
    ("GrottoPool", 0.0, -1.7, (6, 22), (9, 9), (1, 20, 16, 32)),
]


def water(L):
    for name, y, bed, c, r, (x0, z0, x1, z1) in POOLS:
        if name == "MiddlePool":        # its sheet stops at the rock, but for the spillway: past that it would hang over the bell
            L.water(-1.5, -19.8, 6, z1, y, "tidal", wade=False)
            L.water(x0, z0, x1, -19.8, y, "tidal", wade=False)
        # These two are seen further than they are deep to anybody: the sheet runs on to the rock, the pool ends where it did
        elif name == "DipPool":
            L.water(x0, 26.5, x1, z1, y, "tidal", wade=False)
        elif name == "WellPool":
            L.water(-63.6, z0, x1, z1, y, "tidal", wade=False)
        else:
            L.water(x0, z0, x1, z1, y, "tidal", wade=False)
        L.node("CisternPool", ((x0 + x1) / 2, y, (z0 + z1) / 2), name=name, size=(x1 - x0, 3.6, z1 - z0), bed=bed, shore=(*c, 0), shore_radii=(*r, 0), groups=["tidal"])
    L.water(-46, 78, 46, 142, 22.7, "water", wade=False)
    L.node("CisternPool", (0, 22.7, 110), name="BlackLake", size=(68, 3.6, 52), bed=19.5)


def make():
    L = Cisterns("l3_cisterns", "The Cisterns", seed=33)
    L.settings["environment"] = "cistern"
    L.settings["rock"] = "rock"
    L.settings["fx"] = dict(interval=9.0, strength=0.5, breath_period=36.0, tide_period=36.0, tide_height=2.5, dust=0.35, ceiling_dust=False, open_sky=0.0)
    rock(L)
    water(L)
    L.start(-12, 5.0, 58, 0)
    for name, x, y, z, w, h, d in (("LowerGlass", 0, 5, -2, 50, 22, 50), ("MiddleGlass", 3, 20, -26, 42, 13, 26), ("UpperGlass", -2, 36, 21, 36, 12, 24), ("LakeGlass", 0, 36, 108, 76, 50, 60)):
        L.node("ReflectionProbe", (x, y, z), name=name, size=(w, h, d), max_distance=60, box_projection=True, intensity=1.0, blend_distance=3.0)
    L.node("CisternFall", (0, 49, 0), name="Fall")
    L.node("CisternSpill", (-1.5, 16.95, -16.2), 180, name="Spill", width=3.2, fall=16.5, level=16.4)
    camps.dress(L)
    play.fill(L)
    print("grown:", reef.grow(L, POOLS))
    down = dict(up=(-1, -0.55), clear=0, far=80)
    for lo, hi, density, size in (((-26, 3, -26), (26, 52, 14), 0.34, (0.6, 2.4)), ((-22, 17, -40), (22, 32, -14), 0.16, (0.5, 1.5)), ((-18, 33, 14), (12, 46, 34), 0.20, (0.5, 1.6)),
            ((-13, 1, 27), (6, 8, 44), 0.16, (0.4, 1.0)), ((-62, 2, -24), (-28, 20, 14), 0.22, (0.5, 1.5)), ((-34, 18, -24), (-14, 38, 26), 0.10, (0.4, 0.9)), ((-4, 1, 16), (26, 9, 42), 0.25, (0.4, 0.9)),
            ((-34, 24, 80), (34, 52, 119), 0.17, (0.8, 2.6)), ((9, 1, -26), (18, 7, -17), 0.5, (0.3, 0.7))):
        L.scatter("kelp", density, lo=lo, hi=hi, scale=size, cluster=0.55, **down)
    L.scatter("stalactite", 0.05, up=(-1, -0.7), scale=(0.6, 2.2), cluster=0.4, far=60)
    L.litter(None, None, plants=0.5)
    L.scatter("shell_cluster", 0.06, up=(0.6, 1), mask=("wet", 0.35), scale=(0.5, 1.4), edge=0.8, cluster=0.5, align=0.7)
    L.scatter("frond_glow", 0.035, up=(0.6, 1), mask=("wet", 0.5), scale=(0.35, 0.9), cluster=0.6, edge=0.8, align=0.3, far=60)
    L.scatter("amber_lump", 0.2, mask=("mineral", 0.75), align=0.9)
    for x, y, z in ((0, 30, 0), (0, 10, 5), (0, 44, 0), (0, 22, -26), (0, 36, 20), (38, 8, 4), (35, 14, -31), (-36, 9, 6), (-46, 13, -13), (21, 36, 28), (0, 34, 100), (-28, 26, 0), (2.5, 20, -46), (-14, 9, 60), (-6, 3, 37), (28, 32, 45), (18, 28, 62)):
        L.light("fill", x, y, z, reach=13, energy=1.6, color="4a8ea8")
    for f in (("low", -3, 7), ("choir and stair", 5, 13), ("middle", 14, 20), ("ribs", 20, 30), ("upper", 30, 36), ("lake", 19, 27)):
        L.floor_map(*f)
    for n, x, y, z in (("shore", 0, 2, 14), ("drain way out", -11.6, 27.4, 15.8), ("low door", 20.5, 2.4, 37), ("terrace", -10, 17.8, -26), ("boat camp", 2.5, 17.9, -46), ("nave", 38, 3.4, 4), ("loft", 34.5, 11, -31), ("fifth", 59, 6.2, -20.5),
            ("lance camp", -66, 9.9, -7), ("gallery", 8, 33.2, 22), ("lab", 21, 33.4, 28), ("lake", 0, 23.2, 88), ("card room", 23, 33.4, 21.6), ("small locks", 1.8, 17.9, -53.2)):
        L.mark(n, x, y, z)
    E = 1.65
    for name, x, y, z, tx, ty, tz in (
            ("a1_wreck", -9, 5, 55, -15, 7, 64), ("a2_wreck_out", -15, 5, 62, -14, 5.5, 50), ("a3_dip_in", -12, 2.6, 44, -6, 1, 34), ("a4_dip_back", -3, -0.2, 31, -9, 1, 38), ("a5_mouth", 3.6, 4.7, 25, 0, 9, 0),
            ("b1_balcony", 0, 6, 19, 0, 13, -10), ("b2_up", 0, 6, 19, 0, 36, -4), ("b3_shore_e", 19, 2, 8, -8, 5, -10), ("b4_shore_w", -19, 2, 9, 10, 5, -8), ("b5_pool_s", 2, -1.7, -16, 0, 8, 18), ("b6_beach", 14, 2, 14, 2, 0, -2),
            ("c1_terrace_w", -16, 17.8, -27, 8, 18, -26), ("c2_terrace_e", 16, 17.8, -28, -8, 18, -24), ("c3_lip", -6, 17.8, -19, 2, 8, 8), ("c4_camp", 2, 17.9, -40, 3, 18.5, -48), ("c5_camp_out", 4, 17.9, -49, 1, 19, -36),
            ("d1_lock1", -31, 3.8, 6, -40, 6, 3), ("d2_lock1_back", -40.5, 5.9, 2, -31, 5, 8), ("d3_lock2", -46, 9.8, -7, -46, 10.5, -20), ("d4_siphon", -51, 6.3, -12.5, -60, 7, -9), ("d5_lance", -62, 9.9, -8, -69, 11, -6),
            ("e0_shore_door", 18.6, 2.0, 5.6, 42, 5.4, 5.2), ("e1_nave", 29, 3.2, 5.5, 44, 8, 2), ("e2_nave_back", 45, 3.4, 6, 32, 6, 2), ("e3_low", 45, 4.8, -10, 41, 8, -22), ("e4_high", 28, 6, -11, 29, 10, -22), ("e5_loft", 32, 11, -26, 36, 14, -36), ("e6_fifth", 56, 5.9, -14, 60, 7.5, -22),
            ("g1_ribs", -26, 20.4, -13, -29, 23, 0), ("g2_window", -20, 21.6, -5, 0, 24, 0), ("g3_ribs_up", -27, 25.6, 9, -16, 31, 22), ("g4_window2", -14.4, 27, 7.5, 6, 22, -14),
            ("h1_gallery", 9, 33.2, 27, -8, 33, 14), ("h2_gallery_back", -12, 33.2, 20, 10, 34, 24), ("h3_edge", 3, 33.2, 13.5, 0, 14, -16), ("h4_lab", 15, 33.4, 25.4, 25, 34.4, 30), ("h5_lab_back", 26, 33.4, 31, 15, 35, 24), ("h6_drain", 0, 27, 32, 5, 28, 36),
            ("h6_drain_out", -8.6, 26.1, 21.8, -12.6, 30, 11), ("i1_passage", 29, 32.8, 38, 28, 31, 50), ("i2_passage2", 16, 25.6, 65, 10, 24, 78), ("j1_lake", 8, 23.2, 85, 0, 30, 128), ("j4_eye", 3, 23.2, 95.5, 0, 34, 119), ("j5_eye_far", 9, 23.4, 84.5, 0, 30, 119), ("j2_lake_w", 18, 23.2, 88, -24, 26, 92), ("j3_lake_back", -4, 23.2, 96, 8, 26, 78),
            ("s1_low_door", 18, 2.4, 34, 22, 3.6, 39), ("c6_drum", -8.0, 17.8, -28.0, -10.4, 19, -31.2), ("c7_camp_table", 1.2, 17.9, -46.5, 3.6, 18.7, -50), ("d6_lance_bench", -65.5, 9.9, -5.2, -69.5, 10.9, -6.6), ("e7_post", 47.6, 3.4, 2.6, 45.4, 4.2, -1.2),
            ("h7_chart", 18.9, 33.4, 26.0, 19.8, 34.7, 22.9), ("h8_her", 27.0, 33.4, 32.1, 30.1, 34.2, 33.8), ("h9_her_close", 31.5, 32.5, 32.3, 30.0, 34.25, 33.8), ("h9_plants", 21.4, 33.4, 30.6, 21.8, 34.1, 33.6), ("h10_lab_table", 23.2, 33.4, 28.0, 18.8, 34.1, 32.4), ("h11_lab_wide", 24.8, 33.4, 29.4, 16.6, 34.6, 30.2), ("h12_lab_listen", 20.0, 33.4, 26.4, 24.2, 34.2, 32.6), ("h13_copies", 25.0, 33.4, 25.4, 25.3, 34.7, 23.2), ("i3_wall", 26.0, 33.4, 30.8, 27.9, 35.0, 35.4), ("s3_light", 0.6, 25.4, 1.2, -12, 22, -12), ("p1_cards", 22.6, 33.4, 25.4, 23, 34.6, 18), ("p2_locks", 1.2, 17.9, -45.0, 1.8, 19.2, -55), ("h5_veil", 23.4, 33.4, 29.0, 26.8, 35, 31.9), ("s5_cards", 2.6, 27, 34.4, 3, 28.0, 38.2), ("s2_high_ledge", 8, -0.5, -16, 14, 3, -22)):
        L.view(name, (x, y + E, z), (tx, ty, tz), 74)
    return L
