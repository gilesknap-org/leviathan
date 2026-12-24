"""The island at night, as the crew of the Nellie first see it. 1:1, sea level z = 0."""
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import back
import lib
import nature
from kit import Kit, weathered
from lib import fbm, ridged

quick = "quick" in lib.args()
lib.reset()
vox = 1.6 if quick else .8
hf = back.cached_height(1)
hi = lib.voxel_mesh(back.banded(hf, back.sdf), (-122, -176, -15), (122, 176, 66), vox, "isle_hi", chunk=24)
if not quick:
    m = hi.modifiers.new("s", "SUBSURF")
    m.levels = m.render_levels = 1
    m.subdivision_type = "SIMPLE"
    lib.apply_mods(hi)


def roughen(ob, a=1.0):
    p, n = lib.co(ob), lib.vnormals(ob)
    mk = back.made(p)
    steep = 1 - np.clip(n[:, 2], 0, 1)
    d = .55 * fbm(p * .22, 5, seed=61) + (1.1 * (ridged(p * [.16, .16, .4], 5, seed=62) - .55)) * (.25 + steep)
    lib.set_co(ob, p + n * (d * a * (1 - mk * .95))[:, None])
    lib.put(ob, "made", mk)


lib.drop_faces(hi, lambda c: c[:, 2] > -13.6)
roughen(hi)
lo = lib.decimate(lib.copy(hi, "island_ground"), 33000)
rocks = []
for i, (a, b) in enumerate((((-36, 256, -9), (36, 314, 9)), ((-18, -290, -9), (18, -196, 8)))):
    r = lib.voxel_mesh(back.skerry_sdf, a, b, .7 if quick else .4, f"sk{i}")
    roughen(r, .5)
    rocks.append(r)
sk = lib.join(rocks, "skerries_hi")
lib.put(sk, "made", np.zeros(len(sk.data.vertices)))
sklo = lib.decimate(lib.copy(sk, "skerries"), 3500)

k = Kit()
back.station(k)
back.lighthouse(k, *back.LIGHTHOUSE, 25.0)
st = k.build("station")
k = Kit()
back.jetty(k)
jt = k.build("jetty")
lib.log("station", lib.tris(st), "jetty", lib.tris(jt))

# one chart: plan view with the cliffs folded out
p = lib.co(lo)
r = np.hypot(p[:, 0], p[:, 1])
q = p[:, :2] / np.maximum(r, 1e-6)[:, None] * (r + .95 * np.maximum(0, 13 - p[:, 2]) * lib.smooth(30, 60, r))[:, None]
q -= q.min(0)
lib.point_uv(lo, .004 + .992 * q / q.max(0))
lib.drop_faces(sklo, lambda c: c[:, 2] > -8.6)
lib.chart_uv(sklo)
g = nature.rock("isle_rock", .35, tide=1.2, green=.8, extra=lambda g: back.ground_paint(g, 1.0))
lib.use(hi, g.mat)
lib.use(sk, g.mat)
im = lib.bake("island_ground", lo, [g], hi, 2048, cage=1.6)
im2 = lib.bake("skerries", sklo, [g], sk, 1024, cage=1.0)
lib.use(lo, lib.pbr("island_ground", im))
lib.use(sklo, lib.pbr("island_skerries", im2))
lib.unwrap([st, jt], 60, .002)
g = weathered("station", texel=.5, chip=.06, salt=.6)
for o in (st, jt):
    lib.use(o, g.mat)
im = lib.bake("island_station", [st, jt], [g], None, 2048, maps=("color", "orm", "normal", "emit"))
m = lib.pbr("island_station", im, emit_strength=2.0)
for o in (st, jt):
    lib.use(o, m)
for o in (hi, sk):
    bpy.data.objects.remove(o)
root = lib.empty("island")
for o in (lo, sklo, st, jt):
    o.parent = root
for n, p in back.LIGHTS.items():
    lib.empty(n, p, root)
lib.export("island")
