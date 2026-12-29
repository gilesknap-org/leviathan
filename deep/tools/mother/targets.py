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


def focus(clip):
    return {
        key: np.array([float(x), float(y)])
        for key, x, y in (line.split() for line in (root / (clip + ".tsv")).read_text().splitlines())
    }


details = Image.new("RGB", (2 * w + 60, 3 * (h + 73) + 127), "#101620")
pen = ImageDraw.Draw(details)
pen.text((20, 16), "LATER    /    BROOD MOTHER    /    FIFTEEN METRES", "#f2c675", font(25))
pen.text((20, 54), "Three cues in the fight", "#e6e2dd", font(40))
for i, (clip, title, span) in enumerate(
    [("roar", "Throat gland during the roar", 549), ("stagger", "Last bag gone", 484), ("idle", "Two per side", 718)]
):
    # Camera3D returns logical coordinates in the 1920 × 1080 project viewport.
    points = {name: pos * 2 for name, pos in focus(clip).items()}
    centre = points["gul1"] if i == 0 else points["head"] if i == 1 else (points["sac_1"] + points["sac_2"]) / 2
    x, y = centre
    y -= [63, 0, 4][i]
    k = span * h / w
    box = (x - span / 2, y - k / 2, x + span / 2, y + k / 2)
    top = 114 + (h + 73) * i
    for j, ver in enumerate(["old", "new"]):
        image = Image.open(root / f"lit_{clip}_0_{ver}.jpg")
        left = 20 + j * (w + 20)
        pen.text((left, top + 4), ("REBUILT" if j else "ORIGINAL") + "   /   " + title, "#f2c675" if j else "#e6e2dd", font(26))
        details.paste(image.crop(box).resize((w, h), Image.Resampling.LANCZOS), (left, top + 48))
        if i < 2:
            radius = [48, 74][i]
            cx, cy = centre.round().astype(int)
            patch = image.crop((cx - radius, cy - radius, cx + radius, cy + radius))
            r, g, b = np.asarray(patch).astype("i2").transpose(2, 0, 1)
            yy, xx = np.ogrid[-radius:radius, -radius:radius]
            disk = xx * xx + yy * yy < radius**2
            amber = disk & (r >= 122) & (g >= 42) & (r >= b * 1.6) & (r >= g * 1.2)
            luma = 0.213 * r + 0.715 * g + 0.072 * b
            print(
                "core_" + clip,
                ver,
                "radius",
                radius,
                "area",
                amber.sum(),
                "mean luma",
                round(luma[disk].mean(), 1),
                "lit luma",
                round(luma[amber].mean(), 1) if amber.any() else 0,
            )
details.save(out / "three_brood.jpg", quality=95, subsampling=0)
details.thumbnail((1240, 1780))
details.save(out / "raw" / "three_brood.jpg", quality=95)
