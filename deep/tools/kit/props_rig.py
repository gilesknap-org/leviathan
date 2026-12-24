"""Plant on the drilling platform."""
from kit_rig import PLATES, ibeam
from props_plant import flange
from fittings import *


def skid(p, w, d, h=.16, mat=TEAL):
    for s in (-1, 1):
        ibeam(p, (-w / 2, s * (d / 2 - .06), h), (w / 2, s * (d / 2 - .06), h), h, .12, mat), p.box((s * (w / 2 - .06), 0, h / 2), (.1, d - .1, h * .8), mat, .01)


def feed(n):
    def build(a):
        p = a.part()
        skid(p, 2.6, 1.3)
        p.box((0, 0, .175), (2.5, 1.2, .03), TREAD, .008, tess=(.8, 0, 0))
        cz = 1.0
        # the line itself, X through
        p.lathe([(.24, -1.5), (.24, -.62), (.40, -.40), (.44, -.18), (.44, .18), (.40, .40), (.24, .62), (.24, 1.5)], TEAL, (0, 0, cz), (1, 0, 0), 20, worn=(3,))
        for s in (-1, 1):
            flange(p, (s * 1.45, 0, cz), (s, 0, 0), .36, STEEL, 10, .06, .022), flange(p, (s * .70, 0, cz), (s, 0, 0), .37, STEEL, 10, .06, .022)
            p.prism([(-.36, 0), (.36, 0), (.20, .56), (-.20, .56)], .12, GREY, .012, "yz", (s * 1.08, 0, .19))
            p.lathe([(.262, -.06), (.262, .06)], AMBER, (s * 1.22, 0, cz), (1, 0, 0), 16)  # sight glass
            for k in range(4):
                t = math.tau * k / 4 + .78
                p.tube([(s * 1.22 - .07, math.cos(t) * .275, cz + math.sin(t) * .275), (s * 1.22 + .07, math.cos(t) * .275, cz + math.sin(t) * .275)], .014, BRASS, 5)
        # gearbox and bonnet toward the operator
        p.lathe([(.36, 0), (.36, .12), (.28, .16), (.24, .30), (.24, .42)], TEAL, (0, .34, cz), (0, 1, 0), 18, cap1=True, worn=(1,)), flange(p, (0, .44, cz), (0, 1, 0), .37, STEEL, 10, .05, .022)
        p.box((0, .80, cz), (.42, .24, .42), GREY, .04), p.cyl((0, .97, cz), .085, .14, BRASS, (0, 1, 0), 14, .012)
        p.lathe([(.30, 0), (.30, .10), (.22, .16), (.12, .20), (.10, .5)], TEAL, (0, 0, cz + .38), seg=16, cap1=True, worn=(1,))
        w = a.part("wheel", (0, 1.10, cz))
        R = .52
        w.tube([(math.cos(math.tau * i / 24) * R, 1.10, cz + math.sin(math.tau * i / 24) * R) for i in range(24)], .030, PRED, 8, closed=True, wear=.5)
        for i in range(5):
            t = math.tau * i / 5 + .31
            w.tube([(math.cos(t) * .06, 1.04, cz + math.sin(t) * .06), (math.cos(t) * .28, 1.05, cz + math.sin(t) * .28), (math.cos(t) * R, 1.10, cz + math.sin(t) * R)], .021, PRED, 6, caps=False, wear=.4)
        w.cyl((0, 1.055, cz), .10, .09, PRED, (0, 1, 0), 14, .015), w.lathe([(.05, 0), (.045, .02), (0, .025)], STEEL, (0, 1.10, cz), (0, 1, 0), 6)
        w.cyl((R * math.cos(.95), 1.18, cz + R * math.sin(.95)), .024, .14, RUB, (0, 1, 0), 8, .006)  # knob to spin it by
        s = a.part("stem", (0, 0, cz + .9))
        s.cyl((0, 0, cz + 1.02), .035, .5, BRASS, seg=10, bevel=.006), s.cyl((0, 0, cz + 1.30), .06, .05, PRED, seg=10, bevel=.01)
        for x in (-.12, .12):
            p.tube([(x, 0, cz + .82), (x, 0, cz + 1.42)], .012, STEEL, 5)
        p.box((0, 0, cz + 1.42), (.30, .06, .03), STEEL, .005)
        # instrument board
        for x in (-.95, -.45):
            p.tube([(x, .48, .19), (x, .48, 1.95)], .022, STEEL, 6)
        with panel(p, (-.70, .52, 1.72)):
            p.box((0, 0, .02), (.86, .60, .04), CREAM, .008)
            card(p, 0, .13, .60, .30, px(*((0, 0, 512, 256), (512, 0, 1024, 256), (0, 256, 512, 512))[n - 1]), PLATES, .043)
        c = V(-.90, .56, 1.53)
        q = p
        with panel(q, tuple(c)):
            q.lathe([(.125, 0), (.125, .03), (.112, .045), (.104, .04), (.104, .012)], BRASS, seg=16, worn=(1,))
            k = 16
            q.mesh([(0, 0, .013)] + [(math.cos(math.tau * i / k) * .104, math.sin(math.tau * i / k) * .104, .013) for i in range(k)], [(0, i + 1, (i + 1) % k + 1) for i in range(k)], PLATES,
                   [((128 + 0) / 1024, 1 - 640 / 1024)] + [((128 + math.cos(math.tau * i / k) * 122) / 1024, 1 - (640 - math.sin(math.tau * i / k) * 122) / 1024) for i in range(k)])
        nd = a.part("needle", (c.x, c.y + .022, c.z))
        nd.box((c.x, c.y + .022, c.z + .035), (.010, .004, .10), PRED, 0), nd.cyl((c.x, c.y + .024, c.z), .012, .010, RUB, (0, 1, 0), 8, .002)
        for name, x, m in (("lamp_flow", -.66, RED), ("lamp_shut", -.50, GREEN)):
            with panel(p, (x, .56, 1.53)):
                p.lathe([(.055, 0), (.055, .015), (.042, .025)], BRASS, seg=10)
            l = a.part(name, (x, .59, 1.53))
            with panel(l, (x, .56, 1.53)):
                l.lathe([(.04, .015), (.036, .05), (.02, .065), (0, .068)], m, seg=10)
        p.tube(fillet([(-.90, .5, 1.44), (-.90, .3, 1.2), (-.55, .1, 1.3)], .1, 3), .010, BRASS, 5)
        a.marker("grip", (0, 1.15, cz)), a.marker("light", (-.6, .9, 1.55))
        p.col((-1.5, -.45, 0), (1.5, .45, 1.45)), p.col((-1.15, .4, 0), (.45, .62, 2.0)), p.col((-.36, .4, .5), (.36, 1.0, 1.5))
    return build


