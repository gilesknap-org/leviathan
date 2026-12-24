"""What lives in the warm sea caves: threads, pads, fronds, shells, and the rings that count the years."""
from living import *

CEIL = dict(origin="top end, at the ceiling; hangs down -Y", ao=.2)


def strand(p, x, y, z0, L, seed, r=.006, n=6, beads=5, sway=.05):
    f = lambda t: V(x + sway * n3(t * 2.2, seed, 0) * t * 2, y + sway * n3(t * 2.2, seed, 9) * t * 2, z0 - L * t)
    p.tube([f(i / n) for i in range(n + 1)], r, GLOW, 3, radii=[1.3 - .8 * i / n for i in range(n + 1)], caps=False, wear=0)
    for i in range(beads):
        t = 1 - (i / max(1, beads)) ** 1.25 * .8
        bead(p, f(t), r * (3.2 - 1.6 * i / max(1, beads)), long=1.7)


@prop(**CEIL, budget=300, sockets="node `glow`; marker `light` near the tip")
def thread_single(a):
    """One hanging thread of light, 3 m, beaded toward the tip. Cheap: scatter it freely."""
    p = a.part()
    p.lathe([(.05, .02), (.022, -.03), (.008, -.10)], HEALTHY, seg=6, wear=0)
    q = a.part("glow")
    strand(q, 0, 0, -.06, 2.94, 3, .007, 9, 7, .09)
    a.marker("light", (0, 0, -2.6))


@prop(**CEIL, budget=2000, yaw=20, sockets="node `glow`; marker `light`; no collision: walk through it")
def thread_curtain(a):
    """Curtain of 22 glowing threads, 2.4 m wide, 1.2 to 3.2 m long. Hang several edge to edge."""
    p = a.part()
    grid(p, lambda s, r: ((s - .5) * 2.5, .14 * math.cos(TAU * r) * (1 - (2 * s - 1) ** 4) + .05 * n3(s * 5, 0, 1), .02 - (.05 + .05 * n3(s * 9, r * 2, 2)) * max(0, math.sin(TAU * r)) * 1.4), 12, 6, HEALTHY, w=2.5, h=.6, flip=False)
    q = a.part("glow")
    for i in range(22):
        s = (i + .5) / 22
        L = 1.3 + 1.7 * (.5 + .5 * math.sin(s * 8 + 1)) * (.7 + .3 * math.sin(i * 2.4)) + .25 * n3(i * 1.7, 0, 0)
        strand(q, (s - .5) * 2.36, .10 * math.sin(i * 2.4), -.02, L, i, .005, 5, 4)
    a.marker("light", (0, 0, -1.8))


