"""Where forty-one people lived."""
from fittings import *


def locker_body(p, x, open_door=None, a=None, name="door"):
    w, d, h = .4, .48, 1.8
    with p.at((x, 0, 0)):
        t = .015
        for s in (-1, 1):
            p.box((s * (w / 2 - t / 2), 0, .1 + (h - .1) / 2), (t, d, h - .1), TEAL, .004, tess=(0, 0, .6))
        p.box((0, -d / 2 + t / 2, .95), (w, t, h - .1), TEAL, .003)
        for z in (.11, h - .01, 1.42):
            p.box((0, -.005, z), (w - .005, d - .02, .02), TEAL, .004)
        p.box((0, 0, .05), (w, d - .06, .1), GREY, .008)


def locker_door(p, w=.38, h=1.66):
    """Hinge on the viewer's left (x = +), closed face at y = 0, in panel space from the hinge."""
    p.box((-w / 2, 0, 0), (w, .02, h), TEAL, .007, tess=(0, 0, .55))
    for z in (.62, .57, .52, -.62, -.57, -.52):
        p.box((-w / 2, .013, z), (.2, .012, .014), GREY, .004)
    p.box((-w + .045, .014, 0), (.04, .012, .16), GREY, .005), p.tube([(-w + .045, .02, .03), (-w + .045, .045, .02), (-w + .045, .045, -.05)], .008, STEEL, 6)
    p.box((-w / 2, .012, .4), (.12, .006, .05), SIGN, .002)


@prop()
def locker_closed(a):
    """Bank of three shut steel lockers, 1.2 x 1.8 m."""
    p = a.part()
    for x in (-.4, 0, .4):
        locker_body(p, x)
        with p.at((x + .19, .238, .95)):
            locker_door(p)
    p.box((0, 0, 1.815), (1.22, .5, .03), GREY, .008)
    p.col((-.61, -.25, 0), (.61, .27, 1.83))


@prop(ao=.6)
def locker_open(a):
    """Bank of three: one hanging open with a coat, boots and a photo inside, one ajar (node `door`, hinge at its origin)."""
    p = a.part()
    for x in (-.4, 0, .4):
        locker_body(p, x)
    with p.at((-.4 + .19, .238, .95)):
        locker_door(p)
    with p.at((.19, .238, .95), rot(0, 0, -112)):
        locker_door(p)
    q = a.part("door", (.59, .238, .95))
    with q.at((.59, .238, .95), rot(0, 0, -24)):
        locker_door(q)
    # contents
    p.tube([(-.18, 0, 1.35), (.18, 0, 1.35)], .008, STEEL, 6)
    p.prism([(-.12, 0), (-.16, .55), (-.08, .72), (.08, .72), (.15, .55), (.13, .02), (.05, .04), (0, 0)], .14, FAB, .04, "xz", (0, 0, .6))
    for s in (-1, 1):
        p.box((s * .07, .04, .16), (.09, .24, .08), RUB, .025), p.cyl((s * .07, -.02, .27), .048, .2, RUB, seg=9, bevel=.012)
    p.cyl((.08, 0, 1.49), .06, .12, PRED, seg=10), p.box((-.07, 0, 1.46), (.12, .16, .06), CREAM, .006)
    p.box((0, 0, 1.815), (1.22, .5, .03), GREY, .008)
    p.col((-.61, -.25, 0), (.61, .25, 1.83))


