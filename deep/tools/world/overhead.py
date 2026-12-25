"""Ceilings, corner posts and the floors of steel and concrete, made like fittings.py and out of its parts: drawn as a wall lying down, then turned.
Cells are dealt with any quarter turn (cavekit.py), so nothing may run off the edge of a cell but the beams: pipes and ducts come out of the
slab and go back into it. Heights are those of the pieces they stand in for: the slab is 0.30 under the storey line, 0.22 under ceil_pipe."""
import math

import numpy as np

import fittings as F
from fittings import BARE, CONCRETE, CREAM, RUST, TEAL, bolt, plain, sheet, wave
from solids import Mesh, euler, fillet, smooth_path

GREY, TREAD, GRATING, HAZARD = "mat_steel_painted_grey", "mat_steel_tread", "mat_grating", "mat_hazard"
UP, DOWN = euler(x=90), euler(x=-90)
FLOOR = .2      # how far a floor's own wall line lies under its top


def laid(m, overhead):
    """A wall drawn round (0, 0) becomes a ceiling, what stood out from it hanging down, or a floor."""
    out = Mesh()
    r = DOWN if (DOWN @ np.array([0, 0, -1.]))[1] < 0 else UP
    if not overhead:
        r = UP if r is DOWN else DOWN
    out.merge(F.front(m, foot=False), (0, 0 if overhead else -FLOOR, 0), r)
    return out


def shifted(m, dy):
    out = Mesh(); out.merge(m, (0, dy, 0)); return out


# ---- Ceilings ----------------------------------------------------------------------------------
def girder(m, y, slab, foot=.505, wide=.105, seed=0, half=False):
    """A painted I-beam along x under the slab, its paint coming off where the damp sits. half: the next cell brings the other half."""
    s = np.sign(y) if half else 0
    lo, hi = (y - wide, y + wide) if not half else sorted((y, y - s * wide))
    n = 25
    x = np.linspace(-2, 2, n)
    for a, b, d0, d1 in ((lo, hi, foot - .020, foot), (lo, hi, slab - .01, slab + .014)):
        X, Y = np.meshgrid(x, [a, a + .004, b - .004, b], indexing="ij")
        worn = np.clip(wave(X, Y, seed, .9, 3) - .55, 0, 1) + .55 * (np.abs(Y - (a + b) / 2) > (b - a) / 2 - .002)
        sheet(m, GREY, np.stack([X, Y, 0 * X - d1], -1), wear=worn, grime=.22 + .3 * np.clip(wave(X, Y, seed + 1, 1.3, 3), 0, 1), runs=np.clip(.55 * np.clip(wave(X, Y, seed + 2, .7, 3) - .5, 0, 1) * 2, 0, .85))
        for e, o in ((a, -1), (b, 1)):
            P = np.stack([np.stack([x, 0 * x + e, 0 * x - d], -1) for d in (d0, d1)], 1)
            sheet(m, GREY, P, wear=.5, grime=.35, out=(0, o, 0))
        X, Y = np.meshgrid(x[::3], [a, b], indexing="ij"); sheet(m, GREY, np.stack([X, Y, 0 * X - d0], -1), wear=0, grime=.85, out=(0, 0, 1))
    web = [(y - s * .006, -s)] if half else [(y - .006, -1), (y + .006, 1)]
    for e, o in web:
        P = np.stack([np.stack([x, 0 * x + e, 0 * x - d], -1) for d in np.linspace(slab, foot - .015, 4)], 1)
        w = np.array([.75, .35, .25, .65])[None] * np.ones((n, 1))
        sheet(m, GREY, P, wear=.05, grime=w, runs=np.clip(.8 * np.clip(wave(P[..., 0], P[..., 2], seed + 3, .6, 3) - .35, 0, 1), 0, .85), out=(0, o, 0))
    # Splice plates, and stiffeners between the flanges
    for x0 in (-1.94, 1.94) if half else (-1.0, 1.0):
        for e, o in web:
            m.span(GREY, (x0 - .006, min(e, e + o * (wide - .012)), -foot + .018), (x0 + .006, max(e, e + o * (wide - .012)), -slab - .012), bevel=.002, wear=.6, grime=.45)
    for x0 in np.arange(-1.85, 1.9, .74):
        for yy in ([y - s * .07] if half else [y - .07, y + .07]):
            bolt(m, x0, yy, foot - .0005, .012)


