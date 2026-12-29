"""Compare the same 1 m frames. Run with run.sh python python3 portrait_pair.py OLD NEW OUT.jpg who ..."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

old, new, out = map(Path, sys.argv[1:4])
ids = sys.argv[4:]
w, h = 750, 830
title = ImageFont.truetype("DejaVuSans.ttf", 30)
sheet = Image.new("RGB", (4 * (w + 6), (h + 62) * len(ids)), "#10191e")
draw = ImageDraw.Draw(sheet)
for row, who in enumerate(ids):
    for col in range(4):
        base = (old, new)[col%2]
        with Image.open(base / f"{who}_1_{col//2}.jpg") as image:
            x, y = col*(w+6), row*(h+62)
            span = 1.5 if who in ("tully", "marlow", "moss") else 1
            a, b = int(w*span/2), int(h*span/2)
            face = image.crop((1920-a, 1080-b, 1920+a, 1080+b))
            sheet.paste(face.resize((w,h), Image.Resampling.LANCZOS), (x,y+52))
            name = "LATER  /  Dr Vance" if who=="vance" else who.capitalize()
            label = "New" if col%2 else "Old"
            lamp = "on" if col//2 else "off"
            draw.text((x+10,y+5), f"{name}    /    1 m    /    {label}    /    lamp {lamp}", font=title,
                      fill="#ffb374" if col%2 else "#d5e2e8")
sheet.save(out, quality=96, subsampling=0)
