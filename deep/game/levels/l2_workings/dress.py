"""Lamps, props, signs and marks on the wall. Warm where people worked, cold down the Bore, red in the deep parts."""
import math

import numpy as np

import names
import parts as P
import settle
from sets import KIT
from grid import node
from solids import Mesh, euler

at = P.at
MAT = "../../levels/l2_workings/materials/"
CHALK = "../../../levels/l2_workings/textures/decals/"
SIZE = dict(w_=(2.4, 0.8), n_=(1.3, 0.91), t_=(1.1, 0.86), p_=(0.9, 1.27), sign_arch=(1.2, 0.84), sign_shaftdanger=(1.2, 0.75), sign_warm=(0.9, 0.9), sign_days=(0.9, 0.9), poster_down=(0.8, 1.12), poster_sleep=(0.8, 1.12), poster_amber=(0.8, 1.12), sign_firstaid=(1.0, 0.16))


def sign(m, name, x, y, z, yaw, posts=0.0, scale=1.0):
    """A plate whose face looks along -Z of yaw. y: its middle. posts: legs of that length below the middle."""
    w, h = next(v for k, v in SIZE.items() if name.startswith(k)); w *= scale; h *= scale
    k = Mesh(); own = name[1] == "_"
    k.box("steel_dark", (w + 0.06, h + 0.06, 0.03), (0, 0, 0.02)); k.quad((MAT if own else "") + name, w, h, (0, 0, -0.004))
    if posts:
        t = max(0.06, 0.06 + (posts - 1.2) * 0.07)
        for s in (-1, 1):
            k.beam("steel_dark", (s * w * 0.4, -posts - 0.35, t / 2 + 0.03), (s * w * 0.4, h * 0.45, t / 2 + 0.03), (t, t), grime=0.4)
    m.merge(k, (x, y, z), yaw)


def build(L):
    lights(L)
    m = Mesh()
    arrival(L, m); yard(L, m); east(L, m); timber(L, m); sump(L, m); arena(L, m); secrets(L); doors(L)
    L.mesh(m, solid=False, name="Signs", far=0)