for _n, _w in ((1, "ONE"), (2, "TWO"), (3, "THREE")):
    variant(f"feed_valve_{_n}", "props", f"Feed-line valve station, line {_w}: the big wheel the player turns to shut off the amber. Pipe line at 1.0 m runs through along X; carry on with drill_pipe or pipe_straight.", feed(_n), ao=.6, yaw=25, wet=[], budget=8000,
            origin="floor centre, operator stands at -Z", sockets="node `wheel` turns about Z (shut = clockwise, 3 turns), origin on its axis; `stem` sinks 0.25 m as it shuts; `needle` turns about Z, 270 degrees full scale, modelled at the middle; `lamp_flow` red, `lamp_shut` green: show one; marker `grip`")


@prop(ao=.8, budget=6500, yaw=35, sockets="4.4 x 1.5 x 2.3 m; suction header at y = 0.45, discharge at y = 1.75, ends flanged at x = -2.2 and 2.2; nodes `shaft_1` to `shaft_3` spin about Y")
def pump_bank(a):
    """Three upright mud pumps in a row on one skid, with their headers, gauges and one hand-written warning."""
    p = a.part()
    skid(p, 4.4, 1.5)
    p.box((0, 0, .175), (4.3, 1.4, .03), TREAD, .008, tess=(.9, 0, 0))
    for y, z, r, m in ((-.45, .47, .15, RUST), (-.50, 1.75, .12, TEAL)):
        p.lathe([(r, -2.2), (r, 2.2)], m, (0, y, z), (1, 0, 0), 14)
        for s in (-1, 1):
            flange(p, (s * 2.17, y, z), (s, 0, 0), r * 1.6, STEEL, 8, .05, .018)
    for i in range(3):
        x = -1.4 + 1.4 * i
        p.lathe([(.34, 0), (.34, .10), (.24, .14), (.24, .30), (.33, .36), (.33, .56), (.22, .62), (.20, .78)], (TEAL, TEAL, RUST)[i], (x, .10, .19), seg=16, worn=(1, 5))
        p.lathe([(.26, 0), (.27, .03), (.27, .10), (.25, .12), (.25, .70), (.27, .72), (.27, .80), (.18, .86), (0, .88)], GREY, (x, .10, 1.10), seg=18, worn=(1, 5))
        for k in range(9):
            t = math.tau * k / 9
            p.box((x + math.cos(t) * .265, .10 + math.sin(t) * .265, 1.51), (.05, .014, .54), GREY, 0, rot(0, 0, math.degrees(t)), skip="zZx")
        q = a.part(f"shaft_{i + 1}", (x, .10, 1.03))
        q.cyl((x, .10, 1.03), .045, .20, STEEL, seg=8, bevel=.004), q.cyl((x, .10, 1.03), .12, .05, HAZ, seg=10, bevel=.008)
        for k in range(3):
            t = math.tau * k / 3 + .5
            p.tube([(x + math.cos(t) * .2, .10 + math.sin(t) * .2, .94), (x + math.cos(t) * .22, .10 + math.sin(t) * .22, 1.12)], .02, STEEL, 5)
        p.tube([(x, -.45, .47), (x, .0, .47)], .11, RUST, 10, caps=False), p.tube(fillet([(x + .2, -.05, .66), (x + .36, -.5, .66), (x + .36, -.5, 1.75)], .14, 3), .075, (TEAL, TEAL, RUST)[i], 9, caps=False)
        p.cyl((x + .36, -.5, 1.2), .13, .06, STEEL, seg=10, bevel=.008), wheel(p, (x + .36, -.30, 1.42), (0, 1, 0), .12, PRED, 3, .011), p.cyl((x + .36, -.40, 1.42), .03, .2, BRASS, (0, 1, 0), 8, .004)
        p.box((x, .38, 1.55), (.2, .10, .22), GREY, .012), p.tube(fillet([(x, .42, 1.45), (x, .60, 1.1), (x, .60, .2)], .1, 3), .018, RUB, 5)
        with panel(p, (x, .43, 1.55)):
            label(p, 0, .06, .16, i, .002), lamp(p, 0, -.04, .018, (GREEN, GREEN, RED)[i])
    for i in range(3):
        with panel(p, (-1.4 + 1.4 * i - .32, -.36, 1.75)):
            dial(p, 0, 0, .07, i)
    with panel(p, (.7, .70, .55)):
        p.box((0, 0, .006), (.50, .27, .012), CREAM, .003), card(p, 0, 0, .46, .23, px(0, 768, 512, 1024), PLATES, .013)
    p.col((-2.2, -.7, 0), (2.2, .7, 1.95))


