"""Cheap everyday things for the ready-made sets: a few dozen triangles each, six shared materials at most between them."""
from living import *
from props_vance import home, sheet

PAP = "mat_papers"
ORANGE = home("clay")
OAK, LEATH, ROPE, LINEN = home("oak"), home("leather"), home("rope"), home("linen")
NEWS, ROTA, DRAWING, DARTS, POSTCARD, BIRTHDAY = (2, 2, 254, 350), (258, 2, 510, 350), (514, 2, 766, 254), (770, 2, 1022, 254), (514, 258, 766, 414), (770, 258, 1022, 414)
PHOTOS = [(i * 128 + 1, 353, i * 128 + 127, 511) for i in range(4)]
MENU, LOST, LETTER = (514, 418, 766, 766), (770, 418, 1022, 606), (770, 610, 1022, 766)
PLAY = [(i * 96 + 1, 513, i * 96 + 95, 647) for i in range(5)]
MAG, CROSS = (2, 650, 254, 998), (258, 650, 510, 998)
TINS = [(513 + 128 * i, 897, 639 + 128 * i, 1023) for i in range(4)]
SET = dict(ao=.7, yaw=28, budget=6000)


def flat(p, x, y, z, w, h, box, r=0, up=True):
    """Paper lying face up."""
    with p.at((x, y, z), rot(0, 0, r)):
        p.quad((0, 0, 0), w, h, PAP, (0, 0, 1), (0, 1, 0), px(*box))


def pin(p, x, y, w, h, box, r=0, z=.004, tack=True):
    """Paper on a wall, inside a panel() frame. Its corners lift a little."""
    u0, v0, u1, v1 = px(*box)
    with p.at((x, y, z), rot(0, 0, r)):
        vs = [(-w / 2, -h / 2, .010), (w / 2, -h / 2, .016), (w / 2, 0, .001), (w / 2, h / 2, .001), (-w / 2, h / 2, .001), (-w / 2, 0, .001)]
        p.mesh(vs, [(0, 1, 2, 5), (5, 2, 3, 4)], PAP, [(u0, v0), (u1, v0), (u1, (v0 + v1) / 2), (u1, v1), (u0, v1), (u0, (v0 + v1) / 2)], 0)
        if tack:
            p.box((0, h / 2 - .012, .006), (.012, .012, .010), PRED, 0, skip="z")


def cup(p, x, y, z, m="enamel_blue", spin=0, r=.04, h=.085):
    p.lathe([(r * .92, 0), (r, h), (r * .86, h), (r * .82, .015), (0, .015)], home(m), (x, y, z), seg=8, wear=.1)
    c, s = math.cos(spin), math.sin(spin)
    p.tube([(x + c * r * .95, y + s * r * .95, z + h * .8), (x + c * r * 1.75, y + s * r * 1.75, z + h * .7), (x + c * r * 1.7, y + s * r * 1.7, z + h * .3), (x + c * r * .95, y + s * r * .95, z + h * .2)], .006, home(m), 4, caps=False, wear=0)


def dish(p, x, y, z, m="enamel_cream", r=.11):
    p.lathe([(0, .004), (r * .6, .004), (r, .022), (r * .96, .026), (r * .58, .010), (0, .010)], home(m), (x, y, z), seg=12, wear=.1)


def tin(p, x, y, z, k=0, r=.042, h=.11, lid=True, m=None):
    u0, v0, u1, v1 = px(*TINS[k % 4])
    n = 10
    with p.at((x, y, z), m):
        vs = [(math.cos(TAU * i / n) * r, math.sin(TAU * i / n) * r, zz) for zz in (0, h) for i in range(n)]
        u = lambda i: u0 + (u1 - u0) * i * 2 / n  # the label twice round, front and back
        p.mesh(vs, [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)], PAP, [[(u(i % 5), v0), (u(i % 5 + 1), v0), (u(i % 5 + 1), v1), (u(i % 5), v1)] for i in range(n)], 0)
        p.lathe([(r, h - .001), (r * 1.04, h + .002), (r * .95, h + .003), (r * .93, h - (.004 if lid else .06)), (0, h - (.004 if lid else .06))], STEEL, seg=n, wear=.3)


