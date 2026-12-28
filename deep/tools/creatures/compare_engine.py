"""Assemble the matching 4K frames from tests/creature_film.gd into pairs of strips.

tools/run.sh python python3 tools/creatures/compare_engine.py old_dir new_dir output_dir
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

old, new, out = map(Path, sys.argv[1:4])
out.mkdir(exist_ok=True, parents=True)
font = ImageFont.truetype("DejaVuSans.ttf", 21)


def strips(name, titles, files, width=384, trim=True):
    height = int(width * (1.05 if trim else 9 / 16))
    im = Image.new("RGB", ((width + 3) * len(files), (height + 40) * 2), "#10171a")
    draw = ImageDraw.Draw(im)
    for y, folder in enumerate((old, new)):
        for x, image in enumerate(files):
            ox, oy = x * (width + 3), y * (height + 40)
            with Image.open(folder / (image + ".jpg")) as src:
                if trim:
                    w, h = src.size
                    half = int(h / 2.1)
                    src = src.crop((w // 2 - half, 0, w // 2 + half, h))
                im.paste(src.resize((width, height), Image.Resampling.LANCZOS), (ox, oy + 38))
            draw.text((ox + 8, oy + 6), ("Original" if not y else "Revised") + "   " + titles[x], font=font, fill="#e7dad0")
    im.save(out / f"{name}.jpg", quality=94, subsampling=0)


for ground in ("stairs", "slope"):
    for action in ("walk", "run", "turn", "attack_a", "hit", "death"):
        prefix = f"{ground}_{action}"
        files = [f"{prefix}_{i}" for i in range(8)]
        if all((p / (f + ".jpg")).exists() for p in (old, new) for f in files):
            strips(prefix, [f"{ground}   {action}   {i + 1}" for i in range(8)], files)
for dist in ("1.0", "2.5", "6.0", "10.0", "15.0", "25.0"):
    angles = ("0", "45", "90", "180")
    files = [f"view_{dist}_{a}" for a in angles]
    if (new / (files[0] + ".jpg")).exists():
        strips(f"view_{dist}", [f"{dist} m   {a}°" for a in angles], files, 700, dist != "1.0")
for fight in ("CommonFight", "ShopFight", "PumpFight"):
    for kind in ("host", "skitter"):
        for dist in ("1.0", "2.5", "6.0", "15.0"):
            prefix = f"{fight}_{kind}_{dist}"
            files = [f"{prefix}_{a}_{lamp}" for a in (0, 45, 90, 180) for lamp in (0, 1)]
            if (new / (files[0] + ".jpg")).exists():
                titles = [f"{dist} m   {a}°   lamp {lamp}" for a in (0, 45, 90, 180) for lamp in ("off", "on")]
                strips(prefix, titles, files, 450, dist != "1.0")

if (new / "marks_5.jpg").exists():
    strips("marks", ["Before", "Shot", "Blow", "Blast", "Fire", "Dried, 24 s"],
           [f"marks_{i}" for i in range(6)], 510)
