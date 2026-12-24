"""Crates, barrels, bottles, tools: things to hide behind, climb on and blow up."""
from fittings import *

LOGO, BOOM, MEDIC, RATION = (0, .5, .5, 1), (.5, .5, 1, 1), (0, 0, .5, .5), (.5, 0, 1, .5)


def timber_crate(p, w, d, h, c=(0, 0, 0), broken=False, mark=LOGO):
    x0, y0, z0 = c
    t = .022
    with p.at(c):
        n = max(3, round(h / .15))
        for s in (-1, 1):
            for i in range(n):
                z = (i + .5) * h / n
                g = h / n - .008
                if broken and s > 0 and i in (1, 2):
                    p.box((w * .3, s * (d / 2 - t), z), (w * .3, t, g), TIMBER, .004, grain=0, uvoff=(i * .13, .3)), p.box((-w * .4, s * (d / 2 - t), z - .01), (w * .12, t, g), TIMBER, .004, grain=0)
                else:
                    p.box((0, s * (d / 2 - t), z), (w - .02, t, g), TIMBER, .004, grain=0, uvoff=(i * .17 + s * .1, i * .31))
                p.box((s * (w / 2 - t), 0, z), (t, d - .05, g), TIMBER, .004, grain=1, uvoff=(i * .23 + s * .2, i * .11))
        m = max(3, round(w / .16))
        for i in range(m):
            if broken and i == 1:
                continue
            p.box((-w / 2 + (i + .5) * w / m, 0, h - .011), (w / m - .008, d - .01, t), TIMBER, .004, grain=1, uvoff=(i * .19, i * .37))
        for sx in (-1, 1):
            for sy in (-1, 1):  # corner battens and straps
                p.box((sx * (w / 2 - .03), sy * (d / 2 + .003), h / 2), (.07, .02, h), TIMBER, .005, grain=2)
                p.box((sx * (w / 2 + .003), sy * (d / 2 - .03), h / 2), (.02, .07, h), TIMBER, .005, grain=2)
        for sy in (-1, 1):
            for z in (.035, h - .035):
                p.box((0, sy * (d / 2 + .004), z), (w - .14, .02, .07), TIMBER, .005, grain=0)
        for sx in (-1, 1):
            for z in (.035, h - .035):
                p.box((sx * (w / 2 + .004), 0, z), (.02, d - .14, .07), TIMBER, .005, grain=1)
                for sy in (-1, 1):
                    for e in (-.02, .02):
                        p.rivet((sx * (w / 2 - .03) + e, sy * (d / 2 + .013), z), (0, sy, 0), .006, seg=4)
        if not broken:
            p.quad((0, d / 2 - .008, h / 2), min(w, h) * .55, min(w, h) * .55, "own_stencil", (0, 1, 0), uv=mark)
        p.span((-w / 2 + .03, -d / 2 + .03, .01), (w / 2 - .03, d / 2 - .03, .03), TIMBER, bevel=0, grain=0)
    p.col((x0 - w / 2 - .01, y0 - d / 2 - .01, z0), (x0 + w / 2 + .01, y0 + d / 2 + .01, z0 + h))


@prop()
def crate_wood(a):
    """Timber stores crate, 1 m cube-ish. Good waist-high cover."""
    timber_crate(a.part(), 1.1, .9, .9)


@prop()
def crate_wood_small(a):
    """Small timber crate, step height."""
    timber_crate(a.part(), .62, .5, .45, mark=RATION)


@prop()
def crate_wood_broken(a):
    """Split-open crate with straw-coloured packing and tins spilling out."""
    p = a.part()
    timber_crate(p, 1.1, .9, .9, broken=True)
    p.blob((.0, .0, .3), .44, FAB, 2, .25, 3, (1.05, .85, .65))
    for i, (x, y) in enumerate(((-.1, .62), (.12, .78), (-.3, .9), (.34, .6))):
        if i % 2:
            p.cyl((x, y, .055), .05, .11, TEAL, seg=10, bevel=.006)
        else:
            p.cyl((x, y, .05), .05, .11, PRED, (1, i * .3, 0), 10, .006)
    p.box((.2, .74, .012), (.5, .13, .022), TIMBER, .004, rot(0, 0, 24), grain=0)
    p.box((-.52, .7, .02), (.4, .13, .022), TIMBER, .004, rot(4, 0, -50), grain=0)


