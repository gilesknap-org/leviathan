"""Furniture of the Kettle that the station kit does not have. Each returns a Mesh about its own origin on the floor, front to -Z."""
import math

import numpy as np

from solids import Mesh, euler, yaw_matrix

RNG = np.random.default_rng(1953)


def cooking_range(w=3.4):
    """Olwen's side is -Z. A black iron range with two ovens, brass rails and a firebox."""
    m = Mesh()
    m.span("steel_dark", (-w / 2, 0.1, -0.36), (w / 2, 0.88, 0.36), bevel=0.02, grime=0.5)
    m.span("rubber", (-w / 2 + 0.05, 0, -0.3), (w / 2 - 0.05, 0.1, 0.32))
    m.span("steel_dark", (-w / 2 - 0.03, 0.88, -0.4), (w / 2 + 0.03, 0.93, 0.38), bevel=0.012, grime=0.3)
    for i, x in enumerate((-1.15, -0.35, 0.45, 1.25)):
        m.span("steel_dark", (x - 0.34, 0.2, -0.385), (x + 0.34, 0.76, -0.355), bevel=0.012, wear=1.0)
        m.rod("brass", (x - 0.22, 0.7, -0.42), (x + 0.22, 0.7, -0.42), 0.011)
        for s in (-0.2, 0.2):
            m.rod("brass", (x + s, 0.7, -0.42), (x + s, 0.7, -0.36), 0.008)
        m.lathe("steel_dark", [(0.0, 0.0), (0.15, 0.0), (0.15, 0.012), (0.0, 0.014)], (x, 0.93, 0.02), seg=28)
    m.rod("brass", (-w / 2, 0.86, -0.46), (w / 2, 0.86, -0.46), 0.014)
    for x in np.linspace(-w / 2 + 0.1, w / 2 - 0.1, 5):
        m.rod("brass", (x, 0.86, -0.46), (x, 0.86, -0.38), 0.009)
    # The firebox grate, on the guests' left
    for k in range(5):
        m.span("lamp_amber", (1.02, 0.28 + k * 0.085, -0.392), (1.48, 0.31 + k * 0.085, -0.386), bevel=0.002)
    return m


def pot(r=0.2, h=0.26, mat="steel", lid=True, ladle=False):
    m = Mesh()
    m.lathe(mat, [(0, 0), (r * 0.96, 0), (r, 0.02), (r, h), (r + 0.012, h + 0.006), (r - 0.01, h), (r - 0.012, 0.02 + h * 0.5)], seg=30, grime=0.3)
    for s in (-1, 1):
        m.tube(mat, [(s * r, h * 0.75, -0.05), (s * (r + 0.05), h * 0.77, -0.04), (s * (r + 0.05), h * 0.77, 0.04), (s * r, h * 0.75, 0.05)], 0.008, 6)
    if lid:
        m.lathe(mat, [(r + 0.006, h + 0.004), (r * 0.9, h + 0.03), (0.02, h + 0.055), (0.02, h + 0.07), (0.028, h + 0.09), (0, h + 0.095)], seg=30)
    else:
        m.lathe("food", [(0, h * 0.8), (r - 0.012, h * 0.8)], seg=30)
        if ladle:
            m.tube("steel", [(0.02, h * 0.7, 0.0), (0.1, h + 0.05, 0.02), (0.2, h + 0.24, 0.05)], 0.007, 6)
    return m


