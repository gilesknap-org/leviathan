"""Dr Vance's camp: the only home in the dark."""
from mathutils import Matrix, noise

import sdf
from fittings import *

OAK = "mat_home:oak"
PAPERS, CHART, GLOW = "own_vance_papers", "own_vance_chart", "mat_thread_glow"


def home(c):
    return "mat_home:" + c


def paper(p, x, y, w, h, box, r=0, z=.001, both=False):
    """Card from the papers sheet lying on the local xy plane. box in pixels of the 1024 sheet."""
    uv = px(*box)
    with p.at((x, y, z), rot(0, 0, r)):
        p.quad((0, 0, 0), w, h, PAPERS, (0, 0, 1), (0, 1, 0), uv)
        if both:
            p.quad((0, 0, -.0005), w, h, PAPERS, (0, 0, -1), (0, 1, 0), px(514, 388, 766, 540))


SKETCH, NOTES, SCORE = (0, 0, 512, 384), (514, 2, 766, 382), (770, 2, 1022, 382)
CARDS = [(2, 387, 254, 542), (258, 387, 510, 542), (514, 387, 766, 542), (770, 387, 1022, 542)]
PHOTO, PLANTS, LIST = (0, 544, 256, 736), [(257 + 256 * i, 546, 511 + 256 * i, 882) for i in range(3)], (258, 888, 1022, 1022)


def sheet(p, f, nx, ny, mat, w=1.0, h=1.0, two=True, t=.004, wear=0):
    """Cloth from f(s, r) -> point; w and h are its real size, for the weave."""
    vs = [V(*f(i / nx, j / ny)) for j in range(ny + 1) for i in range(nx + 1)]
    uv = [(i / nx * w / 2, j / ny * h / 2) for j in range(ny + 1) for i in range(nx + 1)]
    fs = []
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            fs += [(q, q + 1, q + nx + 2), (q, q + nx + 2, q + nx + 1)]
    p.mesh(vs, fs, mat, uv, wear)
    if two:
        n = []
        for j in range(ny + 1):
            for i in range(nx + 1):
                a, b = vs[j * (nx + 1) + min(i + 1, nx)] - vs[j * (nx + 1) + max(i - 1, 0)], vs[min(j + 1, ny) * (nx + 1) + i] - vs[max(j - 1, 0) * (nx + 1) + i]
                n.append(a.cross(b).normalized() if a.cross(b).length > 1e-9 else V(0, 0, 1))
        p.mesh([v - m * t for v, m in zip(vs, n)], [f_[::-1] for f_ in fs], mat, uv, wear)


def mug_(p, x, y, z, mat, r=.036, h=.085, spin=0):
    p.lathe([(r * .92, 0), (r, .006), (r, h), (r * .92, h), (r * .88, .012), (0, .012)], mat, (x, y, z), seg=12, worn=(2,), wear=None)
    p.lathe([(r * .88, h * .72), (0, h * .72)], RUST, (x, y, z), seg=10)
    c, s = math.cos(spin), math.sin(spin)
    handle(p, (x + c * r, y + s * r, z + h * .22), (x + c * r, y + s * r, z + h * .82), (c * .026, s * .026, 0), .0045, mat)


@prop(ao=.4, budget=600)
def mug(a):
    """Blue enamel mug, tea gone cold."""
    p = a.part()
    mug_(p, 0, 0, 0, home("enamel_blue"), spin=.6)


@prop(origin="floor centre, long side along Z, head at -Z", ao=.7, budget=3000, yaw=60)
def vance_cot(a):
    """Folding camp cot, 0.75 x 1.95 m, made up with a plaid blanket and a book left face down."""
    p = a.part()
    for s in (-1, 1):
        p.tube([(s * .34, -.96, .38), (s * .34, .96, .38)], .018, OAK, 7, wear=.3)
        for y in (-.72, 0, .72):
            p.tube([(s * .34, y - .13, .37), (-s * .3, y + .13, .012)], .015, OAK, 6, wear=.3)
    for y in (-.72, 0, .72):
        p.cyl((0, y, .19), .018, .05, BRASS, (0, 1, 0), 8, .004)
    dip = lambda x: -.055 * (1 - (x / .34) ** 2)
    sheet(p, lambda s, r: ((s - .5) * .7, (r - .5) * 1.9, .40 + dip((s - .5) * .68)), 6, 6, home("canvas"), .7, 1.9)

    def blanket(s, r):
        x, y = (s - .5) * .98, -.92 + r * 1.36
        over = max(0, abs(x) - .355)
        z = .425 + dip(max(-.34, min(.34, x))) - over * 1.0 + .012 * noise.noise(V(x * 5, y * 4, 1)) + .018 * max(0, 1 - abs(r - .97) / .06)
        return (math.copysign(min(abs(x), .365 + over * .25), x) + .01 * math.sin(y * 9) * (over > 0), y, z)
    sheet(p, blanket, 12, 12, home("plaid"), .98, 1.36, t=.012)
    sheet(p, lambda s, r: ((s - .5) * .72, .40 + r * .16, .442 + dip((s - .5) * .68) + .02 * math.sin(math.pi * r)), 6, 3, home("linen"), .7, .16)
    p.blob((0, .74, .43), .2, home("stripe"), 2, .1, 2, (1.35, .8, .38), 3)
    with p.at((.12, -.1, .418), rot(4, 0, 24)):
        for s in (-1, 1):
            p.box((s * .058, 0, .016), (.115, .165, .012), home("leather"), .003, rot(0, s * 14, 0))
    p.col((-.37, -.98, 0), (.37, .98, .44))


@prop(ao=.6, budget=4000, sockets="node `glow` is the fire behind the door; marker `light`; marker `steam` over the kettle spout")
def vance_stove(a):
    """Pot-bellied enamel stove, 0.5 m wide, with its flue, a kettle on top and a glow behind the mica. The warmest thing in the cave."""
    p = a.part()
    E, K = home("enamel_cream"), home("enamel_blue")
    for i in range(3):
        t = math.tau * i / 3 + .52
        p.tube([(math.cos(t) * .15, math.sin(t) * .15, .16), (math.cos(t) * .22, math.sin(t) * .22, .07), (math.cos(t) * .24, math.sin(t) * .24, 0)], .02, RUB, 6)
    p.lathe([(.0, .13), (.17, .14), (.2, .17), (.215, .30), (.235, .42), (.215, .56), (.18, .66)], E, seg=18, worn=(1,))
    for z, r in ((.16, .212), (.66, .2)):
        p.lathe([(r, z - .014), (r + .014, z), (r, z + .014)], BRASS, seg=18)
    p.lathe([(.2, .67), (.215, .685), (.205, .70), (0, .705)], RUB, seg=18, worn=(1,))
    # door
    with p.at((0, .218, .40), rot(4, 0, 0)):
        p.box((0, .006, 0), (.2, .03, .17), K, .014)
        for x in (-.05, 0, .05):
            p.box((x, .024, .0), (.008, .008, .11), BRASS, .002)
        p.tube([(-.105, .02, -.05), (-.105, .02, .05)], .008, BRASS, 6), p.lathe([(.0, .02), (.011, .015), (.006, .0)], BRASS, (.085, .02, 0), (0, 1, 0), 8)
    q = a.part("glow", (0, .24, .4))
    with q.at((0, .218, .40), rot(4, 0, 0)):
        q.box((0, .018, 0), (.145, .01, .11), WARM, 0, skip="yxXzZ")
    p.tube(fillet([(0, -.09, .69), (0, -.09, 1.75), (0, -.45, 1.95)], .12, 4), .05, RUB, 10)
    for z in (1.0, 1.5):
        p.lathe([(.056, 0), (.056, .025)], BRASS, (0, -.09, z), seg=10)
    # kettle
    with p.at((.03, .045, .705), rot(0, 0, 150)):
        p.lathe([(.085, 0), (.1, .012), (.098, .05), (.07, .1), (.045, .115), (.04, .118), (.02, .13), (0, .132)], K, seg=16, worn=(0,))
        p.lathe([(.012, 0), (.007, .008), (.012, .02), (0, .028)], RUB, (0, 0, .13), seg=8)
        p.tube([(.085, 0, .035), (.125, 0, .06), (.15, 0, .115)], .016, K, 7, radii=[1.3, .9, .6], wear=.3)
        p.tube(fillet([(-.06, 0, .1), (-.07, 0, .21), (.05, 0, .21), (.05, 0, .11)], .05, 4), .006, BRASS, 6)
    p.box((0, 0, .008), (.7, .62, .016), home("clay"), .006)
    p.col((-.25, -.25, 0), (.25, .26, .72)), p.col((-.06, -.15, .7), (.06, -.03, 1.8))
    a.marker("light", (0, .5, .5)), a.marker("steam", (-.1, .12, .84))


