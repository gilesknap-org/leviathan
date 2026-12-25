"""Organs, sickness, and what Halden has bolted into them."""
import numpy as np

from living import *
from props_plant import flange

STAKE = ["own_stake_walls", "own_stake_progress", "own_stake_smile", "own_stake_bucket"]


@prop(ao=.2, yaw=25, budget=1700, origin="middle of the top edge, at the ceiling; hangs 3.3 m", sockets="no collision: push through it. 3 m wide")
def membrane_curtain(a):
    """Veil of living skin, torn through, with vessels running down it."""
    p = a.part()
    holes = [(-.55, -2.0, .26, .62), (.62, -1.35, .20, .42), (.25, -2.75, .34, .5), (-1.15, -2.8, .22, .5)]
    gone = {}

    def f(s, r):
        x = (s - .5) * 3.0 * (1 - .10 * math.sin(math.pi * r))
        L = 3.1 + .35 * math.sin(s * 9) * r
        z = .03 - L * r
        for u, v, w, h in holes:  # pull the skin back to the edge of each tear
            d = math.hypot((x - u) / w, (z - v) / h) / (1 + .22 * math.sin(3 * math.atan2(z - v, x - u) + u * 9))
            if d < 1:
                gone[(s, r)] = 1
                d = max(d, .15)
                x, z = u + (x - u) / d, v + (z - v) / d
        return x + .06 * math.sin(r * 5 + s * 3), .16 * math.sin(s * 14 + r * 1.4) * (.4 + .6 * r) + .08 * n3(s * 4, r * 3, 0), z
    nx, ny = 28, 20
    vs = [V(*f(i / nx, k / ny)) for k in range(ny + 1) for i in range(nx + 1)]
    out = [(i / nx, k / ny) in gone for k in range(ny + 1) for i in range(nx + 1)]
    fs = [q for k in range(ny) for i in range(nx) for q in [(k * (nx + 1) + i, k * (nx + 1) + i + 1, (k + 1) * (nx + 1) + i + 1, (k + 1) * (nx + 1) + i)] if not all(out[c] for c in q)]
    ids = {c: n for n, c in enumerate(sorted({c for q in fs for c in q}))}
    p.mesh([vs[c] for c in ids], [tuple(ids[c] for c in q) for q in fs], SKIN, [(vs[c].x * .5, vs[c].z * .5) for c in ids], 0)
    p.thin = lambda v: .9
    for i in range(6):
        s = .04 + i * .184
        p.tube([V(*f(min(1, max(0, s + .03 * math.sin(j * 1.7 + i))), j / 9)) for j in range(10)], .020, HEALTHY, 5, radii=[1.6 - .13 * j for j in range(10)], wear=0)
    p.tube([V((s - .5) * 3.0, .16 * math.sin(s * 14) * .4 + .08 * n3(s * 4, 0, 0), .02) for s in [i / 14 for i in range(15)]], .07, HEALTHY, 6, wear=0)


def mouth_at(s, r, R, depth, folds_):
    """A point of a mouth: s round it, r from the outer edge to the bottom of the hole."""
    prof = [(1.75, -.10), (1.5, .03), (1.25, .16), (1.04, .20), (.90, .08), (.86, -.15), (.92, -.42), (.80, -.62), (.86, -.85), (.70, -1.0)]
    k = r * (len(prof) - 1)
    i = min(int(k), len(prof) - 2)
    u = k - i
    q, y = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
    t = TAU * s
    q *= R * (1 + .06 * math.sin(3 * t + 1) + .07 * math.cos(folds_ * t) * max(0, 1 - abs(q - 1) * 1.6))
    return math.cos(t) * q, y * (R if y > -.11 else depth), math.sin(t) * q


def mouth(p, R, depth, seg, folds_, mat=HEALTHY):
    """Lipped hole out of a wall at y = 0, going back to -y."""
    f = lambda s, r: mouth_at(s, r, R, depth, folds_)
    p.max_angle = 80
    grid(p, f, seg, 9, mat, uv=lambda s, r, v: (s * max(1, round(R * 3)), r * (1 + depth) * .6), wrap=True)
    p.thin = lambda v: .6 * max(0, min(1, (v.y + .2) / .3))
    return [f(i / seg, 1) for i in range(seg)]


