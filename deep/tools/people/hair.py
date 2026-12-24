"""Lashes, brow hairs, locks and wraps: geometry that grows on a Face and follows its expressions.

A Piece holds millimetres in the face's space: v, f (quads, -1 for triangles), uv (mm: across, along), st (0-1: along, and a
number per hair), mat, and `skin`, the point of the face each of its points moves with."""
import numpy as np
from clay import unit, normals
from flesh import F, noise, fbm, ridged, sstep, lin


class Piece:
    def __init__(self, name, mat, v, f, uv, st, skin=None, lash=None):
        self.name, self.mat, self.v, self.f, self.uv, self.st, self.skin, self.lash = name, mat, np.asarray(v, float), np.asarray(f, int), np.asarray(uv, F), np.asarray(st, F), skin, lash

    @staticmethod
    def join(name, mat, items):
        v, f, uv, st, at = [], [], [], [], 0
        for a in items:
            f.append(np.where(a[1] >= 0, a[1] + at, -1))
            v.append(a[0]), uv.append(a[2]), st.append(a[3])
            at += len(a[0])
        return Piece(name, mat, np.concatenate(v), np.concatenate(f), np.concatenate(uv), np.concatenate(st))

    def tris(self):
        q = self.f[self.f[:, 3] >= 0]
        return np.concatenate([self.f[:, :3], q[:, [0, 2, 3]]])


class Scalp:
    """Nearest-point questions about a shaped face, over the outside skin only."""

    def __init__(self, X, ears=True):
        self.X = X
        self.N = normals(X.v, X.t)
        x, y, z = X.C.T
        ear = (np.abs(x) > 60) & (y > -106) & (y < -60) & (z > -60) & (z < 9)      # hair is swept over the skull, not round the ear
        self.ok = np.flatnonzero(~X.inside & (ears | ~ear))
        self.p, self.c = X.v[self.ok].astype(F), X.C[self.ok].astype(F)

    def near(self, P, canon=False):
        P = np.atleast_2d(np.asarray(P, F))
        ref = self.c if canon else self.p
        out = np.empty(len(P), int)
        for i in range(0, len(P), 64):
            out[i:i + 64] = ((P[i:i + 64, None] - ref[None]) ** 2).sum(-1).argmin(1)
        return self.ok[out]

    def at(self, c):
        """The place on this face for one on the mean face, and its normal."""
        i = self.near(c, True)
        return self.X.v[i], self.N[i]

    def flow(self, root, way, length, n, lift, seed=0):
        """Walk over the head from a mean-face root. way(p, t) gives a direction, lift(t) the height above the skin."""
        p, nn = self.at(root)
        p, nn = p[0], nn[0]
        P, N = [p + nn * lift(0.0)], [nn]
        q = p.copy()
        for k in range(1, n):
            t = k / (n - 1)
            d = np.asarray(way(q, t), float)
            d = unit(d - nn * (d @ nn))
            q = q + d * length / (n - 1)
            i = self.near(q)[0]
            nn = unit(nn * .4 + self.N[i] * .6)
            q = q - nn * ((q - self.X.v[i]) @ nn)
            P.append(q + nn * lift(t)), N.append(nn)
        return np.array(P), np.array(N)


def smooth_path(P, m):
    n = len(P)
    t = np.linspace(0, n - 1, m)
    i = np.clip(t.astype(int), 0, n - 2)
    u = (t - i)[:, None]
    g = lambda k: P[np.clip(k, 0, n - 1)]
    return .5 * (2 * g(i) + (g(i + 1) - g(i - 1)) * u + (2 * g(i - 1) - 5 * g(i) + 4 * g(i + 1) - g(i + 2)) * u ** 2 + (-g(i - 1) + 3 * g(i) - 3 * g(i + 1) + g(i + 2)) * u ** 3)