def lamp_oil(p, q, c, s=1.0):
    """Brass oil lamp with a green shade."""
    with p.at(c):
        p.lathe([(.07 * s, 0), (.075 * s, .008), (.05 * s, .02), (.018 * s, .035), (.018 * s, .06), (.055 * s, .09), (.06 * s, .115), (.04 * s, .135), (.022 * s, .14), (.022 * s, .16)], BRASS, seg=14, worn=(0,))
        p.lathe([(.024 * s, .16), (.034 * s, .2), (.02 * s, .26), (.018 * s, .33)], GLASS, seg=10)
        p.lathe([(.12 * s, .225), (.05 * s, .30), (.046 * s, .30), (.115 * s, .224)], home("felt"), seg=14, worn=(1,))
        p.lathe([(0, .13), (.012, .132), (.012, .14)], BRASS, (.075 * s, 0, -.02), (1, 0, 0), 8)
    with q.at(c):
        q.lathe([(.007 * s, .165), (.013 * s, .19), (.004 * s, .225), (0, .23)], WARM, seg=6)


@prop(ao=.6, budget=4000, sockets="node `lamp` is the flame; marker `light`; marker `item` for a recording")
def vance_desk(a):
    """Folding field desk, 1.1 x 0.6 m, lamp-lit: notes on Pump Four, a tune, a pot of pencils."""
    p = a.part()
    q = a.part("lamp", (-.38, -.12, .95))
    for s in (-1, 1):
        for d in (-1, 1):
            p.tube([(s * .48, d * .24, .72), (s * .48, -d * .24, .01)], .016, OAK, 6, wear=.3)
        p.box((s * .48, 0, .705), (.05, .56, .03), OAK, .006, grain=1), p.cyl((s * .48, 0, .365), .014, .05, BRASS, (1, 0, 0), 8, .003)
    p.tube([(-.48, 0, .365), (.48, 0, .365)], .01, OAK, 6)
    for x in (-.275, .275):
        p.box((x, 0, .735), (.545, .6, .03), OAK, .006, grain=0)
    p.box((0, 0, .7515), (.94, .5, .003), home("felt"), 0, skip="z")
    lamp_oil(p, q, (-.38, -.12, .752))
    with p.at((0, 0, .754)):
        for x, y, w, h, b, r in ((.02, .02, .2, .29, NOTES, 176), (.24, -.04, .2, .29, SCORE, 192), (-.14, -.12, .2, .28, PLANTS[2], 168), (.40, .13, .12, .078, CARDS[0], 160), (-.33, .16, .34, .06, LIST, 184)):
            paper(p, x, y, w, h, b, r, .001 + .001 * abs(x))
        p.tube([(.12, .1, .006), (.27, .14, .006)], .0035, HAZ, 6)
        p.lathe([(.034, 0), (.036, .09), (.032, .09), (.03, .01), (0, .01)], home("enamel_red"), (.42, -.18, 0), seg=10, worn=(1,))
        for i in range(5):
            t = i * 1.3
            p.tube([(.42 + .012 * math.cos(t), -.18 + .012 * math.sin(t), .012), (.42 + .034 * math.cos(t), -.18 + .034 * math.sin(t), .15 + .01 * (i % 3))], .0035, (HAZ, PRED, OAK, TEAL, HAZ)[i], 5)
        mug_(p, .26, .2, 0, home("enamel_blue"), spin=2.2)
    a.marker("light", (-.38, -.1, 1.1)), a.marker("item", (.12, .16, .77))
    p.col((-.55, -.3, 0), (.55, .3, .755))


@prop(ao=.3, budget=2500)
def microscope(a):
    """Brass and black field microscope, 0.34 m."""
    p = a.part()
    p.prism([(-.07, -.09), (.07, -.09), (.055, .1), (.02, .12), (.02, .02), (-.02, .02), (-.02, .12), (-.055, .1)], .025, RUB, .005, c=(0, 0, .0125))
    p.box((0, -.055, .09), (.035, .035, .14), RUB, .008)
    p.tube(fillet([(0, -.06, .14), (0, -.075, .2), (0, -.05, .27), (0, .0, .29)], .05, 4), .016, RUB, 8, wear=.4)
    p.box((0, .025, .115), (.1, .1, .01), RUB, .003), p.box((0, .03, .1215), (.026, .076, .0015), GLASS, 0)
    with p.at((0, .012, .27), rot(-14, 0, 0)):
        p.cyl((0, 0, .02), .017, .13, BRASS, seg=14, bevel=.003), p.cyl((0, 0, .095), .013, .04, RUB, seg=12, bevel=.003), p.cyl((0, 0, -.05), .024, .016, BRASS, seg=14, bevel=.004)
        for t, L in ((0, .05), (1.7, .036), (-1.7, .036)):
            with p.at((0, 0, -.058), rot(0, math.degrees(t) * .35, 0)):
                p.lathe([(.009, 0), (.009, -L * .6), (.005, -L)], BRASS, (0, .004, 0), seg=8, cap1=True)
    for s in (-1, 1):
        p.cyl((s * .032, -.058, .16), .019, .014, BRASS, (1, 0, 0), 14, .003), p.cyl((s * .03, -.058, .12), .012, .012, BRASS, (1, 0, 0), 10, .003)
    p.lathe([(.026, 0), (.026, .004), (0, .006)], "mat_steel_bare", (0, .03, .06), (0, .5, 1), 12, wear=.4)
    p.col((-.07, -.09, 0), (.07, .12, .34))


