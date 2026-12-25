"""The inside of the living thing: muscle doors, cartilage, folds and steps. On the 4 m grid where it can be."""
from kit_cave import FOLD, surface
from living import *

CZ, RO = 1.35, 1.5  # iris centre and radius
RING = dict(ao=1.0, yaw=25, budget=3000, origin="floor centre, in the plane of the opening; the ring fills 4 x 4 m and matches vessel_tunnel")


def ring(p, mat=HEALTHY, seg=44, thick=.34, seed=0):
    """Swollen square-cornered frame round the opening; flat where you step through."""
    prof = [(1, .72), (.72, 1.0), (.38, 1.25), (.12, 1.0), (0, .45), (0, -.45), (.12, -1.0), (.38, -1.25), (.72, -1.0), (1, -.72)]

    # the columns nearest the corners go exactly into them
    turn = [TAU * i / seg + math.pi / 2 for i in range(seg)]
    for x, z in ((2, 4 - CZ), (-2, 4 - CZ), (-2, -CZ - .02), (2, -CZ - .02)):
        a = math.atan2(z, x)
        i = min(range(seg), key=lambda i: abs((turn[i] - a + math.pi) % TAU - math.pi))
        turn[i] = a

    def f(s, r):
        t = turn[round(s * seg) % seg]
        c, d = math.cos(t), math.sin(t)
        k = r * (len(prof) - 1)
        i = min(int(k), len(prof) - 2)
        u = k - i
        o, y = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
        far = min(2.0 / max(abs(c), 1e-6), (4 - CZ if d > 0 else CZ + .02) / max(abs(d), 1e-6))
        near = min(RO, (CZ + .0) / max(-d, 1e-6) if d < 0 else 9)
        q = near + (max(far, near + .001) - near) * o
        x, z = c * q, CZ + d * q
        lump = 1 + .16 * math.sin(9 * t) * (1 - o) + .22 * n3(x * 1.3, z * 1.3, y, seed) * (o < .99)
        low = max(0, min(1, z / .5))  # the sill is flat
        return x, y * thick * (.55 + .45 * low) * (lump if o < .99 else 1), max(0 if d < 0 and o > .5 else -.02, z) if d < 0 else z
    p.max_angle = 80
    grid(p, f, seg, len(prof) - 1, mat, uv=lambda s, r, v: (s * 5, r * 1.5), wrap=True)
    p.thin = lambda v: .35 * max(0, 1 - (math.hypot(v.x, v.z - CZ) - RO) / .4)
    for x0, x1, z0, z1 in ((-2, -1.32, 0, 4), (1.32, 2, 0, 4), (-1.4, 1.4, 2.72, 4)):
        p.col((x0, -.3, z0), (x1, .3, z1))
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, z in ((1.34, 2.05), (1.34, 2.75), (.55, 2.75)) for y in (-.3, .3)])


def iris_at(s, r, side, w):
    """Point of the iris. s round, r 0 at the ring and 1 in the middle, side -1 or 1, w 0 closed to 1 open."""
    t = TAU * s
    pleat = math.cos(11 * t)
    q0, q1 = (RO + .10) * (1 - r) ** 1.0 + .012 * r, RO + .10 - .30 * math.sin(r * math.pi * .55)
    q = q0 * (1 - w) + q1 * w
    twist = (1.15 * r ** 1.5) * (1 - w) + .22 * r * w
    y0 = .05 + .13 * r ** 3 + .055 * pleat * math.sin(math.pi * min(1, r * 1.05)) * (1 - .5 * r)
    y1 = .10 + .13 * math.sin(math.pi * r) * (1 + .35 * pleat) - .10 * r
    y = side * (y0 * (1 - w) + y1 * w)
    x, z = math.cos(t + twist) * q, CZ + math.sin(t + twist) * q
    # the open muscle tucks into the flat sill
    return x, y, z if w == 0 else z * (1 - w) + max(-.03, z) * w