def mattress(p, z, tidy=True, seed=0):
    p.box((0, 0, z + .06), (.78, 1.84, .12), SIGN if tidy else FAB, .035, seg=2)
    nx, ny = 8, 12
    vs, fs = [], []
    from mathutils import noise
    for j in range(ny + 1):
        for i in range(nx + 1):
            s, t = i / nx * 2 - 1, j / ny
            x, y = s * .44, -.9 + t * (1.25 if tidy else 1.0)
            drop = max(0, abs(s) - .86) * 1.1
            h = z + .135 + (.012 if tidy else .055) * noise.noise(V(x * 5 + seed, y * 4, seed)) - drop
            if not tidy:
                x += .08 * math.sin(t * 4 + seed)
                h += .07 * math.exp(-((t - .9) / .12) ** 2)
            vs.append((x, y, h))
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            fs.append((q, q + 1, q + nx + 2, q + nx + 1))
    p.mesh(vs, fs, FAB)
    p.mesh([V(*v) - V(0, 0, .006) for v in vs], [f[::-1] for f in fs], FAB)
    p.blob((.03 * seed, .72, z + .16), .2, SIGN, 2, .12, 2, (1.35, .72, .42), seed)


@prop(origin="floor centre, long side along Z, head at -Z", ao=.8, budget=5000, yaw=60)
def bunk(a):
    """Two-tier steel bunk, 0.9 x 2 x 1.85 m, with ladder. Lower bed left in a hurry."""
    p = a.part()
    for x in (-.45, .45):
        for y in (-.97, .97):
            p.tube([(x, y, 0), (x, y, 1.8)], .025, CREAM, 8, wear=.25), p.cyl((x, y, 1.81), .03, .04, RUB, seg=8, bevel=.01), p.cyl((x, y, .02), .034, .04, RUB, seg=8, bevel=.008)
    for z in (.42, 1.3):
        for x in (-.45, .45):
            p.box((x, 0, z), (.03, 1.94, .07), CREAM, .008, tess=(0, .6, 0))
        for y in (-.97, .97):
            p.box((0, y, z), (.9, .03, .07), CREAM, .008)
        p.box((0, 0, z), (.86, 1.9, .015), STEEL, 0)
    for y in (-.97, .97):
        for z in (.75, 1.72):
            p.tube([(-.45, y, z), (.45, y, z)], .014, CREAM, 6)
        for x in (-.2, .2):
            p.tube([(x, y, .45), (x, y, .75)], .01, CREAM, 5, caps=False), p.tube([(x, y, 1.33), (x, y, 1.72)], .01, CREAM, 5, caps=False)
    p.tube(fillet([(.45, .97, 1.62), (.45, .2, 1.62), (.45, .2, 1.33)], .08, 3), .012, CREAM, 6)
    for y in (-.75, -.45):
        p.tube(fillet([(.45, y, 1.55), (.52, y, 1.5), (.52, y, .05)], .05, 2), .014, STEEL, 6)
    for z in (.3, .6, .9, 1.2):
        p.tube([(.52, -.75, z), (.52, -.45, z)], .011, STEEL, 6)
    with p.at((0, 0, 0)):
        mattress(p, .43, False, 2), mattress(p, 1.31, True, 1)
    p.col((-.48, -1, 0), (.48, 1, .6)), p.col((-.48, -1, 1.25), (.48, 1, 1.5))


