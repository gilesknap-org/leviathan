"""Tools for spinning, pressing and assembling the mascot. Work in Godot metres."""
from math import cos, sin, pi, tau, sqrt
from pathlib import Path

import bpy
from mathutils import Vector as V, Matrix
from mathutils.bvhtree import BVHTree

X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
O = V((0, 0, 0))
I = Matrix.Identity(3)
bpy.ops.wm.read_factory_settings(use_empty=True)


def rotate(angle, axis=Y):
    return Matrix.Rotation(angle, 3, axis)


def paint(hexcode, rough, metal=0, wear=0):
    # Store sRGB as data. Dark materials need more than a few distinct levels.
    return tuple(bytes.fromhex(hexcode)[i] / 255 for i in range(3)), rough, metal, wear


def polar(a, y, r):
    return V((r * sin(a), y, -r * cos(a)))


def circle(n):
    return [i * tau / n for i in range(n)]


class Press:
    def __init__(self, name, count=1):
        self.name, self.count = name, count
        self.points, self.faces, self.data = [], [], []

    def grid(self, mat, rows, angles, point, wrap=True, flip=False, wear=None):
        first, n = len(self.points), len(angles)
        for i, u in enumerate(rows):
            for j, a in enumerate(angles):
                x, y, z = point(u, a)
                self.points.append((x, -z, y))
                tint, rough, metal, edge = mat
                self.data.append((tint, rough, metal, edge * (wear(u, a) if wear else 1)))
                if i and (j or wrap):
                    k = first + i * n + j
                    prev = k - 1 if j else k + n - 1
                    face = (prev - n, prev, k, k - n)
                    self.faces.append(face[::-1] if flip else face)

    def lathe(self, mat, profile, at=O, n=32, axis=Y, scale=(1, 1, 1), rot=I, deform=None):
        # Ascending profile (height, radius, optional edge exposure).
        turn = rot @ Y.rotation_difference(axis).to_matrix() @ Matrix.Diagonal(V(scale))
        def vertex(row, a):
            p = polar(a, row[0], max(.0002, row[1]))
            return V(at) + turn @ (deform(p) if deform else p)
        self.grid(mat, profile, circle(n), vertex, wear=lambda row, a: row[2] if len(row) > 2 else .08)

    def ball(self, mat, at, size, n=20, m=10, rot=I):
        self.lathe(mat, [(sin(t), cos(t)) for t in [pi * (i / m - .5) for i in range(m + 1)]],
                   at, n, scale=size, rot=rot)

    def pipe(self, mat, points, radius, n=10, loop=False):
        path = [V(p) for p in points]
        rings = []
        across = None
        for i, p in enumerate(path):
            d = (path[(i + 1) % len(path) if loop else min(i + 1, len(path) - 1)] -
                 path[i - 1 if i or loop else 0]).normalized()
            if across is None:
                across = d.orthogonal()
            across = (across - d * d.dot(across)).normalized()
            r = radius[i] if isinstance(radius, list) else radius
            rings.append((p, across * r, d.cross(across) * r))
        self.grid(mat, rings + rings[:int(loop)], circle(n),
                  lambda row, a: row[0] + row[1] * cos(a) + row[2] * sin(a), flip=True)

    def plate(self, mat, at, size, radius, bevel, rot=I, corners=4, warp=None):
        """Round the outline and then roll both edges. Thickness runs along Z."""
        x, y, z = (s * .5 for s in size)
        b = min(bevel, radius * .95, z * .95)
        path = []
        for k in range(4):
            for i in range(corners + 1):
                a = (k + i / corners) * pi / 2
                path.append(V(((x - radius) * (1 if k in (0, 3) else -1),
                               (y - radius) * (1 if k < 2 else -1), 0)))
                path[-1] = path[-1], V((cos(a), sin(a), 0))
        def point(row, pair):
            p = (pair[0] + pair[1] * (radius - row[1])) * row[2] + Z * row[0]
            return V(at) + rot @ (warp(p) if warp else p)
        rows = [(-z, b, .001, 0), (-z, b, 1, .3), (-z + b * .3, b * .3, 1, 1),
                (-z + b, 0, 1, .5)]
        self.grid(mat, rows + [(-u, r, s, w) for u, r, s, w in reversed(rows)], path, point,
                  flip=True, wear=lambda row, a: row[3])

    def make(self):
        mesh = bpy.data.meshes.new(self.name)
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        mesh.polygons.foreach_set('use_smooth', [True] * len(mesh.polygons))
        assert not mesh.validate()
        # Occlusion follows the castings rather than the room or a resting pose.
        tree = BVHTree.FromPolygons(self.points, self.faces)
        probes = [V((cos(i * 2.4) * sqrt(1 - h*h), sin(i * 2.4) * sqrt(1 - h*h), h))
                  for i in range(18) for h in [(i + .5) / 9 - 1]]
        colors = mesh.color_attributes.new(name='Finish', type='FLOAT_COLOR', domain='POINT')
        packed, surface, age = [], [], []
        for v, (c, rough, metal, edge) in zip(mesh.vertices, self.data):
            p, normal = v.co + v.normal * .002, v.normal
            dark = 0
            for ray in probes:
                direction = (normal + ray).normalized()
                dist = tree.ray_cast(p, direction, .18)[3]
                if dist is not None:
                    dark += (1 - dist / .18) / len(probes)
            packed.extend((*c, 1))
            surface.append((rough, 1 - metal))
            age.append((edge, min(.85, dark)))
        colors.data.foreach_set('color', packed)
        for label, values in [('FinishData', surface), ('Wear', age)]:
            uv = mesh.uv_layers.new(name=label)
            uv.data.foreach_set('uv', [q for loop in mesh.loops for q in values[loop.vertex_index]])
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        triangles = len(mesh.polygons) * 2 * self.count
        print(self.name, self.count, triangles, flush=True)
        return triangles


def export(parts):
    total = sum(part.make() for part in parts)
    print("Assembled triangles", total, flush=True)
    assert total <= 120000
    path = Path(__file__).resolve().parents[2] / 'game/models/creatures/haldie.glb'
    bpy.ops.export_scene.gltf(filepath=str(path), export_format='GLB', export_yup=True,
                              export_animations=False, export_materials='NONE',
                              export_vertex_color='ACTIVE', export_all_vertex_colors=True,
                              export_texcoords=True, export_normals=True)
