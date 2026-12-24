"""Sculpt with signed distance fields.

A Part is an ordered list of shapes. It is evaluated once on a voxel grid to get the
surface, then again at the surface points to learn which material each point has.
"""
import numpy as np
import openvdb
from . import noise as nz

F = np.float32
BIG = 0.5


def vec(*a):
    return np.array(a if len(a) > 1 else a[0], F)


def unit(v):
    v = np.asarray(v, F)
    return v / (np.linalg.norm(v) + 1e-12)


def rot(rx=0, ry=0, rz=0):
    """Rotation matrix from degrees, applied X then Y then Z."""
    a, b, c = np.radians([rx, ry, rz])
    X = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
    Y = np.array([[np.cos(b), 0, np.sin(b)], [0, 1, 0], [-np.sin(b), 0, np.cos(b)]])
    Z = np.array([[np.cos(c), -np.sin(c), 0], [np.sin(c), np.cos(c), 0], [0, 0, 1]])
    return (Z @ Y @ X).astype(F)


def frame(z, x_hint=(1, 0, 0)):
    """Matrix whose columns are an orthonormal frame with the given Z axis."""
    z = unit(z)
    x = np.asarray(x_hint, F) - z * np.dot(x_hint, z)
    if np.linalg.norm(x) < 1e-4:
        x = np.array([0, 1, 0], F) - z * z[1]
    x = unit(x)
    return np.stack([x, np.cross(z, x), z], 1).astype(F)


def spline(pts, n=None):
    """Catmull-Rom through points of any dimension; returns n samples."""
    pts = np.asarray(pts, float)
    if len(pts) < 3:
        n = n or 2
        t = np.linspace(0, 1, n)[:, None]
        return pts[0] * (1 - t) + pts[-1] * t
    n = n or 6 * (len(pts) - 1) + 1
    ext = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    out = []
    for u in np.linspace(0, len(pts) - 1, n):
        i = min(int(u), len(pts) - 2)
        t = u - i
        a, b, c, d = ext[i:i + 4]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                          + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


class Op:
    def __init__(self, fn, lo, hi, k, mat, mode, sharp):
        self.fn, self.k, self.mat, self.mode, self.sharp = fn, max(k, 1e-5), mat, mode, sharp
        self.lo, self.hi = np.asarray(lo, F), np.asarray(hi, F)


