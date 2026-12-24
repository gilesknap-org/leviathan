"""Nellie thrown on the rocks. Deforms the finished, textured boat; run nellie.py first."""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
import nature
import nellie as N
from lib import fbm, ridged, smooth, smin, worley

lib.reset()
bpy.ops.wm.open_mainfile(filepath=os.path.join(lib.CACHE, "nellie.blend"))
O = {o.name: o for o in bpy.context.scene.objects if o.type == "MESH"}
GASH = np.array([1.75, 3.7, .15])


def rot_about(p, o, axis, ang):
    """Rotate points by per-point angles (radians) about an axis through o."""
    k = np.asarray(axis, float)
    k = k / np.linalg.norm(k)
    q = p - o
    c, s = np.cos(ang)[:, None], np.sin(ang)[:, None]
    return o + q * c + np.cross(k, q) * s + k * (q @ k)[:, None] * (1 - c)


def deform(p):
    """The blow, in boat space: a stove-in starboard bow, a leaning house, a folded mast."""
    p = p.astype(float).copy()
    d = np.linalg.norm((p - GASH) * [1, .75, .9], axis=1)
    push = np.exp(-(d / 1.25) ** 2) * (.62 + .5 * fbm(p * 1.7, 3, seed=8)) + .10 * np.exp(-(d / 2.4) ** 2) * fbm(p * 2.6, 3, seed=9)
    p += push[:, None] * lib.norm(np.array([[-1, -.35, .12]]))
    # port quarter sat on a rock
    d = np.linalg.norm((p - [-2.3, -4.6, .3]) * [1, .6, .8], axis=1)
    p[:, 0] += .45 * np.exp(-(d / .95) ** 2) * (1 + .7 * fbm(p * 2.2, 3, seed=5))
    # mast folds aft above its table
    m = (p[:, 2] > N.ROOF + .62) & (np.abs(p[:, 0]) < .75) & (np.abs(p[:, 1] - 1.2) < .75)
    a = smooth(N.ROOF + .6, N.ROOF + .8, p[:, 2]) * m
    p = rot_about(p, np.array([0, 1.2, N.ROOF + .55]), [1, .35, 0], a * math.radians(104))
    # house racked to port, front starboard corner of the roof crushed
    h = smooth(1.5, 3.9, p[:, 2]) * (p[:, 2] > 1.45) * (np.abs(p[:, 1] - 1.8) < 2.4)
    p[:, 0] -= .20 * h
    p[:, 1] -= .12 * h
    d = np.linalg.norm((p - [1.5, 3.5, 3.9]) * [1, 1, 1.2], axis=1)
    p[:, 2] -= .42 * np.exp(-(d / .95) ** 2)
    p[:, 0] -= .16 * np.exp(-(d / .9) ** 2)
    return p


def world_edit(ob, fn):
    m = np.array(ob.matrix_world)
    p = lib.co(ob) @ m[:3, :3].T + m[:3, 3]
    q = fn(p)
    i = np.linalg.inv(m)
    lib.set_co(ob, q @ i[:3, :3].T + i[:3, 3])


def rigid(ob, piv, axis, deg, shift=(0, 0, 0)):
    ob.matrix_world = (Matrix.Translation(Vector(piv) + Vector(shift)) @ Matrix.Rotation(math.radians(deg), 4, Vector(axis))
                       @ Matrix.Translation(-Vector(piv)) @ ob.matrix_world)


# hole in the plating: refine, tear, line with dark ribs behind
def tear(ob):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    fs = [f for f in bm.faces if (f.calc_center_median() - Vector(GASH)).length < 1.9]
    bmesh.ops.subdivide_edges(bm, edges=list({e for f in fs for e in f.edges}), cuts=1, use_grid_fill=True)
    bm.faces.ensure_lookup_table()
    c = np.array([f.calc_center_median() for f in bm.faces])
    d = np.linalg.norm((c - GASH) * [1, .62, 1.15], axis=1) + .32 * fbm(c * 2.3, 3, seed=4) + .12 * fbm(c * 7, 2, seed=2)
    kill = (d < .62) & (c[:, 0] > .3)
    bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(kill)[0]], context="FACES")
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.to_mesh(ob.data)
    bm.free()
    p = lib.co(ob)
    r = np.linalg.norm((p - GASH) * [1, .62, 1.15], axis=1)
    ragged = np.exp(-((r - .62) / .16) ** 2)
    p[:, 0] += ragged * (.22 * fbm(p * 6, 2, seed=1) - .05)
    p[:, 2] += ragged * .10 * fbm(p * 5, 2, seed=6)
    lib.set_co(ob, p)


