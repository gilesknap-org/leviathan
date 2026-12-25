"""Clothes for a Human: panels grown from the base's own second skin, then left to hang by cloth.py. Metres, on the posed figure."""
import numpy as np
import cloth
import lowpoly
import mh
from clay import normals, unit
from cloth import relax, tris
from flesh import F, fbm, noise, sstep

ARM = ('upperarm', 'forearm', 'hand')
LEG = ('thigh', 'shin', 'foot')
HANDS = ('hand', 'thumb1', 'thumb2', 'index1', 'index2', 'fingers1', 'fingers2')


class Fit:
    """One person's body as clothes see it."""

    def __init__(self, m):
        z = mh.data()
        self.m, self.v = m, m.body.astype(float)
        self.skin = z['f'][mh.group('body')].astype(int)
        self.f = z['f'][mh.group('helper-tights')].astype(int)
        self.W = m.weights()
        self.solid = cloth.Solid((self.v, self.skin))
        self.near = lambda P: self.solid.near(P)
        used, inv = np.unique(self.f, return_inverse=True)
        self.tights = used, inv.reshape(-1, 4)

    def of(self, W, *names):
        n = self.m.names
        return W[:, [n.index(a) for b in names for a in (b, b + '_r', b + '_l') if a in n]].sum(1)

    def along(self, p, chain):
        """How far along a limb on p's own side: 0 at its root, 1 at the middle joint, 2 at the end; and the distance from its axis."""
        t, r = np.zeros(len(p)), np.zeros(len(p))
        for s, k in (('_r', p[:, 0] >= 0), ('_l', p[:, 0] < 0)):
            a, b, c = [np.asarray(self.m.seg[x + s][0], float) for x in chain]
            q = p[k]
            u = np.clip(((q - a) @ (b - a)) / ((b - a) @ (b - a)), -1, 1)
            w = np.clip(((q - b) @ (c - b)) / ((c - b) @ (c - b)), 0, 1.6)
            t[k] = np.where(w > 0, 1 + w, u)
            r[k] = np.linalg.norm(q - np.where((w > 0)[:, None], b + w[:, None] * (c - b), a + u[:, None] * (b - a)), axis=1)
        return t, r

    def garment(self, keep, ease, hold, slack, smooth=16, steps=(40, 36, 26), g=(.25, .2, .2), bend=(.10, .05, .02), stay=(.03, .012, .012), gap=.010, seed=1, over=(), trim=None):
        """Cut a garment from the tights and let it settle. All arguments after keep are functions of (p, arm, leg) where arm and leg
        are 0 off the limb and else 1 + the place along it, except slack(middles, directions). Returns level 1 and level 2 meshes."""
        used, f = self.tights
        p, W = self.v[used], self.W[used]
        ta, tl = self.along(p, ARM)[0], self.along(p, LEG)[0]
        wa, wl = self.of(W, *ARM[:2], *HANDS), self.of(W, 'thigh', 'shin', 'foot', 'toe')
        arm, leg = np.where(wa > .5, 1 + ta, 0), np.where(wl > .5, 1 + tl, 0)
        q = relax(p, f, smooth, .5)
        N = normals(q, tris(f))
        g_ = f[keep(p, arm, leg)[f].all(1)]
        u, inv = np.unique(g_, return_inverse=True)
        f = inv.reshape(-1, 4)
        p, q, N, arm, leg, W = [a[u] for a in (p, q, N, arm, leg, W)]
        q = q + N * np.broadcast_to(ease(p, arm, leg), len(p))[:, None]
        k = np.clip(np.broadcast_to(hold(p, arm, leg), len(p)), 0, 1)[:, None]
        if trim is not None:                                         # cut edges follow the tailor's line, not the quads
            e, _, side = lowpoly.edges(f)
            b = np.unique(e[side[:, 1] < 0])
            t = trim(q[b], arm[b], leg[b]) - q[b]
            near = np.zeros(len(q))
            near[b] = 1
            move = np.zeros_like(q)
            move[b] = t
            ring = np.unique(e[(near[e] > 0).any(1)])
            ring = ring[near[ring] == 0]                             # the next row comes half of the way
            n_, s_ = np.zeros(len(q)), np.zeros_like(q)
            for x, y in ((0, 1), (1, 0)):
                k_ = near[e[:, x]] > 0
                np.add.at(n_, e[k_, y], 1)
                np.add.at(s_, e[k_, y], move[e[k_, x]])
            move[ring] = .45 * s_[ring] / n_[ring, None]
            q = q + move
        uv = panels(p, f, arm, leg, self.m)
        solid = cloth.Solid((self.v, self.skin), *over)
        n0, f0, uv0 = len(q), f, uv
        n1 = f1 = uv1 = None
        for l in range(3):
            if l:
                f, uv, (q, k, W, p) = lowpoly.subdivide(f, uv, q, k, W, p)
                q = q.astype(float)
            if l == 1:
                n1, f1, uv1 = len(q), f, uv
            sl = slack if not l else (lambda a, d: 1 + (slack(a, d) - 1) * .35)
            q = cloth.drape(q, f, solid, slack=sl, steps=steps[l], pin=np.clip(k[:, 0], 0, 1), keep=stay[l], g=g[l], inner=14 - l, gap=gap, seed=seed + l, bend=bend[l])
        W = np.clip(W, 0, None)
        W /= W.sum(1, keepdims=True)
        # the game's mesh keeps the big shapes; the sharp folds live in the normal map, where they cannot shadow themselves
        low = relax(q[:n1], f1, 5, .5, 1 - np.clip(k[:n1, 0], 0, 1))
        N = normals(low, tris(f1))
        low = low + N * np.clip(((q[:n1] - low) * N).sum(1).mean() + .0015, 0, .006)      # as full as it was
        return dict(v=low[:n0], f=f0, uv=uv0, W=W[:n0], hv=q, hf=f, huv=uv, hW=W, p=p)

    def borrow(self, P, *only, k=6, src=None):
        """Weights for loose cloth from the nearest points of the body or of another garment, blended."""
        v, W = (self.v, self.W) if src is None else (src['hv'], src['hW'])
        W = W.copy()
        if only:
            n = self.m.names
            keep = [n.index(a) for b in only for a in (b, b + '_r', b + '_l') if a in n]
            drop = np.setdiff1d(np.arange(len(n)), keep)
            W[:, drop] = 0
        ok = np.flatnonzero(W.sum(1) > .5)
        out = np.zeros((len(P), W.shape[1]))
        for i in range(0, len(P), 256):
            d = ((P[i:i + 256, None] - v[ok][None]) ** 2).sum(-1)
            j = np.argpartition(d, k, 1)[:, :k]
            w = 1 / (np.take_along_axis(d, j, 1) + 1e-4)
            out[i:i + 256] = (W[ok][j] * w[..., None]).sum(1)
        return (out / out.sum(1, keepdims=True)).astype(F)


