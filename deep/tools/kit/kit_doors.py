"""Doors. Origin: floor centre of the opening, on the grid line (z = -2 of the cell whose wall holds it)."""
import math

from kitlib import V, asset, fillet, rot
from kit_rooms import BRASS, CON, CREAM, GLASS, GREEN, GREY, HAZ, RED, RUB, RUST, STEEL, TEAL, TREAD, grating_field, grille, sorted_box, wheel

DOOR = dict(ao=.8, yaw=25, budget=4000)


@asset("kit", origin="floor centre of the opening", sockets="slide leaf_l to -X and leaf_r to +X by 0.92 m; status lamps `lamp_locked`, `lamp_open`", **DOOR)
def door_bulkhead(a):
    """Two-leaf sliding bulkhead door, 1.8 x 2.45 m clear. Fits wall_doorway and corridor_bulkhead."""
    p = a.part()
    w, h, d = .9, 2.45, .17
    for s in (-1, 1):
        p.span(*sorted_box((s * w, -d, 0), (s * 1.0, d, 2.6)), STEEL, bevel=.016, tess=(0, 0, .8))
        # pocket the leaf slides into: buried in the wall, or seen as a casing from a corridor
        p.span(*sorted_box((s * .995, -.095, .02), (s * 1.94, .095, 2.56)), GREY, bevel=.02, tess=(0, 0, .8))
        for y in (-d, d):
            p.rivets((s * .95, y, .3), (s * .95, y, 2.3), 6, (0, 1 if y > 0 else -1, 0), .014)
    p.span((-w, -d, h), (w, d, 2.6), STEEL, bevel=.016)
    p.span((-w, -.1, -.02), (w, .1, .012), TREAD, bevel=.006)
    for y, n in ((-d, -1), (d, 1)):
        p.box((0, y, 2.525), (.62, .05, .1), GREY, .01)
        p.col(*sorted_box((-1.0, -.1, h), (1.0, .1, 2.6)))
    for s in (-1, 1):
        p.col(*sorted_box((s * w, -d, 0), (s * 1.0, d, 2.6)))
        p.col(*sorted_box((s * 1.0, -.1, 0), (s * 1.94, .1, 2.6)))
    for x, m, n in ((-.16, RED, "lamp_locked"), (.16, GREEN, "lamp_open")):
        q = a.part(n, (x, 0, 2.525))
        q.no_ao = True
        for y, k in ((-d - .03, -1), (d + .03, 1)):
            q.lathe([(.035, 0), (.03, .02), (.012, .028)], m, (x, y, 2.525), (0, k, 0), 10, cap1=True)
    for s, name in ((-1, "leaf_l"), (1, "leaf_r")):
        q = a.part(name, (0, 0, 0))
        x0, x1 = sorted((s * .006, s * .93))
        q.span((x0, -.05, .015), (x1, .05, h - .005), TEAL, bevel=.012, tess=(0, 0, .8))
        for y in (-.05, .05):
            k = 1 if y > 0 else -1
            # raised frame and cross ribs
            for z0, z1 in ((.05, .16), (1.0, 1.1), (1.2, 1.28), (2.27, 2.4)):
                q.span(*sorted_box((s * .16, y - .001 * k, z0), (s * .88, y + .022 * k, z1)), TEAL, bevel=.01)
            for a0, a1 in ((.16, .24), (.8, .88)):
                q.span(*sorted_box((s * a0, y - .001 * k, .05), (s * a1, y + .024 * k, 2.4)), TEAL, bevel=.01)
            q.span(*sorted_box((s * .006, y - .001 * k, .015), (s * .15, y + .018 * k, h - .02)), HAZ, bevel=.008)
            q.lathe([(.17, 0), (.17, .03), (.15, .042), (.115, .042), (.105, .0)], STEEL, (s * .52, y + .001 * k, 1.78), (0, k, 0), 14, worn=(1,))
            q.lathe([(.108, .003), (0, .003)], RUB, (s * .52, y, 1.78), (0, k, 0), 14)
            q.lathe([(.108, .012), (0, .02)], GLASS, (s * .52, y, 1.78), (0, k, 0), 14, wear=0)
            for i in range(6):
                t = math.radians(60 * i + 30)
                q.rivet((s * .52 + math.cos(t) * .14, y + .043 * k, 1.78 + math.sin(t) * .14), (0, k, 0), .012)
            q.span(*sorted_box((s * .3, y, .5), (s * .74, y + .012 * k, .62)), GREY, bevel=.006)
            q.tube(fillet([(s * .06, y + .015 * k, .98), (s * .06, y + .075 * k, .98), (s * .06, y + .075 * k, 1.3), (s * .06, y + .015 * k, 1.3)], .03, 2), .014, BRASS, 6)
        q.col(*sorted_box((s * .0, -.06, 0), (s * .93, .06, h)))


