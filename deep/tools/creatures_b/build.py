"""From scenes and loose parts to one skinned, unwrapped, baked game mesh."""
import json
import os
import time
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
import sdf
from sdf import F, V, par, sstep

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..'))
OUT = os.path.join(ROOT, 'deep/game/models/creatures')
ART = os.path.join(ROOT, 'deep/docs/art')
TMP = os.environ.get('CREATURE_TMP', '/tmp/creatures_b')
os.makedirs(TMP, exist_ok=True)
T0 = time.time()


def log(*a):
    print(f'[{time.time() - T0:6.1f}s]', *a, flush=True)


# --- loose parts: explicit meshes with their own uv, in metres ---------------------

class Part:
    """v (n,3), quads (m,4) with -1 for triangles, uv (m,4,2) metres, st (n,2) along/across, mat name."""

    def __init__(self, v, f, uv, st, mat, bone, obj='body', uvw=1.0, name=''):
        self.v, self.f, self.uv, self.st = np.asarray(v, F), np.asarray(f, int), np.asarray(uv, F), np.asarray(st, F)
        self.mat, self.bone, self.obj, self.uvw, self.name = mat, bone, obj, uvw, name
        self.hard, self.tset, self.poly = False, 0, None

    def mirror(self):
        fl = lambda b: b if callable(b) else sdf.flipname(b) if isinstance(b, str) else [sdf.flipname(x) for x in b]
        f, uv = self.f.copy(), self.uv.copy()
        quad = f[:, 3] >= 0
        f[quad] = f[quad][:, ::-1]
        uv[quad] = uv[quad][:, ::-1]
        f[~quad, :3] = f[~quad][:, [2, 1, 0]]
        uv[~quad, :3] = uv[~quad][:, [2, 1, 0]]
        bone = self.bone
        if callable(bone):
            src = bone
            bone = lambda P: [(sdf.flipname(b), w) for b, w in src(P * V(-1, 1, 1))]
        else:
            bone = fl(bone)
        q = Part(self.v * V(-1, 1, 1), f, uv, self.st, self.mat, bone, sdf.flipname(self.obj), self.uvw, self.name and self.name + '*')
        q.hard, q.tset, q.poly = self.hard, self.tset, self.poly
        return q