def lights(L):
    cold = "a9c8e8"
    L.light("shaft", 0, 50, 0, reach=95, energy=90, angle=9, priority=3, fog=4)
    for y in (18, 6, -8, -22):
        L.light("fill", 0, y, 0, reach=30, energy=1.5)
    # Lamps on the gantry: a row for each fuse that goes in
    for k, ys in enumerate(((2, 8, 14), (-6, -12, 20), (-18, -24, -30))):
        for y in ys:
            for s in (-1, 1):
                L.light("caged", s * 3.3, y, 3.6 * s, group=f"leg{k + 1}", reach=15, energy=3.2, color="ffd9a0", shadow="off")
    # Yard: warm pools under every lamp, light on the walls behind
    L.light("flood", -9, 0, 23.5, yaw=-160, priority=2, fog=0.5); L.light("flood", 12.5, 0, 26, yaw=-120, priority=2, fog=0.5)
    L.light("flood", -3.6, 0, 24.5, yaw=8, pitch=16, priority=3, reach=40)           # up at the gantry
    for x, y, z in ((-20, 6.0, 28), (-5, 6.5, 35), (8, 6.5, 35), (23, 5.6, 24), (-23, 5.2, 17)):
        L.light("caged", x, y, z, reach=14, energy=8.8)
    L.light("caged", 22, 5.2, 13, reach=12, energy=9.5)
    L.light("spot", 0, 7.6, 25, reach=13, energy=9, angle=44, shadow="off")
    L.light("fill", 0, 5, 30, reach=26, energy=2.2, color="8a6a4c"); L.light("fill", -20, 5, 20, reach=14, energy=1.6, color="8a6a4c"); L.light("fill", 21, 5, 18, reach=14, energy=1.6, color="8a6a4c")
    L.light("emergency", 1.45, 4.3, 21.2, yaw=180, energy=1.6)
    L.light("desk", -9.4, 0.80, 46.9, yaw=160)
    # Arrival and the way down
    L.light("caged", *at(-135, 25, 15.6), energy=5.5, reach=15); L.light("fill", *at(-135, 26, 14), energy=1.6, color="8a6a4c")
    for p in ((-31, 13.0, -9), (-37.4, 10.4, 0), (-33.5, 5.4, 13.5)):
        L.light("caged", *p, reach=13, energy=5)
    L.light("fill", -20, 11.5, -5.5, reach=8, energy=2.2, color=cold)
    # East: hot rock, and hard white work lamps to see it by
    L.light("caged", 31, 2.7, 15.4, energy=6.0, reach=10); L.light("caged", 45, 1.5, 9.4, energy=4.5, reach=13)
    L.light("caged", 44, 3.6, 20, reach=9, energy=4)
    white = "b8d2f4"
    L.light("flood", 52.5, -2, 0.0, yaw=-75, priority=2, energy=12, color=white, fog=0.7); L.light("flood", 71.4, 4.05, -15.4, yaw=60, energy=12, priority=2, color=white, fog=0.7)
    L.light("flood", 84.0, 1, 3.4, yaw=35, energy=10, color=white, fog=0.6); L.light("flood", 77.6, 4.5, -15.4, yaw=-55, energy=9, priority=2, color=white, fog=0.6)
    for p in ((62, 5, -1), (78, 6, -5), (58, 10, -19), (74, 10, -19)):
        L.light("fill", *p, reach=20, energy=3.2, color="5f86b4")
    # Work lamps on the roof cable: white pools with shadow round them, so the veins stay the only red thing
    for x, y, z, e in ((58, 5.4, 1.5, 60), (67.5, 5.6, -5.5, 60), (79, 7.0, -1.5, 45), (57, 10.4, -19.5, 45), (71.5, 10.4, -18.5, 45)):
        L.light("spot", x, y, z, reach=13, energy=e, angle=46, color=white, priority=2, fog=0.12)
    for p, r in (((72.6, 0.2, -8.5), 7), ((83.5, 3, -11), 7), ((58, 6.5, -25), 7)):
        L.light("amber", *p, reach=r, energy=3.2)
    # Behind the fall: one vein low in the far corner lights the room, and cold air from the way in answers it
    L.light("amber", 39.8, -0.4, -3.6, reach=3.8, energy=3.4); L.light("fill", 43.2, 0.9, 1.6, reach=6, energy=2.6, color=cold)
    L.light("blood", 86.4, 6.2, -21.6, reach=7, energy=1.6)
    # Timber: lamps in every crossing, a tall lit store with cold light falling from a crack
    for n in ("a2", "a3", "b2", "b3", "b1"):
        x, z = node(n); L.light("caged", x, 2.7, z, reach=12, energy=5, style="flicker" if n == "b3" else "")
    L.light("caged", -56, 2.7, 48, reach=11, energy=4.5); L.light("caged", -56, 2.7, 36, reach=10, energy=4)
    for n in ("a2", "b1", "b2"):
        x, z = node(n); L.light("caged", x, 7.9, z, reach=12, energy=5, style="dying" if n == "b2" else "")
    L.light("caged", -44, 9.2, 14.5, reach=12, energy=4.5)
    L.light("fill", -71, 6, 37, reach=19, energy=2.8, color="7a6450")
    for p in ((-71, 9.2, 31), (-70, 8.8, 45)):
        L.light("caged", *p, reach=20, energy=9, priority=2)
    for p in ((-62.6, 4.6, 26), (-79.6, 4.6, 33), (-79.6, 4.6, 45), (-64.6, 4.6, 48.6)):
        L.light("caged", *p, reach=11, energy=4.5)
    L.light("shaft", -75.5, 11, 40, reach=14, energy=26, angle=17, fog=2.4, priority=2)
    L.light("desk", -57.8, 0.02, 30.4)
    # Sump: red brine under green tubes, and whatever grows there glowing teal
    for p in ((17, 2.4, 43), (19.0, -3.4, 55), (20, -5, 69)):
        L.light("caged", *p, reach=14, energy=5)
    green = "c4f0c0"
    for p in ((30, -7.0, 73.2), (36.6, -6.8, 80), (6, -7.0, 74), (-0.4, -6.9, 79), (-0.6, -6.9, 90), (6, -6.9, 95.4), (-8, -6.6, 54), (-7, -6.6, 40), (18, -6.8, 99.6)):
        L.light("tube", *p, color=green, energy=4.0, reach=12)
    L.light("caged", 35, -3.6, 92, reach=16, energy=8, priority=2); L.light("spot", 39, -3.6, 95, reach=11, energy=9, angle=40, color=green)
    for p in ((35, -5, 92), (28, -7.5, 73), (-1, -7.5, 86), (-7, -7.5, 62), (12, -7.5, 98), (-1, -6.5, 20)):
        L.light("fill", *p, reach=13, energy=2.2, color="9a5a50")
    for p in ((28, -9.0, 97), (40, -8.8, 87), (24.5, -8.0, 72.5), (-1.6, -9.0, 95), (-9, -8.8, 57), (3, -9.0, 75.6), (-5.6, -8.4, 20.4)):
        L.light("bio", *p, reach=6.5, energy=2.6)
    L.light("spot", -12.6, -3.2, 83, reach=12, energy=22, angle=52, priority=3, color="eef4e0"); L.light("flood", -18.2, -10.2, 87.4, yaw=-64, energy=7, priority=2, color=green, fog=1.2); L.light("fill", -12, -6, 84, reach=11, energy=3, color="8a9a88")
    L.light("spot", 15, -1.4, 87, reach=11, energy=14, angle=46, priority=2); L.light("tube", 10, -4.9, 80.6, energy=3.5, reach=12); L.light("tube", 22, -4.9, 91.4, yaw=180, energy=3.5, reach=12); L.light("fill", 16, -4, 86, reach=12, energy=2.2, color="7a8a80")
    # Lift floor
    for phi in (0, 90, 180, -90):
        L.light("fill", *at(phi, 10, -31), reach=18, energy=2.4)
    for phi in (38, 142, -38, -142):
        L.light("caged", *at(phi, 15.5, -29.2), reach=18, energy=8, group="leg3")
    L.light("blood", 0, -33, -20.5, reach=10, energy=3.0); L.light("flood", *at(168, 15.8, -36), yaw=168, group="leg3", priority=2)
    for y in (-42, -50, -58):
        L.light("blood", 0, y, 6, reach=12, energy=2.4)


