"""Mesh building for the kit: chunky bevelled parts, real-world UVs, wear masks, simple collision.

Blender axes while building: X right, Y forward (Godot -Z), Z up, metres.
Vertex colour (COLOR_0, linear): R edge wear, G grime and occlusion, B wetness, A 1.
"""
import contextlib
import math
import random
import sys
import zlib
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
TEXTURES = ROOT / "game/world/textures"
UV_SCALE = 0.5  # 1 UV unit = 2 m

# name: (sRGB colour, metallic, roughness, extra)
MATERIALS = {
    "mat_concrete": ((134, 131, 123), 0, .85, {}),
    "mat_steel_painted_teal": ((80, 119, 120), 0, .45, {}),
    "mat_steel_painted_cream": ((198, 188, 158), 0, .45, {}),
    "mat_steel_painted_red": ((146, 40, 30), 0, .45, {}),
    "mat_steel_painted_grey": ((96, 104, 104), 0, .5, {}),
    "mat_steel_bare": ((126, 124, 119), .6, .45, {}),
    "mat_steel_tread": ((98, 98, 95), .55, .45, {}),
    "mat_rust": ((96, 52, 30), .15, .85, {}),
    "mat_hazard": ((150, 110, 30), 0, .5, {}),
    "mat_brass": ((176, 134, 66), .95, .4, {}),
    "mat_grating": ((100, 101, 98), .55, .55, {}),
    "mat_rubber": ((38, 37, 37), 0, .8, {}),
    "mat_timber": ((104, 90, 74), 0, .9, {}),
    "mat_rock": ((92, 88, 82), 0, .85, {}),
    "mat_fabric": ((108, 106, 86), 0, .95, {}),
    "mat_bone": ((206, 198, 178), 0, .55, {}),
    "mat_growth": ((104, 46, 24), 0, .35, {}),
    "mat_amber": ((214, 108, 22), 0, .2, {"emit": (214, 90, 14), "strength": .35}),
    "mat_sign": ((222, 216, 200), 0, .5, {}),
    "mat_tile": ((200, 200, 189), 0, .25, {}),
    "mat_home": ((150, 132, 104), 0, .8, {}),
    "mat_flesh_healthy": ((196, 138, 128), 0, .35, {}),
    "mat_flesh_infected": ((58, 30, 50), 0, .4, {}),
    "mat_membrane": ((202, 140, 132), 0, .25, {"alpha": .72, "two": True}),
    "mat_cartilage": ((206, 206, 200), 0, .35, {}),
    "mat_thread_glow": ((150, 226, 232), 0, .4, {"emit": (90, 210, 226), "strength": 2.5}),
    "mat_papers": ((216, 204, 176), 0, .85, {}),
    "mat_crystal": ((166, 190, 214), 0, .15, {}),
    "mat_glass": ((168, 184, 180), 0, .08, {"alpha": .16}),
    "mat_emissive_warm": ((255, 226, 176), 0, .4, {"emit": (255, 206, 138), "strength": 6}),
    "mat_emissive_cold": ((214, 238, 255), 0, .4, {"emit": (190, 226, 255), "strength": 6}),
    "mat_emissive_red": ((255, 90, 60), 0, .4, {"emit": (255, 40, 18), "strength": 5}),
    "mat_emissive_green": ((120, 255, 160), 0, .4, {"emit": (70, 255, 130), "strength": 3}),
}


# mat_home is an atlas of 6 x 4 cells of cloth, enamel, leaves and clay: write the material as "mat_home:plaid".
HOME = ("plaid knit_cream knit_rust wax cord canvas  leaf leaf_pale clay enamel_blue enamel_cream skin  "
        "hair board paper rope leather stripe  linen felt soil oak enamel_red wool_blue").split()
CELL = .5  # metres that one cell covers at full size
FLESH = {"mat_flesh_healthy", "mat_flesh_infected", "mat_membrane", "mat_cartilage"}  # B is translucency on these