def sink():
    """An enamel trough on legs, back against the wall at +Z, washing-up on the board. 0.9 m wide."""
    m = Mesh()
    for a, b in (((-0.45, 0.66, -0.26), (0.45, 0.7, 0.26)), ((-0.45, 0.7, -0.26), (0.45, 0.9, -0.22)), ((-0.45, 0.7, 0.22), (0.45, 0.9, 0.26)), ((-0.45, 0.7, -0.22), (-0.41, 0.9, 0.22)), ((0.41, 0.7, -0.22), (0.45, 0.9, 0.22))):
        m.span("ceramic", a, b, bevel=0.012, grime=0.15)
    m.box("steel", (0.8, 0.004, 0.42), (0, 0.72, 0))
    for x in (-0.38, 0.38):
        m.beam("steel_dark", (x, 0, 0.18), (x, 0.66, 0.18), (0.04, 0.04)); m.beam("steel_dark", (x, 0, -0.18), (x, 0.66, -0.18), (0.04, 0.04))
    for x in (-0.1, 0.1):
        m.tube("brass", [(x, 1.16, 0.3), (x, 1.16, 0.1), (x, 1.1, 0.06)], 0.013, 8); m.box("brass", (0.07, 0.012, 0.012), (x, 1.2, 0.16), bevel=0.003); m.rod("brass", (x, 1.16, 0.16), (x, 1.2, 0.16), 0.007)
    for i in range(6):   # plates, drying
        m.lathe("ceramic", [(0, 0), (0.07, 0.0), (0.115, 0.018), (0.11, 0.022), (0, 0.006)], (0.2 + i * 0.035, 0.98, 0.02), euler(0, 0, 82), seg=24)
    m.span("wood", (0.12, 0.9, -0.2), (0.45, 0.915, 0.2), bevel=0.004)
    m.box("fabric_white", (0.012, 0.36, 0.28), (-0.46, 0.7, -0.05), bevel=0.004, wear=0.0)
    return m


def kettle():
    """The kettle the place is named after: enamel, chipped, big enough to bath a child in."""
    m = Mesh()
    m.lathe("paint_red", [(0, 0), (0.2, 0), (0.235, 0.03), (0.245, 0.09), (0.215, 0.19), (0.13, 0.26), (0.1, 0.27)], seg=36, grime=0.2)
    m.lathe("paint_red", [(0.105, 0.268), (0.09, 0.285), (0.03, 0.305), (0.018, 0.31), (0.018, 0.325), (0.03, 0.34), (0.0, 0.355)], seg=28)
    m.tube("paint_red", [(0.2, 0.09, 0), (0.29, 0.14, 0), (0.33, 0.23, 0), (0.375, 0.265, 0)], 0.032, 12)
    m.tube("wood_dark", [(-0.14, 0.24, 0), (-0.13, 0.4, 0), (0, 0.46, 0), (0.13, 0.4, 0), (0.12, 0.25, 0)], 0.014, 8)
    return m


def boiler():
    """Upright, riveted, copper, with a door that glows. 1.0 m across, 2.3 m tall."""
    m = Mesh()
    m.lathe("steel_dark", [(0, 0), (0.56, 0), (0.56, 0.12), (0.5, 0.16)], seg=36, grime=0.5)
    m.lathe("copper", [(0.5, 0.16), (0.5, 1.75), (0.46, 1.92), (0.3, 2.06), (0.14, 2.1), (0.14, 2.3)], seg=40, grime=0.35)
    for y in (0.34, 1.0, 1.7):
        m.lathe("brass", [(0.5, y - 0.035), (0.515, y - 0.03), (0.515, y + 0.03), (0.5, y + 0.035)], seg=40)
        for i in range(24):
            t = 2 * math.pi * i / 24
            m.lathe("brass", [(0.011, 0), (0.008, 0.008), (0, 0.01)], (math.sin(t) * 0.515, y, math.cos(t) * 0.515), yaw_matrix(math.degrees(t)) @ euler(90), seg=6)
    m.box("steel_dark", (0.44, 0.36, 0.07), (0, 0.6, -0.5), bevel=0.02)
    for k in range(4):
        m.span("lamp_amber", (-0.15, 0.5 + k * 0.06, -0.542), (0.15, 0.525 + k * 0.06, -0.535), bevel=0.002)
    m.rod("brass", (0.18, 0.5, -0.56), (0.18, 0.7, -0.56), 0.012)
    # Pressure gauge, and the tap for the teapot
    front = euler(-90)
    m.lathe("brass", [(0, 0), (0.1, 0), (0.105, 0.03), (0.092, 0.035)], (0, 1.38, -0.5), front, seg=28)
    m.lathe("paint_cream", [(0.0, 0.03), (0.092, 0.03)], (0, 1.38, -0.5), front, seg=28)
    m.beam("paint_red", (0, 1.38, -0.535), (0.05, 1.43, -0.535), (0.008, 0.003))
    m.rod("brass", (-0.24, 1.12, -0.44), (-0.28, 1.12, -0.62), 0.016)
    m.rod("brass", (-0.28, 1.12, -0.6), (-0.28, 1.05, -0.6), 0.012)
    m.rod("brass", (-0.27, 1.12, -0.57), (-0.27, 1.15, -0.57), 0.006); m.box("paint_red", (0.09, 0.012, 0.014), (-0.28, 1.15, -0.57))
    return m


