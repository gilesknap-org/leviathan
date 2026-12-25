"""The sculpted heads of the cast. Millimetres on the mean face; see face.py for the brushes."""
import numpy as np
import lowpoly
from clay import unit
from face import Face
from flesh import F, fbm, lin, noise, ridged, sstep
from hair import Piece, Scalp, cap, eyebrows, lashes, lock, smooth_path
from tress import DENSE, FEATHER, MEDIUM, card, clear, fall, gather, iron, sweep


def olwen(fine=1):
    """Cook, fifties: broad, apple-cheeked, weather in the skin, a smile that starts on one side."""
    X = Face(-.10, fine)
    X.gaze, X.iris = (0, 0), (.090, .070, .034)
    X.hairs = ((66, 48, 36), (138, 104, 76), .24)
    X.look = dict(tone=(206, 157, 132), flush=.55, nose=.55, veins=.45, freckles=.5, spots=.3, brow=(104, 78, 60), hair=(84, 66, 54), scalp=.95, age=1.0, lip=(176, 118, 104))
    # build
    X.scale((0, -10, -70), (92, 100, 62), (1.13, 1.04, .97)).scale((0, -55, -150), (100, 110, 62), (1.16, 1.12, 1.0))
    X.scale((0, 0, 60), (110, 130, 70), (1.04, 1.0, .95))
    X.puff((41, 14, -34), (29, 34, 24), 3.8).puff((44, 2, -72), (28, 36, 26), 2.6).move((42, 2, -88), (24, 32, 18), (1.6, 0, -1.8))
    X.puff((0, 0, -119), (46, 46, 18), 6.5).move((0, 26, -100), (24, 26, 16), (0, 1.6, 2.2)).scale((0, 26, -99), (26, 28, 16), (1.10, 1, 1))
    # nose: short, broad, round at the tip
    X.scale((0, 38, -33), (25, 24, 19), (1.20, 1.0, 1.05)).move((0, 44, -30), (14, 18, 14), (0, -.8, 2.6)).puff((0, 42, -31), (9, 14, 8), 1.2).move((0, 26, 0), (12, 20, 18), (0, -.8, 0))
    # eyes: outer lids resting low, a kindly tilt
    X.eyes(1.05, out=.6, deep=.5).turn((33, 10, 0), (30, 26, 20), -1.5).move((41, 13, 9), (17, 20, 9), (.2, 1.0, -1.2)).puff((36, 14, 15), (24, 22, 8), .8)
    X.puff((32, 14, -12), (20, 18, 6), 1.0).puff((26, 18, 22), (24, 22, 9), .5)
    # mouth: seated back in the face, lips behind the line from nose to chin, the chin itself a little forward
    X.move((0, 30, -71), (44, 50, 26), (0, -3.6, 0)).move((0, 34, -77), (24, 24, 10), (0, -1.1, .4)).move((0, 26, -99), (30, 30, 17), (0, 1.0, 0))
    X.scale((0, 26, -69), (36, 34, 15), (1.03, 1.0, .88)).move((0, 28, -54), (16, 26, 10), (0, .8, 0))
    # a smile kept to the corners, with the cheek and lower lid going along; more on her left
    for s_, k in ((1, .8), (-1, 1.25)):
        X.move((28, 14, -68), (17, 26, 14), (2.6 * k, -1.8 * k, 3.9 * k), s_).move((40, 10, -48), (24, 28, 24), (1.0 * k, .6 * k, 2.6 * k), s_)
        X.puff((41, 13, -33), (22, 26, 17), 2.2 * k, s_).move((33, 14, -11), (22, 20, 8), (0, .2, 1.7 * k), s_)
    X.move((30, 18, 24), (34, 30, 18), (0, .3, 1.4), -1)
    # age: jowls soften the jaw, the lids grow heavy, fine lines gather
    X.puff((42, 2, -92), (20, 30, 13), 2.0).puff((33, 16, -17), (20, 18, 6), 1.0).move((44, 10, 10), (15, 18, 9), (0, .6, -.8))
    for x_ in (-14, -8, 9, 15):
        X.crease([(x_, -57), (x_ * 1.04, -51)], .8, .28, 1 if x_ > 0 else -1, (.3, .6), .2)
    for s_, k in ((1, .8), (-1, 1.0)):
        X.crease([(16, -30), (23, -41), (29, -52), (34, -64)], 3.0, 1.15 * k, s_, (.25, .5), .30, .35)
    X.crease([(31, -77), (33, -85), (34, -94)], 2.4, .35, 0, (.4, .5), .2)
    X.crease([(17, -8.5), (25, -14.5), (36, -16), (46, -10)], 1.4, .95, 0, (.25, .4), .45)
    X.crease([(21, -15), (30, -21.5), (41, -26)], 2.0, .6, 0, (.3, .6), .3)
    for i, (z0, z1, l) in enumerate(((4, 9, 60), (0, 1, 63), (-4, -8, 61), (-7, -15, 57))):
        X.crease([(51, z0), ((50 + l) / 2 + 1, (z0 * .6 + z1 * .4)), (l, z1)], .95, .82 - .07 * i, 0, (.15, .55), .4)
    for z, w, d in ((37, 30, .36), (46, 36, .42), (55, 28, .30)):
        X.crease([(-w, z - 2), (-w * .5, z + 2), (0, z - .5), (w * .5, z + 1.2), (w + 3, z - 3)], 1.3, d, 1, (.35, .35), .4)
    X.crease([(6, 10), (7, 17), (6.5, 25)], 1.2, .25, 0, (.4, .5), .3)
    X.crease([(-34, 0, -128), (-18, 8, -131), (0, 12, -132), (18, 8, -131), (34, 0, -128)], 1.8, .8, 1, (.3, .3), .4)
    return X.rest(.33, .38).seat()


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
    out.append(gather(olwen_hair(X, rng)))
    for p in out:
        if p.skin is None and p.lash is None:
            p.skin = S.near(p.v)
    return out


