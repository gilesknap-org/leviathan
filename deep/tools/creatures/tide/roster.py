"""Contact sheets from the Station renders. No relighting or retouching."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

folder=Path(sys.argv[1])
output=Path(sys.argv[2])
rear=sys.argv[3]=="back"
ids=sys.argv[4:] if rear else sys.argv[3:]
jobs=["","Stores","Switchboard","Pump fitter","Winch","Cutter","Timber setter","Dive tender","Shaft crew","Cabinet repair","Cable rigging"]
ages=[0,54,27,43,59,32,38,51,24,46,36]
font="/usr/share/fonts/truetype/dejavu/DejaVuSans"
step=1908 if rear else 2716
paper=Image.new("RGB",(3840,140+step*((len(ids)+4)//5)),"#10161a")
draw=ImageDraw.Draw(paper)


def label(x,y,words,size,ink="#e6e8e5",bold=False):
    draw.text((x,y),words,fill=ink,font=ImageFont.truetype(font+("-Bold" if bold else "")+".ttf",size))


def crop(name,box,target):
    with Image.open(folder/(name+".jpg")) as im:
        assert im.size==(3840,2160)
        im=im.crop(box)
        if target[2:]!=im.size:
            im=im.resize(target[2:],Image.Resampling.LANCZOS)
        paper.paste(im,target[:2])


label(48,34,"STATION NINE    /    THE CANTEEN",51,bold=True)
label(2380,50,"6 m     FROM BEHIND                              PLAYER LAMP     /     HIGH" if rear else "6 m     GROUP            1 m     FACES             PLAYER LAMP     /     HIGH",33,"#dcaa71")
for row,start in enumerate(range(0,len(ids),5)):
    y=140+step*row
    crew=ids[start:start+5]
    crop(("back_" if rear else "line_")+str(start),(0,180,3840,1980),(0,y,3840,1800))
    w=3780//len(crew)
    for j,label_id in enumerate(crew):
        code=int(label_id)
        x=30+j*w
        width=w-14
        h=810
        if not rear:
            crop(label_id+"_face_0",(1920-int(width*.83),1220-int(h*.83),1920+int(width*.83),1220+int(h*.83)),(x+7,y+1814,width,h))
        label(x+12,y+step-78,("%02d     "%code)+jobs[code].upper(),32,bold=True)
        label(x+w-154,y+step-77,"AGE  "+str(ages[code]),29,"#dcaa71")
paper.save(output,quality=95,subsampling=0)
