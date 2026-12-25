"""Plain, decent heads for Dobbs, Kit, Lamb and Anselm, made with the tools of heads.py: they stand in until better ones come,
so hair, beard, glasses and hat are meshes of their own. Millimetres on the mean face; +x is the person's right."""
import numpy as np
import flesh
import gear
from clay import unit
from face import Face
from flesh import F, blob, noise, sstep
from hair import Piece, Scalp, cap, eyebrows, lashes
from heads import hairline, hemmed
from tress import DENSE, FEATHER, MEDIUM, card, clear, gather, iron, sweep


def lines(X, deep, bags=1.0):
    """The creases everybody gets with the years, in one go."""
    k = deep
    X.crease([(16, -30), (22, -41), (27.5, -52), (31.5, -64)], 2.6, 1.5 * k, 0, (.25, .45), .35, .4)
    X.crease([(17, -8.5), (25, -14.5), (36, -16), (46, -10)], 1.4, .95 * bags, 0, (.25, .4), .45)
    X.crease([(21, -15), (30, -21.5), (41, -26)], 2.0, .6 * bags, 0, (.3, .6), .3)
    for i, (z0, z1, l) in enumerate(((4, 9, 60), (0, 1, 63), (-4, -8, 61))):
        X.crease([(51, z0), ((50 + l) / 2 + 1, z0 * .6 + z1 * .4), (l, z1)], .95, .8 * k, 0, (.15, .55), .4)
    for z, w, d in ((37, 30, .42), (46, 36, .5), (55, 28, .36)):
        X.crease([(-w, z - 2), (-w * .5, z + 2), (0, z - .5), (w * .5, z + 1.2), (w, z - 3)], 1.3, d * k, 1, (.35, .35), .4)
    X.crease([(5.5, 9), (6.5, 16), (6, 24)], 1.1, .5 * k, 0, (.4, .5), .3)
    return X


def dobbs(fine=1):
    """Seventies: long, lean and courteous; grey crop, grey moustache, heavy kind lids."""
    X = Face(.95, fine)
    X.gaze, X.iris = (0, 0), (.052, .036, .022)
    X.hairs = ((92, 88, 84), (186, 181, 174), .35)
    X.look = dict(gloss=-1.3, tone=(104, 76, 62), blood=(104, 48, 40), lip=(108, 64, 57), brow=(150, 146, 140), browfull=.6, hair=(104, 99, 94), scalp=.85, flush=.25, nose=.25, spots=.5, age=1.0, shade=.55, liner=.4, stubble=.12)
    X.scale((0, -10, -70), (92, 100, 62), (.94, .98, 1.05)).puff((47, 6, -24), (22, 30, 13), 1.6).puff((45, 0, -58), (24, 34, 22), -2.6)
    X.scale((0, 38, -33), (25, 24, 19), (1.26, .98, 1.04)).move((0, 42, -14), (12, 18, 16), (0, -1.0, 0))
    X.scale((0, 26, -70), (38, 34, 18), (1.04, 1.02, 1.12)).eyes(1.03, out=.4, deep=.6).turn((33, 10, 0), (30, 26, 20), -2.5)
    X.move((41, 13, 9), (17, 20, 9), (0, .8, -1.6)).scale((80, -80, -22), (24, 40, 44), (1.03, 1.05, 1.12))
    X.move((28, 14, -68), (18, 26, 14), (1.2, -.8, 2.0)).puff((42, 2, -92), (20, 30, 13), 1.4)
    return lines(X, 1.15, 1.2).rest(.30, .30).seat()


