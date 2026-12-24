"""Signed distance modelling in numpy: noise, primitives, blended scenes, meshing.

Everything a creature is made of is a function of position, so the same scene
gives the game mesh, per-texel normals, material masks and skin weights.
"""
import mmap
import os
import numpy as np
from concurrent.futures import ThreadPoolExecutor

F = np.float32
POOL = ThreadPoolExecutor(8)
CHUNK = 60000


def shared(shape, dtype=F):
    """Array that forked children can write into."""
    n = max(int(np.prod(shape)) * np.dtype(dtype).itemsize, 1)
    return np.frombuffer(mmap.mmap(-1, n), dtype, int(np.prod(shape))).reshape(shape)


def forked(jobs, fn, workers=8):
    """Run fn(job) for every job in forked processes; results must go to shared arrays."""
    jobs = list(jobs)
    if len(jobs) < 2 * workers:
        for x in jobs:
            fn(x)
        return
    pids = []
    for w in range(workers):
        pid = os.fork()
        if pid == 0:
            code = 1
            try:
                for x in jobs[w::workers]:
                    fn(x)
                code = 0
            finally:
                os._exit(code)
        pids.append(pid)
    if any([os.waitpid(p, 0)[1] for p in pids]):
        raise RuntimeError('a worker failed')


def par(fn, *arrs):
    """Run fn over row chunks of the arrays in threads and stitch the results."""
    n = len(arrs[0])
    if n <= CHUNK:
        return fn(*arrs)
    parts = [slice(i, i + CHUNK) for i in range(0, n, CHUNK)]
    res = list(POOL.map(lambda s: fn(*[None if a is None else a[s] for a in arrs]), parts))
    if isinstance(res[0], tuple):
        return tuple(np.concatenate(r) for r in zip(*res))
    return np.concatenate(res)


# --- noise -------------------------------------------------------------------

def _hash(x, y, z, seed):
    h = (x.astype(np.uint32) * np.uint32(374761393) + y.astype(np.uint32) * np.uint32(668265263)
         + z.astype(np.uint32) * np.uint32(2147483647) + np.uint32((seed * 1274126177) & 0xFFFFFFFF))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    return h ^ (h >> np.uint32(16))


def noise(P, freq=1.0, seed=0):
    """Gradient noise, about -1..1."""
    p = P * F(freq) if np.isscalar(freq) else P * np.asarray(freq, F)
    i = np.floor(p)
    f = p - i
    i = i.astype(np.int64)
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = np.zeros(len(P), F)
    for cx in (0, 1):
        wx = u[:, 0] if cx else 1 - u[:, 0]
        for cy in (0, 1):
            wy = u[:, 1] if cy else 1 - u[:, 1]
            for cz in (0, 1):
                wz = u[:, 2] if cz else 1 - u[:, 2]
                h = _hash(i[:, 0] + cx, i[:, 1] + cy, i[:, 2] + cz, seed)
                g = ((h & 255).astype(F) / 127.5 - 1) * (f[:, 0] - cx)
                g += (((h >> 8) & 255).astype(F) / 127.5 - 1) * (f[:, 1] - cy)
                g += (((h >> 16) & 255).astype(F) / 127.5 - 1) * (f[:, 2] - cz)
                out += wx * wy * wz * g
    return out * F(1.35)


def fbm(P, freq=1.0, octaves=4, gain=0.5, seed=0):
    f = np.asarray(freq, F)
    out = np.zeros(len(P), F)
    a, tot = 1.0, 0.0
    for o in range(octaves):
        out += F(a) * noise(P, f * F(2.03 ** o), seed + o * 17)
        tot += a
        a *= gain
    return out / F(tot)


def ridged(P, freq=1.0, octaves=3, gain=0.5, seed=0):
    """Thin raised creases, 0..1 with 1 on the crease."""
    f = np.asarray(freq, F)
    out = np.zeros(len(P), F)
    a, tot = 1.0, 0.0
    for o in range(octaves):
        out += F(a) * (1 - np.minimum(np.abs(noise(P, f * F(2.03 ** o), seed + o * 17)) * 2.2, 1))
        tot += a
        a *= gain
    return out / F(tot)