@prop(ao=.7, budget=5000)
def desk(a):
    """Steel office desk, 1.5 x 0.75 m, linoleum top, with typewriter, papers and a mug. Good place for a log."""
    p = a.part()
    p.box((0, 0, .735), (1.5, .75, .04), GREY, .01), p.box((0, 0, .757), (1.44, .69, .008), TEAL, .003)
    for s, n in ((-1, 3), (1, 0)):
        if n:
            p.box((s * .52, 0, .4), (.42, .68, .64), CREAM, .01)
            with panel(p, (s * .52, .34, .4)):
                for i in range(3):
                    z = -.2 + i * .2
                    p.box((0, z, .01), (.38, .185, .02), CREAM, .007, skip="z"), p.box((0, z + .03, .026), (.13, .022, .016), BRASS, .005)
        else:
            for y in (-.32, .32):
                p.box((s * .7, y, .36), (.05, .05, .72), GREY, .008)
            p.box((s * .7, 0, .08), (.04, .6, .05), GREY, .008)
    p.box((.2, -.32, .5), (.98, .02, .4), CREAM, .006)
    # the user sits on the -Z side (Blender +Y)
    with p.at((.18, .02, .76), rot(0, 0, 6)):  # typewriter
        p.prism([(.17, 0), (.17, .05), (.02, .11), (-.12, .14), (-.17, .12), (-.17, 0)], .38, GREY, .014, "yz")
        p.cyl((0, -.09, .165), .028, .46, RUB, (1, 0, 0), 10, .006)
        for s in (-1, 1):
            p.cyl((s * .24, -.09, .165), .024, .03, STEEL, (1, 0, 0), 8, .005)
        for r in range(3):
            for i in range(9):
                p.box((-.14 + i * .035, .15 - r * .038, .066 + r * .016), (.022, .022, .014), CREAM, .004, skip="z")
        p.mesh([(-.11, -.1, .19), (.11, -.1, .19), (.11, -.17, .36), (-.11, -.17, .36)], [(1, 0, 3, 2), (0, 1, 2, 3)], SIGN)
    for i, (x, y, r) in enumerate(((-.32, .1, 12), (-.36, .06, -8), (-.5, -.1, 30), (.58, .1, 4))):
        p.box((x, y, .763 + i * .0016), (.21, .29, .0015), SIGN, 0, rot(0, 0, r), skip="z")
    p.lathe([(.036, 0), (.04, .085), (.036, .085), (.033, .02), (0, .02)], PRED, (.52, -.18, .76), seg=10, worn=(1,)), handle(p, (.56, -.18, .78), (.56, -.18, .83), (.025, 0, 0), .005, PRED)
    p.box((-.55, .16, .775), (.16, .22, .03), PRED, .004, rot(0, 0, 14)), p.box((-.54, .16, .8), (.15, .2, .022), TEAL, .004, rot(0, 0, 4))
    p.tube([(-.2, .2, .769), (-.1, .26, .769)], .004, HAZ, 5)
    p.col((-.75, -.375, 0), (.75, .375, .77))


@prop(origin="floor centre, sitter faces -Z", ao=.4)
def chair(a):
    """Tubular steel chair with a rubber seat."""
    p = a.part()
    for s in (-1, 1):
        p.tube(fillet([(s * .2, .22, .01), (s * .2, .2, .45), (s * .2, -.2, .45), (s * .19, -.27, .88)], .06, 3), .012, STEEL, 7, wear=.5)
        p.tube(fillet([(s * .2, -.26, .01), (s * .2, -.16, .44)], 0), .012, STEEL, 7, wear=.5)
        for y in (.22, -.26):
            p.cyl((s * .2, y, .012), .017, .024, RUB, seg=6, bevel=.004)
    p.tube([(-.2, .21, .2), (.2, .21, .2)], .009, STEEL, 6), p.tube([(-.2, -.22, .2), (.2, -.22, .2)], .009, STEEL, 6)
    p.box((0, .01, .475), (.42, .42, .035), PRED, .014), p.box((0, -.262, .8), (.4, .03, .17), PRED, .012, rot(9, 0, 0))
    p.col((-.21, -.22, 0), (.21, .22, .49)), p.col((-.21, -.3, .45), (.21, -.2, .9))


@prop(ao=.4)
def chair_fallen(a):
    """The same chair on its side."""
    p = a.part()
    p.xf = __import__("mathutils").Matrix.Translation((-.1, 0, .205)) @ rot(0, 90, 18).to_4x4()
    from mathutils import Matrix
    p.xf = Matrix.Translation((0, 0, .215)) @ rot(0, 0, 20).to_4x4() @ rot(0, 90, 0).to_4x4() @ Matrix.Translation((0, 0, -.42))
    b = type("A", (), {"part": lambda self: p})()
    chair(b)


