"""Small mesh toolkit: bevelled boxes, lathes, tubes, prisms and noise-shaped rocks in numpy.

Every vertex carries masks as colour: R edge wear, G grime, B wetness, A cavity (1 = open).
Materials are looked up by name in Godot, `res://world/materials/library.gd`.
"""
import math

import numpy as np

import field


def yaw_matrix(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def euler(x=0, y=0, z=0):
    """Rotation about x, then z, then y (degrees)."""
    a, b = math.radians(x), math.radians(z)
    rx = np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]])
    rz = np.array([[math.cos(b), -math.sin(b), 0], [math.sin(b), math.cos(b), 0], [0, 0, 1]])
    return yaw_matrix(y) @ rz @ rx


def look_basis(direction, up=(0, 1, 0)):
    """Columns x, y, z with y along the direction."""
    y = np.asarray(direction, float)
    y = y / max(np.linalg.norm(y), 1e-9)
    ref = np.asarray(up, float)
    if abs(y @ ref) > 0.95:
        ref = np.array([1.0, 0, 0])
    x = np.cross(y, ref); x /= np.linalg.norm(x)
    return np.stack([x, y, np.cross(x, y)], 1)


def smooth_path(points, step=0.4):
    """Catmull-Rom through the points, sampled about every step metres."""
    p = np.asarray(points, float)
    if len(p) < 3:
        n = max(2, int(np.linalg.norm(p[-1] - p[0]) / step) + 1)
        return p[0] + np.linspace(0, 1, n)[:, None] * (p[-1] - p[0])
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        n = max(2, int(np.linalg.norm(q[i + 1][:3] - q[i][:3]) / step) + 1)
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        a, b, c, d = q[i - 1], q[i], q[i + 1], q[i + 2]
        out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out + [p[-1:]])


def fillet(points, r=0.3, steps=5):
    """Round the corners of a polyline, for bent pipes."""
    p = [np.asarray(q, float) for q in points]
    out = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        u, v = a - b, c - b
        lu, lv = np.linalg.norm(u), np.linalg.norm(v)
        k = min(r, lu * 0.45, lv * 0.45)
        s, e = b + u / lu * k, b + v / lv * k
        for t in np.linspace(0, 1, steps + 1):
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e)
    return np.array(out + [p[-1]])


