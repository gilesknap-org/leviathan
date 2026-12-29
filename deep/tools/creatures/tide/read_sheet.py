"""Build a contact sheet and tables from meter.py and march_pair.py outputs.

tools/run.sh python python3 tools/creatures/tide/read_sheet.py scratch output name
"""
import csv
import shutil
import sys
from pathlib import Path
from statistics import median
from PIL import Image, ImageDraw, ImageFont

root, dest, name = sys.argv[1:]
out = Path(dest) / name
out.mkdir(parents=True, exist_ok=True)
current = Path(root) / name
rooms = ("canteen", "tunnel", "dorm", "timber", "yard")
colours = ("Original", "Ochre", "Denim", "Lichen", "Saffron", "Mustard",
           "Brick", "Sand", "Oilskin", "Petrol", "Clay")
paper = (20, 23, 26)
ink = (238, 229, 204)
font = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"


def title(img, pos, text, size=18):
    ImageDraw.Draw(img).text(pos, text, ink, font=ImageFont.truetype(font, size))


if (out / "original.jpg").exists():
    march = Image.new("RGB", (1912, 1136), paper)
    for i, (version, label) in enumerate([("original","Original"), ("fitted","Faded workwear")]):
        pic = Image.open(out / (version+".jpg"))
        assert pic.size == (1920, 1080)
        march.paste(pic.crop((482,0,1438,1080)), (i*956,56))
        title(march,(i*956+20,12),label,24)
    march.save(out / "march.jpg", quality=97, subsampling=0)

sheet = Image.new("RGB", (11*189, 4*319+42), paper)
title(sheet, (12,9), "Canteen at eight metres     /     Front then rider, lamp off then on     /     High, 1920 × 1080", 20)
for i, label in enumerate(colours):
    for j, (angle, lamp) in enumerate(((0,0), (0,1), (180,0), (180,1))):
        x, y = 189*i, 42+319*j
        title(sheet,(x+11,y+6),f"{i:02d}  {label}")
        sheet.paste(Image.open(current/f"canteen_{angle}_8_{lamp}_{i}.jpg"), (x,y+34))
sheet.save(out / "eight.jpg", quality=97, subsampling=0)
fields = ("Y","C","torso_Y","torso_C","head_Y","head_C","dE","centroid_dE")


def copy_data(folder, filename):
    path = out / filename
    shutil.copyfile(folder / "meter.csv", path)
    with path.open() as f:
        rows = list(csv.DictReader(f))
    assert len(rows) == 880
    return [r for r in rows if int(r["cut"]) != 0]


def metrics(rows):
    return [median(float(r["ratio_"+k]) for r in rows) for k in fields]


def table(by):
    lines.extend(["", "| Group | Body Y | Body C | Torso Y | Torso C | Head Y | Head C | ΔE | ΔE of medians |",
                  "|---|---:|---:|---:|---:|---:|---:|---:|---:|"])
    for label, values in by:
        lines.append("| "+label+" | "+" | ".join(f"{x*100:.1f}%" for x in values)+" |")


before = copy_data(Path(root)/"ref2", "film.csv")
after = copy_data(current, "faded.csv")
lines = ["# Aiming at the miners", "",
         "The orange miner is 100%. Y measures brightness. C measures the absolute difference from the same background pixel with the actor hidden. Each cell gives the median of matched ratios. The target is 90% for both measures and 80% for colour distance.",
         "", "## Faded workwear by room"]
table((p, metrics([r for r in after if r["room"]==p])) for p in rooms)
lines.extend(["", "## Before the change"])
table((p, metrics([r for r in before if r["room"]==p])) for p in rooms)
lines.extend(["", "## Faded workwear by person"])
table((str(i)+" "+colours[i], metrics([r for r in after if int(r["cut"])==i])) for i in range(1,11))
lines.extend(["", "## Limits", "",
             "Individual views can fall short. Counts below the target out of 800 comparisons follow, then the lowest median among the 50 person and room combinations."])
groups = [(p, i, metrics([r for r in after if r["room"]==p and int(r["cut"])==i]))
          for p in rooms for i in range(1,11)]
for j, k in enumerate(fields):
    misses = sum(float(r["ratio_"+k]) < (.9 if j<6 else .8) for r in after)
    room, who, score = min(groups, key=lambda g:g[2][j])
    unit="view" if misses==1 else "views"
    lines.append(f"- {k.replace('_',' ')} fell short in {misses} {unit}. Lowest grouped median was {score[j]*100:.1f}% for {who} in {room}.")
lines.extend(["","## Matched readings","",
    "Each room has 160 comparisons across ten looks, two orientations, two lamp settings and 2, 4, 8 and 15 m. Each man has 80 comparisons. The rear angle includes the rider. Each CSV contains the 80 original views as cut 0, plus all 800 fitted views. The identical walk sample is held at 31%.",
    "",
    "At High, 1920 × 1080, the test camera aims at the body centre. Its near plane moves forward to 1.1 m before the mark to clear intervening scenery. Water, fog, shadows and the room remain. The measurement uses high quality JPEG crops with the nearest crop resampled to 560 pixels high. One pixel is eroded off each flat identification matte. The torso window spans 23–53% of projected height about the centreline. The head window covers the upper 23% on axis, including the skull growth and a little shoulder. Neither window distinguishes overlapping anatomy.",
    "",
    "For each window and whole silhouette the raw values are median display luma (0.299 R + 0.587 G + 0.114 B) and median absolute luma difference. They measure brightness and separation, without modelling peripheral vision or colour blindness.",
    "", "ΔE is the median CIE76 distance from body pixels to the median colour of a narrow background ring outside that silhouette. The square ring extends from 1.2% (at least two pixels) to 6% of body height. It uses the clean background plate. RGB is linearised and converted to CIELAB using a D65 white point. The final column also gives the distance between the component-wise median Lab colours of the body and the ring.",
    "", "## Each person in each room"])
table((f"{p} {i}", score) for p, i, score in groups)
(out/"table.md").write_text("\n".join(lines)+"\n")