tear(O["hull"])
k = N.Kit()
ys = np.linspace(1.6, 5.6, 14)
hs = np.linspace(.12, .80, 9)
S = N.shell(ys[:, None] / 7, hs[None]) * [.80, 1, 1]
S[..., 2] += .06
k.grid(S, "dark")
for y in np.arange(1.9, 5.5, .5):
    k.tube(N.shell(np.full(9, y / 7), hs) * [.90, 1, 1], .035, "rust", 4)
for h in (.3, .52):
    k.tube(N.shell(ys / 7, np.full(14, h)) * [.92, 1, 1], .03, "rust", 4)
liner = k.build("hull_inside")
lib.use(liner, lib.pbr("nellie_inside", color=(.035, .018, .010), rough=.9))
O["hull_inside"] = liner

for n in ("hull", "wheelhouse", "wheelhouse_interior", "deck_gear", "hull_inside", "glass"):
    world_edit(O[n], deform)
for n in ("wheel", "wiper_l", "wiper_r", "searchlight", "door"):
    c = np.array(O[n].matrix_world.translation)[None]
    O[n].matrix_world.translation = Vector(deform(c)[0])
O["door"].matrix_world = O["door"].matrix_world @ Matrix.Rotation(math.radians(-62), 4, "Z") @ Matrix.Rotation(math.radians(7), 4, "Y")
O["searchlight"].matrix_world = O["searchlight"].matrix_world @ Matrix.Rotation(math.radians(50), 4, "Z") @ Matrix.Rotation(math.radians(-48), 4, "X")
O["wiper_l"].matrix_world = O["wiper_l"].matrix_world @ Matrix.Rotation(math.radians(70), 4, "Y")
O["wheel"].matrix_world = O["wheel"].matrix_world @ Matrix.Rotation(math.radians(40), 4, "Y")

# glass: most panes gone, splinters left in the rubbers
g = O["glass"]
P = lib.co(g).reshape(-1, 4, 3)
rng = np.random.default_rng(3)
v, f = [], []
for i, q in enumerate(P):
    if i in (4, 7):
        f.append([len(v) + j for j in range(4)])
        v += list(q)
        continue
    for e in range(4):
        a, b, mid = q[e], q[(e + 1) % 4], q.mean(0)
        s = np.sort(rng.uniform(0, 1, 7))
        for j in range(0, 6):
            if rng.random() < .3:
                continue
            tip = a + (b - a) * (s[j:j + 2].mean() + rng.uniform(-.1, .1))
            tip = tip + (mid - tip) * rng.uniform(.12, .62)
            f.append([len(v), len(v) + 1, len(v) + 2])
            v += [a + (b - a) * s[j], a + (b - a) * s[j + 1], tip]
mat = g.data.materials[0]
bpy.data.objects.remove(g)
O["glass"] = lib.mesh("glass", np.array(v), f)
lib.use(O["glass"], mat)

# crane: foot sheared over, boom buckled past its knuckle and lying over the port side
boom = O["crane_boom"]
p = lib.co(boom).astype(float)
t = smooth(1.75, 2.9, p[:, 1])
p[:, 0] += .10 * np.sin(p[:, 1] * 5) * np.exp(-((p[:, 1] - 2.3) / .5) ** 2)
p[:, 2] *= 1 - .45 * np.exp(-((p[:, 1] - 2.3) / .3) ** 2)
p = rot_about(p, np.array([0, 2.3, 0]), [1, .12, -.45], -t * math.radians(82))
lib.set_co(boom, p)
foot = Vector((*N.CR, 1.7))
for n in ("crane", "crane_boom", "crane_ram"):
    rigid(O[n], foot, (0, 0, 1), -52)
    rigid(O[n], foot, (.5, 1, 0), -13)