def worley(P, freq=1.0, seed=0, jitter=0.9):
    """Returns nearest distance, second nearest and a 0..1 id per cell."""
    p = P * np.asarray(freq, F)
    i = np.floor(p)
    f = p - i
    i = i.astype(np.int64)
    f1 = np.full(len(P), 9, F)
    f2 = np.full(len(P), 9, F)
    cid = np.zeros(len(P), F)
    for cx in (-1, 0, 1):
        for cy in (-1, 0, 1):
            for cz in (-1, 0, 1):
                h = _hash(i[:, 0] + cx, i[:, 1] + cy, i[:, 2] + cz, seed)
                dx = cx + 0.5 + ((h & 255).astype(F) / 255 - 0.5) * F(jitter) - f[:, 0]
                dy = cy + 0.5 + (((h >> 8) & 255).astype(F) / 255 - 0.5) * F(jitter) - f[:, 1]
                dz = cz + 0.5 + (((h >> 16) & 255).astype(F) / 255 - 0.5) * F(jitter) - f[:, 2]
                d = np.sqrt(dx * dx + dy * dy + dz * dz)
                near = d < f1
                f2 = np.where(near, f1, np.minimum(f2, d))
                cid = np.where(near, (h >> 24).astype(F) / 255, cid)
                f1 = np.where(near, d, f1)
    return f1, f2, cid


def sstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if getattr(b, 'ndim', 0) == 2 or getattr(a, 'ndim', 0) == 2 or np.ndim(b) == 1 and np.ndim(t) == 1 and len(b) == 3:
        t = np.asarray(t)[..., None]
    return a * (1 - t) + np.asarray(b, F) * t


# --- vectors and curves --------------------------------------------------------

def V(*a):
    return np.array(a[0] if len(a) == 1 else a, F)


def unit(v):
    v = np.asarray(v, F)
    return v / max(np.linalg.norm(v), 1e-9)


def crom(pts, n=12, extra=None):
    """Centripetal-ish Catmull-Rom through points; returns n+1 samples at even arc length."""
    pts = np.asarray(pts, np.float64)
    if len(pts) == 2:
        t = np.linspace(0, 1, n + 1)[:, None]
        return (pts[0] * (1 - t) + pts[1] * t).astype(F)
    p = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, 16, endpoint=False):
            a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                              + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    out = np.array(out)
    # Resample evenly by control parameter so radii given per control point stay in step.
    s = np.linspace(0, len(out) - 1, n + 1)
    i = np.minimum(s.astype(int), len(out) - 2)
    f = (s - i)[:, None]
    return (out[i] * (1 - f) + out[i + 1] * f).astype(F)


def interp(vals, n):
    """Smoothly resample control values to n+1 samples."""
    v = np.asarray(vals, np.float64)
    if v.ndim == 0:
        return np.full(n + 1, v, F)
    return crom(np.stack([v, v * 0, v * 0], 1), n)[:, 0]


def frames(pts, up=(0, 0, 1)):
    """Tangent, side and normal per sample; normal leans to `up`."""
    pts = np.asarray(pts, F)
    t = np.gradient(pts, axis=0)
    t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    up = np.broadcast_to(np.asarray(up, F), pts.shape).copy()
    side = np.cross(t, up)
    bad = np.linalg.norm(side, axis=1) < 1e-3
    side[bad] = np.cross(t[bad], V(0.3, 1, 0.1))
    side /= np.linalg.norm(side, axis=1, keepdims=True)
    return t, side, np.cross(side, t)


# --- primitives ------------------------------------------------------------------

