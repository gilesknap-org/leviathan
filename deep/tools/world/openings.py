"""Four metres of wall with a way through or a look out, and the one with the cable trays, made like fittings.wall_panel.
Clear openings are those of the pieces they stand in for (cavekit.py CLEAR), whose collision stays."""
import math

import numpy as np

import fittings as F
from fittings import BARE, CONCRETE, CREAM, TEAL, bolt, plain, sheet, wave
from solids import Mesh, euler, fillet, smooth_path

GREY, HAZARD, STEEL = "mat_steel_painted_grey", "mat_hazard", "steel"


def bays(m, spans, seed, upper=True, top=1.205):
    """Wainscot, rail and panels on what wall is left beside the opening."""
    for k, (a, b) in enumerate(spans):
        F.corrugated(m, TEAL, a, b, .215, top, pitch=(b - a) / max(2, round((b - a) / .2)), seed=seed + k, dents=2); F.kerb(m, CONCRETE, a, b, 0, .225, .37, seed=seed + 4 + k)
        if top > 1.2:
            m.span(BARE, (a, 1.288, -.382), (b, 1.3, -.2), bevel=.004, wear=.6, grime=.15); m.span(BARE, (a, 1.2, -.382), (b, 1.3, -.370), bevel=.004, wear=.8, grime=.12)
            for x in np.linspace(a + .2, b - .2, max(2, round((b - a) / .45))):
                bolt(m, x, 1.25, .382, .010)
        if upper:
            F.panels(m, CREAM, ((max(a, -1.89), min(b, 1.89), 1.312, 2.688, (.55, 0)[k % 2], 1),), seed + 8 + k)


def backed(m, holes):
    """The dark behind the panels, and the face the next room sees, both open where the way through is. holes: x0, x1, y0, y1."""
    x0, x1, y0, y1 = holes
    for a, b, c, e in ((-2, 0, x0, 4), (x1, 0, 2, 4), (x0, y1, x1, 4), *(((x0, 0, x1, y0),) if y0 > 0 else ())):
        plain(m, "steel_dark", (a, b, -.17), (c, e, -.01))


def behind(m, holes):
    x0, x1, y0, y1 = holes
    for a, b, c, e in ((-2, 0, x0, 4), (x1, 0, 2, 4), (x0, y1, x1, 4), *(((x0, 0, x1, y0),) if y0 > 0 else ())):
        v = np.array([(a, b, 0), (c, b, 0), (c, e, 0), (a, e, 0)], float); n = np.tile((0.0, 0.0, 1.0), (4, 1))
        m.add(CONCRETE, v, n, F.face(v, n, np.array([(0, 1, 2), (0, 2, 3)])), 0, .35)
    return m


def surround(m, w, y0, y1, broad, d, mat, seed, foot=True, sill=False):
    """A folded frame round an opening that is 2 w wide: broad: how wide its face is; d: how far it stands out."""
    def bar(a, b, long, hit=False):
        """One length: a, b its inner and outer edge, along x or up y."""
        t = np.linspace(long[0], long[1], max(4, int(abs(long[1] - long[0]) / .14) + 1)); e = np.array([0, .005, .03, broad / 2, broad - .03, broad - .005, broad]) / broad
        T, E = np.meshgrid(t, e, indexing="ij")
        near = np.minimum(E, 1 - E) * broad
        knock = np.clip(wave(T, E * .3, seed, .45, 3) - .55, 0, 1) * np.exp(-((T - .9) / .5) ** 2) * hit
        D = d - .007 * (near < .001) - .018 * knock
        Q = a + (b - a) * E
        return T, Q, D, near, knock
    for s in (-1, 1):
        T, Q, D, near, knock = bar(w, w + broad, (y0 - broad if not foot else 0, y1 + broad), True)
        sheet(m, mat, np.stack([s * Q, T, -D], -1), wear=np.clip(.7 * (near < .006) + .8 * knock, 0, 1), grime=.12 + .4 * np.clip(1 - T / .5, 0, 1), runs=F.runs_down(Q, T, 0, y1 + broad, seed + 1 + s, .3))
        lo, hi = sorted((s * w, s * (w + .008))); m.span(STEEL, (lo, y0, -d + .006), (hi, y1, 0), bevel=.002, wear=.6, grime=.3)
        lo, hi = sorted((s * (w + broad - .008), s * (w + broad))); m.span(BARE, (lo, y0 - broad if not foot else 0, -d + .006), (hi, y1 + broad, -.2), bevel=.002, wear=.5, grime=.4)
        for y in np.arange(y0 + .18, y1, .46):
            bolt(m, s * (w + broad / 2), y, d - .001, .011)
    for lo, hi, on in ((y1, y1 + broad, True), (y0 - broad, y0, sill)):
        if on:
            T, Q, D, near, knock = bar(lo, hi, (-w - .001, w + .001))
            sheet(m, mat, np.stack([T, Q, -D], -1), wear=.7 * (near < .006), grime=.2)
            e, k = (lo, 0) if lo == y1 else (hi, -.008)
            m.span(STEEL, (-w, e + k, -d + .006), (w, e + k + .008, 0), bevel=.002, wear=.6, grime=.35)
            far = hi if lo == y1 else lo; m.span(BARE, (-w - broad, min(far, far + (.008 if lo != y1 else -.008)), -d + .006), (w + broad, max(far, far + (.008 if lo != y1 else -.008)), -.2), bevel=.002, wear=.5, grime=.4)
            for x in np.linspace(-w + .15, w - .15, max(3, round(w * 4))):
                bolt(m, x, (lo + hi) / 2, d - .001, .011)