def panels(p, f, arm, leg, m):
    """Unroll by panels: body, sleeves and legs each about their own axis, cut where a tailor would. Metres, per corner."""
    c = p[f].mean(1)
    n = np.where((arm[f] > 0).mean(1) > .5, 1, np.where(((leg[f] > 0).mean(1) > .5) & (c[:, 2] < m.seg['thigh_r'][0][2] - .07), 3, 0)) + 0
    lab = np.where(n > 0, n + (c[:, 0] < 0), 0)
    out = np.zeros((len(f), 4, 2))
    for l in np.unique(lab):
        q = lab == l
        s = '_l' if l in (2, 4) else '_r'
        if l in (1, 2):
            a, b = np.asarray(m.seg['upperarm' + s][0]), np.asarray(m.seg['hand' + s][0])
        elif l:
            a, b = np.asarray(m.seg['thigh' + s][0]), np.asarray(m.seg['foot' + s][0])
        else:
            a, b = np.array([0, .02, 1.0]) * m.height / 1.63, np.array([0, .02, 0])
        d = unit(b - a)
        k = -1 if s == '_l' else 1
        # the seam: inside of the arm and of the leg, the middle of the back
        back = np.array([-k, 0, 0.0]) if l else np.array([0, -1.0, 0])
        e1 = unit(back - d * (back @ d))
        e2 = np.cross(d, e1)
        r = p[f[q]] - a
        x, y = r @ e1, r @ e2
        mid = np.arctan2(y.mean(1), x.mean(1))[:, None]
        th = np.mod(mid, 2 * np.pi) + np.angle(np.exp(1j * (np.arctan2(y, x) - mid)))
        rad = np.hypot(x, y).mean()
        out[q] = np.stack([th * rad * 1.05, r @ d], -1) + np.array([l * 3.0, 0])
    return out.astype(F)


