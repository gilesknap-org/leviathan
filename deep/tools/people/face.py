"""Faces: Blender's CC0 sculpted heads (base/face.npz, a woman and a man with the same points) as clay to be shaped.

Everything is said in millimetres on the mean face, seen from the front: origin midway between the eyes, +x the
person's right, +y forward, +z up. Because every tool looks at that unchanging place and not at the shape so far, a wrinkle,
a lip colour or an expression means the same thing on every face, and all tools can be applied in any order."""
import os
import numpy as np
import lowpoly
from clay import unit, normals, raster

HERE = os.path.dirname(os.path.abspath(__file__))
F = np.float32
_z = {}


def base():
    if not _z:
        z = np.load(os.path.join(HERE, 'base/face.npz'))
        _z.update(f=z['f'].astype(int), uv=z['uv'], vf=z['vf'] / 1e6, vm=z['vm'] / 1e6, jaw=z['jaw'] / 65535.0, ball=z['ball'])
    return _z


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Face:
    JAW = 17                     # degrees of the widest mouth

    def __init__(self, man=0.0, fine=1):
        """man: 0 the woman, 1 the man, and beyond either."""
        z = base()
        v = z['vf'] * (1 - man) + z['vm'] * man
        C = (z['vf'] + z['vm']) / 2
        f, uv, j = z['f'], z['uv'], z['jaw'][:, None]
        for _ in range(fine):
            f, uv, (v, C, j) = lowpoly.subdivide(f, uv, v, C, j)
        self.f, self.uv, self.v, self.jaw = f, uv, v.astype(float) * 1000, np.clip(j[:, 0], 0, 1).astype(float)
        self.C = C.astype(float) * 1000
        self.t = lowpoly.quad_tris(f, uv, C)[0]
        self.N0 = normals(self.C, self.t)
        self.ball = {s: np.array([z['ball'][0] * 1000 * k, 0, 0]) for s, k in (('r', 1), ('l', -1))}
        self.R = {'r': z['ball'][3] * 1000, 'l': z['ball'][3] * 1000}
        e, _, _ = lowpoly.edges(f)
        self.e = e
        x, y, zz = self.C.T
        self.inside = self._inside()

    # -- where ------------------------------------------------------------------------------------

    def _inside(self):
        """Points of the mouth and eye bags, which no brush along the normal should touch."""
        x, y, z = self.C.T
        n = self.N0
        mouth = (np.abs(x) < 34) & (z < -30) & (z > -92) & (y < 24 - .012 * x * x) & (y > -45)
        # only what faces the wrong way or lies well behind the lips
        mouth &= (y < 14 - .010 * x * x) & (np.abs(x) < 24)
        eye = np.zeros(len(x), bool)
        for s in 'rl':
            p = self.C - self.ball[s]
            eye |= (np.linalg.norm(p, axis=1) < self.R[s] + 3) & ((p * n).sum(1) < 0)
        return mouth | eye

    def near(self, c, r, side=0):
        """Smooth weight round a place. c = (x, y, z), r one radius or three. side 0 both, 1 right only, -1 left only."""
        r = np.broadcast_to(np.asarray(r, float), 3)
        out = np.zeros(len(self.C))
        for k in (1, -1):
            if side in (0, k):
                d = ((self.C - np.array([abs(c[0]) * k if c[0] else 0, c[1], c[2]])) / r)
                w = np.clip(1 - (d * d).sum(1), 0, 1) ** 2
                if not c[0]:
                    return w * (sstep(-6, 6, self.C[:, 0] * side) if side else 1)
                out = np.maximum(out, w)
        return out

    def place(self, x, z):
        """The point of the mean face's front seen at x, z."""
        q = self.C
        m = np.flatnonzero((np.hypot(q[:, 0] - x, q[:, 2] - z) < 4) & ~self.inside)
        if not len(m):
            m = np.array([np.hypot(q[:, 0] - x, q[:, 2] - z).argmin()])
        top = q[m, 1].max()
        m = m[q[m, 1] > top - 6]
        w = np.exp(-((q[m, 0] - x) ** 2 + (q[m, 2] - z) ** 2) / 2)
        return np.array([x, (q[m, 1] * w).sum() / w.sum(), z])

    # -- brushes ----------------------------------------------------------------------------------

    def move(self, c, r, d, side=0):
        """Push a region by d mm; d[0] is outward, away from the middle."""
        w = self.near(c, r, side)[:, None]
        sx = np.tanh(self.C[:, :1] / 4) if c[0] or not side else 1
        self.v += w * np.concatenate([sx * d[0], np.full((len(w), 1), d[1]), np.full((len(w), 1), d[2])], 1)
        return self

    def scale(self, c, r, k, side=0):
        """Swell or shrink a region about its own middle."""
        k = np.broadcast_to(np.asarray(k, float), 3) - 1
        for s in ((1, -1) if c[0] else (0,)):
            if side in (0, s) or s == 0:
                o = np.array([abs(c[0]) * s, c[1], c[2]])
                self.v += self.near(c, r, s if s else side)[:, None] * (self.C - o) * k
        return self

    def turn(self, c, r, deg, axis=1, side=0):
        """Rotate a region about its middle: axis 1 tilts it as seen from the front, positive lifts the outer end."""
        for s in (1, -1):
            if side in (0, s):
                o = np.array([abs(c[0]) * s, c[1], c[2]])
                a = np.radians(deg) * s
                q = self.C - o
                i, j = ((1, 2), (0, 2), (0, 1))[axis]
                d = np.zeros_like(q)
                d[:, i] = q[:, i] * (np.cos(a) - 1) - q[:, j] * np.sin(a)
                d[:, j] = q[:, i] * np.sin(a) + q[:, j] * (np.cos(a) - 1)
                self.v += self.near(c, r, s)[:, None] * d
        return self

    def puff(self, c, r, k, side=0):
        """Push out along the skin by k mm."""
        self.v += (self.near(c, r, side) * k * ~self.inside)[:, None] * self.N0
        return self

    def along(self, pts, side):
        """Distance to a line through (x, z) or (x, y, z) places, and how far along it (0-1)."""
        P = np.array([(self.place(*p) if len(p) == 2 else np.asarray(p, float)) for p in pts])
        if side < 0:
            P = P * [-1, 1, 1]
        # a smooth curve through them
        n = len(P)
        if n > 2:
            t = np.linspace(0, n - 1, (n - 1) * 8 + 1)
            i = np.clip(t.astype(int), 0, n - 2)
            u = (t - i)[:, None]
            g = lambda k: P[np.clip(k, 0, n - 1)]
            P = .5 * (2 * g(i) + (g(i + 1) - g(i - 1)) * u + (2 * g(i - 1) - 5 * g(i) + 4 * g(i + 1) - g(i + 2)) * u ** 2 + (-g(i - 1) + 3 * g(i) - 3 * g(i + 1) + g(i + 2)) * u ** 3)
        best, at, sg = np.full(len(self.C), 1e9), np.zeros(len(self.C)), np.zeros(len(self.C))
        lo, hi = P.min(0) - 25, P.max(0) + 25
        m = np.flatnonzero(((self.C > lo) & (self.C < hi)).all(1))
        C = self.C[m]
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        for i in range(len(P) - 1):
            d = P[i + 1] - P[i]
            u = np.clip((C - P[i]) @ d / (d @ d), 0, 1)
            q = C - P[i] - u[:, None] * d
            dist = np.linalg.norm(q, axis=1)
            k = dist < best[m]
            best[m[k]] = dist[k]
            at[m[k]] = ((L[i] + u * np.linalg.norm(d)) / L[-1])[k]
            sg[m[k]] = np.sign((np.cross(d, q) * self.N0[m]).sum(1))[k]
        return best, at, sg

    def crease(self, pts, wide, deep, side=0, ends=(.25, .25), roll=.45, over=0):
        """A fold cut along a line: `deep` mm down over `wide`, with soft rolls beside it; `over` swells one side only."""
        for s in ((1, -1) if side == 0 else (side,)):
            d, t, g = self.along(pts, s)
            e = sstep(0, max(ends[0], 1e-3), t + 1e-3) * sstep(0, max(ends[1], 1e-3), 1 - t + 1e-3)
            cut = -np.exp(-(d / wide) ** 2) + roll * np.exp(-((d - 2.1 * wide) / (1.15 * wide)) ** 2)
            swell = over * np.exp(-((d - 3.2 * wide) / (2.6 * wide)) ** 2) * (g * s > 0)
            self.v += (e * deep * (cut + swell) * ~self.inside)[:, None] * self.N0
        return self

    def even(self, a, w, n):
        """Average any per-point quantity with its neighbours, n times, where w is not zero."""
        m = np.flatnonzero(w[self.e].max(1) > 0)
        e = self.e[m]
        pts, inv = np.unique(e, return_inverse=True)
        inv = inv.reshape(-1, 2)
        q, k, ww = a[pts].copy(), np.bincount(inv.reshape(-1), minlength=len(pts))[:, None], (w[pts] * .7)[:, None]
        for _ in range(n):
            s = np.stack([np.bincount(inv[:, 0], q[inv[:, 1], c], len(pts)) + np.bincount(inv[:, 1], q[inv[:, 0], c], len(pts)) for c in range(q.shape[1])], 1)
            q += (s / k - q) * ww
        out = a.copy()
        out[pts] = q
        return out

    def smooth(self, w, n=6):
        """Relax the surface where w is not zero."""
        self.v = self.even(self.v, w, n)
        return self

    def eyes(self, scale=1.0, out=0.0, up=0.0, deep=0.0):
        """Size and seat of the eyes: ball, lids and socket move as one."""
        for s, k in (('r', 1), ('l', -1)):
            o = self.ball[s].copy()
            d = np.linalg.norm((self.C - o) / [30, 26, 24], axis=1)
            w = 1 - sstep(.50, 1.0, d)
            mv = np.array([out * k, -deep, up])
            self.v += w[:, None] * ((self.C - o) * (scale - 1) + mv)
            self.ball[s] = o + mv
            self.R[s] *= scale
        return self

    # -- lids -------------------------------------------------------------------------------------

    def lids(self, s, v=None):
        """The opening of one eye: (x stations, lower edge, upper edge) as angles about the ball, read off the surface."""
        v = self.v if v is None else v
        p = v - self.ball[s]
        r = np.linalg.norm(p[:, 1:], axis=1)
        ph = np.arctan2(p[:, 2], p[:, 1])
        near = (np.linalg.norm(p, axis=1) < self.R[s] * 2.4) & (p[:, 1] > -2)
        t = self.t[near[self.t].all(1)]
        W, H = 160, 400
        xy = np.stack([(p[:, 0] / self.R[s] + 1.5) / 3 * W, (ph + 1.6) / 3.2 * H], 1)
        tri, _, _ = raster(xy, -r, t, W, H, cull=False)
        full = (tri >= 0).reshape(H, W)
        x = ((np.arange(W) + .5) / W * 3 - 1.5) * self.R[s]
        lo, hi = np.full(W, np.nan), np.full(W, np.nan)
        for i in range(W):
            gap = ~full[:, i]
            gap[:H // 5] = gap[-H // 5:] = False
            if gap.any():
                j = np.flatnonzero(gap)
                cut = np.split(j, np.flatnonzero(np.diff(j) > 1) + 1)
                j = min(cut, key=lambda q: abs((q[0] + q[-1]) / 2 - H / 2) - len(q))
                if 4 < len(j) < H * .45 and abs(x[i]) < self.R[s] * 1.3:
                    lo[i], hi[i] = j[0] / H * 3.2 - 1.6, (j[-1] + 1) / H * 3.2 - 1.6
        ok = np.flatnonzero(np.isfinite(lo))
        ok = max(np.split(ok, np.flatnonzero(np.diff(ok) > 2) + 1), key=len)      # one opening, corner to corner
        return x[ok], lo[ok], hi[ok]

    def shut(self, k, s, low=.16, v=None, thick=.95):
        """Close one eye by k (0-1; negative widens). The lids turn about the ball, so they always lie on it."""
        v = (self.v if v is None else v).copy()
        x, lo, hi = self.lids(s, self.v)
        p = v - self.ball[s]
        R = self.R[s]
        ph = np.arctan2(p[:, 2], np.maximum(p[:, 1], .5))
        r = np.linalg.norm(p[:, 1:], axis=1)
        a, b = np.interp(p[:, 0], x, lo), np.interp(p[:, 0], x, hi)
        past = np.maximum(np.maximum(x[0] - p[:, 0], p[:, 0] - x[-1]), 0)         # beyond the corners the skin hardly moves
        fade = np.exp(-(past / 2.6) ** 2)
        zone = (p[:, 1] > -R * .2) * (1 - sstep(1.9, 2.8, np.linalg.norm(p / [1, 1, .95], axis=1) / R))
        near = zone * fade
        meet = a + (b - a) * low
        up = ph > (a + b) / 2
        wu = (1 - np.clip((ph - b) / np.radians(62), 0, 1)) ** 1.5 * up
        wl = (1 - np.clip((a - ph) / np.radians(48), 0, 1)) ** 1.5 * ~up
        dph = (wu * (meet - b) + wl * (meet - a)) * near * k
        out = (p * self.N0).sum(1) > 0
        d = np.stack([r * 0, np.cos(ph + dph) * r - np.cos(ph) * r, np.sin(ph + dph) * r - np.sin(ph) * r], 1)
        d = self.even(d, zone * out * sstep(.97, .75, np.maximum(wu, wl) * (past < 1.5)), 8 if len(v) < 1e5 else 26)
        v += d
        if k > 0:                                                              # the crease opens out: iron it, then lay it on the ball
            iron = zone * np.exp(-(past / 6) ** 2) * up * out * sstep(.02, .22, wu) * np.maximum(sstep(1.0, .86, wu), sstep(.3, 2, past)) * min(1, k * 1.2)
            floor = (R * 1.03 + thick) * min(1, k * 2)
            lid = out * near * np.clip(wu + wl, 0, 1) ** .3 * sstep(1.6, 0, past)
            for i in range(30 if len(v) < 1e5 else 90):
                v = self.even(v, iron, 1)
                if i % 5 == 4:
                    o = v - self.ball[s]
                    d = np.linalg.norm(o, axis=1)
                    v += o * (np.maximum(floor - d, 0) / np.maximum(d, 1) * lid)[:, None]
        return v

    def rest(self, right, left, low=.45):
        """Let the lids rest partly closed; low is where they would meet, from the lower edge."""
        self.awake = self.v.copy()                                     # lashes are planted on open lids
        for s, k in (('r', right), ('l', left)):
            if k:
                self.v = self.shut(k, s, low)
        return self

    def seat(self, gap=.12):
        """Lay the lid edges against the balls: nothing that faces outward may sink in, and the rim closes up to the ball."""
        for s in 'rl':
            p = self.v - self.ball[s]
            d = np.linalg.norm(p, axis=1)
            R = self.R[s]
            near = (d < R * 1.35) & (p[:, 1] > -R * .3)
            self.v[near] += (unit(p) * np.maximum(R + gap - d, 0)[:, None])[near]
        return self

    # -- expressions, each returns displacement -----------------------------------------------------

    def open_jaw(self, deg):
        """Swing the jaw about the hinge in front of the ears; lips stretch, the chin goes down and back."""
        o = np.array([0, -62, -22.0])
        a = -np.radians(deg) * self.jaw
        q = self.v - o
        y = q[:, 1] * np.cos(a) - q[:, 2] * np.sin(a)
        z = q[:, 1] * np.sin(a) + q[:, 2] * np.cos(a)
        d = np.stack([np.zeros(len(a)), y - q[:, 1], z - q[:, 2]], 1)
        d[:, 0] -= np.tanh(self.C[:, 0] / 8) * self.near((27, 12, -69), (14, 16, 14)) * deg * .10
        return d

    def field(self, *moves):
        """Sum of move/puff/turn brushes as a displacement, leaving the face as it was."""
        keep = self.v
        self.v = keep.copy()
        for name, *a in moves:
            getattr(self, name)(*a)
        d, self.v = self.v - keep, keep
        return d

    def expressions(self):
        S = {}
        S['mouth_open'] = self.open_jaw(self.JAW)
        S['mouth_o'] = self.open_jaw(self.JAW * .41) + self.field(('move', (24, 14, -69), (24, 26, 20), (-8.5, 3.5, 0)), ('move', (0, 30, -70), (24, 24, 17), (0, 4.5, 0)))
        S['smile'] = self.field(('move', (27, 14, -68), (25, 28, 22), (5.5, -2.5, 5.5)), ('move', (44, 8, -40), (26, 26, 22), (1.5, 1.5, 3.5)), ('puff', (42, 12, -34), (22, 26, 18), 2.2),
                                ('move', (33, 14, -13), (22, 20, 9), (0, .4, 1.8)), ('move', (0, 32, -64), (18, 20, 9), (0, -1.6, 1.2)))
        S['sad'] = self.field(('move', (27, 14, -70), (22, 26, 18), (-.5, 0, -4.5)), ('move', (14, 24, 20), (18, 26, 16), (-1.5, 1, 5.0)), ('move', (0, 30, -84), (22, 22, 12), (0, 1.2, 2.0)))
        S['blink_r'], S['blink_l'] = [self.shut(1, s) - self.v for s in 'rl']
        S['eyes_wide'] = self.shut(-.24, 'r') + self.shut(-.24, 'l') - 2 * self.v + self.field(('move', (33, 18, 22), (30, 26, 18), (0, 0, 2.5)))
        S['brow_up'] = self.field(('move', (30, 20, 24), (36, 34, 24), (0, .4, 6.0)), ('move', (0, 24, 34), (40, 34, 26), (0, 0, 2.5)))
        S['brow_down'] = self.field(('move', (14, 24, 20), (24, 28, 20), (-3.0, 1.8, -4.0)), ('move', (38, 16, 20), (22, 26, 16), (0, 1.0, -2.5)), ('puff', (0, 26, 14), (12, 20, 12), 1.0))
        S['press'] = self.field(('move', (0, 30, -64), (30, 22, 9), (0, -2.0, -1.2)), ('move', (0, 30, -76), (30, 22, 9), (0, -2.0, 1.6)), ('move', (27, 12, -69), (14, 18, 12), (1.0, -1.5, -.5)))
        return S


def eyeball(centre, R, gaze=(0, 0), iris=(.10, .20, .24), n=96, rings=70, pupil=.42, limbus=.47, seed=1):
    """A finely divided ball for clay pictures, painted per point. gaze in degrees (to the person's right, up)."""
    th = np.linspace(0, np.pi * .72, rings)
    ph = np.arange(n) / n * 2 * np.pi
    T, P = np.meshgrid(th, ph, indexing='ij')
    k = R * (1 + .05 * (1 - sstep(.28, .52, T)))
    v = np.stack([np.sin(T) * np.cos(P) * k, np.cos(T) * k, np.sin(T) * np.sin(P) * k], -1).reshape(-1, 3)
    i, j = np.meshgrid(np.arange(rings - 1), np.arange(n), indexing='ij')
    a, b, c, d = i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j
    t = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])
    col = eye_paint(T.reshape(-1) , P.reshape(-1), iris, pupil, limbus, seed)
    gx, gz = np.radians(gaze[0]), np.radians(gaze[1])
    Rz = np.array([[np.cos(gx), np.sin(gx), 0], [-np.sin(gx), np.cos(gx), 0], [0, 0, 1]])
    Rx = np.array([[1, 0, 0], [0, np.cos(gz), -np.sin(gz)], [0, np.sin(gz), np.cos(gz)]])
    v = v @ (Rz @ Rx).T + centre
    return dict(v=v, t=t, col=col, rough=.13, sss=.15)


