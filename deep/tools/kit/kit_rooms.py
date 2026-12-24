"""Room shell on the 4 m grid. Cell pieces: origin at the centre of the cell floor; walls stand on the cell's
forward edge (Blender +Y, Godot -Z), inside the cell, and face its centre."""
import math

from kitlib import V, asset, fillet, rot, variant

CON, TEAL, CREAM, GREY = "mat_concrete", "mat_steel_painted_teal", "mat_steel_painted_cream", "mat_steel_painted_grey"
STEEL, HAZ, BRASS, RUST, TREAD = "mat_steel_bare", "mat_hazard", "mat_brass", "mat_rust", "mat_steel_tread"
WARM, COLD, RED, GREEN = "mat_emissive_warm", "mat_emissive_cold", "mat_emissive_red", "mat_emissive_green"
RUB, GRATE, GLASS, TILE = "mat_rubber", "mat_grating", "mat_glass", "mat_tile"

BACK, FACE, RIB = 2.0, 1.74, 1.60
WALL = dict(ao=1.0, context=[((-6, -6, -.3), (6, 6, 0)), ((-6, -6, 3.7), (6, 6, 4))], yaw=205, budget=3000,
            origin="cell centre, wall on the -Z edge")
KERB, WAIN, RAIL, PANEL, CAST = .22, 1.2, 1.3, 2.7, 3.6
TILED = 2.75


def seg(p, x0, x1, z0, z1, rivets=True):
    """Part of a clad wall, x0..x1 by z0..z1. Details follow fixed height bands so any cut-out lines up.
    p.style picks the cladding: wainscot (ground floor), upper (cream panels only), tiled (white tile to 2.75 m)."""
    style = getattr(p, "style", "wainscot")

    def band(a, b):
        lo, hi = max(a, z0), min(b, z1)
        return (lo, hi) if hi - lo > .02 else None

    ends = [z0, *[z for z in (PANEL + .06, CAST) if z0 + .02 < z < z1 - .02], z1]
    for i, (a, c) in enumerate(zip(ends, ends[1:])):
        cast = a >= PANEL and c <= CAST
        p.span((x0, FACE, a), (x1, BACK, c), CON, bevel=0, tess=(.7, 0, .42) if cast else 0, skip=("z" if i else "") + ("Z" if i < len(ends) - 2 else ""))
    if style == "upper":
        if b := band(0, .1):
            p.span((x0, FACE - .03, b[0]), (x1, FACE, b[1]), STEEL, bevel=.01, skip="Yz", tess=(1, 0, 0))
        for lo, hi in ((.1, 1.4), (1.4, PANEL)):
            if b := band(lo, hi):
                panels(p, x0, x1, b, rivets)
        if b := band(1.36, 1.44):  # cover strip over the joint
            p.span((x0, FACE - .055, b[0]), (x1, FACE, b[1]), CREAM, bevel=.008, skip="Y", tess=(1, 0, 0))
    elif style == "tiled":
        if b := band(0, .125):  # coved skirting
            p.span((x0, FACE - .05, b[0]), (x1, FACE, b[1]), TILE, bevel=.018, skip="Yz", tess=(.7, 0, 0))
        if b := band(.125, TILED):
            tiles(p, x0, x1, *b)
        if b := band(1.25, 1.375):
            p.span((x0, FACE - .034, b[0] + .004), (x1, FACE, b[1] - .004), TEAL, bevel=.008, skip="Y", tess=(.7, 0, 0))
    if b := band(0, KERB) if style == "wainscot" else None:
        p.span((x0, RIB + .03, b[0]), (x1, FACE, b[1]), CON, bevel=.03, skip="Yz", tess=(1, 0, 0))
    if b := band(KERB, WAIN) if style == "wainscot" else None:
        p.corrugated(x0, x1, *b, FACE - .012, TEAL, tess_z=2)
    if b := band(WAIN, RAIL) if style == "wainscot" else None:
        p.span((x0, RIB + .02, b[0]), (x1, FACE, b[1]), STEEL, bevel=.012, skip="Y")
        if rivets:
            n = max(2, round((x1 - x0) / .5))
            d = (x1 - x0) / n
            p.rivets((x0 + d / 2, RIB + .02, WAIN + .05), (x1 - d / 2, RIB + .02, WAIN + .05), n, (0, -1, 0), .014)
    if b := band(RAIL, PANEL) if style == "wainscot" else None:
        panels(p, x0, x1, b, rivets)
    if b := band(PANEL, CAST):
        p.span((x0, FACE - .02, b[0]), (x1, FACE, b[0] + .06), STEEL, bevel=.01, skip="Y")
        if x1 - x0 > .9 and b[1] - b[0] > .5:
            n = round((x1 - x0) / 1)
            for i in range(n):  # form-tie cones left by the shuttering
                x = x0 + (i + .5) * (x1 - x0) / n
                p.lathe([(.05, 0), (.038, .012), (.03, .004)], CON, (x, FACE, 3.2), (0, -1, 0), 8, cap1=True, wear=.5)
    if b := band(CAST, 4.0):
        p.span((x0, RIB + .01, b[0]), (x1, FACE, b[1]), CON, bevel=.03, skip="YZ", tess=(1, 0, 0))


