"""Small hard-surface kit. Parts are bpy objects tagged with a material and a bone.

Weapon space: +Y along the barrel, +Z up, +X right, metres.
"""
import math
import bpy
import bmesh
from mathutils import Matrix, Vector, Quaternion

V = Vector


def basis(d, up=None):
    """Rotation taking +Z to d."""
    d = V(d).normalized()
    up = V(up) if up else (V((0, 0, 1)) if abs(d.z) < .95 else V((0, 1, 0)))
    x = up.cross(d).normalized()
    y = d.cross(x)
    return Matrix((x, y, d)).transposed().to_4x4()


def rot(rx=0, ry=0, rz=0):
    r = math.radians
    return (Matrix.Rotation(r(rz), 4, 'Z') @ Matrix.Rotation(r(ry), 4, 'Y') @ Matrix.Rotation(r(rx), 4, 'X'))


def spline(pts, n=6, closed=False):
    """Catmull-Rom through pts."""
    p = [V(a) for a in pts]
    out = []
    m = len(p)
    for i in range(m if closed else m - 1):
        a, b = p[i], p[(i + 1) % m]
        z = p[i - 1] if (i or closed) else a * 2 - b
        c = p[(i + 2) % m] if (closed or i + 2 < m) else b * 2 - a
        for k in range(n):
            t = k / n
            out.append(.5 * ((2 * a) + (b - z) * t + (2 * z - 5 * a + 4 * b - c) * t * t
                             + (3 * a - z - 3 * b + c) * t ** 3))
    if not closed:
        out.append(p[-1])
    return out


def arc(cx, cy, r, a0, a1, n=8):
    return [(cx + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)),
             cy + r * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]