def pad(a, R, seed, veins, seg):
    """Thick pad, dished, with a turned-up lip and one split, its veins alight."""
    p = a.part()
    top = lambda t, f: R * f * (1 + .045 * math.sin(3 * t + seed) + .03 * math.sin(7 * t + seed * 2))
    lip = .075 + .02 * R
    prof = [(0, .045), (.3, .05), (.62, .045), (.84, .05), (.94, .05 + lip * .55), (.985, .05 + lip), (1.0, .045 + lip * .8), (.985, .02), (.93, -.05), (.6, -.09), (0, -.13)]

    def f(s, r):
        k = r * (len(prof) - 1)
        i = min(int(k), len(prof) - 2)
        u = k - i
        q, z = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
        gap = .055 * max(0, (q - .45) / .55) ** .7  # the split
        t = TAU * (gap + s * (1 - 2 * gap)) - math.pi / 2
        x, y = math.cos(t) * top(t, q), math.sin(t) * top(t, q)
        lift = z + (.05 * n3(x * 1.1, y * 1.1, seed) * q if q > .3 else 0) + (.05 * math.sin(5 * t + seed) * max(0, q - .85) / .15 if z > .06 else 0)
        return x, y, lift
    # top and underside close along the split
    n = len(prof) - 1
    grid(p, f, seg, n, CARTILAGE, uv=lambda s, r, v: (s * 2.5 * round(R), math.hypot(v.x, v.y) * .5), flip=True)
    for s in (0, 1):
        pts = [V(*f(s, j / n)) for j in range(n + 1)]
        for j in range(2, n // 2):
            q = (pts[j], pts[j + 1], pts[n - j], pts[n - j + 1])
            p.mesh(q if s else q[::-1], [(0, 1, 2, 3)], CARTILAGE, [(v.y * .5, v.z * .5) for v in (q if s else q[::-1])], 0)
    p.thin = lambda v: .25 + .75 * min(1, math.hypot(v.x, v.y) / R) ** 3
    q = a.part("glow")
    for i in range(veins):
        t0 = (i + .5) / veins
        for b in (0, 1, -1):
            pts = []
            for j in range(6 if not b else 4):
                r = (.04 + .16 * j) if not b else (.45 + .14 * j)
                s = t0 + (0 if not b else b * (.022 + .09 * (r - .45)) * 8 / veins) + .012 * n3(j * .8, i, seed)
                s = min(.985, max(.015, s))
                # height on the top surface only
                x, y, z = f(s, 0)
                k = next(m for m in range(4) if prof[m + 1][0] >= min(r, .84))
                u = (min(r, .84) - prof[k][0]) / (prof[k + 1][0] - prof[k][0])
                x, y, z = f(s, (k + u) / n)
                pts.append((x, y, z + .004))
            q.tube(pts, .012 + .003 * R, GLOW, 3, radii=[1.0, 1, .9, .7, .5, .25][-len(pts):], caps=False, wear=0)
    for i in range(int(6 * R)):
        t = TAU * i / int(6 * R) + seed
        if abs((t + math.pi / 2 + math.pi) % TAU - math.pi) < .4:
            continue
        x, y = math.cos(t) * top(t, .90), math.sin(t) * top(t, .90)
        bead(q, (x, y, .09 + .02 * R), .022)
    p.tube([(0, 0, -.08), (.08, .05, -.5), (-.05, .1, -1.0), (.04, 0, -1.6)], .07 * R ** .5, CARTILAGE, 7, radii=[1.8, .8, .6, .5], wear=0)
    a.marker("light", (0, 0, .5))
    p.hull([(math.cos(TAU * i / 14) * R * .97, math.sin(TAU * i / 14) * R * .97, z) for i in range(14) for z in (-.08, .05)])


PAD = dict(ao=.4, yaw=20, origin="centre, at the water line; the top is 0.05 m up", sockets="node `glow` (veins); marker `light`; collision is a flat disc you can stand on. Its stalk goes down 1.6 m")


@prop(**PAD, budget=1500)
def lily_pad_small(a):
    """Floating pad, 2 m across, its veins alight. A stepping stone; let it dip as the player lands."""
    pad(a, 1.0, 1, 8, 34)


@prop(**PAD, budget=2000)
def lily_pad_large(a):
    """Floating pad, 4 m across. Bears a fight."""
    pad(a, 2.0, 4, 12, 46)


def frond(p, q, ang, L, lean, seed, pairs=9, base=(0, 0, 0)):
    ca, sa = math.cos(ang), math.sin(ang)
    x, y, z, e, pts = 0.0, 0.0, 0.0, math.radians(90 - lean * .35), []
    n = 8
    for i in range(n + 1):
        pts.append(V(base[0] + ca * x + sa * .03 * n3(i * .5, seed, 0) * i, base[1] + sa * x - ca * .03 * n3(i * .5, seed, 0) * i, base[2] + z))
        x, z = x + math.cos(e) * L / n, z + math.sin(e) * L / n
        e -= math.radians(lean) * 2.0 * ((i + 1) / n) ** 1.4 / n * 2
    p.tube(pts, .022 * L ** .7, CARTILAGE, 4, radii=[1.3 - i / n for i in range(n)] + [.25], caps=False, wear=0)

    def at(t):
        k = min(int(t * n), n - 1)
        return pts[k].lerp(pts[k + 1], t * n - k), (pts[k + 1] - pts[k]).normalized()
    side = V(-sa, ca, 0)
    for i in range(pairs):
        t = .22 + .78 * i / (pairs - .4)
        c, d = at(t)
        up = side.cross(d).normalized() * -1
        w = L * .30 * math.sin(math.pi * min(1, .18 + .80 * t)) ** .8
        for s in (-1, 1):
            out = (side * s + d * .55 - up * .22).normalized()
            m, e_ = c + out * w * .55 + up * .04 * w, c + out * w - up * .10 * w
            k = d * w * .15
            p.mesh([c, m + k, e_, m - k], [(0, 1, 2, 3) if s < 0 else (3, 2, 1, 0)], SKIN, [(0, 0), (.1, .16 * L), (0, .3 * L), (-.1, .16 * L)], 0)
            j = up * .006
            q.mesh([m - d * .010 + j, m + d * .010 + j, e_ + d * .022 + j, e_ - d * .022 + j], [(0, 1, 2, 3)], GLOW, [(0, 0), (.02, 0), (.03, .12), (0, .12)], 0)
            q.mesh([m - d * .010 - j, m + d * .010 - j, e_ + d * .022 - j, e_ - d * .022 - j], [(3, 2, 1, 0)], GLOW, [(0, 0), (.02, 0), (.03, .12), (0, .12)], 0)
    bead(q, at(1)[0], .03 * L ** .5, long=1.6)


@prop(ao=.3, budget=1500, origin="on the surface it grows from", sockets="node `glow` (leaf tips); marker `light`; no collision")
def frond_glow(a):
    """Clump of light-shedding fronds, 1 m high and 1.8 m across. For banks and ledges."""
    p = a.part()
    q = a.part("glow")
    g = p.rng
    for i in range(7):
        frond(p, q, i * 2.4 + .3, g.uniform(.95, 1.35), g.uniform(62, 95), i, 8, (math.cos(i * 2.4) * .05, math.sin(i * 2.4) * .05, 0))
    p.blob((0, 0, 0), .13, CARTILAGE, 1, .3, 2, (1, 1, .5), 2)
    a.marker("light", (0, 0, .8))


@prop(ao=.3, budget=1800, origin="on the surface it grows from", sockets="node `glow` (leaf tips); marker `light`; no collision")
def frond_tall(a):
    """Three great fronds, 2.6 m high, that lean over a path like street lamps."""
    p = a.part()
    q = a.part("glow")
    for i, (an, L, lean) in enumerate(((1.7, 3.2, 74), (3.9, 2.7, 84), (5.6, 2.3, 92))):
        frond(p, q, an, L, lean, i + 20, 14, (math.cos(an) * .09, math.sin(an) * .09, -.03))
    p.blob((0, 0, 0), .24, CARTILAGE, 2, .3, 2, (1, 1, .5), 3)
    a.marker("light", (0, 0, 2.1))


def shells(a, R, coils, limpets, barnacles, seed):
    p = a.part()
    g = p.rng
    H = R * .32
    dome = lambda x, y: H * max(0, 1 - (x * x + y * y) / R / R) ** 1.0 * (1 + .25 * n3(x * 3, y * 3, 0, seed))

    def f(s, r):
        t, k = TAU * s, r ** .9
        rr = R * k * (1 + .22 * n3(math.cos(t) * 1.4, math.sin(t) * 1.4, 0, seed))
        x, y = math.cos(t) * rr, math.sin(t) * rr
        return x, y, dome(x, y) if r < 1 else -.015
    grid(p, f, 14, 4, ROCK, uv=lambda s, r, v: (v.x * .5, v.y * .5), wrap=True, flip=True)
    spots = []

    def spot(r, lim=.85):
        for _ in range(60):
            t, k = g.uniform(0, TAU), R * lim * g.random() ** .6
            x, y = math.cos(t) * k, math.sin(t) * k
            if all(math.hypot(x - u, y - v) > (r + w) * .82 for u, v, w in spots):
                break
        spots.append((x, y, r))
        e = .02
        nrm = V(dome(x - e, y) - dome(x + e, y), dome(x, y - e) - dome(x, y + e), 2 * e).normalized()
        return V(x, y, dome(x, y)), frame(nrm)
    for i in range(coils):
        r = R * g.uniform(.15, .26) * (1.25 if i == 0 else 1)
        c, m = spot(r, .6)
        coil(p, c + m @ V(0, 0, r * .25), r, m @ rot(g.uniform(-35, 35), g.uniform(-35, 35), g.uniform(0, 360)), (BONE, CARTILAGE)[i % 3 == 1])
    for i in range(limpets):
        r = R * g.uniform(.06, .12)
        c, m = spot(r)
        cone(p, c, r, r * .8, m @ rot(0, 0, g.uniform(0, 360)), CARTILAGE if i % 2 else BONE, seed=i)
    for i in range(barnacles):
        r = R * g.uniform(.035, .065)
        c, m = spot(r, .95)
        cone(p, c, r, r * 1.3, m, BONE, .5, 6, i)


SHELL = dict(ao=.15, origin="on the surface, +Y out of it; tilt freely onto walls")


@prop(**SHELL, budget=1500)
def shell_cluster(a):
    """Knot of coiled shells, limpets and barnacles, 0.6 m across. She had one in a jar."""
    shells(a, .32, 4, 8, 9, 2)


@prop(**SHELL, budget=2500)
def shell_cluster_large(a):
    """Shell bank, 1.6 m across."""
    shells(a, .8, 8, 14, 16, 5)
    a.parts[0].hull([(math.cos(TAU * i / 8) * .62, math.sin(TAU * i / 8) * .62, z) for i in range(8) for z in (0, .2)])


@prop(ao=.6, budget=2000, yaw=15, sockets="marker `item` in the middle of the cut")
def growth_stump(a):
    """A pillar of the living stone, sheared off at 0.6 m: hundreds of growth rings, one of them scarred. 2.4 m across. Count them and you know how old it is."""
    p = a.part()
    R = 1.2
    out = lambda t: 1 + .07 * math.sin(3 * t + .6) + .045 * math.sin(5 * t + 2) + .02 * math.sin(11 * t)

    def side(s, r):
        t = TAU * s
        z = -.03 + .66 * r
        flare = .34 * (1 - r) ** 2.6 * (1 + .6 * math.sin(5 * t + 1)) + .02 * n3(math.cos(t) * 5, math.sin(t) * 5, z * 3)
        k = R * out(t) + flare - (.03 if r > .99 else 0)
        return math.cos(t) * k, math.sin(t) * k, z + (.02 * math.sin(2 * t) if r > .5 else 0)
    grid(p, side, 44, 6, CARTILAGE, uv=lambda s, r, v: (s * 4, r * .5), wrap=True)

    def top(s, r):
        t = TAU * s
        k = (R * out(t) - .03) * r
        return math.cos(t) * k, math.sin(t) * k, .63 + (.02 * math.sin(2 * t) - .0) * r + (.012 * n3(math.cos(t) * r * 4, math.sin(t) * r * 4, 3) if r < 1 else 0)
    grid(p, top, 44, 4, "own_growth_rings", uv=lambda s, r, v: (.53 + v.x / R * .42, .515 + v.y / R * .42), wrap=True, flip=True)
    a.marker("item", (0, 0, .66))
    p.hull([(math.cos(TAU * i / 14) * r, math.sin(TAU * i / 14) * r, z) for i in range(14) for r, z in ((1.3, 0), (1.22, .63))])