@prop(ao=.7, budget=6000)
def table_mess(a):
    """Mess table with two benches, 2 x 1.5 m, dinner abandoned: trays, mugs, tins, a card game."""
    p = a.part()
    p.box((0, 0, .74), (2.0, .75, .045), CREAM, .012, tess=(.5, 0, 0)), p.box((0, 0, .725), (2.02, .77, .03), STEEL, .008)
    for x in (-.75, .75):
        p.box((x, 0, .37), (.07, .5, .68), TEAL, .012), p.box((x, 0, .03), (.09, 1.4, .06), TEAL, .012)
        for s in (-1, 1):
            p.box((x, s * .62, .23), (.06, .06, .4), TEAL, .01)
    for s in (-1, 1):
        p.box((0, s * .62, .445), (2.0, .28, .04), TIMBER, .012, grain=0, tess=(.6, 0, 0))
    g = p.rng
    for i, (x, y, r) in enumerate(((-.7, .16, 4), (-.1, .17, -6), (.62, -.16, 184), (-.5, -.18, 172))):
        with p.at((x, y, .764), rot(0, 0, r)):
            p.box((0, 0, .008), (.36, .26, .014), STEEL, .006)
            p.lathe([(.05, 0), (.09, .022), (.085, .024), (.05, .006), (0, .006)], SIGN, (-.06, .01, .015), seg=12, worn=(1,))
            p.blob((-.06, .01, .022), .045, RUST, 1, .3, 3, (1, .9, .35), i)
            p.lathe([(.034, 0), (.037, .08), (.033, .08), (.03, .015), (0, .015)], (PRED, TEAL, CREAM, GREY)[i], (.11, -.05, .015), seg=9, worn=(1,))
            p.tube([(.06, .1, .02), (.15, .08, .02)], .004, STEEL, 4)
    for i in range(3):
        p.cyl((.2 + i * .09, .02 + (i % 2) * .07, .764 + .055), .037, .11, (TEAL, PRED, HAZ)[i], seg=10, bevel=.005)
    p.cyl((.38, -.24, .80), .037, .11, PRED, (1, .4, 0), 10, .005)
    for i in range(9):
        p.box((-.28 + g.uniform(-.13, .13), -.02 + g.uniform(-.08, .08), .766 + i * .001), (.058, .088, .001), SIGN, 0, rot(0, 0, g.uniform(0, 180)), skip="z")
    p.col((-1, -.385, 0), (1, .385, .765)), p.col((-1, .48, 0), (1, .76, .465)), p.col((-1, -.76, 0), (1, -.48, .465))


@prop(origin="centre of the back, on the wall", sockets="node `door`, hinge on the viewer's right; injector shelf at marker `item`", ao=.4)
def medicine_cabinet(a):
    """Cream wall cabinet with a red cross, 0.6 x 0.7 m. Open `door` (rotate Y by -110) to show the shelves; for injectors."""
    p = a.part()
    w, h, d = .6, .7, .2
    for s in (-1, 1):
        p.box((s * (w / 2 - .01), d / 2, 0), (.02, d, h), CREAM, .005), p.box((0, d / 2, s * (h / 2 - .01)), (w - .03, d, .02), CREAM, .005)
    p.box((0, .008, 0), (w, .016, h), CREAM, .003), p.box((0, d / 2 - .01, -.02), (w - .04, d - .05, .012), STEEL, .002)
    for i, (x, m, r, k) in enumerate(((-.2, BRASS, .03, .12), (-.12, TEAL, .026, .15), (.02, SIGN, .035, .09), (.13, PRED, .028, .13), (.2, SIGN, .024, .16))):
        p.cyl((x, .09, -.014 + k / 2), r, k, m, seg=9, bevel=.006), p.cyl((x, .09, -.006 + k), r * .6, .025, RUB, seg=8, bevel=.003)
    p.box((-.12, .09, -.29), (.22, .11, .08), SIGN, .01), p.box((-.12, .09, -.29), (.05, .114, .084), PRED, .002)
    q = a.part("door", (-w / 2, d, 0))
    q.box((0, d + .012, 0), (w, .024, h), CREAM, .007), q.box((0, d + .026, 0), (.1, .006, .3), PRED, .002), [q.box((e * .1, d + .026, 0), (.1, .006, .1), PRED, .002) for e in (-1, 1)]
    q.box((w / 2 - .05, d + .034, 0), (.02, .02, .1), STEEL, .005)
    q.box((0, d - .001, 0), (w - .06, .004, h - .06), SIGN, 0)
    a.marker("item", (.1, .1, -.32))
    p.col((-w / 2, 0, -h / 2), (w / 2, d + .02, h / 2))


