"""Doors with their wall, bunks and the medicine cabinet, made like fittings.py. Frame, clear opening and slide are the artist's (kit_doors.py,
props_quarters.py), so collision, door.gd and what lies on the beds keep fitting."""
import math

import numpy as np

import fittings as F
from fittings import BARE, CONCRETE, CREAM, STEEL, TEAL, bolt, plain, sheet, square_tube, wave
from solids import Mesh, euler, fillet

HAZ, BRASS, TREAD = "mat_hazard", "mat_brass", "mat_steel_tread"


# ---- Doors -------------------------------------------------------------------------------------
def holed(m, mat, x0, x1, y0, y1, d, c, r, seed, foul):
    """A pressed panel with a round hole: rings from the hole out to its square edge."""
    a = np.linspace(0, 2 * math.pi, 57); cs, sn = np.cos(a), np.sin(a)
    reach = np.minimum(np.where(cs > 0, (x1 - c[0]) / np.maximum(cs, 1e-6), (c[0] - x0) / np.maximum(-cs, 1e-6)), np.where(sn > 0, (y1 - c[1]) / np.maximum(sn, 1e-6), (c[1] - y0) / np.maximum(-sn, 1e-6)))
    t = np.r_[0, .02, .12, .28, .46, .64, .80, .92, .97, .99, 1]
    R = r + (reach[:, None] - r) * t[None]
    X, Y = c[0] + R * cs[:, None], c[1] + R * sn[:, None]
    edge = np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y])
    lift = np.interp(edge, [0, .010, .030, .045], [0, .002, .012, .014])        # the field is pressed forward of its rim
    D = d + lift + .003 * wave(X, Y, seed, .8, 2) * np.clip(edge / .1, 0, 1) * (t[None] > .1)
    runs = F.runs_down(X, Y, y0, y1, seed, foul)
    under = np.clip(1 - np.abs(X - c[0]) / .13, 0, 1) * np.clip((c[1] - .14 - Y) / .05, 0, 1) * np.clip(1 - (c[1] - Y) / .55, 0, 1)
    sheet(m, mat, np.stack([X, Y, -D], -1), wear=np.where((edge > .025) & (edge < .045), .55, .05), grime=.08 + .30 * np.clip(1 - edge / .03, 0, 1) + .25 * under, runs=np.minimum(runs, 1 - .55 * under))


def leaf_face(s, seed):
    """What one side of a leaf shows, front at -z. s: -1 when it slides to -x."""
    m = Mesh()
    X = lambda a, b: (min(s * a, s * b), max(s * a, s * b))
    def bar(mat, a, b, y0, y1, d, bevel=.007, **kw):
        x0, x1 = X(a, b); m.span(mat, (x0, y0, -d), (x1, y1, -.02), bevel=bevel, **kw)
    lo, hi = X(.006, .93); m.span(BARE, (lo, .015, -.046), (hi, 2.445, 0), bevel=.004, wear=.5, grime=.35)
    bar(HAZ, .008, .150, .02, 2.43, .070, wear=.9, grime=.2); bar(TEAL, .800, .922, .02, 2.43, .070, wear=.7, grime=.2)
    bar(TEAL, .156, .794, 2.292, 2.43, .068, wear=.6, grime=.25); bar(TEAL, .156, .794, 1.085, 1.225, .068, wear=.8, grime=.2)
    # Kick plate, scoured bright by boots and barrows
    x0, x1 = X(.160, .790)
    N = np.linspace(0, 1, 15); U, V = np.meshgrid(x0 + (x1 - x0) * N, .035 + .30 * np.linspace(0, 1, 9), indexing="ij")
    e = np.minimum.reduce([U - x0, x1 - U, V - .035, .335 - V])
    sheet(m, STEEL, np.stack([U, V, -(.0625 - .010 * (e < .001) + .004 * wave(U, V, seed + 3, .45, 3) * (e > .001))], -1), wear=np.where(e < .001, .9, .5), grime=.10 + .5 * np.clip(1 - (V - .03) / .10, 0, 1))
    for x in np.linspace(x0 + .03, x1 - .03, 5):
        for y in (.055, .315):
            bolt(m, x, y, .0615, .0065)
    a, b = X(.160, .790)
    F.cassette(m, TEAL, a, b, .345, 1.078, d=.060, seed=seed, fold=.014, bolts=False, dents=3, buckle=.004, foul=.45)
    # Two swages across it
    for y in (.60, .82):
        q = np.linspace(-1, 1, 9); P = np.stack(np.meshgrid(np.linspace(a + .06, b - .06, 9), q, indexing="ij"), -1)
        end = np.clip((1 - np.abs(np.linspace(-1, 1, 9))) * 6, 0, 1)[:, None]
        sheet(m, TEAL, np.stack([P[..., 0], y + .022 * P[..., 1], -.0585 - .012 * np.cos(P[..., 1] * math.pi / 2) * end], -1), wear=.45, grime=.2)
    cx, cy = s * .475, 1.755
    holed(m, TEAL, a, b, 1.232, 2.285, .046, (cx, cy), .150, seed + 20, .6)
    # Porthole: ring, bolts, gasket, wired glass set back
    m.lathe(STEEL, [(.192, .046), (.192, .072), (.184, .078), (.140, .078), (.128, .070), (.126, .030)], (cx, cy, 0), euler(x=-90), 40, wear=.6, grime=.25)
    m.lathe("rubber", [(.128, .044), (.116, .048), (.112, .040), (.112, .022)], (cx, cy, 0), euler(x=-90), 32, grime=.4)
    m.lathe("glass_dark", [(.114, .030), (0, .031)], (cx, cy, 0), euler(x=-90), 32, wear=0, grime=.3)
    for k in range(8):
        t = math.radians(45 * k + 22.5); bolt(m, cx + .162 * math.cos(t), cy + .162 * math.sin(t), .0775, .0105)
    # Pull bar on its plate, the paint round it gone
    hx = s * .082
    m.span(STEEL, (hx - .034, .930, -.0745), (hx + .034, 1.370, -.066), bevel=.003, wear=.9, grime=.1)
    m.tube(BRASS, fillet([(hx, .985, -.072), (hx, .985, -.128), (hx, 1.315, -.128), (hx, 1.315, -.072)], .030, 5), .0125, 12, wear=.6)
    for y in (.950, 1.350):
        bolt(m, hx, y, .0740, .008)
    for y in np.linspace(.12, 2.33, 7):
        for x in (.861, .032):
            if x > .1 or not .85 < y < 1.45:
                bolt(m, s * x, y, .0695, .0095)
    return m


