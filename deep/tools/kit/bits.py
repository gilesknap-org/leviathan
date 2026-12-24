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


LATE_DRAWING, LATE_LETTER, LATE_MAG = (0, 0, 256, 256, "late"), (0, 256, 256, 416, "late"), (256, 0, 512, 352, "late")  # these hint at the ending: only late_* models


def page(box):
    """(material, uv) of a paper."""
    if len(box) == 5:
        x0, y0, x1, y1 = (v / 512 for v in box[:4])
        return "own_late_papers", (x0 + .004, 1 - y1 + .004, x1 - .004, 1 - y0 - .004)
    return PAP, px(*box)


def flat(p, x, y, z, w, h, box, r=0, up=True):
    """Paper lying face up."""
    with p.at((x, y, z), rot(0, 0, r)):
        mat, uv = page(box)
        p.quad((0, 0, 0), w, h, mat, (0, 0, 1), (0, 1, 0), uv)


def pin(p, x, y, w, h, box, r=0, z=.004, tack=True):
    """Paper on a wall, inside a panel() frame. Its corners lift a little."""
    mat, (u0, v0, u1, v1) = page(box)
    with p.at((x, y, z), rot(0, 0, r)):
        vs = [(-w / 2, -h / 2, .010), (w / 2, -h / 2, .016), (w / 2, 0, .001), (w / 2, h / 2, .001), (-w / 2, h / 2, .001), (-w / 2, 0, .001)]
        p.mesh(vs, [(0, 1, 2, 5), (5, 2, 3, 4)], mat, [(u0, v0), (u1, v0), (u1, (v0 + v1) / 2), (u1, v1), (u0, v1), (u0, (v0 + v1) / 2)], 0)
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


BOOT = (  # height, heel, toe, half width: sections of a foot from the welt up to the cuff
    (.020, -.102, .184, .048), (.046, -.105, .188, .051), (.068, -.104, .176, .049), (.086, -.103, .142, .046), (.108, -.101, .090, .043),
    (.135, -.100, .050, .041), (.180, -.099, .024, .043), (.235, -.102, .016, .049), (.285, -.104, .013, .053))


def boot(p, m=None, seg=16, laces=True, slouch=.0, seed=0):
    """Work boot, toe to +Y: lasted foot, creased ankle, open cuff with a lining, sole with a heel."""
    m = m or home("leather")

    def ring(z, y0, y1, w, k=1.0):
        out = []
        for i in range(seg):
            t = TAU * i / seg
            c, s = math.cos(t), math.sin(t)
            y = (y0 + y1) / 2 + math.copysign(abs(s) ** .80, s) * (y1 - y0) / 2 * k
            waist = 1 - .13 * math.exp(-((y - .015) / .045) ** 2) * max(0, 1 - z / .10)  # the arch
            sq = math.copysign(abs(c) ** .80, c)
            crease = .0035 * math.sin(z * 150 + 2.2 * s + seed) * (.09 < z < .24) + slouch * .012 * math.sin(z * 62 + seed) * (z > .15)
            out.append(V(sq * (w * k * waist + crease), y + crease * s + slouch * .05 * max(0, z - .15) * math.sin(seed), z + (.010 * max(0, s) if z > .28 else 0)))
        return out
    rows = [ring(*r) for r in BOOT]
    z, y0, y1, w = BOOT[-1]
    rows += [ring(z + .003, y0, y1, w, .88), ring(.17, -.092, .024, .040, .9), [V(0, -.035, .165)] * seg]
    n = len(rows)
    # p.mesh with shared points: smooth all round
    vs = [v for r in rows[:-1] for v in r] + [rows[-1][0]]
    fs = [(j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i) for j in range(n - 2) for i in range(seg)] + [((n - 2) * seg + i, (n - 2) * seg + (i + 1) % seg, (n - 1) * seg) for i in range(seg)]
    hs = [0]
    for j in range(1, n):
        hs.append(hs[-1] + (rows[j][0] - rows[j - 1][0]).length * .5)
    uv = [[(i / seg * .17, hs[j]), ((i + 1) / seg * .17, hs[j]), ((i + 1) / seg * .17, hs[j + 1]), (i / seg * .17, hs[j + 1])] for j in range(n - 2) for i in range(seg)] + [[(i / seg * .17, hs[-2]), ((i + 1) / seg * .17, hs[-2]), ((i + .5) / seg * .17, hs[-1])] for i in range(seg)]
    p.mesh(vs, fs, m, uv, .12)
    # sole: welt, side, and a step before the heel
    a = [ring(.022, -.104, .186, .048), ring(.019, -.112, .194, .056), ring(.002, -.110, .192, .054)]
    vs = [v for r in a for v in r] + [V(0, .04, .002)]
    fs = [((j + 1) * seg + i, (j + 1) * seg + (i + 1) % seg, j * seg + (i + 1) % seg, j * seg + i) for j in range(2) for i in range(seg)] + [(2 * seg + (i + 1) % seg, 2 * seg + i, 3 * seg) for i in range(seg)]
    p.mesh(vs, fs, RUB, None, .2)
    if laces:
        def skin(z):  # the section at this height
            for r0, r1 in zip(BOOT, BOOT[1:]):
                if r0[0] <= z <= r1[0]:
                    u = (z - r0[0]) / (r1[0] - r0[0])
                    return ring(*(a_ + (b_ - a_) * u for a_, b_ in zip(r0, r1)))
        q = seg // 4
        for i in range(5):
            z, s = .096 + .038 * i, -1 if i % 2 else 1
            A, B, C = skin(z)[q + s], skin(z + .008)[q], skin(z + .016)[q - s]
            p.tube([A + V(0, .001, .001), A + V(0, .0045, .003), B + V(0, .006, .003), C + V(0, .0045, .003), C + V(0, .001, .001)], .0030, home("cord"), 3, caps=False, wear=0)
        p.tube([(-.012, -.104, .270), (-.012, -.114, .300), (.012, -.114, .300), (.012, -.104, .270)], .004, m, 3, caps=False, wear=0)