def coil_hose(p, c, axis, r1, L, r, mat, turns, n=14):
    """Hose wound on a drum. Each layer is a ribbed sleeve: far cheaper than a real helix."""
    prof = []
    for i in range(turns * 2 + 1):
        prof.append((r1 - (r * .9 if i % 2 == 0 else 0), -L / 2 + L * i / (turns * 2)))
    p.lathe(prof, mat, c, axis, n, wear=.05)


@prop(ao=.6, budget=2800, yaw=35, sockets="1.7 x 1.4 x 1.6 m. Node `drum` turns about X with the hose on it; marker `hose_end`")
def hose_reel(a):
    """Mud-hose reel in a cradle, crank at one end, a few metres run off across the deck."""
    p = a.part()
    skid(p, 1.6, 1.3, .12, PRED)
    cz = .86
    for s in (-1, 1):
        for y in (-.5, .5):
            p.tube([(s * .72, y, .12), (s * .72, 0, cz)], .035, PRED, 6)
        p.box((s * .72, 0, cz), (.08, .2, .2), STEEL, .015), p.tube([(s * .72, -.3, .5), (s * .72, .3, .5)], .022, PRED, 5)
    q = a.part("drum", (0, 0, cz))
    for s in (-1, 1):
        q.lathe([(.10, .0), (.66, 0), (.70, .015), (.70, .035), (.66, .05), (.10, .05)], PRED, (s * .60 - (.05 if s > 0 else 0), 0, cz), (1, 0, 0), 22, worn=(2,))
        for i in range(6):
            t = math.tau * i / 6
            q.box((s * .615, math.cos(t) * .38, cz + math.sin(t) * .38), (.03, .05, .5), HAZ if i == 0 else STEEL, .006, rot(math.degrees(t) - 90, 0, 0))
    coil_hose(q, (0, 0, cz), (1, 0, 0), .52, 1.12, .06, RUB, 10, n=18)
    q.cyl((0, 0, cz), .045, 1.7, STEEL, (1, 0, 0), 8, .006)
    q.box((.88, .14, cz), (.03, .34, .05), STEEL, .008), q.cyl((.96, .28, cz), .024, .16, RUB, (1, 0, 0), 8, .005)
    path = fillet([(.1, .50, cz), (.12, .56, .5), (.2, .75, .07), (.7, 1.15, .06), (.2, 1.5, .06), (-.6, 1.2, .06), (-1.1, 1.5, .06)], .25, 4)
    p.tube(path, .055, RUB, 7, wear=.05), p.lathe([(.055, 0), (.075, .01), (.075, .10), (.06, .12), (.06, .16)], BRASS, (-1.1, 1.5, .06), (-.85, .5, 0), 8, cap1=True)
    with panel(p, (0, .62, .10)):
        p.box((0, .12, .006), (.44, .24, .012), CREAM, .003), card(p, 0, .12, .42, .21, px(0, 768, 512, 1024), PLATES, .013)
    a.marker("hose_end", (-1.2, 1.55, .06))
    p.col((-.78, -.68, 0), (.78, .68, 1.56))


