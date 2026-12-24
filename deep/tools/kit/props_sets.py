"""Ready-made groups: one model, a few shared materials, a reason to be there. Drop one where a room looks bare."""
from bits import *
from props_plant import flange

WALLSET = dict(SET, origin="floor, at the wall; the wall is the plane z = 0, everything stands in front of it (-Z)")


# -- tea break ----------------------------------------------------------------------------------------
@prop(**SET, sockets="2 x 1.8 m; node `glow` is the stove flame")
def set_tea_a(a):
    """Tea break on a crate: kettle still on the ring, three mugs, sandwiches, the paper. Three seats, one knocked over."""
    p, q = a.part(), a.part("glow")
    crate_lo(p, 0, 0, 0, .85, .6, .5)
    p.lathe([(.09, .51), (.10, .53), (.07, .545), (.03, .55)], BRASS, (-.24, .05, 0), seg=10), q.lathe([(.055, .552), (.06, .575), (.03, .59)], AMBER, (-.24, .05, 0), seg=8, cap1=True, wear=0)
    for i in range(3):
        t = TAU * i / 3
        p.box((-.24 + math.cos(t) * .075, .05 + math.sin(t) * .075, .565), (.02, .008, .07), STEEL, 0, rot(0, 0, math.degrees(t)))
    kettle_(p, -.24, .05, .60, r=200)
    cup(p, .05, .16, .505, "enamel_cream", 1), cup(p, .28, -.12, .505, "enamel_blue", 4), cup(p, .02, -.20, .505, "enamel_red", 2.4)
    dish(p, .23, .13, .505)
    for x, r in ((.21, 10), (.25, 60)):
        p.prism([(-.05, -.04), (.05, -.04), (-.05, .05)], .028, home("board"), .003, c=(x, .13, .535), r=rot(0, 0, r))
    flat(p, .02, .0, .507, .24, .33, NEWS, 200)
    crate_lo(p, .15, .85, 0, .48, .38, .40, 12), p.box((.15, .85, .425), (.42, .34, .05), home("plaid"), .015, rot(0, 0, 12))
    stool(p, -.80, -.25), stool(p, .55, -.72, 40, fallen=True)
    tin(p, -.45, .55, 0, 2), tin(p, -.36, .62, 0, 0, lid=False), tin(p, -.30, .50, .043, 3, m=rot(90, 0, 40), lid=False)
    hardhat(p, -.78, -.23, .45, ORANGE, 60)


@prop(**SET, sockets="2.1 x 2 m; marker `item` on the table")
def set_tea_b(a):
    """Cards on an upended cable reel. Somebody had the winning hand and left it face down."""
    p = a.part()
    p.cyl((0, 0, .72), .52, .05, TIMBER, seg=18, bevel=.008), p.cyl((0, 0, .025), .52, .05, TIMBER, seg=18, bevel=.008), p.lathe([(.24, .05), (.24, .70)], TIMBER, seg=12)
    p.lathe([(.07, .746), (0, .746)], RUB, seg=8)
    for i in range(6):
        t = TAU * i / 6
        p.rivet((math.cos(t) * .40, math.sin(t) * .40, .745), (0, 0, 1), .018)
    g = p.rng
    for (x, y, r), ks in (((.05, .30, 0), (0, 2, 1)), ((-.30, -.12, 118), (4, 4, 4, 4)), ((.28, -.16, 236), (1, 3, 3))):
        for i, k in enumerate(ks):
            with p.at((x, y, .748 + .001 * i), rot(0, 0, r)):
                flat(p, (i - 1) * .045, .004 * i, 0, .062, .088, PLAY[k], -8 * (i - 1))
    for i in range(5):
        flat(p, g.uniform(-.10, .10), g.uniform(-.10, .08), .748 + .001 * i, .062, .088, PLAY[(i * 2) % 5], g.uniform(0, 360))
    cup(p, .32, .22, .745, "enamel_red", .3), cup(p, -.36, .16, .745, "enamel_blue", 2.8), cup(p, -.02, -.40, .745, "enamel_cream", 4.6), dish(p, .40, .0, .745, "enamel_blue", .07)
    for i in range(4):
        p.cyl((.40 + .012 * i, .01 * i, .765), .004, .05, home("paper"), (1, i - 1.5, .1), 4, 0)
    p.lathe([(.045, 0), (.045, .20), (.030, .23), (.030, .25)], home("enamel_red"), (-.12, .40, .745), seg=9, cap1=True, wear=.2), p.lathe([(.036, .25), (.036, .29), (0, .295)], STEEL, (-.12, .40, .745), seg=8)
    stool(p, .10, .92), stool(p, -.80, -.42, 30), stool(p, .78, -.62, 75, fallen=True), crate_lo(p, -.98, .55, 0, .42, .36, .30, 20)
    bottle_(p, -.92, .52, .30), bottle_(p, -1.04, .60, .30, "enamel_blue", .034, .24), p.box((-.80, -.42, .465), (.30, .30, .03), home("plaid"), .012)
    a.marker("item", (0, 0, .76))
    p.hull([(math.cos(TAU * i / 10) * .52, math.sin(TAU * i / 10) * .52, z) for i in range(10) for z in (0, .74)])


