"""Assemble the matched Godot frames without changing tone, contrast or framing between versions."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

kind,folder,*versions = sys.argv[1:]
out = Path(folder)
human = kind == "host"
old,new = versions or ("old","new")
versions = (old,new)
width = 3200
ink = "#dce1de"
accent = "#f4ac68"
bg = "#10151b"
scale = Image.Resampling.LANCZOS
font_dir = "/usr/share/fonts/truetype/dejavu/"


def text(x,y,words,size=28,color=ink,bold=False):
    f = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    draw.text((x,y),words,fill=color,font=ImageFont.truetype(font_dir+f,size))


def frame(which,key,x,y,w,h,centre=.5,zoom=1):
    path = out/f"{kind}_{which}"/(key+".jpg")
    with Image.open(path) as im:
        ratio = w/h
        crop_w,crop_h = min(im.width,int(im.height*ratio)),min(im.height,int(im.width/ratio))
        crop_w,crop_h=int(crop_w/zoom),int(crop_h/zoom)
        left = (im.width-crop_w)//2
        top = min(im.height-crop_h,max(0,round(im.height*centre-crop_h/2)))
        paper.paste(im.resize((w,h),scale,box=(left,top,left+crop_w,top+crop_h)),(x,y))


def section(y,label,info):
    draw.line((42,y,width-42,y),fill="#3d464d",width=2)
    text(48,y+19,label,28,accent,True)
    text(1652,y+19,info,25)


def header(title,high):
    global paper,draw
    paper = Image.new("RGB",(width,high),bg)
    draw = ImageDraw.Draw(paper)
    text(42,24,"STATION NINE    /    "+kind.upper()+"    /    "+title,42,ink,True)
    text(2330,38,"4K    ·    HIGH    ·    FORWARD+    ·    3090",26,accent)
    for x,words in [(48,"ORIGINAL"),(1652,"B    /    WATER LINE")]:
        text(x,101,words,32,accent,True)


header("THE WORKINGS", 3700)
for i,ver in enumerate(versions):
    x = 44+1604*i
    frame(ver,"studio_2.5_40",x,160,767,1100) if human else frame(ver,"studio_2.5_40",x,160,1510,1100,zoom=1.36)
    if human:
        frame(ver,"studio_1.0_0",x+779,160,731,540)
        frame(ver,"studio_1.0_180",x+779,712,731,548)
    for k,yaw in enumerate([0,40,90,180]):
        frame(ver,("studio_2.5_" if human else "studio_1.0_")+str(yaw),x+k*379,1350,371,484 if human else 332)
    for k,place in enumerate(["yard","haul","store"]):
        for j,light in enumerate(["unlit","lit"]):
            frame(ver,place+"_"+light,x+k*506,1930+j*366,498,358,zoom=1 if human else 1.5)
    for r,clip in enumerate(["walk","run","attack_a","hit","death_a","attack_b" if human else "leap"]):
        for f in range(8):
            frame(ver,f"{clip}_{f}",x+189*f,2752+154*r,185,150,zoom=1 if human else 1.14)
section(1280,"01    /    TURNAROUND" if human else "01    /    MOUTHPARTS AND SHELL","Front       ·       Three-quarter       ·       Profile       ·       Rear")
section(1860,"02    /    WORKINGS     +     PLAYER LAMP","Yard                  /                  Haul road                  /                  Store")
section(2680,"03    /    MOTION","Walk     ·     Run     ·     Attack     ·     Hit     ·     Death     ·     "+("Slam" if human else "Leap"))
paper.save(out/f"sheet_{kind}.jpg",quality=94,subsampling=0)

header("DISTANCE",3450)
for j,d in enumerate(["1.0","2.5","6.0","10.0","15.0","25.0"]):
    section(160+j*546,d+" m","Front       ·       Three-quarter       ·       Profile       ·       Rear" if j not in (3,5) else "Automatic LOD    /    native pixel crop")
    for i,ver in enumerate(versions):
        for k,yaw in enumerate([0,40,90,180] if j not in (3,5) else [40]):
            x = 44+1604*i
            if j in (3,5):
                with Image.open(out/f"{kind}_{ver}"/f"studio_{d}_40.jpg") as im:
                    paper.paste(im.crop((1165,852,2675,1308)),(x,230+j*546))
            else:
                frame(ver,f"studio_{d}_{yaw}",x+k*379,230+j*546,371,456)
paper.save(out/f"distance_{kind}.jpg",quality=94,subsampling=0)
