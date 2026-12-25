"""Draws docs/levels/topside_map.png from the built land: tools/world/.tools/venv/bin/python game/levels/topside/draw_map.py (from deep/)."""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

sys.path[:0] = ["tools/world", "game/levels/topside"]
import buildings
import land

h = np.load("tools/world/.tools/build/topside/land.npz")["h"][::2, ::2].astype(float); S = 5
H = ndimage.zoom(h, S, order=1); gx, gz = np.gradient(H, 1 / S); slope = np.degrees(np.arctan(np.hypot(gx, gz)))
n = np.stack([-gx, np.ones_like(H), -gz], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); shade = np.clip(n @ np.array([.7, .5, .5]), 0, 1)
c = np.zeros(H.shape + (3,)); c[:] = (168, 178, 112); c[(H < 5)] = (222, 200, 150); c[slope > 38] = (150, 140, 130)
c = c * (.45 + .7 * shade[..., None]); c[H < land.SEA] = (70, 112, 138); c[(H < land.SEA) & (H > land.SEA - 2)] = (100, 146, 164)
line = np.floor(H / 5); c[((line != np.roll(line, 1, 0)) | (line != np.roll(line, 1, 1))) & (H > land.SEA)] *= .78
im = Image.fromarray(np.clip(c, 0, 255).astype(np.uint8).transpose(1, 0, 2)); d = ImageDraw.Draw(im); at = lambda x, z: ((x + 130) * S, (z + 170) * S)
big = ImageFont.truetype("DejaVuSans-Bold.ttf", 21); small = ImageFont.truetype("DejaVuSans.ttf", 16)
for w in land.WAYS.values(): d.line([at(p[0], p[2]) for p in w], fill=(255, 244, 190), width=4)
def dot(x, z, text, colour=(200, 50, 40), font=big, r=7, dx=11, dy=-12):
    a, b = at(x, z); d.ellipse([a - r, b - r, a + r, b + r], fill=colour, outline="white"); d.text((a + dx, b + dy), text, fill="white", font=font, stroke_width=3, stroke_fill=(30, 40, 45))
gold = (240, 180, 40); blue = (40, 90, 200); grey = (90, 90, 90)
lamp = at(land.LIGHT[0], land.LIGHT[1])
for i, (n_, x, z) in enumerate((k, v[0], v[1]) for k, v in (buildings.MARKS.items() if isinstance(buildings.MARKS, dict) else [(m[0], m[1:]) for m in buildings.MARKS])):
    d.line([lamp, at(x, z)], fill=(255, 210, 90), width=2); dot(x, z, f"mark {i + 1}: {n_}", gold, small, 6)
dot(100, 61, "you wake here", blue, dx=-190); dot(*land.CAMP, "camp", blue, dx=-70); dot(land.LIGHT[0], land.LIGHT[1], "lighthouse (lens)", gold); dot(*land.RIG[:2], "drill (fight)"); dot(*land.SADDLE[:2], "Biscuit (fight)", dy=-26); dot(47, -8, "yard (fight, can be missed)")
dot(land.CRATER[0], land.CRATER[1], "blowhole", blue); dot(*land.KITE[:2], "kite", grey); dot(*land.HUTS[:2], "first houses", grey); dot(land.RING[0], land.RING[1], "stone ring", grey); dot(110, 27, "Nellie", grey, dx=-86); dot(-72, -8, "quiet bench", grey, small)
for x, z, t in ((-2, -62, "fan"), (-84, 28, "ribs"), (-82, -44, "telescope"), (6, 139, "dinghy"), (27, -59, "three stones"), (8, 86, "scarecrow"), (-76, -67, "fold"), (-46, 113, "surveyors"), (-14.5, 109.5, "bath"), (62, 91, "sea cave"), (74, 57.6, "windpipe")): dot(x, z, t, grey, small, 4)
for a, t in ((-20, "sun as you wake"), (10, "sun after the lens")):
    v = np.array([np.cos(np.radians(a)), -np.sin(np.radians(a))]); p = np.array(at(88, -140 if a > 0 else 128)); q = p + v * 170; d.line([tuple(q), tuple(p)], fill=(255, 150, 40), width=6); d.text((p[0] - 60, p[1] + 14), t, fill="white", font=small, stroke_width=3, stroke_fill=(30, 40, 45))
d.text((14, 12), "N up; 5 m contours; 260 x 340 m", fill="white", font=small, stroke_width=3, stroke_fill=(30, 40, 45))
im.save("docs/levels/topside_map.jpg", quality=86); print(im.size)
