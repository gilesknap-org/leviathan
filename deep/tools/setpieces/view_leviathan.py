"""Preview renders of leviathan.glb: view_leviathan.py [quick] [shape | facing | names | clip:<name>]"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a != "quick"]
q = "quick" in lib.args()
OUT = lib.CACHE if q else lib.ART
# name: clip, seconds, camera, target, lens, exposure
SHOTS = {
    "risen": ("raise_head", 14.5, (250, 440, 5), (0, 240, 26), 24, .5),
    "asleep": ("sleep", 0, (390, -150, 5), (0, 25, 22), 30, .6),
    "gaze": ("look_back", 6.3, (300, 40, 4), (75, 240, 26), 28, .5),
    "whole": ("raise_head", 14.5, (430, 540, 190), (0, 40, -10), 26, .3),
    "fluke": ("dive", 11.0, (250, -420, 6), (0, -190, 62), 22, .5),
    "head": ("raise_head", 14.5, (150, 420, 24), (4, 300, 24), 30, .3),
    "stern": ("sleep", 0, (150, -290, 5), (10, -120, 10), 35, .6),
}
SHAPE = {"three": ((215, 480, 20), (0, 292, -50), 40), "side": ((240, 300, -48), (0, 295, -50), 46), "front": ((0, 560, -40), (0, 300, -50), 46),
         "all": ((520, 460, 330), (0, -40, -20), 32), "under": ((330, 420, -260), (0, 0, -30), 26), "eye": ((118, 385, -40), (40, 304, -50), 56)}
CLIPS = {"sleep": ([0, 3, 6, 9, 12], (175, 395, 8), (0, 262, 14)), "raise_head": ([0, 1.5, 3, 4.5, 6, 7, 8, 9, 10, 11, 12, 15], (250, 440, 6), (0, 240, 24)),
         "look_back": ([0, 1.5, 3, 4, 5, 6, 7, 7.7, 8.7, 10, 11.5, 13], (300, 40, 5), (50, 240, 26)),
         "dive": ([0, 1.5, 3, 4.5, 6, 7, 8, 9, 10, 11, 13, 15], (520, -330, 26), (0, -90, 30))}


def sky():
    lib.world((.46, .40, .36), .9, (.10, .15, .21))
    lib.water(rough=.10, amp=.8, scale=.10, size=9000)
    lib.light("SUN", (500, 170, 120), power=3.6, color=(1, .74, .50), size=1.2)
    lib.light("SUN", (300, 200, 300), power=.35, color=(.6, .75, 1), size=30)


if "shape" in want:
    bpy.ops.wm.open_mainfile(filepath=os.path.join(lib.CACHE, "levi_shape.blend"))
    m = bpy.data.materials.new("clay")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.34, .33, .31, 1)
    d = bpy.data.materials.new("dark")
    d.use_nodes = True
    d.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (.02, .015, .01, 1)
    d.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .1
    for o in bpy.data.objects:
        if o.type == "MESH":
            lib.use(o, d if "eyeball" in o.name else m)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    lib.world((.25, .29, .34), .7)
    lib.light("SUN", (200, 260, 260), power=3.2, color=(1, .9, .8), size=4)
    lib.light("SUN", (-200, 260, 60), power=.8, color=(.6, .8, 1), size=10)
    ps = []
    for n in [w for w in want if w in SHAPE] or SHAPE:
        c, t, l = SHAPE[n]
        ps.append(os.path.join(lib.CACHE, f"_l{n}.png"))
        lib.shoot(ps[-1], c, t, l, (800, 450), 16)
    lib.sheet(ps, os.path.join(lib.CACHE, "sl.jpg"), 2)
    sys.exit(0)

lib.load("leviathan")
if "facing" in want:
    lib.show_facing()
    lib.world((.5, .5, .5), 1)
    ps = []
    for n, (c, t, l) in SHAPE.items():
        ps.append(os.path.join(lib.CACHE, f"_l{n}.png"))
        lib.shoot(ps[-1], c, t, l, (800, 450), 8)
    lib.sheet(ps, os.path.join(lib.CACHE, "leviathan_facing.jpg"), 2)
    sys.exit(0)
sky()
for n in [w for w in want if not w.startswith("clip")] or ([] if want else [n for n in SHOTS if n != "stern"]):
    c, t, cam, tgt, lens, ex = SHOTS[n]
    lib.pose(c, t)
    lib.shoot(os.path.join(lib.CACHE if n == "stern" else OUT, f"leviathan_{n}.jpg"), cam, tgt, lens, (800, 450) if q else (1280, 720), 24 if q else 72, ex)
for w in want or ["clip:" + c for c in CLIPS]:
    if not w.startswith("clip"):
        continue
    c = w.split(":")[1]
    ts, cam, tgt = CLIPS[c]
    ps = []
    for i, t in enumerate(ts):
        lib.pose(c, t)
        ps.append(os.path.join(lib.CACHE, f"_v{i:02d}.png"))
        lib.shoot(ps[-1], cam, tgt, 24, (400, 225), 12, .5)
    lib.sheet(ps, os.path.join(OUT, f"leviathan_clip_{c}.jpg"), 3)