def bottle_(p, x, y, z, m="enamel_red", r=.036, h=.27):
    p.lathe([(r, 0), (r, h * .55), (r * .4, h * .75), (r * .38, h * .95), (r * .46, h * .96), (r * .42, h), (0, h)], home(m), (x, y, z), seg=8, wear=.1)


def book(p, x, y, z, k=0, r=0, w=.13, d=.19, h=.03):
    u0, v0, u1, v1 = px(512 + 32 * (k % 16) + 2, 770, 512 + 32 * (k % 16) + 30, 894)
    m = home(("leather", "wool_blue", "felt", "enamel_red", "board", "canvas")[k % 6])
    with p.at((x, y, z), rot(0, 0, r)):
        p.box((0, 0, h / 2), (w - .008, d - .01, h - .008), home("paper"), 0, skip="zZX"), p.box((0, 0, h - .002), (w, d, .004), m, 0), p.box((0, 0, .002), (w, d, .004), m, 0, skip="z")
        p.mesh([(w / 2, -d / 2, 0), (w / 2, d / 2, 0), (w / 2, d / 2, h), (w / 2, -d / 2, h)], [(0, 1, 2, 3)], PAP, [(u0, v0), (u0, v1), (u1, v1), (u1, v0)], 0)


def book_row(p, x, y, z, n=8, h=.21, k0=0, lean=0):
    """Upright books, spines to +Y; one box each, spine drawn."""
    for i in range(n):
        k = (k0 + i * 5) % 16
        u0, v0, u1, v1 = px(512 + 32 * k + 2, 770, 512 + 32 * k + 30, 894)
        t, q = .030 + .006 * (i % 3), h * (1 - .06 * ((i * 7) % 4))
        with p.at((x - i * .038, y, z), rot(0, lean * (i > n - 3), 0)):
            p.box((0, 0, q / 2), (t, .15, q), home(("paper", "board", "leather")[k % 3]), 0, skip="Yz")
            p.mesh([(t / 2, .076, 0), (-t / 2, .076, 0), (-t / 2, .076, q), (t / 2, .076, q)], [(0, 1, 2, 3)], PAP, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)], 0)


def boots(p, x, y, z=0, r=0, m="leather", fallen=False):
    for s in (-1, 1):
        with p.at((x, y, z), rot(0, 0, r + s * 4)), p.at((s * .065, .02 * s, 0), rot(0, 84 if fallen and s > 0 else 0, 0)):
            p.prism([(-.10, 0), (.17, 0), (.18, .05), (.10, .10), (.02, .13), (.01, .28), (-.10, .28)], .085, home(m), .014, "yz")
            p.box((0, .035, .012), (.095, .29, .024), RUB, .004)


def hardhat(p, x, y, z, m=ORANGE, r=0, tilt=0):
    """Miner's helmet with a lining, so that it can hang with its inside to the room."""
    m = {CREAM: home("enamel_cream"), PRED: home("enamel_red"), TEAL: home("enamel_blue")}.get(m, m)
    with p.at((x, y, z), rot(tilt, 0, r)):
        p.lathe([(0, .126), (.075, .108), (.105, .062), (.118, .014), (.145, 0), (.155, .008), (.124, .022), (.116, .07), (.085, .118), (.045, .138), (0, .144)], m, seg=12, squash=1.15, wear=.2)
        p.tube([(0, -.128, .06), (0, -.095, .116), (0, 0, .146), (0, .095, .116), (0, .128, .06)], .014, m, 4, wear=.3), p.lathe([(.03, 0), (.028, .02), (0, .022)], STEEL, (0, .132, .075), (0, 1, .25), 8, wear=.3)