def kit(fine=1):
    """Twenty: long oval face, wide eyes, ears that stand out, nothing worn yet."""
    X = Face(.38, fine)
    X.gaze, X.iris = (0, 0), (.070, .045, .024)
    X.hairs = ((34, 25, 20), (92, 64, 42), .0)
    X.look = dict(tone=(190, 138, 106), flush=.45, nose=.35, freckles=.55, brow=(44, 32, 25), browfull=.95, hair=(40, 30, 24), scalp=.95, age=.15, shade=.35, lip=(170, 98, 88), pores=.7)
    X.scale((0, -10, -70), (92, 100, 62), (.93, .99, 1.05)).scale((0, -55, -150), (100, 110, 62), (.88, .92, 1.0))
    X.eyes(1.11, out=.8, deep=-.2).puff((33, 16, 14), (24, 22, 8), .5)
    X.scale((0, 38, -33), (25, 24, 19), (.98, 1.0, 1.02)).move((0, 32, -14), (9, 16, 10), (0, 1.0, 0)).move((0, 44, -31), (12, 16, 12), (0, .6, 1.2))
    X.move((80, -82, -22), (22, 36, 42), (5.0, 3.0, 0)).move((0, 26, -102), (20, 26, 16), (0, .8, -1.0)).puff((44, 2, -66), (24, 34, 24), -.8)
    X.move((28, 14, -68), (18, 26, 14), (1.6, -1.0, 1.6), 1).move((28, 14, -68), (18, 26, 14), (2.0, -1.2, 3.2), -1).move((30, 18, 24), (34, 30, 18), (0, .3, 1.6))
    return X.rest(.06, .06).seat()


def lamb(fine=1):
    """Forties, neat and anxious: a narrow nose, thin lips held shut, brows that ask permission."""
    X = Face(.80, fine)
    X.gaze, X.iris = (0, 0), (.075, .105, .125)
    X.hairs = ((78, 58, 42), (150, 118, 86), .16)
    X.look = dict(tone=(216, 168, 146), flush=.45, nose=.6, brow=(104, 78, 58), browfull=.8, browwide=.85, hair=(104, 80, 60), scalp=.7, age=.7, shade=.5, lip=(178, 112, 100), stubble=.10, veins=.2)
    X.scale((0, -10, -70), (92, 100, 62), (.95, .98, .96)).scale((0, 0, 60), (110, 130, 70), (1.02, 1.0, 1.03)).puff((44, 2, -66), (26, 34, 24), 1.4).puff((40, 4, -90), (22, 30, 14), 1.6)
    X.scale((0, 36, -32), (24, 26, 20), (.82, 1.05, 1.0)).move((0, 44, -31), (12, 16, 12), (0, 1.8, -.6)).move((0, 26, -100), (24, 26, 16), (0, -1.8, 1.0)).scale((0, 26, -99), (26, 28, 16), (.92, 1, 1))
    X.scale((0, 26, -69), (36, 34, 15), (.90, .98, .80)).puff((0, 0, -119), (40, 44, 16), 3.0).eyes(1.0, out=-.2, deep=.3)
    X.move((14, 24, 22), (18, 26, 16), (-.8, .6, 2.6)).move((44, 14, 20), (18, 24, 14), (0, 0, -1.8))
    X.puff((36, 14, -14), (20, 18, 7), .9)
    return lines(X, 1.05, 1.25).rest(.22, .22).seat()


def anselm(fine=1):
    """Thirties and enormous: heavy brow, broad broken nose, the gentlest eyes of the five, and a beard."""
    X = Face(1.25, fine)
    X.gaze, X.iris = (0, 0), (.060, .085, .060)
    X.hairs = ((74, 40, 24), (164, 98, 56), .03)
    X.look = dict(tone=(212, 160, 134), flush=.65, nose=.7, veins=.25, freckles=.3, brow=(92, 54, 34), browfull=1.0, browwide=1.2, hair=(92, 54, 34), scalp=.95, age=.6, shade=.4, lip=(172, 104, 92))
    X.scale((0, -10, -70), (96, 104, 66), (1.08, 1.03, 1.0)).scale((0, -55, -150), (100, 110, 62), (1.14, 1.10, 1.0))
    X.scale((0, 38, -33), (25, 24, 19), (1.22, 1.0, 1.04)).move((0, 30, -12), (9, 14, 10), (0, 1.4, 0)).move((0, 40, -26), (30, 20, 16), (0, 0, 0))
    X.eyes(1.02, out=.6, deep=.6).turn((33, 10, 0), (30, 26, 20), -2.5).puff((30, 22, 18), (26, 22, 9), .9).move((14, 24, 20), (18, 26, 14), (0, .6, 1.8))
    X.puff((41, 12, -34), (24, 28, 18), 2.0).move((28, 14, -68), (18, 26, 14), (1.6, -1.0, 2.0))
    return lines(X, .45, .8).rest(.20, .20).seat()