@prop(budget=5000, sockets="node `lamp` is the lit front; marker `light`", ao=.6)
def vending_machine(a):
    """FIZZ HOPPER, the drink that goes down. 0.9 x 1.9 m, lit front. A useful pool of colour in a dark mess hall."""
    p = a.part()
    w, d, h = .92, .75, 1.9
    p.box((0, -.03, h / 2 + .03), (w, d - .06, h - .06), PRED, .035, seg=2, tess=(0, 0, .6))
    for x in (-1, 1):
        p.box((x * (w / 2 - .035), d / 2 - .04, h / 2 + .03), (.07, .09, h - .1), STEEL, .018)
    p.box((0, d / 2 - .04, h - .06), (w - .02, .09, .08), STEEL, .018), p.box((0, d / 2 - .04, .3), (w - .02, .09, .05), STEEL, .014)
    feet(p, w - .06, d - .1, .06, .08, RUB)
    q = a.part("lamp", (0, d / 2 - .05, 1.08))
    q.no_ao = True
    q.quad((0, d / 2 - .05, 1.08), w - .14, 1.5, "own_vending", (0, 1, 0))
    with panel(p, (0, d / 2 - .06, .18)):
        p.box((0, 0, .02), (.62, .16, .04), RUB, .012), p.box((0, .05, .045), (.56, .05, .02), STEEL, .006, rot(20, 0, 0))
    with panel(p, (-w / 2 + .04, d / 2 + .004, 1.15)):
        p.box((0, 0, .006), (.06, .34, .012), BRASS, .004), p.box((0, .11, .014), (.008, .035, .006), RUB, 0)
        for i in range(4):
            button(p, 0, .04 - i * .05, .012, (PRED, TEAL, HAZ, CREAM)[i])
    for i in range(6):
        p.box((0, -d / 2 - .002, 1.2 + i * .06), (.6, .02, .025), RUB, .004)
    a.marker("light", (0, d / 2 + .4, 1.2))
    p.col((-w / 2, -d / 2, 0), (w / 2, d / 2, h))