def leaf(s):
    m = leaf_face(s, 210 + 10 * (s > 0)); m.merge(leaf_face(-s, 230 + 10 * (s > 0)), rot=euler(y=180))
    return m


def door_bulkhead():
    """The frame: two rolled channels with the pocket behind them, the head with its track, the lamp box and the sill."""
    m = Mesh(); d = .170
    for s in (-1, 1):
        X = lambda a, b: (min(s * a, s * b), max(s * a, s * b))
        for z in (-1, 1):
            lo, hi = X(.900, 1.000); m.span(STEEL, (lo, 0, min(z * d, z * .078)), (hi, 2.6, max(z * d, z * .078)), bevel=.008, wear=.8, grime=.2)
            # A seal of black rubber where the leaf runs past
            lo, hi = X(.892, .902); m.span("rubber", (lo, .02, min(z * .078, z * .096)), (hi, 2.45, max(z * .078, z * .096)), bevel=.002, grime=.4)
        lo, hi = X(.985, 1.0); plain(m, BARE, (lo, .02, -.09), (hi, 2.56, .09), .1, .6)
        lo, hi = X(.995, 1.94)
        for z in (-1, 1):
            m.span("mat_steel_painted_grey", (lo, .02, min(z * .095, z * .086)), (hi, 2.56, max(z * .095, z * .086)), bevel=.003, wear=.5, grime=.25)
        m.span("mat_steel_painted_grey", (lo, 2.54, -.095), (hi, 2.56, .095), bevel=.003); m.span("mat_steel_painted_grey", (*X(1.92, 1.94)[:1], .02, -.095), (X(1.92, 1.94)[1], 2.56, .095), bevel=.003)
    m.span(STEEL, (-1.0, 2.500, -d), (1.0, 2.6, d), bevel=.008, wear=.7, grime=.25)
    for z in (-1, 1):
        m.span(BARE, (-.9, 2.447, min(z * d, z * .150)), (.9, 2.502, max(z * d, z * .150)), bevel=.004, wear=.7, grime=.3)
        m.span("mat_steel_painted_grey", (-.31, 2.475, min(z * .195, z * .16)), (.31, 2.575, max(z * .195, z * .16)), bevel=.008, wear=.7, grime=.2)
    plain(m, "steel_dark", (-.9, 2.470, -.15), (.9, 2.502, .15), .1, .8)
    side = Mesh()
    for s in (-1, 1):
        for y in np.linspace(.22, 2.36, 6):
            bolt(side, s * .950, y, d - .0005, .0125)
        bolt(side, s * .285, 2.525, .1945, .007)
        for x in (.45, .75):
            bolt(side, s * x, 2.55, d - .0005, .0125)
        # Collars the two lamps sit in
        side.lathe(BRASS, [(.046, 0), (.046, .010), (.038, .012), (.037, 0)], (s * .16, 2.525, -.194), euler(x=-90), 20, wear=.4)
    m.merge(side); m.merge(side, rot=euler(y=180))
    # Chequer plate, dished in the middle by forty years of feet
    m.span(TREAD, (-.9, -.02, -.1), (.9, .010, .1), bevel=.004, wear=.8, grime=.4)
    for z in (-.108, .108):
        m.span(STEEL, (-.9, -.02, min(z, z * .92)), (.9, .012, max(z, z * .92)), bevel=.002, wear=.9, grime=.3)
    return m