CROWN = np.array([(-22, 58), (-10, 71), (10, 88), (30, 99), (50, 106), (70, 108), (90, 109), (110, 107), (125, 102)], float).T      # -y, z over the middle of the skull
FRONT = np.array([(0, 0, 24, 58.5), (.35, 28, 18, 55), (.62, 52, 0, 44), (.82, 64, -26, 24), (1, 70, -52, 2)])


def hairline(a):
    """Places along the front of the hair on the mean face: 0 in the middle, 1 (right) and -1 (left) before the ears."""
    a = np.atleast_1d(np.asarray(a, float))
    k = np.abs(a)
    return np.stack([np.interp(k, FRONT[:, 0], FRONT[:, 1]) * np.sign(a), np.interp(k, FRONT[:, 0], FRONT[:, 2]), np.interp(k, FRONT[:, 0], FRONT[:, 3])], 1)


def olwen_hair(X, rng):
    """Combed back off the brow into the scarf from a side parting, in soft crossing layers, with baby hairs and escaped curls."""
    G, S = Scalp(X, ears=False), Scalp(X)
    part = .20
    cards = []

    def comb(a, spread, wob):
        ph = rng.uniform(0, 6.3, len(a))
        side, k = np.tanh((a - part) * 9), np.minimum(np.abs(a), 1)

        def way(q, t):
            x = side * (1.05 - .75 * t) * (1 - k) ** .7 + spread + wob * np.sin(t * 5 + ph)
            return np.stack([x, -.62 - .5 * t - .3 * k, 1.0 - 1.15 * k - .35 * t + .5 * wob * np.cos(t * 5 + ph)], 1)
        return way
    # (how many, strips, width, lift, how far back the roots go, spread, wave)
    for n, strips, wide, hi, back, spread, wob in ((46, (FEATHER, FEATHER, 'd2'), (13, 18), (1.2, 2.8), (0, 3), .10, .06), (40, DENSE + MEDIUM, (9, 17), (3.0, 6.0), (0, 8), .24, .16), (26, MEDIUM + ('s1',), (8, 15), (5.0, 9.5), (0, 9), .38, .30)):
        a = (np.arange(n) + .5) / n * 2 - 1 + rng.uniform(-.7, .7, n) / n
        d = rng.uniform(*back, n)
        root = hairline(a) + np.stack([0 * a, -d, .75 * d * (1 - np.abs(a))], 1) + rng.normal(0, .9, (n, 3)) + [0, 0, .8]
        h, q = rng.uniform(*hi, n), rng.uniform(1.2, 2.6, n)
        P, N = sweep(G, root, comb(a, rng.normal(0, spread, n), wob), rng.uniform(46, 58, n) * (1 - .12 * np.abs(a)), 6, lambda t: -.4 + h * np.sin(np.minimum(t * q, 1) * np.pi / 2) - 2.5 * t ** 2)
        P, N = iron(P, 1), iron(N, 2)
        for i in range(n):
            w = rng.uniform(*wide)
            cards.append(card(P[i], N[i], w * np.interp(np.linspace(0, 1, 6), [0, .3, 1], [.72, 1, .95]), rng.choice(strips), rng.uniform(.10, .22), rng.uniform() < .5))
    # short new hairs that stand off the line in every direction
    n = 66
    a = np.linspace(-1.02, 1.02, n) + rng.normal(0, .012, n)
    root = hairline(a) + np.stack([0 * a, rng.uniform(-1.5, 2.5, n), rng.uniform(-4.0, .8, n)], 1)
    h = rng.uniform(1.2, 5.5, n)
    P, N = sweep(G, root, comb(a, rng.normal(0, .55, n), .3), rng.uniform(13, 27, n), 4, lambda t: .15 + h * t ** 1.3)
    cards += [card(P[i], N[i], rng.uniform(6, 11), 'b1', .05, rng.uniform() < .5) for i in range(n)]
    # curls that got away at the temples, by the ears and one on the brow
    for c, l, side, wave, turns, w in (((65, -34, 17), 62, (6, 5, 0), 4.0, 1.3, 9), ((67, -46, 8), 74, (3, 2, 0), 3.5, 1.6, 7), ((-65, -32, 19), 58, (-6, 6, 0), 4.5, 1.2, 9), ((-67, -44, 9), 80, (-3, 3, 0), 3.8, 1.5, 7),
                                       ((-24, 21, 56), 48, (-15, 4, 0), 3.5, .8, 7), ((60, -20, 29), 40, (9, 3, 0), 3.0, .9, 6), ((-62, -22, 27), 36, (-8, 4, 0), 3.0, .8, 6)):
        for strip, f in (('s1', 1.0), ('w1', 1.25)):
            P_, N_ = fall(S, c, l * rng.uniform(.85, 1.1), 11, side, wave * f, turns, rng, off=6 * f)
            cards.append(card(P_, N_, w * f * np.interp(np.linspace(0, 1, 11), [0, .3, 1], [.6, 1, .55]), strip, .22, rng.uniform() < .5))
    return cards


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
    X.hairs = ((34, 28, 25), (82, 69, 60), .42)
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