def iris(p, w=0, seg=44, n=7):
    where = {}
    for side in (-1, 1):
        k = len(p.verts)
        grid(p, lambda s, r: iris_at(s, r, side, w), seg, n, HEALTHY, uv=lambda s, r, v: (s * 6, r * .9), wrap=True, flip=side > 0)
        for j in range(n + 1):
            for i in range(seg):
                where[tuple(round(c, 4) for c in iris_at(i / seg, j / n, side, w))] = (i / seg, j / n, side)
    p.max_angle = 80
    return where


@asset("kit", **{**RING, "sockets": "node `iris` with blend shape `open` (0 shut, 1 open); disable `iris_col` when it passes 0.6. Opening 2.7 m. Heals: swap the materials"})
def valve_door(a):
    """Iris of muscle in a 4 m frame. Shut; it relaxes when stroked by the right note."""
    p = a.part()
    ring(p)
    q = a.part("iris", (0, 0, CZ))
    where = iris(q)

    def to_open(v):
        s, r, side = where[tuple(round(c, 4) for c in v)]
        return iris_at(s, r, side, 1)
    q.shapes = {"open": to_open}
    q.thin = lambda v: .75
    q.hull([(math.cos(TAU * i / 10) * 1.5, y, CZ + math.sin(TAU * i / 10) * 1.5) for i in range(10) for y in (-.14, .14)])


@asset("kit", **{**RING, "sockets": "opening 2.7 m"})
def valve_door_open(a):
    """The same door relaxed for good, one piece, nothing in the way."""
    p = a.part()
    ring(p)
    iris(p, 1, n=5)


@asset("kit", **{**RING, "origin": "cell centre, floor; runs along Z and joins valve_door and itself", "sockets": "ends match valve_door and each other"})
def vessel_tunnel(a):
    """Four metres of great vessel, 3.4 m wide inside, ringed with muscle. Flat enough underfoot."""
    p = a.part()
    p.max_angle = 80

    def f(s, r):
        t = TAU * s + math.pi / 2
        y = 4 * r - 2
        rib = abs(math.cos(math.pi * 4 * r)) ** .6
        q = 1.98 - .30 * rib * (1 + .10 * math.sin(3 * t + 2 * math.sin(TAU * r)))
        x, z = math.cos(t) * q * .98, 1.62 + math.sin(t) * q
        if z < .22:  # a worn path along the bottom
            z = .22 + (z - .22) * .10 - .19 + .03 * rib
        return x, y, z
    grid(p, f, 32, 24, HEALTHY, uv=lambda s, r, v: (s * 6, r * 2), wrap=True)
    p.thin = lambda v: .5 * max(0, min(1, (v.z - .5) / 2))
    p.col((-2, -2, -.3), (2, 2, .03))
    for s in (-1, 1):
        p.col((s * 1.66, -2, 0), (s * 2.2, 2, 3.4)), p.hull([(s * x, y, z) for x, z in ((1.7, 2.3), (1.0, 3.35), (1.7, 3.35)) for y in (-2, 2)])
    p.col((-1.2, -2, 3.3), (1.2, 2, 3.7))


@asset("kit", **{**FOLD, "origin": FOLD["origin"]})
def flesh_wall(a):
    """fold_wall in living flesh, with its blue threads. For healthy chambers."""
    p = a.part()
    surface(p, mat=HEALTHY)
    p.col((-2, 1.36, 0), (2, 2, 4))


