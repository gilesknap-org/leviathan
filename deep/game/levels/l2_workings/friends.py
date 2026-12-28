"""The lighter half (docs/PEOPLE.md): the cable car in, the food hoist to the Kettle, Anselm's hiding place, keepsakes."""
import math

import numpy as np

import parts as P
import holds
import settle
from dress import CHALK, sign
from solids import Mesh, euler

at = P.at
CAR = at(-135, 31, 11.8)                    # its floor; the mouth looks at the Bore
HIDE = (-65.6, 0.0, 54.6)
FEET = -0.18                                # the ground under Anselm's boots; the crate he sits on is let into it, up to 0.46
HOIST = (2.1, 0.0, 39.7)


def rock(L):
    L.tunnel([at(-135, 34, 14.4), at(-135, 40, 21.6), at(-135, 48, 32.0)], radius=2.3, rough=0.7, wet=0.4)      # the car's way down: too steep to climb
    L.tunnel([(-65.4, 0, 50), (-65.6, 0, 54)], radius=1.25, rough=0.5); L.chamber((HIDE[0], 1.2, HIDE[2] + 0.6), (3.1, 2.2, 2.7), floor=0.0, rough=0.6)


def cable_car():
    """Halden Heights' best: cheerful paint, no glass left in it."""
    m, c = Mesh(), Mesh()
    m.span("floor_plate", (-1.35, -0.12, -1.75), (1.35, 0, 1.75), bevel=0.02); c.span("steel", (-1.35, -0.4, -1.75), (1.35, 0, 1.75), bevel=0.0)
    m.span("paint_cream", (-1.42, 2.5, -1.82), (1.42, 2.66, 1.82), bevel=0.06, grime=0.3); c.span("steel", (-1.42, 2.5, -1.82), (1.42, 2.66, 1.82), bevel=0.0)
    for x in (-1.33, 1.33):
        for z in (-1.73, 0.0, 1.73):
            m.span("paint_cream", (x - 0.05, 0, z - 0.05), (x + 0.05, 2.5, z + 0.05), grime=0.3)
        m.span("paint_red", (x - 0.03, 0, -1.7), (x + 0.03, 0.62, 1.7), grime=0.4); m.span("paint_yellow", (x - 0.035, 0.62, -1.7), (x + 0.035, 0.98, 1.7), grime=0.3)
        m.rod("brass", (x, 1.04, -1.7), (x, 1.04, 1.7), 0.03); c.span("steel", (x - 0.06, 0, -1.75), (x + 0.06, 2.5, 1.75), bevel=0.0)
        m.span("wood", (x - 0.42 * np.sign(x) - 0.22, 0.42, -1.2), (x - 0.42 * np.sign(x) + 0.22, 0.48, 1.5), grime=0.3); c.span("steel", (x - 0.42 * np.sign(x) - 0.22, 0, -1.2), (x - 0.42 * np.sign(x) + 0.22, 0.48, 1.5), bevel=0.0)
    m.span("paint_red", (-1.33, 0, 1.7), (1.33, 0.62, 1.76), grime=0.4); m.span("paint_yellow", (-1.33, 0.62, 1.7), (1.33, 0.98, 1.765), grime=0.3); c.span("steel", (-1.33, 0, 1.68), (1.33, 2.5, 1.78), bevel=0.0)
    # Hanger, carriage and the rope it came down
    m.beam("steel_dark", (0, 2.6, 0), (0, 4.0, 0.25), (0.16, 0.3), grime=0.5); m.beam("steel_dark", (0, 3.75, -0.75), (0, 4.85, 1.0), (0.14, 0.2), grime=0.5)
    for k in (-0.7, 0.2, 1.0):
        m.lathe("rust", [(0.05, -0.05), (0.2, -0.05), (0.17, 0), (0.2, 0.05), (0.05, 0.05)], (0, 4.12 + k * 0.63, k), euler(z=90), 20)
    m.lathe("paint_red", [(0.1, -0.09), (0.62, -0.09), (0.55, 0), (0.62, 0.09), (0.1, 0.09)], (0, 3.36, -4.2), euler(z=90), 32, grime=0.5); m.beam("steel_dark", (0, 3.3, -4.2), (0, 8.6, -4.2), (0.18, 0.18), grime=0.5)
    return m, c


