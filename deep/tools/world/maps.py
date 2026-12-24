"""Annotated top-down maps, one picture per floor named with Level.floor_map()."""
import math

import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
COLOURS = {"place": (255, 255, 255), "secret": (255, 200, 60), "encounter": (255, 90, 80), "spawn": (255, 90, 80), "checkpoint": (90, 230, 140), "pickup": (110, 190, 255), "log": (220, 160, 255), "door": (255, 150, 60), "story": (240, 190, 170), "puzzle": (255, 225, 90)}
STEP = 0.25


def draw(L, folder, ppm=8):
    folder.mkdir(parents=True, exist_ok=True)
    for label, y0, y1 in L.floors:
        lo, hi = L.bounds()
        if L.marks:
            near = np.array([m["pos"] for m in L.marks if y0 - 0.5 <= m["pos"][1] <= y1 + 0.5] or [(0, 0, 0)])
            lo, hi = np.maximum(lo, near.min(0) - 16), np.minimum(hi, near.max(0) + 16)
        nx, nz, ny = int((hi[0] - lo[0]) / STEP) + 1, int((hi[2] - lo[2]) / STEP) + 1, int((y1 + 2.0 - y0) / STEP) + 1
        img = np.zeros((nz, nx, 3), np.float32) + (0.055, 0.06, 0.07)
        for bx in range(0, nx, 96):
            for bz in range(0, nz, 96):
                w, d = min(97, nx - bx), min(97, nz - bz)
                g, prop = L.sample((lo[0] + bx * STEP, y0 - STEP, lo[2] + bz * STEP), (w, ny + 1, d), STEP)
                if g is None:
                    continue
                solid = g > 0
                floor = solid[:, :-1] & ~solid[:, 1:]
                has = floor.any(1); level = np.argmax(floor, 1)
                shade = level / max(ny, 1)
                rough = np.take_along_axis(prop[3], np.minimum(level + 1, ny)[:, None, :], 1)[:, 0]
                c = np.stack([0.20 + 0.42 * shade, 0.24 + 0.40 * shade, 0.27 + 0.33 * shade], -1) * (0.65 + 0.35 * rough)[..., None]
                img[bz:bz + d, bx:bx + w][has.T] = c.transpose(1, 0, 2)[has.T]
        im = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((int(nx * STEP * ppm), int(nz * STEP * ppm)), Image.BILINEAR)
        d = ImageDraw.Draw(im, "RGBA")
        at = lambda x, z: ((x - lo[0]) * ppm, (z - lo[2]) * ppm)
        small, big = ImageFont.truetype(FONT, 13), ImageFont.truetype(FONT, 24)
        inside = lambda y: y0 - 0.6 <= y <= y1 + 0.6
        for w in L.waters:
            if y0 - 1 <= w["y"] <= y1 + 1:
                d.rectangle([*at(*w["lo"]), *at(*w["hi"])], fill=(160, 40, 30, 60) if w["kind"] == "brine" else (40, 120, 170, 60))
        for r in L.rooms:
            if inside(r["y"]):
                d.rectangle([*at(r["x0"], r["z0"]), *at(r["x1"], r["z1"])], fill=(90, 130, 135, 50), outline=(190, 220, 220, 255), width=2)
                d.text(at(r["x0"] + 0.4, r["z0"] + 0.3), r["name"], font=small, fill=(190, 230, 230))
        for q in L.puzzles:
            if inside(q["y"]):
                d.rectangle([*at(q["lo"][0], q["lo"][2]), *at(q["hi"][0], q["hi"][2])], fill=(120, 100, 30, 80), outline=(255, 225, 90, 255), width=2)
        for o in L.openings:
            if inside(o["y"]) and o["kind"] not in ("hole", "skylight"):
                w = 1.2
                a, b = ((o["x"] - w, o["z"]), (o["x"] + w, o["z"])) if o["axis"] == "x" else ((o["x"], o["z"] - w), (o["x"], o["z"] + w))
                d.line([*at(*a), *at(*b)], fill={"window": (120, 200, 255), "vent": (200, 200, 90)}.get(o["kind"], (255, 150, 60)), width=5)
        for p in L.pieces:
            if inside(p["pos"][1]) and not p["name"].startswith(("wall", "floor", "ceil", "corner")):
                x, y = at(p["pos"][0], p["pos"][2]); d.rectangle([x - 2, y - 2, x + 2, y + 2], fill=(150, 150, 140, 160))
        taken = []
        for m in L.marks:
            if not inside(m["pos"][1]):
                continue
            x, y = at(m["pos"][0], m["pos"][2]); c = COLOURS.get(m["kind"], (255, 255, 255))
            d.ellipse([x - 5, y - 5, x + 5, y + 5], fill=c, outline=(0, 0, 0))
            w = d.textlength(m["label"], font=small); ty = y - 8
            while any(abs(ty - b) < 14 and x + 8 < ex and x + 8 + w > sx for sx, ex, b in taken):
                ty += 14
            taken.append((x + 8, x + 8 + w, ty)); d.text((x + 8, ty), m["label"], font=small, fill=c, stroke_width=2, stroke_fill=(0, 0, 0))
        d.text((12, 10), f"{L.title or L.id}: {label}  (y {y0:g} to {y1:g})", font=big, fill=(255, 255, 255), stroke_width=2, stroke_fill=(0, 0, 0))
        y = im.height - 24; d.line([20, y, 20 + 10 * ppm, y], fill=(255, 255, 255), width=3); d.text((24, y - 18), "10 m, north (-Z) up", font=small, fill=(255, 255, 255))
        im.save(folder / f"{L.id}_{label.replace(' ', '_')}.png", optimize=True)
