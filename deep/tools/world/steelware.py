"""Lockers, filing cabinet, fridge, washbasin, lavatory and its door, made like fittings.py: pressed steel with real gaps, and enamel over iron.
Frame, size and front (-z) are those of the pieces they stand in for, so the collision in kit.json holds."""
import math

import numpy as np

import fittings as F
from fittings import BARE, STEEL, bolt, handle, plain, sheet, square_tube, wave
from solids import Mesh, euler, fillet

TEAL, GREY = F.TEAL, "mat_steel_painted_grey"


def shell(m, mat, x0, x1, y0, y1, z0, z1, t=.016, back=True, grime=.2):
    """A folded steel box, open in front (z0)."""
    for a, b in (((x0, y0, z0), (x0 + t, y1, z1)), ((x1 - t, y0, z0), (x1, y1, z1)), ((x0, y1 - t, z0), (x1, y1, z1)), ((x0, y0, z0), (x1, y0 + t, z1))):
        m.span(mat, a, b, bevel=.004, wear=.6, grime=grime)
    if back:
        m.span(mat, (x0 + .002, y0 + .002, z1 - .006), (x1 - .002, y1 - .002, z1), bevel=.001, wear=.2, grime=grime)


def slots(m, x, y, z, w, n, step=.026):
    """Louvres pressed out of a door: a lip over a dark slot. z: the door's face."""
    for k in range(n):
        plain(m, "steel_dark", (x - w / 2, y - k * step - .006, z - .0012), (x + w / 2, y - k * step + .001, z + .001))
        t = np.linspace(-1, 1, 9); bow = np.sqrt(np.clip(1 - np.abs(t) ** 6, 0, 1))
        p = np.array([[(x + q * w / 2, y - k * step + .010 * (1 - a) - .003 * a, z - .0085 * b * math.sin(a * 1.57)) for a in (0, .35, .7, 1)] for q, b in zip(t, bow)])
        sheet(m, m.paint, p, wear=.35, grime=.12)


def locker_door(m, x0, x1, y0, y1, z, seed, number=True, bent=0.0):
    """Its front face at z."""
    F.cassette(m, m.paint, x0, x1, y0, y1, -z, seed=seed, fold=.018, bolts=False, dents=2 + seed % 2, buckle=.0025, foul=.25 if seed % 3 == 0 else .05,
        peel=(x1, y0, .34, bent) if bent else None)
    x, w = (x0 + x1) / 2, (x1 - x0)
    slots(m, x, y1 - .11, z, w * .56, 5); slots(m, x, y0 + .20, z, w * .56, 5)
    # Pull handle in its cup, a hasp under it, hinges
    hx, hy = x1 - .055, y0 + (y1 - y0) * .56
    m.span("steel_dark", (hx - .022, hy - .075, z - .0015), (hx + .022, hy + .075, z + .002), bevel=.001, wear=0, grime=.8)
    m.tube(STEEL, fillet([(hx, hy + .062, z + .002), (hx, hy + .062, z - .021), (hx, hy - .062, z - .021), (hx, hy - .062, z + .002)], .010, 4), .0055, 8, wear=.5)
    m.span(STEEL, (hx - .016, hy - .135, z - .004), (hx + .016, hy - .095, z + .002), bevel=.002, wear=.7, grime=.2)
    m.lathe(STEEL, [(.009, 0), (.009, .006), (.006, .008), (0, .008)], (hx, hy - .115, z - .003), euler(x=-90), 10, wear=.6)
    for y in (y0 + .16, (y0 + y1) / 2, y1 - .16):
        m.cyl(STEEL, .0055, .062, (x0 - .001, y - .031, z + .002), seg=8, wear=.5, grime=.3)
    if number:
        m.span("mat_brass", (x - .034, y1 - .335, z - .0035), (x + .034, y1 - .300, z + .002), bevel=.0015, wear=.5, grime=.35)
        for s in (-1, 1):
            bolt(m, x + s * .028, y1 - .3175, -z + .0035, .0032)