def doors(L):
    """The other names: over the doors, and at the foot of the path."""
    names.over(L, "SHIFT OFFICE", -6, 40, "s", colour="wood"); names.over(L, "MARSHALLING YARD", -6, 40, "n", up=3.37, h=0.42, back=0.4, deep=0.09, colour="wood")
    names.over(L, "BLASTING STORE", 40, 18, "e", up=2.87, h=0.28, colour="red"); names.over(L, "MARSHALLING YARD", 40, 18, "w", back=0.33, deep=0.09, colour="wood")
    names.over(L, "PUMP HOUSE", 18, 80, "s", y=-8.8, up=3.31, h=0.36, colour="wood")
    x, z = -26.75, 20.2; y = settle.ground(L, x, 0, z); names.post(L, "UPPER LANDING", x, y or 0, z, -60, h=0.34, most=2.0, colour="wood")


def arrival(L, m):
    p = lambda phi, r, y=12.0: at(phi, r, y)
    q = p(-152, 24); sign(m, "w_workings", q[0], 14.7, q[2], 208, scale=1.1)
    q = p(-120, 23.6); sign(m, "p_temple", q[0], 13.7, q[2], -120 + 60, posts=1.7); q = p(-124.5, 25.8); sign(m, "t_24", q[0], 13.7, q[2], -70, posts=1.7)
    q = p(-146, 15.6); sign(m, "sign_shaftdanger", q[0], 13.35, q[2], 45, posts=1.3)
    for name, phi, r, yaw in (("locker_open", -122, 28.4, -80), ("bench", -128, 27.8, -90), ("helmet", -128.6, 27.8, 10), ("boots", -124.5, 27.4, 40)):
        c = p(phi, r); L.piece(name, c[0], 12.47 if name == "helmet" else 12, c[2], yaw)
    L.decal("blood_drag", -27.0, 11.6, -13.2, (1.3, 2.6), roll=40); L.decal("blood_hand", -34.9, 10.9, -8.2, (0.5, 0.5), facing="w")
    L.piece("mine_cart", -38.9, 7.05, -1.4, 70, tilt=(0, 14)); L.piece("rubble_rock", -35.4, 7.9, -4.6, 30)
    L.decal("chalk_arrow", -40.4, 7.8, 3.6, (0.8, 0.8), facing="w")
    L.effect("drip", -37, 11.5, 0, size=(2, 1, 2)); L.effect("rain_column", 0, 30, 0, size=(5, 60, 5))