@asset("kit", origin="floor centre of the opening", sockets="leaves hinge at x = -1.76 / +1.76; swing toward -Z by up to 100 degrees", **{**DOOR, "budget": 5500})
def door_blast(a):
    """Heavy hinged blast door, 3.4 x 3.05 m clear, for wall_doorway_big. Rotate leaf_l and leaf_r about Y."""
    p = a.part()
    w, h = 1.7, 3.05
    for s in (-1, 1):
        p.span(*sorted_box((s * w, -.24, 0), (s * 1.8, .16, 3.2)), STEEL, bevel=.02, tess=(0, 0, .8))
        for z in (.5, 1.55, 2.6):
            p.cyl((s * 1.76, .22, z), .07, .34, STEEL, seg=12, bevel=.014)
            p.box((s * 1.76, .16, z), (.09, .12, .28), STEEL, .012)
    p.span((-w, -.24, h), (w, .16, 3.2), STEEL, bevel=.02, tess=(.8, 0, 0))
    p.span((-w, -.14, -.02), (w, .16, .014), TREAD, bevel=.006)
    p.rivets((-1.5, -.24, 3.125), (1.5, -.24, 3.125), 9, (0, -1, 0), .02)
    for s in (-1, 1):
        p.col(*sorted_box((s * w, -.24, 0), (s * 1.8, .2, 3.2)))
    p.col((-w, -.24, h), (w, .2, 3.2))
    for s, name in ((-1, "leaf_l"), (1, "leaf_r")):
        q = a.part(name, (s * 1.76, .22, 0))
        # interlocking edge: teeth alternate
        teeth = []
        n = 6
        for i in range(n):
            z0, z1 = .02 + (h - .03) * i / n, .02 + (h - .03) * (i + 1) / n
            e = .09 if (i % 2 == (0 if s > 0 else 1)) else -.09
            e = e + .005
            teeth += [(s * e, z0 + .012), (s * e, z1 - .012)]
        q.prism(teeth + [(s * 1.68, h - .01), (s * 1.68, .02)], .2, GREY, .016, "xz", (0, .06, 0), bevel_angle=40)
        for y, k in ((-.04, -1), (.16, 1)):
            for z in (.35, 1.1, 1.95, 2.7):
                q.box((s * .95, y + .03 * k, z), (1.4, .06, .16), STEEL, .018)
                q.rivets((s * .35, y + .06 * k, z), (s * 1.55, y + .06 * k, z), 5, (0, k, 0), .02)
            q.box((s * .98, y + .012 * k, 1.52), (1.3, .024, .5), HAZ, .008)
            q.box((s * .24, y + .03 * k, 1.52), (.14, .06, 2.7), STEEL, .018, tess=(0, 0, .8))
        if s > 0:
            q.cyl((.85, -.1, 1.52), .13, .1, STEEL, (0, 1, 0), 16, .02)
            wheel(q, (.85, -.22, 1.52), (0, -1, 0), .28, BRASS, 6, .018)
            q.cyl((.85, -.16, 1.52), .03, .14, STEEL, (0, 1, 0), 8)
        for z in (.72, 2.33):  # locking bars
            q.cyl((s * .85, -.085, z), .035, 1.5, STEEL, (1, 0, 0), 10, .01)
            for x in (.4, 1.3):
                q.box((s * x, -.085, z), (.09, .11, .13), GREY, .012)
        for z in (.5, 1.55, 2.6):
            q.box((s * 1.6, .19, z), (.34, .06, .2), STEEL, .014)
            q.cyl((s * 1.76, .22, z), .05, .5, STEEL, seg=10, bevel=.01)
        q.col(*sorted_box((s * .0, -.06, 0), (s * 1.68, .18, h)))


@asset("kit", origin="floor centre of the vent, back against the wall", ao=.6, yaw=25)
def vent_grille(a):
    """Loose louvred grille, 1.2 x 1.2 m opening: the same part that sits in wall_vent, for dropping on the floor or closing a duct."""
    a.part().no_ao = True
    grille(a, .02)
    a.parts.pop(0)


VENT = dict(ao=.8, yaw=205, origin="cell centre; crawl space 1.2 x 1.2 m, floor at y = 0", budget=2000)


