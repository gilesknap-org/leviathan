"""The sculpted heads of the cast. Millimetres on the mean face; see face.py for the brushes."""
import numpy as np
import lowpoly
from clay import unit
from face import Face
from flesh import F, fbm, lin, noise, ridged, sstep
from hair import Piece, Scalp, blade, cap, eyebrows, lashes, lock, smooth_path


def olwen(fine=1):
    """Cook, fifties: broad, apple-cheeked, weather in the skin, a smile that starts on one side."""
    X = Face(-.10, fine)
    X.gaze, X.iris = (0, 0), (.090, .070, .034)
    X.hairs = ((66, 48, 36), (134, 104, 78), .30)
    X.look = dict(tone=(206, 157, 132), flush=.55, nose=.55, veins=.45, freckles=.5, spots=.3, brow=(104, 78, 60), hair=(84, 66, 54), scalp=.95, age=1.0, lip=(172, 104, 92))
    # build
    X.scale((0, -10, -70), (92, 100, 62), (1.13, 1.04, .97)).scale((0, -55, -150), (100, 110, 62), (1.16, 1.12, 1.0))
    X.scale((0, 0, 60), (110, 130, 70), (1.04, 1.0, .95))
    X.puff((41, 14, -34), (27, 32, 22), 4.6).puff((44, 2, -72), (28, 36, 26), 2.6).move((42, 2, -88), (24, 32, 18), (1.6, 0, -1.8))
    X.puff((0, 0, -119), (46, 46, 18), 6.5).move((0, 26, -100), (24, 26, 16), (0, 1.6, 2.2)).scale((0, 26, -99), (26, 28, 16), (1.10, 1, 1))
    # nose: short, broad, round at the tip
    X.scale((0, 38, -33), (25, 24, 19), (1.20, 1.0, 1.05)).move((0, 44, -30), (14, 18, 14), (0, -.8, 2.6)).puff((0, 42, -31), (9, 14, 8), 1.2).move((0, 26, 0), (12, 20, 18), (0, -.8, 0))
    # eyes: large, outer lids resting low, a kindly tilt
    X.eyes(1.12, out=.9).turn((33, 10, 0), (30, 26, 20), -4).move((41, 13, 9), (17, 20, 9), (.2, 1.2, -2.2)).puff((36, 14, 15), (24, 22, 8), .8)
    X.puff((32, 14, -12), (20, 18, 6), 1.2).puff((26, 18, 22), (24, 22, 9), .5)
    # mouth: full, soft at the edges, and the smile
    X.scale((0, 24, -69), (36, 34, 18), (.95, 1.0, 1.06)).puff((0, 34, -76), (19, 18, 7), 1.3).puff((8, 32, -63.5), (11, 18, 5), .8)
    X.move((27, 14, -68), (22, 28, 20), (2.6, -1.6, 3.2), 1).move((27, 14, -68), (22, 28, 21), (4.2, -2.4, 6.4), -1)
    X.puff((40, 13, -33), (20, 26, 16), 1.0, 1).puff((40, 13, -31), (20, 26, 16), 2.2, -1)
    X.move((33, 14, -11), (22, 20, 8), (0, .2, 1.2), 1).move((33, 14, -11), (22, 20, 8), (0, .2, 2.0), -1)
    X.move((30, 18, 24), (34, 30, 18), (0, .3, 2.2), -1)
    # age: jowls soften the jaw, the lids grow heavy, fine lines gather
    X.puff((38, 6, -90), (20, 30, 13), 2.4).puff((30, 16, -88), (9, 20, 14), -.9).puff((33, 16, -17), (20, 18, 6), 1.0).move((44, 10, 10), (15, 18, 9), (0, .6, -1.4))
    for x_ in (-14, -8, 9, 15):
        X.crease([(x_, -57), (x_ * 1.04, -51)], .8, .28, 1 if x_ > 0 else -1, (.3, .6), .2)
    X.crease([(16, -30), (23, -41), (29, -52), (33, -65)], 2.3, 2.1, -1, (.2, .4), .4, .5).crease([(16, -30), (22, -42), (27, -54), (31, -68)], 2.3, 1.8, 1, (.2, .4), .4, .5)
    X.crease([(29.5, -76), (31.5, -84), (32, -95)], 2.0, .85, 0, (.35, .5), .3, .35)
    X.crease([(17, -8.5), (25, -14.5), (36, -16), (46, -10)], 1.4, .95, 0, (.25, .4), .45)
    X.crease([(21, -15), (30, -21.5), (41, -26)], 2.0, .6, 0, (.3, .6), .3)
    for i, (z0, z1, l) in enumerate(((4, 9, 60), (0, 1, 63), (-4, -8, 61), (-7, -15, 57))):
        X.crease([(51, z0), ((50 + l) / 2 + 1, (z0 * .6 + z1 * .4)), (l, z1)], .95, .82 - .07 * i, 0, (.15, .55), .4)
    for z, w, d in ((37, 30, .36), (46, 36, .42), (55, 28, .30)):
        X.crease([(-w, z - 2), (-w * .5, z + 2), (0, z - .5), (w * .5, z + 1.2), (w + 3, z - 3)], 1.3, d, 1, (.35, .35), .4)
    X.crease([(6, 10), (7, 17), (6.5, 25)], 1.2, .50, 0, (.4, .5), .3)
    X.crease([(-34, 0, -128), (-18, 8, -131), (0, 12, -132), (18, 8, -131), (34, 0, -128)], 1.8, .8, 1, (.3, .3), .4)
    return X.rest(.22, .30).seat()


