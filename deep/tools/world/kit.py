"""Station kit and props, built from solids. Walls: origin at the foot of the 4 m segment on the grid line, face
towards -Z, 0.25 m deep. Floors: tile centre, top at 0. Ceilings: tile centre, underside at 0. Props: at the feet.

`name@theme` swaps paint. Add a piece with @kit(); collide is "box", "hull", "mesh", None or a list of (lo, hi) boxes.
"""
import math

import numpy as np

import field
from solids import Mesh, euler, fillet, smooth_path, yaw_matrix

PIECES = {}
THEMES = {
    "green": {"paint_blue": "paint_green", "paint_upper": "paint_mint", "paint_lower": "paint_green"},
    "mustard": {"paint_upper": "paint_cream", "paint_lower": "paint_mustard"},
    "teal": {"paint_upper": "paint_cream", "paint_lower": "paint_teal"},
    "red": {"paint_blue": "paint_red", "paint_upper": "paint_grey", "paint_lower": "paint_red"},
    "orange": {"paint_blue": "paint_orange", "paint_upper": "paint_grey", "paint_lower": "paint_orange"},
    "raw": {"paint_upper": "steel", "paint_lower": "steel_dark"},
    "white": {"paint_upper": "tile_white", "paint_lower": "tile_green"},
}


def kit(name=None, collide="box", far=0.0, solid_light=True):
    def wrap(f):
        PIECES[name or f.__name__] = (f, collide, far)
        return f
    return wrap


def build(name):
    base, _, theme = name.partition("@")
    f, collide, far = PIECES[base]
    m = f()
    if theme:
        out = Mesh(); out.merge(m, swap=THEMES[theme]); m = out
    return m, collide, far


def rivets(m, pts, r=0.022, mat="steel_dark", axis="z"):
    rot = {"z": euler(x=-90), "y": None, "x": euler(z=90)}[axis]
    for p in pts:
        m.lathe(mat, [(r, 0), (r * 0.8, r * 0.55), (0, r * 0.75)], p, rot, 6, wear=0.8)


def bolts(m, r, n, y=0.0, size=0.025, mat="steel", start=0):
    for i in range(n):
        a = 2 * math.pi * (i + start) / n
        m.cyl(mat, size, size, (r * math.cos(a), y, r * math.sin(a)), seg=6, bevel=0.004)


# ---- Walls ---------------------------------------------------------------------------------
WALL = [((-2, 0, -0.25), (2, 4, 0.0))]


def wall_frame(m, x0=-2.0, x1=2.0, kick=True, head=True):
    for x in (x0, x1):
        s = 1 if x == x0 else -1
        m.span("steel_dark", (min(x, x + s * 0.11), 0, -0.25), (max(x, x + s * 0.11), 4, 0), bevel=0.02)
        rivets(m, [(x + s * 0.055, y, -0.25) for y in np.arange(0.5, 3.9, 0.5)])
    if kick:
        m.span("rubber", (x0 + 0.1, 0, -0.2), (x1 - 0.1, 0.22, 0))
    if head:
        m.span("steel_dark", (x0 + 0.1, 3.62, -0.23), (x1 - 0.1, 4, 0), bevel=0.02)


def panels(m, x0, x1, y0, y1, mat, n=2, z=-0.14, gap=0.03, depth=0.14):
    w = (x1 - x0) / n
    for i in range(n):
        m.span(mat, (x0 + i * w + gap / 2, y0 + gap / 2, z), (x0 + (i + 1) * w - gap / 2, y1 - gap / 2, z + depth), bevel=0.018, grime=0.1)


def backing(m, x0=-2.0, x1=2.0, y0=0.0, y1=4.0):
    m.span("steel_dark", (x0, y0, -0.1), (x1, y1, 0), bevel=0.002, wear=0)


@kit(collide=WALL)
def wall_panel():
    m = Mesh(); backing(m); wall_frame(m)
    panels(m, -1.89, 1.89, 0.22, 1.32, "paint_lower", 2, -0.17)
    m.span("steel", (-1.89, 1.32, -0.21), (1.89, 1.42, 0), bevel=0.02)
    panels(m, -1.89, 1.89, 1.42, 3.62, "paint_upper", 3)
    return m


@kit(collide=WALL)
def wall_pipe():
    m = wall_panel()
    for y, r, mat in ((2.95, 0.11, "paint_red"), (3.25, 0.07, "steel"), (2.68, 0.06, "copper")):
        m.rod(mat, (-2, y, -0.3 - r), (2, y, -0.3 - r), r, 12, wear=0.5)
        for x in (-1.3, 1.3):
            m.box("steel_dark", (0.06, r * 2 + 0.08, r * 2 + 0.12), (x, y, -0.27 - r))
    m.lathe("steel_dark", [(0.12, -0.1), (0.17, -0.1), (0.17, 0.1), (0.12, 0.1)], (0.4, 2.95, -0.41), euler(z=90), 12)
    return m


@kit(collide=WALL)
def wall_cable():
    m = wall_panel()
    for y in (3.35, 3.05):
        m.span("steel", (-2, y, -0.52), (2, y + 0.03, -0.2)); m.span("steel", (-2, y, -0.54), (2, y + 0.09, -0.51))
        for i in range(5):
            z = -0.25 - i * 0.055
            x = np.linspace(-2, 2, 9)
            m.tube(["rubber", "cable_red", "rubber", "cable_yellow", "rubber"][i], np.stack([x, y + 0.055 + 0.012 * np.sin(x * 3 + i) * (abs(x) < 1.9), np.full(9, z)], 1), 0.024, 6, cap=False)
    m.box("paint_grey", (0.6, 0.8, 0.2), (0.9, 1.95, -0.24)); m.box("steel_dark", (0.05, 0.14, 0.05), (0.66, 1.95, -0.36))
    m.tube("rubber", fillet([(0.8, 2.3, -0.24), (0.8, 3.1, -0.24)]), 0.03, 6)
    return m


@kit(collide=WALL)
def wall_vent():
    m = wall_panel()
    m.span("steel_dark", (-0.75, 2.0, -0.2), (0.75, 3.1, -0.1), bevel=0.01)
    for y in np.arange(2.1, 3.05, 0.1):
        m.box("steel", (1.36, 0.02, 0.1), (0, y, -0.21), euler(x=35), bevel=0.004)
    m.span("steel", (-0.8, 1.94, -0.25), (0.8, 2.02, -0.1)); m.span("steel", (-0.8, 3.08, -0.25), (0.8, 3.16, -0.1))
    m.span("steel", (-0.82, 1.94, -0.25), (-0.72, 3.16, -0.1)); m.span("steel", (0.72, 1.94, -0.25), (0.82, 3.16, -0.1))
    return m


@kit(collide=WALL)
def wall_concrete():
    m = Mesh()
    m.span("concrete", (-2, 0, -0.2), (2, 4, 0), bevel=0.03, grime=0.25)
    for x in (-2, 2):
        m.span("concrete", (max(-2, x - 0.22), 0, -0.3), (min(2, x + 0.22), 4, 0), bevel=0.04, grime=0.2)
    m.span("concrete", (-2, 0, -0.27), (2, 0.35, 0), bevel=0.04, grime=0.5)
    m.span("paint_stripe", (-1.78, 1.25, -0.206), (1.78, 1.45, -0.19), bevel=0.001, wear=0.3)
    return m


@kit(collide=WALL)
def wall_corrugated():
    m = Mesh(); backing(m)
    wall_frame(m, kick=False)
    x = np.linspace(-1.89, 1.89, 43)
    z = -0.14 - 0.035 * np.sign(np.sin(np.arange(43) * math.pi / 2 + 0.1))
    for a in range(42):
        p, q = (x[a], z[a]), (x[a + 1], z[a + 1])
        n = np.array([q[1] - p[1], 0, -(q[0] - p[0])]); n /= np.linalg.norm(n)
        n = np.array([-n[0], 0, n[2]]) if n[2] > 0 else n
        m.add("paint_upper", [(p[0], 0.3, p[1]), (q[0], 0.3, q[1]), (q[0], 3.62, q[1]), (p[0], 3.62, p[1])], [n] * 4, [(0, 2, 1), (0, 3, 2)], wear=0.05, grime=0.1)
    m.span("concrete", (-1.95, 0, -0.24), (1.95, 0.32, 0), bevel=0.03, grime=0.4)
    m.span("steel", (-1.89, 1.8, -0.22), (1.89, 1.92, -0.1))
    return m


@kit(collide=WALL)
def wall_tile():
    m = Mesh(); backing(m)
    m.span("tile_white", (-2, 0.15, -0.14), (2, 2.6, 0), bevel=0.005, wear=0)
    m.span("tile_green", (-2, 2.6, -0.15), (2, 2.75, 0), bevel=0.005, wear=0)
    m.span("tile_green", (-2, 0, -0.16), (2, 0.15, 0), bevel=0.01, wear=0)
    m.span("paint_upper", (-2, 2.75, -0.13), (2, 4, 0), bevel=0.005, grime=0.4, wear=0.2)
    return m


@kit(collide=WALL)
def wall_upper():
    m = Mesh(); backing(m); wall_frame(m, kick=False)
    panels(m, -1.89, 1.89, 0.02, 1.8, "paint_upper", 2); panels(m, -1.89, 1.89, 1.8, 3.62, "paint_upper", 2)
    return m


@kit(collide=WALL)
def wall_rib():
    """Tall hall wall with a heavy buttress."""
    m = Mesh(); backing(m); wall_frame(m, kick=False)
    panels(m, -1.89, 1.89, 0.02, 3.62, "paint_upper", 1, -0.12)
    m.span("steel_dark", (-0.2, 0, -0.55), (0.2, 4, -0.48), bevel=0.012); m.span("steel_dark", (-0.03, 0, -0.5), (0.03, 4, -0.1)); m.span("steel_dark", (-0.2, 0, -0.17), (0.2, 4, -0.1))
    return m


def door_colliders(w, h):
    return [((-2, 0, -0.25), (-w, 4, 0)), ((w, 0, -0.25), (2, 4, 0)), ((-w, h, -0.25), (w, 4, 0))]


def wall_opening(w, h, mats=("paint_lower", "paint_upper"), hazard=True):
    m = Mesh()
    for s in (-1, 1):
        lo, hi = sorted((s * w, s * 2.0))
        m.span("steel_dark", (lo, 0, -0.1), (hi, 4, 0), wear=0)
        ilo, ihi = sorted((s * (w + 0.16), s * 1.89))
        if ihi - ilo > 0.15:
            panels(m, ilo, ihi, 0.22, 1.32, mats[0], 1, -0.17); m.span("steel", (ilo, 1.32, -0.21), (ihi, 1.42, 0))
            panels(m, ilo, ihi, 1.42, 3.62, mats[1], 1)
            m.span("rubber", (ilo, 0, -0.2), (ihi, 0.22, 0))
        ed = sorted((s * 1.89, s * 2.0)); m.span("steel_dark", (ed[0], 0, -0.25), (ed[1], 4, 0), bevel=0.02)
        ja = sorted((s * w, s * (w + 0.18)))
        m.span("paint_orange" if hazard else "steel_dark", (ja[0], 0, -0.34), (ja[1], h + 0.18, 0), bevel=0.03)
        rivets(m, [(s * (w + 0.09), y, -0.34) for y in np.arange(0.3, h, 0.4)], 0.028)
    m.span("steel_dark", (-w, h, -0.1), (w, 4, 0), wear=0)
    m.span("paint_orange" if hazard else "steel_dark", (-w - 0.18, h, -0.34), (w + 0.18, h + 0.2, 0), bevel=0.03)
    if h < 3.4:
        panels(m, -w - 0.05, w + 0.05, h + 0.2, 3.62, mats[1], 2)
    m.span("steel_dark", (-1.9, 3.62, -0.23), (1.9, 4, 0), bevel=0.02)
    return m


@kit(collide=door_colliders(1.2, 2.8))
def wall_door():
    m = wall_opening(1.2, 2.8)
    m.box("lamp_off", (0.5, 0.14, 0.08), (0, 3.2, -0.2))
    m.span("steel", (-1.2, -0.01, -0.33), (1.2, 0.012, 0), bevel=0.004)
    return m


@kit(collide=door_colliders(1.6, 3.2))
def wall_open():
    return wall_opening(1.6, 3.2, hazard=False)