def deck(m, slab, seed, spots=(), boards=.32, hole=None, x0=-2, x1=2):
    """The slab from below: board marks, tide marks where water stood on the other side, and maybe a place where it has let go of its bars."""
    F.poured(m, CONCRETE, x0, x1, -2, 2, slab, seed=seed, board=boards, hole=hole)
    v, n, c, uv, i = m.parts[CONCRETE][-1]
    for x, y, r in spots:
        q = np.hypot(v[:, 0] - x, v[:, 1] - y) / r + .30 * wave(v[:, 0], v[:, 1], seed + 5, r * 1.3, 3)
        c[:, 1] = np.clip(c[:, 1] + .20 * (q < 1) + .55 * np.exp(-((q - 1) / .16) ** 2), 0, 1); c[:, 2] = np.clip(c[:, 2] + .35 * np.clip(1 - q * 1.6, 0, 1), 0, 1)


def frame(m, slab, seed):
    """Beams round the edge, half of each, and the shade they throw on the slab beside them."""
    girder(m, -2, slab, seed=seed, half=True); girder(m, 2, slab, seed=seed + 1, half=True)
    side = Mesh(); girder(side, -2, slab, seed=seed + 2, half=True); girder(side, 2, slab, seed=seed + 3, half=True)
    # Cut back where the other pair passes
    for items in side.parts.values():
        for v, *_ in items:
            v[:, 0] *= 1.888 / 2
    m.merge(side, rot=euler(z=90))


def rose(m, mat, x, y, d, r):
    """The collar where a pipe goes into the slab."""
    m.lathe(mat, [(r, 0), (r * 1.7, 0), (r * 1.7, .010), (r, .010)], (x, y, -d), euler(x=-90), 16, wear=.7, grime=.35)


def dropped(m, mat, y, d, r, x0, x1, slab, joints=(), seg=14):
    """A pipe that comes out of the slab, runs along x at depth d and goes back."""
    m.tube(mat, fillet([(x0, y, -slab + .03), (x0, y, -d), (x1, y, -d), (x1, y, -slab + .03)], r * 2.4, 6), r, seg, grime=.28, wear=.12)
    for x in (x0, x1):
        rose(m, "steel_galv", x, y, slab, r)
    for x in joints:
        F.flange(m, mat, (x, y, -d), (1, 0, 0), r)


def hanger(m, x, lo, hi, d, slab):
    """A channel on two rods."""
    m.span(BARE, (x - .020, lo, -d), (x + .020, hi, -d + .034), bevel=.004, wear=.7, grime=.3)
    for y in (lo + .025, hi - .025):
        m.rod("steel_galv", (x, y, -d + .02), (x, y, -slab + .01), .006, 6, wear=.3, grime=.3); m.cyl("steel_galv", .013, .010, (x, y, -d - .010), euler(x=90), 6, bevel=.002, wear=.8)


def lead(m, slab, path, r=.010):
    F.conduit(m, [(x, y, -slab - .012) for x, y in path], r, step=.9)


def ceil_panel(v=0):
    m = Mesh(); s = .30
    if v == 1:
        # Ribbed sheet laid as lost shuttering, one end of it gone to rust
        F.corrugated(m, GREY, -1.90, 1.90, -1.90, 1.90, lo=.262, hi=.304, pitch=.19, seed=310, dents=2)
        girder(m, 0, .27, foot=.44, wide=.07, seed=311)
        lead(m, s, [(-1.9, .62), (1.05, .62), (1.05, 1.9)]); F.junction(m, 1.05, .62, s, .11, .11)
    elif v == 2:
        deck(m, s, 320, ((.9, -.5, .75), (-1.1, 1.0, .5)), hole=(.75, -.62, .42))
        for y in (-.02,):
            girder(m, y, s, foot=.44, wide=.07, seed=321)
        lead(m, s, [(-1.9, 1.2), (1.9, 1.2)])
    else:
        deck(m, s, 300, ((-.7, .9, .85),))
        girder(m, 0, s, foot=.44, wide=.07, seed=301)
        lead(m, s, [(-1.9, -.95), (-.45, -.95), (-.45, -.30)]); F.junction(m, -.45, -.25, s, .12, .12)
        lead(m, s, [(-.38, -.25), (1.9, -.25)])
    frame(m, s if v != 1 else .27, 330 + 7 * v)
    return laid(m, True)


