"""Matched crops from proof.gd. Preserve the game's exposure and colour."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root = Path(sys.argv[1])
out = root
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
    label(44,28,"LATER     /     "+title,39,ink,True)
    label(2550,42,"3840 × 2160     /     HIGH     /     FORWARD+     /     RTX 3090",24,grey)
    for x,word in [(44,"ORIGINAL"),(1704,right)]:
        label(x,104,word,30,amber,True)


for version,name,title in [("t_final","stalker","STALKER     /     DUST"),
                           ("t_fifth","fifth","STALKER     /     A FIFTH BELOW"),
                           ("w_final","warden","WARDEN     /     PEARL"),
                           ("w_window","window","WARDEN     /     WINDOW")]:
    w = version.startswith("w")
    rooms = ["terrace","stair","lake"] if w else ["nave","loft","lake"]
    held = "bow" if w else "listen"
    paper = Image.new("RGB",(3360,5040),bg)
    draw = ImageDraw.Draw(paper)
    header(title,title)
    section(1260,"01    /    STUDIO     ·     2.5 m","Front     /     three-quarter     /     flank     /     rear")
    section(1758,"02    /    UNDER THE LAMP","Mask at 1 m     /     bow     /     edge" if w else "Shell at 1 m     /     listen at 0.78 s     /     windward side")
    section(2352,"03    /    CISTERNS     ·     2.5 m     ·     LAMP OFF, THEN ON","                          /      ".join(v.upper() for v in rooms))
    section(3340,"04    /    POSTURE" if w else "04    /    CONTACT","Shield at rest     /     bow     /     flank" if w else "Double cut at 0.44 s and 0.82 s     /     second attack at 1.14 s")
    section(3800,"05    /    MOTION     ·     EIGHT FRAMES PER CLIP","Walk     /     run     /     both attacks     /     hit     /     death     /     "+held)
    for x,part in [(44,"w_orig" if w else "t_orig"),(1704,version)]:
        picture(part,"studio_2.5_40",x,162,1612,1074,2160)
        for i,yaw in enumerate([0,40,90,180]):
            if not w and yaw in [40,90]:
                picture(part,"studio_2.5_"+str(yaw),x+i*405,1377,397,304,2160,2010)
            else:
                picture(part,"studio_2.5_"+str(yaw),x+i*405,1324,397,410,2160)
        picture(part,rooms[0]+"_1.0_lit",x,1824,456,496,1280,2000 if w else 2690,1140 if w else 1520)
        picture(part,rooms[0]+"_"+held+"_2.5",x+464,1824,680,496,1760 if w else 1180,1920,990 if w else 730)
        picture(part,rooms[1]+"_"+held+"_2.5",x+1152,1824,456,496,1640 if w else 1160,1920,1020 if w else 765)
        for i,room in enumerate(rooms):
            for j,light in enumerate(["unlit","lit"]):
                picture(part,room+"_2.5_"+light,x+i*540,2420+j*448,532,440,2120 if w else 1710,2090 if (not w and room=="lake") else 1920)
        shots = ["terrace_2.5_lit","terrace_bow_2.5","window_edge"] if w else ["nave_cut_"+t for t in ("0.44","0.82","1.14")]
        for j,shot in enumerate(shots):
            picture(part,shot,x+j*540,3408,532,366,2150)
        for j,clip in enumerate(["walk","run","attack_a","attack_b","hit","death_a",held]):
            for i in range(8):
                picture(part,f"{clip}_{i}",x+i*202,3868+j*165,198,160,2160)
    paper.save(out/("sheet_"+name+".jpg"),quality=94,subsampling=0)
