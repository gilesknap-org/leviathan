"""Dark trouser coverage on matched 4 m plates at the approach distance.

python3 soot_meter.py <directory of tag images> <capture folder> ...
"""
import csv
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
from functools import lru_cache

tags = Path(sys.argv[1])
rooms = ["canteen", "tunnel", "dorm", "timber", "yard"]


@lru_cache(None)
def mask(angle, suit):
    tag = Image.open(tags/f"tag_{angle}_4_{suit}.jpg")
    r, g, b = np.asarray(tag, dtype="f").transpose(2, 0, 1)
    shape = (g > 125) & (g > r+28) & (g > b+52)
    valid = np.array(Image.fromarray(shape).convert("L").filter(ImageFilter.MinFilter(3))) > 0
    y, x = np.nonzero(valid)
    # Fixed 4 m walk projection. From just under the belt to the boot
    # shaft, with a centre window that excludes the dangling hands.
    h = y/tag.height
    w = np.abs(x-tag.width/2)/tag.height
    trousers = (h > .522) & (h < .821) & (w < .093+.019*(h > .641))
    return y[trousers], x[trousers], h[trousers]


def measure(folder):
    records = []
    for room in rooms:
        for angle in [0, 180]:
            for lamp in [0, 1]:
                prefix = f"{room}_{angle}_4_{lamp}_"
                if not (folder/(prefix+"0.jpg")).exists():
                    continue
                for suit in range(11):
                    y, x, h = mask(angle, suit)
                    plate = Image.open(folder/(prefix+str(suit)+".jpg"))
                    light = np.array(plate.convert("L"), dtype="f")[y,x]
                    # The upper fifth of the original sets the clean-cloth
                    # level. Keep one threshold across all 11 on this mark.
                    if suit == 0:
                        threshold = float(np.percentile(light, 80)*.70)
                    dark = light < threshold
                    records.append([room, angle, lamp, suit, threshold, *[
                        float(np.mean(cut)*100) for cut in (dark, dark[h<.65], dark[h>=.65])],
                        float(np.percentile(light,80)), float(np.median(light))])
    with (folder/"soot.csv").open("w") as f:
        w = csv.writer(f)
        w.writerow(["room","angle","lamp","cut","threshold","dark_pct","thigh_pct",
                    "knee_to_hem_pct","clean_p80","median"])
        w.writerows(records)
    print(folder.name, "percent dark / thigh / lower leg / clean P80 / median")
    for room in [*rooms, "all", "approach", "back"]:
        sample = [r for r in records if r[0]==room or room=="all" or (
            room in ("approach","back") and r[0]=="canteen" and r[2]==1 and r[1]==(0 if room=="approach" else 180))]
        if sample:
            print(room, *[np.mean([r[5:] for r in sample if bool(r[3])==new],axis=0).round(1)
                          for new in (False,True)])


for path in sys.argv[2:]:
    measure(Path(path))