def hoist():
    """A dumb waiter big enough for a person, if the person is not proud."""
    m, c = Mesh(), Mesh()
    for x in (-0.85, 0.85):
        for z in (-0.6, 0.6):
            m.span("paint_teal", (x - 0.06, -0.35, z - 0.06), (x + 0.06, 3.3, z + 0.06), grime=0.4)
        m.span("mesh_wire", (x - 0.005, 0.1, -0.55), (x + 0.005, 3.0, 0.55), bevel=0.0); c.span("steel", (x - 0.06, 0, -0.66), (x + 0.06, 3.3, 0.66), bevel=0.0)
        m.tube("cable_yellow", [np.array(p, float) for p in ((x * 0.8, 2.35, 0), (x * 0.8, 6, 0.1), (x * 0.8, 11.5, 0.3))], 0.02, 6)
        m.lathe("rust", [(0.05, -0.05), (0.24, -0.05), (0.2, 0), (0.24, 0.05), (0.05, 0.05)], (x * 0.8, 3.45, 0.0), euler(z=90), 24)
    m.span("paint_teal", (-0.95, 3.2, -0.66), (0.95, 3.34, 0.66), grime=0.4); m.span("floor_plate", (-0.78, 0.1, -0.55), (0.78, 0.18, 0.55)); c.span("steel", (-0.95, 0, -0.66), (0.95, 0.18, 0.66), bevel=0.0)
    m.span("wood", (-0.78, 2.3, -0.55), (0.78, 2.36, 0.55), grime=0.3); m.span("paint_cream", (-0.78, 0.18, 0.5), (0.78, 2.3, 0.55), grime=0.4); c.span("steel", (-0.8, 0, 0.5), (0.8, 3.3, 0.66), bevel=0.0)
    m.span("wood", (-0.78, 0.98, 0.12), (0.78, 1.03, 0.5), grime=0.3)
    m.lathe("copper", [(0, 0), (0.15, 0), (0.17, 0.08), (0.13, 0.2), (0.05, 0.25), (0.02, 0.29), (0, 0.29)], (-0.42, 1.03, 0.3), None, 24); m.tube("copper", [np.array(p, float) for p in ((-0.3, 1.1, 0.3), (-0.2, 1.15, 0.3), (-0.15, 1.26, 0.3))], 0.02, 8)
    m.tube("steel_dark", [np.array((-0.42 + 0.13 * math.cos(a), 1.22 + 0.16 * math.sin(a), 0.3)) for a in np.linspace(0, math.pi, 9)], 0.012, 6)
    m.box("paint_red", (0.16, 0.22, 0.08), (1.0, 1.3, -0.62)); m.cyl("brass", 0.035, 0.04, (1.0, 1.34, -0.68), euler(x=90), 12)
    return m, c


def anselm():
    """Stand-in until the real one comes from the artists: a very large man in a jumper, sitting down. He looks along -Z."""
    m = Mesh(); wool, trousers = "fabric_blanket", "leather"
    m.lathe(wool, [(0, 0.42), (0.40, 0.44), (0.50, 0.70), (0.52, 0.95), (0.46, 1.20), (0.30, 1.38), (0.15, 1.44), (0, 1.45)], seg=24, squash=0.82)
    m.lathe(wool, [(0, 1.38), (0.15, 1.39), (0.16, 1.47), (0, 1.49)], seg=18)
    for s in (-1, 1):
        m.tube(wool, [np.array(p, float) for p in ((s * 0.42, 1.24, 0), (s * 0.60, 0.98, -0.10), (s * 0.46, 0.80, -0.38), (s * 0.12, 0.84, -0.52))], 0.13, 12)
        m.tube(trousers, [np.array(p, float) for p in ((s * 0.22, 0.52, 0), (s * 0.28, 0.56, -0.40), (s * 0.30, 0.50, -0.62), (s * 0.30, 0.14, -0.66))], 0.16, 12)
        m.box("rubber", (0.24, 0.16, 0.42), (s * 0.30, 0.08, -0.76), bevel=0.06)
        m.rod("steel", (s * 0.02, 0.86, -0.56), (s * 0.24, 1.04, -0.66), 0.008)
    m.lathe("food", [(0, -0.17), (0.10, -0.15), (0.15, 0), (0.13, 0.12), (0, 0.18)], (0, 1.64, -0.04), None, 20); m.lathe("leather", [(0, -0.24), (0.10, -0.18), (0.17, -0.04), (0.13, 0.02), (0, 0.02)], (0, 1.58, -0.09), None, 18)
    m.lathe("paint_mustard", [(0.17, 0), (0.175, 0.06), (0.16, 0.14), (0.08, 0.22), (0, 0.24)], (0, 1.70, -0.02), None, 20); m.lathe("paint_mustard", [(0, -0.05), (0.05, 0), (0, 0.05)], (0, 1.97, -0.02), None, 12)
    m.box("cable_red", (0.20, 0.24, 0.05), (0, 0.72, -0.56), euler(x=12), bevel=0.02)
    return m