def lock(P, N, wide, thick, seed=0.0, sides=6, tip=True):
    """A lens-shaped lock of hair along P, flat side toward the head. wide and thick are arrays or numbers, mm."""
    P, N = np.asarray(P, float), np.asarray(N, float)
    n = len(P)
    T = unit(np.gradient(P, axis=0))
    N = unit(N - T * (N * T).sum(1, keepdims=True))
    B = np.cross(T, N)
    wide, thick = np.broadcast_to(np.asarray(wide, float), n), np.broadcast_to(np.asarray(thick, float), n)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    cs, sn = np.cos(a), np.sin(a)
    sn = np.where(sn < 0, sn * .45, sn)
    v = (P[:, None] + B[:, None] * (cs[None, :, None] * wide[:, None, None] / 2) + N[:, None] * (sn[None, :, None] * thick[:, None, None])).reshape(-1, 3)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    around = np.arange(sides + 1) / sides * float(wide.mean()) * 2.3
    f, uv = [], []
    for i in range(n - 1):
        for k in range(sides):
            k2 = (k + 1) % sides
            f.append((i * sides + k, i * sides + k2, (i + 1) * sides + k2, (i + 1) * sides + k))
            uv.append(((around[k], s[i]), (around[k + 1], s[i]), (around[k + 1], s[i + 1]), (around[k], s[i + 1])))
    st = np.stack([np.repeat(s / s[-1], sides), np.full(n * sides, seed)], 1)
    f, uv = np.array(f), np.array(uv, F)
    # face outward: test the first ring
    g = np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]])
    if g @ (v[f[0]].mean(0) - P[:2].mean(0)) < 0:
        f, uv = f[:, ::-1], uv[:, ::-1]
    return v, f, uv, st


def blade(P, side, wide, seed=0.0):
    """One hair: a flat tapering strip ending in a point."""
    n = len(P)
    side = np.broadcast_to(side, P.shape)
    w = np.broadcast_to(wide, n)[:, None] / 2
    v = np.concatenate([np.stack([P[:-1] - side[:-1] * w[:-1], P[:-1] + side[:-1] * w[:-1]], 1).reshape(-1, 3), P[-1:]])
    f = [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(n - 2)] + [(2 * n - 4, 2 * n - 3, 2 * n - 2, -1)]
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    q = np.concatenate([np.stack([np.stack([np.zeros(n - 1), L[:-1]], 1), np.stack([np.full(n - 1, wide if np.isscalar(wide) else wide[0]), L[:-1]], 1)], 1).reshape(-1, 2), [[0, L[-1]]]])
    f = np.array(f)
    st = np.stack([np.r_[np.repeat(L[:-1], 2), L[-1]] / L[-1], np.full(len(v), seed)], 1)
    return v, f, q[np.maximum(f, 0)], st


def lashes(X, upper=34, lower=16, long=8.5, seed=3, curl=1.0, wide=.42, v=None):
    """Lashes rooted on the lid edges, fanned and curled; they turn with the lid when it shuts."""
    rng = np.random.default_rng(seed)
    items, who = [], []
    now, X.v = X.v, getattr(X, 'awake', X.v)
    for s, k in (('r', 1), ('l', -1)):
        x, lo, hi = X.lids(s)
        R = X.R[s]
        for top, n in ((1, upper), (0, lower)):
            for i in range(n):
                u = (i + .5 + rng.uniform(-.35, .35)) / n
                px = x[0] + (x[-1] - x[0]) * (.05 + .93 * u)
                out = (px * k / R + 1) / 2                              # 0 at the nose, 1 at the outer corner
                if not top and out < .2:
                    continue
                a = np.interp(px, x, hi if top else lo)
                r = np.sqrt(max((R + 1.25) ** 2 - px * px, 9))
                root = X.ball[s] + np.array([px, np.cos(a) * r, np.sin(a) * r])
                rad = unit(np.array([px * .55, np.cos(a) * r, np.sin(a) * r * .35]))
                fan = k * (out - .42) * .95 + rng.normal(0, .07)
                L = long * (.62 + .55 * np.sin(np.pi * np.clip(out * .9 + .08, 0, 1)) ** .8) * rng.uniform(.78, 1.08) * (1 if top else .46)
                up = np.array([0, 0, 1.0 if top else -1.0])
                P, d = [root - rad * .3], unit(rad + np.array([fan, 0, 0]) + up * (-.12 if top else .30))
                for j in range(3):
                    P.append(P[-1] + d * L / 3)
                    d = unit(d + up * (.46 if top else .10) * curl + np.array([fan * .25, 0, 0]))
                P = np.array(P)
                items.append(blade(P, unit(np.cross(P[-1] - P[0], up)), np.array([wide, wide * .8, wide * .45, 0]) * (1 if top else .7), rng.uniform()))
                who += [(0 if s == 'r' else 1, *root)] * len(items[-1][0])
    p = Piece.join('lashes', 'lash', items)
    p.lash = np.array(who)
    D = now - X.v
    p.v = p.v + follow(X, p, D)                                        # and then the lids go where they rest
    roots, inv = np.unique(p.lash, axis=0, return_inverse=True)
    i = np.array([((X.v - r[1:]) ** 2).sum(1).argmin() for r in roots])
    X.v = now
    p.lash = np.c_[roots[:, :1], now[i]][inv.reshape(-1)]
    return p