class Part:
    def __init__(self, name, h=0.003, mats=("flesh",)):
        self.name, self.h, self.mats, self.ops = name, h, list(mats), []
        self.xf = None

    # shapes -----------------------------------------------------------------
    def add(self, fn, lo, hi, k=0.0, mat="flesh", mode="add", sharp=1.0, bump=None):
        """bump = (amplitude, feature size[, seed]) roughens the shape itself."""
        if bump:
            base, (amp, size, *s) = fn, bump
            fn = lambda p: base(p) + amp * nz.fbm(p, size, 3, seed=s[0] if s else 0)
            lo, hi = np.asarray(lo) - amp, np.asarray(hi) + amp
        if mat not in self.mats:
            self.mats.append(mat)
        self.ops.append(Op(fn, lo, hi, k, mat, mode, sharp))
        return self

    def ball(self, c, r, R=None, **kw):
        c = vec(c)
        r = vec(r, r, r) if np.isscalar(r) else vec(r)
        R = np.eye(3, dtype=F) if R is None else R
        ext = np.sqrt(((R * r) ** 2).sum(1))

        def fn(p):
            q = (p - c) @ R
            a = np.sqrt(((q / r) ** 2).sum(1)) + 1e-9
            b = np.sqrt(((q / (r * r)) ** 2).sum(1)) + 1e-9
            return a * (a - 1) / b
        return self.add(fn, c - ext, c + ext, **kw)

    def tube(self, pts, radii, n=None, flat=None, curve=True, **kw):
        """Tapered tube along a spline. flat = (axis, ratio): ratio < 1 squashes along axis."""
        pts = np.asarray(pts, float)
        radii = np.interp(np.linspace(0, 1, len(pts)), np.linspace(0, 1, len(radii)), radii)
        s = np.hstack([pts, radii[:, None]])
        s = spline(s, n) if curve else s
        P, r = s[:, :3].astype(F), np.maximum(s[:, 3], 1e-4).astype(F)
        ax = unit(flat[0]) if flat else None
        st = F(1 / flat[1]) if flat else 1

        def squash(q):
            return q + np.outer(q @ ax, ax) * (st - 1) if flat else q
        Q = squash(P)

        def fn(p):
            q = squash(p)
            out = np.full(len(p), BIG, F)
            for i in range(len(Q) - 1):
                a, ba = Q[i], Q[i + 1] - Q[i]
                l2 = float(ba @ ba) + 1e-12
                pa = q - a
                t = np.clip((pa @ ba) / l2, 0, 1)
                e = pa - t[:, None] * ba
                d = np.sqrt(np.einsum("ij,ij->i", e, e)) - (r[i] + (r[i + 1] - r[i]) * t)
                np.minimum(out, d, out)
            return out * (min(1, flat[1] * 1.6) if flat else 1)
        m = r[:, None]
        return self.add(fn, (P - m).min(0), (P + m).max(0), **kw)

    def box(self, c, half, R=None, rnd=0.005, **kw):
        c, half = vec(c), vec(half)
        R = np.eye(3, dtype=F) if R is None else R
        ext = np.abs(R) @ half + rnd

        def fn(p):
            q = np.abs((p - c) @ R) - half + rnd
            return np.sqrt((np.maximum(q, 0) ** 2).sum(1)) + np.minimum(q.max(1), 0) - rnd
        return self.add(fn, c - ext, c + ext, **kw)

    def shell(self, c, r, R, thick, keep, lip=0.0, **kw):
        """Curved plate: a skin of an ellipsoid where keep(local point) < 0.

        keep works on the local point divided by the radii. lip thickens the rim."""
        c, r = vec(c), vec(r)
        ext = np.sqrt(((R * (r + thick)) ** 2).sum(1))

        def fn(p):
            q = (p - c) @ R
            a = np.sqrt(((q / r) ** 2).sum(1)) + 1e-9
            b = np.sqrt(((q / (r * r)) ** 2).sum(1)) + 1e-9
            d = a * (a - 1) / b
            e = keep(q / r) * r.min()
            t = thick * (0.45 + 0.55 * nz.smooth(0, -0.05, e)) + lip * np.exp(-((e + 0.008) / 0.007) ** 2)
            k = 0.006
            x, y = np.abs(d) - t, e
            h = np.maximum(k - np.abs(x - y), 0) / k
            return np.maximum(x, y) + h * h * k * 0.25
        return self.add(fn, c - ext, c + ext, **kw)

    def grid(self, arr, lo, h, **kw):
        """A ready-made distance grid, for shapes that came from a mesh."""
        lo = vec(lo)
        n = np.array(arr.shape)

        def fn(p):
            g = (p - lo) / h
            i = np.clip(np.floor(g).astype(np.int32), 0, n - 2)
            f = np.clip(g - i, 0, 1).astype(F)
            out = 0
            for a in (0, 1):
                for b in (0, 1):
                    for c in (0, 1):
                        w = ((f[:, 0] if a else 1 - f[:, 0]) * (f[:, 1] if b else 1 - f[:, 1])
                             * (f[:, 2] if c else 1 - f[:, 2]))
                        out = out + w * arr[i[:, 0] + a, i[:, 1] + b, i[:, 2] + c]
            return out
        return self.add(fn, lo, lo + (n - 1) * h, **kw)

    def cut(self, shape, *a, **kw):
        return getattr(self, shape)(*a, mode="cut", **kw)

    def paint(self, mask, mat, lo=(-9, -9, -9), hi=(9, 9, 9)):
        """Change only the material: mask(points) in 0..1."""
        if mat not in self.mats:
            self.mats.append(mat)
        self.ops.append(Op(mask, lo, hi, 0, mat, "paint", 1))
        return self

    def merge(self, other):
        for o in other.ops:
            if o.mat not in self.mats:
                self.mats.append(o.mat)
        self.ops += other.ops
        return self

    # evaluation -------------------------------------------------------------
    @staticmethod
    def _blend(op, d, p):
        e = op.fn(p)
        if op.mode == "cut":
            e = -e
            h = np.clip(0.5 - 0.5 * (d - e) / op.k, 0, 1)
            return d + (e - d) * h + op.k * h * (1 - h), h
        h = np.clip(0.5 + 0.5 * (d - e) / op.k, 0, 1)
        return d + (e - d) * h - op.k * h * (1 - h), h

    def distance(self, lo, dims):
        d = np.full(dims, BIG, F)
        h = self.h
        for op in self.ops:
            if op.mode == "paint":
                continue
            pad = op.k + 3 * h
            a = np.clip(np.floor((op.lo - pad - lo) / h).astype(int), 0, dims)
            b = np.clip(np.ceil((op.hi + pad - lo) / h).astype(int) + 1, 0, dims)
            if (b <= a).any():
                continue
            ax = [(lo[i] + np.arange(a[i], b[i]) * h).astype(F) for i in range(3)]
            block = d[a[0]:b[0], a[1]:b[1], a[2]:b[2]]
            # Slabs keep memory in check.
            step = max(1, int(3e6 / (block.shape[1] * block.shape[2] + 1)))
            for s in range(0, block.shape[0], step):
                sub = block[s:s + step]
                g = np.stack(np.meshgrid(ax[0][s:s + step], ax[1], ax[2], indexing="ij"), -1).reshape(-1, 3)
                sub[...] = self._blend(op, sub.reshape(-1), g)[0].reshape(sub.shape)
        return d

    def weights(self, p):
        """Material weights (N, len(mats)) at surface points."""
        d = np.full(len(p), BIG, F)
        w = np.zeros((len(p), len(self.mats)), F)
        for op in self.ops:
            pad = op.k + 3 * self.h
            sel = np.nonzero(((p > op.lo - pad) & (p < op.hi + pad)).all(1))[0]
            if not len(sel):
                continue
            if op.mode == "paint":
                h = np.clip(op.fn(p[sel]), 0, 1)
            else:
                d[sel], h = self._blend(op, d[sel], p[sel])
                if op.sharp > 1:
                    h = np.clip((h - 0.5) * op.sharp + 0.5, 0, 1)
            w[sel] *= (1 - h)[:, None]
            w[sel, self.mats.index(op.mat)] += h
        return w / np.maximum(w.sum(1, keepdims=True), 1e-6)

    def surface(self):
        """Returns (vertices, quads, material weights)."""
        solid = [o for o in self.ops if o.mode == "add"]
        pad = 5 * self.h
        lo = np.min([o.lo - o.k * 0.3 for o in solid], 0) - pad
        hi = np.max([o.hi + o.k * 0.3 for o in solid], 0) + pad
        dims = np.ceil((hi - lo) / self.h).astype(int) + 1
        d = self.distance(lo, tuple(dims))
        g = openvdb.FloatGrid(BIG)
        g.copyFromArray(d, tolerance=0)
        v, q = g.convertToQuads(0.0)
        v = (v * self.h + lo).astype(F)
        return v, q[:, ::-1].astype(np.int32), self.weights(v)


def from_mesh(v, tris, h, band=6):
    """Dense distance grid from a closed triangle mesh."""
    lo = v.min(0) - (band + 2) * h
    dims = np.ceil((v.max(0) - lo) / h).astype(int) + band + 2
    g = openvdb.FloatGrid.createLevelSetFromPolygons(
        ((v - lo) / h).astype(np.float64), triangles=tris.astype(np.uint32), halfWidth=band)
    a = np.full(tuple(dims), band, F)
    g.copyToArray(a)
    return a * h, lo
