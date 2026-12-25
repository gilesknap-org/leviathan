"""Halden's rig: decks, stairs, the head, the feeds; and the sculpted things from heart.py, placed."""
import math

import numpy as np

import fittings as F
import heart as H
import names
import parts as P
from parts import MAT, at, solid
from solids import Mesh, euler, look_basis, smooth_path, yaw_matrix
from walls import end

E60, S60 = at(60, 1), at(150, 1)            # out along the bore, and across it (towards the control deck)


def rig(r, l, y=17.0):
    """A point of the drill deck: metres out from the heart, metres across."""
    return E60 * r + S60 * l + (0, y, 0)


def flat(p):
    return (p[0], p[2])


def build(L):
    for name, m in H.heart().items():
        L.mesh(m, name=name.capitalize())
    L.mesh(P.no_crumbs(H.trunk()), solid=False, name="Trunk"); L.mesh(H.shell(), solid=False, name="Shell"); L.mesh(H.to_level(H.bore()), solid=False, name="Bore")
    root = Mesh(); root.tube("steel", [at(60, 14.4, 0), at(60, 14.4, 6), at(60, 17.2, 7.6)], 1.5, 8); L.mesh(root, name="Solid_Trunk", far=0.01)
    balcony(L); gallery(L); yard(L); drill(L); head(L); control(L); ring(L); crown(L); separator(L); auricle(L); feeds(L)


def balcony(L):
    # What the surveyors built to look at Deposit Four from, and stopped using
    solid(L, P.plate([(-3.4, 41.5), (3.4, 41.5), (3.4, 46.5), (-3.4, 46.5)], 24.12, "grate"), "Lookout"); m, c = Mesh(), Mesh()
    pts = [np.array(q, float) for q in ((-3.3, 24.12, 43.6), (-3.3, 24.12, 41.6), (-0.9, 24.12, 41.6))]; P.rail_run(m, pts); pts2 = [np.array(q, float) for q in ((1.5, 24.12, 41.6), (3.3, 24.12, 41.6), (3.3, 24.12, 43.6))]; P.rail_run(m, pts2)
    for x in (-3.3, 3.3): m.beam("paint_yellow", (x, 24.02, 41.6), (x, 25.17, 41.6), (0.05, 0.05), grime=0.3)          # the corners
    # The middle of the rail is bent out and down
    m.tube("paint_yellow", smooth_path([(-0.9, 25.17, 41.6), (-0.4, 25.0, 41.2), (0.05, 24.5, 40.85), (0.2, 24.15, 40.9)], 0.15), 0.028, 8, grime=0.4)
    for q in (pts, pts2):
        for a, b in zip(q, q[1:]):
            P.both(c, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], np.cross(b - a, (0, 1, 0)))
    solid(L, (m, c), "LookoutRail")


def gallery(L):
    solid(L, P.plate([(13.2, 39.6), (15.2, 36.0), (18.4, 37.6), (16.6, 41.0)], 23.9, "grate", rails=(0,)), "GalleryTop")
    solid(L, P.steps((20.2, 21.0, 34.2), (16.8, 23.9, 36.8), width=1.9), "GalleryStairA")
    solid(L, P.plate([(18.6, 30.6), (21.0, 29.4), (23.7, 31.6), (23.0, 33.9), (21.2, 35.0), (19.0, 33.6)], 21.0, "floor_plate", rails=(0, 1)), "GalleryLanding")
    solid(L, P.steps((27.2, 18.0, 33.9), (23.35, 21.0, 32.75), width=1.8), "GalleryStairB"); solid(L, P.plate([(26.4, 32.3), (28.1, 32.3), (28.1, 35.7), (26.4, 35.7)], 18.0, "grate", rails=(0, 2)), "MudPorch")
    # The service bridge, hung on cables under the balcony
    s = at(23.5, 37.0, 18.4); solid(L, P.steps(s, (18.75, 21.0, 32.1), width=1.5), "BridgeStair")
    run = [s] + P.arc(20, -50, (37.0, 37.6), 18.2, 11.2, step=8) + [at(-60, 38.0, 9.6), at(-72, 38.2, 8.05), at(-76, 38.4, 8.02)]
    solid(L, P.walkway(run, width=1.5, rails="lr", gaps=((14.5, 17.5), (46.5, 49.5))), "ServiceBridge")
    m = Mesh(); way = smooth_path(run, 0.9)
    for p in P.arc(14, -44, 37.3, 17.6, 11.8, step=11.5):
        c = way[np.argmin(np.linalg.norm((way - p)[:, [0, 2]], axis=1))]
        for side in (-0.76, 0.76):          # each to the outside of the edge beam
            q = c + at(math.degrees(math.atan2(c[0], c[2])), side) - (0, 0.1, 0); m.rod("steel_dark", q, end(q, (q[0] * 0.10, 11, q[2] * 0.10), 11.6, 0.1, 30), 0.022, 5)
    L.mesh(m, solid=False, name="BridgeCords", far=70)


