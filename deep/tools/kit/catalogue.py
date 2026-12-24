"""Write deep/docs/KIT.md and the thumbnail sheets from the catalogues and rendered thumbnails.
venv/bin/python catalogue.py <thumbs dir>"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

DEEP = Path(__file__).resolve().parents[2]
thumbs = Path(sys.argv[1])
art = DEEP / "docs/art"
art.mkdir(parents=True, exist_ok=True)
font = ImageFont.load_default(17)
COLS, S = 6, 256
md = [(Path(__file__).parent / "KIT.head.md").read_text()]
for folder, title in (("kit", "Kit"), ("props", "Props")):
    f = DEEP / "game/models" / folder / "catalogue.json"
    if not f.exists():
        continue
    data = json.loads(f.read_text())
    items = [n for n in data if (thumbs / folder / f"{n}.png").exists()]
    md.append(f"\n## {title}\n\n`res://models/{folder}/<name>.glb`. Size is width x height x depth in metres (X, Y, Z).\n")
    per = COLS * 6
    for k in range(0, len(items), per):
        part = items[k:k + per]
        im = Image.new("RGB", (COLS * S, -(-len(part) // COLS) * (S + 22)), (24, 27, 30))
        d = ImageDraw.Draw(im)
        for i, n in enumerate(part):
            x, y = i % COLS * S, i // COLS * (S + 22)
            im.paste(Image.open(thumbs / folder / f"{n}.png").convert("RGB").resize((S, S), Image.LANCZOS), (x, y))
            d.text((x + 6, y + S + 1), n, font=font, fill=(235, 230, 214))
        name = f"{folder}_sheet_{k // per + 1}.jpg"
        im.save(art / name, quality=85)
        md.append(f"![{title} sheet {k // per + 1}](art/{name})\n")
    md.append("\n| Name | Size | Origin | Sockets, nodes and motion | Tris | Use |\n| --- | --- | --- | --- | --- | --- |")
    for n, v in data.items():
        nodes = [x for x in v["nodes"] if x != n]
        sock = v["sockets"] + (("; " if v["sockets"] else "") + "nodes " + ", ".join(f"`{x}`" for x in nodes) if nodes else "")
        md.append(f"| `{n}` | {' x '.join(f'{c:g}' for c in v['size'])} | {v['origin']} | {sock} | {v['tris']} | {' '.join(v['use'].split())} |")
    md.append("")
for p in sorted(art.glob("kit_test_*.jpg")):
    if "## Fit test" not in md:
        md.append("## Fit test\n\nBuilt by `assemble.py` from the exported files only. The figure is 1.8 m.\n") if not any("Fit test" in m for m in md) else None
    md.append(f"![{p.stem}](art/{p.name})\n")
(DEEP / "docs/KIT.md").write_text("\n".join(md).rstrip() + "\n")
print("KIT.md written")