def locker(swing=(0, 0, 0)):
    """Three doors. swing: degrees each stands open. What hangs in the middle bay of locker_open is the artist's (adopt_scans.gd KEEP)."""
    m = Mesh(); m.paint = TEAL
    plain(m, "steel_dark", (-.590, 0, -.215), (.590, .10, .235), .1, .8)
    m.span("steel_dark", (-.592, .004, -.222), (.592, .098, -.212), bevel=.002, wear=.5, grime=.6)
    m.span(m.paint, (-.608, .098, -.246), (-.590, 1.816, .248), bevel=.004, wear=.6, grime=.22); m.span(m.paint, (.590, .098, -.246), (.608, 1.816, .248), bevel=.004, wear=.6, grime=.22)
    for x in (-.2, .2):
        m.span(m.paint, (x - .008, .11, -.238), (x + .008, 1.80, .235), bevel=.002, wear=.5, grime=.4)
    m.span(m.paint, (-.598, .10, .238), (.598, 1.81, .248), bevel=.001, wear=.1, grime=.5); m.span(m.paint, (-.598, .098, -.240), (.598, .114, .24), bevel=.002, wear=.5, grime=.5)
    # The top sags a little and collects dust
    X, Z = np.meshgrid(np.r_[-.610, -.606, np.linspace(-.55, .55, 9), .606, .610], np.r_[-.250, -.246, np.linspace(-.2, .2, 5), .246, .250], indexing="ij")
    rim = np.minimum(.610 - np.abs(X), .250 - np.abs(Z))
    sheet(m, m.paint, np.stack([X, 1.830 - .004 * (rim < .001) - .004 * np.clip(rim / .2, 0, 1) + .0015 * wave(X, Z, 5, .5, 2) * (rim > .01), Z], -1), wear=np.where(rim < .006, .9, .1), grime=.35 + .3 * np.clip(rim / .1, 0, 1), out=(0, 1, 0))
    m.span(m.paint, (-.610, 1.800, -.250), (.610, 1.8255, .250), bevel=.003, wear=.8, grime=.15)
    for k, (a, b) in enumerate(((-.597, -.203), (-.197, .197), (.203, .597))):
        if not swing[k]:
            locker_door(m, a, b, .108, 1.796, -.262, 31 + k, bent=(0, 0, .020)[k]); continue
        # Made round its hinge, with a back to it, then turned
        d = Mesh(); d.paint = m.paint; w = b - a; locker_door(d, 0, w, .108, 1.796, -.016, 31 + k)
        d.span(m.paint, (.006, .114, -.004), (w - .006, 1.790, 0), bevel=.001, wear=.5, grime=.35); d.span(m.paint, (.08, .5, 0), (w - .08, .54, .008), bevel=.002, wear=.5, grime=.3); d.span(m.paint, (.08, 1.35, 0), (w - .08, 1.39, .008), bevel=.002, wear=.5, grime=.3)
        m.merge(d, pos=(a, 0, -.246), rot=euler(y=swing[k]))
    if any(swing):
        m.rod(STEEL, (-.19, 1.44, 0), (.19, 1.44, 0), .009, 10, wear=.4); m.span(m.paint, (-.192, 1.415 + .06, -.22), (.192, 1.427 + .06, .236), bevel=.002, wear=.6, grime=.3)
    return m


