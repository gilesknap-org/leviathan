"""Vessel modules, 5 m bore, meant to be walked or swum through. Every mouth is the same plain
ring of radius 2.5, so pieces butt together. Axis Y; -Y mouth is `socket_a`, others `socket_b`,
`socket_c`, whose own +Y (Godot -Z) points out of the piece."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
import skin
from lib import TAU, fbm, norm, smin, smooth, spline

quick = "quick" in lib.args()
R, WALL, CIRC, LEN = 2.5, .42, 2, 8.0                       # texture repeats twice round and once in 8 m


def relief(p, a, s, L):
    """Inward swell of the wall: rings and long folds, nothing at the mouths."""
    e = smooth(0, 1.1, s) * smooth(0, 1.1, L - s)
    ring = np.abs(np.sin(s * np.pi / 1.55 + .5 * np.sin(a * 2 + s * .4))) ** .55
    fold = np.sin(a * 5 + 1.6 * np.sin(s * .5)) * .5 + .5
    return e * (.34 * (1 - ring) + .22 * fold * (.6 + fbm(p * .35, 3, seed=701)) + .26 * fbm(p * .5, 3, seed=702))


def pipe(name, path, mat, outer=True):
    """Inside wall in detail, outside wall plain, u round and v along."""
    P = np.asarray(path, np.float32)
    L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    T, N, B = lib.frames(P)
    parts = []
    for inner, nu in ((True, 40), (False, 18)):
        if not inner and not outer:
            continue
        a = np.linspace(0, TAU, nu + 1)
        d = np.cos(a)[None, :, None] * N[:, None] + np.sin(a)[None, :, None] * B[:, None]
        q = P[:, None] + d * R
        if inner:
            r = R - relief(q.reshape(-1, 3), np.tile(a, len(P)), np.repeat(L, nu + 1), L[-1]).reshape(len(P), nu + 1)
            r[:, -1] = r[:, 0]
        else:
            r = R + WALL * (.35 + .65 * smooth(0, .8, L) * smooth(0, .8, L[-1] - L))[:, None] + .10 * np.abs(np.sin(L * 2))[:, None] + 0 * a
        q = P[:, None] + d * r[..., None]
        uv = np.stack(np.meshgrid(L / LEN, a / TAU * CIRC, indexing="ij")[::-1], -1)
        f = lib.grid_faces(len(P), nu + 1)
        if not inner:
            step = np.arange(0, len(P), 2)
            step = step if step[-1] == len(P) - 1 else np.r_[step, len(P) - 1]
            q, uv, f = q[step], uv[step], lib.grid_faces(len(step), nu + 1)
        ob = lib.mesh(name, q.reshape(-1, 3), f, uv=uv.reshape(-1, 2))
        # inside looks at the axis, outside away from it
        n = lib.vnormals(ob)
        c = np.repeat(P if inner else P[step], nu + 1, 0)
        if (((lib.co(ob) - c) * n).sum(1).mean() < 0) != inner:
            ob.data.flip_normals()
        parts.append(ob)
    ob = lib.join(parts, name)
    lib.use(ob, mat)
    return ob


def fork(mat):
    """One vessel becoming two, made as a solid so the crotch is a real one."""
    A = spline([(0, -6, 0), (0, -3, 0), (0, 0, 0)], 12)
    ways = [np.vstack([A, spline([(0, 0, 0), (s * .9, 2.6, 0), (s * 3.2, 5.6, 0), (s * 5.1, 8.2, 0)], 20)[1:]]) for s in (1, -1)]
    for w, s in zip(ways, (1, -1)):
        w[-2] = w[-1] - .4 * norm((w[-1] - w[-4])[None])[0]
    Ls = [np.r_[0, np.cumsum(np.linalg.norm(np.diff(w, axis=0), axis=1))] for w in ways]
    FR = [lib.frames(w.astype(np.float32)) for w in ways]

    def near(p):
        best = [np.full(len(p), 1e9, np.float32), np.zeros(len(p), np.float32)], [np.full(len(p), 1e9, np.float32), np.zeros(len(p), np.float32)]
        for (d0, s0), w, L in zip(best, ways, Ls):
            for i in range(len(w) - 1):
                d, t = lib.seg_dist(p, w[i], w[i + 1])
                k = d < d0
                d0[k] = d[k]
                s0[k] = (L[i] + t * (L[i + 1] - L[i]))[k]
        return best

    def hole(p):
        (d0, s0), (d1, s1) = near(p)
        d = smin(d0, d1, .55 * 1.0)
        s = np.where(d0 < d1, s0, s1)
        a = np.arctan2(p[:, 2], p[:, 0])
        return d - R + relief(p, a, s, Ls[0][-1])
    ends = [(w[-1], norm((w[-1] - w[-2])[None])[0]) for w in ways] + [(A[0], np.array([0, -1, 0.]))]
    hi = lib.voxel_mesh(hole, (-9, -7, -3.2), (9, 11, 3.2), .22, "vein_tube_fork")
    lib.keep_largest(hi)
    # open the mouths: drop what lies past them, then lay the rim on the exact ring
    p = lib.co(hi)
    for c, n in ends:
        t = (p - c) @ n
        near_ = np.linalg.norm(p - c, axis=1) < 4.5
        over = near_ & (t > -.02)
        lib.put(hi, "cut", over.astype(np.float32))
        f = np.zeros(len(hi.data.polygons), bool)
        for i, pl in enumerate(hi.data.polygons):
            f[i] = not all(over[v] for v in pl.vertices)
        lib.drop_faces(hi, f)
        p = lib.co(hi)
        t = (p - c) @ n
        k = (np.linalg.norm(p - c, axis=1) < 4.5) & (t > -.13)
        q = p[k] - c - np.outer(t[k], n)
        p[k] = c + q / np.linalg.norm(q, axis=1, keepdims=True) * R
        lib.set_co(hi, p)
    lib.decimate(hi, 5200)
    p = lib.co(hi)
    for c, n in ends:                                         # decimation may nudge the rim
        t = (p - c) @ n
        k = (np.linalg.norm(p - c, axis=1) < 3.2) & (t > -.06)
        q = p[k] - c - np.outer(t[k], n)
        p[k] = c + q / np.linalg.norm(q, axis=1, keepdims=True) * R
    lib.set_co(hi, p)
    hi.data.flip_normals()
    # u round, v along, chosen per face so no triangle spans the join
    (d0, s0), (d1, s1) = near(p)
    ang = []
    for w, L, (T, N, B), s in zip(ways, Ls, FR, (s0, s1)):
        c = np.stack([np.interp(s, L, w[:, k]) for k in range(3)], 1)
        nn, bb = [np.stack([np.interp(s, L, M[:, k]) for k in range(3)], 1) for M in (N, B)]
        ang.append(np.arctan2(((p - c) * bb).sum(1), ((p - c) * nn).sum(1)) / TAU)
    lay = hi.data.uv_layers.new(name="UVMap")
    for pl in hi.data.polygons:
        v = list(pl.vertices)
        b = 0 if d0[v].mean() < d1[v].mean() else 1
        a, s = ang[b][v], (s0, s1)[b][v]
        a = a[0] + (a - a[0] + .5) % 1 - .5
        for li, x, y in zip(pl.loop_indices, a, s):
            lay.data[li].uv = (x * CIRC, y / LEN)
    lib.use(hi, mat)
    return hi, ends


def sails(mat):
    """Three cusps that hang open along the flow and swing shut."""
    parts, shut = [], []
    for k in range(3):
        a0 = TAU * k / 3
        nu, nv = 17, 12
        u, v = np.meshgrid(np.linspace(-1, 1, nu), np.linspace(0, 1, nv), indexing="ij")
        a = a0 + u * TAU / 6
        rim = np.stack([R * .99 * np.cos(a), -.25 + .55 * np.abs(u) ** 1.6, R * .99 * np.sin(a)], -1)      # sewn on in a crown
        # shut: free edges meet along three spokes, bellies bulge downstream, lips fold back together
        e = a0 + np.sign(u) * TAU / 6
        w = np.abs(u) ** 1.15 * R * .97
        lip = np.stack([w * np.cos(e) + .02 * np.cos(a0), .62 + 0 * u, w * np.sin(e) + .02 * np.sin(a0)], -1)
        k = v[..., None]
        cl = rim * (1 - k) + lip * k
        cl[..., 1] += (1 - u ** 2) ** .8 * (-.75 * np.sin(np.clip(v, 0, .86) / .86 * np.pi) + .30 * smooth(.80, 1, v)) + .06 * np.sin(u * 15 + k[..., 0] * 3) * np.sin(v * np.pi)
        # open: the sails lie back, leaving a rounded triangle
        r = R * (.985 - .42 * np.sin(v * np.pi / 2) * (1 - .75 * u ** 2)) + .05 * np.sin(u * 14 + 2 * v) * v
        op = np.stack([r * np.cos(a), rim[..., 1] + 1.75 * v * (1 - .45 * u ** 2), r * np.sin(a)], -1)
        for q, l in ((op, parts), (cl, shut)):
            l.append(q.reshape(-1, 3))
    f = np.vstack([lib.grid_faces(17, 12) + i * 17 * 12 for i in range(3)])
    uv = np.stack(np.meshgrid(np.linspace(0, 1, 17), np.linspace(0, .5, 12), indexing="ij"), -1).reshape(-1, 2)
    ob = lib.mesh("vein_valve", np.vstack(parts), f, uv=np.tile(uv, (3, 1)))
    lib.use(ob, mat)
    ob.shape_key_add(name="Basis")
    ob.shape_key_add(name="close").data.foreach_set("co", np.vstack(shut).astype(np.float32).ravel())
    fl = ob.shape_key_add(name="flutter")
    q = np.vstack(parts)
    s = np.tile(np.linspace(0, 1, 12), 17 * 3)
    fl.data.foreach_set("co", (q * (1 - .10 * s[:, None] * [1, 0, 1]) + [0, .0, 0]).astype(np.float32).ravel())
    K = lambda n: f'key_blocks["{n}"].value'
    lib.track(ob.data.shape_keys, "open", {K("close"): lambda t: smooth(1.4, .15, t) + .06 * np.sin(t * 9) * np.exp(-t * 2) * smooth(.8, 1.2, t),
                                            K("flutter"): lambda t: np.sin(t * 6) * np.exp(-t) * smooth(.9, 1.4, t)}, 3.0)
    lib.track(ob.data.shape_keys, "close", {K("close"): lambda t: smooth(.1, 1.0, t) - .07 * np.sin((t - .9) * 11) * np.exp(-(t - .9) * 3) * (t > .9),
                                             K("flutter"): lambda t: 0 * t}, 2.5)
    lib.track(ob.data.shape_keys, "idle_open", {K("close"): lambda t: .05 - .05 * np.cos(t * TAU / 4),
                                                 K("flutter"): lambda t: .35 * np.sin(t * TAU / 2)}, 4.0)
    return ob


def material():
    n = 256 if quick else 1024
    im = skin.vessel_texture("vein_wall", n, (.095, .014, .022), (.29, .078, .070), glow=(.42, .045, .020), circ=TAU * R / CIRC, length=LEN)
    return lib.pbr("vein_wall", im, emit_strength=.35)


def sockets(ends, root):
    for (c, n), s in zip(ends, "abc"):
        e = lib.empty("socket_" + s, tuple(map(float, c)), root)
        e.rotation_euler = (0, 0, math.atan2(-n[0], n[1]))


def main():
    Y = lambda a, b, n: np.stack([np.zeros(n), np.linspace(a, b, n), np.zeros(n)], 1)
    for kind in ("straight", "bend", "fork", "valve"):
        lib.reset()
        name = "vein_tube_" + kind
        root = lib.empty(name)
        mat = material()
        if kind == "fork":
            ob, e = fork(mat)
            e = [e[2], e[0], e[1]]
        elif kind == "bend":
            a = np.linspace(0, TAU / 8, 45)
            r = 8 / (TAU / 8)                                  # 45 degrees to starboard in 8 m
            ob = pipe(name, np.stack([r - r * np.cos(a), r * np.sin(a), 0 * a], 1), mat)
            e = [((0, 0, 0), (0, -1, 0)), ((r - r * math.cos(a[-1]), r * math.sin(a[-1]), 0), (math.sin(a[-1]), math.cos(a[-1]), 0))]
        else:
            ob = pipe(name, Y(-4, 4, 45), mat)
            e = [((0, -4, 0), (0, -1, 0)), ((0, 4, 0), (0, 1, 0))]
        ob.name = "tube"
        ob.parent = root
        if kind == "valve":
            m = lib.pbr("vein_valve", dict(skin.vessel_texture("vein_valve", 128 if quick else 512, (.30, .11, .09), (.60, .42, .34), glow=(.5, .13, .04), circ=5, length=5, rings=.15)),
                        emit_strength=.25, double=True)
            v = sails(m)
            v.parent = root
        sockets(e, root)
        lib.export(name)


if __name__ == "__main__":
    main()