def ceil_light(v=0):
    """The trough of a tube lamp, hung from the slab; its two tubes are ceil_light_tube."""
    m = Mesh(); s = .30; W = "mat_steel_painted_cream"
    deck(m, s, 340 + v, ((1.2, -1.0, .6), (-1.25, .8, .45)) if v else ((-1.2, -.9, .7),))
    for x in (-1.12, 1.12):
        side = Mesh(); girder(side, x, s, foot=.44, wide=.07, seed=341 + int(x > 0) + 3 * v); m.merge(side, rot=euler(z=90))
    # Along y: the reflector bent out of one sheet, its ends, the wire guard, two straps and the lead
    prof = np.array([(-.352, .372), (-.346, .366), (-.262, .318), (-.10, .314), (0, .312), (.10, .314), (.262, .318), (.346, .366), (.352, .372)])
    ys = np.linspace(-1.52, 1.52, 13); wob = .004 * wave(ys, ys * 0, 350 + v, .8, 2)
    P = np.stack([np.stack([np.full(13, x), ys, -(d + wob * (abs(x) > .3))], -1) for x, d in prof], 0)
    k = np.abs(prof[:, 0])[:, None] * np.ones((1, 13))
    sheet(m, W, P, wear=.55 * (k > .345) + .06, grime=.10 + .30 * np.clip(np.abs(P[..., 1]) - 1.2, 0, 1) + .25 * (k < .05), runs=.35 * (np.abs(P[..., 1]) > 1.40))
    for s0 in (-1, 1):
        out = np.stack([np.stack([np.full(13, s0 * x), ys, np.full(13, -d)], -1) for x, d in ((.352, .372), (.358, .368), (.270, .300))], 0)
        sheet(m, W, out, wear=.35, grime=.35, out=(s0, 0, .4))
        m.span(W, (-.352, s0 * 1.52 - .006, -.374), (.352, s0 * 1.52 + .006, -.300), bevel=.003, wear=.7, grime=.25)
        for x in (-.1, .1):  # what holds the tubes
            m.span("plastic_beige", (x - .030, s0 * 1.44 - .020, -.335), (x + .030, s0 * 1.44 + .020, -.300), bevel=.004, grime=.3)
        m.span(BARE, (-.37, s0 * .95 - .014, -.379), (.37, s0 * .95 + .014, -.3735), bevel=.002, wear=.8, grime=.2)
        for x in (-.365, .365):
            m.rod("steel_galv", (x, s0 * .95, -.378), (x, s0 * .95, -.30), .005, 6); bolt(m, x, s0 * .95, .378, .009)
    for x in (-.22, 0, .22):
        m.rod(BARE, (x, -1.50, -.372), (x, 1.50, -.372), .0035, 5, wear=.6)
    F.junction(m, .0, 1.66, s, .12, .10); lead(m, s, [(.0, 1.70), (.0, 1.90)]); lead(m, s, [(.06, 1.66), (.95, 1.66), (.95, 1.9)])
    frame(m, s, 360 + 7 * v)
    return laid(m, True)