# -- what grows and what is put on ------------------------------------------------------------------

def spread(X, S, n, mask, rng):
    """n places evenly over the skin where mask(C) > 0, as points of the mean face."""
    ok = S.ok[mask(X.C[S.ok]) > 0]
    q = X.C[ok]
    if len(q) > 6000:
        q = q[rng.choice(len(q), 6000, False)]
    d = np.full(len(q), 1e9)
    out = [int(rng.integers(len(q)))]
    for _ in range(n - 1):
        d = np.minimum(d, ((q - q[out[-1]]) ** 2).sum(1))
        out.append(int(d.argmax()))
    return q[np.array(out)]


def grow(X, S, root, way, long, m, hi, strips, wide, rng, least=1.0, droop=0.0, arch=(.08, .2)):
    """Cards from these roots along way(q, t), rising to `hi` mm over the skin."""
    n = len(root)
    h = rng.uniform(*hi, n)
    P, N = sweep(S, root, way, long, m, lambda t: -.5 + h * np.sin(np.minimum(t * 1.5, 1) * np.pi / 2) - droop * t ** 2)
    t = np.linspace(0, 1, m)
    P, N = clear(S, iron(P, 2), least * np.interp(t, [0, .25], [0, 1]), 2), iron(N, 2)
    return [card(P[i], N[i], rng.uniform(*wide) * np.interp(t, [0, .3, 1], [.75, 1, .8]), rng.choice(strips), rng.uniform(*arch), rng.uniform() < .5) for i in range(n)]


over = lambda C: C[:, 2] - np.interp(C[:, 1], *flesh.LINE.T)           # height over the hairline


def finish(S, out):
    for p in out:
        if p.skin is None and p.lash is None:
            p.skin = S.near(p.v)
    return out


def face_hair(X, S, **k):
    return [lashes(X, 26, 11, k.get('lash', 6.6)), eyebrows(X, S, k.get('n', 80), k.get('long', 7.5), wide=k.get('wide', .6), wild=k.get('wild', .2))]


def moustache(X, S, rng, n, long, wide, hi, strips, sag=.6, mid=1.0):
    """Rooted between nose and lip, combed out and down."""
    x = np.linspace(-1, 1, n) + rng.normal(0, .02, n)
    root = np.array([X.place(a * 25, -52.5 - 6.0 * abs(a) - r * 5) for a, r in zip(x, rng.uniform(0, 1, n))])
    side = np.tanh(x * 5)
    way = lambda q, t: np.stack([side * (.55 + .5 * np.abs(x)) + rng.normal(0, .06, n), .1 + 0 * x, -1.0 * sag - .5 * t + .35 * np.abs(x)], 1)
    return grow(X, S, root, way, rng.uniform(*long, n) * np.interp(np.abs(x), [0, .8], [mid, 1]), 5, hi, strips, wide, rng, .8)


def dobbs_extras(X):
    S, G = Scalp(X), Scalp(X, ears=False)
    rng = np.random.default_rng(31)
    bare = lambda C: over(C) - 11 * blob(C, (40, 8, 52), (24, 34, 26)) - 3        # gone back at the temples
    crop = cap(X, S, (0, -80, 105), thick=3.2, rough=.5, edge=bare)
    root = spread(X, G, 150, lambda C: sstep(-1, 0, bare(C)) * sstep(12, 8, bare(C)), rng)
    fuzz = grow(X, G, root, lambda q, t: np.stack([.2 * np.sign(q[:, 0]) + rng.normal(0, .4, len(q)), -.6 + rng.normal(0, .3, len(q)), .3 + rng.normal(0, .4, len(q))], 1), rng.uniform(9, 15, len(root)), 3, (1.5, 3.6), ('b1',), (8, 13), rng, .6)
    lip = moustache(X, S, rng, 34, (13, 19), (7, 11), (2.2, 3.6), MEDIUM + (FEATHER,)) + moustache(X, S, rng, 22, (12, 18), (6, 10), (3.4, 4.8), ('s1', 'm1'))
    return finish(S, face_hair(X, S, n=70, long=8.5, wild=.35, lash=5.0) + [crop, gather(fuzz), gather(lip, 'beard')])


