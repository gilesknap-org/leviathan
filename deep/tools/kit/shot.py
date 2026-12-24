"""One closer look: shot.py out.png name yaw pitch dist_factor [size] [look dx dy dz]"""
import math, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent))
import preview as P
from mathutils import Vector
a = sys.argv[sys.argv.index("--") + 1:]
out, name, yaw, pitch, k = a[0], a[1], math.radians(float(a[2])), math.radians(float(a[3])), float(a[4])
P.setup((1100, 800), 32, .35, (.6, .7, .8))
e = P.load(name)
lo, hi = P.bounds(e.instance_collection)
c, r = (lo + hi) / 2, (hi - lo).length / 2
if len(a) > 5:
    c = c + Vector([float(v) for v in a[5:8]])
d = Vector((math.sin(yaw) * math.cos(pitch), math.cos(yaw) * math.cos(pitch), math.sin(pitch)))
side = Vector((d.y, -d.x, 0)).normalized()
p = 60 * r * r
P.light("AREA", c + (d + side * 1.1 + Vector((0, 0, 1.0))) * r * 2, p * 1.5, (1, .93, .82), r * 1.2, c)
P.light("AREA", c + (d - side * 1.4) * r * 2, p * .5, (.7, .85, 1), r * 2, c)
P.light("AREA", c + (-d + side * .5 + Vector((0, 0, 1.2))) * r * 2.2, p, (.75, .9, 1), r, c)
P.shoot(out, c + d * r * 3.6 * k, c, 62)