def wall_door(tiled=False):
    """Four metres of wall round a doorway, 2 x 2.6 m, with the panels, wainscot and head of fittings.wall_panel. tiled: tiling.py clads it."""
    m = Mesh(); d = .462
    for a, b in ((-2, -1.004), (1.004, 2)):       # clear of the frame's own lining
        plain(m, "steel_dark", (a, 0, -.17), (b, 4, -.002))
    plain(m, "steel_dark", (-1.004, 2.604, -.17), (1.004, 4, -.002))
    F.post(m); F.head(m); F.band(m, 3); frame = "mat_steel_painted_grey" if tiled else HAZ
    for k, (a, b) in enumerate(() if tiled else ((-1.99, -1.15), (1.15, 1.99))):
        lo, hi = (a + .105, b - .012) if k == 0 else (a + .012, b - .105)
        F.cassette(m, CREAM, lo, hi, 1.312, 2.688, seed=90 + k, dents=1 + k, foul=(.55, 0)[k], fold=.03, soft=True)
        F.corrugated(m, TEAL, a, b, .215, 1.205, pitch=.21, seed=92 + k, dents=2); F.kerb(m, CONCRETE, a, b, 0, .225, .37, seed=94 + k)
        m.span(BARE, (a, 1.288, -.382), (b, 1.3, -.2), bevel=.004, wear=.6, grime=.15); m.span(BARE, (a, 1.2, -.382), (b, 1.3, -.370), bevel=.004, wear=.8, grime=.12)
        for x in (a + .28, b - .28):
            bolt(m, x, 1.25, .382, .010)
    # The frame: a folded steel box round the opening, its face painted in stripes and knocked about at barrow height
    for s in (-1, 1):
        X = lambda p, q: (min(s * p, s * q), max(s * p, s * q))
        x0, x1 = X(1.0, 1.15); ys = np.r_[0, .006, np.linspace(.08, 2.66, 22), 2.744, 2.75]; xs = np.r_[x0, x0 + .008, np.linspace(x0 + .035, x1 - .035, 3), x1 - .008, x1]
        U, V = np.meshgrid(xs, ys, indexing="ij"); e = np.minimum(U - x0, x1 - U)
        hit = np.exp(-((V - .85) / .30) ** 2) * np.clip(wave(U * .2, V, 97 + s, .35, 3), 0, 1)
        sheet(m, frame, np.stack([U, V, -(d - .008 * (e < .001) - .016 * hit)], -1), wear=np.clip(np.where(e < .010, .9, .1) + .8 * hit, 0, 1), grime=.12 + .45 * np.clip(1 - V / .5, 0, 1), runs=F.runs_down(U, V, 0, 2.75, 99 + s, .3))
        lo, hi = X(1.0, 1.008); m.span(STEEL, (lo, 0, -d + .006), (hi, 2.6, 0), bevel=.002, wear=.6, grime=.25)
        lo, hi = X(1.142, 1.15); m.span(BARE, (lo, 0, -d + .006), (hi, 2.75, -.2), bevel=.002, wear=.6, grime=.35)
        for y in np.linspace(.20, 2.45, 6):
            bolt(m, s * 1.075, y, d - .002, .0115)
        lo, hi = X(.985, 1.165); m.span(STEEL, (lo, 0, -d - .010), (hi, .16, -.30), bevel=.006, wear=.9, grime=.35)        # shoe
    m.span(frame, (-1.15, 2.6, -d), (1.15, 2.75, -d + .02), bevel=.006, wear=.7, grime=.2); m.span(BARE, (-1.15, 2.738, -d + .006), (1.15, 2.75, -.2), bevel=.002, wear=.5, grime=.4); m.span(STEEL, (-1.0, 2.6, -d + .006), (1.0, 2.610, 0), bevel=.002, wear=.5, grime=.3)
    for x in np.linspace(-.9, .9, 5):
        bolt(m, x, 2.675, d - .001, .0115)
    # Housing over the door, where the artist's lamp or sign goes
    m.span("mat_steel_painted_grey", (-.5, 2.860, -.372), (.5, 3.200, -.28), bevel=.010, wear=.6, grime=.2)
    for x in (-.46, .46):
        for y in (2.90, 3.16):
            bolt(m, x, y, .3715, .008)
    return m if tiled else backed(F.front(m))