def eyebrows(X, S, n=95, long=8.0, seed=5, wide=.55, wild=.12, lift=.5):
    """Hairs over the painted brow: upright at the nose, sweeping out along the arch."""
    from flesh import brows
    rng = np.random.default_rng(seed)
    items = []
    for k in (1, -1):
        for i in range(n):
            t = (i + rng.uniform()) / n
            x = 10 + 41 * t
            mid = np.interp(x, [6, 10, 20, 30, 38, 46, 54], [17.0, 18.2, 21.4, 23.6, 24.0, 21.6, 17.0])
            w = np.interp(t, [0, .05, .35, .7, 1.02], [2.6, 3.9, 3.7, 2.4, .5])
            s = rng.uniform(-1, .7)
            c = X.place(x * k, mid + s * w)
            p, nn = S.at(c)
            p, nn = p[0], nn[0]
            ang = np.interp(t, [0, .15, .45, 1], [1.35, .85, .32, -.42]) - s * np.interp(t, [0, .5, 1], [.1, .38, .2]) + rng.normal(0, wild)
            d = np.array([np.cos(ang) * k, 0, np.sin(ang)])
            d = unit(d - nn * (d @ nn))
            L = long * np.interp(t, [0, .2, .7, 1], [.75, 1.05, 1, .7]) * rng.uniform(.7, 1.1)
            P = np.array([p - nn * .2, p + d * L * .36 + nn * lift, p + d * L * .7 + nn * lift * 1.1 + np.array([k * .3, 0, -.25]), p + d * L + nn * lift * .3 + np.array([k * .8, 0, -.9])])
            items.append(blade(P[[0, 1, 3]] if i % 2 else P, np.cross(nn, d), np.linspace(wide, 0, 3 if i % 2 else 4), rng.uniform()))
    return Piece.join('brows', 'brow', items)