def cabinet():
    """Four drawers for files, one of them not quite shut."""
    m = Mesh(); m.paint = "paint_grey"
    shell(m, m.paint, -.24, .24, .035, 1.32, -.318, .32, .014)
    plain(m, "steel_dark", (-.222, 0, -.290), (.222, .036, .305), 0, .8); plain(m, "steel_dark", (-.226, .05, -.300), (.226, 1.306, -.270), 0, .9)
    m.span(m.paint, (-.243, 1.308, -.324), (.243, 1.322, .322), bevel=.004, wear=.9, grime=.15)
    for i in range(4):
        y0, out = .050 + i * .314, (0, 0, .035, 0)[i]
        z = -.330 - out
        F.cassette(m, m.paint, -.221, .221, y0, y0 + .303, -z, seed=60 + i, fold=.016, bolts=False, dents=1, buckle=.0015, foul=.0)
        if out:
            m.span(m.paint, (-.205, y0 + .02, z + .01), (.205, y0 + .24, -.30), bevel=.001, wear=.3, grime=.4)
        y = y0 + .165
        # A cup handle and the frame of its label
        a = np.linspace(0, math.pi, 9)
        p = np.array([[(x, y + .017 - .034 * (1 - math.cos(q)) / 2 - .010, z - .020 * math.sin(q) ** .6) for q in a[:7]] for x in np.linspace(-.052, .052, 5)])
        sheet(m, STEEL, p, wear=.6, grime=.15); sheet(m, "steel_dark", p + (0, 0, .0012), out=(0, 0, 1), grime=.6)
        for s in (-1, 1):
            m.span(STEEL, (s * .052 - .004, y - .026, z - .016), (s * .052 + .004, y + .010, z + .001), bevel=.002, wear=.6)
        ly = y0 + .245
        m.span(STEEL, (-.045, ly - .019, z - .0035), (.045, ly + .019, z + .001), bevel=.0015, wear=.7, grime=.2); m.span("paper", (-.038, ly - .012, z - .0044), (.038, ly + .013, z - .003), bevel=.0003, wear=0, grime=.35)
    m.lathe(STEEL, [(.010, 0), (.010, .005), (.007, .007), (0, .007)], (.185, 1.285, -.331), euler(x=-90), 12, wear=.6)
    return m


def rounded(m, mat, x0, x1, y0, y1, z0, z1, r, wear=.4, grime=.15, seed=0, crown=.012):
    """A pressed door: big soft corners, its face crowned. Front at z0."""
    n = 26
    t = np.linspace(-1, 1, n); s = np.sign(t) * np.abs(t) ** .62        # more points toward the edge
    U, V = np.meshgrid(s, s, indexing="ij")
    X, Y = (x0 + x1) / 2 + U * (x1 - x0) / 2, (y0 + y1) / 2 + V * (y1 - y0) / 2
    dx, dy = np.minimum(X - x0, x1 - X), np.minimum(Y - y0, y1 - Y)
    qx, qy = np.clip(r - dx, 0, r), np.clip(r - dy, 0, r)
    far = np.clip(np.hypot(qx, qy) / r, 0, 1)
    pull = np.where((qx > 0) & (qy > 0), np.maximum(np.maximum(qx, qy) / np.maximum(np.hypot(qx, qy), 1e-6), .7), 1)
    X = np.where(qx > 0, np.where(X < (x0 + x1) / 2, x0 + r - qx * pull, x1 - r + qx * pull), X); Y = np.where(qy > 0, np.where(Y < (y0 + y1) / 2, y0 + r - qy * pull, y1 - r + qy * pull), Y)
    Z = z0 + (z1 - z0) * (1 - np.sqrt(np.clip(1 - far ** 2, 0, 1))) - crown * (1 - U ** 2) * (1 - V ** 2) + .0012 * wave(X, Y, seed, .6, 2) * (far < .4)
    sheet(m, mat, np.stack([X, Y, Z], -1), wear=np.where(far > .85, wear, .05), grime=grime + .25 * np.clip(1 - (Y - y0) / .25, 0, 1) + .3 * (far > .95))


def fridge():
    """Round-shouldered, two doors, chrome levers."""
    m = Mesh(); C = "ceramic"
    F.slab(m, C, .90, .80, .075, 1.895, .07, .035, pos=(0, -.02), grime=.22, wear=.35)
    plain(m, "steel_dark", (-.40, .0, -.36), (.40, .08, .34), 0, .8)
    for a, b in ((.105, 1.285), (1.315, 1.865)):
        plain(m, "rubber", (-.425, a + .012, -.432), (.425, b - .012, -.415), 0, .5)
        rounded(m, C, -.440, .440, a, b, -.468, -.428, .055, seed=int(a * 100))
    for y, h in ((1.02, .30), (1.50, .19)):
        m.tube(STEEL, fillet([(.365, y + h / 2, -.462), (.365, y + h / 2, -.500), (.372, y - h / 2, -.508), (.372, y - h / 2, -.462)], .022, 5), .0105, 10, wear=.3)
        for s in (-1, 1):
            m.lathe(STEEL, [(.021, 0), (.021, .006), (.014, .010), (0, .010)], (.367, y + s * h / 2, -.464), euler(x=-90), 14, wear=.4)
    for y in (.12, 1.30, 1.855):
        m.cyl(STEEL, .011, .036, (-.432, y - .018, -.440), seg=10, wear=.5)
    m.span(STEEL, (-.13, 1.735, -.488), (.05, 1.765, -.472), bevel=.004, wear=.5, grime=.1)
    m.span("steel_dark", (-.34, .02, -.372), (.34, .070, -.360), bevel=.002, wear=.4, grime=.6)
    return m


