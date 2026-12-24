"""Corridors: one cell wide, vaulted steel-ribbed section. Every open end has the same profile, so any two meet."""
from kitlib import V, asset, fillet, rot, variant
from kit_rooms import (BRASS, CON, COLD, CREAM, GLASS, GRATE, GREY, HAZ, RED, RUB, RUST, STEEL, TEAL, TREAD, WARM, sorted_box, wheel)

HW, FLAT, SPRING, CROWN = 1.6, .9, 2.35, 3.15  # half width, half flat ceiling, where the shoulder starts, clear height
D = .12  # rib depth
SECTION = [(HW - D, 0), (HW - D, SPRING - .05), (FLAT - .05, CROWN - D)]  # clear profile inside the ribs
CELL = dict(ao=1.3, yaw=205, origin="cell centre", budget=4000, sockets="open ends: corridor profile 2.96 x 3.03 m clear")
N, E, S, W = (0, 1), (1, 0), (0, -1), (-1, 0)


def half_rib(p, y0, y1, skip=""):
    """Ribs follow the section; y0..y1 along the corridor."""
    outer = [(HW + .05, 0), (HW + .05, SPRING + .03), (FLAT + .03, CROWN + .05)]
    inner = SECTION
    y = (y0 + y1) / 2
    for s in (-1, 1):
        poly = [(s * x, z) for x, z in inner] + [(0, CROWN - D), (0, CROWN + .05)] + [(s * x, z) for x, z in outer[::-1]]
        p.prism(poly, y1 - y0, STEEL, .012, "xz", (0, y, 0), bevel_angle=25, skip=skip)
        # shoe
        p.span(*sorted_box((s * (HW - D - .03), y0 - (.03 if "Z" not in skip else 0), 0), (s * HW, y1 + (.03 if "z" not in skip else 0), .2)), STEEL, bevel=.014,
               skip="z" + ("Y" if "z" in skip else "") + ("y" if "Z" in skip else ""))
        for z in (.4, .8, 1.2, 1.6, 2.0):
            p.rivet((s * (HW - D), y, z), (-s, 0, 0), .017)
        for t in (.25, .75):
            a, b = V(s * inner[1][0], y, inner[1][1]), V(s * inner[2][0], y, inner[2][1])
            p.rivet(a.lerp(b, t), (-s * .75, 0, -.66), .017)
        for x in (.2, .6):
            p.rivet((s * x, y, CROWN - D), (0, 0, -1), .017)


def in_frame(p, side):
    """Local frame where the given side of the cell is forward (+Y)."""
    return p.at((0, 0, 0), rot(0, 0, {N: 0, W: 90, S: 180, E: -90}[side]))


def side_wall(p, u0, u1, pipes=False, plain=False, lo=0, hi=2.0):
    """Wall on the forward side, face at y = HW, between x = u0 and u1, up to the shoulder."""
    p.span((u0, HW - .07, 0), (u1, HW + .02, .2), CON, bevel=.025, skip="Yzx" + "X", tess=(1, 0, 0))
    p.corrugated(u0, u1, .2, 1.1, HW, TEAL, tess_z=2)
    p.span((u0, HW - .075, 1.1), (u1, HW + .02, 1.18), STEEL, bevel=.012, skip="YxX")
    n = max(1, round((u1 - u0) / 1))
    for i in range(n):
        a, b = u0 + (u1 - u0) * i / n, u0 + (u1 - u0) * (i + 1) / n
        p.span((a + .008, HW - .035, 1.19), (b - .008, HW + .01, SPRING), CREAM, bevel=.01, skip="Y", tess=(0, 0, .6), uvoff=(p.rng.random(), p.rng.random()))
        for x in (a + .055, b - .055):
            p.rivets((x, HW - .035, 1.3), (x, HW - .035, SPRING - .1), 3, (0, -1, 0), .012, CREAM)


