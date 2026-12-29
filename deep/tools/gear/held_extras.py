"""Show matching uncropped High frames of the borrowed items and bare arms."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

root = Path(sys.argv[1])
column = 1680
height = 945
band = 88
margin = 20
font = ImageFont.truetype("DejaVuSans-Bold.ttf", 44)
poses = [('arc_lance_0', 'Arc lance'), ('arc_lance_1', 'Arc lance, aimed'), ('grapple_0', 'Grapple'),
         ('injector_0', 'Injector'), ('flare_0', 'Flare'), ('arms_0', 'Reaching')]
size = sys.argv[2] if len(sys.argv) > 2 else '1920x1080'
for side in ('old', 'new'):
    log = (root / side / size / 'log.txt').read_text(errors='replace').splitlines()
    positions = [line for line in log if line.startswith('POSE ')]
    assert len(positions) == len(poses)
    if side == 'old':
        original = positions
    else:
        assert positions == original, (positions, original)
        materials = [line for line in log if line.startswith('MATERIAL ')]
        assert len(materials) == 9 and all(line.count('res://models/gear/wear/') == 2 for line in materials)
sheet = Image.new('RGB', (3 * column + margin * 4, 2 * (band + 2 * (height + margin))), '#101519')
draw = ImageDraw.Draw(sheet)
for i, (pose, title) in enumerate(poses):
    x = margin + i % 3 * (column + margin)
    y = i // 3 * (band + 2 * (height + margin))
    draw.text((x, y + 15), title, font=font, fill='#eee8db')
    draw.text((x + 680, y + 15), f'{size}     /     HIGH     /     LAMP ON', font=font, fill='#e8b568')
    for row, side in enumerate(('old', 'new')):
        top = y + band + row * (height + margin)
        with Image.open(root / side / size / (pose + '_1.jpg')) as image:
            assert image.size == tuple(map(int, size.split('x')))
            sheet.paste(image.resize((column, height), Image.Resampling.LANCZOS), (x, top))
        draw.text((x + 28, top + 18), side.upper(), font=font, fill='#f7efdf', stroke_width=3, stroke_fill='#161616')
sheet.save(root / f'other_{size}.jpg', quality=96, subsampling=0)
