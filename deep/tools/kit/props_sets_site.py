"""Ready-made groups of the works and of the rock: pipes, cables, falls, rubble, crates, drying clothes, shrines, ledges, roots, stone drips, crystals."""
from bits import *
from props_plant import flange

ATWALL = dict(SET, origin="floor, at the wall; the wall is the plane z = 0, everything stands in front of it (-Z)")
FREE = dict(SET, origin="floor centre")


def pipe(p, pts, r, m, bend=None, joints=(), seg=10):
    """Pipe through the points, soft bends, flanges at (point, axis)."""
    p.tube(fillet([V(*q) for q in pts], bend or r * 2.2, 3), r, m, seg, wear=.12)
    for c, ax in joints:
        p.cyl(c, r * 1.45, r * .55, STEEL, ax, seg, .006)
        f, o = frame(ax), V(*c)
        for i in range(5):
            t = TAU * i / 5
            p.box(o + f @ V(math.cos(t) * r * 1.22, math.sin(t) * r * 1.22, 0), (r * .22, r * .22, r * .85), RUST, 0, f)


def sag(a, b, drop, n=8):
    a, b = V(*a), V(*b)
    return [a.lerp(b, i / n) - V(0, 0, drop * (1 - (2 * i / n - 1) ** 2)) for i in range(n + 1)]


def stones(p, pts, mat, seed=0, cuts=9):
    """pts: (x, y, z, size)."""
    for i, (x, y, z, k) in enumerate(pts):
        p.rock((x, y, z), (k, k * .85, k * .68), mat, seed * 97 + i, cuts)


def slab(p, c, w, d, t, r, seed=0, m=CON, bars=True, n=9, seg=0):
    """Broken plate of reinforced concrete: crumbled rim, straight bars out of two sides, bent all one way by the fall."""
    import random
    g = random.Random(seed)
    poly = []
    for i in range(n * 2):
        a = TAU * i / (n * 2) + g.uniform(-.09, .09)
        k = 1 / max(abs(math.cos(a)), abs(math.sin(a))) * (g.uniform(.86, 1) if i % 2 else g.uniform(.74, .93))
        poly.append((math.cos(a) * w / 2 * k, math.sin(a) * d / 2 * k))
    N = len(poly)
    with p.at(c, r):
        low = [(x * g.uniform(.86, 1.02), y * g.uniform(.86, 1.02)) for x, y in poly]
        mid = [(x * g.uniform(.99, 1.06), y * g.uniform(.99, 1.06)) for x, y in poly]
        vs = [V(x, y, t / 2 + .012 * g.uniform(-1, 1)) for x, y in poly] + [V(x, y, t * g.uniform(-.2, .15)) for x, y in mid] + [V(x, y, -t / 2) for x, y in low] + [V(0, 0, t / 2), V(0, 0, -t / 2)]
        fs = [(k * N + i, (k + 1) * N + i, (k + 1) * N + (i + 1) % N, k * N + (i + 1) % N) for k in (0, 1) for i in range(N)] + [(i, (i + 1) % N, 3 * N) for i in range(N)] + [(2 * N + (i + 1) % N, 2 * N + i, 3 * N + 1) for i in range(N)]
        p.mesh(vs, fs, m, None, .15)
        if bars:
            k = max(2, round(d / .24))
            for i in range(k):
                y = (i + .5) / k * d * .74 - d * .37
                for s_ in (-1, 1):
                    L = g.uniform(.10, .42) * min(1, w)
                    x0 = s_ * w * .36
                    dz = -.55 * L * g.uniform(.5, 1.3)
                    p.tube([(x0, y, 0), (s_ * w * .49, y, 0), (s_ * (w * .49 + L * .6), y + .02, dz * .25), (s_ * (w * .49 + L), y + .05 * g.uniform(-1, 1), dz)], .009, RUST, 4, wear=0, caps=False)
    return poly


# -- pipes ---------------------------------------------------------------------------------------------------
@prop(**{**ATWALL, "origin": "floor, at the wall; 4 m wide, 4 m high, 0.6 m deep"}, sockets="fits any plain wall cell (stand it on the inner face); marker `steam` at the bad joint, node `glow` on the gauge")
def set_pipes_a(a):
    """Wall of pipes: risers, crossings, one valve everyone is afraid of, rags round the joint that never held."""
    p, q = a.part(), a.part("glow")
    pipe(p, [(-1.55, .24, 0), (-1.55, .24, 4)], .15, TEAL, joints=[((-1.55, .24, 1.1), (0, 0, 1)), ((-1.55, .24, 3.1), (0, 0, 1))], seg=12)
    pipe(p, [(-1.15, .16, 0), (-1.15, .16, 2.3), (.2, .16, 2.3), (.2, .16, 4)], .09, RUST, joints=[((-.5, .16, 2.3), (1, 0, 0)), ((.2, .16, 3.2), (0, 0, 1))])
    pipe(p, [(-2, .20, 3.45), (-.25, .20, 3.45), (-.25, .20, 1.35), (2, .20, 1.35)], .11, CREAM, joints=[((-1.0, .20, 3.45), (1, 0, 0)), ((-.25, .20, 2.75), (0, 0, 1)), ((1.45, .20, 1.35), (1, 0, 0))], seg=10)
    pipe(p, [(-2, .42, .55), (-.7, .42, .55), (-.7, .42, 1.75), (1.0, .42, 1.75), (1.0, .42, 0)], .07, PRED, joints=[((-1.3, .42, .55), (1, 0, 0)), ((1.0, .42, .8), (0, 0, 1))])
    pipe(p, [(1.55, .18, 0), (1.55, .18, 2.7), (2, .18, 2.7)], .10, GREY, joints=[((1.55, .18, 2.1), (0, 0, 1))])
    for x, y in ((.62, .09), (.74, .09), (.86, .09)):
        p.tube([(x, y, 0), (x, y, 4)], .028, BRASS if x < .7 else STEEL, 6)
    for z in (.4, 1.9, 3.4):
        p.box((.74, .05, z), (.40, .10, .05), STEEL, .005)
    # valve on the cream line, rags on its neighbour
    with p.at((.55, .31, 1.35)):
        p.cyl((0, 0, 0), .06, .14, STEEL, (0, 1, 0), 8, .008), p.tube([(0, 0, 0), (0, .20, 0)], .018, BRASS, 6)
        p.tube([(math.cos(TAU * i / 12) * .15, .20, math.sin(TAU * i / 12) * .15) for i in range(12)], .016, PRED, 5, closed=True, wear=.4)
        for i in range(3):
            t = TAU * i / 6
            p.tube([(-math.cos(t) * .15, .20, -math.sin(t) * .15), (math.cos(t) * .15, .20, math.sin(t) * .15)], .010, PRED, 4, caps=False)
    for i in range(3):
        p.cyl((-.55 + .05 * i, .16, 2.3), .12 + .012 * (i % 2), .07, home("linen"), (1, .12 * (-1) ** i, .1), 9, .012, wear=0)
    p.tube([(-.50, .24, 2.22), (-.48, .29, 2.05), (-.50, .28, 1.92)], .02, home("linen"), 5, squash=.4, wear=0), p.lathe([(.12, 0), (.15, .24), (.155, .245), (.14, .23), (.11, .02), (0, .02)], STEEL, (-.45, .30, 0), seg=11), p.lathe([(.13, .17), (0, .17)], GLASS, (-.45, .30, 0), seg=11)
    # gauge
    p.tube([(1.45, .20, 1.35), (1.45, .20, 1.62), (1.45, .26, 1.66)], .015, BRASS, 5), p.lathe([(.075, 0), (.08, .04), (.07, .045)], BRASS, (1.45, .24, 1.70), (0, 1, 0), 12, worn=(1,)), q.lathe([(.069, .04), (0, .04)], CREAM, (1.45, .24, 1.70), (0, 1, 0), 12), p.box((1.46, .286, 1.72), (.006, .003, .06), PRED, 0, rot(0, 40, 0))
    a.marker("steam", (-.5, .32, 2.3))
    p.col((-1.75, 0, 0), (1.7, .5, 4))


@prop(**{**SET, "origin": "cell centre at the ceiling: hang it at the ceiling's height", "yaw": 28}, sockets="4 m long along X, ends meet the next one; lowest point 0.75 m under the ceiling; marker `drip`")
def set_pipes_b(a):
    """Ceiling run: two mains, a lagged one coming undone, conduits, hangers. Repeats every 4 m."""
    p = a.part()
    pipe(p, [(-2, -.45, -.30), (2, -.45, -.30)], .16, TEAL, joints=[((-1.2, -.45, -.30), (1, 0, 0))], seg=12)
    pipe(p, [(-2, -.05, -.24), (.2, -.05, -.24), (.2, -.05, -.62), (1.0, -.05, -.62), (1.0, -.05, -.24), (2, -.05, -.24)], .08, RUST, joints=[((-.6, -.05, -.24), (1, 0, 0))])
    p.tube([(-2 + .5 * i, .32, -.30) for i in range(9)], .15, home("linen"), 10, radii=[1, 1.05, .97, 1.04, 1, .62, .62, 1.03, 1], wear=0)
    for x in (-1.6, -.9, -.2, 1.55):
        p.cyl((x, .32, -.30), .158, .03, STEEL, (1, 0, 0), 10, 0)
    for i in range(3):  # lagging hanging down
        s = .12 * i
        p.tube([(.35 + s, .34, -.42), (.38 + s, .36, -.60 - .05 * i), (.33 + s, .38, -.72 + .10 * i)], .05, home("linen"), 5, radii=[1, .9, .6], squash=.25, wear=0)
    for i in range(4):
        y = .58 + .07 * i
        p.tube([(-2, y, -.12), (2, y, -.12)], .024, (STEEL, BRASS, STEEL, PRED)[i], 5, caps=False)
    for x in (-1.75, .05, 1.75):
        p.box((x, .05, -.50), (.06, 1.5, .05), STEEL, .006) if x != .05 else p.box((x, -.12, -.50), (.06, .95, .05), STEEL, .006)
        for y in ((-.68, .78) if x != .05 else (-.55, .15)):
            p.tube([(x, y, 0), (x, y, -.54)], .012, STEEL, 5), p.box((x, y, -.01), (.10, .10, .02), STEEL, .003)
        p.box((x, .69, -.155), (.05, .32, .02), STEEL, 0)
    a.marker("drip", (.6, -.05, -.71))