def root(p, edge, seg, depth, mat=HEALTHY):
    """The back of something that grows out of a wall: from its edge it narrows to a stem `depth` behind the wall and is closed there,
    so that where the wall falls away one sees a growth and not the empty side of a sheet."""
    prof = [(1.0, 0), (.96, .12), (.80, .30), (.66, .55), (.60, .85), (.42, 1.0), (0, 1.0)]

    def f(s, r):
        x, y, z = edge(s)
        i = min(round(r * (len(prof) - 1)), len(prof) - 1)
        k, d = prof[i]
        return x * k, y - (depth + y) * d, z * k
    grid(p, f, seg, len(prof) - 1, mat, uv=lambda s, r, v: (s * 2, r * depth), wrap=True, flip=True)


HOLE = dict(ao=1.0, yaw=25, origin="centre of the hole, on the wall")


@prop(**HOLE, budget=1200, sockets="1 m wide inside, 1.2 m deep, blind. Marker `spawn` at the back")
def vessel_opening(a):
    """Cut vessel in a wall, 1 m across. Things crawl out of it."""
    p = a.part()
    end = mouth(p, .56, 1.2, 28, 7)
    p.mesh(end, [tuple(range(28))], SICK, [(x, z) for x, _, z in end], 0)
    root(p, lambda s: mouth_at(s, 0, .56, 1.2, 7), 28, 1.28)
    a.marker("spawn", (0, -.9, -.3))


@prop(**HOLE, budget=1200, sockets="1.0 x 0.24 m slit, breathing: blend shape `flare`")
def vessel_gill(a):
    """Slit of a gill, 1.6 m long. Scale it, repeat it in rows; it opens with the breath."""
    p = a.part()
    p.max_angle = 80
    prof = [(1.9, -.06), (1.5, .03), (1.15, .11), (.8, .13), (.45, .06), (.25, -.08), (.15, -.3), (.02, -.45)]

    def f(s, r, w=0):
        k = r * (len(prof) - 1)
        i = min(int(k), len(prof) - 2)
        u = k - i
        q, y = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
        t = TAU * s
        x = math.cos(t) * (.52 + .22 * q)
        z = math.copysign(abs(math.sin(t)) ** .8, math.sin(t)) * (.03 + .20 * q) * (1 + .1 * math.sin(4 * t))
        hold = max(0, 1 - max(0, q - .5) / 1.3)
        return x, y * (1 + .3 * w), z + math.copysign(.13 * w * hold * abs(math.sin(t)), math.sin(t))
    uv = lambda s, r, v: (s * 2, r)
    grid(p, f, 28, 7, HEALTHY, uv=uv, wrap=True)
    root(p, lambda s: f(s, 0), 28, .62)
    where = {tuple(round(c, 4) for c in f((i % 28) / 28, j / 7)): (i / 28, j / 7) for i in range(28) for j in range(8)}

    def flare(v):  # the root behind it stays as it is
        at = where.get(tuple(round(c, 4) for c in v))
        return f(*at, 1) if at else v
    p.shapes = {"flare": flare}
    p.thin = lambda v: .6


# -- sacs --------------------------------------------------------------------------------------------
def sac(p, q, c, r, L, seed, core, skin=SKIN, n=12):
    x, y, z = c
    p.tube([(x, y, z), (x + .04 * n3(seed, 0, 0), y, z - L * .5), (x, y, z - L)], r * .16, HEALTHY, 5, radii=[1.8, .8, 1.3], caps=False, wear=0)
    prof = [(.16, 0), (.42, -.18), (.80, -.62), (.99, -1.15), (.93, -1.65), (.62, -2.02), (.20, -2.16), (0, -2.18)]
    with p.at((x, y, z - L)):
        def f(s, k):
            i = min(int(k * 7), 6)
            u = k * 7 - i
            a, b = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
            t = TAU * s
            w = 1 + .14 * n3(math.cos(t) * 1.2, math.sin(t) * 1.2, b * 1.3, seed)
            return math.cos(t) * a * r * w, math.sin(t) * a * r * w, b * r
        grid(p, f, n, 7, skin, uv=lambda s, k, v: (s * 2, k * 1.4 * r + .1 * seed), wrap=True, flip=True)
        for i in range(3):
            t = i / 3 + .1 * seed
            p.tube([V(*f(t + .05 * math.sin(j + seed), j / 7)) * 1.01 for j in range(1, 7)], r * .045, HEALTHY, 4, radii=[1.6, 1.3, 1, .8, .5, .3], caps=False, wear=0)
    q.blob((x, y, z - L - r * 1.25), r * .55, core, 2, .35, 1.6, (1, 1, 1.25), seed)
    return lambda s, k: V(x, y, z - L) + V(*f(s, k))