DESK = 0.92     # the height at which Mr Lamb stamps (models/people/lamb.json, table_height)


def box_desk():
    """Mr Lamb's desk: filing boxes, a door laid across them, squared to the millimetre."""
    m = Mesh(); step = (DESK - 0.04) / 3
    for x in (-0.68, 0.68):
        for k in range(3):
            for z in (-0.17, 0.19):
                m.box("cardboard", (0.4, step - 0.008, 0.33), (x, (k + 0.5) * step, z), bevel=0.006, grime=0.2, wear=0.4)
                m.box("paper", (0.14, 0.07, 0.004), (x, (k + 0.57) * step, z - 0.167), bevel=0.001)
    m.span("wood", (-0.98, DESK - 0.04, -0.4), (0.98, DESK, 0.4), bevel=0.008)
    m.box("tile_green", (0.86, 0.004, 0.5), (0, DESK + 0.002, 0.05), bevel=0.001)
    return m


def desk_things():
    """What he stamps, on the desk top: the ink pad to his right, the form before him. Origin at his feet, he faces -Z."""
    m = Mesh()
    m.box("steel_dark", (0.13, 0.014, 0.09), (0.235, 0.007, -0.47), bevel=0.004); m.box("fabric_blanket", (0.11, 0.004, 0.07), (0.235, 0.015, -0.47), bevel=0.001)
    for i in range(4):
        m.box("paper", (0.2, 0.002, 0.28), (0.05, 0.001 + i * 0.002, -0.46), 1.5 - i, bevel=0.0005)
    return m


def receiver():
    """What Dobbs listens with, on his bench: he turns the big dial, 1.02 m up (models/people/dobbs.json). Front at -Z."""
    m = Mesh()
    m.span("wood_dark", (-0.15, 0, 0), (0.15, 0.36, 0.2), bevel=0.01, grime=0.25); m.box("steel_dark", (0.27, 0.32, 0.008), (0, 0.18, -0.002), bevel=0.002)
    m.box("paint_cream", (0.2, 0.05, 0.006), (0, 0.32, -0.006), bevel=0.002)
    m.rod("rubber", (0, 0.26, -0.004), (0, 0.26, -0.03), 0.028); m.rod("brass", (0, 0.26, -0.004), (0, 0.26, -0.009), 0.04)
    for x in (-0.08, 0, 0.08):
        m.rod("rubber", (x, 0.09, -0.004), (x, 0.09, -0.02), 0.014)
    return m