def crate_lo(p, x, y, z, w, d, h, r=0, mat=TIMBER, open_=False, col=True):
    """Crate at a tenth of the price: boards from the texture, battens real."""
    with p.at((x, y, z), rot(0, 0, r)):
        if open_:
            for s in (-1, 1):
                p.box((0, s * (d / 2 - .012), h / 2), (w, .024, h), mat, .004, grain=0), p.box((s * (w / 2 - .012), 0, h / 2), (.024, d - .05, h), mat, .004, grain=1)
            p.box((0, 0, .02), (w - .04, d - .04, .02), mat, 0, skip="z", grain=0)
        else:
            p.box((0, 0, h / 2), (w - .03, d - .03, h - .01), mat, .005, skip="z", grain=0)
        for sx in (-1, 1):
            for sy in (-1, 1):
                p.box((sx * (w / 2 - .03), sy * d / 2, h / 2), (.07, .022, h), mat, .004, grain=2), p.box((sx * w / 2, sy * (d / 2 - .03), h / 2), (.022, .07, h), mat, .004, grain=2)
        for sy in (-1, 1):
            p.box((0, sy * d / 2, h - .04), (w - .14, .020, .07), mat, .004, grain=0), p.box((0, sy * d / 2, .045), (w - .14, .020, .07), mat, .004, grain=0)
        if col:
            p.col((-w / 2, -d / 2, 0), (w / 2, d / 2, h))


def case_(p, x, y, z, w, h, d, m, r=0, lying=False, tilt=0):
    """Suitcase, standing on its long edge or lying flat."""
    with p.at((x, y, z), rot(tilt, 0, r)), p.at((0, 0, h / 2 if not lying else d / 2), rot(-90 if lying else 0, 0, 0)):
        p.box((0, 0, 0), (w, d, h), home(m), .022)
        for s in (-1, 1):
            p.box((s * w * .30, 0, 0), (.035, d + .008, h + .008), LEATH, .003)
            for t in (-1, 1):
                p.box((s * (w / 2 - .03), 0, t * (h / 2 - .03)), (.075, d + .010, .075), LEATH, .006)
        p.box((0, 0, h / 2 + .002), (w * .9, .010, .008), BRASS, 0)
        p.tube([(-.07, 0, h / 2), (-.06, 0, h / 2 + .045), (.06, 0, h / 2 + .045), (.07, 0, h / 2)], .011, LEATH, 5, wear=.1)
        p.box((w * .30, d / 2 + .008, h * .2), (.05, .008, .035), BRASS, .002), p.box((-w * .30, d / 2 + .008, h * .2), (.05, .008, .035), BRASS, .002)


def duffel(p, x, y, z, L, R, m, r=0, sag_=.78):
    with p.at((x, y, z), rot(0, 0, r)):
        pts = [(-L / 2, 0, R * .74), (-L / 2 + .03, 0, R * .75), (-L * .2, 0, R * .80), (L * .1, 0, R * .72), (L / 2 - .03, 0, R * .74), (L / 2, 0, R * .72)]
        k = len(p.verts)
        p.tube(pts, R, home(m), 10, radii=[.62, .95, 1.05, .98, .95, .60], wear=0)
        inv = p.xf.inverted()
        for i in range(k, len(p.verts)):
            q = inv @ p.verts[i]
            p.verts[i] = p.xf @ V(q.x, q.y * 1.08, max(0, q.z * sag_ + .012 * math.sin(q.x * 40 + q.y * 9)))
        for s in (-1, 1):
            p.tube([(s * L * .18, math.cos(t) * (R * 1.12 + .006), R * .62 + math.sin(t) * (R * .82 + .008)) for t in [math.radians(-30 + 24 * i) for i in range(11)]], .012, LEATH, 4, caps=False, wear=0)
        p.tube([(-L * .18, .02, R * 1.48), (-L * .08, .03, R * 1.85), (L * .08, .03, R * 1.85), (L * .18, .02, R * 1.48)], .011, LEATH, 4, caps=False, wear=0)