def basin():
    """Washbasin with a real bowl, two taps, its trap and pipes, and the mirror over it."""
    m = Mesh(); C = "ceramic"
    # Rings from the outer foot over the rim into the plug: x half, z half, y
    ring = [(.10, .09, .690), (.21, .155, .725), (.288, .200, .800), (.300, .210, .862), (.297, .207, .876), (.285, .196, .880), (.262, .172, .876), (.250, .160, .860), (.225, .138, .800), (.150, .09, .752), (.028, .028, .742)]
    a = np.linspace(0, 2 * math.pi, 41); e = 3.4
    out = np.array([[(hx * np.sign(math.cos(t)) * abs(math.cos(t)) ** (2 / e), y, -.210 + (.010 if k < 6 else -.012) * (y > .75) * 0 + hz * np.sign(math.sin(t)) * abs(math.sin(t)) ** (2 / e)) for t in a] for k, (hx, hz, y) in enumerate(ring)])
    out[6:, :, 2] -= .022        # the ledge for the taps is behind the bowl
    wear = np.array([0, 0, 0, .3, .5, .5, .2, 0, 0, 0, 0])[:, None]; dirt = np.array([.5, .35, .15, .1, .1, .1, .1, .1, .15, .45, .8])[:, None]
    sheet(m, C, out[:6], wear=wear[:6], grime=dirt[:6], out=(0, -1, 0)); sheet(m, C, out[5:], wear=wear[5:], grime=dirt[5:], out=(0, 1, 0))
    m.lathe(STEEL, [(.030, 0), (.028, .004), (.018, .003), (.016, -.004), (0, -.004)], (0, .744, -.232), seg=16, grime=.4)
    plain(m, C, (-.20, .70, -.03), (.20, .872, 0), .1, .4)
    for s in (-1, 1):
        x = s * .095
        m.cyl(STEEL, .016, .050, (x, .876, -.045), seg=12, wear=.4); m.tube(STEEL, fillet([(x, .905, -.045), (x, .950, -.055), (x, .955, -.125), (x, .915, -.135)], .025, 5), .0095, 10, wear=.4)
        m.cyl(STEEL, .011, .030, (x, .945, -.045), seg=10, wear=.4)
        for q in (45, 135):
            m.rod(STEEL, (x - .026 * math.cos(math.radians(q)), .982, -.045 - .026 * math.sin(math.radians(q))), (x + .026 * math.cos(math.radians(q)), .982, -.045 + .026 * math.sin(math.radians(q))), .005, 8, wear=.6)
        m.lathe("paint_red" if s < 0 else "paint_blue", [(.008, 0), (.007, .003), (0, .004)], (x, .984, -.045), seg=10)
        m.tube("mat_brass", fillet([(x, .72, -.045), (x, .45, -.045), (x, .45, -.004)], .03, 4), .0075, 8, grime=.6)
    # The trap
    m.tube(STEEL, fillet([(0, .742, -.232), (0, .565, -.232), (0, .50, -.232), (0, .50, -.130), (0, .60, -.130), (0, .60, -.004)], .042, 6), .0185, 12, grime=.45, wear=.2)
    for y in (.69, .60):
        m.cyl(STEEL, .025, .022, (0, y, -.232), seg=12, wear=.4, grime=.4)
    for s in (-1, 1):
        m.prism(BARE, [(0, 0), (.16, .10), (0, .10)], .016, (s * .215, .705, -.002), euler(y=90), wear=.5)
    m.lathe(STEEL, [(.04, 0), (.036, .006), (.02, .008)], (0, .60, -.002), euler(x=-90), 16, grime=.4)
    # Mirror in a thin frame, a shelf for the glass
    m.quad("mirror", .494, .594, (0, 1.6, -.024)); plain(m, "steel_dark", (-.255, 1.295, -.018), (.255, 1.905, 0), 0, .6)
    for lo, hi in (((-.268, 1.284, -.030), (.268, 1.302, 0)), ((-.268, 1.898, -.030), (.268, 1.918, 0)), ((-.268, 1.284, -.030), (-.248, 1.918, 0)), ((.248, 1.284, -.030), (.268, 1.918, 0))):
        m.span(STEEL, lo, hi, bevel=.004, wear=.6, grime=.25)
    m.span(STEEL, (-.25, 1.180, -.115), (.25, 1.186, 0), bevel=.002, wear=.6, grime=.2)
    for x in (-.2, .2):
        m.tube(STEEL, fillet([(x, 1.13, -.002), (x, 1.178, -.10)], .01, 2), .005, 6, wear=.5)
    return m


