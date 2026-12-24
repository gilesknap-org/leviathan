"""Pillars, beams, catwalks, bridges: the skeleton of big rooms."""
import math

from kitlib import V, asset, fillet, rot, variant
from kit_rooms import BRASS, CON, CREAM, GRATE, GREY, HAZ, RUST, STEEL, TEAL, TREAD, grating_field, sorted_box

CELL0 = dict(ao=.8, yaw=205, budget=3000)


@asset("kit", origin="floor centre", sockets="4 m high; put on cell corners or centres", ao=.8, yaw=30)
def pillar(a):
    """Cast square column, 0.7 m, with steel collars and hazard paint. Hides a player."""
    p = a.part()
    p.box((0, 0, 2), (.62, .62, 3.6), CON, .06, tess=(0, 0, .6))
    p.box((0, 0, .14), (.78, .78, .28), CON, .04), p.box((0, 0, 3.8), (.82, .82, .4), CON, .05)
    p.box((0, 0, .85), (.65, .65, 1.0), HAZ, .055, tess=(0, 0, .5))
    for z in (.33, 1.38, 3.45):
        p.box((0, 0, z), (.68, .68, .07), STEEL, .014)
        for i in range(4):
            with p.at((0, 0, 0), rot(0, 0, 90 * i)):
                p.bolt((-.2, .34, z), (0, 1, 0), .02), p.bolt((.2, .34, z), (0, 1, 0), .02)
    p.col((-.35, -.35, 0), (.35, .35, 4))


@asset("kit", origin="floor centre", sockets="4 m high", ao=.8, yaw=30)
def pillar_steel(a):
    """Riveted I-section stanchion, 0.34 m, teal."""
    p = a.part()
    for s in (-1, 1):
        p.box((0, s * .15, 2), (.34, .03, 4), TEAL, .008, tess=(0, 0, .7), skip="zZ")
        for x in (-.12, .12):
            p.rivets((x, s * .165, .5), (x, s * .165, 3.6), 9, (0, s, 0), .016, TEAL)
    p.box((0, 0, 2), (.03, .28, 4), TEAL, 0, tess=(0, 0, .7), skip="zZyY")
    p.box((0, 0, .02), (.56, .5, .04), STEEL, .01), p.box((0, 0, 3.96), (.5, .46, .08), STEEL, .012)
    for x in (-1, 1):
        for y in (-1, 1):
            p.bolt((x * .22, y * .2, .04), (0, 0, 1), .026)
        p.prism([(x * .015, 0), (x * .2, 0), (x * .015, .35)], .02, TEAL, .004, "xz", (0, .1, .04)), p.prism([(x * .015, 0), (x * .2, 0), (x * .015, .35)], .02, TEAL, .004, "xz", (0, -.1, .04))
    p.col((-.18, -.18, 0), (.18, .18, 4))


@asset("kit", origin="cell centre; beam runs along X at 3.4 to 3.8 m", sockets="spans pillar to pillar over one cell", ao=.8, yaw=25)
def beam(a):
    """Riveted plate girder, 4 m. Rotate 90 for the other way."""
    p = a.part()
    for z in (3.42, 3.78):
        p.box((0, 0, z), (4, .3, .04), TEAL, .008, skip="xX", tess=(.8, 0, 0))
    p.box((0, 0, 3.6), (4, .03, .33), TEAL, 0, skip="xXzZ", tess=(.8, 0, 0))
    for i in range(5):
        x = -1.6 + i * .8
        for s in (-1, 1):
            p.box((x, s * .075, 3.6), (.03, .13, .32), TEAL, .005, skip="zZ")
    for s in (-1, 1):
        p.rivets((-1.9, s * .1, 3.4), (1.9, s * .1, 3.4), 14, (0, 0, -1), .015, TEAL)
    p.col((-2, -.15, 3.4), (2, .15, 3.8))


