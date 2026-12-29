"""From deep, tools/run.sh python python3 tools/creatures/arena_sheet.py <main> <combined> <output.jpg>.

The timing log for each input sits beside the folder with a .log suffix.
"""
from pathlib import Path
import re
import sys

from PIL import Image, ImageDraw, ImageFont


def timings(folder):
    data = {}
    for block in Path(str(folder) + ".log").read_text().split("SAMPLE ")[1:]:
        sample = block.splitlines()[0]
        gpu, cpu, frame, update = [float(s) for s in re.findall("MS median ([0-9.]+)", block)]
        data[sample.split()[0]] = gpu, cpu, frame, update, float(sample.split()[-1])
    return data


before, after, out = map(Path, sys.argv[1:4])
w, h = 1344, 756
im = Image.new("RGB", (2 * w + 6, 92 + 5 * (h + 52)), "#12171b")
font = ImageFont.truetype("DejaVuSans.ttf", 22)
heading = ImageFont.truetype("DejaVuSans.ttf", 32)
draw = ImageDraw.Draw(im)
draw.text((12, 6), "LATER    /    Station Nine     ·     Largest final wave with two survivors     ·     4K High",
          font=heading, fill="#f2f4ee")
for col, folder in enumerate([before, after]):
    results = timings(folder)
    x = col * (w + 6)
    draw.text((x + 12, 53), "Main" if not col else "Main with art/engine", font=font, fill="#d6aa7d")
    for row, key in enumerate(["studio_2.5", "studio_6.0", "room_2.5", "room_6.0", "live"]):
        y = 92 + row * (h + 52)
        gpu, cpu, frame, update, pose = results[key]
        name = key.replace("studio_", "Studio  ").replace("room_", "Hall + lamp  ") + " m"
        if key == "live":
            name = "Hall + lamp   /   AI active"
        caption = (f"{name}    GPU {gpu:.2f} ms   render CPU {cpu:.2f} ms    "
                   f"update {update:.2f} ms   frame {frame:.2f} ms   pose {pose:.1f} µs each")
        assert draw.textlength(caption, font=font) <= w - 24, caption
        draw.text((x + 12, y + 10), caption, font=font, fill="#e7ebef")
        with Image.open(folder / (key + ".jpg")) as src:
            im.paste(src.resize((w, h), Image.Resampling.LANCZOS), (x, y + 49))
out.parent.mkdir(exist_ok=True, parents=True)
im.save(out, quality=94, subsampling=0)
