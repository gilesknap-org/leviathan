"""Preview renders of the lung, vein and growth modules: view_tissue.py [quick] [facing] [names]"""
import math
import os
import sys

import bpy
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

want = [a for a in lib.args() if a not in ("quick", "facing")]
q = "quick" in lib.args()


def place(name, m=Matrix()):
    """Another copy of a module; returns its root and sockets."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(lib.CACHE if q else lib.OUT, name + ".glb"))
    new = {o.name.split(".")[0]: o for o in set(bpy.data.objects) - old}
    r = next(o for o in new.values() if o.parent is None)
    r.matrix_world = m @ r.matrix_world
    bpy.context.view_layer.update()
    return new


def chain(names):
    """Snap modules end to end: each socket_a onto the last piece's socket_b."""
    at, out = None, []
    for n in names:
        p = place(n)
        if at is not None:
            r = next(o for o in p.values() if o.parent is None)
            a = p["socket_a"].matrix_world @ Matrix.Rotation(math.pi, 4, "Z")
            r.matrix_world = at @ a.inverted() @ r.matrix_world
            bpy.context.view_layer.update()
        at = p["socket_b"].matrix_world.copy()
        out.append(p)
    return out


def shoot(n, *a, **k):
    if "facing" in lib.args():
        lib.show_facing()
    lib.shoot(os.path.join(lib.CACHE if q or "facing" in lib.args() else lib.ART, n + ".jpg"), *a, (800, 450) if q else (1280, 720), 24 if q else 80, **k)


def glow(at, p, c=(1, .30, .14), size=.5):
    lib.light("POINT", at, power=p, color=c, size=size)


on = lambda n: not want or n in want
if on("vein_tube_straight"):
    lib.reset()
    chain(["vein_tube_straight", "vein_tube_bend", "vein_tube_straight"])
    lib.world((.02, .008, .008), 1)
    glow((0, -2.4, 1.2), 260, (1, .85, .7), .2)
    glow((.5, 6, 1.2), 380)
    glow((5, 14, 0), 700)
    shoot("vein_tube_straight", (-.5, -3.7, -.5), (.5, 5, .1), 18, exposure=.6)
if on("vein_tube_fork"):
    lib.reset()
    place("vein_tube_fork")
    lib.world((.02, .008, .008), 1)
    glow((0, -4.5, 1.0), 260, (1, .85, .7), .2)
    glow((3.6, 6.8, .4), 520)
    glow((-3.8, 7.0, 0), 420, (.55, .65, 1))
    shoot("vein_tube_fork", (.2, -5.6, -.6), (0, 3, .1), 18, exposure=.6)
if on("vein_tube_valve"):
    lib.reset()
    place("vein_tube_valve")
    lib.world((.02, .008, .008), 1)
    glow((0, -3.4, 1.4), 260, (1, .85, .7), .2)
    glow((0, 3.2, 0), 420)
    ps = []
    for i, (c, t) in enumerate((("idle_open", 0), ("close", .55), ("close", 2.4))):
        lib.pose(c, t)
        ps.append(os.path.join(lib.CACHE, f"_t{i}.png"))
        lib.shoot(ps[-1], (.3, -3.8, -.4), (0, 1.5, 0), 20, (480, 480), 24 if q else 64, .6)
    lib.sheet(ps, os.path.join(lib.CACHE if q else lib.ART, "vein_tube_valve.jpg"), 3)
for n, t in (("lung_vault_inside", 0), ("lung_vault_breath", 3.6)):
    if on(n):
        lib.reset()
        for i in range(3):
            place("lung_vault", Matrix.Translation((0, 12 * i, 0)))
        lib.world((.03, .012, .012), 1)
        g = lib.water(level=0, size=40, color=(.10, .022, .018), rough=.18, amp=.6, scale=.6)
        for i in range(3):
            glow((-13, 12 * i, 7), 4200, (1, .42, .22), 2)
            glow((13, 12 * i + 5, 6), 3000, (1, .55, .32), 2)
        lib.light("SPOT", (.5, -5, 1.8), (1, 14, 4), 1400, (1, .93, .8), .1, 55)
        glow((0, 34, 4), 1500, (.6, .75, 1), 1)
        lib.pose("breathe", t)
        shoot(n, (0, -5.5, 1.7), (.3, 12, 4.6), 18, exposure=.5)
if on("growth_infected_row"):
    lib.reset()
    for k, x in (("s", -3.1), ("m", -.6), ("l", 4.6)):
        place("growth_infected_" + k, Matrix.Translation((x, 0 if k != "l" else 1.6, 0)))
    lib.world((.03, .028, .035), 1)
    lib.water(level=0, size=40, color=(.07, .035, .035), rough=.35, amp=.5, scale=.8)
    lib.light("AREA", (-5, -6, 6), (0, 0, .5), 420, (.75, .85, 1), 3)
    lib.light("AREA", (7, 5, 4), (2, 0, 1), 380, (1, .5, .3), 2)
    lib.pose("pulse", 1.1)
    shoot("growth_infected_row", (-.6, -7.4, 1.7), (1.0, 0, 1.25), 28, exposure=.5)
