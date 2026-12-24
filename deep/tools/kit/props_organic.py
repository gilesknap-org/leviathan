"""What came in through the wound, and what was there before."""
from mathutils import noise

from fittings import *

WETF = [lambda p, n: .75 + .25 * noise.noise(p * 3)]
GROWN = dict(ao=.45, yaw=30, wet=WETF, origin="on the surface it grows from, +Y out of it; tilt freely onto walls and ceilings")


def mound(p, R, H, seed, mat=GROW, c=(0, 0, 0), rings=7, seg=22, lobes=.45, bump=.5):
    """Creeping mat: thick in the middle, fingered at the rim."""
    vs, uv, fs = [V(c[0], c[1], c[2] + H * (1 + .3 * noise.noise(V(seed, 1, 1))))], [(0, 0)], []
    for j in range(1, rings + 1):
        f = j / rings
        for i in range(seg):
            t = math.tau * i / seg
            lob = 1 + lobes * noise.noise(V(math.cos(t) * 1.7, math.sin(t) * 1.7, seed)) + lobes * .7 * noise.noise(V(math.cos(t) * 4, math.sin(t) * 4, seed + 9)) * f
            r = R * f * (1 + (lob - 1) * f)
            x, y = math.cos(t) * r, math.sin(t) * r
            h = H * (1 - f ** 1.7) * (1 + bump * noise.noise(V(x / R * 3, y / R * 3, seed + 3))) + H * .10 * (1 - f) * noise.noise(V(x / R * 9, y / R * 9, seed))
            vs.append(V(c[0] + x, c[1] + y, c[2] + max(-.01, h) if j < rings else c[2] - .012)), uv.append((x * .5, y * .5))
    for i in range(seg):
        fs.append((0, 1 + i, 1 + (i + 1) % seg))
    for j in range(rings - 1):
        for i in range(seg):
            a, b = 1 + j * seg + i, 1 + j * seg + (i + 1) % seg
            fs.append((a, a + seg, b + seg, b))
    p.mesh(vs, fs, mat, uv)


def tendril(p, start, ang, L, r, seed, mat=GROW, n=9, z0=0.0, climb=0.0):
    """Tapering root that hugs the surface."""
    x, y, a = start[0], start[1], ang
    pts, rad = [], []
    for i in range(n + 1):
        t = i / n
        pts.append(V(x, y, z0 + r * .45 * (1 - t) + (start[2] if len(start) > 2 else 0) * (1 - t) ** 2 + climb * t))
        rad.append(max(.12, (1 - t) ** .8) * (1 + .25 * noise.noise(V(t * 6, seed, 0))))
        a += noise.noise(V(t * 2.6, seed * 1.7, 2)) * .9
        x, y = x + math.cos(a) * L / n, y + math.sin(a) * L / n
    p.tube(pts, r, mat, 6, radii=rad, wear=0)
    return pts


def egg(p, q, c, h, seed, tilt=(0, 0), burst=False):
    """Leathery cup with a lit amber sac in it."""
    r = h * .36
    m = rot(*tilt)
    with p.at(c, m):
        p.lathe([(r * 1.25, -.03 * h), (r * 1.12, h * .1), (r * 1.05, h * .24), (r * .96, h * .34), (r * .84, h * .30)], GROW, seg=10, wear=0)
        for i in range(5):  # straps of tissue over the sac
            t = math.tau * i / 5 + seed
            pts = [(math.cos(t) * r * k, math.sin(t) * r * k, z * h) for k, z in ((1.14, .08), (1.07, .34), (1.02, .55), (.80, .80))]
            p.tube(pts, r * .10, GROW, 5, radii=[1.5, 1.1, .7, .25], wear=0)
    with q.at(c, m):
        if burst:
            prof = [(r * .7, .02 * h), (r * .98, h * .25), (r * .98, h * .45), (r * 1.12, h * .62)]
            k0 = len(q.verts)
            q.lathe(prof, AMBER, seg=12, wear=0), q.lathe([(a * .95, b) for a, b in prof[::-1]], GROW, seg=12, wear=0)
            inv = q.xf.inverted()
            for i in range(k0, len(q.verts)):
                l = inv @ q.verts[i]
                if l.z > h * .5:
                    l.z += h * .2 * noise.noise(V(l.x * 30, l.y * 30, seed))
                    q.verts[i] = q.xf @ l
        else:
            q.lathe([(r * .7, .02 * h), (r * .97, h * .22), (r, h * .42), (r * .93, h * .62), (r * .72, h * .82), (r * .4, h * .95), (0, h)], AMBER, seg=12, wear=0)


