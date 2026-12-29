"""Match two tests/powder.gd output directories, retaining the full frame."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

old, new, output = map(Path, sys.argv[1:4])
last = "last" in sys.argv[4:]
detail = last or "detail" in sys.argv[4:]
w, h = (1024, 576) if last else (768, 432) if detail else (416, 234)
margin, header = 96, 96
step = 2 * h + 62
items = [("metal", "01   Steel"), ("stone", "02   Concrete"), ("wood", "03   Timber"),
         ("water", "04   Water"), ("flesh", "05   Flesh"), ("rivet_gun", "06   Rivet gun"),
         ("breacher", "07   Breacher")]
if detail:
    items[4:] = [("host", "05   Miner"), ("skitter", "06   Skitter"), ("spitter", "07   Spitter"),
                 ("rivet_gun", "08   Rivet gun"), ("breacher", "09   Breacher")]
if last:
    items = items[3:7] + [("rivet_gun", "08   Smoke   /   five aimed rivets"),
                          ("breacher", "09   Smoke   /   two aimed shells")]
columns = 4 if detail else 8
sheet = Image.new("RGB", (margin + columns * (w + 3) + 12, header + step * len(items) + 12), "#10171d")
draw = ImageDraw.Draw(sheet)
title, label, time = [ImageFont.truetype("DejaVuSans.ttf", size) for size in (36, 25, 20)]
draw.text((22, 10), "STATION NINE    /    Gunfire", fill="#eceee7", font=title)
draw.text((22, 59), "Arena    •    3840 × 2160 High    •    60 frames/s    •    Times from the shot    •    Same light, lens and seed",
          fill="#9aa9b5", font=time)
for row, (name, display) in enumerate(items):
    y = header + row * step
    draw.text((20, y + 8), display, fill="#efc683", font=label)
    frames = (0, 1, 2, 4, 7, 11, 16, 25) if row < 5 else (0, 1, 2, 3, 5, 9, 15, 24)
    if detail:
        frames = (0, 2, 5, 15)
    for i, frame in enumerate(frames):
        x = margin + (w + 3) * i
        moment = f"{round(frame / 0.06)} ms"
        if last and row >= 4:
            moment = ("First shot", "First + 83 ms", "Last + 83 ms", "Last + 200 ms")[i]
        draw.text((x + w - 12, y + 23), moment, fill="#a5b6bd", font=time, anchor="rm")
        for j, folder in enumerate((old, new)):
            top = y + 47 + (h + 3) * j
            if i == 0:
                draw.text((16, top + h // 2), ("OLD", "NEW")[j], font=time, fill=("#98a5ae", "#efc683")[j])
            with Image.open(folder / f"{name}_{i}.jpg") as pic:
                sheet.paste(pic.resize((w, h), Image.Resampling.LANCZOS), (x, top))
sheet.save(output, quality=95, subsampling=0)