BUN = (6, -128, 4)


def vance_extras(X, alive=False):
    """Lashes, brows, and dark hair going grey: loosely parted, falling over the ears into a low bun that is coming undone."""
    S, G = Scalp(X), Scalp(X, ears=False)
    rng = np.random.default_rng(21)
    out = [lashes(X, 40, 20, 8.6, seed=5, wide=.36, curl=1.0 if alive else .55), eyebrows(X, S, 85, 7.2, wide=.5, wild=.14), cap(X, S, BUN, thick=3.6, rough=.5, groove=lambda C: .96 * np.exp(-((C[:, 0] - parted(C)) / 13) ** 4) * (C[:, 1] > -125) * (C[:, 2] > 40))]
    b, n = S.at(BUN)
    b, n = b[0] + n[0] * 17, n[0]
    out.append(bun_core(b, n))
    out.append(gather(vance_hair(X, S, G, b, n, rng)))
    for p in out:
        if p.skin is None and p.lash is None:
            p.skin = S.near(p.v)
    return out


def parted(q):
    """Where the crooked parting runs, from the brow over the crown: x for places on the mean face."""
    t = np.clip((22 - q[:, 1]) / 140, 0, 1)
    return np.interp(t, [0, .5, 1], [16, 11, 2]) + 1.6 * np.sin(t * 17)


