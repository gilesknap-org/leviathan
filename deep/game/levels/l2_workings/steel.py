"""Steel, timber, bone and track: everything built in the rock. The shapes themselves are in parts.py."""
import math

import numpy as np

import fittings as F
import holds
import parts as P
import settle
import yardfloor
from grid import LOWER, UPPER, node
from solids import Mesh

at, brace = P.at, holds.brace


def solid(L, pair, name="", far=0.0):
    """Draw one mesh and collide with a plainer one."""
    drawn, plain = pair
    L.mesh(drawn, solid=False, name=name, far=far)
    L.mesh(plain, solid=True, name="Solid_" + name, far=0.01)


def build(L):
    for i in range(P.RIBS):
        for side in (1, -1):
            L.mesh(P.rib(i, side), name=f"Rib{i}{'E' if side > 0 else 'W'}")
    L.mesh(P.gantry(), solid=False, name="Gantry"); L.mesh(P.dead_ropes(), solid=False, name="DeadRopes")
    L.mesh(P.head_gear(P.TOP + 2), name="HeadGear")
    for x in (-3.3, 3.3):
        for z in (-3.3, 3.3):
            L.colliders.append(((x - 0.18, P.FLOOR, z - 0.18), (x + 0.18, P.TOP + 2, z + 0.18)))
    arrival(L); yard(L); east(L); timber(L); sump(L); arena(L)


def inward(p, by=0.35):
    r = math.hypot(p[0], p[2]); return p * ((r - by) / r, 1, (r - by) / r)


def arrival(L):
    solid(L, P.walkway([at(-135, 24.4, 11.72), at(-135, 22.6, 12.03), at(-135, 18, 12.03), at(-135, 14.0, 12.03)], width=6.0, brackets=brace(L, 3.4)), "Balcony")
    q = [at(-135, 14.05, 12.03) + s * np.array([-math.cos(math.radians(-135)), 0, math.sin(math.radians(-135))]) for s in (-3, 0, 3)]
    m, c = Mesh(), Mesh(); P.rail_run(m, q); P.both(c, "steel", [q[0], q[2], q[2] + (0, 1, 0), q[0] + (0, 1, 0)], at(-135, 1)); solid(L, (m, c), "BalconyRail")
    solid(L, P.steps(at(-135, 27.8, 11.62), at(-135, 29.2, 11.79), width=2.6, rails=""), "CageStep")
    # Timber bridge across the arrival path, and its approach
    solid(L, P.walkway([(-44.4, 6.1, 14.6), (-42.2, 6.62, 13.55), (-38.5, 6.62, 12.6), (-33, 6.62, 11), (-28, 6.3, 7.6), (-25.6, 5.95, 5.8), (-21.6, 4.38, 2.1)], width=2.1, plank=True, gaps=((8.0, 10.0),)), "TimberBridge")