def cluster(a, eggs, R, H, seed, roots, rr, L):
    p = a.part()
    q = a.part("eggs")
    q.no_ao = False
    mound(p, R, H, seed)
    for i, (x, y, h, burst) in enumerate(eggs):
        d = math.hypot(x, y) / R
        z = H * (1 - d ** 1.7) * .8
        egg(p, q, (x, y, z), h, seed + i, (-math.degrees(math.atan2(y, 1)) * .45, math.degrees(math.atan2(x, 1)) * .45, i * 40), burst)
    for i in range(roots):
        t = math.tau * i / roots + .4 * noise.noise(V(i, seed, 0))
        tendril(p, (math.cos(t) * R * .55, math.sin(t) * R * .55, H * .35), t, L * (1 + .4 * noise.noise(V(i * 3.1, seed, 5))), rr, seed * 10 + i)


@prop(**GROWN, sockets="node `eggs` is the amber: pulse its emission, or hide it when shot")
def eggs_small(a):
    """Three eggs, 0.35 m high."""
    cluster(a, [(0, .02, .34, 0), (.15, -.09, .24, 0), (-.14, -.08, .27, 0)], .32, .08, 3, 6, .022, .3)
    a.parts[0].col((-.22, -.2, 0), (.24, .2, .32))


@prop(**{**GROWN, "budget": 4000}, sockets="node `eggs`")
def eggs_medium(a):
    """Seven eggs in a web of roots, 0.65 m high, one already open."""
    cluster(a, [(.02, .05, .62, 0), (.33, .1, .46, 0), (-.3, .14, .5, 0), (.12, -.3, .42, 1), (-.2, -.26, .4, 0), (.42, -.22, .28, 0), (-.05, .4, .34, 0)], .72, .16, 5, 8, .042, .75)
    a.parts[0].col((-.45, -.42, 0), (.5, .5, .55))


@prop(**{**GROWN, "budget": 9000, "ao": .7}, sockets="node `eggs`; marker `spawn` for skitters")
def eggs_large(a):
    """Nest: fifteen eggs up to 1 m, several burst, on a swollen mass 2.5 m wide. A landmark and a threat."""
    g = [(0, .1, 1.05, 0), (.5, .3, .85, 0), (-.5, .25, .9, 0), (.2, -.45, .8, 1), (-.35, -.4, .72, 0), (.75, -.2, .62, 0), (-.85, -.1, .6, 1), (.1, .7, .62, 0),
         (-.4, .75, .5, 0), (.6, .8, .45, 0), (.55, -.75, .5, 0), (-.1, -.9, .45, 0), (-.75, -.65, .42, 0), (1.0, .35, .38, 0), (-1.05, .4, .4, 0)]
    cluster(a, g, 1.35, .4, 8, 13, .085, 1.3)
    a.marker("spawn", (0, 1.2, .1))
    a.parts[0].col((-.95, -.8, 0), (.95, .8, .8))


@prop(**GROWN)
def growth_small(a):
    """Veined patch with beads of amber, 0.8 m across."""
    growth(a, .22, .06, 2, 8, .02, .32, 5)


@prop(**{**GROWN, "budget": 4000})
def growth_medium(a):
    """Creeping mass, 2 m across: good at the foot of a wall, over a door frame or round a pipe."""
    growth(a, .55, .17, 6, 13, .05, .85, 9)


@prop(**{**GROWN, "budget": 8000, "ao": .7})
def growth_large(a):
    """Swollen mass with long roots, 4.5 m across, 0.6 m deep. Covers a wall section or fills a corner."""
    growth(a, 1.15, .45, 11, 18, .11, 1.8, 16, branch=True)
    a.parts[0].hull([(math.cos(t) * r, math.sin(t) * r, z) for t in [math.tau * i / 8 for i in range(8)] for r, z in ((.95, 0), (.5, .4))])


