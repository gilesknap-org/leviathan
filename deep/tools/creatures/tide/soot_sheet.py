"""Compare trouser crops and summarise the coverage measured by soot_meter.py."""
from pathlib import Path
from statistics import mean
from PIL import Image, ImageDraw, ImageFont
import csv
import shutil
import sys


film, now, output = map(Path,sys.argv[1:])
output.mkdir(parents=True,exist_ok=True)
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 20)
image = Image.new("RGB",(6*269,4*318),(18,20,22))
caption = ImageDraw.Draw(image)
for row, (angle, cut) in enumerate([(0,1),(0,2),(0,9),(180,9)]):
    for col, (folder, id, name) in enumerate([(now,0,"Original"),(film,cut,"Film"),(now,cut,"Revised")]):
        for step,lamp in enumerate([1,0]):
            pic=Image.open(folder/f"canteen_{angle}_4_{lamp}_{id}.jpg")
            x,y=(step*3+col)*269,row*318
            image.paste(pic.crop((55,226,324,503)),(x,y+39))
            label=f"{name}    {cut:02d}    lamp "+("on" if lamp else "off")
            caption.text((x+11,y+6),label,fill=(235,226,204),font=font)
image.save(output/"coal.jpg",quality=97,subsampling=0)


def rows(folder, name):
    dst=output/name
    shutil.copyfile(folder/"soot.csv",dst)
    with dst.open() as f:
        result=list(csv.DictReader(f))
    assert len(result)==220
    return result


before=rows(film,"soot_film.csv")
after=rows(now,"soot_final.csv")
lines=["# Dark fabric at four metres","",
       "The walk, camera and lamp match the visibility test. For each mark I measured the original trouser luma and set the threshold to 70% of its 80th percentile, a reference for clean cloth. That same threshold was then held for all ten. The table gives the mean percentage of pixels below it. The final two columns compare clean-cloth luma on the 0–255 scale.",
       "",
       "The window covers 52.2–82.1% of the crop height, centred over the legs and clipped to the eroded silhouette. It runs from just below the belt to the boot shafts. Kneepads, tears and cast shadows can also register as dark. The full set covers five rooms, two directions and both lamp settings, for 20 original plates and 200 fitted plates. It estimates the amount of dark area the eye sees.",
       "",
       "| Group | Original | Film | Revised | Original clean | Revised clean |",
       "|---|---:|---:|---:|---:|---:|"]


def line(name, choose, key="dark_pct"):
    def avg(data, column, old=False):
        return mean(float(r[column]) for r in data if (r["cut"]=="0")==old and choose(r))
    numbers = [avg(after,key,True),avg(before,key),avg(after,key)]
    values = [avg(after,"clean_p80",True),avg(after,"clean_p80")]
    lines.append("| "+name+" | "+" | ".join(f"{v:.1f}%" for v in numbers)+" | "+
                 " | ".join(f"{v:.1f}" for v in values)+" |")


line("All",lambda r:True)
for place in ("canteen","tunnel","dorm","timber","yard"):
    line(place.title(),lambda r:r["room"]==place)
line("Thighs",lambda r:True,"thigh_pct")
line("Knee to hem",lambda r:True,"knee_to_hem_pct")
for angle, label in [("0","Facing camera"),("180","Facing away")]:
    line("Canteen, lamp on, "+label.lower(),lambda r:r["room"]=="canteen" and r["angle"]==angle and r["lamp"]=="1")
lines.extend(["","[Side by side](coal.jpg) · [Film readings](soot_film.csv) · [Final readings](soot_final.csv)"])
(output/"coal.md").write_text("\n".join(lines)+"\n")