def side_flap():
    """A shelf on two brackets at the end of Kit's desk, to draw on. Top at 0.92; +Z is Kit's side."""
    m = Mesh()
    m.span("wood", (-0.42, 0.89, -0.17), (0.42, 0.92, 0.17), bevel=0.006)
    for x in (-0.36, 0.36):
        m.beam("wood_dark", (x, 0.89, 0.12), (x, 0.0, 0.12), (0.045, 0.045)); m.beam("wood_dark", (x, 0.89, -0.13), (x, 0.0, -0.13), (0.045, 0.045)); m.beam("wood_dark", (x, 0.25, -0.13), (x, 0.25, 0.12), (0.03, 0.03))
    m.box("paper", (0.44, 0.0016, 0.27), (0.02, 0.9208, 0.0), 3, bevel=0.0004)
    m.box("paper", (0.3, 0.0016, 0.2), (-0.22, 0.9224, -0.03), -9, bevel=0.0004)
    return m


def duckboard(w=1.1, d=0.62, h=0.14):
    """What a cook of 1.68 m stands on behind a range built for a taller one."""
    m = Mesh()
    for x in (-w / 2 + 0.06, 0, w / 2 - 0.06):
        m.span("wood_dark", (x - 0.04, 0, -d / 2 + 0.02), (x + 0.04, h - 0.025, d / 2 - 0.02), bevel=0.006)
    for i in range(6):
        z = -d / 2 + (i + 0.5) * d / 6
        m.span("wood", (-w / 2, h - 0.025, z - d / 12 + 0.008), (w / 2, h, z + d / 12 - 0.008), bevel=0.006, wear=0.8)
    return m


def bell():
    m = Mesh()
    m.lathe("wood_dark", [(0, 0), (0.05, 0), (0.05, 0.012), (0.044, 0.016)], seg=24)
    m.lathe("brass", [(0.043, 0.018), (0.043, 0.026), (0.036, 0.046), (0.018, 0.057), (0.006, 0.058), (0.006, 0.066), (0.01, 0.07), (0, 0.074)], seg=24)
    return m


def armchair(cloth="fabric_blanket"):
    m = Mesh()
    m.box(cloth, (0.62, 0.2, 0.62), (0, 0.36, -0.03), bevel=0.06, wear=0.0)
    m.box(cloth, (0.6, 0.62, 0.17), (0, 0.72, 0.3), euler(12), bevel=0.07, wear=0.0)
    for s in (-1, 1):
        m.box(cloth, (0.17, 0.4, 0.74), (s * 0.39, 0.42, 0.0), bevel=0.06, wear=0.0)
        m.box("wood", (0.13, 0.025, 0.42), (s * 0.39, 0.63, -0.12), bevel=0.01)
        for z in (-0.3, 0.32):
            m.rod("wood_dark", (s * 0.38, 0, z), (s * 0.36, 0.24, z), 0.025)
    m.box("leather", (0.2, 0.004, 0.24), (0.1, 0.462, -0.08), 20, bevel=0.001)
    return m


def stool(h=0.5, mat="wood"):
    m = Mesh()
    m.lathe(mat, [(0, h - 0.04), (0.16, h - 0.04), (0.175, h - 0.02), (0.165, h), (0, h - 0.006)], seg=24)
    for i in range(3):
        t = 2 * math.pi * i / 3
        m.rod("wood_dark", (math.sin(t) * 0.17, 0, math.cos(t) * 0.17), (math.sin(t) * 0.09, h - 0.03, math.cos(t) * 0.09), 0.015)
    return m


def standing_lamp():
    m = Mesh()
    m.lathe("brass", [(0, 0), (0.15, 0), (0.15, 0.02), (0.03, 0.04), (0.013, 0.06), (0.013, 1.61), (0, 1.61)], seg=20)
    return m