@prop()
def crate_stack(a):
    """Three crates in a leaning stack, 1.8 m. Blocks sight."""
    p = a.part()
    timber_crate(p, 1.1, .9, .9)
    with p.at((-.18, .04, .9), rot(0, 0, 9)):
        timber_crate(p, .75, .7, .5, mark=MEDIC)
    with p.at((-.12, .02, 1.4), rot(0, 0, -14)):
        timber_crate(p, .55, .46, .4, mark=RATION)
    a.budget = 6000


@prop()
def crate_steel(a):
    """Ribbed steel shipping case, 1.4 x 0.8 m, forklift skids. Stops bullets."""
    p = a.part()
    w, d, h = 1.4, .8, .8
    p.box((0, 0, .46), (w - .04, d - .04, .64), TEAL, .02, tess=(.35, 0, .32))
    for x in (-.45, 0, .45):
        p.box((x, 0, .46), (.07, d, .6), TEAL, .014)
    for z in (.17, .75):
        p.box((0, 0, z), (w, d + .02, .07), STEEL, .014, tess=(.45, 0, 0))
    p.box((0, 0, .795), (w - .02, d, .05), GREY, .014)
    for x in (-.5, .5):
        p.box((x, 0, .065), (.14, d, .13), STEEL, .014)
        with panel(p, (x * .5, d / 2 + .01, .68)):
            p.box((0, 0, .012), (.07, .11, .024), BRASS, .006), p.box((0, -.03, .03), (.04, .03, .02), STEEL, .004)
    for s in (-1, 1):
        handle(p, (s * (w / 2 - .02), -.13, .5), (s * (w / 2 - .02), .13, .5), (s * .05, 0, 0), .011)
        for y in (-1, 1):
            for z in (.17, .75):
                p.rivets((s * .15, y * (d / 2 + .01), z), (s * .6, y * (d / 2 + .01), z), 4, (0, y, 0), .012)
    p.quad((0, d / 2 + .002, .46), .3, .3, "own_stencil", (0, 1, 0), uv=LOGO)
    p.col((-w / 2, -d / 2, 0), (w / 2, d / 2, .82))


@prop()
def ammo_box(a):
    """Small red-banded steel box with a hinged lid (node `lid`, hinge at the back). For ammunition or upgrades."""
    p = a.part()
    p.box((0, 0, .11), (.42, .26, .2), GREY, .012, skip="Z"), p.box((0, 0, .02), (.44, .28, .035), STEEL, .008)
    p.span((-.195, -.115, .05), (.195, .115, .06), RUB, bevel=0)
    for y, k in ((-.122, 1), (.122, -1)):
        p.box((0, y, .13), (.39, .006, .15), GREY, 0)
    for x in (-.202, .202):
        p.box((x, 0, .13), (.006, .24, .15), GREY, 0)
    for s in (-1, 1):
        handle(p, (s * .21, -.06, .14), (s * .21, .06, .14), (s * .03, 0, 0), .007)
    p.box((0, .133, .11), (.43, .008, .05), PRED, .003)
    p.box((0, .142, .165), (.05, .02, .06), BRASS, .005)
    l = a.part("lid", (0, -.13, .21))
    l.box((0, 0, .235), (.44, .28, .05), GREY, .012), l.box((0, 0, .262), (.2, .12, .008), PRED, .003)
    for x in (-.14, .14):
        l.cyl((x, -.135, .212), .012, .07, STEEL, (1, 0, 0), 8, .003)
    p.col((-.22, -.14, 0), (.22, .14, .22)), l.col((-.22, -.14, .21), (.22, .14, .262))


