"""Mine workings: rock tunnel cells, timber and steel sets, rails, the cage."""
import itertools
import math

from mathutils import noise

from kitlib import V, asset, fillet, rot, variant
from kit_rooms import (BRASS, CON, CREAM, GRATE, GREY, HAZ, RED, RUB, RUST, STEEL, TEAL, TREAD, WARM, grating_field, sorted_box, wheel)

TIMBER, ROCK = "mat_timber", "mat_rock"
TUN = dict(ao=1.4, yaw=205, budget=4500, origin="cell centre", sockets="open ends: rough arch 3.4 m wide, 3.1 m high; timber or steel sets fit every 2 m")


W, H, SPRING = 1.7, 3.1, 1.85
_arch = lambda t: H if t < .55 else H - (H - SPRING) * ((t - .55) / (W - .55)) ** 2.2
_N = 60
_arc = [0]
for _i in range(_N):
    _a, _b = W * _i / _N, W * (_i + 1) / _N
    _arc.append(_arc[-1] + math.hypot(_b - _a, _arch(_b) - _arch(_a)))


def arc(t):
    """Signed distance along the vault from its crown."""
    k = min(abs(t) / W * _N, _N - 1e-6)
    i = int(k)
    return math.copysign(_arc[i] + (_arc[i + 1] - _arc[i]) * (k - i), t)


def rough(v, k):
    """Rock displacement. At an open cell edge it is the same mirrored profile for every piece, so any two meet."""
    def shape(q, s):
        blocks = noise.voronoi(q * 1.5)[0]
        n = (blocks[1] - blocks[0]) * .5 - .12
        return noise.noise_vector(q * 1.1) * .17 + noise.noise_vector(q * 2.7) * .05 + s * n * .3
    c = V(v.x, v.y, 0) * .6 + V(0, 0, max(0, v.z - 1.2))
    out = c.normalized() if c.length > .01 else V(0, 0, 1)
    own = shape(v + V(k * 5.3, k * 2.1, k), out)
    own.z *= min(1, v.z / .5)
    ex, ey = 2 - abs(v.x), 2 - abs(v.y)
    e = min(ex, ey)
    m = min(1, max(0, e / .7))
    m = m * m * (3 - 2 * m)

    def edge(t, axis):  # profile of an opening, as a function of the distance from its middle
        q = shape(V(abs(t), 7.7, v.z), V(.6, 0, .6))
        across, up = math.copysign(1, t) * q.x * min(1, abs(t) / .4), q.z * min(1, v.z / .5)
        return V(0, across, up) if axis else V(across, 0, up)
    s = ey * ey / max(ex * ex + ey * ey, 1e-9)  # 1 on the X edges, 0 on the Y edges, smooth round the corner columns
    return v + own * m + (edge(v.y, 1) * s + edge(v.x, 0) * (1 - s)) * (1 - m)