def fit_cell(uvs, cell):
    """Fit one primitive's box-projected UVs into its atlas cell, shrinking them only if they are too big."""
    cell, _, fine = cell.partition("*")  # "knit_cream*3" = three times finer
    i = HOME.index(cell)
    us, vs = [u for f in uvs for u, _ in f], [v for f in uvs for _, v in f]
    w, h = max(max(us) - min(us), 1e-6), max(max(vs) - min(vs), 1e-6)
    k = min(float(fine or 1) / (CELL * UV_SCALE), .96 / w, .96 / h)
    cu, cv = (max(us) + min(us)) / 2, (max(vs) + min(vs)) / 2
    return [[((i % 6 + .5 + (u - cu) * k) / 6, 1 - (i // 6 + .5 - (v - cv) * k) / 4) for u, v in f] for f in uvs]


def linear(c):
    return tuple((v / 255 / 12.92) if v / 255 <= .04045 else ((v / 255 + .055) / 1.055) ** 2.4 for v in c)


def material(name, image=None, emissive=None):
    """Shared named material, or (with image) one that carries its own drawn texture."""
    m = bpy.data.materials.get(name)
    if m:
        return m
    if name.startswith("own_") and not image:
        lit = name in ("own_screen",)
        image = Path(__file__).parent / "art" / f"{'dials' if lit else name[4:]}.jpg"
        emissive = 1.6 if lit else None
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    s = m.node_tree.nodes["Principled BSDF"]
    if image:
        t = m.node_tree.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(str(image), check_existing=True)
        m.node_tree.links.new(t.outputs["Color"], s.inputs["Base Color"])
        s.inputs["Roughness"].default_value = .55
        if emissive:
            m.node_tree.links.new(t.outputs["Color"], s.inputs["Emission Color"])
            s.inputs["Emission Strength"].default_value = emissive
        if t.image.depth == 32:
            m.node_tree.links.new(t.outputs["Alpha"], s.inputs["Alpha"])
        m["own"] = 1
        return m
    col, metal, rough, extra = MATERIALS[name]
    s.inputs["Base Color"].default_value = (*linear(col), 1)
    s.inputs["Metallic"].default_value = metal
    s.inputs["Roughness"].default_value = rough
    if "emit" in extra:
        s.inputs["Emission Color"].default_value = (*linear(extra["emit"]), 1)
        s.inputs["Emission Strength"].default_value = extra["strength"]
    if "alpha" in extra:
        s.inputs["Alpha"].default_value = extra["alpha"]
        m.surface_render_method = "BLENDED"
    m.use_backface_culling = not extra.get("two")
    return m


def V(*a):
    return Vector(a)


def rot(rx=0, ry=0, rz=0):
    return Euler((math.radians(rx), math.radians(ry), math.radians(rz))).to_matrix()


def frame(axis):
    """Rotation taking +Z to axis."""
    return Vector(axis).normalized().to_track_quat("Z", "Y").to_matrix()


def fillet(points, r, n=4):
    """Round the corners of a polyline."""
    pts = [Vector(p) for p in points]
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, w = (a - b), (c - b)
        half = u.angle(w) / 2
        if r <= 0 or half > math.radians(89):
            out.append(b)
            continue
        d = min(r / math.tan(half), u.length * .49, w.length * .49)
        rr = d * math.tan(half)
        u.normalize(), w.normalize()
        centre = b + (u + w).normalized() * rr / math.sin(half)
        p0, p1 = b + u * d - centre, b + w * d - centre
        for i in range(n + 1):
            t = i / n
            ang = p0.angle(p1)
            v = (p0 * math.sin((1 - t) * ang) + p1 * math.sin(t * ang)) / math.sin(ang)
            out.append(centre + v)
    out.append(pts[-1])
    return out


class Part:
    """One node: a mesh of many primitives, an optional pivot and optional collision."""

    def __init__(self, name, pivot=(0, 0, 0), parent=None):
        self.name, self.pivot, self.parent = name, Vector(pivot), parent
        self.verts, self.faces, self.mats, self.uvs, self.wear, self.sharp = [], [], [], [], [], []
        self.cols = []
        self.xf = Matrix.Identity(4)  # applied to everything added
        self.rng = random.Random(zlib.crc32(name.encode()))
        self.wet = []  # (function of position) -> 0..1
        self.max_angle = 58
        self.softs = []  # vertex ranges that stay smooth over folds, see soft()
        self.no_ao = False
        self.shapes = {}  # name -> function(vertex) for blend shapes
        self.thin = None  # function(position) -> 0..1, translucency where it cannot be measured (open sheets)

    @contextlib.contextmanager
    def soft(self):
        """with p.soft(): cloth and other soft things added here are smooth over their folds, sharp only at a hem."""
        k = len(self.verts)
        yield
        self.softs.append((k, len(self.verts)))

    # -- placement -----------------------------------------------------------------------------
    def at(self, pos=(0, 0, 0), r=None):
        """with p.at((x,y,z), rot(..)): nested local transform."""
        return _At(self, Matrix.Translation(Vector(pos)) @ (r.to_4x4() if r else Matrix.Identity(4)))

    def _add(self, bm, mat, bevelled=(), uv="box", local=None, wear=None, uvoff=None, grain=None):
        """Take ownership of bm. Box-project UVs in primitive space, then transform and append."""
        bm.normal_update()
        bev = set(bevelled)
        base = len(self.verts)
        m = self.xf @ (local or Matrix.Identity(4))
        flip = m.determinant() < 0
        bm.verts.index_update()
        layer = bm.loops.layers.uv.get("UVMap")
        mat, _, cell = mat.partition(":")
        first = len(self.uvs)
        for v in bm.verts:
            self.verts.append(m @ v.co)
        ox, oy = uvoff or (0, 0)
        for f in bm.faces:
            loops = list(f.loops)
            if flip:
                loops.reverse()
            self.faces.append([base + l.vert.index for l in loops])
            self.mats.append(mat)
            if uv == "keep":
                self.uvs.append([tuple(l[layer].uv) for l in loops])
            else:
                n = f.normal
                ax = max(range(3), key=lambda i: abs(n[i]))
                uvs = []
                for l in loops:
                    c = l.vert.co
                    if ax == 2:
                        p = (c.x, c.y)
                    elif ax == 1:
                        p = (-c.x if n.y > 0 else c.x, c.z)
                    else:
                        p = (c.y if n.x > 0 else -c.y, c.z)
                    # grain: axis (0..2) that must run along V
                    if grain is not None and grain != ax:
                        along = c[grain]
                        across = c[3 - grain - ax]
                        p = (across, along)
                    uvs.append(((p[0]) * UV_SCALE + ox, (p[1]) * UV_SCALE + oy))
                self.uvs.append(uvs)
            w = wear if wear is not None else (1.0 if f in bev else 0.0)
            self.wear.append([w] * len(loops))
        if cell:
            self.uvs[first:] = fit_cell(self.uvs[first:], cell)
        bm.free()

    def _bevel(self, bm, w, seg=1, edges=None, angle=30):
        if w <= 0:
            return []
        if edges is None:
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(angle)]
        if not edges:
            return []
        r = bmesh.ops.bevel(bm, geom=edges, offset=w, segments=seg, profile=.5, affect="EDGES", clamp_overlap=True)
        return [f for f in r["faces"] if f.is_valid]

    @staticmethod
    def _slice(bm, tess):
        """Cut long flat faces so that vertex colours have something to hold on to."""
        for ax in range(3):
            c = [v.co[ax] for v in bm.verts]
            lo, hi = min(c), max(c)
            t = tess[ax] if isinstance(tess, (tuple, list)) else tess
            if not t or hi - lo < t * 1.5:
                continue
            n = Vector([1 if i == ax else 0 for i in range(3)])
            k = round((hi - lo) / t)
            for i in range(1, k):
                bmesh.ops.bisect_plane(bm, geom=[*bm.verts, *bm.edges, *bm.faces], plane_co=n * (lo + (hi - lo) * i / k), plane_no=n)

    # -- primitives ----------------------------------------------------------------------------
    def box(self, c, s, mat, bevel=.012, r=None, skip="", tess=None, seg=1, taper=None, grain=None, uvoff=None, jitter=0):
        """Bevelled box. skip: faces to leave out, any of 'x X y Y z Z' (capital = positive side)."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            if taper and v.co.z > 0:
                v.co.x *= taper[0]
                v.co.y *= taper[1]
            v.co = Vector((v.co.x * s[0], v.co.y * s[1], v.co.z * s[2]))
            if jitter:
                v.co += Vector([self.rng.uniform(-jitter, jitter) for _ in range(3)])
        if skip:
            bm.normal_update()
            sides = {"x": (-1, 0, 0), "X": (1, 0, 0), "y": (0, -1, 0), "Y": (0, 1, 0), "z": (0, 0, -1), "Z": (0, 0, 1)}
            kill = [f for f in bm.faces if any(f.normal.dot(Vector(sides[k])) > .9 for k in skip)]
            bmesh.ops.delete(bm, geom=kill, context="FACES")
        lay = bm.faces.layers.int.new("b")
        bev = self._bevel(bm, min(bevel, min(s) * .45), seg)
        if tess:
            for f in bev:
                f[lay] = 1
            self._slice(bm, tess)
            bev = [f for f in bm.faces if f[lay]]
        local = Matrix.Translation(Vector(c)) @ (r.to_4x4() if r else Matrix.Identity(4))
        if r is None:  # keep UVs continuous between neighbouring parts
            for v in bm.verts:
                v.co += Vector(c)
            local = None
        self._add(bm, mat, bev, local=local, grain=grain, uvoff=uvoff)
        return self

    def span(self, lo, hi, mat, **k):
        """Box from corner to corner."""
        lo, hi = Vector(lo), Vector(hi)
        return self.box((lo + hi) / 2, hi - lo, mat, **k)

    def cyl(self, c, r, h, mat, axis=(0, 0, 1), seg=12, bevel=.01, r2=None, caps="both", bseg=1, wear=None, squash=None):
        """Cylinder or cone centred on c. caps: both, top, bottom, none."""
        ring = []
        r2 = r if r2 is None else r2
        b = min(bevel, h * .45, r * .9, max(r2, .001) * .9) if caps != "none" else 0
        lower = b if caps in ("both", "bottom") else 0
        upper = b if caps in ("both", "top") else 0
        prof = []
        if lower:
            prof += [(r - lower, -h / 2), (r, -h / 2 + lower)]
        else:
            prof += [(r, -h / 2)]
        if upper:
            prof += [(r2, h / 2 - upper), (r2 - upper, h / 2)]
        else:
            prof += [(r2, h / 2)]
        self.lathe(prof, mat, c, axis, seg, cap0=caps in ("both", "bottom"), cap1=caps in ("both", "top"),
                   worn=([0] if lower else []) + ([len(prof) - 2] if upper else []), wear=wear, squash=squash)
        return self

    def lathe(self, prof, mat, c=(0, 0, 0), axis=(0, 0, 1), seg=16, cap0=False, cap1=False, worn=(), wear=None, squash=None, arc=360, spin=0):
        """Revolve (radius, height) points. worn: indexes of profile segments with edge wear."""
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        n = seg if arc == 360 else seg + 1
        rings = []
        for r, z in prof:
            if r < 1e-5:
                rings.append([bm.verts.new((0, 0, z))])
            else:
                a0 = math.radians(spin)
                rings.append([bm.verts.new((math.cos(a0 + math.radians(arc) * i / seg) * r * (squash or 1),
                                            math.sin(a0 + math.radians(arc) * i / seg) * r, z)) for i in range(n)])
        rmax = max(p[0] for p in prof)
        turn = max(1, round(2 * math.pi * rmax * UV_SCALE * 4)) / 4 if arc == 360 else math.radians(arc) * rmax * UV_SCALE
        s = 0
        bev = []
        worn = {w % (len(prof) - 1) for w in worn}
        for k in range(len(prof) - 1):
            a, b = rings[k], rings[k + 1]
            s2 = s + math.dist(prof[k], prof[k + 1]) * UV_SCALE
            for i in range(seg):
                j = (i + 1) % n
                u0, u1 = turn * i / seg, turn * (i + 1) / seg
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    vs, us = (a[0], b[j], b[i]), ((u0, s), (u1, s2), (u0, s2))
                elif len(b) == 1:
                    vs, us = (a[i], a[j], b[0]), ((u0, s), (u1, s), (u0, s2))
                else:
                    vs, us = (a[i], a[j], b[j], b[i]), ((u0, s), (u1, s), (u1, s2), (u0, s2))
                f = bm.faces.new(vs)
                for l, uv in zip(f.loops, us):
                    l[uvl].uv = uv
                if k in worn:
                    bev.append(f)
            s = s2
        for ok, ring, back in ((cap0, rings[0], True), (cap1, rings[-1], False)):
            if ok and len(ring) > 2:
                f = bm.faces.new(ring[::-1] if back else ring)
                for l in f.loops:
                    l[uvl].uv = (l.vert.co.x * UV_SCALE, l.vert.co.y * UV_SCALE)
        self._add(bm, mat, bev, uv="keep", local=Matrix.Translation(Vector(c)) @ frame(axis).to_4x4(), wear=wear)
        return self

    def tube(self, points, r, mat, seg=8, caps=True, wear=.15, closed=False, radii=None, squash=1):
        """Sweep a round section along a polyline (use fillet() for bends)."""
        pts = [Vector(p) for p in points]
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        n = len(pts)
        tang = []
        for i in range(n):
            a = pts[i - 1] if (i or closed) else pts[i]
            b = pts[(i + 1) % n] if (i < n - 1 or closed) else pts[i]
            t = (pts[i] - a).normalized() + (b - pts[i]).normalized() if (a != pts[i] and b != pts[i]) else (b - a)
            tang.append(t.normalized())
        ref = Vector((0, 0, 1)) if abs(tang[0].z) < .9 else Vector((1, 0, 0))
        nrm = (ref - tang[0] * ref.dot(tang[0])).normalized()
        rings, dist = [], [0]
        for i in range(n):
            if i:
                nrm = tang[i - 1].rotation_difference(tang[i]) @ nrm
                dist.append(dist[-1] + (pts[i] - pts[i - 1]).length)
            bi = tang[i].cross(nrm)
            # keep the section round through mitred corners
            stretch = 1.0
            if 0 < i < n - 1:
                stretch = 1 / max(.5, math.cos((pts[i] - pts[i - 1]).angle(pts[i + 1] - pts[i], 0) / 2))
            rr = r * (radii[i] if radii else 1)
            ring = []
            for k in range(seg):
                a = 2 * math.pi * k / seg
                d = nrm * math.cos(a) * squash + bi * math.sin(a)
                if stretch > 1.001:
                    side = (pts[i + 1] - pts[i]).normalized() - (pts[i] - pts[i - 1]).normalized()
                    side.normalize()
                    d = d + side * d.dot(side) * (stretch - 1)
                ring.append(bm.verts.new(pts[i] + d * rr))
            rings.append(ring)
        turn = max(1, round(2 * math.pi * r * UV_SCALE * 4)) / 4
        for i in range(n if closed else n - 1):
            a, b = rings[i], rings[(i + 1) % n]
            s0 = dist[i] * UV_SCALE
            s1 = (dist[i + 1] if i + 1 < n else dist[i] + (pts[0] - pts[i]).length) * UV_SCALE
            for k in range(seg):
                j = (k + 1) % seg
                f = bm.faces.new((a[k], a[j], b[j], b[k]))
                for l, uv in zip(f.loops, ((turn * k / seg, s0), (turn * (k + 1) / seg, s0), (turn * (k + 1) / seg, s1), (turn * k / seg, s1))):
                    l[uvl].uv = uv
        if caps and not closed:
            for ring, back in ((rings[0], True), (rings[-1], False)):
                f = bm.faces.new(ring[::-1] if back else ring)
                for l in f.loops:
                    l[uvl].uv = (l.vert.co.x * UV_SCALE, l.vert.co.y * UV_SCALE)
        self._add(bm, mat, uv="keep", wear=wear)
        return self

    def prism(self, poly, h, mat, bevel=.012, plane="xy", c=(0, 0, 0), tess=None, skip="", r=None, seg=1, bevel_angle=30, grain=None, both=True):
        """Extrude a 2D polygon. plane xy: up Z. xz: along Y. yz: along X. Centred on the extrusion axis."""
        bm = bmesh.new()
        area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(poly, poly[1:] + poly[:1]))
        if area < 0:
            poly = poly[::-1]
        lo = [bm.verts.new((x, y, -h / 2)) for x, y in poly]
        hi = [bm.verts.new((x, y, h / 2)) for x, y in poly]
        n = len(poly)
        if "z" not in skip:
            bm.faces.new(lo[::-1])
        if "Z" not in skip:
            bm.faces.new(hi)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((lo[i], lo[j], hi[j], hi[i]))
        edges = None
        lay = bm.faces.layers.int.new("b")
        if not both:
            bm.normal_update()
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(bevel_angle)
                     and all(v.co.z > 0 for v in e.verts)]
        bev = self._bevel(bm, bevel, seg, edges, bevel_angle)
        if tess:
            for f in bev:
                f[lay] = 1
            big = [f for f in bm.faces if len(f.verts) > 4]
            bmesh.ops.triangulate(bm, faces=big)
            self._slice(bm, tess)
            bev = [f for f in bm.faces if f[lay]]
        m = {"xy": Matrix.Identity(3), "xz": Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))), "yz": Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0)))}[plane]
        if r is None:
            for v in bm.verts:
                v.co = m @ v.co + Vector(c)
            self._add(bm, mat, bev, grain=grain)
        else:
            for v in bm.verts:
                v.co = m @ v.co
            self._add(bm, mat, bev, local=Matrix.Translation(Vector(c)) @ r.to_4x4(), grain=grain)
        return self

    def rivet(self, p, n=(0, 0, 1), r=.016, h=None, mat="mat_steel_bare", seg=5, washer=False):
        h = h or r * .7
        if washer:
            self.lathe([(r * 1.7, 0), (r * 1.6, r * .25), (r * .9, r * .25)], mat, p, n, seg, wear=.6)
        self.lathe([(r, 0), (r * .55, h)], mat, p, n, seg, cap1=True, wear=.55)
        return self

    def rivets(self, a, b, count, n, r=.016, mat="mat_steel_bare", seg=5, washer=False):
        a, b = Vector(a), Vector(b)
        for i in range(count):
            self.rivet(a.lerp(b, i / (count - 1) if count > 1 else .5), n, r, mat=mat, seg=seg, washer=washer)
        return self

    def bolt(self, p, n=(0, 0, 1), r=.03, h=.025, mat="mat_steel_bare"):
        self.lathe([(r, 0), (r, h * .75), (r * .75, h)], mat, p, n, 6, cap1=True, wear=.5)
        return self

    def quad(self, c, w, h, mat, n=(0, -1, 0), up=(0, 0, 1), uv=(0, 0, 1, 1)):
        """Flat card facing n; uv = (u0, v0, u1, v1) with v up."""
        n, up = Vector(n).normalized(), Vector(up)
        right = up.cross(n).normalized()
        up = n.cross(right)
        c = Vector(c)
        bm = bmesh.new()
        uvl = bm.loops.layers.uv.new("UVMap")
        f = bm.faces.new([bm.verts.new(c + right * w * a + up * h * b) for a, b in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5))])
        for l, t in zip(f.loops, ((uv[0], uv[1]), (uv[2], uv[1]), (uv[2], uv[3]), (uv[0], uv[3]))):
            l[uvl].uv = t
        self._add(bm, mat, uv="keep", wear=0)
        return self

    def corrugated(self, x0, x1, z0, z1, y, mat, pitch=.25, depth=.035, tess_z=None):
        """Ribbed sheet facing -Y between x0..x1, trough at y, ridges at y - depth."""
        n = max(1, round((x1 - x0) / pitch))
        p = (x1 - x0) / n
        prof = [(x0, y)]
        for i in range(n):
            s = x0 + i * p
            prof += [(s + p * .2, y), (s + p * .3, y - depth), (s + p * .7, y - depth), (s + p * .8, y)]
        prof.append((x1, y))
        zs = [z0 + (z1 - z0) * i / (tess_z or 1) for i in range((tess_z or 1) + 1)]
        bm = bmesh.new()
        rows = [[bm.verts.new((a, b, z)) for a, b in prof] for z in zs]
        ridge = []
        for lo, hi in zip(rows, rows[1:]):
            for i in range(len(prof) - 1):
                bm.faces.new((lo[i], lo[i + 1], hi[i + 1], hi[i]))
                ridge.append([.3 if abs(prof[j][1] - y) > 1e-4 else 0 for j in (i, i + 1, i + 1, i)])
        self._add(bm, mat)
        self.wear[-len(ridge):] = ridge  # paint wears on the ridges
        return self

    def blob(self, c, r, mat, sub=2, noise_amp=0, noise_scale=2, squash=(1, 1, 1), seed=0, wear=.0, smooth=True, r_=None, flatten=None):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1)
        uvl = bm.loops.layers.uv.new("UVMap")
        for v in bm.verts:
            d = 1 + noise_amp * noise.noise(v.co * noise_scale + Vector((seed * 7.1, seed * 3.3, seed)))
            v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) * r * d
            if flatten is not None and v.co.z < flatten:
                v.co.z = flatten
        self._add(bm, mat, wear=wear, local=Matrix.Translation(Vector(c)) @ (r_.to_4x4() if r_ else Matrix.Identity(4)),
                  uvoff=(self.rng.random(), self.rng.random()))
        return self

    def rock(self, c, s, mat="mat_concrete", seed=0, cuts=10, bevel=0, r=None):
        """Angular chunk: the hull of random points."""
        g = random.Random(seed)
        bm = bmesh.new()
        for _ in range(cuts):
            v = Vector((g.gauss(0, 1), g.gauss(0, 1), g.gauss(0, 1))).normalized() * g.uniform(.8, 1)
            bm.verts.new((v.x * s[0] / 2, v.y * s[1] / 2, v.z * s[2] / 2))
        h = bmesh.ops.convex_hull(bm, input=bm.verts)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        bev = self._bevel(bm, bevel, 1, angle=10) if bevel else []
        self._add(bm, mat, bev, local=Matrix.Translation(Vector(c)) @ (r or rot(g.uniform(0, 360), g.uniform(0, 360), 0)).to_4x4(),
                  uvoff=(g.random(), g.random()))
        return self

    def mesh(self, verts, faces, mat, uvs=None, wear=0):
        """Free mesh. uvs: one pair per vertex, or one list of pairs per face."""
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in verts]
        uvl = bm.loops.layers.uv.new("UVMap") if uvs else None
        each = bool(uvs) and not isinstance(uvs[0][0], (int, float))
        for k, f in enumerate(faces):
            try:
                face = bm.faces.new([vs[i] for i in f])
            except ValueError:  # the other side of a two-sided sheet
                face = bm.faces.new([bm.verts.new(verts[i]) for i in f])
            if uvs:
                for j, (l, i) in enumerate(zip(face.loops, f)):
                    l[uvl].uv = uvs[k][j] if each else uvs[i]
        self._add(bm, mat, uv="keep" if uvs else "box", wear=wear)
        return self

    # -- collision -----------------------------------------------------------------------------
    def col(self, lo, hi):
        """Box collider from corner to corner."""
        a, b = Vector(lo), Vector(hi)
        return self.hull([(x, y, z) for x in (a.x, b.x) for y in (a.y, b.y) for z in (a.z, b.z)])

    def hull(self, pts):
        self.cols.append([self.xf @ Vector(p) for p in pts])
        return self

    # -- whole-part changes ---------------------------------------------------------------------
    def cut(self, axis, at):
        """Insert an edge loop across everything (before deform)."""
        nv, nf, nm, nu, nw = self.verts, [], [], [], []
        for f, m, u, w in zip(self.faces, self.mats, self.uvs, self.wear):
            d = [self.verts[i][axis] - at for i in f]
            if min(d) > -1e-5 or max(d) < 1e-5:
                nf.append(f), nm.append(m), nu.append(u), nw.append(w)
                continue
            sides = ([], [])
            for k in range(len(f)):
                j = (k + 1) % len(f)
                item = (f[k], u[k], w[k])
                if d[k] <= 1e-5:
                    sides[0].append(item)
                if d[k] >= -1e-5:
                    sides[1].append(item)
                if d[k] * d[j] < 0 and abs(d[k]) > 1e-5 and abs(d[j]) > 1e-5:
                    t = d[k] / (d[k] - d[j])
                    nv.append(self.verts[f[k]].lerp(self.verts[f[j]], t))
                    new = (len(nv) - 1, tuple(a + (b - a) * t for a, b in zip(u[k], u[j])), w[k] + (w[j] - w[k]) * t)
                    sides[0].append(new), sides[1].append(new)
            for s in sides:
                if len(s) > 2:
                    nf.append([a[0] for a in s]), nm.append(m), nu.append([a[1] for a in s]), nw.append([a[2] for a in s])
        self.faces, self.mats, self.uvs, self.wear = nf, nm, nu, nw
        return self

    def deform(self, fn, cols=True):
        self.verts = [Vector(fn(v)) for v in self.verts]
        if cols:
            self.cols = [[Vector(fn(v)) for v in c] for c in self.cols]
        return self


class _At:
    def __init__(self, p, m):
        self.p, self.m = p, m

    def __enter__(self):
        self.old = self.p.xf
        self.p.xf = self.old @ self.m
        return self.p

    def __exit__(self, *a):
        self.p.xf = self.old


# -- finishing -------------------------------------------------------------------------------------

def hemisphere(n):
    out = []
    for i in range(n):
        z = 1 - (i + .5) / n
        r, a = math.sqrt(1 - z * z), i * 2.399963
        out.append(Vector((math.cos(a) * r, math.sin(a) * r, z * .9 + .1)).normalized())
    return out


RAYS = hemisphere(28)


def occluder(parts, extra):
    vs, fs = [], []
    for p in parts:
        if p.no_ao:
            continue
        skip = {"mat_glass", "mat_emissive_warm", "mat_emissive_cold", "mat_emissive_red", "mat_emissive_green"}
        b = len(vs)
        vs += p.verts
        fs += [[b + i for i in f] for f, m in zip(p.faces, p.mats) if m not in skip]
    for lo, hi in extra:
        b = len(vs)
        vs += [Vector((x, y, z)) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
        fs += [[b + i for i in f] for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3))]
    return BVHTree.FromPolygons(vs, fs) if fs else None


def to_object(part, tree, ao_dist, collection):
    me = bpy.data.meshes.new(part.name)
    pv = part.pivot
    me.from_pydata([v - pv for v in part.verts], [], part.faces)
    names = sorted(set(part.mats))
    for n in names:
        me.materials.append(material(n))
    slot = {n: i for i, n in enumerate(names)}
    me.polygons.foreach_set("material_index", [slot[m] for m in part.mats])
    uvl = me.uv_layers.new(name="UVMap")
    uvl.data.foreach_set("uv", [c for f in part.uvs for uv in f for c in uv])
    me.update()
    # Weld nothing: parts are separate shells. Smooth across bevels, sharp at real corners.
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    hem = []
    if part.softs:
        me.set_sharp_from_angle(angle=math.radians(110))
        hem = [e.use_edge_sharp for e in me.edges]
    me.set_sharp_from_angle(angle=math.radians(part.max_angle))
    for e, h in zip(me.edges, hem):
        if any(a <= e.vertices[0] < b for a, b in part.softs):
            e.use_edge_sharp = h
    ob = bpy.data.objects.new(part.name, me)
    collection.objects.link(ob)
    ob.location = pv - (part.parent.pivot if part.parent else Vector())
    if any(len(f) > 4 for f in part.faces):
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], quad_method="BEAUTY", ngon_method="BEAUTY")
        part.wear = None if part.wear is None else part.wear
        lay = bm.loops.layers.uv.active
        bm.to_mesh(me)
        bm.free()
    if part.shapes:  # blend shapes and modifiers do not mix
        ob.shape_key_add(name="Basis")
        for name, fn in part.shapes.items():
            key = ob.shape_key_add(name=name, from_mix=False)
            for i, v in enumerate(part.verts):
                key.data[i].co = Vector(fn(v)) - pv
        return ob
    mod = ob.modifiers.new("wn", "WEIGHTED_NORMAL")
    mod.keep_sharp, mod.weight, mod.mode = True, 60, "FACE_AREA_WITH_ANGLE"
    return ob


def paint(part, ob, tree, ao_dist, wetness):
    """COLOR_0. Wear per face corner, occlusion per vertex and face normal, wetness by position."""
    me = ob.data
    col = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    w = me.attributes["wear"]
    pv = part.pivot
    cache = {}
    data = np.ones(len(me.loops) * 4, np.float32)
    own = [m.name.startswith("own_") for m in me.materials]
    flesh = [m.name in FLESH for m in me.materials]
    for poly in me.polygons:
        if own[poly.material_index]:  # keeps its own texture: must stay white, viewers multiply by COLOR_0
            continue
        n = poly.normal.copy()
        key_n = (round(n.x, 1), round(n.y, 1), round(n.z, 1))
        for li in poly.loop_indices:
            vi = me.loops[li].vertex_index
            k = (vi, key_n)
            if k not in cache:
                p = me.vertices[vi].co + pv
                occ = 0.0
                if tree:
                    q = n.to_track_quat("Z", "Y")
                    # step off the vertex toward the middle of the face, so that seams do not self-shadow
                    o = p.lerp(poly.center + pv, .16) + n * .004
                    for r in RAYS:
                        hit = tree.ray_cast(o, q @ r, ao_dist)
                        if hit[0] is not None:
                            occ += (1 - hit[3] / ao_dist) ** 1.0
                    occ = min(1, max(0, occ / len(RAYS) * 1.35 - .05))
                floor = max(0, 1 - max(p.z, 0) / .5) * .22 if n.z < .5 else 0
                blot = .5 + .5 * noise.noise(Vector((math.sin(p.x * math.pi / 2) * 2, math.sin(p.y * math.pi / 2) * 2, p.z * 1.3)))
                g = min(1, occ + floor * blot + .10 * blot)
                if flesh[poly.material_index]:  # light passes where the piece is thin
                    wet = part.thin(p) if part.thin else 0
                    if tree and not part.thin:
                        hit = tree.ray_cast(p.lerp(poly.center + pv, .16) - n * .004, -n, .5)
                        wet = 1 - hit[3] / .5 if hit[0] is not None else 0
                else:
                    wet = max([fn(p, n) for fn in part.wet + wetness] + [0])
                cache[k] = (g, max(0, min(1, wet)))
            g, b = cache[k]
            data[li * 4] = w.data[li].value
            data[li * 4 + 1] = g
            data[li * 4 + 2] = b
    if part.softs:  # cloth: occlusion runs smoothly over the vertex, faces the other way (inside a hem) apart
        at = {}
        for poly in me.polygons:
            for li in poly.loop_indices:
                vi = me.loops[li].vertex_index
                if any(a <= vi < b for a, b in part.softs):
                    at.setdefault(tuple(round(c, 4) for c in me.vertices[vi].co), []).append((li, poly.normal.copy()))
        green = data[1::4].copy()
        for corners in at.values():
            for li, n in corners:
                near = [green[lj] for lj, m in corners if n.dot(m) > .1]
                data[li * 4 + 1] = sum(near) / len(near) if near else green[li]
    col.data.foreach_set("color", data)
    me.color_attributes.active_color = col
    me.color_attributes.render_color_index = 0
    me.attributes.remove(me.attributes["wear"])


def damp_floor(p, n):
    """Default damp: foot of walls and shallow patches on floors, periodic over the 4 m grid."""
    a, b = p.x * math.pi / 2, p.y * math.pi / 2
    s = .5 + .5 * math.sin(a + 1.3 * math.sin(b)) * math.cos(b * 2 + .7)
    if n.z > .7 and p.z < .1:
        return max(0, s * 1.5 - .6)
    return max(0, 1 - p.z / .55) * (.35 + .65 * s) if p.z >= 0 else .5


class Asset:
    def __init__(self, name, folder, use="", sockets="", ao=1.1, context=(), wet=(damp_floor,), origin="", yaw=30, budget=3000):
        self.name, self.folder, self.use, self.sockets = name, folder, use, sockets
        self.parts, self.ao, self.context, self.wet = [], ao, list(context), list(wet)
        self.origin, self.yaw, self.budget = origin, yaw, budget
        self.empties = []

    def part(self, name=None, pivot=(0, 0, 0), parent=None):
        p = Part(name or self.name, pivot, parent)
        self.parts.append(p)
        return p

    def marker(self, name, pos, r=None):
        """Empty node, for lights, muzzles, sockets."""
        self.empties.append((name, Vector(pos), r))

    def build(self, collection=None):
        """Create Blender objects. Returns (root objects, stats)."""
        collection = collection or bpy.context.scene.collection
        for p in self.parts:
            self._split(p)
        tree = occluder(self.parts, self.context) if self.ao else None
        obs, tris, mats = {}, 0, set()
        lo, hi = Vector([1e9] * 3), Vector([-1e9] * 3)
        for p in self.parts:
            for v in p.verts:
                for i in range(3):
                    lo[i], hi[i] = min(lo[i], v[i]), max(hi[i], v[i])
            if p.verts:
                ob = self._mesh(p, tree, collection)
                ob.data.calc_loop_triangles()
                tris += len(ob.data.loop_triangles)
                mats |= set(p.mats)
            else:
                ob = bpy.data.objects.new(p.name, None)
                collection.objects.link(ob)
                ob.location = p.pivot
            obs[p] = ob
            if p.parent:
                ob.parent = obs[p.parent]
            if p.cols:
                self._collision(p, ob, collection)
        for name, pos, r in self.empties:
            e = bpy.data.objects.new(name, None)
            collection.objects.link(e)
            e.location = pos
            if r:
                e.rotation_euler = r.to_euler()
        size = hi - lo
        return list(obs.values()), {"tris": tris, "mats": sorted(mats), "size": [round(size.x, 2), round(size.z, 2), round(size.y, 2)],
                                    "lo": list(lo), "hi": list(hi)}

    @staticmethod
    def _split(p):
        # Triangulate n-gons ourselves so that corner data survives.
        # Bent quads too: their centre lies off the surface, which would put the occlusion rays inside it.
        def bent(f):
            a, b, c, d = (p.verts[i] for i in f)
            n = (c - a).cross(d - b)
            return n.length > 1e-9 and abs((b - a).dot(n.normalized())) > .0015
        split = [len(f) > 4 or (len(f) == 4 and bent(f)) for f in p.faces]
        big = any(split)
        if big:
            from mathutils.geometry import tessellate_polygon
            faces, mats, uvs, wear = [], [], [], []
            for f, m, u, w, cut in zip(p.faces, p.mats, p.uvs, p.wear, split):
                if not cut:
                    faces.append(f), mats.append(m), uvs.append(u), wear.append(w)
                    continue
                nrm = Vector((0, 0, 0))
                co = [p.verts[i] for i in f]
                for a, b in zip(co, co[1:] + co[:1]):
                    nrm += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
                for t in tessellate_polygon([co]):
                    a, b, c = (co[i] for i in t)
                    if (b - a).cross(c - a).length < 1e-9:
                        continue
                    if (b - a).cross(c - a).dot(nrm) < 0:
                        t = t[::-1]
                    faces.append([f[i] for i in t]), mats.append(m), uvs.append([u[i] for i in t]), wear.append([w[i] for i in t])
            p.faces, p.mats, p.uvs, p.wear = faces, mats, uvs, wear

    def _mesh(self, p, tree, collection):
        me_wear = [w for f in p.wear for w in f]
        ob = to_object(p, tree, self.ao, collection)
        a = ob.data.attributes.new("wear", "FLOAT", "CORNER")
        a.data.foreach_set("value", me_wear)
        paint(p, ob, tree, self.ao, self.wet)
        return ob

    def _collision(self, p, ob, collection):
        bm = bmesh.new()
        for pts in p.cols:
            vs = [bm.verts.new(v - p.pivot) for v in pts]
            r = bmesh.ops.convex_hull(bm, input=vs)
            loose = [v for v in vs if v.is_valid and not v.link_faces]
            bmesh.ops.delete(bm, geom=loose, context="VERTS")
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        name = p.name + "_col-colonly"
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        c = bpy.data.objects.new(name, me)
        collection.objects.link(c)
        if p.name == self.name:
            c.location = p.pivot
        else:
            c.parent = ob


REGISTRY = {}


def asset(folder, **k):
    """Decorator: def fn(a) builds into Asset a. The function name is the file name."""
    def wrap(fn):
        def make():
            a = Asset(fn.__name__, folder, use=(fn.__doc__ or "").strip(), **k)
            fn(a)
            return a
        REGISTRY[fn.__name__] = make
        return fn
    return wrap


def variant(name, folder, use, fn, **k):
    def make():
        a = Asset(name, folder, use=use, **k)
        fn(a)
        return a
    REGISTRY[name] = make


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def export(a, path):
    clear()
    obs, stats = a.build()
    morph = any(p.shapes for p in a.parts)
    if morph:  # the exporter cannot apply modifiers and keep blend shapes, so apply them here
        dg = bpy.context.evaluated_depsgraph_get()
        for o in obs:
            if o.type == "MESH" and o.modifiers:
                me = bpy.data.meshes.new_from_object(o.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
                o.modifiers.clear()
                o.data = me
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_yup=True, export_apply=not morph, export_normals=True, export_tangents=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_active_vertex_color_when_no_material=True,
        export_materials="EXPORT", export_image_format="AUTO", export_animations=False, export_skins=False, export_morph=morph, export_morph_normal=True,
        export_cameras=False, export_lights=False, export_extras=False)
    return stats