def drum(p, mat, band=None, dents=False, lid=STEEL, c=(0, 0, 0), r=None):
    """200 litre drum, 0.6 x 0.9 m."""
    R = .29
    with p.at(c, r):
        prof = [(R - .02, 0), (R + .008, .0), (R + .012, .018), (R, .03), (R, .27), (R + .014, .29), (R + .014, .31), (R, .33), (R, .57), (R + .014, .59), (R + .014, .61),
                (R, .63), (R, .865), (R + .012, .878), (R + .01, .9), (R - .015, .9), (R - .02, .88)]
        k0 = len(p.verts)
        p.lathe(prof, mat, seg=20, cap0=True, worn=(1, 5, 9, 13, 14))
        if dents:
            for i in range(k0, len(p.verts)):
                v = p.verts[i]
                l = p.xf.inverted() @ v
                for dx, dy, dz, s, q in ((.28, .1, .45, .2, .07), (-.2, .22, .7, .16, .05), (.05, -.3, .3, .2, .06)):
                    e = (l - V(dx, dy, dz)).length
                    if e < s:
                        f = q * (1 - e / s) ** 2
                        l = V(l.x * (1 - f / .29), l.y * (1 - f / .29), l.z)
                p.verts[i] = p.xf @ l
        p.lathe([(R - .02, .88), (0, .882)], lid if not band else mat, seg=20)
        p.lathe([(.04, .88), (.04, .9), (.03, .905)], BRASS, (.16, .08, 0), seg=8, cap1=True, wear=.4), p.lathe([(.022, .88), (.022, .895)], BRASS, (-.17, -.06, 0), seg=8, cap1=True, wear=.4)
        if band:
            p.lathe([(R + .003, .345), (R + .003, .555)], band, seg=20)
        p.hull([(math.cos(t) * .305, math.sin(t) * .305, z) for t in [math.tau * i / 12 for i in range(12)] for z in (0, .9)])


@prop()
def barrel_teal(a):
    """Lubricant drum, teal."""
    drum(a.part(), TEAL, SIGN)


@prop()
def barrel_rusty(a):
    """Dented, rusted drum."""
    drum(a.part(), RUST, dents=True, lid=RUST)


@prop(sockets="swap for barrel_burst when it goes off")
def barrel_explosive(a):
    """Red explosive drum with a hazard band and a flammable plate. The only red barrel: always explodes."""
    p = a.part()
    drum(p, PRED, HAZ)
    for k in (-1, 1):
        with p.at((0, 0, 0), rot(0, 0, 0 if k > 0 else 180)):
            pts, uv, n = [], [], 5
            for i in range(n):
                t = math.radians(90 + 27 * (i / (n - 1) * 2 - 1))
                for z, v in ((.31, .5), (.59, 1)):
                    pts.append((math.cos(t) * .309, math.sin(t) * .309, z)), uv.append((1 - i / (n - 1) * .5, v))
            p.mesh(pts, [(2 * i + 1, 2 * i, 2 * i + 2, 2 * i + 3)[::-1] for i in range(n - 1)], "own_stencil", [(1.5 - u, v) for u, v in uv])


@prop()
def barrel_burst(a):
    """What is left of a red drum: split shell, blackened."""
    p = a.part()
    R = .29
    n, vs, fs = 22, [], []
    g = p.rng
    top = [g.uniform(.25, .62) for _ in range(n)]
    for i in range(n):
        t = math.tau * i / n
        for j in range(4):
            k = j / 3
            z = .03 + (top[i] - .03) * k
            r = R + (.02 + .22 * (top[i] - .2)) * k ** 3 + (.012 if j == 1 else 0)
            vs.append((math.cos(t) * r, math.sin(t) * r, z))
    for i in range(n - 1):
        for j in range(3):
            a0, b0 = i * 4 + j, (i + 1) * 4 + j
            fs.append((a0, b0, b0 + 1, a0 + 1))
    p.mesh(vs, fs, PRED, wear=.7), p.mesh([V(*v) * .985 for v in vs], [f[::-1] for f in fs], RUST)
    p.lathe([(R - .02, 0), (R + .01, 0), (R + .01, .03), (R - .01, .03), (0, .02)], RUST, seg=20, worn=(1,))
    with p.at((.55, .3, .05), rot(12, 20, 40)):
        p.lathe([(R, 0), (R + .01, .02), (R - .02, .02), (0, .05)], PRED, seg=16, worn=(1,)), p.lathe([(0, .046), (R - .02, .012), (R, 0)], RUST, seg=16)
    p.col((-.3, -.3, 0), (.3, .3, .3))


