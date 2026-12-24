"""Preview renders of eye.glb: view_eye.py [quick] [facing] [names | clip:<name>]"""
import os
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a != "quick"]
q = "quick" in lib.args()
OUT = lib.CACHE if q else lib.ART


def scene():
    lib.load("eye")
    lib.world((.012, .02, .026), 1.0, (.004, .008, .012))
    # a dark lake: cold key from above, the player's lamp low, warm bounce off the water
    lib.light("AREA", (-26, 30, 34), (0, 6, 2), 15000, (.55, .78, 1.0), 16)
    lib.light("SPOT", (7, 44, -11), (0, 8, 0), 24000, (1.0, .86, .68), .8, 50, .8)
    lib.light("AREA", (32, 14, -8), (4, 8, 0), 3500, (.30, .75, .75), 8)


SHOTS = {
    "awake": ("idle_open", 0, (5, 46, -9), (0, 5, .5), 24),
    "face": ("idle_open", 0, (4.5, 42, -7), (0, 5, 0), 36),
    "close": ("idle_open", 0, (-5.5, 25.5, 2.5), (.5, 9, .3), 40),
    "asleep": ("open", 0, (5, 46, -9), (0, 5, .5), 24),
    "half": ("open", 4.6, (5, 46, -9), (0, 5, .5), 24),
    "sad": ("sad", 4.1, (3, 36, -5), (0, 5, 0), 38),
    "iris": ("idle_open", 0, (1.5, 17.5, -1.2), (0, 9, 0), 38),
}
CLIPS = {"open": [0, 1.4, 2.4, 3.4, 4.3, 5.0, 5.8, 6.4, 7.0, 7.4, 7.8, 8.0], "blink": [0, .25, .45, .6, .8, 1.0, 1.2, 1.5],
         "sad": [0, 1, 2, 3, 3.6, 4.2, 5.2, 7], "close": [0, 1.2, 2.2, 3.2, 4.2, 5.0, 6.0, 7], "idle_open": [0, 1.8, 3.6, 5.5, 7, 9]}
if "facing" in want:
    lib.load("eye")
    lib.show_facing()
    lib.world((.5, .5, .5), 1)
    ps = []
    for i, (c, t, cam, tgt, lens) in enumerate((SHOTS["awake"], SHOTS["asleep"], SHOTS["iris"], ("idle_open", 0, (12, 22, 9), (6, 8, 0), 40))):
        lib.pose(c, t)
        ps.append(os.path.join(lib.CACHE, f"_f{i}.png"))
        lib.shoot(ps[-1], cam, tgt, lens, (800, 450), 8)
    lib.sheet(ps, os.path.join(lib.CACHE, "eye_facing.jpg"), 2)
    sys.exit(0)
scene()
names = [w for w in want if not w.startswith("clip")] or ([] if want else list(SHOTS))
for n in names:
    c, t, cam, tgt, lens = SHOTS[n]
    lib.pose(c, t)
    lib.shoot(os.path.join(OUT, f"eye_{n}.jpg"), cam, tgt, lens, (800, 450) if q else (1280, 720), 24 if q else 72, .9)
for w in want or ["clip:" + c for c in CLIPS]:
    if not w.startswith("clip"):
        continue
    c = w.split(":")[1]
    ps = []
    for i, t in enumerate(CLIPS[c]):
        lib.pose(c, t)
        ps.append(os.path.join(lib.CACHE, f"_c{i:02d}.png"))
        lib.shoot(ps[-1], (3, 39, -5), (0, 5, 0), 36, (400, 225), 12, .9)
    lib.sheet(ps, os.path.join(OUT, f"eye_clip_{c}.jpg"), 4)