@kit(collide=[((-2, 0, -0.25), (2, 0.9, 0)), ((-2, 3.1, -0.25), (2, 4, 0)), ((-2, 0.9, -0.25), (-1.6, 3.1, 0)), ((1.6, 0.9, -0.25), (2, 3.1, 0)), ((-1.6, 0.9, -0.1), (1.6, 3.1, -0.06))])
def wall_window():
    m = Mesh()
    m.span("steel_dark", (-2, 0, -0.1), (2, 0.9, 0), wear=0); m.span("steel_dark", (-2, 3.1, -0.1), (2, 4, 0), wear=0)
    panels(m, -1.89, 1.89, 0.22, 0.8, "paint_lower", 2, -0.17); m.span("rubber", (-1.9, 0, -0.2), (1.9, 0.22, 0))
    m.span("steel", (-2, 0.8, -0.32), (2, 0.92, 0), bevel=0.02); m.span("steel_dark", (-2, 3.08, -0.3), (2, 3.25, 0), bevel=0.02)
    panels(m, -1.89, 1.89, 3.25, 3.62, "paint_upper", 2); m.span("steel_dark", (-1.9, 3.62, -0.23), (1.9, 4, 0), bevel=0.02)
    for x in (-2, -0.62, 0.62, 2):
        a, b = max(-2, x - 0.07), min(2, x + 0.07)
        if abs(x) == 2:
            a, b = (-2, -1.6) if x < 0 else (1.6, 2)
        m.span("steel_dark", (a, 0.9 if abs(x) < 2 else 0, -0.27), (b, 3.1 if abs(x) < 2 else 4, 0), bevel=0.025)
    m.span("glass", (-1.6, 0.92, -0.09), (1.6, 3.08, -0.07), bevel=0.001, wear=0)
    return m


@kit(collide=[((-2, 0, -0.25), (-1.45, 4, 0)), ((1.45, 0, -0.25), (2, 4, 0)), ((-1.45, 2.9, -0.25), (1.45, 4, 0))])
def wall_broken():
    """Panels torn away round a hole; put rock or a passage behind it."""
    m = Mesh(); rng = np.random.default_rng(4)
    for s in (-1, 1):
        lo, hi = sorted((s * 1.55, s * 2.0)); m.span("steel_dark", (lo, 0, -0.18), (hi, 4, 0), bevel=0.02)
        for y in (0.1, 0.95, 1.8, 2.5):
            w = rng.uniform(0.3, 0.55)
            m.box("paint_upper" if y > 1 else "paint_lower", (w, 0.78, 0.05), (s * (1.62 - w * 0.2), y + 0.4, -0.24 - rng.uniform(0, 0.12)), euler(x=rng.uniform(-9, 9), y=s * rng.uniform(15, 50), z=rng.uniform(-14, 14)))
    m.span("steel_dark", (-2, 3.0, -0.16), (2, 4, 0), bevel=0.02)
    for x in np.linspace(-1.3, 1.3, 5):
        l = rng.uniform(0.3, 0.8)
        m.box("paint_upper", (0.55, l, 0.05), (x, 3.1 - l * 0.25, -0.2 - rng.uniform(0, 0.15)), euler(x=rng.uniform(-40, 10), z=rng.uniform(-10, 10)))
    for i in range(7):
        x = rng.uniform(-1.4, 1.4); a = (x, 3.1, -0.05)
        m.tube(["rubber", "cable_red", "cable_yellow"][i % 3], smooth_path([a, (x + rng.uniform(-.2, .2), 2.6, -0.25), (x + rng.uniform(-.4, .4), 3.0 - rng.uniform(0.6, 1.4), -0.15)], 0.15), 0.018, 6)
    return m


@kit(collide=None)
def corner():
    m = Mesh(); m.span("steel_dark", (-0.3, 0, -0.3), (0.0, 4, 0.0), bevel=0.05); m.span("steel", (-0.36, 0, -0.36), (0, 0.28, 0), bevel=0.03); m.span("steel", (-0.36, 3.75, -0.36), (0, 4, 0), bevel=0.03)
    return m


# ---- Floors and ceilings -------------------------------------------------------------------
def tiles(mat, n, gap=0.012, thick=0.08, grime=0.1, jitter=0.0, seed=1):
    m = Mesh(); s = 4 / n; rng = np.random.default_rng(seed)
    m.span("steel_dark", (-2, -0.2, -2), (2, -thick, 2), bevel=0.001, wear=0)
    for i in range(n):
        for k in range(n):
            mm = mat[(i + k) % len(mat)] if isinstance(mat, (list, tuple)) else mat
            y = -rng.uniform(0, jitter)
            m.span(mm, (-2 + i * s + gap / 2, -thick + y, -2 + k * s + gap / 2), (-2 + (i + 1) * s - gap / 2, y, -2 + (k + 1) * s - gap / 2), bevel=0.008, grime=grime + rng.uniform(0, 0.12))
    return m


@kit(collide=None)
def floor_plate():
    m = tiles("floor_plate", 2)
    for x in (-1.9, -0.1, 0.1, 1.9):
        for z in (-1.9, -0.1, 0.1, 1.9):
            m.cyl("steel", 0.025, 0.006, (x, 0, z), seg=6, bevel=0.002)
    return m


@kit(collide=None)
def floor_tile():
    return tiles(["lino_cream", "lino_dark"], 4, 0.004, grime=0.12)


@kit(collide=None)
def floor_lino():
    return tiles("lino_green", 2, 0.004, grime=0.15)


@kit(collide=None)
def floor_white():
    return tiles("tile_white", 2, 0.002, grime=0.35)


@kit(collide=None)
def floor_concrete():
    return tiles("concrete", 1, 0.01, grime=0.25)


@kit(collide=None)
def floor_grate():
    m = Mesh()
    for a in (-1.96, 0, 1.96):
        m.span("steel_dark", (a - 0.05, -0.14, -2), (a + 0.05, -0.002, 2)); m.span("steel_dark", (-2, -0.14, a - 0.05), (2, -0.003, a + 0.05))
    m.quad("grate", 4, 4, (0, -0.01, 0), euler(x=-90), uv=(0, 0, 16, 16)); m.quad("grate", 4, 4, (0, -0.045, 0), euler(x=90), uv=(0, 0, 16, 16))
    return m


@kit(collide=None)
def ceil_panel():
    m = Mesh(); m.span("steel_dark", (-2, 0.1, -2), (2, 0.25, 2), wear=0)
    for i in range(2):
        for k in range(2):
            m.span("paint_upper", (-1.95 + i * 2, 0.02, -1.95 + k * 2), (-0.05 + i * 2, 0.12, -0.05 + k * 2), bevel=0.02, grime=0.35)
    m.span("steel_dark", (-2, -0.12, -0.08), (2, 0.1, 0.08), bevel=0.015); m.span("steel_dark", (-2, -0.1, -2), (-1.9, 0.1, 2)); m.span("steel_dark", (1.9, -0.1, -2), (2, 0.1, 2))
    return m


@kit(collide=None)
def ceil_beam():
    m = Mesh(); m.span("concrete", (-2, 0.05, -2), (2, 0.25, 2), wear=0, grime=0.4)
    for z in (-1.3, 1.3):
        m.span("steel_dark", (-2, -0.34, z - 0.14), (2, -0.3, z + 0.14)); m.span("steel_dark", (-2, -0.3, z - 0.02), (2, 0.05, z + 0.02)); m.span("steel_dark", (-2, 0.0, z - 0.14), (2, 0.05, z + 0.14))
    return m


@kit(collide=None)
def ceil_pipe():
    m = ceil_beam()
    for x, r, mat in ((-1.2, 0.16, "paint_red"), (-0.75, 0.09, "steel"), (-0.45, 0.09, "steel"), (0.9, 0.24, "steel_galv")):
        m.rod(mat, (x, -0.38 - r, -2), (x, -0.38 - r, 2), r, 14, wear=0.3, grime=0.3); m.box("steel_dark", (r * 2 + 0.1, 0.04, 0.06), (x, -0.4 - 2 * r, 0.4)); m.lathe("steel_dark", [(r, -0.05), (r + 0.05, -0.05), (r + 0.05, 0.05), (r, 0.05)], (x, -0.38 - r, 1.3), euler(x=90), 14)
    return m


@kit(collide=None)
def ceil_broken():
    m = Mesh(); rng = np.random.default_rng(8)
    m.span("steel_dark", (-2, -0.12, -0.08), (2, 0.1, 0.08), bevel=0.015); m.span("steel_dark", (-2, -0.1, -2), (-1.9, 0.1, 2)); m.span("steel_dark", (1.9, -0.1, -2), (2, 0.1, 2))
    m.box("paint_upper", (1.9, 0.08, 1.9), (-0.9, -0.5, 1.0), euler(x=28, z=12), grime=0.4); m.box("paint_upper", (1.9, 0.08, 1.9), (1.0, 0.05, -1.0), euler(x=-3), grime=0.4)
    for i in range(9):
        x, z = rng.uniform(-1.7, 1.7, 2); d = rng.uniform(0.5, 1.7)
        m.tube(["rubber", "cable_red", "rubber", "cable_yellow"][i % 4], smooth_path([(x, 0.2, z), (x + rng.uniform(-.3, .3), -d * 0.6, z + rng.uniform(-.3, .3)), (x + rng.uniform(-.3, .3), -d, z)], 0.2), 0.02, 6)
    return m


@kit(collide="box")
def door_leaf():
    m = Mesh()
    m.span("paint_lower", (-1.22, 0, -0.07), (1.22, 2.82, 0.07), bevel=0.02, wear=0.8, grime=0.1)
    for z in (-0.09, 0.09):
        for y0, y1 in ((0.15, 1.0), (1.85, 2.65)):
            m.span("steel", (-1.05, y0, min(z, 0)), (1.05, y1, max(z, 0)), bevel=0.02, grime=0.1)
        m.span("paint_stripe", (-1.15, 1.08, min(z, 0)), (1.15, 1.3, max(z, 0)), bevel=0.005, wear=0.3)
        m.span("glass_dark", (-0.35, 1.42, min(z, 0)), (0.35, 1.76, max(z, 0)), bevel=0.01, wear=0)
        m.span("steel_dark", (0.8, 1.35, min(z * 1.5, 0)), (0.9, 1.75, max(z * 1.5, 0)))
    return m


@kit(collide="box")
def blast_door():
    m = Mesh(); m.span("steel_dark", (-1.25, 0, -0.14), (1.25, 2.85, 0.14), bevel=0.03)
    for z in (-0.17, 0.17):
        m.span("paint_orange", (-1.1, 0.12, min(0, z)), (1.1, 2.7, max(0, z)), bevel=0.05, wear=1)
        m.lathe("steel", [(0.28, -0.02), (0.36, -0.02), (0.36, 0.03), (0.28, 0.03)], (0, 1.4, z * 1.35), euler(x=90), 24)
        for a in range(0, 180, 60):
            m.box("steel", (0.62, 0.05, 0.03), (0, 1.4, z * 1.35), euler(z=a))
        for y in (0.4, 1.4, 2.4):
            for s in (-1, 1):
                m.box("steel", (0.35, 0.12, 0.08), (s * 0.95, y, z * 1.15))
    return m


# ---- Industrial ----------------------------------------------------------------------------
@kit(collide="mesh", far=60)
def railing():
    """4 m along x."""
    m = Mesh()
    for x in (-1.97, -0.66, 0.66, 1.97):
        m.rod("steel_dark", (x, 0, 0), (x, 1.05, 0), 0.025, 8)
    for y in (0.55, 1.05):
        m.rod("paint_yellow", (-2, y, 0), (2, y, 0), 0.028, 8, wear=0.8)
    m.span("steel_dark", (-2, 0, -0.01), (2, 0.12, 0.01))
    return m


