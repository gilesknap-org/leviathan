"""Lay out matched High captures. Every old frame sits directly over its replacement."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

folder = Path(sys.argv[1])
weapons = [('rivet_gun', 'Rivet gun'), ('breacher', 'Breacher'), ('spanner', 'Spanner')]
sizes = ['1920x1080', '3840x2160']
w, h = 1260, 752
left, gap, band = 172, 12, 88
width = left + 3 * (w + gap)
height = 124 + 10 * (band + 2 * (h + gap))
sheet = Image.new('RGB', (width, height), '#101519')
draw = ImageDraw.Draw(sheet)


def label(x, y, text, size=33, color='#eee8db', bold=False):
    font = ImageFont.truetype('DejaVuSans' + ('-Bold' if bold else '') + '.ttf', size)
    draw.text((x, y), text, fill=color, font=font)


def photo(side, size, id_, aim, lamp):
    src = folder / side / size / f'{id_}_{aim}_{lamp}.jpg'
    with Image.open(src) as original:
        assert original.size == tuple(map(int, size.split('x'))), src
        sw, sh = original.size
        # Bounds stay identical for both sides of each comparison.
        offset, span = {("rivet_gun", 0): (.375, .50), ("rivet_gun", 1): (.45, .43),
                        ("breacher", 0): (.34, .53), ("breacher", 1): (.085, .61)}.get((id_, aim), (.355, .56))
        crop = original.crop((round(sw * offset), round(sh - h * sw * span / w), round(sw * (offset+span)), sh))
        return crop.resize((w, h), Image.Resampling.LANCZOS)


label(left, 26, 'STATION NINE     /     FIRST PERSON', 54, bold=True)
label(left + 1290, 40, 'High     •     fixed idle frame     •     aim input leaves the spanner at the hip', 37)
y = 124
for size in sizes:
    for aim in (0, 1):
        for lamp in (0, 1):
            for i, (_, name) in enumerate(weapons):
                x = left + (w + gap) * i
                label(x, y + 21, name, 36, bold=True)
                state = ('AIM HELD' if aim else 'HIP') + '     /     LAMP ' + ('ON' if lamp else 'OFF')
                label(x + 378, y + 21, size.replace('x', ' × ') + '     /     ' + state, 34, '#e8b568', True)
            y += band
            for side in ('old', 'new'):
                label(22, y + h//2 - 22, side.upper(), 36, '#e8b568' if side == 'new' else '#afc5c9', True)
                for i, (item, _) in enumerate(weapons):
                    sheet.paste(photo(side, size, item, aim, lamp), (left + i*(w+gap), y))
                y += h + gap

details = [
    [('rivet_gun', 0, 2610, 1697, 'Pressure gauge'), ('breacher', 0, 2500, 1632, 'Action'),
     ('spanner', 0, 2350, 1217, 'Jaw')],
    [('rivet_gun', 1, 2610, 1892, 'Barrel'), ('breacher', 1, 1305, 1872, 'Sleeve'),
     ('spanner', 0, 2660, 1892, 'Glove')],
]
for row in details:
    for col, (_, _, _, _, title) in enumerate(row):
        label(left + col*(w+gap), y+24, '4K   /   1:1     ' + title, 36, '#e8b568', True)
    y += band
    for side in ('old', 'new'):
        label(22, y+h//2-22, side.upper(), 36, '#e8b568' if side=='new' else '#afc5c9', True)
        for col, (item, aim, cx, cy, _) in enumerate(row):
            with Image.open(folder / side / sizes[-1] / f'{item}_{aim}_1.jpg') as frame:
                x0, y0 = min(cx-w//2, frame.width-w), min(cy-h//2, frame.height-h)
                sheet.paste(frame.crop((x0, y0, x0+w, y0+h)), (left + col*(w+gap), y))
        y += h + gap
assert y == height
sheet.save(folder / 'sheet_hands.jpg', quality=96, subsampling=0)