def panels(p, x0, x1, b, rivets=True):
    """Riveted cream enamel sheets between heights b[0] and b[1]."""
    cuts = sorted({x0, x1, *[c for c in (0,) if x0 + .3 < c < x1 - .3]})
    for a, c in zip(cuts, cuts[1:]):
        p.span((a + .008, FACE - .045, b[0] + .012), (c - .008, FACE, b[1] - .012), CREAM, bevel=.01, skip="Y", tess=(1, 0, .7), uvoff=(p.rng.random(), p.rng.random()))
        if rivets and c - a > .6:
            for x in (a + .06, c - .06):
                k = max(2, round((b[1] - b[0]) / .45))
                p.rivets((x, FACE - .045, b[0] + .08), (x, FACE - .045, b[1] - .08), k, (0, -1, 0), .013, CREAM)


def tiles(p, x0, x1, z0, z1, lost=()):
    """Glazed tiling on the texture's own 12.5 cm module. Tiles listed in p.lost (column, row from cell corner) have fallen off."""
    t, lost = .125, getattr(p, "lost", set())
    rows = [k for k in range(32) if z0 - .01 < (k + .5) * t < z1 + .01]
    runs = {}
    for k in rows:  # maximal runs of sound tiles in each row, then equal runs stacked into sheets
        edges, a = [], x0
        for i in range(32):
            l, r = -2 + i * t, -2 + (i + 1) * t
            if (i, k) in lost and l >= x0 - .001 and r <= x1 + .001:
                if l - a > .01:
                    edges.append((a, l))
                a = r
                p.span((l + .016, FACE - .007, k * t + .016), (r - .016, FACE, (k + 1) * t - .016), CON, bevel=0, skip="Y")  # dab of mortar
        if x1 - a > .01:
            edges.append((a, x1))
        for e in edges:
            runs.setdefault(e, []).append(k)
    for (a, c), ks in runs.items():
        ks = sorted(ks)
        while ks:
            n = next((i for i in range(1, len(ks)) if ks[i] != ks[i - 1] + 1), len(ks))
            lo, hi = max(z0, ks[0] * t), min(z1, (ks[n - 1] + 1) * t)
            p.span((a, FACE - .022, lo), (c, FACE, hi), TILE, bevel=0, skip="Y", tess=(.55, 0, .55))
            ks = ks[n:]


def end_ribs(p, sides=(-1, 1)):
    """Half an I-beam at each end; two neighbours make a whole one."""
    for s in sides:
        a, b = sorted((s * 1.89, s * 2.0))
        p.span((a, RIB, .0), (b, RIB + .03, 3.62), STEEL, bevel=.008, skip="Yz" + ("X" if s > 0 else "x"), tess=(0, 0, .9))
        a, b = sorted((s * 1.96, s * 2.0))
        p.span((a, RIB + .03, 0), (b, FACE, 3.62), STEEL, bevel=0, skip="YyZz" + ("X" if s > 0 else "x"))
        for z in (.35, .75, 1.5, 2.0, 2.5, 3.0, 3.4):
            p.rivet((s * 1.925, RIB, z), (0, -1, 0), .015, seg=5)
        a, b = sorted((s * 1.84, s * 2.0))
        p.span((a, RIB - .025, 0), (b, RIB + .03, .16), STEEL, bevel=.012, skip="Yz" + ("X" if s > 0 else "x"))


def opening(p, w, z0, z1, frame=.15, hazard=True, sill=True):
    """Steel lining and trim for a rectangular opening of clear width w, z0..z1."""
    h, y0, y1 = w / 2, RIB - .05, BACK
    for s in (-1, 1):
        a, b = sorted((s * h, s * (h + frame)))
        p.span((a, y0, z0 if z0 else 0), (b, y1, z1 + frame), STEEL, bevel=.018, tess=(0, 0, .9))
        if hazard:
            a, b = sorted((s * (h + .025), s * (h + frame - .025)))
            p.span((a, y0 - .012, max(z0, .02)), (b, y0 + .01, z1 + .05), HAZ, bevel=.006, skip="Y")
    p.span((-h, y0, z1), (h, y1, z1 + frame), STEEL, bevel=.018, tess=(.9, 0, 0))
    p.rivets((-h + .15, y0, z1 + frame / 2), (h - .15, y0, z1 + frame / 2), max(3, round(w / .4)), (0, -1, 0), .016)
    if z0 and sill:
        p.span((-h - frame, y0 - .03, z0 - frame), (h + frame, y1, z0), STEEL, bevel=.018, tess=(.9, 0, 0))
    elif not z0:
        p.span((-h, y0, -.02), (h, y1, .014), TREAD, bevel=.01)


@asset("kit", sockets="props against wall at z = -1.6", **WALL)
def wall_solid(a):
    """Plain room wall: ribbed teal wainscot, cream panels, cast concrete above."""
    p = a.part()
    seg(p, -2, 2, 0, 4)
    end_ribs(p)
    p.col((-2, RIB, 0), (2, BACK, 4))


@asset("kit", sockets="props against wall at z = -1.6", **WALL)
def wall_upper(a):
    """Upper-storey wall: riveted cream panels from the floor up, no kerb or wainscot. Stack it on wall_solid in tall halls, or use it upstairs."""
    p = a.part()
    p.style = "upper"
    seg(p, -2, 2, 0, 4)
    end_ribs(p)
    p.col((-2, RIB, 0), (2, BACK, 4))


@asset("kit", sockets="opening 2.4 x 1.4 m, sill 1.25 m", **WALL)
def wall_upper_window(a):
    """Upper-storey wall with the marine window, for galleries and offices that look down into a hall. Glass is a separate node."""
    window_wall(a, "upper")