def rail_run(p, a0, b0, posts=3, solid=True):
    """Handrail 1.1 m, mid rail and kick plate between two deck points."""
    A, B = V(*a0), V(*b0)
    d = (B - A)
    flat = V(d.x, d.y, 0).normalized()
    up = V(0, 0, 1)
    p.tube([A + up * 1.1, B + up * 1.1], .024, HAZ, 8, wear=.45), p.tube([A + up * .58, B + up * .58], .016, STEEL, 6, caps=False, wear=.4)
    for i in range(posts):
        q = A.lerp(B, (i + .5) / posts)
        p.tube([q - up * .08, q + up * 1.09], .02, STEEL, 6, caps=False, wear=.4)
        ang = math.degrees(math.atan2(flat.y, flat.x))
        p.box(q + V(0, 0, .02), (.09, .07, .1), STEEL, .008, rot(0, 0, ang))
    n = V(-flat.y, flat.x, 0) * .006
    p.mesh([A - n + up * .012, B - n + up * .012, B - n + up * .13, A - n + up * .13, A + n + up * .012, B + n + up * .012, B + n + up * .13, A + n + up * .13],
           [(0, 1, 2, 3), (5, 4, 7, 6), (3, 2, 6, 7)], HAZ, wear=.2)
    if solid:
        m = V(-flat.y, flat.x, 0) * .04
        p.hull([A - m, B - m, A + m, B + m] + [q + up * 1.15 for q in (A - m, B - m, A + m, B + m)])


def deck(p, x0, x1, y0, y1, beams="x"):
    """Grating deck with channel edges; top at z = 0."""
    for s, x in ((-1, x0), (1, x1)):
        p.span(*sorted_box((x, y0, -.16), (x - s * .06, y1, 0)), TEAL, bevel=.008, tess=(0, 1, 0), skip="yY")
    for y in (y0, y1):
        k = 1 if y == y0 else -1
        p.span(*sorted_box((x0 + .06, y, -.14), (x1 - .06, y + k * .05, 0)), STEEL, bevel=.005)
    n = max(1, round((y1 - y0) / 1.3))
    for i in range(1, n):
        y = y0 + (y1 - y0) * i / n
        p.span((x0 + .06, y - .025, -.14), (x1 - .06, y + .025, -.045), STEEL, bevel=.005)
    grating_field(p, x0 + .06, x1 - .06, y0 + .05, y1 - .05, -.003, pitch=.105)
    p.col((x0, y0, -.15), (x1, y1, 0))


CAT = dict(ao=.5, yaw=205, budget=3000, origin="cell centre, deck at y = 0: place at any height", sockets="deck 2 m wide, rails 1.1 m; ends meet at the cell edge")


@asset("kit", **CAT)
def catwalk_straight(a):
    """Grating walkway along Z with rails both sides."""
    p = a.part()
    deck(p, -1, 1, -2, 2)
    for s in (-1, 1):
        rail_run(p, (s * .95, -2, 0), (s * .95, 2, 0), 3)


@asset("kit", **CAT)
def catwalk_straight_open(a):
    """Straight walkway, rail on the -X side only: against a wall, or for a jump."""
    p = a.part()
    deck(p, -1, 1, -2, 2)
    rail_run(p, (-.95, -2, 0), (-.95, 2, 0), 3)


@asset("kit", **CAT)
def catwalk_corner(a):
    """Quarter turn, open at -Z and +X."""
    p = a.part()
    deck(p, -1, 1, -1, 2), deck(p, 1, 2, -1, 1)
    rail_run(p, (-.95, -.95, 0), (-.95, 2, 0), 3), rail_run(p, (-.95, -.95, 0), (2, -.95, 0), 3)
    rail_run(p, (.95, .97, 0), (.95, 2, 0), 1), rail_run(p, (.97, .95, 0), (2, .95, 0), 1)