def bun_core(b, n):
    """What the bun is wound on: a soft lump, painted like the cap."""
    e1 = unit(np.cross(n, [0, 0, 1.0]))
    e2 = np.cross(n, e1)
    A, B = np.meshgrid(np.linspace(0, 2 * np.pi, 21), np.linspace(-1.35, 1.35, 9))
    r = 20.5 * np.cos(B) * (1 + .10 * np.sin(A * 3 + B * 4))
    P = b + e1 * (np.cos(A) * r)[..., None] + e2 * (np.sin(A) * r * 1.08)[..., None] + n * (np.sin(B) * 12.5 + 1.5 * np.sin(A * 2))[..., None]
    P[:, -1] = P[:, 0]
    i, j = np.meshgrid(np.arange(8), np.arange(20), indexing='ij')
    i, j = i.reshape(-1), j.reshape(-1)
    k = lambda i, j: i * 21 + j
    f = np.stack([k(i, j), k(i, j + 1), k(i + 1, j + 1), k(i + 1, j)], 1)
    v = P.reshape(-1, 3)
    if np.cross(v[f[70, 1]] - v[f[70, 0]], v[f[70, 2]] - v[f[70, 0]]) @ (v[f[70]].mean(0) - b) < 0:
        f = f[:, ::-1]
    U = np.stack([B.reshape(-1) * 14, A.reshape(-1) * 18], 1).astype(F)
    p = Piece('bun', 'cap', v, f, U[f], np.stack([np.ones(len(v)) * .5, np.full(len(v), .3)], 1))
    p.C = np.stack([B.reshape(-1) * 34, A.reshape(-1) * .3, np.zeros(len(v))], 1).astype(F)
    return p


