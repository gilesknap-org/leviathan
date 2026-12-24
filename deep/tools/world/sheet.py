"""Contact sheet of rendered views: sheet.py <level> <out.jpg> [columns] [pattern]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw
src = Path(__file__).parent / ".tools/build" / sys.argv[1] / "views"
cols = int(sys.argv[3]) if len(sys.argv) > 3 else 2
files = sorted(p for p in src.glob("*.png") if len(sys.argv) < 5 or any(w in p.stem for w in sys.argv[4].split(",")))
w = 1600 // cols if cols > 1 else 1400
h = w * 9 // 16
im = Image.new("RGB", (w * cols, h * ((len(files) - 1) // cols + 1)))
d = ImageDraw.Draw(im)
for i, f in enumerate(files):
    x, y = i % cols * w, i // cols * h
    im.paste(Image.open(f).convert("RGB").resize((w, h), Image.LANCZOS), (x, y)); d.text((x + 6, y + 4), f.stem, fill="yellow")
im.save(sys.argv[2], quality=88)