def yard(L):
    solid(L, P.walkway([(0, 0, 21.5), (0, 0, 12), (0, 0, 2.85)], width=2.6), "Bridge")      # its girder is in holds.py
    # Boards along the arches: east on the third, west on the fourth
    solid(L, P.walkway([inward(P.rib_top(2, 1, p, 0.25)) for p in range(98, 33, -6)], width=1.6, rails="r", plank=True, gaps=((18, 21),)), "BoardsEast")
    solid(L, P.walkway([inward(P.rib_top(3, -1, p, 0.25)) for p in range(94, 33, -6)], width=1.6, rails="l", plank=True, gaps=((9, 11.5),)), "BoardsWest")
    # A rail along the edge, open where the west boards come down
    for a, b in ((-74, -39), (-27, -5), (5, 50)):
        pts = []
        for p in np.linspace(a, b, max(3, int((b - a) / 5))):
            q = at(p, 20.6); g = settle.ground(L, q[0], 0.0, q[2]); pts.append((q[0], 0.0 if g is None else g, q[2]))
        m, c = Mesh(), Mesh(); free = [holds.hit(L, np.add(q, (0, 0.8, 0)), holds.UP, 0.3) is None for q in pts]; runs = [[]]
        for i, q in enumerate(pts):             # drawn as far as it goes into the rock, and on again behind it
            runs[-1].append(q) if any(free[max(0, i - 1):i + 2]) else runs.append([])
        for run in runs:
            if len(run) > 1:
                P.rail_run(m, run, kick=False); [m.beam("paint_yellow", np.subtract(q, (0, 0.45, 0)), np.add(q, (0, 1.05, 0)), (0.05, 0.05), grime=0.3) for q in run]
        [P.both(c, "steel", [u, v, np.add(v, (0, 1.05, 0)), np.add(u, (0, 1.05, 0))], np.array(u) * (1, 0, 1)) for u, v in zip(pts, pts[1:])]; solid(L, (m, c), "EdgeRail")
    # Stair from the lower ledge, under the bridge and past the arch tips
    # It ducks under the last arch before it meets the yard
    run = [at(-24, 20.4, -9.5), at(-22.5, 17.6, -9.5), at(-20, 15.6, -9.5)] + [at(p, 15.1, -9.5 + 8.85 * (p + 16) / 60) for p in range(-16, 45, 4)] + [at(48, 15.1, -0.65), at(52, 16.2, -0.65), at(54.6, 19.3, -0.65), at(56, 22.2, 0.0)]
    solid(L, P.walkway(run, width=1.8, rails="l", brackets=brace(L, 1.8)), "BoreStair")
    # Behind it, too: between the stair and the rock there is a pocket to be stuck in. Open at the ledge.
    pts = [at(p, 16.0, -9.5 + 8.85 * (p + 16) / 60) for p in range(-12, 45, 4)] + [at(48, 16.0, -0.65)]; m, c = Mesh(), Mesh(); P.rail_run(m, pts)
    for u, v in zip(pts, pts[1:]):
        P.both(c, "steel", [u, v, v + (0, 1.0, 0), u + (0, 1.0, 0)], u * (1, 0, 1))
    solid(L, (m, c), "BoreStairRail")
    L.mesh(holds.bedded(L, yardfloor.YARD, 1), solid=False, name="TrackYard")
    L.mesh(holds.bedded(L, yardfloor.INCLINE, 2), solid=False, name="TrackIncline")
    L.mesh(holds.bedded(L, yardfloor.EAST, 3), solid=False, name="TrackEast")
    # Two of the four tubes light the room, crosswise; the others only glow where they hang. Four shadows on every spot of the floor cost 1 ms more
    tubes = lambda x, z: dict(energy=6.0, reach=8.5) if (x < -8) == (z > 44) else dict(energy=1.6, reach=3.2)
    L.room("Shift Office", -12, 40, 0, 48, wall={"wall_panel@mustard": 3, "wall_cable@mustard": 1}, floor="floor_lino", ceil={"ceil_light": 1, "ceil_panel@mustard": 1}, lamp=tubes)
    L.door(-6, 40, "x", leaf="door_leaf", name="OfficeDoor"); L.door(-2, 40, "x", kind="window")
    L.mesh(office_shell(), solid=False, name="OfficeShell")
    # Way down for whoever comes along the east boards
    p = at(34, 23.3); L.piece("container", p[0], 0, p[2], 34); L.piece("container", p[0], 2.6, p[2], 34 + 4)
    p = at(41, 25.6); L.piece("container", p[0], 0, p[2], 30); p = at(47, 26.6); L.piece("crate_steel", p[0], 0, p[2], 20)
    # ... and up on to the west ones
    p = at(-33, 22.6); L.piece("crate_steel", p[0], 0, p[2], 10); L.piece("crate_wood", p[0] - 1.6, 0, p[2] + 0.6, 40)
    m = Mesh(); m.merge(P.fuse_board(), (3.4, 0, 22.6), 180); L.mesh(m, name="FuseBoard")
    for i, x in enumerate((0.5, 0.0, -0.5)):
        k = Mesh(); k.merge(P.fuse(), (3.4 + x, 1.06, 22.9)); L.mesh(k, solid=False, name=f"Fitted{i}")
    L.mesh(at_lift(0.0), solid=False, name="LiftDeck")
    # Perch on the second arch, and the boards of the winch house
    solid(L, P.walkway([P.rib_top(1, 1, p, 0.25) for p in range(70, 41, -7)], width=1.7, rails="r", plank=True, gaps=((4, 7),)), "Perch")