def yard(L, m):
    for name, z, yaw in (("w_fuse", 22.635, 180), ("w_fuse_back", 22.465, 0)):       # on the pipes of the fuse board, for the yard and for the footbridge
        sign(m, name, 3.4, 2.62, z, yaw, scale=0.8)
    sign(m, "n_fuses", 5.2, 1.45, 22.9, 180, posts=1.45); sign(m, "w_lift", 0, 3.35, 21.2, 180); sign(m, "t_29", -2.6, 1.5, 22.6, 180, posts=1.5)
    k = Mesh()
    for x in (-1.45, 1.45):
        k.beam("paint_yellow", (x, -0.4, 21.3), (x, 3.9, 21.3), (0.19, 0.19), grime=0.4)
    k.beam("paint_yellow", (-1.5, 3.88, 21.3), (1.5, 3.88, 21.3), (0.14, 0.18), grime=0.4)
    # Way signs on gibbets beside each mouth: where it goes, to the yard, and what it comes out into, on the back
    for x, z, yaw, name in ((24.6, 21.2, 75, "w_east"), (-22.4, 33.6, -105, "w_timber"), (11.6, 38.6, 20, "w_sump")):
        s = Mesh(); s.beam("wood_dark", (-1.3, -0.4, 0.1), (-1.3, 3.1, 0.1), (0.14, 0.14), grime=0.4); s.beam("wood_dark", (1.3, -0.4, 0.1), (1.3, 3.1, 0.1), (0.14, 0.14), grime=0.4); s.beam("wood_dark", (-1.4, 3.0, 0.1), (1.4, 3.0, 0.1), (0.12, 0.12), grime=0.4)
        s.beam("wood_dark", (-1.3, 2.55, 0.1), (1.3, 2.55, 0.1), (0.12, 0.12), grime=0.4)       # both plates are screwed to it
        names.board(s, "MARSHALLING YARD", np.array([0, 2.55, 0.17]), 180, 0.4, 2.3, "wood")
        for t in (-1, 1):       # a hood with a strip under it, on either side
            s.box("steel_dark", (1.9, 0.03, 0.2), (0, 3.07, 0.1 + 0.14 * t)); s.box("lamp_glass", (1.7, 0.02, 0.04), (0, 3.05, 0.1 + 0.18 * t), bevel=0.0)
        k.merge(s, (x, 0, z), yaw); sign(m, name, x, 2.55, z, yaw)
        d = euler(y=yaw) @ np.array([0, 0, -1.0]); L.light("fill", x + d[0] * 1.3, 2.7, z + d[2] * 1.3, reach=4, energy=1.4, color="ffd9a0")
    L.mesh(k, solid=False, name="YardPosts")
    L.piece("container", -17.5, 0, 37.0, 8); L.piece("container", -10.2, 0, 21.5, 75); L.piece("container", -17.2, 2.43, 36.8, 3)
    for name, x, z, yaw in (("mine_cart", -6.4, 27.05, 92), ("mine_cart", -8.6, 26.95, 92), ("mine_cart", -20.4, 23.7, 126), ("mine_cart", 26.0, 17.0, 98), ("generator", 17.5, 36.6, 185), ("barrel", 15.3, 36.8, 0), ("barrel", 14.7, 36.3, 30),
            ("crate_steel", 8.4, 30.6, 14), ("crate_wood", 9.9, 30.9, 60), ("crate_steel", -6.6, 32.2, 40), ("crate_wood", -6.4, 24.4, 10), ("crate_wood", -7.5, 24.1, 50), ("crate_steel", 21.6, 28.6, 65), ("crate_steel", -24.0, 26.5, 20), ("crate_wood", -23.8, 25.0, 70),
            ("workbench", -13.4, 41.0, 0), ("drill_press", -15.2, 40.6, -12), ("gas_bottle", 19.8, 36.4, 0), ("gas_bottle", 20.2, 36.6, 0), ("gas_bottle", 20.0, 36.1, 0), ("fence", 7.0, 21.2, 8), ("fence", 11.0, 20.0, 24), ("fence", -5.2, 21.3, -4), ("bench", 4.9, 38.9, 5), ("barrel", -21.5, 12.4, 0), ("rubble_rock", 23.6, 11.4, 40), ("lathe_machine", 6.0, 39.4, 4), ("survey_post", 12.6, 22.2, 30)):
        L.piece(name, x, 0, z, yaw)
    L.piece("speaker", -2.5, 5.4, 38.9, 0); L.effect("steam", 24, 0.3, 30, size=(1, 2, 1)); L.effect("drip", -14, 9, 24, size=(4, 1, 4))
    for a, b in (((-5, 7.4, 35), (8, 7.4, 35)), ((8, 7.4, 35), (22, 6.6, 24)), ((-5, 7.4, 35), (-20, 7.0, 28)), ((17.5, 2.4, 36.6), (8, 7.4, 35)), ((4.0, 4.18, 22.55), (3.3, 6.2, 3.36))):
        L.cable(a, b, sag=0.9)
    L.decal("blood_pool", 6.4, 0, 33.0, (1.8, 1.8)); L.decal("blood_drag", 9.0, 0, 34.6, (1.2, 3.4), roll=-58); L.decal("stain", -3, 0, 30, (4, 4)); L.decal("stain", 14, 0, 25, (5, 5)); L.decal("scorch", 17.0, 0, 34.4, (2.4, 2.4))
    # Tully's office
    L.piece("desk", -9.4, 0, 47.0, 180); L.piece("chair", -9.2, 0, 45.9, -20); L.piece("radio", -10.1, 0.78, 47.1, 180); L.piece("mug", -8.8, 0.78, 46.9, 0); L.piece("papers", -9.3, 0.79, 46.8, 10); L.piece("cabinet", -7.6, 0, 47.2, 180)
    L.piece("bunk", -11.1, 0, 43.6, 90); L.piece("stove", -0.9, 0, 47.0, 180); L.piece("locker", -0.7, 0, 44.6, -90); L.piece("locker_open", -0.8, 0, 43.0, -90); L.piece("table_long", -4.2, 0, 44.6, 90); L.piece("bench", -5.3, 0, 44.6, 90); L.piece("bench", -3.2, 0, 44.4, 88)
    L.piece("mug", -4.2, 0.76, 44.1, 0); L.piece("plate", -4.1, 0.76, 45.0, 0); L.piece("book", -4.3, 0.76, 44.7, 30); L.piece("bottle", -4.0, 0.76, 43.8, 0)
    sign(m, "sign_days", -9.6, 2.2, 40.42, 180); sign(m, "poster_down", -11.56, 1.9, 46.4, -90); sign(m, "poster_sleep", -0.44, 1.95, 41.4, 90); sign(m, "n_measure", -4.7, 2.1, 47.56, 0)