def jar(p, q, c, r, h, kind, lab=0, lid=BRASS, seg=12):
    """kind: glow (coiled thread), shell, plant, wisp or empty."""
    x, y, z = c
    p.lathe([(r * .9, 0), (r, .008), (r, h * .78), (r * .72, h * .88), (r * .72, h * .93)], GLASS, c, seg=seg)
    p.lathe([(r * .8, h * .9), (r * .8, h), (r * .7, h * 1.02), (0, h * 1.02)], lid, c, seg=seg, worn=(1,))
    p.lathe([(0, .004), (r * .93, .005)], GLASS, c, seg=seg)
    n = 4
    vs, uv = [], []
    b = (4 + lab % 2 * 128, 744 + lab // 2 * 70, 124 + lab % 2 * 128, 804 + lab // 2 * 70)
    u0, v0, u1, v1 = px(*b)
    for j in (0, 1):
        for i in range(n + 1):
            t = math.radians(90 + 38 - 76 * i / n)
            vs.append((x + math.cos(t) * r * 1.012, y + math.sin(t) * r * 1.012, z + h * (.10 + .24 * j))), uv.append((u1 - (u1 - u0) * i / n, v0 + (v1 - v0) * j))
    p.mesh(vs, [(i + 1, i, i + n + 1, i + n + 2) for i in range(n)], PAPERS, uv)
    if kind == "glow":
        g = [(x + math.cos(t * 2.4) * r * (.55 - .02 * t), y + math.sin(t * 2.4) * r * (.55 - .02 * t), z + h * (.08 + .05 * t)) for t in [k * .55 for k in range(24)]]
        q.tube(g, r * .10, GLOW, 5, wear=0)
    elif kind == "shell":
        shell(p, (x, y, z + h * .45), r * .8, rot(70, 0, 30))
    elif kind == "plant":
        for i in range(5):
            t = i * 1.26
            leaf(p, (x, y, z + .01), t, h * .62, r * .42, home("leaf"), 1.25)
    elif kind == "wisp":
        q.blob((x, y, z + h * .42), r * .5, GLOW, 1, .4, 2, (.8, .8, 1.5), lab, wear=0)


def shell(p, c, r, m=None, mat=BONE, turns=2.2, n=22, seg=7):
    """Coiled shell."""
    with p.at(c, m):
        pts, rad = [], []
        for i in range(n + 1):
            t = i / n
            k = r * .72 * math.exp(-1.5 * (1 - t) * turns / 2)
            a_ = math.tau * turns * t
            pts.append((math.cos(a_) * k, math.sin(a_) * k, r * .5 * (1 - t))), rad.append(k / r / .72)
        p.tube(pts, r * .42, mat, seg, radii=rad, wear=.2)


def leaf(p, c, ang, L, w, mat, up=.9, droop=.8):
    """One curved blade with a midrib, both sides."""
    x, y, z = c
    ca, sa = math.cos(ang), math.sin(ang)
    vs, uv = [], []
    for i in range(5):
        t = i / 4
        out, h, k = L * (t * .75), L * (up * t - droop * t * t), w * math.sin(math.pi * min(1, .12 + t * .88)) * .5
        for s, d in ((-1, .18), (0, 0), (1, .18)):
            vs.append((x + ca * out - sa * s * k, y + sa * out + ca * s * k, z + h + k * d)), uv.append((s * .11, t * .22))
    fs = []
    for i in range(4):
        for j in range(2):
            q = i * 3 + j
            fs.append((q, q + 3, q + 4, q + 1))
    p.mesh(vs, fs, mat, uv, 0), p.mesh([(a_, b, d - .0015) for a_, b, d in vs], [f[::-1] for f in fs], mat, uv, 0)


@prop(ao=.25, budget=700, sockets="")
def jar_specimen(a):
    """Specimen jar with a coiled shell."""
    p = a.part()
    jar(p, p, (0, 0, 0), .05, .15, "shell", 4)


@prop(ao=.25, budget=900, sockets="node `glow`; marker `light`")
def jar_glow(a):
    """Specimen jar with a live glowing thread. Use one instead of a lamp."""
    p = a.part()
    q = a.part("glow")
    jar(p, q, (0, 0, 0), .06, .18, "glow", 2)
    a.marker("light", (0, 0, .1))


@prop(origin="centre of the back, on the wall, at the shelf board", ao=.4, budget=4000, sockets="node `glow`; marker `light`")
def jars_shelf(a):
    """Plank shelf on rope with seven jars, three of them alight. 1.1 m wide."""
    p = a.part()
    q = a.part("glow")
    p.box((0, .11, -.012), (1.1, .2, .024), OAK, .006, grain=0, tess=(.4, 0, 0))
    for s in (-1, 1):
        p.tube([(s * .5, .02, .5), (s * .5, .2, -.02), (s * .5, .2, -.05)], .007, home("rope"), 5, wear=0), p.tube([(s * .5, .02, .5), (s * .5, .02, -.04)], .007, home("rope"), 5, wear=0)
    p.tube([(-.5, .02, .5), (.5, .02, .5)], .012, BRASS, 6)
    for x, y, r, h, k, l in ((-.42, .11, .05, .16, "glow", 0), (-.29, .1, .045, .13, "shell", 1), (-.17, .12, .055, .19, "plant", 4), (-.02, .1, .05, .14, "wisp", 3), (.12, .11, .042, .12, "empty", 7), (.24, .1, .055, .2, "glow", 2), (.39, .11, .05, .15, "shell", 5)):
        jar(p, q, (x, y, 0), r, h, k, l, BRASS if l % 2 else home("enamel_red"), seg=10)
    a.marker("light", (0, .25, .15))


@prop(origin="centre of the back, on the wall", ao=.2, budget=900)
def pressed_plants(a):
    """Three pressed plants on a cork board, 0.95 x 0.55 m, labelled by hand."""
    p = a.part()
    p.box((0, .008, 0), (.95, .016, .55), home("board"), .003)
    for z in (-.275, .275):
        p.box((0, .012, z), (.98, .024, .025), OAK, .005, grain=0)
    for x in (-.48, .48):
        p.box((x, .012, 0), (.025, .024, .57), OAK, .005)
    with panel(p, (0, .017, 0)):
        for i, (x, r) in enumerate(((-.3, 3), (0, -2), (.3, 1.5))):
            paper(p, x, .01 * (i - 1), .29, .385, PLANTS[i], r, .002), button(p, x, .19 + .01 * (i - 1), .006, PRED, .01)


@prop(ao=.5, budget=4000, sockets="node `lamp` is the lit strip; marker `light`")
def plant_pots(a):
    """A tray of seedlings and grown plants under a lamp on a bent pipe, 1.2 m wide. She kept them going; somebody still does."""
    p = a.part()
    q = a.part("lamp", (0, 0, .95))
    p.box((0, 0, .3), (1.2, .38, .02), TIMBER, .006, grain=0)
    for s in (-1, 1):
        p.box((0, s * .185, .33), (1.2, .014, .06), TIMBER, .004, grain=0), p.box((s * .45, 0, .145), (.34, .32, .29), TIMBER, .01, grain=0)
        p.box((s * .45, .162, .145), (.36, .012, .1), TIMBER, .004, grain=0)
        p.tube(fillet([(s * .56, -.15, .3), (s * .56, -.15, 1.02), (s * .56, 0, 1.02)], .06, 3), .01, BRASS, 6)
    p.prism([(-.09, 0), (-.05, .05), (.05, .05), (.09, 0), (.08, 0), (.045, .042), (-.045, .042), (-.08, 0)], 1.16, home("enamel_cream"), .003, "yz", (0, 0, .97))
    q.cyl((0, 0, .985), .014, 1.0, WARM, (1, 0, 0), 8, .003)
    g = p.rng
    for i, (x, r, h) in enumerate(((-.46, .075, .13), (-.27, .055, .1), (-.08, .085, .15), (.13, .06, .11), (.3, .05, .09), (.47, .08, .14))):
        y = .02 * (-1) ** i
        m = (home("clay"), home("enamel_blue"), home("clay"), home("clay"), home("enamel_red"), home("clay"))[i]
        p.lathe([(r * .7, 0), (r * .95, h * .8), (r * 1.08, h * .8), (r * 1.08, h), (r * .92, h), (r * .88, h * .86)], m, (x, y, .311), seg=11, worn=(2,))
        p.lathe([(r * .9, h * .86), (0, h * .92)], home("soil"), (x, y, .311), seg=9, wear=0)
        n, L, w, up = ((7, .3, .085, 1.35), (9, .13, .03, 1.5), (10, .36, .075, 1.6), (6, .2, .1, 1.1), (8, .14, .035, 1.7), (8, .26, .06, 1.2))[i]
        for k in range(n):
            leaf(p, (x, y, .311 + h * .9), k * 2.4 + i, L * g.uniform(.7, 1.1), w, home("leaf" if (i + k) % 3 else "leaf_pale"), up * g.uniform(.85, 1.1))
    a.marker("light", (0, .05, .9))
    p.col((-.62, -.2, 0), (.62, .2, .45))


@prop(ao=.2, budget=700)
def sketchbook(a):
    """Her sketchbook, open: one of the pale ones, asleep."""
    p = a.part()
    p.box((0, 0, .004), (.42, .3, .008), home("leather"), .002)
    n = 8
    vs, uv = [], []
    u0, v0, u1, v1 = px(*SKETCH)
    for j in (0, 1):
        for i in range(n + 1):
            s = i / n
            z = .010 + .016 * abs(math.sin(math.tau * s)) ** .7
            vs.append((-(s - .5) * .4, (j - .5) * .284, z)), uv.append((u0 + (u1 - u0) * s, v1 + (v0 - v1) * j))
    p.mesh(vs, [(i, i + 1, i + n + 2, i + n + 1) for i in range(n)], PAPERS, uv)
    for s in (-1, 1):
        p.box((s * .1, 0, .011), (.19, .28, .012), home("paper"), .003, skip="z")
    p.tube([(.03, -.1, .034), (.13, .02, .032)], .0035, HAZ, 6)


@prop(origin="centre of the top edge, back at z = 0; hangs 1.2 m", ao=.3, budget=900)
def drift_chart(a):
    """Her chart of drift, 1.8 x 1.2 m, painted canvas on a pole: a track along the coast with a small moon at every night's rest."""
    p = a.part()
    p.tube([(-.96, .03, .0), (.96, .03, .0)], .014, OAK, 7), p.tube([(-.92, .03, -1.2), (.92, .03, -1.2)], .012, OAK, 7)
    nx, ny = 12, 8
    vs, uv, fs = [], [], []
    for j in range(ny + 1):
        for i in range(nx + 1):
            s, r = i / nx, j / ny
            vs.append((.9 - 1.8 * s, .035 + .014 * math.sin(s * 9 + r * 2) * math.sin(math.pi * r), -.004 - 1.19 * r)), uv.append((s, 1 - r))
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            fs += [(q, q + nx + 1, q + nx + 2, q + 1)]
    p.mesh(vs, fs, CHART, uv), p.mesh([(x, y - .003, z) for x, y, z in vs], [f[::-1] for f in fs], home("canvas"), [(u * .9, v * .6) for u, v in uv])
    for s in (-1, 1):
        p.tube([(s * .7, .03, .012), (0, .012, .2)], .004, home("rope"), 4, wear=0)
    p.lathe([(.012, 0), (.006, .012), (.006, .03)], BRASS, (0, 0, .2), (0, 1, 0), 8, cap1=True)


def fork(p, L=.17, r=.0045, w=.013, mat="mat_steel_bare"):
    """Tuning fork, foot at the origin, tines up."""
    p.lathe([(r * 1.3, 0), (r, .006), (r, L * .3)], mat, seg=8, cap0=True, wear=.3)
    p.tube(fillet([(-w, 0, L), (-w, 0, L * .3), (w, 0, L * .3), (w, 0, L)], w * .98, 4), r, mat, 4, wear=.5)
    p.blob((0, 0, L * .285), r * 1.7, mat, 1, wear=.4)


@prop(ao=.2, budget=3000)
def fork_box(a):
    """Case of eight tuning forks in green felt, 0.42 x 0.26 m. One place is empty."""
    p = a.part()
    p.box((0, 0, .025), (.42, .26, .05), OAK, .006, skip="Z", grain=0), p.box((0, 0, .046), (.40, .24, .006), home("felt"), 0, skip="z")
    for x, y, w, d in ((0, .126, .42, .008), (0, -.126, .42, .008), (.206, 0, .008, .26), (-.206, 0, .008, .26)):
        p.box((x, y, .05), (w, d, .014), OAK, .002)
    with p.at((0, -.13, .057), rot(102, 0, 0)), p.at((0, 0, 0), rot(0, 180, 0)):
        p.box((0, .13, 0), (.42, .26, .02), OAK, .005, grain=0), p.box((0, .13, .0105), (.40, .24, .002), home("felt"), 0, skip="z")
        paper(p, 0, .13, .24, .043, LIST, 0, .0122)
    for i in range(8):
        x, L = -.17 + i * .0485, .19 - i * .012
        if i == 5:
            p.box((x, -.005, .0495), (.028, L, .001), RUB, 0, skip="z")
            continue
        with p.at((x, -.1, .054), rot(-90, 0, 0)):
            fork(p, L, .0035, .010)
    for x in (-.13, .13):
        p.box((x, .133, .045), (.03, .006, .025), BRASS, .002)
    p.col((-.21, -.13, 0), (.21, .13, .06))


@prop(ao=.2, budget=2000, sockets="node `fork` lifts off; marker `item`")
def fork_hero(a):
    """The fork: large, blued steel worn bright by one thumb, standing on its resonator box. This is what she leaves you."""
    p = a.part()
    # resonator: open-ended box
    for x, z, w, h in ((0, .006, .12, .012), (0, .094, .12, .012), (-.054, .05, .012, .088), (.054, .05, .012, .088)):
        p.box((x, 0, z), (w, .2, h), OAK, .003, grain=1)
    p.box((0, -.09, .05), (.1, .01, .08), OAK, 0)
    p.lathe([(.016, .1), (.018, .106), (.012, .112), (.011, .118)], BRASS, seg=12, cap1=True)
    for x in (-.05, .05):
        for y in (-.085, .085):
            p.lathe([(.008, 0), (.007, -.008)], home("felt"), (x, y, 0), seg=6)
    p.box((0, .1005, .015), (.05, .002, .012), BRASS, 0)
    q = a.part("fork", (0, 0, .112))
    with q.at((0, 0, .112)):
        q.lathe([(.007, 0), (.0085, .01), (.0065, .02), (.0065, .085)], STEEL, seg=12, cap0=True, worn=(1,))
        q.tube(fillet([(-.021, 0, .30), (-.021, 0, .085), (.021, 0, .085), (.021, 0, .30)], .0205, 6), .0078, STEEL, 4, wear=.6)
        q.blob((0, 0, .08), .013, STEEL, 1, wear=.5), q.lathe([(.009, .05), (.011, .055), (.009, .06)], BRASS, seg=12)
        for i in range(3):
            q.box((0, -.0068, .032 + i * .005), (.006, .001, .0015), RUB, 0)
    a.marker("item", (0, 0, .25))
    p.col((-.06, -.1, 0), (.06, .1, .11))


@prop(ao=.3, budget=3000, sockets="nodes `reel_l`, `reel_r` spin about Y; node `lamp` is the record light")
def tape_recorder(a):
    """Portable reel-to-reel recorder in a leather case, microphone on its lead. Runs a recording."""
    p = a.part()
    p.box((0, 0, .06), (.38, .3, .11), home("leather"), .012), p.box((0, 0, .117), (.355, .275, .012), CREAM, .004)
    for x in (-.195, .195):
        handle(p, (x, -.05, .08), (x, .05, .08), (math.copysign(.02, x), 0, 0), .006, BRASS)
    with p.at((0, 0, .123)):
        p.box((0, .035, .008), (.05, .03, .016), GREY, .004), meter_top(p, .13, .1), p.box((0, .095, .006), (.2, .028, .012), GREY, .003)
        for i in range(5):
            p.box((-.08 + i * .036, .098, .016), (.028, .018, .012), PRED if i == 4 else CREAM, .003)
        p.tube([(-.088, .022, .012), (-.03, .046, .012), (.03, .046, .012), (.088, .022, .012)], .0022, RUST, 4)
        for x in (-.15, .15):
            p.lathe([(.013, 0), (.012, .014)], RUB, (x, .1, 0), seg=10, cap1=True)
    for k, x in (("reel_l", -.09), ("reel_r", .09)):
        q = a.part(k, (x, -.05, .135))
        with q.at((x, -.05, .131)):
            q.lathe([(0, .0), (.078, 0), (.08, .001), (.078, .002)], GLASS, seg=20)
            q.lathe([(.022, .0), (.05 if x < 0 else .036, .0), (.05 if x < 0 else .036, .008), (.022, .008)], RUST, seg=16)
            q.lathe([(.024, 0), (.024, .013), (.018, .015), (0, .013)], CREAM, seg=12, worn=(1,))
            for i in range(3):
                with q.at((0, 0, .012), rot(0, 0, i * 120)):
                    q.box((.045, 0, 0), (.06, .008, .003), STEEL, .001)
            q.lathe([(.074, .010), (.08, .0105), (.08, .012), (.074, .012)], STEEL, seg=20)
    l = a.part("lamp", (.165, .06, .125))
    l.lathe([(.006, 0), (.005, .006), (0, .008)], RED, (.165, .06, .123), seg=8)
    path = fillet([(.17, .15, .05), (.2, .2, .008), (.1, .26, .006), (-.06, .23, .006), (-.1, .3, .012)], .05, 3)
    p.tube(path, .004, RUB, 5, wear=0), p.cyl((-.115, .33, .018), .014, .08, STEEL, (-.4, .9, 0), 10, .004), p.blob((-.135, .372, .02), .019, GREY, 1)
    p.col((-.19, -.15, 0), (.19, .15, .14))


def meter_top(p, x, y):
    p.box((x, y - .05, .004), (.07, .05, .008), GREY, .002)
    card(p, x, y - .05, .062, .04, px(4, 260, 252, 380), z=.0085)


@prop(ao=.1, budget=300)
def flashcards(a):
    """Word cards for an echo, dealt on a table: HELLO, PLEASE, and blanks she had not got to."""
    p = a.part()
    for i, (x, y, r, k) in enumerate(((-.2, .03, 172, 0), (.02, .0, 186, 1), (.22, .05, 200, 2), (.27, .0, 176, 3), (.25, -.03, 188, 2))):
        p.box((x, y, .001 + i * .0022), (.202, .127, .0018), home("paper"), 0, rot(0, 0, r), skip="z")
        paper(p, x, y, .2, .125, CARDS[k], r, .0022 + i * .0022)


@prop(origin="centre of the string, on the wall; 1.7 m between its nails", ao=.1, budget=700)
def flashcards_line(a):
    """The same cards pegged along a string: HELLO, PLEASE, blank, blank."""
    p = a.part()
    f = lambda x: -.09 * (1 - (x / .85) ** 2)
    p.tube([(x, .03, f(x)) for x in [-.85 + .17 * i for i in range(11)]], .003, home("rope"), 4, wear=0)
    for i, x in enumerate((.6, .2, -.2, -.6)):
        with p.at((x, .034, f(x) - .075), rot(0, 0, 0)), panel(p, (0, 0, 0)):
            with p.at((0, 0, 0), rot(4 * (-1) ** i, 0, (2, -3, 1.5, -2)[i])):
                paper(p, 0, 0, .24, .15, CARDS[i], 0, 0, True)
                p.box((0, .075, 0), (.012, .045, .014), OAK, .002)


@prop(ao=.15, budget=400)
def photo_frame(a):
    """Two people and a boat on a beach, in a small brass frame."""
    p = a.part()
    with p.at((0, 0, .075), rot(14, 0, 0)):
        for x, z, w, h in ((0, .062, .19, .014), (0, -.062, .19, .014), (.088, 0, .014, .13), (-.088, 0, .014, .13)):
            p.box((x, 0, z), (w, .014, h), BRASS, .004)
        p.box((0, -.005, 0), (.17, .006, .12), home("board"), 0)
        with panel(p, (0, .001, 0)):
            paper(p, 0, 0, .164, .118, PHOTO, 0, .0)
    p.box((0, -.05, .05), (.03, .004, .12), home("board"), 0, rot(-28, 0, 0))


@prop(origin="left end; runs 4 m along +X, sags 0.45 m. Chain them end to end", ao=.1, budget=2000, sockets="node `bulbs`; every bulb is one mesh. One light near the middle is enough")
def string_lights(a):
    """A festoon of twelve warm bulbs. Someone wanted this cave to look like a harbour at Christmas."""
    p = a.part()
    q = a.part("bulbs")
    f = lambda x: -.45 * (1 - ((x - 2) / 2) ** 2)
    p.tube([(x, 0, f(x)) for x in [.25 * i for i in range(17)]], .006, RUB, 5, wear=0)
    for i in range(12):
        x = .17 + i * .333
        z = f(x)
        with p.at((x, 0, z)):
            p.lathe([(.012, .004), (.014, -.012), (.013, -.045)], RUB, seg=7, cap0=False)
        with q.at((x, 0, z - .045)):
            q.lathe([(.012, 0), (.026, -.022), (.029, -.04), (.02, -.062), (0, -.07)][::-1], WARM, seg=8)


@prop(origin="centre of the line, between its 3 m apart ends", ao=.4, budget=3500)
def washing_line(a):
    """Washing, long dry: a striped shirt, a jumper, odd socks and a towel on 3 m of rope."""
    p = a.part()
    f = lambda x: -.10 * (1 - (x / 1.5) ** 2)
    p.tube([(-1.5 + .25 * i, 0, f(-1.5 + .25 * i)) for i in range(13)], .005, home("rope"), 5, wear=0)

    def garment(x0, outline, mat, seed, scale=1.0):
        """outline: rows of (half width, drop)."""
        ny = len(outline) - 1

        def g(s, r):
            k = min(int(r * ny), ny - 1)
            u = r * ny - k
            w = outline[k][0] * (1 - u) + outline[k + 1][0] * u
            d = outline[k][1] * (1 - u) + outline[k + 1][1] * u
            x = (s - .5) * 2 * w
            return (x0 + x * scale, .03 * math.sin(x * 16 + seed) * r + .02 * math.sin(d * 7 + seed), f(x0 + x) - d * scale)
        sheet(p, g, 10, ny, mat, outline[0][0] * 2, outline[-1][1], t=.02)
    garment(-1.02, [(.26, -.006), (.27, .12), (.26, .3), (.27, .5), (.28, .7)], home("linen"), 1)
    body = [(.2, -.006), (.23, .1), (.225, .25), (.23, .42), (.24, .6)]
    for x0, m, seed in ((-.32, home("stripe"), 2), (.5, home("knit_rust"), 5)):
        garment(x0, body, m, seed)
        for s in (-1, 1):  # sleeves
            pts = [(x0 + s * .2, .0, f(x0) - .05), (x0 + s * .29, .02, f(x0) - .22), (x0 + s * (.31), .015, f(x0) - .5)]
            p.tube(pts, .055, m, 7, radii=[1.25, 1, .8], squash=.45, wear=0)
    for i, (x, m) in enumerate(((1.02, "knit_cream"), (1.16, "wool_blue"), (1.32, "knit_rust"))):
        p.tube(fillet([(x, 0, f(x) + .005), (x, .01, f(x) - .2), (x + .07, .02, f(x) - .235)], .03, 2), .034, home(m), 7, radii=None, squash=.5, wear=0)
    for x in (-1.24, -.8, -.5, -.14, .32, .68, 1.02, 1.16, 1.32):
        p.box((x, 0, f(x) + .008), (.012, .02, .06), TIMBER, .002)


@prop(origin="top edge, hangs down 4 m; rungs along X", ao=.2, budget=2500, sockets="hang from a ledge; 13 rungs, 0.3 m apart")
def rope_ladder(a):
    """Rope ladder, 4 m, with wooden rungs."""
    p = a.part()
    w = lambda z: .008 * math.sin(z * 2.1)
    for s in (-1, 1):
        p.tube([(s * .19 + w(-.4 * i), 0 + .02 * math.sin(i * 1.1), -.4 * i) for i in range(11)], .013, home("rope"), 5, wear=0)
        p.tube([(s * .19, 0, 0), (s * .19, -.12, .03), (s * .1, -.35, .012)], .013, home("rope"), 5, wear=0)
    for i in range(13):
        z = -.25 - i * .3
        p.cyl((w(z), .02 * math.sin(-z * 2.75), z), .019, .5, TIMBER, (1, 0, .02 * (-1) ** i), 7, .005)
        for s in (-1, 1):
            p.lathe([(.024, -.022), (.026, 0), (.024, .022)], home("rope"), (s * .19 + w(z), .02 * math.sin(-z * 2.75), z), seg=6, wear=0)
    p.col((-.25, -.04, -4), (.25, .04, 0))


@prop(ao=.7, budget=4000, yaw=50, origin="keel under the middle; bow at -Z. Draws 0.18 m: put the water at y = 0.18", sockets="node `lamp`; marker `light`; node `oars` can be hidden")
def vance_boat(a):
    """Her clinker dinghy, 3.3 x 1.3 m, with oars shipped, a lantern at the bow and a folded blanket on the stern seat."""
    p = a.part()
    n, k = 14, 5

    def hull(t, s):  # t along, bow +1; s 0 keel to 1 gunwale
        f = max(0, 1 - abs(t) ** (2.6 if t > 0 else 4.5) * (1 if t > 0 else .52))
        w = .64 * f ** .62
        sheer = .46 + .16 * max(0, t) ** 2 + .07 * max(0, -t) ** 2
        y = t * (1.62 + (.12 * s if t > 0 else .03 * s))
        return V(w * math.sin(s * math.pi / 2) ** .72, y, .02 + .10 * abs(t) ** 4 * (1 - s) + (sheer - .02) * (1 - math.cos(s * math.pi / 2)) ** .86)
    ts = [-1 + 2 * i / n for i in range(n + 1)]
    for sx in (-1, 1):
        for j in range(k):  # each strake overlaps the one below
            s0, s1 = j / k, (j + 1) / k
            for inner in (0, 1):
                off = (.012 if not inner else -.006)
                vs, uv = [], []
                for i, t in enumerate(ts):
                    for s, o in ((s0, off), (s1, off * .1)):
                        v = hull(t, s)
                        d = V(v.x, 0, -.25).normalized() * o if v.x > .01 else V(0, 0, 0)
                        vs.append((sx * (v.x + d.x), v.y, v.z + d.z)), uv.append((s * .3 + j * .11, i / n * 1.6))
                fs = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n)]
                if (sx > 0) == bool(inner):
                    fs = [f[::-1] for f in fs]
                p.mesh(vs, [f[::-1] for f in fs], CREAM if not inner and j < 4 else (TEAL if not inner else TIMBER), uv, .1)
        p.tube([(sx * (hull(t, 1).x + .004), hull(t, 1).y, hull(t, 1).z + .008) for t in ts], .022, TIMBER, 6, wear=.5)
    # transom, keel, stem
    prof = [hull(-1, j / 6) for j in range(7)]
    p.prism([(-v.x, v.z) for v in prof[::-1]] + [(v.x, v.z) for v in prof[1:]], .03, TIMBER, .004, "xz", (0, -1.64, 0))
    p.box((0, -.1, .012), (.05, 2.9, .05), TIMBER, .01, grain=1), p.tube([hull(.86, 0) + V(0, 0, 0), hull(.98, .3), hull(1, 1) + V(0, .02, .05)], .026, TIMBER, 6, wear=.4)
    for t, wd in ((-.72, .3), (-.08, .24), (.52, .22)):  # thwarts
        w = hull(t, .72).x
        p.box((0, t * 1.62, .32), (w * 2, wd, .028), TIMBER, .006, grain=0)
    for i in range(6):
        t = -.7 + i * .26
        pts = [hull(t, s) + V(-.012, 0, .004) for s in (.98, .8, .6, .35, .1)]
        p.tube([V(v.x, v.y, v.z) for v in pts] + [V(-v.x, v.y, v.z) for v in pts[::-1]], .012, TIMBER, 4, caps=False)
    p.box((0, -.1, .085), (.5, 2.0, .014), TIMBER, .003, grain=1)
    p.box((.05, -1.16, .36), (.42, .24, .05), home("plaid"), .018), p.box((.05, -1.16, .4), (.4, .22, .035), home("plaid"), .015)
    p.lathe([(.11, 0), (.12, .015), (.1, .03), (.09, .015), (.1, .0)], home("rope"), (-.1, .95, .1), seg=12, wear=0)
    o = a.part("oars")
    for s in (-1, 1):
        with o.at((s * .3, -.12, .36), rot(1.5, 0, s * 3)):
            o.cyl((0, -.05, 0), .019, 1.9, TIMBER, (0, 1, 0), 7, .004), o.box((0, 1.06, 0), (.12, .5, .016), TIMBER, .006, grain=1)
        p.lathe([(.012, 0), (.012, .05), (.03, .06), (.03, .08)], BRASS, (s * (hull(-.02, 1).x), -.03, hull(-.02, 1).z), seg=8)
    q = a.part("lamp", (0, 1.52, .98))
    p.tube(fillet([(0, 1.6, .55), (0, 1.62, 1.18), (0, 1.52, 1.2), (0, 1.52, 1.12)], .05, 3), .011, BRASS, 6)
    with p.at((0, 1.52, .9)):
        p.lathe([(.055, 0), (.06, .01), (.045, .03)], BRASS, seg=10, cap0=True, worn=(0,)), p.lathe([(.045, .03), (.058, .08), (.045, .15)], GLASS, seg=10), p.lathe([(.055, .15), (.04, .18), (.015, .21), (.0, .215)], BRASS, seg=10, worn=(0,))
    q.lathe([(.01, .035), (.02, .07), (.005, .125), (0, .13)], WARM, (0, 1.52, .9), seg=7)
    a.marker("light", (0, 1.52, 1.0))
    p.hull([(x, y, z) for x, y, z in ((-.3, -1.6, .05), (.3, -1.6, .05), (-.55, -1.6, .5), (.55, -1.6, .5), (-.64, 0, .5), (.64, 0, .5), (0, 1.7, .6), (0, 1.4, .05), (-.35, 0, .03), (.35, 0, .03))])