def boundary(f):
    """Open edges as ordered loops of points."""
    e, _, side = lowpoly.edges(f)
    b = e[side[:, 1] < 0]
    nxt = {}
    for i, j in b:
        nxt.setdefault(int(i), []).append(int(j))
        nxt.setdefault(int(j), []).append(int(i))
    left, out = set(nxt), []
    while left:
        s = left.pop()
        loop, prev = [s], None
        while True:
            c = [x for x in nxt[loop[-1]] if x != prev and (x in left or (x == s and len(loop) > 2))]
            if not c or c[0] == s:
                break
            prev = loop[-1]
            loop.append(c[0])
            left.discard(c[0])
        out.append(np.array(loop))
    return sorted(out, key=len, reverse=True)


def around(loop, n, start=(0, 1, 0), axis=(0, 0, 1)):
    """A closed loop of points resampled evenly by angle about its middle, from `start`, right-handed about axis. (n + 1, 3)"""
    c = loop.mean(0)
    ax = unit(np.asarray(axis, float))
    e1 = unit(np.asarray(start, float) - ax * (np.asarray(start, float) @ ax))
    e2 = np.cross(ax, e1)
    a = np.mod(np.arctan2((loop - c) @ e2, (loop - c) @ e1), 2 * np.pi)
    o = np.argsort(a)
    a, q = a[o], loop[o]
    t = np.linspace(0, 2 * np.pi, n + 1)
    return np.stack([np.interp(t, np.r_[a - 2 * np.pi, a, a + 2 * np.pi], np.tile(q[:, i], 3)) for i in range(3)], 1), e1, e2, ax


def grid(P):
    """Quads and metre uv for a (rows, columns, 3) sheet of points."""
    r, c = P.shape[:2]
    i, j = np.meshgrid(np.arange(r - 1), np.arange(c - 1), indexing='ij')
    i, j = i.reshape(-1), j.reshape(-1)
    f = np.stack([i * c + j, i * c + j + 1, (i + 1) * c + j + 1, (i + 1) * c + j], 1)
    u = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2).mean(0))]
    v = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))]
    U = np.stack([np.tile(u, r), np.repeat(v, c)], 1)
    return P.reshape(-1, 3), f, U[f].astype(F)


def outward(v, f, uv, c):
    """Turn a sheet so that it faces away from c."""
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    return (f, uv) if (n * (v[f].mean(1) - c)).sum() > 0 else (f[:, ::-1], uv[:, ::-1])


def band(loop, tall, thick, axis, n=28, seed=1, up=0.0, lumpy=.12, start=(0, 1, 0), even=.5):
    """A rolled cuff or a belt: a flattened ring about a loop of points, uneven as cloth rolled by hand is."""
    P, e1, e2, ax = around(loop, n, start, axis)
    c = loop.mean(0)
    P = c + (P - c) * (1 - even) + unit(P - c) * np.linalg.norm(P - c, axis=1).mean() * even
    out = unit((P - c) - ((P - c) @ ax)[:, None] * ax)
    a = np.linspace(0, 2 * np.pi, 13)
    t = np.linspace(0, 2 * np.pi, n + 1)
    ring = np.stack([np.cos(t) * 1.3, np.sin(t) * 1.3, t * 0], 1).astype(F)
    w = 1 + lumpy * 2 * noise(ring + F(seed * 7), 1.2, seed)
    s = up + tall * .10 * noise(ring + F(seed * 13), .9, seed + 1)
    G = []
    for q in a:
        x, y = np.cos(q), np.sin(q)
        r = thick * (x * (1 if x > 0 else .5)) * (1 - .22 * np.cos(2 * q) * 0)
        G.append(P + out * (r * w)[:, None] + ax * (tall / 2 * np.sign(y) * abs(y) ** .7 * (1 + .05 * w) + s)[:, None])
    G = np.array(G)
    G[:, -1] = G[:, 0]
    v, f, uv = grid(G)
    f, uv = outward(v, f, uv, c)
    return v, f, uv