@kit(collide="hull")
def pump():
    """Station pump: 3 m wide, 4.4 m tall casing with motor and flywheel."""
    m = Mesh()
    m.span("concrete", (-1.7, 0, -2.2), (1.7, 0.45, 2.2), bevel=0.05, grime=0.4)
    m.lathe("paint_red", [(0.5, 0.45), (1.15, 0.45), (1.2, 0.6), (1.2, 0.75), (1.05, 0.85), (1.05, 2.0), (1.2, 2.1), (1.2, 2.25), (0.95, 2.45), (0.6, 2.75), (0.45, 2.8), (0.45, 3.1), (0.65, 3.1), (0.65, 3.25)], (0, 0, 0.6), seg=32)
    m.lathe("steel_dark", [(0.62, 3.25), (0.62, 4.1), (0.5, 4.3), (0, 4.38)], (0, 0, 0.6), seg=28)
    for i in range(14):
        a = i * 2 * math.pi / 14
        m.box("steel_dark", (0.05, 0.8, 0.12), (0.66 * math.sin(a), 3.7, 0.6 + 0.66 * math.cos(a)), yaw_matrix(math.degrees(a)))
    for k, y in ((1.13, 0.75), (1.13, 2.25)):
        for i in range(16):
            a = i * 2 * math.pi / 16; m.cyl("steel", 0.035, 0.06, (k * math.cos(a), y, 0.6 + k * math.sin(a)), seg=6)
    m.lathe("paint_red", [(0.3, 0), (0.55, 0), (0.55, 0.12), (0.42, 0.16), (0.42, 0.9), (0.55, 0.95), (0.55, 1.07), (0.3, 1.07)], (0, 1.35, -0.4), euler(x=-90), 24)
    m.tube("paint_red", fillet([(0, 1.35, -1.4), (0, 1.35, -1.85), (0, 5.5, -1.85)], 0.6, 8), 0.42, 20)
    m.lathe("steel_dark", [(0.42, 0), (0.58, 0), (0.58, 0.14), (0.42, 0.14)], (0, 2.6, -1.85), seg=24); m.lathe("steel_dark", [(0.42, 0), (0.58, 0), (0.58, 0.14), (0.42, 0.14)], (0, 4.4, -1.85), seg=24)
    ring = [(0.55 * math.cos(t), 2.2 + 0.55 * math.sin(t), 1.95) for t in np.linspace(0, 2 * math.pi, 24, endpoint=False)]
    m.tube("steel", ring, 0.045, 8, closed=True, wear=0.4)
    for a in range(0, 180, 45):
        m.box("steel", (1.08, 0.05, 0.03), (0, 2.2, 1.95), euler(z=a))
    m.rod("steel", (0, 2.2, 1.5), (0, 2.2, 2.0), 0.07)
    m.box("paint_grey", (0.7, 0.9, 0.3), (1.25, 1.6, 1.3), 40); m.lathe("glass_dark", [(0.13, 0), (0.13, 0.02), (0, 0.02)], (1.35, 1.85, 1.46), euler(x=90) , 16)
    return m


@kit(collide="box")
def generator():
    m = Mesh(); m.span("steel_dark", (-1.6, 0, -0.75), (1.6, 0.25, 0.75), bevel=0.04)
    m.span("paint_green", (-1.5, 0.25, -0.6), (0.55, 1.6, 0.6), bevel=0.08); m.lathe("steel_dark", [(0, 0), (0.6, 0), (0.6, 0.75), (0.4, 0.85), (0, 0.85)], (0.6, 0.92, 0), euler(z=-90), 24)
    for x in np.arange(-1.3, 0.4, 0.2):
        m.span("steel_dark", (x, 0.6, -0.64), (x + 0.1, 1.35, 0.64), bevel=0.01)
    m.tube("rust", fillet([(-1.1, 1.6, 0), (-1.1, 2.4, 0), (-1.1, 2.4, 0.9)], 0.2), 0.09, 12); m.box("paint_grey", (0.5, 0.5, 0.2), (0.1, 1.85, 0.3))
    return m


@kit(collide="box")
def breaker():
    """Power breaker cabinet facing -Z."""
    m = Mesh(); m.span("paint_grey", (-0.7, 0, -0.45), (0.7, 2.1, 0), bevel=0.03, grime=0.1); m.span("steel_dark", (-0.6, 0.9, -0.5), (0.6, 1.9, -0.4), bevel=0.02)
    for x in (-0.38, 0, 0.38):
        m.span("rubber", (x - 0.12, 1.0, -0.53), (x + 0.12, 1.45, -0.48)); m.box("lamp_off", (0.07, 0.07, 0.04), (x, 1.7, -0.52))
    m.span("paint_stripe", (-0.62, 0.6, -0.46), (0.62, 0.8, -0.44), bevel=0.002); m.span("steel_dark", (-0.6, 0.12, -0.47), (0.6, 0.5, -0.44))
    m.tube("rubber", fillet([(0, 2.05, -0.2), (0, 4, -0.2)]), 0.08, 10); m.tube("rubber", fillet([(0.3, 2.05, -0.2), (0.3, 4, -0.2)]), 0.05, 8)
    return m


@kit(collide=None)
def breaker_lever():
    m = Mesh(); m.box("paint_red", (0.62, 0.07, 0.07), (0, 0.32, -0.12)); m.box("steel", (0.05, 0.36, 0.05), (-0.27, 0.16, -0.08)); m.box("steel", (0.05, 0.36, 0.05), (0.27, 0.16, -0.08))
    return m


@kit(collide="box")
def console():
    m = Mesh(); m.prism("paint_grey", [(-0.45, 0), (0.45, 0), (0.45, 1.35), (0.2, 1.35), (-0.1, 0.95), (-0.45, 0.82)], 2.0, rot=-90)
    for i in range(9):
        m.cyl(["lamp_red", "lamp_off", "lamp_amber"][i % 3], 0.022, 0.02, (-0.8 + i * 0.2, 0.9, -0.28), euler(x=-20), 8)
    for i in range(5):
        m.box("steel_dark", (0.12, 0.05, 0.05), (-0.75 + i * 0.36, 0.93, -0.18), euler(x=-20))
    for x in (-0.6, 0.05, 0.65):
        m.box("rubber", (0.5, 0.3, 0.04), (x, 1.17, 0.03), euler(x=-52)); m.quad("screen", 0.42, 0.22, (x, 1.187, 0.005), euler(x=-52 + 90 - 90))
    return m


@kit(collide="box")
def crate_steel():
    m = Mesh(); m.span("paint_orange", (-0.58, 0.06, -0.58), (0.58, 1.1, 0.58), bevel=0.03, grime=0.2)
    for x in (-0.6, 0.6):
        for z in (-0.6, 0.6):
            m.box("steel_dark", (0.12, 1.16, 0.12), (x * 0.95, 0.58, z * 0.95), bevel=0.02)
    for y in (0.08, 1.08):
        for s in (-1, 1):
            m.box("steel_dark", (1.1, 0.12, 0.08), (0, y, s * 0.58)); m.box("steel_dark", (0.08, 0.12, 1.1), (s * 0.58, y, 0))
    return m


@kit(collide="box")
def crate_wood():
    m = Mesh(); m.span("steel_dark", (-0.44, 0.04, -0.44), (0.44, 0.86, 0.44), wear=0)
    for i in range(5):
        y = 0.02 + i * 0.178
        for s in (-1, 1):
            m.span("wood", (-0.5, y, s * 0.47 - 0.02), (0.5, y + 0.16, s * 0.47 + 0.02), bevel=0.008); m.span("wood", (s * 0.47 - 0.02, y, -0.5), (s * 0.47 + 0.02, y + 0.16, 0.5), bevel=0.008)
        m.span("wood", (-0.5 + i * 0.2, 0.86, -0.5), (-0.32 + i * 0.2, 0.9, 0.5), bevel=0.008)
    for x in (-0.44, 0.44):
        for z in (-0.5, 0.5):
            m.box("wood_dark", (0.1, 0.9, 0.05), (x, 0.45, z * 1.02))
    return m


@kit(collide="hull")
def barrel():
    m = Mesh()
    m.lathe("paint_blue", [(0, 0.03), (0.27, 0.03), (0.29, 0), (0.3, 0.02), (0.29, 0.28), (0.305, 0.3), (0.29, 0.32), (0.29, 0.58), (0.305, 0.6), (0.29, 0.62), (0.3, 0.88), (0.29, 0.9), (0.27, 0.87), (0, 0.87)], seg=20, grime=0.3); m.cyl("steel", 0.035, 0.03, (0.17, 0.87, 0), seg=8)
    return m


@kit(collide="hull")
def gas_bottle():
    m = Mesh(); m.lathe("paint_orange", [(0, 0), (0.12, 0), (0.12, 1.15), (0.08, 1.27), (0.04, 1.32), (0.04, 1.4)], seg=14, grime=0.2); m.cyl("brass", 0.035, 0.12, (0, 1.38, 0), seg=8); return m


@kit(collide="box")
def shelf():
    m = Mesh(); rng = np.random.default_rng(3)
    for x in (-0.95, 0.95):
        for z in (-0.25, 0.25):
            m.box("steel_dark", (0.05, 2.1, 0.05), (x, 1.05, z))
    for y in (0.15, 0.75, 1.35, 1.95):
        m.span("steel", (-0.97, y - 0.02, -0.28), (0.97, y + 0.015, 0.28), bevel=0.006)
        x = -0.85
        while x < 0.7 and y < 1.9:
            w, h = rng.uniform(0.14, 0.38), rng.uniform(0.12, 0.38)
            k = rng.random()
            if k < 0.6:
                m.box(["cardboard", "cardboard", "paint_grey", "paint_teal", "wood"][rng.integers(5)], (w, h, rng.uniform(0.25, 0.42)), (x + w / 2, y + h / 2 + 0.015, rng.uniform(-.04, .04)), rng.uniform(-9, 9))
            elif k < 0.85:
                m.cyl(["paint_red", "steel", "paint_mustard"][rng.integers(3)], w * 0.35, h, (x + w / 2, y + 0.015, 0), seg=12)
            x += w + rng.uniform(0.02, 0.18)
    return m


@kit(collide="box")
def workbench():
    m = Mesh(); m.span("wood_dark", (-1.1, 0.86, -0.42), (1.1, 0.95, 0.42), bevel=0.012); m.span("steel_dark", (-1.02, 0.12, -0.36), (-0.92, 0.86, 0.36)); m.span("steel_dark", (0.92, 0.12, -0.36), (1.02, 0.86, 0.36))
    m.span("paint_teal", (0.25, 0.3, -0.38), (0.92, 0.86, 0.36)); m.span("steel", (0.3, 0.6, -0.41), (0.87, 0.82, -0.37)); m.span("steel", (0.3, 0.34, -0.41), (0.87, 0.56, -0.37)); m.span("steel_dark", (-1.0, 0.2, -0.36), (0.3, 0.24, 0.36))
    m.span("steel_dark", (-1.1, 0.95, 0.36), (1.1, 1.9, 0.42)); m.box("steel", (0.28, 0.14, 0.16), (-0.75, 1.03, -0.25)); m.box("steel", (0.06, 0.2, 0.2), (-0.85, 1.12, -0.25)); m.rod("steel", (-0.7, 1.1, -0.5), (-0.7, 1.1, -0.1), 0.02)
    for i, x in enumerate(np.linspace(-0.9, 0.9, 9)):
        m.box("steel", (0.03, 0.22 + 0.05 * (i % 3), 0.02), (x, 1.62, 0.34)); m.box(["paint_red", "wood", "rubber"][i % 3], (0.045, 0.12, 0.035), (x, 1.44, 0.34))
    m.box("paint_red", (0.42, 0.22, 0.24), (0.55, 1.06, 0.1), 12)
    return m


@kit(collide="box")
def lathe_machine():
    m = Mesh(); m.span("paint_green", (-1.3, 0, -0.4), (-0.7, 0.85, 0.4), bevel=0.05); m.span("paint_green", (0.7, 0, -0.35), (1.3, 0.85, 0.35), bevel=0.05); m.span("steel_dark", (-1.35, 0.8, -0.42), (1.35, 0.98, 0.42), bevel=0.03)
    m.span("paint_green", (-1.3, 0.98, -0.32), (-0.65, 1.5, 0.36), bevel=0.06); m.lathe("steel", [(0, 0), (0.18, 0), (0.18, 0.12), (0.06, 0.14), (0.06, 0.6), (0, 0.6)], (-0.65, 1.22, 0), euler(z=-90), 18); m.span("paint_green", (0.85, 0.98, -0.18), (1.2, 1.35, 0.18), bevel=0.04)
    m.span("steel", (-0.1, 0.98, -0.35), (0.35, 1.12, 0.35)); m.lathe("steel", [(0.1, 0), (0.13, 0), (0.13, 0.03), (0.1, 0.03)], (0.1, 0.9, -0.48), euler(x=90), 14); return m