@prop(budget=6000, sockets="node `screens` is the lit dial; stand 0.6 m in front", ao=.5)
def radio_transmitter(a):
    """The station's transmitter on its own table, 1.3 x 1.75 m: tuning dial, meters, valves glowing behind a grille, microphone, headset. The call comes from here."""
    p = a.part()
    p.box((0, 0, .72), (1.4, .7, .045), TIMBER, .01, grain=0)
    for x in (-.63, .63):
        for y in (-.28, .28):
            p.box((x, y, .35), (.05, .05, .7), GREY, .008)
        p.box((x, 0, .15), (.035, .52, .04), GREY, .008)
    s = a.part("screens", (0, .2, 1.1))
    s.no_ao = True
    for x, w, h in ((-.28, .72, .92), (.38, .5, .72)):
        p.box((x, -.1, .745 + h / 2), (w, .44, h), GREY, .02, tess=(0, 0, .4))
        for k in (-1, 1):
            handle(p, (x + k * (w / 2 - .035), .12, .78), (x + k * (w / 2 - .035), .12, .7 + h), (0, .05, 0), .009)
    with panel(p, (-.28, .12, 0)):
        p.box((0, 1.2, .005), (.6, .86, .01), CREAM, .004, skip="z")
        with p.at((0, 0, .01)):
            for i in range(3):
                dial(p, -.18 + i * .18, 1.54, .066, (1, 2, 5)[i])
            p.cyl((.0, .98, .02), .075, .035, RUB, (0, 0, 1), 18, .008), p.box((.0, 1.03, .042), (.01, .03, .01), CREAM, 0), p.cyl((.045, .95, .05), .012, .03, BRASS, (0, 0, 1), 8, .003)
            for x in (-.2, .2):
                knob(p, x, 1.0, .032), knob(p, x, .88, .024)
            for i in range(6):
                toggle(p, -.15 + i * .06, .83, i % 2, 1.1)
            label(p, 0, 1.44, .3, 13)
    with panel(s, (-.28, .13, 0)):
        with s.at((0, 0, .001)):
            screen(s, 0, 1.24, .46, .27, 4, RUB, .02)
    with panel(p, (.38, .12, 0)):
        p.box((0, 1.1, .005), (.42, .62, .01), CREAM, .004, skip="z")
        with p.at((0, 0, .01)):
            meter(p, 0, 1.31, .28, 3), meter(p, 0, 1.14, .28, 0)
            for i in range(7):
                p.box((-.15 + i * .05, .92, .008), (.018, .2, .014), RUB, .003)
    with panel(s, (.38, .125, 0)):
        for i in range(3):
            s.box((-.1 + i * .1, .92, .008), (.035, .12, .004), WARM, .001)
    # microphone, headset, log
    p.cyl((.0, .24, .76), .06, .025, GREY, seg=12, bevel=.008), p.tube(fillet([(0, .24, .77), (0, .24, .92), (0, .28, .98)], .05, 2), .008, STEEL, 6)
    p.cyl((0, .30, 1.0), .03, .07, STEEL, (0, 1, .35), 10, .01)
    p.tube(fillet([(.3, .2, .77), (.3, .2, .8), (.42, .22, .84), (.54, .24, .8), (.54, .24, .77)], .04, 3), .007, STEEL, 6)
    for x, y in ((.3, .2), (.54, .24)):
        p.cyl((x, y, .775), .042, .035, RUB, seg=10, bevel=.01)
    p.box((-.42, .22, .752), (.3, .21, .018), TEAL, .004, rot(0, 0, 8)), p.box((-.42, .22, .764), (.28, .19, .008), SIGN, .002, rot(0, 0, 8))
    p.tube(fillet([(-.5, -.3, 1.6), (-.5, -.38, 1.75), (-.5, -.34, 2.4)], .08, 3), .012, BRASS, 6)
    p.tube(fillet([(.38, -.3, 1.0), (.38, -.42, .9), (.3, -.42, .1), (.2, -.5, .02)], .1, 3), .018, RUB, 6)
    p.col((-.7, -.35, 0), (.7, .35, .75)), p.col((-.65, -.33, .74), (.64, .14, 1.67))


