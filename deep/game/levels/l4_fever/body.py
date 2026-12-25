"""The carved shape of the Fever: every space, passage, shelf and shaft. Plan and reasoning: deep/docs/levels/l4_fever.md.

The breathing hall stands at the origin. Angles are compass degrees round it: 0 north (-Z), 90 east.
"""
import math

import numpy as np

import solids
from cavekit import FILL
from tissue import ring_at

HALL = (0, 10, 0)
GALLERY = 27.6          # radius people walk along the gallery at
GALLERY_Y = 9.5
GARDEN = (-62, 4)
FOOT = (221, 214)       # where the petal stair can be walked on to from the side: only while it is low
# Shelves of the gallery, compass angles. Between them are the wind gaps: clockwise when she breathes in.
ARCS = dict(south=(150, 236), west=(257, 316), north=(337, 398), east=(418, 462))

# The canal: points at the surface of the blood. Forks at F1 and F2, both sides meet again.
BLOOD = 1.3             # depth over the bed
CANAL = dict(
    spring=[(82, -3.6, 38), (68, -3.6, 28), (59, -3.6, 15), (62, -3.6, 2), (76, -3.7, -8), (92, -3.8, -14)],
    rapids=[(92, -3.8, -14), (103, -4.2, -26), (107, -5.0, -44), (101, -5.6, -60), (92, -5.7, -70)],
    slow=[(92, -3.8, -14), (107, -3.8, -13), (122, -3.9, -22), (129, -4.0, -38), (122, -4.3, -56), (108, -5.4, -68), (92, -5.7, -70)],
    lock=[(92, -5.7, -70), (81, -5.8, -78), (72, -5.8, -82)],
    pipes=[(72, -5.8, -82), (60, -5.9, -92), (45, -6.0, -92), (36, -6.0, -84), (31, -6.0, -72)],
    fine=[(72, -5.8, -82), (62, -5.9, -74), (52, -5.9, -70), (41, -6.0, -72), (31, -6.0, -72)],
    basin=[(31, -6.0, -72), (30, -6.0, -58)],
)
NERVE = (-41.0, -14.2, -89.5)
# Gutters in the hall floor, from the walls to the windpipe
CHANNELS = [[(-24.5, 8.5), (-17.5, 6.0), (-12.5, 5.4), (-6.2, 2.4)], [(22, -9.5), (15.6, -5.6), (11.0, -5.8), (6.2, -2.0)], [(4.0, 25), (2.2, 18.5), (3.4, 12.5), (1.8, 6.4)], [(-10.5, -24.5), (-6.4, -18), (-6.6, -12), (-2.6, -6.2)]]
BORE = [(-9, 0.4, -41), (4, 0, -54), (7, -1, -90), (0, -3, -130), (-8, -5, -170), (-4, -7, -212), (0, -7, -236), (3, -8.4, -264)]
# Where the bore has torn into the Garden: from the tunnel, through the wall, into the light
TEAR = [(-0.6, -7.0, -227), (6.5, -6.7, -229.5), (13, -6.5, -232)]


