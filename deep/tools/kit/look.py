"""Close looks at one glb: look.py out.png name [wall] [shape=1] yaw,pitch,distance,x,y,z ... (Blender space, metres; up to 4 views side by side)"""
import math, sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import bpy
import numpy as np
from mathutils import Vector

import preview as P

a = sys.argv[sys.argv.index("--") + 1:]
out, name, wall = a[0], a[1], "wall" in a
P.setup((700, 640), 32, .3, (.6, .7, .8))
e = P.load(name)
for k in [x for x in a[2:] if "=" in x]:  # blend shapes: open=1
    for o in e.instance_collection.objects:
        if o.type == "MESH" and o.data.shape_keys and k.split("=")[0] in o.data.shape_keys.key_blocks:
            o.data.shape_keys.key_blocks[k.split("=")[0]].value = float(k.split("=")[1])
lo, hi = P.bounds(e.instance_collection)
r = (hi - lo).length / 2
if wall:
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, -.001, 0), rotation=(-math.pi / 2, 0, 0))
    bpy.ops.mesh.primitive_plane_add(size=8, location=(0, 0, -.001))
m = (lo + hi) / 2
P.light("AREA", m + Vector((-1.2, 1.6, 1.4)) * r * 1.6, 90 * r * r, (1, .9, .76), r, m)
P.light("AREA", m + Vector((1.8, 1.2, .5)) * r * 1.6, 30 * r * r, (.7, .85, 1), r * 1.5, m)
rows = []
for i, v in enumerate(x for x in a[2:] if x != "wall" and "=" not in x):
    yaw, pitch, dist, *c = [float(q) for q in v.split(",")]
    yaw, pitch, c = math.radians(yaw), math.radians(pitch), Vector(c or m)
    d = Vector((math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
    P.shoot(f"{out}.{i}.png", c + d * dist, c, 50)
    im = bpy.data.images.load(f"{out}.{i}.png")
    rows.append(np.array(im.pixels[:], np.float32).reshape(im.size[1], im.size[0], 4))
    Path(f"{out}.{i}.png").unlink()
n = 2 if len(rows) > 1 else 1
while len(rows) % n:
    rows.append(rows[-1] * 0)
g = np.concatenate([np.concatenate(rows[i:i + n], 1) for i in range(0, len(rows), n)][::-1], 0)
im = bpy.data.images.new("o", g.shape[1], g.shape[0])
im.pixels[:] = g.ravel()
im.filepath_raw, im.file_format = out, "PNG"
im.save()
