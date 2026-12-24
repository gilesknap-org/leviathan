"""Preview renders of island.glb: view_island.py [quick] [facing] [shots]"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a != "quick"]
q = "quick" in lib.args()
OUT = lib.CACHE if q else lib.ART


def scene(night, name="island"):
    lib.load(name)
    if night:
        lib.world((.045, .065, .085), 1.0, (.010, .016, .028))
        lib.water(rough=.12, amp=.9, scale=.12)
        lib.light("SUN", (-180, 160, 120), power=.9, color=(.55, .7, 1), size=3)
        for n, p, c in (("lamp_lighthouse", 9000, (1, .85, .6)), ("lamp_mast", 900, (1, .06, .03)), ("lamp_jetty", 2500, (1, .75, .45)),
                        ("lamp_yard_1", 2600, (1, .75, .45)), ("lamp_yard_2", 2600, (1, .75, .45))):
            lib.light("POINT", bpy.data.objects[n].matrix_world.translation, power=p, color=c, size=.3)
    else:
        lib.world((.42, .47, .5), .8, (.22, .30, .40))
        lib.water(rough=.12, amp=.9, scale=.12)
        lib.light("SUN", (120, -140, 110), power=2.6, color=(1, .9, .76), size=1)


SHOTS = {
    "approach": (True, (390, -150, 4), (0, 25, 26), 30, 1.3),
    "profile": (True, (620, 10, 6), (0, 10, 22), 30, 1.5),
    "landing": (True, (172, -44, 4.2), (60, 6, 18), 24, 1.3),
    "day": (False, (300, -230, 130), (0, 0, 5), 32, 0),
    "station": (False, (120, -70, 48), (38, 4, 18), 30, 0),
    "cliffs": (False, (-190, 60, 14), (-20, 20, 22), 28, 0),
}
if "facing" in want:
    lib.load("island")
    lib.show_facing()
    lib.world((.5, .5, .5), 1)
    ps = []
    for i, n in enumerate(("landing", "day", "station", "cliffs")):
        ps.append(os.path.join(lib.CACHE, f"_f{i}.png"))
        lib.shoot(ps[-1], *SHOTS[n][1:4], (900, 506), 8)
    lib.sheet(ps, os.path.join(lib.CACHE, "island_facing.jpg"), 2)
    sys.exit(0)
state = None
for n, (night, cam, tgt, lens, ex) in SHOTS.items():
    if want and n not in want:
        continue
    if state != night:
        scene(night)
        state = night
    lib.shoot(os.path.join(OUT, f"island_{n}.jpg"), cam, tgt, lens, (800, 450) if q else (1280, 720), 24 if q else 64, ex)