def mug_rack(cols=7, rows=6, dx=0.165, dy=0.2):
    """Board and hooks, one for each of the crew and one to spare. Back at z = 0, facing -Z, origin at its foot."""
    m = Mesh(); w, h = cols * dx + 0.08, rows * dy + 0.08
    m.span("wood_dark", (-w / 2, 0, -0.03), (w / 2, h, 0), bevel=0.01)
    for s in (-1, 1):   # the battens it is screwed to
        m.span("wood_dark", (s * w * 0.4 - 0.03, 0.05, -0.005), (s * w * 0.4 + 0.03, h - 0.05, 0.036), bevel=0.004)
    spots = []
    for r in range(rows):
        y = h - 0.1 - r * dy
        m.span("wood", (-w / 2, y + 0.035, -0.05), (w / 2, y + 0.06, -0.028), bevel=0.004)
        for c in range(cols):
            x = (c - (cols - 1) / 2) * dx
            m.tube("brass", [(x, y + 0.02, -0.03), (x, y + 0.015, -0.075), (x, y - 0.01, -0.085)], 0.0035, 6)
            spots.append((x, y))
    return m, spots


def rug(w, d, mats=("fabric_blanket", "fabric_white", "tarp")):
    m = Mesh()
    m.box(mats[0], (w, 0.012, d), (0, 0.006, 0), bevel=0.004, wear=0.0, grime=0.3)
    m.box(mats[1], (w - 0.24, 0.004, d - 0.24), (0, 0.013, 0), bevel=0.001, wear=0.0, grime=0.4)
    m.box(mats[2], (w - 0.34, 0.004, d - 0.34), (0, 0.0155, 0), bevel=0.001, wear=0.0, grime=0.3)
    for i in range(3):
        m.box(mats[0], (0.36, 0.004, 0.36), ((i - 1) * w * 0.27, 0.0185, 0), 45, bevel=0.001, wear=0.0)
    for s in (-1, 1):
        for i in range(int(d / 0.05)):
            z = -d / 2 + 0.025 + i * 0.05
            m.beam(mats[1], (s * w / 2, 0.005, z), (s * (w / 2 + 0.06), 0.003, z + RNG.uniform(-0.01, 0.01)), (0.012, 0.004), bevel=0.001)
    return m


def bunting(a, b, n=14, sag=0.28, mats=("paint_red", "paint_mustard", "paint_teal", "fabric_white")):
    """Pennants cut from old signal flags, and the string they are on."""
    m, rope = Mesh(), Mesh(); a, b = np.array(a, float), np.array(b, float)
    at = lambda t: a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0])
    rope.tube("rope", [at(t) for t in np.linspace(0, 1, 18)], 0.004, 5)
    along = (b - a) / np.linalg.norm(b - a); side = np.cross(along, (0, 1, 0))
    for i in range(n):
        p = at((i + 0.5) / n)
        v = [p - along * 0.075, p + along * 0.075, p - np.array([0, 0.19, 0]) + side * RNG.uniform(-0.03, 0.03)]
        m.add(mats[i % len(mats)], v * 2, [side] * 3 + [-side] * 3, [(0, 1, 2), (3, 5, 4)], wear=0.0, grime=0.2)
    return m, rope


def books(n, height=0.2, mats=("paint_red", "paint_green", "leather", "paint_blue", "paint_mustard", "cardboard")):
    """A row of books standing, from x = 0. Returns the mesh and its length."""
    m = Mesh(); x = 0.0
    for i in range(n):
        w, h, d = RNG.uniform(0.018, 0.045), height * RNG.uniform(0.8, 1.05), RNG.uniform(0.12, 0.15)
        tilt = euler(0, 0, RNG.uniform(-2, 2) if i < n - 2 else -9)
        m.box(str(RNG.choice(mats)), (w, h, d), (x + w / 2, h / 2, 0), tilt, bevel=0.002, wear=0.5)
        m.box("paper", (w * 0.75, h * 0.95, d * 0.96), (x + w / 2, h / 2, 0.005), tilt, bevel=0.0005)
        x += w + 0.002
    return m, x


