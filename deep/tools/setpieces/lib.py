"""Shared toolbox for the setpiece scripts: numpy noise, meshing, a terse shader
DSL, baking, glTF export and preview rendering. Blender 4.5, no add-ons."""
import math
import os
import sys
import time

import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "models", "setpieces")
ART = os.path.join(ROOT, "docs", "art")
CACHE = os.environ.get("SETPIECE_CACHE", os.path.join(os.path.expanduser("~"), ".cache", "setpieces"))
FPS = 30
TAU = math.tau
_t0 = time.time()


def log(*a):
    print(f"[{time.time() - _t0:6.1f}s]", *a, flush=True)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.fps = FPS
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    return s


# ------------------------------------------------------------------ numpy maths
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (b - a) * t


def gauss(x, c, w):
    return np.exp(-(((x - c) / w) ** 2))


def _hash(ix, iy, iz, seed):
    h = (ix.astype(np.uint32) * np.uint32(374761393)
         + iy.astype(np.uint32) * np.uint32(668265263)
         + iz.astype(np.uint32) * np.uint32(2147483647)
         + np.uint32((seed * 1274126177) & 0xFFFFFFFF))
    h = (h ^ (h >> np.uint32(13))) * np.uint32(1274126177)
    h = (h ^ (h >> np.uint32(16))) * np.uint32(2246822519)
    return h ^ (h >> np.uint32(13))


_ang = np.random.default_rng(5).normal(size=(256, 3))
_GRAD = (_ang / np.linalg.norm(_ang, axis=1, keepdims=True)).astype(np.float32)


def perlin(p, seed=0):
    """Gradient noise, about -1..1. p: (..., 3)."""
    p = np.asarray(p, np.float32)
    if p.ndim > 2:
        return perlin(p.reshape(-1, 3), seed).reshape(p.shape[:-1])
    i = np.floor(p).astype(np.int64)
    f = p - i
    u = f * f * f * (f * (f * 6 - 15) + 10)
    r = 0
    for dx in (0, 1):
        wx = u[:, 0] if dx else 1 - u[:, 0]
        for dy in (0, 1):
            wy = u[:, 1] if dy else 1 - u[:, 1]
            for dz in (0, 1):
                wz = u[:, 2] if dz else 1 - u[:, 2]
                g = _GRAD[_hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed) & np.uint32(255)]
                d = g[:, 0] * (f[:, 0] - dx) + g[:, 1] * (f[:, 1] - dy) + g[:, 2] * (f[:, 2] - dz)
                r = r + d * wx * wy * wz
    return r * 1.6


def fbm(p, octaves=4, gain=0.5, lac=2.03, seed=0):
    p = np.asarray(p, np.float32)
    a, s, t = 1.0, 0, 0
    for o in range(octaves):
        s = s + a * perlin(p * lac ** o + 17.3 * o, seed + o)
        t += a
        a *= gain
    return s / t


def ridged(p, octaves=4, gain=0.5, lac=2.03, seed=0):
    """0..1, sharp crests at 1."""
    p = np.asarray(p, np.float32)
    a, s, t = 1.0, 0, 0
    for o in range(octaves):
        s = s + a * (1 - np.abs(perlin(p * lac ** o + 9.1 * o, seed + o))) ** 2
        t += a
        a *= gain
    return s / t


def worley(p, seed=0, jitter=0.9):
    """(F1, F2, random id 0..1)."""
    p = np.asarray(p, np.float32)
    i = np.floor(p).astype(np.int64)
    f = p - i
    n = len(p)
    f1, f2, cid = np.full(n, 9.0, np.float32), np.full(n, 9.0, np.float32), np.zeros(n, np.float32)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                h = _hash(i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz, seed)
                ox = (h & np.uint32(1023)) / 1023.0
                oy = ((h >> np.uint32(10)) & np.uint32(1023)) / 1023.0
                oz = ((h >> np.uint32(20)) & np.uint32(1023)) / 1023.0
                d = np.sqrt((dx + .5 + (ox - .5) * jitter - f[:, 0]) ** 2
                            + (dy + .5 + (oy - .5) * jitter - f[:, 1]) ** 2
                            + (dz + .5 + (oz - .5) * jitter - f[:, 2]) ** 2).astype(np.float32)
                near = d < f1
                f2 = np.where(near, f1, np.minimum(f2, d))
                cid = np.where(near, (h >> np.uint32(7)) % np.uint32(997) / 997.0, cid)
                f1 = np.where(near, d, f1)
    return f1, f2, cid


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def norm(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def seg_dist(p, a, b):
    """Distance to a segment and the parameter 0..1 along it."""
    a, b = np.asarray(a, np.float32), np.asarray(b, np.float32)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1), t


def spline(pts, n):
    """Catmull-Rom through pts, n samples evenly spaced by arc length."""
    pts = np.asarray(pts, float)
    q = np.vstack([2 * pts[0] - pts[1], pts, 2 * pts[-1] - pts[-2]])
    out = []
    for i in range(1, len(q) - 2):
        t = np.linspace(0, 1, 40, endpoint=False)[:, None]
        a, b, c, d = q[i - 1], q[i], q[i + 1], q[i + 2]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2
                         + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(pts[-1:])
    p = np.vstack(out)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p[:, :3], axis=0), axis=1))]
    u = np.linspace(0, s[-1], n)
    return np.stack([np.interp(u, s, p[:, k]) for k in range(p.shape[1])], 1)


