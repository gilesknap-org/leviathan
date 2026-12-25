"""Preview renders of bore.glb: view_bore.py [quick] [rig bit collar whole]"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a != "quick"]
q = "quick" in lib.args()
SHOTS = {"rig": ((-7.2, -31.5, 2.2), (.6, -40.4, -.1), 24), "bit": ((2.6, 2.8, 1.0), (0, -1.6, 0), 32), "collar": ((-1.9, -4.4, 1.0), (.1, -7.5, .05), 26),
         "whole": ((-25, 6, 7), (2, -22, -1), 26)}
lib.load("bore")
lib.world((.035, .028, .028), 1, (.02, .015, .016))
lib.water(level=-4.8, size=60, color=(.05, .012, .010), rough=.25, amp=.5, scale=.5)
lib.light("AREA", (-10, -30, 11), (0, -36, 0), 4200, (1, .80, .62), 6)
lib.light("AREA", (12, -34, 5), (0, -36, 0), 1500, (.45, .62, .85), 6)
lib.light("AREA", (6, 7, 5), (0, -5, 0), 900, (1, .72, .55), 4)
lib.light("AREA", (-7, -6, -2), (0, -6, 0), 400, (.95, .25, .12), 4)
lib.light("SPOT", (0, -34.8, 3.4), (0, -8, 0), 2500, (1, .9, .75), .15, 60)
for n, (c, t, l) in SHOTS.items():
    if want and n not in want:
        continue
    lib.shoot(os.path.join(lib.CACHE if q else lib.ART, f"bore_{n}.jpg"), c, t, l, (800, 450) if q else (1280, 720), 24 if q else 72, .5)
