"""Pair eight 4K cutscene frames. Arguments: scene directory, output.jpg."""
import re
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root, out = map(Path, sys.argv[1:])
name = {"cs_lab": "LATER    /    Laboratory", "cs_kettle": "Kettle"}[root.name]
font = ImageFont.truetype("DejaVuSans.ttf", 25)
title = ImageFont.truetype("DejaVuSans.ttf", 32)
w, h, pad = 816, 459, 8
canvas = Image.new("RGB", (4*(w+pad)+pad, 76+4*(h+52)), "#10191e")
draw = ImageDraw.Draw(canvas)
draw.text((20, 14), f"Station Nine    /    {name}    ·    4K High    ·    both divers", font=title, fill="#f2e4d2")
for version, subdir in enumerate(("original", "revised")):
    frames = root / subdir
    lines = (frames / "cut.log").read_text()
    times = {int(n): t for t, n in re.findall(r"([\d.]+)  FRAME (\d+)", lines)}
    for i in range(8):
        x = (i%4)*(w+pad)+pad
        y = 72+(2*(i//4)+version)*(h+52)
        with Image.open(frames / f"f_{i:02d}.png") as image:
            assert image.size == (3840, 2160)
            canvas.paste(image.resize((w,h),Image.Resampling.LANCZOS), (x,y+40))
        draw.text((x+8,y), f"{subdir.capitalize()}     /     {times[i]} s", font=font,
                  fill="#ffb374" if version else "#d5e2e8")
canvas.save(out, quality=95, subsampling=0)