def frames(path):
    """Rotation-minimising frames along a polyline: (tangent, normal, binormal)."""
    t = norm(np.gradient(path[:, :3], axis=0))
    ref = np.array([0, 0, 1.0]) if abs(t[0, 2]) < .8 else np.array([1.0, 0, 0])
    n = norm(np.cross(np.cross(t[0], ref), t[0]))
    ns = [n]
    for i in range(1, len(t)):
        n = n - (n @ t[i]) * t[i]
        n = n / max(np.linalg.norm(n), 1e-9)
        ns.append(n)
    ns = np.array(ns)
    return t, ns, np.cross(t, ns)


# ----------------------------------------------------------------------- meshes
def mesh(name, v, f, uv=None, smooth_=True, col=None):
    """Object from arrays. f: (M,3) or (M,4) array, or a list of either kinds."""
    v = np.asarray(v, np.float32)
    me = bpy.data.meshes.new(name)
    if isinstance(f, np.ndarray):
        sizes = np.full(len(f), f.shape[1], np.int32)
        loops = f.astype(np.int32).ravel()
    else:
        parts = [np.asarray(x) for x in f]
        if parts and parts[0].ndim == 2:
            sizes = np.concatenate([np.full(len(x), x.shape[1], np.int32) for x in parts])
            loops = np.concatenate([x.astype(np.int32).ravel() for x in parts])
        else:
            sizes = np.array([len(x) for x in parts], np.int32)
            loops = np.concatenate(parts).astype(np.int32)
    me.vertices.add(len(v))
    me.vertices.foreach_set("co", v.ravel())
    me.loops.add(len(loops))
    me.loops.foreach_set("vertex_index", loops)
    me.polygons.add(len(sizes))
    me.polygons.foreach_set("loop_start", np.r_[0, np.cumsum(sizes)[:-1]].astype(np.int32))
    me.update(calc_edges=True)
    me.validate()
    if uv is not None:
        lay = me.uv_layers.new(name="UVMap")
        li = np.empty(len(me.loops), np.int32)
        me.loops.foreach_get("vertex_index", li)
        lay.uv.foreach_set("vector", np.asarray(uv, np.float32)[li].ravel())
    ob = bpy.data.objects.new(name, me)
    (col or bpy.context.scene.collection).objects.link(ob)
    if smooth_:
        me.shade_smooth()
    return ob


def grid_faces(nu, nv, wrap_u=False, wrap_v=False, flip=False):
    """Quads for verts laid out [u * nv + v]."""
    u = np.arange(nu if wrap_u else nu - 1)
    v = np.arange(nv if wrap_v else nv - 1)
    u, v = [x.ravel() for x in np.meshgrid(u, v, indexing="ij")]
    u1, v1 = (u + 1) % nu, (v + 1) % nv
    q = np.stack([u * nv + v, u1 * nv + v, u1 * nv + v1, u * nv + v1], 1)
    return q[:, ::-1] if flip else q


def co(ob):
    a = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def set_co(ob, v):
    ob.data.vertices.foreach_set("co", np.asarray(v, np.float32).ravel())
    ob.data.update()


def vnormals(ob):
    a = np.empty(len(ob.data.vertices) * 3, np.float32)
    ob.data.vertex_normals.foreach_get("vector", a)
    return a.reshape(-1, 3)


def put(ob, name, val):
    """Point attribute: float (N,) or colour (N,3)."""
    val = np.asarray(val, np.float32)
    me = ob.data
    if name in me.attributes:
        me.attributes.remove(me.attributes[name])
    if val.ndim == 1:
        me.attributes.new(name, "FLOAT", "POINT").data.foreach_set("value", val)
    else:
        rgba = np.ones((len(val), 4), np.float32)
        rgba[:, :3] = val
        me.attributes.new(name, "FLOAT_COLOR", "POINT").data.foreach_set("color", rgba.ravel())


def get(ob, name):
    a = ob.data.attributes[name]
    if a.data_type == "FLOAT":
        r = np.empty(len(a.data), np.float32)
        a.data.foreach_get("value", r)
        return r
    r = np.empty(len(a.data) * 4, np.float32)
    a.data.foreach_get("color", r)
    return r.reshape(-1, 4)[:, :3]