@prop(origin="centre of the back, on the wall", ao=.4, budget=1800, yaw=25, sockets="0.9 m across, 0.32 m deep")
def hose_reel_wall(a):
    """Fire-hose reel in a red dish on the wall."""
    p = a.part()
    p.lathe([(.44, 0), (.46, .02), (.46, .05), (.12, .05)], PRED, axis=(0, 1, 0), seg=20, worn=(1,)), p.lathe([(.12, .26), (.43, .26), (.45, .275), (.43, .29), (.12, .29)], PRED, axis=(0, 1, 0), seg=20, worn=(1, 2))
    coil_hose(p, (0, .155, 0), (0, 1, 0), .39, .21, .035, CREAM, 4, n=20)
    p.cyl((0, .17, 0), .05, .30, STEEL, (0, 1, 0), 10, .008)
    for i in range(4):
        with p.at((0, .285, 0), rot(0, 45 + 90 * i, 0)):
            p.box((0, .01, .25), (.05, .012, .32), STEEL, .004)
    p.tube(fillet([(.38, .16, -.05), (.40, .20, -.45), (.30, .18, -.62), (.20, .14, -.42)], .08, 3), .028, CREAM, 6), p.lathe([(.032, 0), (.036, .06), (.018, .10), (.014, .24)], BRASS, (.20, .14, -.42), (-.1, 0, 1), 8, cap1=True)
    with panel(p, (0, .012, .62)):
        p.box((0, 0, .006), (.46, .24, .012), GREY, .003), card(p, 0, 0, .44, .22, px(512, 768, 1024, 1024), PLATES, .013)
    p.col((-.46, 0, -.46), (.46, .3, .46))