def loft(rings, mat, bone, cap0=True, cap1=True, **kw):
    """Skin a list of rings (k points each, counter-clockwise seen from the far end) into a tube."""
    R = np.asarray(rings, F)
    n, k = R.shape[:2]
    v = R.reshape(-1, 3)
    st = np.stack([np.repeat(np.linspace(0, 1, n), k), np.tile(np.arange(k) / k, n)], 1)
    mid = R.mean(1)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(mid, axis=0), axis=1))])
    per = np.linalg.norm(np.roll(R, -1, 1) - R, axis=2).sum(1)
    f, uv = [], []
    for i in range(n - 1):
        for j in range(k):
            j2 = (j + 1) % k
            f.append((i * k + j, i * k + j2, (i + 1) * k + j2, (i + 1) * k + j))
            u = lambda r, q: ((q / k - 0.5) * per[r], s[r])
            uv.append((u(i, j), u(i, j + 1), u(i + 1, j + 1), u(i + 1, j)))
    v = list(v)
    st = list(st)
    for end, on in ((0, cap0), (n - 1, cap1)):
        if not on:
            continue
        c = len(v)
        v.append(mid[end])
        st.append((end / (n - 1), 0.5))
        ax = R[end] - mid[end]
        e1 = sdf.unit(ax[0])
        nn = sdf.unit(np.cross(ax[0], ax[max(1, k // 4)]))
        e2 = np.cross(nn, e1)
        off = np.array([per.max() + per[end], s[end]])
        p2 = lambda q: (float(ax[q % k] @ e1) + off[0], float(ax[q % k] @ e2) + off[1])
        for j in range(k):
            a, b = end * k + j, end * k + (j + 1) % k
            tri = (b, a, c, -1) if end == 0 else (a, b, c, -1)
            f.append(tri)
            o = tuple(off)
            uv.append((p2(j + 1), p2(j), o, o) if end == 0 else (p2(j), p2(j + 1), o, o))
    return Part(v, f, uv, st, mat, bone, **kw)


def horn(pts, r, mat, bone, n=8, k=7, flat=(1, 1), up=(0, 0, 1), tip=0.03, **kw):
    """Curved tapering hook; the last ring closes to a point."""
    p = sdf.crom(pts, n)
    rad = sdf.interp(r, n) if np.ndim(r) else r * (1 - np.linspace(0, 1, n + 1) ** 1.6 * (1 - tip))
    t, s, m = sdf.frames(p, up)
    a = np.arange(k) / k * 2 * np.pi
    rings = [p[i] + (np.outer(np.cos(a), s[i]) * flat[0] + np.outer(np.sin(a), m[i]) * flat[1]) * rad[i]
             for i in range(n + 1)]
    # side x normal = -tangent, so go the other way round to face outwards
    rings = [q[::-1] for q in rings]
    return loft(rings, mat, bone, cap0=kw.pop('cap0', False), cap1=True, **kw)


def sheet(G, th, mat, bone, mat2=None, **kw):
    """Thin closed sheet from a grid G (nu, nv, 3). th scalar or (nu, nv). Second return is the back side."""
    G = np.asarray(G, F)
    nu, nv = G.shape[:2]
    du, dv = np.gradient(G, axis=0), np.gradient(G, axis=1)
    N = np.cross(du, dv)
    N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
    th = np.broadcast_to(np.asarray(th, F), (nu, nv)).copy()
    su = np.concatenate([np.zeros((1, nv)), np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=2), 0)], 0)
    sv = np.concatenate([np.zeros((nu, 1)), np.cumsum(np.linalg.norm(np.diff(G, axis=1), axis=2), 1)], 1)
    sv = sv - sv[:, nv // 2:nv // 2 + 1]
    su = np.broadcast_to(su.mean(1, keepdims=True), (nu, nv))
    st = np.stack(np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing='ij'), -1).reshape(-1, 2)
    idx = np.arange(nu * nv).reshape(nu, nv)
    parts = []
    for side in (1, -1):
        v = (G + N * th[..., None] * 0.5 * side).reshape(-1, 3)
        f, uv = [], []
        for i in range(nu - 1):
            for j in range(nv - 1):
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                if side < 0:
                    q = q[::-1]
                f.append([idx[a] for a in q])
                uv.append([(sv[a] * side, su[a]) for a in q])
        parts.append(Part(v, f, uv, st, mat if side > 0 or mat2 is None else mat2, bone, **kw))
    return parts


# --- model ----------------------------------------------------------------------------

class Model:
    def __init__(self, name, mats, bones):
        """bones: list of (name, parent, head, tail, up)."""
        self.name, self.mats, self.bones = name, mats, bones
        self.names = [b[0] for b in bones]
        self.segs = {b[0]: (V(b[2]), V(b[3])) for b in bones}
        self.vox = []      # (scene, tris, voxel, obj, uv weight)
        self.parts = []
        self.tau = 0.03
        self.quality = {'normal': 92}      # JPG, by map

    def add_scene(self, scene, tris, voxel, obj='body', uvw=1.0, tau=None, smooth=6, tset=0):
        scene.tset = tset
        self.vox.append((scene, tris, voxel, obj, uvw, tau, smooth))

    def add_part(self, *parts, mirror=False):
        for p in parts:
            self.parts.append(p)
            if mirror:
                self.parts.append(p.mirror())

    # -- meshing

    def low_from_scene(self, scene, tris, voxel):
        pts, quads = scene.mesh(voxel)
        log('  meshed', len(pts))
        me = bpy.data.meshes.new('hi')
        me.from_pydata(pts.tolist(), [], quads.tolist())
        me.update()
        co, fa = drop_bits(me)
        log('  cleaned')
        me = bpy.data.meshes.new('hi2')
        me.from_pydata(co.tolist(), [], fa.tolist())
        ob = bpy.data.objects.new('hi', me)
        bpy.context.collection.objects.link(ob)
        det = [p for p in scene.prims if p.detail > 0 and p.op != 'paint']
        n_hi = len(fa) * 2
        if det:
            w = np.zeros(len(co), F)
            for p in det:
                w = np.maximum(w, p.detail * (1 - sstep(0, 0.02, p.d(co))))
            vg = ob.vertex_groups.new(name='detail')
            q = np.round(w * 10).astype(int)
            for l in range(1, q.max() + 1):
                i = np.flatnonzero(q == l)
                if len(i):
                    vg.add(i.tolist(), l / 10, 'REPLACE')
        dec = ob.modifiers.new('dec', 'DECIMATE')
        dec.ratio = min(1.0, tris / n_hi)
        dec.use_collapse_triangulate = True
        if det:
            dec.vertex_group = 'detail'
            dec.invert_vertex_group = True
            dec.vertex_group_factor = 1.0
        dg = bpy.context.evaluated_depsgraph_get()
        ev = ob.evaluated_get(dg).to_mesh()
        v = np.empty(len(ev.vertices) * 3, F)
        ev.vertices.foreach_get('co', v)
        v = v.reshape(-1, 3)
        f = np.array([p.vertices[:] for p in ev.polygons], int)
        bpy.data.objects.remove(ob)
        log('  decimated')
        # Pull vertices back onto the true surface.
        for _ in range(3):
            g, _s = scene.normal(v, 0.003)
            d = np.clip(scene.eval(v), -voxel, voxel)
            v = v - g * d[:, None] * 0.8
        log(f'  scene: {n_hi} hi tris -> {len(f)}')
        return v, f

    def assemble(self):
        """Make the combined triangle soup: self.v, self.f, per-face and per-vertex data."""
        v, f, uv, sid, obj, lab, st, mat, W, uvw = [], [], [], [], [], [], [], [], [], []
        pidx, hard, tset = [], [], []
        base, lbase = 0, 0
        objs = ['body']
        for si, (scene, tris, voxel, ob, w, tau, smooth) in enumerate(self.vox):
            a, b = self.low_from_scene(scene, tris, voxel)
            if ob not in objs:
                objs.append(ob)
            v.append(a)
            f.append(b + base)
            uv.append(np.zeros((len(b), 3, 2), F))
            sid.append(np.full(len(b), si))
            obj.append(np.full(len(b), objs.index(ob)))
            l = self.charts(scene, a, b)
            log('  charts')
            lab.append(l + lbase)
            lbase += l.max() + 1
            st.append(np.zeros((len(a), 2), F))
            mat.append(np.zeros((len(a), len(self.mats)), F))
            w8 = scene.bone_weights(a, self.names, self.segs, tau or self.tau)
            W.append(smooth_weights(w8, b, smooth))
            uvw.append(np.full(len(b), w, F))
            pidx.append(np.full(len(b), -1))
            hard.append(np.zeros(len(b), bool))
            tset.append(np.full(len(b), scene.tset))
            base += len(a)
        self.n_scene_faces = sum(len(x) for x in f)
        for pi, p in enumerate(self.parts):
            if p.obj not in objs:
                objs.append(p.obj)
            tf, tu = [], []
            for q, u in zip(p.f, p.uv):
                tf.append(q[:3])
                tu.append(u[:3])
                if q[3] >= 0:
                    tf.append(q[[0, 2, 3]])
                    tu.append(u[[0, 2, 3]])
            tf = np.array(tf)
            v.append(p.v)
            f.append(tf + base)
            uv.append(np.array(tu, F))
            sid.append(np.full(len(tf), -1))
            obj.append(np.full(len(tf), objs.index(p.obj)))
            lab.append(np.full(len(tf), lbase))
            lbase += 1
            st.append(p.st)
            m = np.zeros((len(p.v), len(self.mats)), F)
            pm = p.mat(p.v, p.st) if callable(p.mat) else {p.mat: 1.0}
            for n, w in pm.items():
                m[:, self.mats.index(n)] = w
            mat.append(m)
            w8 = np.zeros((len(p.v), len(self.names)), F)
            if callable(p.bone):
                for n, w in p.bone(p.v):
                    w8[:, self.names.index(n)] += w
            elif isinstance(p.bone, str):
                w8[:, self.names.index(p.bone)] = 1
            else:
                w8 = sdf.chain_weights(p.v, p.bone, self.names, self.segs, self.tau)
            W.append(w8)
            uvw.append(np.full(len(tf), p.uvw, F))
            pidx.append(np.full(len(tf), pi))
            hard.append(np.full(len(tf), p.hard))
            tset.append(np.full(len(tf), p.tset))
            base += len(p.v)
        self.objs = objs
        self.v, self.f, self.fuv = np.concatenate(v), np.concatenate(f), np.concatenate(uv)
        self.sid, self.obj, self.lab = np.concatenate(sid), np.concatenate(obj), np.concatenate(lab)
        self.st, self.vmat, self.W = np.concatenate(st), np.concatenate(mat), np.concatenate(W)
        self.uvw = np.concatenate(uvw)
        self.pidx, self.hard, self.tset = np.concatenate(pidx), np.concatenate(hard), np.concatenate(tset)
        self.luv = self.fuv.copy()
        self.edges = sharp_points(self.v, self.f, self.hard)
        # four influences at most
        W = self.W
        o = np.argsort(-W, 1)
        np.put_along_axis(W, o[:, 4:], 0, 1)
        W[W < 0.02] = 0
        W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        log(f'assembled {len(self.v)} verts {len(self.f)} tris')

    def charts(self, scene, v, f):
        """Face labels for uv islands: nearest shape group, split into two sides."""
        c = v[f].mean(1)
        n = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        w = scene.bone_weights(c, self.names, self.segs, 0.004, 0.004)
        b = w.argmax(1)
        lab = np.zeros(len(f), int)
        for i in np.unique(b):
            h, t = self.segs[self.names[i]]
            up = self.bones[i][4]
            y = sdf.unit(t - h)
            x = np.cross(y, sdf.unit(up))
            z = np.cross(sdf.unit(x), y)
            m = b == i
            lab[m] = i * 2 + ((n[m] @ z) > 0)
        nb = neighbours(f)
        for _ in range(12):
            L = np.where(nb >= 0, lab[nb], lab[:, None])
            a, bb, cc = L.T
            lab = np.where(a == bb, a, np.where(bb == cc, bb, np.where(a == cc, a, lab)))
        comp = components(nb, lab)
        for _ in range(6):   # swallow scraps
            cnt = np.bincount(comp)
            small = cnt[comp] < 25
            if not small.any():
                break
            L = np.where(nb >= 0, comp[nb], -1)
            big = np.where(L >= 0, cnt[L], 0)
            j = big.argmax(1)
            take = L[np.arange(len(f)), j]
            grow = small & (take >= 0) & (cnt[take] > cnt[comp])
            comp = np.where(grow, take, comp)
            comp = np.unique(comp, return_inverse=True)[1]
            comp = components(nb, comp)
        return comp

    # -- uv

    def unwrap(self, margin=0.004):
        me = bpy.data.meshes.new('low')
        me.from_pydata(self.v.tolist(), [], self.f.tolist())
        me.update()
        self.me = me
        ob = bpy.data.objects.new('low', me)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        uvl = me.uv_layers.new(name='UVMap')
        uvl.data.foreach_set('uv', self.fuv.reshape(-1))
        ns = self.n_scene_faces
        nb = neighbours(self.f)
        ek = {}
        for e in me.edges:
            ek[tuple(sorted(e.vertices[:]))] = e.index
        cor = np.array([[ek[(min(a, b), max(a, b))] for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0]))]
                        for t in self.f.tolist()])
        sel = np.zeros(len(me.polygons), bool)
        sel[:ns] = True
        bpy.context.tool_settings.mesh_select_mode = (False, False, True)
        a3 = np.linalg.norm(np.cross(self.v[self.f[:, 1]] - self.v[self.f[:, 0]],
                                     self.v[self.f[:, 2]] - self.v[self.f[:, 0]]), axis=1)
        nrm = np.cross(self.v[self.f[:, 1]] - self.v[self.f[:, 0]], self.v[self.f[:, 2]] - self.v[self.f[:, 0]])
        nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-12)
        cen = self.v[self.f].mean(1)
        for it in range(7):
            seam = np.zeros(len(me.edges), bool)
            for k in range(3):
                j = nb[:, k]
                seam[cor[(j < 0) | (self.lab != self.lab[j]), k]] = True
            me.edges.foreach_set('use_seam', seam)
            me.polygons.foreach_set('select', sel)
            me.update()
            bpy.ops.object.mode_set(mode='EDIT')
            bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=0.0)
            bpy.ops.object.mode_set(mode='OBJECT')
            uv = np.empty(len(me.loops) * 2, F)
            me.uv_layers[0].data.foreach_get('uv', uv)
            uv = uv.reshape(-1, 3, 2)
            isl = components(nb, self.lab)
            e1, e2 = uv[:, 1] - uv[:, 0], uv[:, 2] - uv[:, 0]
            a2s = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
            a2 = np.abs(a2s)
            # Split islands that came out stretched or folded over.
            ld = 0.5 * np.log(np.maximum(a2, 1e-12) / np.maximum(a3, 1e-12))
            w = np.bincount(isl, a3)
            mean = np.bincount(isl, ld * a3) / w
            dev = np.sqrt(np.bincount(isl, (ld - mean[isl]) ** 2 * a3) / w)
            fold = 1 - np.abs(np.bincount(isl, a2s)) / np.maximum(np.bincount(isl, a2), 1e-12)
            bad = [i for i in np.flatnonzero((dev > 0.33) | (fold > 0.06))
                   if (isl == i).sum() >= 16 and np.flatnonzero(isl == i)[0] < ns]
            if not bad or it == 6:
                break
            lab = isl.copy()
            top = lab.max() + 1
            for i in bad:
                m = np.flatnonzero(isl == i)
                X = nrm[m] if it % 2 == 0 else cen[m]
                X = X - (X * a3[m, None]).sum(0) / a3[m].sum()
                ax = np.linalg.eigh((X * a3[m, None]).T @ X)[1][:, -1]
                s = X @ ax
                lab[m[s > (0 if it % 2 == 0 else np.median(s))]] = top
                top += 1
            for _ in range(5):
                L = np.where((nb >= 0) & (isl[nb] == isl[:, None]), lab[nb], lab[:, None])
                p, q, r = L.T
                lab = np.where(p == q, p, np.where(q == r, q, np.where(p == r, p, lab)))
            self.lab = merge_scraps(nb, components(nb, lab), isl, 8)
        log(f'  uv stretch: worst {dev.max():.2f}, {len(bad)} bad, pass {it}')
        # Same texel density everywhere, times the wanted weight.
        k = np.sqrt(np.bincount(isl, a3) / np.maximum(np.bincount(isl, a2), 1e-12))
        w = np.bincount(isl, self.uvw) / np.bincount(isl)
        uv *= (k * w)[isl][:, None, None]
        me.uv_layers[0].data.foreach_set('uv', uv.reshape(-1))
        for ts in np.unique(self.tset):
            me.polygons.foreach_set('select', self.tset == ts)
            me.update()
            bpy.ops.object.mode_set(mode='EDIT')
            bpy.ops.uv.select_all(action='SELECT')
            bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=margin,
                                    shape_method=os.environ.get('PACK', 'CONCAVE'))
            bpy.ops.object.mode_set(mode='OBJECT')
        me.uv_layers[0].data.foreach_get('uv', uv.reshape(-1))
        uv2 = np.empty(len(me.loops) * 2, F)
        me.uv_layers[0].data.foreach_get('uv', uv2)
        self.fuv = uv2.reshape(-1, 3, 2)
        e1, e2 = self.fuv[:, 1] - self.fuv[:, 0], self.fuv[:, 2] - self.fuv[:, 0]
        used = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]).sum() / 2 / len(np.unique(self.tset))
        log(f'uv: {isl.max() + 1} islands, {used:.0%} used')
        bpy.data.objects.remove(ob)

    # -- bake

    def bake(self, paint, size=2048, **kw):
        self.tex = {}
        for ts in np.unique(self.tset):
            self._bake(paint, int(ts), size, **kw)

    def shade_normals(self):
        """Machined parts get face-weighted normals so chamfers read as rounded edges."""
        me = self.me
        nor = np.empty(len(me.loops) * 3, F)
        me.loops.foreach_get('normal', nor)
        nor = nor.reshape(-1, 3, 3)
        hf = np.flatnonzero(self.hard)
        if not len(hf):
            return
        fn = np.cross(self.v[self.f[:, 1]] - self.v[self.f[:, 0]], self.v[self.f[:, 2]] - self.v[self.f[:, 0]])
        ar = np.linalg.norm(fn, axis=1)
        un = fn / np.maximum(ar, 1e-12)[:, None]
        at = {}
        for i in hf:
            for c in range(3):
                at.setdefault(self.f[i, c], []).append(i)
        for i in hf:
            for c in range(3):
                fs = np.array(at[self.f[i, c]])
                fs = fs[(un[fs] @ un[i]) > .55]
                n = (un[fs] * (ar[fs] ** 1.0)[:, None]).sum(0)
                nor[i, c] = n / max(np.linalg.norm(n), 1e-9)
        me.normals_split_custom_set(nor.reshape(-1, 3).tolist())
        me.update()

    def _bake(self, paint, ts, size, sharp=None, cage=0.02, sdf_ao=0.05):
        """paint(ctx) returns dict(albedo, rough, metal, emit, height)."""
        me = self.me
        for p in me.polygons:
            p.use_smooth = True
        if not getattr(self, 'normed', False):
            self.shade_normals()
            self.normed = True
        me.calc_tangents(uvmap='UVMap')
        n = len(me.loops)
        nor, tan, sgn = np.empty(n * 3, F), np.empty(n * 3, F), np.empty(n, F)
        me.loops.foreach_get('normal', nor)
        me.loops.foreach_get('tangent', tan)
        me.loops.foreach_get('bitangent_sign', sgn)
        nor, tan, sgn = nor.reshape(-1, 3, 3), tan.reshape(-1, 3, 3), sgn.reshape(-1, 3)
        if getattr(self, 'vao', None) is None:
            self.vao = vertex_ao(self.v, self.f, nor)
        ao = self.vao
        mine = np.flatnonzero(self.tset == ts)
        tri, bar = raster(self.fuv[mine], size)
        tri = np.where(tri >= 0, mine[tri], -1)
        hit = np.flatnonzero(tri >= 0)
        T, B = tri[hit], bar[hit]
        lerp = lambda a: (a[T] * B.reshape(B.shape + (1,) * (a.ndim - 2))).sum(1)
        P = lerp(self.v[self.f])
        N0 = lerp(nor)
        Tn = lerp(tan)
        sg = sgn[T, 0]
        Nn = N0 / np.maximum(np.linalg.norm(N0, axis=1, keepdims=True), 1e-9)
        A = lerp(ao[self.f])
        st = np.clip(lerp(self.st[self.f]), 0, 1)
        M = lerp(self.vmat[self.f])
        sid = self.sid[T]
        G, curv, cav = Nn.copy(), np.zeros(len(P), F), np.ones(len(P), F)
        log(f'raster {len(P)} texels')
        for si, sc in enumerate(self.vox):
            scene = sc[0]
            m = np.flatnonzero(sid == si)
            if not len(m):
                continue
            q, nn = P[m], Nn[m]
            s = np.full(len(m), cage, F)
            live = np.arange(len(m))
            for _ in range(8):
                e = np.clip(scene.eval(q[live] + nn[live] * s[live, None]), -cage, cage)
                s[live] -= e * 0.9
                live = live[np.abs(e) > 3e-4]
                if not len(live):
                    break
            s = np.clip(s, -cage * 1.5, cage)
            q = q + nn * s[:, None]
            P[m] = q
            d, mm = scene.eval(q, mat=True)
            M[m] = mm
            g, _s = scene.normal(q)
            # A texel that missed keeps the mesh normal.
            ok = (np.abs(d) < 0.006) & ((g * nn).sum(1) > 0.05)
            G[m] = np.where(ok[:, None], g, nn)
            curv[m] = np.clip(scene.curvature(q, 0.012), -200, 200)
            c = np.zeros(len(m), F)
            for h in (sdf_ao * 0.25, sdf_ao * 0.6, sdf_ao):
                c += np.clip(scene.eval(q + G[m] * h, band=sdf_ao + 0.02) / h, 0, 1)
            cav[m] = c / 3
            log(f'  scene {si}: {len(m)} texels')
        M /= np.maximum(M.sum(1, keepdims=True), 1e-6)
        pt = self.pidx[T]
        edge = np.full(len(P), 1.0, F)
        hd = np.flatnonzero(self.hard[T])
        if len(hd) and len(self.edges):
            edge[hd] = nearest(self.edges, P[hd])
        ctx = dict(pidx=pt, luv=lerp(self.luv), edge=edge, names=[p.name for p in self.parts], tset=ts, P=P, N=G, M=M, st=st, ao=np.clip(A, 0, 1) * (0.25 + 0.75 * cav), cav=cav, curv=curv, sid=sid,
                   part=sid < 0, bone=self.W, tri=T, lab=self.lab[T],
                   m={n: M[:, i] for i, n in enumerate(self.mats)})
        res = paint(ctx)
        hf = res['height']
        e = F(0.0008)
        h0 = par(hf, P, M, st)
        gh = np.stack([par(hf, P + e * a, M, st) - h0 for a in np.eye(3, dtype=F)], 1) / e
        gh -= (gh * G).sum(1, keepdims=True) * G
        D = G - gh
        D /= np.linalg.norm(D, axis=1, keepdims=True)
        # Into the mikktspace frame used by engines: unnormalised interpolated basis.
        Bn = np.cross(N0, Tn) * sg[:, None]
        det = (Tn * np.cross(Bn, N0)).sum(1)
        det = np.where(np.abs(det) < 1e-6, 1e-6, det)
        tx = (D * np.cross(Bn, N0)).sum(1) / det
        ty = (D * np.cross(N0, Tn)).sum(1) / det
        tz = (D * np.cross(Tn, Bn)).sum(1) / det
        tn = np.stack([tx, ty, np.maximum(tz, 0.02)], 1)
        if 'texel_height' in res:
            # bolts and seams are drawn in texture space, so slope comes straight from the image
            hi = np.zeros(size * size, F)
            hi[hit] = res['texel_height']
            hi = hi.reshape(size, size)
            ok = (tri >= 0).reshape(size, size)
            e1, e2 = self.fuv[mine][:, 1] - self.fuv[mine][:, 0], self.fuv[mine][:, 2] - self.fuv[mine][:, 0]
            a2 = np.abs(e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0])
            g = self.f[mine]
            a3 = np.linalg.norm(np.cross(self.v[g[:, 1]] - self.v[g[:, 0]], self.v[g[:, 2]] - self.v[g[:, 0]]), axis=1)
            px = np.zeros(len(self.f), F)
            px[mine] = np.sqrt(a3 / np.maximum(a2, 1e-12)) / size         # metres per texel
            dx = np.where(np.roll(ok, -1, 1) & np.roll(ok, 1, 1), (np.roll(hi, -1, 1) - np.roll(hi, 1, 1)) / 2, 0).reshape(-1)[hit] / px[T]
            dy = np.where(np.roll(ok, -1, 0) & np.roll(ok, 1, 0), (np.roll(hi, -1, 0) - np.roll(hi, 1, 0)) / 2, 0).reshape(-1)[hit] / px[T]
            tn[:, 0] -= np.clip(dx, -2, 2)
            tn[:, 1] -= np.clip(dy, -2, 2)
        tn /= np.linalg.norm(tn, axis=1, keepdims=True)
        log('normals done')
        orm = np.stack([ctx['ao'] if 'ao' not in res else res['ao'], res['rough'], res['metal']], 1)
        tex = self.tex[ts] = {}
        for key, val, bg in (('albedo', srgb(res['albedo']), None), ('orm', orm, None),
                             ('normal', tn * 0.5 + 0.5, (0.5, 0.5, 1)), ('emit', srgb(res['emit']), None)):
            img = np.zeros((size * size, 3), F)
            img[hit] = np.clip(val, 0, 1)
            mask = np.zeros(size * size, bool)
            mask[hit] = True
            img = dilate(img.reshape(size, size, 3), mask.reshape(size, size), 12, bg)
            path = os.path.join(TMP, f'{self.name}{ts or ""}_{key}.jpg')
            save_jpg(path, img[::-1], self.quality.get(key, 88))
            tex[key] = path
        log('textures written')

    # -- cache, so that motion or paint can be reworked alone

    KEEP = ('v', 'f', 'fuv', 'sid', 'obj', 'lab', 'st', 'vmat', 'W', 'uvw', 'objs', 'n_scene_faces', 'pidx', 'hard', 'tset', 'luv', 'edges')

    def store(self):
        np.savez(os.path.join(TMP, self.name + '_geo.npz'), **{k: getattr(self, k) for k in self.KEEP})

    def restore(self):
        z = np.load(os.path.join(TMP, self.name + '_geo.npz'))
        for k in self.KEEP:
            setattr(self, k, z[k])
        self.objs = [str(x) for x in self.objs]
        self.me = bpy.data.meshes.new('low')
        self.me.from_pydata(self.v.tolist(), [], self.f.tolist())
        self.me.uv_layers.new(name='UVMap').data.foreach_set('uv', self.fuv.reshape(-1))
        for p in self.me.polygons:
            p.use_smooth = True
        self.tex = {int(ts): {k: os.path.join(TMP, f'{self.name}{ts or ""}_{k}.jpg') for k in ('albedo', 'orm', 'normal', 'emit')}
                    for ts in np.unique(self.tset)}

    def make(self, args, paint, size=2048, **kw):
        """geo: reuse the mesh and rebake. tex: reuse mesh and textures."""
        if 'geo' in args or 'tex' in args:
            self.restore()
        else:
            self.assemble()
            self.unwrap()
            self.store()
        if 'tex' not in args:
            self.bake(paint, size=size, **kw)
        else:
            self.shade_normals()

    # -- blender objects

    def armature(self):
        ar = bpy.data.armatures.new(self.name + '_rig')
        ob = bpy.data.objects.new(self.name, ar)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode='EDIT')
        from mathutils import Vector
        for n, parent, h, t, up in self.bones:
            b = ar.edit_bones.new(n)
            b.head, b.tail = Vector([float(x) for x in h]), Vector([float(x) for x in t])
            b.align_roll(Vector([float(x) for x in up]))
            if parent:
                b.parent = ar.edit_bones[parent]
        bpy.ops.object.mode_set(mode='OBJECT')
        self.arm = ob
        return ob

    def build_objects(self, emission=1.0, mats=None):
        """One object per name in self.objs, skinned to the armature."""
        mats = {ts: make_material(self.name + ('' if not ts else f'_{ts + 1}'), t, emission) for ts, t in self.tex.items()}
        arm = self.arm
        self.meshes = []
        n = len(self.f)
        nor = np.empty(len(self.me.loops) * 3, F)
        self.me.loops.foreach_get('normal', nor)
        nor = nor.reshape(-1, 3, 3)
        for oi, name in enumerate(self.objs):
            fs = np.flatnonzero(self.obj == oi)
            if not len(fs):
                continue
            used, inv = np.unique(self.f[fs], return_inverse=True)
            me = bpy.data.meshes.new(name)
            me.from_pydata(self.v[used].tolist(), [], inv.reshape(-1, 3).tolist())
            uvl = me.uv_layers.new(name='UVMap')
            uvl.data.foreach_set('uv', self.fuv[fs].reshape(-1))
            if getattr(self, 'uv2', None) is not None:
                me.uv_layers.new(name='Flow').data.foreach_set('uv', self.uv2[self.f[fs]].astype(F).reshape(-1))
            me.polygons.foreach_set('use_smooth', np.ones(len(fs), bool))
            me.normals_split_custom_set(nor[fs].reshape(-1, 3).tolist())
            ob = bpy.data.objects.new(name, me)
            bpy.context.collection.objects.link(ob)
            use = np.unique(self.tset[fs])
            for ts in use:
                me.materials.append(mats[int(ts)])
            me.polygons.foreach_set('material_index', np.searchsorted(use, self.tset[fs]).astype(np.int32))
            W = self.W[used]
            for bi in np.flatnonzero(W.max(0) > 0):
                vg = ob.vertex_groups.new(name=self.names[bi])
                for vi in np.flatnonzero(W[:, bi] > 0):
                    vg.add([int(vi)], float(W[vi, bi]), 'REPLACE')
            ob.parent = arm
            ob.modifiers.new('rig', 'ARMATURE').object = arm
            self.meshes.append(ob)
            log(f'object {name}: {len(fs)} tris')

    def export(self, info):
        os.makedirs(OUT, exist_ok=True)
        path = os.path.join(OUT, self.name + '.glb')
        bpy.ops.object.select_all(action='DESELECT')
        for o in [self.arm] + self.meshes:
            o.select_set(True)
        bpy.context.scene.render.fps = 30
        bpy.ops.export_scene.gltf(
            filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_tangents=True,
            export_image_format='AUTO', export_animations=True, export_animation_mode='ACTIONS',
            export_force_sampling=True, export_optimize_animation_size=True, export_skins=True,
            export_influence_nb=4, export_def_bones=False, export_rest_position_armature=True,
            export_anim_slide_to_zero=True, export_morph=False)
        json.dump(info, open(os.path.join(OUT, self.name + '.json'), 'w'), indent='\t')
        log(f'exported {path} {os.path.getsize(path) / 1e6:.1f} MB')


