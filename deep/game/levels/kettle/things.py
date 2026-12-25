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
        m.tube("brass", [(x, 1.16, 0.25), (x, 1.16, 0.1), (x, 1.1, 0.06)], 0.013, 8); m.box("brass", (0.07, 0.012, 0.012), (x, 1.2, 0.16), bevel=0.003); m.rod("brass", (x, 1.16, 0.16), (x, 1.2, 0.16), 0.007)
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
    m.box("paint_red", (0.09, 0.012, 0.014), (-0.28, 1.15, -0.57))
    return m


def box_desk():
    """Mr Lamb's desk: filing boxes, a door laid across them, squared to the millimetre."""
    m = Mesh()
    for x in (-0.68, 0.68):
        for k, y in enumerate((0.0, 0.245, 0.49)):
            for z in (-0.17, 0.19):
                m.box("cardboard", (0.4, 0.235, 0.33), (x, y + 0.12, z), bevel=0.006, grime=0.2, wear=0.4)
                m.box("paper", (0.14, 0.07, 0.004), (x, y + 0.14, z - 0.167), bevel=0.001)
    m.span("wood", (-0.98, 0.735, -0.4), (0.98, 0.775, 0.4), bevel=0.008)
    m.box("tile_green", (0.86, 0.004, 0.5), (0, 0.777, 0.05), bevel=0.001)
    return m


def bell():
    m = Mesh()
    m.lathe("wood_dark", [(0, 0), (0.05, 0), (0.05, 0.012), (0.044, 0.016)], seg=24)
    m.lathe("brass", [(0.043, 0.018), (0.043, 0.026), (0.036, 0.046), (0.018, 0.057), (0.006, 0.058), (0.006, 0.066), (0.01, 0.07), (0, 0.074)], seg=24)
    return m


def chart_table():
    m = Mesh()
    m.box("wood", (1.7, 0.035, 0.95), (0, 0.9, 0.03), euler(-9), bevel=0.008)
    m.span("wood_dark", (-0.85, 0.79, -0.5), (0.85, 0.825, -0.44), bevel=0.006)
    for x in (-0.74, 0.74):
        m.beam("wood_dark", (x, 0, -0.36), (x, 0.87, 0.36), (0.06, 0.05)); m.beam("wood_dark", (x, 0, 0.36), (x, 0.83, -0.36), (0.06, 0.05))
    m.rod("wood_dark", (-0.74, 0.43, 0), (0.74, 0.43, 0), 0.02)
    m.box("paper", (1.15, 0.003, 0.72), (-0.1, 0.921, 0.03), euler(-9, 2), bevel=0.0005)
    m.box("paper", (0.5, 0.003, 0.36), (0.45, 0.935, -0.02), euler(-9, -14), bevel=0.0005)
    for i in range(4):
        m.rod("paper", (-0.7 + i * 0.09, 0.03, 0.28), (-0.68 + i * 0.09, 0.78, 0.33), 0.03)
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
    m.lathe("brass", [(0, 0), (0.15, 0), (0.15, 0.02), (0.03, 0.04), (0.013, 0.06), (0.013, 1.42), (0, 1.42)], seg=20)
    return m


def mug_rack(cols=7, rows=6, dx=0.165, dy=0.2):
    """Board and hooks, one for each of the crew and one to spare. Back at z = 0, facing -Z, origin at its foot."""
    m = Mesh(); w, h = cols * dx + 0.08, rows * dy + 0.08
    m.span("wood_dark", (-w / 2, 0, -0.03), (w / 2, h, 0), bevel=0.01)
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
    """Pennants cut from old signal flags, on a string."""
    m = Mesh(); a, b = np.array(a, float), np.array(b, float)
    at = lambda t: a + (b - a) * t - np.array([0, sag * 4 * t * (1 - t), 0])
    m.tube("rope", [at(t) for t in np.linspace(0, 1, 18)], 0.004, 5)
    along = (b - a) / np.linalg.norm(b - a); side = np.cross(along, (0, 1, 0))
    for i in range(n):
        p = at((i + 0.5) / n)
        v = [p - along * 0.075, p + along * 0.075, p - np.array([0, 0.19, 0]) + side * RNG.uniform(-0.03, 0.03)]
        m.add(mats[i % len(mats)], v * 2, [side] * 3 + [-side] * 3, [(0, 1, 2), (3, 5, 4)], wear=0.0, grime=0.2)
    return m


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