def growth(a, R, H, seed, roots, rr, L, beads, branch=False):
    p = a.part()
    mound(p, R, H, seed, seg=26, rings=8, bump=.9)
    g = p.rng
    for i in range(roots):
        t = math.tau * i / roots + .5 * noise.noise(V(i * 2.2, seed, 0))
        k = 1 + .5 * noise.noise(V(i * 3.1, seed, 5))
        pts = tendril(p, (math.cos(t) * R * .6, math.sin(t) * R * .6, H * .4), t, L * k, rr * (1 if i % 3 else 1.4), seed * 10 + i, n=10)
        if branch or i % 2:
            q = pts[4]
            tendril(p, (q.x, q.y), t + g.choice((-.8, .8)), L * .5 * k, rr * .55, seed * 20 + i, n=6)
    q = a.part("beads")
    for i in range(beads):
        t, r = g.uniform(0, math.tau), g.uniform(.1, .8) * R
        s = g.uniform(.5, 1.2) * R * .16
        z = H * (1 - (r / R) ** 1.7) * .8
        q.blob((math.cos(t) * r, math.sin(t) * r, z + s * .25), s, AMBER, 2 if s > .05 else 1, .12, 2, (1, 1, .8), i)
        p.lathe([(s * 1.5, -s * .4), (s * 1.18, s * .15), (s * .95, s * .3)], GROW, (math.cos(t) * r, math.sin(t) * r, z), seg=9, wear=0)


@prop(ao=.6, wet=WETF, budget=6000, yaw=20, origin="floor centre of a 2.2 x 2.8 m opening", sockets="blocks a doorway or corridor; remove when burnt or cut")
def growth_web(a):
    """Curtain of sinew strung across an opening, with amber nodes. A soft barrier you can see through. Has collision."""
    p = a.part()
    q = a.part("beads")
    g = p.rng
    W, H = 1.15, 2.8
    hubs = [V(-.35, .02, 1.0), V(.4, -.03, 1.35), V(-.1, .0, 1.95), V(.2, .03, .6)]
    ends = [V(-W, 0, z) for z in (.3, .9, 1.5, 2.1, 2.6)] + [V(W, 0, z) for z in (.2, .8, 1.4, 1.9, 2.5)] + [V(x, 0, 0) for x in (-.7, -.2, .3, .8)] + [V(x, 0, H) for x in (-.7, -.2, .4, .85)]

    def strand(u, v, r):
        d = (v - u)
        pts, rad = [], []
        for k in range(9):
            t = k / 8
            pts.append(u + d * t + V(.05 * math.sin(t * 7 + u.x * 9), .07 * math.sin(t * 5 + v.z * 5), -.10 * math.sin(math.pi * t) * d.length))
            rad.append(1.0 + 1.6 * (abs(t - .5) * 2) ** 3)
        p.tube(pts, r, GROW, 6, radii=rad, wear=0)
    for i, e in enumerate(ends):
        near = sorted(hubs, key=lambda h: (h - e).length)
        strand(e, near[0], g.uniform(.018, .04))
        if i % 2:
            strand(e, near[1], g.uniform(.01, .02))
    for i in range(4):
        for j in range(i + 1, 4):
            strand(hubs[i], hubs[j], .03)
    for i, h in enumerate(hubs):
        p.blob(h, .11, GROW, 2, .5, 2.5, (1, .6, 1), i), q.blob(h + V(0, .05, .0), .075, AMBER, 2, .1, 2, (1, .7, 1.2), i)
    for e in ends:
        p.blob(e, .1, GROW, 1, .4, 3, (1, 1, 1), e.x)
    p.col((-W, -.08, 0), (W, .08, H))