SAC = dict(ao=.3, yaw=25, origin="at the ceiling; hangs down", sockets="node `lamp` is the lit heart; marker `light`. Healing: swap the sick one for the well one, or lerp `lamp` emission from amber to blue")


@prop(**SAC, budget=900)
def hanging_sac(a):
    """Lamp of the living interior: a clear sac with a blue heart, 1.6 m long."""
    p = a.part()
    q = a.part("lamp", (0, 0, -1.0))
    sac(p, q, (0, 0, 0), .42, .5, 1, GLOW)
    a.marker("light", (0, 0, -1.0))


@prop(**SAC, budget=900)
def hanging_sac_infected(a):
    """The same lamp, sick: amber in it, crust on it."""
    p = a.part()
    q = a.part("lamp", (0, 0, -1.0))
    f = sac(p, q, (0, 0, 0), .42, .5, 1, AMBER)
    for i in range(9):
        t, k = (i * .382) % 1, .28 + .07 * i
        c = f(t, k)
        d = (f(t + .02, k) - f(t - .02, k)).cross(f(t, k - .05) - f(t, k + .05)).normalized()
        d = d if d.dot(V(c.x, c.y, 0)) > 0 else -d
        scab(p, c - d * .012, .11 + .03 * (i % 3), SICK, i, .03, 7, frame(d))
    a.marker("light", (0, 0, -1.0))


@prop(**SAC, budget=2400)
def hanging_sacs(a):
    """Bunch of four lamps of different sizes, 2.6 m deep."""
    p = a.part()
    q = a.part("lamp", (0, 0, -1.2))
    for i, (x, y, r, L) in enumerate(((0, 0, .46, 1.25), (.62, .2, .32, .45), (-.55, .3, .36, .7), (-.1, -.55, .26, .35))):
        sac(p, q, (x, y, 0), r, L, i + 2, GLOW, n=11)
    p.blob((0, 0, .05), .75, HEALTHY, 2, .35, 1.6, (1, .9, .22), 4)
    a.marker("light", (0, 0, -1.3))


# -- the infected node -------------------------------------------------------------------------------
NODE = dict(ao=1.2, yaw=20, budget=10000, origin="floor centre; 3.4 m of roots around it", sockets="same footprint as its other two states: swap them. Marker `light`; marker `heart` to aim at")
LOBES = [((0, 0, 1.25), (.86, .80, 1.02)), ((.62, .30, .85), (.56, .52, .62)), ((-.60, .22, 1.0), (.50, .56, .70)), ((-.20, -.60, .72), (.62, .48, .56)), ((.25, .10, 2.10), (.44, .42, .52)), ((.40, -.45, 1.5), (.44, .40, .50))]
SPLITS = [[(-.30, .75, .62), (-.12, .92, 1.15), (.10, .82, 1.72), (.22, .55, 2.25)], [(.75, .72, .55), (.95, .55, .95), (.86, .40, 1.4)], [(-.95, .55, .70), (-.98, .30, 1.2), (-.70, .30, 1.65)], [(-.5, -.95, .5), (-.1, -1.0, .95), (.45, -.85, 1.35)]]


