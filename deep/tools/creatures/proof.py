"""Pair untouched frames from portrait.gd. Run with tools/run.sh python python3 proof.py ID FOLDER.
FOLDER/ID/{old,new} hold the two runs. Every crop is the same on both sides.
"""
import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

BG = "#101619"
FG = "#e4e9e7"
GOLD = "#ecb86c"
FONT = "DejaVuSans"
CLIPS = ("walk", "run", "attack_a", "hit", "death_a")


def text(sheet, xy, line, size=24, color=FG, bold=False):
    font = ImageFont.truetype(FONT + ("-Bold" if bold else "") + ".ttf", size)
    ImageDraw.Draw(sheet).text(xy, line, font=font, fill=color, anchor="lm")


def detail(sheet, path, x, y, w, h, zoom=1., cy=.5, cx=.5):
    with Image.open(path) as source:
        sw, sh = source.size
        scale = min(sw/w, sh/h)/zoom
        cx, cy = min(sw-w*scale/2, max(w*scale/2, sw*cx)), min(sh-h*scale/2, max(h*scale/2, sh*cy))
        box = (cx-w*scale/2, cy-h*scale/2, cx+w*scale/2, cy+h*scale/2)
        sheet.paste(source.resize((w, h), Image.Resampling.LANCZOS, box), (x, y))


def proof(name, root, sites):
    small = name == "skitter"
    # 2-up plates. Retain the uncropped distances and motion frames beside the sheet.
    w, gap, pad = 1520, 32, 56
    plate = Image.new("RGB", (2*(w+pad)+gap, 4560), BG)
    text(plate, (pad, 54), "STATION NINE    /    " + name.upper(), 35, GOLD, True)
    text(plate, (pad, 100), "4K    •    HIGH    /    MATCHED CAMERA AND LIGHT", 21)
    for side, folder in enumerate(("old", "new")):
        base = root/name/folder
        x = pad + side*(w+gap)
        y = 161
        text(plate, (x, y), "01    ORIGINAL" if side == 0 else "02    NEW SKIN", 27, FG, True)
        y += 36
        detail(plate, base/"studio_1_040.jpg", x, y, w, 830, 1.22 if small else 1.46, .62 if small else .39)
        y += 875
        if small:
            text(plate, (x, y), "DETAIL     /     MANDIBLES    •    VENTRAL SAC", 21, GOLD)
            for i, angle in enumerate(("000", "180")):
                detail(plate, base/f"studio_1_{angle}.jpg", x+i*765, y+30, 755, 446, 4.08, .644)
        else:
            text(plate, (x, y), "DETAIL     /     MINER    •    PARASITE", 21, GOLD)
            detail(plate, base/"studio_1_000.jpg", x, y+30, 755, 446, 2.48, .321, .465)
            detail(plate, base/"studio_1_180.jpg", x+765, y+30, 755, 446, 2.04, .519, .536)
        y += 515
        text(plate, (x, y), "STUDIO     /     FRONT    •    FLANK    •    BACK", 21, GOLD)
        y += 30
        for i, angle in enumerate(("000", "090", "180")):
            detail(plate, base/f"studio_{'1' if small else '2.5'}_{angle}.jpg", x + 510*i, y, 500, 325 if small else 435, 1.08 if small else 1.46, .60 if small else .5)
        y += 365 if small else 472
        text(plate, (x, y), "DISTANCE     /     2.5 M    •    6 M    •    15 M     /     SAME CENTRAL CROP", 21, GOLD)
        y += 30
        for i, dist in enumerate(("2.5", "6", "15")):
            detail(plate, base/f"studio_{dist}_040.jpg", x + 510*i, y, 500, 340, 2.2 if small else 1.28)
        y += 384
        text(plate, (x,y), "ON SITE     /     " + "    •    ".join(s.upper() for s in sites) + "     /     LAMP OFF THEN ON", 21, GOLD)
        y += 30
        for i, site in enumerate(sites):
            for j, light in enumerate(("dark","lit")):
                detail(plate, base/f"{site}_{light}.jpg", x + 510*i, y + 435*j, 500, 425, 2.25 if small else 1.32)
        y += 887
        for clip in CLIPS:
            text(plate, (x,y), clip.upper().split("_")[0], 19, GOLD)
            y += 22
            for frame in range(8):
                detail(plate, base/f"{clip}_{frame}.jpg", x + frame*191, y, 183, 158, 1.17 if small else 1.01)
            y += 187
    plate.crop((0,0,plate.width,y+16)).save(root/f"sheet_{name}.jpg", quality=95, subsampling=0)



def six(name, root):
    """Identical centre crops of two 4K frames made from six metres."""
    size = (1280,756)
    result = Image.new("RGB", (2648,1714), BG)
    for i, folder in enumerate(("old6","new6")):
        base = root/name/folder
        x = 32+i*1304
        text(result,(x,45),name.upper() + "    /    " + ("ORIGINAL" if not i else "NEW SKIN"),30,GOLD,True)
        for j, light in enumerate(("dark","lit")):
            y = 94+j*802
            text(result,(x,y),"CANTEEN    /    6 M    /    LAMP " + ("OFF" if not j else "ON") + "    /    1:1 CROP",21)
            with Image.open(base/f"canteen_{light}.jpg") as im:
                assert im.size == (3840,2160)
                result.paste(im.crop((1280,702,2560,1458)),(x,y+24))
    result.save(root/f"canteen_6m_{name}.jpg",quality=96,subsampling=0)

if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("id")
    ap.add_argument("root", type=Path)
    ap.add_argument("--sites", nargs=3, default=["canteen","shop","pump"])
    ap.add_argument("--six", action="store_true")
    args = ap.parse_args()
    if args.six:
        six(args.id, args.root)
    else:
        proof(args.id, args.root, args.sites)