def stool(p, x, y, r=0, h=.45, m=OAK, fallen=False):
    with p.at((x, y, .16 if fallen else 0), rot(92 if fallen else 0, 0, r)):
        z0 = 0
        p.cyl((0, 0, h - .02 - z0), .165, .04, m, seg=12, bevel=.008)
        for i in range(3):
            t = TAU * i / 3 + .4
            p.tube([(math.cos(t) * .10, math.sin(t) * .10, h - .03), (math.cos(t) * .17, math.sin(t) * .17, .01)], .017, m, 5, wear=.2)


def garment(p, x, y, z, w, L, mat, seed=0, sleeves=True, legs=False, yaw=0):
    """Clothing hung from its shoulders at (x, y, z), front and back sheets pressed together."""
    with p.at((x, y, z), rot(0, 0, yaw)):
        def f(s, r):
            u = (s - .5) * 2
            k = w * (.86 + .24 * r) if not legs else w * (.80 + .10 * r)
            top = -.05 * abs(u) ** 1.5 * (r < .2)
            xx = u * k / 2
            if legs and r > .35:
                xx += math.copysign(.02 + .05 * (r - .35), u) * (1 - abs(u))
            return xx, .035 * math.sin(u * 7 + seed + r * 1.5) * (.35 + r) + .02 * n3(u * 2, r * 3, seed), top - L * r
        if legs:  # trousers: waistband, seat, two legs that grow out of it
            for s in (-1, 1):
                def leg(a_, k, s=s):
                    t, k = TAU * a_, 1.12 * k - .06
                    d = max(0, min(1, k))
                    hx, hy = w * (.235 - .075 * d ** .6), .045 + .012 * math.sin(d * 5 + seed)
                    if k < 0 or k > 1:
                        hx, hy = hx * .5, hy * .3
                    c = w * (.205 + .06 * d)
                    return s * c + math.cos(t) * hx * (1 + .06 * n3(t, d * 5, seed)), math.sin(t) * hy + .02 * d * s + .012 * math.sin(t * 3 + d * 8), -.01 - d * L * .985
                grid(p, leg, 10, 9, mat, uv=lambda a_, k, v: (a_ * w * .5, k * L * .5), wrap=True, flip=True)
            p.box((0, 0, -.035), (w * .86, .105, .05), mat, .015)
        else:
            sheet(p, f, 8, 6, mat, w, L, t=.055)
        if sleeves:
            for s in (-1, 1):
                p.tube([(s * w * .26, .0, -.055), (s * w * .43, .005, -.085), (s * w * .54, .02, -.26), (s * w * .58, .05, -L * .52), (s * w * .57, .06, -L * .80)], .062, mat, 7, radii=[.8, 1.12, 1.05, .95, .82], squash=.62, wear=0)


def candle(p, q, x, y, z, h=.09, r=.022, holder=None):
    p.lathe([(r * 1.25, 0), (r, h * .2), (r, h), (r * .5, h - .006), (0, h - .006)], home("linen"), (x, y, z), seg=7, wear=0)
    if holder:
        p.lathe([(0, .002), (r * 2.4, .002), (r * 2.8, .014)], home(holder), (x, y, z), seg=8, wear=.1)
    q.lathe([(.002, h - .002), (.009, h + .012), (.005, h + .030), (0, h + .044)], WARM, (x, y, z), seg=5, wear=0)