def tunnel(p, opens, seed):
    """Vaults over the open arms, met by walls straight up from the floor. UVs follow the vault, so the rock is not stretched."""
    def height(x, y):
        ax, ay = abs(x), abs(y)
        ox = ((1 if x > 0 else -1), 0) in opens
        oy = (0, (1 if y > 0 else -1)) in opens
        hx = _arch(ax) if ax <= W else -1
        hy = _arch(ay) if ay <= W else -1
        if ox and oy:
            return max((hx, 0), (hy, 1))
        if oy:
            return hx, 0
        if ox:
            return hy, 1
        return min((hx, 0), (hy, 1))
    half = [0, .24, .5, .76, 1.0, 1.24, 1.48, W]
    xs = sorted({s * t for t in [*half, 1.85, 2] for s in (-1, 1)})
    n = len(xs)
    vs, fs, uv, idx = [], [], [], {}

    def vert(x, y, z):
        k = (round(x, 3), round(y, 3), round(z, 3))
        if k not in idx:
            idx[k] = len(vs)
            vs.append(V(x, y, z))
        return idx[k]

    mid = lambda i: (xs[i] + xs[i + 1]) / 2
    inside = lambda i, j: height(mid(i), mid(j))[0] > 0
    hv = {}
    for i, j in itertools.product(range(n), range(n)):
        hs = [height(xs[i] + dx * 1e-3, xs[j] + dy * 1e-3)[0] for dx in (-1, 1) for dy in (-1, 1) if abs(xs[i] + dx * 1e-3) < 2 and abs(xs[j] + dy * 1e-3) < 2]
        hs = [h for h in hs if h > 0]
        hv[i, j] = max(hs) if hs else 0
    A = _arc[-1]

    def coord(i, j, kind, z=None, side=0):
        """kind 0: vault along Y; 1: along X. Up one wall, over the crown, down the other."""
        t, along = (xs[i], xs[j]) if kind == 0 else (xs[j], xs[i])
        c = SPRING + A + arc(t) if z is None else (z if side < 0 else 2 * SPRING + 2 * A - z)
        return along / 2 + .37 * kind, c / 2
    for i, j in itertools.product(range(n - 1), range(n - 1)):
        if not inside(i, j):
            continue
        c = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
        kind = height(mid(i), mid(j))[1]
        for t in ((0, 1, 2), (0, 2, 3)) if mid(i) * mid(j) > 0 else ((0, 1, 3), (1, 2, 3)):  # cut along the groins, not across them
            q = [c[k] for k in t][::-1]
            fs.append([vert(xs[a], xs[b], hv[a, b]) for a, b in q]), uv.append([coord(a, b, kind) for a, b in q])
        for (a, b), (di, dj) in zip(zip(c, c[1:] + c[:1]), ((0, -1), (1, 0), (0, 1), (-1, 0))):
            ni, nj = i + di, j + dj
            if not (0 <= ni < n - 1 and 0 <= nj < n - 1) or inside(ni, nj):
                continue
            z = [0, .13, .28, .45, .63, .82, 1]
            for z0, z1 in zip(z, z[1:]):
                q = [(a, z0), (b, z0), (b, z1), (a, z1)]
                fs.append([vert(xs[k[0]], xs[k[1]], hv[k] * t) for k, t in q][::-1])
                uv.append([coord(*k, 0 if di else 1, hv[k] * t, di or dj) for k, t in q][::-1])
    p.mesh([rough(v, seed) for v in vs], fs, ROCK, uv)
    # floor: trodden rubble, gently uneven, flat for the player
    fv, ff = [], []
    m = 8
    for j in range(m + 1):
        for i in range(m + 1):
            x, y = -2 + 4 * i / m, -2 + 4 * j / m
            e = min(1, min(2 - abs(x), 2 - abs(y)) / .5)
            fv.append(V(x, y, .012 + .035 * noise.noise(V(x * 1.7 + seed, y * 1.7, 4)) * e))
    for j in range(m):
        for i in range(m):
            q = j * (m + 1) + i
            ff += [(q, q + 1, q + m + 2), (q, q + m + 2, q + m + 1)]
    p.mesh(fv, ff, ROCK)
    for i in range(16):  # loose stones along the foot of the walls
        s = p.rng.choice((-1, 1)) * p.rng.uniform(1.25, 1.6)
        t = p.rng.uniform(-1.8, 1.8)
        x, y = (s, t) if p.rng.random() < .5 else (t, s)
        if height(x, y)[0] > 0 and (max(abs(x), abs(y)) < 1.62):
            on_x = ((1 if x > 0 else -1), 0) in opens and abs(y) < 1.2
            on_y = (0, (1 if y > 0 else -1)) in opens and abs(x) < 1.2
            if not (on_x or on_y):
                k = p.rng.uniform(.08, .26)
                p.rock((x, y, k * .2), (k, k * .8, k * .6), ROCK, i + seed * 31, 8)
    p.span((-2, -2, -.15), (2, 2, 3.85), ROCK, bevel=0, skip="".join({(0, 1): "Y", (0, -1): "y", (1, 0): "X", (-1, 0): "x"}[o] for o in opens))
    # collision: plain boxes and one chamfer per wall
    p.col((-2, -2, -.15), (2, 2, .012)), p.col((-2, -2, H - .05), (2, 2, 3.85))
    c = 1.55
    for sx, sy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        r = {(1, 0): -90, (-1, 0): 90, (0, 1): 0, (0, -1): 180}[sx, sy]
        with p.at((0, 0, 0), rot(0, 0, r)):
            if (sx, sy) not in opens:
                p.col((-2, c, 0), (2, 2, 3.85)), p.hull([(x, y, z) for x in (-2, 2) for y, z in ((c, 2.1), (c, H), (.7, H))])
            else:
                for k in (-1, 1):
                    p.col(*sorted_box((k * c, c, 0), (k * 2, 2, 3.85)))