def boots(p, x, y, z=0, r=0, m="leather", fallen=False):
    for s in (-1, 1):
        lies = fallen and s > 0
        with p.at((x, y, z), rot(0, 0, r + s * 4)), p.at((s * .068, .02 * s, .050 if lies else 0), rot(0, 88 if lies else 0, 0)):
            boot(p, home(m), slouch=.6 + .4 * s, seed=x * 7 + s)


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


def case_(p, x, y, z, w, h, d, m, r=0, lying=False, tilt=0, lo=False):
    """Suitcase, standing on its long edge or lying flat."""
    with p.at((x, y, z), rot(tilt, 0, r)), p.at((0, 0, h / 2 if not lying else d / 2), rot(-90 if lying else 0, 0, 0)):
        p.box((0, 0, 0), (w, d, h), home(m), .022)
        for s in (-1, 1):
            p.box((s * w * .30, 0, 0), (.035, d + .008, h + .008), LEATH, 0 if lo else .003)
            k = min(.075, .17 * h)  # corner caps, in proportion on the small ones
            for t in (-1, 1):
                p.box((s * (w / 2 - k / 2 + .004), 0, t * (h / 2 - k / 2 + .004)), (k, d + .008, k), LEATH, 0 if lo else .004)
        p.box((0, 0, h / 2 + .002), (w * .9, .010, .008), BRASS, 0)
        p.tube([(-.07, 0, h / 2), (-.06, 0, h / 2 + .045), (.06, 0, h / 2 + .045), (.07, 0, h / 2)], .011, LEATH, 5, wear=.1)
        p.box((w * .30, d / 2 + .008, h * .2), (.05, .008, .035), BRASS, .002), p.box((-w * .30, d / 2 + .008, h * .2), (.05, .008, .035), BRASS, .002)


def duffel(p, x, y, z, L, R, m, r=0, sag_=.78):
    with p.at((x, y, z), rot(0, 0, r)):
        U = (-1, -.985, -.94, -.84, -.62, -.36, -.08, .22, .52, .78, .92, .98, 1)
        pts = [(u * L / 2, 0, R * (.76 + .035 * math.sin(u * 5 + L * 9))) for u in U]
        k = len(p.verts)
        with p.soft():
            p.tube(pts, R, home(m), 14, radii=[(.50, .70, .86, .95)[min(i, len(U) - 1 - i, 3)] + (.07 * math.sin(i * 1.7 + L * 20) if 3 < i < len(U) - 4 else 0) for i in range(len(U))], wear=0)
        inv = p.xf.inverted()
        for i in range(k, len(p.verts)):
            q = inv @ p.verts[i]
            p.verts[i] = p.xf @ V(q.x, q.y * 1.08, max(0, q.z * sag_ + .007 * math.sin(q.x * 22 + q.y * 14)))
        for s in (-1, 1):
            p.tube([(s * L * .18, math.cos(t) * (R * 1.12 + .006), R * .62 + math.sin(t) * (R * .82 + .008)) for t in [math.radians(-30 + 24 * i) for i in range(11)]], .012, LEATH, 4, caps=False, wear=0)
        p.tube(smooth([(-L * .18, .02, R * 1.46), (-L * .13, .03, R * 1.78), (0, .035, R * 1.92), (L * .13, .03, R * 1.78), (L * .18, .02, R * 1.46)], 2), .011, LEATH, 5, caps=False, wear=0)