def kit_extras(X):
    S, G = Scalp(X), Scalp(X, ears=False)
    rng = np.random.default_rng(32)
    whorl = np.array([14, -86, 104.])
    cards = []
    for n, lo, hi, long, strips, wide, wild in ((70, 1, (3, 6), (38, 52), DENSE, (17, 24), .22), (60, 4, (6, 11), (40, 58), DENSE + MEDIUM, (14, 21), .38), (44, 8, (10, 17), (38, 60), MEDIUM + ('s1',), (12, 19), .65)):
        root = spread(X, G, n, lambda C: sstep(lo - 1, lo, over(C)) * (C[:, 1] > -150), rng)
        w0, ph = rng.normal(0, wild, (n, 3)), rng.uniform(0, 6.3, n)

        def way(q, t, root=root, w0=w0, ph=ph):
            d = unit(root - whorl) * [1, 1.0, .9] + [0, .25, 0]
            d = d + np.array([-.35, 0, 0]) * sstep(-40, 10, root[:, 1])[:, None]          # the fringe goes over to the left
            return d + w0 + .35 * np.stack([np.sin(t * 5 + ph), 0 * ph, np.cos(t * 4 + ph)], 1) * wild
        cards += grow(X, G, root, way, rng.uniform(*long, n), 6, hi, strips, wide, rng, 2.4, droop=1.5)
    a = np.linspace(-1, 1, 34)
    root = hairline(a) + rng.normal(0, 1.2, (34, 3))
    cards += grow(X, G, root, lambda q, t: np.stack([.6 * np.sign(a) + rng.normal(0, .3, 34) - .3, .3 + 0 * a, -.5 - .6 * t + 0 * a], 1), rng.uniform(16, 30, 34), 5, (2, 6), ('b1', 's1'), (8, 13), rng, 1.0)
    mop = cap(X, S, whorl, thick=4.5, rough=.8)
    return finish(S, face_hair(X, S, n=95, long=8.0, wide=.6, lash=8.0) + [mop, gather(cards), glasses(X)])


def lamb_extras(X):
    S, G = Scalp(X), Scalp(X, ears=False)
    rng = np.random.default_rng(33)
    back = lambda C: over(C) - 14 * blob(C, (38, 10, 54), (24, 34, 26)) - 1.5
    part = lambda q: 26 - .06 * np.maximum(20 - q[:, 1], 0)            # a ruled line, on his right
    cards = []
    for n, lo, hi, long, strips, wide, wild in ((96, 1, (3.4, 4.8), (46, 62), DENSE, (17, 23), .05), (70, 1.5, (4.8, 6.6), (46, 64), DENSE + MEDIUM, (15, 21), .09), (30, 4, (6.4, 8.6), (40, 60), MEDIUM, (11, 17), .16)):
        root = spread(X, G, n, lambda C: sstep(lo - 1, lo, back(C)) * (C[:, 1] > -150), rng)
        side = np.where(root[:, 0] > part(root), 1.0, -1.0)
        top = sstep(48, 78, root[:, 2])
        w0 = rng.normal(0, wild, (n, 3))

        def way(q, t, side=side, top=top, w0=w0):
            return np.stack([side * (.25 + .9 * top), -.75 + .25 * top, -.55 * (1 - top) - .3 * t], 1) + w0
        cards += grow(X, G, root, way, rng.uniform(*long, n) * (1 - .55 * sstep(-5, 22, root[:, 1])) * (1 - .6 * sstep(-10, -50, root[:, 2])), 6, hi, strips, wide, rng, 2.8, droop=.8)
    root = spread(X, G, 50, lambda C: sstep(-2, -1, back(C)) * sstep(4, 3, back(C)), rng)
    cards += grow(X, G, root, lambda q, t: np.stack([.5 * np.sign(q[:, 0]), -.7 + 0 * q[:, 0], .1 + 0 * q[:, 0]], 1) + .2 * rng.normal(0, 1, (50, 3)), rng.uniform(12, 20, 50), 4, (1, 2.4), ('b1',), (7, 11), rng, .5)
    mass = cap(X, S, (-40, -110, 60), thick=1.4, rough=.25, edge=back)
    return finish(S, face_hair(X, S, n=75, long=7.0, wide=.5, wild=.12, lash=5.5) + [mass, gather(cards)])


