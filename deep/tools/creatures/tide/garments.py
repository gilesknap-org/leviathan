"""Compare two sets of leg colours using the full meter camera plates."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
import sys

before, after, output = map(Path, sys.argv[1:])
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 23)
sheet = Image.new("RGB", (4*380, 2*616), (20, 23, 26))
paint = ImageDraw.Draw(sheet)
for row, (cut, name) in enumerate([(2, "Denim"), (9, "Petrol")]):
    for view, angle in enumerate([0, 180]):
        for column, (folder, label) in enumerate([(before, "film"), (after, "revised")]):
            x = (2*view+column)*380
            y = row*616
            paint.text((x+15, y+12), f"{name}    /    {label}", fill=(238, 229, 204), font=font)
            picture = Image.open(folder / f"canteen_{angle}_2_1_{cut}.jpg")
            assert picture.size == (380, 560)
            sheet.paste(picture, (x, y+56))
sheet.save(output, quality=97, subsampling=0)
