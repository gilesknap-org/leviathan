"""Previews of the rib arches, singly and as a nave: view_ribs.py [quick]"""
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib

q = "quick" in lib.args()
want = [a for a in lib.args() if a != "quick"]
OUT = lib.CACHE if q else lib.ART


def floor():
    o = lib.mesh("_f", [(-300, -300, 0), (300, -300, 0), (300, 300, 0), (-300, 300, 0)], [[0, 1, 2, 3]])
    g = lib.G("_f")
    n = g.node("ShaderNodeBsdfPrincipled")
    g.link(g.mix((.03, .03, .032), (.10, .09, .08), g.noise(.5, 6, .7)), n.inputs["Base Color"])
    g.link(g.noise(.35, 5).step(.45, .6) * .6 + .25, n.inputs["Roughness"])
    g.bump(g.noise(1.2, 8, .65), .25)
    g.t.links.new(g.normal, n.inputs["Normal"])
    g.t.links.new(n.outputs[0], g.node("ShaderNodeOutputMaterial").inputs[0])
    lib.use(o, g.mat)


if "facing" in want or "row" in want or not want:
    lib.reset()
    x = 0
    for v in "abcd":
        bpy.ops.import_scene.gltf(filepath=os.path.join(lib.CACHE if q else lib.OUT, f"rib_arch_{v}.glb"))
        o = bpy.context.selected_objects[0]
        w = {"a": 8, "b": 17, "c": 12, "d": 42}[v]
        o.location.x = x + w / 2 + (-13 if v == "c" else 0)
        x += w + 4
    floor()
    if "facing" in want:
        lib.show_facing()
    lib.world((.10, .11, .12) if "facing" not in want else (.6, .6, .6), 1, (.16, .19, .22))
    lib.light("SUN", (-30, -40, 50), power=2.4, color=(1, .92, .8), size=3)
    lib.shoot(os.path.join(OUT, "rib_arch_row.jpg"), (42, -78, 7), (43, 0, 16), 30, (1280, 720), 24 if q else 64, .2)
if "nave" in want or not want:
    lib.reset()
    bpy.ops.import_scene.gltf(filepath=os.path.join(lib.CACHE if q else lib.OUT, "rib_arch_b.glb"))
    b = bpy.context.selected_objects[0]
    bpy.ops.import_scene.gltf(filepath=os.path.join(lib.CACHE if q else lib.OUT, "rib_arch_d.glb"))
    d = bpy.context.selected_objects[0]
    b.location = (0, 8, 0)
    for i in range(6):
        o = d if i == 0 else d.copy()
        if i:
            bpy.context.scene.collection.objects.link(o)
        o.location = (0, 24 + i * 15, -2)
    floor()
    lib.world((.012, .016, .02), 1, (.02, .028, .036))
    lib.light("SPOT", (1, -8, 2), (0, 40, 9), 30000, (1, .88, .7), .2, 75, .7)
    for y, c in ((30, (1, .55, .22)), (60, (.35, .75, .8)), (92, (1, .6, .3))):
        lib.light("POINT", (-9, y, 5), power=9000, color=c, size=.6)
        lib.light("POINT", (10, y + 12, 3), power=5000, color=c, size=.6)
    lib.shoot(os.path.join(OUT, "rib_arch_nave.jpg"), (1.5, -12, 1.7), (0, 40, 14), 20, (1280, 720), 32 if q else 96, .8)