class Prim:
    """One shape. `d(P)` is distance; `bone` is a bone name or a chain of names."""
    k = 0.02
    op = 'add'
    disp = None
    amp = 0.0
    detail = 0.0

    def setup(self, lo, hi, mat=None, bone=None, k=0.02, op='add', disp=None, amp=0.0, detail=0.0, w=1.0):
        self.lo, self.hi = np.asarray(lo, F) - amp, np.asarray(hi, F) + amp
        self.mat, self.bone, self.k, self.op = mat, bone, k, op
        self.disp, self.amp, self.detail, self.w = disp, amp, detail, w
        return self

    def boxdist(self, lo, hi):
        return float(np.linalg.norm(np.maximum(0, np.maximum(self.lo - hi, lo - self.hi))))

    def spine(self):
        """Capsules (start, end, radius) that contain the shape, or None to use only the box."""
        return None


class Tube(Prim):
    """Tapering tube through control points. flat=(side, normal) squashes the section.

    disp(t, th, P) returns extra height in metres; t runs 0..1, th is the angle from the normal.
    """

    def __init__(self, pts, r, n=8, flat=None, up=(0, 0, 1), curve=True, **kw):
        pts = np.asarray(pts, F)
        self.p = crom(pts, n) if curve else pts
        n = len(self.p) - 1
        self.r = np.maximum(interp(r, n), 5e-4)
        self.flat = None if flat is None else (interp(flat[0], n), interp(flat[1], n))
        self.t, self.side, self.nor = frames(self.p, up)
        rr = self.r * (1 if self.flat is None else np.maximum(1, np.maximum(*self.flat)))
        self.setup((self.p - rr[:, None]).min(0), (self.p + rr[:, None]).max(0), **kw)

    def _bounds(self, c, R):
        a, ab = self.p[:-1], self.p[1:] - self.p[:-1]
        t = np.clip(((c - a) * ab).sum(1) / np.maximum((ab * ab).sum(1), 1e-12), 0, 1)
        l = np.linalg.norm(c - a - t[:, None] * ab, axis=1)
        big, small = 1.0, 1.0
        if self.flat is not None:
            big = max(1.0, float(np.max(self.flat[0])), float(np.max(self.flat[1])))
            small = min(1.0, float(np.min(self.flat[0])), float(np.min(self.flat[1])))
        rr = np.stack([self.r[:-1], self.r[1:]])
        return l - R - rr.max(0) * big - self.amp, l + R - rr.min(0) * small

    def spine(self):
        big = 1.0 if self.flat is None else max(1.0, float(np.max(self.flat[0])), float(np.max(self.flat[1])))
        return self.p[:-1], self.p[1:], np.maximum(self.r[:-1], self.r[1:]) * big + self.amp

    def d(self, P):
        n = len(self.p) - 1
        best = np.full(len(P), 1e9, F)
        lo, hi = P.min(0), P.max(0)
        low, high = self._bounds((lo + hi) / 2, float(np.linalg.norm(hi - lo)) / 2)
        use = np.flatnonzero(low <= high.min() + 0.01)
        bt = np.zeros(len(P), F) if self.disp else None
        bx = np.zeros(len(P), F) if self.disp else None
        by = np.zeros(len(P), F) if self.disp else None
        for i in use:
            a = self.p[i]
            ab = self.p[i + 1] - a
            v = P - a
            t = np.clip(v @ ab / max(float(ab @ ab), 1e-12), 0, 1)
            q = v - t[:, None] * ab
            r = self.r[i] + (self.r[i + 1] - self.r[i]) * t
            if self.flat is not None or self.disp:
                s = self.side[i] + (self.side[i + 1] - self.side[i]) * 0.5
                m = self.nor[i] + (self.nor[i + 1] - self.nor[i]) * 0.5
                x, y = q @ s, q @ m
            if self.flat is None:
                d = np.sqrt((q * q).sum(1)) - r
            else:
                fa = self.flat[0][i] + (self.flat[0][i + 1] - self.flat[0][i]) * t
                fb = self.flat[1][i] + (self.flat[1][i + 1] - self.flat[1][i]) * t
                z = q @ self.t[i]
                xx, yy = x / fa, y / fb
                l = np.sqrt(xx * xx + yy * yy + z * z)
                g = np.sqrt((xx / fa) ** 2 + (yy / fb) ** 2 + z * z)
                d = (l - r) * l / np.maximum(g, 1e-6)
            near = d < best
            best = np.where(near, d, best)
            if self.disp:
                bt = np.where(near, (i + t) / n, bt)
                bx = np.where(near, x, bx)
                by = np.where(near, y, by)
        if self.disp:
            best = best - self.disp(bt, np.arctan2(bx, by), P).astype(F)
        return best