class Mesh:
    def __init__(self):
        self.parts = {}

    def add(self, material, v, n, idx, wear=0.0, grime=0.0, wet=0.0, cavity=1.0, uv=None):
        v = np.asarray(v, np.float32).reshape(-1, 3)
        c = np.empty((len(v), 4), np.float32)
        for i, value in enumerate((wear, grime, wet, cavity)):
            c[:, i] = value
        if material in ("rock_prop", "rock", "old_stone"):  # the rock shader's masks: wet, flesh, seam, cavity
            c[:, 0], c[:, 1], c[:, 2] = wet, 0.0, 0.0
            c[:, 3] *= 0.72
        uv = np.zeros((len(v), 2), np.float32) if uv is None else np.asarray(uv, np.float32)
        self.parts.setdefault(material, []).append(
            (v, np.asarray(n, np.float32).reshape(-1, 3), c, uv, np.asarray(idx, np.int32).reshape(-1, 3)))
        return self

    def merge(self, other, pos=(0, 0, 0), rot=None, scale=1.0, swap=None):
        """Add another mesh, moved. rot is a yaw in degrees or a 3x3 matrix; swap renames materials."""
        m = np.eye(3) if rot is None else (rot if hasattr(rot, "shape") else yaw_matrix(rot))
        s = np.broadcast_to(np.asarray(scale, float), 3)
        flip = np.prod(s) < 0
        for mat, items in other.parts.items():
            name = (swap or {}).get(mat, mat)
            for v, n, c, uv, i in items:
                nn = (n / s) @ m.T
                nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
                self.parts.setdefault(name, []).append(((v * s @ m.T + np.asarray(pos, float)).astype(np.float32),
                    nn.astype(np.float32), c, uv, i[:, ::-1] if flip else i))
        return self

    def surfaces(self):
        for mat, items in self.parts.items():
            base, idx = 0, []
            for v, _, _, _, i in items:
                idx.append(i + base); base += len(v)
            yield (mat, *[np.concatenate([it[k] for it in items]) for k in range(4)], np.concatenate(idx))

    def bounds(self):
        v = np.concatenate([it[0] for items in self.parts.values() for it in items])
        return v.min(0), v.max(0)

    def count(self):
        return sum(len(it[4]) for items in self.parts.values() for it in items)

    # Shapes. pos is the centre unless stated; rot a yaw or matrix.
    def box(self, material, size, pos=(0, 0, 0), rot=None, bevel=0.015, grime=0.0, wet=0.0, wear=1.0, rim=None):
        s = np.asarray(size, float) / 2
        b = min(bevel, s.min() * 0.45)
        rim = min(rim if rim is not None else max(0.03, b * 1.5), s.min() * 0.6)
        v, n, w, idx = [], [], [], []
        ring = []
        for axis in range(3):
            a1, a2 = (axis + 1) % 3, (axis + 2) % 3
            for sign in (-1, 1):
                base = len(v)
                for inset, value in ((b, 1.0), (b + rim, 0.0)):
                    for p, q in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        c = np.zeros(3); c[axis] = sign * s[axis]
                        c[a1] = p * (s[a1] - min(inset, s[a1])); c[a2] = q * (s[a2] - min(inset, s[a2]))
                        nn = np.zeros(3); nn[axis] = sign
                        v.append(c); n.append(nn); w.append(value)
                quads = [(base + 4, base + 5, base + 6, base + 7)]
                quads += [(base + i, base + (i + 1) % 4, base + 4 + (i + 1) % 4, base + 4 + i) for i in range(4)]
                for a, bb, c, d in quads:
                    idx += [(a, bb, c), (a, c, d)] if sign > 0 else [(a, c, bb), (a, d, c)]
                ring.append(base)
        v, n = np.array(v), np.array(n)
        # Chamfers between neighbouring faces, found by nearest corners
        lookup = {}
        for f, base in enumerate(ring):
            for i in range(4):
                key = tuple(np.sign(v[base + i]).astype(int))
                lookup[(f, key)] = base + i
        for f in range(6):
            for g in range(f + 1, 6):
                if f // 2 == g // 2:
                    continue
                shared = [k for (ff, k) in lookup if ff == f and (g, k) in lookup]
                if len(shared) == 2:
                    a, bb = lookup[(f, shared[0])], lookup[(f, shared[1])]
                    c, d = lookup[(g, shared[1])], lookup[(g, shared[0])]
                    face = np.cross(v[bb] - v[a], v[c] - v[a])
                    tri = [(a, bb, c), (a, c, d)]
                    if face @ (n[a] + n[d]) < 0:
                        tri = [(x, z, y) for x, y, z in tri]
                    idx += tri
        for key in {k for _, k in lookup}:
            t = [lookup[(f, key)] for f in range(6) if (f, key) in lookup]
            if np.cross(v[t[1]] - v[t[0]], v[t[2]] - v[t[0]]) @ np.array(key) < 0:
                t = [t[0], t[2], t[1]]
            idx.append(tuple(t))
        return self._place(material, v, n, idx, pos, rot, np.array(w) * wear, grime, wet)

    def _place(self, material, v, n, idx, pos, rot, wear=0.0, grime=0.0, wet=0.0, uv=None, cavity=1.0):
        m = np.eye(3) if rot is None else (rot if hasattr(rot, "shape") else yaw_matrix(rot))
        return self.add(material, np.asarray(v) @ m.T + np.asarray(pos, float), np.asarray(n) @ m.T, idx, wear, grime, wet, cavity, uv)

    def span(self, material, lo, hi, **kw):
        """Box from corner to corner."""
        lo, hi = np.asarray(lo, float), np.asarray(hi, float)
        return self.box(material, hi - lo, (lo + hi) / 2, **kw)

    def beam(self, material, a, b, size=(0.1, 0.1), up=(0, 1, 0), **kw):
        a, b = np.asarray(a, float), np.asarray(b, float)
        return self.box(material, (size[0], np.linalg.norm(b - a), size[1]), (a + b) / 2, look_basis(b - a, up), **kw)

    def lathe(self, material, profile, pos=(0, 0, 0), rot=None, seg=20, grime=0.0, wet=0.0, wear=1.0, squash=1.0):
        """Spin (radius, height) points about y, bottom to top on the outside. Sharp corners get worn rims."""
        pts, val = [], []
        prof = [np.array(p, float) for p in profile]
        for i, (a, b) in enumerate(zip(prof, prof[1:])):
            l = np.linalg.norm(b - a)
            if l < 1e-6:
                continue
            d = (b - a) / l
            nrm = np.array([d[1], -d[0]])
            r = min(0.03, l * 0.3)
            row = [(a, 1.0), (a + d * r, 0.0), (b - d * r, 0.0), (b, 1.0)] if l > 0.02 else [(a, 1.0), (b, 1.0)]
            pts.append(([p for p, _ in row], nrm)); val.append([w for _, w in row])
        # Smooth the normal where neighbouring segments are nearly parallel
        ends = []
        for i, (row, nrm) in enumerate(pts):
            s = nrm if i == 0 or pts[i - 1][1] @ nrm < 0.82 else (pts[i - 1][1] + nrm)
            e = nrm if i == len(pts) - 1 or pts[i + 1][1] @ nrm < 0.82 else (pts[i + 1][1] + nrm)
            ends.append((s / np.linalg.norm(s), e / np.linalg.norm(e)))
        ang = np.linspace(0, 2 * math.pi, seg + 1)
        cs, sn = np.cos(ang), np.sin(ang)
        v, n, w, idx = [], [], [], []
        for i, (row, nrm) in enumerate(pts):
            smooth0 = i > 0 and pts[i - 1][1] @ nrm >= 0.82
            smooth1 = i < len(pts) - 1 and pts[i + 1][1] @ nrm >= 0.82
            for j, p in enumerate(row):
                nn = ends[i][0] if j == 0 else (ends[i][1] if j == len(row) - 1 else nrm)
                value = val[i][j]
                if (j == 0 and smooth0) or (j == len(row) - 1 and smooth1):
                    value = 0.0
                base = len(v)
                for k in range(seg + 1):
                    v.append((cs[k] * p[0], p[1], sn[k] * p[0] * squash)); n.append((cs[k] * nn[0], nn[1], sn[k] * nn[0])); w.append(value)
                if j:
                    for k in range(seg):
                        a, b = base - seg - 1 + k, base + k
                        idx += [(a, b, b + 1), (a, b + 1, a + 1)]
        return self._place(material, v, n, idx, pos, rot, np.array(w) * wear, grime, wet)

    def cyl(self, material, r, h, pos=(0, 0, 0), rot=None, seg=20, bevel=0.01, **kw):
        """Closed cylinder standing on pos."""
        b = min(bevel, r * 0.4, h * 0.4)
        return self.lathe(material, [(0, 0), (r - b, 0), (r, b), (r, h - b), (r - b, h), (0, h)], pos, rot, seg, **kw)

    def rod(self, material, a, b, r, seg=12, **kw):
        a, b = np.asarray(a, float), np.asarray(b, float)
        return self.cyl(material, r, np.linalg.norm(b - a), a, look_basis(b - a), seg, **kw)

    def tube(self, material, path, r, seg=8, closed=False, cap=True, squash=1.0, bump=0.0, seed=1, grime=0.0, wet=0.0, wear=0.0):
        """Sweep a circle along a path; r may be a list, bump roughens it."""
        p = np.asarray(path, float)
        r = np.broadcast_to(np.asarray(r, float), len(p)) if np.ndim(r) == 0 else np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(r)), r)
        if closed:
            t = np.roll(p, -1, 0) - np.roll(p, 1, 0)
        else:
            t = np.gradient(p, axis=0)
        t /= np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
        x = look_basis(t[0])[:, 0]
        ang = np.linspace(0, 2 * math.pi, seg + 1)
        v, n, uv, l = [], [], [], 0.0
        for i in range(len(p)):
            x = x - t[i] * (x @ t[i]); x /= max(np.linalg.norm(x), 1e-9)
            y = np.cross(t[i], x)
            d = np.cos(ang)[:, None] * x + np.sin(ang)[:, None] * y * squash
            v.append(p[i] + d * r[i]); n.append(d)
            l += np.linalg.norm(p[i] - p[i - 1]) if i else 0
            uv.append(np.stack([ang / (2 * math.pi), np.full(seg + 1, l)], 1))
        v, n, uv = np.concatenate(v), np.concatenate(n), np.concatenate(uv)
        idx = []
        rings = len(p) if closed else len(p) - 1
        for i in range(rings):
            for k in range(seg):
                a = i * (seg + 1) + k; b = ((i + 1) % len(p)) * (seg + 1) + k
                idx += [(a, b, b + 1), (a, b + 1, a + 1)]
        if bump:
            v = v + n * np.array([bump * (field.noise(*(q * 1.7), seed) + 0.5 * field.noise(*(q * 5.0), seed + 1)) for q in v])[:, None]
            v[seg::seg + 1] = v[0::seg + 1]
        if cap and not closed:
            for i, sign in ((0, -1), (len(p) - 1, 1)):
                base = len(v)
                ring = v[i * (seg + 1):(i + 1) * (seg + 1)]
                v = np.vstack([v, ring, p[i][None]]); n = np.vstack([n, np.tile(t[i] * sign, (seg + 2, 1))])
                uv = np.vstack([uv, np.zeros((seg + 2, 2))])
                idx += [(base + seg + 1, base + k, base + k + 1) if sign < 0 else (base + seg + 1, base + k + 1, base + k) for k in range(seg)]
        idx = np.array(idx)
        nn = normals(v, idx, n) if bump else n
        # Winding check against the first ring
        f = np.cross(v[idx[0, 1]] - v[idx[0, 0]], v[idx[0, 2]] - v[idx[0, 0]])
        if f @ n[idx[0, 0]] < 0:
            idx = idx[:, ::-1]
        return self.add(material, v, nn, idx, wear, grime, wet, 1.0, uv)

    def prism(self, material, poly, depth, pos=(0, 0, 0), rot=None, grime=0.0, wear=0.6):
        """Extrude a convex outline (x, y), counter-clockwise, along z, centred."""
        q = np.asarray(poly, float)
        c = q.mean(0)
        v, n, w, idx = [], [], [], []
        for sign in (-1, 1):
            b = len(v)
            for shrink, value in ((1.0, 1.0), (0.9, 0.0)):
                for p in q:
                    pp = c + (p - c) * shrink
                    v.append((pp[0], pp[1], sign * depth / 2)); n.append((0, 0, sign)); w.append(value)
            k = len(q)
            tri = [(b + k, b + k + i, b + k + i + 1) for i in range(1, k - 1)]
            for i in range(k):
                j = (i + 1) % k
                tri += [(b + i, b + j, b + k + j), (b + i, b + k + j, b + k + i)]
            idx += tri if sign > 0 else [(x, z, y) for x, y, z in tri]
        for i in range(len(q)):
            a, b2 = q[i], q[(i + 1) % len(q)]
            d = b2 - a
            nn = np.array([d[1], -d[0], 0]); nn /= max(np.linalg.norm(nn), 1e-9)
            b = len(v)
            for p, z in ((a, -1), (b2, -1), (b2, 1), (a, 1)):
                v.append((p[0], p[1], z * depth / 2)); n.append(nn); w.append(0.6)
            idx += [(b, b + 1, b + 2), (b, b + 2, b + 3)]
        return self._place(material, v, n, idx, pos, rot, np.array(w) * wear, grime)

    def quad(self, material, w, h, pos=(0, 0, 0), rot=None, uv=(0, 0, 1, 1)):
        """Upright picture facing -z, for signs and screens."""
        v = [(w / 2, h / 2, 0), (-w / 2, h / 2, 0), (-w / 2, -h / 2, 0), (w / 2, -h / 2, 0)]
        u = [(uv[0], uv[1]), (uv[2], uv[1]), (uv[2], uv[3]), (uv[0], uv[3])]
        return self._place(material, v, [(0, 0, -1)] * 4, [(0, 2, 1), (0, 3, 2)], pos, rot, uv=u)

    def rock(self, material, r, pos=(0, 0, 0), rot=None, seed=1, detail=2, rough=0.35, squash=(1, 1, 1), wet=0.0, facet=1.6, grime=0.0):
        """Chipped boulder: a sphere cut by random planes and roughened."""
        v, idx = icosphere(detail)
        rng = np.random.default_rng(seed)
        cuts = rng.normal(size=(14, 3)); cuts /= np.linalg.norm(cuts, axis=1, keepdims=True)
        depth = rng.uniform(1.0 - rough * facet * 0.55, 1.02, 14)
        k = np.ones(len(v))
        for c, d in zip(cuts, depth):
            dot = v @ c
            k = np.where(dot > 1e-3, np.minimum(k, d / np.maximum(dot, 1e-3)), k)
        bumps = np.array([field.noise(*(q * 2.3 + seed), seed) * 0.10 + field.noise(*(q * 6.0), seed) * 0.04 for q in v]); k += bumps * rough * 2
        v = v * k[:, None] * r * np.asarray(squash)
        n = normals(v, idx, v)
        # Only dents are hollow, not the cut faces; the underside sits in its own shade
        cav = np.clip(0.92 + bumps * 5.0, 0.45, 1) * np.interp(v[:, 1] / (r * squash[1]), [-0.8, 0.1], [0.45, 1])
        return self._place(material, v, n, idx, pos, rot, 0.0, grime, wet, cavity=cav)


def icosphere(detail):
    t = (1 + 5 ** 0.5) / 2
    v = np.array([(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
                  (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)], float)
    f = np.array([(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8),
                  (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)])
    v /= np.linalg.norm(v, axis=1, keepdims=True)
    for _ in range(detail):
        e = {}
        pts = list(v)
        def mid(a, b):
            key = (min(a, b), max(a, b))
            if key not in e:
                m = pts[a] + pts[b]
                pts.append(m / np.linalg.norm(m)); e[key] = len(pts) - 1
            return e[key]
        new = []
        for a, b, c in f:
            x, y, z = mid(a, b), mid(b, c), mid(c, a)
            new += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        v, f = np.array(pts), np.array(new)
    return v, f


def normals(v, idx, reference=None):
    f = np.cross(v[idx[:, 1]] - v[idx[:, 0]], v[idx[:, 2]] - v[idx[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, idx[:, k], f)
    # Weld by position so seams shade smoothly
    _, inv = np.unique(np.round(v, 4), axis=0, return_inverse=True)
    acc = np.zeros((inv.max() + 1, 3)); np.add.at(acc, inv.ravel(), n)
    n = acc[inv.ravel()]
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    if reference is not None and (n * reference).sum() < 0:
        n = -n
    return n