def yard(L):
    q = [(30, 0.6), (42.5, 0.6), (42.5, 26.6), (30, 26.6)]; m, c = P.plate(q, 17.0, "floor_plate", rails=())
    for a, b in (((30.1, 17, 0.7), (30.1, 17, 13.2)), ((30.1, 17, 18.2), (30.1, 17, 26.5)), ((30.1, 17, 26.5), (32.65, 17, 26.5)), ((35.35, 17, 26.5), (42.4, 17, 26.5))):          # the last two: over the gap to the Mud House
        a, b = np.array(a, float), np.array(b, float); P.rail_run(m, [a, b]); P.both(c, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], (1, 0, 0) if a[0] == b[0] else (0, 0, 1))
    solid(L, (m, c), "Yard")
    for z in (3, 12.5, 23.5):
        k = Mesh(); a = np.array((30.6, 16.6, z)); d = at(math.degrees(math.atan2(30, z)), 42.6, 6.0 if z < 20 else 8.0) - a; k.beam("rust", a, end(a, d, np.linalg.norm(d), 0.4, 24), (0.5, 0.6), grime=0.5); L.mesh(k, solid=False, name="YardBrace")
    # Rails for the loader
    t = Mesh()
    for x in (34.7, 37.3):
        t.span("steel", (x - 0.05, 17.0, 3.2), (x + 0.05, 17.10, 25.0), bevel=0.01, wear=1.0)
    for z in (3.0, 25.2):
        t.span("paint_stripe", (34.4, 17.0, z - 0.2), (37.6, 17.5, z + 0.2), bevel=0.03)
    L.mesh(t, solid=False, name="LoaderRails")
    solid(L, P.steps((34.0, 17.0, 26.4), (34.0, 18.0, 27.95), width=2.4, rails="", lip=0.2), "MudStep")
    L.room("Mud House", 28, 28, 40, 40, y=18, wall={"wall_corrugated": 2, "wall_panel@mustard": 2, "wall_pipe": 1}, floor={"floor_plate": 3, "floor_grate": 1}, ceil={"ceil_panel": 2, "ceil_light": 1, "ceil_pipe": 1}, lit=0.0)
    L.door(28, 34, "z", y=18, name="MudWest", leaf="door_leaf"); L.door(34, 28, "x", y=18, name="MudNorth", leaf="door_leaf"); L.door(30, 28, "x", y=18, kind="window"); L.door(40, 34, "z", y=18, kind="crawl", through=(43.4, 18, 34.3))
    names.over(L, "MUD HOUSE", 28, 34, "e", y=18, colour="yellow"); names.over(L, "MUD HOUSE", 34, 28, "s", y=18, colour="yellow")