def at_lift(y):
    m = Mesh(); m.merge(P.lift_deck(), (0, y, 0)); return m


def office_shell():
    """The kit's ceilings have no backs, and its walls plain ones, for rooms in the rock. This one stands in the yard: poured walls outside, and a roof."""
    m = Mesh()
    def wall(a, b, y0, y1, out, seed):
        a, b = np.array(a, float), np.array(b, float); t, y = np.linspace(0, 1, max(2, int(np.linalg.norm(b - a) / .4) + 1)), np.linspace(y0, y1, max(2, int((y1 - y0) / .3) + 1))
        T, Y = np.meshgrid(t, y, indexing="ij"); q = a + (b - a) * T[..., None]
        F.sheet(m, F.CONCRETE, np.stack([q[..., 0], Y, q[..., 1]], -1) + np.array(out) * (.014 + .004 * np.sin(np.floor(Y / .3) * 5.1 + seed))[..., None], grime=.14 + .3 * np.clip(1 - Y / .7, 0, 1), out=out)
    north = (0, 0, -1)
    wall((-12, 40), (-8, 40), 0, 4, north, 1)
    for x0, x1, y0, y1 in ((-4, -3.24, 0, 4), (-.76, 0, 0, 4), (-3.24, -.76, 0, 1.22), (-3.24, -.76, 2.68, 4)):
        wall((x0, 40), (x1, 40), y0, y1, north, 1)
    wall((0, 40), (0, 48), 0, 4, (1, 0, 0), 2); wall((-12, 40), (-12, 48), 0, 4, (-1, 0, 0), 3)
    m.span("steel_dark", (-12.12, 3.98, 39.86), (.12, 4.14, 48.1), bevel=.01, wear=.5, grime=.5)
    return m


def east(L):
    L.mesh(P.drill_rig(60, -2, -3, 90), name="Rig1"); L.mesh(P.drill_rig(64, 4.5, -19, -90), name="Rig2")
    for name, x, y, z, yaw in (("Bit1", 60, -2, -3, 90), ("Bit2", 64, 4.5, -19, -90)):
        inner = Mesh(); inner.merge(P.drill_bit(), (0.15, 1.67, -4.4)); m = Mesh(); m.merge(inner, (x, y, z), yaw); L.mesh(m, solid=False, name=name)
    L.room("Blasting Store", 40, 16, 48, 24, wall={"wall_corrugated@red": 3, "wall_panel@red": 1}, floor="floor_plate", ceil="ceil_beam")
    L.door(40, 18, "z", name="StoreDoor", leaf="door_leaf")
    solid(L, P.walkway([(48.4, 4.53, -14), (52, 4.53, -11.0), (58, 4.53, -10.6), (64, 4.53, -11.4)], width=1.7, rails="r", gaps=((8, 10),)), "TerraceWalk")
    L.mesh(P.pipe_run([(50.4, 1.2, 10.2), (50.4, 1.2, -9.4), (50.4, 6.4, -12.4), (50.4, 6.4, -25), (81.3, 6.4, -26.3)], 0.13, "paint_red"), solid=False, name="AirLine")