def rot(rx=0, ry=0, rz=0):
    """Rotation matrix from degrees, applied x then y then z."""
    a, b, c = np.radians([rx, ry, rz])
    X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (Z @ Y @ X).astype(F)


def look(fwd, up=(0, 0, 1)):
    """Matrix whose local +Y is fwd and +Z leans to up."""
    y = unit(fwd)
    x = np.cross(y, unit(up))
    x = unit(x)
    return np.stack([x, y, np.cross(x, y)], 1).astype(F)


class Local(Prim):
    """Shape in its own frame: centre c, rotation R."""

    def place(self, c, R, reach, **kw):
        self.c = np.asarray(c, F)
        self.R = np.eye(3, dtype=F) if R is None else np.asarray(R, F)
        e = np.abs(self.R) @ np.asarray(reach, F)
        self.setup(self.c - e, self.c + e, **kw)

    def q(self, P):
        return (P - self.c) @ self.R

    def d(self, P):
        q = self.q(P)
        d = self.f(q)
        if self.disp:
            d = d - self.disp(q, P).astype(F)
        return d


def d_ell(q, r):
    a = q / r
    k0 = np.sqrt((a * a).sum(1))
    b = a / r
    k1 = np.sqrt((b * b).sum(1))
    return np.where(k0 < 0.05, -np.min(r), k0 * (k0 - 1) / np.maximum(k1, 1e-6)).astype(F)


class Ell(Local):
    def __init__(self, c, r, R=None, **kw):
        self.r = np.broadcast_to(np.asarray(r, F), 3).copy()
        self.place(c, R, self.r, **kw)

    def f(self, q):
        return d_ell(q, self.r)


class Shell(Local):
    """Ellipsoid shell of half-thickness th, kept where cut(q) < 0."""

    def __init__(self, c, r, R=None, th=0.01, cut=None, soft=0.008, **kw):
        self.r = np.broadcast_to(np.asarray(r, F), 3).copy()
        self.th, self.cut, self.soft = th, cut, soft
        self.place(c, R, self.r + th * 2, **kw)

    def f(self, q):
        th = self.th(q) if callable(self.th) else self.th
        d = np.abs(d_ell(q, self.r)) - th
        return smax(d, self.cut(q), self.soft)


class Box(Local):
    def __init__(self, c, half, R=None, r=0.01, **kw):
        self.h, self.r = np.asarray(half, F), r
        self.place(c, R, self.h, **kw)

    def f(self, q):
        a = np.abs(q) - (self.h - self.r)
        return np.sqrt((np.maximum(a, 0) ** 2).sum(1)) + np.minimum(a.max(1), 0) - self.r


class Cyl(Local):
    """Rounded cylinder or cone along local Z."""

    def __init__(self, c, rad, half, R=None, r=0.005, rad2=None, **kw):
        self.a, self.b = rad, rad if rad2 is None else rad2
        self.h, self.r = half, r
        m = max(self.a, self.b)
        self.place(c, R, (m, m, half), **kw)

    def f(self, q):
        l = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2)
        t = np.clip(q[:, 2] / self.h * 0.5 + 0.5, 0, 1)
        x = l - (self.a + (self.b - self.a) * t) + self.r
        y = np.abs(q[:, 2]) - self.h + self.r
        return np.sqrt(np.maximum(x, 0) ** 2 + np.maximum(y, 0) ** 2) + np.minimum(np.maximum(x, y), 0) - self.r


class Torus(Local):
    def __init__(self, c, R0, r, R=None, **kw):
        self.R0, self.r = R0, r
        self.place(c, R, (R0 + r, R0 + r, r), **kw)

    def f(self, q):
        l = np.sqrt(q[:, 0] ** 2 + q[:, 1] ** 2) - self.R0
        return np.sqrt(l * l + q[:, 2] ** 2) - self.r


