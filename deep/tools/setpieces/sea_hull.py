"""Where the sea may not be, inside the Nellie: python3 sea_hull.py <nellie.glb> <sea_hull.png>.
Half her width on a 10 cm grid, black 0 to white 3 m; across: along her from -7.6 (bow) to 7.6, down: height from -1.7 to 3.0.
The numbers are in sea.gdshader's hull_width() too. Run it again if her hull changes shape."""
import json
import struct
import sys

import numpy as np
from PIL import Image

raw = open(sys.argv[1], "rb").read()
n = struct.unpack("<I", raw[12:16])[0]
doc, data = json.loads(raw[20:20 + n]), raw[28 + n:]


def read(i, kind, width):
    a = doc["accessors"][i]
    v = doc["bufferViews"][a["bufferView"]]
    return np.frombuffer(data, kind, a["count"] * width, v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, width)


hull = next(m for m in doc["meshes"] if m["name"] == "hull")["primitives"][0]
index = {5123: "<u2", 5125: "<u4"}[doc["accessors"][hull["indices"]]["componentType"]]
tri = read(hull["attributes"]["POSITION"], "<f4", 3)[read(hull["indices"], index, 1).ravel()].reshape(-1, 3, 3).astype(float)

zs, ys = np.arange(-7.6, 7.601, .1), np.arange(-1.7, 3.001, .1)
wide = np.zeros((len(ys), len(zs)))
for r, y in enumerate(ys + 1e-4):
    for t in tri[(tri[:, :, 1].min(1) < y) & (tri[:, :, 1].max(1) > y)]:
        ends = [a + (b - a) * (y - a[1]) / (b[1] - a[1]) for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])) if (a[1] < y) != (b[1] < y)]
        a, b = sorted(ends, key=lambda p: p[2])
        for c in np.nonzero((zs >= a[2]) & (zs <= b[2]))[0]:
            x = a[0] + (b[0] - a[0]) * (zs[c] - a[2]) / max(b[2] - a[2], 1e-9)
            wide[r, c] = max(wide[r, c], abs(x))
    if r:                                   # over her rail the sea stays out as well
        gone = (wide[r] == 0) & (wide[r - 1] > 0) | (wide[r] < wide[r - 1] - .3)
        wide[r, gone] = wide[r - 1, gone]
Image.fromarray(np.uint8(np.clip(wide / 3 * 255, 0, 255))).save(sys.argv[2], optimize=True)
for r in range(0, len(ys), 5):
    print("%5.1f" % ys[r], " ".join("%.1f" % w for w in wide[r, ::8]))