def wool():
    m = Mesh(); m.lathe("wood", [(0, 0), (0.20, 0), (0.26, 0.20), (0.27, 0.22), (0.23, 0.22), (0.18, 0.03), (0, 0.03)], seg=20, grime=0.2)
    m.tube("wood_dark", [np.array((0.25 * math.cos(a), 0.2 + 0.26 * math.sin(a), 0)) for a in np.linspace(0, math.pi, 11)], 0.014, 6)
    for x, z, mat in ((-0.09, -0.06, "cable_red"), (0.10, -0.03, "paint_mustard"), (0.0, 0.11, "paint_teal")):
        m.lathe(mat, [(0, -0.10), (0.07, -0.07), (0.10, 0), (0.07, 0.07), (0, 0.10)], (x, 0.22, z), None, 14)
    m.rod("steel", (0.02, 0.2, 0.0), (0.16, 0.46, 0.06), 0.006); m.rod("steel", (0.0, 0.2, 0.02), (-0.10, 0.47, 0.03), 0.006)
    return m


def dominoes():
    m = Mesh(); m.box("wood", (0.34, 0.05, 0.22), (0.12, 0.025, 0.12), bevel=0.006)
    for x, z, yaw in ((-0.22, -0.10, 0), (-0.13, -0.10, 0), (-0.04, -0.10, 0), (0.05, -0.07, 90), (0.08, 0.0, 0), (-0.26, 0.06, 40), (-0.16, 0.10, 75)):
        m.box("bone", (0.075, 0.014, 0.038), (x, 0.008, z), yaw, bevel=0.003); m.box("rubber", (0.003, 0.003, 0.034), (x, 0.016, z), yaw, bevel=0.0)
    return m