def hemmed(v, f, uv, N, c, w=2.6):
    """Turn the open edge of a cloth inward so that it has a thickness."""
    e, fe, side = lowpoly.edges(f)
    b = np.flatnonzero(side[:, 1] < 0)
    n = len(v)
    pts = np.unique(e[b])
    new = np.full(n, -1)
    new[pts] = n + np.arange(len(pts))
    v2 = np.vstack([v, v[pts] - N[pts] * w])
    qf, qu = [], []
    for i in b:
        q = side[i, 0]
        k = int(np.flatnonzero(fe[q] == i)[0])
        a, d = f[q, k], f[q, (k + 1) % 4]
        qf.append((d, a, new[a], new[d]))
        ua, ud = uv[q, k], uv[q, (k + 1) % 4]
        qu.append((ud, ua, ua, ud))
    return v2, np.vstack([f, qf]), np.concatenate([uv, np.array(qu, uv.dtype)]), np.vstack([c, c[pts]]), np.r_[np.arange(n), pts]


def scarf(X, S, knot=(0, 6, 96), puffy=8.0, seed=4):
    """A headscarf over the skull: the head's own surface, raised over the hair, pulled into folds toward the knot."""
    C = X.C
    x, y, z = C.T
    ax = np.abs(x)
    # the hem on the mean face: over the crown behind the hairline, down behind the ears, under at the nape
    hem = z - np.interp(y, [-150, -112, -98, -86, -66, -44, -24, -4, 30], [-70, -58, -30, -4, 26, 50, 64, 76, 84]) + 5 * np.sin(ax * .05 + .4) + 1.5 * np.sin(x * .13)
    keep = (hem[X.f].min(1) > 0) & ~X.inside[X.f].any(1)
    f, uv = X.f[keep], X.uv[keep]
    used, inv = np.unique(f, return_inverse=True)
    f = inv.reshape(-1, 4)
    c, h = C[used], hem[used]
    q = c - np.array(knot, float)
    r = np.linalg.norm(q, axis=1)
    th = np.arctan2(q[:, 0], -q[:, 1] * .8 + np.maximum(-q[:, 2], 0) * .7)
    P = np.stack([np.sin(th) * 1.5, np.cos(th) * 1.5, r * .008], 1).astype(F)
    fold = ridged(P, 1.5, 2, .5, seed)
    wrap = np.sin((c[:, 2] - .55 * c[:, 1]) * .16 + 2.2 * noise(c.astype(F), .02, seed + 1))
    amp = 1.2 + 6.0 * np.exp(-r / 34)
    up = puffy * sstep(-2, 24, h) + 4.0 + (fold - .5) * amp + wrap * .9 * sstep(25, 70, r) + 1.4 * fbm(c.astype(F), .035, 2, .5, 9)
    up = np.maximum(up, 2.4) + 1.5 * np.exp(-((h - 4.5) / 2.0) ** 2) - .9 * np.exp(-((h - 9.5) / 1.6) ** 2)
    v = X.v[used] + S.N[used] * up[:, None]
    m = np.bincount(np.unique(f).size * [0]) if 0 else None
    # iron the ragged edge of the selection into a clean line
    e, _, side = lowpoly.edges(f)
    b = side[:, 1] < 0
    for _ in range(12):
        s_, k = np.zeros_like(v), np.zeros(len(v))
        for i, j in ((0, 1), (1, 0)):
            np.add.at(s_, e[b][:, i], v[e[b][:, j]])
            np.add.at(k, e[b][:, i], 1)
        on = k > 0
        v[on] += (s_[on] / k[on, None] - v[on]) * .5
    N = S.N[used]
    v, f, uv, c, back = hemmed(v, f, uv, N, c)
    sc = np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1).sum() / np.linalg.norm(uv[:, 0] - uv[:, 1], axis=1).sum()
    p = Piece('scarf', 'scarf', v, f, uv * sc, np.zeros((len(v), 2)), used[back])
    p.C = c
    return p


