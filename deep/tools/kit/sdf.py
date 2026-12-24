"""Soft shapes: distance fields melted together with numpy, meshed with OpenVDB, thinned with Blender's decimator."""
import math

import bpy
import numpy as np
import openvdb
from mathutils import Vector, noise


def arr(v):
    return np.array(v, np.float32)


def capsule(a, b, ra, rb=None):
    """Round cone from a to b."""
    a, b = arr(a), arr(b)
    rb = ra if rb is None else rb
    ab = b - a
    ll = max(float(ab @ ab), 1e-9)

    def f(P):
        t = np.clip(((P - a) @ ab) / ll, 0, 1)
        return np.linalg.norm(P - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)
    return f


def chain(pts, radii):
    """Limb through several points."""
    fs = [capsule(pts[i], pts[i + 1], radii[i], radii[i + 1]) for i in range(len(pts) - 1)]
    return lambda P: np.minimum.reduce([f(P) for f in fs])


def ellipsoid(c, r, m=None):
    c, r = arr(c), arr(r)
    m = np.array(m, np.float32) if m is not None else None  # rotation: local to world

    def f(P):
        q = P - c
        if m is not None:
            q = q @ m
        k0, k1 = np.linalg.norm(q / r, axis=-1), np.linalg.norm(q / (r * r), axis=-1)
        return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
    return f


def block(c, half, r=.02, m=None):
    c, half = arr(c), arr(half)
    m = np.array(m, np.float32) if m is not None else None

    def f(P):
        q = P - c
        if m is not None:
            q = q @ m
        d = np.abs(q) - half + r
        return np.linalg.norm(np.maximum(d, 0), axis=-1) + np.minimum(d.max(-1), 0) - r
    return f


def smin(a, b, k):
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k / 4


class Field:
    """add() melts shapes in, cut() melts them out; the tag of the nearest shape names each face."""

    def __init__(self, lo, hi, h):
        self.lo, self.h = arr(lo), h
        n = np.ceil((arr(hi) - self.lo) / h).astype(int) + 1
        g = [self.lo[i] + np.arange(n[i], dtype=np.float32) * h for i in range(3)]
        self.P = np.stack(np.meshgrid(*g, indexing="ij"), -1)
        self.d = np.full(n, 9.0, np.float32)
        self.tags = []

    def add(self, f, k=.03, tag=None):
        self.d = smin(self.d, f(self.P), k)
        if tag is not None:
            self.tags.append((f, tag))
        return self

    def cut(self, f, k=.03):
        self.d = -smin(-self.d, f(self.P), k)
        return self

    def warp(self, f):
        """Add a displacement f(P) to the distance."""
        self.d = self.d + f(self.P)
        return self

    def bumps(self, amp, scale, seed=0, octaves=2):
        """Lattice noise on the distance; amp in metres, scale in waves per metre."""
        rng = np.random.default_rng(seed)
        for o in range(octaves):
            s = scale * 2 ** o
            g = rng.random((32, 32, 32)).astype(np.float32) * 2 - 1
            q = self.P * s + 7.3 * (seed + 1)
            i = np.floor(q).astype(int)
            t = q - i
            t = t * t * (3 - 2 * t)
            v = 0
            for a in (0, 1):
                for b in (0, 1):
                    for c in (0, 1):
                        w = (t[..., 0] if a else 1 - t[..., 0]) * (t[..., 1] if b else 1 - t[..., 1]) * (t[..., 2] if c else 1 - t[..., 2])
                        v = v + w * g[(i[..., 0] + a) % 32, (i[..., 1] + b) % 32, (i[..., 2] + c) % 32]
            self.d = self.d + v * amp / 2 ** o
        return self

    def mesh(self, tris, smooth=2, keep=None):
        """(verts, triangles). keep: function(centres, normals) -> mask of triangles to keep, for hidden backs."""
        g = openvdb.FloatGrid(background=9.0)
        g.copyFromArray(self.d)
        v, q = g.convertToQuads(isovalue=0.0)
        v = v * self.h + self.lo
        q = q[:, ::-1]
        me = bpy.data.meshes.new("sdf")
        me.from_pydata(v.tolist(), [], q.tolist())
        ob = bpy.data.objects.new("sdf", me)
        bpy.context.scene.collection.objects.link(ob)
        if smooth:
            m = ob.modifiers.new("s", "SMOOTH")
            m.factor, m.iterations = .5, smooth
        t = ob.modifiers.new("t", "TRIANGULATE")
        dg = bpy.context.evaluated_depsgraph_get()
        full = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        ob.modifiers.clear()
        ob.data = full
        if keep is not None:
            import bmesh
            bm = bmesh.new()
            bm.from_mesh(full)
            c = np.array([f.calc_center_median() for f in bm.faces])
            n = np.array([f.normal for f in bm.faces])
            ok = keep(c, n)
            bmesh.ops.delete(bm, geom=[f for f, o in zip(bm.faces, ok) if not o], context="FACES")
            bm.to_mesh(full)
            bm.free()
        count = len(full.polygons)
        if count > tris:
            m = ob.modifiers.new("d", "DECIMATE")
            m.ratio, m.use_collapse_triangulate = tris / count, True
        dg = bpy.context.evaluated_depsgraph_get()
        out = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        vs, fs = [tuple(x.co) for x in out.vertices], [tuple(f.vertices) for f in out.polygons]
        bpy.data.objects.remove(ob)
        # outward winding
        vol = sum(Vector(vs[a]).dot(Vector(vs[b]).cross(Vector(vs[c]))) for a, b, c in fs) if keep is None else 1
        if vol < 0:
            fs = [f[::-1] for f in fs]
        return vs, fs

    def tag(self, pts):
        """Tag of the nearest shape for each point."""
        P = arr(pts)
        ds = np.stack([f(P) for f, _ in self.tags])
        return [self.tags[i][1] for i in ds.argmin(0)]