def vault(p, opens, ext=2.0):
    """Ceiling and shoulders, by quadrant, for any set of open sides."""
    import itertools
    slope = lambda t: CROWN - (t - FLAT) * (CROWN - SPRING) / (HW - FLAT)
    vs, fs, mats = [], [], []

    def poly(pts, mat):
        b = len(vs)
        vs.extend(pts)
        fs.append(list(range(b, b + len(pts))))
        mats.append(mat)

    for sx, sy in itertools.product((-1, 1), (-1, 1)):
        ox, oy = (sx, 0) in opens, (0, sy) in opens
        X, Y = ext if ox else HW, ext if oy else HW

        def q(pts, mat):
            pts = [(sx * x, sy * y, z) for x, y, z in pts]
            if sx * sy > 0:
                pts = pts[::-1]
            poly(pts, mat)

        def flat(x0, y0, x1, y1):
            q([(x0, y0, CROWN), (x1, y0, CROWN), (x1, y1, CROWN), (x0, y1, CROWN)], CON)

        def sl_x(ya, yb0, yb1):  # shoulder rising away from the side wall at x = HW
            q([(FLAT, ya, CROWN), (HW, ya, SPRING), (HW, yb1, SPRING), (FLAT, yb0, CROWN)], CON)

        def sl_y(xa, xb0, xb1):
            q([(xa, HW, SPRING), (xa, FLAT, CROWN), (xb0, FLAT, CROWN), (xb1, HW, SPRING)][::-1], CON)

        if ox and oy:
            flat(0, 0, FLAT, FLAT), flat(FLAT, 0, X, FLAT), flat(0, FLAT, FLAT, Y)
            q([(FLAT, FLAT, CROWN), (HW, HW, SPRING), (HW, Y, SPRING), (FLAT, Y, CROWN)], CON)
            q([(FLAT, FLAT, CROWN), (X, FLAT, CROWN), (X, HW, SPRING), (HW, HW, SPRING)], CON)
        elif oy:
            flat(0, 0, FLAT, Y), sl_x(0, Y, Y)
        elif ox:
            flat(0, 0, X, FLAT), sl_y(0, X, X)
        else:
            flat(0, 0, FLAT, FLAT)
            sl_x(0, FLAT, HW), sl_y(0, FLAT, HW)
    b = len(p.verts)
    k0 = len(p.faces)
    p.mesh(vs, fs, CON)
    for k in range(k0, len(p.faces)):  # make every normal look down
        f = p.faces[k]
        a, c, d = (p.verts[f[i]] for i in (0, 1, 2))
        if (c - a).cross(d - a).z > 0:
            p.faces[k].reverse(), p.uvs[k].reverse(), p.wear[k].reverse()


def shell(p, opens=(N, S)):
    """Outer faces, so that light and rays do not leak through single-sided walls."""
    p.span((-2, -2, -.15), (2, 2, 3.85), CON, bevel=0, skip="".join({N: "Y", S: "y", E: "X", W: "x"}[s] for s in opens))


def floor(p, y0=-2.0, y1=2.0, cross=False):
    if cross:
        p.span((-2, -2, -.12), (2, 2, -.03), CON, bevel=0)
        for x in (-1, 1):
            for y in (-1, 1):
                p.span((x - .99, y - .99, -.03), (x + .99, y + .99, 0), TREAD, bevel=.008, skip="z", tess=(.66, .66, 0))
        return
    n = round((y1 - y0) / 2)
    p.span((-HW, y0, -.12), (HW, y1, -.05), CON, bevel=0)
    for i in range(n):
        a, b = y0 + (y1 - y0) * i / n, y0 + (y1 - y0) * (i + 1) / n
        for s in (-1, 1):
            p.span(*sorted_box((s * .37, a + .005, -.05), (s * HW, b - .005, 0)), TREAD, bevel=.008, skip="z", tess=(.6, .7, 0))
        for s in (-1, 1):
            p.span(*sorted_box((s * .33, a, -.05), (s * .37, b, 0)), STEEL, bevel=.005, skip="zyY")
        m = round((b - a) / .125)
        for j in range(m):
            y = a + (j + .5) * (b - a) / m
            p.span((-.33, y - .022, -.03), (.33, y + .022, -.004), GRATE, bevel=0, skip="zxX")