def thicken(v, f, uv, w, W=None):
    """Give a sheet a back and a rolled edge."""
    N = normals(v, tris(f))
    n = len(v)
    e, fe, side = lowpoly.edges(f)
    q, u = [], []
    for i in np.flatnonzero(side[:, 1] < 0):
        a = side[i, 0]
        k = int(np.flatnonzero(fe[a] == i)[0])
        x, y = f[a, k], f[a, (k + 1) % 4]
        q.append((y, x, n + x, n + y))
        u.append((uv[a, (k + 1) % 4], uv[a, k], uv[a, k] + .003, uv[a, (k + 1) % 4] + .003))
    out = np.vstack([v, v - N * w]), np.vstack([f, f[:, ::-1] + n, np.array(q)]), np.concatenate([uv, uv[:, ::-1] + F([0, 5.0]), np.array(u, F) + F([0, 9.0])]).astype(F)
    return out if W is None else (*out, np.vstack([W, W]))


def ribbon(P, N, wide, thick=.0022):
    """A flat cloth tape along P with its face along N."""
    P, N = np.asarray(P, float), np.asarray(N, float)
    T = unit(np.gradient(P, axis=0))
    N = unit(N - T * (N * T).sum(1, keepdims=True))
    B = np.cross(T, N)
    w = np.broadcast_to(np.asarray(wide, float), len(P))[:, None] / 2
    G = np.stack([P - B * w, P + N * thick, P + B * w, P - N * thick * .5, P - B * w], 0)
    v, f, uv = grid(G)
    n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    c = (P[f % len(P)]).mean(1)
    if (n * (v[f].mean(1) - c)).sum() < 0:
        f, uv = f[:, ::-1], uv[:, ::-1]
    return v, f, uv


def shell(points, z, ang, c=(0, .02), wide=.18, dz=.018, soft=2):
    """Distance of a figure's outline from the axis through c, for each height and angle (0 = front, + = its right)."""
    x, y = points[:, 0] - c[0], points[:, 1] - c[1]
    r, a = np.hypot(x, y), np.arctan2(x, y)
    R = np.full((len(z), len(ang)), np.nan)
    for i, zz in enumerate(z):
        k = np.abs(points[:, 2] - zz) < dz
        da = np.abs(np.angle(np.exp(1j * (a[k][None] - np.asarray(ang)[:, None]))))
        d = np.where(da < wide, r[k][None] * np.cos(da), 0)
        R[i] = d.max(1)
    for _ in range(soft):
        R[1:-1] = R[1:-1] * .5 + (R[:-2] + R[2:]) * .25
        R[:, 1:-1] = R[:, 1:-1] * .5 + (R[:, :-2] + R[:, 2:]) * .25
    return R


def hull(R, ang):
    """Outlines made convex, as cloth hangs from one leg to the other."""
    th = np.linspace(-np.pi, np.pi, 181)
    out = R.copy()
    for i in range(len(R)):
        P = np.stack([R[i] * np.sin(ang), R[i] * np.cos(ang)], 1)
        h = (P @ np.stack([np.sin(th), np.cos(th)])).max(0)
        c = np.cos(th[None] - np.asarray(ang)[:, None])
        out[i] = np.where(c > .15, h[None] / np.maximum(c, .15), 9).min(1)
    return out


def piece(v, f, uv, W, **k):
    return dict(v=np.asarray(v, float), f=f, uv=uv, W=W, **k)


def add(*ps):
    """Several small pieces as one."""
    at, v, f, uv, W, x = 0, [], [], [], [], 0.0
    for i, p in enumerate(ps):
        v.append(p['v']), f.append(np.where(p['f'] >= 0, p['f'] + at, -1)), uv.append(p['uv'] + F([x - p['uv'][..., 0].min(), 0])), W.append(p['W'])
        x += np.ptp(p['uv'][..., 0]) + 1.0                          # side by side, or one would be painted with the other's cloth
        at += len(p['v'])
    return piece(np.concatenate(v), np.concatenate(f), np.concatenate(uv), np.concatenate(W))