def backed(m):
    """The back of a wall with a door in it, which a corridor sees round the opening, and where the plates over the way in are fixed."""
    for (a, b, c, e) in ((-2, 0, -1, 4), (1, 0, 2, 4), (-1, 2.6, 1, 4)):
        X, Y = np.meshgrid(np.linspace(a, c, 5), np.linspace(b, e, 9), indexing="ij")
        sheet(m, CONCRETE, np.stack([X, Y, 0 * X], -1), out=(0, 0, 1), grime=.35 + .3 * np.clip(wave(X, Y, 98, .7, 3), 0, 1))
    return m


# ---- Beds --------------------------------------------------------------------------------------
def cloth(m, mat, P, thick, lies=None, **kw):
    """A sheet with its underside a little behind it and a hem all round. lies: the columns that lie on something, and need no underside."""
    sheet(m, mat, P, out=(0, 1, 0), **kw)
    n = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)); n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    n = n * np.sign(n[..., 1].sum() or 1)
    Q = P - n * thick
    for part in ((slice(None),) if lies is None else (slice(None, lies[0]), slice(lies[1], None))):
        if Q[:, part].shape[1] > 1:
            k = P[:, part] - Q[:, part]; sheet(m, mat, Q[:, part], out=-k.reshape(-1, 3).sum(0), grime=.4)
    rim = np.vstack([P[:, 0], P[-1, 1:], P[-2::-1, -1], P[0, -2:0:-1]]) - np.vstack([n[:, 0], n[-1, 1:], n[-2::-1, -1], n[0, -2:0:-1]]) * thick / 2
    m.tube(mat, rim[::2], thick * .62, 4, closed=True, grime=.25)


def ridge(x, y, seed, size):
    """Folds: sharp crests, broad troughs. 0 to 1."""
    return (1 - np.abs(np.clip(wave(x, y, seed, size, 2), -1, 1))) ** 3


def mattress(m, y, lying=0.0, seed=0):
    """Striped ticking over horsehair, sunk where people lie. Its foot at y; about 13 cm thick."""
    n, k = 21, 13
    U, V = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, k), indexing="ij")
    su, sv = np.sign(U) * np.abs(U) ** .7, np.sign(V) * np.abs(V) ** .7
    X, Z = su * .935, sv * .392
    e = np.minimum((.935 - np.abs(X)), (.392 - np.abs(Z)))
    round_ = np.sqrt(np.clip(1 - (1 - np.clip(e / .045, 0, 1)) ** 2, 0, 1))
    sink = .022 * np.exp(-(Z / .24) ** 2) * (.6 + .4 * np.cos(X * 2.2)) + lying * .012 * np.exp(-(((X - .1) / .4) ** 2 + (Z / .2) ** 2))
    Y = y + .062 + .066 * round_ - sink * round_ + .003 * wave(X, Z, seed, .22, 2) * round_
    sheet(m, "linen", np.stack([X, Y, Z], -1), out=(0, 1, 0), grime=.10 + .25 * np.clip(wave(X, Z, seed + 5, .7, 2), 0, 1) + .15 * (e < .02))
    F.slab(m, "linen", 1.87, .784, y, y + .066, .05, .012, grime=.15, wear=0, under=True)
    for h in (.062, .010):
        q = F.corners(1.880, .792, .05); m.tube("linen", [(a, y + h, b) for a, b in q], .0055, 5, closed=True, grime=.55)
    return lambda x, z: y + .128 - .022 * math.exp(-(z / .24) ** 2)


def pillow(m, c, yaw, seed, dent=.6, w=.40, d=.60):
    U, V = np.meshgrid(np.linspace(-1, 1, 15), np.linspace(-1, 1, 19), indexing="ij")
    body = (1 - np.abs(U) ** 3.2) * (1 - np.abs(V) ** 3.6); body = np.clip(body, 0, 1) ** .55
    pinch = 1 - .07 * (np.abs(U) ** 2) * (1 - np.abs(V) ** 2) - .05 * (np.abs(V) ** 2)
    X, Z = U * w / 2 * pinch, V * d / 2 * pinch
    H = .105 * body * (1 - dent * .55 * np.exp(-((U / .55) ** 2 + (V / .42) ** 2))) + .010 * body * ridge(X * 1.0, Z, seed, .30)
    r = euler(y=yaw)
    for sgn, h in ((1, H), (-1, -.030 * body)):
        P = np.stack([X, h, Z], -1) @ r.T + c
        sheet(m, "linen", P, out=(0, sgn, 0), grime=.06 + .15 * np.clip(wave(X, Z, seed + 2, .3, 2), 0, 1) + .15 * (body < .15))
    rim = np.vstack([np.stack([X, 0 * X, Z], -1)[:, 0], np.stack([X, 0 * X, Z], -1)[-1, 1:], np.stack([X, 0 * X, Z], -1)[-2::-1, -1], np.stack([X, 0 * X, Z], -1)[0, -2:0:-1]])
    m.tube("linen", rim @ r.T + c, .004, 5, closed=True, grime=.4)


