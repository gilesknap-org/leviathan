"""Heavy plant: pumps, generator, fan, minecarts, drill rig, pipework."""
from mathutils import noise

from fittings import *


def flange(p, c, axis, r, mat=STEEL, bolts=8, t=.045, bolt_r=.018):
    p.cyl(c, r, t, mat, axis, 16, .008)
    m, c = frame(axis), V(*c)
    for i in range(bolts):
        a = math.tau * (i + .5) / bolts
        q = V(math.cos(a), math.sin(a), 0) * r * .86
        p.bolt(c + m @ (q + V(0, 0, t / 2)), axis, bolt_r, .016)


def spiral(p, c, r0, r1, s0, s1, mat, up=.6, turns=1.0, n=26, bolts=True):
    """Volute casing in the YZ plane, discharge going up on the +Y side."""
    pts, rad = [], []
    for i in range(n + 1):
        t = i / n
        a = math.radians(0 - 360 * turns * (1 - t))
        R = r0 + (r1 - r0) * t
        pts.append((c[0], c[1] + math.cos(a) * R, c[2] + math.sin(a) * R)), rad.append(s0 + (s1 - s0) * t)
    pts.append((c[0], c[1] + r1, c[2] + up)), rad.append(s1)
    p.tube(pts, 1, mat, 12, radii=rad, wear=.12)
    k = len(p.uvs) - 12 * (n + 1) - 2
    for q in range(k, len(p.uvs)):  # radius 1 was nominal
        p.uvs[q] = [(u * s1, v) for u, v in p.uvs[q]]
    return pts[-1]


def motor(p, c, r, L, mat, fins=20, axis=(1, 0, 0)):
    c, m = V(*c), frame(axis)
    p.lathe([(r * .93, -L / 2), (r * .93, L / 2)], mat, c, axis, 20)
    for s in (-1, 1):
        p.lathe([(0, .1), (r * .55, .1), (r * .9, .05), (r * 1.02, 0), (r * 1.02, -.07), (r * .93, -.08)], mat, c + m @ V(0, 0, s * L / 2), V(*axis) * s, 20, worn=(2, 3))
    for i in range(fins):
        a = math.tau * i / fins
        d = m @ V(math.cos(a), math.sin(a), 0)
        if d.z < -.72:
            continue
        ang = math.degrees(math.atan2(d.z, d.y))
        p.box(c + d * r * .97, (L * .92, r * .13, .018), mat, 0, rot(ang, 0, 0), skip="xXy")


PUMP = dict(ao=1.2, budget=10000, yaw=35, wet=[lambda p, n: max(0, .8 - p.z * 1.6)], origin="floor centre of the bed plate", sockets="node `shaft` spins about X; suction flange at x = -1.75, y = 0.85; discharge flange at y = 2.6, z = -0.52; takes pipe_* pieces")


@prop(**PUMP)
def pump(a):
    """Running pump, plate PUMP 1. 3.4 x 2.6 x 1.5 m: finned motor, guarded coupling, volute casing. Stand it beside pump_2 and pump_3; there is no running Pump Four."""
    pump_body(a.part(), a, TEAL, 1)


for n_ in (2, 3):
    variant(f"pump_{n_}", "props", f"Running pump, plate PUMP {n_}. Otherwise the same as `pump`.", lambda a, n_=n_: pump_body(a.part(), a, TEAL, n_), **PUMP)