def duct(p, y0, y1, end=False):
    w, h = .6, 1.2
    t = .03
    for s in (-1, 1):
        p.span(*sorted_box((s * w, y0, -t), (s * (w + t), y1, h + t)), GREY, bevel=0, tess=(0, .5, .6))
    p.span((-w, y0, -t), (w, y1, 0), GREY, bevel=0, tess=(.6, .5, 0))
    p.span((-w, y0, h), (w, y1, h + t), GREY, bevel=0, tess=(.6, .5, 0))
    n = max(1, round(y1 - y0))
    for i in range(n + 1):  # folded seams, thin enough not to snag
        y = y0 + (y1 - y0) * i / n
        y = min(max(y, y0 + .02), y1 - .02)
        for s in (-1, 1):
            p.span(*sorted_box((s * (w - .02), y - .02, 0), (s * w, y + .02, h)), STEEL, bevel=.005)
            p.span(*sorted_box((s * (w + t), y - .03, -t - .03), (s * (w + t + .04), y + .03, h + t + .04)), STEEL, bevel=.006)
        p.span((-w, y - .02, h - .02), (w, y + .02, h), STEEL, bevel=.005)
        p.span((-w, y - .02, -.001), (w, y + .02, .006), STEEL, bevel=.003)
        p.span((-w - t, y - .03, h + t), (w + t, y + .03, h + t + .04), STEEL, bevel=.006)
    p.col((-w - t, y0, -.1), (w + t, y1, 0)), p.col((-w - t, y0, h), (w + t, y1, h + .1))
    for s in (-1, 1):
        p.col(*sorted_box((s * w, y0, 0), (s * (w + .1), y1, h)))


@asset("kit", **VENT)
def vent_duct_straight(a):
    """4 m of crawl duct."""
    duct(a.part(), -2, 2)


@asset("kit", **VENT)
def vent_duct_corner(a):
    """Crawl duct quarter turn, open at -Z and +X."""
    p = a.part()
    w, h, t = .6, 1.2, .03
    duct(p, .6, 2)
    with p.at((0, 0, 0), rot(0, 0, -90)):
        duct(p, .6, 2)
    p.span((-w - t, -w - t, -t), (w, w, 0), GREY, bevel=0, tess=(.6, .6, 0)), p.span((-w - t, -w - t, h), (w, w, h + t), GREY, bevel=0, tess=(.6, .6, 0))
    p.span((-w - t, -w, -t), (-w, w, h + t), GREY, bevel=0, tess=(0, .6, .6)), p.span((-w, -w - t, -t), (w, -w, h + t), GREY, bevel=0, tess=(.6, 0, .6))
    p.col((-w - .1, -w - .1, -.1), (w, w, 0)), p.col((-w - .1, -w - .1, h), (w, w, h + .1))
    p.col((-w - .1, -w, 0), (-w, w, h)), p.col((-w, -w - .1, 0), (w, -w, h))


@asset("kit", ao=.6, yaw=25, origin="floor centre under the ladder, climber faces -Z", sockets="stack every 4 m; rungs 0.3 m; Area3D for climbing is the level's job")
def ladder(a):
    """Steel wall ladder, 4 m, stand-offs reach 0.2 m behind."""
    p = a.part()
    for s in (-1, 1):
        p.box((s * .24, 0, 2), (.022, .07, 4), STEEL, .005, tess=(0, 0, 1), skip="zZ")
        for z in (.5, 1.7, 2.9):
            p.span(*sorted_box((s * .235, .0, z), (s * .255, .2, z + .05)), STEEL, bevel=.004)
            p.box((s * .26, .192, z + .025), (.09, .016, .1), STEEL, .004)
    for i in range(13):
        p.cyl((0, 0, .2 + i * .3), .016, .47, STEEL, (1, 0, 0), 8, 0, caps="none", wear=.6)
    p.col((-.27, -.04, 0), (.27, .1, 4))


@asset("kit", ao=.6, yaw=25, origin="top landing: deck height at the ladder head", sockets="put at the top of a ladder")
def ladder_head(a):
    """Grab rails for the top of a ladder, 1.1 m above the deck."""
    p = a.part()
    for s in (-1, 1):
        p.tube(fillet([(s * .3, 0, -.1), (s * .3, 0, 1.1), (s * .3, .55, 1.1), (s * .3, .55, 0)], .2, 4), .022, HAZ, 8, wear=.5)
        p.cyl((s * .3, .55, .012), .06, .024, STEEL, seg=10, bevel=.005)