def wall_crawl():
    m = Mesh(); hole = (-.6, .6, 0, 1.2); backed(m, hole); F.post(m); F.head(m); F.band(m, 1)
    bays(m, ((-1.99, -.70), (.70, 1.99)), 700, upper=False)
    F.upper_panels(m, CREAM, 1.312, 2.688, 0, 712)
    surround(m, .6, 0, 1.2, .10, .455, GREY, 714)
    # Slides for the grille, and the sill it scrapes over
    for s in (-1, 1):
        lo, hi = sorted((s * .572, s * .60)); m.span(STEEL, (lo, .01, -.43), (hi, 1.19, -.415), bevel=.002, wear=.9, grime=.2)
    m.span("mat_steel_tread", (-.6, -.02, -.44), (.6, .008, 0), bevel=.004, wear=.8, grime=.45)
    return behind(F.front(m), hole)


def wall_big():
    m = Mesh(); hole = (-1.8, 1.8, 0, 3.2); backed(m, hole); F.head(m)
    F.poured(m, CONCRETE, -1.99, 1.99, 3.34, 3.63, .30, seed=720); F.poured(m, CONCRETE, -1.99, -1.94, 0, 3.4, .30, seed=721); F.poured(m, CONCRETE, 1.94, 1.99, 0, 3.4, .30, seed=722)
    surround(m, 1.8, 0, 3.2, .14, .452, HAZARD, 724)
    m.span("mat_steel_tread", (-1.8, -.02, -.44), (1.8, .008, 0), bevel=.004, wear=.8, grime=.45)
    for x in (-1.2, 0, 1.2):
        m.span(GREY, (x - .05, 3.36, -.40), (x + .05, 3.60, -.29), bevel=.006, wear=.6, grime=.3)
    return behind(F.front(m), hole)


def wall_window():
    m = Mesh(); hole = (-1.22, 1.22, 1.24, 2.66); backed(m, hole); F.post(m); F.head(m); F.band(m, 0)
    bays(m, ((-1.99, 1.99),), 730, upper=False, top=1.09)
    F.panels(m, CREAM, ((-1.89, -1.33, 1.09, 2.688, .5, 1), (1.33, 1.89, 1.09, 2.688, 0, 0)), 732)
    surround(m, 1.2, 1.25, 2.65, .13, .43, GREY, 734, foot=False, sill=True)
    # Two lights either side of a mullion, each pane in its rubber, and a rail to lean on
    m.span(GREY, (-.045, 1.24, -.41), (.045, 2.66, -.03), bevel=.006, wear=.7, grime=.25)
    for a, b in ((-1.2, -.045), (.045, 1.2)):
        for lo, hi in (((a, 1.25), (b, 1.272)), ((a, 2.628), (b, 2.65)), ((a, 1.25), (a + .022, 2.65)), ((b - .022, 1.25), (b, 2.65))):
            m.span("rubber", (*lo, -.165), (*hi, -.115), bevel=.004, wear=0, grime=.4)
    m.span("glass", (-1.21, 1.24, -.147), (1.21, 2.66, -.133), bevel=.001, wear=0)
    m.rod("mat_brass", (-1.26, 1.07, -.475), (1.26, 1.07, -.475), .019, 12, wear=.6, grime=.15)
    for x in (-1.05, 0, 1.05):
        m.tube(BARE, fillet([(x, 1.055, -.475), (x, 1.02, -.475), (x, .98, -.33)], .02, 3), .009, 8, wear=.6); m.cyl(BARE, .028, .012, (x, .98, -.326), euler(x=-90), 12, wear=.7)
    return behind(F.front(m), hole)