def cell_col(p, opens, top=CROWN - D):
    p.col((-2, -2, -.15), (2, 2, 0)), p.col((-2, -2, top), (2, 2, 3.85))
    i = HW - D - .03
    for s in (N, E, S, W):
        if s not in opens:
            with in_frame(p, s):
                p.col((-2, i, 0), (2, 2, 3.85))
                p.hull([(x, y, z) for x in (-2, 2) for y, z in ((i, SPRING - .05), (i, top), (FLAT - .05, top))])
        else:
            with in_frame(p, s):
                for k in (-1, 1):
                    p.col(*sorted_box((k * i, i, 0), (k * 2, 2, 3.85)))


def cell(p, opens):
    """Junctions: the core with any sides open."""
    vault(p, opens), shell(p, opens)
    floor(p, cross=True)
    for s in (N, E, S, W):
        with in_frame(p, s):
            if s in opens:
                half_rib(p, 1.9, 2.0, "z")
                for k in (-1, 1):  # short return beside the opening
                    if {s, {N: (E, W), E: (S, N), S: (W, E), W: (N, S)}[s][0 if k > 0 else 1]} <= set(opens):
                        x0, x1 = sorted((k * HW, k * 2.0))
                        with p.at((k * HW, 0, 0), rot(0, 0, -90 * k)):
                            if k > 0:
                                side_col(p, -1.9, -HW)
                            else:
                                side_col(p, HW, 1.9)
            else:
                a = [t in opens for t in ({N: (W, E), E: (N, S), S: (E, W), W: (S, N)}[s])]
                side_wall(p, -1.9 if a[0] else -HW, 1.9 if a[1] else HW)
    # Protected corner posts where two openings meet.
    for x in (-1, 1):
        for y in (-1, 1):
            if (x, 0) in opens and (0, y) in opens:
                p.box((x * (HW + .02), y * (HW + .02), 1.17), (.16, .16, 2.34), CON, .03, tess=(0, 0, .6))
                p.box((x * (HW + .02), y * (HW + .02), .66), (.175, .175, 1.0), HAZ, .012)
                p.box((x * (HW + .02), y * (HW + .02), .08), (.2, .2, .16), STEEL, .014)
    cell_col(p, opens)


def side_col(p, a, b):
    """Narrow wall return, local x from a to b, face at y = 0."""
    p.span((a, -.07, 0), (b, .02, .2), CON, bevel=0, skip="YzxX")
    p.span((a, -.012, .2), (b, .02, 1.1), TEAL, bevel=0, skip="YzZxX")
    p.span((a, -.05, 1.1), (b, .02, 1.18), STEEL, bevel=.01, skip="YxX")
    p.span((a, -.02, 1.18), (b, .02, SPRING), CREAM, bevel=0, skip="YzZxX")


def strip_lamp(a, y=0.0, z=CROWN):
    """Fixture body goes in the caller's part; the lit part is its own node."""
    p = a.parts[0]
    p.box((0, y, z - .03), (.34, 1.5, .06), GREY, .012, skip="Z")
    for s in (-1, 1):
        p.box((0, y + s * .74, z - .075), (.3, .05, .09), STEEL, .01)
        p.box((0, y + s * .25, z - .1), (.24, .012, .012), STEEL, 0)
    t = a.part("tube", (0, y, z - .085))
    t.no_ao = True
    t.box((0, y, z - .085), (.16, 1.42, .05), WARM, .015)
    a.marker("light", (0, y, z - .3))


def straight(a, lamp=True):
    p = a.part()
    vault(p, (N, S)), floor(p), shell(p)
    p.cut(1, -1.0), p.cut(1, 1.0)
    half_rib(p, 1.9, 2.0, "z"), half_rib(p, -2.0, -1.9, "Z"), half_rib(p, -.1, .1)
    for s in (E, W):
        with in_frame(p, s):
            side_wall(p, -1.9, -.1), side_wall(p, .1, 1.9)
    cell_col(p, (N, S))
    if lamp:
        strip_lamp(a, 1.0)
    return p


@asset("kit", **CELL)
def corridor_straight(a):
    """Basic 4 m run, lit. Node `tube` is the lamp, marker `light` is where the OmniLight goes."""
    p = straight(a)
    for x, r, m in ((.62, .035, RUB), (.7, .03, STEEL), (-.66, .04, RUB)):
        p.tube([(x, -2, CROWN - .05), (x, 2, CROWN - .05)], r, m, 6, caps=False)