def lavatory():
    m = Mesh(); C = "ceramic"
    q = [(.115, 0), (.118, .012), (.105, .05), (.098, .16), (.125, .27), (.180, .360), (.186, .392), (.178, .402), (.140, .402), (.130, .388), (.112, .30), (.06, .235), (0, .225)]
    m.lathe(C, q, (0, 0, -.40), seg=32, squash=1.30, grime=.25, wear=.15)
    m.span(C, (-.10, .06, -.26), (.10, .36, -.02), bevel=.03, grime=.3, wear=.1)
    # Seat and lid of black bakelite, up against the cistern
    a = np.linspace(0, 2 * math.pi, 33)
    path = [(.158 * math.cos(t), .413, -.40 + .207 * math.sin(t)) for t in a[:-1]]
    m.tube("rubber", path, .021, 8, closed=True, squash=.55, wear=.3)
    F.slab(m, C, .42, .18, .43, .80, .035, .012, pos=(0, -.098), grime=.2, wear=.25); F.slab(m, C, .44, .20, .802, .845, .04, .010, pos=(0, -.10), grime=.15, wear=.3)
    m.rod(STEEL, (-.15, .735, -.188), (-.15, .735, -.215), .008, 8, wear=.5); m.beam(STEEL, (-.155, .737, -.212), (-.075, .727, -.216), (.010, .007), bevel=.002, wear=.6)
    m.tube("steel_galv", fillet([(.17, .46, -.09), (.17, .22, -.09), (.17, .22, -.004)], .03, 4), .0085, 8, grime=.5)
    for s in (-1, 1):
        bolt(m, s * .085, .016, .30, .008)
    return m


def stall():
    """Ledged steel door between two tubes."""
    m = Mesh(); P = "paint_green"
    for s in (1, -1):
        k = Mesh(); F.cassette(k, P, -.555, .555, .20, 2.0, .016, seed=70 + s, fold=.012, bolts=False, dents=2, buckle=.002, foul=.12)
        m.merge(k, rot=None if s > 0 else euler(y=180))
    for s in (-1, 1):
        square_tube(m, STEEL, (s * .590, .018, 0), (s * .590, 2.05, 0), .040)
        m.lathe(STEEL, [(0, 0), (.045, 0), (.043, .010), (.022, .016), (.022, .03)], (s * .590, 0, 0), seg=16, wear=.4, grime=.4)
    for y in (.42, 1.10, 1.78):
        m.span(STEEL, (-.572, y - .035, -.0195), (-.46, y + .035, -.0155), bevel=.0012, wear=.6, grime=.2); m.cyl(STEEL, .008, .075, (-.563, y - .0375, -.020), seg=8, wear=.5)
    m.span(STEEL, (.42, 1.05, -.024), (.55, 1.09, -.016), bevel=.002, wear=.7); m.rod(STEEL, (.45, 1.07, -.03), (.45, 1.07, -.052), .007, 8, wear=.6); m.lathe(STEEL, [(.016, 0), (.018, .010), (.012, .016), (0, .017)], (.45, 1.07, -.050), euler(x=-90), 12, wear=.6)
    return m


def locker_open():
    return locker((62, 104, 0))


PIECES = {"locker": locker, "locker_open": locker_open, "cabinet": cabinet, "fridge": fridge, "sink": basin, "toilet": lavatory, "stall_door": stall}