def vance_hair(X, S, G, b, n, rng):
    cards = []

    def comb(root, spread, wob, sag):
        """From the parting out to the side, down past the temple and the top of the ear, and back to the bun."""
        ph, side = rng.uniform(0, 6.3, len(root)), np.sign(root[:, 0] - parted(root))
        near = np.exp(-np.abs(root[:, 0] - parted(root)) / 34) * sstep(-90, 0, root[:, 1])

        def way(q, t):
            to = b - n * 8 - q
            r = np.linalg.norm(to, axis=1, keepdims=True)
            d = to / r
            e = (1 - t) ** 1.4
            d = d + np.stack([side * (1.5 * near + .25), .30 * near - .15, .95 * near - sag * (1 - near)], 1) * e + np.array([0, -.35, 1.1]) * (near * np.maximum(1 - 5 * t, 0))[:, None]
            k = np.minimum(r[:, 0] / 40, 1)
            d[:, 0] += (spread + wob * np.sin(t * 6 + ph)) * k * .4
            d[:, 2] += (spread * .8 + wob * np.cos(t * 5 + ph)) * k
            return d
        return way

    def reach(root):
        p = S.at(root)[0]
        near = np.exp(-np.abs(root[:, 0] - parted(root)) / 34) * sstep(-90, 0, root[:, 1])
        return np.linalg.norm(p - b, axis=1) * (1.17 + .16 * near)

    def lay(root, strips, wide, hi, spread, wob, sag, m, full=(.86, 1.0), floor=5.4, rise=2.6):
        k = len(root)
        h, w0 = rng.uniform(*hi, k), rng.uniform(.6, 1.4, k)
        P, N = sweep(G, root, comb(root, rng.normal(0, spread, k), wob, sag), reach(root) * rng.uniform(*full, k), m,
                     lambda t: -.6 + h * np.sin(np.minimum(t * rise, 1) * np.pi / 2) + 2.2 * w0 * np.sin(t * np.pi * 2.2 + w0 * 5) * t * (1 - t) * 3 - .25 * h * t ** 3)
        t = np.linspace(0, 1, m)
        q = S.at(root)[0]                                          # air under it, more over the crown and behind the temples, in soft lumps
        air = (7.5 + 2.2 * np.sin(q[:, 0] * .07 + 1) + 1.6 * np.sin(q[:, 1] * .09))[:, None] * np.sin(np.pi * np.clip(t, 0, 1) ** .8) ** .8 * sstep(0, .22, t)
        for s in (1, -1):                                          # tucked behind the ears
            air = air * sstep(16, 58, np.linalg.norm(P - S.at((76 * s, -84, 2))[0], axis=-1))
        above = floor * np.interp(t, [0, .18], [.05, 1]) + .22 * h[:, None] * sstep(0, .2, t) + air
        P, N = clear(S, iron(clear(S, iron(P, 3), above), 4), above - 1.2 * sstep(0, .2, t), 1), iron(N, 4)
        P[:, 1:] = iron(P, 2)[:, 1:]
        for i in range(k):
            cards.append(card(P[i], N[i], rng.uniform(*wide) * np.interp(t, [0, .2, .7, 1], [.7, 1, 1, .7]), rng.choice(strips), rng.uniform(.10, .24), rng.uniform() < .5))

    def rows(k, back):
        a = (np.arange(k) + .5) / k * 2 - 1 + rng.uniform(-.6, .6, k) / k
        d = rng.uniform(*back, k)
        up = 1 - np.abs(a) ** 1.5
        return hairline(a) + np.stack([-.18 * d * a, -d * (.55 + .45 * up), .62 * d * up - .012 * d * d * up], 1)
    def parting(k, off, to=-118):
        """Roots down both sides of a crooked parting, from the brow over the crown."""
        t = (np.arange(k) + .5) / k + rng.uniform(-.4, .4, k) / k
        y = np.interp(t, [0, 1], [25, to])
        p = np.stack([0 * y, y, np.interp(-y, *CROWN)], 1)
        p[:, 0] = parted(p)
        p[:, 0] += np.where(np.arange(k) % 2, 1, -1) * rng.uniform(*off, k)
        return p
    slow, quick = 1.7, 3.2
    lay(rows(30, (3, 9)), DENSE, (15, 21), (3.6, 6.5), .24, .16, .10, 11, rise=slow)
    lay(rows(40, (-2.5, 3)), (FEATHER,), (13, 20), (3.4, 7.0), .30, .18, .12, 11, rise=slow)
    lay(rows(18, (14, 46)), DENSE, (18, 25), (7, 9.5), .14, .08, .05, 8)
    lay(parting(46, (0, 3)), DENSE, (17, 24), (8, 11.5), .10, .06, .05, 8, rise=quick)
    lay(parting(26, (0, 1.5), -40), ('d1', 'd2'), (15, 20), (6, 9), .10, .06, .05, 9, rise=quick)          # close over the scalp at the brow
    lay(parting(28, (2, 26)), DENSE + MEDIUM, (14, 22), (11, 15), .22, .14, .05, 8)
    lay(rows(24, (0, 34)), DENSE + MEDIUM, (11, 19), (9, 15), .30, .40, .30, 10, rise=2.0)
    lay(parting(22, (2, 40)), MEDIUM + ('s1',), (11, 18), (12, 20), .50, .60, .20, 10, (.7, 1.02))
    lay(rows(16, (0, 60)), MEDIUM + ('s1', 'w1'), (10, 17), (11, 20), .50, .65, .34, 10, (.7, 1.02))
    lay(parting(14, (2, 45)), ('w1', 's1', 'w1'), (12, 20), (17, 27), .7, .8, .25, 11, (.6, 1.0))              # flyaways
    # under the ears and up from the nape
    a = np.linspace(-1, 1, 22) + rng.normal(0, .02, 22)
    nape = np.stack([np.sin(a * 1.25) * 66, -92 - 32 * np.cos(a * 1.5), -41 - 25 * np.cos(a * 1.4) + rng.uniform(-4, 5, 22)], 1)
    for strips, hi, up in ((DENSE, (3, 5), 9), ((FEATHER,), (3, 6), 1), (MEDIUM, (5, 9), -2)):
        h = rng.uniform(*hi, 22)
        P, N = sweep(G, nape + np.array([0, 0, up]) + rng.normal(0, 1.8, (22, 3)), lambda q, t: (b - n * 6 - q) / 60 + np.stack([.25 * np.sign(nape[:, 0]) * (1 - t), 0 * a, -.35 * (1 - t) + 0 * a], 1), np.linalg.norm(S.at(nape)[0] - b, axis=1) * 1.05, 6, lambda t: -.3 + h * sstep(0, .5, t))
        cards.extend(card(P[i], N[i], rng.uniform(13, 20), rng.choice(strips), .10, rng.uniform() < .5) for i in range(22))
    # baby hairs along the brow and the nape
    k = 46
    a = np.linspace(-1.02, 1.02, k) + rng.normal(0, .012, k)
    root = hairline(a) + np.stack([0 * a, rng.uniform(-1, 2.0, k), rng.uniform(-3.0, .8, k)], 1)
    h, sp = rng.uniform(1.0, 4, k), rng.normal(0, .5, k)
    side, dip = np.sign(a - .19), rng.uniform(-.25, 1.0, k)
    P, N = sweep(G, root, lambda q, t: np.stack([side * .9 + sp, -.15 + 0 * a, dip - .9 * np.abs(a) - .8 * t], 1), rng.uniform(14, 30, k), 5, lambda t: .15 + h * t ** 1.2)
    cards.extend(card(P[i], N[i], rng.uniform(6, 11), 'b1', .05, rng.uniform() < .5) for i in range(k))
    k = 14
    a = np.linspace(-1, 1, k) + rng.normal(0, .02, k)
    root = np.stack([np.sin(a * 1.25) * 60, -92 - 32 * np.cos(a * 1.5), -48 - 24 * np.cos(a * 1.4)], 1)
    h, sp = rng.uniform(1, 5, k), rng.normal(0, .6, k)
    P, N = sweep(G, root, lambda q, t: np.stack([sp, 0 * a, .5 - 1.6 * t + 0 * a], 1), rng.uniform(16, 30, k), 5, lambda t: .2 + h * t)
    cards.extend(card(P[i], N[i], rng.uniform(8, 13), 'b1', .05, rng.uniform() < .5) for i in range(k))
    # the bun: soft turns about its middle, none of them level
    e1 = unit(np.cross(n, [0, 0, 1.0]))
    e2 = np.cross(n, e1)
    for i in range(32):
        t = np.linspace(0, 1, 8)
        w = rng.uniform(0, 6.3) + t * rng.uniform(2.2, 3.6) * (1 if i % 5 else -1)
        lat, tilt = rng.uniform(-.9, 1.15), rng.uniform(-.5, .5)
        la = lat + tilt * np.sin(w + i)
        R = rng.uniform(1.06, 1.30) if i % 4 else rng.uniform(1.3, 1.62)            # some turns have worked loose
        o = e1 * (np.cos(w) * np.cos(la))[:, None] * 19.5 + e2 * (np.sin(w) * np.cos(la))[:, None] * 21 + n * (np.sin(la) * 14)[:, None]
        cards.append(card(b + o * R, unit(o), rng.uniform(13, 21) * np.interp(t, [0, .2, .8, 1], [.6, 1, 1, .5]), rng.choice(DENSE if i % 3 else MEDIUM), .20, rng.uniform() < .5))
    for i in range(12):                                             # ends that have worked loose from it
        a0 = rng.uniform(0, 6.28)
        t = np.linspace(0, 1, 8)
        d = e1 * np.cos(a0) + e2 * np.sin(a0)
        P_ = b + d * (14 + rng.uniform(16, 34) * t)[:, None] + n * (6 + rng.uniform(4, 12) * np.sin(t * 2.4))[:, None] + np.array([0, 0, -1.0]) * (rng.uniform(16, 44) * t ** 2)[:, None] + rng.normal(0, 4, 3) * t[:, None]
        cards.append(card(P_, unit(np.cross(np.gradient(P_, axis=0), np.cross(n, d))) * (1 if rng.uniform() < .5 else -1), rng.uniform(8, 14), rng.choice(('s1', 'm2', 's1')), .2))
    # locks that have fallen out over five months of sleep: temples, cheeks, brow and nape
    for c, l, side, wave, turns, w, off, strips in (((58, -14, 35), 118, (13, 1, 0), 5, 1.2, 14, 9, 'm2 s1 w1'), ((66, -36, 18), 92, (6, 0, 0), 4, 1.4, 10, 7, 's1 w1'), ((-56, -8, 38), 134, (-15, 2, 0), 5.5, 1.1, 15, 10, 'm2 s1 w1'), ((-65, -32, 20), 90, (-6, 0, 0), 4, 1.4, 10, 7, 's1 w1'),
                                                    ((-34, 15, 54), 96, (-24, 0, 0), 4.5, .9, 8, 8, 's1 w1'), ((-67, -46, 8), 96, (-4, 0, 0), 4, 1.2, 11, 7, 'm2 w1'), ((34, -116, -52), 62, (5, -7, 0), 4, .9, 10, 6, 'm2 s1'), ((-28, -120, -54), 74, (-4, -8, 0), 4, 1.0, 10, 6, 'm2 s1')):
        for strip in strips.split():
            f = dict(m2=.8, s1=1.1, w1=1.4)[strip]
            P_, N_ = fall(S, np.asarray(c) + rng.normal(0, 2.0, 3), l * rng.uniform(.8, 1.08), 13, np.asarray(side) * rng.uniform(.7, 1.3), wave * f, turns * rng.uniform(.85, 1.15), rng, off=off * f)
            cards.append(card(P_, N_, w * np.interp(np.linspace(0, 1, 13), [0, .25, .7, 1], [.6, 1, .8, .4]), strip, .25, rng.uniform() < .5))
    return cards
