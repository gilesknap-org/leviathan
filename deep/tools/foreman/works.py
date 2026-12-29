"""Presswork in metres. Model axes match the original foreman.py (+Y forward, Z up)."""

import sys
from math import cos, pi, sin, sqrt, tau
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "haldie"))
from press import Press

X, Y, Z = (V(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
O = V((0, 0, 0))
I = Matrix.Identity(3)
rot = lambda axis, a: Matrix.Rotation(a, 3, axis)
align = lambda axis: Z.rotation_difference(V(axis)).to_matrix()
arc = lambda n: [i * tau / n for i in range(n)]


class Foundry(Press):
    def __init__(self):
        super().__init__("body")
        self.skin = "chest"
        self.part = "body"
        self.charts = []
        self.density = 1

    def bone(self, skin, part="body", density=1):
        self.skin, self.part, self.density = skin, part, density

    def grid(self, mat, rows, angles, point, wrap=True, flip=False, wear=None):
        # Separate texture seam, shared normals. Unwrap at arc length in both directions.
        m, n = len(rows), len(angles)
        start = len(self.points)
        grid = np.arange(m * n).reshape(m, n) + start
        w = []
        for i, u in enumerate(rows):
            for a in angles:
                self.points.append(tuple(point(u, a)))
                w.append(wear(u, a) if wear else 0.05)
        if wrap:
            grid = np.column_stack((grid, grid[:, 0]))
        faces = np.stack([grid[:-1, :-1], grid[1:, :-1], grid[1:, 1:], grid[:-1, 1:]], -1).reshape(-1, 4)
        self.faces.extend((faces[:, ::-1] if flip else faces).tolist())
        inds = np.arange(grid.size).reshape(grid.shape)
        f = np.stack([inds[:-1, :-1], inds[1:, :-1], inds[1:, 1:], inds[:-1, 1:]], -1).reshape(-1, 4)
        if flip:
            f = f[:, ::-1]
        tri = np.vstack((f[:, [0, 1, 2]], f[:, [0, 2, 3]]))
        self.charts.append(
            {
                "mat": mat,
                "skin": self.skin,
                "part": self.part,
                "grid": grid,
                "wear": np.array(w)[grid - start],
                "density": self.density,
                "tri": tri,
            }
        )

    def lathe(self, mat, profile, at=O, n=16, axis=Z, scales=(1, 1, 1), turn=None, warp=None):
        R = (turn if turn is not None else align(axis)) @ Matrix.Diagonal(V(scales))

        def vertex(t, a):
            r = max(0.00012, t[1])
            p = V((r * cos(a), r * sin(a), t[0]))
            return V(at) + R @ (warp(p) if warp else p)

        self.grid(mat, profile, arc(n), vertex, flip=True, wear=lambda row, a: row[2] if len(row) > 2 else 0.05)

    def ball(self, mat, at, size, n=12, m=7, turn=I):
        self.lathe(mat, [(sin(t), cos(t)) for t in np.linspace(-pi / 2, pi / 2, m + 1)], at, n, scales=size, turn=turn)

    def box(self, mat, at, size, b=0.01, R=I, warp=None, corners=1):
        x, y, z = (v * 0.5 for v in size)
        b = min(b, z * 0.85, x * 0.6, y * 0.6)
        r = min(2 * b, x * 0.94, y * 0.94)
        angles = []
        for k in range(4):
            for i in range(corners + 1):
                a = (k + i / corners) * pi / 2
                angles.append(
                    (V(((x - r) * (1 if k in (0, 3) else -1), (y - r) * (1 if k < 2 else -1), 0)), V((cos(a), sin(a), 0)))
                )

        def vertex(t, a):
            p = (a[0] + a[1] * (r - t[1])) * t[2] + Z * t[0]
            return V(at) + R @ (warp(p) if warp else p)

        rows = [(-z, b, 0.001, 0), (-z, b, 1, 0.88), (-z + b, 0, 1, 0.65)]
        self.grid(
            mat, rows + [(-u, r, s, w) for u, r, s, w in reversed(rows)], angles, vertex, flip=True, wear=lambda t, a: t[3]
        )

    def rod(self, mat, a, b, r, n=12, bevel=None):
        d = V(b) - V(a)
        t = d.length
        f = min(r * 0.16 if bevel is None else bevel, t * 0.35)
        self.lathe(mat, [(0, 0), (0, r - f, 1), (f, r, 0.28), (t - f, r, 0.24), (t, r - f, 1), (t, 0)], a, n, d)

    def nut(self, at, d, r=0.025, mat="silver", n=6):
        self.lathe(mat, [(-0.1 * r, r), (0.36 * r, r, 0.7), (0.56 * r, 0.8 * r, 1), (0.56 * r, 0)], at, n, d)

    def hose(self, mat, points, r, n=8, steps=9):
        # Catmull-Rom interpolation through swivel joints.
        p = [V(points[0])] + [V(a) for a in points] + [V(points[-1])]
        path = []
        for q in np.linspace(0, len(points) - 1, steps):
            i = min(int(q), len(points) - 2)
            t = q - i
            a, b, c, d = p[i : i + 4]
            path.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * (b - c) + d - a) * t**3))
        self.pipe(mat, path, r, n)

    def pack(self, cache):
        import pickle

        mesh = bpy.data.meshes.new("Pressings")
        mesh.from_pydata(self.points, [], self.faces)
        mesh.update()
        v = np.array(self.points, dtype="f")
        normal = np.array([q.normal[:] for q in mesh.vertices], dtype="f")
        dark = np.zeros(len(v), dtype="f")
        # Omit loose pieces from the occluder so sockets stay legible after a tear.
        faces = [f for c in self.charts if c["part"] == "body" for f in c["grid"].ravel()[c["tri"]].tolist()]
        tree = BVHTree.FromPolygons(self.points, faces, all_triangles=True)
        rays = [
            V((cos(i * 2.4) * sqrt(1 - h * h), sin(i * 2.4) * sqrt(1 - h * h), h))
            for i in range(18)
            for h in [(i + 0.5) / 9 - 1]
        ]
        for i, q in enumerate(mesh.vertices):
            p = q.co + q.normal * 0.0015
            for d in rays:
                hit = tree.ray_cast(p, (d + q.normal).normalized(), 0.20)[3]
                if hit is not None:
                    dark[i] += (1 - hit / 0.20) / len(rays)
        total = sum(len(c["tri"]) for c in self.charts)
        print("Triangles", total, "charts", len(self.charts), flush=True)
        assert total <= 120000
        with open(cache / "assembly.bin", "wb") as out:
            pickle.dump((v, normal, dark, self.charts), out, protocol=5)


p = Foundry()