def drill(L):
    c = [flat(rig(*q)) for q in ((12.7, -4.5), (15.0, -8.0), (29, -8.0), (29, 8.0), (15.0, 8.0), (12.7, 4.5))]
    h = rig(21, 0); m, k = P.plate(c, 17.0, "floor_plate", thick=0.3, hole=(h[0], h[2], 3.0), rails=(1, 3))
    for a, b in ((rig(29, -8), rig(29, -2.0)), (rig(29, -0.2), rig(29, 0.6)), (rig(29, 5.2), rig(29, 8.0))):
        P.rail_run(m, [a, b]); P.both(k, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], E60)
    solid(L, (m, k), "DrillDeck")
    t, stays = Mesh(), Mesh()
    for l in (-7.2, 7.2):
        P.truss(t, rig(27.6, l, -0.3), rig(27.6, l, 16.7), 1.3, mat="paint_yellow"); w = rig(27.6, l, 0); L.colliders.append(((w[0] - 0.7, 0, w[2] - 0.7), (w[0] + 0.7, 16.6, w[2] + 0.7)))
        t.box("concrete", (2.6, 0.9, 2.6), w + (0, 0.1, 0), 30, bevel=0.06, grime=0.6)
        stays.rod("steel", rig(15.0, l * 1.08, 16.95), rig(33.0, l * 0.5, 30.02), 0.05, 6); stays.rod("steel", rig(23, l * 1.08, 16.95), rig(33.4, l * 0.5, 30.02), 0.05, 6)
    # Guides on both sides of the bore, from the head down to the deck
    a, b = H.WOUND + H.AXIS * 5.2, H.WOUND + H.AXIS * 25
    for s in (-1, 1):
        P.truss(t, a + S60 * 1.9 * s - (0, 0.4, 0), b + S60 * 1.9 * s - (0, 0.4, 0), 0.75, mat="paint_red", t=0.09)
    for d in (6, 11, 16, 21):
        p = H.WOUND + H.AXIS * d; t.lathe("steel_dark", [(0.74, -0.25), (0.98, -0.25), (0.98, 0.25), (0.74, 0.25)], p, look_basis(H.AXIS), 24, grime=0.4); t.beam("steel_dark", p - S60 * 1.9, p - S60 * 0.95, (0.25, 0.3)); t.beam("steel_dark", p + S60 * 0.95, p + S60 * 1.9, (0.25, 0.3))
    q = H.WOUND + H.AXIS * 6
    for s in (-1, 1):
        t.beam("paint_red", rig(16.6, 2.4 * s, 17), q + S60 * 1.9 * s - (0, 0.6, 0), (0.3, 0.3), grime=0.4)
    L.mesh(t, solid=False, name="RigFrame"); L.mesh(stays, solid=False, name="RigCords")
    # The bridge to the yard: runs back under the yard while they drill
    d = P.plate([flat(rig(28.9, 0.8)), flat(rig(28.9, 5.0)), (30.2, 13.6), (30.2, 17.8)], 17.0, "grate", thick=0.2); L.mesh(d[0], solid=False, name="DrillBridge")
    # Collar, the iron she was fitted with: it rings
    w = H.WOUND; col = Mesh(); R = look_basis(H.AXIS)
    col.lathe("steel_dark", [(0.95, -0.9), (2.35, -0.75), (2.5, -0.35), (2.35, 0.0), (1.35, 0.22), (1.2, 1.0), (0.86, 1.05), (0.80, 0.2), (0.80, -0.9)], w + H.AXIS * 0.55, R, 40, grime=0.5, wear=0.8)
    L.mesh(col, name="Collar")
    bars = Mesh(); p = w + H.AXIS * 2.35
    bars.lathe("paint_orange", [(0.54, -0.18), (0.82, -0.18), (0.82, 0.18), (0.54, 0.18)], p, R, 24, wear=0.8)
    for s in (-1, 1):
        bars.rod("steel", p + S60 * 0.7 * s, p + S60 * 2.1 * s - (0, 0.25, 0), 0.055, 10, wear=0.9); bars.rod("rubber", p + S60 * 1.55 * s - (0, 0.16, 0), p + S60 * 2.1 * s - (0, 0.25, 0), 0.07, 10)
    L.mesh(bars, solid=False, name="PullBar")