def tie(at, ears, seed=3):
    """The knot: a tight band over a lump, and pointed ears of cloth. ears: lists of points, with widths."""
    at = np.asarray(at, float)
    items = []
    for pts, wide, thick in ears:
        P = smooth_path(np.asarray(pts, float), 22)
        t = np.linspace(0, 1, 22)
        up = np.array([0, .75, .65])
        w = np.interp(t, np.linspace(0, 1, len(wide)), wide)
        v, f, uv, st = lock(P, np.tile(up, (22, 1)), w, np.interp(t, [0, .25, .8, 1], [thick, thick, thick * .5, thick * .25]), seed, 20)
        n = noise(np.stack([uv_of(v, P), np.repeat(t, 20) * .8, np.full(len(v), seed)], 1).astype(F), 1, seed)
        v += (v - np.repeat(P, 20, 0)) * (.26 * n * (1 - .4 * np.repeat(t, 20)))[:, None]
        items.append((v, f, uv, st))
        seed += 1
    a = np.linspace(-.25 * np.pi, 1.25 * np.pi, 16)
    P = at + np.stack([np.zeros(16), -np.cos(a) * 9.5, np.sin(a) * 10.5], 1)
    N = unit(P - at)
    v, f, uv, st = lock(P, N, 17 + 3 * np.cos(a * 2), 5.5, seed, 18)
    v += np.repeat(N, 18, 0) * (1.1 * np.sin(v[:, 0] * 1.05 + 2 * v[:, 2] * .1))[:, None]
    items.append((v, f, uv, st))
    items = [(v, f, uv + F([400 * i, 0]), st) for i, (v, f, uv, st) in enumerate(items)]       # each its own stretch of cloth
    p = Piece.join('knot', 'scarf', items)
    p.C = p.v.copy()
    return p