@prop()
def barrel_group(a):
    """Three drums on a pallet, one lying down. Ready-made cover."""
    p = a.part()
    pallet_(p)
    drum(p, TEAL, SIGN, c=(-.32, -.3, .145), r=rot(0, 0, 40)), drum(p, RUST, dents=True, lid=RUST, c=(.34, -.28, .145))
    drum(p, GREY, c=(-.45, .33, .45), r=rot(0, 90, 0))
    p.xf = p.xf
    a.budget = 5000


def pallet_(p):
    for i in range(7):
        p.box((-.6 + i * .2, 0, .132), (.14, 1.2, .024), TIMBER, .004, grain=1, uvoff=(i * .17, i * .29))
    for y in (-.53, 0, .53):
        p.box((0, y, .07), (1.34, .09, .1), TIMBER, .006, grain=0), p.box((0, y, .01), (1.34, .12, .02), TIMBER, .004, grain=0)
    p.col((-.67, -.6, 0), (.67, .6, .145))


@prop()
def pallet(a):
    """Timber pallet, 1.34 x 1.2 m."""
    pallet_(a.part())


def bottle(p, x, y, body, cap, h=1.35, r=.115):
    p.lathe([(r * .9, 0), (r, .02), (r, h - .22), (r * .86, h - .13), (r * .42, h - .06), (r * .4, h)], body, (x, y, 0), seg=14, cap0=True, worn=(0,))
    p.lathe([(r * 1.004, h - .42), (r * 1.004, h - .3)], cap, (x, y, 0), seg=14)
    p.cyl((x, y, h + .035), .024, .08, BRASS, seg=8), p.cyl((x, y + .04, h + .04), .014, .06, BRASS, (0, 1, 0), 6)
    wheel(p, (x, y, h + .095), (0, 0, 1), .042, PRED, 3, .008)


@prop()
def gas_bottles(a):
    """Two gas bottles chained to a trolley: oxygen and acetylene, with hoses."""
    p = a.part()
    bottle(p, -.135, 0, GREY, SIGN), bottle(p, .135, 0, PRED, HAZ, 1.2)
    for s in (-1, 1):
        p.tube(fillet([(s * .2, -.16, .06), (s * .2, -.17, 1.15), (s * .2, -.38, 1.35)], .12, 3), .014, TEAL, 7)
        p.cyl((s * .29, -.16, .1), .1, .05, RUB, (1, 0, 0), 14, .015), p.cyl((s * .29, -.16, .1), .05, .06, STEEL, (1, 0, 0), 10, .008)
    p.tube([(-.2, -.38, 1.35), (.2, -.38, 1.35)], .016, RUB, 7), p.tube([(-.3, -.16, .1), (.3, -.16, .1)], .012, STEEL, 6)
    p.box((0, -.02, .02), (.5, .32, .03), STEEL, .006)
    for z in (.5, .95):
        p.box((0, -.155, z), (.42, .03, .05), TEAL, .006), p.tube([(-.24, -.14, z), (-.25, .1, z - .01), (0, .135, z - .035), (.25, .1, z - .01), (.24, -.14, z)], .008, STEEL, 5)
    for x, m in ((-.135, TEAL), (.135, PRED)):
        p.tube(fillet([(x, .07, 1.3), (x, .2, 1.2), (x * .4, .22, .75), (x * 1.6, .17, .7), (x * 1.5, .1, 1.05)], .1, 3), .009, m, 6, wear=0)
    p.col((-.3, -.2, 0), (.3, .13, 1.4))