def stool(p, x, y, r=0, h=.45, m=OAK, fallen=False):
    with p.at((x, y, .16 if fallen else 0), rot(92 if fallen else 0, 0, r)):
        z0 = 0
        p.cyl((0, 0, h - .02 - z0), .165, .04, m, seg=12, bevel=.008)
        for i in range(3):
            t = TAU * i / 3 + .4
            p.tube([(math.cos(t) * .10, math.sin(t) * .10, h - .03), (math.cos(t) * .17, math.sin(t) * .17, .01)], .017, m, 5, wear=.2)


def garment(p, x, y, z, w, L, mat, seed=0, sleeves=True, legs=False, yaw=0, wall=True):
    """Clothing hung from its shoulders at (x, y, z), without a back if a wall hides it: a coat or jumper with collar, front and cuffs, or trousers from their waistband."""
    knit = "knit" in mat or "stripe" in mat
    front = (lambda v: v.y > -.026) if wall else None
    with p.at((x, y, z), rot(0, 0, yaw)):
        if legs:
            p.box((0, .044, -.022), (.012, .006, .014), BRASS, .002)
            for q in (-.26, .26):  # belt loops
                p.box((q * w, .036, -.024), (.012, .010, .045), mat, 0)
            for s in (-1, 1):
                def leg(a_, k, s=s):  # half of the waist above the crotch, a leg of its own below it
                    t = TAU * a_
                    c, q = math.cos(t), math.sin(t)
                    d = max(0, min(1, (k - .08) / .84))
                    split_ = max(0, min(1, (d - .20) / .13))
                    split_ = split_ * split_ * (3 - 2 * split_)
                    turn = max(0, k - .92) / .08  # turned back up inside the hem
                    g = 1 - .16 * turn if k >= .08 else .86
                    f = 1 + (.07 * math.sin(3 * t + d * 5 + seed) + .05 * math.sin(d * 23 + 2 * t) * math.exp(-((d - .5) / .16) ** 2)) * d
                    X, Y = w * (.37 + .08 * min(1, d * 4)) * max(0, c), (.040 + .016 * min(1, d * 4)) * q
                    x1, y1 = w * (.215 + .050 * d) + c * w * (.215 - .060 * d ** .8) * f, q * (.056 + .005 * math.sin(d * 7 + seed + s)) * f + .016 * d * s
                    return s * (X + (x1 - X) * split_) * (g if c > 0 or split_ > .5 else 1), (Y + (y1 - Y) * split_) * g, (-.004 if k >= .08 else -.034) - d * .985 * L + .08 * turn
                with p.soft():
                    grid(p, leg, 14, 12, mat, uv=lambda a_, k, v: (a_ * w * .45, v.z * .5), wrap=True, flip=s > 0, keep=(lambda v: v.y > -.034) if wall else None)
            return
        R = (0, .035, .075, .15, .27, .42, .58, .75, .90, 1.0)  # rows down the body

        def body(t, k):
            c, s = math.cos(t), math.sin(t)
            if k < .075:
                u = k / .075
                hx, zz = w * (.13 + .27 * u ** .8), .012 - .075 * u ** 1.5
                hy = .040 + .014 * u
            else:
                u = (k - .075) / .925
                hx, zz = w * (.40 + .035 * math.sin(math.pi * min(1, u * 3) / 2) + .045 * u), -.063 - (L - .063) * u
                hy = .054 + .012 * math.sin(math.pi * u)
            sag = min(1, k * 1.2)
            f = sag * (.20 * math.sin(4 * t + seed + .9 * k) + .13 * math.sin(7 * t + seed * 2.3 - 1.4 * k))
            return V(math.copysign(abs(c) ** .9, c) * hx * (1 + .05 * f), s * hy * (1 + f) + .010 * math.sin(k * 9 + seed) * sag, zz + .012 * math.sin(3 * t + seed) * sag * (k > .9))
        n = len(R) - 1

        def coat(s, r):
            i = round(r * (n + 2))
            if i <= n:
                return body(TAU * s, R[i])
            v = body(TAU * s, 1)
            return (v.x * .93, v.y * .84, v.z + .012) if i == n + 1 else (v.x * .55, v.y * .3, v.z + .16)
        with p.soft():
            grid(p, coat, 20, n + 2, mat, uv=lambda s, r, v: (s * w * 1.05, v.z * .5), wrap=True, flip=True, keep=front)
        p.tube([(math.cos(TAU * i / 12) * w * .135, math.sin(TAU * i / 12) * .043, .014 + .010 * math.sin(TAU * i / 12 + math.pi)) for i in range(12)], .013 if knit else .010, mat, 4, closed=True, wear=0)
        if not knit:
            for s in (-1, 1):  # collar leaves, lying open
                c = [(s * .004, .047, -.004), (s * w * .13, .030, .024), (s * w * .185, .052, -.030), (s * w * .085, .068, -.066)]
                p.mesh([V(*v) for v in c] + [V(*v) + V(0, -.004, -.002) for v in c], [(0, 1, 2, 3)[::s], (7, 6, 5, 4)[::s]], mat, None, .1)
            f = lambda k, dx: body(math.pi / 2, k) + V(dx, .006, 0)
            K = (.06, .15, .27, .42, .58, .75, .90, 1.0)
            vs = [f(k, dx) for k in K for dx in (-.022, .022)]
            p.mesh(vs, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(len(K) - 1)], mat, None, .25)
            for k in (.12, .30, .48, .66):
                v = body(math.pi / 2, k)
                p.lathe([(.0085, 0), (.0075, .004), (0, .0045)], BRASS if "wax" in mat else OAK, (v.x + .008, v.y + .006, v.z), (0, 1, 0), 7, wear=0)
            for s in (-1, 1):  # pocket flaps
                v = body(math.pi / 2 - s * .72, .60)
                p.box((v.x, v.y + .004, v.z), (w * .22, .010, .050), mat, .003, rot(0, 0, -s * 14))
        if sleeves:
            for s in (-1, 1):
                pts = smooth([(s * w * .27, .0, -.052), (s * w * .40, .004, -.078), (s * w * .50, .014, -.20), (s * w * .545, .034, -L * .45 - .04), (s * w * .535, .050, -min(L * .92, .56))], 2)
                k = len(pts)
                with p.soft():
                    p.tube(pts, .058, mat, 10, radii=[.70, .98, 1.10, 1.08, 1.0, .97 + .04 * math.sin(seed), .92, .84, .80][:k], squash=.68, caps=False, wear=0)
                e, d = pts[-1], (pts[-1] - pts[-2]).normalized()
                p.tube([e - d * .036, e + d * .003], .050, mat, 10, radii=[1.02, 1.05], squash=.68, wear=0)