@kit(collide="box")
def drill_press():
    m = Mesh(); m.span("steel_dark", (-0.3, 0, -0.4), (0.3, 0.1, 0.35)); m.rod("steel", (0, 0.1, 0.15), (0, 2.0, 0.15), 0.06); m.box("paint_green", (0.36, 0.4, 0.8), (0, 1.85, -0.05), bevel=0.05); m.box("steel_dark", (0.4, 0.05, 0.4), (0, 1.0, -0.1)); m.rod("steel", (0, 1.35, -0.25), (0, 1.7, -0.25), 0.03); m.rod("steel", (0.18, 1.8, -0.2), (0.5, 1.6, -0.2), 0.012); return m


# ---- Living quarters -----------------------------------------------------------------------
@kit(collide=[((-1.2, 0, -0.4), (1.2, 0.78, 0.4))])
def table_long():
    m = Mesh(); m.span("lino_cream", (-1.2, 0.72, -0.4), (1.2, 0.77, 0.4), bevel=0.012, wear=0.4); m.span("steel", (-1.21, 0.715, -0.41), (1.21, 0.75, 0.41), bevel=0.012)
    for x in (-0.95, 0.95):
        m.span("steel_dark", (x - 0.03, 0.03, -0.3), (x + 0.03, 0.72, 0.3)); m.span("steel_dark", (x - 0.06, 0, -0.36), (x + 0.06, 0.04, 0.36))
    return m


@kit(collide="box")
def bench():
    m = Mesh(); m.span("wood", (-1.1, 0.42, -0.16), (1.1, 0.47, 0.16), bevel=0.012)
    for x in (-0.85, 0.85):
        m.span("steel_dark", (x - 0.03, 0, -0.13), (x + 0.03, 0.42, 0.13))
    return m


@kit(collide="box")
def chair():
    m = Mesh(); m.span("plastic_orange", (-0.22, 0.43, -0.22), (0.22, 0.46, 0.22), bevel=0.02); m.box("plastic_orange", (0.42, 0.34, 0.03), (0, 0.72, 0.22), euler(x=10), bevel=0.02)
    for x in (-0.19, 0.19):
        m.tube("steel", fillet([(x, 0, -0.22), (x, 0.42, -0.19), (x, 0.42, 0.2), (x, 0.9, 0.27)], 0.05, 3), 0.012, 6); m.rod("steel", (x, 0, 0.24), (x, 0.42, 0.16), 0.012, 6)
    return m


@kit(collide=[((-1.0, 0, -0.45), (1.0, 0.55, 0.45)), ((-1.0, 1.3, -0.45), (1.0, 1.55, 0.45))])
def bunk():
    m = Mesh()
    for x in (-1.0, 1.0):
        for z in (-0.44, 0.44):
            m.rod("paint_grey", (x, 0, z), (x, 1.85, z), 0.025, 8, wear=0.6)
        for y in (0.6, 1.0, 1.75):
            m.rod("paint_grey", (x, y, -0.44), (x, y, 0.44), 0.018, 8)
    for y in (0.32, 1.35):
        m.span("steel_dark", (-1, y, -0.44), (1, y + 0.05, 0.44)); m.span("fabric_white", (-0.96, y + 0.05, -0.41), (0.96, y + 0.19, 0.41), bevel=0.05, wear=0, grime=0.3); m.span("fabric_blanket", (-0.4, y + 0.1, -0.45), (0.97, y + 0.215, 0.45), bevel=0.04, wear=0, grime=0.2); m.box("fabric_white", (0.34, 0.12, 0.6), (-0.75, y + 0.24, 0), euler(z=8), bevel=0.05, wear=0, grime=0.2)
    for y in (0.55, 0.85, 1.15):
        m.rod("steel", (0.6, y, -0.46), (0.95, y, -0.46), 0.012, 6)
    return m


@kit(collide="box")
def locker():
    m = Mesh(); m.span("paint_teal", (-0.6, 0.06, -0.24), (0.6, 1.95, 0.25), bevel=0.012, grime=0.2); m.span("steel_dark", (-0.58, 0, -0.2), (0.58, 0.07, 0.22))
    for i in range(3):
        x = -0.4 + i * 0.4
        m.span("paint_teal", (x - 0.19, 0.1, -0.262), (x + 0.19, 1.91, -0.235), bevel=0.01, grime=0.1); m.box("steel", (0.02, 0.12, 0.03), (x + 0.13, 1.05, -0.275))
        for y in (1.6, 1.66, 1.72):
            m.box("steel_dark", (0.2, 0.018, 0.01), (x, y, -0.264), bevel=0.002)
    return m


@kit(collide="box")
def locker_open():
    m = Mesh(); m.span("paint_teal", (-0.6, 0.06, -0.24), (-0.57, 1.95, 0.25)); m.span("paint_teal", (0.57, 0.06, -0.24), (0.6, 1.95, 0.25)); m.span("paint_teal", (-0.6, 0.06, 0.22), (0.6, 1.95, 0.25)); m.span("paint_teal", (-0.6, 1.92, -0.24), (0.6, 1.95, 0.25)); m.span("steel_dark", (-0.6, 0, -0.2), (0.6, 0.08, 0.22))
    m.box("paint_teal", (0.38, 1.8, 0.02), (-0.72, 1.0, -0.38), 60); m.box("paint_teal", (0.38, 1.8, 0.02), (0.68, 1.0, -0.4), -75); m.span("paint_teal", (-0.21, 0.1, -0.2), (-0.19, 1.92, 0.22)); m.span("steel", (-0.58, 1.55, -0.2), (0.58, 1.57, 0.22))
    m.box("fabric_blanket", (0.3, 0.75, 0.12), (-0.38, 1.1, 0.08), wear=0, bevel=0.05); m.box("fabric_white", (0.3, 0.12, 0.25), (0.2, 0.16, 0), 20, wear=0, bevel=0.04); m.box("cardboard", (0.22, 0.14, 0.2), (0.3, 1.64, 0.05), 10); return m


@kit(collide="box")
def desk():
    m = Mesh(); m.span("wood", (-0.9, 0.7, -0.42), (0.9, 0.75, 0.42), bevel=0.01); m.span("paint_grey", (-0.86, 0, -0.38), (-0.42, 0.7, 0.4)); m.span("paint_grey", (0.42, 0, -0.38), (0.86, 0.7, 0.4)); m.span("paint_grey", (-0.45, 0.1, -0.36), (0.45, 0.7, -0.33))
    for x in (-0.64, 0.64):
        for y in (0.08, 0.3, 0.5):
            m.span("paint_grey", (x - 0.19, y, 0.39), (x + 0.19, y + 0.17, 0.415)); m.box("steel", (0.12, 0.015, 0.02), (x, y + 0.1, 0.425))
    return m


@kit(collide=[((-2, 0, -0.35), (2, 1.1, 0.35))])
def reception_desk():
    m = Mesh(); m.span("paint_teal", (-1.95, 0.1, -0.3), (1.95, 1.0, -0.2), bevel=0.02); m.span("steel_dark", (-1.95, 0, -0.27), (1.95, 0.12, 0.3)); m.span("wood", (-2, 1.0, -0.36), (2, 1.06, 0.05), bevel=0.012); m.span("wood", (-1.95, 0.72, -0.2), (1.95, 0.76, 0.35))
    for x in np.arange(-1.8, 1.9, 0.3):
        m.span("wood", (x - 0.12, 0.16, -0.325), (x + 0.12, 0.95, -0.29), bevel=0.01)
    for x in (-1.95, 1.9):
        m.span("paint_grey", (x, 0.1, -0.25), (x + 0.05, 0.74, 0.34))
    return m


@kit(collide="box")
def counter():
    m = Mesh(); m.span("steel", (-1, 0.86, -0.36), (1, 0.92, 0.36), bevel=0.015, wear=0.3); m.span("steel_galv", (-0.98, 0.08, -0.33), (0.98, 0.86, 0.33), bevel=0.015, grime=0.2)
    for x in (-0.5, 0.5):
        m.span("steel", (x - 0.45, 0.14, -0.35), (x + 0.45, 0.8, -0.32)); m.box("steel_dark", (0.3, 0.025, 0.03), (x, 0.72, -0.37))
    return m


@kit(collide="box")
def stove():
    m = counter()
    for x in (-0.6, 0, 0.6):
        m.lathe("rubber", [(0.1, 0), (0.17, 0), (0.17, 0.03), (0.1, 0.03)], (x, 0.92, -0.05), seg=14); m.lathe("steel", [(0, 0), (0.16, 0), (0.16, 0.2 + 0.1 * (x > 0)), (0.15, 0.2 + 0.1 * (x > 0)), (0.15, 0.03), (0, 0.03)], (x, 0.95, -0.05), seg=16, grime=0.5) if x else None
    m.span("steel_galv", (-1, 2.2, -0.3), (1, 2.5, 0.36), bevel=0.05); m.prism("steel_galv", [(-0.9, 2.5), (0.9, 2.5), (0.35, 3.0), (-0.35, 3.0)], 0.5); m.span("steel_galv", (-0.35, 3.0, -0.2), (0.35, 4.0, 0.25)); return m


@kit(collide="box")
def fridge():
    m = Mesh(); m.span("ceramic", (-0.45, 0.05, -0.38), (0.45, 1.9, 0.38), bevel=0.06, grime=0.3); m.span("ceramic", (-0.44, 0.08, -0.43), (0.44, 1.3, -0.38), bevel=0.02); m.span("ceramic", (-0.44, 1.33, -0.43), (0.44, 1.87, -0.38), bevel=0.02); m.box("steel", (0.03, 0.4, 0.05), (0.36, 1.0, -0.46)); m.box("steel", (0.03, 0.25, 0.05), (0.36, 1.55, -0.46)); return m


@kit(collide="box")
def sink():
    m = Mesh(); m.span("ceramic", (-0.3, 0.72, -0.42), (0.3, 0.88, 0.0), bevel=0.05, grime=0.3); m.lathe("ceramic", [(0.0, 0.0), (0.07, 0), (0.06, 0.72)], (0, 0, -0.15), seg=12, grime=0.3); m.tube("steel", fillet([(0, 0.88, -0.04), (0, 1.05, -0.04), (0, 1.05, -0.2), (0, 0.98, -0.2)], 0.05, 3), 0.014, 8); m.quad("mirror", 0.5, 0.6, (0, 1.6, -0.03)); m.span("steel", (-0.27, 1.28, -0.025), (0.27, 1.92, 0)); return m


@kit(collide="box")
def toilet():
    m = Mesh(); m.lathe("ceramic", [(0.13, 0), (0.12, 0.2), (0.2, 0.38), (0.2, 0.42), (0.14, 0.42), (0.1, 0.25), (0, 0.22)], (0, 0, -0.35), seg=18, squash=1.25, grime=0.3); m.span("ceramic", (-0.2, 0.4, -0.18), (0.2, 0.85, 0), bevel=0.03, grime=0.2); return m


@kit(collide=[((-0.6, 0, -0.03), (0.6, 2.0, 0.03))])
def stall_door():
    m = Mesh(); m.span("paint_green", (-0.6, 0.2, -0.02), (0.6, 2.0, 0.02), bevel=0.008); m.span("steel", (-0.62, 0, -0.03), (-0.56, 2.05, 0.03)); m.span("steel", (0.56, 0, -0.03), (0.62, 2.05, 0.03)); return m


@kit(collide="box")
def cabinet():
    m = Mesh(); m.span("paint_grey", (-0.24, 0, -0.32), (0.24, 1.32, 0.32), bevel=0.01, grime=0.15)
    for i in range(4):
        m.span("paint_grey", (-0.22, 0.04 + i * 0.32, -0.34), (0.22, 0.34 + i * 0.32, -0.32), bevel=0.008); m.box("steel", (0.12, 0.02, 0.03), (0, 0.24 + i * 0.32, -0.35))
    return m


