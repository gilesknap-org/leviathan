"""Lights. The lit part is always a node named `lamp`; marker `light` is where the Godot light goes."""
from fittings import *

WALLM = dict(origin="mounting point on the wall, back at z = 0", ao=.4)


def bulb(a, pos, build, mat=WARM):
    q = a.part("lamp", pos)
    q.no_ao = True
    build(q)
    return q


@prop(sockets="mount at 2.3 to 2.8 m", **WALLM)
def lamp_wall(a):
    """Shaded wall lamp on a swan-neck, warm. Workhorse light for rooms."""
    p = a.part()
    p.cyl((0, .015, 0), .075, .03, GREY, (0, 1, 0), 12, .008)
    p.tube(fillet([(0, .02, 0), (0, .16, .02), (0, .26, .12), (0, .34, .06)], .07, 4), .014, GREY, 8)
    p.lathe([(.03, .13), (.05, .10), (.075, .085), (.19, 0), (.196, -.012), (.186, -.008), (.06, .07), (0, .075)], TEAL, (0, .312, -.068), (0, .25, 1), 18, worn=(4,))
    p.rivets((-.045, .03, 0), (.045, .03, 0), 2, (0, 1, 0), .009)
    bulb(a, (0, .31, -.07), lambda q: q.blob((0, .31, -.065), .055, WARM, 2, squash=(1, 1, 1.1)))
    a.marker("light", (0, .33, -.2))


@prop(sockets="mount on wall or ceiling (yaw/pitch freely)", **WALLM)
def lamp_cage(a):
    """Caged bulkhead lamp, warm. Works on walls and ceilings."""
    p = a.part()
    p.lathe([(.12, 0), (.12, .03), (.105, .045), (.09, .045)], GREY, (0, 0, 0), (0, 1, 0), 16, cap1=True, worn=(1,))
    for x in (-.135, .135):
        p.box((x, .012, 0), (.05, .024, .05), GREY, .006)
        p.bolt((x, .024, 0), (0, 1, 0), .012, .01)
    caged(p, (0, .04, 0), (0, 1, 0), .098, .15)
    p.cyl((0, .03, -.14), .018, .08, STEEL, seg=8)
    bulb(a, (0, .05, 0), lambda q: q.lathe([(.075, .045), (.078, .10), (.055, .15), (0, .165)], WARM, (0, 0, 0), (0, 1, 0), 12))
    a.marker("light", (0, .25, 0))


@prop(sockets="mount on wall or ceiling", **WALLM)
def lamp_cage_red(a):
    """Caged emergency lamp, red."""
    lamp_cage(a)
    q = a.parts[1]
    q.mats = [RED] * len(q.mats)
    a.parts[0].mats = [PRED if m == GREY else m for m in a.parts[0].mats]


@prop(origin="ceiling plane, centre", sockets="1.3 m long, hangs 0.12 m", ao=.3)
def lamp_strip(a):
    """Twin fluorescent batten, cold. Fix flush to a ceiling, or hang it from the two eyes."""
    p = a.part()
    p.prism([(-.09, 0), (.09, 0), (.09, -.03), (.05, -.065), (-.05, -.065), (-.09, -.03)], 1.3, CREAM, .006, "xz", (0, 0, 0), tess=(0, 0, .4))
    for y in (-.62, .62):
        for x in (-.062, .062):
            p.box((x, y, -.078), (.03, .035, .05), RUB, .005)
    for y in (-.4, .4):
        p.cyl((0, y, .02), .006, .06, STEEL, seg=6)
    for y in (-.3, 0, .3):
        p.tube([(-.095, y, -.03), (-.085, y, -.112), (.085, y, -.112), (.095, y, -.03)], .003, STEEL, 4, caps=False)

    def tubes(q):
        for x in (-.062, .062):
            q.cyl((x, 0, -.082), .016, 1.21, COLD, (0, 1, 0), 8, .003)
    bulb(a, (0, 0, -.08), tubes)
    a.marker("light", (0, 0, -.25))


