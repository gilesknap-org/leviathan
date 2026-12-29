"""Unlit native crops, matched pose. The columns are the four quality tiers."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import sys
root=Path(sys.argv[1])
dest=Image.new("RGB",(2500,3850),"#10161a")
d=ImageDraw.Draw(dest)
def caption(x,y,s,n=22):
    d.text((x,y),s,fill="#f1c792",font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",n))
caption(22,15,"LATER     /     STALKER     ·     LAMP OFF     ·     ORIGINAL ABOVE EACH LOOK     ·     NATIVE CROPS",33)
for i,quality in enumerate(["LOW","MEDIUM","HIGH","ULTRA"]):
    x=22+616*i
    caption(x,78,quality)
    y=120
    for room,version,name in [("nave","t_quality","FIFTH"),("loft","t_quality","FIFTH"),("lake","t_shade","PLAIN")]:
        for dist,h,w in [(6,326,590),(15,160,590)]:
            caption(x,y,f"{room.upper()}     /     {name}     /     {dist} m"+("    ·    COVER" if room!="lake" and dist==15 else ""),20)
            y+=31
            for age in ["old","new"]:
                with Image.open(root/version/f"{room}_{i}_{dist}.0_{age}.jpg") as im:
                    region=im.crop((1920-w//2,1080-h//2,1920+w//2,1080+h//2))
                    dest.paste(region,(x,y))
                    y+=h+4
            y+=9
    caption(x,y,"LAKE     /     FIFTH     /     15 m",20)
    for age in ["old","new"]:
        y+=34 if age=="old" else 184
        with Image.open(root/"t_quality"/f"lake_{i}_15.0_{age}.jpg") as im:
            dest.paste(im.crop((1625,990,2215,1170)),(x,y))
dest.save(root/"shade.jpg",quality=96,subsampling=0)