def build(L):
    def put(mesh, pos, yaw, name, solid=False):
        k = Mesh(); k.merge(mesh, pos, yaw); L.mesh(k, solid=solid, name=("Solid_" if solid else "") + name, far=0.01 if solid else 0.0)
    m, c = cable_car(); put(m, CAR, -135, "CableCar"); put(c, CAR, -135, "CableCar", True)
    rope = Mesh(); rope.tube("cable_yellow", [np.array(p, float) for p in ((0, 3.95, -4.2), (0, 3.95, -1.6), (0, 4.3, 0.0), (0, 8.2, 5.0), (0, 21.0, 16.0), (0, 25.0, 19.4))], 0.045, 8); put(rope, CAR, -135, "CarCords")
    m, c = hoist(); put(m, HOIST, 0, "Hoist"); put(c, HOIST, 0, "Hoist", True)
    s = Mesh(); sign(s, "w_kettle", HOIST[0], 3.75, HOIST[2] - 0.7, 0, scale=0.85); q = at(-128, 28.7); sign(s, "n_skyline", q[0], 13.5, q[2], -100, posts=1.7);
    L.mesh(s, solid=False, name="FriendSigns")
    s = Mesh(); sign(s, "n_nobody", HIDE[0] + 0.25, 1.62, 51.05, 4); L.mesh(s, solid=False, name="AnselmSign")      # comes down with his boards
    q = at(-135, 31, 14.1); L.light("caged", *q, reach=8, energy=2.4, color="ffb860"); L.light("fill", *at(-135, 43, 24), reach=16, energy=3.0, color="a9c8e8")
    # Warm, and the only bunting in the mine
    L.light("fill", HOIST[0], 2.0, HOIST[2] - 0.3, reach=5, energy=3.0, color="ffb060"); L.light("fill", HOIST[0], 1.6, HOIST[2] - 1.8, reach=6, energy=1.8, color="ffb060")
    bunting(L, (-0.2, 3.9, 39.6), (HOIST[0] - 0.9, 3.5, HOIST[2] - 0.65)); bunting(L, (HOIST[0] + 0.9, 3.5, HOIST[2] - 0.65), (6.4, 3.4, 40.2))
    L.node("Interactable", (HOIST[0] + 1.0, 1.34, HOIST[2] - 0.72), 0, name="KettleHoist", verb="Ride up to the Kettle", needs_flag="kettle_hoist", locked_text="Out of order", extra_reach=0.5)
    # Anselm: see anselm.gd. A thread of red wool goes in under the boards.
    put(anselm(), (HIDE[0], 0.02, HIDE[2] + 0.9), 0, "AnselmStandIn"); L.piece("crate_wood", HIDE[0], FEET - 0.44, HIDE[2] + 1.09, 0); L.piece("lamp_desk", HIDE[0] + 1.5, 0, HIDE[2] + 0.9, 150); L.piece("mug", HIDE[0] + 1.1, 0, HIDE[2] + 0.4, 40)
    L.light("desk", HIDE[0] + 1.5, 0, HIDE[2] + 0.9, yaw=150, energy=3.0, reach=6, color="ffb060")
    L.node("Anselm", (HIDE[0], 0, HIDE[2] + 0.9), 0, name="Anselm", boards=(0.1, 0, -4.35), feet=FEET)
    y = Mesh(); y.tube("cable_red", [np.array(p, float) + (0, 0.012, 0) for p in holds.grounded(L, ((-61.2, 0.05, 36.8), (-62.6, 0.05, 38.4), (-62.0, 0.05, 41.0), (-63.4, 0.05, 43.2), (-65.6, 0.05, 45.4), (-64.8, 0.05, 48.0), (-65.7, 0.05, 50.4), (HIDE[0], 0.06, HIDE[2])), 0.4)], 0.016, 6); L.mesh(y, solid=False, name="WoolThread")
    # Keepsakes
    put(wool(), (41.2, -0.98, -2.9), 20, "KeepWool"); L.node("Keepsake", (41.2, -0.72, -2.9), 0, name="KeepWoolUse", verb="Take the basket of wool", flag="keep_wool", shown="KeepWool")
    L.piece("crate_steel", 31.9, 5.97, 34.4, 12); put(dominoes(), (31.9, settle.ground(L, 31.9, 6.0, 34.4) + 0.792, 34.4), 20, "KeepDominoes"); L.node("Keepsake", (31.9, 6.95, 34.4), 0, name="KeepDominoesUse", verb="Take the dominoes", flag="keep_dominoes", shown="KeepDominoes")
    L.decal(CHALK + "c_sorry", 40.4, 0.5, -4.2, (1.6, 0.8), facing="n", depth=1.4)


def bunting(L, a, b, n=9):
    """Triangles cut from hazard tape."""
    a, b = np.array(a), np.array(b); m = Mesh(); cord = Mesh(); line = lambda t: a + (b - a) * t - (0, 0.35 * 4 * t * (1 - t), 0)
    cord.tube("rubber", [line(t) for t in np.linspace(0, 1, 12)], 0.008, 5)
    d = (b - a) / np.linalg.norm(b - a); out = np.cross(d, (0, 1, 0))
    for i in range(n):
        p = line((i + 0.5) / n)
        for s in (1, -1):
            m.add(["paint_yellow", "paint_red", "paint_teal"][i % 3], [p - d * 0.09, p + d * 0.09, p - (0, 0.2, 0)], [out * s] * 3, [(0, 1, 2) if np.cross(d * 0.18, d * 0.09 - (0, 0.2, 0)) @ (out * s) > 0 else (0, 2, 1)])
    L.mesh(m, solid=False, name="Bunting", far=60); L.mesh(cord, solid=False, name="BuntingCords", far=60)