def east(L, m):
    sign(m, "t_33", 48.6, 1.3, 9.6, 40, posts=1.9); sign(m, "n_drill", 63.6, -0.5, 1.2, 150, posts=1.5); sign(m, "poster_amber", 47.56, 1.9, 21.6, 90); sign(m, "sign_warm", 40.44, 1.9, 21.6, -90); sign(m, "n_drill", 59.0, 6.0, -22.0, -150, posts=1.5)
    for name, x, y, z, yaw in (("shelf", 46.0, 0, 23.2, 0), ("crate_wood", 42.2, 0, 22.9, 8), ("crate_wood", 41.2, 0, 22.6, 60), ("crate_steel", 47.0, 0, 17.2, 10), ("bench", 44.0, 0, 17.0, 0),
            ("crate_steel", 56.4, -2, 6.2, 15), ("crate_wood", 57.8, -2, 6.6, 50), ("mine_cart", 56.4, -2, 2.3, 120), ("crate_steel", 66.6, -2.05, -7.6, 30), ("generator", 70.6, -2, -1.2, -80), ("rubble_rock", 53.0, -2, -7.4, 10), ("rubble_rock", 68.6, -2, 2.4, 100), ("boulder", 58.8, -2, -8.6, 0),
            ("crate_steel", 75.6, 1, 1.2, 20), ("crate_wood", 84.3, 1, -13.7, 5), ("crate_steel", 82.0, 1, 2.6, 60), ("barrel", 76.4, 1, -12.4, 0), ("gas_bottle", 84.0, 1, -3.0, 0), ("workbench", 81.6, 1, 4.6, 0),
            ("crate_steel", 56.0, 4.5, -23.6, 10), ("crate_wood", 57.6, 4.5, -23.8, 40), ("crate_steel", 71.6, 4.5, -22.8, 70), ("rubble_rock", 76.8, 4.5, -24.2, 0), ("generator", 52.4, 4.5, -24.8, 160), ("boulder", 60.4, 4.5, -14.6, 40), ("crate_wood", 68.6, 4.5, -14.0, 24), ("boots", 83.6, 4.5, -19.4, 200), ("helmet", 83.9, 4.5, -18.9, 80)):
        L.piece(name, x, y, z, yaw)
    for x, z in ((80.6, -22.6), (80.6, -18.0)):
        L.piece("survey_post", x, 4.5, z, 0)
    L.effect("steam", 71, -1.8, -8, size=(1.5, 2, 1.5)); L.effect("embers", 62, 5, -19, size=(8, 3, 5)); L.effect("drip", 85, 7, -21.6, size=(2, 1, 1.5))
    L.decal(CHALK + "c_cut", 81.6, 6.6, -24.4, (2.2, 1.1), facing="n", depth=1.6); L.decal(CHALK + "c_measure", 83.8, 6.4, -18.0, (2.6, 1.3), facing="s", depth=1.8)
    L.decal("blood_pool", 63, -2, -6.0, (2, 2)); L.decal("blood_spray", 66, 4.5, -20.0, (2.4, 2.4)); L.decal("blood_drag", 61, -2, -1.0, (1.3, 3.0), roll=60)