def sharp_points(v, f, hard, step=.012):
    """Points along convex creases of the machined parts, for edge wear."""
    hf = np.flatnonzero(hard)
    if not len(hf):
        return np.zeros((0, 3), F)
    g = f[hf]
    n = np.cross(v[g[:, 1]] - v[g[:, 0]], v[g[:, 2]] - v[g[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    nb = neighbours(g)
    out = []
    for k in range(3):
        j = nb[:, k]
        i = np.flatnonzero((j >= 0) & (np.arange(len(g)) < j))
        cos = (n[i] * n[j[i]]).sum(1)
        a, b = v[g[i, k]], v[g[i, (k + 1) % 3]]
        apex = v[g[j[i]]].mean(1)
        convex = ((apex - a) * n[i]).sum(1) < -1e-5
        for q in np.flatnonzero((cos < .9) & convex):
            m = max(2, int(np.linalg.norm(b[q] - a[q]) / step) + 1)
            t = np.linspace(0, 1, m)[:, None]
            out.append(a[q] * (1 - t) + b[q] * t)
    return np.vstack(out).astype(F) if out else np.zeros((0, 3), F)


def nearest(pts, P):
    from mathutils.kdtree import KDTree
    kd = KDTree(len(pts))
    for i, p in enumerate(pts.tolist()):
        kd.insert(p, i)
    kd.balance()
    out = sdf.shared(len(P))

    def run(ix):
        out[ix] = [kd.find(p)[2] for p in P[ix].tolist()]
    sdf.forked(np.array_split(np.arange(len(P)), 32), run)
    return out


# --- helpers ------------------------------------------------------------------------------

def neighbours(f):
    """For every face, the face across each edge (i, i+1), or -1."""
    n = len(f)
    a = f[:, [0, 1, 2]].reshape(-1)
    b = f[:, [1, 2, 0]].reshape(-1)
    k = np.minimum(a, b) * (f.max() + 1) + np.maximum(a, b)
    o = np.argsort(k, kind='stable')
    ks = k[o]
    out = np.full(n * 3, -1)
    same = np.flatnonzero(ks[1:] == ks[:-1])
    out[o[same]] = o[same + 1] // 3
    out[o[same + 1]] = o[same] // 3
    return out.reshape(n, 3)


def components(nb, lab):
    """Connected faces with equal label, by repeated minimum spreading."""
    ok = (nb >= 0) & (lab[nb] == lab[:, None])
    c = np.arange(len(nb))
    while True:
        m = np.where(ok, c[nb], len(nb)).min(1)
        n = np.minimum(c, m)
        n = np.minimum(n, n[n])
        if (n == c).all():
            break
        c = n
    return np.unique(c, return_inverse=True)[1]


def merge_scraps(nb, comp, within, least):
    """Give tiny islands to a neighbour that was in the same parent island."""
    for _ in range(5):
        cnt = np.bincount(comp)
        ok = (nb >= 0) & (within[nb] == within[:, None]) & (comp[nb] != comp[:, None])
        size = np.where(ok, cnt[comp[nb]], 0)
        j = size.argmax(1)
        r = np.arange(len(nb))
        grow = (cnt[comp] < least) & (size[r, j] > cnt[comp])
        if not grow.any():
            break
        comp = components(nb, np.where(grow, comp[nb[r, j]], comp))
    return comp


def drop_bits(me, keep=0.02):
    """Keep outward shells that are not tiny; discards sealed inner cavities."""
    v = np.empty(len(me.vertices) * 3, F)
    me.vertices.foreach_get('co', v)
    v = v.reshape(-1, 3)
    f = np.array([p.vertices[:] for p in me.polygons], int)
    c = np.arange(len(v))
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 3]]])
    while True:
        m = np.minimum(c[e[:, 0]], c[e[:, 1]])
        n = c.copy()
        np.minimum.at(n, e[:, 0], m)
        np.minimum.at(n, e[:, 1], m)
        n = n[n]
        if (n == c).all():
            break
        c = n
    lab = np.unique(c, return_inverse=True)[1]
    fl = lab[f[:, 0]]
    cen = v[f].mean(1)
    n = np.cross(v[f[:, 2]] - v[f[:, 0]], v[f[:, 3]] - v[f[:, 1]]) / 2
    vol = np.bincount(fl, (cen * n).sum(1) / 3)
    good = vol > keep * np.abs(vol).max()
    if not good.any():
        raise ValueError(f'no outward component: {vol}')
    if (~good).any():
        log(f'  dropped {int((~good).sum())} of {len(good)} shells')
    f = f[good[fl]]
    used, inv = np.unique(f, return_inverse=True)
    return v[used], inv.reshape(-1, 4)