def lookout(L):
    """The service deck over the winch. The roof behind it runs straight into the rock, so this is all of it that anybody can stand on. The first pump
    stands here. One comes up by the hook in front of its left end, which has no rail."""
    y = 36.9; m, k = P.plate([flat(rig(*q)) for q in ((34.5, -4.8), (34.5, 4.8), (38.3, 4.8), (38.3, -4.8))], y, "floor_plate", rails=(1, 3))
    a, b = rig(34.5, -1.7, y), rig(34.5, 4.8, y); P.rail_run(m, [a, b]); P.both(k, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], E60)
    m.beam("paint_stripe", rig(34.42, -4.8, y - 0.08), rig(34.42, -1.7, y - 0.08), (0.06, 0.16))
    for l in (-4.6, 4.6):
        m.beam("steel_dark", rig(34.7, l, 30.5), rig(34.7, l, y - 0.28), (0.16, 0.16), grime=0.4); m.beam("steel_dark", rig(34.7, l, 34.2), rig(38.4, l, 31.6), (0.09, 0.09), grime=0.4)
    for l in (-2.7, 2.7): m.beam("steel_dark", rig(35.4, l, y - 0.26), rig(38.45, l, 34.4), (0.12, 0.14), grime=0.4); m.beam("steel_dark", rig(34.5, l, y - 0.32), rig(38.4, l, y - 0.32), (0.12, 0.18), grime=0.3)
    w = rig(36.8, 0, y); L.colliders.append(((w[0] - 0.65, y, w[2] - 0.65), (w[0] + 0.65, y + 2.4, w[2] + 0.65)))          # the mast's foot
    # Pump One: a hand pump on a block, with its handle up
    o = rig(37.3, 2.7, y)
    m.box("concrete", (0.9, 0.3, 0.7), o + (0, 0.15, 0), 60 + 90, bevel=0.03, grime=0.5); m.lathe("paint_green", [(0.0, 0.0), (0.2, 0.0), (0.2, 0.04), (0.1, 0.06), (0.09, 0.62), (0.13, 0.66), (0.13, 0.98), (0.15, 1.0), (0.05, 1.08), (0.0, 1.08)], o + (0, 0.3, 0), None, 20, wear=0.6, grime=0.3)
    m.tube("paint_green", smooth_path([o + (0, 1.05, 0), o - E60 * 0.22 + (0, 1.07, 0), o - E60 * 0.33 + (0, 0.98, 0), o - E60 * 0.35 + (0, 0.88, 0)], 0.05), 0.045, 10, wear=0.6)
    m.rod("steel", o + (0, 1.3, 0), o + (0, 1.52, 0), 0.02, 8, wear=0.8); m.beam("paint_red", o - E60 * 0.12 + (0, 1.5, 0), o + E60 * 0.5 + (0, 1.78, 0), (0.04, 0.06), wear=0.7); m.rod("steel_dark", o + E60 * 0.14 + (0, 1.3, 0), o + E60 * 0.14 + (0, 1.62, 0), 0.02, 8)
    # Its brass plate leans on the block; play.py's PumpPlate is what one reads
    q = o - E60 * 0.27 + (0, 0.4, 0); r = look_basis(E60) @ euler(x=-40); m.box("steel_dark", (0.12, 0.2, 0.05), q + E60 * 0.03 - (0, 0.03, 0), look_basis(E60), bevel=0.005); m.box("brass", (0.44, 0.018, 0.26), q + (0, 0.05, 0), r, bevel=0.006, wear=0.7)
    for a in (-0.19, 0.19):
        for b in (-0.1, 0.1): m.box("steel", (0.02, 0.01, 0.02), q + (0, 0.05, 0) + r @ (a, 0.012, b), r, bevel=0.002)
    solid(L, (m, k), "Lookout"); L.colliders.append((tuple(o - (0.35, 0, 0.35)), tuple(o + (0.35, 1.35, 0.35))))