def pump_body(p, a, body, number, rusty=False):
    p.box((.1, 0, .1), (3.3, 1.35, .2), CON, .03, skip="z", tess=(.6, .6, 0))
    for s in (-1, 1):
        p.box((.15, s * .45, .27), (3.0, .16, .14), STEEL if not rusty else RUST, .012, tess=(.7, 0, 0))
    M = RUST if rusty else GREY
    cz = .85
    # motor
    if not rusty:
        motor(p, (1.05, 0, cz), .5, 1.15, M)
    else:
        motor(p, (1.05, 0, cz), .5, 1.15, RUST)
    for x in (.7, 1.4):
        p.prism([(-.42, 0), (.42, 0), (.3, .32), (-.3, .32)], .12, M, .012, "yz", (x, 0, .33))
    p.box((1.05, .28, cz + .47), (.42, .34, .26), M, .025), p.tube(fillet([(1.05, .44, cz + .42), (1.05, .72, cz + .42), (1.05, .72, .06)], .12, 3), .028, RUB, 7)
    # pedestal and coupling
    p.box((.12, 0, .56), (.3, .42, .46), body, .03), p.cyl((.12, 0, cz), .17, .34, body, (1, 0, 0), 16, .02)
    # casing: volute, back plate, suction eye
    c = (-.62, 0, cz)
    top = spiral(p, c, .34, .52, .15, .27, body, .9)
    p.cyl((c[0], 0, cz), .47, .36, body, (1, 0, 0), 24, .05)
    for s in (-1, 1):
        flange(p, (c[0] + s * .2, 0, cz), (s, 0, 0), .4, body, 12, .05, .02)
    p.lathe([(.33, 0), (.24, .16), (.215, .3), (.215, .8)], body, (c[0] - .2, 0, cz), (-1, 0, 0), 18)
    flange(p, (-1.72, 0, cz), (-1, 0, 0), .33, STEEL if not rusty else RUST, 10, .06, .022)
    p.box((-.62, 0, .3), (.42, .62, .28), body, .03), p.box((-1.35, 0, .42), (.12, .3, .46), body, .014)
    # discharge
    x, y, z = top
    p.lathe([(.27, 0), (.235, .16), (.215, .3), (.215, 2.6 - z - .03)], body if not rusty else RUST, (x, y, z), seg=18)
    flange(p, (x, y, 2.57), (0, 0, 1), .33, STEEL if not rusty else RUST, 10, .06, .022), flange(p, (x, y, z + .02), (0, 0, 1), .36, body, 10, .05, .02)
    for i in range(8):  # casing ribs
        t = math.radians(100 + i * 32)
        p.box((c[0], math.cos(t) * .60, cz + math.sin(t) * .60), (.36, .045, .3), body, .008, rot(math.degrees(t) - 90, 0, 0))
    # plate, gauges
    with panel(p, (c[0] + .42 - .42, .62, .47)):
        p.box((0, 0, .0), (.5, .2, .1), GREY if not rusty else RUST, .01)
        with p.at((0, 0, .052)):
            label(p, 0, .02, .44, number - 1)
    with panel(p, (.12, .24, .62)):
        p.box((0, 0, 0), (.24, .34, .06), GREY if not rusty else RUST, .01)
        with p.at((0, 0, .03)):
            dial(p, 0, .08, .07, 0 if not rusty else 8), dial(p, 0, -.09, .06, 4 if not rusty else 13)
    p.tube(fillet([(.12, .26, .82), (-.05, .4, 1.1), (x, y - .1, 1.5)], .15, 3), .012, BRASS if not rusty else RUST, 6)
    p.col((-1.75, -.65, 0), (1.72, .68, 1.15)), p.col((-1.0, -.66, 1.1), (-.25, .8, 1.6)), p.col((-.86, .28, 1.6), (-.38, .77, 2.6)), p.col((.45, -.5, 1.1), (1.7, .5, 1.45))
    if not rusty:
        q = a.part("shaft", (.35, 0, cz))
        q.cyl((.35, 0, cz), .07, .5, STEEL, (1, 0, 0), 12, .006), q.cyl((.36, 0, cz), .19, .16, PRED, (1, 0, 0), 16, .012)
        for i in range(6):
            t = math.tau * i / 6
            q.cyl((.36, math.cos(t) * .14, cz + math.sin(t) * .14), .02, .2, BRASS, (1, 0, 0), 6, .003)
        # open guard so that the turning shows
        for i in range(5):
            t = math.radians(20 + 35 * i)
            p.tube([(.26, math.cos(t) * .27, cz + math.sin(t) * .27), (.5, math.cos(t) * .27, cz + math.sin(t) * .27)], .011, HAZ, 5)
        for x0 in (.27, .49):
            p.tube([(x0, math.cos(t) * .27, cz + math.sin(t) * .27) for t in [math.radians(10 + 20 * i) for i in range(9)]], .013, HAZ, 5)
        wheel(p, (x, y + .36, 1.95), (0, 1, 0), .19, PRED, 5, .017), p.cyl((x, y + .26, 1.95), .05, .2, BRASS, (0, 1, 0), 10, .008), p.cyl((x, y, 1.95), .26, .3, BRASS, seg=16, bevel=.03)
        for zz in (1.78, 2.12):
            flange(p, (x, y, zz), (0, 0, 1), .31, STEEL, 10, .045, .018)


STRIPPED = dict(ao=1.2, budget=10000, yaw=35, wet=[lambda p, n: max(0, .9 - p.z * 1.4)], origin="floor centre of the bed plate")


@prop(**STRIPPED)
def pump_four_dismantled(a):
    """STORY CLUE, use it once: Pump Four as it really is, stripped and rusted through for years, and the only thing in the game that wears the plate PUMP 4. Same footprint as `pump`."""
    stripped(a, 4)


@prop(**STRIPPED)
def pump_spare_dismantled(a):
    """A spare pump stripped for parts, its number plate blank. Same footprint as `pump`. For any level but the one with Pump Four."""
    stripped(a, None)