def anselm_extras(X):
    S, G = Scalp(X), Scalp(X, ears=False)
    rng = np.random.default_rng(34)
    hem = hat_line
    cards = []
    root = spread(X, G, 60, lambda C: sstep(0, 1, over(C)) * sstep(9, 6, hem(C)) * (C[:, 1] < 6) * (C[:, 1] > -150), rng)
    cards += grow(X, G, root, lambda q, t: np.stack([.15 * np.sign(q[:, 0]) + rng.normal(0, .2, len(q)), -.45 + rng.normal(0, .2, len(q)), -1.0 + 0 * q[:, 0]], 1), rng.uniform(26, 40, len(root)), 5, (3, 6), DENSE + MEDIUM, (13, 19), rng, 1.4)
    chin = lambda C: (flesh.beard_zone(C) - .30) * 22 + 1.2 * noise(C.astype(F), .12, 5) - 26 * blob(C, (0, 30, -71), (34, 34, 13)) - 14 * sstep(-104, -124, C[:, 2] + .25 * (C[:, 1] - 20))
    mass = cap(X, S, (0, 20, -190), thick=7.0, rough=1.0, edge=chin)
    mass.name = 'beardmass'
    beard = []
    for n, lo, hi, long, strips, wide, wild in ((70, 1, (3, 6), (26, 38), (FEATHER, 'd2'), (14, 20), .15), (60, 5, (7, 11), (30, 46), DENSE + MEDIUM, (13, 19), .22), (34, 7, (10, 14), (30, 48), MEDIUM + ('s1',), (10, 16), .35)):
        root = spread(X, S, n, lambda C: sstep(lo - 1, lo, chin(C)) * (C[:, 1] > -48) * (C[:, 2] > -116), rng)
        w0 = rng.normal(0, wild, (n, 3))
        beard += grow(X, S, root, lambda q, t, root=root, w0=w0: np.stack([-.10 * np.tanh(root[:, 0] / 20), .10 + .35 * sstep(-60, 20, root[:, 1]), -1.0 + 0 * w0[:, 0]], 1) + w0, rng.uniform(*long, n) * (.42 + .58 * sstep(-40, 12, root[:, 1])), 5, hi, strips, wide, rng, 2.0)
    beard += moustache(X, S, rng, 44, (20, 30), (8, 13), (3, 5), MEDIUM + (FEATHER,), .45, .5) + moustache(X, S, rng, 26, (20, 32), (7, 11), (4.5, 6.5), ('s1', 'm1'), .45, .5)
    return finish(S, face_hair(X, S, n=105, long=9.5, wide=.65, wild=.28) + [mass, gather(cards), gather(beard, 'beard'), hat(X, S)])


def hat_line(C):
    """Height over the hem of the knitted hat."""
    x, y, z = C.T
    return z - np.interp(y, [-150, -118, -98, -76, -52, -26, 0, 18, 40], [-46, -36, 10, 17, 21, 29, 37, 41, 43])