def head(L):
    """The engine house on the wall, with its mast through the dark."""
    m = Mesh(); R = np.stack([S60, (0, 1, 0), E60], 1); c = rig(38, 0, 0)
    k = Mesh()
    k.span("steel_dark", (-6, 30.0, -5.5), (6, 30.5, 6), bevel=0.05); k.span("paint_cream", (-5.4, 30.5, 0.5), (5.4, 36.4, 6), bevel=0.1, grime=0.6); k.span("paint_orange", (-5.7, 36.4, 0.2), (5.7, 36.9, 6), bevel=0.05, grime=0.4)
    for x in (-3.6, -1.2, 1.2, 3.6):
        k.span("window_lit" if x > 0 else "window_dark", (x - 0.85, 33.2, 0.40), (x + 0.85, 35.0, 0.5), bevel=0.02); k.beam("steel_dark", (x, 33.2, 0.36), (x, 35, 0.36), (0.05, 0.05))
    k.lathe("steel_dark", [(0, -2.2), (1.9, -2.2), (1.9, -1.8), (1.0, -1.7), (1.0, 1.7), (1.9, 1.8), (1.9, 2.2), (0, 2.2)], (0, 34.4, -2.4), euler(z=90), 28, wear=0.7); k.span("paint_green", (-4.6, 30.5, -4.4), (-2.4, 33.4, -0.4), bevel=0.12, grime=0.4); k.span("paint_green", (2.4, 30.5, -4.4), (4.6, 33.4, -0.4), bevel=0.12, grime=0.4)
    for x in (-3.5, 3.5):
        k.cyl("steel", 0.5, 1.0, (x, 33.4, -2.4), seg=20); k.tube("paint_red", [(x, 34.4, -2.4), (x, 35.5, -2.3), (x, 35.95, -1.4), (x, 35.95, 0.7)], 0.24, 12)
    k.quad(MAT + "s_deeper", 7.2, 1.35, (0, 38.6, 0.02), euler(x=6)); k.beam("steel_dark", (-3.4, 36.9, 0.14), (-3.4, 39.3, 0.14), (0.1, 0.1)); k.beam("steel_dark", (3.4, 36.9, 0.14), (3.4, 39.3, 0.14), (0.1, 0.1))
    for x in (-6, 6):
        P.rail_run(k, [(x, 30.5, -5.4), (x, 30.5, 0.4)])
    P.rail_run(k, [(-6, 30.5, -5.45), (-1.3, 30.5, -5.45)]); P.rail_run(k, [(1.3, 30.5, -5.45), (6, 30.5, -5.45)])
    m.merge(k, c, R); L.mesh(m, name="RigHead")
    lookout(L)
    s = Mesh()
    for l in (-5, 5):
        a = rig(33.5, l, 30); d = rig(44.5, l * 1.1, 21) - a; s.beam("rust", a, end(a, d, np.linalg.norm(d), 0.4, 24), (0.6, 0.72), grime=0.5); P.truss(s, rig(33.2, l, 17), rig(33.2, l, 30), 1.1)
    # The left mast comes down between the two decks: a strut to the deck's tower, another into the wall
    a = rig(33.2, -5, 17.3); s.beam("rust", a, rig(27.9, -7.0, 12.4), (0.3, 0.34), grime=0.5); s.beam("rust", a, end(a, rig(8, -1.5, -5), 10.0, 0.3, 20), (0.42, 0.5), grime=0.5); s.box("steel_dark", (1.5, 0.3, 1.5), a - (0, 0.2, 0), 30, bevel=0.03, grime=0.5)
    P.truss(s, rig(37, 0, 36.9), rig(33, 0, 50), 1.4, mat="paint_red"); s.cyl("lamp_red", 0.3, 0.5, rig(33, 0, 50), seg=12)
    L.mesh(s, solid=False, name="RigLegs")


def control(L):
    solid(L, P.steps((36, 17.0, 1.4), (36, 20.0, -4.0), width=2.4), "ControlStair")
    m, c = P.plate([(31.6, -3.9), (40.3, -3.9), (40.3, -21.5), (34.6, -21.5), (31.6, -18.5)], 20.0, "floor_plate", rails=())
    for a, b in (((31.7, 20, -3.95), (34.7, 20, -3.95)), ((37.3, 20, -3.95), (40.2, 20, -3.95)), ((31.7, 20, -4.0), (31.7, 20, -18.4))):
        a, b = np.array(a, float), np.array(b, float); P.rail_run(m, [a, b]); P.both(c, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], np.cross(b - a, (0, 1, 0)))
    solid(L, (m, c), "ControlDeck")
    for p in ((32, -5), (32, -17.5)):
        k = Mesh(); a = np.array((p[0], 19.6, p[1])); d = at(math.degrees(math.atan2(p[0], p[1])), 42.8, 10) - a; k.beam("rust", a, end(a, d, np.linalg.norm(d), 0.4, 24), (0.54, 0.62), grime=0.5); L.mesh(k, solid=False, name="ControlBrace")
    L.room("Control Deck", 40, -20, 52, -8, y=20, wall={"wall_panel@green": 3, "wall_cable@green": 1}, floor="floor_lino", ceil={"ceil_light": 1, "ceil_panel": 2, "ceil_pipe": 1}, lamp=dict(color="cfe4ff", energy=2.2))
    L.door(40, -10, "z", y=20, name="ControlDoor", leaf="door_leaf"); L.door(40, -14, "z", y=20, kind="window"); L.door(40, -18, "z", y=20, kind="window"); L.door(46, -20, "x", y=20, name="ControlBack", leaf="door_leaf")
    names.over(L, "CONTROL DECK", 40, -10, "e", y=20, h=0.4, aside=0.7, colour="yellow")
    # Three flights down the wall to the separator's porch
    a = [(126, 137.7, 20.0, 14.65), (139.7, 151.4, 14.65, 9.3), (153.4, 165.1, 9.3, 3.98)]
    for i, (p0, p1, y0, y1) in enumerate(a):
        solid(L, P.steps(at(p1, 37.4, y1), at(p0, 37.4, y0), width=1.8), f"WallStair{i}")
    for i, (p0, p1, y) in enumerate(((123.6, 125.8, 20.0), (137.4, 139.5, 14.65), (151.1, 153.2, 9.3))):
        solid(L, P.plate([flat(at(p0, 36.4)) if i else (31.5, -18.4), flat(at(p1, 36.4)), flat(at(p1, 38.8)), flat(at(p0, 38.8)) if i else (34.7, -21.6)], y, "grate", rails=(0, 2) if i else ()), f"WallLanding{i}")