@asset("kit", **CELL)
def corridor_straight_pipes(a):
    """4 m run, unlit, with shoulder pipes, a junction box and a cable drop."""
    p = straight(a, False)
    for i, (r, m) in enumerate(((.09, TEAL), (.055, RUST), (.035, BRASS))):
        x, z = 1.36 - i * .16, 2.42 + i * .175
        for s in (1,):
            p.tube([(x, -2, z), (x, 2, z)], r, m, 8, caps=False)
            for y in (-1.0, 1.0):
                p.cyl((x, y, z), r * 1.5, .045, STEEL, (0, 1, 0), 10, .007)
    for x, r in ((-.5, .035), (-.6, .03), (-.68, .035)):
        p.tube([(x, -2, CROWN - .05), (x, 2, CROWN - .05)], r, RUB, 6, caps=False)
    p.tube(fillet([(-.68, .95, CROWN - .06), (-1.05, .95, CROWN - .2), (-1.5, .95, 2.4), (-1.53, .95, 1.95)], .15, 3), .028, RUB, 6)
    with p.at((-1.565, .95, 1.7), rot(0, 0, 90)):
        p.box((0, -.05, 0), (.42, .16, .52), GREY, .016)
        p.box((0, -.135, 0), (.36, .02, .46), GREY, .008)
        p.box((.14, -.15, 0), (.03, .03, .1), BRASS, .008)
        p.cyl((-.08, -.146, .14), .022, .02, RED, (0, 1, 0), 8, .004)


@asset("kit", **CELL)
def corridor_corner(a):
    """Quarter turn: open at -Z and +X."""
    p = a.part()
    cell(p, (N, E))


@asset("kit", **CELL)
def corridor_t(a):
    """T junction: open at -Z, +Z and +X."""
    p = a.part()
    cell(p, (N, S, E))


@asset("kit", **CELL)
def corridor_cross(a):
    """Crossing, open on all four sides."""
    p = a.part()
    cell(p, (N, E, S, W))


@asset("kit", **CELL)
def corridor_end(a):
    """Dead end: open at -Z only, a manifold wheel on the far wall."""
    p = a.part()
    cell(p, (N,))
    p.cyl((0, -1.5, 1.45), .3, .12, STEEL, (0, 1, 0), 16, .02)
    p.cyl((0, -1.42, 1.45), .2, .1, BRASS, (0, 1, 0), 14, .02)
    for i in range(8):
        import math
        t = math.radians(45 * i + 22)
        p.bolt((math.cos(t) * .25, -1.44, 1.45 + math.sin(t) * .25), (0, 1, 0), .022)
    wheel(p, (0, -1.3, 1.45), (0, 1, 0), .24, "mat_steel_painted_red", tube=.018)
    p.tube(fillet([(0, -1.5, 1.7), (0, -1.5, 3.2)], 0), .08, RUST, 8, caps=False)