@prop(**WALLSET, sockets="1.9 x 0.8 x 2 m")
def set_tea_c(a):
    """Tea corner against a wall: urn, shelf of tins and hanging mugs, the menu, the washing-up rota nobody obeys."""
    p = a.part()
    p.box((0, .33, .86), (1.7, .6, .04), OAK, .008, grain=0), p.box((0, .64, .80), (1.7, .02, .09), OAK, .004, grain=0)
    for x in (-.78, .78):
        for y in (.08, .58):
            p.box((x, y, .42), (.06, .06, .84), OAK, .008, grain=2, skip="zZ")
    p.box((0, .33, .25), (1.6, .5, .025), OAK, .004, grain=0)
    p.lathe([(.14, 0), (.15, .02), (.15, .34), (.13, .36), (.05, .40), (0, .41)], STEEL, (.55, .30, .88), seg=14, worn=(1, 3)), p.tube([(.55, .44, .96), (.55, .51, .96), (.55, .51, .92)], .012, BRASS, 6), p.box((.55, .49, .985), (.05, .012, .012), PRED, 0)
    dish(p, .55, .52, .88, "enamel_cream", .08)
    cup(p, .28, .42, .88, "enamel_blue", 1), cup(p, .18, .30, .88, "enamel_cream", 3), kettle_(p, -.05, .30, .88, "enamel_red", 160)
    for i in range(4):
        dish(p, -.40, .28, .88 + .014 * i, ("enamel_cream", "enamel_blue")[i % 2], .11)
    cup(p, -.40, .28, .935, "enamel_red", 2)
    p.box((-.68, .32, .925), (.26, .18, .09), home("board"), .006), tin(p, -.62, .48, .88, 2)
    crate_lo(p, -.45, .32, .265, .5, .38, .34, open_=True, col=False)
    for i in range(3):
        bottle_(p, -.58 + .13 * i, .32, .30, ("enamel_red", "enamel_blue", "clay")[i])
    p.lathe([(.15, 0), (.17, .28), (.18, .285), (.165, .27), (.14, .02), (0, .02)], STEEL, (.35, .33, .265), seg=12), p.blob((.35, .33, .50), .13, home("linen"), 1, .4, 2, (1, 1, .5), 3)
    p.box((-.1, .10, 1.45), (1.1, .2, .025), OAK, .005, grain=0)
    for x in (-.55, .35):
        p.prism([(0, 0), (.17, 0), (0, -.16)], .02, OAK, .003, "yz", (x, .005, 1.437))
    for i, k in enumerate((2, 2, 0, 1, 3)):
        tin(p, .30 - i * .115, .10 + .015 * (i % 2), 1.4625, k, .048, .13)
    book_row(p, -.33, .09, 1.4625, 5, .17, 3)
    for i, m in enumerate(("enamel_blue", "enamel_cream", "enamel_red", "enamel_blue")):
        with p.at((.25 - i * .2, .13, 1.355), rot(100, 0, 20 * (i % 2))):
            cup(p, 0, 0, -.05, m, 1.57)
        p.tube([(.25 - i * .2, .10, 1.44), (.25 - i * .2, .12, 1.385), (.25 - i * .2, .15, 1.395)], .004, BRASS, 4)
    with panel(p, (0, .004, 1.8)):
        pin(p, .62, -.12, .36, .50, MENU, 0), pin(p, -.05, .05, .27, .37, ROTA, -2), pin(p, .27, .08, .20, .20, DARTS, 3), pin(p, -.32, .02, .22, .22, DRAWING, 4)
    p.col((-.86, 0, 0), (.86, .66, .88))


# -- workbench in use ------------------------------------------------------------------------------------
def bench(p, w=2.0, d=.7, h=.9, shelf=True):
    for i in range(3):
        p.box((0, d * (i + .5) / 3 + .02, h - .03), (w, d / 3 - .006, .06), TIMBER, .008, grain=0, uvoff=(i * .2, i * .3))
    for x in (-1, 1):
        for y in (.10, d - .06):
            p.box((x * (w / 2 - .10), y, (h - .06) / 2), (.085, .085, h - .06), TIMBER, .008, grain=2, skip="zZ")
        p.box((x * (w / 2 - .10), d / 2 + .02, .22), (.05, d - .2, .07), TIMBER, .006, grain=1)
    p.box((0, d - .03, h - .11), (w - .3, .03, .10), TIMBER, .006, grain=0)
    if shelf:
        p.box((0, d / 2 + .02, .265), (w - .12, d - .16, .025), TIMBER, .005, grain=0)
    p.col((-w / 2, 0, 0), (w / 2, d + .02, h))


def spanner(p, x, y, z, L=.22, r=0, m=STEEL):
    with p.at((x, y, z), rot(0, 0, r)):
        p.box((0, 0, .005), (L * .11, L * .74, .009), m, .002)
        for s in (-1, 1):
            p.lathe([(L * .11, 0), (L * .11, .011), (L * .055, .011), (L * .055, 0)], m, (0, s * L * .42, 0), seg=6, wear=.5)


def hammer(p, x, y, z, r=0, L=.32):
    with p.at((x, y, z), rot(0, 0, r)):
        p.tube([(0, -L / 2, .015), (0, L / 2, .018)], .013, OAK, 5, radii=[1.2, .9]), p.box((0, L / 2 - .01, .02), (.12, .034, .034), STEEL, .006)


def vice(p, x, y, z, r=0):
    with p.at((x, y, z), rot(0, 0, r)):
        p.box((0, -.02, .025), (.16, .20, .05), TEAL, .01), p.box((0, -.05, .11), (.13, .10, .13), TEAL, .014), p.box((0, .07, .105), (.13, .05, .12), TEAL, .010)
        for y_ in (.008, .038):
            p.box((0, y_, .155), (.15, .012, .04), STEEL, .002)
        p.cyl((0, .16, .09), .013, .16, STEEL, (0, 1, 0), 7, .003), p.cyl((0, .22, .09), .008, .19, STEEL, (1, 0, .4), 5, 0)


def tray(p, x, y, z, w=.32, d=.22, r=0, m=GREY, seed=0):
    """Tray of nuts and small parts."""
    with p.at((x, y, z), rot(0, 0, r)):
        p.box((0, 0, .006), (w, d, .012), m, 0)
        for s in (-1, 1):
            p.box((0, s * d / 2, .022), (w, .010, .045), m, .002), p.box((s * w / 2, 0, .022), (.010, d, .045), m, .002)
        g = p.rng
        for i in range(9):
            p.cyl((g.uniform(-w * .4, w * .4), g.uniform(-d * .35, d * .35), .022), g.uniform(.012, .026), .018, (STEEL, BRASS)[i % 2], (g.uniform(-.4, .4), g.uniform(-.4, .4), 1), 6, 0)