class Fn(Local):
    """Any distance function of local coordinates."""

    def __init__(self, fn, c, reach, R=None, **kw):
        self.f = fn
        self.place(c, R, reach, **kw)


class Mirror(Prim):
    def __init__(self, p):
        self.src = p
        flip = lambda b: b if b is None else flipname(b) if isinstance(b, str) else [flipname(x) for x in b]
        lo, hi = p.lo.copy(), p.hi.copy()
        lo[0], hi[0] = -p.hi[0], -p.lo[0]
        self.lo, self.hi = lo, hi
        self.mat, self.bone, self.k, self.op = p.mat, flip(p.bone), p.k, p.op
        self.detail, self.w = p.detail, p.w

    def d(self, P):
        return self.src.d(P * V(-1, 1, 1))

    def spine(self):
        q = self.src.spine()
        return q and (q[0] * V(-1, 1, 1), q[1] * V(-1, 1, 1), q[2])


class Scaled(Prim):
    """A shape scaled by s about the point c."""

    def __init__(self, p, s, c):
        self.src, self.s, self.c = p, F(s), V(c)
        self.lo, self.hi = (p.lo - self.c) * self.s + self.c, (p.hi - self.c) * self.s + self.c
        self.mat, self.bone, self.k, self.op = p.mat, p.bone, p.k * s, p.op
        self.detail, self.w = p.detail, p.w

    def d(self, P):
        return self.src.d((P - self.c) / self.s + self.c) * self.s

    def spine(self):
        q = self.src.spine()
        return q and ((q[0] - self.c) * self.s + self.c, (q[1] - self.c) * self.s + self.c, q[2] * self.s)


def flipname(b):
    return b[:-2] + '_l' if b.endswith('_r') else b[:-2] + '_r' if b.endswith('_l') else b


def smax(a, b, k):
    h = np.maximum(1 - np.abs(a - b) / k, 0)
    return np.maximum(a, b) + h * h * k * 0.25