def jar(mat="food", r=0.05, h=0.14):
    m = Mesh()
    m.lathe(mat, [(0, 0.004), (r * 0.9, 0.004), (r * 0.9, h * 0.75), (0, h * 0.75)], seg=16)
    m.lathe("glass", [(0, 0), (r, 0), (r, h * 0.85), (r * 0.8, h * 0.95)], seg=18)
    m.lathe("brass", [(r * 0.86, h * 0.92), (r * 0.86, h), (0, h)], seg=18)
    return m


def tape_deck():
    """Dobbs's console: a reel recorder in a grey case."""
    m = Mesh()
    m.box("paint_grey", (0.5, 0.2, 0.4), (0, 0.1, 0), bevel=0.015, grime=0.3)
    m.box("steel_dark", (0.46, 0.012, 0.36), (0, 0.203, 0), bevel=0.003)
    for s in (-1, 1):
        m.lathe("steel", [(0, 0.21), (0.085, 0.21), (0.085, 0.214), (0.03, 0.214), (0.03, 0.228), (0, 0.228)], (s * 0.11, 0, 0.05), seg=28)
        m.lathe("leather", [(0.03, 0.216), (0.066, 0.216), (0.066, 0.225), (0.03, 0.225)], (s * 0.11, 0, 0.05), seg=28)
    for i in range(5):
        m.box("plastic_beige", (0.04, 0.02, 0.03), (-0.12 + i * 0.06, 0.217, -0.12), bevel=0.003)
    return m


def face_down(m, x, y, z, mug_x, mug_z):
    """A place that nobody uses: the plate and the mug turned over, to keep the dust out."""
    m.lathe("ceramic", [(0.12, 0), (0.12, 0.004), (0.078, 0.022), (0.064, 0.022), (0.062, 0.018), (0, 0.018)], (x, y, z), seg=22, grime=0.45)
    m.lathe("ceramic", [(0.036, 0), (0.036, 0.081), (0.032, 0.085), (0, 0.083)], (mug_x, y, mug_z), seg=14, grime=0.45)
    a = x * 97 + z * 31; c, s = math.cos(a), math.sin(a)   # any way round
    m.tube("ceramic", [(mug_x + c * r, y + h, mug_z + s * r) for r, h in ((0.034, 0.02), (0.055, 0.026), (0.058, 0.05), (0.034, 0.064))], 0.005, 6)


def bedding():
    """A bed somebody makes every morning, for the top of two benches. Head at -Z, 1.96 long."""
    m = Mesh()
    m.box("linen", (0.62, 0.11, 1.96), (0, 0.055, 0), bevel=0.04, wear=0.0, grime=0.3)
    m.box("blanket_grey", (0.67, 0.13, 1.36), (0, 0.075, 0.28), bevel=0.045, wear=0.0, grime=0.2)
    m.box("linen", (0.675, 0.022, 0.2), (0, 0.142, -0.32), bevel=0.01, wear=0.0, grime=0.2)   # the sheet, turned down
    m.box("linen", (0.46, 0.1, 0.3), (0, 0.145, -0.76), euler(-8), bevel=0.045, wear=0.0, grime=0.15)
    for i in range(2):   # what is put on top when it gets colder
        m.box(("fabric_blanket", "wool")[i], (0.5, 0.045, 0.34), (0.01 * i, 0.162 + 0.045 * i, 0.72), 3 - 5 * i, bevel=0.018, wear=0.0)
    return m


def sock(m, mat, peg, turn=0.0, long=0.22):
    """Hung by its toe or not at all: peg is where the line is."""
    x, y, z = peg; r = euler(0, turn)
    m.box("wood", (0.022, 0.05, 0.012), (x, y + 0.004, z), r, bevel=0.003)
    m.box(mat, (0.014, long, 0.085), (x, y - long / 2, z), r, bevel=0.006, wear=0.0, grime=0.3)
    m.box(mat, (0.014, 0.08, 0.16), (x, y - long - 0.02, z + 0.037), r, bevel=0.006, wear=0.0, grime=0.4)


