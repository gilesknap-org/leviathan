"""Measure visible area and amber pixels on paired native-resolution fight shots.

The second pass colours the nearest visible surface by dominant bind. This is
a screen-space check of contrast and cover, not a substitute for hit traces.
"""

import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

out = Path(sys.argv[1])
root = out / "raw" / sys.argv[2]
colours = {"abdomen": 5, "bags": 1, "head": 2, "crop": 3, "chest": 6}
scenes = [
    ("idle_55", "Abdomen   /   55°", ["abdomen"]),
    ("idle_90", "Abdomen   /   90°", ["abdomen"]),
    ("idle_148", "Abdomen   /   148°", ["abdomen"]),
    ("idle_14", "Throat   /   14°", ["head", "crop"]),
    ("idle_0", "Chest and bags   /   0°", ["chest", "bags"]),
    ("roar_0", "Phase change", ["head", "crop"]),
    ("spit_0", "Acid release", ["head", "crop"]),
    ("stagger_0", "Last bag gone", ["head"]),
]


def font(n):
    return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", n)


w, h = 940, 508
sheet = Image.new("RGB", (2 * w + 60, (h + 73) * len(scenes) + 127), "#101620")
pen = ImageDraw.Draw(sheet)
pen.text((20, 16), "LATER    /    BROOD MOTHER    /    FIFTEEN METRES", "#f2c675", font(25))
pen.text((20, 54), "Original and rebuilt at the same scale", "#e6e2dd", font(40))
for i, (name, label, parts) in enumerate(scenes):
    frames = []
    boxes = []
    for ver in ["old", "new"]:
        pic = Image.open(root / f"lit_{name}_{ver}.jpg")
        frames.append(pic)
        # Account for the native High tonemapper moving secondary colours towards white.
        channels = np.array(Image.open(root / f"id_{name}_{ver}.jpg")) > np.array([190, 179, 168], dtype="u1")
        code = 4 * channels[:, :, 0].astype("u1") + 2 * channels[:, :, 1].astype("u1") + channels[:, :, 2]
        rgb = np.asarray(pic)
        for part, key in colours.items():
            mask = code == key
            if not mask.any():
                continue
            y, x = np.nonzero(mask)
            if part in parts:
                boxes.append((*np.percentile(x, [0.5, 99.5]), *np.percentile(y, [0.5, 99.5])))
            r, g, b = rgb[mask].T.astype("i2")
            glow = (r >= 122) & (g >= 42) & (r >= b * 1.6) & (r >= g * 1.2)
            print(
                name,
                ver,
                part,
                "area",
                len(r),
                "lit",
                glow.sum(),
                "luma",
                round((0.213 * r + 0.715 * g + 0.072 * b).mean(), 1),
                "bounds",
                x.max() - x.min() + 1,
                y.max() - y.min() + 1,
            )
    x0, y0 = np.min(np.array(boxes)[:, [0, 2]], axis=0)
    x1, y1 = np.max(np.array(boxes)[:, [1, 3]], axis=0)
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    scale = max((x1 - x0) / w, (y1 - y0) / h) * 1.18
    box = (cx - w * scale / 2, cy - h * scale / 2, cx + w * scale / 2, cy + h * scale / 2)
    top = 114 + (h + 73) * i
    for j, frame in enumerate(frames):
        x = 20 + j * (w + 20)
        pen.text((x, top + 4), ("REBUILT" if j else "ORIGINAL") + "   /   " + label, "#f2c675" if j else "#e6e2dd", font(26))
        sheet.paste(frame.crop(box).resize((w, h), Image.Resampling.LANCZOS), (x, top + 48))
sheet.save(out / "targets_brood.jpg", quality=95, subsampling=0)
sheet.thumbnail((1030, 2430))
sheet.save(out / "raw" / "targets_brood.jpg", quality=94)