@asset("kit", **{**FOLD, "budget": 2200})
def flesh_wall_infected(a):
    """The same folds gone bad: swollen, weeping, crusted with amber."""
    p = a.part()
    blobs = [(-1.05, 2.75, .55), (-.75, 2.35, .3), (.55, 1.25, .66), (.95, 1.65, .34), (.25, .85, .3), (-1.2, .8, .34)]

    def boil(x, z):
        return -sum(.40 * r * max(0, 1 - ((x - u) ** 2 + (z - v) ** 2) / r / r) ** .7 for u, v, r in blobs)
    surface(p, boil, 32, 20, .30, SICK)
    g = p.rng
    for u, v, r in blobs:  # each swelling has split: amber in the crack, crust round it
        y = 1.40 - .34 * r
        p.blob((u, y + .06, v), r * .42, AMBER, 1, .3, 2, (.62, .42, 1.15), int(u * 9), r_=rot(0, g.uniform(-40, 40), 0))
        for k in range(5):
            t = k * 1.257 + u
            scab(p, (u + math.cos(t) * r * .42, y + .07 + g.uniform(0, .04), v + math.sin(t) * r * .5), r * g.uniform(.24, .36), SICK, k, .05, 7, frame((math.cos(t) * .5, -1, math.sin(t) * .5)))
    p.col((-2, 1.34, 0), (2, 2, 4))


def arch(p, w, h, y, r, n=26, seg=9, mat=CARTILAGE, seed=0, lobes=9):
    """One rib: thick at the feet, knuckled, meeting in a keel."""
    pts, rad = [], []
    for i in range(n + 1):
        t = i / n * 2 - 1
        e = abs(t)
        x = math.copysign(w * (1 - (1 - e) ** 2.0) ** .68, t) if e else 0
        z = h * (1 - e ** 2.0)
        pts.append((x, y + .05 * n3(t * 2, seed, 0), z - .05 * (e == 1)))
        rad.append(.70 + .5 * e ** 2 + .26 * math.cos(math.pi * lobes * t) ** 2 + .45 * max(0, 1 - e * 9))
    p.tube(pts, r, mat, seg, radii=rad, squash=1.25, wear=.1)
    return pts


@asset("kit", ao=.8, yaw=25, budget=2000, origin="floor centre, in the plane of the middle rib", sockets="clear 3.1 x 3.4 m; repeat every 2 m or 4 m along a passage; pairs with vessel_tunnel and fold_wall")
def cartilage_arch(a):
    """Three pale ribs with skin stretched between them, 4 m wide and 4 m high."""
    p = a.part()
    A = arch(p, 1.80, 3.76, 0, .20, seed=1)
    B = arch(p, 1.86, 3.86, -.62, .11, 22, 6, seed=2, lobes=7), arch(p, 1.86, 3.86, .62, .11, 22, 6, seed=3, lobes=7)

    def web(sign):
        def f(s, r):
            t = s * 2 - 1
            e = abs(t)
            x = math.copysign(1.86 * (1 - (1 - e) ** 2.0) ** .68, t) if e else 0
            z = 3.85 * (1 - e ** 2.0)
            sag = 1 + .05 * math.sin(math.pi * r)
            return x * sag, sign * .62 * r, z * sag - .03
        return f
    grid(p, web(1), 22, 3, SKIN, w=9, h=.62), grid(p, web(-1), 22, 3, SKIN, w=9, h=.62)
    for s in (-1, 1):
        p.col((s * 1.58, -.7, 0), (s * 2.1, .7, 2.6)), p.hull([(s * x, y, z) for x, z in ((1.6, 2.5), (.9, 3.45), (1.7, 3.6)) for y in (-.3, .3)])


@asset("kit", ao=1.2, yaw=25, budget=2500, origin="floor centre, in the plane of the rib", sockets="clear 7 x 7 m; space them 3 to 4 m apart down the breathing hall")
def cartilage_arch_large(a):
    """Great rib, 8.6 m wide and 8 m high, knuckled like a spine at the crown."""
    p = a.part()
    pts = arch(p, 3.95, 7.6, 0, .36, 40, 11, seed=5, lobes=15)
    for i in range(3, len(pts) - 3, 2):  # processes along the back
        v = V(*pts[i])
        d = V(v.x, 0, v.z - 2.5).normalized()
        c = v + d * .36
        p.tube([c - d * .15, c + d * .28, c + d * .62 + V(0, .16, 0)], .20, CARTILAGE, 5, radii=[1.4, .8, .25], wear=.1)
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, z in ((3.45, 0), (4.4, 0), (3.45, 3.4), (4.2, 3.4)) for y in (-.42, .42)])


