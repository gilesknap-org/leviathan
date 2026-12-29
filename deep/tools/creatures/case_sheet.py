"""Matched skitter silhouettes, or original vs replacement in station lamp light."""
import sys
from pathlib import Path

from PIL import Image
from proof import text, detail, BG, GOLD

root = Path(sys.argv[1])
name = sys.argv[2]
labels = {"new":"Plain", "packing":"Packing louse", "half":"Half return",
          "bellows":"Bellows tick", "kiln":"Kiln print"}
if name == "lamp":
    w, h = 1180, 720
    sheet = Image.new("RGB", (2*w+112,6*(h+48)+125),BG)
    text(sheet, (40,54), "STATION NINE    /    CANTEEN    /    PLAYER LAMP", 35, GOLD, True)
    for i, (dist,zoom) in enumerate([("1.0",1.05), ("2.5",2.30), ("6.0",4.30)]):
        for j, angle in enumerate(("040", "180")):
            y = 115+(2*i+j)*(h+48)
            for k, (label,directory) in enumerate((("Original","original_lamp"),("Revised","new_lamp"))):
                x = 40+k*(w+32)
                text(sheet,(x,y),f"{label}     /     {dist} m     /     {int(angle)}°",24)
                detail(sheet,root/"skitter"/directory/f"lamp_{dist}_{angle}_1.jpg",x,y+27,w,h,zoom,.55 if i==0 else .5)
    sheet.save(root/"lamp_skitter.jpg",quality=95, subsampling=0)
else:
    looks = sys.argv[3:]
    w = 850
    sheet = Image.new("RGB", (len(looks)*(w+24)+48,3860),BG)
    text(sheet,(36,51),"STATION NINE   /   SKITTER      •      4K HIGH     /     MATCHED LIGHT AND CAMERA",30,GOLD,True)
    for i,look in enumerate(looks):
        x = 36+i*(w+24)
        base = root/"skitter"/look
        text(sheet,(x,115),labels[look].upper(),28,bold=True)
        detail(sheet,base/"studio_1_040.jpg",x,146,w,560,1.10,.57)
        text(sheet,(x,743),"6 M    /    FRONT    •    SIDE    •    ABOVE",23,GOLD)
        for row,angle in enumerate(("000","090","top")):
            detail(sheet,base/f"studio_6_{angle}.jpg",x,772+row*490,w,482,4.45)
        text(sheet,(x,2280),"1 M    /    OVERHEAD",23,GOLD)
        detail(sheet,base/"studio_1_top.jpg",x,2308,w,750,1.10)
        for row,(action,frames) in enumerate((("leap",[2,3,5]),("death_a",[2,4,7]))):
            y=3100+row*363
            text(sheet,(x,y),"LEAP" if row==0 else "DEATH",22,GOLD)
            for j,frame in enumerate(frames):
                detail(sheet,base/f"{action}_{frame}.jpg",x+j*285,y+30,279,287,1.33)
    sheet.save(root/(name+".jpg"),quality=95,subsampling=0)