@asset("kit", **CAT)
def catwalk_t(a):
    """T junction: open at -Z, +Z and +X."""
    p = a.part()
    deck(p, -1, 1, -2, 2), deck(p, 1, 2, -1, 1)
    rail_run(p, (-.95, -2, 0), (-.95, 2, 0), 3)
    for s in (-1, 1):
        rail_run(p, (.95, s * .97, 0), (.95, s * 2, 0), 1), rail_run(p, (.97, s * .95, 0), (2, s * .95, 0), 1)


@asset("kit", **CAT)
def catwalk_end(a):
    """Dead end platform: open at -Z, railed on three sides."""
    p = a.part()
    deck(p, -1, 1, -1, 2)
    rail_run(p, (-.95, -.95, 0), (-.95, 2, 0), 3), rail_run(p, (.95, -.95, 0), (.95, 2, 0), 3), rail_run(p, (-.95, -.95, 0), (.95, -.95, 0), 2)


@asset("kit", **{**CAT, "budget": 5000, "origin": "centre of the lower cell at the lower deck; climbs 4 m toward -Z over two cells", "sockets": "foot at z = +2, head at z = -6; collision is a 33.7 degree ramp"})
def catwalk_stairs(a):
    """Open steel stair, one storey, with a landing at the top. Use between floors or catwalk levels."""
    p = a.part()
    y0, y1 = -2.0, 4.0
    n = 20
    run, rise = (y1 - y0) / n, 4 / n
    for i in range(n - 1):
        y, z = y0 + (i + .5) * run, (i + 1) * rise
        for k in range(3):
            p.box((0, y - .1 + k * .1, z - .015), (1.8, .045, .03), GRATE, 0, skip="xX", tess=(.9, 0, 0))
        p.box((0, y - .155, z - .015), (1.8, .035, .04), HAZ, .006, skip="xX")
    ang = math.degrees(math.atan2(4, 6))
    L = math.hypot(4, 6)
    for s in (-1, 1):
        p.box((s * .94, 1.0, 1.9), (.06, L + .1, .3), TEAL, .01, rot(ang, 0, 0), tess=(0, .9, 0))
        rail_run(p, (s * .95, y0 + .1, .1), (s * .95, y1, 4.0), 4)
        rail_run(p, (s * .95, y1, 4), (s * .95, 6, 4), 2)
    with p.at((0, 0, 4)):
        deck(p, -1, 1, 4, 6)
    p.box((0, -1.95, .04), (2.0, .3, .08), STEEL, .012)
    p.hull([(x, y, z) for x in (-.95, .95) for y, z in ((y0 - .06, 0), (y0 - .06, -.1), (y1, 4), (y1, 3.8))])


BRIDGE = dict(ao=.8, yaw=215, budget=4000, origin="cell centre, deck at y = 0", sockets="3 m wide; joins bridge_span end to end at the cell edge")


def bridge(p, y0, y1, rails=True):
    n = round((y1 - y0) / .25)
    for i in range(n):
        y = y0 + (i + .5) * (y1 - y0) / n
        g = p.rng
        p.box((g.uniform(-.03, .03), y, -.04), (3.0, .235, .08), TIMBER, .01, grain=0, uvoff=(i * .19, i * .37), tess=(1, 0, 0))
    for s in (-1, 1):
        for z in (-.12, -.62):
            p.span((s * 1.3 - .09, y0, z - .02), (s * 1.3 + .09, y1, z + .02), RUST, bevel=.006, skip="yY", tess=(0, 1, 0))
        p.span((s * 1.3 - .012, y0, -.6), (s * 1.3 + .012, y1, -.14), RUST, bevel=0, skip="yYzZ", tess=(0, 1, 0))
        for y in range(math.ceil(y0), math.floor(y1) + 1):
            p.box((s * 1.36, y, -.37), (.1, .03, .46), RUST, .004)
            for z in (-.25, -.5):
                p.rivet((s * 1.415, y, z), (s, 0, 0), .02, mat=RUST)
        if y1 - y0 > 3:
            p.span((s * 1.42 - .05, y0, 0), (s * 1.42 + .05, y1, .14), TIMBER, bevel=.012, grain=1, skip="yY")
    for y in (y0 + 1, y1 - 1):
        if y0 < y < y1:
            p.span((-1.3, y - .04, -.55), (1.3, y + .04, -.45), RUST, bevel=.006)