def hat(X, S):
    """A miner's knitted hat: a turned-up cuff, and slack at the crown."""
    import lowpoly
    C = X.C
    h = hat_line(C) + .8 * np.sin(C[:, 0] * .06)
    keep = (h[X.f].min(1) > 0) & ~X.inside[X.f].any(1)
    f, uv = X.f[keep], X.uv[keep]
    used, inv = np.unique(f, return_inverse=True)
    f = inv.reshape(-1, 4)
    c, h = C[used], h[used]
    cuff = sstep(-1, 3, h) * sstep(31, 27, h)
    up = 7.0 + 4.5 * cuff + 1.6 * noise(c.astype(F), .045, 5) + 1.2 * noise(c.astype(F), .12, 6) * (1 - cuff)
    v = X.v[used] + S.N[used] * up[:, None] + np.array([3, -7, 15]) * sstep(60, 118, c[:, 2])[:, None]
    e, _, side = lowpoly.edges(f)
    b = side[:, 1] < 0
    for _ in range(14):                                            # a straight hem
        s_, k = np.zeros_like(v), np.zeros(len(v))
        for i, j in ((0, 1), (1, 0)):
            np.add.at(s_, e[b][:, i], v[e[b][:, j]])
            np.add.at(k, e[b][:, i], 1)
        on = k > 0
        v[on] += (s_[on] / k[on, None] - v[on]) * .5
    v, f, uv, c, back = hemmed(v, f, uv, S.N[used], c, 5.0)
    sc = np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1).sum() / np.linalg.norm(uv[:, 0] - uv[:, 1], axis=1).sum()
    p = Piece('hat', 'hat', v, f, uv * sc, np.zeros((len(v), 2)), used[back])
    p.C = c
    return p


def paint_hat(q):
    """Knitted round and round: the stitches follow the head, not the sheet. Rust, with a cream cuff and two ochre rounds."""
    from flesh import fbm, lin
    c = q.C.astype(F)
    h, row, s = _round(c)
    up = hat_line(c)
    col = np.tile(lin((150, 62, 40)), (len(c), 1))
    col = np.where((up < 29)[:, None], lin((214, 198, 164)), col)
    for a in (38, 46):
        col = np.where(((up > a) & (up < a + 4.5))[:, None], lin((198, 142, 58)), col)
    col = col * (.48 + .52 * h)[:, None] * (1 + .12 * fbm(c, .06, 3, .5, 3))[:, None]
    return np.clip(col, .003, .85).astype(F), np.full(len(c), .95, F), 0.0


def _round(c, size=4.6):
    from paint import stitches
    p = c - np.array([0, -58, 0], F)
    a = np.arctan2(p[:, 0], p[:, 1])
    u = np.stack([a / (2 * np.pi) * 120 * size, hat_line(c)], 1)
    h, row, col = stitches((u * .001).astype(F), size * .001)
    return h, row, col


def knit_hat(q):
    c = q.C.astype(F)
    a = np.arctan2(c[:, 0], c[:, 1] + 58)
    rib = np.sin(a * 60).clip(-.6, .6) * (hat_line(c) < 29) * F(.0010)
    return (_round(c)[0] * F(.0011) + rib).astype(F)


def tube(P, r, sides=6, closed=False):
    """A wire along P in mm: v, f, uv, st."""
    P = np.asarray(P, float)
    n = len(P)
    T = unit(np.roll(P, -1, 0) - np.roll(P, 1, 0)) if closed else unit(np.gradient(P, axis=0))
    ref = np.array([0, 1.0, 0]) if abs(T[:, 1]).mean() < .7 else np.array([0, 0, 1.0])
    A = unit(np.cross(T, ref))
    B = np.cross(T, A)
    a = np.arange(sides) / sides * 2 * np.pi
    r = np.broadcast_to(np.asarray(r, float), n)[:, None, None]
    v = (P[:, None] + r * (np.cos(a)[None, :, None] * A[:, None] + np.sin(a)[None, :, None] * B[:, None])).reshape(-1, 3)
    m = n if closed else n - 1
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.vstack([P, P[:1]]), axis=0), axis=1))]
    f, uv = [], []
    w = 2 * np.pi * float(r.mean()) / sides
    for i in range(m):
        j = (i + 1) % n
        for k in range(sides):
            k2 = (k + 1) % sides
            f.append((i * sides + k, i * sides + k2, j * sides + k2, j * sides + k))
            uv.append(((k * w, L[i]), ((k + 1) * w, L[i]), ((k + 1) * w, L[i + 1]), (k * w, L[i + 1])))
    f, uv = np.array(f), np.array(uv, F)
    q = v[f[0]]
    if np.cross(q[1] - q[0], q[2] - q[0]) @ (q.mean(0) - P[0]) < 0:
        f, uv = f[:, ::-1], uv[:, ::-1]
    return v, f, uv, np.zeros((len(v), 2))