@prop()
def gas_bottle(a):
    """Single red gas bottle, 1.3 m. Can be made explosive."""
    p = a.part()
    bottle(p, 0, 0, PRED, HAZ, 1.2)
    p.col((-.11, -.11, 0), (.11, .11, 1.3))


@prop(ao=.3)
def toolbox(a):
    """Open cantilever toolbox with tools."""
    p = a.part()
    p.box((0, 0, .08), (.46, .22, .16), PRED, .01, skip="Z"), p.span((-.22, -.1, .12), (.22, .1, .125), RUB, bevel=0)
    for s in (-1, 1):
        p.box((0, s * .175, .225), (.44, .14, .05), PRED, .006), p.span(*sorted_box((-.21, s * .115, .245), (.21, s * .235, .252)), RUB, bevel=0)
        for x in (-.225, .225):
            p.tube([(x, s * .06, .1), (x, s * .16, .23)], .006, STEEL, 5, wear=.5)
        p.tube([(-.16, s * .15, .262), (.1, s * .2, .262)], .011, (BRASS, STEEL)[s > 0], 6)
        p.box((.14, s * .18, .262), (.09, .03, .02), STEEL, .004)
    p.tube(fillet([(-.2, 0, .14), (-.2, 0, .36), (.2, 0, .36), (.2, 0, .14)], .03, 2), .01, STEEL, 6)
    p.tube([(-.12, .02, .15), (.1, -.03, .2)], .014, TIMBER, 6), p.box((.13, -.036, .206), (.05, .1, .04), STEEL, .008, rot(0, -14, 0))
    p.col((-.23, -.24, 0), (.23, .24, .28))


@prop()
def cable_reel(a):
    """Timber cable reel lying on its rim, 1.1 m."""
    p = a.part()
    for s in (-1, 1):
        p.cyl((s * .33, 0, .55), .55, .06, TIMBER, (1, 0, 0), 20, .01)
        p.cyl((s * .37, 0, .55), .1, .03, STEEL, (1, 0, 0), 10, .006)
        for i in range(6):
            t = math.tau * i / 6
            p.bolt((s * .36, math.cos(t) * .28, .55 + math.sin(t) * .28), (s, 0, 0), .022)
    p.lathe([(.36, -.3), (.39, -.27), (.36, -.24), (.39, -.2), (.37, -.16), (.4, -.12), (.37, -.08), (.4, -.03), (.37, .02), (.4, .07), (.38, .12), (.41, .16), (.38, .21), (.4, .25), (.37, .3)], RUB, (0, 0, .55), (1, 0, 0), 18)
    p.tube(fillet([(.1, .39, .55), (.1, .43, .2), (.12, .55, .025), (.2, .95, .02), (-.1, 1.05, .02)], .15, 3), .02, RUB, 6)
    p.hull([(x, math.cos(t) * .55, .55 + math.sin(t) * .55) for x in (-.36, .36) for t in [math.tau * i / 12 for i in range(12)]])


@prop(ao=.4)
def cable_bundle(a):
    """Loose coils and tangle of dead cable on the floor, 1.2 m."""
    p = a.part()
    g = p.rng
    for k in range(5):
        r, z, cx, cy = g.uniform(.24, .34), .025 + k * .028, g.uniform(-.04, .04), g.uniform(-.04, .04)
        p.tube([(cx + math.cos(t) * r * 1.1, cy + math.sin(t) * r, z + .012 * math.sin(3 * t + k)) for t in [math.tau * i / 18 for i in range(18)]], .02, (RUB, RUB, PRED, RUB, HAZ)[k], 6, closed=True, wear=0)
    p.tube(fillet([(.3, 0, .1), (.5, .2, .02), (.75, .1, .02), (.8, -.3, .02), (.45, -.5, .02)], .15, 3), .02, RUB, 6, wear=0)
    p.tube(fillet([(-.3, .1, .13), (-.5, .35, .02), (-.3, .6, .02), (.1, .55, .02)], .15, 3), .02, RUB, 6, wear=0)
    for c in ((.45, -.5, .02), (.1, .55, .02)):
        p.cyl(c, .03, .1, BRASS, (1, .3, 0), 8)