def drawn_up(m, y, x0, x1, seed, drop=(.13, .10), fold=.012):
    """A blanket over the whole width, hanging a hand's breadth down either side, its edge turned back over a sheet. x0: the foot end."""
    n, k = 39, 35
    s = np.linspace(-.392 - drop[0], .392 + drop[1], k); U, S = np.meshgrid(np.linspace(0, 1, n), s, indexing="ij")
    over = np.clip(np.abs(S) - .385, 0, None); side = np.sign(S)
    hem = 1 + .22 * wave(U * 1.6, S * 0 + side, seed + 9, .5, 2)
    over = over * hem
    a = np.clip(over / .030, 0, 1) * math.pi / 2
    Z = side * (np.minimum(np.abs(S), .385) + .022 * np.sin(a)); drop_ = .022 * (1 - np.cos(a)) + np.clip(over - .030, 0, None)
    X = x0 + (x1 - x0) * U
    f = ridge(X * .55, S * 1.5, seed, .55) * .7 + ridge(X, S, seed + 1, .32) * .3
    Z = Z + side * (over > .02) * (.010 + .016 * wave(X, S * 0, seed + 3, .22, 2) * np.clip(over / .1, 0, 1))
    Y = y + .140 - .020 * np.exp(-(S / .24) ** 2) - drop_ + fold * f * (over < .02) + .006
    foot = np.clip(1 - (X - x0) / .05, 0, 1); Y = Y - .035 * foot ** 2
    cloth(m, "blanket_grey", np.stack([X, Y, Z], -1), .006, grime=.12 + .22 * np.clip(wave(X, S, seed + 4, .8, 2), 0, 1) + .25 * (over > .08), lies=(5, k - 5))
    # The sheet turned back over it at the top
    q = U[:12] * (n - 1) / 11
    T = np.stack(np.broadcast_arrays(x1 - .19 + .20 * q, Y[-1][None] + .010 + .006 * np.sin(q * 3) - .02 * np.clip(q - .8, 0, 1) + .004 * f[:12], Z[-1][None] * 1.012), -1)
    cloth(m, "linen", T, .003, grime=.12 + .1 * f[:12])


def thrown_back(m, y, seed):
    """Left in a hurry: the blanket flung toward the foot in heavy folds, one corner nearly on the floor."""
    n, k = 39, 35
    U, S = np.meshgrid(np.linspace(0, 1, n), np.linspace(-.38, .72, k), indexing="ij")
    line = -.05 + .55 * np.clip((S + .38) / 1.1, 0, 1) ** 1.5 * -1 + .12 * wave(U * 0, S, seed + 7, .5, 2)          # where its upper edge lies
    X = -.90 + (line + .90) * U ** .85
    pile = .085 * np.exp(-((U - .80) / .13) ** 2) + .050 * np.exp(-((U - .52) / .10) ** 2) + .02 * np.exp(-((U - .97) / .03) ** 2)
    over = np.clip(S - .385, 0, None); a = np.clip(over / .035, 0, 1) * math.pi / 2
    Z = np.minimum(S, .385) + .026 * np.sin(a) + (over > .02) * .022 * (1 + wave(X, S * 0, seed + 3, .20, 2))
    Y = y + .140 - .018 * np.exp(-(S / .24) ** 2) + (pile * (1 + .35 * wave(X, S, seed, .30, 2)) + .014 * ridge(X, S * 1.4, seed + 1, .35)) * (1 - np.clip(over / .03, 0, 1) * .8) - .026 * (1 - np.cos(a)) - np.clip(over - .035, 0, None)
    cloth(m, "blanket_grey", np.stack([X, Y, Z], -1), .006, grime=.15 + .25 * np.clip(wave(X, S, seed + 4, .8, 2), 0, 1), lies=(1, 23))