def timber(L, m):
    sign(m, "poster_sleep", -31.0, 1.8, 31.6, 200, posts=1.6)
    for name, x, y, z, yaw in (("crate_wood", -39.4, 0, 47.4, 10), ("crate_wood", -51.0, 0, 47.4, 30), ("barrel", -37.0, 0, 49.0, 0), ("mine_cart", -50.4, 0, 41.6, 2), ("rubble_rock", -51.2, 0, 26.0, 60), ("crate_steel", -37.2, 0, 26.2, 15), ("crate_wood", -49.2, 5.4, 35.4, 20), ("crate_steel", -39.0, 5.4, 26.0, 5),
            ("crate_wood", -64.0, 0, 39.2, 12), ("crate_wood", -65.2, 0, 39.7, 48), ("crate_steel", -70.6, 0, 36.6, 25), ("workbench", -63.4, 0, 47.0, 90), ("lathe_machine", -76.8, 0, 34.6, 90), ("crate_wood", -79.6, 0, 27.0, 0), ("crate_wood", -79.4, 0, 28.4, 30), ("rubble_rock", -62.6, 0, 28.6, 0), ("shelf", -80.2, 5.43, 40, 90), ("desk", -37.4, 5.4, 37.0, 180), ("chair", -37.2, 5.4, 35.9, 30), ("locker", -39.2, 5.4, 36.9, 180)):
        L.piece(name, x, y, z, yaw)
    L.decal("chalk_goodnight", -51.4, 1.6, 31.0, (1.0, 1.0), facing="w", depth=0.8); L.decal("claw", -36.6, 1.5, 43.5, (1.2, 1.2), facing="e", depth=0.8); L.decal("chalk_arrow", -48.6, 1.6, 30.4, (0.7, 0.7), facing="e", depth=0.8)
    L.decal("blood_drag", -56, 0, 36, (1.3, 3.2), roll=90); L.decal("blood_pool", -72.6, 0, 37.8, (2, 2)); L.decal("stain", -70, 0, 34, (5, 5))
    L.effect("spores", -71, 5, 37, size=(9, 5, 12)); L.effect("drip", -50, 2.8, 42, size=(1, 1, 4))