def roots(p, mat, seed, n=9, r=.17, L=1.7, dead=False, up=6):
    g = p.rng
    for i in range(n):
        t = TAU * i / n + g.uniform(-.2, .2)
        m = 8
        pts, rad = [], []
        for j in range(m + 1):
            k = j / m
            R = .55 + (L + .3 * math.sin(i * 2.3)) * k * .72
            w = t + .5 * n3(k * 2, i, 0, seed)
            pts.append(V(math.cos(w) * R, math.sin(w) * R, max(.03, .50 * (1 - k) ** 2.4 + .05 * n3(k * 5, i, 3))))
            rad.append((1 - k) ** .8 * (1 + .25 * math.sin(j * 2.1 + i)) + .10)
        p.tube(pts, r * (1 + .3 * math.sin(i * 1.7)), mat, 7, radii=rad, wear=0)
    for i in range(up):  # great vessels up to the ceiling, one thick and the rest thin
        t = TAU * i / up * 1.0 + .5
        big = i == 0
        spread = .15 if big else .75 + .35 * (i % 2)
        top = V(math.cos(t) * spread, math.sin(t) * spread, 4.0 if not dead else 2.1 - .22 * i)
        a0 = V(math.cos(t) * (.05 if big else .42), math.sin(t) * (.05 if big else .42), (2.25 if big else 1.75 - .12 * (i % 3)) * (.6 if dead else 1))
        out = V(math.cos(t), math.sin(t), 0) * (0 if big else .30)
        pts = [a0.lerp(top, j / 8) + out * math.sin(math.pi * j / 8) + V(.14 * n3(j * .6, i, 1), .14 * n3(j * .6, i, 7), 0) for j in range(9)]
        p.tube(pts, (.19 if big else .075 + .02 * (i % 3)) * (.7 if dead else 1), mat, 8 if big else 6, radii=[1.9, 1.4, 1.1, .95, .9, .9, 1.0, 1.2, 1.7] if not dead else [2, 1.4, 1, .85, .7, .5, .4, .25, .08], wear=0)


def skin_of(F):
    """Snap points to the surface of a field, looking from the axis outward."""
    def on_skin(v, lift=.0):
        """March from outside to the surface."""
        c = V(0, 0, max(.5, min(1.9, v.z)))
        d = (v - c)
        d = V(d.x, d.y, d.z * .5).normalized()
        lo, hi = 0.0, 1.5
        for _ in range(14):
            m = (lo + hi) / 2
            w = c + d * m
            i = [int(round((w[k] - float(F.lo[k])) / F.h)) for k in range(3)]
            i = [min(max(0, j), F.d.shape[k] - 1) for k, j in enumerate(i)]
            if F.d[tuple(i)] < 0:
                lo = m
            else:
                hi = m
        return c + d * (lo + lift)
    return on_skin


def bulk(p, scale, splits, tris, mat, lump, seed, squat=1.0, k=.22, wide=.19):
    F = sdf.Field((-1.55, -1.5, -.12), (1.55, 1.5, 2.95 * squat), .052)
    for c, r in LOBES:
        F.add(sdf.ellipsoid((c[0], c[1], c[2] * squat), (r[0] * scale, r[1] * scale, r[2] * scale * squat)), k)
    F.add(sdf.ellipsoid((0, 0, 0), (1.25, 1.2, .35)), .3)
    F.bumps(lump, 2.2, seed, 3)
    skin = skin_of(F)
    F.d = F.d.copy()
    snapped = [[tuple(skin(V(x, y, z * squat), -.02)) for x, y, z in q] for q in splits]
    for pts in snapped:  # wounds with raised lips
        rad = [.06] + [wide] * (len(pts) - 2) + [.06]
        F.warp(lambda P, pts=pts, rad=rad: -.05 * np.exp(-((sdf.chain(pts, rad)(P) - .08) / .06) ** 2)).cut(sdf.chain(pts, rad), .05)
    F.cut(lambda P: P[..., 2] + .05, 0)
    vs, fs = F.mesh(tris, 1)
    sdf.put(p, vs, fs, mat)
    p.max_angle = 75
    return F


@prop(**{**NODE, "sockets": NODE["sockets"] + ". Node `core` is the amber inside: pulse its emission; node `boils` can burst (hide it)"})
def infected_node(a):
    """The infected organ: a swollen, purple-black heart 2.8 m high, split over burning amber, corded to floor and ceiling. Burn it out."""
    p = a.part()
    F = bulk(p, 1.0, SPLITS, 4500, SICK, .12, 3)
    on_skin = skin_of(F)
    roots(p, SICK, 2)
    q = a.part("core", (0, 0, 1.2))
    for c, r in LOBES:
        q.blob(c, 1, AMBER, 2, .10, 2.5, tuple(v * .86 for v in r), 3)
    b = a.part("boils")
    g = b.rng
    for i in range(24):  # boils in clutches
        t, z = (i % 5) * 1.3 + g.uniform(-.35, .35) + .5, (.55, 1.0, 1.75, .8, 1.35)[i % 5] + g.uniform(-.3, .3)
        c = on_skin(V(math.cos(t) * 1.5, math.sin(t) * 1.5, z))
        d = V(c.x, c.y, .3 * (c.z - 1)).normalized()
        r = g.uniform(.05, .16)
        b.blob(c + d * r * .2, r, AMBER, 1, .15, 2, seed=i)
        scab(b, c - d * .01, r * 1.7, SICK, i, r * .35, 8, frame(d))
    for i in range(12):  # crust thrown out on the floor
        t, k = i * 2.4 + 1, 1.25 + .5 * ((i * .37) % 1)
        scab(p, (math.cos(t) * k, math.sin(t) * k, .02), g.uniform(.16, .34), (SICK, AMBER)[i % 3 == 0], i + 40, .05, 9, rot(0, 0, i * 50))
    a.marker("light", (0, 1.5, 1.4)), a.marker("heart", (0, 0, 1.25))
    p.hull([(math.cos(TAU * i / 10) * r, math.sin(TAU * i / 10) * r, z) for i in range(10) for r, z in ((1.15, 0), (1.12, 1.1), (.55, 2.5))])