def soft(p, F, tris, mat=HEALTHY, smooth=2, scale=.5):
    vs, fs = F.mesh(tris, smooth)
    sdf.put(p, vs, fs, mat)
    p.max_angle = 80


@asset("kit", ao=.6, yaw=30, budget=1200, origin="on the wall, middle of the ledge, at its top surface", sockets="stand on it at y = 0; 3 m wide, 1.2 m deep. Its back goes 0.3 m into the wall")
def tissue_ledge(a):
    """Shelf of firm tissue. Climb it, fight from it."""
    p = a.part()
    F = sdf.Field((-1.8, -.4, -1.1), (1.8, 1.5, .3), .055)
    F.add(sdf.ellipsoid((0, .0, -.24), (1.58, 1.24, .24)), 0).add(sdf.capsule((-1.1, .1, -.42), (1.1, .1, -.42), .36), .4)
    F.add(sdf.capsule((-.5, 0, -.85), (-.3, .6, -.3), .13, .2), .3).add(sdf.capsule((.7, 0, -.8), (.6, .5, -.3), .11, .18), .3)
    F.bumps(.035, 2.4, 3, 2).cut(lambda P: -P[..., 2] + .012 * np_sin(P), .05).cut(lambda P: P[..., 1] + .3, 0)
    soft(p, F, 1000)
    p.hull([(x, y, z) for x, y in ((-1.4, -.3), (1.4, -.3), (-1.15, .75), (1.15, .75), (-.5, 1.12), (.5, 1.12)) for z in (-.3, 0)])


def np_sin(P):
    import numpy as np
    return np.sin(P[..., 0] * 5) * np.sin(P[..., 1] * 6)


@asset("kit", ao=.6, yaw=215, budget=1600, origin="floor centre of the foot of the steps; they climb toward -Z", sockets="rises 1.2 m in 2.0 m, 2.4 m wide; collision is a smooth ramp. Three of them climb a storey less 0.4 m")
def tissue_steps(a):
    """Four soft steps grown into a slope."""
    p = a.part()
    F = sdf.Field((-1.5, -.25, -.15), (1.5, 2.35, 1.42), .055)
    for i in range(4):
        y0, z = .02 + i * .5, .3 * (i + 1)
        F.add(sdf.block((0, (y0 + 2.2) / 2, z / 2 - .1), (1.2 - .02 * i, (2.2 - y0) / 2, z / 2 + .1), .09), .07)
    F.warp(lambda P: .05 * np_sin(P * .7)).bumps(.03, 2.2, 5, 2).cut(lambda P: P[..., 2] + .06, 0).cut(lambda P: 2.02 - P[..., 1], 0)
    soft(p, F, 1500)
    p.hull([(x, y, z) for x in (-1.2, 1.2) for y, z in ((-.35, 0), (2.0, 0), (1.62, 1.2), (2.0, 1.2))])


