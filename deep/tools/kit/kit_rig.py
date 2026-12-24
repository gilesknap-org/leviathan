"""The drilling platform: decks, railings, tower, cabin and the bore itself."""
from fittings import *
from kit_structure import rail_run

PLATES = "own_rig_plates"
DECK = dict(ao=.6, yaw=205, budget=2000, origin="cell centre, deck at y = 0: place at any height", sockets="4 x 4 m, 0.42 m deep; edges butt together. Put rig_rail on open edges")


def ibeam(p, a, b, h=.34, w=.16, mat=TEAL, t=.022):
    """Rolled girder between two points, web upright, a and b on its top line."""
    a, b = V(*a), V(*b)
    d = (b - a).normalized()
    s = d.cross(V(0, 0, 1)).normalized()
    u = s.cross(d)
    prof = [(-w / 2, 0), (w / 2, 0), (w / 2, -t), (t / 2, -t), (t / 2, -h + t), (w / 2, -h + t), (w / 2, -h), (-w / 2, -h), (-w / 2, -h + t), (-t / 2, -h + t), (-t / 2, -t), (-w / 2, -t)]
    vs = [q + s * x + u * z for q in (a, b) for x, z in prof]
    n = len(prof)
    L = (b - a).length
    fs = [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    per = [0]
    for i in range(n):
        per.append(per[-1] + math.dist(prof[i], prof[(i + 1) % n]) / 2)
    p.mesh(vs, fs, mat, [[(per[i], 0), (per[i], L / 2), (per[i + 1], L / 2), (per[i + 1], 0)] for i in range(n)], .12)
    for e, back in ((0, False), (n, True)):
        for q in ((0, 1, 2, 11), (3, 4, 9, 10), (5, 6, 7, 8)):
            f = [vs[i + e] for i in q]
            p.mesh(f if back else f[::-1], [(0, 1, 2, 3)], mat, None, .1)


def frame_(p, cross=(-.66, .66)):
    """Girders under a 4 x 4 m deck."""
    for s in (-1, 1):
        ibeam(p, (s * 1.92, -2, -.05), (s * 1.92, 2, -.05), .37), ibeam(p, (-1.84, s * 1.92, -.05), (1.84, s * 1.92, -.05), .37)
    for y in cross:
        ibeam(p, (-1.84, y, -.05), (1.84, y, -.05), .24, .12, GREY)


def plate(p, x0, y0, x1, y1, mat=TREAD, worn=.2):
    p.span((x0 + .006, y0 + .006, -.05), (x1 - .006, y1 - .006, 0), mat, bevel=.008, skip="", tess=(.8, .8, 0))


@asset("kit", **DECK)
def rig_deck(a):
    """Drilling-platform deck: chequer plate and a grating drain on heavy girders. The basic one."""
    p = a.part()
    frame_(p)
    plate(p, -2, -2, 2, -.5), plate(p, -2, .5, 2, 2)
    p.span((-2, -.5, -.05), (2, -.42, 0), STEEL, bevel=.006), p.span((-2, .42, -.05), (2, .5, 0), STEEL, bevel=.006)
    grating_field(p, -1.99, 1.99, -.42, .42, -.004, pitch=.14)
    for x in (-1.9, 1.9):
        for y in (-1.9, -.65, .65, 1.9):
            p.rivet((x, y, 0), (0, 0, 1), .022)
    p.col((-2, -2, -.42), (2, 2, 0))


@asset("kit", **{**DECK, "sockets": DECK["sockets"] + ". The well is 2.16 m square, edged in hazard paint: bore_shaft, crane_hook or a jump goes through it"})
def rig_deck_well(a):
    """Deck with a square well in the middle for the drill string, and for falling down."""
    p = a.part()
    frame_(p, ())
    for x0, y0, x1, y1 in ((-2, -2, 2, -1.18), (-2, 1.18, 2, 2), (-2, -1.18, -1.18, 1.18), (1.18, -1.18, 2, 1.18)):
        plate(p, x0, y0, x1, y1)
    for i in range(4):
        with p.at((0, 0, 0), rot(0, 0, 90 * i)):
            ibeam(p, (-1.18, 1.14, -.05), (1.18, 1.14, -.05), .37), p.box((0, 1.13, .06), (2.36, .10, .12), HAZ, .012, tess=(.5, 0, 0))
    for x0, y0, x1, y1 in ((-2, -2, 2, -1.08), (-2, 1.08, 2, 2), (-2, -1.08, -1.08, 1.08), (1.08, -1.08, 2, 1.08)):
        p.col((x0, y0, -.42), (x1, y1, 0))


@asset("kit", **{**DECK, "budget": 2200, "sockets": "as rig_deck, but the +Z side is torn away; drop 0.3 m at the lip"})
def rig_deck_torn(a):
    """Deck end ripped open by what is underneath: bent plates, a hanging girder."""
    p = a.part()
    for s in (-1, 1):
        ibeam(p, (s * 1.92, 2, -.05), (s * 1.92, -.6 - .5 * s, -.05), .37)
    ibeam(p, (-1.84, 1.92, -.05), (1.84, 1.92, -.05), .37), ibeam(p, (-1.84, .66, -.05), (1.84, .66, -.05), .24, .12, GREY)
    ibeam(p, (1.4, .5, -.1), (.2, -1.9, -1.0), .24, .12, RUST), ibeam(p, (-1.92, -.1, -.1), (-2.0, -1.5, -.75), .37, .16, RUST)
    plate(p, -2, .5, 2, 2), grating_field(p, -1.99, 1.99, -.3, .5, -.004, pitch=.14)
    g = p.rng
    for x0, x1, L, bend in ((-2, -1.05, 1.0, 50), (-1.03, .1, 1.3, 28), (.12, 1.0, .8, 75), (1.02, 2, 1.25, 38)):
        n = 5
        vs = []
        y, z, e = -.3, 0, 0
        for i in range(n + 1):
            vs += [(x0, y, z), (x1, y - .1 * math.sin(x1 * 4) * i / n, z)]
            e += math.radians(bend) / n * 1.4
            y, z = y - math.cos(e) * L / n, z - math.sin(e) * L / n
        fs = [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(n)]
        uv = [(x / 2, i // 2 * L / n / 2) for i, (x, _, _) in enumerate(vs)]
        p.mesh(vs, [f[::-1] for f in fs], TREAD, uv, .2), p.mesh([(x, y, z - .02) for x, y, z in vs], fs, RUST, uv, .2)
    for i in range(3):
        x = -1.4 + i * 1.3
        p.tube(fillet([(x, .3, -.1), (x, -.4, -.3), (x + .1, -.7, -1.1 - .3 * i)], .2, 3), .018, RUB, 5)
    p.col((-2, .3, -.42), (2, 2, 0)), p.hull([(x, y, z) for x in (-2, 2) for y, z in ((.3, 0), (.3, -.4), (-1.0, -.12), (-1.0, -.4))])


RAIL = dict(ao=.4, yaw=205, budget=900, origin="cell centre, deck at y = 0; stands on the -Z edge", sockets="1.15 m high; collision included")


@asset("kit", **RAIL)
def rig_rail(a):
    """Platform railing, 4 m, with kick plate."""
    p = a.part()
    rail_run(p, (-2, 1.93, 0), (2, 1.93, 0), 4)


@asset("kit", **{**RAIL, "budget": 1500, "origin": "cell centre, deck at y = 0; stands on the -Z and +X edges"})
def rig_rail_corner(a):
    """Railing round an outside corner."""
    p = a.part()
    rail_run(p, (-2, 1.93, 0), (1.93, 1.93, 0), 4), rail_run(p, (1.93, 1.93, 0), (1.93, -2, 0), 4)
    p.tube([(1.93, 1.93, -.05), (1.93, 1.93, 1.13)], .028, HAZ, 8)


@asset("kit", **{**RAIL, "budget": 1200, "sockets": "gap 1.4 m wide in the middle, a chain across it: node `chain`, hide it to open"})
def rig_rail_gate(a):
    """Railing with a gap for a ladder or stair, a chain hung across."""
    p = a.part()
    for s in (-1, 1):
        rail_run(p, (s * 2, 1.93, 0), (s * .7, 1.93, 0), 1), p.tube([(s * .7, 1.93, -.05), (s * .7, 1.93, 1.13)], .028, HAZ, 8)
    q = a.part("chain", (0, 1.93, .9))
    for z in (.98, .55):
        q.tube([(-.7 + 1.4 * i / 8, 1.93, z - .10 * (1 - (i / 4 - 1) ** 2)) for i in range(9)], .013, STEEL, 5, radii=[1, 1.4, 1, 1.4, 1, 1.4, 1, 1.4, 1], wear=.5)


@asset("kit", ao=.5, yaw=30, budget=2000, origin="cell centre; 2.6 x 2.6 m, 4 m high", sockets="stack at 4 m to any height; rig_deck_well under it. Clear inside 2.2 m")
def rig_tower(a):
    """Section of the derrick: four legs, lattice bracing and a ladder up one side."""
    p = a.part()
    for x in (-1, 1):
        for y in (-1, 1):
            c = V(x * 1.22, y * 1.22, 0)
            p.span(*sorted_box((c.x - x * .02, c.y - y * .16, 0), (c.x + x * .01, c.y + y * .01, 4)), PRED, bevel=.005, skip="zZ", tess=(0, 0, 1))
            p.span(*sorted_box((c.x - x * .16, c.y - y * .02, 0), (c.x - x * .02, c.y + y * .01, 4)), PRED, bevel=.005, skip="zZ", tess=(0, 0, 1))
            p.box((c.x - x * .06, c.y - y * .06, .06), (.24, .24, .03), STEEL, .006), p.box((c.x - x * .06, c.y - y * .06, 3.95), (.24, .24, .03), STEEL, .006)
    for i in range(4):
        with p.at((0, 0, 0), rot(0, 0, 90 * i)):
            for z in (.12, 2.0):
                p.box((0, 1.19, z), (2.3, .06, .09), CREAM if z > 1 else PRED, .006, tess=(.8, 0, 0))
            for z in (0, 1):
                for s in (-1, 1):
                    p.tube([(s * 1.12, 1.18 - .02 * s, .16 + z * 1.92), (-s * 1.12, 1.18 - .02 * s, 1.94 + z * 1.96)], .024, PRED, 5, caps=False)
            p.box((0, 1.20, 1.05 if i % 2 else 3.0), (.22, .02, .22), STEEL, .004)
    for s in (-1, 1):
        p.tube([(1.30, s * .2 + .6, 0), (1.30, s * .2 + .6, 4)], .018, HAZ, 5, caps=False)
    for i in range(13):
        p.tube([(1.30, .4, .16 + i * .307), (1.30, .8, .16 + i * .307)], .012, STEEL, 5, caps=False)
    for x in (-1, 1):
        for y in (-1, 1):
            p.col((x * 1.14 - .12, y * 1.14 - .12, 0), (x * 1.14 + .12, y * 1.14 + .12, 4))


@asset("kit", ao=.9, yaw=35, budget=4000, origin="floor centre; 4.2 x 3.2 m, 2.9 m high; big windows face -Z, door on +X", sockets="doorway 1.0 x 2.1 m, no door; node `glass`; node `tube`; markers `light`, `desk` (put console or monitor_bank there)")
def rig_cabin(a):
    """Driller's cabin: riveted cream and teal box with raked windows on three sides, a stool, a control bench and a rude sign. Walk in."""
    p = a.part()
    W, D, H = 2.1, 1.6, 2.7
    p.box((0, 0, .06), (4.2, 3.2, .12), TREAD, .02, tess=(.8, .8, 0))
    p.box((0, 0, H + .08), (4.5, 3.6, .14), TEAL, .03, tess=(.9, .9, 0)), p.box((0, 0, H + .17), (4.0, 3.1, .06), GREY, .02)
    # walls: lower panels, posts, header
    def wall(x0, y0, x1, y1, z0, z1, mat, t=.07):
        c = V((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
        L = math.dist((x0, y0), (x1, y1))
        ang = math.degrees(math.atan2(y1 - y0, x1 - x0))
        p.box(c, (L, t, z1 - z0), mat, .012, rot(0, 0, ang), tess=(.8, 0, .8))
    f, b = D - .06, -D + .06
    wall(-W, f, W, f, .12, 1.02, TEAL), wall(-W, b, W, b, .12, H, CREAM), wall(-W + .04, b, -W + .04, f, .12, 1.02, TEAL)
    wall(W - .04, b, W - .04, -.55, .12, H, CREAM), wall(W - .04, .5, W - .04, f, .12, 1.02, TEAL), wall(W - .04, -.55, W - .04, .5, 2.22, H, CREAM)
    for x, y in ((-W + .05, f), (W - .05, f), (0, f), (-W + .05, b), (W - .05, b), (-W + .05, 0), (W - .05, .5)):
        p.box((x, y, (H + .12) / 2), (.12, .12, H - .12), GREY, .012, skip="zZ")
    for x0, y0, x1, y1 in ((-W, f, W, f), (-W + .04, b, -W + .04, f), (W - .04, .5, W - .04, f)):
        wall(x0, y0, x1, y1, 2.36, H, TEAL, .08), wall(x0, y0, x1, y1, 1.0, 1.07, STEEL, .16)
    g = a.part("glass")
    for x0, x1 in ((-W + .11, -.06), (.06, W - .11)):
        g.box(((x0 + x1) / 2, f, 1.71), (x1 - x0, .012, 1.3), GLASS, 0)
    for y0, y1 in ((b + .06, -.06), (.06, f - .06)):
        g.box((-W + .04, (y0 + y1) / 2, 1.71), (.012, y1 - y0, 1.3), GLASS, 0)
    g.box((W - .04, .97, 1.71), (.012, .80, 1.3), GLASS, 0)
    for x in (-1.05, 1.05):  # wipers
        p.tube([(x, f + .05, 1.08), (x + .3, f + .045, 1.75)], .009, RUB, 4)
    p.rivets((-W + .15, f + .037, .95), (W - .15, f + .037, .95), 14, (0, 1, 0), .012, STEEL), p.rivets((-W + .15, f + .037, .2), (W - .15, f + .037, .2), 14, (0, 1, 0), .012, STEEL)
    # signs, roof things
    with panel(p, (1.03, f + .046, .57)):
        card(p, 0, 0, 1.44, .48, px(256, 512, 1024, 768), PLATES)
    p.box((-1.2, -.6, H + .36), (.8, .7, .34), GREY, .03)
    for i in range(4):
        p.box((-1.2, -.22, H + .27 + i * .06), (.66, .03, .02), STEEL, .004, rot(25, 0, 0))
    p.tube(fillet([(1.5, -1.2, H + .1), (1.5, -1.2, H + 1.1), (1.5, -.95, H + 1.1)], .08, 3), .022, STEEL, 6), p.tube([(1.0, -1.2, H + .1), (1.0, -1.2, H + 1.7)], .009, STEEL, 5)
    # inside: bench under the front windows
    p.box((-.2, .98, .84), (3.2, .62, .05), GREY, .01, tess=(.8, 0, 0)), p.box((-.2, 1.2, .5), (3.1, .1, .66), GREY, .01)
    with panel(p, (-.2, .98, .867), 90):
        for i in range(4):
            dial(p, .95 - i * .22, .10, .075, (0, 4, 5, 6)[i])
        for i in range(3):
            lever(p, -.25 - i * .13, .0, .2, (PRED, HAZ, PRED)[i])
        for i in range(8):
            button(p, .9 - i * .09, -.10, .014, (RED, GREEN, CREAM)[i % 3])
    p.lathe([(.2, .14), (.22, .15), (.05, .20), (.035, .24), (.035, .58), (.17, .60), (.18, .66), (.16, .69), (0, .69)], RUB, (-.2, .25, 0), seg=12)
    t = a.part("tube", (0, 0, 2.6))
    t.cyl((0, -.2, H - .05), .022, 1.2, WARM, (1, 0, 0), 8, .004), p.box((0, -.2, H + .0), (1.3, .14, .04), CREAM, .008)
    a.marker("light", (0, -.2, 2.35)), a.marker("desk", (-.2, .98, .87))
    p.col((-W, -D, 0), (W, D, .12)), p.col((-W, D - .1, 0), (W, D, 2.7)), p.col((-W, -D, 0), (W, -D + .1, 2.7)), p.col((-W, -D, 0), (-W + .1, D, 2.7)), p.col((W - .1, -D, 0), (W, -.55, 2.7)), p.col((W - .1, .5, 0), (W, D, 2.7))
    p.col((-1.8, .68, 0), (1.4, 1.5, .88)), p.col((-W, -D, 2.68), (W, D, 2.9))


def flight(p, r0, r1, z0, z1, turns, mat, n=30, t=.05, spin=0):
    """Helical blade."""
    vs, uv, fs = [], [], []
    for i in range(n + 1):
        s = i / n
        a = math.tau * turns * s + spin
        z = z0 + (z1 - z0) * s
        for r, dz in ((r0, t), (r1, t * .4), (r1, -t * .4), (r0, -t)):
            vs.append((math.cos(a) * r, math.sin(a) * r, z + dz)), uv.append((r * .5 + dz, s * turns * r1 * 3))
    for i in range(n):
        for k in range(3):
            a, b = i * 4 + k, i * 4 + k + 1
            fs.append((a, b, b + 4, a + 4))
    p.mesh(vs, fs, mat, uv, .35)


@asset("kit", ao=.8, yaw=30, budget=1300, origin="axis, lower end; 4 m long, blades 2.1 m across", sockets="stack at 4 m; one full turn per length, so the blades join. Spin about Y. No collision on the blades: core 0.75 m")
def bore_shaft(a):
    """Length of Halden's great bore: a riveted shaft with a screw blade round it."""
    p = a.part()
    p.lathe([(.62, 0), (.74, .02), (.74, .22), (.62, .26), (.62, 3.74), (.74, 3.78), (.74, 3.98), (.62, 4)], RUST, seg=20, worn=(1, 6))
    for z in (.12, 3.88):
        for i in range(10):
            t = math.tau * i / 10
            p.bolt((math.cos(t) * .74, math.sin(t) * .74, z), (math.cos(t), math.sin(t), 0), .035, .03)
    for i in range(2):
        flight(p, .60, 1.05, 0, 4, 1, STEEL, 32, .06, math.pi * i)
    p.hull([(math.cos(math.tau * i / 10) * .75, math.sin(math.tau * i / 10) * .75, z) for i in range(10) for z in (0, 4)])


@asset("kit", ao=.8, yaw=30, budget=5000, origin="axis, at the top flange; points down 3.6 m", sockets="under bore_shaft, below the deck (it is wider than the well); node `cones` turn; marker `tip`")
def bore_head(a):
    """The business end: a stepped cone of picks 3.4 m across, still wet."""
    p = a.part()
    p.lathe([(.62, 0), (.76, -.02), (.76, -.24), (1.1, -.40), (1.62, -.95), (1.62, -1.20), (1.30, -1.35), (1.30, -1.70), (.95, -1.9), (.95, -2.25), (.58, -2.5), (.58, -2.85), (.24, -3.2), (0, -3.5)][::-1], RUST, seg=24, worn=(1, 3, 5, 7, 9))
    q = a.part("cones", (0, 0, 0))
    for r, z, n, s in ((1.62, -1.08, 14, .22), (1.30, -1.55, 11, .20), (.95, -2.1, 9, .18), (.58, -2.68, 6, .16)):
        for i in range(n):  # picks
            t = math.tau * i / n + r
            d = V(math.cos(t), math.sin(t), -.55).normalized()
            c = V(math.cos(t) * r, math.sin(t) * r, z)
            w = d.cross(V(0, 0, 1)).normalized()
            q.cyl(c + d * s * .35, s * .36, s * .9, GREY, d + w * .5, 6, .01), q.lathe([(s * .26, 0), (s * .2, s * .4), (0, s * 1.0)], "mat_brass", c + d * s * .7 + w * s * .2, d + w * .5, 6, wear=.8)
    for i in range(3):
        flight(p, .3, 1.75 - .0, -1.0, -.2, .34, STEEL, 9, .07, math.tau * i / 3)
    a.marker("tip", (0, 0, -3.5))
    p.hull([(math.cos(math.tau * i / 10) * r, math.sin(math.tau * i / 10) * r, z) for i in range(10) for r, z in ((.75, 0), (1.7, -.95), (1.7, -1.2))])
    p.hull([(math.cos(math.tau * i / 8) * r, math.sin(math.tau * i / 8) * r, z) for i in range(8) for r, z in ((1.4, -1.2), (.3, -3.3))])