def split(field, vs, fs):
    """Cut the triangles along the borders between tags, so that colours meet in a clean line. Returns (verts, faces, tags)."""
    names = list(dict.fromkeys(t for _, t in field.tags))
    P = arr(vs)
    D = np.stack([np.minimum.reduce([f(P) for f, t in field.tags if t == n]) for n in names])
    own = D.argmin(0)
    vs, out, tags, made = list(vs), [], [], {}

    def cross(i, j):
        k = (min(i, j), max(i, j))
        if k not in made:
            i, j = k
            a, b = own[i], own[j]
            di, dj = D[a, i] - D[b, i], D[a, j] - D[b, j]
            t = min(.95, max(.05, float(di / (di - dj)))) if di != dj else .5
            made[k] = len(vs)
            vs.append(tuple(vs[i][q] + (vs[j][q] - vs[i][q]) * t for q in range(3)))
        return made[k]
    for f in fs:
        o = [own[i] for i in f]
        if len(set(o)) == 1:
            out.append(f), tags.append(names[o[0]])
        elif len(set(o)) == 2:
            i = next(i for i in range(3) if o.count(o[i]) == 1)
            a, b, c = f[i], f[(i + 1) % 3], f[(i + 2) % 3]
            x, y = cross(a, b), cross(a, c)
            out += [(a, x, y), (x, b, c), (x, c, y)]
            tags += [names[own[a]], names[own[b]], names[own[b]]]
        else:
            x, y, z = cross(f[0], f[1]), cross(f[1], f[2]), cross(f[2], f[0])
            out += [(f[0], x, z), (f[1], y, x), (f[2], z, y), (x, y, z)]
            tags += [names[o[0]], names[o[1]], names[o[2]], names[o[0]]]
    return vs, out, tags


def put(p, vs, fs, mats, uv=None, wear=0):
    """Add triangles to a Part, one call per material. mats: a name, or one per triangle. uv(centre-aware): function(vertex, normal) -> (u, v)."""
    if isinstance(mats, str):
        mats = [mats] * len(fs)
    for m in dict.fromkeys(mats):
        sel = [f for f, k in zip(fs, mats) if k == m]
        ids = {i: n for n, i in enumerate(dict.fromkeys(i for f in sel for i in f))}
        sub = [vs[i] for i in ids]
        tri = [tuple(ids[i] for i in f) for f in sel]
        uvs = None
        if uv:
            uvs = []
            for f in tri:
                a, b, c = (Vector(sub[i]) for i in f)
                n = (b - a).cross(c - a).normalized()
                uvs.append([uv(v, n) for v in (a, b, c)])
        p.mesh(sub, tri, m, uvs, wear)


def fbm(v, s, seed=0):
    return noise.noise(Vector(v) * s + Vector((seed * 3.7, seed * 1.9, seed)))