def hall(L):
    L.vault(HALL, (33, 23, 33), ribs=14, rib=2.3, turn=0.25, floor=0.0)
    for name, (a, b) in ARCS.items():
        L.arc((0, 0), 29.3, a, b, GALLERY_Y, width=9.6, thick=2.4)
    # From the balcony down to the floor, round the south-east
    L.arc((0, 0), GALLERY + 0.9, 152, 108, GALLERY_Y, 0.0, width=6.4, thick=1.9)          # thin: the way to Relay Four goes under it
    # A shelf that only the wind reaches, over the gap in the south-east
    L.arc((0, 0), 31.0, 136, 121, 11.2, width=5.0, thick=1.8)
    # The nest: high in the north wall, where a flight on the updraught may end
    L.duct([ring_at((0, 0), 30.0, 9, 14.6), ring_at((0, 0), 36.0, 9, 14.8)], radius=2.0, ring=0.2)
    L.chamber(ring_at((0, 0), 41.0, 9, 16.6), (5.2, 3.6, 4.6), floor=14.8, blend=2.2)
    # The windpipe
    L.shaft(0, 0, 5.4, -14, 1.0, top_radius=6.0, blend=2.2)
    L.rings.append([0, -14, 0, 0, 0.4, 0, 0, 5.6, 1.7, 0.45])
    L.vault((0, -11.5, 0), (9, 6, 9), ribs=10, rib=0.4, floor=-14.0)
    # Halfway down, on the south side, a side vessel that everyone falls past
    L.duct([(1.0, -8.0, 4.6), (3.0, -8.0, 9.5)], radius=1.35, ring=0.15, floor=0.9)
    L.chamber((4.0, -6.4, 13.0), (3.4, 2.4, 3.4), floor=-8.0)
    for pts in CHANNELS:
        L.duct([(x, -0.30, z) for x, z in pts], radius=1.0, floor=0.0, ring=0.0, blend=0.5)
    # Low places round the foot of the lobes
    for a, r, w in ((32, 25, 3.6), (118, 23, 3.2), (238, 24, 3.6), (322, 25, 3.0)):
        p = ring_at((0, 0), r, a, 0)
        L.chamber((p[0], 0.4, p[2]), (w, 1.6, w), floor=-0.55)


def arrival(L):
    L.duct([(-13, 13.4, 122), (-9, 12.4, 112), (0, 11.2, 104), (4, 10.2, 94), (1, 9.5, 84)], radius=2.3, ring=0.35)
    L.chamber((-13, 15.0, 123), (4.2, 3.4, 4.2), floor=13.4)
    # The blowhole, down which the player comes from Topside: a ledge, a rope, daylight far above
    L.shaft(-13, 124.4, 3.6, 16, 48, top_radius=2.4, blend=2.0)
    L.shelf((-17.5, 25.0, 127.2), (-8.5, 25.0, 127.2), 4.6, 2.4)
    L.vault((0, 13, 71), (13, 9.5, 12.5), ribs=9, rib=0.8, floor=9.5)
    # What is seen first from the ledge: across the shaft a throat runs down into the wardens' court, on a line from the eye to its far door
    L.duct([(-12.0, 24.4, 121.8), (-8.1, 19.8, 101.8), (-4.2, 15.2, 81.8)], radius=1.9, ring=0.35)
    for x, z, a in ((-11.5, 74, 0), (11.5, 74, 0), (-9.5, 62.5, 0), (9.5, 62.5, 0)):       # niches the wardens stand in
        L.chamber((x, 11.4, z), (3.0, 3.2, 3.0), floor=9.5)
    L.duct([(0, 9.5, 60), (0, 9.5, 48), (0, 9.5, 38), (0, 9.5, 29)], radius=2.7, ring=0.4)


def gardens(L):
    x, z = GARDEN
    sick = dict(mineral=0.9, wet=0.6)
    L.shaft(x, z, 15.5, -1, 33, top_radius=12.0, blend=2.0, **sick)
    L.vault((x, 31, z), (13.5, 9.5, 13.5), ribs=9, rib=0.9, mineral=1.0, wet=0.7)
    L.duct([(-28, 0, 0), (-38, -0.4, 1.5), (-49, -1, 2.5)], radius=2.6, ring=0.4)
    L.duct([(-29, 9.5, -3), (-38, 10, -7), (-49, 10.5, -4)], radius=2.3, ring=0.4)
    # The petal stair: once round the wall, from the floor to the node
    for a0, a1, y0, y1, w in ((228, 114, -1, 10.5, 5.2), (112, -14, 10.5, 10.5, 4.8), (-14, -92, 10.5, 18, 4.6), (-108, -171, 18.6, 26, 4.6), (-172, -276, 26, 26, 5.0)):
        L.arc((x, z), 12.9 if y0 < 18.5 else 11.6, a0, a1, y0, y1, width=w, thick=1.7)
    # Its foot is at the far side of the way in, so there is a way up on to it from the middle of the floor as well
    # (a fan of narrow slopes, each as high as the stair is where they meet)
    for a in FOOT:
        top = -1 + (228 - a) / 114 * 11.5
        L.shelf(ring_at((x, z), 10.5 - 1.9 * (top + 1.3), a, -1.3), ring_at((x, z), 10.9, a, top + 0.1), 2.0, 1.8)
    # Out at the top, and the slide back to the hall
    L.duct([(-52, 26, 7), (-46, 25.2, 14), (-38, 18.2, 21), (-31, 13.4, 20.6), (-26, 9.9, 19.4), (-22.5, 9.5, 18.4)], radius=2.1, ring=0.06)
    # Hidden cell behind the garden's west wall
    L.duct([(x - 13, 10.5, z - 7), (x - 18, 10.8, z - 9)], radius=1.5)
    L.chamber((x - 22, 12.4, z - 11), (4.4, 3.4, 4), floor=10.8)