N, E, S, W_ = (0, 1), (1, 0), (0, -1), (-1, 0)
for name, o, t in (("straight", (N, S), "Rock tunnel, 4 m run."), ("corner", (N, E), "Rock tunnel quarter turn: open at -Z and +X."), ("t", (N, S, E), "Rock tunnel T: open at -Z, +Z and +X."),
                   ("cross", (N, E, S, W_), "Rock tunnel crossing."), ("end", (N,), "Rock tunnel working face: open at -Z only.")):
    variant(f"mine_tunnel_{name}", "kit", t, lambda a, o=o, k=len(name): tunnel(a.part(), o, k), **TUN)

SET = dict(ao=.8, yaw=25, budget=2500, origin="floor centre of the set, across the tunnel", sockets="clear 2.8 x 2.75 m; use at z = -1 and +1 of a tunnel cell")


@asset("kit", **SET)
def mine_set_timber(a):
    """Timber pit-prop set: two raked legs, cap, wedges, lagging boards behind."""
    p = a.part()
    for s in (-1, 1):
        with p.at((s * 1.5, 0, 0), rot(0, s * -3, 0)):
            p.cyl((0, 0, 1.4), .125, 2.85, TIMBER, seg=9, bevel=.014, r2=.11)
            for z in (.7, 2.3):
                p.lathe([(.131, 0), (.131, .05)], RUST, (0, 0, z), seg=9, wear=.5)
        p.box((s * 1.52, 0, .03), (.36, .34, .06), TIMBER, .012, grain=0)
        p.box((s * 1.18, 0, 2.56), (.09, .16, .62), TIMBER, .012, rot(0, s * -48, 0), grain=2)
        p.box((s * 1.42, .06, 2.79), (.24, .07, .05), TIMBER, .006, rot(0, s * 6, 0), grain=0)
        for z, d in ((.55, 0), (1.15, .02), (1.8, -.01)):
            p.box((s * 1.655 - s * z * .05 , d, z), (.035, 1.6, .2), TIMBER, .006, rot(0, 0, 0), grain=1, uvoff=(z, z * 2))
    p.box((0, 0, 2.93), (3.3, .24, .24), TIMBER, .022, grain=0, tess=(.8, 0, 0))
    for x in (-.8, 0, .7):
        p.box((x, .03, 3.075), (.22, 1.7, .035), TIMBER, .006, rot(0, 0, x * 5), grain=1, uvoff=(x, x))
    p.col((-1.66, -.13, 0), (-1.38, .13, 2.8)), p.col((1.38, -.13, 0), (1.66, .13, 2.8)), p.col((-1.65, -.13, 2.8), (1.65, .13, 3.05))