def ceil_pipe(v=0):
    """Plant overhead. 0: a duct, two pipes and a tray of cables; 1: a big lagged pipe and small ones, the tray on the other side."""
    m = Mesh(); s = .22
    F.corrugated(m, GREY, -1.92, 1.92, -1.92, 1.92, lo=.182, hi=.222, pitch=.192, seed=370 + v, dents=1) if v else deck(m, s, 372, ((-.9, -1.1, .7), (1.0, .7, .5)))
    for y in (-1, 1):
        girder(m, y, s, foot=.50, wide=.09, seed=373 + y + 5 * v)
    side = Mesh()       # runs across the girders, along their y
    if v == 0:
        # Duct, folded at its seams, its mouth boards turned up into the slab
        x0, x1, a, b, top, d = -1.80, 1.80, -1.32, -.66, .56, .90
        for q0, q1 in zip(np.arange(x0, x1 - .1, .9), np.arange(x0, x1 - .1, .9) + .9):
            for (ya, yb, da, db, o) in ((a, b, d, d, (0, 0, -1)), (a, a, top, d, (0, -1, 0)), (b, b, top, d, (0, 1, 0))):
                t = np.linspace(0, 1, 7); X, T = np.meshgrid(np.linspace(q0 + .012, q1 - .012, 7), t, indexing="ij")
                puff = .010 * np.sin(np.pi * T) * np.sin(np.pi * (X - q0) / .9) + .004 * wave(X, T, 380 + int(q0 * 10), .5, 3) * np.sin(np.pi * T)
                P = np.stack([X, ya + (yb - ya) * T + puff * o[1], -(da + (db - da) * T) + puff * o[2]], -1)
                sheet(side, GREY, P, wear=.06 + .5 * ((T < .01) | (T > .99)), grime=.20 + .25 * np.clip(wave(X, T, 384, .8, 3), 0, 1), runs=np.clip(.7 * np.clip(wave(X, T, 385 + int(q0 * 7), .5, 3) - .4, 0, 1), 0, .8), out=o)
        for x in np.arange(x0, x1 + .01, .9):
            for lo, hi in (((x - .016, a - .022, -d - .022), (x + .016, b + .022, -d + .004)), ((x - .016, a - .022, -d - .022), (x + .016, a + .004, -top)), ((x - .016, b - .004, -d - .022), (x + .016, b + .022, -top))):
                side.span("steel_galv", lo, hi, bevel=.003, wear=.6, grime=.3)
        for x in (x0, x1):  # up into the slab at either end
            side.span(GREY, (min(x, x - np.sign(x) * .30), a, -top - .02), (max(x, x - np.sign(x) * .30), b, -s + .01), bevel=.006, wear=.4, grime=.35)
            plain(side, GREY, (x - .004, a, -d), (x + .004, b, -top), .1, .4)
        plain(side, GREY, (x0, a, -top), (x1, b, -top + .006), 0, .8)
        F.louvre(side, GREY, -.42, .42, -1.21, -.77, d + .004, 8)
        for x in (-1.22, 1.22):
            hanger(side, x, a - .07, b + .07, d + .058, s)
        dropped(side, TEAL, .16, .62, .055, -1.70, 1.62, s, (-.4,)); dropped(side, RUST, .36, .60, .038, -1.55, 1.74, s, (.7,)); dropped(side, "mat_brass", .50, .585, .016, -1.35, 1.35, s, seg=10)
        ty = 1.36
    else:
        side.tube("fabric_white", [(x, -.98, -.66) for x in np.linspace(-1.42, 1.42, 24)], .150, 18, bump=.006, seed=9, grime=.45)
        dropped(side, TEAL, -.98, .66, .105, -1.68, 1.68, s, (-1.50, 1.50), 18)
        for x in np.arange(-1.3, 1.31, .325):
            side.lathe("steel_galv", [(.1515, -.009), (.155, -.009), (.155, .009), (.1515, .009)], (x, -.98, -.66), F.look_basis((1, 0, 0)), 18, wear=.8)
        dropped(side, RUST, -.62, .60, .040, -1.55, 1.70, s, (.35,)); dropped(side, TEAL, .22, .57, .030, -1.72, 1.50, s, (-.9,))
        for x in (-1.12, 1.12):
            hanger(side, x, -1.22, -.50, .855, s)
        ty = 1.02
    # A cable tray, cables lying in it and dropping back at its ends
    for x in np.arange(-1.55, 1.6, .22):
        side.span("steel_galv", (x - .012, ty - .235, -.625), (x + .012, ty + .235, -.613), bevel=.002, wear=.6, grime=.3)
    for q in (-.245, .245):
        side.span("steel_galv", (-1.66, ty + q - .006, -.632), (1.66, ty + q + .006, -.555), bevel=.003, wear=.6, grime=.25)
    for i, (q, mat, r) in enumerate(((-.17, "rubber", .024), (-.10, "rubber", .017), (-.03, "cable_red", .012), (.03, "rubber", .024), (.105, "rubber", .020), (.17, "cable_yellow", .011))):
        e0, e1 = 1.74 - .03 * (i % 3), 1.74 - .04 * ((i + 1) % 3)
        mid = [(x, ty + q + .012 * math.sin(x * 3.1 + i * 1.7), -.610 + r) for x in np.linspace(-1.45, 1.45, 8)]
        side.tube(mat, smooth_path([(-e0, ty + q * .8, -s + .02), (-e0 + .02, ty + q * .9, -.48), *mid, (e1 - .02, ty + q * .9, -.48), (e1, ty + q * .8, -s + .02)], .10), r, 7, grime=.35)
    for x in (-1.0, .9):
        hanger(side, x, ty - .29, ty + .29, .664, s)
    m.merge(side, rot=euler(z=90))
    frame(m, s, 390 + 7 * v)
    return laid(m, True)