def uv_of(v, P):
    """Turn about the path, as a smooth number for noise."""
    q = v - np.repeat(P, len(v) // len(P), 0)
    return np.arctan2(q[:, 0] + q[:, 1], q[:, 2]) * 1.3


def olwen_extras(X):
    """Scarf, knot, the front of the hair and a few curls that got away."""
    S = Scalp(X)
    rng = np.random.default_rng(11)
    out = [lashes(X, 30, 13, 7.6), eyebrows(X, S, 80, 7.5, wide=.62, wild=.2)]
    sc = scarf(X, S)
    k, _ = S.at((0, 8, 95))
    k = k[0] + np.array([0, 3, 14])
    kn = tie(k, [([k + [2, 2, 0], k + [17, 8, 4], k + [34, 6, 1], k + [47, 0, -9]], [12, 22, 23, 4], 7), ([k + [-2, 2, 1], k + [-14, 8, 9], k + [-29, 7, 14], k + [-41, 0, 10]], [12, 21, 21, 4], 7)])
    out += [sc, kn]
    locks, fine = [], []
    # hair combed up and back off the brow into the scarf, parted to one side, in soft waves
    roots = []
    for i in range(34):
        a = (i + .5) / 34 * 2 - 1 + rng.uniform(-.015, .015)
        y = np.interp(abs(a), [0, .35, .62, .82, 1], [24, 18, 0, -26, -52])
        z = np.interp(abs(a), [0, .35, .62, .82, 1], [58, 55, 44, 24, 2])
        roots.append((np.interp(abs(a), [0, .35, .62, .82, 1], [0, 28, 52, 64, 70]) * np.sign(a), y, z, a))
    for x, y, z, a in roots:
        side = np.sign(a - .18)
        bend = rng.uniform(-.25, .25)
        def way(p, t, side=side, a=a, bend=bend):
            back = np.array([side * (.55 - .5 * t) * (1 - abs(a)) + .5 * np.sin(t * 4 + a * 7) * .35, -.75 - .5 * t, 1.0 - 1.1 * abs(a) - .3 * t])
            return back + np.array([bend, 0, 0])
        hi = rng.uniform(4.5, 7.5)
        P_, N_ = S.flow((x, y, z), way, rng.uniform(46, 56) * (1 - .15 * abs(a)), 9, lambda t: -1.4 + hi * np.sin(min(t * 1.25, 1) * np.pi / 2) ** 1.1 - 2.5 * t, 0)
        t = np.linspace(0, 1, 9)
        locks.append(lock(P_, N_, np.interp(t, [0, .2, .5, 1], [1.5, 6.5, 11.5, 12.5]) * rng.uniform(.9, 1.2), np.interp(t, [0, .35, 1], [.5, 2.8, 3.2]), rng.uniform(), 6))
        # fine hairs that break the line of the roots
        for _ in range(3):
            o = np.array([rng.normal(0, 3.0), rng.normal(-.8, 1.0), rng.normal(1.0, 1.4)])
            P_, N_ = S.flow(np.array((x, y, z)) + o, way, rng.uniform(16, 30), 5, lambda t: 3.6 * t, 0)
            fine.append(blade(P_, np.cross(N_, np.gradient(P_, axis=0) / np.linalg.norm(np.gradient(P_, axis=0), axis=1)[:, None]), np.linspace(.55, 0, 5), rng.uniform()))
    # escaped curls at the temples and one on the forehead
    for x, y, z, l, turns, r in ((66, -34, 18, 44, 1.3, 4.5), (67, -42, 10, 52, 1.5, 4), (-65, -30, 22, 40, 1.2, 5), (-67, -40, 10, 56, 1.6, 4.5), (-20, 22, 57, 36, 1.0, 6), (-26, 20, 56, 30, .9, 5), (62, -24, 27, 28, .9, 4)):
        p, nn = S.at((x, y, z))
        p, nn = p[0], nn[0]
        n = 12
        t = np.linspace(0, 1, n)
        d = np.array([.12 * np.sign(x), .25, -1.0])
        e1, e2 = unit(np.cross(d, nn)), nn
        w = 2 * np.pi * turns * t + rng.uniform(0, 6)
        P_ = p + nn * (2.5 + 5 * np.sin(np.pi * np.minimum(t * 1.2, 1)))[:, None] + d * (l * t)[:, None] + (e1 * (np.cos(w) - np.cos(w[0]))[:, None] + e2 * (np.sin(w) - np.sin(w[0]))[:, None] * .6) * (r * sstep(0, .4, t))[:, None]
        locks.append(lock(P_, np.tile(nn, (n, 1)), np.interp(t, [0, .3, .8, 1], [3.5, 5, 3.6, .5]), np.interp(t, [0, .3, 1], [1.2, 1.8, .3]), rng.uniform(), 5))
    out += [Piece.join('hair', 'hair', locks), Piece.join('wisps', 'hair', fine)]
    for p in out:
        if p.skin is None and p.lash is None:
            p.skin = S.near(p.v)
    return out


SCARF = ((196, 138, 44), (236, 222, 190))


def paint_scarf(p, look=SCARF, flat=None):
    c = p.C.astype(F)
    q = c - np.array([0, -55, 20], F)
    R = np.linalg.norm(q, axis=1)
    lon, lat = np.arctan2(q[:, 0], q[:, 2]), np.arcsin(np.clip(q[:, 1] / R, -1, 1))
    a, b = lon * np.cos(lat) * 9.0, lat * 9.0
    if flat is not None:                                           # the knot is unrolled cloth
        a, b = flat.T / 11
    row = np.round(b)
    da, db = a + (row % 2) * .5 - np.round(a + (row % 2) * .5), b - row
    dot = sstep(.25, .17, np.hypot(da, db))
    base = lin(look[0]) * (1 + .10 * fbm(c, .05, 3, .5, 3) + .06 * noise(c, 1.2, 4))[:, None]
    col = base + (lin(look[1]) - base) * (dot * .85)[:, None]
    return col, np.full(len(c), .82, F)


def vance(fine=1, alive=False):
    """Dr Iri Vance, forties: fine-boned, clever, tired and kind. Found asleep for good, or as she was in the photograph."""
    X = Face(-.22, fine)
    X.gaze, X.iris = (0, 0), (.065, .048, .026)
    X.hairs = ((40, 32, 28), (88, 73, 62), .27)
    X.look = dict(tone=(196, 152, 128), flush=.30, nose=.35, freckles=.35, spots=.25, brow=(48, 36, 30), hair=(36, 28, 24), scalp=.95, age=1.0, lip=(160, 98, 88), shade=.7)
    if not alive:
        X.look.update(asleep=1.0, pale=.42, flush=.12, nose=.20, shade=.9, lip=(150, 104, 98))
    # build: a long oval, high cheekbones, a small firm chin
    X.scale((0, -10, -84), (92, 100, 58), (.92, .98, 1.02)).scale((0, -60, -150), (90, 100, 60), (.90, .92, 1.0))
    X.puff((47, 6, -24), (22, 30, 13), 2.0).puff((45, 0, -56), (24, 34, 22), -3.3 if not alive else -1.0).puff((62, -28, 22), (22, 34, 24), -1.4)
    X.move((0, 26, -102), (20, 26, 16), (0, 1.8, -2.2)).scale((0, 26, -100), (26, 28, 16), (.93, 1, 1))
    X.puff((52, -30, -92), (20, 36, 14), 1.0)
    # nose: long and narrow, the least bump, a fine tip
    X.scale((0, 36, -32), (24, 26, 20), (.86, 1.02, 1.0)).move((0, 30, -12), (9, 16, 12), (0, 1.7, 0)).move((0, 44, -31), (12, 16, 12), (0, 1.4, -1.0)).move((0, 24, 3), (12, 20, 16), (0, 1.0, 0))
    # eyes: large, deep under a clear brow
    X.eyes(1.07, out=.2, deep=.7).turn((33, 10, 0), (30, 26, 20), 2.5).puff((34, 18, 20), (26, 24, 9), .7).puff((31, 16, 12), (18, 18, 6), -.8)
    # mouth: wide, thin above, about to say something kind
    X.scale((0, 26, -69), (38, 34, 16), (1.03, 1.0, .88)).puff((0, 34, -76), (15, 16, 6), .5)
    k = 1.0 if not alive else 1.6
    X.move((27, 14, -68), (20, 26, 18), (1.2 * k, -.8 * k, 2.3 * k), 1).move((27, 14, -68), (20, 26, 18), (1.6 * k, -1.0 * k, 3.1 * k), -1)
    # the forties, and a life spent smiling and frowning at things
    X.crease([(15, -30), (21, -41), (25.5, -52), (29, -64)], 2.0, 1.65, 0, (.2, .4), .4, .45)
    X.crease([(29.5, -73), (31.5, -80), (31.5, -91)], 1.8, .70, 0, (.35, .5), .3)
    X.crease([(17, -8.5), (25, -14), (35, -15.5), (45, -10)], 1.4, .90, 0, (.25, .4), .4).crease([(20, -13), (29, -20), (39, -24)], 1.8, .55, 0, (.3, .6), .3)
    for i, (z0, z1, l) in enumerate(((3, 8, 60), (-1, 0, 63), (-5, -9, 60))):
        X.crease([(50, z0), ((50 + l) / 2 + 1, z0 * .6 + z1 * .4), (l, z1)], .9, .74 - .07 * i, 0, (.15, .55), .4)
    for z, w, d in ((36, 27, .30), (45, 33, .40), (54, 26, .28)):
        X.crease([(-w, z - 2), (-w * .5, z + 2), (0, z - .5), (w * .5, z + 1.2), (w, z - 3)], 1.3, d, 1, (.35, .35), .4)
    X.crease([(5.5, 9), (6.5, 16), (6, 24)], 1.1, .60, 1, (.4, .5), .3).crease([(5.5, 10), (6.5, 16), (6, 21)], 1.1, .42, -1, (.4, .5), .3)
    X.crease([(-30, 0, -128), (-16, 8, -131), (0, 12, -132), (16, 8, -131), (30, 0, -128)], 1.7, .9, 1, (.3, .3), .4)
    for s in (1, -1):                                             # the cords of the neck
        X.crease([(9 * s, 0, -128), (14 * s, -6, -146), (17 * s, -10, -160)], 4.0, -.9, s, (.4, .3), .2)
    if alive:
        D = X.expressions()
        X.v += .62 * D['smile'] + .08 * D['mouth_open'] + .15 * D['brow_up']
        return X.rest(.18, .20).seat()
    X.move((30, 18, 22), (34, 30, 18), (0, 0, -.6))
    return X.rest(1, 1, .20).seat()


BUN = (0, -126, 34)


def vance_extras(X, alive=False):
    """Lashes, brows, and dark hair going grey, combed back into a loose bun that is coming undone."""
    S = Scalp(X)
    rng = np.random.default_rng(21)
    out = [lashes(X, 40, 20, 8.6, seed=5, wide=.36, curl=1.0 if alive else .55), eyebrows(X, S, 85, 7.2, wide=.5, wild=.14), cap(X, S, BUN)]
    b, n = S.at(BUN)
    b, n = b[0] + n[0] * 15, n[0]
    locks, fine = [], []
    n_ = 34
    for i in range(n_):
        a = (i + .5) / n_ * 2 - 1 + rng.uniform(-.012, .012)
        k = abs(a)
        root = np.array([np.interp(k, [0, .3, .55, .78, 1], [0, 27, 51, 65, 72]) * np.sign(a), np.interp(k, [0, .3, .55, .78, 1], [24, 19, 1, -27, -56]), np.interp(k, [0, .3, .55, .78, 1], [59, 56, 45, 24, 3])])
        for row in range(2):
            r0 = root + (np.array([0, -20, 14]) if row else 0) + rng.normal(0, 1.2, 3)
            start = S.at(r0)[0][0]
            L = np.linalg.norm(start - b) * 1.13
            wob, ph = rng.uniform(2, 6), rng.uniform(0, 6)
            def way(p, t, a=a, ph=ph, wob=wob):
                d = unit(b - p)
                up = np.array([.35 * np.sign(a) * (1 - t), 0, .9 * (1 - t) ** 2])        # lifted off the brow first, then back
                return d + up * .8 + np.array([0, 0, wob * .02 * np.sin(t * 7 + ph)])
            hi = rng.uniform(5.5, 8.5) if not row else rng.uniform(6.5, 9.5)
            m_ = 9 if row else 11
            P_, N_ = S.flow(r0, way, L, m_, lambda t: -1.0 + hi * np.sin(min(t * 2.2, 1) * np.pi / 2) + 2.0 * np.sin(t * np.pi) + 3 * t ** 3)
            t = np.linspace(0, 1, m_)
            locks.append(lock(P_, N_, np.interp(t, [0, .12, .4, .8, 1], [1.2, 5.5, 11, 10, 7]) * rng.uniform(.75, 1.25), np.interp(t, [0, .3, 1], [.4, 2.2, 2.6]), rng.uniform(), 5))
        for _ in range(3):
            P_, N_ = S.flow(root + rng.normal(0, 1.8, 3) + [0, -.5, .8], way, rng.uniform(20, 44), 6, lambda t: 3.2 * t)
            fine.append(blade(P_, np.cross(N_, unit(np.gradient(P_, axis=0))), np.linspace(.55, 0, 6), rng.uniform()))
    # the bun: fat twists wound about its middle, none of them quite level
    e1 = unit(np.cross(n, [0, 0, 1.0]))
    e2 = np.cross(n, e1)
    for i in range(9):
        t = np.linspace(0, 1, 18)
        R, tilt, a0 = rng.uniform(11, 17) if i < 7 else 6, rng.uniform(-.35, .35), i / 9 * 2 * np.pi + rng.uniform(-.3, .3)
        w = a0 + t * rng.uniform(3.6, 5.4)
        h = (i % 3 - .7) * 6.5 + 4 * np.sin(w + i) * tilt * 2
        P_ = b + (e1 * np.cos(w)[:, None] + e2 * np.sin(w)[:, None] * 1.08) * (R + 2.5 * np.sin(w * 2 + i))[:, None] + n * (h + 3)[:, None]
        N_ = unit(P_ - b - n * 2)
        locks.append(lock(P_, N_, np.interp(t, [0, .15, .8, 1], [5, 12, 11, 3]) * rng.uniform(.85, 1.15), np.interp(t, [0, .2, .85, 1], [2, 5.2, 4.4, 1]), rng.uniform(), 7))
    # ends that have worked loose from it, and strands down the temples, the cheek and the nape
    for i in range(9):
        a0 = rng.uniform(0, 6.28)
        t = np.linspace(0, 1, 8)
        d = e1 * np.cos(a0) + e2 * np.sin(a0)
        P_ = b + d * (15 + 22 * t)[:, None] + n * (6 + 9 * np.sin(t * 2.4))[:, None] + np.array([0, 0, -1.0]) * (26 * t ** 2)[:, None] + rng.normal(0, 3, 3) * t[:, None]
        locks.append(lock(P_, np.tile(n, (8, 1)), np.interp(t, [0, .3, 1], [3.5, 3.5, .4]), np.interp(t, [0, 1], [1.4, .3]), rng.uniform(), 5))
    for (x, y, z), L, sway, w0 in (((58, -14, 36), 118, 9, 5.5), ((63, -26, 26), 96, -7, 3.6), ((-60, -16, 34), 132, -10, 5.0), ((-64, -30, 22), 88, 8, 3.8), ((-27, 19, 57.5), 92, -13, 2.8),
                                   ((66, -52, 4), 74, 5, 3.4), ((-66, -52, 4), 82, -4, 3.4), ((30, -122, -50), 60, 6, 4), ((-22, -126, -52), 66, -6, 4), ((6, -128, -54), 52, 3, 3.4)):
        p, nn = S.at((x, y, z))
        p, nn = p[0], nn[0]
        t = np.linspace(0, 1, 15)
        out_ = np.array([np.sign(x) * .5, .25 if y > -60 else -.3, 0])
        ph = rng.uniform(0, 6)
        wave = rng.uniform(1.4, 2.2)
        for strand in range(3):
            o = rng.normal(0, 1.0, 3) if strand else np.zeros(3)
            l_, ph2, w1 = L * (1 - .16 * strand * rng.uniform(.6, 1.3)), ph + rng.normal(0, .35), w0 * (1, .55, .4)[strand]
            g = t ** 1.1
            P_ = p + o + nn * (1 + 9 * np.sin(np.pi * np.minimum(t * .8, 1)) * (1 - .35 * t))[:, None] + np.array([0, 0, -1.0]) * (l_ * g)[:, None] + out_ * (5 * t)[:, None]
            P_ += np.stack([np.sin(t * 2 * np.pi * wave + ph2) - np.sin(ph2), .7 * (np.cos(t * 2 * np.pi * wave + ph2) - np.cos(ph2)), t * 0], 1) * (abs(sway) * .36 * sstep(0, .5, t))[:, None] + rng.normal(0, 2.4, 3) * t[:, None] ** 1.5
            i = S.near(P_)                                                      # never through the skin
            P_ += S.N[i] * np.maximum(1.6 - ((P_ - X.v[i]) * S.N[i]).sum(1), 0)[:, None]
            locks.append(lock(P_, np.tile(nn, (len(t), 1)), np.interp(t, [0, .2, .7, 1], [1.0, w1, w1 * .6, .2]), np.interp(t, [0, .3, 1], [.3, .9, .15]), rng.uniform(), 4))
        for _ in range(2):
            fine.append(blade(P_ + rng.normal(0, 3.2, 3) * t[:, None] + rng.normal(0, .8, 3), np.cross(nn, unit(np.gradient(P_, axis=0))), np.linspace(.5, 0, len(t)), rng.uniform()))
    out += [Piece.join('hair', 'hair', locks), Piece.join('wisps', 'hair', fine)]
    for p in out:
        if p.skin is None and p.lash is None:
            p.skin = S.near(p.v)
    return out