@asset("kit", ao=.7, yaw=35, budget=3000, origin="floor level, middle of the span; runs 6 m along Z between two ledges", sockets="nodes `half_a`, `half_b` with blend shape `torn` (1 = drawn back to the banks, 0 = healed): run 1 to 0 to grow it. The box `scab_bridge_col` is the walkway, 1.7 m wide: enable it when healed")
def scab_bridge(a):
    """Bridge of healing tissue under plates of amber scab, 6 x 2 m. Where something was torn, it closes again."""
    p = a.part()
    for s in (-1, 1):  # roots that stay on either bank
        p.blob((0, s * 3.05, -.22), .62, HEALTHY, 2, .35, 1.6, (1.9, .55, .42), 3 + s)
    for sg, n in ((-1, "half_a"), (1, "half_b")):
        q = a.part(n, (0, sg * 3, 0))
        q.max_angle = 80

        def f(s, r, sg=sg):
            t, k = TAU * s, 1 - r
            y = sg * (3.0 - 3.12 * r)
            w = (.95 + .10 * math.sin(y * 2.1 + 1) - .10 * (1 - abs(y) / 3)) * (1 if r < .94 else .55)
            h = .16 + .10 * (abs(y) / 3) ** 2
            x, z = math.cos(t) * w, math.sin(t) * h
            z = max(z, -9) if z < 0 else z * .55
            return x, y, z - .09 + .03 * n3(x * 2, y * 2, 0, 2) - (.12 * max(0, -math.sin(t)) * (1 + math.sin(y * 5)))
        grid(q, f, 16, 13, HEALTHY, uv=lambda s, r, v: (s * 2, r * 1.6), wrap=True, flip=sg > 0)
        tip = [f(i / 16, 1) for i in range(16)]
        q.mesh(tip, [tuple(range(16)) if sg < 0 else tuple(range(16))[::-1]], HEALTHY, [(x, z) for x, _, z in tip], 0)
        g = q.rng
        for i in range(17):  # scab
            y = sg * (2.85 - i * .165)
            x = (-1) ** i * g.uniform(.05, .62)
            scab(q, (x, y, .025 + .012 * (i % 3)), g.uniform(.24, .40), (SICK, SICK, AMBER)[i % 3], i + (sg > 0) * 20, .035, 8, rot(g.uniform(-6, 6), g.uniform(-6, 6), g.uniform(0, 360)))
        for i in range(4):  # strands knitting the edges
            x = (-1) ** i * (.86 - .05 * i)
            q.tube([(x, sg * 2.9, -.02), (x * 1.06, sg * 1.9, -.12), (x * .95, sg * .9, -.04), (x * .8, sg * .05, -.06)], .05, HEALTHY, 5, radii=[1.4, 1, .8, .5], wear=0)

        def torn(v, sg=sg):
            d = 3 - abs(v.y) if v.y * sg > 0 else 3 + abs(v.y)
            u = max(0, d / 3.12)
            return V(v.x * (1 - .62 * u ** 1.5) + .1 * u * n3(v.x * 3, d, 0), sg * (3 - d * .17), v.z * (1 - .4 * u) - .42 * u ** 1.6)
        q.shapes = {"torn": torn}
    p.col((-.85, -3.2, -.2), (.85, 3.2, 0))


