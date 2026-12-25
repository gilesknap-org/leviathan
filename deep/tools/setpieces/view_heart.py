"""Preview renders of heart.glb (and the bore in it): view_heart.py [quick] [names | clip:<name>]"""
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a != "quick"]
q = "quick" in lib.args()
OUT = lib.CACHE if q else lib.ART
SHOTS = {
    "front": ("beat", 0, (4, 66, 7), (-.5, 0, 20), 30, 0),
    "below": ("beat", 0, (-19, 34, 1.7), (-1, 2, 22), 19, 0),
    "window": ("beat", 0, (15, 17, 13), (7, 2, 15), 26, 0),
    "back": ("beat", 0, (-24, -56, 14), (0, 0, 21), 30, 0),
    "bored": ("beat", 0, (-30, 34, 8), (-3, 3, 16), 26, 1),
}
CLIPS = {"beat": [0, .45, .7, .9, 1.3, 1.6, 2.1, 2.6, 3.2, 4.0, 6.0, 9.0], "beat_weak": [0, .6, 1.1, 1.8, 2.5, 3.2, 5, 9],
         "restart": [0, 3.5, 4.3, 6.1, 6.7, 8, 9.3, 9.9, 10.5, 11.1, 12.5, 14]}


def scene(bore=False):
    lib.load("heart")
    if bore:
        site = bpy.data.objects["bore_site"].matrix_world.copy()
        old = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=os.path.join(lib.CACHE if q else lib.OUT, "bore.glb"))
        for o in set(bpy.data.objects) - old:
            if o.parent is None:
                o.matrix_world = site @ Matrix.Translation((0, 4.2, 0))
    lib.world((.030, .020, .022), 1, (.02, .014, .018))
    lib.light("AREA", (26, 30, 46), (0, 0, 20), 26000, (1, .74, .60), 18)
    lib.light("AREA", (-40, -10, 26), (0, 0, 18), 22000, (.42, .62, .85), 16)
    lib.light("SPOT", (6, 50, 3), (0, 0, 16), 26000, (1, .88, .74), .6, 46, .8)
    for n, p in (("light_left", 3800), ("light_right", 3000), ("light_atrium", 1500)):
        lib.light("POINT", bpy.data.objects[n].matrix_world.translation, power=p, color=(1, .33, .10), size=1.2)


scene()
state = 0
for n in [w for w in want if not w.startswith("clip")] or ([] if want else list(SHOTS)):
    c, t, cam, tgt, lens, b = SHOTS[n]
    if b != state:
        scene(b)
        state = b
    lib.pose(c, t)
    lib.shoot(os.path.join(OUT, f"heart_{n}.jpg"), cam, tgt, lens, (800, 450) if q else (1280, 720), 24 if q else 72, .4)
for w in want or ["clip:" + c for c in CLIPS]:
    if not w.startswith("clip"):
        continue
    if state:
        scene()
        state = 0
    c = w.split(":")[1]
    ps = []
    for i, t in enumerate(CLIPS[c]):
        lib.pose(c, t)
        ps.append(os.path.join(lib.CACHE, f"_h{i:02d}.png"))
        lib.shoot(ps[-1], (4, 66, 7), (-.5, 0, 20), 30, (320, 240), 12, .4)
    lib.sheet(ps, os.path.join(OUT, f"heart_clip_{c}.jpg"), 4)