@prop(origin="top of the wires; the hook's throat is 4.6 m below", ao=.4, budget=2500, yaw=30, sockets="hang it from rig_tower or a beam; marker `load` in the throat: cargo_net's ring goes there. Node `hook` swivels about Y")
def crane_hook(a):
    """Four-fall crane block and hook on 3.6 m of wire."""
    p = a.part()
    for x in (-.17, .17):
        for y in (-.09, .09):
            p.tube([(x * .8, y, 0), (x, y, -3.7)], .014, STEEL, 5, caps=False, wear=.3)
    for s in (-1, 1):
        p.prism([(-.26, -.30), (.26, -.30), (.30, .10), (.18, .34), (-.18, .34), (-.30, .10)], .04, HAZ, .01, "xz", (0, s * .17, -3.80))
        p.lathe([(.24, -.035), (.20, -.012), (.20, .012), (.24, .035)], STEEL, (0, s * .075, -3.78), (0, 1, 0), 18, cap0=True, cap1=True, worn=(0, 2)), p.lathe([(.07, 0), (.07, .03), (.04, .045)], STEEL, (0, s * .19, -3.78), (0, s, 0), 8, cap1=True)
    p.box((0, 0, -4.10), (.34, .30, .10), STEEL, .02)
    q = a.part("hook", (0, 0, -4.15))
    q.cyl((0, 0, -4.21), .05, .16, STEEL, seg=10, bevel=.008), q.lathe([(.085, 0), (.085, .06), (.06, .08)], STEEL, (0, 0, -4.27), seg=6, cap0=True)
    pts = [(0, 0, -4.27), (.02, 0, -4.36)] + [(.03 + .17 * math.cos(math.radians(t)) - .03, 0, -4.53 + .17 * math.sin(math.radians(t))) for t in (62, 30, 0, -35, -70, -105, -140, -175, -200)]
    q.tube(pts, .06, PRED, 8, radii=[.85, .9, 1.0, 1.1, 1.2, 1.25, 1.2, 1.05, .85, .65, .45], wear=.5)
    q.tube([(.07, .0, -4.40), (-.14, 0, -4.50)], .012, STEEL, 5)
    a.marker("load", (0, 0, -4.62))


@prop(origin="the lifting ring at the top; the load reaches 2.6 m below", ao=.7, budget=4000, yaw=30, sockets="ring fits crane_hook's marker `load`; or stand it on a floor: put it 2.55 m up")
def cargo_net(a):
    """Slung cargo net, bulging with crates, drums and sacks."""
    p = a.part()
    p.tube([(math.cos(math.tau * i / 10) * .09, 0, -.09 + math.sin(math.tau * i / 10) * .09) for i in range(10)], .016, STEEL, 6, closed=True, wear=.5)
    prof = [(.03, -.18), (.16, -.42), (.55, -.85), (.86, -1.25), (.98, -1.65), (.95, -2.05), (.76, -2.38), (.38, -2.55), (0, -2.58)]

    def f(t, k):
        i = min(int(k), 7)
        u = k - i
        r, z = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
        r *= 1 + .07 * math.cos(4 * t + .4) + .03 * math.sin(7 * t)
        return V(math.cos(t) * r, math.sin(t) * r * .92, z)
    n = 12
    for i in range(n):  # two families of cords make the diamonds
        for s in (-1, 1):
            p.tube([f(math.tau * i / n + s * .17 * k, k) for k in range(9)], .013, "mat_home:rope", 3, caps=False, wear=0)
    # load
    for c, s, r, m in (((-.32, .15, -1.62), (.72, .62, .62), 12, TIMBER), ((.42, -.28, -1.95), (.62, .56, .56), -24, TIMBER), ((-.30, -.32, -2.17), (.56, .56, .42), 40, TEAL), ((.25, .42, -2.15), (.5, .46, .5), 8, GREY)):
        with p.at(c, rot(0, 0, r)):
            p.box((0, 0, 0), s, m, .02)
            if m == TIMBER:
                for e in (-1, 1):
                    p.box((0, s[1] / 2 * e, 0), (s[0] + .02, .03, .09), TIMBER, .005, grain=0), p.box((s[0] / 2 * e, 0, 0), (.03, s[1] + .02, .09), TIMBER, .005, grain=1)
            else:
                p.box((0, 0, 0), (s[0] + .015, s[1] + .015, .06), STEEL, .006)
    p.cyl((.38, .30, -1.55), .26, .72, RUST, (.5, .1, 1), 14, .02)
    for i, (x, y, z) in enumerate(((-.05, -.55, -1.55), (-.6, -.15, -1.95), (.1, .0, -1.22), (.62, .1, -2.05))):
        p.blob((x, y, z), .30, FAB, 2, .25, 2, (1.1, .8, .62), i)
    p.hull([(math.cos(math.tau * i / 8) * r, math.sin(math.tau * i / 8) * r * .92, z) for i in range(8) for r, z in ((.5, -.85), (1.0, -1.5), (1.0, -2.0), (.5, -2.58))])