@asset("kit", ao=1.4, yaw=20, budget=3500, origin="floor centre of the mouth; it opens to -Z and goes back 3.6 m. The mouth fills a 4 x 4 m wall cell", sockets="marker `rest`: a warden lies here, facing out. Clear 3.6 x 3.2 x 3.6 m. Closed at the back")
def warden_alcove(a):
    """Resting place of a warden: a scalloped hollow, worn smooth by one great body turning round in it for longer than there have been miners."""
    p = a.part()
    p.max_angle = 80

    def f(s, r):
        t = math.pi * s
        k = (1 - (r * .97) ** 2.6) ** .5
        shell = 1 + .035 * math.cos(11 * math.pi * s) * (1 - r * .5)
        x = -math.cos(t) * 2.0 * shell * (.08 + .92 * k)
        z = 3.3 * max(0, math.sin(t)) ** .72 * shell * (.10 + .90 * k)
        return x, -3.65 * r + .0, z - .03
    grid(p, f, 33, 11, CARTILAGE, uv=lambda s, r, v: (s * 4, r * 1.9))
    end = [f(i / 33, 1) for i in range(34)]
    p.mesh(end, [tuple(range(34))], CARTILAGE, [(x * .5, z * .5) for x, _, z in end], 0)

    def collar(s, r):  # fills the corners out to a 4 x 4 m wall cell
        a0 = math.pi * s
        x, z = -math.cos(a0) * 2.02, 3.32 * max(0, math.sin(a0)) ** .72
        c, d = -math.cos(a0), max(1e-6, math.sin(a0))
        k = min(2 / max(abs(c), 1e-6), 4 / d)
        u, v = c * k, d * k
        if abs(u) > 1.6 and v > 3.3:
            u, v = math.copysign(2, u), 4
        return x + (u - x) * r, -.05 - .12 * r, max(0, z + (v - z) * r)
    grid(p, collar, 33, 2, HEALTHY, uv=lambda s, r, v: (v.x * .5, v.z * .5), flip=True)

    def shell(s, r):  # its back: from the outer edge of the collar round behind the hollow, and closed below
        x, y, z = collar(s, 1)
        k = (1 - max(0, (r - .25) / .75 * .97) ** 2.6) ** .5
        u = min(1, r / .25)
        a0 = math.pi * s
        bx, bz = -math.cos(a0) * 2.16 * (.08 + .92 * k), 3.5 * max(0, math.sin(a0)) ** .72 * (.10 + .90 * k)
        return x + (bx - x) * u, y - 3.72 * r, z + (bz - z) * u
    grid(p, shell, 33, 10, HEALTHY, uv=lambda s, r, v: (s * 5, r * 2), flip=True)
    back = [shell(i / 33, 1) for i in range(34)]
    p.mesh(back, [tuple(range(34))[::-1]], HEALTHY, [(x * .5, z * .5) for x, _, z in back], 0)
    grid(p, lambda s, r: ((2 * s - 1) * abs(shell(0, r)[0]), shell(0, r)[1], -.03), 8, 10, HEALTHY, w=4, h=3.6)

    def bed(s, r):  # dished floor
        k = (1 - (r * .97) ** 2.6) ** .5
        x = (2 * s - 1) * 2.05 * (.08 + .92 * k)
        y = -3.65 * r
        d = (x / 1.5) ** 2 + ((y + 1.9) / 1.6) ** 2
        return x, y, .20 * min(1, r * 6) * min(1, d) ** 2 + .015 * n3(x * 3, y * 3, 0)
    grid(p, bed, 16, 10, HEALTHY, w=4, h=3.6, flip=True)
    pts = [V(-math.cos(math.pi * i / 26) * 2.08, .02, 3.38 * max(0, math.sin(math.pi * i / 26)) ** .72 - .04) for i in range(27)]
    p.tube(pts, .19, CARTILAGE, 8, radii=[1.5 - .5 * math.sin(math.pi * i / 26) + .16 * (i % 2) for i in range(27)], wear=.2)
    g = p.rng
    q = a.part("glow")
    for i in range(12):  # threads of light left on by something that dislikes the dark
        t = math.pi * (.12 + .76 * i / 11)
        L = g.uniform(1.0, 2.4)
        q.tube([V(*f(t / math.pi, .06 + L * j / 5 / 3.65)) * 1.0 + V(math.cos(t) * .03, 0, -.03) for j in range(6)], .011, GLOW, 3, radii=[1.2, 1, .9, .7, .5, .2], caps=False, wear=0)
    p.thin = lambda v: .3
    a.marker("rest", (0, -1.8, .05)), a.marker("light", (0, -1.4, 2.4))
    p.col((-2.4, -3.9, 0), (-1.86, .1, 3.4)), p.col((1.86, -3.9, 0), (2.4, .1, 3.4)), p.col((-2, -4.1, 0), (2, -3.45, 3.4)), p.col((-2, -3.9, 3.15), (2, .1, 3.6))
    for s in (-1, 1):
        p.hull([(s * x, y, z) for x, z in ((1.9, 1.9), (.9, 3.2), (1.9, 3.2)) for y in (-3.6, 0)])
