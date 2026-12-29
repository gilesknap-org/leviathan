"""Matched crops from proof.gd. Preserve the game's exposure and colour."""
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path(os.environ["CREATURE_CACHE"])
out = Path(os.environ.get("SHEETS",root))
out.mkdir(exist_ok=True,parents=True)
font = Path("/usr/share/fonts/truetype/dejavu")
ink, amber, grey, bg = "#efece3","#ebb46b","#a6b3b7","#101519"


def label(x,y,words,size=26,colour=ink,bold=False):
    f = font/("DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf")
    draw.text((x,y),words,fill=colour,font=ImageFont.truetype(str(f),size))


def picture(version,key,x,y,w,h,height,cx=1920,cy=1080):
    with Image.open(root/version/(key+".jpg")) as im:
        assert im.size==(3840,2160)
        width = round(height*w/h)
        left = min(im.width-width,max(0,cx-width//2))
        top = min(im.height-height,max(0,cy-height//2))
        paper.paste(im.resize((w,h),Image.Resampling.LANCZOS,box=(left,top,left+width,top+height)),(x,y))


def section(top,title,caption):
    draw.line((42,top,paper.width-42,top),fill="#404546",width=2)
    label(44,top+16,title,28,amber,True)
    label(1704,top+16,caption,25,grey)


def header(title,right):
    label(44,28,"STATION NINE     /     "+title,39,ink,True)
    label(2550,42,"3840 × 2160     /     HIGH     /     FORWARD+     /     RTX 3090",24,grey)
    for x,word in [(44,"ORIGINAL"),(1704,right)]:
        label(x,104,word,30,amber,True)


for version,title in [("plain","SPITTER     /     OIL LINE"),("prop_shoe","PROP SHOE     /     TIMBER AISLE")]:
    paper = Image.new("RGB",(3360,4350),bg)
    draw = ImageDraw.Draw(paper)
    header(title,"C     /     "+title)
    section(1260,"01    /    STUDIO     ·     2.5 m","Front     /     three-quarter     /     flank     /     rear")
    section(1758,"02    /    UNDER THE LAMP","Membrane at 1 m     /     spit at 0.88 s     /     empty cup")
    section(2270,"03    /    THE WORKINGS     ·     2.5 m     ·     LAMP OFF, THEN ON","Yard                                /     timber run                     /     store hall")
    section(3250,"04    /    MOTION     ·     EIGHT FRAMES PER CLIP","Walk     /     run     /     spit     /     melee     /     hit     /     death with sac retained")
    for x,part in [(44,"old"),(1704,version)]:
        picture(part,"studio_2.5_40",x,162,1612,1074,2100)
        for i,yaw in enumerate([0,40,90,180]):
            picture(part,"studio_2.5_"+str(yaw),x+i*405,1324,397,410,2120)
        picture(part,"yard_1.0_lit",x,1824,532,418,1080,1920,675)
        picture(part,"spit_0.88",x+540,1824,532,418,1420)
        picture(part,"burst",x+1080,1824,532,418,1400)
        for i,room in enumerate(["yard","timber","store"]):
            for j,light in enumerate(["unlit","lit"]):
                picture(part,room+"_2.5_"+light,x+i*540,2338+j*448,532,440,1520)
        for j,name in enumerate(["walk","run","spit","attack_a","hit","death_a"]):
            for i in range(8):
                picture(part,f"{name}_{i}",x+i*202,3318+j*168,198,162,2160)
    paper.save(out/("sheet_"+("spitter" if version=="plain" else "prop_shoe")+".jpg"),quality=94,subsampling=0)

paper = Image.new("RGB",(2240,2344),bg)
draw = ImageDraw.Draw(paper)
label(42,22,"STATION NINE     /     SPITTER AT SIX METRES",32,ink,True)
label(1470,29,"HIGH     /     PLAYER LAMP     /     NATIVE PIXEL CROPS",23,grey)
for j,(name,room,version) in enumerate([("YARD","yard","plain"),("TIMBER RUN","timber","prop_shoe"),("STORE HALL","store","prop_shoe")]):
    for x,part in [(42,"old"),(1134,version)]:
        y = 91+j*748
        label(x,y,name+"     /     "+{"old":"ORIGINAL","plain":"OIL LINE","prop_shoe":"PROP SHOE"}[part],25,amber,True)
        picture(part,room+"_6.0_lit",x,y+46,1064,676,676)
paper.save(out/"six_spitter.jpg",quality=96,subsampling=0)