@prop(**{**WALLSET}, sockets="2 x 0.75 x 1.7 m; node `lamp`, marker `light`, marker `item`")
def set_bench_a(a):
    """Workbench in the middle of a job: a pump coupling in pieces under the lamp, its drawing pinned above, tea on the only clear spot."""
    p, q = a.part(), a.part("lamp", (-.45, .35, 1.42))
    bench(p)
    z = .90
    vice(p, .78, .52, z, -6)
    p.box((-.12, .40, z + .004), (.80, .5, .008), home("canvas"), 0, rot(0, 0, 4))
    p.lathe([(.05, 0), (.15, 0), (.15, .05), (.10, .06), (.10, .16), (.05, .16)], RUST, (-.02, .40, z + .008), seg=14, worn=(1, 3)), p.lathe([(.05, 0), (.14, 0), (.14, .035), (.05, .035)], STEEL, (-.32, .34, z + .008), seg=14, worn=(1,))
    p.lathe([(.028, -.16), (.028, .16)], STEEL, (-.18, .56, z + .04), (1, .25, 0), 9, cap0=True, cap1=True)
    for i in range(6):
        p.cyl((.18 + .04 * (i % 3), .30 + .045 * (i // 3), z + .022), .012, .028, BRASS, seg=6, bevel=0)
    spanner(p, .34, .48, z, .26, 24), spanner(p, .40, .34, z, .20, 70), hammer(p, .20, .60, z, 80), tray(p, -.68, .50, z, r=-8)
    cup(p, -.72, .20, z, "enamel_blue", 5), tin(p, -.86, .28, z, 0, lid=False)
    for i in range(4):
        p.tube([(-.86 + .012 * (i % 2), .28 + .012 * (i // 2), z + .06), (-.87 + .03 * (i % 2), .27 + .035 * (i // 2), z + .19)], .006, (OAK, PRED)[i % 2], 4, wear=0)
    p.cyl((-.62, .10, z + .02), .06, .04, STEEL, seg=10), p.tube([(-.62, .10, z + .02), (-.62, .10, 1.40), (-.45, .34, 1.56)], .010, BRASS, 5), p.lathe([(.03, .13), (.05, .11), (.13, 0), (.122, 0), (.04, .10), (0, .10)], TEAL, (-.45, .35, 1.42), (-.1, -.1, 1), 12, worn=(2,)), q.blob((-.45, .35, 1.45), .04, WARM, 1)
    with panel(p, (0, .004, 1.42)):
        pin(p, .62, .05, .24, .33, NEWS, 2)
        pin(p, .20, .08, .16, .20, PHOTOS[1], -3), pin(p, -.12, .02, .26, .36, ROTA, 2)
    crate_lo(p, .45, .36, .28, .6, .42, .30, open_=True, col=False)
    for i in range(4):
        p.lathe([(.03, -.24), (.03, .24)], (STEEL, RUST)[i % 2], (.30 + .09 * i, .36, .56), (.1 * (i - 1), .2, 1), 7, cap1=True)
    p.lathe([(.14, 0), (.15, .30), (.155, .305), (.14, .29), (.13, .02), (0, .02)], STEEL, (-.40, .36, .28), seg=12), p.blob((-.40, .36, .54), .12, home("wool_blue"), 1, .4, 2, (1, 1, .6), 4)
    stool(p, -.15, 1.05)
    a.marker("light", (-.45, .38, 1.36)), a.marker("item", (.1, .45, .92))


@prop(**{**WALLSET}, sockets="2 x 0.75 x 1.9 m; node `lamp`, marker `light`, marker `item`")
def set_bench_b(a):
    """Radio repair bench: a set with its back off, coils, a soldering iron, valves in an egg box, a photograph where the eye rests."""
    p, q = a.part(), a.part("lamp")
    bench(p, 1.8)
    z = .90
    p.box((0, .42, z + .003), (1.2, .5, .006), home("felt"), 0)
    # radio, open back toward the operator
    for x, zz, w, h in ((-.30, .16, .02, .32), (.30, .16, .02, .32), (0, .01, .62, .02), (0, .31, .62, .02)):
        p.box((x, .24, z + zz), (w, .26, h), OAK, .005, grain=0)
    p.box((0, .13, z + .16), (.60, .012, .30), home("canvas"), 0), p.box((0, .24, z + .06), (.52, .20, .06), STEEL, .004)
    for i in range(5):
        x = -.2 + .1 * i
        p.lathe([(.020, 0), (.022, .05), (.014, .075), (0, .08)], (GLASS, BRASS)[i % 2], (x, .25, z + .09), seg=7), p.cyl((x + .05, .20, z + .11), .018, .05, BRASS, seg=7, bevel=.002)
    for i in range(6):
        p.tube([(-.22 + .08 * i, .33, z + .08), (-.2 + .07 * i, .42, z + .05), (-.26 + .1 * i, .48, z + .012)], .004, (PRED, RUB, HAZ)[i % 3], 3, caps=False, wear=0)
    p.lathe([(.05, 0), (.05, .02), (.02, .03), (.02, .06)], STEEL, (.52, .42, z), seg=9), p.tube([(.52, .42, z + .06), (.52, .56, z + .10), (.52, .62, z + .07)], .010, OAK, 5, radii=[.4, 1, 1])
    p.box((-.55, .46, z + .02), (.26, .16, .04), home("board"), .008)
    for i in range(6):
        q.lathe([(.012, 0), (.014, .03), (.004, .045), (0, .046)], AMBER if i == 2 else GLASS, (-.64 + .09 * (i % 3), .42 + .08 * (i // 3), z + .035), seg=6)
    spanner(p, .28, .58, z + .006, .14, 60), tray(p, .74, .24, z, .22, .30), cup(p, -.76, .28, z, "enamel_cream", 2)
    with p.at((-.62, .20, z)):  # photo
        with p.at((0, 0, .09), rot(12, 0, 0)), panel(p, (0, 0, 0)):
            p.box((0, 0, 0), (.15, .185, .012), OAK, .003), pin(p, 0, 0, .125, .158, PHOTOS[0], 0, .008, False)
    p.box((0, .10, 1.52), (1.6, .2, .025), OAK, .005, grain=0)
    for x in (-.7, .7):
        p.prism([(0, 0), (.17, 0), (0, -.16)], .02, OAK, .003, "yz", (x, .005, 1.507))
    book_row(p, .72, .09, 1.5325, 7, .2, 2)
    for i in range(4):
        p.box((.30 - i * .19, .11, 1.5325 + .055), (.17, .15, .11), (GREY, TEAL, GREY, PRED)[i], .006), p.box((.30 - i * .19, .188, 1.5325 + .05), (.08, .004, .035), home("paper"), 0)
    for i in range(3):  # reels of wire
        p.lathe([(.05, 0), (.05, .008), (.028, .008), (.028, .062), (.05, .062), (.05, .07)], (BRASS, PRED, home("rope"))[i], (-.50 - i * .115, .10, 1.5325), seg=9, cap1=True)
    q.cyl((0, .16, 1.48), .012, .9, WARM, (1, 0, 0), 6, .002), p.box((0, .15, 1.498), (1.0, .05, .015), CREAM, 0)
    with panel(p, (0, .004, 1.25)):
        pin(p, .55, .04, .30, .42, CROSS, -2), pin(p, .22, .06, .30, .19, POSTCARD, 3)
    stool(p, .1, 1.05), p.box((-.45, .36, .45), (.5, .36, .34), home("leather"), .015), p.box((.35, .36, .42), (.44, .36, .28), GREY, .012)
    a.marker("light", (0, .3, 1.42)), a.marker("item", (.25, .5, .92))


# -- bunk with belongings --------------------------------------------------------------------------------
def cot(p, w=.9, L=2.0, h=.45, m=CREAM):
    """Iron bedstead along the wall, back edge at y = 0."""
    for x in (-1, 1):
        for y in (.04, w - .04):
            p.tube([(x * L / 2, y, 0), (x * L / 2, y, .95 if x > 0 else .72)], .022, m, 6, wear=.3)
        z1 = .95 if x > 0 else .72
        p.tube([(x * L / 2, .04, z1), (x * L / 2, w - .04, z1)], .022, m, 6, wear=.3)
        for k in range(3):
            y = .04 + (w - .08) * (k + 1) / 4
            p.tube([(x * L / 2, y, h), (x * L / 2, y, z1)], .010, m, 4, caps=False)
    for y in (.04, w - .04):
        p.box((0, y, h - .04), (L, .03, .06), m, .005)
    p.box((0, w / 2, h - .05), (L - .02, w - .08, .02), STEEL, 0)
    p.box((0, w / 2, h + .045), (L - .06, w - .06, .13), home("stripe"), .035)
    p.col((-L / 2 - .03, 0, 0), (L / 2 + .03, w, h + .12))


def cover(p, x0, x1, w, z, mat, seed=0, drop=.30, mess=.02, t=.015):
    """Blanket over the bed from x0 to x1, falling over the open side."""
    def f(s, r):
        x = x0 + (x1 - x0) * s
        y = .03 + (w + drop) * r
        over = max(0, y - w - .01)
        return x + mess * 2 * n3(r * 4, s * 2, seed), min(y, w + .02 + over * .10) + .012 * math.sin(x * 14 + seed) * (over > 0), z + mess * n3(x * 4, y * 5, seed) * 2.2 - over * .96
    sheet(p, f, 12, 9, mat, abs(x1 - x0), w + drop, t=t)


@prop(**{**WALLSET}, sockets="2.1 m of wall, 0.95 m deep; head at +X; marker `item` on the shelf")
def set_bunk_a(a):
    """Somebody's corner, kept nicely: made bed, slippers square, books, drawings from home, a plant doing its best."""
    p = a.part()
    cot(p)
    cover(p, -1.0, .45, .9, .588, home("plaid"), 1, .30, .008), cover(p, .40, .62, .9, .598, home("linen"), 2, .26, .006)
    with p.soft():
        p.blob((.76, .44, .62), .26, home("linen"), 3, .1, 2, (.62, 1.05, .32), 3)
    p.box((-.72, .48, .625), (.34, .5, .07), home("wool_blue"), .025)
    p.box((.2, .10, 1.30), (1.2, .2, .025), OAK, .005, grain=0)
    for x in (-.3, .7):
        p.prism([(0, 0), (.17, 0), (0, -.16)], .02, OAK, .003, "yz", (x, .005, 1.287))
    book_row(p, .76, .09, 1.3125, 8, .2, 4)
    p.lathe([(.05, 0), (.065, .10), (.07, .10), (.06, .085), (0, .085)], home("clay"), (.30, .10, 1.3125), seg=9)
    from props_vance import leaf
    for i in range(7):
        leaf(p, (.30, .10, 1.40), i * 2.4, .20 + .03 * (i % 3), .06, home("leaf" if i % 3 else "leaf_pale"), 1.2)
    cup(p, .08, .10, 1.3125, "enamel_red", 4), tin(p, -.08, .10, 1.3125, 2)
    with p.at((-.24, .08, 1.3125 + .09), rot(12, 0, 0)), panel(p, (0, 0, 0)):
        p.box((0, 0, 0), (.15, .185, .012), OAK, .003), pin(p, 0, 0, .125, .158, PHOTOS[3], 0, .008, False)
    with panel(p, (0, .004, 1.0)):
        pin(p, .20, .02, .30, .30, DRAWING, -2), pin(p, -.12, .05, .13, .165, PHOTOS[1], 4), pin(p, -.30, .0, .13, .165, PHOTOS[0], -3), pin(p, .52, .04, .26, .165, POSTCARD, 3), pin(p, .52, .70, .27, .37, MAG, 1)
    boots(p, -.62, 1.02, 0, 0), case_(p, .30, .50, 0, .60, .40, .20, "leather", 0, True)
    p.box((-.42, .52, .14), (.46, .40, .26), GREY, .014)
    garment(p, -1.22, .10, 1.62, .46, .72, home("knit_cream"), 2), p.box((-1.22, .02, 1.66), (.30, .03, .06), OAK, .005, grain=0), p.tube([(-1.22, .03, 1.66), (-1.22, .09, 1.64), (-1.22, .10, 1.68)], .008, BRASS, 5)
    a.marker("item", (.08, .12, 1.32))


@prop(**{**WALLSET, "budget": 6800}, sockets="2.1 m of wall, 1.6 m deep; head at +X; marker `item` on the bed")
def set_bunk_b(a):
    """Left in the middle of the night: covers thrown back, one boot, a lamp knocked over, a letter half read."""
    bunk_left(a)


@prop(**{**WALLSET, "budget": 6800}, sockets="as set_bunk_b")
def late_bunk(a):
    """ONLY AFTER THE TRUTH IS OUT. set_bunk_b, but the letter, the magazine and the drawing are the ones about the heart, the breathing ceiling and the smiling island."""
    bunk_left(a, LATE_DRAWING, LATE_LETTER, LATE_MAG)


def bunk_left(a, DRAWING=DRAWING, LETTER=LETTER, MAG=MAG):
    p = a.part()
    cot(p, m=GREY)

    def thrown(s, r):
        x, y = -.86 + .98 * s, .06 + 1.45 * r
        heap = .16 * math.exp(-((x + .55) / .28) ** 2) * math.exp(-((y - .5) / .35) ** 2)
        over = max(0, y - .93)
        return x + .07 * n3(r * 5, s * 3, 2) - .25 * over, min(y, .95 + over * .55), max(.015, .615 + heap + .05 * abs(n3(x * 5, y * 6, 4)) - min(over * 1.2, .56))
    sheet(p, thrown, 14, 14, home("wool_blue"), 1.05, 1.5, t=.018)
    cover(p, .05, .65, .9, .600, home("linen"), 7, .12, .02)
    with p.soft():
        p.blob((.70, .60, .64), .26, home("linen"), 3, .22, 2, (.8, .95, .36), 9, r_=rot(8, -18, 25))
    flat(p, .30, .55, .640, .26, .165, LETTER, 200), flat(p, .20, 1.25, .004, .25, .34, MAG, 150), flat(p, -.30, 1.42, .004, .13, .165, PHOTOS[0], 215)
    boots(p, .62, 1.15, 0, 30, fallen=True)
    crate_lo(p, 1.30, .26, 0, .46, .42, .48), book(p, 1.34, .24, .48, 3, 20), book(p, 1.33, .25, .51, 6, -8), cup(p, 1.18, .36, .48, "enamel_cream", 1), p.lathe([(.022, 0), (.024, .13), (.036, .16), (.036, .19)], PRED, (1.05, .72, .036), (1, .6, 0), 8, cap0=True, cap1=True)
    garment(p, .35, .10, 1.78, .50, .85, home("canvas"), 4), garment(p, -.35, .10, 1.74, .40, .95, home("wool_blue"), 6, False, True)
    p.box((0, .02, 1.80), (1.3, .03, .08), OAK, .005, grain=0)
    for x in (-.35, .0, .35):
        p.tube([(x, .03, 1.80), (x, .09, 1.77), (x, .10, 1.82)], .008, BRASS, 5)
    hardhat(p, 0, .13, 1.70, ORANGE, 0, 78)
    with panel(p, (0, .004, 1.18)):
        pin(p, .82, .0, .14, .175, PHOTOS[2], 5), pin(p, .82, .28, .30, .30, DRAWING, -7), pin(p, -.80, .05, .27, .18, BIRTHDAY, 3)
    duffel(p, -.55, .46, 0, .72, .17, "canvas", 6)
    a.marker("item", (.30, .55, .64))


# -- evacuated luggage -------------------------------------------------------------------------------------
@prop(**SET, sockets="2 x 1.3 m; low cover; marker `item`")
def set_luggage_a(a):
    """Suitcases stacked by a queue that never moved: labels tied on, a teddy on top."""
    p = a.part()
    p.max_angle = 75
    case_(p, 0, 0, 0, .78, .50, .24, "leather", 4, True), case_(p, .03, .02, .24, .68, .44, .20, "wool_blue", -9, True), case_(p, -.04, 0, .44, .55, .38, .17, "canvas", 14, True)
    case_(p, .64, .16, 0, .62, .44, .20, "enamel_red", 84), case_(p, -.66, .10, 0, .58, .40, .19, "board", 70), case_(p, -.90, .16, 0, .50, .36, .17, "leather", 78, tilt=7)
    duffel(p, .10, .60, 0, .78, .17, "canvas", -12), duffel(p, -.62, .62, 0, .60, .14, "wool_blue", 24)
    with p.at((-.02, .0, .612), rot(-4, 0, 20)):
        teddy(p)
    hardhat(p, .16, .60, .27, CREAM, 40), book(p, .70, .62, 0, 1, 30), flat(p, .48, .82, .004, .13, .165, PHOTOS[0], 160)
    for x, y, z in ((.30, .27, .10), (.66, .30, .42)):
        p.tube([(x, y, z + .05), (x + .02, y + .03, z - .02)], .003, ROPE, 3, wear=0), p.box((x + .02, y + .035, z - .05), (.05, .004, .08), home("paper"), 0, rot(6, 8, 0))
    a.marker("item", (.68, .62, .06))
    p.col((-1.0, -.28, 0), (.80, .30, .5))


@prop(**SET, sockets="3 x 2 m of floor; no collision on the small things; marker `item`")
def set_luggage_b(a):
    """One case burst open in the rush: shirts, shoes, a framed photo, a trail toward the door (-Z)."""
    p = a.part()
    # open case: base and lid
    for y, tilt, z in ((-.05, 0, 0), (-.27, 100, .02)):
        with p.at((0, y, z), rot(tilt, 0, 0)):
            c = 0 if not tilt else .22
            p.box((0, c, .008), (.72, .44, .016), home("leather"), .003), p.box((0, c, .018), (.70, .42, .004), home("stripe"), 0, skip="z")
            for s in (-1, 1):
                p.box((s * .352, c, .06), (.016, .44, .11), home("leather"), .003), p.box((0, c + s * .212, .06), (.70, .016, .11), home("leather"), .003)
    g = p.rng

    def rag(x, y, z, w, d, m, r, seed, lift=.05):
        with p.at((x, y, z), rot(0, 0, r)):
            sheet(p, lambda s, t: ((s - .5) * w * (1 + .2 * n3(t * 3, seed, 0)), (t - .5) * d * (1 + .2 * n3(s * 3, seed, 5)), .012 + lift * max(0, .3 + n3(s * 3.1, t * 3.1, seed) * 1.6) * math.sin(math.pi * s) * math.sin(math.pi * t) * 2), 8, 8, home(m), w, d, two=False)
    rag(.05, .0, .03, .62, .40, "linen", 8, 1, .06), rag(-.12, .30, .0, .60, .5, "stripe", 30, 2), rag(.55, .55, 0, .55, .62, "knit_rust", -20, 3), rag(-.6, .75, 0, .5, .46, "wool_blue", 70, 4), rag(.15, 1.25, 0, .4, .5, "linen", -50, 5), rag(-.15, -.0, .09, .34, .3, "plaid", 50, 6, .1)
    boots(p, .85, .10, 0, 60, "leather", True)
    with p.at((-.45, .15, .02), rot(-90, 0, 30)), panel(p, (0, 0, 0)):
        p.box((0, 0, 0), (.15, .185, .012), OAK, .003), pin(p, 0, 0, .125, .158, PHOTOS[3], 0, .008, False)
    for i, (x, y, r) in enumerate(((.35, .95, 20), (-.25, 1.02, 70), (.62, 1.35, -30))):
        flat(p, x, y, .005, *((.26, .165), (.13, .165), (.2, .28))[i], (LETTER, PHOTOS[1], CROSS)[i], r)
    case_(p, -.95, -.15, 0, .55, .38, .18, "enamel_red", 30, True), duffel(p, .85, -.35, 0, .7, .16, "canvas", -35), p.lathe([(.03, 0), (.034, .05), (.02, .08), (.02, .10)], home("enamel_blue"), (.35, .32, .03), (1, .3, 0), 7, cap1=True)
    a.marker("item", (-.45, .15, .05))
    p.col((-.37, -.32, 0), (.37, .18, .14)), p.col((-1.25, -.36, 0), (-.68, .08, .18))


@prop(**{**WALLSET, "budget": 8500}, sockets="2.2 m of wall, 0.9 m deep")
def set_luggage_c(a):
    """Bench by the lift with everyone's bags under and on it, coats left hanging, one hat too many."""
    p = a.part()
    for y in (.16, .30, .44):
        p.box((0, y, .45), (2.1, .125, .035), OAK, .006, grain=0)
    for x in (-.9, 0, .9):
        p.box((x, .30, .22), (.06, .40, .43), GREY, .006)
    case_(p, .55, .32, .47, .60, .40, .18, "leather", 0, lo=True), duffel(p, -.10, .30, .468, .66, .15, "wool_blue", 5), case_(p, -.72, .30, .47, .50, .34, .18, "canvas", 0, True, lo=True), case_(p, -.70, .30, .65, .36, .28, .13, "enamel_red", 10, True, lo=True)
    case_(p, .48, .36, 0, .62, .38, .2, "board", 3, lo=True), case_(p, -.35, .36, 0, .56, .36, .2, "leather", -4, lo=True), duffel(p, .30, .78, 0, .8, .17, "canvas", 8), boots(p, -.75, .70, 0, 10)
    p.box((0, .02, 1.72), (2.0, .03, .10), OAK, .006, grain=0)
    for i in range(6):
        x = -.85 + i * .34
        p.tube([(x, .03, 1.72), (x, .09, 1.68), (x, .10, 1.73)], .008, BRASS, 5)
    garment(p, -.85, .11, 1.70, .50, 1.0, home("wax"), 1), garment(p, -.17, .11, 1.70, .48, .80, home("wool_blue"), 3), garment(p, .51, .11, 1.70, .52, .95, home("canvas"), 5)
    hardhat(p, .17, .14, 1.62, ORANGE, 0, 78), hardhat(p, .85, .14, 1.62, CREAM, 0, 78), hardhat(p, -.51, .14, 1.62, PRED, 0, 78)
    with panel(p, (0, .004, 1.25)):
        pin(p, .68, .0, .28, .21, LOST, 3), pin(p, -.35, .05, .2, .2, DARTS, -4)
    p.col((-1.05, 0, 0), (1.05, .5, .65))


# -- crew noticeboard ------------------------------------------------------------------------------------
NB = dict(SET, budget=2000, origin="centre of the board, on the wall; hang it with the origin 1.5 m up", ao=.3)


@prop(**NB, sockets="1.7 x 1.3 m, shelf below; marker `item`")
def set_notices_a(a):
    """Crew noticeboard: rota, darts league, photographs, a child's drawing, a lost boot."""
    notices(a)


@prop(**NB, sockets="as set_notices_a")
def late_notices(a):
    """ONLY AFTER THE TRUTH IS OUT. The crew noticeboard with the smiling island, the heart letter and the breathing ceiling on it."""
    notices(a, LATE_DRAWING, LATE_LETTER, LATE_MAG)


LOOSE = dict(SET, budget=60, ao=.2, yaw=0)


@prop(**{**LOOSE, "origin": "the paper's centre, on the surface it lies on; top edge to -Z"}, sockets="0.26 x 0.17 m")
def late_letter(a):
    """ONLY AFTER THE TRUTH IS OUT. Letter home: everyone is dreaming of the big heart."""
    flat(a.part(), 0, 0, .003, .26, .1625, LATE_LETTER)


@prop(**{**LOOSE, "origin": "the paper's centre, on the wall"}, sockets="0.3 x 0.3 m")
def late_drawing(a):
    """ONLY AFTER THE TRUTH IS OUT. Child's drawing of dad's island. It is smiling."""
    p = a.part()
    with panel(p, (0, .002, 0)):
        pin(p, 0, 0, .30, .30, LATE_DRAWING)


@prop(**{**LOOSE, "origin": "the paper's centre, on the wall"}, sockets="0.27 x 0.37 m")
def late_magazine(a):
    """ONLY AFTER THE TRUTH IS OUT. Magazine cover: is your ceiling breathing?"""
    p = a.part()
    with panel(p, (0, .002, 0)):
        pin(p, 0, 0, .27, .37, LATE_MAG)


def notices(a, DRAWING=DRAWING, LETTER=LETTER, MAG=MAG):
    p = a.part()
    board(p, -.8, .8, -.45, .55)
    with panel(p, (0, .021, .05)):
        for x, y, w, h, b, r in ((-.60, .20, .30, .41, ROTA, -1), (-.60, -.28, .24, .24, DARTS, 3), (-.27, .28, .30, .30, DRAWING, 2), (-.30, -.06, .14, .175, PHOTOS[2], -5), (-.14, -.12, .14, .175, PHOTOS[1], 4), (-.30, -.31, .27, .175, POSTCARD, -2),
                                (.08, .16, .28, .385, NEWS, 1), (.10, -.25, .30, .225, LOST, -3), (.42, .30, .28, .185, BIRTHDAY, 4), (.42, .03, .27, .17, LETTER, -2), (.40, -.24, .14, .175, PHOTOS[0], 6), (.64, .10, .20, .275, CROSS, 2), (.62, -.24, .19, .26, MAG, -4), (.68, .36, .10, .14, PLAY[0], 12)):
            pin(p, x, y, w, h, b, r, .003 + .002 * (len(p.faces) % 3))
        p.tube([(-.56, .0, .03), (-.35, .02, .012), (-.20, .0, .03)], .002, PRED, 3, wear=0)
    p.box((0, .08, -.52), (1.6, .14, .022), OAK, .004, grain=0)
    cup(p, .55, .09, -.509, "enamel_blue", 1)
    for i in range(3):
        p.tube([(.55, .09, -.49), (.55 + .03 * math.cos(i * 2), .09 + .03 * math.sin(i * 2), -.36)], .005, (HAZ, PRED, OAK)[i], 4, wear=0)
    tin(p, -.60, .08, -.509, 2), book(p, -.2, .08, -.509, 5, 80), p.box((.22, .09, -.49), (.18, .10, .04), PRED, .008)
    a.marker("item", (.0, .10, -.49))


@prop(**NB, sockets="2.1 x 1.3 m with telephone; node `lamp` is the call light; marker `item`")
def set_notices_b(a):
    """Shift office wall: telephone, key hooks, clock stopped at nine, clipboards and the menu."""
    p, q = a.part(), a.part("lamp")
    board(p, -.35, .95, -.40, .55, m=home("felt"))
    with panel(p, (0, .021, .05)):
        for x, y, w, h, b, r in ((-.74, .18, .30, .41, ROTA, 1), (-.42, .20, .28, .385, NEWS, -2), (-.74, -.27, .28, .21, LOST, 2), (-.42, -.25, .27, .17, LETTER, 4), (-.10, .30, .24, .24, DARTS, -3), (-.10, .0, .27, .18, BIRTHDAY, 2), (.14, .20, .14, .175, PHOTOS[3], 3), (.12, -.26, .24, .24, DRAWING, -4), (-.16, -.27, .14, .175, PHOTOS[0], -6)):
            pin(p, x, y, w, h, b, r, .003 + .002 * (len(p.faces) % 3))
    # telephone
    p.box((-.78, .06, -.02), (.24, .12, .34), RUB, .016), p.lathe([(.075, 0), (.075, .012), (.05, .02), (0, .02)], CREAM, (-.78, .12, .03), (0, 1, 0), 14, worn=(1,))
    for i in range(8):
        t = TAU * i / 10 + .6
        p.lathe([(.010, 0), (0, .001)], RUB, (-.78 + math.cos(t) * .055, .137, .03 + math.sin(t) * .055), (0, 1, 0), 5)
    p.tube([(-.93, .10, .13), (-.945, .15, .10), (-.945, .15, -.06), (-.93, .10, -.10)], .020, RUB, 6, radii=[1.7, .9, .9, 1.7]), p.tube([(-.93, .10, -.11), (-.95, .10, -.32), (-.86, .08, -.40), (-.78, .06, -.20)], .007, RUB, 4, wear=0)
    q.lathe([(.018, 0), (.015, .018), (0, .024)], RED, (-.70, .12, -.14), (0, 1, 0), 7)
    p.lathe([(.17, 0), (.18, .02), (.18, .045), (.16, .055), (.155, .04), (0, .04)], home("enamel_cream"), (-.78, 0, .42), (0, 1, 0), 18, wear=.1)
    for i in range(12):
        t = TAU * i / 12
        p.box((-.78 + math.sin(t) * .13, .042, .42 + math.cos(t) * .13), (.008, .003, .022), RUB, 0, rot(0, math.degrees(t), 0))
    p.box((-.78 + .045, .046, .42), (.09, .003, .014), RUB, 0), p.box((-.78, .046, .42 + .055), (.010, .003, .11), RUB, 0)
    p.box((.30, .015, -.52), (1.2, .03, .10), OAK, .004, grain=0)
    for i in range(8):
        x = -.22 + i * .15
        p.tube([(x, .03, -.50), (x, .055, -.52), (x, .06, -.495)], .004, BRASS, 4)
        if i not in (2, 6):
            p.box((x, .055, -.575), (.026, .004, .06), BRASS, 0, rot(0, 6 * (-1) ** i, 0)), p.box((x, .056, -.625), (.05, .005, .05), (PRED, CREAM, TEAL)[i % 3], 0, rot(0, 6 * (-1) ** i, 0))
    a.marker("item", (.7, .06, -.6))


# -- tool wall ---------------------------------------------------------------------------------------------
@prop(**{**SET, "ao": .3, "origin": "centre, on the wall; hang it with the origin 1.6 m up"}, sockets="2.4 x 1.3 m; marker `item` on an empty hook")
def set_tools_a(a):
    """Tool wall: spanners by size, hammers, saws, a brace, coils. One outline is empty."""
    p = a.part()
    board(p, -1.2, 1.2, -.6, .6, m=TEAL, trim=STEEL)
    with panel(p, (0, .022, 0)):
        p.box((0, .47, .015), (2.2, .035, .03), OAK, .004), p.box((0, -.10, .015), (2.2, .035, .03), OAK, .004)
        for i in range(9):
            L = .36 - .024 * i
            spanner(p, -1.05 + i * .085, .44 - L / 2, .012, L, 0)
        for i in range(3):
            hammer(p, -.18 + i * .15, .30, .015, 0, .38 - .05 * i)
        for x, L in ((.42, .5), (.42, .0)):
            if L:
                p.prism([(-.22, .02), (.24, -.02), (.24, -.05), (-.22, -.12)], .005, STEEL, 0, "xy", (x + .06, .36, .02)), p.prism([(-.10, -.07), (.02, -.07), (.02, .07), (-.06, .08), (-.10, .02)], .025, OAK, .005, "xy", (x - .22, .31, .02))
        p.prism([(-.24, .02), (.22, .02), (.22, -.03), (-.24, -.05)], .005, RUST, 0, "xy", (.50, .10, .02)), p.box((.24, .09, .025), (.08, .12, .025), OAK, .008)
        for i in range(4):  # chisels, drivers
            x = .85 + i * .075
            p.tube([(x, .22, .02), (x, .36, .02)], .007, STEEL, 4), p.cyl((x, .41, .02), .015, .11, (PRED, HAZ, OAK, PRED)[i], (0, 1, 0), 6, .003)
        # lower row
        for i, (r, m) in enumerate(((.13, RUB), (.11, ROPE), (.12, PRED))):
            for k in range(3):
                p.tube([(-.98 + i * .30 + math.cos(t) * r * (1 - .1 * k), -.30 + math.sin(t) * r, .02 + .02 * k) for t in [TAU * j / 11 for j in range(11)]], .012, m, 4, closed=True, wear=0)
        p.box((-.08, -.34, .012), (.05, .36, .012), RUST, .003, rot(0, 0, 0)), p.box((-.08, -.17, .02), (.16, .05, .03), RUST, .006)  # wrench
        p.tube([(.12, -.16, .02), (.12, -.26, .02), (.22, -.26, .02), (.22, -.38, .02), (.12, -.38, .02), (.12, -.50, .02)], .012, STEEL, 5), p.blob((.12, -.15, .025), .03, OAK, 1)  # brace
        for s in (-1, 1):  # shears
            p.tube([(.42 + s * .05, -.52, .02), (.42 + s * .035, -.36, .02), (.42 - s * .02, -.20, .02)], .012, PRED, 4, radii=[1, 1, .5])
        # empty outline of the big wrench
        for x0, y0, x1, y1 in ((.62, -.50, .62, -.22), (.68, -.50, .68, -.22), (.62, -.50, .68, -.50), (.56, -.22, .62, -.22), (.68, -.22, .74, -.22), (.56, -.22, .56, -.14), (.74, -.22, .74, -.14), (.56, -.14, .74, -.14)):
            p.box(((x0 + x1) / 2, (y0 + y1) / 2, .002), (abs(x1 - x0) + .008, abs(y1 - y0) + .008, .002), CREAM, 0, skip="z")
        p.box((.98, -.34, .06), (.28, .34, .12), GREY, .012), pin(p, .98, -.32, .20, .20, DARTS, 0, .124, False)
    p.box((0, .10, -.66), (2.3, .20, .025), OAK, .005, grain=0)
    for i in range(5):
        tin(p, -.95 + i * .13, .10, -.647, i, lid=i % 2 == 0)
    tray(p, .25, .11, -.647, .4, .15), p.lathe([(.05, 0), (.055, .10), (.02, .13), (.004, .20)], home("enamel_red"), (.62, .10, -.647), seg=9), hardhat(p, .95, .11, -.647, ORANGE, 20)
    a.marker("item", (-.65, .06, -.34))


@prop(**{**WALLSET}, sockets="2 m of wall, 0.6 m deep; marker `item`")
def set_tools_b(a):
    """Long tools in a rack: shovels, picks, bars and a drill steel, helmets on pegs, lamps on charge."""
    p, q = a.part(), a.part("glow")
    for z in (.35, 1.25):
        p.box((0, .06, z), (1.9, .10, .06), TIMBER, .008, grain=0)
        for i in range(8):
            p.box((-.86 + i * .245, .16, z), (.045, .12, .05), TIMBER, .005, grain=1)
    for i in range(3):  # shovels
        x = -.735 + i * .245
        p.tube([(x, .18, .32), (x, .14, 1.40)], .017, OAK, 6), p.box((x, .14, 1.42), (.13, .03, .03), OAK, .008)
        vs = [(x + u * .115 * (1 - .5 * max(0, v - .6) / .4), .19 + .03 * (1 - u * u) - .02 * v, .34 - .33 * v) for v in (0, .5, .8, 1) for u in (-1, 0, 1)]
        f = [(j * 3 + k, j * 3 + k + 1, j * 3 + k + 4, j * 3 + k + 3) for j in range(3) for k in range(2)]
        p.mesh(vs, f, STEEL, None, .5), p.mesh(vs, [c[::-1] for c in f], STEEL, None, .5)
    for i in range(2):  # picks
        x = .0 + i * .245
        p.tube([(x, .18, .06), (x, .15, 1.0)], .02, OAK, 6, radii=[.9, 1.1]), p.tube([(x - .27, .16, .90), (x - .1, .15, .99), (x + .1, .15, .99), (x + .27, .16, .90)], .022, RUST, 5, radii=[.25, 1, 1, .3])
    for i in range(2):
        x = .49 + i * .245
        p.tube([(x, .20, .02), (x, .14, 1.6 - .15 * i)], .015, (STEEL, RUST)[i], 6)
    for i in range(4):
        x = -.72 + i * .48
        p.tube([(x, 0, 1.62), (x, .10, 1.64)], .012, OAK, 5), hardhat(p, x, .14, 1.60, (TEAL, CREAM, ORANGE, PRED)[i], 0, 72)
    p.box((.0, .06, 1.95), (1.0, .12, .16), GREY, .012)
    for i in range(6):
        x = -.40 + i * .16
        p.lathe([(.035, 0), (.045, .05), (.045, .06)], BRASS, (x, .11, 1.95), (0, 1, 0), 8), q.lathe([(.034, .055), (0, .062)], (WARM, GLASS)[i in (1, 4)], (x, .11, 1.95), (0, 1, 0), 8)
    coil = [(-1.05 + math.cos(t) * .16, .10 + .03 * (k % 3), .85 + math.sin(t) * .20) for k, t in enumerate([TAU * j / 10 for j in range(31)])]
    p.tube(coil, .018, ROPE, 5, wear=0), p.tube([(-1.05, 0, 1.05), (-1.05, .16, 1.07)], .012, STEEL, 5)
    p.lathe([(.15, 0), (.17, .28), (.175, .285), (.16, .27), (.14, .02), (0, .02)], STEEL, (1.05, .26, 0), seg=12), p.blob((1.05, .26, .22), .13, ROCK, 1, .4, 2, (1, 1, .5), 3)
    a.marker("item", (.49, .3, .8))
    p.col((-.98, 0, 0), (.95, .30, 1.3))