@asset("kit", **SET)
def mine_set_broken(a):
    """Failed timber set: one leg snapped, cap hanging. Duck under or go round; blocks half the tunnel."""
    p = a.part()
    with p.at((-1.5, 0, 0), rot(0, 3, 0)):
        p.cyl((0, 0, 1.4), .125, 2.85, TIMBER, seg=9, bevel=.014, r2=.11)
    p.cyl((1.5, 0, .45), .125, .9, TIMBER, seg=9, bevel=.0, caps="bottom")
    for i in range(7):
        t = math.tau * i / 7
        p.box((1.5 + math.cos(t) * .07, math.sin(t) * .07, .95), (.06, .05, .34), TIMBER, .006, rot(math.sin(t) * 9, math.cos(t) * -9, 0), grain=2, taper=(.2, .2), uvoff=(i * .3, 0))
    with p.at((1.15, .1, 0), rot(12, 38, 20)):
        p.cyl((0, 0, .9), .12, 1.7, TIMBER, seg=9, bevel=.01)
    with p.at((-1.45, 0, 2.93), rot(0, 28, 4)):
        p.box((1.5, 0, 0), (3.2, .24, .24), TIMBER, .022, grain=0, tess=(.8, 0, 0))
    for x, y, r in ((.5, .3, 20), (.2, -.4, -34), (-.3, .2, 70)):
        p.box((x, y, .04), (1.3, .2, .035), TIMBER, .006, rot(3, 0, r), grain=0, uvoff=(x, y))
    for i in range(16):
        k = p.rng.uniform(.12, .5)
        p.rock((.9 + p.rng.gauss(0, .4), p.rng.gauss(0, .5), k * .25), (k, k * .8, k * .65), ROCK, i + 3, 9)
    p.col((-1.66, -.13, 0), (-1.38, .13, 2.8)), p.hull([(x, y, z) for y in (-.13, .13) for x, z in ((-1.5, 2.75), (-1.5, 3.05), (1.3, 1.35), (1.3, 1.6))])
    p.hull([(x, y, 0) for x in (.55, 1.65) for y in (-.5, .5)] + [(1.45, .2, 1.4), (1.45, -.2, 1.4)])


@asset("kit", **SET)
def mine_set_steel(a):
    """Rolled steel arch set with fish-plates, for the deeper, richer drives."""
    p = a.part()
    prof = [(-1.52, 0), (-1.52, 1.75), (-1.38, 2.3), (-1.02, 2.72), (-.5, 2.95), (0, 3.0), (.5, 2.95), (1.02, 2.72), (1.38, 2.3), (1.52, 1.75), (1.52, 0)]
    off = lambda d: [(x * (1 - d / 1.52), z if z == 0 else z - d * (.4 if z < 1.8 else 1)) for x, z in prof]
    for d0, d1, w, b in ((0, .03, .16, .006), (.03, .13, .025, 0), (.13, .16, .16, .006)):
        o, i = off(d0), off(d1)
        for k in range(len(prof) - 1):
            p.prism([o[k], o[k + 1], i[k + 1], i[k]], w, RUST if w > .05 else RUST, b, "xz", bevel_angle=50)
    for s in (-1, 1):
        p.box((s * 1.44, 0, .02), (.34, .3, .04), STEEL, .008)
        with p.at((s * 1.33, 0, 2.28), rot(0, s * -28, 0)):
            for y in (-.03, .03):
                p.box((0, y, 0), (.1, .02, .5), STEEL, .005)
                for z in (-.18, -.06, .06, .18):
                    p.bolt((0, y * 1.35, z), (0, 1 if y > 0 else -1, 0), .018)
        p.tube([(s * 1.5, -1.0, 1.2), (s * 1.5, 1.0, 1.2)], .022, STEEL, 6), p.tube([(s * .85, -1.0, 2.84), (s * .85, 1.0, 2.84)], .022, STEEL, 6)
    p.col((-1.55, -.1, 0), (-1.36, .1, 2.3)), p.col((1.36, -.1, 0), (1.55, .1, 2.3)), p.col((-1.2, -.1, 2.78), (1.2, .1, 3.05))


# -- rails ------------------------------------------------------------------------------------------
G = .38  # half gauge
RAIL = dict(ao=.4, yaw=30, budget=3000, origin="cell centre, on the floor", sockets="gauge 0.76 m; rail top 0.13 m; no collision, walk straight over it")
SECT = [(-.045, 0), (.045, 0), (.045, .012), (.012, .025), (.012, .062), (.026, .07), (.026, .092), (-.026, .092), (-.026, .07), (-.012, .062), (-.012, .025), (-.045, .012)]