def ring(L):
    """The broken middle ring, and what stands on the lower one."""
    t = Mesh(); y = 8.0
    for name, p0, p1, r0, r1 in (("A", -9, 8, 20, 25.5), ("B", 17, 41, 19.5, 25.5), ("C", 51, 71, 24, 30.2), ("D", 81, 107, 19.5, 26.5)):
        solid(L, P.plate([flat(at(p0, r0)), flat(at((p0 + p1) / 2, r0 * 1.01)), flat(at(p1, r0)), flat(at(p1, r1)), flat(at((p0 + p1) / 2, r1 * 1.015)), flat(at(p0, r1))], y, "floor_plate" if name in "BD" else "grate"), "MidRing" + name)
        for q in ((p0 + 2, r1 - 1), (p1 - 2, r1 - 1)):
            w = at(*q); t.beam("rust", w + (0, -0.2, 0), w + (0, 7.975, 0), (0.42, 0.42), grime=0.6); L.colliders.append(((w[0] - 0.22, 0, w[2] - 0.22), (w[0] + 0.22, 7.7, w[2] + 0.22)))
        for q0, q1 in (((p0 + 2, r1 - 1), (p0 + 5, r0 + 1)), ((p1 - 2, r1 - 1), (p1 - 5, r0 + 1))):
            t.beam("rust", at(*q0, 4.2), at(*q1, 7.89), (0.2, 0.24), grime=0.6)
    solid(L, P.steps(at(126, 30.5, 2.2), at(107.5, 25.0, 8.0), width=2.0, rails="r"), "MidStair")
    for a, d, r0, r1 in ((8, 1, 21, 24), (17, -1, 21, 24), (41, 1, 21, 24), (51, -1, 25, 28), (71, 1, 25, 28), (81, -1, 21, 24)):       # torn edges: the joists go on a little, bent down
        for r in (r0, r1):
            t.tube("steel_dark", [at(a - d * 2.5, r, 7.84), at(a - d * 0.2, r, 7.82), at(a + d * 1.0, r + 0.05, 7.68), at(a + d * 1.9, r + 0.2, 7.3)], 0.085, 4, grime=0.5)
    L.mesh(t, solid=False, name="MidFrame")


def crown(L):
    c = [(-6.6, -10.5), (-1, -12.6), (9.5, -12.6), (11.5, -3), (9.5, 8), (-4, 8), (-6.6, 4.5)]
    m, k = P.plate(c, 40.0, "floor_plate", thick=0.25, hole=(1.3, -3.0, 4.35), rails=(3, 4, 5, 6)); a, b = np.array([-6.6, 40, 4.5]), np.array([-6.6, 40, -10.5])
    solid(L, (m, k), "CrownDeck")
    over, sealed = [(17.3, 39.25, -36.4), (16.4, 40, -33.2), (13.5, 40, -25), (8.6, 40, -12.3)], [(-1.2, 40, -12.4), (-1.0, 41.4, -22), (0, 43.0, -33.6), (0, 42.8, -38.8)]
    solid(L, P.walkway(over, width=1.8), "CrownBridge"); solid(L, P.walkway(sealed, width=1.8), "SealedBridge")
    t = Mesh()
    for x, z in c:
        r = math.hypot(x, z); top = 22 + 36 * math.sqrt(max(1 - ((r * 1.15) / 44) ** 2, 0)); t.rod("steel", (x, 39.9, z), (x * 1.15, top + 1, z * 1.15), 0.035, 6)
    for way in (over, sealed):          # the two bridges, by both edges
        way = smooth_path(way, 0.9)
        for f in (0.36, 0.68):
            i = int(len(way) * f); d = way[i + 1] - way[i - 1]; s = np.array([-d[2], 0, d[0]]) / math.hypot(d[0], d[2])
            for e in (-0.92, 0.92): q = way[i] + s * e - (0, 0.1, 0); t.rod("steel", q, end(q, (q[0] * 0.05, 12, q[2] * 0.05), 12.0, 0.1, 40), 0.028, 6)
    L.mesh(t, solid=False, name="CrownCables")
    f = Mesh()                  # the collar their pipe bites with
    f.tube("steel_dark", [(1.3 + 3.75 * math.cos(a), 40.42, -3 + 3.75 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 26)], 0.3, 10, closed=False, grime=0.4); L.mesh(f, solid=False, name="CrownClamp")