def wall_open():
    """The mouth of a corridor: the section of its ribs (passages.RIB) in a poured wall, its arris striped."""
    m = Mesh(); F.head(m); d = .442
    inner = np.array([(1.48, 0), (1.48, 2.30), (.85, 3.03), (0, 3.03)]); outer = np.array([(1.585, 0), (1.585, 2.338), (.90, 3.135), (0, 3.135)])
    def along(knots, n=(9, 7, 5)):
        return np.vstack([p + (q - p) * np.linspace(0, 1, k + 1)[:-1, None] for p, q, k in zip(knots, knots[1:], n)] + [knots[-1:]])
    whole = lambda c: np.vstack([c, (c * (-1, 1))[-2::-1]])
    I, O = whole(along(inner)), whole(along(outer))
    # Face of the frame, its two edges and the reveal
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(I, axis=0), axis=1))]
    for j, (n0, n1) in enumerate(((0, 9), (9, 16), (16, 26), (26, 33), (33, 42))):
        i, o, t = I[n0:n1 + 1], O[n0:n1 + 1], s[n0:n1 + 1]
        e = np.array([0, .05, .3, .7, .95, 1]); P = i[:, None] * (1 - e[None, :, None]) + o[:, None] * e[None, :, None]
        knock = np.clip(wave(t[:, None] + 0 * e, 0 * t[:, None] + e * .3, 740, .5, 3) - .6, 0, 1)
        D = d - .006 * ((e < .01) | (e > .99))[None] - .018 * knock
        sheet(m, HAZARD, np.dstack([P, -D]), wear=np.clip(.6 * ((e < .06) | (e > .94))[None] + .8 * knock, 0, 1), grime=.15 + .4 * np.clip(1 - P[..., 1] / .5, 0, 1))
        c = (i[0] + i[-1]) / 2; mid = np.array([0, 1.5]) - c
        for ring, sg, far, mat in ((i, 1, .0, CONCRETE), (o, -1, .27, BARE)):
            z = np.linspace(d - .006, far, 5 if sg > 0 else 2)
            sheet(m, mat, np.stack([np.c_[ring, np.full(len(ring), -q)] for q in z], 1), wear=0 if sg > 0 else .3, grime=.2 + .35 * (np.arange(len(z)) / len(z))[None], out=(sg * mid[0], sg * mid[1], 0))
        for q in range(1, n1 - n0, 3):
            c = (i[q] + o[q]) / 2; bolt(m, c[0], c[1], d - .001, .011)
    # The wall about it, out to the edges of the cell
    C = whole(along(np.array([(1.57, 0), (1.57, 2.33), (1.24, 2.73), (.89, 3.12), (0, 3.12)]), (9, 4, 3, 5))); R = whole(along(np.array([(1.995, 0), (1.995, 2.7), (1.995, 3.63), (1.0, 3.63), (0, 3.63)]), (9, 4, 3, 5)))
    e = np.linspace(0, 1, 5); P = C[:, None] * (1 - e[None, :, None]) + R[:, None] * e[None, :, None]
    step = np.floor(P[..., 1] / .31)
    sheet(m, CONCRETE, np.dstack([P, -(.300 + .0035 * np.sin(step * 5.1) + .002 * wave(P[..., 0], P[..., 1], 745, .6, 3))]), grime=.14 + .30 * np.clip(1 - P[..., 1] / .6, 0, 1) + .3 * np.exp(-((P[..., 1] - 3.45) / .12) ** 2))
    for a, b in ((-1.995, -1.585), (1.585, 1.995)):
        F.kerb(m, CONCRETE, a, b, 0, .225, .372, seed=747 + int(a > 0))
    F.conduit(m, [(-1.99, 3.47, -.318), (1.99, 3.47, -.318)], .019)
    plain(m, "steel_dark", (-2, 3.2, -.25), (2, 4, -.01)); plain(m, "steel_dark", (-2, 0, -.25), (-1.6, 3.3, -.01)); plain(m, "steel_dark", (1.6, 0, -.25), (2, 3.3, -.01))
    m = F.front(m)
    B = np.stack([np.c_[C, 0 * C[:, :1]], np.c_[R, 0 * R[:, :1]]], 1); B[:, 1, 1] = np.where(R[:, 1] > 3.6, 4.0, R[:, 1]); B[:, 0, :2] = I[np.linspace(0, len(I) - 1, len(C)).round().astype(int)]
    sheet(m, "steel_dark", B, grime=.6, out=(0, 0, 1))
    return m