class Kit:
    def __init__(self, detail=1.):
        self.parts = []
        self.detail = detail    # below 1: fewer sides on small round parts, for things seen from further away

    def sides(self, seg, r):
        return seg if self.detail >= 1 or r > .075 or seg < 8 else max(6, round(seg * self.detail))

    # -- core -------------------------------------------------------------
    def add(self, bm, mat, bone='weapon', bevel=0., segs=2, angle=32, flat=False, sharp=38):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new(mat)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(mat, me)
        bpy.context.scene.collection.objects.link(ob)
        ob['mat'], ob['bone'] = mat, bone
        if bevel:
            self.mod(ob, 'BEVEL', width=bevel, segments=segs, limit_method='ANGLE',
                     angle_limit=math.radians(angle), use_clamp_overlap=True, miter_outer='MITER_ARC'
                     if segs > 1 else 'MITER_SHARP')
        for p in ob.data.polygons:
            p.use_smooth = not flat
        ob['sharp'] = sharp
        self.parts.append(ob)
        return ob

    @staticmethod
    def mod(ob, kind, **kw):
        m = ob.modifiers.new('m', kind)
        for k, v in kw.items():
            setattr(m, k, v)
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        ob.modifiers.clear()
        old = ob.data
        ob.data = me
        bpy.data.meshes.remove(old)

    def cut(self, ob, *cutters, op='DIFFERENCE'):
        """Boolean the raw shape; call before adding fine detail. Cutters are removed."""
        for c in cutters:
            self.mod(ob, 'BOOLEAN', object=c, operation=op, solver='EXACT')
            self.parts.remove(c)
            bpy.data.objects.remove(c)
        for p in ob.data.polygons:
            p.use_smooth = True
        return ob

    def bevel(self, ob, w, segs=2, angle=32):
        self.mod(ob, 'BEVEL', width=w, segments=segs, limit_method='ANGLE', angle_limit=math.radians(angle),
                 use_clamp_overlap=True)
        for p in ob.data.polygons:
            p.use_smooth = True
        return ob

    def xform(self, obs, m):
        for o in (obs if isinstance(obs, (list, tuple)) else [obs]):
            o.data.transform(m)
            if m.is_negative:
                o.data.flip_normals()
        return obs

    def mark(self):
        return len(self.parts)

    def since(self, i):
        return self.parts[i:]

    def dup(self, ob, m=None, bone=None):
        o = ob.copy()
        o.data = ob.data.copy()
        bpy.context.scene.collection.objects.link(o)
        self.parts.append(o)
        if m is not None:
            self.xform(o, m)
        if bone:
            o['bone'] = bone
        return o

    # -- shapes -----------------------------------------------------------
    def box(self, c, s, mat, bone='weapon', bevel=.0015, segs=2, r=None, taper=None):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            if taper:  # (sx, sy) scale of the +Z end
                if v.co.z > 0:
                    v.co.x *= taper[0]
                    v.co.y *= taper[1]
            v.co = V((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
        bm.transform(Matrix.Translation(c) @ (r if r else Matrix()))
        return self.add(bm, mat, bone, bevel, segs)

    def prism(self, outline, x0, x1, mat, bone='weapon', bevel=.002, segs=2, m=None, holes=()):
        """Outline in (y, z), extruded over x."""
        bm = bmesh.new()

        def ring(pts, x):
            return [bm.verts.new((x, p[0], p[1])) for p in pts]
        a, b = ring(outline, x0), ring(outline, x1)
        n = len(a)
        for i in range(n):
            bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
        bm.faces.new(a)
        bm.faces.new(b[::-1])
        if m:
            bm.transform(m)
        return self.add(bm, mat, bone, bevel, segs)

    def lathe(self, prof, p, d, mat, bone='weapon', seg=24, bevel=0., segs=1, up=None, cap=True, start=0.,
              sharp=38):
        """prof: [(radius, height)] along d from p."""
        seg = self.sides(seg, max(r for r, _ in prof))
        bm = bmesh.new()
        aux = bm.loops.layers.uv.new('aux')
        rings = []
        for r, h in prof:
            if r <= 1e-6:
                rings.append([bm.verts.new((0, 0, h))])
            else:
                rings.append([bm.verts.new((r * math.cos(start + 2 * math.pi * k / seg),
                                            r * math.sin(start + 2 * math.pi * k / seg), h)) for k in range(seg)])
        ln = [0]
        for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
            ln.append(ln[-1] + math.hypot(r1 - r0, h1 - h0))
        for i, (a, b) in enumerate(zip(rings, rings[1:])):
            for k in range(seg):
                j = (k + 1) % seg
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    vs, uv = (a[0], b[j], b[k]), ((k, i), (k + 1, i + 1), (k, i + 1))
                elif len(b) == 1:
                    vs, uv = (a[k], a[j], b[0]), ((k, i), (k + 1, i), (k, i + 1))
                else:
                    vs, uv = (a[k], a[j], b[j], b[k]), ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))
                f = bm.faces.new(vs)
                for l, (u, w) in zip(f.loops, uv):
                    l[aux].uv = (u / seg, ln[w])
        if cap:
            for ring in (rings[0], rings[-1]):
                if len(ring) > 1:
                    bm.faces.new(ring)
        bm.transform(Matrix.Translation(p) @ basis(d, up))
        return self.add(bm, mat, bone, bevel, segs, sharp=sharp)

    def cyl(self, p0, p1, r, mat, bone='weapon', seg=20, bevel=.001, r2=None, segs=1, up=None):
        p0, p1 = V(p0), V(p1)
        h = (p1 - p0).length
        r2 = r if r2 is None else r2
        b = min(bevel, h * .45, max(r, r2) * .45)
        prof = [(r - b, 0), (r, b), (r2, h - b), (r2 - b, h)] if b else [(r, 0), (r2, h)]
        return self.lathe(prof, p0, p1 - p0, mat, bone, seg, up=up, sharp=50)

    def pipe(self, p0, p1, ro, ri, mat, bone='weapon', seg=24, bevel=.0008, depth=None, inner=None, up=None):
        """Hollow at the p1 end to `depth`."""
        p0, p1 = V(p0), V(p1)
        h = (p1 - p0).length
        d = depth or h * .98
        b = bevel
        o = self.lathe([(ro - b, 0), (ro, b), (ro, h - b), (ro - b, h), (ri + b * .6, h), (ri, h - b), (ri, h - d)],
                       p0, p1 - p0, mat, bone, seg, up=up)
        return o

    def ring(self, p, d, r, t, w, mat, bone='weapon', seg=24, bevel=.0008, up=None):
        """Band of inner radius r, thickness t, width w centred on p."""
        b = min(bevel, t * .45, w * .45)
        prof = [(r, -w / 2), (r + t - b, -w / 2), (r + t, -w / 2 + b), (r + t, w / 2 - b), (r + t - b, w / 2),
                (r, w / 2)]
        return self.lathe(prof, p, d, mat, bone, seg, up=up, cap=False)

    def torus(self, p, d, R, r, mat, bone='weapon', seg=20, n=8):
        seg = self.sides(seg, R)
        bm = bmesh.new()
        aux = bm.loops.layers.uv.new('aux')
        g = [[bm.verts.new(((R + r * math.cos(2 * math.pi * j / n)) * math.cos(2 * math.pi * i / seg),
                            (R + r * math.cos(2 * math.pi * j / n)) * math.sin(2 * math.pi * i / seg),
                            r * math.sin(2 * math.pi * j / n))) for j in range(n)] for i in range(seg)]
        for i in range(seg):
            for j in range(n):
                bm.faces.new((g[i][j], g[(i + 1) % seg][j], g[(i + 1) % seg][(j + 1) % n], g[i][(j + 1) % n]))
        bm.transform(Matrix.Translation(p) @ basis(d))
        return self.add(bm, mat, bone)

    def tube(self, pts, r, mat, bone='weapon', seg=10, n=6, cap=True, rf=None, closed=False):
        """Swept tube along a spline. rf(t) scales the radius."""
        seg = self.sides(seg, r)
        p = spline(pts, n, closed) if n > 1 else [V(a) for a in pts]
        bm = bmesh.new()
        aux = bm.loops.layers.uv.new('aux')
        m = len(p)
        tan = []
        for i in range(m):
            a = p[(i - 1) % m] if (closed or i) else p[0]
            b = p[(i + 1) % m] if (closed or i < m - 1) else p[-1]
            tan.append((b - a).normalized())
        nrm = tan[0].orthogonal().normalized()
        rings, s = [], [0]
        for i in range(m):
            if i:
                nrm = (tan[i - 1].rotation_difference(tan[i]) @ nrm)
                nrm = (nrm - tan[i] * nrm.dot(tan[i])).normalized()
                s.append(s[-1] + (p[i] - p[i - 1]).length)
            bn = tan[i].cross(nrm)
            rr = r * (rf(i / (m - 1)) if rf else 1)
            rings.append([bm.verts.new(p[i] + (nrm * math.cos(2 * math.pi * k / seg)
                                               + bn * math.sin(2 * math.pi * k / seg)) * rr) for k in range(seg)])
        s.append(s[-1] + (p[0] - p[-1]).length)
        for i in range(m if closed else m - 1):
            for k in range(seg):
                j = (k + 1) % seg
                q = (i + 1) % m
                f = bm.faces.new((rings[i][k], rings[i][j], rings[q][j], rings[q][k]))
                for l, u in zip(f.loops, ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))):
                    l[aux].uv = (u[0] / seg, s[u[1]])
        if cap and not closed:
            bm.faces.new(rings[0])
            bm.faces.new(rings[-1])
        return self.add(bm, mat, bone, sharp=60)

    def hose(self, pts, r, mat='hose', bone='weapon', end='brass', seg=10, n=6):
        """Hose with crimped ferrules at both ends."""
        self.tube(pts, r, mat, bone, seg, n)
        p = spline(pts, n)
        for a, b in ((p[0], p[1]), (p[-1], p[-2])):
            d = (b - a).normalized()
            self.lathe([(r * .9, -.001), (r * 1.38, 0), (r * 1.38, r * .9), (r * 1.2, r * 1.0), (r * 1.2, r * 1.5),
                        (r * 1.38, r * 1.6), (r * 1.38, r * 2.4), (r * 1.05, r * 2.6)], a, d, end, bone, 12)

    def bolt(self, p, d, r=.0035, mat='steel', bone='weapon', kind='hex', h=None):
        h = h or r * .75
        p = V(p) - V(d).normalized() * .0004
        if kind == 'hex':
            self.lathe([(r * 1.35, 0), (r * 1.35, h * .22)], p, d, mat, bone, 8)
            return self.lathe([(r * 1.02, h * .2), (r * 1.02, h * .82), (r * .82, h)], p, d, mat, bone, 6)
        if kind == 'cap':  # socket head
            return self.lathe([(r, 0), (r, h * .8), (r * .85, h), (r * .5, h), (0, h * .4)],
                              p, d, mat, bone, 7, cap=False)
        if kind == 'rivet' and self.detail < 1:
            return self.lathe([(r, 0), (r * .74, h * .75), (0, h)], p, d, mat, bone, 6, cap=False, sharp=80)
        if kind == 'rivet':
            return self.lathe([(r, 0), (r * .92, h * .45), (r * .6, h * .85), (0, h)], p, d, mat, bone, 8, cap=False,
                              sharp=70)
        # slotted screw: two half discs with a gap
        self.lathe([(r, 0), (r, h * .45)], p, d, 'dark', bone, 12)
        b = basis(d, V(d).orthogonal())
        for sgn in (1, -1):
            pts = [(r * math.cos(a), sgn * (r * .14 + (r * .86) * math.sin(a)))
                   for a in [math.pi * i / 6 for i in range(7)]]
            bm = bmesh.new()
            lo = [bm.verts.new((x, y, h * .3)) for x, y in pts]
            hi = [bm.verts.new((x * .94, y * .96, h)) for x, y in pts]
            for i in range(7):
                bm.faces.new((lo[i], lo[(i + 1) % 7], hi[(i + 1) % 7], hi[i]))
            bm.faces.new(hi)
            bm.transform(Matrix.Translation(p) @ b)
            self.add(bm, mat, bone)

    def text(self, s, size, m, mat='stencil', bone='weapon', depth=.0003, align='CENTER'):
        cu = bpy.data.curves.new('t', 'FONT')
        cu.body, cu.size, cu.extrude, cu.resolution_u = s, size, depth, 1
        cu.align_x, cu.align_y = align, 'CENTER'
        cu.space_character = 1.1
        cu.offset = size * .018
        ob = bpy.data.objects.new('t', cu)
        bpy.context.scene.collection.objects.link(ob)
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        bpy.data.objects.remove(ob)
        bm = bmesh.new()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.normal.z < -.5], context='FACES')
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-6)
        bm.transform(m)
        return self.add(bm, mat, bone, flat=True)

    # -- finish -----------------------------------------------------------
    def tris(self):
        t = 0
        for o in self.parts:
            o.data.calc_loop_triangles()
            t += len(o.data.loop_triangles)
        return t

    def report(self):
        d = {}
        for o in self.parts:
            o.data.calc_loop_triangles()
            k = o['mat'] + '/' + o['bone']
            d[k] = d.get(k, 0) + len(o.data.loop_triangles)
        return dict(sorted(d.items(), key=lambda a: -a[1]))


def finish_normals(ob, angle=38):
    """Sharp edges by angle, then face-weighted normals so bevels shade as one surface."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    lim = math.radians(angle)
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) < lim
    bm.to_mesh(me)
    bm.free()