def bunk():
    """Two tiers of tube and angle iron on link springs. The upper bed is made, the lower was left in a hurry. Head at +x, ladder at +z."""
    m = Mesh(); C = CREAM
    for x in (-.97, .97):
        for z in (-.45, .45):
            m.rod(C, (x, .03, z), (x, 1.80, z), .0215, 12, wear=.45, grime=.2)
            m.lathe("rubber", [(.030, 0), (.030, .035), (.024, .045)], (x, 0, z), seg=12, grime=.5); m.lathe(STEEL, [(.0235, 0), (.0235, .012), (.014, .022), (0, .024)], (x, 1.80, z), seg=12, wear=.5)
        for y0, y1 in ((.42, .77), (1.30, 1.72)):
            m.tube(C, fillet([(x, y1 - .05, -.45), (x, y1, -.40), (x, y1, .40), (x, y1 - .05, .45)], .05, 4), .0135, 10, wear=.5)
            for z in np.linspace(-.27, .27, 4):
                m.rod(C, (x, y0 + .02, z), (x, y1, z), .0065, 8, wear=.35)
    for y in (.42, 1.30):
        for z in (-1, 1):
            m.span(C, (-.965, y - .034, min(z * .456, z * .449)), (.965, y + .034, max(z * .456, z * .449)), bevel=.002, wear=.7, grime=.2); m.span(C, (-.965, y - .034, min(z * .456, z * .418)), (.965, y - .028, max(z * .456, z * .418)), bevel=.002, wear=.5, grime=.4)
            for x in (-.97, .97):   # the hook that drops into the post's cup
                m.span(STEEL, (x - .030, y - .045, min(z * .472, z * .458)), (x + .030, y + .045, max(z * .472, z * .458)), bevel=.003, wear=.8, grime=.2)
        for x in (-1, 1):
            m.span(C, (min(x * .974, x * .967), y - .034, -.43), (max(x * .974, x * .967), y + .034, .43), bevel=.002, wear=.6, grime=.2)
        # Springs: flat straps one way, links the other
        for z in np.linspace(-.34, .34, 7):
            t = np.linspace(0, 1, 9); m.tube(STEEL, [(-.95 + 1.90 * q, y - .010 - .020 * math.sin(math.pi * q), z) for q in t], .0035, 4, grime=.5)
        for x in np.linspace(-.80, .80, 9):
            m.tube(STEEL, [(x, y - .012 - .020 * math.sin(math.pi * (x + .95) / 1.9), z) for z in (-.44, 0, .44)], .003, 4, grime=.5)
    m.tube(C, fillet([(.97, 1.62, .452), (.20, 1.62, .452), (.20, 1.33, .452)], .08, 6), .0115, 10, wear=.6)
    # Ladder on hooks over the upper rail
    for x in (-.75, -.45):
        m.tube(STEEL, fillet([(x, 1.30, .430), (x, 1.42, .430), (x, 1.42, .515), (x, .02, .515)], .035, 5), .0125, 10, wear=.7, grime=.15); m.lathe("rubber", [(.018, 0), (.018, .035)], (x, 0, .515), seg=10)
    for y in (.30, .60, .90, 1.20):
        m.rod(STEEL, (-.75, y, .515), (-.45, y, .515), .0105, 10, wear=.9, grime=.05)
    mattress(m, .425, lying=1.0, seed=3); mattress(m, 1.305, seed=8)
    pillow(m, np.array([.70, .425 + .128, .03]), 9, 21, dent=1.0); pillow(m, np.array([.72, 1.305 + .128, -.01]), -3, 25, dent=.35)
    thrown_back(m, .425, 31); drawn_up(m, 1.305, -.93, .44, 41)
    return m