@kit(collide="box")
def vending():
    m = Mesh(); m.span("paint_red", (-0.5, 0, -0.4), (0.5, 1.95, 0.4), bevel=0.04, grime=0.15); m.quad("screen_vending", 0.62, 1.2, (0.1, 1.2, -0.405)); m.span("rubber", (-0.4, 0.2, -0.42), (0.4, 0.42, -0.38)); m.box("steel", (0.12, 0.3, 0.03), (-0.38, 1.2, -0.41)); return m


@kit(collide=None)
def monitor():
    m = Mesh(); m.span("plastic_beige", (-0.22, 0.05, -0.18), (0.22, 0.4, 0.2), bevel=0.03, grime=0.2); m.span("plastic_beige", (-0.14, 0, -0.12), (0.14, 0.05, 0.14)); m.quad("screen", 0.34, 0.26, (0, 0.235, -0.183)); m.box("plastic_beige", (0.42, 0.03, 0.16), (0, 0.015, -0.34), grime=0.3); return m


@kit(collide=None)
def radio():
    m = Mesh(); m.span("paint_green", (-0.26, 0, -0.14), (0.26, 0.3, 0.14), bevel=0.02); m.lathe("rubber", [(0.09, 0), (0.09, 0.015), (0, 0.015)], (-0.13, 0.16, -0.14), euler(x=-90), 16); m.box("lamp_amber", (0.2, 0.05, 0.01), (0.11, 0.22, -0.142))
    for x in (0.04, 0.11, 0.18):
        m.cyl("steel", 0.02, 0.025, (x, 0.1, -0.14), euler(x=-90), 10)
    m.rod("steel", (0.2, 0.3, 0.05), (0.32, 0.85, 0.05), 0.004, 5); return m


@kit(collide=None)
def speaker():
    """Wall tannoy, facing -Z, origin at its back."""
    m = Mesh(); m.lathe("paint_grey", [(0.05, 0), (0.07, 0.12), (0.12, 0.22), (0.22, 0.32), (0.21, 0.32), (0.1, 0.2), (0, 0.16)], (0, 0, 0), euler(x=-90), 20, grime=0.2); m.box("steel_dark", (0.08, 0.3, 0.05), (0, 0, -0.02)); return m


@kit(collide=None)
def clock():
    m = Mesh(); m.lathe("steel_dark", [(0.2, 0), (0.2, 0.05), (0.18, 0.06), (0.18, 0.04), (0, 0.04)], (0, 0, 0), euler(x=-90), 24); m.quad("sign_clock", 0.36, 0.36, (0, 0, -0.045)); return m


@kit(collide=None)
def plate():
    m = Mesh(); m.lathe("ceramic", [(0.05, 0), (0.12, 0.02), (0.12, 0.026), (0.05, 0.01), (0, 0.01)], seg=16, wear=0, grime=0.2); m.lathe("food", [(0.07, 0.012), (0.04, 0.03), (0, 0.035)], (0.01, 0, 0), seg=9, wear=0); m.box("steel", (0.018, 0.004, 0.19), (0.16, 0.003, 0), 6, bevel=0.001); return m


@kit(collide=None)
def mug():
    m = Mesh(); m.lathe("ceramic", [(0, 0), (0.038, 0), (0.04, 0.095), (0.035, 0.095), (0.034, 0.06), (0, 0.06)], seg=12, wear=0); m.tube("ceramic", [(0.036, 0.075, 0), (0.065, 0.07, 0), (0.065, 0.035, 0), (0.036, 0.025, 0)], 0.007, 5); return m


@kit(collide=None)
def bottle():
    m = Mesh(); m.lathe("glass_green", [(0, 0), (0.036, 0), (0.037, 0.16), (0.013, 0.22), (0.013, 0.29), (0, 0.29)], seg=12, wear=0); return m


@kit(collide=None)
def papers():
    m = Mesh(); rng = np.random.default_rng(5)
    for i in range(6):
        m.box("paper", (0.21, 0.002, 0.297), (rng.uniform(-.25, .25), 0.003 + i * 0.002, rng.uniform(-.25, .25)), rng.uniform(0, 360), bevel=0.0005, wear=0)
    return m


@kit(collide=None)
def book():
    m = Mesh(); m.box("paint_red", (0.15, 0.03, 0.21), (0, 0.016, 0), bevel=0.003, wear=0.5); m.box("paper", (0.14, 0.024, 0.212), (0.004, 0.016, 0), bevel=0.001, wear=0); return m


@kit(collide=None)
def boots():
    m = Mesh()
    for x, y in ((-0.09, 5), (0.1, -14)):
        r = yaw_matrix(y)
        m.box("rubber", (0.1, 0.05, 0.28), np.array((x, 0.025, 0)), r); m.box("leather", (0.095, 0.08, 0.16), np.array((x, 0.08, 0)) + r @ (0, 0, -0.05), r, bevel=0.035, wear=0.3); m.lathe("leather", [(0.055, 0), (0.06, 0.2), (0.05, 0.2), (0.045, 0.05)], np.array((x, 0.06, 0)) + r @ (0, 0, 0.075), seg=12, wear=0.3)
    return m


@kit(collide=None)
def helmet():
    m = Mesh(); m.lathe("paint_yellow", [(0.16, 0), (0.135, 0.015), (0.13, 0.06), (0.1, 0.12), (0.05, 0.15), (0, 0.155)], seg=18, squash=1.2, wear=0.4); m.cyl("steel_dark", 0.035, 0.05, (0, 0.08, -0.13), euler(x=-80), 12); m.cyl("lamp_off", 0.028, 0.055, (0, 0.08, -0.13), euler(x=-80), 12); return m


@kit(collide=None)
def tin():
    m = Mesh(); m.cyl("steel", 0.04, 0.11, seg=12); m.lathe("paint_red", [(0.041, 0.012), (0.041, 0.098)], seg=12, wear=0); return m


@kit(collide="hull")
def shroud():
    """Somebody under a tarpaulin."""
    m = Mesh(); nx, nz = 40, 18
    x, z = np.meshgrid(np.linspace(-1.15, 1.15, nx), np.linspace(-0.62, 0.62, nz), indexing="ij")
    body = lambda cx, cz, rx, rz, h: h * np.exp(-(((x - cx) / rx) ** 2 + ((z - cz) / rz) ** 2) ** 1.3)
    y = np.maximum.reduce([body(-0.72, 0.02, 0.17, 0.15, 0.25), body(-0.25, 0, 0.42, 0.28, 0.27), body(0.35, 0.1, 0.5, 0.13, 0.17), body(0.35, -0.1, 0.5, 0.13, 0.17), body(0.86, 0.1, 0.1, 0.1, 0.26), body(0.86, -0.12, 0.1, 0.1, 0.23)])
    y += np.array([[0.02 * field.noise(a * 4, 0, b * 9, 3) + 0.012 * field.noise(a * 11, 5, b * 5, 4) for b in z[0]] for a in x[:, 0]]) + 0.02
    y[[0, -1], :] = 0.005; y[:, [0, -1]] = 0.005
    v = np.stack([x, y, z], -1).reshape(-1, 3); idx = []
    for i in range(nx - 1):
        for k in range(nz - 1):
            a = i * nz + k; idx += [(a, a + 1, a + nz + 1), (a, a + nz + 1, a + nz)]
    from solids import normals
    idx = np.array(idx); m.add("tarp", v, normals(v, idx, np.tile((0, 1.0, 0), (len(v), 1))), idx, grime=0.4)
    m.merge(boots(), (1.02, 0.02, 0), 90); return m


# ---- Fixtures (the light prefabs carry the lights) ------------------------------------------
@kit(collide=None)
def lamp_caged():
    m = Mesh(); m.lathe("steel_dark", [(0, 0), (0.13, 0), (0.13, -0.06), (0.1, -0.09), (0.0, -0.09)][::-1], seg=16); m.lathe("lamp_glass", [(0, -0.29), (0.05, -0.28), (0.075, -0.22), (0.07, -0.09)], seg=14, wear=0)
    for a in np.linspace(0, math.pi, 4, endpoint=False):
        c, s = math.cos(a), math.sin(a); m.tube("steel", [(0.1 * c, -0.08, 0.1 * s), (0.1 * c, -0.25, 0.1 * s), (0.05 * c, -0.32, 0.05 * s), (-0.05 * c, -0.32, -0.05 * s), (-0.1 * c, -0.25, -0.1 * s), (-0.1 * c, -0.08, -0.1 * s)], 0.006, 5)
    m.lathe("steel", [(0.095, -0.2), (0.105, -0.2), (0.105, -0.185), (0.095, -0.185)], seg=16); return m


@kit(collide=None)
def lamp_tube():
    m = Mesh(); m.span("paint_grey", (-0.65, -0.07, -0.09), (0.65, 0, 0.09), bevel=0.015); m.span("steel_dark", (-0.66, -0.13, -0.05), (-0.6, -0.05, 0.05)); m.span("steel_dark", (0.6, -0.13, -0.05), (0.66, -0.05, 0.05))
    for z in (-0.04, 0.04):
        m.rod("lamp_glass", (-0.6, -0.1, z), (0.6, -0.1, z), 0.018, 8, wear=0)
    return m


@kit(collide=None)
def lamp_emergency():
    """Wall bulkhead light, facing -Z."""
    m = Mesh(); m.lathe("steel_dark", [(0, 0), (0.15, 0), (0.15, 0.05), (0.12, 0.07)], (0, 0, 0), euler(x=-90), 18, squash=0.65); m.lathe("lamp_glass", [(0.115, 0.05), (0.1, 0.1), (0.05, 0.13), (0, 0.135)], (0, 0, 0), euler(x=-90), 18, squash=0.65, wear=0); m.box("steel_dark", (0.02, 0.2, 0.02), (0, 0, -0.14)); m.box("steel_dark", (0.3, 0.02, 0.02), (0, 0, -0.14)); return m


@kit(collide="box")
def lamp_flood():
    """Work light on a tripod, aimed along -Z."""
    m = Mesh()
    for a in (90, 210, 330):
        c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); m.rod("paint_yellow", (0.45 * c, 0, 0.45 * s), (0, 0.9, 0), 0.016, 8)
    m.rod("steel", (0, 0.8, 0), (0, 1.75, 0), 0.02, 8); m.box("paint_yellow", (0.42, 0.3, 0.16), (0, 1.85, 0), bevel=0.02); m.quad("lamp_glass", 0.36, 0.24, (0, 1.85, -0.083)); return m


@kit(collide=None)
def lamp_desk():
    m = Mesh(); m.cyl("paint_green", 0.08, 0.02, seg=14); m.tube("steel", smooth_path([(0, 0.02, 0), (0.02, 0.2, 0.06), (0, 0.36, 0), (0, 0.38, -0.1)], 0.05), 0.008, 6); m.lathe("paint_green", [(0.09, 0), (0.05, 0.08), (0.02, 0.11), (0, 0.11)], (0, 0.31, -0.13), euler(x=-15), 14); m.lathe("lamp_glass", [(0, 0), (0.03, 0.01), (0.03, 0.05)], (0, 0.31, -0.13), seg=8); return m


# ---- Outside -------------------------------------------------------------------------------
@kit(collide=[((-2, -0.3, -2), (2, 0, 2))])
def jetty_deck():
    m = Mesh(); rng = np.random.default_rng(2)
    for i in range(16):
        z = -2 + 0.25 * (i + 0.5); gap = rng.random() < 0.06
        if not gap:
            m.box("wood_wet", (4 - rng.uniform(0, 0.15), 0.07, 0.225), (rng.uniform(-.05, .05), -0.04 - rng.uniform(0, 0.012), z), rng.uniform(-0.8, 0.8), bevel=0.012)
    for x in (-1.6, 0, 1.6):
        m.span("wood_wet", (x - 0.1, -0.32, -2), (x + 0.1, -0.08, 2))
    return m


@kit(collide=[((-0.2, -5, -0.2), (0.2, 0.9, 0.2))])
def jetty_post():
    m = Mesh(); m.lathe("wood_wet", [(0.18, -6), (0.17, -1), (0.16, 0.85), (0.12, 0.9), (0, 0.9)], seg=12, wet=0.5, grime=0.3); m.lathe("rope", [(0.17, 0.3), (0.21, 0.33), (0.21, 0.42), (0.17, 0.45)], seg=12); return m