def timber(L):
    for k, e in enumerate(LOWER):
        (x0, z0), (x1, z1) = node(e[:2]), node(e[2:]); L.mesh(P.props_along([(x0, 0, z0), (x1, 0, z1)], 2.4, seed=17 + k * 11, broken=(1,) if k in (1, 4) else ()), solid=False, name="Props")
    for k, e in enumerate(UPPER):
        (x0, z0), (x1, z1) = node(e[:2]), node(e[2:]); L.mesh(P.props_along([(x0, 5.4, z0), (x1, 5.4, z1)], 2.4, h=2.4, seed=5 + k * 7), solid=False, name="Props")
    y = 5.43
    solid(L, P.walkway([(-60.0, y, 25), (-66, y, 24.9), (-73, y, 24.9), (-78.6, y, 25.4), (-79.4, y, 29), (-79.4, y, 38), (-79.4, y, 46.5)], width=2.2, rails="l", plank=True, gaps=((1.9, 4.2), (10, 12.5), (27, 29.5))), "StoreDeck")
    L.colliders.append(((-82.0, 0.0, 28.0), (-80.62, 16.0, 51.0)))        # the slot between its rail and the rock, which holds whoever gets into it
    solid(L, P.walkway([(-60.0, y, 36), (-63.2, y, 36), (-66.4, y, 36)], width=2.2, rails="lr", plank=True, gaps=((1.9, 4.2),)), "StoreStub")
    solid(L, P.walkway([(-63.0, y, 26.1), (-63.0, y, 34.9)], width=1.8, rails="r", plank=True), "StoreEast")
    solid(L, P.steps((-68.4, 0.0, 49.0), (-78.4, y, 49.0), width=2.0, rails="lr"), "StoreStair")
    solid(L, P.walkway([(-79.4, y, 46.4), (-79.4, y, 50.0)], width=2.2, rails="", plank=True), "StoreLanding")
    m = Mesh()                                       # legs under the decks
    for x, z in [(-65, 26), (-70, 26), (-75, 26), (-78.4, 30), (-78.4, 35), (-78.4, 40), (-78.4, 45), (-64.0, 30.5), (-66.2, 37), (-66.2, 35)]:
        m.rod("wood_dark", (x, -0.4, z), (x, y - 0.12, z), 0.155, 10, grime=0.4); L.colliders.append(((x - 0.13, 0, z - 0.13), (x + 0.13, y - 0.1, z + 0.13)))
        m.beam("wood_wet", (-82.1 if x < -78 else x - 0.9, y - 0.2, z), (x + 0.9, y - 0.2, z), (0.2, 0.22) if x < -78 else (0.16, 0.18), grime=0.4)
        if x < -78:                                  # a chock under the far edge
            m.box("wood_dark", (0.16, 0.2, 0.24), (-80.5, y - 0.18, z), grime=0.4)
        if z == 26:                                  # on to the rock behind, under the far edge
            m.beam("wood_wet", (x, y - 0.24, z + 0.1), (x, y - 0.24, 22.7), (0.16, 0.18), grime=0.4)
    q = holds.reach(L, (-80.5, y - 0.2, 49.6), [(-1, 0, 0), (-1, 0, 0.5)], 4.0, 0.4); m.beam("wood_wet", q, (-78.2, y - 0.2, 49.6), (0.2, 0.22), grime=0.4); m.box("wood_dark", (0.16, 0.2, 0.24), (-80.5, y - 0.18, 49.6), grime=0.4)      # the head of the stair
    L.mesh(m, solid=False, name="StoreLegs")
    solid(L, stacks(), "StoreStacks")
    # Ladder up beside the first crossing
    solid(L, P.walkway([(-48.9, y, 28.6), (-46.9, y, 28.6)], width=0.4, rails="", plank=True), "HoleLip")