# ---- Corner posts ------------------------------------------------------------------------------
def corner(v=0, upper=False):
    """Fills the angle between two walls: a poured post with its arris in rolled angle. v 1 has a rain pipe standing before it."""
    m = Mesh(); q, r = .425, .012
    ys = np.r_[0 if upper else .235, np.linspace(.32, 3.45, 12), 3.56]
    for flip in (0, 1):
        t = np.array([0, .10, .20, .30, q - .07, q - .066])
        T, Y = np.meshgrid(t, ys, indexing="ij")
        d = q + .003 * np.sin(np.floor(Y / .31) * 5.1) + .002 * wave(T, Y, 400 + flip + 2 * v, .5, 3)
        P = np.stack([-T, Y, -d], -1) if not flip else np.stack([-d, Y, -T], -1)
        sheet(m, CONCRETE, P, grime=.14 + .4 * np.clip(1 - Y / .7, 0, 1) * (not upper), out=(0, 0, -1) if not flip else (-1, 0, 0))
    # The angle: two flanges, bolted through
    top = 3.50 if upper else 1.34
    lo = 0 if upper else .235
    mat = BARE if upper else HAZARD
    m.span(mat, (-q - .012, lo, -q - .012), (-q + .072, top, -q - .002), bevel=.004, wear=.8, grime=.15); m.span(mat, (-q - .012, lo, -q - .012), (-q - .002, top, -q + .072), bevel=.004, wear=.8, grime=.15)
    for y in np.arange(lo + .16, top - .05, .39 if not upper else .62):
        bolt(m, -q + .040, y, q + .0115, .010)
        side = Mesh(); bolt(side, q - .040, y, q + .0115, .010); m.merge(side, rot=90)
    if not upper:
        m.span(BARE, (-q - .012, top, -q - .012), (-q + .072, 3.5, -q - .002), bevel=.004, wear=.6, grime=.25); m.span(BARE, (-q - .012, top, -q - .012), (-q - .002, 3.5, -q + .072), bevel=.004, wear=.6, grime=.25)
        # Its foot, like the walls' kerbs
        for flip in (0, 1):
            k = Mesh(); F.kerb(k, CONCRETE, -.455, 0, 0, .235, .455, seed=410 + flip + v, back=0)
            m.merge(k, rot=None) if not flip else m.merge(k, scale=(-1, 1, 1), rot=90)
    m.span(BARE, (-.45, 3.48, -.45), (0, 3.58, 0), bevel=.006, wear=.6, grime=.25)
    m.span(CONCRETE, (-.46, 3.58, -.46), (0, 4, 0), bevel=.02, wear=0, grime=.3)
    if v == 1:
        # Rain water from the floor above; it has never all stayed inside
        x, z, a, b = -q - .052, -.432, (.0 if upper else .20), 4.0
        m.tube(RUST, [(x, y, z) for y in np.linspace(a, b, 5)], .040, 14, grime=.35, wear=.15)
        for y in ((.9, 2.5) if not upper else (.7, 2.4)):
            m.lathe(RUST, [(.040, -.05), (.052, -.05), (.052, .05), (.040, .05)], (x, y, z), seg=14, wear=.5, grime=.35)
            m.span(BARE, (x + .02, y - .15, z + .012), (-q + .002, y - .115, z + .085), bevel=.003, wear=.7, grime=.3)
            m.lathe(BARE, [(.041, -.018), (.0455, -.018), (.0455, .018), (.041, .018)], (x, y - .132, z), seg=14, wear=.8)
        if not upper:
            m.tube(RUST, fillet([(x, .24, z), (x, .10, z), (x - .10, .055, z)], .05, 4), .040, 14, grime=.5, wear=.2)
    return m


