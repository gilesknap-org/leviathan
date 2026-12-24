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
DECALS = {  # name: (width in metres, use)
    "blood_splat_1": (1.2, "Impact spray on a wall."), "blood_splat_2": (1.0, "Spray thrown to one side."), "blood_pool": (1.6, "Floor pool."),
    "blood_smear_1": (1.6, "Sideways wipe on a wall."), "blood_smear_2": (1.4, "Sideways wipe, thinner."), "blood_drag": (.8, "Drag trail along the floor, top is where it leads. Repeat with a small turn."),
    "blood_drips": (.6, "Runs down a wall from the top edge."), "blood_hand_1": (.24, "Left palm."), "blood_hand_2": (.24, "Right palm, running."),
    "blood_hand_slide": (.35, "Hand sliding down."), "blood_hands_many": (1.2, "Many hands: the inside of a locked door."), "rust_streaks": (.9, "Below bolts, pipes and brackets."),
    "damp_patch": (2.0, "Water stain, ceilings and walls."), "scorch": (1.6, "Burn mark; after an explosive barrel."), "amber_seep": (.8, "Amber weeping from a crack."),
    "paint_survey": (.5, "Surveyor's level mark: the line is the level. Same orange as survey_post."), "crack": (1.6, "Fracture in concrete or rock."),
}
files = sorted((DEEP / "game/models/props/decals").glob("*.png"))
im = Image.new("RGB", (COLS * S, -(-len(files) // COLS) * (S + 22)), (24, 27, 30))
d = ImageDraw.Draw(im)
md.append("\n## Decals\n\n`res://models/props/decals/<name>.png`, straight alpha, albedo only: use them as `Decal.texture_albedo`. Blood looks fresh at roughness 0.2 and dry at 0.7.\n\n![Decals](art/decals_sheet.jpg)\n\n| Name | Suggested size (m) | Use |\n| --- | --- | --- |")
for i, f in enumerate(files):
    a = Image.open(f).convert("RGBA")
    w, use = DECALS[f.stem]
    md.append(f"| `{f.stem}` | {w:g} x {w * a.height / a.width:g} | {use} |")
    a.thumbnail((S - 12, S - 12))
    x, y = i % COLS * S, i // COLS * (S + 22)
    im.paste((166, 160, 146), (x + 3, y + 3, x + S - 3, y + S - 3))
    im.paste(a, (x + (S - a.width) // 2, y + (S - a.height) // 2), a)
    d.text((x + 6, y + S + 1), f.stem, font=font, fill=(235, 230, 214))
im.save(art / "decals_sheet.jpg", quality=85)
md.append("\n## Fit test\n\nBuilt by `assemble.py` from the exported files only, lit with Cycles. The figure is 1.8 m.\n")
for p in sorted(art.glob("kit_test_*.jpg")):
    md.append(f"![{p.stem}](art/{p.name})\n")
(DEEP / "docs/KIT.md").write_text("\n".join(md).rstrip() + "\n")
print("KIT.md written")