def sump(L, m):
    sign(m, "t_35", 17.65, -6.6, 66.4, 205, posts=2.2); sign(m, "n_tank", -1.9, -8.2, 79.4, -60, posts=2.0)
    for name, x, y, z, yaw in (("tank_big", 40.6, -10.2, 95.0, 20), ("crate_steel", 22.8, -8.8, 69.6, 10), ("barrel", 17.6, -8.8, 71.0, 0), ("shelf", 9.2, -8.8, 81.4, -90), ("workbench", 22.6, -8.8, 81.0, 180), ("locker", 23.3, -8.8, 83.0, 90), ("console", 12.2, -8.8, 81.0, 180), ("gas_bottle", 20.8, -8.8, 80.8, 0), ("chair", 20.4, -8.8, 90.6, 120), ("crate_wood", 9.2, -8.8, 88.6, 5), ("crate_steel", -7.6, -9.7, 58.0, 30), ("rubble_rock", -9.6, -9.6, 48, 0), ("crate_steel", 3.6, -9.6, 21.0, 20), ("barrel", 4.8, -9.6, 21.6, 0), ("crate_steel", 28.4, -10.2, 90.4, 70)):
        L.piece(name, x, y, z, yaw)
    if "pump_spare_dismantled" in KIT:              # not in the kit before `build.sh adopt` has run on ff25ecc
        L.piece("pump_spare_dismantled", -14.4, -10.2, 88.2, 30)
    L.decal(CHALK + "c_nine", 14, -6.0, 91.9, (2.4, 2.4), facing="s", depth=0.6); L.decal("chalk_count", 8.1, -6.4, 85, (2.2, 2.2), facing="w", depth=0.6)
    L.decal("rust_run", 20, -5, 91.9, (2, 3), facing="s"); L.decal("stain", 15, -8.8, 87, (8, 8))
    L.effect("drip", 35, -4, 92, size=(6, 1, 6)); L.effect("drip", 8, -6.6, 74, size=(5, 1, 1)); L.effect("steam", 39, -9.2, 86, size=(1, 2, 1)); L.effect("waterfall", 28.2, -7.4, 99.4, size=(0.8, 2.6, 0.4))