def stripped(a, number):
    p = a.part()
    R = RUST
    p.box((.1, 0, .1), (3.3, 1.35, .2), CON, .03, skip="z", tess=(.6, .6, 0))
    for s in (-1, 1):
        p.box((.15, s * .45, .27), (3.0, .16, .14), R, .012, tess=(.7, 0, 0))
    cz = .85
    # motor with its end bell off, windings showing
    p.lathe([(.465, -.55), (.465, .55), (.43, .55), (.43, .2), (.0, .2)], R, (1.05, 0, cz), (1, 0, 0), 20, cap0=True, worn=(1,))
    for i in range(20):
        t = math.tau * i / 20
        if math.sin(t) > -.72 and i not in (4, 5, 11):
            p.box((1.05, math.cos(t) * .485, cz + math.sin(t) * .485), (1.05, .065, .018), R, 0, rot(math.degrees(t), 0, 0), skip="xXy")
    for i in range(12):
        t = math.tau * i / 12
        p.box((1.42, math.cos(t) * .31, cz + math.sin(t) * .31), (.4, .13, .1), BRASS, .02, rot(math.degrees(t), 0, 0))
    for x in (.7, 1.4):
        p.prism([(-.42, 0), (.42, 0), (.3, .32), (-.3, .32)], .12, R, .012, "yz", (x, 0, .33))
    p.box((.12, 0, .56), (.3, .42, .46), TEAL, .03), p.cyl((.12, 0, cz), .17, .34, R, (1, 0, 0), 16, .02), p.cyl((-.2, 0, cz), .05, .55, R, (1, 0, 0), 10, .008)
    # lower half of the casing, still bolted down
    c = (-.62, 0, cz)
    n = 14
    for s, r in ((1, .60), (-1, .56)):
        vs, fs, uv = [], [], []
        for i in range(n + 1):
            t = math.radians(180 + 180 * i / n)
            for j in range(7):
                f = math.radians(-90 + 30 * j)
                rr = .4 + math.cos(f) * .24 * r / .6
                vs.append((c[0] + math.sin(f) * .24 * r / .6, math.cos(t) * rr, cz + math.sin(t) * rr)), uv.append((j * .06, i * .07))
        for i in range(n):
            for j in range(6):
                q = i * 7 + j
                fs.append((q, q + 1, q + 8, q + 7) if s < 0 else (q, q + 7, q + 8, q + 1))
        p.mesh(vs, fs, R if s < 0 else TEAL, uv, wear=.35)
    for y in (-.72, .72):  # split-line flange
        p.box((c[0], y * .88, cz), (.6, .16, .05), R, .008)
        for x in (-.2, 0, .2):
            p.lathe([(.024, 0), (.022, .008), (.012, .002)], RUB, (c[0] + x, y * .88, cz + .025), seg=8, cap1=True)
    p.box((-.62, 0, .27), (.42, .62, .2), TEAL, .03)
    # suction stub
    p.lathe([(.215, 0), (.215, .55), (.185, .55), (.185, .02)], R, (-1.2, 0, cz), (-1, 0, 0), 18, worn=(1,)), flange(p, (-1.72, 0, cz), (-1, 0, 0), .33, R, 6, .06, .022)
    p.lathe([(0, 0), (.21, 0)], RUB, (-1.755, 0, cz), (-1, 0, 0), 16), p.box((-1.35, 0, .42), (.12, .3, .46), R, .014)
    # upper casing dropped on its side, impeller leaning on the bed
    with p.at((-.4, 1.25, .30), rot(74, 8, 24)):
        p.lathe([(.62, -.24), (.66, -.1), (.66, .1), (.62, .24), (.40, .24), (.40, .2), (.58, .2), (.61, .08), (.61, -.08), (.58, -.2), (.40, -.2), (.40, -.24), (.62, -.24)], TEAL, (0, 0, 0), (1, 0, 0), 14, arc=180, wear=.4)
    with p.at((-1.45, .95, .32), rot(64, 0, -38)):
        p.lathe([(.34, 0), (.34, .03), (.12, .06), (.09, .2), (.05, .2)], R, seg=20, cap0=True, cap1=True, worn=(1, 3))
        for i in range(6):
            with p.at((0, 0, 0), rot(0, 0, 60 * i)):
                p.prism([(.08, 0), (.2, .05), (.33, .15), (.32, .18), (.18, .085), (.07, .03)], .13, R, .004, "xy", (0, 0, .095))
    for i, (x, y) in enumerate(((.5, .95), (.62, 1.05), (.45, 1.12), (-.9, .72), (.2, .85))):
        p.bolt((x, y, 0), (0, 0, 1), .03, .05, R)
    p.box((.75, 1.0, .02), (.4, .07, .03), STEEL, .008, rot(0, 0, 35)), p.box((1.35, .85, .03), (.5, .3, .02), FAB, .006, rot(0, 0, -12))
    with panel(p, (-.62, .62, .40)):
        p.box((0, 0, 0), (.5, .2, .1), R, .01)
        if number:
            label(p, 0, .02, .44, number - 1, .052)
    p.col((-1.75, -.65, 0), (1.72, .65, 1.1)), p.col((.45, -.5, 1.1), (1.7, .5, 1.4)), p.col((-1.0, .7, 0), (.3, 1.7, .6)), p.col((-1.75, .7, 0), (-1.1, 1.2, .55))


