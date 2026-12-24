"""Consoles, boards, benches and engines."""
from fittings import *


def case(p, prof, w, mat, x=0, bevel=.014, tess=None, caps=None):
    """Extrude a (y, z) profile across X; optional end cheeks a little proud."""
    p.prism(prof, w, mat, bevel, "yz", (x, 0, 0), tess=tess)
    if caps:
        for s in (-1, 1):
            cy, cz = sum(a for a, _ in prof) / len(prof), sum(b for _, b in prof) / len(prof)
            big = [(cy + (y - cy) * 1.03, max(0, cz + (z - cz) * 1.03)) for y, z in prof]
            p.prism(big, .04, caps, .01, "yz", (x + s * (w / 2 + .015), 0, 0))


@prop(sockets="stand 0.6 m in front (-Z); screen centre 1.28 m", budget=8000)
def console(a):
    """Control desk, 1.8 m wide: sloped board, two screens, gauges, a guarded key and a phone. Node `screens` can be swapped or hidden."""
    p = a.part()
    prof = [(.34, 0), (.34, .1), (.26, .16), (.26, .7), (.42, .8), (.42, .86), (.0, 1.02), (-.08, 1.06), (-.18, 1.52), (-.36, 1.52), (-.36, 0)]
    case(p, prof, 1.76, TEAL, tess=(0, 0, .6), caps=GREY)
    p.box((0, .425, .83), (1.76, .035, .075), STEEL, .01)
    p.box((0, -.27, 1.54), (1.84, .24, .05), GREY, .014)
    with panel(p, (0, .27, .42)):  # access doors below
        for x in (-.58, 0, .58):
            p.box((x, 0, .008), (.52, .46, .02), CREAM, .008, skip="z")
            for i in range(4):
                p.box((x, -.13 + i * .035, .02), (.3, .012, .01), GREY, .002)
            p.box((x + .2, .1, .025), (.03, .08, .02), BRASS, .005)
    # sloped desk: from (0.42, .86) to (0, 1.02)
    tilt = 90 - math.degrees(math.atan2(.16, .42))
    with panel(p, (0, .21, .941), tilt):
        p.box((0, 0, .004), (1.7, .38, .008), CREAM, .003, skip="z")
        with p.at((0, 0, 0.008)):
            for k, x in enumerate((-.72, -.5)):
                for r in range(3):
                    for i in range(4):
                        button(p, x + i * .045 - .06, .1 - r * .055, .012, (PRED, BRASS, CREAM, TEAL)[(i + r * k + r) % 4])
                label(p, x + .008, .155, .17, 4 + k, .009)
            for i in range(8):
                toggle(p, -.3 + i * .05, .1, (i * 5) % 3 != 0), lamp(p, -.3 + i * .05, .145, .009, (GREEN, RED, WARM)[(i * 7) % 3])
            for i in range(6):
                x = -.29 + i * .068
                p.box((x, -.06, .012), (.026, .15, .008), RUB, .002), p.box((x, -.11 + (i * 37 % 10) * .011, .024), (.034, .022, .024), (CREAM, PRED)[i == 3], .005)
            for i in range(3):
                knob(p, .2 + i * .075, .1, .021)
            label(p, .275, .155, .2, 7, .009)
            lever(p, .5, .03, .16), lever(p, .6, .03, .16, HAZ, False), lever(p, .7, .03, .16, BRASS)
            label(p, .6, .155, .28, 6, .009)
            # guarded key
            p.box((.28, -.06, .012), (.15, .13, .016), HAZ, .004), p.cyl((.28, -.06, .03), .024, .03, BRASS, seg=12, bevel=.004), p.box((.28, -.06, .055), (.008, .036, .03), STEEL, .002)
            # handset
            p.box((-.63, -.105, .02), (.27, .085, .03), RUB, .01)
            for s in (-1, 1):
                p.cyl((-.63 + s * .1, -.105, .05), .036, .035, RUB, seg=10, bevel=.01)
            p.box((-.63, -.105, .072), (.19, .034, .026), RUB, .01)
    up = math.degrees(math.atan2(.1, .46))
    with panel(p, (0, -.122, 1.29), up):
        p.box((0, 0, .004), (1.7, .42, .01), CREAM, .003, skip="z")
        with p.at((0, 0, 0.009)):
            for i in range(4):
                dial(p, -.74 + (i % 2) * .15, .09 - (i // 2) * .16, .06, (0, 5, 12, 7)[i])
            for i in range(4):
                dial(p, .59 + (i % 2) * .15, .09 - (i // 2) * .16, .06, (1, 2, 11, 6)[i])
            for i in range(10):
                lamp(p, -.21 + i * .047, -.175, .009, (RED, WARM, GREEN, RED)[(i * 3) % 4])
            for x in (-.8, .8):
                p.rivets((x * 1.03, -.18, .008), (x * 1.03, .18, .008), 4, (0, 0, 1), .007)
    s = a.part("screens", (0, -.122, 1.29))
    s.no_ao = True
    with panel(s, (0, -.12, 1.29), up):
        with s.at((0, .02, .005)):
            screen(s, -.24, 0, .36, .28, 0), screen(s, .24, 0, .36, .28, 2)
    p.tube(fillet([(-.7, -.36, 1.1), (-.7, -.44, 1.05), (-.7, -.44, .05), (-.7, -.6, .03)], .05, 2), .022, RUB, 6)
    p.hull([(x, y, z) for x in (-.93, .93) for y, z in ((.42, 0), (.44, .86), (-.02, 1.06), (-.18, 1.56), (-.4, 1.56), (-.4, 0))])


@prop(origin="floor centre of the back edge, back at z = 0", sockets="node `main_switch` turns about X (0 down, -120 up); lamps `lamps_off`, `lamps_on`", budget=10000)
def switchboard(a):
    """Big wall switchboard, 2.4 x 2.3 m: the set piece for bringing the power back. Throw `main_switch`, hide `lamps_off`, show `lamps_on`."""
    p = a.part()
    p.box((0, .06, 1.2), (2.4, .12, 2.2), GREY, .02, tess=(.6, 0, .55))
    p.box((0, .16, .1), (2.5, .32, .2), CON, .025, skip="z")
    for x in (-1.2, -.4, .4, 1.2):
        p.box((x, .13, 1.25), (.06, .05, 2.1), STEEL, .01)
        p.rivets((x, .155, .35), (x, .155, 2.2), 8, (0, 1, 0), .012)
    for z in (.24, 2.28):
        p.box((0, .13, z), (2.46, .06, .07), STEEL, .012)
    p.box((0, .2, 2.36), (2.5, .4, .05), GREY, .014)
    off, on = a.part("lamps_off", (0, .14, 1.9)), a.part("lamps_on", (0, .14, 1.9))
    off.no_ao = on.no_ao = True
    for side in (-1, 1):
        with panel(p, (side * .8, .12, 0)):
            p.box((0, 1.25, .01), (.7, 1.9, .02), CREAM, .008, skip="z", tess=(0, .6, 0))
            with p.at((0, 0, 0.02)):
                for i in range(6):
                    dial(p, -.2 + i % 3 * .2, 2.02 - i // 3 * .24, .078, (i + 6 * (side > 0)) % 16)
                for i in range(2):
                    meter(p, -.165 + i * .33, 1.52, .28, i + (2 if side > 0 else 0))
                for i in range(4):  # knife switches
                    x = -.24 + i * .16
                    p.box((x, 1.13, .03), (.1, .3, .025), RUB, .006)
                    for y in (1.04, 1.22):
                        p.box((x, y, .055), (.05, .03, .04), BRASS, .005)
                    for e in (-.018, .018):
                        p.box((x + e, 1.13, .078), (.008, .2, .02), BRASS, .002, rot(0, 0, 0))
                    p.cyl((x, 1.27, .085), .014, .09, RUB, (0, 1, 0), 8, .004)
                    label(p, x, .945, .14, i + (4 if side > 0 else 0) + (4 if side > 0 else 0), .022)
                for i in range(8):
                    toggle(p, -.27 + i * .077, .82, i % 3 != 1, 1.3)
                for i in range(3):
                    p.cyl((-.2 + i * .2, .58, .045), .06, .07, RUB, (0, 0, 1), 12, .008), p.cyl((-.2 + i * .2, .58, .085), .035, .02, BRASS, (0, 0, 1), 10, .004)
        for q, m in ((off, RED), (on, GREEN)):
            with panel(q, (side * .8, .142, 0)):
                for i in range(6):
                    lamp(q, -.25 + i * .1, 1.68, .014, m)
    # centre: the main breaker
    with panel(p, (0, .12, 0)):
        p.box((0, 1.25, .01), (.7, 1.9, .02), GREY, .008, skip="z", tess=(0, .6, 0))
        card(p, 0, 2.06, .56, .28, px(516, 260, 764, 380), z=.022)
        p.box((0, 1.4, .06), (.46, .72, .1), HAZ, .014), p.box((0, 1.4, .115), (.36, .62, .03), STEEL, .01)
        label(p, 0, 1.86, .5, 7, .022), label(p, 0, .93, .5, 14, .022)
        for x in (-.13, .13):
            p.box((x, 1.4, .17), (.05, .16, .12), STEEL, .012)
        for y in (1.18, 1.62):
            for x in (-.08, 0, .08):
                p.box((x, y, .14), (.04, .07, .05), BRASS, .006)
        for x in (-.2, 0, .2):  # porcelain-like fuses
            p.cyl((x, .68, .06), .035, .2, CREAM, (0, 1, 0), 10, .01)
            for e in (-.1, .1):
                p.cyl((x, .68 + e, .06), .04, .03, BRASS, (0, 1, 0), 10, .005)
    m = a.part("main_switch", (0, .29, 1.4))
    m.cyl((0, .29, 1.4), .035, .34, STEEL, (1, 0, 0), 10, .008)
    for x in (-.08, .08):
        m.box((x, .36, 1.27), (.03, .035, .34), STEEL, .008, rot(28, 0, 0))
    m.cyl((0, .45, 1.13), .03, .3, PRED, (1, 0, 0), 10, .012)
    for i in range(5):
        x = -.9 + i * .45
        p.tube(fillet([(x, .1, 2.3), (x, .1, 2.8), (x, -.0, 2.95)], .08, 2), .035 if i % 2 else .05, (RUB, GREY)[i % 2], 8)
        p.cyl((x, .1, 2.42), .065, .06, STEEL, seg=10)
    p.col((-1.25, 0, 0), (1.25, .3, 2.4))


@prop(sockets="node `screens` holds the lit faces", budget=5000)
def monitor_bank(a):
    """Rack of six monitors, 1.7 x 1.9 m, on a steel stand."""
    p = a.part()
    s = a.part("screens", (0, .2, 1.3))
    s.no_ao = True
    for x in (-.86, .86):
        p.box((x, -.05, .95), (.05, .4, 1.9), GREY, .01, tess=(0, 0, .6)), p.box((x, 0, .03), (.08, .7, .06), STEEL, .012)
    for z in (.62, 1.22, 1.84):
        p.box((0, -.05, z), (1.7, .4, .035), STEEL, .008)
    for r in range(2):
        for i in range(3):
            x, z = -.56 + i * .56, .93 + r * .6
            t = p.rng.uniform(-4, 4)
            with p.at((x, 0, z), rot(0, 0, t)):
                p.box((0, -.04, 0), (.5, .3, .46), (GREY, CREAM, GREY)[(i + r) % 3], .02), p.box((0, -.26, 0), (.32, .2, .3), RUB, .03)
                with panel(p, (0, .11, -.18)):
                    for k in range(3):
                        knob(p, .07 + k * .055, 0, .012)
                    lamp(p, -.18, 0, .008, GREEN)
            with s.at((x, 0, z), rot(0, 0, t)):
                with panel(s, (0, .11, .03)):
                    screen(s, 0, 0, .38, .3, (3, 0, 6, 1, 3, 5)[r * 3 + i], RUB, .035)
    p.box((0, .0, .3), (1.3, .5, .5), GREY, .016)
    with panel(p, (0, .25, .32)):
        for i in range(12):
            p.box((-.5 + i * .09, 0, .01), (.02, .34, .02), RUB, .003)
    for i in range(5):
        x = -.6 + i * .3
        p.tube(fillet([(x, -.35, 1.5), (x + .05, -.42, 1.1), (x * .5, -.4, .5), (x * .4, -.45, .02)], .12, 3), .014, RUB, 5, wear=0)
    p.col((-.9, -.36, 0), (.9, .26, 1.88))


@prop(sockets="stand 0.7 m in front (-Z); marker `item` is where a weapon lies; `light` above; amber in node `amber`", budget=10000, ao=.7)
def workbench(a):
    """Upgrade station: timber-topped steel bench with vice, drill press, tool board, lamp and a rack of glowing amber cells. The cells and the lamp make it easy to spot across a dark room."""
    p = a.part()
    W, D, H = 2.4, .8, .92
    # frame and top
    for x in (-1.1, 1.1):
        for y in (-.32, .32):
            p.box((x, y, H / 2 - .03), (.09, .09, H - .06), TEAL, .012, tess=(0, 0, .45)), p.box((x, y, .015), (.15, .15, .03), STEEL, .006)
        p.box((x, 0, .2), (.06, .6, .06), TEAL, .01)
    p.box((0, -.32, .2), (2.2, .06, .06), TEAL, .01), p.box((0, .33, .8), (2.2, .05, .1), TEAL, .01)
    for i in range(5):
        p.box((0, -.32 + i * .16, H - .035), (W, .154, .07), TIMBER, .008, grain=0, uvoff=(i * .21, i * .13), tess=(.6, 0, 0))
    p.box((0, .405, H - .035), (W + .02, .02, .075), STEEL, .006)
    p.box((.12, -.02, H + .004), (.95, .56, .01), RUB, .003)  # cutting mat
    # drawers, right of the viewer = -x
    p.box((-.72, 0, .5), (.62, .64, .56), CREAM, .012)
    with panel(p, (-.72, .32, .5)):
        for i in range(3):
            z = -.18 + i * .18
            p.box((0, z, .012), (.56, .16, .024), CREAM, .008, skip="z"), handle(p, (-.09, z + .02, .02), (.09, z + .02, .02), (0, 0, .03), .008, BRASS)
            label(p, 0, z - .045, .15, (8, 12, 15)[i], .026)
    # lower shelf with stores
    p.box((.35, 0, .22), (1.4, .56, .03), STEEL, .006)
    p.box((.72, 0, .4), (.4, .4, .32), GREY, .014), p.box((.72, .205, .42), (.3, .01, .1), HAZ, .003)
    p.cyl((.18, .04, .4), .12, .32, PRED, seg=14, bevel=.012), p.cyl((-.12, -.05, .33), .09, .2, RUST, seg=12, bevel=.01)
    # back board
    p.box((0, -.37, 1.47), (W, .04, 1.16), TEAL, .01, tess=(.6, 0, .5))
    for x in (-1.17, 1.17):
        p.box((x, -.36, 1.5), (.07, .08, 1.16), STEEL, .012)
    p.box((0, -.36, 2.08), (W + .04, .09, .07), STEEL, .012)
    with panel(p, (0, -.35, 1.5)):
        # spanners, hammers, saw, pliers. x runs to the viewer's right
        for i in range(6):
            L = .34 - i * .035
            x = -1.0 + i * .075
            p.box((x, .22 - (.34 - L) / 2 + .1, .014), (.02, L * .75, .012), STEEL, .004)
            for s in (-1, 1):
                p.lathe([(.024 - i * .002, 0), (.024 - i * .002, .016), (.013, .016), (.013, 0)], STEEL, (x, .32 - (.34 - L) / 2 + s * L * .42, .006), (0, 0, 1), 8, wear=.6)
        for x, m in ((-.44, TIMBER), (-.32, TIMBER)):
            p.tube([(x, .1, .03), (x, .4, .03)], .014, m, 6), p.box((x, .41, .03), (.11, .05, .045), STEEL, .008)
        p.prism([(-.2, .38), (.2, .32), (.2, .29), (-.2, .24)], .006, STEEL, 0, "xy", (.0, .02, .02)), p.box((-.24, .32, .025), (.09, .12, .025), TIMBER, .01)
        for i in range(5):
            p.tube([(.3 + i * .05, .2, .025), (.3 + i * .05, .33, .025)], .006, STEEL, 5), p.cyl((.3 + i * .05, .39, .025), .014, .1, (PRED, HAZ, BRASS)[i % 3], (0, 1, 0), 7, .004)
        p.box((-.1, -.02, .02), (1.05, .05, .03), STEEL, .006)
        # gauge cluster
        p.box((.9, .22, .03), (.38, .46, .06), GREY, .012)
        with p.at((.9, .22, .06)):
            dial(p, -.09, .11, .07, 0), dial(p, .09, .11, .07, 1), meter(p, 0, -.07, .22, 3), lamp(p, -.12, -.18, .01, GREEN), lamp(p, -.06, -.18, .01, WARM), toggle(p, .05, -.18), toggle(p, .11, -.18, False)
        # plate
        p.box((-.72, -.12, .012), (.56, .15, .012), BRASS, .004), card(p, -.72, -.12, .52, .13, (0, 0, 1, 1), "own_sign_station_nine", .02)
        card(p, .32, -.2, .2, .28, (0, 0, 1, 1), "own_notice_geothermal", .006)
    # amber cell rack
    p.box((.92, -.18, H + .03), (.42, .2, .06), GREY, .01), p.box((.92, -.18, H + .27), (.42, .16, .03), GREY, .008)
    for x in (.73, 1.11):
        p.box((x, -.18, H + .15), (.03, .14, .22), STEEL, .006)
    q = a.part("amber", (.92, -.18, H + .15))
    q.no_ao = True
    for i in range(3):
        x = .81 + i * .11
        p.cyl((x, -.18, H + .07), .042, .03, BRASS, seg=12, bevel=.006), p.cyl((x, -.18, H + .245), .042, .03, BRASS, seg=12, bevel=.006)
        q.cyl((x, -.18, H + .158), .03, .15, AMBER, seg=10, bevel=.008)
    # vice
    with p.at((-1.0, .28, H), rot(0, 0, 8)):
        p.box((0, 0, .02), (.17, .2, .04), TEAL, .01), p.cyl((0, 0, .06), .06, .05, TEAL, seg=12, bevel=.01), p.box((0, -.03, .13), (.13, .12, .1), TEAL, .014)
        p.box((0, .1, .125), (.13, .06, .11), TEAL, .012), p.box((0, .03, .165), (.15, .018, .04), STEEL, .003), p.box((0, .067, .165), (.15, .018, .04), STEEL, .003)
        p.cyl((0, .19, .11), .014, .16, STEEL, (0, 1, 0), 8, .003), p.cyl((0, .25, .11), .009, .2, STEEL, (1, 0, .3), 6, .003)
    # drill press
    with p.at((-.72, -.12, H)):
        p.box((0, .03, .02), (.24, .34, .04), GREY, .01), p.cyl((0, -.09, .36), .03, .68, STEEL, seg=10, bevel=.004)
        p.box((0, .0, .62), (.15, .34, .17), TEAL, .025), p.box((0, -.02, .735), (.17, .36, .06), GREY, .02)
        p.cyl((0, .1, .5), .03, .1, STEEL, seg=10, bevel=.006), p.cyl((0, .1, .4), .008, .14, STEEL, seg=6, bevel=0)
        p.cyl((0, .06, .22), .1, .025, STEEL, seg=14, bevel=.006), p.box((0, -.03, .22), (.05, .12, .04), GREY, .008)
        for i in range(3):
            t = math.radians(120 * i + 20)
            p.tube([(-.08, .02, .6), (-.13, .02 + math.cos(t) * .13, .6 + math.sin(t) * .13)], .007, STEEL, 5), p.blob((-.13, .02 + math.cos(t) * .13, .6 + math.sin(t) * .13), .018, RUB, 1)
        with panel(p, (0, .17, .63)):
            button(p, -.03, 0, .015, GREEN), button(p, .03, 0, .018, PRED)
    # lamp on a jointed arm
    p.tube([(.45, -.3, H + .02), (.42, -.3, 1.66)], .012, BRASS, 7), p.tube([(.42, -.3, 1.66), (.16, .06, 1.86)], .012, BRASS, 7)
    p.cyl((.45, -.3, H + .02), .05, .04, STEEL, seg=10), p.blob((.42, -.3, 1.66), .025, BRASS, 1, wear=.5), p.blob((.16, .06, 1.86), .022, BRASS, 1, wear=.5)
    p.lathe([(.03, .1), (.05, .08), (.15, 0), (.156, -.01), (.148, -.004), (.05, .06), (0, .065)], TEAL, (.13, .1, 1.72), (0, -.2, 1), 16, worn=(2,))
    b = a.part("lamp", (.13, .1, 1.73))
    b.no_ao = True
    b.blob((.13, .1, 1.735), .04, WARM, 1)
    # oddments
    p.lathe([(.04, 0), (.045, .09), (.04, .09), (.037, .02), (0, .02)], CREAM, (.62, .16, H), seg=10, worn=(1,)), handle(p, (.665, .16, H + .02), (.665, .16, H + .075), (.028, 0, 0), .006, CREAM)
    p.cyl((-.42, .22, H + .02), .014, .24, TIMBER, (1, .5, 0), 6, .003), p.box((-.31, .275, H + .02), (.05, .1, .035), STEEL, .006, rot(0, 0, 27))
    for i in range(5):
        p.bolt((.68 + i * .05, .3 - (i % 2) * .05, H), (0, 0, 1), .014, .014, (BRASS, STEEL)[i % 2])
    p.tube(fillet([(.95, -.3, H + .02), (1.24, -.3, H + .02), (1.24, -.3, .1), (1.24, -.45, .03)], .06, 2), .014, RUB, 6)
    a.marker("item", (.12, .02, H + .03)), a.marker("light", (.13, .12, 1.62))
    p.col((-1.2, -.4, 0), (1.2, .42, H)), p.col((-1.2, -.4, H), (1.2, -.3, 2.12)), p.col((-.86, -.3, H), (-.58, .1, 1.7))
