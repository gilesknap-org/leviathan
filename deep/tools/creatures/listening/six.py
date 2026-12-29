"""Native-pixel evidence including a held listen or bow."""
from PIL import Image,ImageFont,ImageDraw
from pathlib import Path
import sys
root,kind,a,b,c,dest = sys.argv[1:]
root = Path(root)
w = kind=="warden"
img = Image.new("RGB",(2152,2840),"#101419")
draw = ImageDraw.Draw(img)
font = "/usr/share/fonts/truetype/dejavu/DejaVuSans"
def label(x,y,title,n=25,ink="#e7e9e7"):
    draw.text((x,y),title,font=ImageFont.truetype(font+"-Bold.ttf",n),fill=ink)
label(33,18,"LATER     /     "+kind.upper()+"     /     SIX METRES",35)
label(1350,30,"3840 × 2160    /    HIGH    /    NATIVE CROPS",23,"#a4b7b9")
for row,(place,frame,version) in enumerate([
    ("terrace" if w else "nave","6.0_lit",b),
    ("stair" if w else "loft","bow_6.0" if w else "listen_6.0","w_window" if w else b),
    ("lake","6.0_lit",c),
    ("terrace" if w else "nave","6.0_unlit",b)]):
    for j,item in enumerate([a,version]):
        x,y = 32+1052*j,88+685*row
        name = "ORIGINAL" if not j else (("WINDOW" if row==1 else "PEARL") if w else ("A FIFTH BELOW" if row!=2 else "DUST"))
        state = ["LAMP ON","BOW" if w else "LISTEN","LAMP ON","LAMP OFF"][row]
        label(x,y,place.upper()+"    /    "+state+"    /    "+name,25,"#ecba79")
        with Image.open(root/item/(place+"_"+frame+".jpg")) as im:
            cy = 1030 if row==1 else 1080
            img.paste(im.crop((1402,cy-308,2438,cy+308)),(x,y+42))
img.save(root/dest,quality=96,subsampling=0)