def lantern(p, q, x, y, z, r=0):
    with p.at((x, y, z), rot(0, 0, r)):
        p.lathe([(.075, 0), (.08, .012), (.075, .06), (.045, .075)], home("enamel_red"), seg=10, wear=.2), p.lathe([(.045, .22), (.065, .225), (.05, .26), (.02, .28), (0, .285)], home("enamel_red"), seg=10, wear=.2)
        p.lathe([(.042, .075), (.058, .14), (.042, .22)], GLASS, seg=8)
        for s in (-1, 1):
            p.tube([(s * .072, 0, .05), (s * .082, 0, .16), (s * .055, 0, .24)], .006, STEEL, 4, caps=False)
        p.tube([(-.075, 0, .2), (-.06, 0, .33), (.06, 0, .33), (.075, 0, .2)], .005, STEEL, 4, caps=False)
    with q.at((x, y, z)):
        q.lathe([(.006, .08), (.014, .115), (.004, .16), (0, .165)], WARM, seg=6, wear=0)


def kettle_(p, x, y, z, m="enamel_blue", r=0):
    with p.at((x, y, z), rot(0, 0, r)):
        p.lathe([(.085, 0), (.1, .015), (.095, .06), (.06, .115), (.04, .12), (.012, .135), (.014, .15), (0, .155)], home(m), seg=12, wear=.15)
        p.tube([(.085, 0, .04), (.125, 0, .065), (.15, 0, .12)], .016, home(m), 5, radii=[1.3, .9, .6], wear=.1), p.tube([(-.06, 0, .10), (-.065, 0, .20), (.045, 0, .20), (.05, 0, .11)], .007, OAK, 5, caps=False)


def smooth(pts, n=3, tilt=0):
    """Catmull-Rom through the points: cables, straps, anything that hangs or lies."""
    q = [V(*v) for v in pts]
    q = [q[0] * 2 - q[1]] + q + [q[-1] * 2 - q[-2]]
    out = []
    for a, b, c, d in zip(q, q[1:], q[2:], q[3:]):
        for i in range(n):
            t = i / n
            out.append(((b * 2) + (c - a) * t + (a * 2 - b * 5 + c * 4 - d) * t * t + (b * 3 - a - c * 3 + d) * t ** 3) * .5)
    return out + [q[-2]]


def sack(p, x, y, z, L=.72, W=.42, H=.24, r=0, m="canvas", seed=0, upright=False):
    """Filled sack: flat below, square-shouldered, two ears where it is sewn."""
    with p.at((x, y, z), rot(0, 0, r)), p.at((0, 0, L / 2 if upright else 0), rot(0, 82, 0) if upright else None):
        def f(s, k):
            t, u = TAU * s, 2 * k - 1
            c, n = math.cos(t), math.sin(t)
            sq = lambda v: math.copysign(abs(v) ** .62, v)
            end = (1 - abs(u) ** 5) ** .55
            y_, z_ = sq(c) * W / 2 * (.72 + .28 * end), sq(n) * H / 2 * max(.05, end)
            w = .05 * n3(u * 3, t, seed)
            return u * L / 2 * (1 - .10 * abs(c) ** 4), y_ * (1 + w), H / 2 + z_ * (1 + w * 2) - (.05 * H * (1 - u * u) if z_ > 0 else 0) + .008 * math.sin(u * 17 + seed) * n
        grid(p, f, 12, 8, home(m), uv=lambda s, k, v: (s * W * 1.1, k * L * .5), wrap=True, flip=False)


def board(p, x0, x1, z0, z1, y=0, m=None, trim=OAK):
    """Framed board on the wall plane y = 0."""
    w, h, cx, cz = x1 - x0, z1 - z0, (x0 + x1) / 2, (z0 + z1) / 2
    p.box((cx, y + .010, cz), (w, .02, h), m or home("board"), 0, skip="y", tess=(.7, 0, .7))
    for z in (z0, z1):
        p.box((cx, y + .016, z), (w + .05, .032, .045), trim, .006, grain=0)
    for x in (x0, x1):
        p.box((x, y + .016, cz), (.045, .032, h - .045), trim, .006, grain=2)