@prop(sockets="nodes `head` (tilts about X) and `lamp` inside it", ao=.6, budget=4000)
def floodlight(a):
    """Twin work floodlight on a tripod, 1.9 m. Cold, throws a hard beam toward -Z."""
    p = a.part()
    for i in range(3):
        t = math.radians(90 + 120 * i)
        d = V(math.cos(t), math.sin(t), 0)
        p.tube([d * .05 + V(0, 0, .95), d * .52 + V(0, 0, .03)], .016, HAZ, 8, wear=.4)
        p.tube([V(0, 0, .42), d * .29 + V(0, 0, .49)], .008, STEEL, 5, caps=False)
        p.cyl(d * .53 + V(0, 0, .015), .035, .03, RUB, seg=8, bevel=.006)
    p.cyl((0, 0, .95), .055, .12, STEEL, seg=10, bevel=.012), p.cyl((0, 0, .42), .035, .05, STEEL, seg=8)
    p.cyl((0, 0, 1.2), .022, .9, STEEL, seg=8), p.cyl((0, 0, 1.4), .032, .07, PRED, seg=8)
    p.tube([(-.36, 0, 1.68), (.36, 0, 1.68)], .02, STEEL, 8)
    p.tube(fillet([(.05, -.03, 1.66), (.09, -.12, 1.2), (.05, -.08, .5), (.2, -.35, .04), (.5, -.5, .012), (.75, -.42, .012)], .15, 3), .011, RUB, 6, wear=0)
    h = a.part("head", (0, 0, 1.68))
    q = a.part("lamp", (0, .1, 1.68), h)
    q.no_ao = True
    for x in (-.2, .2):
        with h.at((x, 0, 1.82), rot(-8, 0, 0)):
            h.prism([(-.17, -.13), (.17, -.13), (.17, .13), (-.17, .13)], .1, HAZ, .014, "xz", (0, .05, 0))
            h.prism([(-.12, -.09), (.12, -.09), (.12, .09), (-.12, .09)], .09, GREY, .02, "xz", (0, -.04, 0))
            for i in range(5):
                h.box((-.08 + i * .04, -.095, 0), (.01, .05, .16), GREY, .003)
            for z in (-.05, .05):
                h.tube([(-.17, .108, z), (.17, .108, z)], .004, STEEL, 4, caps=False)
            for u in (-.08, 0, .08):
                h.tube([(u, .11, -.13), (u, .11, .13)], .004, STEEL, 4, caps=False)
            for s in (-1, 1):
                h.box((s * .185, .02, -.06), (.014, .035, .17), STEEL, .003)
        with q.at((x, 0, 1.82), rot(-8, 0, 0)):
            q.box((0, .099, 0), (.3, .008, .22), COLD, 0)
    a.marker("light", (0, .3, 1.8))
    p.col((-.3, -.3, 0), (.3, .3, 1.0)), p.col((-.38, -.12, 1.0), (.38, .14, 1.96))


@prop(sockets="node `blade` spins about Y", **{**WALLM, "origin": "mounting plane, centre; stands up from y = 0"})
def beacon(a):
    """Rotating warning beacon. `blade` is the reflector: spin it with a SpotLight3D as its child."""
    p = a.part()
    p.lathe([(.11, 0), (.11, .035), (.085, .055), (.08, .055)], GREY, seg=14, cap1=True, worn=(1,))
    p.cyl((0, 0, .075), .03, .05, STEEL, seg=8)
    for i in range(4):
        t = math.radians(45 + 90 * i)
        p.bolt((math.cos(t) * .097, math.sin(t) * .097, .034), (0, 0, 1), .009, .008)
    caged(p, (0, 0, .05), (0, 0, 1), .092, .19, hoops=1)
    g = a.part("lamp", (0, 0, .06))
    g.no_ao = True
    g.lathe([(.05, .06), (.052, .15), (.035, .185), (0, .195)], RED, seg=12)
    b = a.part("blade", (0, 0, .1))
    b.lathe([(.062, -.05), (.07, 0), (.062, .05)], BRASS, (0, 0, .115), (0, 0, 1), 8, arc=150)


@prop(sockets="", ao=.3)
def lamp_desk(a):
    """Bent brass desk lamp, warm."""
    p = a.part()
    p.lathe([(.085, 0), (.085, .014), (.06, .026)], GREY, seg=14, cap1=True, worn=(1,))
    p.tube(fillet([(0, 0, .02), (0, -.03, .25), (0, .06, .42), (0, .16, .38)], .07, 3), .008, BRASS, 6)
    p.lathe([(.018, .07), (.03, .055), (.09, 0), (.084, .002), (0, .045)], TEAL, (0, .175, .315), (0, .3, 1), 14, worn=(1,))
    bulb(a, (0, .17, .33), lambda q: q.blob((0, .178, .328), .026, WARM, 1))
    a.marker("light", (0, .19, .26))