@kit(collide="box")
def container():
    """Shipping container 6 x 2.6 x 2.4."""
    m = Mesh(); m.span("paint_blue", (-2.95, 0.15, -1.13), (2.95, 2.5, 1.13), wear=0)
    for x in np.arange(-2.8, 2.9, 0.28):
        for s in (-1, 1):
            m.box("paint_blue", (0.16, 2.3, 0.07), (x, 1.32, s * 1.15), bevel=0.02, grime=0.15)
    for x in (-2.95, 2.95):
        for z in (-1.15, 1.15):
            m.box("paint_blue", (0.16, 2.6, 0.16), (x, 1.3, z), bevel=0.02)
        m.box("paint_blue", (0.14, 0.16, 2.3), (x, 0.08, 0)); m.box("paint_blue", (0.14, 0.14, 2.3), (x, 2.53, 0))
    for z in (-1.17, 1.17):
        m.box("paint_blue", (5.8, 0.16, 0.12), (0, 0.08, z)); m.box("paint_blue", (5.8, 0.14, 0.12), (0, 2.53, z))
    for z in (-0.75, -0.3, 0.3, 0.75):
        m.rod("steel", (3.03, 0.2, z), (3.03, 2.45, z), 0.025, 8); m.box("steel", (0.04, 0.05, 0.3), (3.06, 1.1, z))
    return m


@kit(collide=[((-2, 0, -0.05), (2, 2.4, 0.05))], far=70)
def fence():
    m = Mesh(); m.rod("steel_galv", (-2, 0, 0), (-2, 2.5, 0), 0.04, 8); m.rod("steel_galv", (-2, 2.4, 0), (2, 2.4, 0), 0.025, 8); m.rod("steel_galv", (-2, 0.1, 0), (2, 0.1, 0), 0.02, 8); m.quad("mesh_wire", 4, 2.3, (0, 1.25, 0), uv=(0, 0, 40, 23)); m.quad("mesh_wire", 4, 2.3, (0, 1.25, 0.004), 180, uv=(0, 0, 40, 23)); return m


@kit(collide=[((-0.35, 0, -0.35), (0.35, 9, 0.35))])
def flood_mast():
    m = Mesh(); m.span("concrete", (-0.4, 0, -0.4), (0.4, 0.4, 0.4), bevel=0.04)
    for x in (-0.22, 0.22):
        for z in (-0.22, 0.22):
            m.rod("steel_galv", (x, 0.3, z), (x * 0.6, 9, z * 0.6), 0.035, 6)
    for i in range(9):
        y = 0.5 + i; s = 1 - 0.04 * i
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            k = 0.22 * s; m.rod("steel_galv", (a[0] * k, y, a[1] * k), (b[0] * k, y + 0.95, b[1] * k), 0.014, 5)
    m.box("steel_dark", (2.0, 0.1, 0.1), (0, 9, 0))
    for x in (-0.7, 0, 0.7):
        m.box("steel_dark", (0.55, 0.4, 0.2), (x, 9.0, -0.18), euler(x=-35)); m.quad("lamp_glass", 0.48, 0.33, (x, 8.94, -0.27), euler(x=-35))
    return m


@kit(collide=[((-2.2, 0, -2.2), (2.2, 18, 2.2))])
def lighthouse():
    """White render with one red band, as in the opening (tools/setpieces/back.py). Its dirt is rust, and runs from the gallery's brackets."""
    m = Mesh(); rng = np.random.default_rng(9); seg = 112
    turn = np.linspace(0, 2 * math.pi, seg + 1)
    # Where a bracket or a bolt has wept: angle, half width, length
    wept = [(2 * math.pi * (i + 0.5) / 12 + rng.uniform(-.05, .05), rng.uniform(.035, .075), rng.uniform(1.2, 5.5) * (rng.random() < .7)) for i in range(12)]
    low = [(-math.pi / 2 + s * .10, .035, y, rng.uniform(1.0, 2.2)) for y in (4, 8.5, 12.5) for s in (-1, 1)]
    def face(mat, a, b):
        (r0, y0), (r1, y1) = a, b; n = max(2, int((y1 - y0) / .32) + 1)
        T, Y = np.meshgrid(turn, np.linspace(y0, y1, n), indexing="ij"); R = r0 + (r1 - r0) * (Y - y0) / (y1 - y0)
        g = .05 + .30 * np.clip(1 - Y / 1.8, 0, 1)
        for t, w, l in wept:
            d = np.angle(np.exp(1j * (T - t))); down = 16.05 - Y
            g = np.maximum(g, (l > 0) * .62 * np.exp(-(d / w) ** 2) * np.clip(1 - down / max(l, .1), 0, 1) ** .7)
        for t, w, y, l in low:
            d = np.angle(np.exp(1j * (T - t)))
            g = np.maximum(g, .55 * np.exp(-(d / w) ** 2) * np.clip(1 - (y - Y) / l, 0, 1) * (Y < y + .1))
        k = (r0 - r1) / (y1 - y0); nn = np.stack([np.cos(T), np.full(T.shape, k), np.sin(T)], -1) / math.hypot(1, k)
        i = (np.arange(seg)[:, None] * n + np.arange(n - 1)).ravel()
        m.add(mat, np.stack([R * np.cos(T), Y, R * np.sin(T)], -1).reshape(-1, 3), nn.reshape(-1, 3), np.vstack([np.stack([i, i + 1, i + n + 1], 1), np.stack([i, i + n + 1, i + n], 1)]), 0.0, g.ravel())
    m.lathe("concrete", [(2.6, 0), (2.6, 0.8), (2.3, 1.0)], seg=48, grime=0.35, wear=0.5)
    face("render_white", (2.3, 1.0), (1.985, 7.3)); face("render_red", (1.985, 7.3), (1.82, 10.6)); face("render_white", (1.82, 10.6), (1.55, 16.0))
    m.lathe("render_white", [(1.55, 16.0), (1.75, 16.2), (2.3, 16.5), (2.3, 16.7)], seg=48, grime=0.25, wear=0.6)
    for t, _, _ in wept:
        c, s = math.cos(t), math.sin(t); m.beam("rust", (1.56 * c, 15.55, 1.56 * s), (2.16 * c, 16.42, 2.16 * s), (.07, .07), bevel=.01)
    m.lathe("steel_dark", [(0, 16.7), (1.3, 16.7), (1.3, 17.2)], seg=24); m.lathe("glass", [(1.2, 17.2), (1.2, 19.0)], seg=16, wear=0); m.lathe("paint_red", [(1.5, 19.0), (1.5, 19.15), (0.7, 20.0), (0.15, 20.3), (0.12, 21.2), (0, 21.2)], seg=24); m.lathe("lamp_flood", [(0, 17.6), (0.35, 17.6), (0.45, 18.1), (0.35, 18.6), (0, 18.6)], seg=16, wear=0)
    for i in range(16):
        a = i * math.pi / 8; m.rod("steel_dark", (2.2 * math.cos(a), 16.7, 2.2 * math.sin(a)), (2.2 * math.cos(a), 17.7, 2.2 * math.sin(a)), 0.025, 6)
    for i in range(8):
        a = i * math.pi / 4; m.rod("steel_dark", (1.22 * math.cos(a), 17.2, 1.22 * math.sin(a)), (1.22 * math.cos(a), 19.0, 1.22 * math.sin(a)), 0.03, 6)
    m.tube("steel_dark", [(2.2 * math.cos(t), 17.7, 2.2 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 32, endpoint=False)], 0.03, 6, closed=True)
    m.span("steel_dark", (-0.6, 0.1, -2.7), (0.6, 2.4, -2.2), bevel=0.05)
    for y in (4, 8.5, 12.5):
        m.span("glass_dark", (-0.22, y, -2.6 + y * 0.05), (0.22, y + 0.7, -1.6 + y * 0.05))
    return m


@kit(collide="hull")
def tank_big():
    m = Mesh(); m.lathe("steel_galv", [(0, 0), (4, 0), (4, 6.8), (3.9, 7), (0, 8.0)], seg=40, grime=0.2)
    for y in (1.7, 3.4, 5.1):
        m.lathe("steel_galv", [(4, y - 0.05), (4.06, y - 0.05), (4.06, y + 0.05), (4, y + 0.05)], seg=40)
    m.lathe("paint_orange", [(4.02, 5.2), (4.02, 6.2)], seg=40, grime=0.2)
    for s in (-0.25, 0.25):
        m.rod("steel_dark", (s, 0, -4.2), (s, 7.6, -4.2), 0.03, 6)
    for y in np.arange(0.4, 7.5, 0.35):
        m.rod("steel_dark", (-0.25, y, -4.2), (0.25, y, -4.2), 0.018, 5)
    return m


@kit(collide="box")
def station_block():
    """Surface building 12 x 5 x 6 with dead windows, for the skyline."""
    m = Mesh(); m.span("concrete", (-6, 0, -3), (6, 5, 3), bevel=0.08, grime=0.4); m.span("steel_dark", (-6.3, 5, -3.3), (6.3, 5.35, 3.3), bevel=0.05)
    for x in np.arange(-5, 5.1, 2.0):
        for y in (1.0, 3.1):
            for s in (-1, 1):
                m.span("window_dark" if (x + y) % 3 else "window_lit", (x - 0.65, y, min(s * 2.9, s * 3.03)), (x + 0.65, y + 1.2, max(s * 2.9, s * 3.03)), bevel=0.01)
                for bx in (-0.63, -0.21, 0.21, 0.63):
                    m.span("steel_dark", (x + bx - 0.025, y, min(s * 2.98, s * 3.06)), (x + bx + 0.025, y + 1.2, max(s * 2.98, s * 3.06)), bevel=0)
                for by in (0.02, 0.78, 1.17):
                    m.span("steel_dark", (x - 0.65, y + by - 0.02, min(s * 2.98, s * 3.07)), (x + 0.65, y + by + 0.02, max(s * 2.98, s * 3.07)), bevel=0)
                m.span("concrete", (x - 0.8, y - 0.16, min(s * 2.9, s * 3.15)), (x + 0.8, y - 0.02, max(s * 2.9, s * 3.15)))
    m.span("steel_galv", (-4, 5.35, -1), (-2, 6.6, 1), bevel=0.05); m.lathe("rust", [(0.3, 0), (0.3, 3.2), (0.4, 3.2), (0.4, 3.5), (0.28, 3.5)], (3, 5.35, 0), seg=14); return m


@kit(collide=None)
def radio_mast():
    m = Mesh(); h = 26
    for i in range(3):
        a = i * 2 * math.pi / 3; b = a + 2 * math.pi / 3
        m.rod("paint_red", (0.8 * math.cos(a), 0, 0.8 * math.sin(a)), (0.15 * math.cos(a), h, 0.15 * math.sin(a)), 0.06, 6)
        for k in range(20):
            y0, y1 = h * k / 20, h * (k + 1) / 20; r0, r1 = 0.8 - 0.65 * k / 20, 0.8 - 0.65 * (k + 1) / 20
            m.rod("paint_cream" if k % 4 < 2 else "paint_red", (r0 * math.cos(a), y0, r0 * math.sin(a)), (r1 * math.cos(b), y1, r1 * math.sin(b)), 0.022, 5)
    m.rod("steel", (0, h, 0), (0, h + 3, 0), 0.03, 6); m.lathe("steel_galv", [(0, 0), (0.7, 0.18), (1.1, 0.5), (1.08, 0.52), (0.68, 0.22), (0, 0.05)], (0.4, 16, 0), euler(x=70), 24); m.cyl("lamp_red", 0.12, 0.25, (0, h + 0.05, 0), seg=10); return m