CHAR, EMBER = ROCK, "mat_emissive_red"


@prop(**{**NODE, "budget": 6000, "sockets": NODE["sockets"] + ". Node `embers`: fade its emission out over a minute, then hide it"})
def infected_node_burnt(a):
    """The node just after: slumped, charred to a husk, embers in the cracks."""
    p = a.part()
    bulk(p, .92, SPLITS + [[(-.9, .6, .5), (.2, .95, .8), (.9, .5, .6)], [(.0, .5, 2.1), (.5, -.2, 2.0)]], 3400, CHAR, .20, 8, .62, .12, .12)
    roots(p, CHAR, 2, L=1.35, r=.13, dead=True)
    q = a.part("embers")
    for c, r in LOBES[:4]:
        q.blob((c[0], c[1], c[2] * .62), 1, EMBER, 1, .1, 2, (r[0] * .80, r[1] * .80, r[2] * .50), 3)
    g = p.rng
    for i in range(14):
        t, k = i * 2.4 + 1, 1.05 + .75 * ((i * .37) % 1)
        scab(p, (math.cos(t) * k, math.sin(t) * k, .02), g.uniform(.14, .32), CHAR, i + 40, .06, 8, rot(0, 0, i * 50))
    a.marker("light", (0, 1.4, .8)), a.marker("heart", (0, 0, .8))
    p.hull([(math.cos(TAU * i / 10) * r, math.sin(TAU * i / 10) * r, z) for i in range(10) for r, z in ((1.12, 0), (1.05, .8), (.5, 1.55))])


@prop(**{**NODE, "sockets": NODE["sockets"] + ". Node `glow` is the blue light under the skin; blend shape `breath` on every node"})
def infected_node_healed(a):
    """The organ well again: rose and ivory, its wounds closed to pale scars, blue threads alight. It is rather beautiful."""
    p = a.part()
    F = bulk(p, .90, [], 3600, HEALTHY, .05, 3, .95, .30)
    roots(p, HEALTHY, 2)

    on_skin = skin_of(F)
    k = a.part("scars")
    k.no_ao, k.thin = True, lambda v: .1
    for q in SPLITS:  # wounds closed to smooth pale seams
        pts = [V(*v) for v in q]
        path = [on_skin(pts[min(int(t), len(pts) - 2)].lerp(pts[min(int(t), len(pts) - 2) + 1], t - min(int(t), len(pts) - 2)), -.022) for t in [i * (len(pts) - 1) / 14 for i in range(15)]]
        k.tube(path, .055, CARTILAGE, 6, radii=[.2 + .8 * math.sin(math.pi * i / 14) ** .6 + .10 * (i % 2) for i in range(15)], wear=0)
    g = a.part("glow")
    for i in range(13):
        t0 = TAU * i / 13
        path = []
        for j in range(9):
            z = .30 + 2.05 * j / 8
            w = t0 + .35 * math.sin(z * 2.2 + i)
            path.append(on_skin(V(math.cos(w) * 1.5, math.sin(w) * 1.5, z), .004))
        g.tube(path, .017, GLOW, 3, radii=[.4, .8, 1, 1.1, 1, 1, .8, .6, .3], caps=False, wear=0)
        for j in (2, 4, 6):
            bead(g, path[j], .035)
    swell = lambda v: V(v.x * (1 + .05 * min(1, v.z / .8)), v.y * (1 + .05 * min(1, v.z / .8)), v.z * 1.015 if v.z < 2.8 else v.z)
    p.shapes = g.shapes = k.shapes = {"breath": swell}
    a.marker("light", (0, 1.4, 1.5)), a.marker("heart", (0, 0, 1.25))
    p.hull([(math.cos(TAU * i / 10) * r, math.sin(TAU * i / 10) * r, z) for i in range(10) for r, z in ((1.1, 0), (1.05, 1.1), (.5, 2.4))])