def stacks():
    """Racks of pit props standing about the store: cover, and something to walk between."""
    m, c = Mesh(), Mesh(); rng = np.random.default_rng(8)
    for x, z, n, long in [(-67.5, 30.2, 3, 5.2), (-73.5, 31.5, 4, 4.6), (-73.2, 41.2, 3, 5.4), (-67.2, 43.2, 2, 4.4)]:
        for row in range(n):
            for k in range(5):
                j = rng.uniform(-0.15, 0.15); zz = z + (k - 2) * 0.31 + (row % 2) * 0.155; y = 0.12 + row * 0.26           # each row in the grooves of the one below
                m.rod(["wood", "wood_dark", "wood_wet"][rng.integers(3)], (x - long / 2 + j, y, zz), (x + long / 2 + j, y, zz), 0.155, 10, grime=0.35)
        for s in (-1, 1):
            for e in (-1, 1):
                m.beam("steel_dark", (x + s * long * 0.36, 0, z + e * 0.86), (x + s * long * 0.36, 0.34 + n * 0.29, z + e * 0.86), (0.08, 0.08), grime=0.4)
        lo, hi = np.array((x - long / 2, 0, z - 0.8)), np.array((x + long / 2, 0.05 + n * 0.29, z + 0.85))
        c.box("steel", hi - lo, (lo + hi) / 2, bevel=0.0)
    return m, c


def sump(L):
    L.mesh(P.pump_four(15, -8.8, 87), name="PumpFour")
    L.mesh(P.bars((-3.4, 79.6), (-3.4, 85.6), 4.2, -10.3), name="TankBars")
    L.mesh(P.pipe_run([(24.6, -4.6, 82), (31, -5.4, 80), (39.6, -6.0, 84), (40.5, -6.0, 97), (30, -6.6, 99.4)], 0.32, "rust", 1.2), solid=False, name="SumpMain")
    L.mesh(P.pipe_run([(16, -5.6, 73.2), (6, -7.4, 73.6), (-0.6, -7.8, 77), (-2.6, -7.8, 91.9)], 0.22, "paint_green", 0.9), solid=False, name="SumpFeed")


def arena(L):
    f = P.FLOOR
    solid(L, P.collar(f, 2.85, 9.4), "Collar")
    y = f + 4.4
    for s, name in ((1, "East"), (-1, "West")):
        arc = [at(s * p, 15.0, y) for p in range(54, 127, 6)]
        solid(L, P.walkway(arc, width=2.6, rails="r" if s > 0 else "l", gaps=((9.0, 13.0),), brackets=brace(L, 2.6)), "Gallery" + name)
        for foot, head in ((33, 55), (147, 125)):
            solid(L, P.steps(at(s * foot, 14.3, f), at(s * head, 15.0, y), width=2.2, rails=""), f"Gallery{name}Stair")
    for phi in (112, -112):                          # release levers for the loads, on the galleries
        q = at(phi, 14.0, y); k = Mesh(); k.beam("steel_dark", q, q + (0, 1.25, 0), (0.12, 0.12), grime=0.4); k.box("paint_red", (0.36, 0.5, 0.2), q + (0, 1.15, 0), grime=0.3); k.rod("steel", q + (0.2, 1.1, 0), q + (0.32, 1.5, 0), 0.025); L.mesh(k, solid=False, name="LoadLever")
    for z, name in ((-11.5, "North"), (11.5, "South")):
        m = Mesh(); top = f + 9.8; e = math.copysign(1, z)
        m.beam("rust", (0, top + 0.25, e * 3.3), (0, top + 0.25, e * 19.2), (0.4, 0.5), grime=0.5); m.beam("rust", (0, top + 3.4, e * 3.3), (0, top + 0.4, z), (0.2, 0.22), grime=0.5); m.beam("rust", (-3.3, top + 3.4, e * 3.3), (3.3, top + 3.4, e * 3.3), (0.18, 0.22), grime=0.5)
        m.box("paint_yellow", (0.7, 0.5, 0.9), (0, top - 0.1, z), grime=0.4)
        L.mesh(m, solid=False, name="Jib" + name)
        k = Mesh(); k.merge(P.skip_load(), (0, top - 0.3, z)); L.mesh(k, solid=False, name="Skip" + name)