LOST = {(5, 8), (6, 8), (6, 9), (5, 7), (6, 7), (7, 7), (6, 6), (4, 7), (20, 15), (21, 15), (21, 16), (26, 3), (27, 3), (27, 4), (26, 2), (28, 3), (13, 18), (30, 12)}


@asset("kit", sockets="props against wall at z = -1.6", **WALL)
def wall_tiled(a):
    """White-tiled wall for washrooms and the kitchen: coved skirting, teal band, tiles fallen away in patches."""
    p = a.part()
    p.style, p.lost = "tiled", LOST
    seg(p, -2, 2, 0, 4)
    for i, (x, y) in enumerate(((-1.25, 1.62), (-1.1, 1.52), (1.36, 1.58), (1.5, 1.45), (1.42, 1.64))):  # what fell off
        p.box((x, y, .012), (.12, .11, .014), TILE, .003, rot(0, 9 * (i % 2), 37 * i), uvoff=(i * .0625, 0))
    end_ribs(p)
    p.col((-2, RIB, 0), (2, BACK, 4))


@asset("kit", sockets="clear 2.0 x 2.6 m; door_bulkhead at z = -2", **WALL)
def wall_tiled_doorway(a):
    """Doorway, 2 x 2.6 m, for tiled rooms. Takes door_bulkhead."""
    door_wall(a, 2.0, 2.6, False, "tiled")


@asset("kit", sockets="props against wall at z = -1.6", **WALL)
def wall_concrete(a):
    """Bare cast wall with board marks and form-tie holes, for stores, plant rooms and the shaft."""
    p = a.part()
    p.span((-2, FACE, 0), (2, BACK, 4), CON, bevel=0)
    p.span((-2, RIB + .03, 0), (2, FACE, KERB), CON, bevel=.03, skip="Yz", tess=(1, 0, 0))
    for x0, x1 in ((-2, 0), (0, 2)):
        for z0, z1 in ((KERB, 1.35), (1.35, 2.5), (2.5, 3.6)):
            p.span((x0 + .012, FACE - .04, z0 + .012), (x1 - .012, FACE, z1 - .012), CON, bevel=.012, skip="Y", tess=(.9, 0, .6))
            for x in (x0 + .5, x1 - .5):
                p.lathe([(.055, 0), (.045, .014), (.034, .002)], CON, (x, FACE - .04, (z0 + z1) / 2), (0, -1, 0), 8, cap1=True, wear=.6)
    p.span((-2, RIB + .01, CAST), (2, FACE, 4), CON, bevel=.03, skip="YZ", tess=(1, 0, 0))
    end_ribs(p)
    p.col((-2, RIB, 0), (2, BACK, 4))


@asset("kit", sockets="opening 2.4 x 1.4 m, sill 1.25 m", **WALL)
def wall_window(a):
    """Marine window, 2.4 x 1.4 m, armoured glass in a bolted frame. Glass is a separate node."""
    window_wall(a, "wainscot")


def window_wall(a, style):
    p = a.part()
    p.style = style
    w, z0, z1 = 1.2, 1.25, 2.65
    seg(p, -2, -w - .1, 0, 4, False), seg(p, w + .1, 2, 0, 4, False)
    seg(p, -w - .1, w + .1, 0, z0 - .1, False), seg(p, -w - .1, w + .1, z1 + .1, 4, False)
    end_ribs(p)
    # Frame with rounded corners: outer ring minus rounded opening, as four mitred pieces.
    r = .28
    y0, y1 = RIB - .04, BACK + .0
    ow, oz0, oz1 = w + .16, z0 - .16, z1 + .16
    for sx in (-1, 1):
        for up in (0, 1):
            zc = z1 - r if up else z0 + r
            zo = oz1 if up else oz0
            zm = (z0 + z1) / 2
            arc = []
            for i in range(6):
                t = math.radians(90 * i / 5)
                arc.append((sx * (w - r + r * math.cos(t)), zc + (r if up else -r) * math.sin(t)))
            poly = [(sx * w, zm), *arc, (0, z1 if up else z0), (0, zo), (sx * ow, zo), (sx * ow, zm)]
            p.prism([(x, z) for x, z in poly], y1 - y0, STEEL, .014, "xz", (0, (y0 + y1) / 2, 0), bevel_angle=40)
    for x in (-1.0, -.5, 0, .5, 1.0):
        for z in (z0 - .085, z1 + .085):
            p.bolt((x, y0, z), (0, -1, 0), .026)
    for z in (1.5, 1.95, 2.4):
        for x in (-w - .08, w + .08):
            p.bolt((x, y0, z), (0, -1, 0), .026)
    p.span((-.045, y0 + .04, z0), (.045, y1 - .03, z1), STEEL, bevel=.012)
    p.span((-1.3, RIB - .1, z0 - .2), (1.3, RIB + .05, z0 - .16), BRASS, bevel=.01)
    g = a.part("glass", (0, 1.86, (z0 + z1) / 2))
    g.no_ao = True
    g.span((-w - .02, 1.85, z0 - .02), (w + .02, 1.87, z1 + .02), GLASS, bevel=0)
    g.col((-w, 1.84, z0), (w, 1.88, z1))
    p.col((-2, RIB, 0), (2, BACK, z0)), p.col((-2, RIB, z1), (2, BACK, 4))
    p.col((-2, RIB, z0), (-w, BACK, z1)), p.col((w, RIB, z0), (2, BACK, z1))