def arena(L, m):
    f = P.FLOOR
    q = at(180 - 24, 17.0); sign(m, "t_37", q[0], f + 1.7, q[2], 200, posts=1.7, scale=1.3)
    for s in (1, -1):
        q = at(s * 108, 13.8); sign(m, "n_load", q[0], f + 5.6, q[2], 0 if s > 0 else 0, posts=1.2)
    for name, phi, r, yaw in (("mine_cart", 20, 14.6, 40), ("crate_steel", 58, 13.0, 20), ("crate_steel", -62, 12.6, 50), ("generator", 90, 15.6, 90), ("crate_wood", -20, 15.4, 0), ("rubble_rock", -120, 14.2, 60), ("rubble_rock", 124, 13.4, 10), ("barrel", 8, 16.4, 0), ("container", -5, 16.65, -5)):    # nothing with a corner near the mouth of his cave: he is 2.5 m wide and the paths are made for 0.8
        q = at(phi, r); L.piece(name, q[0], f, q[2], yaw)
    L.decal(CHALK + "c_dunmore", 5.2, f + 2.2, -17.2, (3.4, 1.7), facing="n", depth=1.8); L.decal("blood_drag", 0.6, f, -13.4, (1.8, 4.5)); L.decal("scorch", 4, f, 8, (4, 4)); L.decal("stain", -7, f, -4, (6, 6))
    L.effect("steam", 0, f - 0.4, 5.5, size=(4, 3, 1)); L.effect("embers", 0, f + 2, -18, size=(5, 3, 4)); L.effect("haze", 0, f + 3, 0, size=(16, 5, 16))


def secrets(L):
    cold = "a9c8e8"
    for x, y, z, n, r, seed, name in ((-2.4, 0.2, -28.6, 46, 1.5, 4, "SweptHeap"), (-15.0, -10.4, 79.6, 26, 1.1, 9, "TankHeap")):
        m = Mesh(); m.merge(P.husks(n, r, seed), (x, y, z)); L.mesh(m, solid=False, name=name, far=60)
    for name, x, y, z, yaw in (("bench", -47.4, 8.0, -7.6, 10), ("crate_wood", -48.4, 8.0, -5.6, 30), ("bottle", -48.3, 8.93, -5.5, 0), ("tin", -48.6, 8.93, -5.8, 0), ("plate", -47.3, 8.48, -7.6, 0), ("lamp_desk", -44.6, 8.0, -7.7, 200),
            ("rubble_rock", 40.0, -1, -2.6, 0), ("crate_wood", 42.9, -1, -3.2, 20), ("chair", -58.6, 0, 29.4, 120), ("bottle", -56.6, 0, 30.4, 0), ("bench", 7.4, -8.9, 107.6, 20), ("tin", 7.2, -8.42, 107.5, 0),
            ("bunk", 33.4, 6.0, 36.0, 0), ("radio", 30.6, 6.0, 36.2, 180), ("book", 33.6, 6.56, 35.9, 40), ("crate_wood", 34.4, 6.0, 33.4, 12)):
        L.piece(name, x, y, z, yaw)
    L.light("desk", -44.6, 8.0, -7.7, yaw=200); L.light("caged", 32.2, 8.6, 34.6, reach=6); L.light("desk", 7.6, -8.9, 108.8, yaw=20); L.light("fill", -1, 2.4, -28, reach=7, energy=1.6, color="708090"); L.light("spot", -2.2, 3.1, -28.4, reach=5, energy=9, angle=38, color=cold); L.light("fill", 4, -7.2, 105.8, reach=5, energy=1.0, color=cold); L.light("caged", 2.8, 30.6, 3.6, reach=8, energy=3)
    q = P.rib_top(1, 1, 50, 0.27); L.piece("survey_post", q[0], q[1], q[2], 0); L.piece("crate_wood", *P.rib_top(1, 1, 45, 0.27), 45); L.piece("lamp_desk", *P.rib_top(1, 1, 52, 0.27), 0); L.light("fill", q[0], q[1] + 2, q[2], reach=5, energy=1.2, color="ffc78c")
    L.decal("tally_many", -58.6, 1.2, 31.2, (2.2, 2.2), facing="s", depth=1.2); L.decal("tally", -60.0, 1.1, 29, (1.2, 1.2), facing="w", depth=1.2)
    L.decal("blood_drag", -0.2, 0.2, -23, (1.0, 3.4)); L.decal("blood_pool", -1, 0.2, -28, (3, 3))