# -- Halden's intrusions -----------------------------------------------------------------------------
def pipe(p, z0, z1, r=.14, seg=12):
    """Drill string along +Z with a tool joint at the lower end."""
    p.lathe([(r * .82, z0), (r * 1.18, z0), (r * 1.18, z0 + .34), (r, z0 + .42), (r, z1 - .30), (r * 1.18, z1 - .24), (r * 1.18, z1), (r * .82, z1)], RUST, seg=seg, worn=(1, 5))
    p.lathe([(r * 1.2, z0 + .10), (r * 1.2, z0 + .16)], HAZ, seg=seg), p.lathe([(r * 1.2, z1 - .12), (r * 1.2, z1 - .06)], STEEL, seg=seg)
    p.lathe([(r * .82, z0 + .05), (r * .82, z1)][::-1], RUB, seg=8)


@prop(ao=.3, budget=500, origin="lower end, on its axis; runs up +Y", sockets="4 m long, 0.28 m thick: ends meet, stack them; rotate to run it any way")
def drill_pipe(a):
    """One length of Halden's drill string. Runs through walls that did not ask for it."""
    p = a.part()
    pipe(p, 0, 4)
    p.hull([(math.cos(TAU * i / 6) * .15, math.sin(TAU * i / 6) * .15, z) for i in range(6) for z in (0, 4)])


@prop(ao=.6, yaw=35, budget=2500, origin="on the wall, where the pipe goes in", sockets="the free end matches drill_pipe: marker `end`, 1.6 m out. Node `amber` weeps")
def drill_pipe_wound(a):
    """Drill pipe driven through a wall of flesh: the skin has swollen shut on it and is weeping."""
    p = a.part()
    with p.at((0, -.7, 0), rot(-90, 0, 0)):
        pipe(p, 0, 2.3)

    def f(s, r):
        prof = [(1.0, -.06), (.78, .05), (.55, .17), (.36, .33), (.22, .36), (.145, .27), (.135, .1)]
        k = r * 6
        i = min(int(k), 5)
        u = k - i
        q, y = (prof[i][j] * (1 - u) + prof[i + 1][j] * u for j in (0, 1))
        t = TAU * s
        out = max(0, (q - .15) / .85)
        q *= 1 + out * (.25 * n3(math.cos(t) * 1.5, math.sin(t) * 1.5, 0, 3) + .10 * math.sin(6 * t))
        return math.cos(t) * q, y * (1 + .25 * math.sin(3 * t)), math.sin(t) * q
    grid(p, f, 30, 6, SICK, uv=lambda s, r, v: (v.x * .5, v.z * .5), wrap=True, flip=False)
    p.max_angle = 80
    q = a.part("amber")
    for i in range(6):
        t = -1.57 + (i - 2.5) * .33
        c = V(math.cos(t) * .30, .33, math.sin(t) * .30)
        L = .35 + .3 * (i % 3)
        q.tube([c, c + V(0, .04, -L * .4), c + V(0, -.08, -L)], .035, AMBER, 5, radii=[.8, .7, 1.2], wear=0)
    for i in range(4):  # clamp straps bolted straight into it
        t = TAU * i / 4 + .78
        c = V(math.cos(t) * .5, .20, math.sin(t) * .5)
        with p.at(c, frame((math.cos(t) * .45, 1, math.sin(t) * .45))):
            p.box((0, 0, .02), (.13, .13, .025), STEEL, .006), p.lathe([(.035, .03), (.035, .06), (.02, .065), (0, .065)], RUST, seg=6)
        p.tube([c + V(0, .03, 0), V(math.cos(t) * .16, .46, math.sin(t) * .16)], .022, STEEL, 5)
    p.lathe([(.15, .43), (.18, .43), (.18, .50), (.15, .50)], HAZ, axis=(0, 1, 0), seg=12, worn=(1,))
    a.marker("end", (0, 1.6, 0))
    p.hull([(math.cos(TAU * i / 6) * .17, y, math.sin(TAU * i / 6) * .17) for i in range(6) for y in (0, 1.6)])


