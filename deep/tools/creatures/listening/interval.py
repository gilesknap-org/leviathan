"""The same two poses and distances in the Choir, before and after the call."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import sys
root=Path(sys.argv[1])
a,b=sys.argv[2:4]
im=Image.new("RGB",(2112,1984),"#10151a")
g=ImageDraw.Draw(im)
def text(x,y,s,size=25):
    g.text((x,y),s,font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",size),fill="#e8cfaa")
text(32,20,"LATER    /    STALKER     ·     NAVE AND LAKE     ·     HIGH     ·     PLAYER LAMP",31)
for row,(name,version,dist) in enumerate([("DUST",a,"6.0"),("A FIFTH BELOW",b,"6.0"),("DUST",a,"15.0"),("A FIFTH BELOW",b,"15.0")]):
    for col,key in enumerate([("nave_" if row<2 else "lake_")+dist+"_lit",("nave_" if row<2 else "lake_")+"listen_"+dist]):
        x=32+col*1032
        y=[87,707,1327,1653][row]
        text(x,y,name+"     /     "+dist+" m     /     "+("LISTEN" if col else "FOLDED"))
        with Image.open(root/version/(key+".jpg")) as pic:
            box=(1430,797,2410,1371) if row<2 else (1430,946,2410,1214)
            im.paste(pic.crop(box),(x,y+36))
im.save(root/sys.argv[4],quality=96,subsampling=0)
