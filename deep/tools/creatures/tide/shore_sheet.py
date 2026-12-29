"""LATER. Matched crops without changes to the game light or exposure."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

folder=Path(sys.argv[1])
mode=sys.argv[2]
paper=Image.new("RGB",(3840,2224),"#10161a")
pen=ImageDraw.Draw(paper)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",39)
thin=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",33)
if mode=="beam":
    names=["lamp_0.65","lamp_1.0"]
    labels=["SHAFT CREW    /    65 CM","SHAFT CREW    /    1 M"]
    crops=[(1080,1160,3000,2160),(1130,820,3050,1820)]
    sides=["STANDARD LIGHT","CAST LAMP"]
else:
    names=["storm_"+mode,"stamp_"+mode]
    labels=["LATER    /    SOU’WESTER","LATER    /    STAMP HAND"]
    crops=[(384,280,3456,1880)]*2
    sides=["SHIFT CUT","FITTED"]
for r,prefix in enumerate(names):
    for i in range(2):
        x,y=i*1920,r*1112
        pen.text((x+36,y+28),labels[r],font=font,fill="#f0e5de")
        pen.text((x+1393,y+34),sides[i],font=thin,fill="#dcaa71")
        with Image.open(folder/(prefix+"_"+str(i)+".jpg")) as im:
            assert im.size==(3840,2160)
            frame=im.crop(crops[r]).resize((1920,1000),Image.Resampling.LANCZOS)
            paper.paste(frame,(x,y+97))
paper.save(folder.parent/(folder.name+"_"+mode+".jpg"),quality=95,subsampling=0)