def door_wall(a, w, h, hazard=True, style="wainscot"):
    p = a.part()
    p.style = style
    f = .15
    x = w / 2 + f - .01
    if x < 1.9:
        seg(p, -2, -x, 0, 4), seg(p, x, 2, 0, 4)
    else:
        for s in (-1, 1):
            p.span(*sorted_box((s * x, FACE, 0), (s * 2, BACK, 4)), CON, bevel=0)
    seg(p, -x, x, h + f - .01, 4)
    if x < 1.9:
        end_ribs(p)
    opening(p, w, 0, h, f, hazard)
    for s in (-1, 1):
        a0, b0 = sorted((s * (w / 2), s * 2))
        p.col((a0, RIB - .04, 0), (b0, BACK, 4))
    p.col((-w / 2, RIB - .04, h), (w / 2, BACK, 4))
    return p


def sorted_box(a, b):
    return tuple(map(min, a, b)), tuple(map(max, a, b))


@asset("kit", sockets="clear 2.0 x 2.6 m; door_bulkhead at z = -2", **WALL)
def wall_doorway(a):
    """Doorway, 2 x 2.6 m, steel lined with hazard jambs. Takes door_bulkhead."""
    p = door_wall(a, 2.0, 2.6)
    # Lamp housing over the door; put a wall lamp or sign here.
    p.span((-.5, RIB - .03, 2.86), (.5, FACE, 3.2), GREY, bevel=.02, skip="Y")


@asset("kit", sockets="clear 3.6 x 3.2 m; door_blast at z = -2", **WALL)
def wall_doorway_big(a):
    """Vehicle doorway, 3.6 x 3.2 m. Takes door_blast."""
    door_wall(a, 3.6, 3.2)


@asset("kit", sockets="clear opening matches a corridor end", **WALL)
def wall_corridor(a):
    """Room wall with an open, unframed throat the exact shape of a corridor end."""
    from kit_corridor import SECTION
    p = a.part()
    x = 1.72
    for s in (-1, 1):
        p.span(*sorted_box((s * x, FACE - .03, 0), (s * 2, BACK, 4)), CON, bevel=0, skip="", tess=(0, 0, 1))
    outer = [(-x, 0), (-x, 4), (x, 4), (x, 0)]
    inner = [(w, h) for w, h in SECTION] + [(-w, h) for w, h in SECTION[::-1]]
    for s in (-1, 1):
        poly = [(s * w, h) for w, h in SECTION] + [(0, SECTION[-1][1]), (0, 4), (s * x, 4), (s * x, 0)]
        p.prism(poly, BACK - RIB + .02, CON, .03, "xz", (0, (BACK + RIB - .02) / 2, 0), both=True, bevel_angle=25)
    # steel lip round the throat
    for s in (-1, 1):
        pts = [(s * w, h) for w, h in SECTION] + [(0, SECTION[-1][1])]
        out = [(s * (w + .1), h) for w, h in SECTION[:2]] + [(s * (SECTION[2][0] + .05), SECTION[2][1] + .1), (0, SECTION[-1][1] + .1)]
        p.prism(pts + out[::-1], .03, HAZ, .006, "xz", (0, RIB - .03, 0), bevel_angle=50)
    p.span((-2, RIB + .01, CAST), (2, FACE, 4), CON, bevel=.03, skip="YZ", tess=(1, 0, 0))
    p.col((-2, RIB - .04, 0), (-1.5, BACK, 4)), p.col((1.5, RIB - .04, 0), (2, BACK, 4))
    p.col((-1.5, RIB - .04, 3.1), (1.5, BACK, 4))
    for s in (-1, 1):
        p.hull([(s * 1.5, y, z) for y in (RIB - .04, BACK) for z in (2.35, 3.1)] + [(s * .85, y, 3.1) for y in (RIB - .04, BACK)])


@asset("kit", sockets="valve wheels at 1.1 m", **WALL)
def wall_pipes(a):
    """Room wall carrying four service pipes with brackets, flanges and a brass valve."""
    p = a.part()
    seg(p, -2, 2, 0, 4, False)
    end_ribs(p)
    p.xf = p.xf  # pipes run edge to edge, so neighbours join
    for z, r, m in ((3.22, .11, TEAL), (2.92, .075, RUST), (2.72, .05, BRASS)):
        p.tube([(-2, RIB - r - .02, z), (2, RIB - r - .02, z)], r, m, 10, caps=False)
        for x in (-1.0, 1.0):
            p.cyl((x, RIB - r - .02, z), r * 1.45, .05, STEEL, (1, 0, 0), 10, .008)
    for x in (-1.6, 0, 1.6):  # hangers
        p.span((x - .03, RIB - .28, 2.6), (x + .03, RIB - .25, 3.4), STEEL, bevel=.006)
        p.span((x - .03, RIB - .26, 3.36), (x + .03, RIB + .05, 3.41), STEEL, bevel=.006)
        p.span((x - .03, RIB - .26, 2.58), (x + .03, RIB + .05, 2.63), STEEL, bevel=.006)
    path = fillet([(.55, RIB - .1, 2.92), (.55, RIB - .1, 0)], 0)
    p.tube(path, .06, RUST, 8, caps=False)
    p.cyl((.55, RIB - .1, .06), .11, .12, CON, bevel=.02)
    p.cyl((.55, RIB - .1, 2.92), .1, .22, RUST, seg=8)
    for z in (.95, 1.25):
        p.cyl((.55, RIB - .1, z), .095, .035, STEEL, seg=10, bevel=.006)
    p.cyl((.55, RIB - .1, 1.1), .085, .24, BRASS, seg=10)
    p.cyl((.55, RIB - .22, 1.1), .03, .16, BRASS, (0, 1, 0), 8)
    wheel(p, (.55, RIB - .3, 1.1), (0, -1, 0), .15, "mat_steel_painted_red")
    p.col((-2, RIB, 0), (2, BACK, 4))
    p.col((-2, RIB - .28, 2.55), (2, RIB, 3.45))
    p.col((.4, RIB - .22, 0), (.7, RIB, 2.7))