@prop(**FREE, sockets="2.6 x 2 m floor cluster, 2.3 m high; marker `steam`; node `glow`")
def set_pipes_c(a):
    """Manifold knot standing on the floor: three pumps' worth of pipe in one pump's room, a burst elbow in the middle."""
    p, q = a.part(), a.part("glow")
    for x in (-1.0, 0, 1.0):
        p.box((x, 0, .05), (.30, 1.2, .10), CON, .015)
        p.lathe([(.20, 0), (.20, .55), (.17, .62), (.10, .64)], TEAL, (x, -.25, .10), seg=12, worn=(1,)), pipe(p, [(x, -.25, .70), (x, -.25, 1.35 + .3 * (x == 0)), (x, .35, 1.35 + .3 * (x == 0)), (x, .35, .1)], .085, (CREAM, RUST, PRED)[round(x) + 1], joints=[((x, -.25, .98), (0, 0, 1)), ((x, .35, .62), (0, 0, 1))])
    pipe(p, [(-1.3, .05, 2.10), (1.3, .05, 2.10)], .13, GREY, joints=[((-1.28, .05, 2.10), (1, 0, 0)), ((1.28, .05, 2.10), (1, 0, 0)), ((.45, .05, 2.10), (1, 0, 0))], seg=12)
    pipe(p, [(-1, -.25, 1.5), (-1, .05, 1.5), (-1, .05, 2.1)], .06, STEEL), pipe(p, [(1, -.25, 1.5), (1, .05, 1.5), (1, .05, 2.1)], .06, STEEL)
    pipe(p, [(-1.3, .60, .32), (1.3, .60, .32)], .11, RUST, joints=[((-.5, .60, .32), (1, 0, 0)), ((.5, .60, .32), (1, 0, 0))])
    for x in (-1.15, 1.15):
        p.tube([(x, .05, 0), (x, .05, 2.0)], .035, STEEL, 6), p.box((x, .05, .015), (.18, .18, .03), STEEL, .005)
    for i in range(7):  # torn elbow: petals
        t = TAU * i / 7
        c, s = math.cos(t), math.sin(t)
        p.mesh([(c * .085 - s * .035, .02 + 0, 1.65 + s * .085 + c * .035), (c * .085 + s * .035, .02, 1.65 + s * .085 - c * .035), (c * .19, .10 + .03 * (i % 2), 1.65 + s * .19)], [(0, 1, 2), (2, 1, 0)], RUST, None, .4)
    for x, z, m in ((-1, 1.16, PRED), (0, 1.2, TEAL), (1, 1.16, HAZ)):
        with p.at((x, .43, z)):
            p.tube([(0, -.08, 0), (0, .13, 0)], .016, BRASS, 5), p.tube([(math.cos(TAU * i / 10) * .12, .13, math.sin(TAU * i / 10) * .12) for i in range(10)], .014, m, 5, closed=True, wear=.4)
            for t in (.5, 2.6, 4.7):
                p.tube([(0, .13, 0), (math.cos(t) * .12, .13, math.sin(t) * .12)], .009, m, 4, caps=False)
    for x in (-.55, .55):
        p.tube([(x, .60, .40), (x, .60, .60), (x, .66, .64)], .013, BRASS, 5), p.lathe([(.065, 0), (.07, .035), (.06, .04)], BRASS, (x, .64, .68), (0, 1, 0), 11, worn=(1,)), q.lathe([(.059, .036), (0, .036)], CREAM, (x, .64, .68), (0, 1, 0), 11), p.box((x, .681, .69), (.005, .003, .05), PRED, 0, rot(0, 60 * x, 0))
    a.marker("steam", (0, .15, 1.65))
    p.col((-1.35, -.48, 0), (1.35, .72, 2.25))


# -- cables ---------------------------------------------------------------------------------------------------
CAB = (RUB, home("cord"), PRED, RUB, home("rope"), RUB)