@prop(origin="centre of the top edge, back plane; hangs 4 m", ao=.1, budget=2100, yaw=25, sockets="3 m wide; climbable: ladder volume on it. No collision")
def cargo_net_wall(a):
    """Cargo net hung as a climb, 3 x 4 m, knots at the crossings, one hole."""
    p = a.part()
    nx, nz = 10, 13
    g = lambda i, j: V(-1.5 + .3 * i * (1 - .03 * math.sin(j * .5)) + .02 * math.sin(j * 1.3 + i), .06 + .05 * math.sin(i * .9 + j * .4), -4 * j / nz - .05 * math.sin(math.pi * i / nx) * (1 - j / nz) * 1.5)
    cut = {(6, 8), (7, 8), (6, 9), (7, 9), (6, 7)}
    for i in range(nx + 1):
        run = []
        for j in range(nz + 1):
            if (i, j) in cut:
                if len(run) > 1:
                    p.tube(run, .016, "mat_home:rope", 4, caps=False, wear=0)
                run = []
            else:
                run.append(g(i, j))
        p.tube(run, .016, "mat_home:rope", 4, caps=False, wear=0)
    for j in range(1, nz + 1):
        run = []
        for i in range(nx + 1):
            if (i, j) in cut:
                if len(run) > 1:
                    p.tube(run, .016, "mat_home:rope", 4, caps=False, wear=0)
                run = []
            else:
                run.append(g(i, j) + V(0, .012, 0))
        p.tube(run, .016, "mat_home:rope", 4, caps=False, wear=0)
    p.tube([(-1.6, .05, .03), (1.6, .05, .03)], .035, STEEL, 7)


@prop(ao=.4, budget=3500, yaw=25, sockets="node `lamp` is all eight lenses; marker `light`: one SpotLight3D facing -Z is enough")
def floodlight_array(a):
    """Eight great lamps on a lattice mast, 6 m high. Makes a day of its own."""
    p = a.part()
    q = a.part("lamp", (0, .3, 5.2))
    p.box((0, 0, .10), (1.7, 1.7, .20), CON, .03)
    for x in (-.32, .32):
        for y in (-.32, .32):
            p.box((x, y, 2.3), (.07, .07, 4.3), GREY, .008, tess=(0, 0, 1)), p.box((x, y, .22), (.2, .2, .04), STEEL, .006)
    for i in range(4):
        with p.at((0, 0, 0), rot(0, 0, 90 * i)):
            for k in range(4):
                s = 1 if k % 2 else -1
                p.tube([(s * .32, .34, .3 + k * 1.03), (-s * .32, .34, 1.3 + k * 1.03)], .016, GREY, 5, caps=False)
    with p.at((0, .1, 5.2), rot(-8, 0, 0)), q.at((0, .1, 5.2), rot(-8, 0, 0)):
        for z in (-.75, 0, .75):
            p.box((0, -.05, z), (3.0, .08, .08), STEEL, .01)
        for x in (-1.45, -.35, .35, 1.45):
            p.box((x, -.05, 0), (.08, .09, 1.6), STEEL, .01)
        for i in range(4):
            for j in range(2):
                c = (-1.08 + .72 * i, .0, -.38 + .76 * j)
                p.lathe([(.10, -.02), (.16, .02), (.29, .20), (.32, .22), (.32, .28), (.29, .28)], PRED if (i + j) % 5 == 0 else CREAM, c, (0, 1, 0), 14, worn=(3,))
                q.lathe([(.29, .25), (.20, .275), (0, .285)], WARM if (i, j) != (2, 1) else GLASS, c, (0, 1, 0), 14)
    p.tube(fillet([(.32, -.4, 4.4), (.32, -.4, .3), (.9, -.75, .02), (1.3, -.6, .02)], .15, 3), .024, RUB, 6)
    p.box((0, -.45, 1.2), (.4, .18, .55), GREY, .015)
    a.marker("light", (0, .7, 5.1))
    p.col((-.85, -.85, 0), (.85, .85, .2)), p.col((-.4, -.4, 0), (.4, .4, 4.5))