def wheel(p, c, n, r, mat, spokes=4, tube=.014):
    """Hand wheel facing n."""
    from kitlib import frame
    c, m = V(*c), frame(n)
    pts = [c + m @ V(math.cos(t) * r, math.sin(t) * r, 0) for t in [2 * math.pi * i / 16 for i in range(16)]]
    p.tube(pts, tube, mat, 6, closed=True, wear=.4)
    for i in range(spokes):
        t = 2 * math.pi * i / spokes
        p.tube([c - m @ V(0, 0, .02), c + m @ V(math.cos(t) * r, math.sin(t) * r, 0)], tube * .75, mat, 5, caps=False, wear=.3)
    p.cyl(c - m @ V(0, 0, .015), r * .2, .05, mat, n, 8, .008)


@asset("kit", sockets="passable gap about 1.6 x 2.2 m", **WALL)
def wall_breached(a):
    """Burst wall: jagged hole you can walk through, bent bars, hanging cladding and rubble."""
    p = a.part()
    g = p.rng
    left = [(-1.28, 0), (-.98, .35), (-1.12, .8), (-.92, 1.25), (-1.05, 1.7), (-.8, 2.15), (-.42, 2.42), (-.12, 2.38), (.0, 2.62)]
    right = [(1.2, 0), (1.05, .4), (.94, .9), (1.16, 1.3), (.98, 1.75), (1.02, 2.1), (.6, 2.3), (.35, 2.6), (.0, 2.62)]
    for s, prof in ((-1, left), (1, right)):
        p.prism(prof + [(0, 4), (s * 2, 4), (s * 2, 0)], BACK - FACE, CON, .035, "xz", (0, (BACK + FACE) / 2, 0), bevel_angle=8, tess=(1, 1, 0))
        x0, x1 = sorted((s * 1.4, s * 2.0))
        p.corrugated(x0, x1, KERB, WAIN - .1, FACE - .012, TEAL, tess_z=2)
        p.span((x0, RIB + .03, 0), (x1, FACE, KERB), CON, bevel=.03, skip="Yz")
        p.span((x0 + .03, FACE - .045, RAIL), (x1, FACE, PANEL), CREAM, bevel=.01, skip="Y", tess=(0, 0, .7))
        p.span((x0 - .1 * (s > 0), RIB + .02, WAIN), (x1 + .1 * (s < 0), FACE, RAIL), STEEL, bevel=.012, skip="Y")
    end_ribs(p)
    p.span((-2, RIB + .01, CAST), (2, FACE, 4), CON, bevel=.03, skip="YZ", tess=(1, 0, 0))
    # A sheet torn loose, peeling into the room.
    with p.at((-1.22, FACE - .05, .25), rot(0, 6, 38)):
        p.corrugated(0, .5, 0, 1.0, 0, TEAL, tess_z=2)
        with p.at((.5, -.004, 0), rot(0, 0, 180)):
            p.corrugated(0, .5, 0, 1.0, .004, RUST)
    with p.at((1.36, FACE - .03, 2.68), rot(0, 14, -30)):
        p.span((-.75, -.03, -1.0), (0, 0, 0), CREAM, bevel=.01, tess=(0, 0, .5))
    # Reinforcement.
    for i, (x, z, dx, dz) in enumerate([(-.95, .5, .38, .12), (-.98, 1.0, .5, -.1), (-.9, 1.5, .33, .18), (-.75, 2.1, .3, -.25), (-.3, 2.42, .05, -.42),
                                        (1.0, .6, -.35, .05), (1.02, 1.2, -.42, -.2), (.98, 1.7, -.3, .12), (.62, 2.28, -.18, -.4), (.2, 2.6, .06, -.35)]):
        y = 1.87 + g.uniform(-.06, .06)
        p.tube(fillet([(x - dx * .6, y, z), (x + dx * .4, y, z + dz * .1), (x + dx, y - g.uniform(.05, .3), z + dz)], .1, 3), .011, RUST, 5, wear=.3)
    for i in range(26):
        s = g.uniform(.07, .34) if i > 5 else g.uniform(.3, .46)
        x = g.uniform(-1.35, 1.35)
        side = 1 if x > 0 else -1
        if abs(x) < .72:
            s *= .32
        p.rock((x, FACE - .15 - abs(g.gauss(0, .38)), s * .22), (s, s * .85, s * .6), CON, seed=i, cuts=9)
    # Slabs of the wall itself, thrown into the room with bars still in them.
    for x, y, z, w, h, r in ((-1.18, 1.18, .2, .75, .5, (68, 8, 24)), (1.22, 1.2, .24, .62, .66, (62, -14, -30)), (1.02, .72, .08, .5, .42, (12, 6, 40)), (-.98, .66, .07, .42, .36, (-8, 10, 70))):
        with p.at((x, y, z), rot(*r)):
            poly = [(-w / 2, -h * .35), (-w * .2, -h / 2), (w * .34, -h * .42), (w / 2, h * .1), (w * .2, h / 2), (-w * .3, h * .38)]
            p.prism(poly, .17, CON, .02, "xz", bevel_angle=20)
            for k in (-1, 1):
                p.tube([(k * w * .2, 0, h * .3), (k * w * .22, .01, h * .62), (k * w * .3, -.07, h * .82)], .011, RUST, 5, wear=.3)
    p.hull([(x, y, z) for x in (-1.6, -.85) for y, z in ((.95, 0), (RIB, 0), (RIB, .5))]), p.hull([(x, y, z) for x in (.9, 1.6) for y, z in ((.95, 0), (RIB, 0), (RIB, .55))])
    p.col((-2, RIB, 0), (-.95, BACK, 4)), p.col((.98, RIB, 0), (2, BACK, 4)), p.col((-.95, RIB, 2.5), (.98, BACK, 4))