rigid(O["crane_boom"], O["crane"].matrix_world @ Vector((0, .1, 1.18)), O["crane"].matrix_world.to_3x3() @ Vector((1, 0, 0)), 13)
rigid(O["crane_ram"], O["crane_ram"].matrix_world.translation, O["crane"].matrix_world.to_3x3() @ Vector((1, 0, 0)), -16)
bpy.context.view_layer.update()
tip = Vector(np.array(boom.matrix_world)[:3, :3] @ p[np.argmax(np.linalg.norm(p, axis=1))]) + boom.matrix_world.translation

boat = lib.empty("boat")
for n, o in O.items():
    if n != "crane_hook":
        N.parent(o, boat)
for n, (q, r) in N.EMPTIES.items():
    lib.empty(n, deform(np.array([q], float))[0], boat, (0, 0, math.radians(r)))
b = lib.empty("searchlight_beam", (0, .16, .06), O["searchlight"])
# bow up on the reef, heeled to port
boat.rotation_euler = (math.radians(9.5), math.radians(-15), math.radians(4))
boat.location = (0, .3, .55)
bpy.context.view_layer.update()
hk = O["crane_hook"]
hk.matrix_world = Matrix.Translation(boat.matrix_world @ tip)

# the reef
M = np.array(boat.matrix_world.inverted())
stones = [((2.6, 4.6, -1.2), (2.0, 2.5, 2.5), 25), ((-1.4, 5.8, -1.2), (2.2, 2.3, 2.1), -20), ((1.2, 6.6, -1.0), (1.6, 1.5, 2.2), 12), ((.6, 2.4, -2.4), (3.0, 3.2, 1.9), 10),
          ((-3.9, -3.6, -1.3), (1.7, 2.4, 2.1), 15), ((4.7, 1.6, -1.7), (1.9, 1.6, 2.0), 50), ((3.6, 7.6, -1.3), (1.5, 1.7, 2.7), -15),
          ((-4.6, 2.2, -1.9), (1.8, 2.8, 1.8), 40), ((-1.8, 8.8, -1.8), (2.0, 1.4, 2.0), 5), ((.5, -1.8, -2.9), (3.6, 3.4, 1.4), 0)]


def reef(p):
    w = p + .5 * np.stack([fbm(p * .5, 3, seed=s) for s in (1, 2, 3)], 1)
    d = np.full(len(p), 9.0, np.float32)
    for (c, r, a) in stones:
        q = w - np.array(c, np.float32)
        a = math.radians(a)
        q = np.stack([q[:, 0] * math.cos(a) + q[:, 1] * math.sin(a), -q[:, 0] * math.sin(a) + q[:, 1] * math.cos(a), q[:, 2]], 1)
        e = np.abs(q / np.array(r)) ** 1.6
        d = smin(d, (e.sum(1) ** (1 / 1.6) - 1) * min(r), .35)
    f1, f2, cid = worley(w * np.array([.75, .75, .5]) + 5, seed=3)
    d = d + (cid - .5) * .55 - .16 * smooth(0, .18, f2 - f1) - .28 * (ridged(w * .55, 4, seed=5) - .5)
    # leave room for the boat
    b = p @ M[:3, :3].T + M[:3, 3]
    inside = np.abs(b[:, 0]) - 2.05 * np.sqrt(np.clip(1 - np.clip((b[:, 1] - 1) / 5.9, 0, 1) ** 2.4, 0, 1)) * (.35 + .65 * smooth(-1.6, .4, b[:, 2]))
    room = np.maximum(np.maximum(inside, -1.28 - b[:, 2]), np.abs(b[:, 1]) - 6.9)
    return np.maximum(d, -room)


hi = lib.voxel_mesh(reef, (-7.5, -8, -3.2), (8, 11.5, 2.6), .06, "reef_hi")
q = lib.co(hi)
lib.set_co(hi, q + lib.vnormals(hi) * (.05 * fbm(q * 3, 4, seed=7))[:, None])
lo = lib.decimate(lib.copy(hi, "rocks"), 9000)
lib.unwrap(lo)
gr = nature.rock("reef", 2.2, tide=.35, green=.9)
lib.use(hi, gr.mat)
im = lib.bake("reef", lo, [gr], hi, 2048, cage=.12)
lib.use(lo, lib.pbr("wreck_rock", im))
bpy.data.objects.remove(hi)

root = lib.empty("nellie_wrecked")
for o in list(bpy.context.scene.objects):
    if o.parent is None and o is not root:
        o.parent = root
lib.export("nellie_wrecked")