def smooth_weights(W, f, it):
    if not it:
        return W
    e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    n = np.bincount(e[:, 0], minlength=len(W))[:, None]
    for _ in range(it):
        S = np.zeros_like(W)
        np.add.at(S, e[:, 0], W[e[:, 1]])
        W = 0.5 * W + 0.5 * S / np.maximum(n, 1)
    return W


def vertex_ao(v, f, nor, rays=48, reach=0.5):
    N = np.zeros_like(v)
    np.add.at(N, f.reshape(-1), nor.reshape(-1, 3))
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    bvh = BVHTree.FromPolygons(v.tolist(), f.tolist())
    rng = np.random.default_rng(1)
    d = rng.normal(size=(rays, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    out = sdf.shared(len(v))

    def run(job):
        for i in job:
            q = d + N[i] * 1.02
            o = (v[i] + N[i] * 0.004).tolist()
            s = 0.0
            for r in q.tolist():
                h = bvh.ray_cast(o, r, reach)[3]
                s += 1.0 if h is None else (h / reach) ** 0.7
            out[i] = s / rays
    sdf.forked(np.array_split(np.arange(len(v)), 32), run)
    log('vertex ao done')
    return out


def raster(uv, size):
    """Texel -> triangle index and barycentrics; edges are padded by half a texel."""
    tri = np.full(size * size, -1, np.int32)
    bar = np.zeros((size * size, 3), F)
    X = uv * size - 0.5
    lo = np.maximum(np.floor(X.min(1) - 0.7).astype(int), 0)
    hi = np.minimum(np.ceil(X.max(1) + 0.7).astype(int), size - 1)
    for i in range(len(uv)):
        a, b, c = X[i].astype(np.float64)
        det = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        if abs(det) < 1e-9:
            continue
        x = np.arange(lo[i, 0], hi[i, 0] + 1)
        y = np.arange(lo[i, 1], hi[i, 1] + 1)
        xx, yy = np.meshgrid(x, y)
        w1 = ((xx - a[0]) * (c[1] - a[1]) - (yy - a[1]) * (c[0] - a[0])) / det
        w2 = ((b[0] - a[0]) * (yy - a[1]) - (b[1] - a[1]) * (xx - a[0])) / det
        w0 = 1 - w1 - w2
        # slack of about 0.7 texel per edge
        h = 0.7 * np.array([np.hypot(*(c - b)), np.hypot(*(c - a)), np.hypot(*(b - a))]) / abs(det)
        idx = (yy * size + xx)
        inside = (w0 >= 0) & (w1 >= 0) & (w2 >= 0)
        near = (w0 >= -h[0]) & (w1 >= -h[1]) & (w2 >= -h[2])
        k = np.where(near & (inside | (tri[idx] < 0)))
        j = idx[k]
        tri[j] = i
        bar[j] = np.stack([w0[k], w1[k], w2[k]], 1)
    return tri, bar


def dilate(img, mask, n, bg):
    img, mask = img.copy(), mask.copy()
    mean = img[mask].mean(0) if bg is None else np.array(bg, F)
    for _ in range(n):
        acc = np.zeros_like(img)
        cnt = np.zeros(mask.shape, F)
        for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            m = np.roll(mask, (dy, dx), (0, 1))
            acc += np.roll(img, (dy, dx), (0, 1)) * m[..., None]
            cnt += m
        new = ~mask & (cnt > 0)
        img[new] = acc[new] / cnt[new][:, None]
        mask |= new
    img[~mask] = mean
    return img


def srgb(x):
    x = np.clip(x, 0, 1)
    return np.where(x <= 0.0031308, x * 12.92, 1.055 * np.maximum(x, 1e-9) ** (1 / 2.4) - 0.055)


def save_jpg(path, img, q=88):
    import OpenImageIO as oiio
    a = (np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8)
    out = oiio.ImageOutput.create(path)
    spec = oiio.ImageSpec(a.shape[1], a.shape[0], 3, 'uint8')
    spec.attribute('CompressionQuality', q)
    spec.attribute('jpeg:subsampling', '4:4:4')
    out.open(path, spec)
    out.write_image(np.ascontiguousarray(a))
    out.close()


def load_img(path):
    import OpenImageIO as oiio
    i = oiio.ImageInput.open(path)
    a = i.read_image('float')
    i.close()
    return a[..., :3]


def make_material(name, tex, emission):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bs = nt.nodes['Principled BSDF']

    def img(key, cs):
        n = nt.nodes.new('ShaderNodeTexImage')
        n.image = bpy.data.images.load(tex[key])
        n.image.colorspace_settings.name = cs
        return n
    L = nt.links.new
    L(img('albedo', 'sRGB').outputs[0], bs.inputs['Base Color'])
    o = img('orm', 'Non-Color')
    sep = nt.nodes.new('ShaderNodeSeparateColor')
    L(o.outputs[0], sep.inputs[0])
    L(sep.outputs[1], bs.inputs['Roughness'])
    L(sep.outputs[2], bs.inputs['Metallic'])
    # The exporter picks up occlusion from this group.
    g = bpy.data.node_groups.get('glTF Material Output')
    if g is None:
        g = bpy.data.node_groups.new('glTF Material Output', 'ShaderNodeTree')
        g.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
    gn = nt.nodes.new('ShaderNodeGroup')
    gn.node_tree = g
    L(sep.outputs[0], gn.inputs['Occlusion'])
    nm = nt.nodes.new('ShaderNodeNormalMap')
    L(img('normal', 'Non-Color').outputs[0], nm.inputs['Color'])
    L(nm.outputs[0], bs.inputs['Normal'])
    L(img('emit', 'sRGB').outputs[0], bs.inputs['Emission Color'])
    bs.inputs['Emission Strength'].default_value = emission
    return m