@prop(ao=.5, yaw=30, budget=2500, sockets="1.4 x 0.75 x 4 m. Cover")
def drill_pipe_stack(a):
    """Seven lengths of drill pipe chained on timbers, 4 m long."""
    p = a.part()
    for y in (-1.3, 1.3):
        p.box((0, y, .06), (1.35, .14, .12), TIMBER, .012, grain=0)
        for s in (-1, 1):
            p.box((s * .62, y, .30), (.07, .10, .5), STEEL, .01)
    for i, (x, z) in enumerate(((-.48, .29), (-.16, .29), (.16, .29), (.48, .29), (-.32, .565), (0, .565), (.32, .565))):
        with p.at((x, 2 + .06 * math.sin(i * 2.1), z), rot(90, 0, 0)):
            pipe(p, 0, 4, seg=9)
    for y in (-.75, .75):
        p.tube(fillet([(-.68, y, .12), (-.66, y, .42), (-.40, y, .74), (.40, y, .74), (.66, y, .42), (.68, y, .12)], .1, 2), .014, RUST, 5)
    p.col((-.68, -2.05, 0), (.68, 2.05, .74))


@prop(ao=.4, yaw=30, budget=2000, origin="centre, on the wall; cables run along X", sockets="cable ends at x = -0.75 and 0.75: y = 0.13, 0, -0.13, 0.13 m out. Line them up every 1.5 m")
def cable_clamp(a):
    """Three power cables under a steel clamp, bolted into living flesh, which has swollen round the bolts."""
    p = a.part()
    for i, (z, r, m) in enumerate(((.13, .036, RUB), (0, .045, HAZ), (-.13, .036, RUB))):
        p.tube([(-.75, .13, z), (-.4, .12 - .02 * (i % 2), z), (0, .13, z), (.4, .12 + .015 * i, z), (.75, .13, z)], r, m, 7, caps=False, wear=.05)
    p.box((0, .065, 0), (.20, .05, .62), STEEL, .01), p.box((0, .185, 0), (.12, .022, .40), HAZ, .006)
    for s in (-1, 1):
        p.box((0, .13, s * .205), (.12, .13, .022), HAZ, .005)
        with p.at((0, .09, s * .265), rot(-90, 0, 0)):
            p.lathe([(.05, 0), (.05, .012), (.034, .012), (.034, .045), (.02, .05), (0, .05)], RUST, seg=6)

        def f(q, r, s=s):
            t = TAU * q
            k, y = [(.30, -.03), (.21, .05), (.13, .105), (.075, .10), (.05, .06)][round(r * 4)]
            k *= 1 + .16 * math.sin(4 * t + s) * (1 - r)
            return math.cos(t) * k * 1.1, y, s * .275 + math.sin(t) * k
        grid(p, f, 16, 4, SICK, uv=lambda u, r, v: (v.x * .5, v.z * .5), wrap=True)
    p.max_angle = 80


def stake(i, text):
    def build(a):
        p = a.part()
        lean = (4, -6, 3, -4)[i], (-5, 4, 7, -3)[i]
        with p.at((0, 0, 0), rot(lean[0], lean[1], 0)):
            p.box((0, 0, .62), (.055, .035, 1.3), TIMBER, .008, tess=(0, 0, .5))
            p.box((0, .034, 1.17), (.56, .022, .36), CREAM, .006), p.box((0, .046, 1.17), (.545, .003, .345), HAZ if i % 2 else TEAL, 0)
            with panel(p, (0, .048, 1.17)):
                card(p, 0, 0, .512, .32, (0, 0, 1, 1), STAKE[i], .001)
                for x in (-.262, .262):
                    for y in (-.155, .155):
                        button(p, x, y, .008, STEEL, .006)

        def f(q, r):
            t = TAU * q
            k, z = [(.22, -.02), (.14, .035), (.08, .075), (.045, .05)][round(r * 3)]
            return math.cos(t) * k * (1 + .18 * math.sin(3 * t + i)), math.sin(t) * k, z
        grid(p, f, 14, 3, SICK, uv=lambda u, r, v: (v.x * .5, v.y * .5), wrap=True)
    return build