@asset("kit", sockets="crawl opening 1.2 x 1.2 m at floor level", **WALL)
def wall_vent(a):
    """Room wall with a crawl opening. The grille is node `grille`; hide or drop it to open."""
    p = a.part()
    w, h = .6, 1.2
    x = w + .09
    seg(p, -2, -x, 0, 4), seg(p, x, 2, 0, 4), seg(p, -x, x, h + .09, 4, True)
    end_ribs(p)
    opening(p, w * 2, 0, h, .1, False)
    for s in (-1, 1):
        p.col(*sorted_box((s * w, RIB - .04, 0), (s * 2, BACK, 4)))
    p.col((-w, RIB - .04, h), (w, BACK, 4))
    grille(a, RIB - .06)


def grille(a, y):
    w, h = .6, 1.2
    g = a.part("grille", (0, y, 0))
    for s in (-1, 1):
        g.span(*sorted_box((s * (w - .06), y - .02, .02), (s * (w + .06), y + .02, h + .06)), GREY, bevel=.008)
    for z in (.02, h - .06):
        g.span((-w + .06, y - .018, z), (w - .06, y + .018, z + .12), GREY, bevel=.008)
    for i in range(9):
        g.box((0, y, .2 + i * .108), (w * 2 - .1, .012, .085), GREY, .003, rot(38, 0, 0))
    for x in (-w, w):
        for z in (.08, h):
            g.bolt((x, y - .02, z), (0, -1, 0), .022, .02, BRASS)
    g.col((-w - .06, y - .02, 0), (w + .06, y + .02, h + .06))


@asset("kit", ao=1.0, context=WALL["context"], yaw=205, origin="cell centre, pilaster in the +X -Z corner")
def wall_corner(a):
    """Corner pilaster, inside or outside corners. Always use one where two walls meet, it hides the overlap."""
    pilaster(a, True)


@asset("kit", ao=1.0, context=WALL["context"], yaw=205, origin="cell centre, pilaster in the +X -Z corner")
def wall_corner_upper(a):
    """Corner pilaster without the hazard paint, to stack above wall_corner in tall halls or use with wall_upper."""
    pilaster(a, False)


def pilaster(a, hazard):
    p = a.part()
    lo = 1.54
    p.span((lo + .03, lo + .03, .24), (2, 2, 3.56), CON, bevel=.05, skip="", tess=(0, 0, .7))
    for z0, z1 in ((0, .26), (3.5, 4.0)):
        p.span((lo, lo, z0), (2, 2, z1), CON, bevel=.035)
    # steel angle on the exposed corner, hazard painted at body height
    for z0, z1, m in ((.26, 1.32, HAZ), (1.32, 1.38, STEEL)) if hazard else ((.26, 3.5, STEEL),):
        p.prism([(lo + .015, lo + .015), (lo + .17, lo + .015), (lo + .17, lo + .035), (lo + .035, lo + .035), (lo + .035, lo + .17), (lo + .015, lo + .17)],
                z1 - z0, m, .005, "xy", (0, 0, (z0 + z1) / 2))
    for z in (.4, .8, 1.2):
        p.rivet((lo + .12, lo + .015, z), (0, -1, 0), .013)
        p.rivet((lo + .015, lo + .12, z), (-1, 0, 0), .013)
    p.col((lo, lo, 0), (2, 2, 4))


FLOOR = dict(ao=.6, yaw=205, origin="cell centre, walking surface at y = 0", budget=3000)


def slab(p, top=-.012, mat=CON):
    p.span((-2, -2, -.15), (2, 2, top), mat, bevel=0, tess=(1, 1, 0))
    p.col((-2, -2, -.15), (2, 2, 0))


@asset("kit", **FLOOR)
def floor_plate(a):
    """Tread-plate floor, four bolted plates on a slab."""
    p = a.part()
    slab(p, -.03)
    for x in (-1, 1):
        for y in (-1, 1):
            p.span((x - .994, y - .994, -.03), (x + .994, y + .994, 0), TREAD, bevel=.006, skip="z", tess=(.66, .66, 0))
            for i in (-1, 1):
                for j in (-1, 1):
                    p.lathe([(.022, 0), (.018, .004)], STEEL, (x + i * .9, y + j * .9, 0), (0, 0, 1), 8, cap1=True, wear=.5)