def bucket():
    m = Mesh()
    m.lathe("steel_galv", [(0, 0.012), (0.105, 0.012), (0.105, 0), (0.112, 0), (0.148, 0.27), (0.155, 0.275), (0.148, 0.282), (0.142, 0.275), (0.108, 0.018), (0, 0.018)], seg=26, grime=0.4)
    m.lathe("glass_dark", [(0.128, 0.165), (0, 0.165)], seg=26)
    m.tube("steel_dark", [(math.cos(t) * 0.152, 0.262 - 0.03 * math.sin(t), 0.02 + math.sin(t) * 0.145) for t in np.linspace(0, math.pi, 12)], 0.004, 6)   # the handle, down
    return m


def mending():
    """A shirt on the seat of an armchair, its patch half sewn on, the needle left in."""
    m = Mesh()
    m.box("fabric_white", (0.36, 0.024, 0.28), (0, 0.012, -0.08), 8, bevel=0.01, wear=0.0, grime=0.2); m.box("fabric_white", (0.12, 0.02, 0.3), (0.19, 0.018, -0.12), 34, bevel=0.009, wear=0.0, grime=0.2)
    m.box("paint_mustard", (0.1, 0.004, 0.09), (-0.05, 0.026, -0.1), 14, bevel=0.001, wear=0.0)
    for i in range(6):
        m.box("rubber", (0.008, 0.002, 0.002), (-0.095 + 0.017 * i, 0.029, -0.055 - 0.004 * i), 90, bevel=0.0005)
    m.tube("rubber", [(-0.01, 0.028, -0.075), (0.04, 0.034, -0.05), (0.08, 0.03, -0.09)], 0.0008, 4); m.rod("steel", (0.08, 0.03, -0.09), (0.12, 0.036, -0.1), 0.001, seg=5)
    return m


def stuffed_vent(w=0.66, h=0.42):
    """An air vent with blankets pushed into it and boards nailed across. Back at z = 0, facing -Z."""
    m = Mesh()
    m.span("rubber", (-w / 2, -h / 2, -0.012), (w / 2, h / 2, 0), bevel=0.001)
    for lo, hi in (((-w / 2 - 0.04, h / 2 - 0.02, -0.04), (w / 2 + 0.04, h / 2 + 0.03, 0)), ((-w / 2 - 0.04, -h / 2 - 0.03, -0.04), (w / 2 + 0.04, -h / 2 + 0.02, 0)), ((-w / 2 - 0.04, -h / 2, -0.04), (-w / 2 + 0.01, h / 2, 0)), ((w / 2 - 0.01, -h / 2, -0.04), (w / 2 + 0.04, h / 2, 0))):
        m.span("steel_dark", lo, hi, bevel=0.005, grime=0.5)
    for i, (x, y, r) in enumerate(((-0.2, 0.08, 0.17), (0.03, -0.05, 0.2), (0.21, 0.07, 0.17), (-0.19, -0.1, 0.16), (0.2, -0.1, 0.16), (0.02, 0.12, 0.15), (-0.03, -0.14, 0.14))):
        m.rock(("blanket_grey", "fabric_blanket", "linen")[i % 3], r, (x, y, -0.015), seed=i + 21, detail=3, rough=0.3, squash=(1, 0.7, 0.4), facet=0.0, grime=0.5)
    for y, turn, long in ((0.13, 4, 0.86), (-0.01, -7, 0.9), (-0.14, 3, 0.84)):
        m.box("wood", (long, 0.085, 0.02), (0, y, -0.066), euler(0, 0, turn), bevel=0.004, grime=0.4)
        for s in (-1, 1):
            for k in (-0.018, 0.02):
                a = math.radians(turn); p = (s * (long / 2 - 0.05) * math.cos(a), y + k + s * (long / 2 - 0.05) * math.sin(a))
                m.rod("steel", (p[0], p[1], -0.074), (p[0], p[1], -0.081), 0.005, seg=6)
    return m