@prop(**{**ATWALL, "origin": "on the wall, 2.6 m up; 4 m wide, ends meet the next one"}, sockets="4 m along X; drops 0.9 m; marker `spark` on the torn end")
def set_cables_a(a):
    """Cable run on wall hooks, sagging between them; one line torn out and hanging. Repeats every 4 m."""
    p = a.part()
    hooks = (-1.5, -.1, 1.2)
    for x in hooks:
        p.box((x, .015, .02), (.07, .03, .34), STEEL, .005), p.tube([(x, .02, -.10), (x, .17, -.12), (x, .18, .0)], .013, STEEL, 5)
    for i in range(6):
        y, r = .05 + .035 * (i % 3), (.030, .022, .016, .026, .014, .020)[i]
        z = -.06 + .05 * (i // 3) + .01 * i
        d = .10 + .055 * i
        if i == 2:
            pts = sag((-2, y, z - .10), (-1.5, y, z), .02, 3) + sag((-1.5, y, z), (-.1, y, z), .22)[1:] + [V(.05, .10, -.25), V(.10, .14, -.60), V(.06, .20, -.88)]
            p.tube(smooth(pts, 2), r, CAB[i], 6, wear=0)
            for k in range(3):
                p.tube([(.06, .20, -.87), (.05 + .03 * k, .21 + .02 * k, -.93), (.02 + .05 * k, .20 + .03 * k, -.97)], .004, BRASS, 3, wear=0)
            continue
        e = z - .30 * d * 2
        pts = [V(-2, y, e)] + sag((-1.5, y, z), (-.1, y, z), d)[0:] + sag((-.1, y, z), (1.2, y, z), d * .8)[1:] + [V(1.65, y, z - d * .75), V(2, y, e)]
        p.tube(pts, r, CAB[i], 6, caps=False, wear=0)
    for x, z in ((-.8, -.23), (.55, -.20)):
        p.cyl((x, .085, z), .085, .05, home("canvas"), (1, 0, 0), 8, .008, wear=0)
    p.box((1.72, .045, .16), (.20, .09, .26), GREY, .010), p.box((1.72, .094, .16), (.15, .008, .20), CREAM, .003), p.tube([(1.72, .05, .03), (1.70, .07, -.10), (1.55, .06, -.13)], .014, RUB, 5, wear=0)
    p.box((1.72, .100, .19), (.05, .003, .05), HAZ, 0)
    a.marker("spark", (.06, .21, -.92))


@prop(**{**SET, "origin": "cell centre at the ceiling: hang it at the ceiling's height"}, sockets="4 x 1.6 m; the loop hangs 1.7 m down; marker `spark`")
def set_cables_b(a):
    """Ceiling cables on a bent tray, one end down; a loop hangs low enough to duck under."""
    p = a.part()

    def tray(x):
        return -.28 - .95 * max(0, (x - .4) / 1.6) ** 1.5
    for y in (-.22, .22):
        p.tube([(x, y, tray(x)) for x in (-2, -1, 0, .4, .8, 1.2, 1.6, 1.95)], .022, STEEL, 4, squash=1.6)
    for i in range(12):
        x = -1.85 + .33 * i
        p.box((x, 0, tray(x) - .005), (.035, .44, .012), STEEL, 0, rot(0, math.degrees(math.atan(1.0 * (tray(x - .05) - tray(x + .05)) / .1)), 0))
    for x in (-1.6, .1):
        for y in (-.24, .24):
            p.tube([(x, y, 0), (x, y, tray(x))], .010, STEEL, 4)
        p.box((x, 0, -.01), (.08, .60, .02), STEEL, .003)
    p.tube([(1.5, .24, 0), (1.52, .26, -.35), (1.44, .30, -.52)], .010, STEEL, 4)
    for i in range(6):
        y, r = -.17 + .066 * i, (.030, .020, .034, .018, .026, .022)[i]
        if i in (1, 4):
            s = 1 if i == 4 else -1
            pts = [V(x, y, tray(x) + r + .01) for x in (-2, -1.2, -.7)] + [V(-.45, y + s * .12, -.42), V(-.30, y + s * .26, -1.0 - .25 * (i == 4)), V(.05, y + s * .32, -1.42 - .28 * (i == 4)), V(.45, y + s * .24, -1.0 - .1 * (i == 4)), V(.65, y + s * .08, -.45)] + [V(x, y, tray(x) + r + .01) for x in (.9, 1.3, 1.7)]
        else:
            pts = [V(x, y + .015 * math.sin(x * 3 + i), tray(x) + r + .01) for x in (-2, -1.3, -.6, .1, .6, 1.0, 1.4, 1.8)]
        end = pts[-1]
        pts += [end + V(.16, .03 * (i - 2.5), -.22 - .03 * i), end + V(.14 + .02 * i, .06 * (i - 2.5), -.45 - .05 * i)]
        p.tube(smooth(pts, 3 if i in (1, 4) else 2), r, CAB[i], 6, wear=0)
        for k in range(2):
            e = pts[-1]
            p.tube([e, e + V(.02 * k, .02, -.05), e + V(.05 * k - .02, .03, -.09)], .004, BRASS, 3, wear=0)
    a.marker("spark", (2.0, 0, -1.7))


@prop(**FREE, sockets="2.6 x 2 m of floor, 1.1 m high; cables 5 cm high, no collision; marker `spark`, node `lamp`")
def set_cables_c(a):
    """Junction box on a stand, cables spilled from it like something gutted, a coil put by, a drum half run out."""
    p, q = a.part(), a.part("lamp")
    p.box((0, 0, .06), (.7, .45, .12), CON, .015), p.box((0, 0, .62), (.60, .30, .95), GREY, .014), p.box((0, -.02, 1.11), (.66, .38, .03), GREY, .006), p.box((0, .152, .62), (.50, .006, .82), RUB, 0)
    with p.at((.27, .16, .62), rot(0, 0, 65)):
        p.box((.27, .0, 0), (.54, .02, .86), GREY, .005), p.box((.27, -.013, .15), (.12, .004, .12), HAZ, 0)
    for i in range(3):
        p.box((0, .165, .92 - .16 * i), (.42, .03, .05), CREAM, .004)
        for k in range(5):
            p.box((-.16 + .08 * k, .185, .92 - .16 * i), (.022, .012, .03), BRASS, 0)
    q.lathe([(.022, 0), (.018, .02), (0, .026)], RED, (-.18, .165, .30), (0, 1, 0), 8)
    g = p.rng
    for i in range(9):
        t = -1.0 + .26 * i
        x0, r = -.18 + .045 * i, (.022, .014, .018)[i % 3]
        L = g.uniform(.7, 1.3)
        dx, dy = math.sin(t) * L, math.cos(t) * .5 * L + .35
        pts = [(x0, .17, .88 - .16 * (i % 3)), (x0 + .02 * (i - 4), .27, .70 - .1 * (i % 3)), (x0 + .05 * (i - 4), .34, .20), (x0 + .08 * (i - 4) + .02, .46, r), (x0 + dx * .6 + .12 * math.sin(i * 2), .3 + dy * .62, r + .012 * (i % 3)), (x0 + dx, .3 + dy * .8, r), (x0 + dx * 1.15 + .1 * math.cos(i * 3), .3 + dy * 1.05, r)]
        p.tube(smooth(pts, 3), r, CAB[i % 6], 5, wear=0)
    for k in range(3):
        p.tube([(-.95 + math.cos(t) * (.21 - .01 * k), -.25 + math.sin(t) * (.21 - .01 * k), .025 + .042 * k) for t in [TAU * j / 12 for j in range(12)]], .022, RUB, 5, closed=True, wear=0)
    with p.at((1.0, -.35, 0), rot(0, 0, 20)):
        for s in (-1, 1):
            p.cyl((s * .17, 0, .26), .26, .03, TIMBER, (1, 0, 0), 14, .005)
        p.cyl((0, 0, .26), .16, .32, home("cord"), (1, 0, 0), 12, 0, wear=0), p.tube(smooth([(-.05, .16, .27), (-.06, .24, .10), (-.05, .38, .016), (-.25, .60, .016), (-.55, .62, .016)], 3), .016, home("cord"), 5, wear=0)
    a.marker("spark", (0, .24, .80))
    p.col((-.35, -.23, 0), (.35, .23, 1.13)), p.col((.72, -.62, 0), (1.28, -.08, .5))


# -- fallen ceiling ----------------------------------------------------------------------------------------------
@prop(**{**ATWALL, "budget": 5500, "origin": "floor, at the wall; 4 x 2.4 m, 3.6 m high"}, sockets="leaves the outer 1.4 m of a 4 m cell clear; you can crawl under the slab from +X; markers `spark`, `dust`; node `lamp` (dead tube light, flicker it)")
def set_fall_a(a):
    """A ceiling bay down against the wall: slab on its edge, bars bent like grass, the strip light still hanging on by one wire."""
    p, q = a.part(), a.part("lamp")
    slab(p, (-.35, .95, .98), 2.7, 2.1, .20, rot(52, 0, 6), 3, n=10), slab(p, (1.2, 1.35, .34), 1.2, .95, .18, rot(-14, 18, 30), 8, n=8), slab(p, (-1.5, 1.7, .12), .8, .7, .18, rot(4, -6, 50), 11, n=7)
    g = p.rng
    stones(p, [(g.uniform(-1.9, 1.8), abs(g.gauss(1.35, .42)), 0, g.uniform(.12, .20) + .28 * g.random() ** 3) for _ in range(30)], CON, 2)
    stones(p, [(g.uniform(-1.2, 1.0), g.uniform(.15, .6), .06, g.uniform(.25, .5)) for _ in range(6)], CON, 5)
    p.tube([(-1.35, .45, 3.6), (-1.32, .60, 2.9), (-1.10, .95, 2.45), (-.7, 1.2, 2.2)], .035, STEEL, 6), p.tube([(-.95, .3, 3.6), (-.95, .42, 2.95), (-.70, .75, 2.75)], .025, RUST, 5)
    p.tube(smooth([(.9, .5, 3.6), (.94, .53, 2.9), (.80, .75, 2.32)], 4), .010, RUB, 5, wear=0)
    with p.at((.80, .75, 2.32), rot(0, 62, 12)):
        p.box((.55, 0, 0), (1.2, .12, .06), CREAM, .010), p.box((-.02, 0, -.04), (.05, .10, .05), GREY, .004), p.box((1.12, 0, -.04), (.05, .10, .05), GREY, .004)
    with q.at((.80, .75, 2.32), rot(0, 62, 12)):
        q.cyl((.55, 0, -.05), .018, 1.08, COLD, (1, 0, 0), 7, 0)
    for i in range(4):
        x = -.35 + .5 * i
        p.tube([(x, .25, 3.6), (x + .04, .30, 3.25 - .1 * (i % 2)), (x + .10 * (-1) ** i, .42, 3.05 - .16 * i % .3)], .009, RUST, 4, wear=0)
    p.box((.55, 1.75, .06), (1.5, .07, .05), STEEL, .005, rot(4, -5, -24)), p.box((-.7, 2.0, .05), (.9, .05, .05), RUST, .005, rot(0, 2, 40))
    a.marker("spark", (.80, .74, 2.30)), a.marker("dust", (0, 1.0, 2.6)), a.marker("light", (1.05, .8, 1.8))
    p.hull([(-1.75, .2, 0), (-1.75, 1.75, 0), (1.0, 1.75, 0), (1.0, .2, 0), (-1.6, .2, 1.8), (.9, .2, 1.8), (-1.6, .5, 1.85), (.9, .5, 1.85)]), p.hull([(.65, .9, 0), (1.8, .9, 0), (1.8, 1.8, 0), (.65, 1.8, 0), (.8, 1.1, .5), (1.6, 1.1, .5), (1.6, 1.6, .5), (.8, 1.6, .5)])


@prop(**{**FREE, "budget": 5500}, sockets="3.6 x 3 m, 3.7 m high: hangs from the ceiling and lies on the floor; pass on either side; markers `spark`, `drip`, `dust`")
def set_fall_b(a):
    """Ducts, planks and tray come down in the middle of a room; daylight there is none, only the dark they left."""
    p = a.part()

    def duct(c, r, L=1.7, w=.50, h=.34, crush=0):
        with p.at(c, r):
            for s in (-1, 1):
                p.box((0, s * w / 2, 0), (L, .012, h), STEEL, 0, tess=(.6, 0, 0)), p.box((0, 0, s * h / 2 - crush * (s > 0) * .10), (L, w, .012), STEEL, 0, tess=(.6, 0, 0), r=rot(crush * 9 * (s > 0), 0, 0))
            for x in (-L / 2, 0, L / 2):
                for s in (-1, 1):
                    p.box((x, s * (w / 2 + .012), 0), (.05, .024, h + .05), STEEL, .003), p.box((x, 0, s * (h / 2 + .012)), (.05, w, .024), STEEL, .003)
    duct((-.50, .25, .62), rot(0, 32, 24), 1.8), duct((.85, -.35, .20), rot(0, 0, -38), 1.4, crush=1)
    g = p.rng
    for i in range(7):
        p.box((g.uniform(-1.1, 1.1), g.uniform(-.9, .9), .06 + .05 * i), (g.uniform(1.2, 2.1), .18, .03), TIMBER, .004, rot(g.uniform(-5, 8), g.uniform(-9, 9), g.uniform(0, 180)), grain=0)
    p.box((.3, .55, .85), (2.3, .16, .035), TIMBER, .004, rot(12, -38, -30), grain=0)
    slab(p, (.35, .75, .16), .95, .75, .15, rot(8, 12, 20), 21, n=8), slab(p, (-1.05, -.65, .14), .75, .65, .14, rot(-10, 6, 70), 24, n=7)
    stones(p, [(g.gauss(0, .75), g.gauss(0, .62), .02, g.uniform(.10, .18) + .26 * g.random() ** 3) for _ in range(34)], CON, 7)
    pipe(p, [(-1.5, -.2, 3.7), (-1.5, -.2, 3.2), (-.75, .0, 2.35), (-.55, .05, 1.75)], .045, RUST, .15, seg=7)
    for i in range(5):
        x, y = .5 + .16 * i, -.3 + .1 * (i % 3)
        L = (1.1, 1.75, .8, 1.4, 2.0)[i]
        p.tube(smooth([(x, y, 3.7), (x + .03, y, 3.7 - L * .4), (x + .10 * (-1) ** i, y + .08, 3.7 - L * .8), (x + .05, y + .12, 3.7 - L)], 3), (.016, .010, .020, .012, .008)[i], CAB[i], 5, wear=0)
    for i in range(4):
        p.tube([(-.9 + .45 * i, .5, 3.7), (-.88 + .45 * i, .52, 3.35), (-.75 + .42 * i, .60, 3.12 + .06 * i)], .009, RUST, 4, wear=0)
    a.marker("spark", (.71, -.2, 1.95)), a.marker("drip", (-.55, .05, 1.70)), a.marker("dust", (0, 0, 2.6))
    p.hull([(math.cos(TAU * i / 8) * 1.25, math.sin(TAU * i / 8) * .95, 0) for i in range(8)] + [(-.6, .2, .95), (.2, .1, .7), (.5, .4, .8), (.9, -.4, .4)])


# -- rubble ------------------------------------------------------------------------------------------------------
def heap(p, a, L, D, H, mat, seed, n=26, corner=False, big=5):
    """Loose heap along the wall: a low skirt that runs out to nothing, stones half sunk into it."""
    p.max_angle = 32
    def h(x, y):
        if corner:
            s = max(0, 1 - ((x / L) ** 1.1 + (y / D) ** 1.1) * (1 + .35 * n3(x * 1.8, y * 1.8, seed)))
        else:
            e = max(0, 1 - abs(x / (L / 2)) ** 3.5)
            s = max(0, e ** .5 - y / D * (1 + .5 * n3(x * 1.5, 0, seed)))
        k, s = min(1, s * 4), min(s, .66 + .1 * s) / .72
        return H * s ** 1.35 * (1 + .40 * n3(x * 1.7, y * 2, seed + 3)) + .09 * k * n3(x * 4.5, y * 4.5, seed) + .045 * k * n3(x * 11, y * 11, seed + 1) - .05 + .03 * n3(x * 2.2, y * 2.2, seed + 8) * (s < .3)
    x0, x1 = (0, L) if corner else (-L / 2, L / 2)
    grid(p, lambda s, r: (x0 + (x1 - x0) * s, D * r, h(x0 + (x1 - x0) * s, D * r)), 30, 15, mat, uv=lambda s, r, v: (v.x * .5, (v.y - v.z * 1.1) * .5), flip=False, keep=lambda v: v.z > -.045)
    g = p.rng
    pts = []
    for i in range(n):
        k = g.uniform(.08, .16) + .16 * g.random() ** 2 if i >= big else g.uniform(.32, .58)
        for _ in range(30):
            x, y = g.uniform(x0 + .1, x1 - .1), D * g.uniform(.04, .95) ** 1.2
            if h(x, y) > (-.02 if i >= big else H * .22):
                break
        pts.append((x, y, max(0, h(x, y)) + k * .10, k))
    stones(p, pts, mat, seed, 10)
    return h


def heap_col(p, L, D, H):
    p.hull([(x * L / 2, y, z) for x, y, z in ((-.95, 0, 0), (.95, 0, 0), (-.7, D * .8, 0), (.7, D * .8, 0), (-.6, 0, H * .85), (.6, 0, H * .85), (-.5, D * .25, H * .75), (.5, D * .25, H * .75))])


@prop(**{**ATWALL, "budget": 3500}, sockets="4 m along the wall, 1.3 m deep, 0.7 m high; ends run out to nothing, overlap or turn them freely")
def set_rubble_a(a):
    """Concrete rubble along the foot of a wall, with bars, a broken lamp and one boot."""
    p = a.part()
    heap(p, a, 4, 1.3, .72, CON, 1, 46, big=7)
    slab(p, (.7, .42, .48), .95, .7, .14, rot(38, 6, 14), 5, n=8), slab(p, (-1.0, .60, .24), .7, .55, .12, rot(18, -10, -30), 9, n=7)
    p.tube([(-.3, .2, .5), (-.1, .5, .62), (.15, .72, .45)], .010, RUST, 4, wear=0), p.tube([(-1.6, .2, .2), (-1.3, .65, .34), (-1.35, .95, .10)], .010, RUST, 4, wear=0)
    with p.at((-.35, .98, .10), rot(60, 20, 200)):
        p.prism([(-.10, 0), (.17, 0), (.18, .05), (.10, .10), (.02, .13), (.01, .28), (-.10, .28)], .085, LEATH, .014, "yz")
    heap_col(p, 4, 1.3, .72)


@prop(**{**ATWALL, "budget": 3500}, sockets="4 m along the wall, 1.5 m deep, 0.9 m high; ends run out to nothing")
def set_rubble_b(a):
    """Fallen rock at the foot of a mine wall, a split prop under it."""
    p = a.part()
    heap(p, a, 4, 1.5, .92, ROCK, 4, 50, big=11)
    p.box((.35, .70, .50), (1.9, .17, .17), TIMBER, .015, rot(6, 16, -22), grain=0), p.box((-1.15, .85, .22), (1.1, .16, .05), TIMBER, .006, rot(12, -10, 34), grain=0)
    heap_col(p, 4, 1.5, .92)


@prop(**{**ATWALL, "budget": 3500, "origin": "floor, in the corner: walls on z = 0 and on x = 0, the heap spreads to +X and -Z"}, sockets="2.4 x 2.2 m corner; turn 90 degrees for the other hand")
def set_rubble_c(a):
    """Corner heap: rock, dust and a crushed bucket. Hides the dead corner of any room."""
    p = a.part()
    heap(p, a, 2.4, 2.2, 1.15, ROCK, 6, 44, True, 9)
    p.lathe([(.12, 0), (.15, .26), (.155, .265), (.14, .25), (.11, .02), (0, .02)], STEEL, (1.15, .72, .22), (.6, .7, .3), 11, squash=.7)
    p.box((.62, .75, .62), (1.3, .15, .05), TIMBER, .006, rot(4, 28, 52), grain=0)
    p.hull([(0, 0, 0), (2.0, 0, 0), (0, 1.8, 0), (1.1, 1.0, 0), (0, 0, 1.0), (.9, 0, .6), (0, .8, .6), (.5, .5, .6)])


# -- crates --------------------------------------------------------------------------------------------------------
@prop(**FREE, sockets="2.6 x 1.8 m, 1.9 m high; blocks sight; marker `item` on the low crate")
def set_crates_a(a):
    """Crates under a tarpaulin somebody lifted at one corner to see what was left."""
    p = a.part()
    crate_lo(p, -.55, .0, 0, 1.0, .9, .85, 2), crate_lo(p, .50, -.05, 0, .95, .85, .80, -3), crate_lo(p, -.45, -.02, .85, .85, .75, .70, 7), crate_lo(p, .45, -.10, .80, .6, .55, .42, -12)
    crate_lo(p, .95, .72, 0, .55, .45, .40, 24), crate_lo(p, -1.15, .55, 0, .42, .42, .42, -15)

    def tarp(s, r):
        x, u = -1.25 + 1.75 * s, r * 3.0
        w = .06 * n3(s * 4, r * 6, 3)
        lift = .25 * max(0, s - .55) * max(0, r - .5) * 6
        if u < .9:
            y, z = -.50 - .10 * (.9 - u) / .9, .55 + 1.05 * u / .9
        elif u < 1.75:
            y, z = -.50 + (u - .9) * 1.12, 1.60 + .02 * math.sin(s * 9)
        else:
            k = u - 1.75
            y, z = .46 + .16 * k + lift, 1.60 - k * (.98 - .2 * lift)
        edge = max(0, (abs(x + .44) - .56) / .3)
        if edge > 0:
            z -= min(.8, edge * .52) if z > 1.0 else 0
        return x, y + w, z + .02 * n3(x * 5, y * 5, 1) + w * .3
    sheet(p, tarp, 14, 18, FAB, 3.5, 6.0, t=.02)
    p.tube([(-1.0, .55, 1.35), (-.4, .52, 1.28), (.35, .56, 1.12)], .010, ROPE, 4, wear=0)
    book(p, .95, .72, .40, 4, 10), cup(p, .82, .80, .40, "enamel_cream", 2)
    a.marker("item", (1.02, .68, .42))


@prop(**FREE, sockets="2.4 x 1.7 m, 1.35 m high: chest-high cover, climbable steps from +X; marker `item` in the open crate")
def set_crates_b(a):
    """One crate opened in a hurry: lid thrown off, wood wool everywhere, bottles nobody came back for."""
    p = a.part()
    crate_lo(p, -.70, -.10, 0, .95, .85, .85, -4), crate_lo(p, -.68, -.08, .85, .70, .62, .48, 10), crate_lo(p, .38, .0, 0, 1.0, .75, .55, 5, open_=True), crate_lo(p, 1.12, -.15, 0, .45, .6, .35, -14)
    W = home("canvas")
    p.blob((.38, .0, .36), .46, W, 2, .45, 9, (.95, .68, .38), 2, r_=rot(0, 0, 5))
    for i in range(4):
        with p.at((.10 + .18 * i, .02 + .06 * (-1) ** i, .44), rot(14 * (-1) ** i, 10 * (i - 1), 0)):
            bottle_(p, 0, 0, 0, ("enamel_blue", "clay")[i % 2], .036, .25)
    g = p.rng
    for i in range(9):
        x, y, k = .35 + g.gauss(0, .42), .60 + g.gauss(0, .16), g.uniform(.05, .13)
        p.blob((x, y, .012), k, W, 1, .5, 14, (1.3, .9, .28), i, wear=0)
        for j in range(3):
            t = g.uniform(0, 6)
            u = V(math.cos(t), math.sin(t), 0)
            p.tube([V(x, y, .02) + u * k * .6, V(x, y, .035) + u * k * 1.3, V(x, y, .006) + u * k * 1.9 + V(-u.y, u.x, 0) * .04], .004, W, 3, caps=False, wear=0)
    with p.at((.98, .40, .30), rot(62, 0, -60)):
        for i in range(4):
            p.box((0, -.27 + .18 * i, 0), (.98, .165, .022), TIMBER, .004, grain=0)
        for x in (-.36, .36):
            p.box((x, 0, .02), (.07, .70, .022), TIMBER, .004, grain=1)
    p.tube([(-.1, .92, .012), (.35, 1.02, .02)], .011, STEEL, 5, radii=[1, 1]), p.tube([(.35, 1.02, .02), (.40, 1.05, .05)], .012, STEEL, 5)
    bottle_(p, -.72, -.05, 1.33, "enamel_red"), tin(p, -.58, .02, 1.33, 1)
    a.marker("item", (.42, .05, .56))


@prop(**ATWALL, sockets="2.8 m of wall, 0.95 m deep, 2.2 m high; marker `item`")
def set_crates_c(a):
    """Store corner: crates, sacks and tins stacked against a wall by somebody who meant to stay the winter."""
    p = a.part()
    crate_lo(p, -.90, .48, 0, .95, .85, .80), crate_lo(p, -.92, .45, .80, .85, .75, .65, 3), crate_lo(p, -.88, .42, 1.45, .55, .5, .42, -8), crate_lo(p, .10, .45, 0, .85, .80, .70, -2), crate_lo(p, .12, .42, .70, .60, .55, .45, 5)
    for i, (x, y, z, r) in enumerate(((.98, .42, 0, 0), (1.02, .40, .21, 9), (.95, .44, .42, -8), (1.0, .41, .63, 12))):
        sack(p, x, y, z, .74, .46, .23, r, ("canvas", "linen", "canvas", "canvas")[i], i)
    sack(p, .72, .94, 0, .62, .40, .26, 68, "canvas", 7, True)
    for i in range(6):
        tin(p, -.12 + .10 * (i % 3) + .05 * (i // 3), .55, 1.15 + .115 * (i // 3) * 0 + (.113 if i > 2 else 0), i if i < 5 else 0)
    p.tube([(-1.30, .92, .30), (-.90, .93, .34), (-.50, .92, .30)], .011, ROPE, 4, wear=0), hardhat(p, -.88, .42, 1.87, CREAM, 30)
    with panel(p, (0, .004, 1.75)):
        pin(p, .0, .05, .25, .34, ROTA, -2), pin(p, -.35, .0, .22, .165, LOST, 3)
    a.marker("item", (.2, .6, 1.16))
    p.col((.55, .1, 0), (1.4, .75, .86))


# -- drying clothes ---------------------------------------------------------------------------------------------------
@prop(**FREE, sockets="3.2 x 0.9 m, 2.1 m high; walk under or beside the line, no collision on cloth; node `glow` in the heater, marker `light`")
def set_drying_a(a):
    """A line strung between two props over an oil heater: overalls, a jumper, long underwear, socks in pairs that no longer match."""
    p, q = a.part(), a.part("glow")
    for s in (-1, 1):
        p.box((s * 1.5, 0, 1.05), (.07, .07, 2.1), TIMBER, .008, grain=2)
        for y in (-1, 1):
            p.box((s * 1.5, y * .20, .20), (.05, .05, .52), TIMBER, .006, rot(y * 45, 0, 0), grain=2)
        p.box((s * 1.5, 0, .025), (.10, .80, .05), TIMBER, .008, grain=1)
    line = lambda x: 2.02 - .16 * (1 - (x / 1.5) ** 2)
    p.tube([(-1.5 + .375 * i, 0, line(-1.5 + .375 * i)) for i in range(9)], .006, ROPE, 4, wear=0)
    garment(p, -1.02, 0, line(-1.02), .46, 1.15, home("wool_blue"), 2, False, True), garment(p, -.38, 0, line(-.38), .48, .66, home("knit_rust"), 5), garment(p, .28, 0, line(.28), .50, .74, home("linen"), 8)
    sheet(p, lambda s, r: (.72 + .30 * s, .015 * math.sin(s * 9 + r * 3), line(.87) - .60 * r - .01), 6, 4, home("stripe"), .3, .6, t=.015)
    for i, m in enumerate(("knit_cream", "wool_blue", "knit_rust")):
        x = 1.10 + i * .11
        p.tube([(x, 0, line(x)), (x, .01, line(x) - .22), (x + .07, .03, line(x) - .27)], .036, home(m), 6, squash=.5, wear=0)
    for x in (-1.2, -.84, -.55, -.2, .1, .46, .74, 1.0, 1.10, 1.21, 1.32):
        p.box((x, 0, line(x) + .012), (.014, .024, .07), OAK, 0)
    p.box((-.05, 0, .10), (.62, .34, .05), GREY, .008)
    for i in range(7):
        p.box((-.29 + .08 * i, 0, .36), (.05, .16, .46), CREAM, .012)
    p.box((.32, 0, .34), (.10, .20, .42), GREY, .010), q.box((.32, .102, .46), (.03, .006, .03), AMBER, 0), p.cyl((.32, .11, .30), .025, .03, RUB, (0, 1, 0), 8, .003)
    boots(p, -.75, .18, 0, 20), p.lathe([(.16, 0), (.20, .22), (.205, .225), (.19, .21), (.15, .02), (0, .02)], home("enamel_blue"), (.85, .10, 0), seg=12, wear=.1), p.blob((.85, .10, .17), .16, home("linen"), 1, .4, 2, (1, 1, .55), 3)
    a.marker("light", (.3, .3, .5)), a.marker("item", (.6, .3, .02))
    p.col((-.38, -.18, 0), (.40, .18, .60)), p.col((-1.55, -.06, 0), (-1.45, .06, 2.1)), p.col((1.45, -.06, 0), (1.55, .06, 2.1))


@prop(**ATWALL, sockets="2.4 m of wall, 0.7 m deep, 2.1 m high; marker `drip`")
def set_drying_b(a):
    """Wet gear on hot pipes: oilskins, gloves, boots upside down on pegs. The floor under it never dries."""
    p = a.part()
    for z in (.35, .55, .75):
        p.tube(fillet([(-1.1, 0, z), (-1.1, .16, z), (1.1, .16, z), (1.1, 0, z)], .08, 3), .035, CREAM, 7, wear=.3)
    for i in range(4):
        x = -.85 + .56 * i
        sheet(p, lambda s, r, x=x, i=i: (x - .14 + .28 * s + .01 * math.sin(r * 6), .16 + (.052 if r > .5 else -.052) * min(1, abs(r - .5) * 14) + .01 * n3(s * 4, r * 5, i), .80 - abs(r - .5) * (.62 + .1 * (i % 2)) + .0), 4, 10, home(("stripe", "linen", "knit_cream", "wool_blue")[i]), .28, .7, t=.012)
    p.box((0, .025, 1.86), (2.2, .05, .11), OAK, .006, grain=0)
    for i in range(7):
        p.tube([(-.96 + .32 * i, .04, 1.86), (-.96 + .32 * i, .20, 1.90)], .012, OAK, 5)
    garment(p, -.80, .15, 1.88, .54, 1.0, home("wax"), 4), garment(p, -.15, .15, 1.88, .50, .92, home("wax"), 9), garment(p, .48, .14, 1.88, .44, .98, home("canvas"), 3, False, True)
    for i in range(2):
        with p.at((.86 + .16 * i, .22, 1.92), rot(180, 0, 6 * i)):
            p.prism([(-.10, 0), (.17, 0), (.18, .05), (.10, .10), (.02, .13), (.01, .30), (-.10, .30)], .085, RUB, .014, "yz")
    p.box((0, .12, 2.10), (2.1, .24, .025), OAK, .005, grain=0)
    hardhat(p, -.8, .13, 2.113, ORANGE, 20), hardhat(p, -.4, .13, 2.113, CREAM, -30), p.box((.45, .13, 2.19), (.40, .2, .15), home("board"), .006)
    boots(p, -.55, .45, 0, 8), boots(p, .30, .50, 0, -12, "leather", True)
    a.marker("drip", (-.15, .2, .95))
    p.col((-1.15, 0, 0), (1.15, .24, .85))


# -- shrines ---------------------------------------------------------------------------------------------------------------
@prop(**ATWALL, sockets="2 m of wall, 0.9 m deep; node `flames`, marker `light` (warm, 3 m, flicker), marker `item`")
def set_shrine_a(a):
    """Nine helmets, one candle for each. The photographs were taken on a good day."""
    p, q = a.part(), a.part("flames")
    crate_lo(p, -.45, .32, 0, .85, .55, .50), crate_lo(p, .45, .32, 0, .85, .55, .50, 1), crate_lo(p, 0, .20, .50, .95, .34, .30)
    sheet(p, lambda s, r: (-.60 + 1.2 * s, .02 + .40 * min(1, r * 1.55) + (.02 if r > .65 else 0) + .008 * n3(s * 6, r * 3, 1) * (r > .6), .812 - max(0, r - .65) * .95 * (1 + .12 * math.sin(s * 14))), 12, 8, home("linen"), 1.2, .7, two=False)
    m = (ORANGE, CREAM, PRED)
    for i, (x, y, z) in enumerate([(-.40, .18, .82), (0, .17, .82), (.40, .18, .82), (-.72, .32, .50), (.72, .32, .50), (-.98, .30, 0), (.99, .30, 0), (-.62, .85, 0), (.62, .85, 0)]):
        hardhat(p, x, y, z, m[(i * 2 + i // 3) % 3], (i * 53) % 40 - 20)
    for i, (x, y, z) in enumerate([(-.20, .30, .82), (.20, .32, .82), (.02, .34, .82), (-.52, .50, .50), (.50, .52, .50), (.80, .53, .50), (-.80, .54, .50), (-.28, .82, 0), (.30, .86, 0)]):
        candle(p, q, x, y, z, (.10, .06, .13, .05, .09, .035, .07, .08, .05)[i], .024, ("enamel_cream", None, "enamel_blue")[i % 3])
    with panel(p, (0, .004, 1.35)):
        for i in range(9):
            pin(p, -.50 + .125 * i + .015 * (i % 2), .10 * math.sin(i * 1.9) + .22 - .06 * abs(i - 4) * .6, .13, .165, PHOTOS[(i * 3) % 4], (i * 37) % 17 - 8, .004 + .002 * (i % 2))
        pin(p, 0, -.20, .27, .17, LETTER, 2), pin(p, .34, -.18, .20, .20, DRAWING, -5)
    bottle_(p, .10, .52, .50, "enamel_red"), cup(p, -.06, .52, .50, "enamel_cream", 4), flat(p, 0, .95, .004, .26, .17, LETTER, 14), p.tube([(-.12, .70, .008), (.05, .74, .02), (.16, .70, .01)], .006, home("leaf"), 4, wear=0)
    a.marker("light", (0, .55, 1.05)), a.marker("item", (0, .52, .52))


@prop(**FREE, sockets="1.4 x 1.1 m, 1.4 m high; node `flames`, marker `light`, marker `item`")
def set_shrine_b(a):
    """One grave's worth of things: shovel driven into the stones, helmet on top, boots below, a lantern somebody keeps filled."""
    p, q = a.part(), a.part("flames")
    g = p.rng
    stones(p, [(math.cos(t) * k, math.sin(t) * k * .8, .06, s) for t, k, s in [(g.uniform(0, 6.3), g.uniform(0, .42), g.uniform(.16, .32)) for _ in range(20)]], ROCK, 3)
    stones(p, [(.05 * math.cos(i * 2), -.05 + .1 * math.sin(i * 2), .20, .28) for i in range(4)], ROCK, 9)
    with p.at((0, -.02, .15), rot(4, -5, 0)):
        p.tube([(0, 0, 0), (0, 0, 1.05)], .019, OAK, 7), p.box((0, 0, 1.08), (.14, .03, .035), OAK, .008), hardhat(p, 0, 0, 1.06, ORANGE, 12, 10)
        p.tube([(-.02, .02, .92), (.03, .035, .80), (.0, .03, .70), (-.03, .02, .80), (.02, .0, .92)], .004, STEEL, 4, wear=0), p.box((0, .035, .69), (.035, .004, .05), BRASS, .001)
        p.box((0, .03, .52), (.34, .02, .13), TIMBER, .005, grain=0), p.tube([(-.05, -.02, .56), (0, .045, .50), (.05, -.02, .46)], .007, ROPE, 4, wear=0)
    boots(p, .32, .44, .0, 12), lantern(p, q, -.32, .45, 0, 20)
    for x, y, h in ((-.10, .52, .07), (.06, .50, .045), (.55, .20, .06)):
        candle(p, q, x, y, .0, h, .022, "enamel_cream" if x < 0 else None)
    flat(p, .02, .66, .004, .13, .165, PHOTOS[1], 12), flat(p, -.52, .12, .006, .26, .17, POSTCARD, 60), tin(p, -.55, .30, 0, 2, lid=False)
    a.marker("light", (-.25, .6, .35)), a.marker("item", (.02, .62, .02))
    p.hull([(math.cos(TAU * i / 8) * .48, math.sin(TAU * i / 8) * .40, z) for i in range(8) for z in (0, .28)])


@prop(**ATWALL, sockets="1.6 m of wall, 0.8 m deep; node `flames`, node `glow` (amber), marker `light`, marker `item`")
def set_shrine_c(a):
    """The other kind of shrine: amber on a red cloth, candles, a pressure gauge at zero, cards that all say thank you."""
    p, q, s_ = a.part(), a.part("flames"), a.part("glow")
    p.lathe([(.36, 0), (.36, .72), (.34, .74), (0, .74)], TEAL, (0, .40, 0), seg=16, worn=(1,))
    for z in (.24, .50):
        p.lathe([(.362, -.02), (.378, 0), (.362, .02)], TEAL, (0, .40, z), seg=16, wear=.5)
    grid(p, lambda s, r: ((lambda t, k: (math.cos(t) * min(k, .385 + .012 * math.sin(9 * t)), .40 + math.sin(t) * min(k, .385 + .012 * math.sin(9 * t)), .752 - max(0, k - .37) * (1 + .3 * math.sin(4 * t))))(TAU * s, .001 + .62 * r)), 24, 6, home("enamel_red"), uv=lambda s, r, v: (v.x * .5, v.y * .5), wrap=True)
    g = p.rng
    s_.max_angle = 25
    for i in range(5):
        t, k = i * 2.4 + .6, .055 * i ** .6
        with s_.at((-.02 + math.cos(t) * k, .32 + math.sin(t) * k, .735), rot(-math.sin(t) * k * 330, math.cos(t) * k * 330, 40 * i)):
            crystal(s_, .33 - .042 * i, .062 - .005 * i, AMBER)
    for i, (x, y, z) in enumerate([(-.22, .55, .752), (.24, .52, .752), (.03, .68, .752), (-.55, .40, 0), (.56, .46, 0), (-.50, .66, 0), (.42, .74, 0)]):
        candle(p, q, x, y, z, (.12, .07, .05, .16, .10, .06, .08)[i], .026)
    with panel(p, (0, .004, 1.45)):
        pin(p, 0, .10, .32, .42, MAG, 0)
        for i, (x, y, b) in enumerate(((-.34, .05, LETTER), (.34, .12, LETTER), (-.32, -.18, POSTCARD), (.33, -.10, BIRTHDAY))):
            pin(p, x, y, .26, .17, b, (i * 31) % 13 - 6)
    p.lathe([(.075, 0), (.08, .04), (.07, .045), (.069, .035), (0, .035)], BRASS, (.10, .66, .83), (0, 1, .4), 12), dish(p, -.12, .66, .752, "enamel_cream", .07), stool(p, -.62, .95, 20, .30, home("wool_blue"))
    a.marker("light", (0, .7, 1.1)), a.marker("item", (.0, .75, .76))
    p.col((-.37, .02, 0), (.37, .78, .76))


# -- rock shelves --------------------------------------------------------------------------------------------------------------
def ledges(p, L, steps, mat, seed, nx=30, top=None):
    """Bedded rock stepping out of the wall. steps: (height, depth) from the floor up; each bed has a flat top, a broken face, and its own length."""
    import random
    g = random.Random(seed)
    span_ = [(g.uniform(-.10, .10) * L, L * (.50 - .05 * k) * g.uniform(.86, 1)) for k in range(len(steps))]
    p.max_angle = 30

    def one(x, k):
        c, w = span_[k]
        e = max(0, 1 - abs((x - c) / w) ** 4) ** .8
        q = round(n3(x * 1.9, k * 3.7, seed) * 5) / 5  # joints: the face breaks back in blocks
        return max(0, steps[k][1] * e * (1 + .55 * q) + .06 * n3(x * 6, k * 2, seed + 5) * e)

    def d(x, k):
        return max(one(x, j) * (1 if j == k else .98) for j in range(k, len(steps)))
    rows, z0 = [], 0
    for k, (z1, _) in enumerate(steps):
        h = z1 - z0
        rows += [(z0, k, 1.0, 0), (z0 + h * .28, k, .97, 1), (z0 + h * .34, k, 1.05, 1), (z0 + h * .70, k, 1.0, 1), (z0 + h * .76, k, 1.06, 1), (z1 - .035, k, 1.03, .5), (z1, k, .97, 0)]
        z0 = z1
    rows.append((z0 + .02, len(steps) - 1, 0, 0))

    def f(s, r):
        z, k, m, j = rows[round(r * (len(rows) - 1))]
        x = (s - .5) * L
        dd = d(x, k)
        jag = (.09 * n3(x * 5, z * 6, seed + 9) + .05 * n3(x * 13, z * 12, seed + 4)) * j * min(1, dd * 4)
        return x + .07 * n3(x * 4, z * 5, seed) * j, max(-.06, dd * m + jag - .07 * max(0, 1 - dd * 9)), max(0, z + (.05 * n3(x * 1.1, k, seed + 2) if z else 0))
    grid(p, f, nx, len(rows) - 1, mat, uv=lambda s, r, v: (v.x * .5, (v.z + v.y) * .5), flip=True)
    return d


@prop(**{**ATWALL, "budget": 3000}, sockets="4 m along the wall, 1 m deep, tops at 0.45, 0.95 and 1.5 m: climbable; markers `item`, `lamp`")
def set_shelf_a(a):
    """Bedded rock ledges, wide and low. Things get left on them."""
    p = a.part()
    st = [(.45, 1.05), (.95, .72), (1.5, .42)]
    ledges(p, 4, st, ROCK, 2)
    g = p.rng
    for i, (x, y, z, w) in enumerate(((-1.2, .80, .40, .9), (.9, .86, .36, 1.1), (-.2, .50, .88, 1.0), (1.2, .30, 1.36, .7))):
        p.rock((x, y, z), (w, .55, .16), ROCK, 60 + i, 14, r=rot(3, -3, 12 * (-1) ** i))
    stones(p, [(g.uniform(-1.9, 1.9), g.uniform(.75, 1.35), .03, g.uniform(.10, .34)) for _ in range(18)] + [(-.9, .62, .50, .22), (1.1, .60, .5, .30), (.3, .36, 1.0, .18)], ROCK, 4)
    for z, d_ in st:
        p.col((-1.6, 0, 0), (1.6, d_ * .92, z))
    a.marker("item", (-.3, .85, .48)), a.marker("lamp", (.7, .5, .98))


@prop(**{**ATWALL, "budget": 3500}, sockets="4 m along the wall, 0.9 m deep, tops at 0.7 and 1.3 m, overhang above; markers `item`, `lamp`")
def set_shelf_b(a):
    """Rock shelf somebody lived on: bedroll, lantern, tins, a tally scratched by candlelight."""
    p, q = a.part(), a.part("flames")
    ledges(p, 4, [(.70, .95), (1.30, .30)], ROCK, 8)
    with p.at((0, 0, 3.0), rot(0, 180, 0)):
        ledges(p, 3.6, [(.35, .85), (.8, .45)], ROCK, 12, 16)
    sheet(p, lambda s, r: (-1.15 + 1.7 * s, .12 + .62 * r + .02 * n3(s * 6, r * 2, 1), .755 + .03 * math.sin(math.pi * r) + .015 * n3(s * 9, r * 6, 4)), 12, 6, home("plaid"), 1.7, .62, t=.03)
    p.blob((-1.0, .42, .83), .20, home("canvas"), 1, .15, 2, (.7, 1.1, .42), 2), lantern(p, q, .78, .42, .72, 30), tin(p, 1.0, .38, .72, 1), tin(p, 1.08, .50, .72, 3, lid=False), cup(p, .72, .62, .72, "enamel_blue", 1), book(p, .35, .66, .79, 9, 30)
    boots(p, .1, 1.20, 0, 15), candle(p, q, 1.22, .36, .72, .06)
    p.box((-1.35, .4, .84), (.34, .28, .22), GREY, .012)
    g = p.rng
    stones(p, [(g.uniform(-1.8, 1.8), g.uniform(.85, 1.2), .03, g.uniform(.10, .24)) for _ in range(16)], ROCK, 6)
    a.marker("item", (.35, .6, .84)), a.marker("lamp", (.78, .45, .95)), a.marker("light", (.78, .6, 1.0))
    p.col((-1.65, 0, 0), (1.65, .85, .72))


@prop(**{**ATWALL, "budget": 2600, "origin": "on the wall, at the shelf's top; hang it anywhere"}, sockets="2.4 m wide, 0.8 m deep, 0.9 m of rock under it; top is level; markers `item`, `item_2`")
def set_shelf_c(a):
    """Single ledge jutting from a wall, dripping underneath. Put it high for something to look down from."""
    p = a.part()

    def f(s, r):
        t = -math.pi * .5 + math.pi * s
        x, e = math.sin(t), math.cos(t)
        if r < .3:
            k = r / .3
            return 1.2 * x * k, .80 * e ** .7 * k * (1 + .12 * n3(x * 2, 0, 1)), .015 * n3(x * 4 * k, e * 4 * k, 2)
        u = (r - .3) / .7
        w = (1 - u) ** 1.3
        n = 1 + .16 * n3(x * 2.2, u * 3, 3) + .10 * n3(x * 6, u * 7, 5)
        return 1.2 * x * (.25 + .75 * w) * n, .80 * e ** .7 * (w * .96 + .04) * n, -.03 - .85 * u + .05 * n3(x * 3, u * 4, 6)
    grid(p, f, 22, 14, ROCK, uv=lambda s, r, v: (v.x * .5, (v.y + v.z) * .5), flip=False)
    for i in range(7):
        x, y = -.8 + .27 * i, .22 + .10 * (i % 3)
        h = .12 + .13 * ((i * 5) % 4) / 2
        spike(p, x, y, -.22 - .10 * (i % 2), .05 + .014 * (i % 3), h + .22, i, seg=7)
    stones(p, [(-.7, .32, .04, .22), (.75, .28, .04, .28), (.62, .46, .03, .14)], ROCK, 14)
    a.marker("item", (0, .42, .02)), a.marker("item_2", (-.35, .3, .02))
    p.hull([(-1.1, 0, 0), (1.1, 0, 0), (-.75, .6, 0), (.75, .6, 0), (0, .76, 0), (-.5, 0, -.7), (.5, 0, -.7)])


# -- roots ------------------------------------------------------------------------------------------------------------------------
def root(p, start, dirn, L, r, g, mat, depth=0, pull=(0, 0, -.5), surf=None, tw=.5, kids=2):
    """A root that wanders, thins and forks. surf(v) puts a point back on the wall or the floor."""
    q, d, pts, rad = V(*start), V(*dirn).normalized(), [], []
    n = max(4, int(5 + L * 1.6)) if not depth else 5
    for i in range(n):
        t = i / (n - 1)
        rr = r * (1 - t) ** .8 + .004
        if surf:
            q = surf(q, rr)
        pts.append(q.copy()), rad.append(rr / r)
        if depth < 2 and i in ((n // 3, 2 * n // 3) if kids > 1 else (n // 2,)):
            side = d.cross(V(g.gauss(0, 1), g.gauss(0, 1), g.gauss(0, 1))).normalized()
            root(p, q, d + side * .9, L * g.uniform(.4, .6) * (1 - t * .5), rr * .72, g, mat, depth + 1, pull, surf, tw, kids)
        d = (d + V(g.gauss(0, tw), g.gauss(0, tw), g.gauss(0, tw)) * .55 + V(*pull) * .3).normalized()
        q = q + d * L / (n - 1)
    k0 = len(p.verts)
    p.tube(pts, r, mat, 7 if not depth else (5 if depth == 1 else 4), radii=rad, wear=.05, caps=False)


@prop(**{**ATWALL, "origin": "ceiling edge of the wall: hang it 4 m up (or at the ceiling)"}, sockets="3 m wide, runs 3.4 m down the wall; marker `drip`")
def set_roots_a(a):
    """Roots come through the top of the wall and feel their way down. What they belong to is not on any drawing."""
    import random
    p, g = a.part(), random.Random(5)

    def surf(v, r):
        return V(v.x, max(r * .7, min(v.y, .22)), min(v.z, -.02))
    for i, x in enumerate((-.95, -.45, .05, .5, 1.0)):
        root(p, (x, .10, .0), (g.uniform(-.3, .3), .05, -1), (2.4, 3.3, 2.1, 2.9, 1.7)[i], (.06, .085, .05, .07, .05)[i], g, TIMBER, 0, (0, -.1, -.6), surf, .55)
    for i in range(9):
        x = g.uniform(-1.3, 1.3)
        L = g.uniform(.3, .9)
        p.tube([(x, .14, 0), (x + g.uniform(-.06, .06), .20, -L * .5), (x + g.uniform(-.12, .12), .19, -L)], .009, TIMBER, 4, radii=[1, .7, .3], caps=False, wear=0)
    a.marker("drip", (-.45, .2, -3.2))


@prop(**{**SET, "origin": "ceiling: hang it at the ceiling's height"}, sockets="2.4 m across, hangs 2 m; brush through it, no collision; markers `drip`, `item` (something caught in it)")
def set_roots_b(a):
    """A hanging mat of roots with a miner's lamp caught in it, still up there."""
    import random
    p, g = a.part(), random.Random(11)
    for i in range(8):
        t, k = i * 2.4, .16 + .11 * i
        root(p, (math.cos(t) * k, math.sin(t) * k * .8, 0), (math.cos(t) * .25, math.sin(t) * .25, -1), g.uniform(1.1, 2.0), g.uniform(.035, .065), g, TIMBER, 1, (0, 0, -.7), None, .55, 2)
    for i in range(16):
        t, k = i * 2.4 + 1, .12 * i ** .8
        x, y, L = math.cos(t) * k, math.sin(t) * k * .8, g.uniform(.4, 1.3)
        p.tube([(x, y, 0), (x + g.uniform(-.08, .08), y + .04, -L * .5), (x + g.uniform(-.14, .14), y, -L)], .008, TIMBER, 4, radii=[1, .7, .3], caps=False, wear=0)
    patch(p, 1.25, 1.05, .09, home("soil"), 4)
    with p.at((.18, .12, -1.25), rot(24, 14, 0)):
        p.lathe([(.05, 0), (.055, .10), (.05, .12), (.02, .14)], BRASS, seg=9, wear=.3, cap0=True), p.lathe([(.05, 0), (.06, .02), (.05, .025), (0, .02)], STEEL, (0, .05, .07), (0, 1, 0), 9), p.tube([(0, 0, .14), (.02, 0, .24), (.0, .02, .34)], .006, LEATH, 4, wear=0)
    a.marker("drip", (0, 0, -1.9)), a.marker("item", (.18, .15, -1.2))


@prop(**{**FREE, "budget": 5000}, sockets="3.4 x 3 m of floor, 0.35 m high; walkable over (no collision), keep it off patrol lines; marker `item`")
def set_roots_c(a):
    """Roots across a floor, prising up the plates of it, meeting at a hole that was not there last year."""
    import random
    p, g = a.part(), random.Random(23)

    def surf(v, r):
        return V(v.x, v.y, max(r * .45, min(v.z, .16 + r)))
    for i in range(7):
        t = TAU * i / 7 + g.uniform(-.2, .2)
        root(p, (math.cos(t) * .16, math.sin(t) * .14, .16), (math.cos(t), math.sin(t), .10), g.uniform(1.1, 1.7), g.uniform(.055, .095), g, TIMBER, 0, (math.cos(t) * .3, math.sin(t) * .3, -.45), surf, .5)
    p.blob((0, 0, .0), .42, home("soil"), 2, .3, 4, (1.1, 1, .45), 3)
    stones(p, [(math.cos(i * 1.7) * (.45 + .06 * (i % 4)), math.sin(i * 1.7) * .45, .04, .14 + .05 * (i % 3)) for i in range(11)], CON, 13)
    for x, y, r in ((.55, .35, rot(-14, 12, 20)), (-.6, -.30, rot(12, -16, 50))):
        slab(p, (x, y, .09), .62, .5, .07, r, 31, bars=False, n=6)
    a.marker("item", (.1, .55, .03))


# -- stone drips ----------------------------------------------------------------------------------------------------------------------
def patch(p, rx, ry, depth, mat, seed, up=False):
    """Uneven crust on a ceiling (or a floor) that runs out into the plane at a ragged edge."""
    s_ = 1 if up else -1

    def f(s, r):
        t, k = TAU * s, 1 - r * .999
        e = 1 + .22 * n3(math.cos(t) * 1.4, math.sin(t) * 1.4, seed)
        x, y = math.cos(t) * k * rx * e, math.sin(t) * k * ry * e
        return x, y, s_ * (depth * (1 - k ** 2.2) + (.09 * n3(x * 4, y * 4, seed) + .05 * n3(x * 9, y * 9, seed)) * (1 - k ** 6) - .03 * k ** 4)
    p.max_angle = max(p.max_angle, 70)
    grid(p, f, 26, 9, mat, uv=lambda s, r, v: (v.x * .5, v.y * .5), wrap=True, flip=not up)


def spike(p, x, y, z, r, L, seed, mat=ROCK, seg=9, up=False):
    """Dripstone. Hanging ones are long and slim with a flared root; standing ones are blunt, stacked like melted wax."""
    n = max(6, int(L * 9) + 4)
    prof = []
    for i in range(n):
        t = i / (n - 1)
        if up:
            t = 1 - (1 - t) ** 1.6
            k = max(0, 1 - t ** 3) ** .5 * (1 - .50 * t) + .9 * max(0, .16 - t) * 2
            k *= 1 + .10 * n3(t * 9 * L + 2, seed, 4)
        else:
            k = .16 + .62 * (1 - t) ** 1.5 + 1.3 * max(0, .13 - t) * 3 + .10 * n3(t * 11, seed, 6)
            k *= 1 - max(0, t - .94) / .06 * .93
        prof.append((max(.003, r * k * (1 + .16 * n3(t * 7, seed, 1))), L * t))
    s = 1 if up else -1

    def f(a_, b):
        i, t = round(b * (n - 1)), TAU * a_ * s
        q, h = prof[i]
        lean = .07 * L * (h / L) ** 1.5
        k = q * (1 + .13 * math.sin(3 * t + seed) + .07 * math.sin(5 * t + seed * 2 + h * 3))
        return x + math.cos(t) * k + lean * n3(seed, h * 1.2, 3) * 1.6, y + math.sin(t) * k + lean * n3(seed, h * 1.2, 8) * 1.6, z + s * h
    grid(p, f, seg, n - 1, mat, uv=lambda a_, b, v: (max(1, round(TAU * r)) * a_ * .5, v.z * .5), wrap=True)


@prop(**{**SET, "budget": 3500, "origin": "ceiling: hang it at the ceiling's height", "wet": [lambda p, n: min(1, .3 + max(0, -p.z) * .5)]}, sockets="2.6 x 2 m, longest reaches 1.7 m down; markers `drip_1` to `drip_3`")
def set_stone_a(a):
    """Stalactites, wet, in a family. Each drip lands where the last one did."""
    p = a.part()
    for i, (x, y, r, L) in enumerate(((0, 0, .20, 1.7), (.42, .18, .13, 1.05), (-.40, .22, .15, 1.25), (.10, -.42, .12, .85), (-.75, -.12, .10, .62), (.82, -.20, .11, .74), (-.20, .55, .08, .48), (.55, -.52, .07, .40), (1.05, .30, .06, .32), (-1.0, .30, .07, .38), (-.45, -.55, .06, .34), (.28, .52, .06, .55))):
        spike(p, x, y, .02, r, L, i * 3 + 1)
    g = p.rng
    for i in range(16):
        t, k = i * 2.4 + .5, .16 + .15 * i ** .6
        spike(p, math.cos(t) * k * 1.25, math.sin(t) * k * .85, .02, g.uniform(.022, .045), g.uniform(.12, .42), 60 + i, seg=5)
    patch(p, 1.45, 1.05, .10, ROCK, 6)
    for i, (x, y, z) in enumerate(((0, 0, -1.75), (.42, .18, -1.1), (-.40, .22, -1.3))):
        a.marker(f"drip_{i + 1}", (x, y, z))


@prop(**{**FREE, "budget": 3500, "wet": [lambda p, n: .55]}, sockets="2.2 x 1.8 m, 1.35 m high; cover for a crouching player; place under set_stone_a; marker `item`")
def set_stone_b(a):
    """Stalagmites round a small basin of clear water."""
    p = a.part()
    for i, (x, y, r, L) in enumerate(((-.35, -.25, .24, 1.35), (.12, -.42, .17, .85), (-.78, .05, .16, .62), (.62, -.25, .15, .55), (-.62, -.60, .12, .45), (.95, .10, .10, .32), (-1.0, -.30, .09, .28), (.40, -.72, .09, .36))):
        spike(p, x, y, -.03, r, L, i * 5 + 2, seg=11, up=True)
    grid(p, lambda s, r: ((lambda t, k: (.15 + math.cos(t) * k * 1.15 * (1 + .08 * math.sin(3 * t)), .28 + math.sin(t) * k * .8 * (1 + .1 * math.cos(2 * t)), .13 * math.exp(-((k - .42) / .10) ** 2) + .02 * n3(math.cos(t) * k * 6, math.sin(t) * k * 6, 1) + .035 - .07 * min(1, k / .78) ** 4))(TAU * s, .78 * (1 - r) + .001)), 24, 8, ROCK, uv=lambda s, r, v: (v.x * .5, v.y * .5), wrap=True)
    p.lathe([(.40, .075), (0, .075)], GLASS, (.15, .28, 0), seg=18, squash=.72)
    stones(p, [(1.0, .55, .02, .16), (-.55, .62, .02, .20), (.75, .72, .02, .12), (-.9, .4, .02, .14)], ROCK, 21)
    a.marker("item", (.15, .3, .06))
    p.hull([(-.62, -.5, 0), (-.08, -.5, 0), (-.08, 0, 0), (-.62, 0, 0), (-.35, -.25, 1.2)]), p.col((-.05, -.58, 0), (.28, -.28, .7)), p.col((-.92, -.08, 0), (-.64, .18, .5))


@prop(**{**SET, "budget": 3500, "origin": "floor centre; fits a 4 m storey", "wet": [lambda p, n: .5]}, sockets="1.6 x 1.3 m, 4 m high: a column to break a sight line")
def set_stone_c(a):
    """Dripstone column, floor to ceiling, with curtains where it met itself."""
    p = a.part()

    def f(s, r):
        t, z = TAU * s, 4 * r
        w = .20 + .42 * (abs(r - .52) * 2) ** 2.2 + .05 * math.sin(z * 5 + math.sin(3 * t)) + .06 * n3(math.cos(t) * 2, math.sin(t) * 2, z * 1.4)
        k = w * (1 + .16 * abs(math.sin(4.5 * t + z * .4)) ** .6)
        return math.cos(t) * k + .10 * math.sin(z * .9), math.sin(t) * k * .88, z
    grid(p, f, 26, 26, ROCK, uv=lambda s, r, v: (1.5 * s, 2 * r), wrap=True)
    for i, (x, y, r, L, up) in enumerate(((.60, .2, .10, .9, False), (-.55, .30, .12, 1.2, False), (.2, -.55, .09, .7, False), (.62, -.10, .13, .7, True), (-.62, .12, .10, .5, True), (.10, .62, .08, .4, True))):
        spike(p, x, y, 0 if up else 4, r, L, i * 7, up=up)
    p.hull([(math.cos(TAU * i / 8) * .42, math.sin(TAU * i / 8) * .38, z) for i in range(8) for z in (0, 4)])


# -- crystals ------------------------------------------------------------------------------------------------------------------------------
CRYST = "mat_crystal"


def crystal(p, h, r, mat=CRYST, seg=6):
    """Six-sided, flat-faced, one tip facet larger than the rest."""
    import random
    g = random.Random(int(h * 1000) + int(r * 7000))
    k = [g.uniform(.72, 1.15) for _ in range(seg)]
    ring = lambda s, z, tilt=0: [(math.cos(TAU * i / seg) * r * k[i] * s, math.sin(TAU * i / seg) * r * k[i] * s, z + tilt * math.cos(TAU * i / seg)) for i in range(seg)]
    tip = h - r * 1.9
    vs = ring(.82, 0) + ring(1, h * .35) + ring(.92, tip, r * .5) + [(r * .30, 0, h)]
    fs = [(j * seg + i, j * seg + (i + 1) % seg, (j + 1) * seg + (i + 1) % seg, (j + 1) * seg + i) for j in range(2) for i in range(seg)] + [(2 * seg + i, 2 * seg + (i + 1) % seg, 3 * seg) for i in range(seg)]
    per = [i / seg * max(.25, r * 3) for i in range(seg + 1)]
    uv = [[(per[i], vs[f[0]][2] * .5), (per[i + 1], vs[f[1]][2] * .5), (per[i + 1], vs[f[2]][2] * .5), (per[i], vs[f[3]][2] * .5)] for f in fs[:2 * seg] for i in [f[0] % seg]] + [[(per[i], vs[f[0]][2] * .5), (per[i + 1], vs[f[1]][2] * .5), (per[i] + .03, h * .5)] for f in fs[2 * seg:] for i in [f[0] % seg]]
    p.mesh(vs, fs, mat, uv, .25)


def spray(p, c, n, R, H, r, mat, seed, lean=55, m=None):
    import random
    g = random.Random(seed)
    with p.at(c, m):
        for i in range(n):
            t, k = i * 2.4 + g.uniform(-.3, .3), (i / n) ** .6
            h = H * (1 - .72 * k) * g.uniform(.8, 1.12)
            with p.at((math.cos(t) * R * k, math.sin(t) * R * k, -.03), rot(0, 0, math.degrees(t)) @ rot(0, lean * k * g.uniform(.7, 1.15), 0) @ rot(0, 0, 60 * g.random())):
                crystal(p, h, r * (1 - .5 * k) * g.uniform(.8, 1.2), mat)


FACET = dict(SET, budget=2500, wet=[lambda p, n: .5])


@prop(**{**FACET, "origin": "floor centre"}, sockets="1.8 x 1.5 m, 1.25 m high; marker `light` (cold, faint, optional)")
def set_crystals_a(a):
    """Pale crystals out of split rock, waist high."""
    p = a.part()
    p.max_angle = 25
    spray(p, (0, 0, .10), 16, .42, 1.2, .105, CRYST, 2), spray(p, (.62, .22, .04), 9, .22, .5, .05, CRYST, 5), spray(p, (-.60, .30, .04), 8, .20, .42, .045, CRYST, 8)
    stones(p, [(math.cos(i * 1.3) * (.42 + .10 * (i % 3)), math.sin(i * 1.3) * (.36 + .08 * (i % 3)), .05, .28 + .07 * (i % 3)) for i in range(13)], ROCK, 31)
    a.marker("light", (0, .3, .7))
    p.hull([(math.cos(TAU * i / 8) * k, math.sin(TAU * i / 8) * k * .85, z) for i in range(8) for k, z in ((.58, 0), (.35, .8))])


@prop(**{**FACET, "origin": "on the wall, centre of the group; hang it anywhere, any way up"}, sockets="2 x 1.6 m, stands 0.7 m out of the wall; marker `light`")
def set_crystals_b(a):
    """A vein opened in the wall and lined with crystal."""
    p = a.part()
    p.max_angle = 25
    M = rot(-90, 0, 0)
    for i, (x, z, n, R, H, r) in enumerate(((0, 0, 13, .30, .62, .07), (-.48, .28, 9, .20, .42, .05), (.45, -.26, 10, .22, .48, .05), (-.82, .52, 6, .13, .25, .035), (.82, -.50, 6, .13, .28, .035))):
        spray(p, (x, .04, z), n, R, H, r, CRYST, i + 20, 60, M)
    stones(p, [(-1.0 + .17 * i, .02, .62 - .105 * i + (.30 if i % 2 else -.30) * (1 - abs(i - 6) / 9), .30 + .05 * (i % 3)) for i in range(13)], ROCK, 44)
    a.marker("light", (0, .5, 0))


@prop(**{**FACET, "origin": "floor centre"}, sockets="1.7 x 1.4 m, 0.95 m high; node `glow` (the amber, it breathes light), marker `light` (amber, 3 m)")
def set_crystals_c(a):
    """Raw amber in the rock, the thing the whole mine is for, warm to stand beside. One piece has been levered out."""
    p, q = a.part(), a.part("glow")
    p.max_angle = q.max_angle = 25
    spray(q, (0, 0, .10), 13, .36, .90, .10, AMBER, 13, 60), spray(q, (.58, .15, .04), 7, .18, .36, .05, AMBER, 15), spray(q, (-.50, .32, .03), 6, .16, .30, .045, AMBER, 17)
    stones(p, [(math.cos(i * 1.3) * (.38 + .10 * (i % 3)), math.sin(i * 1.3) * (.33 + .08 * (i % 3)), .06, .28 + .08 * (i % 3)) for i in range(13)], ROCK, 57)
    p.tube([(.75, .55, .015), (.25, .62, .10), (.12, .52, .20)], .014, STEEL, 6, wear=.4)
    with q.at((-.10, .74, .05), rot(0, 82, 40)):
        crystal(q, .30, .05, AMBER)
    a.marker("light", (0, .3, .6))
    p.hull([(math.cos(TAU * i / 8) * k, math.sin(TAU * i / 8) * k * .85, z) for i in range(8) for k, z in ((.55, 0), (.3, .6))])