@asset("kit", **FLOOR)
def floor_concrete(a):
    """Cast floor with a joint cross and a central steel drain channel along Z."""
    p = a.part()
    p.col((-2, -2, -.15), (2, 2, 0))
    p.span((-2, -2, -.15), (2, 2, -.05), CON, bevel=0)
    for s in (-1, 1):
        for y0, y1 in ((-2, 0), (0, 2)):
            x0, x1 = sorted((s * .16, s * 2))
            p.span((x0 + .004, y0 + .004, -.05), (x1 - .004, y1 - .004, 0), CON, bevel=.008, skip="z", tess=(.6, .6, 0))
    p.span((-.16, -2, -.05), (-.13, 2, .0), STEEL, bevel=.004, skip="zyY"), p.span((.13, -2, -.05), (.16, 2, 0), STEEL, bevel=.004, skip="zyY")
    for i in range(32):
        y = -2 + (i + .5) / 8
        p.span((-.13, y - .025, -.03), (.13, y + .025, -.004), GRATE, bevel=.004, skip="zxX")


@asset("kit", **FLOOR)
def floor_tiled(a):
    """White-tiled wet-room floor, worn and chipped, with a brass drain in the middle and patches where tiles are gone."""
    p = a.part()
    t = .125
    p.span((-2, -2, -.15), (2, 2, -.014), CON, bevel=0, tess=(1, 1, 0))
    p.col((-2, -2, -.15), (2, 2, 0))
    gone = {(15, 15), (15, 16), (16, 15), (16, 16), (5, 24), (6, 24), (6, 25), (7, 24), (6, 23), (5, 25), (25, 7), (26, 7), (26, 6), (27, 22), (11, 9), (12, 9)}
    done = set(gone)
    for j in range(32):  # greedy rectangles over the sound tiles
        for i in range(32):
            if (i, j) in done:
                continue
            w = h = 1
            while i + w < 32 and (i + w, j) not in done:
                w += 1
            while j + h < 32 and all((k, j + h) not in done for k in range(i, i + w)):
                h += 1
            done |= {(k, l) for k in range(i, i + w) for l in range(j, j + h)}
            p.span((-2 + i * t, -2 + j * t, -.014), (-2 + (i + w) * t, -2 + (j + h) * t, 0), TILE, bevel=0, skip="z", tess=(.6, .6, 0))
    p.cyl((0, 0, -.008), .115, .012, BRASS, seg=16, bevel=.003)
    p.span((-.125, -.125, -.014), (.125, .125, -.01), CON, bevel=0, skip="z")
    for i in range(-3, 4):
        w = math.sqrt(max(0, .095 ** 2 - (i * .026) ** 2))
        p.box((i * .026, 0, -.0015), (.011, w * 2, .003), RUB, 0)


def grating_field(p, x0, x1, y0, y1, top=0, pitch=.1, bar=.022, depth=.045, cross=.5):
    n = round((x1 - x0) / pitch)
    for i in range(n):
        x = x0 + (i + .5) * (x1 - x0) / n
        p.span((x - bar / 2, y0, top - depth), (x + bar / 2, y1, top), GRATE, bevel=0, skip="yY", tess=(0, 1, 0))
    m = max(1, round((y1 - y0) / cross))
    for i in range(m):
        y = y0 + (i + .5) * (y1 - y0) / m
        p.span((x0, y - .012, top - .03), (x1, y + .012, top - .004), GRATE, bevel=0, skip="xXz")


@asset("kit", **FLOOR)
def floor_grating(a):
    """Open steel grating on joists; light and sound pass through. Hang it over a void or over ceiling_open."""
    p = a.part()
    for s in (-1, 1):
        p.span(*sorted_box((s * 1.9, -2, -.15), (s * 2, 2, 0)), STEEL, bevel=.008, tess=(0, 1, 0))
        p.span(*sorted_box((-1.9, s * 1.9, -.15), (1.9, s * 2, 0)), STEEL, bevel=.008, tess=(1, 0, 0))
    p.span((-1.9, -.05, -.15), (1.9, .05, 0), STEEL, bevel=.008, tess=(1, 0, 0))
    for y0, y1 in ((-1.9, -.05), (.05, 1.9)):
        grating_field(p, -1.9, 1.9, y0, y1, -.004)
    for x in (-1, 1):
        p.span((x - .03, -1.9, -.14), (x + .03, 1.9, -.05), STEEL, bevel=.004)
    p.col((-2, -2, -.1), (2, 2, 0))


@asset("kit", ao=.6, yaw=205, origin="cell centre, trim on the -Z edge")
def floor_edge(a):
    """Trim for an open slab edge: hazard nosing and concrete fascia. No collision above the floor."""
    p = a.part()
    p.span((-2, 1.8, -.3), (2, 2.0, -.001), CON, bevel=.015, skip="xX", tess=(1, 0, 0))
    p.span((-2, 1.72, -.02), (2, 2.02, .008), HAZ, bevel=.006, skip="xX", tess=(1, 0, 0))
    p.col((-2, 1.8, -.3), (2, 2.0, 0))


CEIL = dict(ao=.8, yaw=205, origin="cell centre at floor level; underside at 3.7 m, structure down to 3.45 m", budget=3000)