class Scene:
    """Ordered list of shapes blended into one surface."""

    def __init__(self, mats):
        self.mats = mats
        self.prims = []
        self.warp = None  # optional final displacement(P, d) in metres, applied near the surface

    def add(self, *prims, mirror=False):
        for p in prims:
            if isinstance(p.mat, str):
                m = np.zeros(len(self.mats), F)
                m[self.mats.index(p.mat)] = 1
                p.mat = m
            elif isinstance(p.mat, dict):
                m = np.zeros(len(self.mats), F)
                for n, w in p.mat.items():
                    m[self.mats.index(n)] = w
                p.mat = m
            self.prims.append(p)
            if mirror:
                self.prims.append(Mirror(p))

    def _block(self, P, prims, mat):
        d = np.full(len(P), 10, F)
        M = np.zeros((len(P), len(self.mats)), F) if mat else None
        for p in prims:
            e = p.d(P)
            k = F(max(p.k, 1e-5))
            if p.op == 'paint':
                if mat:
                    w = (1 - sstep(-k, k, e))[:, None] * p.w
                    M = M * (1 - w) + p.mat * w
                continue
            if p.op == 'cut':
                h = np.maximum(1 - np.abs(d + e) / k, 0)
                if mat and p.mat is not None:
                    w = np.where(-e > d, 1 - h * h * 0.5, h * h * 0.5)[:, None]
                    M = M * (1 - w) + p.mat * w
                d = np.maximum(d, -e) + h * h * k * 0.25
                continue
            h = np.maximum(1 - np.abs(d - e) / k, 0)
            s = h * h
            if mat:
                w = np.where(e < d, 1 - s * 0.5, s * 0.5)[:, None]
                M = M * (1 - w) + p.mat * w
            d = np.minimum(d, e) - s * k * 0.25
        if self.warp is not None:
            d = d - self.warp(P, M)
        return (d, M) if mat else d

    def _index(self):
        """Flat arrays so that a block can be tested against every shape at once."""
        A, B, r, start = [], [], [], [0]
        for p in self.prims:
            q = p.spine()
            if q is None:
                q = (((p.lo + p.hi) / 2)[None], ((p.lo + p.hi) / 2)[None], V([1e9]))
            A.append(q[0]); B.append(q[1]); r.append(q[2])
            start.append(start[-1] + len(q[0]))
        self.ix = (len(self.prims), np.stack([p.lo for p in self.prims]), np.stack([p.hi for p in self.prims]),
                   np.array([p.k for p in self.prims], F), np.concatenate(A), np.concatenate(B) - np.concatenate(A),
                   np.concatenate(r), np.array(start[:-1]))

    def near(self, lo, hi, band):
        _, L, H, k, a, ab, r, start = self.ix
        box = np.linalg.norm(np.maximum(0, np.maximum(L - hi, lo - H)), axis=1)
        c, R = (lo + hi) / 2, float(np.linalg.norm(hi - lo)) / 2
        t = np.clip(((c - a) * ab).sum(1) / np.maximum((ab * ab).sum(1), 1e-12), 0, 1)
        low = np.linalg.norm(c - a - t[:, None] * ab, axis=1) - R - r
        low = np.minimum.reduceat(low, start)
        return [self.prims[i] for i in np.flatnonzero((box < band + k) & (low < band + k))]

    def eval(self, P, mat=False, band=0.04, cell=0.09):
        """Distance (and materials) at points close to the surface."""
        P = np.ascontiguousarray(P, F)
        ijk = np.floor(P / cell).astype(np.int64)
        ijk -= ijk.min(0)
        n = ijk.max(0) + 1
        key = (ijk[:, 0] * n[1] + ijk[:, 1]) * n[2] + ijk[:, 2]
        order = np.argsort(key, kind='stable')
        cuts = np.flatnonzero(np.diff(key[order])) + 1
        groups = np.split(order, cuts)
        big_ = len(P) > 4000
        d = shared(len(P)) if big_ else np.empty(len(P), F)
        M = (shared if big_ else np.empty)((len(P), len(self.mats)), F) if mat else None
        self._index()

        def run(g):
            Q = P[g]
            r = self._block(Q, self.near(Q.min(0), Q.max(0), band), mat)
            if mat:
                d[g], M[g] = r
            else:
                d[g] = r
        if big_:
            forked(groups, run)
        else:
            for g in groups:
                run(g)
        return (d, M) if mat else d

    def normal(self, P, eps=0.0015):
        """Unit gradient and mean curvature (positive on ridges)."""
        K = V([[1, -1, -1], [-1, -1, 1], [-1, 1, -1], [1, 1, 1]])
        g = np.zeros_like(P, F)
        s = np.zeros(len(P), F)
        for k in K:
            e = self.eval(P + k * F(eps))
            g += k * e[:, None]
            s += e
        g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
        return g, s

    def curvature(self, P, eps=0.008):
        return self.normal(P, eps)[1] / F(eps * eps * 6)

    def mesh(self, voxel=0.008, block=24):
        """Points and triangles of the zero surface."""
        import openvdb
        lo = np.min([p.lo for p in self.prims if p.op == 'add'], 0) - 4 * voxel
        hi = np.max([p.hi for p in self.prims if p.op == 'add'], 0) + 4 * voxel
        n = np.ceil((hi - lo) / voxel).astype(int) + 1
        band = 3 * voxel
        G = shared(n)
        G[:] = band
        self._index()
        ax = [lo[i] + np.arange(n[i], dtype=F) * voxel for i in range(3)]

        def run(o):
            s = tuple(slice(o[i], min(o[i] + block, n[i])) for i in range(3))
            a = [ax[i][s[i]] for i in range(3)]
            prims = self.near(V([x[0] for x in a]), V([x[-1] for x in a]), band)
            if not any(p.op == 'add' for p in prims):
                return
            P = np.stack(np.meshgrid(*a, indexing='ij'), -1).reshape(-1, 3)
            G[s] = np.clip(self._block(P, prims, False), -band, band).reshape([len(x) for x in a])
        forked([(i, j, k) for i in range(0, n[0], block) for j in range(0, n[1], block)
                            for k in range(0, n[2], block)], run)
        g = openvdb.FloatGrid(band)
        g.copyFromArray(G)
        pts, quads = g.convertToQuads(0.0)
        return pts.astype(F) * F(voxel) + lo.astype(F), quads.astype(np.int64)

    def bone_weights(self, P, bones, segs, tau=0.03, tau2=0.012):
        """Weights over `bones` from which shapes lie nearest and where along their chain."""
        prims = [p for p in self.prims if p.op == 'add' and p.bone is not None]
        D = np.stack(list(POOL.map(lambda p: p.d(P), prims)), 1)
        D = np.maximum(D, 0) + np.maximum(-D, 0) * 0.0
        A = np.exp(-(D - D.min(1, keepdims=True)) / tau2)
        W = np.zeros((len(P), len(bones)), F)
        for j, p in enumerate(prims):
            if A[:, j].max() < 1e-4:
                continue
            if isinstance(p.bone, str):
                W[:, bones.index(p.bone)] += A[:, j]
                continue
            W += A[:, j:j + 1] * chain_weights(P, p.bone, bones, segs, tau)
        return W / np.maximum(W.sum(1, keepdims=True), 1e-9)

    def dominant(self, P):
        prims = [p for p in self.prims if p.op == 'add' and p.bone is not None]
        D = np.stack(list(POOL.map(lambda p: p.d(P), prims)), 1)
        return prims, D.argmin(1)