# -- ribs ---------------------------------------------------------------------------------------------
def rib(p, path, size, seed, joints=5, foot=.55, head=0.0):
    """Sweep in the XZ plane. A blade deeper than it is wide, with hollow flutes down its flanks, a sharp keel outward and a
    blunt inner edge; swollen joints like drums or knuckles. Column from one side, bone from the other."""
    n = 40
    pts = [V(*q) for q in path]
    m = len(pts)
    L = sum((b - a).length for a, b in zip(pts, pts[1:]))
    vs, uv, fs = [], [], []
    d = 0
    for k, c in enumerate(pts):
        t = (pts[min(k + 1, m - 1)] - pts[max(k - 1, 0)]).normalized()
        out = V(t.z, 0, -t.x)
        if k:
            d += (pts[k] - pts[k - 1]).length
        f = d / L
        s = size(f) * (1 + foot * math.exp(-(d / .22) ** 2) + head * math.exp(-((L - d) / .2) ** 2))
        near = abs((f * joints) % 1 - .5) * L / joints  # metres to the closest joint
        swell = 1 + .13 * math.exp(-(near / .10) ** 2) - .08 * math.exp(-(near / .028) ** 2)
        deep = 1 - .8 * math.exp(-(near / .09) ** 2)  # flutes run out at the joints
        for i in range(n):
            a = math.tau * i / n
            ca, sa = math.cos(a), math.sin(a)
            x = .5 * math.copysign(abs(ca) ** .9, ca) + .12 * max(0, ca) ** 5
            y = .27 * math.copysign(abs(sa) ** .8, sa)
            cut = 1 - .34 * deep * min(1, abs(sa) * 1.6) * (i % 4 in (1, 2))
            w = 1 + .07 * noise.noise(V(d * 2.2, ca * 1.5 + seed, sa * 1.5))
            vs.append(c + out * x * s * swell * w * (1 - (1 - cut) * .5) + V(0, y * s * swell * w * cut, 0)), uv.append((i / n * s * .9, d * .5))
    for k in range(m - 1):
        for i in range(n):
            j = (i + 1) % n
            fs.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    # Per-face UVs, so the section closes without a smeared strip.
    step = lambda q: uv[q // n * n + 1][0]
    fu = [[(uv[q][0] + (step(q) * n if e % n == n - 1 and q % n == 0 else 0), uv[q][1]) for q in f] for e, f in enumerate(fs)]
    p.mesh(vs, fs, BONE, fu, wear=.08)
    p.faces[-len(fs):] = [f[::-1] for f in p.faces[-len(fs):]] if _inward(p, len(fs), pts[0]) else p.faces[-len(fs):]
    return vs, n


def cap(p, vs, n, axis, h=.08):
    """Domed end, so that a shaft never shows its hollow."""
    ring = vs[-n:]
    c = sum(ring, V(0, 0, 0)) / n
    pts = [*ring, *[c + (v - c) * .72 + axis * h for v in ring], c + axis * h * 1.15]
    fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [(n + i, n + (i + 1) % n, 2 * n) for i in range(n)]
    a, b, d = pts[0], pts[1], pts[n]
    if (b - a).cross(d - a).dot(a - c) < 0:
        fs = [f[::-1] for f in fs]
    p.mesh(pts, fs, BONE, wear=.15)


def _inward(p, k, c):
    f = p.faces[-k]
    a, b, d = (p.verts[i] for i in f[:3])
    ok = (b - a).cross(d - a).dot(a - (p.xf @ c)) < 0
    if ok:
        p.uvs[-k:] = [u[::-1] for u in p.uvs[-k:]]
    return ok


def marrow(p, vs, n, end, seed, depth=.16):
    """Broken end: torn rim, porous core."""
    ring = vs[-n:] if end else vs[:n]
    c = sum(ring, V(0, 0, 0)) / n
    ax = (c - sum((vs[-3 * n:-2 * n] if end else vs[2 * n:3 * n]), V(0, 0, 0)) / n).normalized()
    pts, fs = [c + ax * -depth * .5], []
    for j, f in enumerate((.3, .55, .8, 1.0)):
        for i, v in enumerate(ring):
            h = (-depth * (1 - f) * 1.4 + .09 * noise.noise(v * 9 + V(j * 3, seed, 0))) if j < 3 else 0
            pts.append(c + (v - c) * f + ax * h)
    for i in range(n):
        fs.append((0, 1 + i, 1 + (i + 1) % n))
        for j in range(3):
            a, b = 1 + j * n + i, 1 + j * n + (i + 1) % n
            fs.append((a, a + n, b + n, b))
    p.mesh(pts, fs + [f[::-1] for f in fs], BONE, wear=0)


RIB = dict(ao=.7, yaw=30, wet=[lambda p, n: max(0, .7 - p.z) + .25 * max(0, noise.noise(p * 1.4))], budget=3000)


@prop(**RIB, origin="floor centre", sockets="4 m; stack or stand in rows every 4 m")
def rib_straight(a):
    """Pale fluted shaft, 4 m. Column of a temple, or something else."""
    p = a.part()
    k = 28
    vs, n = rib(p, [(.12 * math.sin(math.pi * i / k), 0, 3.93 * i / k) for i in range(k + 1)], lambda f: .60 - .08 * f, 1, 4, head=.5)
    cap(p, vs, n, V(0, 0, 1), .07)
    mound(p, .55, .12, 4, BONE, seg=16, rings=4)
    p.col((-.28, -.24, 0), (.36, .24, 4))


def arch(R, top, n=34):
    """Quarter curve from the floor out at -X up and over to x = 0."""
    return [(-R * math.cos(t) ** .8 if math.cos(t) > 0 else 0, 0, top * math.sin(t) ** .92) for t in [math.pi / 2 * i / n for i in range(n + 1)]]


@prop(**{**RIB, "budget": 4000}, origin="floor under the crown; foot at x = -3.6", sockets="half arch, 5.2 m high: a second one turned 180 meets it at the crown. Repeat every 4 m, all curved the same way")
def rib_curved(a):
    """Half of a great pale arch, 5.2 m high, 3.6 m reach. Spaced evenly it reads as a nave, then as a rib cage."""
    p = a.part()
    pts = arch(3.6, 5.2)
    vs, n = rib(p, pts, lambda f: .84 - .36 * f, 2, 6, head=.35)
    cap(p, vs, n, V(1, 0, 0), .04)
    with p.at((-3.6, 0, 0)):
        mound(p, .75, .2, 7, BONE, seg=18, rings=4)
    for i in range(0, len(pts) - 5, 5):
        b, c = V(*pts[i]), V(*pts[min(i + 5, len(pts) - 1)])
        s = .36 - .15 * i / len(pts)
        p.hull([q + V(dx, dy, dz) for q in (b, c) for dx in (-s, s) for dy in (-s * .7, s * .7) for dz in (0,)] + [b + V(0, 0, s), c + V(0, 0, s)])


@prop(**RIB, origin="floor centre of the tunnel", sockets="whole arch inside a mine_tunnel or corridor-sized passage: 3.2 m wide, 3 m high")
def rib_arch_small(a):
    """Complete small arch for tunnels."""
    p = a.part()
    pts = [(-1.5 * math.cos(t), 0, 2.85 * max(0, math.sin(t)) ** .8) for t in [math.pi * i / 32 for i in range(33)]]
    rib(p, pts, lambda f: .46 - .14 * math.sin(f * math.pi), 3, 7, head=.55)
    for s in (-1, 1):
        p.col(*sorted_box((s * 1.28, -.18, 0), (s * 1.75, .18, 2.0)))


@prop(**{**RIB, "budget": 4000}, origin="floor at the foot")
def rib_broken(a):
    """Snapped rib: a leaning 2.2 m stump with a porous core, and the piece that fell."""
    p = a.part()
    pts = [(-.0 + .55 * (i / 14) ** 2, 0, 2.2 * i / 14) for i in range(15)]
    vs, n = rib(p, pts, lambda f: .78 - .12 * f, 4, 2)
    marrow(p, vs, n, True, 1)
    mound(p, .7, .18, 9, BONE, seg=18, rings=4)
    with p.at((1.5, .5, .25), rot(0, 82, 28)):
        q = [(.28 * (i / 9 - .5) ** 2 * 4 - .1, 0, -.8 + 1.6 * i / 9) for i in range(10)]
        vs, n = rib(p, q, lambda f: .58 - .08 * f, 5, 1, foot=0)
        marrow(p, vs, n, True, 2), marrow(p, vs, n, False, 3)
    for i in range(7):
        k = .1 + .035 * i
        p.rock((.7 + .28 * math.sin(i * 2.3), -.3 + .2 * i, k * .25), (k, k * .8, k * .6), BONE, i, 7)
    p.hull([(x, y, z) for y in (-.26, .26) for x, z in ((-.34, 0), (.34, 0), (.25, 2.2), (.85, 2.2))]), p.col((.75, .05, 0), (2.25, .95, .45))