def rail_path(p, pts, closed=False):
    """Sweep the rail section along ground points."""
    vs, uv, fs = [], [], []
    n = len(SECT)
    dist = 0
    for k, q in enumerate(pts):
        a, b = pts[max(0, k - 1)], pts[min(len(pts) - 1, k + 1)]
        t = V(b[0] - a[0], b[1] - a[1], 0).normalized()
        r = V(t.y, -t.x, 0)
        if k:
            dist += math.dist(q, pts[k - 1])
        per = 0
        for i, (x, z) in enumerate(SECT):
            vs.append(V(q[0], q[1], .04) + r * x + V(0, 0, z)), uv.append((i * .03, dist * .5))
    for k in range(len(pts) - 1):
        for i in range(n):
            if i == 0:
                continue
            j = (i + 1) % n
            fs.append((k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i))
    k0 = len(p.faces)
    p.mesh(vs, [f[::-1] for f in fs], RUST, uv, wear=0)
    # wheel-polished head
    for k in range(k0, len(p.faces)):
        zs = [p.verts[i].z for i in p.faces[k]]
        if min(zs) > .125:
            p.mats[k] = STEEL
    for e in (0, len(pts) - 1):
        p.mesh([vs[e * n + i] for i in range(n)], [tuple(range(n)) if e else tuple(range(n))[::-1]], RUST)


def sleeper(p, c, ang, i, L=1.25):
    g = p.rng
    p.box((c[0], c[1], .02), (L + g.uniform(-.08, .08), .17, .09), TIMBER, .012, rot(0, 0, ang + g.uniform(-2, 2)), grain=0, uvoff=(i * .31, i * .17), skip="z")
    d = V(math.cos(math.radians(ang)), math.sin(math.radians(ang)), 0)
    for s in (-1, 1):
        q = V(c[0], c[1], .066) + d * s * G
        p.box(q, (.17, .11, .012), RUST, .003, rot(0, 0, ang), skip="z")
        for e in (-.06, .06):
            p.rivet(q + d * e + V(0, .03 * (1 if e > 0 else -1), .004), (0, 0, 1), .013, mat=RUST, seg=4)


@asset("kit", **RAIL)
def rail_straight(a):
    """Mine rail on timber sleepers, 4 m along Z."""
    p = a.part()
    for i in range(6):
        sleeper(p, (0, -2 + (i + .5) * 4 / 6), 0, i)
    for s in (-1, 1):
        rail_path(p, [(s * G, -2), (s * G, 0), (s * G, 2)])


@asset("kit", **{**RAIL, "sockets": RAIL["sockets"] + "; joins the -Z edge to the +X edge, radius 2 m"})
def rail_curve(a):
    """Tight quarter turn in one cell."""
    p = a.part()
    for s in (-1, 1):
        rail_path(p, [(2 - math.cos(t) * (2 + s * G), 2 - math.sin(t) * (2 + s * G)) for t in [math.pi / 2 * i / 10 for i in range(11)]])
    for i in range(5):
        t = math.pi / 2 * (i + .5) / 5
        sleeper(p, (2 - math.cos(t) * 2, 2 - math.sin(t) * 2), math.degrees(t), i, 1.15)


@asset("kit", **{**RAIL, "origin": "centre of the first cell; covers 2 x 2 cells toward -Z and +X", "sockets": RAIL["sockets"] + "; enters at the +Z edge of its own cell, leaves by the +X edge of the cell one along, one ahead; radius 6 m"})
def rail_curve_wide(a):
    """Easy quarter turn over 2 x 2 cells, for runaway minecarts."""
    p = a.part()
    for s in (-1, 1):
        rail_path(p, [(6 - math.cos(t) * (6 + s * G), -2 + math.sin(t) * (6 + s * G)) for t in [math.pi / 2 * i / 20 for i in range(21)]])
    for i in range(14):
        t = math.pi / 2 * (i + .5) / 14
        sleeper(p, (6 - math.cos(t) * 6, -2 + math.sin(t) * 6), -math.degrees(t), i)


