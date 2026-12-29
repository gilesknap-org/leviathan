"""Final sleeve, receiver, spanner and grapple check in the original 1080p pixels."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

root = Path(sys.argv[1])
size = "1920x1080"
w, h, gap, band = 1280, 744, 16, 81
rows = [
    ('Breacher    /    aimed', root, 'breacher_1_1', 0),
    ('Spanner', root, 'spanner_0_1', 640),
    ('Grapple', root / 'other', 'grapple_0_1', 96),
]
sheet = Image.new('RGB', (2*w+3*gap, 3*(band+h+gap)), '#11181c')
draw = ImageDraw.Draw(sheet)
font = ImageFont.truetype('DejaVuSans-Bold.ttf', 33)
note = ImageFont.truetype('DejaVuSans.ttf', 30)
for i, (label, folder, filename, x) in enumerate(rows):
    y = i * (h + band + gap)
    for j, version in enumerate(('old', 'new')):
        left = gap + j * (w + gap)
        ink = '#e8b568' if j else '#adc5c9'
        draw.text((left, y+21), version.upper(), font=font, fill=ink)
        draw.text((left+156, y+21), label, font=font, fill='#ece7d9')
        draw.text((left+w-12, y+22), '1080p    /    High    /    lamp on    /    1:1', font=note, fill=ink, anchor='ra')
        with Image.open(folder / version / size / (filename + '.jpg')) as image:
            assert image.size == (1920, 1080)
            sheet.paste(image.crop((x, 1080-h, x+w, 1080)), (left, y+band))
            if i == 0:
                for name, box in [('elbow', (75,966,445,1077)), ('folds', (558,865,740,1039)),
                                  ('forearm', (718,759,812,851))]:
                    patch = image.crop(box).convert('L')
                    mean = sum(k*n for k,n in enumerate(patch.histogram())) / (patch.width*patch.height)
                    print(f'{version} {name} mean luma {mean:.1f}')
sheet.save(root / 'sheet_finish.jpg', quality=97, subsampling=0)