def outside():
    """The Separator as one sees it from the rock shelf: sheeting between columns on a poured foot, and an eave. No thicker than the sign, and without
    collision, so the porch is as wide as it was. Beyond x 23.5 the rock closes over it."""
    inner = Mesh(); x = lambda v: 14 - v          # drawn facing north like the kit's walls, and turned round
    for k, (a, b, y0, y1) in enumerate(((4.1, 8, 0.44, 8), (8, 12, 0.44, 8), (16, 20, 0.44, 8), (20, 23.6, 0.44, 8), (12, 16, 4.7, 8))):
        F.corrugated(inner, F.TEAL if k < 4 else F.CREAM, x(b) + 0.09, x(a) - 0.09, y0, 3.98 if k < 4 else y1, lo=0.03, hi=0.075, pitch=(b - a - 0.18) / round((b - a - 0.18) / 0.28), seed=40 + k, dents=2)
        if k < 4: F.corrugated(inner, F.CREAM, x(b) + 0.09, x(a) - 0.09, 4.16, y1, lo=0.03, hi=0.075, pitch=(b - a - 0.18) / round((b - a - 0.18) / 0.28), seed=50 + k, dents=1); F.kerb(inner, F.CONCRETE, x(b), x(a), 0, 0.46, 0.13, seed=60 + k)
    m = Mesh(); m.merge(inner, (14, 4, -40), 180); z = -40
    for c in (4.1, 8, 12, 16, 20, 23.6):
        m.span("steel_dark", (c - 0.09, 4, z), (c + 0.09, 12, z + 0.03), bevel=0.006, grime=0.5); m.span("steel_dark", (c - 0.015, 4, z + 0.03), (c + 0.015, 12, z + 0.1), bevel=0.004, grime=0.5); m.span("steel_dark", (c - 0.09, 4, z + 0.1), (c + 0.09, 12, z + 0.13), bevel=0.006, grime=0.5, wear=0.8)
    for a, b in ((4.1, 12), (16, 23.6)): m.span("paint_orange", (a, 7.98, z), (b, 8.16, z + 0.1), bevel=0.012, grime=0.5)
    m.span("steel_dark", (4.0, 11.92, z - 0.05), (23.7, 12.1, z + 0.3), bevel=0.02, grime=0.6); m.span("rust", (4.0, 11.8, z + 0.16), (23.7, 11.93, z + 0.3), bevel=0.03, grime=0.6)          # eave and gutter
    return m