def eye_paint(th, ph, iris, pupil=.42, limbus=.47, seed=1):
    """Colour of the eye by angle from its pole (radians) and turn."""
    rng = np.random.default_rng(seed)
    r = th / limbus
    fib = sum(rng.uniform(.4, 1) * np.sin(ph * k + rng.uniform(0, 6) + 2.0 * np.sin(r * 3 + k)) for k in (17, 29, 43, 61)) / 4
    c = np.array(iris)[None] * (1 + .55 * fib[:, None] * sstep(pupil, .6, r)[:, None])
    c = c * (.65 + .75 * sstep(.95, .45, r)[:, None])
    warm = np.array(iris) * .9 + np.array([.035, .018, .004])
    c = c + warm * (sstep(pupil + .30, pupil + .05, r) * (.7 + .3 * fib))[:, None]
    c = c * (1 - .86 * sstep(.80, 1.0, r)[:, None])                     # dark limbal ring
    c = c * sstep(pupil - .03, pupil + .05, r)[:, None] + .002
    white = np.array([.47, .405, .36]) * (1 - .16 * sstep(1.2, 2.6, r)[:, None])
    vein = sum(np.exp(-((np.sin(ph * k / 2 + rng.uniform(0, 6) + .5 * np.sin(r * 5 + k))) / .035) ** 2) for k in (3, 5, 7, 8)) * sstep(1.35, 2.5, r)
    white = white * (1 - np.clip(vein, 0, 1)[:, None] * np.array([.06, .34, .36]))
    m = sstep(.95, 1.08, r)[:, None]
    lid = sstep(.02, .44, np.sin(th) * np.sin(ph)) * .52 + sstep(-.30, -.55, np.sin(th) * np.sin(ph)) * .20      # the lids and lashes shade the ball
    return (np.clip(c, 0, 1) * (1 - m) + white * m) * (1 - lid[:, None] * np.array([.92, 1.0, 1.04]))