@kit(collide="mesh")
def crane():
    m = Mesh(); m.span("concrete", (-1.2, 0, -1.2), (1.2, 0.5, 1.2), bevel=0.05)
    for x in (-0.6, 0.6):
        for z in (-0.6, 0.6):
            m.beam("paint_yellow", (x, 0.5, z), (x, 11, z), (0.14, 0.14), grime=0.3)
    for i in range(7):
        y = 0.5 + 1.5 * i
        for a, b in (((-1, -1), (1, -1)), ((1, -1), (1, 1)), ((1, 1), (-1, 1)), ((-1, 1), (-1, -1))):
            m.beam("paint_yellow", (a[0] * 0.6, y, a[1] * 0.6), (b[0] * 0.6, y + 1.5, b[1] * 0.6), (0.06, 0.06))
    for x in (-0.4, 0.4):
        m.beam("paint_yellow", (x, 11.2, 4), (x, 12.0, -12), (0.12, 0.16)); m.beam("paint_yellow", (0, 12.6, 3), (0, 12.9, -11.5), (0.1, 0.1))
    for i in range(12):
        z = 3 - i * 1.25; m.beam("paint_yellow", (-0.4, 11.3 + i * 0.06, z), (0, 12.65 + i * 0.02, z - 0.6), (0.05, 0.05)); m.beam("paint_yellow", (0.4, 11.3 + i * 0.06, z), (0, 12.65 + i * 0.02, z - 0.6), (0.05, 0.05))
    m.box("concrete", (1.6, 1.4, 1.2), (0, 11.2, 4)); m.span("paint_yellow", (0.6, 9.6, -0.9), (1.9, 11.2, 0.7), bevel=0.05); m.span("glass_dark", (0.7, 10.1, -0.95), (1.8, 11.0, -0.88)); m.rod("steel_dark", (0, 11.8, -10), (0.15, 4.4, -10.2), 0.03, 6); m.tube("steel_dark", smooth_path([(0.15, 4.4, -10.2), (0.35, 4.0, -10.2), (0.1, 3.7, -10.2), (-0.1, 3.9, -10.2)], 0.1), 0.06, 8); return m


@kit(collide="hull")
def cutter():
    """The Nellie: a 13 m steel workboat, bow towards -Z, waterline at 0."""
    m = Mesh(); L = 13.0; st = np.linspace(0, 1, 15)
    def ring(t):
        w = 2.05 * (1 - max(0, (t - 0.45) / 0.55) ** 2.4) * (0.86 + 0.14 * min(1, t * 4)); top = 1.15 + 0.9 * t ** 3; keel = -0.9 + 0.7 * max(0, (t - 0.75) / 0.25) ** 2
        return [(w, top), (w * 0.97, 0.2), (w * 0.72, -0.5), (0.03, keel), (-w * 0.72, -0.5), (-w * 0.97, 0.2), (-w, top)]
    v, idx = [], []
    for t in st:
        z = L / 2 - L * t
        v += [(x, y, z) for x, y in ring(t)]
    for i in range(14):
        for k in range(6):
            a = i * 7 + k; idx += [(a, a + 1, a + 8), (a, a + 8, a + 7)]
    from solids import normals
    v, idx = np.array(v), np.array(idx); ref = v * (1, 0.6, 0)
    f = np.cross(v[idx[:, 1]] - v[idx[:, 0]], v[idx[:, 2]] - v[idx[:, 0]])
    if (f * ref[idx[:, 0]]).sum() < 0:
        idx = idx[:, ::-1]
    m.add("paint_blue", v, normals(v, idx, ref), idx, grime=0.4, wear=0.15)
    deck = []; di = []
    for t in st:
        r = ring(t); z = L / 2 - L * t; deck += [(r[0][0] * 0.97, r[0][1] - 0.45, z), (-r[0][0] * 0.97, r[0][1] - 0.45, z)]
    for i in range(14):
        a = i * 2; di += [(a, a + 2, a + 3), (a, a + 3, a + 1)]
    dv = np.array(deck); f = np.cross(dv[di[0][1]] - dv[di[0][0]], dv[di[0][2]] - dv[di[0][0]]); di = np.array(di) if f[1] > 0 else np.array(di)[:, ::-1]
    m.add("wood_wet", dv, [(0, 1, 0)] * len(dv), di)
    for s in (1, -1):
        m.tube("rubber", [(s * ring(t)[0][0], ring(t)[0][1], L / 2 - L * t) for t in st], 0.09, 8, wear=0.3)
    m.span("paint_cream", (-1.25, 0.7, -1.2), (1.25, 2.9, 2.4), bevel=0.08, grime=0.3); m.span("paint_orange", (-1.4, 2.9, -1.5), (1.4, 3.05, 2.6), bevel=0.05)
    for x in (-0.8, 0, 0.8):
        m.span("window_lit", (x - 0.34, 1.9, -1.24), (x + 0.34, 2.65, -1.18), bevel=0.02)
    for s in (-1, 1):
        m.span("window_lit", (min(s * 1.2, s * 1.28), 1.9, -0.8), (max(s * 1.2, s * 1.28), 2.6, 0.6))
    m.rod("steel", (0, 3.0, 1.2), (0, 6.2, 1.2), 0.05); m.rod("steel", (-0.7, 5.2, 1.2), (0.7, 5.2, 1.2), 0.03); m.cyl("lamp_flood", 0.07, 0.12, (0, 6.2, 1.2), seg=10); m.lathe("paint_orange", [(0.24, -0.05), (0.38, -0.05), (0.38, 0.05), (0.24, 0.05)], (1.33, 1.6, 1.5), euler(z=90), 18); m.beam("paint_yellow", (0, 0.8, 4.6), (0, 3.6, 3.4), (0.16, 0.16)); return m


@kit(collide=None)
def survey_post():
    m = Mesh(); m.box("paint_cream", (0.07, 1.9, 0.07), (0, 0.8, 0), grime=0.2)
    for i in range(6):
        m.box("paint_red", (0.074, 0.12, 0.074), (0, 0.3 + i * 0.26, 0), wear=0.3)
    m.quad("sign_survey", 0.42, 0.28, (0, 1.5, -0.045)); m.span("steel", (-0.22, 1.35, -0.04), (0.22, 1.65, -0.03), bevel=0.004); return m


@kit(collide="box")
def mine_cart():
    m = Mesh(); m.prism("rust", [(-0.45, 0.35), (0.45, 0.35), (0.62, 1.05), (-0.62, 1.05)], 1.5, wear=0.8)
    m.span("steel_dark", (-0.4, 0.22, -0.8), (0.4, 0.36, 0.8))
    for x in (-0.38, 0.38):
        for z in (-0.5, 0.5):
            m.cyl("steel_dark", 0.18, 0.08, (x + (0.0 if x > 0 else -0.08), 0.18, z), euler(z=-90), 16)
    rng = np.random.default_rng(3)
    for i in range(12):
        m.rock("rock_prop" if i % 3 else "amber", rng.uniform(0.13, 0.24), (rng.uniform(-.42, .42), 1.05, rng.uniform(-.6, .6)), euler(*rng.uniform(0, 360, 3)), seed=i, detail=1)
    return m


@kit(collide=[((-2, 0, -2), (2, 0.15, 2)), ((-2, 0, 1.85), (2, 3.2, 2)), ((-2, 0, -2), (-1.85, 3.2, 2)), ((1.85, 0, -2), (2, 3.2, 2)), ((-2, 3.2, -2), (2, 3.4, 2))])
def lift_cage():
    """4 x 4 m cage, open towards -Z."""
    m = Mesh(); m.span("steel_dark", (-2, 0, -2), (2, 0.1, 2)); m.span("floor_plate", (-1.95, 0.1, -1.95), (1.95, 0.15, 1.95)); m.span("steel_dark", (-2, 3.2, -2), (2, 3.3, 2))
    for x in (-1.93, 1.93):
        for z in (-1.93, 0, 1.93):
            m.beam("paint_yellow", (x, 0.1, z), (x, 3.2, z), (0.14, 0.14), grime=0.2)
        m.quad("mesh_wire", 3.8, 2.0, (x, 2.1, 0), 90, uv=(0, 0, 38, 20)); m.quad("mesh_wire", 3.8, 2.0, (x + 0.004, 2.1, 0), -90, uv=(0, 0, 38, 20)); m.span("paint_yellow", (x - 0.03, 0.15, -1.9), (x + 0.03, 1.1, 1.9), bevel=0.01, grime=0.3)
    m.quad("mesh_wire", 3.8, 2.0, (0, 2.1, 1.93), uv=(0, 0, 38, 20)); m.span("paint_yellow", (-1.9, 0.15, 1.9), (1.9, 1.1, 1.96), bevel=0.01, grime=0.3)
    for x in (-1.2, 1.2):
        m.beam("steel_dark", (x, 3.3, 0), (0, 4.6, 0), (0.12, 0.12))
    m.box("steel_dark", (0.5, 0.4, 0.5), (0, 4.6, 0)); m.rod("steel_dark", (0, 4.6, 0), (0, 30, 0), 0.045, 8, wear=0.3); m.rod("steel_dark", (0.12, 4.6, 0), (0.12, 30, 0), 0.03, 8, wear=0.3); m.box("paint_grey", (0.35, 0.55, 0.15), (-1.7, 1.3, -1.75)); m.cyl("lamp_red", 0.04, 0.03, (-1.7, 1.42, -1.83), euler(x=-90), 12); return m


# ---- Natural things ------------------------------------------------------------------------
for _i, _r in enumerate((0.55, 0.4, 0.75)):
    def _rock(i=_i, r=_r):
        return Mesh().rock("rock_prop", r, (0, r * 0.35, 0), seed=11 + i * 7, detail=3, rough=0.4, squash=(1.1, 0.72, 0.95))
    kit(f"rock_{'abc'[_i]}", collide="hull", far=70)(_rock)


@kit(collide=None, far=28)
def pebbles():
    m = Mesh(); rng = np.random.default_rng(6)
    for i in range(9):
        r = rng.uniform(0.04, 0.13); m.rock("rock_prop", r, (rng.uniform(-.5, .5), r * 0.3, rng.uniform(-.5, .5)), rng.uniform(0, 360), seed=i, detail=1, squash=(1.2, 0.7, 1))
    return m


@kit(collide="hull", far=80)
def boulder():
    return Mesh().rock("rock_prop", 1.3, (0, 0.55, 0), seed=5, detail=4, rough=0.38, squash=(1.2, 0.85, 1.0))


def spike(h, r, seed, down):
    m = Mesh(); n = 14; rng = np.random.default_rng(seed); y = np.linspace(0, h, n); prof = r * (1 - y / h) ** 1.35 * (1 + 0.1 * np.sin(y * 9 + seed)) + 0.004
    s = -1 if down else 1
    path = np.stack([0.05 * np.sin(y * 2 + seed) * y, s * y, 0.05 * np.cos(y * 2.4) * y], 1)
    m.tube("rock_prop", path, prof, 9, bump=0.05 * r / 0.2, seed=seed, wet=0.7); return m


@kit(collide=None, far=50)
def stalactite():
    m = Mesh()
    for h, r, x, z, s in ((1.5, 0.2, 0, 0, 1), (0.8, 0.12, 0.27, 0.1, 2), (0.55, 0.09, -0.16, 0.22, 3), (0.3, 0.06, -0.24, -0.12, 4)):
        m.merge(spike(h, r, s, True), (x, 0.12, z))
    return m


@kit(collide=None, far=50)
def stalactite_thin():
    m = Mesh(); rng = np.random.default_rng(9)
    for i in range(9):
        m.merge(spike(rng.uniform(0.2, 0.9), rng.uniform(0.02, 0.05), i, True), (rng.uniform(-.5, .5), 0.05, rng.uniform(-.3, .3)))
    return m


@kit(collide="hull", far=50)
def stalagmite():
    m = Mesh()
    for h, r, x, z, s in ((1.0, 0.26, 0, 0, 5), (0.5, 0.16, 0.3, 0.12, 6), (0.3, 0.12, -0.24, 0.16, 7)):
        m.merge(spike(h, r, s, False), (x, -0.1, z))
    return m


def shard(m, mat, h, r, pos, rot, n=6, seed=0):
    rng = np.random.default_rng(seed); k = rng.uniform(0.75, 1.15, n); prof = [(r * 0.8, 0), (r, h * 0.12), (r * 0.92, h * 0.78), (0.001, h)]
    v, nrm, idx = [], [], []
    for (r0, y0), (r1, y1) in zip(prof, prof[1:]):
        for i in range(n):
            a0, a1 = 2 * math.pi * i / n, 2 * math.pi * (i + 1) / n; j = (i + 1) % n
            q = np.array([(r0 * k[i] * math.cos(a0), y0, r0 * k[i] * math.sin(a0)), (r0 * k[j] * math.cos(a1), y0, r0 * k[j] * math.sin(a1)), (r1 * k[j] * math.cos(a1), y1, r1 * k[j] * math.sin(a1)), (r1 * k[i] * math.cos(a0), y1, r1 * k[i] * math.sin(a0))])
            nn = np.cross(q[2] - q[0], q[1] - q[0]); nn /= max(np.linalg.norm(nn), 1e-9); b = len(v); v += list(q); nrm += [nn] * 4; idx += [(b, b + 2, b + 1), (b, b + 3, b + 2)]
    m._place(mat, v, nrm, idx, pos, rot, 0.0)