def sloped(a, steps):
    """Two cells long, one storey up. Built flat, then sheared."""
    p = a.part()
    for y in (0, 4):
        with p.at((0, y, 0)):
            vault(p, (N, S))
            p.span((-2, -2, -.15), (2, 2, 3.85), CON, bevel=0, skip="yY")
            for s in (E, W):
                with in_frame(p, s):
                    side_wall(p, -1.9, -.1), side_wall(p, .1, 1.9)
    half_rib(p, -2.0, -1.9, "Z"), half_rib(p, 5.9, 6.0, "z")
    for y in (0, 2, 4):
        half_rib(p, y - .1, y + .1)
    y0, y1 = -1.8, 5.8
    slope = lambda y: 4 * min(1, max(0, (y - y0) / (y1 - y0)))
    # Damp and dirt gather by height above the tread, so paint before shearing is not possible; keep vertices dense instead.
    for y in (y0, y1):
        p.cut(1, y)
    p.deform(lambda v: V(v.x, v.y, v.z + slope(v.y)))
    if steps:
        n = 20
        d = (y1 - y0) / n
        for i in range(n):
            y = y0 + i * d
            z = 4 * (i + 1) / n
            p.span((-HW, y, z - .32), (HW, y + d + .02, z), CON, bevel=0, skip="zxXY", tess=(1.0, 0, 0))
            p.span((-HW + .1, y - .02, z - .045), (HW - .1, y + .07, z + .006), STEEL if i % 5 else HAZ, bevel=.008, skip="zY")
        p.span((-HW, -2, -.1), (HW, y0 + .02, 0), TREAD, bevel=0), p.span((-HW, y1 - .02, 3.9), (HW, 6, 4), TREAD, bevel=0)
        for s in (-1, 1):
            p.tube([(s * 1.42, -1.7, 1.0), (s * 1.42, -1.5, 1.05), (s * 1.42, 5.5, 4.74), (s * 1.42, 5.7, 4.95)], .025, BRASS, 8)
            for y in (-1.45, 2, 5.45):
                p.tube([(s * 1.42, y, slope(y) + .87), (s * 1.6, y, slope(y) + .82)], .012, STEEL, 5, caps=False)
    else:
        for y in range(4):
            a0, b0 = y0 + y * 1.9, y0 + (y + 1) * 1.9
            p.mesh([(-HW, a0, slope(a0)), (HW, a0, slope(a0)), (HW, b0, slope(b0)), (-HW, b0, slope(b0))], [(0, 1, 2, 3)], CON)
        for i in range(25):
            y = y0 + .15 + i * .3
            with p.at((0, y, slope(y)), rot(27.76, 0, 0)):
                p.box((0, 0, 0), (HW * 2 - .2, .05, .03), STEEL, .006, skip="z", tess=(1.0, 0, 0))
        p.span((-HW, -2, -.1), (HW, y0, 0), TREAD, bevel=0), p.span((-HW, y1, 3.9), (HW, 6, 4), TREAD, bevel=0)
    i = HW - D - .03
    top = CROWN - D
    sec = [(-2, y0), (y0, y1), (y1, 6)]
    for a0, b0 in sec:
        e = [(a0, slope(a0)), (b0, slope(b0))]
        p.hull([(x, y, z + d) for x in (-2, 2) for y, z in e for d in (-.15, 0)])
        p.hull([(x, y, z + d) for x in (-2, 2) for y, z in e for d in (top, 3.85)])
        for s in (-1, 1):
            p.hull([(x * s, y, z + d) for x in (i, 2) for y, z in e for d in (-.1, 3.85)])
            p.hull([(x * s, y, z + d) for y, z in e for x, d in ((i, SPRING - .05), (i, top), (FLAT - .05, top))])


SLOPE = dict({**CELL, "budget": 6500}, origin="centre of the lower cell; climbs 4 m toward -Z over two cells (27.8 degrees)")
variant("corridor_stairs", "kit", "Enclosed stair up one storey. Collision is a smooth ramp.", lambda a: sloped(a, True), **SLOPE)
variant("corridor_ramp", "kit", "Enclosed cleated ramp up one storey, for carts.", lambda a: sloped(a, False), **SLOPE)


@asset("kit", ao=1.0, yaw=205, origin="floor centre, on the grid line between two corridor cells", sockets="clear 2.0 x 2.6 m; door_bulkhead at the same origin")
def corridor_bulkhead(a):
    """Partition across a corridor with a 2 x 2.6 m doorway, 0.3 m thick. Takes door_bulkhead."""
    p = a.part()
    for s in (-1, 1):
        x0, x1 = s * 1.0, s * (HW + .06)
        poly = [(x0, 0), (x0, 2.6), (0, 2.6), (0, CROWN + .04), (s * (FLAT + .03), CROWN + .04), (x1, SPRING + .03), (x1, 0)]
        p.prism(poly, .3, GREY, .02, "xz", bevel_angle=25)
        for y, n in ((-.15, -1), (.15, 1)):
            p.box((s * 1.07, y, 1.3), (.1, .03, 2.6), HAZ, .006)
            p.rivets((s * 1.3, y, .3), (s * 1.3, y, 2.3), 6, (0, n, 0), .018)
            p.rivets((s * .15, y, 2.86), (s * .85, y, 2.86), 3, (0, n, 0), .018)
            p.box((s * .55, y, 2.655), (1.12, .03, .1), HAZ, .006)
        p.col(*sorted_box((x0, -.15, 0), (s * 1.7, .15, 3.2)))
    p.col((-1, -.15, 2.6), (1, .15, 3.2))