def glasses(X):
    """Huge round spectacles, mended at the bridge with tape; st[:, 0] is 1 on the tape."""
    items = []
    y0 = max(X.place(0, -2)[1] * 0 + X.v[np.argmin(((X.C - X.place(0, 0)) ** 2).sum(1)), 1], 20) + 1.5
    R, t = 27.5, np.linspace(0, 2 * np.pi, 29)[:-1]
    for s in (1, -1):
        c = np.array([33.8 * s, y0 - 1.5, -3.0])
        P = c + np.stack([R * np.cos(t) * s, -.0032 * (R * np.cos(t) + 33.8) ** 2 + 3.0 - 2.0 * np.sin(t), .94 * R * np.sin(t)], 1)
        items.append(tube(P, 1.75, 6, True))
        e = P[np.argmax(P[:, 0] * s)]
        ear = X.v[np.argmin(((X.C - [80 * s, -72, 4]) ** 2).sum(1))]
        q = np.array([e, e + [2.5 * s, -4, 1], [ear[0] + 1.5 * s, ear[1] + 26, ear[2] + 5], [ear[0] - 1.0 * s, ear[1], ear[2] + 4], [ear[0] - 4 * s, ear[1] - 16, ear[2] - 4], [ear[0] - 6 * s, ear[1] - 24, ear[2] - 18]])
        from hair import smooth_path
        items.append(tube(smooth_path(q, 13), 1.5, 5))
    b = np.stack([np.linspace(-7.6, 7.6, 7), y0 + 1.6 * np.cos(np.linspace(-1.2, 1.2, 7)), 3.0 + 2.2 * np.cos(np.linspace(-1.4, 1.4, 7))], 1)
    items.append(tube(b, 1.7, 6))
    tape = tube(b[1:-1] * [1.05, 1, 1], [3.2, 3.9, 4.1, 3.8, 3.3], 8)
    tape[3][:, 0] = 1
    items.append(tape)
    p = Piece.join('glasses', 'glasses', items)
    p.C = np.c_[p.v[:, :2], p.st[:, 0] * 100 + 0 * p.v[:, 2]]
    return p


def paint_glasses(q):
    from flesh import fbm, lin
    tape = q.C[:, 2] > 50
    n = fbm((q.P * F(900)).astype(F), .5, 3, .6, 3)
    c = np.where(tape[:, None], lin((214, 204, 180)) * (1 + .18 * n)[:, None], lin((58, 34, 22)) * (1 + .7 * np.clip(n, -.8, 1))[:, None])
    return np.clip(c, .003, .9).astype(F), np.where(tape, .85, .28).astype(F), 0.0


def paint_crop(X):
    """Very short curled hair: specks, not strands."""
    from flesh import fbm, lin
    dark, light = lin(X.hairs[0]), lin(X.hairs[1])

    def f(q):
        p = (q.P * F(1000)).astype(F)
        a = noise(p, .55, 3) * .6 + noise(p, 1.1, 4) * .5
        m = np.clip(.42 + .55 * a + .25 * fbm(p, .05, 2, .5, 6), 0, 1)[:, None]
        return np.clip(dark + (light - dark) * m, .004, .9).astype(F), np.full(len(p), .82, F), 0.0
    return f


def curls(q):
    p = (q.P * F(1000)).astype(F)
    return (noise(p, .55, 3) * F(.0006) + noise(p, 1.1, 4) * F(.0003)).astype(F)
