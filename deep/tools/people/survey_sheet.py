"""Compose labelled centre crops of the in-game portraits.
Run with tools/run.sh python python3 tools/people/survey_sheet.py SOURCE OUTPUT.jpg CAST...
"""
import sys
from pathlib import Path
from PIL import Image, ImageFont, ImageDraw

source, out = map(Path, sys.argv[1:3])
people = sys.argv[3:]
font = ImageFont.truetype('DejaVuSans.ttf', 24)
large = ImageFont.truetype('DejaVuSans.ttf', 34)
w, h, gap = 690, 755, 6
canvas = Image.new("RGB", (4 * (w + gap) - gap, 112 + (h + 51) * len(people)), "#10191e")
draw = ImageDraw.Draw(canvas)
label = "LATER    /    " if "vance" in people else ""
draw.text((15, 8), f"{label}Station Nine    /    Cast     ·     4K High     ·     lamp off and on", font=large, fill="#f2e4d2")
for col in range(4):
    draw.text((col * (w+gap) + 16, 67), f"{1 + col // 2} m     /     lamp " + ("on" if col % 2 else "off"), font=font, fill="#ffb374")
for row, who in enumerate(people):
    y = 112 + row * (h + 51)
    label = {"vance": "Dr Iri Vance", "lamb": "Mr Lamb", "dobbs": "Mr Dobbs"}.get(who, who.capitalize())
    place = {"vance": "Laboratory", "dunmore": "Workings"}.get(who, "Kettle")
    draw.text((16, y), f"{label}    /    {place}", font=font, fill="#d5e2e8")
    for col in range(4):
        with Image.open(source / f"{who}_{1+col//2}_{col%2}.jpg") as image:
            assert image.size == (3840, 2160)
            size = 1.50 if who in ('marlow','moss','tully','dunmore') else 1.0
            a, b = int(w*size/2), int(h*size/2)
            frame = image.crop((1920-a,1080-b,1920+a,1080+b))
            canvas.paste(frame.resize((w,h),Image.Resampling.LANCZOS), (col*(w+gap),y+39))
out.parent.mkdir(exist_ok=True, parents=True)
canvas.save(out, quality=95, subsampling=0)