def select(*obs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or obs[-1]


def join(obs, name=None):
    obs = [o for o in obs if o]
    select(*obs, active=obs[0])
    if len(obs) > 1:
        bpy.ops.object.join()
    if name:
        obs[0].name = obs[0].data.name = name
    return obs[0]


def apply_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    me.name = ob.name
    if old.users == 0:
        bpy.data.meshes.remove(old)
    return ob


def apply_xf(ob):
    ob.data.transform(ob.matrix_basis)
    ob.matrix_basis = Matrix()
    return ob


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def copy(ob, name):
    o = ob.copy()
    o.data = ob.data.copy()
    o.name = o.data.name = name
    bpy.context.scene.collection.objects.link(o)
    return o


def decimate(ob, target, sym=False):
    n = tris(ob)
    if n > target:
        m = ob.modifiers.new("d", "DECIMATE")
        m.ratio = target / n
        m.use_symmetry = sym
        apply_mods(ob)
    ob.data.shade_smooth()
    log(ob.name, n, "->", tris(ob), "tris")
    return ob


def voxel_mesh(fn, lo, hi, vox, name, adaptivity=0.0, chunk=48, cull=0):
    """Mesh the zero set of fn((N,3)) -> signed distance (negative inside)."""
    import openvdb
    lo, hi = np.array(lo, float), np.array(hi, float)
    n = np.ceil((hi - lo) / vox).astype(int) + 1
    ax = [np.float32(lo[k] + vox * np.arange(n[k])) for k in range(3)]
    d = np.empty(n, np.float32)
    if cull:            # sample block centres first and fill far blocks with a constant
        b = 8
        nb = -(-n // b)
        cx = [np.float32(lo[k] + vox * (b * np.arange(nb[k]) + (b - 1) / 2)) for k in range(3)]
        g = np.stack(np.meshgrid(*cx, indexing="ij"), -1).reshape(-1, 3)
        c = np.concatenate([fn(q) for q in np.array_split(g, max(1, len(g) // 400000))])
        d[:] = np.repeat(np.repeat(np.repeat(c.reshape(nb), b, 0), b, 1), b, 2)[:n[0], :n[1], :n[2]]
        near = np.argwhere(np.abs(c.reshape(nb)) < cull * vox * b)
        off = np.stack(np.meshgrid(*[np.arange(b)] * 3, indexing="ij"), -1).reshape(-1, 3)
        for part in np.array_split(near, max(1, len(near) // 800)):
            i = (part[:, None] * b + off[None]).reshape(-1, 3)
            i = i[(i < n).all(1)]
            d[tuple(i.T)] = fn((lo + vox * i).astype(np.float32))
        log(name, f"{len(near)}/{len(c)} blocks")
    else:
        for i in range(0, n[0], chunk):
            g = np.stack(np.meshgrid(ax[0][i:i + chunk], ax[1], ax[2], indexing="ij"), -1)
            d[i:i + chunk] = fn(g.reshape(-1, 3)).reshape(g.shape[:3])
    band = 4 * vox
    np.clip(d, -band, band, out=d)
    grid = openvdb.FloatGrid(band)
    grid.copyFromArray(d)
    p, t, q = grid.convertToPolygons(isovalue=0.0, adaptivity=adaptivity)
    p = p * vox + lo
    faces = [x for x in (t, q) if len(x)]
    ob = mesh(name, p, faces)
    if signed_volume(ob) < 0:
        ob.data.flip_normals()
    log(name, "voxels", n.tolist(), "->", len(p), "verts")
    return ob


def signed_volume(ob):
    v = co(ob)
    ob.data.calc_loop_triangles()
    t = np.empty(len(ob.data.loop_triangles) * 3, np.int32)
    ob.data.loop_triangles.foreach_get("vertices", t)
    t = t.reshape(-1, 3)
    return np.einsum("ij,ij->i", v[t[:, 0]], np.cross(v[t[:, 1]], v[t[:, 2]])).sum() / 6


def keep_largest(ob):
    """Drop loose bits smaller than the biggest shell."""
    n = len(ob.data.vertices)
    e = np.empty(len(ob.data.edges) * 2, np.int32)
    ob.data.edges.foreach_get("vertices", e)
    e = e.reshape(-1, 2)
    lab = np.arange(n)
    while True:
        m = np.minimum(lab[e[:, 0]], lab[e[:, 1]])
        new = lab.copy()
        np.minimum.at(new, e[:, 0], m)
        np.minimum.at(new, e[:, 1], m)
        new = new[new]
        if (new == lab).all():
            break
        lab = new
    ids, c = np.unique(lab, return_counts=True)
    bad = lab != ids[c.argmax()]
    if bad.any():
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(bad)[0]], context="VERTS")
        bm.to_mesh(ob.data)
        bm.free()
    return ob


def sweep(name, path, radius, sides=8, caps=True, flat=1.0, uv=False, smooth_=True, twist=0.0):
    """Tube along path (N,3). radius scalar or (N,). flat squashes along the binormal."""
    path = np.asarray(path, float)
    r = np.broadcast_to(radius, len(path)).astype(float)
    t, n, b = frames(path)
    a = np.linspace(0, TAU, sides, endpoint=False)[None] + twist * np.linspace(0, 1, len(path))[:, None]
    v = (path[:, None] + r[:, None, None] * (np.cos(a)[..., None] * n[:, None]
                                             + flat * np.sin(a)[..., None] * b[:, None])).reshape(-1, 3)
    f = [list(q) for q in grid_faces(len(path), sides, wrap_v=True, flip=True)]
    if caps:
        f.append(list(range(sides))[::1])
        f.append(list(range((len(path) - 1) * sides, len(path) * sides))[::-1])
    return mesh(name, v, f, smooth_=smooth_)


def fix_normals(ob):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()
    return ob


# ------------------------------------------------------------------- shader DSL
class S:
    """A shader socket with arithmetic. Scalars unless noted."""

    def __init__(self, g, sock):
        self.g, self.s = g, sock

    def _m(self, op, *o, clamp=False):
        return self.g.math(op, self, *o, clamp=clamp)

    def __add__(self, o): return self._m("ADD", o)
    __radd__ = __add__
    def __mul__(self, o): return self._m("MULTIPLY", o)
    __rmul__ = __mul__
    def __sub__(self, o): return self._m("SUBTRACT", o)
    def __rsub__(self, o): return self.g.math("SUBTRACT", o, self)
    def __truediv__(self, o): return self._m("DIVIDE", o)
    def __pow__(self, o): return self._m("POWER", o)
    def min(self, o): return self._m("MINIMUM", o)
    def max(self, o): return self._m("MAXIMUM", o)
    def abs(self): return self._m("ABSOLUTE")
    def sin(self): return self._m("SINE")
    def frac(self): return self._m("FRACT")
    def clamp(self): return self._m("ADD", 0.0, clamp=True)

    def step(self, a, b):
        """Smoothstep from a to b (either order)."""
        n = self.g.node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        lo, hi, inv = (a, b, False) if a < b else (b, a, True)
        self.g.link(self, n.inputs[0])
        n.inputs[1].default_value, n.inputs[2].default_value = lo, hi
        n.inputs[3].default_value, n.inputs[4].default_value = (1, 0) if inv else (0, 1)
        return S(self.g, n.outputs[0])


class G:
    """Node graph for one bakeable material. Set .color .rough .metal .emit .height."""

    def __init__(self, name):
        self.mat = bpy.data.materials.new(name)
        self.mat.use_nodes = True
        self.t = self.mat.node_tree
        self.t.nodes.clear()
        self.color, self.rough, self.metal, self.emit, self.normal = (.5, .5, .5), .6, 0.0, None, None
        self.ao_dist, self.ao_power = 1.0, 1.0
        self.pos_ = None

    def node(self, kind, **kw):
        n = self.t.nodes.new(kind)
        for k, v in kw.items():
            setattr(n, k, v)
        return n

    def link(self, a, sock):
        if isinstance(a, S):
            self.t.links.new(a.s, sock)
        elif isinstance(a, (tuple, list)):
            sock.default_value = tuple(a) + ((1,) if len(a) == 3 and sock.type == "RGBA" else ())
        else:
            sock.default_value = a

    def math(self, op, *a, clamp=False):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        for x, s in zip(a, n.inputs):
            self.link(x, s)
        return S(self, n.outputs[0])

    def pos(self):
        if not self.pos_:
            self.pos_ = S(self, self.node("ShaderNodeNewGeometry").outputs["Position"])
        return self.pos_

    def xyz(self, v=None):
        n = self.node("ShaderNodeSeparateXYZ")
        self.link(v or self.pos(), n.inputs[0])
        return [S(self, o) for o in n.outputs]

    def vec(self, x, y, z):
        n = self.node("ShaderNodeCombineXYZ")
        for a, s in zip((x, y, z), n.inputs):
            self.link(a, s)
        return S(self, n.outputs[0])

    def scale(self, v, k):
        n = self.node("ShaderNodeVectorMath", operation="MULTIPLY")
        self.link(v, n.inputs[0])
        n.inputs[1].default_value = k if isinstance(k, (tuple, list)) else (k, k, k)
        return S(self, n.outputs[0])

    def attr(self, name, color=False):
        n = self.node("ShaderNodeAttribute", attribute_name=name)
        return S(self, n.outputs["Color" if color else "Fac"])

    def noise(self, scale, detail=4, rough=.55, warp=0.0, v=None, ridged=False):
        n = self.node("ShaderNodeTexNoise")
        self.link(v or self.pos(), n.inputs["Vector"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = warp
        r = S(self, n.outputs[0])
        return 1 - (r - .5).abs() * 4 if ridged else r

    def voro(self, scale, feature="F1", v=None, rand=1.0, out="Distance"):
        n = self.node("ShaderNodeTexVoronoi", feature=feature)
        self.link(v or self.pos(), n.inputs["Vector"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Randomness"].default_value = rand
        return S(self, n.outputs[out])

    def wave(self, scale, warp=0.0, detail=2, axis="X", v=None, prof="SIN"):
        n = self.node("ShaderNodeTexWave", bands_direction=axis, wave_profile=prof)
        self.link(v or self.pos(), n.inputs["Vector"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Distortion"].default_value = warp
        n.inputs["Detail"].default_value = detail
        return S(self, n.outputs[1])

    def mix(self, a, b, f, mode="MIX"):
        """Colour mix."""
        n = self.node("ShaderNodeMix", data_type="RGBA", blend_type=mode)
        self.link(f, n.inputs[0])
        self.link(a, n.inputs[6])
        self.link(b, n.inputs[7])
        return S(self, n.outputs[2])

    def lum(self, c):
        n = self.node("ShaderNodeRGBToBW")
        self.link(c, n.inputs[0])
        return S(self, n.outputs[0])

    def edge(self, radius=.02, samples=4):
        """0..1, bright on convex or concave edges, from the bevel node."""
        b = self.node("ShaderNodeBevel", samples=samples)
        b.inputs[0].default_value = radius
        geo = self.node("ShaderNodeNewGeometry")
        d = self.node("ShaderNodeVectorMath", operation="DOT_PRODUCT")
        self.t.links.new(b.outputs[0], d.inputs[0])
        self.t.links.new(geo.outputs["Normal"], d.inputs[1])
        return (1 - S(self, d.outputs["Value"])).step(.0, .25)

    def ao(self, dist=1.0, samples=8, inside=False):
        n = self.node("ShaderNodeAmbientOcclusion", samples=samples, inside=inside)
        n.inputs["Distance"].default_value = dist
        return S(self, n.outputs["AO"])

    def up(self):
        """Normal Z."""
        n = self.node("ShaderNodeSeparateXYZ")
        self.t.links.new(self.node("ShaderNodeNewGeometry").outputs["Normal"], n.inputs[0])
        return S(self, n.outputs[2])

    def bump(self, h, dist=.01, strength=1.0, bevel=0.0):
        """Chainable: height in units of dist metres."""
        n = self.node("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = dist
        self.link(h, n.inputs["Height"])
        if self.normal:
            self.t.links.new(self.normal, n.inputs["Normal"])
        elif bevel:
            b = self.node("ShaderNodeBevel", samples=6)
            b.inputs[0].default_value = bevel
            self.t.links.new(b.outputs[0], n.inputs["Normal"])
        self.normal = n.outputs[0]

    def finish(self):
        t = self.t
        self.out = self.node("ShaderNodeOutputMaterial")
        self.em = self.node("ShaderNodeEmission")
        self.bsdf = self.node("ShaderNodeBsdfDiffuse")
        if self.normal:
            t.links.new(self.normal, self.bsdf.inputs["Normal"])
        ao = self.ao(self.ao_dist, 6)
        if self.ao_power != 1:
            ao = ao ** self.ao_power
        c = self.node("ShaderNodeCombineColor")
        for a, s in zip((ao, self.rough, self.metal), c.inputs):
            self.link(a, s)
        self.orm = S(self, c.outputs[0])
        return self.mat

    def show(self, what):
        if what == "normal":
            self.t.links.new(self.bsdf.outputs[0], self.out.inputs[0])
            return
        x = {"color": self.color, "orm": self.orm, "emit": self.emit or (0, 0, 0)}[what]
        for l in list(self.em.inputs[0].links):
            self.t.links.remove(l)
        self.link(x, self.em.inputs[0])
        self.t.links.new(self.em.outputs[0], self.out.inputs[0])


# ------------------------------------------------------------------- UV and bake
def unwrap(obs, angle=66, margin=.004):
    """Smart project one object, or several into one shared atlas."""
    obs = obs if isinstance(obs, (list, tuple)) else [obs]
    select(*obs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=margin, area_weight=.3)
    bpy.ops.object.mode_set(mode="OBJECT")


def chart_uv(ob, dirs=None, rounds=60, margin=.003, method="MINIMUM_STRETCH", bias=None):
    """Few, large charts for sculpted meshes: label faces by blurred normals, seam
    between labels, unwrap (conformal methods pinch long charts to nothing at their ends). dirs are the chart directions (default six axes)."""
    import bmesh
    dirs = norm(np.array(dirs if dirs is not None else [(1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)], float))
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    bm.edges.ensure_lookup_table()
    nr = np.array([f.normal[:] for f in bm.faces]) * np.array([f.calc_area() for f in bm.faces])[:, None]
    e = np.array([[x.link_faces[0].index, x.link_faces[1].index] if len(x.link_faces) == 2 else [-1, -1] for x in bm.edges])
    ok = e[:, 0] >= 0
    a, b = e[ok].T
    for _ in range(rounds):
        q = nr.copy()
        np.add.at(q, a, nr[b])
        np.add.at(q, b, nr[a])
        nr = q * .25
    sc = norm(nr) @ dirs.T
    for _ in range(60):          # majority vote smooths the borders
        q = sc.copy()
        np.add.at(q, a, sc[b])
        np.add.at(q, b, sc[a])
        sc = q * .25
    lab = sc.argmax(1)
    for i, x in enumerate(bm.edges):
        x.seam = not ok[i] or lab[e[i, 0]] != lab[e[i, 1]]
    bm.to_mesh(ob.data)
    bm.free()
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    select(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.unwrap(method=method, margin=margin)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=margin, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    uv = np.empty(len(ob.data.loops) * 2, np.float32)
    ob.data.uv_layers.active.uv.foreach_get("vector", uv)
    uv = uv.reshape(-1, 2)
    log("charts", ob.name, "labels", len(np.unique(lab)), "uv range", uv.min(0), uv.max(0))
    return ob


def drop_faces(ob, keep):
    """Remove faces failing keep: a mask per face, or a function of their centres (N,3) -> bool."""
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    k = keep(np.array([f.calc_center_median()[:] for f in bm.faces])) if callable(keep) else np.asarray(keep)
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(~k)[0]], context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def point_uv(ob, uv):
    lay = ob.data.uv_layers.active or ob.data.uv_layers.new(name="UVMap")
    li = np.empty(len(ob.data.loops), np.int32)
    ob.data.loops.foreach_get("vertex_index", li)
    lay.uv.foreach_set("vector", np.asarray(uv, np.float32)[li].ravel())


def bake(name, low, graphs, high=None, size=2048, maps=("color", "orm", "normal"), cage=.1, dist=0,
         samples=None, margin=12):
    """Bake graphs (list of G) onto low (list of objects sharing one atlas). Returns {map: image}."""
    sc = bpy.context.scene
    if "quick" in args():
        size //= 4
    low = low if isinstance(low, (list, tuple)) else [low]
    samples = {"color": 4, "orm": 12, "normal": 4, "emit": 4, **(samples or {})}
    r = sc.render.bake
    r.margin, r.use_clear, r.use_selected_to_active = margin, False, bool(high)
    r.cage_extrusion, r.max_ray_distance = cage, dist
    sc.cycles.use_denoising = False
    imgs = {}
    # Every slot of a low object needs an active image node.
    for ob in low:
        if high:
            ob.data.materials.clear()
            m = bpy.data.materials.new("_low")
            m.use_nodes = True
            ob.data.materials.append(m)
    mats = {s.material for ob in low for s in ob.material_slots if s.material}
    for mp in maps:
        img = bpy.data.images.new(f"{name}_{mp}", size, size, alpha=False)
        img.colorspace_settings.name = "sRGB" if mp in ("color", "emit") else "Non-Color"
        if mp == "normal":
            img.generated_color = (.5, .5, 1, 1)
        for m in mats:
            n = m.node_tree.nodes.get("_bake") or m.node_tree.nodes.new("ShaderNodeTexImage")
            n.name = "_bake"
            n.image = img
            for x in m.node_tree.nodes:
                x.select = False
            n.select = True
            m.node_tree.nodes.active = n
        for g in graphs:
            g.show(mp)
        sc.cycles.samples = samples[mp]
        kind = "NORMAL" if mp == "normal" else "EMIT"
        for ob in low:
            if high:
                select(*(high if isinstance(high, (list, tuple)) else [high]), ob, active=ob)
            else:
                select(ob)
            bpy.ops.object.bake(type=kind)
        img.pack()
        imgs[mp] = img
        log("baked", name, mp)
    if high and "orm" in imgs:
        px = {k: pixels(i) for k, i in imgs.items()}
        if heal(px):
            for k, i in imgs.items():
                set_pixels(i, px[k])
                i.pack()
    for m in mats:
        n = m.node_tree.nodes.get("_bake")
        if n:
            m.node_tree.nodes.remove(n)
    return imgs


def heal(px, reach=48):
    """Fill texels where the bake missed the high mesh (roughness is never that low) from their neighbours."""
    bad = px["orm"][..., 1] < .05
    # only holes inside the charts, not the empty space between them
    t = np.pad(np.cumsum(np.cumsum(np.pad((~bad).astype(np.float32), 24, mode="edge"), 0, np.float64), 1), ((1, 0), (1, 0)))
    bad &= (t[48:-1, 48:-1] - t[:-49, 48:-1] - t[48:-1, :-49] + t[:-49, :-49])[:bad.shape[0], :bad.shape[1]] > .55 * 48 * 48
    n = int(bad.sum())
    for _ in range(reach):
        if not bad.any():
            break
        i, j = np.nonzero(bad)
        h, w = bad.shape
        nb = [(np.clip(i + a, 0, h - 1), np.clip(j + b, 0, w - 1)) for a, b in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1))]
        ok = [~bad[q] for q in nb]
        c = np.sum(ok, 0)
        k = c > 0
        if not k.any():
            break
        for v in px.values():
            t = sum(v[q] * o[:, None] for q, o in zip(nb, ok))
            v[i[k], j[k]] = t[k] / c[k][:, None]
        bad[i[k], j[k]] = False
    log("healed", n, "texels")
    return n


def pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def set_pixels(img, a):
    img.pixels.foreach_set(np.asarray(a, np.float32).ravel())
    img.update()


def _occlusion_group():
    g = bpy.data.node_groups.get("glTF Material Output")
    if not g:
        g = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        g.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
        g.nodes.new("NodeGroupInput")
    return g


def pbr(name, imgs=None, color=(1, 1, 1), rough=1.0, metal=0.0, alpha=1.0, emit=None, emit_strength=1.0,
        normal_strength=1.0, double=False, coat=0.0):
    """Exportable glTF material from baked images and constants."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    m.use_backface_culling = not double
    t = m.node_tree
    b = t.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Base Color"].default_value = (*color, 1)
    imgs = imgs or {}

    def tex(i):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = i
        return n.outputs[0]
    if "color" in imgs:
        t.links.new(tex(imgs["color"]), b.inputs["Base Color"])
    if "orm" in imgs:
        s = t.nodes.new("ShaderNodeSeparateColor")
        t.links.new(tex(imgs["orm"]), s.inputs[0])
        t.links.new(s.outputs[1], b.inputs["Roughness"])
        t.links.new(s.outputs[2], b.inputs["Metallic"])
        o = t.nodes.new("ShaderNodeGroup")
        o.node_tree = _occlusion_group()
        t.links.new(s.outputs[0], o.inputs[0])
    if "normal" in imgs:
        n = t.nodes.new("ShaderNodeNormalMap")
        n.inputs[0].default_value = normal_strength
        t.links.new(tex(imgs["normal"]), n.inputs[1])
        t.links.new(n.outputs[0], b.inputs["Normal"])
    if "emit" in imgs:
        t.links.new(tex(imgs["emit"]), b.inputs["Emission Color"])
        b.inputs["Emission Strength"].default_value = emit_strength
    elif emit:
        b.inputs["Emission Color"].default_value = (*emit, 1)
        b.inputs["Emission Strength"].default_value = emit_strength
    if alpha < 1:
        b.inputs["Alpha"].default_value = alpha
        m.surface_render_method = "BLENDED"
    return m


def use(ob, *mats):
    ob.data.materials.clear()
    for m in mats:
        ob.data.materials.append(m)


# ---------------------------------------------------------------- nodes and clips
def empty(name, loc=(0, 0, 0), parent=None, rot=(0, 0, 0)):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = .3
    bpy.context.scene.collection.objects.link(e)
    e.location, e.rotation_euler = loc, rot
    if parent:
        e.parent = parent
    return e


def pivot(ob, loc):
    """Move the object's origin to loc, leaving it where it is."""
    loc = Vector(loc)
    ob.data.transform(Matrix.Translation(-loc))
    ob.location = loc
    return ob


def track(idblock, clip, curves, length):
    """Bake curves {data_path or (data_path, index): fn(t seconds array)} into an NLA track."""
    ad = idblock.animation_data or idblock.animation_data_create()
    act = bpy.data.actions.new(f"{clip}|{idblock.name}")
    n = int(round(length * FPS))
    fr = np.arange(n + 1)
    slot = act.slots.new(idblock.id_type, idblock.name)
    layer = act.layers.new("l")
    strip = layer.strips.new(type="KEYFRAME")
    bag = strip.channelbag(slot, ensure=True)
    for key, fn in curves.items():
        path, idx = key if isinstance(key, tuple) else (key, 0)
        val = np.broadcast_to(fn(fr / FPS), len(fr)) if callable(fn) else np.full(len(fr), fn)
        c = bag.fcurves.new(path, index=idx)
        c.keyframe_points.add(len(fr))
        c.keyframe_points.foreach_set("co", np.stack([fr, val], 1).astype(np.float32).ravel())
        c.keyframe_points.foreach_set("interpolation", np.ones(len(fr), np.int32))
        c.update()
    tr = ad.nla_tracks.new()
    tr.name = clip
    st = tr.strips.new(clip, 0, act)
    st.name = clip
    st.action_slot = slot
    st.action_frame_start, st.action_frame_end = 0, n
    st.extrapolation = "NOTHING"
    ad.action = None
    return act


def export(name, obs=None):
    path = os.path.join(CACHE if "quick" in args() else OUT, name + ".glb")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if obs is None:
        obs = list(bpy.context.scene.objects)
    for o in obs:
        if o.type == "MESH":
            o.data.validate()
        o.hide_set(False)
        o.hide_viewport = False
    for i in list(bpy.data.images):       # alpha needs PNG, everything else goes as JPEG
        if "window" in i.name or not i.users or i.size[0] == 0:
            continue
        nm, jpg = i.name, os.path.join(CACHE, f"_{os.getpid()}_{i.name}.jpg")
        i.pixels[0]                       # an unloaded image forgets the format set on it
        i.file_format = "JPEG"
        i.save(filepath=jpg, quality=86)
        assert open(jpg, "rb").read(2) == b"\xff\xd8", nm
        j = bpy.data.images.load(jpg)
        j.colorspace_settings.name = i.colorspace_settings.name
        j.pack()
        j.filepath_raw = ""
        os.remove(jpg)
        i.user_remap(j)
        bpy.data.images.remove(i)
        j.name = nm
    select(*obs)
    bpy.context.scene.frame_set(0)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_yup=True,
        export_apply=False, export_image_format="AUTO", export_image_quality=84, export_jpeg_quality=84,
        export_animation_mode="NLA_TRACKS", export_merge_animation="NLA_TRACK",
        export_animations=True, export_force_sampling=True, export_optimize_animation_size=True,
        export_tangents=False, export_morph=True, export_morph_normal=True, export_skins=True,
        export_cameras=False, export_lights=False, export_extras=True, export_vertex_color="NONE",
        export_attributes=False, export_rest_position_armature=True)
    log("wrote", path, f"{os.path.getsize(path) / 1e6:.1f} MB",
        sum(tris(o) for o in obs if o.type == "MESH"), "tris")


# --------------------------------------------------------------------- previewing
def load(name):
    """Fresh scene with the exported glb in it, animation muted."""
    s = reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(CACHE if "quick" in args() else OUT, name + ".glb"))
    return s


def clips():
    return sorted({t.name for o in animated() for t in o.animation_data.nla_tracks})


def animated():
    ids = list(bpy.data.objects) + list(bpy.data.shape_keys)
    return [i for i in ids if i.animation_data and i.animation_data.nla_tracks]


def pose(clip, t):
    """Show clip at t seconds."""
    for o in animated():
        o.animation_data.action = None
        for tr in o.animation_data.nla_tracks:
            tr.mute = tr.name != clip
            tr.is_solo = False
    bpy.context.scene.frame_set(int(round(t * FPS)))


def world(color=(.05, .07, .1), strength=1.0, top=None):
    s = bpy.context.scene
    w = s.world or bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    t = w.node_tree
    t.nodes.clear()
    bg, out = t.nodes.new("ShaderNodeBackground"), t.nodes.new("ShaderNodeOutputWorld")
    t.links.new(bg.outputs[0], out.inputs[0])
    bg.inputs[1].default_value = strength
    bg.inputs[0].default_value = (*color, 1)
    if top:
        tc, sep, r = (t.nodes.new("ShaderNodeTexCoord"), t.nodes.new("ShaderNodeSeparateXYZ"),
                      t.nodes.new("ShaderNodeValToRGB"))
        t.links.new(tc.outputs["Generated"], sep.inputs[0])
        t.links.new(sep.outputs[2], r.inputs[0])
        r.color_ramp.elements[0].color = (*color, 1)
        r.color_ramp.elements[1].color = (*top, 1)
        r.color_ramp.elements[1].position = .5
        t.links.new(r.outputs[0], bg.inputs[0])


def aim(ob, target, roll=0.0):
    d = Vector(target) - ob.location
    ob.rotation_euler = (d.to_track_quat("-Z", "Y").to_matrix() @ Matrix.Rotation(roll, 3, "Z")).to_euler()


def light(kind, loc, target=(0, 0, 0), power=1000, color=(1, 1, 1), size=1.0, angle=60, blend=.5):
    l = bpy.data.lights.new("l", kind)
    l.energy, l.color = power, color
    if kind == "SUN":
        l.angle = math.radians(size)
    elif kind == "AREA":
        l.size = size
    else:
        l.shadow_soft_size = size
    if kind == "SPOT":
        l.spot_size, l.spot_blend = math.radians(angle), blend
    o = bpy.data.objects.new("l", l)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    aim(o, target)
    return o


def water(level=0.0, size=4000, color=(.004, .012, .016), rough=.08, amp=.4, scale=.25):
    """Preview-only sea."""
    o = mesh("_water", [(-size, -size, level), (size, -size, level), (size, size, level), (-size, size, level)],
             [[0, 1, 2, 3]])
    g = G("_water")
    n = g.node("ShaderNodeBsdfPrincipled")
    n.inputs["Base Color"].default_value = (*color, 1)
    n.inputs["Roughness"].default_value = rough
    g.bump(g.noise(scale, 6, .6) + g.noise(scale * .13, 2) * 3, amp)
    g.t.links.new(g.normal, n.inputs["Normal"])
    g.t.links.new(n.outputs[0], g.node("ShaderNodeOutputMaterial").inputs[0])
    use(o, g.mat)
    return o


def shoot(path, cam, target, lens=28, res=(960, 540), samples=40, exposure=0.0, quality=86, roll=0.0,
          clip=20000):
    """Render to path (.jpg/.png)."""
    s = bpy.context.scene
    if not s.camera:
        c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        s.collection.objects.link(c)
        s.camera = c
    c = s.camera
    c.data.lens, c.data.clip_end, c.data.clip_start = lens, clip, .02
    c.location = cam
    aim(c, target, roll)
    s.cycles.samples, s.cycles.use_denoising = samples, True
    s.cycles.max_bounces, s.cycles.transparent_max_bounces = 5, 12
    s.render.resolution_x, s.render.resolution_y = res
    s.view_settings.view_transform = "AgX"
    s.view_settings.look = "AgX - Medium High Contrast"
    s.view_settings.exposure = exposure
    s.render.image_settings.file_format = "PNG" if path.endswith("png") else "JPEG"
    s.render.image_settings.quality = quality
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)
    log("shot", path)


def sheet(paths, out, cols=4, quality=85):
    """Contact sheet from images of equal size."""
    ims = []
    for p in paths:
        i = bpy.data.images.load(p, check_existing=False)
        ims.append(pixels(i)[..., :3])
        bpy.data.images.remove(i)
    h, w, _ = ims[0].shape
    rows = math.ceil(len(ims) / cols)
    pad = 4
    a = np.zeros((rows * (h + pad) - pad, cols * (w + pad) - pad, 4), np.float32)
    a[..., 3] = 1
    for k, im in enumerate(ims):
        r, c = divmod(k, cols)
        y = (rows - 1 - r) * (h + pad)
        a[y:y + h, c * (w + pad):c * (w + pad) + w, :3] = im
    img = bpy.data.images.new("_sheet", a.shape[1], a.shape[0], alpha=False)
    set_pixels(img, a)
    s = bpy.context.scene
    s.render.image_settings.file_format = "JPEG"
    s.render.image_settings.quality = quality
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.view_settings.exposure = 0
    img.save_render(out, scene=s)
    log("sheet", out, f"{os.path.getsize(out) / 1e3:.0f} kB")


def args():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []


def show_facing():
    """Replace every material: grey-blue where Godot would draw the face, red where it culls it."""
    m = bpy.data.materials.new("_facing")
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    geo, mx = t.nodes.new("ShaderNodeNewGeometry"), t.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs[6].default_value, mx.inputs[7].default_value = (.35, .42, .5, 1), (1, 0, 0, 1)
    d, e, o = t.nodes.new("ShaderNodeBsdfDiffuse"), t.nodes.new("ShaderNodeEmission"), t.nodes.new("ShaderNodeOutputMaterial")
    s = t.nodes.new("ShaderNodeMixShader")
    t.links.new(geo.outputs["Backfacing"], s.inputs[0])
    t.links.new(d.outputs[0], s.inputs[1])
    e.inputs[0].default_value = (1, 0, 0, 1)
    t.links.new(e.outputs[0], s.inputs[2])
    t.links.new(s.outputs[0], o.inputs[0])
    for ob in bpy.data.objects:
        if ob.type == "MESH":
            for i, sl in enumerate(ob.material_slots):
                if not (sl.material and not sl.material.use_backface_culling):
                    sl.material = m