@prop(ao=.4)
def body_bag(a):
    """Zipped body bag, 2.1 m, strapped and tagged, head toward -Z. Somebody is in it."""
    p = a.part()
    from mathutils import noise
    lump = lambda x, y, cx, cy, rx, ry, h: h * math.sqrt(max(0, 1 - ((x - cx) / rx) ** 2 - ((y - cy) / ry) ** 2))
    W, L = .37, 1.05

    def body(x, y):
        """Height of the person under the sheet: head at +Y."""
        z = [lump(x, y, .0, .80, .12, .15, .21), lump(x, y, 0, .38, .27, .36, .235), lump(x, y, .0, .02, .22, .3, .2)]
        for s in (-1, 1):
            z += [lump(x, y, s * .27, .28, .075, .42, .13), lump(x, y, s * .105, -.38, .1, .48, .145), lump(x, y, s * .11, -.84, .085, .13, .185)]
        return max(z)

    def sheet(x, y):  # cloth over it: the highest nearby point less a slope, then folds
        z = max(body(x + dx, y + dy) - .9 * math.hypot(dx, dy) for dx in (-.12, -.06, 0, .06, .12) for dy in (-.16, -.08, 0, .08, .16))
        e = min(1, min(W - abs(x), L - abs(y)) / .07)
        fold = .022 * noise.noise(V(x * 9, y * 5, 2)) + .012 * math.sin(y * 23 + x * 14)
        return max(.008, (z + fold + .014) * e)
    nx, ny = 14, 34
    vs = [(W * (2 * i / nx - 1) * (1 + .03 * noise.noise(V(j * .4, i // nx, 3))), L * (2 * j / ny - 1), sheet(W * (2 * i / nx - 1), L * (2 * j / ny - 1))) for j in range(ny + 1) for i in range(nx + 1)]
    for _ in range(2):  # relax the cloth
        z = [v[2] for v in vs]
        at = lambda i, j: z[min(max(j, 0), ny) * (nx + 1) + min(max(i, 0), nx)]
        vs = [(v[0], v[1], (2 * at(i, j) + at(i - 1, j) + at(i + 1, j) + at(i, j - 1) + at(i, j + 1)) / 6 if 0 < i < nx and 0 < j < ny else v[2]) for k, v in enumerate(vs) for i, j in [(k % (nx + 1), k // (nx + 1))]]
    fs = [(q, q + 1, q + nx + 2, q + nx + 1) for j in range(ny) for i in range(nx) for q in [j * (nx + 1) + i]]
    p.mesh(vs, fs, RUB, [(v[0] / 2, v[1] / 2) for v in vs], wear=0)
    zip_ = [V(*vs[j * (nx + 1) + nx // 2]) + V(0, 0, .005) for j in range(1, ny)]
    p.tube(zip_, .008, BRASS, 5, wear=.6)
    p.box(zip_[-3] + V(.0, .0, .012), (.03, .05, .006), BRASS, .001, rot(0, 0, 14))
    for y in (.52, -.5):  # straps laid over the body, buckled at the side
        x_ = [W * 1.04 * (2 * i / 16 - 1) for i in range(17)]
        top = [V(x, y, (sheet(x, y) if abs(x) < W else .0) + .009) for x in x_]
        sv = [q + V(0, d, 0) for q in top for d in (-.022, .022)]
        p.mesh(sv, [(2 * i, 2 * i + 2, 2 * i + 3, 2 * i + 1) for i in range(16)], FAB)
        p.box(top[4] + V(0, 0, .006), (.05, .06, .012), STEEL, .003, rot(0, -30, 0))
    for y, s in ((.6, 1), (.6, -1), (-.6, 1), (-.6, -1)):  # carrying loops
        p.tube(fillet([(s * .35, y, .012), (s * .46, y + .01, .016), (s * .45, y - .2, .014), (s * .35, y - .2, .012)], .04, 2), .011, FAB, 5, wear=0)
    p.box((.3, -.97, .02), (.07, .11, .003), SIGN, 0, rot(4, 6, 24))
    p.col((-.34, -1.0, 0), (.34, 1.0, .2))


def sag(p, w, d, hfun, mat, nx=12, ny=10, t=.012):
    vs, fs = [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            s, r = i / nx, j / ny
            vs.append(hfun(s, r))
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            fs += [(q, q + 1, q + nx + 2), (q, q + nx + 2, q + nx + 1)]
    p.mesh(vs, fs, mat), p.mesh([V(*v) - V(0, 0, t) for v in vs], [f[::-1] for f in fs], mat)


@prop(ao=.6)
def tarp_covered(a):
    """Tarpaulin roped over something crate-sized, 1.6 x 1.2 x 1.05 m."""
    from mathutils import noise
    p = a.part()

    def f(s, r):
        x, y = (s - .5) * 2, (r - .5) * 2
        k = max(abs(x) ** 1, abs(y))
        fall = max(0, (k - .62) / .38)
        fold = .06 * math.sin(math.atan2(y, x) * 11) * fall
        z = 1.02 * (1 - fall ** .8) + .05 * noise.noise(V(x * 2, y * 2, 3)) * (1 - fall) - .05 * (1 - k)
        o = .62 + .30 * min(1, k) if k > .62 else k
        q = (.62 + (k - .62) * .5) / k if k > .62 else 1
        return (x * q * .8 / .81 * (1 + fold), y * q * .62 / .81 * (1 + fold), max(.013, z))
    sag(p, 1.6, 1.2, f, FAB, 18, 16)
    for x in (-.3, .32):
        p.tube([(x, -.52, .02), (x, -.51, .5), (x, -.42, 1.0), (x, 0, .99), (x, .42, 1.0), (x, .51, .5), (x, .52, .02)], .012, TIMBER, 6, wear=0)
    p.col((-.72, -.55, 0), (.72, .55, 1.0))


@prop(origin="centre of the top edge, hangs down 2 m", ao=.5)
def tarp_hanging(a):
    """Torn sheet hanging from a rail, 2 x 2 m. Blocks sight, not shots; no collision."""
    from mathutils import noise
    p = a.part()
    p.no_ao = True

    def f(s, r):
        x = (s - .5) * 2
        z = -r * (1.85 + .16 * noise.noise(V(s * 6, 0, 1)) - (.5 if .55 < s < .72 else 0))
        return (x * (1 - .05 * r), .07 * math.sin(s * 19 + r * 1.5) * (.3 + r) + .03 * noise.noise(V(s * 4, r * 3, 5)), z)
    sag(p, 2, 2, lambda s, r: f(1 - s, r), FAB, 20, 9, 0)
    p.verts[len(p.verts) // 2:] = [v + V(0, -.008, 0) for v in p.verts[len(p.verts) // 2:]]
    p.tube([(-1.08, 0, .0), (1.08, 0, .0)], .018, STEEL, 7)
    for i in range(7):
        p.cyl((-.96 + i * .32, 0, 0), .03, .02, BRASS, (1, 0, 0), 8, .003)


@prop(ao=.5)
def sandbags(a):
    """Sandbag wall, 1.8 m long, waist high, straight. Cover to crouch behind."""
    p = a.part()
    k = 0
    for r in range(5):
        n = 4 if r % 2 == 0 else 3
        for i in range(n):
            x = (i - (n - 1) / 2) * .46
            for y in ((-.13, .13) if r < 2 else (0,)):
                k += 1
                g = p.rng
                c = (x + g.uniform(-.02, .02), y + g.uniform(-.02, .02), .085 + r * .15)
                bag(p, c, rot(g.uniform(-4, 4), g.uniform(-4, 4), g.uniform(-7, 7)), k)
    p.col((-.92, -.26, 0), (.92, .26, .32)), p.col((-.92, -.16, .3), (.92, .16, .77))


def bag(p, c, r, seed):
    import bmesh
    bm = bmesh.new()
    n = 8
    from mathutils import noise
    rings = []
    for k, (x, s) in enumerate(((-.25, .35), (-.22, .8), (-.1, 1.0), (.1, 1.0), (.22, .8), (.25, .35))):
        ring = []
        for i in range(n):
            t = math.tau * i / n
            y, z = math.cos(t), math.sin(t)
            q = 1 + .08 * noise.noise(V(x * 9, i, seed))
            ring.append(bm.verts.new((x, math.copysign(abs(y) ** .75, y) * .145 * s * q, math.copysign(abs(z) ** .7, z) * .083 * s ** .5 * q)))
        rings.append(ring)
    for a, b in zip(rings, rings[1:]):
        for i in range(n):
            bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    bm.faces.new(rings[0]), bm.faces.new(rings[-1][::-1])
    bm.normal_update()
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    from mathutils import Matrix
    p._add(bm, FAB, local=Matrix.Translation(c) @ r.to_4x4(), uvoff=(seed * .37, seed * .21), wear=0)