@asset("kit", **{**RAIL, "origin": "floor centre, track arrives from +Z", "sockets": "place where the rail ends"})
def rail_buffer(a):
    """Buffer stop: raked timbers, hazard beam and two rubber heads."""
    p = a.part()
    for s in (-1, 1):
        rail_path(p, [(s * G, -1), (s * G, .3)])
        p.box((s * G, .28, .5), (.18, .2, 1.0), TIMBER, .02, grain=2), p.box((s * G, .62, .42), (.14, .16, 1.05), TIMBER, .016, rot(38, 0, 0), grain=2)
        p.cyl((s * G, .06, .72), .09, .08, STEEL, (0, 1, 0), 12, .01), p.cyl((s * G, -.02, .72), .12, .09, RUB, (0, 1, 0), 14, .02)
    for i, y in enumerate((-.7, 0)):
        sleeper(p, (0, y), 0, i)
    p.box((0, .15, .72), (1.3, .14, .3), HAZ, .02), p.box((0, .3, .05), (1.4, .24, .14), TIMBER, .016, grain=0)
    p.col((-.65, -.05, 0), (.65, .9, .9))


# -- the cage ---------------------------------------------------------------------------------------
def mesh_panel(p, x0, x1, z0, z1, y, n=None, mat=STEEL):
    """Flat-bar lattice, cheap and readable."""
    for i in range(round((x1 - x0) / .16)):
        x = x0 + (i + .5) * (x1 - x0) / round((x1 - x0) / .16)
        p.box((x, y, (z0 + z1) / 2), (.022, .012, z1 - z0), mat, 0, skip="zZ", tess=(0, 0, 1))
    for i in range(1, round((z1 - z0) / .45)):
        z = z0 + i * (z1 - z0) / round((z1 - z0) / .45)
        p.box(((x0 + x1) / 2, y, z), (x1 - x0, .02, .03), mat, 0, skip="xX")