def follow(X, piece, D, name=''):
    """A piece's displacement for a face displacement D: each point goes with its skin, lashes turn with their lid."""
    if piece.lash is not None:
        out = np.zeros_like(piece.v)
        roots, inv = np.unique(piece.lash, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        for i, (e, *root) in enumerate(roots):
            b = X.ball['rl'[int(e)]]
            m = inv == i
            j = np.argsort(((X.v - root) ** 2).sum(1))[:6]
            a, c = X.v[j] - b, X.v[j] + D[j] - b
            turn = np.arctan2(c[:, 2], c[:, 1]) - np.arctan2(a[:, 2], a[:, 1])
            turn = float(np.mean(turn))
            q = piece.v[m] - b
            y, z = q[:, 1] * np.cos(turn) - q[:, 2] * np.sin(turn), q[:, 1] * np.sin(turn) + q[:, 2] * np.cos(turn)
            r = np.asarray(root) - b
            want = D[j].mean(0) - np.array([0, r[1] * (np.cos(turn) - 1) - r[2] * np.sin(turn), r[1] * np.sin(turn) + r[2] * (np.cos(turn) - 1)])
            out[m] = np.stack([q[:, 0] * 0, y - q[:, 1], z - q[:, 2]], 1) + want
        return out
    if piece.skin is None:
        return np.zeros_like(piece.v)
    return D[piece.skin]


def strand_space(uv, st):
    """Coordinates in which hairs run along the second axis: mm across, along, and a number per lock."""
    return np.stack([uv[:, 0] + st[:, 1] * 91, uv[:, 1] * .018, st[:, 1] * 37], 1).astype(F)


def hair_color(q, along, dark, light, grey=0.0, seed=0, root=.55):
    """Colour and gloss of hair from strand_space; along is 0 at the root."""
    k = lambda a, b: F([a, b, a if len(q) and np.ptp(q[:, 2]) > 40 else 1])
    a = noise(q * k(1.7, 1), 1, seed) * .6 + noise(q * k(4.1, 1.6), 1, seed + 1) * .5
    b = noise(q * k(.32, .8), 1, seed + 2)
    m = np.clip(.5 + .55 * a + .35 * b, 0, 1)[:, None]
    c = lin(dark) * (1 - m) + lin(light) * m
    if grey:
        g = sstep(1 - grey * 1.25, 1.15 - grey * 1.1, .5 + .55 * noise(q * k(1.2, .3), 1, seed + 5) + .25 * b)[:, None]
        c = c * (1 - g) + lin((176, 170, 162)) * (.8 + .35 * a[:, None]) * g
    c = c * (root + (1 - root) * sstep(0, .3, along))[:, None]
    return np.clip(c, .004, .9).astype(F), np.clip(.56 + .10 * a, .35, .85).astype(F)


def hair_height(q):
    """Relief of the strands, mm."""
    k = lambda a, b: F([a, b, a if len(q) and np.ptp(q[:, 2]) > 40 else 1])
    return (noise(q * k(1.7, 1), 1, 0) * .5 + noise(q * k(.6, 1), 1, 2) * .9) * .28


def cap(X, S, to, thick=5.0, seed=2, back=-200, rough=1.0, groove=None, edge=None):
    """The mass of combed hair: the scalp raised, with strands running to a gathering place. C holds strand_space.
    edge(C): height over its border, if that is not the hairline."""
    import lowpoly
    from flesh import LINE
    C = X.C
    h = edge(C) if edge else C[:, 2] - np.interp(C[:, 1], *LINE.T)
    h = h + 2.2 * noise(C.astype(F), .16, seed) + 1.2 * noise(C.astype(F), .5, seed + 1)
    keep = (h[X.f].min(1) > 1.5) & ~X.inside[X.f].any(1) & (C[X.f][:, :, 1].min(1) > back)
    f, uv = X.f[keep], X.uv[keep]
    used, inv = np.unique(f, return_inverse=True)
    f = inv.reshape(-1, 4)
    c, hh = C[used], h[used]
    q = c - np.asarray(to, float)
    r = np.linalg.norm(q, axis=1)
    e2 = np.array([0, .5, .87])
    th = np.arctan2(q[:, 0], q @ e2) + .12 * np.sin(r * .05)
    w = np.stack([np.cos(th) * 46, r * .018, np.sin(th) * 46], 1).astype(F)
    ridge = noise(w * F([.10, 1.0, .10]), 1, seed + 3) * 1.6 + noise(w * F([.26, 1.2, .26]), 1, seed + 4) * 1.0
    up = .3 + thick * sstep(0, 26, hh) + rough * ridge * sstep(3, 18, hh)
    if groove:
        up *= 1 - groove(c)
    v = X.v[used] + S.N[used] * up[:, None]
    p = Piece('cap', 'cap', v, f, uv, np.stack([sstep(0, 40, hh), np.full(len(v), .3)], 1), used)
    m = np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1).sum() / np.linalg.norm(uv[:, 0] - uv[:, 1], axis=1).sum()
    p.uv, p.C = (uv * m).astype(F), w
    return p