def segdist(P, a, b):
    ab = b - a
    t = np.clip((P - a) @ ab / max(float(ab @ ab), 1e-12), 0, 1)
    return np.linalg.norm(P - a - t[:, None] * ab, axis=1)


def chain_weights(P, chain, bones, segs, tau):
    """Soft choice of the closest bone of a chain. A name may carry its own softness: ('hand_r', .01)."""
    D = np.stack([segdist(P, *segs[b]) for b in chain], 1)
    e = np.exp(-(D - D.min(1, keepdims=True)) / tau)
    e /= e.sum(1, keepdims=True)
    W = np.zeros((len(P), len(bones)), F)
    for i, b in enumerate(chain):
        W[:, bones.index(b)] += e[:, i]
    return W


# --- anatomy helpers ----------------------------------------------------------------

def muscle(a, b, r, bow=(0, 0, 0), ends=0.35, mat='flesh', n=7, peak=0.45, via=None, **kw):
    """A belly between two attachments, bowed sideways by `bow`."""
    a, b = V(a), V(b)
    pts = [a] + ([V(v) for v in via] if via is not None else [a + (b - a) * F(peak) + V(bow)]) + [b]
    p = crom(pts, n)
    t = np.linspace(0, 1, n + 1)
    s = t ** (np.log(0.5) / np.log(peak))
    rad = r * (ends + (1 - ends) * np.sin(np.pi * s) ** 0.8)
    q = Tube(p, 0.01, curve=False, mat=mat, **kw)
    q.r = rad.astype(F)
    fl = 1 if q.flat is None else float(max(np.max(q.flat[0]), np.max(q.flat[1]), 1))
    q.lo, q.hi = p.min(0) - r * fl - q.amp, p.max(0) + r * fl + q.amp
    return q


def lames(n, h, t0=0.0, t1=1.0, back=True, spread=2.0, soft=0.12):
    """Overlapping armour segments along a tube, on its outer side."""
    def f(t, th, P):
        s = np.clip((t - t0) / (t1 - t0), 0, 1) * n
        x = s - np.floor(s)
        prof = sstep(0, 1 - soft, x) * (1 - sstep(1 - soft, 1, x))
        side = sstep(spread + 0.25, spread - 0.25, np.abs(th)) if back else 1
        return h * (0.35 + 0.65 * prof) * side * ((t > t0) & (t < t1))
    return f