def wall_cable(v=0):
    """The panel wall with two trays of cable across it and the box that feeds the room."""
    m = F.wall_panel(2 if v else 0)
    for k, y in enumerate((3.33, 3.02)):
        for lo, hi in (((-2, y, -.535), (2, y + .055, -.529)), ((-2, y, -.345), (2, y + .055, -.339))):
            m.span("steel_galv", lo, hi, bevel=.002, wear=.7, grime=.25)
        for x in np.arange(-1.9, 1.95, .2):
            m.span("steel_galv", (x - .010, y + .002, -.532), (x + .010, y + .008, -.342), bevel=.001, wear=.5, grime=.35)
        for x in (-1.3, .1, 1.45):
            m.span(BARE, (x - .02, y - .030, -.535), (x + .02, y, -.30), bevel=.004, wear=.7, grime=.3); m.beam(BARE, (x, y - .028, -.50), (x, y - .20, -.325), (.03, .008), (1, 0, 0), bevel=.002, wear=.6, grime=.3); m.span(BARE, (x - .025, y - .23, -.332), (x + .025, y + .03, -.300), bevel=.004, wear=.6, grime=.3)
        for i, (mat, r) in enumerate((("rubber", .020), ("cable_red", .012), ("rubber", .024), ("cable_yellow", .011), ("rubber", .017))):
            x = np.linspace(-2, 2, 21); m.tube(mat, np.stack([x, y + .008 + r + .010 * np.sin(x * 3 + i * 2.1 + k) ** 2 * (np.abs(x) < 1.95), -.375 - i * .032 + .008 * np.sin(x * 2.3 + i) * (np.abs(x) < 1.95)], 1), r, 7, cap=False, grime=.35)
    # The box: door on hinges, its catch, a plate, and the armoured cable up into the lower tray
    x0, x1, y0, y1, d = .60, 1.20, 1.55, 2.35, .50
    m.span(GREY, (x0, y0, -d + .022), (x1, y1, -.30), bevel=.006, wear=.6, grime=.25); F.cassette(m, GREY, x0 + .006, x1 - .006, y0 + .006, y1 - .006, d, seed=760, fold=.018, bolts=False, foul=.2, dents=1, soft=True)
    for y in (y0 + .12, y1 - .16):
        m.cyl(STEEL, .008, .06, (x0 - .003, y, -d + .012), seg=8, wear=.6)
    m.cyl("mat_brass", .020, .012, (x1 - .06, 1.95, -d), euler(x=-90), 14, wear=.8); m.box("mat_brass", (.010, .070, .012), (x1 - .06, 1.95, -d - .016), euler(z=24), bevel=.003, wear=.9)
    m.span("mat_brass", (.80, 2.18, -d - .003), (1.0, 2.24, -d + .002), bevel=.0015, wear=.5, grime=.35)
    for x, r in ((.78, .024), (.93, .018), (1.03, .018)):
        m.tube("rubber", smooth_path([(x, y1 - .02, -.41), (x, y1 + .22, -.41), (x + .02, 2.90, -.43), (x + .03, 3.04, -.44)], .08), r, 8, grime=.35); m.lathe("mat_brass", [(r, 0), (r * 1.7, 0), (r * 1.7, .030), (r, .042)], (x, y1, -.41), seg=12, wear=.7)
    return F.outside(F.front(m))


PIECES = {"wall_open": wall_open, "wall_window": wall_window, "wall_crawl": wall_crawl, "wall_big": wall_big, "wall_cable": wall_cable}