# ---- Floors ------------------------------------------------------------------------------------
def trodden(X, Z, seed):
    """Where boots have gone: bare and bright down the middle, dull at the edges."""
    return np.clip(.55 - .45 * np.abs(X + .25 * wave(Z, Z * 0, seed, 3.5, 2)) + .30 * wave(X, Z, seed + 1, 1.0, 3), 0, 1)


def tread(m, x0, x1, y0, y1, seed, bent=None, screws=True):
    """A sheet of chequer plate at floor height, rolled edge, held by countersunk screws. bent: x, y, how far that corner has come up."""
    g = .004
    x0, x1, y0, y1 = x0 + g, x1 - g, y0 + g, y1 - g
    e = [0, .003, .012]; k = [.010, .0008, 0]
    nx, ny = max(3, int((x1 - x0) / .22)), max(3, int((y1 - y0) / .22))
    xs, ys = np.r_[x0 + np.array(e), np.linspace(x0 + .06, x1 - .06, nx), x1 - np.array(e[::-1])], np.r_[y0 + np.array(e), np.linspace(y0 + .06, y1 - .06, ny), y1 - np.array(e[::-1])]
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    back = np.maximum(np.r_[k, np.zeros(nx), k[::-1]][:, None], np.r_[k, np.zeros(ny), k[::-1]][None])
    D = FLOOR - back - .0025 * np.clip(-wave(X, Y, seed, 1.1, 2), 0, 1)
    edge = np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y])
    if bent:
        D = D + bent[2] * np.clip(1 - np.hypot(X - bent[0], Y - bent[1]) / .55, 0, 1) ** 1.6
    walked = trodden(X, Y, seed + 3)
    sheet(m, TREAD, np.stack([X, Y, -D], -1), wear=np.clip(.70 * walked + .8 * (edge < .004), 0, 1), grime=np.clip(.45 - .35 * walked + .45 * np.clip(1 - edge / .10, 0, 1), 0, 1), runs=np.clip(.75 * np.clip(1 - edge / .16, 0, 1) * np.clip(wave(X, Y, seed + 5, .6, 3) + .1, 0, 1), 0, .8))
    if screws:
        for x in (x0 + .07, x1 - .07):
            for y in np.linspace(y0 + .07, y1 - .07, 4):
                if not bent or math.hypot(x - bent[0], y - bent[1]) > .3:
                    m.lathe(BARE, [(.015, .0015), (.013, .003), (.004, .003), (.004, .0005), (0, .0005)], (x, y, -FLOOR), euler(x=-90), 10, wear=.8, grime=.2)


def floor_plate(v=0):
    m = Mesh(); plain(m, "steel_dark", (-2, -2, -FLOOR + .15), (2, 2, -FLOOR + .016))
    if v == 0:
        cells = ((-2, 0, -2, 0), (0, 2, -2, 0), (-2, 0, 0, 2), (0, 2, 0, 2))
    elif v == 1:
        cells = ((-2, 0, -2, .7), (-2, 0, .7, 2), (0, 2, -2, -.6), (0, 1.1, -.6, .6), (1.1, 2, -.6, .6), (0, 2, .6, 2))
    else:
        cells = ((-2, -.7, -2, 2), (-.7, .7, -2, 0), (-.7, .7, 0, 2), (.7, 2, -2, 2))
    for i, c in enumerate(cells):
        hatch = v == 1 and i == 3
        tread(m, *c, 420 + 10 * v + i, bent=(c[0], c[3], .013) if (v, i) == (2, 1) else None, screws=not hatch)
        if hatch:
            # A way down to the cables: frame, sunk ring, two hinges
            x0, x1, y0, y1 = c
            for a, b in (((x0, y0), (x1, y0 + .022)), ((x0, y1 - .022), (x1, y1)), ((x0, y0), (x0 + .022, y1)), ((x1 - .022, y0), (x1, y1))):
                m.span(BARE, (*a, -FLOOR - .003), (*b, -FLOOR + .02), bevel=.002, wear=.9, grime=.2)
            cx, cy = (x0 + x1) / 2, y1 - .16
            plain(m, "steel_dark", (cx - .075, cy - .045, -FLOOR - .0012), (cx + .075, cy + .045, -FLOOR + .01), 0, .9)
            a = np.linspace(0, 6.283, 17)[:-1]; m.tube(BARE, np.stack([cx + .058 * np.cos(a), cy + .030 * np.sin(a), np.full(16, -FLOOR - .003)], 1), .0045, 6, closed=True, wear=.8)
            for x in (x0 + .22, x1 - .22):
                m.rod(BARE, (x - .05, y0 + .011, -FLOOR - .004), (x + .05, y0 + .011, -FLOOR - .004), .008, 8, wear=.8)
    return laid(m, False)