for _i, (_n, _t) in enumerate((("walls", "Please do not touch the walls. They are drying!"), ("progress", "Pardon our progress. Tomorrow comes through here"), ("smile", "You are now 4 km deep. Smile! It suits you."), ("bucket", "Amber is money. Mind the drips."))):
    from kitlib import variant
    variant(f"sign_stake_{_n}", "props", f"Halden's cheerful sign on a stake, driven into flesh: \"{_t}\". 1.35 m.", stake(_i, _t), ao=.3, yaw=20, wet=[], origin="floor centre, faces -Z", budget=500)


@prop(ao=.6, yaw=30, budget=4000, sockets="node `amber` is the liquid (scale Y to drain it, its origin is at the bottom); marker `light`; the hose ends in a spike at 1.3 m to the right: marker `spike`")
def amber_tank(a):
    """Tapped collection tank, 1.9 m: glass cylinder of amber in a steel cradle, fed by a hose spiked into the living wall."""
    p = a.part()
    p.box((0, 0, .09), (.98, .98, .06), "mat_steel_tread", .012), p.box((0, 0, .03), (.8, .8, .06), GREY, .01)
    for x in (-.40, .40):
        for y in (-.40, .40):
            p.box((x, y, .93), (.06, .06, 1.62), GREY, .01, tess=(0, 0, .5))
    for z in (.62, 1.28):
        for s in (-1, 1):
            p.box((0, s * .40, z), (.80, .035, .05), HAZ if z > 1 else GREY, .006), p.box((s * .40, 0, z), (.035, .80, .05), HAZ if z > 1 else GREY, .006)
    p.lathe([(0, .13), (.36, .13), (.37, .16), (.37, .26), (.34, .28), (.0, .28)], TEAL, seg=20, worn=(1,))
    p.lathe([(.0, 1.62), (.34, 1.62), (.37, 1.64), (.37, 1.74), (.30, 1.82), (.10, 1.88), (0, 1.88)][::1], TEAL, seg=20, worn=(2,))
    g = a.part("glass")
    g.lathe([(.345, .28), (.345, 1.62)], GLASS, seg=20)
    q = a.part("amber", (0, 0, .285))
    q.lathe([(.0, .285), (.325, .285), (.325, 1.33), (0, 1.33)], AMBER, seg=16, wear=0)
    for i in range(5):  # clots floating up
        q.blob((.2 * math.cos(i * 2.4), .2 * math.sin(i * 2.4), 1.33), .05 + .01 * i, AMBER, 1, .2, 2, (1.2, 1.2, .5), i)
    for i in range(4):
        t = math.radians(45 + 90 * i)
        p.tube([(math.cos(t) * .355, math.sin(t) * .355, .24), (math.cos(t) * .355, math.sin(t) * .355, 1.68)], .012, STEEL, 5)
    with panel(p, (0, .42, 1.28)):
        p.box((0, 0, .015), (.44, .30, .02), CREAM, .005), dial(p, -.12, 0, .085, 1), label(p, .10, .05, .16, 0, z=.03), button(p, .10, -.07, .025, RED, .03)
    # hose, spike and tap
    path = fillet([(0, 0, 1.86), (0, 0, 2.08), (.5, .05, 2.02), (.85, .10, 1.2), (1.05, .05, .98), (1.32, 0, 1.12)], .22, 4)
    p.tube(path, .034, RUB, 8, wear=0), flange(p, (0, 0, 1.92), (0, 0, 1), .05, BRASS, 6, .03, .008)
    d = (V(1.32, 0, 1.12) - V(1.05, .05, .98)).normalized()
    c = V(1.32, 0, 1.12)
    p.lathe([(.034, -.05), (.05, -.04), (.05, .05), (.03, .08), (.018, .26), (0, .40)], STEEL, c, d, 10, worn=(1, 4))
    handle(p, c + V(0, -.10, 0), c + V(0, .10, 0), V(0, 0, .07), .01, PRED)
    p.tube(fillet([(.30, .30, .20), (.38, .46, .20), (.38, .50, .14)], .04, 3), .022, BRASS, 7), p.lathe([(.035, 0), (.035, .012), (0, .012)], PRED, (.36, .43, .235), seg=8)
    a.marker("light", (0, .6, .9)), a.marker("spike", tuple(c + d * .3))
    p.col((-.49, -.49, 0), (.49, .49, 1.9))