@prop(ao=.9, budget=9500, yaw=40, origin="floor centre of the cradle; hatch faces -Z", sockets="node `hatch` (origin on its hinge, opens about Y, -110 degrees); node `wheel` on it; node `lamp` beacon; nodes `glass`; markers `seat`, `light`. Doorway 0.9 x 1.3 m, sill at 0.75 m: enter by a cut scene or a step")
def escape_capsule(a):
    """Emergency capsule: a riveted orange-red steel egg, 2.5 m across and 3.2 m high, in its launching cradle. Seats six, floats anyway."""
    p = a.part()
    cz = 1.75
    # shell of revolution with a doorway left out on the front
    prof = [(.55, -1.40), (.95, -1.20), (1.20, -.75), (1.27, -.25), (1.27, .45), (1.12, .95), (.78, 1.32), (.42, 1.45)]
    seg = 28

    def ring(r, inner):
        k = r * (len(prof) - 1)
        i = min(int(k), len(prof) - 2)
        u = k - i
        q, z = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
        return q - (.07 if inner else 0), z * (.96 if inner else 1)
    rows = [0, .12, .24, .40, .56, .70, .84, 1.0]
    door_r, half = (2, 5), 2  # rows and columns left open (front is +Y)
    for inner in (0, 1):
        vs, uv, fs, band = [], [], [], []
        for r in rows:
            q, z = ring(r, inner)
            for i in range(seg + 1):
                t = math.tau * (i - .0) / seg
                vs.append((math.cos(t) * q, math.sin(t) * q, cz + z)), uv.append((i / seg * 4, z * .5))
        for j in range(len(rows) - 1):
            for i in range(seg):
                if door_r[0] <= j < door_r[1] and abs(i + .5 - seg / 4) < half:
                    continue
                c = j * (seg + 1) + i
                f = (c, c + 1, c + seg + 2, c + seg + 1)
                (band if j == 3 and not inner else fs).append(f[::-1] if inner else f)
        p.mesh(vs, fs, CREAM if inner else PRED, uv, .1)
        if band:
            p.mesh(vs, band, CREAM, uv, .1)
    # door frame
    t0, t1 = (math.tau * (seg / 4 + s * half) / seg for s in (-1, 1))
    edge = []
    for k, (t, r) in enumerate([(t0, rows[2]), (t0, .40), (t0, .56), (t0, rows[5]), (math.pi / 2, rows[5]), (t1, rows[5]), (t1, .56), (t1, .40), (t1, rows[2]), (math.pi / 2, rows[2])]):
        q, z = ring(r, 0)
        edge.append(V(math.cos(t) * (q - .02), math.sin(t) * (q - .02), cz + z))
    p.tube(edge, .055, STEEL, 6, closed=True, wear=.5)
    p.lathe([(0, 1.36), (.46, 1.42), (.50, 1.48), (.50, 1.56), (.40, 1.62), (0, 1.66)], STEEL, (0, 0, cz), seg=16, worn=(2,)), p.lathe([(.60, -1.42), (.0, -1.46)][::-1], STEEL, (0, 0, cz), seg=16)
    for z, R, n in ((.93, 1.135, 22), (-.78, 1.195, 22)):  # riveted seams
        for i in range(n):
            t = math.tau * i / n
            p.rivet((math.cos(t) * R, math.sin(t) * R, cz + z), (math.cos(t), math.sin(t), .5 * math.copysign(1, z)), .022)
    g = a.part("glass")
    for t in (0, 180, 215, 325):  # portholes
        d = V(math.cos(math.radians(t)), math.sin(math.radians(t)), 0)
        c = d * 1.265 + V(0, 0, cz + .22)
        p.lathe([(.15, -.02), (.24, -.02), (.24, .03), (.19, .05), (.15, .03)], BRASS, c, d, 14, worn=(2,)), g.lathe([(.17, .015), (.08, .03), (0, .032)], GLASS, c, d, 14)
        p.lathe([(.15, 0), (0, 0)], RUB, c - d * .012, d, 12)
    # hatch
    h = a.part("hatch", (math.cos(t0) * 1.30, math.sin(t0) * 1.30, cz))
    hw, hz = 7, 5
    vs, uv = [], []
    for lift in (.03, -.05):
        for j in range(hz + 1):
            r = rows[2] + (rows[5] - rows[2]) * j / hz
            q, z = ring(r, 0)
            for i in range(hw + 1):
                t = t0 + (t1 - t0) * i / hw
                vs.append((math.cos(t) * (q + lift), math.sin(t) * (q + lift), cz + z)), uv.append((t * 1.2, z * .5))
    n = (hw + 1) * (hz + 1)
    fs = [(j * (hw + 1) + i, j * (hw + 1) + i + 1, (j + 1) * (hw + 1) + i + 1, (j + 1) * (hw + 1) + i) for j in range(hz) for i in range(hw)]
    rim = [i for i in range(hw + 1)] + [j * (hw + 1) + hw for j in range(1, hz + 1)] + [hz * (hw + 1) + i for i in range(hw - 1, -1, -1)] + [j * (hw + 1) for j in range(hz - 1, 0, -1)]
    h.mesh(vs, fs + [tuple(i + n for i in f[::-1]) for f in fs] + [(rim[k], rim[k] + n, rim[(k + 1) % len(rim)] + n, rim[(k + 1) % len(rim)]) for k in range(len(rim))], PRED, uv, .15)
    front = 1.30
    with panel(h, (0, front + .015, cz + .38)):
        h.box((0, 0, .004), (.62, .32, .012), CREAM, .003), card(h, 0, 0, .60, .30, px(512, 256, 1024, 512), PLATES, .012)
    for z in (-.35, .35):
        h.tube([(math.cos(t0) * 1.31, math.sin(t0) * 1.31, cz + z - .09), (math.cos(t0) * 1.31, math.sin(t0) * 1.31, cz + z + .09)], .04, STEEL, 8)
    w = a.part("wheel", (0, front + .12, cz - .10), h)
    wheel(w, (0, front + .13, cz - .10), (0, 1, 0), .20, STEEL, 5, .018), h.cyl((0, front + .05, cz - .10), .05, .12, BRASS, (0, 1, 0), 10, .008)
    # inside: bench round the wall
    p.lathe([(.55, -.62), (.56, -.58), (1.13, -.58)], RUB, (0, 0, cz), seg=20, arc=250, spin=145), p.lathe([(.55, -1.2), (.55, -.62)][::-1], GREY, (0, 0, cz), seg=20, arc=250, spin=145), p.lathe([(1.0, -1.10), (0, -1.10)], TREAD, (0, 0, cz), seg=16)
    # lifting eye, beacon, bumper, fins
    p.tube([(-.16, 0, cz + 1.60), (-.14, 0, cz + 1.82), (0, 0, cz + 1.90), (.14, 0, cz + 1.82), (.16, 0, cz + 1.60)], .035, STEEL, 7, wear=.5)
    l = a.part("lamp", (.34, .1, cz + 1.7))
    l.lathe([(.07, 0), (.065, .10), (.03, .14), (0, .145)], RED, (.34, .1, cz + 1.60), seg=10)
    p.lathe([(1.26, -.12), (1.36, -.08), (1.38, 0), (1.36, .08), (1.26, .12)], RUB, (0, 0, cz - .62), seg=28, arc=306, spin=117)
    # cradle
    skid(p, 2.9, 2.3, .16, GREY)
    for x in (-1, 1):
        for y in (-1, 1):
            p.tube([(x * 1.2, y * .95, .16), (x * .92, y * .72, cz - .92)], .06, HAZ, 8), p.box((x * .90, y * .70, cz - .88), (.2, .2, .1), RUB, .02, rot(0, 0, 45))
    p.box((0, 1.25, .32), (1.0, .36, .05), TREAD, .008)
    for x in (-.45, .45):
        p.tube([(x, 1.25, .02), (x, 1.25, .30)], .03, STEEL, 6)
    for i in range(3):
        t = math.radians(200 + 70 * i)
        p.tube(fillet([(math.cos(t) * .9, math.sin(t) * .9, .5), (math.cos(t) * 1.45, math.sin(t) * 1.45, .3), (math.cos(t) * 1.6, math.sin(t) * 1.6, .03)], .1, 2), .03, RUB, 6)
    a.marker("seat", (0, -.75, cz - .55)), a.marker("light", (0, 0, cz + .9))
    # walls as boxes, leaving the doorway clear
    for i in range(10):
        t = math.tau * i / 10 + math.pi / 2 + math.tau / 20
        if abs((t - math.pi / 2 + math.pi) % math.tau - math.pi) < .4:
            continue
        d, s = V(math.cos(t), math.sin(t), 0), V(-math.sin(t), math.cos(t), 0)
        p.hull([d * r + s * k * .42 + V(0, 0, z) for r in (1.05, 1.3) for k in (-1, 1) for z in (.3, 3.1)])
    p.hull([(math.cos(math.tau * i / 8) * 1.1, math.sin(math.tau * i / 8) * 1.1, z) for i in range(8) for z in (0, .64)]), p.col((-.5, 1.07, 0), (.5, 1.43, .345))