def nursery(L):
    dark = dict(mineral=1.0, wet=0.8)
    L.vault((-30, -10, -70), (19, 9, 17), ribs=0, floor=-15.0, **dark)
    L.chamber((-41, -11.5, -82), (9, 5, 7), floor=-14.2, **dark)
    L.duct([(-20, 0, -20), (-27, -2.6, -28), (-31, -8.5, -40), (-31, -14, -51), (-30, -15, -57)], radius=2.4, ring=0.4)
    x, y, z = NERVE
    L.duct([(x, y, z + 3.0), (x, y, z + 0.6)], radius=1.9, ring=0.0, floor=1.2)
    L.puzzle("rhythm", x, y, z)
    # The carving leaves a trench between this floor and the room's
    m = solids.Mesh(); m.box("../../levels/l4_fever/materials/rib", (2.0, 0.3, 0.96), (x, y - 0.153, z + 0.72), bevel=0.004); L.mesh(m, name="Sill_rhythm")
    # From the foot of the windpipe
    L.duct([(-6, -14, -4), (-15, -14.4, -20), (-19, -14.8, -36), (-20, -15, -50), (-22, -15, -58)], radius=2.2, ring=0.3)
    # Up out of the windpipe on foot, under the hall floor
    L.duct([(6, -14, 4), (15, -11.6, 13), (13, -8.6, 25), (0, -6, 33), (-12, -3.4, 33), (-20, -0.8, 28), (-19, 0, 20)], radius=2.0, ring=0.3)
    # Across to the gardens
    L.duct([(-45, -14.8, -64), (-58, -13, -54), (-67, -8, -40), (-69, -3, -24), (-66, -1, -10)], radius=2.1, ring=0.35)
    for px, pz, r in ((-36, -63, 1.5), (-23, -66, 1.2), (-30, -75, 1.8), (-38, -73, 1.1), (-21, -77, 1.3)):
        L.pillar(px, pz, -15, -1.5, radius=r, waist=0.55, mineral=1.0, blend=2.4)
    # The crack: down on your stomach, towards nothing
    L.duct([(-14, -15, -79), (-10.5, -15, -84), (-13, -15.2, -89)], radius=0.95, ring=0.0, floor=0.75, stretch=1.0)
    L.chamber((-16, -13.4, -92), (3.4, 2.6, 3.0), floor=-15.2)