def drain(m, seed):
    """The channel down the middle that every concrete cell shares, a flat bar gone from its grating here and there."""
    rng = np.random.default_rng(seed)
    plain(m, "steel_dark", (-.135, -2, -FLOOR + .10), (.135, 2, -FLOOR + .06), 0, 1)
    for s in (-1, 1):
        a, b = sorted((s * .130, s * .158)); m.span(BARE, (a, -2, -FLOOR - .001), (b, 2, -FLOOR + .05), bevel=.003, wear=.8, grime=.3)
    for y in np.arange(-1.9375, 2, .0625):
        if rng.random() < .97:
            m.box(GRATING, (.262, .009, .026), (0, y + rng.normal(0, .002), -FLOOR + .0145), euler(z=rng.normal(0, .5)), bevel=.002, wear=.6, grime=.3)
    for x in (-.07, .07):
        m.span(GRATING, (x - .004, -1.99, -FLOOR + .006), (x + .004, 1.99, -FLOOR + .014), bevel=.0015, wear=.4, grime=.4)


def floor_concrete(v=0):
    """Two bays either side of the drain, their joints knocked about. 1: a trench filled in later; 2: a crack, and a corner that has broken up."""
    m = Mesh(); plain(m, "steel_dark", (-2, -2, -FLOOR + .15), (2, 2, -FLOOR + .05))
    rng = np.random.default_rng(440 + v)
    for bay, (x0, x1) in enumerate(((-2, -.158), (.158, 2))):
        for row, (y0, y1) in enumerate(((-2, 0), (0, 2))):
            seed = 450 + 20 * v + 4 * bay + row
            xs, ys = x0 + (x1 - x0) * np.r_[0, .002, .012, np.linspace(.05, .95, 13), .988, .998, 1], y0 + 2 * np.r_[0, .002, .012, np.linspace(.05, .95, 14), .988, .998, 1]
            X, Y = np.meshgrid(xs, ys, indexing="ij")
            edge = np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y])
            along = np.where(np.minimum(X - x0, x1 - X) < np.minimum(Y - y0, y1 - Y), Y, X)
            chip = np.clip(wave(along, along * 0 + seed, seed, .45, 3) - .62, 0, 1)
            D = FLOOR - .006 * (edge < .001) - .0016 * np.clip(1 - edge / .012, 0, 1) - .014 * chip * np.clip(1 - edge / .05, 0, 1) - .0015 * np.clip(-wave(X, Y, seed + 1, 1.4, 2), 0, 1)
            if v == 2 and bay == 1 and row == 0:
                q = np.clip((1 - np.hypot(X - x1, Y - y0) / .62 - .25 * wave(X, Y, seed + 2, .3, 3)) * 4, 0, 1); D = D - q * (.012 + .008 * wave(X, Y, seed + 4, .12, 3) ** 2)
            else:
                q = 0 * X
            walked = trodden(X - np.sign(x0 + x1) * 1.0, Y, seed + 5)
            sheet(m, CONCRETE, np.stack([X, Y, -D], -1), grime=np.clip(.22 - .16 * walked + .55 * np.clip(1 - edge / .035, 0, 1) + .22 * np.clip(wave(X, Y, seed + 6, .8, 3) - .2, 0, 1) + .35 * q, 0, 1), wear=.30 * walked)
    def crack(points, seed):
        p = smooth_path([(x, y, 0) for x, y in points], .05)
        t = np.linspace(0, 1, len(p)); p = p + np.stack([.016 * wave(t * 9, t * 0, seed, 1.0, 3), .016 * wave(t * 9, t * 0, seed + 1, 1.0, 3), 0 * t], 1)
        d = np.gradient(p, axis=0); side = np.stack([-d[:, 1], d[:, 0]], 1); side /= np.linalg.norm(side, axis=1, keepdims=True)
        w = (.0022 + .0016 * np.abs(wave(t * 6, t * 0, seed + 2, 1.0, 2))) * np.clip(np.minimum(t, 1 - t) * 12, .15, 1)
        q = np.stack([np.c_[p[:, :2] - side * w[:, None], np.full(len(p), -FLOOR - .0006)], np.c_[p[:, :2] + side * w[:, None], np.full(len(p), -FLOOR - .0006)]], 1)
        sheet(m, "steel_dark", q, grime=1)
    if v == 1:
        X, Y = np.meshgrid(np.linspace(-2, -.16, 12), np.r_[.62, .632, np.linspace(.70, .98, 3), 1.048, 1.06], indexing="ij")
        ragged = .02 * wave(X, X * 0 + 3, 470, .5, 3) * np.where(Y < .84, 1, -1) * (np.abs(Y - .84) > .15)
        hump = .0055 * np.clip((.22 - np.abs(Y - .84)) / .05, 0, 1) ** .5 + .0012 * wave(X, Y, 471, .25, 3) - .003 * (np.abs(Y - .84) > .215)
        sheet(m, "concrete", np.stack([X, Y + ragged, -(FLOOR + hump)], -1), grime=.12 + .5 * (np.abs(Y - .84) > .17))
        crack([(.16, -1.1), (.7, -.9), (1.2, -1.02), (2, -.7)], 474)
    elif v == 2:
        crack([(-2, -.4), (-1.3, -.62), (-.9, -.35), (-.16, -.5)], 478); crack([(-1.0, -.42), (-.85, .3), (-1.1, .9), (-.95, 2)], 481)
    else:
        crack([(.9, 2), (.8, 1.4), (1.05, .8), (.95, .1)], 484)
    drain(m, 490 + v)
    return laid(m, False)