@asset("kit", sockets="light at marker `light`, 3.5 m", **CEIL)
def ceiling_light(a):
    """Cast ceiling with a recessed strip-light trough. Node `tube` is the emissive part: hide it or swap its material to kill the light."""
    p = a.part()
    for s in (-1, 1):
        p.span(*sorted_box((s * .32, -2, 3.7), (s * 2, 2, 3.85)), CON, bevel=0, tess=(.85, 1, 0))
    p.span((-.32, -2, 3.8), (.32, 2, 3.85), STEEL, bevel=0)
    for y0, y1 in ((-2, -1.5), (1.5, 2)):
        p.span((-.32, y0, 3.7), (.32, y1, 3.8), CON, bevel=0)
    # trough
    for s in (-1, 1):
        with p.at((s * .3, 0, 3.72), rot(0, s * 24, 0)):
            p.box((0, 0, 0), (.02, 3.0, .2), CREAM, .004)
        p.span(*sorted_box((s * .3, -1.55, 3.63), (s * .37, 1.55, 3.7)), STEEL, bevel=.012, skip="Z")
    for y in (-1.52, 1.52):
        p.box((0, y, 3.72), (.7, .06, .17), STEEL, .012)
    for y in (-.5, .5):
        p.box((0, y, 3.66), (.64, .025, .03), STEEL, .006)
    for y in (-1, 1):  # downstand beams
        p.box((0, y * 1.86, 3.6), (4, .28, .22), CON, .03, skip="Z", tess=(1, 0, 0))
    for x in (-1.2, 1.2):
        p.tube([(x, -2, 3.62), (x, 2, 3.62)], .03, STEEL, 6, caps=False)
    p.col((-2, -2, 3.62), (2, 2, 3.85))
    t = a.part("tube", (0, 0, 3.73))
    t.no_ao = True
    for x in (-.1, .1):
        t.cyl((x, 0, 3.73), .028, 2.8, WARM, (0, 1, 0), 8, .004)
    a.marker("light", (0, 0, 3.5))


@asset("kit", **CEIL)
def ceiling_open(a):
    """Open ceiling: girders, a square duct, pipes and a cable tray under a dark slab."""
    p = a.part()
    p.span((-2, -2, 3.78), (2, 2, 3.85), CON, bevel=0, tess=(1, 1, 0))
    for y in (-1, 1):  # I-beams across
        p.box((0, y, 3.75), (4, .22, .03), STEEL, 0, skip="xX"), p.box((0, y, 3.62), (4, .03, .24), STEEL, 0, skip="xXzZ", tess=(1, 0, 0))
        p.box((0, y, 3.49), (4, .22, .03), STEEL, .006, skip="xX", tess=(1, 0, 0))
        for x in (-1.5, -.5, .5, 1.5):
            for d in (-.075, .075):
                p.rivet((x, y + d, 3.475), (0, 0, -1), .014)
    # duct along Y
    for y0, y1 in ((-2, -.68), (-.68, .68), (.68, 2)):
        p.span((-1.35, y0 + .0, 3.08), (-.6, y1, 3.46), GREY, bevel=.018, skip="yY", tess=(0, .7, 0))
    for y in (-.68, .68):
        p.span((-1.38, y - .025, 3.05), (-.57, y + .025, 3.475), STEEL, bevel=.008)
    p.span((-1.2, -.25, 3.055), (-.75, .25, 3.09), GREY, bevel=.01)
    for i in range(5):
        p.box((-.975, -.18 + i * .09, 3.05), (.4, .05, .008), GREY, .002, rot(30, 0, 0))
    for x, r, m, z in ((.35, .07, RUST, 3.38), (.55, .045, TEAL, 3.405), (.68, .03, BRASS, 3.42)):
        p.tube([(x, -2, z), (x, 2, z)], r, m, 8, caps=False)
    p.cyl((.35, 0, 3.38), .1, .05, STEEL, (0, 1, 0), 8), p.cyl((.55, .3, 3.405), .07, .04, STEEL, (0, 1, 0), 8)
    # cable tray
    p.span((1.1, -2, 3.36), (1.6, 2, 3.375), STEEL, bevel=0, tess=(0, 1, 0), skip="yY")
    for x in (1.1, 1.6):
        p.span((x - .008, -2, 3.36), (x + .008, 2, 3.44), STEEL, bevel=0, skip="yY")
    for i in range(5):
        x = 1.18 + i * .085
        p.tube([(x, -2, 3.4), (x + .02, -.7, 3.405), (x - .015, .6, 3.4), (x, 2, 3.4)], .024, RUB, 5, caps=False, wear=0)
    for y in (-1, 1):
        for x in (1.07, 1.63, -1.41, -.54):
            p.tube([(x, y, 3.5), (x, y, 3.34 if x > 0 else 3.06)], .01, STEEL, 4, caps=False)
    p.col((-2, -2, 3.48), (2, 2, 3.85))


@asset("kit", **CEIL)
def ceiling_plain(a):
    """Plain cast ceiling with two downstand beams."""
    p = a.part()
    p.span((-2, -2, 3.7), (2, 2, 3.85), CON, bevel=0, tess=(1, 1, 0))
    for y in (-1, 1):
        p.box((0, y * 1.86, 3.6), (4, .28, .22), CON, .03, skip="Z", tess=(1, 0, 0))
    for x in (-1.2, 1.2):
        p.tube([(x, -2, 3.62), (x, 2, 3.62)], .03, STEEL, 6, caps=False)
    p.col((-2, -2, 3.62), (2, 2, 3.85))