def separator(L):
    L.mesh(outside(), solid=False, name="SeparatorOutside")
    solid(L, P.plate([(7.2, -34.6), (17.8, -32.4), (17.8, -39.9), (7.2, -39.9)], 4.06, "grate", frame=False), "SepPorch")
    L.room("Separator", 4, -64, 28, -40, y=4, h=8, wall={"wall_corrugated": 3, "wall_pipe": 1, "wall_panel@orange": 1}, floor={"floor_concrete": 3, "floor_grate": 1}, ceil={"ceil_panel": 2, "ceil_pipe": 1, "ceil_light": 1}, lit=0.35)
    L.door(14, -40, "x", y=4, leaf="blast_door", name="SeparatorDoor"); L.door(4, -50, "z", y=4, leaf="door_leaf", name="SeparatorWest")
    # Two settling drums wall off the far half; between them the stamps
    for x in (8.2, 24.0):
        L.piece("tank_big", x, 3.46, -53.5, 0)          # up to the ceiling and no further
    f = Mesh()
    for x in (12.7, 19.3):
        for z in (-56.4, -50.6):
            f.span("steel_dark", (x - 0.3, 4, z - 0.3), (x + 0.3, 11.6, z + 0.3), bevel=0.03, grime=0.5); L.colliders.append(((x - 0.3, 4, z - 0.3), (x + 0.3, 11.6, z + 0.3)))
        f.span("paint_stripe", (x - 0.34, 4.0, -56.0), (x + 0.34, 4.9, -51.0), bevel=0.02); L.colliders.append(((x - 0.34, 4.0, -56.0), (x + 0.34, 4.9, -51.0)))
    f.span("steel_dark", (12.4, 10.6, -56.7), (19.6, 11.5, -50.3), bevel=0.05, grime=0.5); f.span("floor_plate", (13.1, 4.0, -56.4), (18.9, 4.05, -50.6), bevel=0.01, wear=1.0)
    L.mesh(f, solid=False, name="StampFrame")
    # Gantry along the north wall, with the wheel
    solid(L, P.plate([(4.4, -60.2), (4.4, -63.7), (27.6, -63.7), (27.6, -60.2)], 8.0, "floor_plate", rails=()), "SepGantry"); m, c = Mesh(), Mesh()
    for a, b in (((13.75, 8, -60.25), (27.5, 8, -60.25)), ((4.5, 8, -60.25), (11.05, 8, -60.25))):
        a, b = np.array(a, float), np.array(b, float); P.rail_run(m, [a, b]); P.both(c, "steel", [a, b, b + (0, 1, 0), a + (0, 1, 0)], (0, 0, 1))
    solid(L, (m, c), "SepRail"); solid(L, P.steps((20.5, 4.0, -58.9), (13.4, 8.0, -58.9), width=1.8, rails=""), "SepStair")
    solid(L, P.plate([(11.2, -60.2), (13.6, -60.2), (13.6, -57.9), (11.2, -57.9)], 8.0, "floor_plate", rails=(2, 3)), "SepLanding")


def auricle(L):
    solid(L, P.walkway([(-55.8, 7.95, 5.2), (-59, 8.05, 6.2)], width=1.4, rails="", plank=True), "PlankA")


def feeds(L):
    """Fat glass-ribbed lines. FeedGlow1 to 3 are what goes dark."""
    runs = [[at(63, 39, 35), at(76, 42.4, 33.5), at(100, 43, 33), at(125, 42.6, 33.5), at(146, 41.6, 32), at(160, 41, 24), (14.6, 14.5, -39.2), (14.6, 11.0, -44), (22, 10.8, -60), (22, 9.0, -62.4)],
        [at(57, 39, 35), at(44, 42.2, 33), at(24, 42.6, 35), at(0, 41.4, 36.5), at(-24, 42.0, 35), at(-46, 42.8, 24), at(-66, 42.6, 16), at(-80, 41.2, 12.5), (-48, 12.2, 5.4), (-58, 14, 7), (-72, 13.2, 7.4), (-74.6, 9.8, 5.6)],
        [at(60, 37, 38), at(60, 33, 42.5), at(58, 22, 44.0), at(56, 14, 43.0), (9.4, 41.0, 5.9)]]
    for i, pts in enumerate(runs):
        p = smooth_path(pts, 0.8); g, m = Mesh(), Mesh(); g.tube(MAT + "feed", p, 0.34, 10); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True)
        for d in np.arange(0.4, s[-1], 1.5):
            c = np.array([np.interp(d, s, p[:, k]) for k in range(3)]); u = np.array([np.interp(d, s, t[:, k]) for k in range(3)]); m.lathe("steel_dark", [(0.33, -0.16), (0.47, -0.16), (0.47, 0.16), (0.33, 0.16)], c, look_basis(u), 12, grime=0.4)
        for a in range(4):
            n1 = np.cross(t, (0, 1, 0.01)); n1 /= np.linalg.norm(n1, axis=1, keepdims=True); n2 = np.cross(n1, t); an = a * math.pi / 2 + 0.78; m.tube("rust", p + (n1 * math.cos(an) + n2 * math.sin(an)) * 0.41, 0.045, 5, grime=0.5)
        for q, o in ([(5, None)], [(5, None), (7, None), (9, (0, 1, 0)), (10, (0, 1, 0))], [])[i]:          # clamps in the wall; in the auricle they hang
            c = p[np.argmin(np.linalg.norm(p - pts[q], axis=1))]; o = np.array(o or at(math.degrees(math.atan2(c[0], c[2])), 1), float); w = 0.12 if o[1] else 0.3; m.beam("rust", c + o * 0.3, end(c, o, 3.0, 0.3), (w, w * 1.2), grime=0.5)
        L.mesh(g, solid=False, name=f"FeedGlow{i + 1}"); L.mesh(m, solid=False, name=f"FeedPipe{i + 1}")