@prop(ao=.9, budget=6000, yaw=35, sockets="marker `exhaust`; marker `smoke`")
def generator(a):
    """Diesel generating set on a skid, 2.6 x 1.6 x 1.1 m."""
    p = a.part()
    for s in (-1, 1):
        p.box((0, s * .42, .09), (2.6, .12, .18), STEEL, .014, tess=(.7, 0, 0))
    for x in (-1.1, 0, 1.1):
        p.box((x, 0, .1), (.12, .8, .12), STEEL, .01)
    # engine
    p.box((-.35, 0, .55), (1.0, .56, .62), PRED, .03, tess=(.4, 0, .4)), p.box((-.35, 0, .26), (.94, .4, .18), GREY, .03)
    for i in range(4):
        x = -.72 + i * .245
        p.box((x, 0, .94), (.2, .44, .16), GREY, .02), p.cyl((x, .1, 1.05), .045, .08, BRASS, seg=8, bevel=.008)
        p.tube(fillet([(x, .22, .92), (x, .36, .92), (x + .05, .36, 1.02)], .06, 2), .035, RUST, 7, caps=False)
        p.tube(fillet([(x, .1, 1.07), (x, -.05, 1.12), (x, -.28, .95)], .05, 2), .009, BRASS, 5)
    p.cyl((-.33, .38, 1.04), .055, 1.05, RUST, (1, 0, 0), 9, .01), p.tube(fillet([(.18, .38, 1.04), (.32, .38, 1.04), (.32, .38, 1.55)], .1, 3), .05, RUST, 9), p.cyl((.32, .38, 1.36), .085, .3, RUST, seg=12, bevel=.03)
    p.box((-.4, .3, .6), (.5, .08, .26), GREY, .012), p.cyl((-.68, .36, .52), .075, .24, HAZ, seg=10, bevel=.014), p.cyl((-.1, .36, .48), .1, .16, GREY, (1, 0, 0), 10, .012)
    # radiator
    p.box((-1.08, 0, .68), (.16, .86, 1.0), GREY, .025), p.box((-1.165, 0, .68), (.012, .72, .84), RUB, 0)
    for i in range(12):
        p.box((-1.175, 0, .31 + i * .068), (.02, .74, .02), STEEL, .003, rot(0, 30, 0))
    p.cyl((-1.08, 0, 1.2), .05, .06, BRASS, seg=10), p.cyl((-.94, 0, .68), .33, .1, STEEL, (1, 0, 0), 18, .01, caps="none")
    p.tube(fillet([(-1.0, -.2, 1.05), (-.85, -.2, 1.12), (-.75, -.1, 1.0)], .08, 3), .035, RUB, 8)
    # alternator
    motor(p, (.62, 0, .6), .34, .72, TEAL, 0), p.box((.62, 0, .26), (.6, .5, .12), STEEL, .012)
    for i in range(10):
        t = math.tau * i / 10
        p.box((.85, math.cos(t) * .325, .6 + math.sin(t) * .325), (.16, .09, .012), RUB, 0, rot(math.degrees(t) + 90, 0, 0), skip="xX")
    p.box((.62, 0, 1.08), (.5, .44, .3), CREAM, .02)
    with panel(p, (.62, .22, 1.09)):
        dial(p, -.14, .03, .06, 2), dial(p, .0, .03, .06, 1), lamp(p, .12, .06, .012, GREEN), button(p, .12, -.02, .016), label(p, 0, -.1, .3, 7)
    p.box((1.12, 0, .5), (.3, .8, .55), GREY, .035), p.cyl((1.12, .2, .79), .05, .05, BRASS, seg=10, bevel=.01)
    a.marker("smoke", (.32, .38, 1.6))
    p.col((-1.3, -.5, 0), (1.3, .5, 1.25))