@kit(collide=None, far=60)
def amber_cluster():
    """Resin that welled out of a crack: a few fused lumps and, here and there, a broken spike."""
    m = Mesh(); rng = np.random.default_rng(12)
    for i, (x, z, r) in enumerate(((0, 0, 0.27), (0.24, 0.10, 0.17), (-0.20, 0.17, 0.14), (-0.13, -0.22, 0.19), (0.17, -0.22, 0.10), (0.40, -0.02, 0.08), (-0.38, 0.0, 0.07), (0.05, 0.36, 0.08))):
        m.rock("amber", r, (x, r * 0.18, z), yaw_matrix(rng.uniform(0, 360)), seed=60 + i, detail=2, rough=0.22, squash=(1, rng.uniform(0.6, 1.0), 1))
    for i, (a, t, h) in enumerate(((20, 18, 0.55), (150, 34, 0.36), (260, 24, 0.30))):
        shard(m, "amber", h, h * 0.17, (0.07 * math.sin(math.radians(a)), 0.02, 0.07 * math.cos(math.radians(a))), yaw_matrix(a) @ euler(x=t), 7, i)
    return m


@kit(collide=None, far=50)
def amber_lump():
    m = Mesh(); rng = np.random.default_rng(13)
    for i, (x, z, r) in enumerate(((0, 0, 0.15), (0.13, 0.06, 0.09), (-0.10, 0.10, 0.07))):
        m.rock("amber", r, (x, r * 0.1, z), yaw_matrix(rng.uniform(0, 360)), seed=80 + i, detail=2, rough=0.2, squash=(1, 0.7, 1))
    return m


def mushroom(m, x, z, h, r, lean=(0.0, 0.0), dome=0.6, seg=14):
    """dome: 0.15 flat plate to 1.2 bell. Vertex alpha runs from the crown out to the rim."""
    m.tube("fungus_stem", smooth_path([(x, -0.04, z), (x + lean[0] * 0.3, h * 0.45, z + lean[1] * 0.3), (x + lean[0], h, z + lean[1])], 0.05), [max(0.007, r * 0.16), max(0.005, r * 0.10), max(0.006, r * 0.13)], 7)
    t = np.linspace(0, 1, 7)
    top = [(r * math.sin(a * math.pi / 2), h + r * dome * math.cos(a * math.pi / 2)) for a in t]
    prof = [(r * 0.10, h - r * 0.02), (r * 0.55, h + r * dome * 0.10), (r * 0.97, h - r * 0.05), *top[::-1]]
    rows = np.array(prof); ang = np.linspace(0, 2 * math.pi, seg + 1); wob = 1 + 0.07 * np.sin(ang * 3 + h * 40) + 0.04 * np.sin(ang * 5 + r * 90)
    v = np.array([(x + lean[0] + p[0] * w * math.cos(a), p[1] + lean[0] * 0.6 * p[0] * math.cos(a) + lean[1] * 0.6 * p[0] * math.sin(a), z + lean[1] + p[0] * w * math.sin(a)) for p in rows for a, w in zip(ang, wob)])
    d = np.gradient(rows, axis=0); d[2] = rows[3] - rows[2]; d[1] = rows[2] - rows[0]
    nn = np.array([(-(-dy) * math.cos(a), -dx, dy * math.sin(a)) if False else (dy * math.cos(a), -dx, dy * math.sin(a)) for dx, dy in d for a in ang])
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
    idx = [t for i in range(len(rows) - 1) for k in range(seg) for a in [i * (seg + 1) + k] for t in ((a, a + seg + 1, a + 1), (a + 1, a + seg + 1, a + seg + 2))]
    out = np.repeat(np.clip(rows[:, 0] / r, 0, 1), seg + 1)
    m.add("fungus_cap", v, nn, idx, cavity=out)


@kit(collide=None, far=40)
def fungus():
    """A family: one or two grown ones, several middling, a crowd of buttons round their feet."""
    m = Mesh(); rng = np.random.default_rng(14)
    for n, spread, h0, h1 in ((2, 0.06, 0.26, 0.40), (5, 0.18, 0.11, 0.22), (12, 0.32, 0.03, 0.08)):
        for i in range(n):
            a, d = rng.uniform(0, 2 * math.pi), spread * math.sqrt(rng.uniform(0.15, 1)); h = rng.uniform(h0, h1)
            mushroom(m, d * math.cos(a), d * math.sin(a), h, h * rng.uniform(0.34, 0.62), (math.cos(a) * h * 0.25, math.sin(a) * h * 0.25), rng.uniform(0.3, 0.9), 14 if h > 0.1 else 8)
    return m


@kit(collide=None, far=50)
def fungus_tall():
    m = Mesh(); rng = np.random.default_rng(24)
    for x, z, h, r in ((0, 0, 0.95, 0.34), (0.32, 0.16, 0.62, 0.22), (-0.26, 0.22, 0.48, 0.20), (-0.08, -0.30, 0.30, 0.15), (0.24, -0.22, 0.20, 0.09), (-0.42, -0.06, 0.14, 0.07)):
        mushroom(m, x, z, h, r, tuple(rng.uniform(-0.12, 0.12, 2)), rng.uniform(0.22, 0.45), 20)
    return m


@kit(collide=None, far=40)
def fungus_shelf():
    """Brackets for walls and trunks: grows along +Y of its anchor, plates level when the anchor is a wall."""
    m = Mesh(); rng = np.random.default_rng(15)
    for i in range(7):
        r = rng.uniform(0.07, 0.24); s = Mesh(); mushroom(s, 0, 0, 0.0, r, (0, 0), rng.uniform(0.12, 0.25), 14)
        m.merge(s, (rng.uniform(-.28, .28), 0.02, rng.uniform(-.32, .32)), euler(x=rng.uniform(65, 85), y=rng.uniform(-25, 25)))
    return m


def feet(name):
    """Where each mushroom of a cluster is rooted, and how far from the rock that may be: a plate still holds by half of its rim."""
    m = PIECES[name][0]()
    for stem, cap in zip(m.parts["fungus_stem"], m.parts["fungus_cap"]):
        foot, r = stem[0][:7].mean(0), np.ptp(cap[0], axis=0).max() / 2
        yield foot, 0.5 * r if np.linalg.norm(cap[0].mean(0) - foot) < 0.5 * r else 0.0


@kit(collide=None, far=40)
def roots():
    m = Mesh(); rng = np.random.default_rng(16)
    for i in range(7):
        p = [np.array([rng.uniform(-.2, .2), 0.05, rng.uniform(-.2, .2)])]
        for k in range(6):
            p.append(p[-1] + (rng.uniform(-.16, .16), -rng.uniform(0.12, 0.34), rng.uniform(-.16, .16)))
        m.tube("root", smooth_path(p, 0.12), [rng.uniform(0.02, 0.045), 0.015, 0.003], 6, bump=0.006, seed=i)
    return m


@kit(collide=None, far=45)
def growth():
    """Swollen organic lumps and strands; the parasites' work."""
    m = Mesh(); rng = np.random.default_rng(17)
    for i in range(7):
        r = rng.uniform(0.07, 0.24); a = rng.uniform(0, 2 * math.pi); d = rng.uniform(0, 0.42); m.rock("flesh_prop", r, (d * math.cos(a), r * 0.25, d * math.sin(a)), seed=i + 30, detail=2, rough=0.12, squash=(1, 0.7, 1), wet=0.9)
    for i in range(9):
        a = rng.uniform(0, 2 * math.pi); l = rng.uniform(0.5, 1.1); m.tube("flesh_prop", smooth_path([(0, 0.08, 0), (0.45 * l * math.cos(a), 0.05, 0.45 * l * math.sin(a)), (l * math.cos(a + 0.3), 0.0, l * math.sin(a + 0.3))], 0.1), [0.05, 0.025, 0.006], 6, bump=0.008, seed=i, wet=0.9)
    return m


@kit(collide=None, far=45)
def egg_sacs():
    m = Mesh(); rng = np.random.default_rng(18)
    for i in range(11):
        r = rng.uniform(0.06, 0.17); a, d = rng.uniform(0, 2 * math.pi), rng.uniform(0, 0.34); m.rock("sac", r, (d * math.cos(a), r * 0.75, d * math.sin(a)), seed=i, detail=2, rough=0.04, squash=(1, 1.25, 1), wet=1)
    return m


@kit(collide=None, far=40)
def kelp():
    m = Mesh(); rng = np.random.default_rng(19)
    for i in range(6):
        a = rng.uniform(0, 2 * math.pi); p = [(0, 0.02, 0)] + [((k + 1) * 0.17 * math.cos(a + 0.3 * math.sin(k)), 0.02 + 0.012 * (k % 2), (k + 1) * 0.17 * math.sin(a + 0.3 * math.sin(k))) for k in range(5)]
        m.tube("kelp", smooth_path(p, 0.1), [0.03, 0.05, 0.01], 6, squash=0.18, wet=1)
    return m


def rib(radius=6.0, thick=0.75, sweep=(8, 172), lean=0.12, seed=1):
    """A pale arch: one great rib, thickest at the foot, faintly ridged."""
    t = np.radians(np.linspace(*sweep, 64)); m = Mesh()
    p = np.stack([radius * np.cos(t), radius * 1.12 * np.sin(t), lean * radius * np.sin(t) ** 2], 1)
    u = np.linspace(0, 1, 64); r = thick * (0.62 + 0.45 * np.abs(2 * u - 1) ** 1.5) * (1 + 0.025 * np.sin(u * 90))
    m.tube("bone", p, r, 22, squash=0.62, bump=thick * 0.09, seed=seed); return m


@kit(collide="mesh")
def pale_arch():
    return rib()


@kit(collide="mesh")
def pale_rib():
    """Half of one, for walls."""
    return rib(5.0, 0.6, (5, 100), 0.1, 3)


@kit(collide="hull", far=60)
def rubble():
    m = Mesh(); rng = np.random.default_rng(20)
    for i in range(26):
        slab = i % 4 == 0
        r = rng.uniform(0.10, 0.40) * (1 - i / 38); a, d = rng.uniform(0, 2 * math.pi), rng.uniform(0, 0.95) ** 0.8
        m.rock("concrete" if slab else "rock_prop", r * (1.25 if slab else 1.0), (d * math.cos(a), r * 0.25 + max(0, 0.42 - d * 0.5) * rng.uniform(0.3, 1), d * math.sin(a)), euler(rng.uniform(-35, 35), rng.uniform(0, 360), rng.uniform(-35, 35)), seed=60 + i, detail=2, rough=0.62, facet=1.5,
            squash=(1.2, 0.3, 0.85) if slab else (rng.uniform(0.8, 1.35), rng.uniform(0.55, 0.9), rng.uniform(0.7, 1.1)), grime=0.25)
    for i in range(4):
        a = rng.uniform(0, 2 * math.pi); m.rod("rust", (0.3 * math.cos(a), 0.1, 0.3 * math.sin(a)), (0.9 * math.cos(a), rng.uniform(0.4, 0.9), 0.9 * math.sin(a)), 0.012, 5)
    return m


@kit(collide=None, far=40)
def debris():
    m = Mesh(); rng = np.random.default_rng(21)
    for i in range(14):
        m.box(["steel", "paint_grey", "wood", "rubber", "paper"][i % 5], (rng.uniform(.05, .3), rng.uniform(.01, .04), rng.uniform(.05, .2)), (rng.uniform(-.7, .7), 0.025, rng.uniform(-.7, .7)), euler(rng.uniform(-9, 9), rng.uniform(0, 360), rng.uniform(-9, 9)), bevel=0.004)
    return m


if __name__ == "__main__":
    for _n in PIECES:
        _m, _c, _f = build(_n)
        _lo, _hi = _m.bounds()
        print(f"{_n:18} {_hi[0] - _lo[0]:6.2f} x {_hi[1] - _lo[1]:6.2f} x {_hi[2] - _lo[2]:6.2f} m  {_m.count():6} triangles")
