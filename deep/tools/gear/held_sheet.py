"""Lay out matched High captures. Every old frame sits directly over its replacement."""
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

folder = Path(sys.argv[1])
weapons = [('rivet_gun', 'Rivet gun'), ('breacher', 'Breacher'), ('spanner', 'Spanner')]
columns = [(item, title, aim) for item, title in weapons for aim in (0, 1)]
sizes = ['1920x1080', '3840x2160']
w, h = 880, 525
left, gap, band = 168, 10, 86
width = left + 6 * (w + gap)
height = 166 + 4 * (band + 2 * (h + gap))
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
        crop = original.crop((round(sw * .25), round(sh - h * sw * .75 / w), sw, sh))
        return crop.resize((w, h), Image.Resampling.LANCZOS)


label(left, 26, 'STATION NINE     /     FIRST PERSON', 54, bold=True)
label(left + 1450, 40, 'High     •     fixed idle frame     •     same sight line and lamp     •     aim input leaves the spanner at the hip', 36)
for i, (_, name, aim) in enumerate(columns):
    x = left + (w + gap) * i
    label(x, 115, name, 34, bold=True)
    label(x + 315, 115, 'Aim held' if aim else 'Hip', 34, '#9ab9bb')

y = 166
for size in sizes:
    for lamp in (0, 1):
        label(left, y + 21, size.replace('x', ' × ') + '      /      LAMP ' + ('ON' if lamp else 'OFF'), 36, '#e8b568', True)
        y += band
        for side in ('old', 'new'):
            label(22, y + h//2 - 22, side.upper(), 34, '#e8b568' if side == 'new' else '#afc5c9', True)
            for i, (item, _, aim) in enumerate(columns):
                sheet.paste(photo(side, size, item, aim, lamp), (left + i*(w+gap), y))
            y += h + gap
sheet.save(folder / 'sheet_hands.jpg', quality=96, subsampling=0)