# ---- The one on the floor ------------------------------------------------------------------------
def body_bag():
    """Rubberised canvas, zipped, strapped and tagged, head toward -z. The figure is the artist's; the cloth lies over it, with a welt all round."""
    m = Mesh(); W, H = .405, 1.045
    n, k = 31, 61; U, V = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, k), indexing="ij")
    # A long rounded outline: the square grid drawn in at the corners
    X = U * W * np.clip(1 - .42 * np.abs(V) ** 9, 0, 1) * (1 + .03 * wave(V, V * 0, 701, .6, 2)); Z = V * H * np.clip(1 - .05 * np.abs(U) ** 4, 0, 1)
    y = -Z          # the artist's y: head at +y
    lump = lambda cx, cy, rx, ry, h: h * np.sqrt(np.clip(1 - ((X - cx) / rx) ** 2 - ((y - cy) / ry) ** 2, 0, None))
    h = [lump(0, .80, .13, .16, .215), lump(0, .38, .28, .38, .235), lump(0, .02, .23, .32, .20)]
    for s in (-1, 1):
        h += [lump(s * .27, .28, .08, .44, .135), lump(s * .105, -.38, .11, .50, .150), lump(s * .11, -.86, .09, .13, .200)]
    body = np.maximum.reduce(h); Y = body.copy()
    slack = .030 * np.clip(1 - np.maximum(np.abs(U), np.abs(V)) ** 6, 0, 1)
    pin = np.maximum(np.abs(U), np.abs(V)) > .97
    for _ in range(26):     # hangs between the high places
        p = np.pad(Y, 1, mode="edge"); Y = np.maximum((p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 4 - .0008, np.maximum(body, 0)); Y[pin] = 0
    straps = sum(np.exp(-((y - q) / .035) ** 2) for q in (.52, -.10, -.62))
    folds = .020 * ridge(X * .7 + .25 * y, y * 1.25, 703, .34) + .009 * ridge(X, y * .8, 704, .15) + .007 * np.sin(y * 34 + 9 * X * np.sign(X)) * np.clip(np.abs(X) / .2 - .3, 0, 1)
    edge = np.clip((1 - np.maximum(np.abs(U), np.abs(V) ** 1.4)) / .22, 0, 1)
    Y = .012 + Y + (folds + slack * .4) * edge - .014 * np.clip(straps, 0, 1) * edge
    sheet(m, "rubber", np.stack([X, Y, Z], -1), out=(0, 1, 0), grime=.10 + .35 * np.clip(1 - Y / .06, 0, 1) + .15 * np.clip(wave(X, Z, 705, .5, 3), 0, 1))
    rim = np.vstack([np.stack([X, Y * 0 + .0085, Z], -1)[a] for a in ((slice(None), 0), (-1, slice(1, None)), (slice(-2, None, -1), -1), (0, slice(-2, 0, -1)))])
    m.tube("rubber", rim, .0085, 6, closed=True, grime=.5)
    at = lambda x, z: float(Y[int(np.argmin(np.abs(U[:, 0] * W - x))), int(np.argmin(np.abs(V[0] * H - z)))])
    # The zip, on its tape, a little off the middle
    c = n // 2; line = np.stack([X[c], Y[c] + .0035, Z[c]], 1)[3:-3]; line[:, 0] += .010 * np.sin(line[:, 2] * 3)
    for a, mat, up in ((.016, "steel_dark", 0.0), (.0055, "mat_brass", .0035)):
        P = np.stack([line + (-a, up, 0), line + (0, up + .0015, 0), line + (a, up, 0)], 1); sheet(m, mat, P, out=(0, 1, 0), wear=.4, grime=.3)
    q = line[4]; m.box("mat_brass", (.016, .004, .034), q + (.004, .009, .006), euler(y=24), bevel=.001, wear=.6)
    # Straps of webbing, buckled on one side, the slack end lying loose
    for j, sy in enumerate((.52, -.10, -.62)):
        i = int(np.argmin(np.abs(V[0] * H + sy))); a = np.stack([X[:, i], Y[:, i] + .004, Z[:, i]], 1)[1:-1]; lean = np.linspace(-.02, .02, len(a)) * (1, -1, .6)[j]
        P = np.stack([a + np.stack([lean * 0, lean * 0, lean + w], 1) for w in (-.021, .021)], 1); P[:, 0, 1] = np.maximum(P[:, 0, 1], .006); sheet(m, "rope", P, out=(0, 1, 0), grime=.35)
        s = (1, -1, 1)[j]; e = a[-4] if s > 0 else a[3]; t = math.degrees(math.atan2(*( (a[-6] - a[-3])[[1, 0]] if s > 0 else (a[2] - a[5])[[1, 0]])))
        m.box(STEEL, (.050, .005, .062), e + (0, .006, 0), euler(z=-t if s > 0 else -t), bevel=.002, wear=.7)
    # Webbing handles
    for s in (-1, 1):
        for z in (-.55, .05, .62):
            x = s * W * .985; m.tube("rope", fillet([(x - s * .02, .012, z - .10), (x + s * .058, .007, z - .075), (x + s * .058, .007, z + .075), (x - s * .02, .012, z + .10)], .04, 4), .0085, 6, squash=.5, grime=.4)
    # A tag on a string at the feet
    z = .80; f = at(.05, z); m.box("paper", (.050, .0014, .088), (.075, f + .014, z), euler(-9, 24, -12), bevel=.0004, grime=.25); m.tube("rope", [(.065, f + .015, z - .04), (.03, f + .018, z - .085), (.004, at(0, z - .12) + .008, z - .12)], .0016, 4)
    return m


# ---- Medicine cabinet ----------------------------------------------------------------------------
def bottle(m, mat, x, y, z, r, h, cap="rubber", label=True):
    m.lathe(mat, [(0, 0), (r * .92, 0), (r, .006), (r, h * .68), (r * .82, h * .80), (r * .42, h * .86), (r * .40, h)], (x, y, z), seg=16, wear=0, grime=.15)
    m.lathe(cap, [(r * .50, h * .95), (r * .50, h * 1.12), (r * .44, h * 1.15), (0, h * 1.15)], (x, y, z), seg=12)
    if label:
        a = np.linspace(-2.4, -.74, 9); P = np.array([[(x + (r + .0006) * math.cos(t), y + h * q, z + (r + .0006) * math.sin(t)) for q in (.16, .56)] for t in a]); sheet(m, "paper", P, grime=.25)


def medicine_cabinet():
    """Enamelled sheet, a rolled front edge, two shelves of glass and what is left on them."""
    m = Mesh(); C = CREAM; w, h, d = .30, .35, .20
    for a, b in (((-w, -h, -d), (-w + .008, h, 0)), ((w - .008, -h, -d), (w, h, 0)), ((-w, h - .008, -d), (w, h, 0)), ((-w, -h, -d), (w, -h + .008, 0))):
        m.span(C, a, b, bevel=.0025, wear=.7, grime=.2)
    m.span(C, (-w + .003, -h + .003, -.012), (w - .003, h - .003, -.004), bevel=.001, wear=.05, grime=.3)
    for s in (-1, 1):   # the front edge turned in
        m.span(C, (min(s * w, s * (w - .020)), -h, -d), (max(s * w, s * (w - .020)), h, -d + .004), bevel=.0018, wear=.8, grime=.15); m.span(C, (-w, min(s * h, s * (h - .020)), -d), (w, max(s * h, s * (h - .020)), -d + .004), bevel=.0018, wear=.8, grime=.15)
    for y in (-.026,):
        m.span(STEEL, (-w + .009, y, -d + .022), (w - .009, y + .006, -.012), bevel=.0015, wear=.6, grime=.2); m.span(STEEL, (-w + .009, y + .020, -d + .020), (w - .009, y + .026, -d + .024), bevel=.001, wear=.6)
        for x in (-w + .012, w - .012):
            m.box(BARE, (.006, .018, .10), (x, y - .009, -.09), bevel=.001, wear=.4)
    t = -.020
    bottle(m, "glass_dark", -.225, t, -.085, .030, .125, BRASS); bottle(m, "glass_dark", -.150, t, -.10, .024, .150); bottle(m, "ceramic", -.085, t, -.075, .026, .085, STEEL)
    bottle(m, "glass_dark", .045, t, -.09, .034, .095); bottle(m, "mat_steel_painted_red", .125, t, -.085, .027, .135, STEEL); bottle(m, "ceramic", .200, t, -.095, .023, .165)
    m.span("paper", (-.012, t, -.13), (.010, t + .10, -.05), bevel=.001, grime=.3)
    # The tin of dressings on the floor of it
    m.span("ceramic", (-.23, -h + .008, -.150), (-.01, -h + .086, -.036), bevel=.006, wear=.3, grime=.2); m.span("ceramic", (-.232, -h + .070, -.152), (-.008, -h + .090, -.034), bevel=.005, wear=.4, grime=.15)
    for a, b in ((.028, .008), (.008, .028)):
        m.span("paint_red", (-.12 - a, -h + .040 - b, -.1512), (-.12 + a, -h + .040 + b, -.149), bevel=.0004, wear=.4)
    return m


def medicine_door():
    """Hinge at x = 0, front at -z."""
    m = Mesh(); C = CREAM
    k = Mesh(); F.cassette(k, C, 0, .60, -.35, .35, .024, seed=77, fold=.014, bolts=False, dents=1, buckle=.0012, foul=.5); m.merge(k)
    m.span(C, (.004, -.346, -.006), (.596, .346, 0), bevel=.0015, wear=.5, grime=.25)
    for a, b in ((.150, .050), (.050, .150)):
        m.span("paint_red", (.30 - a, -b, -.0262), (.30 + a, b, -.021), bevel=.0012, wear=.8, grime=.15)
    m.span(STEEL, (.535, -.060, -.0275), (.572, .060, -.022), bevel=.002, wear=.7); m.lathe(STEEL, [(.006, 0), (.006, .010), (.014, .013), (.014, .018), (.010, .020), (0, .020)], (.553, .018, -.026), euler(x=-90), 14, wear=.6)
    m.lathe("steel_dark", [(.0045, 0), (.0045, .001), (0, .001)], (.553, -.028, -.0272), euler(x=-90), 10)
    for y in (-.24, .24):
        m.cyl(STEEL, .0055, .07, (.001, y - .035, -.010), seg=10, wear=.6)
    m.span(STEEL, (.04, .285, .000), (.56, .315, .0022), bevel=.0004, grime=.2)
    return m


PIECES = {"body_bag": body_bag, "door_bulkhead": door_bulkhead, "door_bulkhead_l": lambda: leaf(-1), "door_bulkhead_r": lambda: leaf(1), "bunk": bunk, "medicine_cabinet": medicine_cabinet, "medicine_door": medicine_door}