@prop(ao=.8, budget=5000, yaw=25, origin="centre of the fan, 2.4 m square frame, axis along Z", sockets="node `blades` spins about Z; frame fits a 2.4 m hole; stack centre at y = 1.2")
def fan_large(a):
    """Ventilation fan, 2.4 m, ring housing, guard bars on the front. Put a light behind the blades."""
    p = a.part()
    w, R, d = 1.2, 1.06, .42
    n = 24
    for sx in (-1, 1):
        for sz in (-1, 1):
            arc = [(sx * math.cos(t) * R, sz * math.sin(t) * R) for t in [math.pi / 2 * i / (n // 4) for i in range(n // 4 + 1)]]
            p.prism(arc + [(0, sz * w), (sx * w, sz * w), (sx * w, 0)], .06, GREY, .008, "xz", (0, d / 2 - .03, 0), bevel_angle=40)
            p.prism(arc + [(0, sz * w), (sx * w, sz * w), (sx * w, 0)], .06, GREY, .008, "xz", (0, -d / 2 + .03, 0), bevel_angle=40)
            p.bolt((sx * 1.1, d / 2, sz * 1.1), (0, 1, 0), .035)
    p.lathe([(R + .02, -d / 2 + .02), (R + .02, d / 2 - .02)], GREY, (0, 0, 0), (0, 1, 0), n), p.lathe([(R, d / 2 - .02), (R, -d / 2 + .02)], RUST, (0, 0, 0), (0, 1, 0), n)
    for s in (-1, 1):
        p.box((s * w - s * .03, 0, 0), (.06, d, 2.4), STEEL, .01, tess=(0, 0, .6)), p.box((0, 0, s * w - s * .03), (2.4, d, .06), STEEL, .01, tess=(.6, 0, 0))
    for y in (-.17,):
        for t in (45, 135):
            p.box((0, y, 0), (2.1, .05, .1), STEEL, .01, rot(0, t, 0))
        p.cyl((0, y + .02, 0), .2, .22, GREY, (0, 1, 0), 14, .02)
    for i in range(1, 5):  # guard
        p.tube([(math.cos(t) * R * i / 4.4, d / 2 - .01, math.sin(t) * R * i / 4.4) for t in [math.tau * k / 24 for k in range(24)]], .009, STEEL, 4, closed=True)
    for i in range(4):
        t = math.pi * i / 4
        p.tube([(math.cos(t) * R, d / 2 - .01, math.sin(t) * R), (-math.cos(t) * R, d / 2 - .01, -math.sin(t) * R)], .012, STEEL, 5)
    b = a.part("blades")
    b.cyl((0, .03, 0), .17, .18, STEEL, (0, 1, 0), 16, .03), b.lathe([(.12, .12), (.06, .18), (0, .19)], PRED, (0, 0, 0), (0, 1, 0), 12)
    for i in range(5):
        with b.at((0, .03, 0), rot(0, 72 * i, 0)):
            vs, fs, uv = [], [], []
            for k in range(5):
                f = k / 4
                r = .14 + f * .88
                ch, tw = .15 + .2 * math.sin(f * 2.2), math.radians(52 - 30 * f)
                for s, th in ((-1, .008), (1, .008), (1, -.008), (-1, -.008)):
                    x = s * ch
                    vs.append((x * math.cos(tw) + .05 * f, x * math.sin(tw) * .55 + th, r)), uv.append((s * .1, r * .5))
            for k in range(4):
                for j in range(4):
                    q, m = k * 4 + j, k * 4 + (j + 1) % 4
                    fs.append((q, m, m + 4, q + 4))
            fs.append((16, 17, 18, 19))
            b.mesh(vs, [f[::-1] for f in fs], RUST, uv, wear=.3)
    p.col((-w, -d / 2, -w), (w, d / 2, w))


def cart(p, tip=0):
    """Tub cart on the 0.76 m gauge; rail top at 0.13 m."""
    z0 = .13
    prof = [(-.36, .42), (.36, .42), (.56, .75), (.56, 1.2), (-.56, 1.2), (-.56, .75)]
    t = .03
    inner = [(-.34, .46), (.34, .46), (.52, .76), (.52, 1.2), (-.52, 1.2), (-.52, .76)]
    L = 1.5
    # hull sides and floor
    for i in range(len(prof)):
        if i == 3:
            continue
        j = (i + 1) % len(prof)
        p.prism([prof[i], prof[j], inner[j], inner[i]], L, RUST, .004, "xz", tess=(0, 0, 0))
    for s in (-1, 1):
        p.prism(prof, t, RUST, .005, "xz", (0, s * (L / 2 - t / 2), 0))
        p.box((0, s * (L / 2 + .012), .9), (1.0, .03, .06), STEEL, .008), p.box((0, s * (L / 2 + .012), .62), (.74, .03, .06), STEEL, .008)
    for s in (-1, 1):  # rim and staves
        p.box((s * .55, 0, 1.2), (.08, L + .06, .06), STEEL, .014, tess=(0, .5, 0)), p.box((0, s * (L / 2), 1.2), (1.1, .08, .06), STEEL, .014)
        for y in (-.45, 0, .45):
            p.box((s * .565, y, .97), (.03, .08, .44), STEEL, .008)
            p.rivets((s * .58, y, .82), (s * .58, y, 1.12), 3, (s, 0, 0), .013)
    # chassis
    for s in (-1, 1):
        p.box((s * .26, 0, .36), (.09, 1.6, .11), STEEL, .012)
        for y in (-.42, .42):
            p.lathe([(.05, -.05), (.15, -.045), (.15, .0), (.19, .005), (.19, .03), (.05, .035)], STEEL, (s * .38, y, z0 + .15), (-s, 0, 0), 16, cap0=True, cap1=True, worn=(1, 3)), p.box((s * .29, y, .3), (.06, .16, .14), STEEL, .012)
    for y in (-.42, .42):
        p.cyl((0, y, z0 + .15), .03, .8, STEEL, (1, 0, 0), 8, .004)
    for s in (-1, 1):
        p.box((0, s * .84, .36), (.5, .1, .14), TIMBER, .016, grain=0), p.tube(fillet([(-.05, s * .88, .36), (-.05, s * 1.0, .36), (.05, s * 1.0, .36), (.05, s * .88, .36)], .04, 2), .014, STEEL, 6)


@prop(ao=.8, budget=4000, yaw=35, origin="floor centre between the rails, wheels at rail top (0.13 m)", sockets="0.76 m gauge, runs along Z")
def minecart(a):
    """Empty riveted ore tub, 1.1 x 1.2 x 1.7 m."""
    p = a.part()
    cart(p)
    p.col((-.58, -.8, .1), (.58, .8, 1.22))


@prop(ao=.8, budget=5000, yaw=35, origin="floor centre between the rails, wheels at rail top (0.13 m)", sockets="0.76 m gauge, runs along Z")
def minecart_ore(a):
    """Tub heaped with rock and glowing red amber."""
    p = a.part()
    cart(p)
    g = p.rng
    for i in range(22):
        k = g.uniform(.2, .42)
        p.rock((g.uniform(-.34, .34), g.uniform(-.58, .58), 1.12 + g.uniform(-.06, .16)), (k, k * .85, k * .7), ROCK, i, 9)
    q = a.part("amber", (0, 0, 1.2))
    for i in range(9):
        k = g.uniform(.1, .24)
        q.rock((g.uniform(-.34, .34), g.uniform(-.55, .55), 1.24 + g.uniform(-.02, .08)), (k, k * .7, k * 1.2), AMBER, i + 90, 8)
    p.col((-.58, -.8, .1), (.58, .8, 1.4))


@prop(ao=.8, budget=4000, yaw=-65, origin="floor centre")
def minecart_tipped(a):
    """Tub on its side with its load spilled. Low cover."""
    from mathutils import Matrix
    p = a.part()
    p.xf = Matrix.Translation((.55, 0, .57)) @ rot(0, -97, 0).to_4x4()
    cart(p)
    p.xf = Matrix.Identity(4)
    g = p.rng
    for i in range(34):  # a slope of ore running out of the mouth
        u = g.random() ** .8
        k = g.uniform(.2, .44) * (1 - .55 * u)
        y = g.uniform(-.62, .62) * (1 + .5 * u)
        h = max(0, .2 * (1 - u * 1.6)) * (1 - (y / 1.1) ** 2)
        p.rock((-.2 - 1.35 * u, y, k * .22 + h * g.uniform(.4, 1) + (.06 if u < .3 else 0)), (k, k * .85, k * .65), AMBER if i % 7 == 2 else ROCK, i, 9)
    p.col((-.7, -.8, 0), (.5, .8, 1.13))


@prop(ao=1.2, budget=10000, yaw=50, origin="floor centre of the crawler; the drill points to -Z", sockets="nodes `boom` (pivot at the shoulder) > `bit` (spins about Z); tip at z = -3.4, y = 1.75; marker `tip`")
def drill_rig(a):
    """Crawler drill rig, 1.7 x 2.3 x 5 m: tracks, canopy, boom with a long feed and a three-cone bit. Big, solid cover, and a threat when it starts."""
    p = a.part()
    # tracks
    for s in (-1, 1):
        x = s * .66
        loop = []
        for i in range(9):
            t = math.radians(90 + 180 * i / 8)
            loop.append((math.cos(t) * .3 - .85, .32 + math.sin(t) * .3))
        for i in range(9):
            t = math.radians(-90 + 180 * i / 8)
            loop.append((math.cos(t) * .3 + .85, .32 + math.sin(t) * .3))
        p.prism(loop, .3, RUB, .01, "yz", (x, 0, 0), bevel_angle=60)
        per = 0
        for i in range(26):  # cleats
            t = i / 26
            Ls, La = 1.7, math.pi * .3
            tot = 2 * Ls + 2 * La
            d = t * tot
            if d < Ls:
                y, z, ang = -.85 + d, .62, 0
            elif d < Ls + La:
                u = (d - Ls) / .3
                y, z, ang = .85 + math.sin(u) * .3, .32 + math.cos(u) * .3, -math.degrees(u)
            elif d < 2 * Ls + La:
                y, z, ang = .85 - (d - Ls - La), .02, 180
            else:
                u = (d - 2 * Ls - La) / .3
                y, z, ang = -.85 - math.sin(u) * .3, .32 - math.cos(u) * .3, 180 - math.degrees(u)
            p.box((x, y, z), (.34, .07, .04), STEEL, .006, rot(ang, 0, 0))
        for y in (-.85, -.28, .28, .85):
            p.cyl((x + s * .155, y, .32), .2 if abs(y) > .5 else .13, .04, STEEL, (1, 0, 0), 14, .01), p.cyl((x + s * .18, y, .32), .06, .04, HAZ, (1, 0, 0), 8, .008)
    # body
    p.box((0, -.05, .62), (1.0, 2.0, .36), GREY, .03, tess=(0, .6, 0)), p.box((0, -.72, 1.05), (1.24, .85, .6), HAZ, .04, tess=(.6, 0, 0)), p.box((0, -1.16, 1.02), (.9, .04, .42), RUB, .006)
    for i in range(6):
        p.box((0, -1.185, .85 + i * .066), (.9, .02, .03), GREY, .003, rot(-30, 0, 0))
    p.cyl((-.42, -.6, 1.5), .06, .5, RUST, seg=10), p.cyl((-.42, -.6, 1.44), .1, .24, RUST, seg=12, bevel=.03)
    # operator
    p.box((.3, -.1, 1.0), (.46, .44, .1), RUB, .03), p.box((.3, -.33, 1.28), (.44, .1, .5), RUB, .03, rot(8, 0, 0))
    p.box((.3, .48, 1.02), (.5, .22, .44), GREY, .02)
    with panel(p, (.3, .40, 1.26), 215):
        pass
    for i in range(4):
        p.tube([(.14 + i * .11, .42, 1.22), (.14 + i * .11, .34, 1.42)], .009, STEEL, 5), p.blob((.14 + i * .11, .335, 1.435), .022, PRED if i % 2 else RUB, 1)
    for x in (-.58, .58):
        for y in (-1.0, .55):
            p.tube([(x, y, .8), (x, y, 2.12)], .03, STEEL, 8)
    p.box((0, -.22, 2.16), (1.4, 1.85, .06), HAZ, .02, tess=(.7, .6, 0))
    for x in (-.45, .45):
        p.box((x, .72, 2.06), (.24, .08, .15), GREY, .014)
    q = a.part("lamp", (0, .76, 2.06))
    q.no_ao = True
    for x in (-.45, .45):
        q.box((x, .763, 2.06), (.19, .008, .1), COLD, 0)
    # shoulder
    p.box((-.12, .95, .9), (.44, .34, .5), GREY, .03), p.cyl((-.12, 1.05, 1.1), .14, .52, STEEL, (1, 0, 0), 14, .014)
    p.col((-.84, -1.2, 0), (.84, 1.15, 1.35)), p.col((-.7, -1.15, 2.1), (.7, .7, 2.2))
    b = a.part("boom", (-.12, 1.05, 1.1))
    P0, P1 = V(-.12, 1.05, 1.1), V(-.12, 1.75, 1.62)
    ang = math.degrees(math.atan2(P1.z - P0.z, P1.y - P0.y))
    b.box((P0 + P1) / 2, (.2, .95, .22), HAZ, .02, rot(ang, 0, 0)), b.cyl(P1, .11, .34, STEEL, (1, 0, 0), 12, .012)
    for s in (-1, 1):
        b.tube([(-.12 + s * .16, 1.1, .92), (-.12 + s * .16, 1.42, 1.18)], .045, STEEL, 9), b.tube([(-.12 + s * .16, 1.4, 1.16), (-.12 + s * .16, 1.72, 1.45)], .024, BRASS, 8, wear=.6)
    # feed beam along Y, carriage and drill steel
    b.box((-.12, 1.75, 1.75), (.16, 2.7, .16), GREY, .014, tess=(0, .7, 0))
    for sx in (-1, 1):
        b.box((-.12 + sx * .085, 1.75, 1.83), (.03, 2.7, .035), STEEL, .006)
    b.box((-.12, .95, 1.96), (.26, .62, .24), TEAL, .025), b.cyl((-.12, 1.3, 1.97), .09, .14, STEEL, (0, 1, 0), 12, .012), b.cyl((-.12, .58, 1.97), .11, .16, GREY, (0, 1, 0), 12, .02)
    b.box((-.12, 3.02, 1.9), (.24, .1, .22), HAZ, .014), b.box((-.12, 2.2, 1.88), (.16, .08, .16), STEEL, .01)
    for i in range(4):
        x = -.06 - i * .045
        b.tube(fillet([(x, .62, 2.06), (x - .03, .3, 2.2 + i * .03), (x - .1, .2, 1.5), (x - .02, .75, .95)], .2, 3), .018, (RUB, RUB, PRED, RUB)[i], 6, wear=0)
    d = a.part("bit", (-.12, 2.3, 1.97), b)
    d.cyl((-.12, 2.25, 1.97), .038, 1.9, STEEL, (0, 1, 0), 10, .004), d.lathe([(.05, 0), (.13, .1), (.15, .2), (.12, .24), (0, .25)], STEEL, (-.12, 3.16, 1.97), (0, 1, 0), 14, worn=(1, 2))
    for i in range(3):
        t = math.radians(120 * i + 90)
        c = V(-.12 + math.cos(t) * .075, 3.42, 1.97 + math.sin(t) * .075)
        ax = V(-math.cos(t) * .55, .5, -math.sin(t) * .55)
        d.lathe([(.075, -.07), (.085, -.02), (.05, .06), (0, .08)], RUST, c, ax, 9, cap0=True, wear=.6)
        for k in range(7):
            u = math.tau * k / 7
            m = frame(ax)
            d.lathe([(.016, 0), (.004, .03)], STEEL, c + m @ V(math.cos(u) * .08, math.sin(u) * .08, -.02), m @ V(math.cos(u), math.sin(u), .3), 4, cap1=True, wear=.8)
    a.marker("tip", (-.12, 3.5, 1.97))
    b.col((-.26, .5, 1.6), (.02, 3.1, 2.1)), b.hull([(x, y, z) for x in (-.25, .01) for y, z in ((1.0, .98), (1.0, 1.25), (1.85, 1.5), (1.85, 1.7))])


# -- pipework -----------------------------------------------------------------------------------------
PIPE = dict(ao=.4, yaw=35, budget=1500, wet=[lambda p, n: .4 if n.z < -.3 else .1])
PR = .15


@prop(origin="pipe axis, centre of its length", sockets="0.3 m pipe along Z, 2 m between flange faces", **PIPE)
def pipe_straight(a):
    """Flanged main, 2 m."""
    p = a.part()
    p.lathe([(PR, -1), (PR, 0), (PR, 1)], TEAL, (0, 0, 0), (0, 1, 0), 14)
    for s in (-1, 1):
        flange(p, (0, s * .975, 0), (0, s, 0), .235, STEEL, 8)
    p.lathe([(PR + .012, -.05), (PR + .018, 0), (PR + .012, .05)], RUST, (0, 0, 0), (0, 1, 0), 14, wear=.4)
    p.hull([(x, y, z) for y in (-1, 1) for x, z in [(math.cos(math.tau * i / 8) * .16, math.sin(math.tau * i / 8) * .16) for i in range(8)]])


@prop(origin="where the two axes meet", sockets="flange faces at z = +0.5 and x = +0.5", **PIPE)
def pipe_bend(a):
    """Flanged 90 degree bend."""
    p = a.part()
    p.tube([(0, -.5, 0), (0, -.38, 0)] + [(.38 - math.cos(t) * .38, -.38 + math.sin(t) * .38, 0) for t in [math.pi / 2 * i / 7 for i in range(8)]][1:] + [(.5, 0, 0)], PR, TEAL, 14, caps=False)
    flange(p, (0, -.475, 0), (0, -1, 0), .235, STEEL, 8), flange(p, (.475, 0, 0), (1, 0, 0), .235, STEEL, 8)
    p.col((-.16, -.5, -.16), (.16, .1, .16)), p.col((-.1, -.16, -.16), (.5, .16, .16))


@prop(origin="where the axes meet", sockets="flange faces at z = +-0.5 and x = +0.5", **PIPE)
def pipe_t(a):
    """Flanged tee."""
    p = a.part()
    p.lathe([(PR, -.5), (PR, .5)], TEAL, (0, 0, 0), (0, 1, 0), 14), p.lathe([(PR, .0), (PR, .5)], TEAL, (0, 0, 0), (1, 0, 0), 14), p.blob((0, 0, 0), PR * 1.18, TEAL, 2)
    for c, n in (((0, -.475, 0), (0, -1, 0)), ((0, .475, 0), (0, 1, 0)), ((.475, 0, 0), (1, 0, 0))):
        flange(p, c, n, .235, STEEL, 8)
    p.col((-.16, -.5, -.16), (.16, .5, .16)), p.col((0, -.16, -.16), (.5, .16, .16))


@prop(origin="pipe axis, centre", sockets="flange faces at z = +-0.5; node `wheel` turns about Y", **{**PIPE, "budget": 2500})
def pipe_valve(a):
    """Gate valve, 1 m long, with a red hand wheel on top. For puzzles: turn `wheel`."""
    p = a.part()
    p.lathe([(PR, -.5), (PR, -.24), (PR + .06, -.14), (PR + .06, .14), (PR, .24), (PR, .5)], TEAL, (0, 0, 0), (0, 1, 0), 14)
    for s in (-1, 1):
        flange(p, (0, s * .475, 0), (0, s, 0), .235, STEEL, 8)
    p.cyl((0, 0, .25), .13, .22, TEAL, seg=14, bevel=.02), flange(p, (0, 0, .36), (0, 0, 1), .2, STEEL, 8), p.lathe([(.12, 0), (.07, .12), (.05, .2), (.05, .26)], TEAL, (0, 0, .38), seg=12), p.cyl((0, 0, .66), .04, .05, BRASS, seg=8, bevel=.006)
    q = a.part("wheel", (0, 0, .76))
    wheel(q, (0, 0, .77), (0, 0, 1), .22, PRED, 5, .019), q.cyl((0, 0, .72), .022, .2, STEEL, seg=8, bevel=.004)
    p.col((-.21, -.5, -.21), (.21, .5, .21)), p.col((-.2, -.2, 0), (.2, .2, .8))


@prop(origin="pipe axis at the good flange face centre + 0.5 m", sockets="sound flange at z = +0.5, torn end near z = -0.25; marker `leak`", **PIPE)
def pipe_broken(a):
    """Burst main: torn, peeled end. Put a steam or water jet on marker `leak`."""
    p = a.part()
    n = 14
    vs, uv, fs = [], [], []
    g = p.rng
    tear = [g.uniform(.0, .3) for _ in range(n)]
    for i in range(n + 1):
        t = math.tau * (i % n) / n
        for k in range(4):
            y = -.5 + (.5 + tear[i % n]) * k / 3
            r = PR + (.10 * (tear[i % n] / .3) if k == 3 else 0)
            vs.append((math.cos(t) * r, y, math.sin(t) * r)), uv.append((i / n * .5, y * .5))
    for i in range(n):
        for k in range(3):
            q = i * 4 + k
            fs.append((q, q + 1, q + 5, q + 4))
    p.mesh(vs, fs, TEAL, uv, wear=.3), p.mesh([V(v[0] * .93, v[1], v[2] * .93) for v in vs], [f[::-1] for f in fs], RUST, uv, wear=.2)
    flange(p, (0, -.475, 0), (0, -1, 0), .235, STEEL, 8)
    a.marker("leak", (0, .2, 0))
    p.col((-.16, -.5, -.16), (.16, .1, .16))


@prop(origin="floor centre", sockets="holds a 0.3 m pipe with its axis at 0.6 m", **PIPE)
def pipe_stand(a):
    """Floor saddle for pipe_* pieces."""
    p = a.part()
    p.box((0, 0, .02), (.4, .24, .04), STEEL, .008), p.box((0, 0, .2), (.09, .08, .34), STEEL, .01)
    p.prism([(-.2, .14), (-.15, .13), (-.12, .05), (0, 0), (.12, .05), (.15, .13), (.2, .14), (.2, -.03), (.08, -.1), (-.08, -.1), (-.2, -.03)], .1, STEEL, .006, "xz", (0, 0, .44))
    p.tube([(.17, 0, .54), *[(math.cos(t) * .17, 0, .6 + math.sin(t) * .17) for t in [math.pi * i / 10 for i in range(11)]], (-.17, 0, .54)], .014, STEEL, 6)
    p.col((-.2, -.12, 0), (.2, .12, .45))