def teddy(p):
    """Sits at the origin, looks along +Y. One soft field: 900 triangles that somebody has loved flat in places."""
    import sdf
    F, S = home("board"), LINEN
    B = sdf.Field((-.145, -.085, -.012), (.145, .185, .285), .0046)
    B.add(sdf.ellipsoid((0, 0, .078), (.063, .056, .078)), 0, F), B.add(sdf.ellipsoid((0, .010, .198), (.061, .055, .053)), .014, F)
    B.add(sdf.ellipsoid((0, .026, .076), (.040, .038, .050)), .004, S), B.add(sdf.ellipsoid((0, .058, .186), (.028, .025, .022)), .008, S)
    for s in (-1, 1):
        B.add(sdf.ellipsoid((s * .046, .006, .243), (.023, .013, .023)), .006, F), B.cut(sdf.ellipsoid((s * .047, .022, .245), (.014, .010, .014)), .006)
        B.add(sdf.chain([(s * .050, .008, .128), (s * .084, .034, .098), (s * .094, .066, .070)], [.024, .023, .021]), .010, F)
        B.add(sdf.chain([(s * .034, .020, .034), (s * .058, .085, .028), (s * .067, .128, .034)], [.034, .031, .028]), .012, F), B.add(sdf.ellipsoid((s * .068, .148, .037), (.024, .011, .028)), .003, S)
    B.bumps(.0035, 26, 3, 2), B.cut(lambda P: P[..., 2] - .001, 0)
    vs, fs, mats = sdf.split(B, *B.mesh(980, 1))
    sdf.put(p, vs, fs, mats, lambda v, n: ((v.x + v.y * .6) * .5, (v.z + v.y * .4) * .5))
    for s in (-1, 1):
        p.blob((s * .025, .061, .212), .0075, RUB, 2, wear=0)
    p.blob((0, .083, .194), .0095, RUB, 2, squash=(1.25, .7, .8), wear=0)
    p.tube([(0, .084, .188), (0, .081, .176), (.010, .077, .171)], .0016, RUB, 3, wear=0), p.tube([(0, .081, .176), (-.010, .077, .171)], .0016, RUB, 3, wear=0)
    R = home("enamel_red")
    p.tube([(math.cos(TAU * i / 14) * .043, .006 + math.sin(TAU * i / 14) * .040, .147) for i in range(14)], .009, R, 6, closed=True, wear=0)
    for s in (-1, 1):  # bow
        p.blob((s * .021, .056, .147), .017, R, 2, squash=(1.15, .5, .75), wear=0)
    p.blob((0, .060, .147), .008, R, 1, wear=0)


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
