"""From deep, tools/run.sh python python3 tools/creatures/detail_sheets.py <before> <after> <out> [point]."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

before, after, out = map(Path, sys.argv[1:4])
out.mkdir(exist_ok=True, parents=True)
font = ImageFont.truetype("DejaVuSans.ttf", 19)
title_font = ImageFont.truetype("DejaVuSans.ttf", 28)
points = {
    "wounds": ("Rivet", "Spanner", "Shell fracture", "Blast", "Burn"),
    "material": ("Miner", "Rider", "Shell", "Sac"),
    "impact": ("Cloth  ·  70 ms", "Cloth  ·  180 ms", "Floor  ·  750 ms",
               "Shell  ·  70 ms", "Shell  ·  180 ms", "Floor  ·  750 ms"),
}
files = {"wounds": ["rivet", "melee", "crack", "blast", "fire"],
         "material": ["front", "back", "shell", "sac"],
         "impact": ["dust", "dust", "dust", "chips", "chips", "chips"]}

for point in sys.argv[4:] or points:
    w, h = {"wounds": (500, 402), "material": (720, 750), "impact": (540, 466)}[point]
    width = (w + 4) * len(files[point])
    sheet = Image.new("RGB", (width, 68 + (h + 36) * 8), "#101718")
    draw = ImageDraw.Draw(sheet)
    draw.text((9, 9), f"Station Nine    /    {point.capitalize()}     ·     4K High    ·    fixed camera",
              font=title_font, fill="#dfeada")
    for col, label in enumerate(points[point]):
        draw.text((col * (w + 4) + 9, 46), label, font=font, fill="#d4b17c")
    row = 0
    for scene in ["studio", "room"]:
        for distance in ["2.5", "6.0"]:
            for folder in [before, after]:
                name = "Workshop + lamp" if scene == "room" else "Studio"
                pos = 68 + row * (h + 36)
                text = f"{name}    /    {distance} m    /    " + ("Round 1" if folder == before else "Round 2")
                draw.text((9, pos + 6), text, font=font, fill="#cfdede")
                for i, which in enumerate(files[point]):
                    suffix = ["_3", "_9", "_floor"][i % 3] if point == "impact" else ""
                    mode = "impacts" if suffix else "detail"
                    with Image.open(folder / mode / f"{scene}_{which}_{distance}{suffix}.jpg") as src:
                        # 1:1 centre crops for mark legibility. Larger subjects
                        # and wide spray use a common reduction in both builds.
                        zoom = 1 if point == "wounds" else 1.9 if point == "material" else 1.65
                        x, y = src.width // 2, src.height // 2
                        a, b = int(w * zoom / 2), int(h * zoom / 2)
                        patch = src.crop((x - a, y - b, x + a, y + b))
                        sheet.paste(patch.resize((w, h), Image.Resampling.LANCZOS), (i * (w + 4), pos + 33))
                row += 1
    sheet.save(out / (point + ".jpg"), quality=95, subsampling=0)