@prop(ao=.1, budget=300)
def vance_rug(a):
    """Woven rug, 1.6 x 1 m, curled at one corner."""
    p = a.part()
    sheet(p, lambda s, r: ((s - .5) * 1.6, (r - .5) * 1.0, .008 + .006 * abs(noise.noise(V(s * 4, r * 3, 1))) + .1 * max(0, s + r - 1.72) ** 1.2), 12, 8, home("plaid"), 1.6, 1.0, two=False)


# -- the woman herself -------------------------------------------------------------------------------
@prop(origin="floor, on the wall plane (wall at z = 0), under her shoulder", sockets="she faces the viewer's left; palm on the wall at x = 0.33, y = 1.0; marker `palm`; marker `lap`", ao=.35, budget=10000, yaw=22)
def vance_body(a):
    """Dr Vance. She sat down against the wall in her waxed jacket, laid her palm and her cheek on it, and stayed. Five months dry, eyes closed, at peace."""
    p = a.part()
    p.max_angle = 75
    WAX, CORD, KNIT, BOOT, SKIN, HAIR = (home(c) for c in ("wax", "cord*2", "knit_cream*3.4", "leather", "skin", "hair"))
    # clothes, one soft field. She faces +X here, right shoulder to the wall at y = 0. Cloth runs along each limb.
    def limb(mat, a, b, r, up=(0, 1, 0)):
        a, d = V(*a), (V(*b) - V(*a)).normalized()
        s = (V(*up) - d * d.dot(V(*up))).normalized()
        t = d.cross(s)

        def uv(v, n):
            q = v - a
            return abs(math.atan2(q.dot(t), q.dot(s))) * r * .5, q.dot(d) * .5
        return mat, uv
    hip, chest = (-.17, .25, .13), (-.115, .235, .50)
    F = sdf.Field((-.46, -.02, -.02), (.92, .78, .92), .0115)
    legs = [[(-.12, .17, .13), (.30, .16, .44), (.40, .19, .10)], [(-.12, .33, .12), (.33, .44, .25), (.60, .40, .085)]]
    for L in legs:
        F.add(sdf.capsule(L[0], L[1], .088, .062), .02, limb(CORD, L[0], L[1], .075)), F.add(sdf.capsule(L[1], L[2], .062, .048), .004, limb(CORD, L[1], L[2], .075))
    for (x, y, z), (dx, dy, dz) in (((.40, .19, .06), (.17, .02, -.015)), ((.62, .40, .065), (.10, .05, .115))):
        F.add(sdf.capsule((x, y, z + .06), (x, y, z), .056, .05), .008, limb(BOOT, (x, y, z), (x, y, z + .1), .055)), F.add(sdf.capsule((x, y, z - .012), (x + dx, y + dy, z + dz), .046, .038), .02, limb(BOOT, (x, y, z), (x + dx, y + dy, z + dz), .05))
    F.add(sdf.ellipsoid(hip, (.17, .19, .13)), .02, limb(CORD, hip, (.2, .25, .13), .15))
    trunk = limb(WAX, hip, (-.075, .205, .645), .16, (1, 0, 0))
    F.add(sdf.chain([(-.15, .255, .20), chest, (-.075, .205, .645)], [.165, .150, .105]), .012, trunk)
    F.add(sdf.ellipsoid((-.13, .27, .17), (.205, .225, .11)), .03, trunk)  # skirts of the jacket on the floor
    F.add(sdf.capsule((.02, .16, .15), (.13, .13, .10), .085, .05), .03, trunk), F.add(sdf.capsule((.02, .36, .15), (.12, .42, .13), .085, .05), .03, trunk)
    ra = [(-.075, .10, .615), (.20, .115, .60), (.295, .062, .83)]
    la = [(-.10, .375, .60), (-.03, .485, .355), (.17, .375, .275)]
    for A, r in ((ra, (.074, .058, .043)), (la, (.076, .060, .045))):
        F.add(sdf.capsule(A[0], A[1], r[0], r[1]), .025, limb(WAX, A[0], A[1], .07, (0, 0, 1))), F.add(sdf.capsule(A[1], A[2], r[1], r[2]), .006, limb(WAX, A[1], A[2], .07))
    F.add(sdf.capsule(ra[2], (.301, .054, .862), .037, .034), .006, limb(KNIT, ra[2], (.301, .054, .862), .037)), F.add(sdf.capsule(la[2], (.198, .362, .268), .037, .034), .006, limb(KNIT, la[2], (.198, .362, .268), .037))
    for i in range(12):  # collar, turned up
        t = math.tau * i / 12
        u = math.tau * (i + 1) / 12
        q = lambda w: (-.055 + math.cos(w) * .078, .172 + math.sin(w) * .074, .715 + .022 * math.cos(w - math.pi))
        F.add(sdf.capsule(q(t), q(u), .019), .02, trunk)
    F.add(sdf.capsule((-.055, .175, .66), (-.045, .165, .745), .066, .056), .006, limb(KNIT, (-.055, .175, .66), (-.045, .165, .745), .062, (1, 0, 0)))
    # folds: creases ring the bent joints, big soft dents elsewhere
    import numpy as np

    def folds(P):
        out = 0
        for c, ax, s in (((.20, .115, .60), (1, 0, .3), .10), ((-.03, .485, .355), (.4, .4, -.8), .10), ((.0, .25, .22), (.5, 0, 1), .16), ((-.1, .25, .42), (0, .2, 1), .2)):
            d = np.linalg.norm(P - np.array(c, np.float32), axis=-1)
            w = P @ np.array(ax, np.float32)
            out = out + .0075 * np.sin(w * 92 + 5 * np.sin(P[..., 1] * 19)) * np.exp(-(d / s) ** 2)
        return out
    F.warp(folds), F.bumps(.011, 11, 3, 3)
    F.cut(lambda P: P[..., 2] - .004, .0), F.cut(lambda P: P[..., 1] - .012, .0)
    vs, fs, mats = sdf.split(F, *F.mesh(3650, 1))
    for t in dict.fromkeys(mats):
        sdf.put(p, vs, [f for f, k in zip(fs, mats) if k == t], *t)
    # head: built upright facing +X, then leaned on the wall
    H = sdf.Field((-.17, -.12, -.2), (.15, .12, .155), .0052)
    H.add(sdf.ellipsoid((-.012, 0, .035), (.093, .073, .088)), 0, SKIN)
    H.add(sdf.ellipsoid((.035, 0, -.02), (.052, .056, .070)), .03, SKIN)
    H.add(sdf.capsule((.052, 0, -.082), (.062, 0, -.078), .022), .035, SKIN)
    m = Matrix.Translation((-.012, .125, .865)) @ rot(0, 12, -14).to_4x4() @ rot(26, 0, 0).to_4x4()
    nape = tuple(m.inverted() @ V(-.055, .165, .705))
    H.add(sdf.capsule((-.03, 0, -.045), nape, .043, .047), .03, SKIN)
    for s in (-1, 1):
        H.add(sdf.capsule((-.01, s * .058, -.035), (.045, s * .024, -.083), .013), .03, SKIN)  # jaw
        H.add(sdf.capsule((.02, s * .062, -.004), (.066, s * .040, -.012), .011), .022, SKIN)  # cheekbone
        H.add(sdf.capsule((.075, s * .010, .031), (.056, s * .052, .022), .010), .018, SKIN)  # brow
        H.add(sdf.capsule((-.05, s * .040, -.05), (nape[0] + .04, nape[1] + s * .012, nape[2]), .009), .02, SKIN)  # tendon
        H.add(sdf.ellipsoid((-.014, s * .076, -.006), (.017, .009, .028), rot(0, -14, s * 16)), .004, SKIN), H.cut(sdf.ellipsoid((-.010, s * .086, -.004), (.009, .006, .016)), .006)
        H.cut(sdf.ellipsoid((.084, s * .031, .004), (.019, .019, .013)), .016)
        H.cut(sdf.ellipsoid((.058, s * .062, -.044), (.030, .020, .026)), .035)
        H.add(sdf.ellipsoid((.0635, s * .031, .003), (.0165, .0175, .0135)), .004, SKIN)  # closed lid
        H.cut(sdf.capsule((.080, s * .018, -.004), (.070, s * .045, -.005), .0025), .003)
    H.add(sdf.capsule((.080, 0, .018), (.104, 0, -.022), .0065, .0095), .014, SKIN)
    H.add(sdf.ellipsoid((.090, 0, -.026), (.012, .015, .007)), .008, SKIN)
    H.add(sdf.capsule((.080, -.016, -.052), (.080, .016, -.052), .008), .010, SKIN), H.add(sdf.capsule((.078, -.013, -.063), (.078, .013, -.063), .0075), .008, SKIN)
    H.cut(sdf.capsule((.092, -.022, -.0575), (.092, .022, -.0575), .0045), .004)
    hair = sdf.ellipsoid((-.027, 0, .046), (.099, .083, .091))
    line = lambda P: np.maximum.reduce([hair(P), P[..., 0] * .92 - P[..., 2] * .72 - .004 + .010 * np.sin(P[..., 1] * 60), -(P[..., 2] + .052) - P[..., 0] * .3])
    H.add(line, .006, HAIR), H.add(sdf.ellipsoid((-.128, .01, -.002), (.036, .042, .040)), .02, HAIR)
    H.warp(lambda P: np.where(line(P) < .004, .0026 * np.sin(P[..., 1] * 330 + P[..., 2] * 90 + P[..., 0] * 40), 0)), H.bumps(.0022, 45, 5, 1)
    vs, fs, mats = sdf.split(H, *H.mesh(2700, 1))
    w = [m @ V(*v) for v in vs]
    lean = V(0, .003 - min(v.y for v in w), 0)  # her temple touches the wall
    back = m.inverted()

    def strands(v, n):  # combed back from the hairline to the knot
        q = back @ (v - lean) - V(-.10, 0, .0)
        return abs(math.atan2(q.y, q.z)) / math.pi * .9, q.x * 2.2
    vs = [v + lean for v in w]
    for mat in (HAIR, SKIN):
        sel = [f for f, k in zip(fs, mats) if k == mat]
        sdf.put(p, vs, sel, mat, strands if mat == HAIR else None)

    def hand_(mat, curl, spread, mirror):
        """Local: palm in the xz plane facing -Y, fingers up +Z, thumb toward +X."""
        Q = sdf.Field((-.075, -.05, -.09), (.095, .03, .125), .0042)
        Q.add(sdf.block((0, 0, 0), (.036, .0095, .040), .009), 0, SKIN), Q.add(sdf.capsule((0, 0, -.03), (0, .004, -.085), .021, .020), .02, SKIN)
        for i, (x, L) in enumerate(((.029, .070), (.010, .078), (-.010, .072), (-.028, .056))):
            t = math.radians(spread * (1.4 - i))
            a0, pts = 0, [V(x, 0, .034)]
            for j, f in enumerate((.42, .32, .26)):
                a0 += math.radians(curl * (.6, 1.1, .8)[j])
                pts.append(pts[-1] + V(math.sin(t) * math.cos(a0), -math.sin(a0), math.cos(t) * math.cos(a0)) * L * f)
            Q.add(sdf.chain(pts, [.0090, .0082, .0072, .0056]), .007, SKIN)
            for v in pts[1:3]:
                Q.add(sdf.ellipsoid(v, (.0088, .0084, .0088)), .004)
            Q.add(sdf.capsule((x * .9, .008, .03), (x * .4, .007, -.03), .0035), .004)  # tendon on the back
        Q.add(sdf.chain([(.028, -.002, -.026), (.052, -.007, .004), (.066, -.010, .034)], [.0125, .0092, .0062]), .012, SKIN)
        vs, fs = Q.mesh(900, 1)
        q = mat @ (Matrix.Scale(-1, 4, (1, 0, 0)) if mirror else Matrix.Identity(4))
        vs = [q @ V(*v) for v in vs]
        sdf.put(p, vs, [f[::-1] for f in fs] if mirror else fs, SKIN)
    hand_(Matrix.Translation((.318, .0125, .952)) @ rot(-3, 9, 0).to_4x4(), 1.5, 9, False)
    hand_(Matrix.Translation((.275, .335, .262)) @ rot(-84, 0, 0).to_4x4() @ rot(0, 0, 0).to_4x4() @ rot(0, 66, 0).to_4x4(), 24, 3, False)
    # her wedding of small things: a wristwatch on the raised arm, notebook by her knee
    p.lathe([(.034, -.008), (.036, 0), (.034, .008)], home("leather"), (.309, .046, .888), (.1, -.12, 1), 10), p.box((.309, .083, .888), (.028, .010, .028), BRASS, .004)
    with p.at((.30, .62, .0), rot(0, 0, 28)):
        p.box((0, 0, .011), (.15, .2, .02), home("leather"), .003), p.tube([(.02, -.05, .025), (.05, .07, .025)], .0035, HAZ, 5)
    a.marker("palm", (.32, .02, 1.0)), a.marker("lap", (.28, .33, .30))
    p.col((-.36, 0, 0), (.1, .5, .78)), p.col((.1, 0, 0), (.72, .5, .45))