@asset("kit", ao=.9, yaw=25, budget=6000, origin="floor centre of the cage", sockets="2.8 x 2.8 m, 2.6 m clear; open at -Z and +Z: add lift_gate at z = -1.4 and +1.4; markers `light`, `lever`; rope eye at 3.35 m")
def lift_cage(a):
    """Pit cage for the shaft: tread floor, lattice sides, bell-top, control box. Floor is one moving body: parent the player or use an AnimatableBody."""
    p = a.part()
    w = 1.4
    p.box((0, 0, -.06), (2 * w, 2 * w, .1), STEEL, .014), p.box((0, 0, -.005), (2 * w - .1, 2 * w - .1, .01), TREAD, .002, tess=(.6, .6, 0))
    for y in (-w + .05, w - .05):
        p.box((0, y, .004), (2 * w - .2, .1, .008), HAZ, .002)
    for x in (-w + .06, w - .06):
        for y in (-w + .06, w - .06):
            p.box((x, y, 1.35), (.12, .12, 2.7), TEAL, .016, tess=(0, 0, .7))
        for z in (.12, 1.1, 2.64):
            p.box((x, 0, z), (.08, 2 * w - .2, .1), TEAL, .012)
        with p.at((x, 0, 0), rot(0, 0, 90)):
            mesh_panel(p, -w + .1, w - .1, .16, 1.06, 0), mesh_panel(p, -w + .1, w - .1, 1.14, 2.6, 0)
        for y in (-1.0, 1.0):  # guide shoes
            p.box((x * 1.05, y, .3), (.12, .16, .24), STEEL, .014), p.box((x * 1.05, y, 2.4), (.12, .16, .24), STEEL, .014)
    for y in (-w + .06, w - .06):
        p.box((0, y, 2.64), (2 * w - .2, .1, .14), HAZ, .012)
    # pitched roof
    for s in (-1, 1):
        p.prism([(s * w, 2.71), (0, 3.0), (0, 3.04), (s * w, 2.75)], 2 * w, GREY, .006, "xz")
    p.box((0, 0, 3.05), (.16, 2.3, .14), STEEL, .014)
    p.box((0, 0, 3.2), (.08, .3, .26), STEEL, .016), p.tube([(math.cos(t) * .09, 0, 3.32 + math.sin(t) * .09) for t in [math.tau * i / 12 for i in range(12)]], .024, STEEL, 7, closed=True)
    for x in (-.55, .55):
        for y in (-.9, .9):
            p.tube([(0, y * .3, 3.12), (x, y, 2.92)], .014, STEEL, 5)
    # control box on the right wall
    with p.at((w - .16, .5, 1.25), rot(0, 0, 90)):
        p.box((0, .02, 0), (.3, .12, .42), GREY, .014), p.box((0, .085, 0), (.24, .02, .36), HAZ, .006)
        p.cyl((0, .1, .1), .045, .04, "mat_steel_painted_red", (0, 1, 0), 12, .008), p.cyl((0, .1, -.04), .03, .03, BRASS, (0, 1, 0), 10, .005)
        p.tube([(.0, .1, -.12), (0, .2, -.06)], .012, STEEL, 6), p.cyl((0, .21, -.055), .022, .05, "mat_steel_painted_red", (0, 1, .5), 8, .008)
    p.lathe([(.11, 0), (.11, -.03), (.09, -.05)], GREY, (0, 0, 2.83), seg=12, worn=(1,)), p.tube([(0, 0, 2.98), (0, 0, 2.82)], .02, GREY, 6)
    q = a.part("lamp", (0, 0, 2.76))
    q.no_ao = True
    q.lathe([(.085, .03), (.08, -.03), (.05, -.08), (0, -.095)], WARM, (0, 0, 2.77), seg=12)
    q.faces = [f[::-1] for f in q.faces]
    q.uvs = [u[::-1] for u in q.uvs]
    a.marker("light", (0, 0, 2.5)), a.marker("lever", (w - .3, .5, 1.25))
    p.col((-w, -w, -.11), (w, w, 0)), p.col((-w, -w, 2.7), (w, w, 3.0))
    for s in (-1, 1):
        p.col(*sorted_box((s * (w - .12), -w, 0), (s * w, w, 2.7)))


@asset("kit", ao=.5, yaw=25, budget=3500, origin="floor centre of the opening", sockets="fits lift_cage ends and wall_doorway_big; node `gate` slides up 2.1 m or sideways 2.5 m")
def lift_gate(a):
    """Sliding lattice gate, 2.6 x 2.1 m, in its own frame."""
    p = a.part()
    for s in (-1, 1):
        p.box((s * 1.36, 0, 1.35), (.08, .14, 2.7), STEEL, .012, tess=(0, 0, .8))
        p.col(*sorted_box((s * 1.3, -.07, 0), (s * 1.4, .07, 2.7)))
    p.box((0, 0, 2.66), (2.8, .16, .12), STEEL, .014), p.col((-1.4, -.08, 2.6), (1.4, .08, 2.72))
    g = a.part("gate")
    for z in (.1, 1.05, 2.05):
        g.box((0, 0, z), (2.6, .05, .1), HAZ, .01, tess=(.7, 0, 0))
    for i in range(7):
        g.box((-1.26 + i * .42, 0, 1.08), (.05, .035, 2.0), STEEL, .006)
    for i in range(6):
        x = -1.05 + i * .42
        for z0, z1 in ((.15, 1.0), (1.1, 2.0)):
            L = math.hypot(.4, z1 - z0)
            t = math.degrees(math.atan2(.4, z1 - z0))
            g.box((x, .022, (z0 + z1) / 2), (.03, .012, L), STEEL, 0, rot(0, t, 0), skip="zZ"), g.box((x, -.022, (z0 + z1) / 2), (.03, .012, L), STEEL, 0, rot(0, -t, 0), skip="zZ")
    g.box((1.1, .05, 1.1), (.05, .05, .26), BRASS, .01)
    g.col((-1.3, -.05, 0), (1.3, .05, 2.1))