TIMBER = "mat_timber"


@asset("kit", **BRIDGE)
def bridge_span(a):
    """Timber-decked girder bridge, 4 x 3 m, wire rails on steel posts."""
    p = a.part()
    bridge(p, -2, 2)
    for s in (-1, 1):
        for y in (-1.5, 0, 1.5):
            p.box((s * 1.45, y, .4), (.07, .07, 1.3), STEEL, .01), p.box((s * 1.45, y, 1.07), (.09, .09, .05), HAZ, .01)
        for z in (.55, 1.0):
            for y0, y1 in ((-2, -1.5), (-1.5, 0), (0, 1.5), (1.5, 2)):
                k = .05 if y1 - y0 > 1 else .0
                p.tube([(s * 1.45, y0, z - (.02 if y0 == -2 else 0)), (s * 1.45, (y0 + y1) / 2, z - k), (s * 1.45, y1, z - (.02 if y1 == 2 else 0))], .012, STEEL, 5, caps=False, wear=.4)
        p.col(*sorted_box((s * 1.4, -2, 0), (s * 1.5, 2, 1.1)))
    p.col((-1.5, -2, -.12), (1.5, 2, 0))


@asset("kit", **{**BRIDGE, "sockets": "sound at +Z, broken off at about z = -0.3; gap to the next broken span (turned 180) is 3.4 m: too far to walk, a jump or grapple"})
def bridge_broken(a):
    """The same bridge snapped off half way: splintered boards, bent girders, trailing wires."""
    p = a.part()
    bridge(p, -2, 0)
    g = p.rng
    for i in range(9):
        x = -1.3 + i * .32
        with p.at((x, .0, -.04), rot(g.uniform(-26, -4), 0, g.uniform(-24, 24))):
            p.box((0, .18 + g.uniform(0, .14), 0), (.09 + g.uniform(0, .1), .7, .05), TIMBER, .008, grain=1, taper=(.5, .3), uvoff=(i * .3, 0))
    for s in (-1, 1):
        for z0, z1, L in ((-.12, -.5, .95), (-.62, -1.05, .8)):
            p.prism([(-.02, 0), (L * .5, (z1 - z0) * .25), (L, z1 - z0), (L - .03, z1 - z0 - .04), (L * .48, (z1 - z0) * .25 - .045), (-.02, -.045)], .16, RUST, .005, "yz", (s * 1.3, 0, z0 + .02))
        p.prism([(0, -.14), (.3, -.2), (.55, -.42), (.42, -.6), (.2, -.66), (0, -.6)], .024, RUST, 0, "yz", (s * 1.3, 0, 0))
        for y in (-1.5, -.3):
            with p.at((s * 1.45, y, -.2), rot(0 if y < -1 else -14, s * (0 if y < -1 else 16), 0)):
                p.box((0, 0, .6), (.07, .07, 1.3), STEEL, .01)
        for z in (.55, 1.0):
            p.tube([(s * 1.45, -2, z - .02), (s * 1.45, -1.5, z)], .012, STEEL, 5, caps=False)
            p.tube(fillet([(s * 1.45, -1.5, z), (s * 1.6, -.4, z - .15), (s * 1.62, .4, z - .8), (s * 1.5, .5, -.9 - z)], .3, 3), .012, STEEL, 5, wear=.4)
        p.col(*sorted_box((s * 1.4, -2, 0), (s * 1.5, -.4, 1.1)))
    p.col((-1.5, -2, -.12), (1.5, .1, 0)), p.hull([(x, y, z) for x in (-1.5, 1.5) for y, z in ((.1, 0), (.1, -.1), (.45, -.14))])