def floor_grate(v=0):
    """Welded grating in four frames over a dark void with pipes in it."""
    m = Mesh(); rng = np.random.default_rng(500 + v)
    for x in (-2, 0, 2):
        a, b = max(-2, x - .045), min(2, x + .045); m.span(BARE, (a, -2, -FLOOR), (b, 2, -FLOOR + .15), bevel=.004, wear=.8, grime=.3)
    for y in (-2, 0, 2):
        a, b = max(-2, y - .045), min(2, y + .045); m.span(BARE, (-1.955, a, -FLOOR + .0005), (1.955, b, -FLOOR + .14), bevel=.004, wear=.8, grime=.3)
    for cx in (-1, 1):
        for cy in (-1, 1):
            lo, hi, h = -.945, .945, rng.uniform(0, .002)
            for y in np.arange(lo + .02, hi, .0475):
                f = .55 * float(trodden(np.array(cx * 1.0), np.array(cy + y), 505)) + .15
                m.span(GRATING, (cx + lo, cy + y - .0022, -FLOOR + h + .001), (cx + hi, cy + y + .0022, -FLOOR + h + .032), bevel=.0008, wear=f, grime=.35)
            for x in np.arange(lo + .095, hi, .19):
                m.rod(GRATING, (cx + x, cy + lo, -FLOOR + h + .006), (cx + x, cy + hi, -FLOOR + h + .006), .0035, 5, wear=.3, grime=.4)
            for x in (lo, hi):
                m.span(GRATING, (cx + x - .004, cy + lo, -FLOOR + h), (cx + x + .004, cy + hi, -FLOOR + h + .034), bevel=.0015, wear=.8, grime=.3)
    for x in (-1, 1):
        plain(m, BARE, (x - .03, -1.95, -FLOOR + .14), (x + .03, 1.95, -FLOOR + .045), .1, .6)
    return laid(m, False)


PIECES = {"ceil_beam": ceil_panel}
for _f, _n in ((ceil_panel, 3), (ceil_light, 2), (ceil_pipe, 2), (floor_plate, 3), (floor_concrete, 3), (floor_grate, 1)):
    for _v in range(_n):
        PIECES[_f.__name__ + F.TAILS[_v]] = lambda f=_f, v=_v: f(v)
for _v in range(2):
    PIECES["corner" + F.TAILS[_v]] = lambda v=_v: corner(v); PIECES["corner_upper" + F.TAILS[_v]] = lambda v=_v: corner(v, True)
