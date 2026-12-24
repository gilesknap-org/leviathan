"""Preview renders of nellie.glb and nellie_wrecked.glb: view_nellie.py [quick] [shot names]"""
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a != "quick"]
OUT = lib.CACHE if "quick" in lib.args() else lib.ART
N = "wrecked" if any("wreck" in w for w in want) else ""


def lamps(on=1.0):
    for n, p, c in (("lamp_cabin", 9, (1, .68, .36)), ("lamp_chart", 3, (1, .7, .4)), ("lamp_radar", .25, (.2, 1, .5)),
                    ("lamp_deck_port", 160, (1, .8, .55)), ("lamp_deck_starboard", 160, (1, .8, .55)),
                    ("lamp_mast", 25, (1, .9, .8)), ("lamp_port", 8, (1, .08, .04)), ("lamp_starboard", 8, (.1, 1, .35)),
                    ("lamp_stern", 10, (1, .9, .8))):
        o = bpy.data.objects.get(n)
        if o:
            l = lib.light("POINT", o.matrix_world.translation, power=p * on, color=c, size=.05)
            l.data.use_shadow = True
    o = bpy.data.objects.get("searchlight_beam")
    if o:
        m = o.matrix_world
        d = m.translation + m.to_3x3() @ lib.Vector((0, 10, -1.2))
        lib.light("SPOT", m.translation + m.to_3x3() @ lib.Vector((0, .05, 0)), d, 4000 * on, (1, .95, .85), .1, 14)


def scene(night=True):
    lib.load("nellie_wrecked" if N else "nellie")
    lib.water()
    if night:
        lib.world((.05, .075, .10), 1.0, (.012, .02, .035))
        lib.light("SUN", (60, -30, 60), power=.55, color=(.55, .7, 1), size=4)
        lamps(0 if N else 1)
        lib.light("AREA", (22, 26, 9), (0, 0, 2), 5200, (.6, .75, 1), 12)
    else:
        lib.world((.42, .47, .5), .9, (.25, .33, .42))
        lib.light("SUN", (50, 60, 45), power=2.2, color=(1, .92, .8), size=2)


SHOTS = {
    "bow": (True, (7.5, 14, 3.2), (0, 1.5, 1.5), 34),
    "side": (False, (17, 0, 4), (0, 0, 1.6), 34),
    "port_aft": (False, (-9, -11.5, 6.5), (0, -1.0, 1.4), 32),
    "deck": (True, (.9, -6.2, 2.7), (-.2, 0, 2.2), 20),
    "helm": (True, (.55, 1.62, 2.95), (.25, 4.0, 2.45), 19),
    "cabin": (True, (1.18, .62, 3.15), (-.75, 2.6, 2.3), 17),
    "chart": (True, (-.35, 1.75, 3.0), (-1.1, .8, 2.5), 24),
}
if N:
    SHOTS = {"wreck_bow": (True, (8.5, 12.5, 1.9), (.6, 1.5, 1.6), 26), "wreck_port": (False, (-13, 6, 3.6), (0, .5, 1.6), 30),
             "wreck_aft": (False, (6, -11, 5), (0, 0, 1.6), 28)}
    want = [w for w in want if w != "wreck"]
if "facing" in want:
    want.remove("facing")
    lib.load("nellie")
    lib.show_facing()
    lib.world((.5, .5, .5), 1)
    ps = []
    for i, (cam, tgt, lens) in enumerate((((12, 10, 7), (0, 0, 1.5), 34), ((-12, -11, 6), (0, 0, 1.5), 34), ((9, 6, -6), (0, 0, 0), 30), ((.3, -5, 4.4), (0, 1, 1.5), 20),
                                          (SHOTS["cabin"][1:]), (SHOTS["helm"][1:]), ((.9, 2.9, 3.2), (-.6, .5, 2.4), 16), ((1.0, 4.5, 3), (0, 6.5, 2), 20))):
        ps.append(os.path.join(lib.CACHE, f"_f{i}.png"))
        lib.shoot(ps[-1], cam, tgt, lens, (640, 360), 8)
    lib.sheet(ps, os.path.join(lib.CACHE, "nellie_facing.jpg"), 3)
    sys.exit(0)
state = None
for n, (night, cam, tgt, lens) in SHOTS.items():
    if want and n not in want:
        continue
    if state != night:
        scene(night)
        state = night
    q = "quick" in lib.args()
    lib.shoot(os.path.join(OUT, f"nellie_{n}.jpg"), cam, tgt, lens, (960, 540) if not q else (800, 450), 32 if q else 64,
              exposure=.6 if night else 0)