def canal(L):
    dock = dict(blend=2.2)
    L.duct([(28, 0, 0), (37, -0.6, 1.5), (44, -2.2, 6), (48, -2.8, 9)], radius=2.6, ring=0.4)
    L.vault((51, 0.4, 10), (10, 7, 9), ribs=9, rib=0.6, floor=-2.9, **dock)
    for name, pts in CANAL.items():
        r = {"slow": 4.3, "fine": 3.9, "basin": 4.5}.get(name, 4.7)
        L.duct([(p[0], p[1] - BLOOD, p[2]) for p in pts], radius=r, floor=2.3, stretch=1.05, ring=0.5, every=3.2, wet=0.9, mineral=0.55 if name in ("fine", "basin") else 0.0)
    # A bay cut by Halden beside the pipes
    L.hall((52, -2.9, -98.5), (5.0, 2.8, 3.0), floor=-5.2, round=0.5, flesh=0.15)
    L.shelf((47.0, -5.2, -97.3), (57.0, -5.2, -97.3), 2.6, 3.0, flesh=0.2)
    # The great valve, where clots wait their turn; banks to stand on
    L.vault((90, -2, -71), (11, 9, 10), ribs=11, rib=0.7, floor=-6.7, wet=0.9)
    L.shelf((80.5, -5.0, -64), (92, -5.0, -62), 4.0, 2.4)
    # The choked basin and its banks
    L.vault((29, -2, -57), (15, 9.5, 13), ribs=0, floor=-6.8, mineral=1.0, wet=0.9)
    L.shelf((20, -5.2, -50), (38, -5.2, -48.5), 6.0, 3.0, mineral=0.8)
    L.shelf((17.5, -5.2, -52), (18, -5.0, -64), 4.4, 3.0, mineral=0.8)
    L.shelf((40.5, -5.1, -52), (41, -4.6, -62), 4.0, 3.0, mineral=0.8)
    L.shelf((18, -5.0, -64), (22, -2.2, -67.5), 3.0, 3.0, mineral=0.8)
    L.duct([(28, -5.2, -47), (28, -4.6, -40), (25, -2.2, -32), (20.5, 0, -21)], radius=2.4, ring=0.4)
    L.shelf((28, -5.2, -49.5), (28, -4.95, -42.5), 4.2, 3.0)
    L.shelf((34, -5.25, -50.5), (34.5, -7.0, -55.5), 3.4, 2.0, mineral=0.8); L.shelf((18.5, -5.2, -58.5), (23.5, -7.0, -58.5), 3.4, 2.0, mineral=0.8)          # ways out of the blood on foot
    # Behind the veil in the slow water
    L.duct([(130, -4.6, -39), (136, -3.2, -40), (141, -2.6, -44)], radius=1.6, floor=1.0)
    L.chamber((145, -0.4, -47), (5, 3.6, 4.4), floor=-2.6)


def rig(L):
    burnt = dict(flesh=0.0, wet=0.25)
    # The scabbed gate and the wound behind it
    L.duct([(0, 0, -27), (0, 0, -36), (-1, 0, -44)], radius=3.0, ring=0.5, every=1.6, floor=1.6)
    L.tunnel(BORE, radius=5.0, floor=2.9, stretch=1.0, blend=0.8, **burnt)
    # Vessels the drill has cut through: ways in for whatever lives in them
    for (x, y, z), (dx, dz), r in (((8, -0.6, -78), (9, 2), 1.7), ((2, -1.2, -92), (-10, -3), 1.7), ((6, -2.4, -112), (10, -3), 1.9), ((-4, -3.6, -140), (-9, 1), 1.7),
            ((-2, -4.6, -158), (9, -4), 1.7), ((-11, -5.4, -180), (-9, -2), 1.9), ((-1, -6.6, -198), (10, 0), 1.7)):
        L.duct([(x, y, z), (x + dx * 0.6, y + 0.4, z + dz), (x + dx, y + 1.0, z + dz * 2)], radius=r, ring=0.2, wet=0.8)
    # The way the wardens know
    L.duct([(-8, -6.6, -204), (-15, -6.2, -208), (-20, -5.4, -216), (-19, -5.6, -225), (-11, -6.7, -229), (-3, -7.05, -227)], radius=2.3, ring=0.4)
    # The tear, and the edge of a healthy place
    L.duct(TEAR, radius=2.4, ring=0.0, floor=1.4)
    L.vault((23, -2.6, -235), (12, 8, 10), ribs=9, rib=0.8, floor=-6.5)


def relay(L):
    """Halden's pumping room, driven into her side and healed round. The room itself is in works.py."""
    L.duct([(18.5, -0.25, 19.2), (22.4, -0.40, 20.7), (25.5, -0.05, 21.6), (31.4, 0, 22)], radius=2.2, ring=0.3)
    L.duct([(37, -0.6, 1.5), (36.6, -0.5, 8), (38, -0.05, 15.4)], radius=2.0, ring=0.3)          # and from the way to the dock
    L.chamber((36, 2.2, 20), (6.4, 4.4, 6.4), floor=-0.2)


def carve(L):
    for part in (hall, arrival, gardens, nursery, canal, rig, relay):
        part(L)
