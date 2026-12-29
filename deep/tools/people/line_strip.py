"""Draw eight samples of each recorded line from the 'kettle line' survey."""
import sys
from pathlib import Path
from PIL import Image, ImageFont, ImageDraw

source, out = map(Path, sys.argv[1:3])
sheet = Image.new("RGB", (8*443, 2*560), "#10191e")
draw = ImageDraw.Draw(sheet)
font = ImageFont.truetype("DejaVuSans.ttf", 25)
for row, (who, line) in enumerate((("Olwen", "ket_03"), ("Kit", "kit_03"))):
    y = row*560
    draw.text((10,y+2), f"{who}    /    {line}     ·     0.25 seconds between frames", font=font, fill="#ffb374")
    for i in range(8):
        with Image.open(source / f"{line}_{i:02d}.jpg") as img:
            patch = img.crop((1702,828,2138,1334))
            sheet.paste(patch,(i*443,y+41))
sheet.save(out,quality=95,subsampling=0)
