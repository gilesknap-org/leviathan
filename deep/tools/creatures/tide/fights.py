"""An early and late frame in each of the two live encounters, in capture order."""
from pathlib import Path
import sys
from PIL import Image,ImageDraw,ImageFont

folder=Path(sys.argv[1])
output=Path(sys.argv[2])
frames=[int(n) for n in sys.argv[3:]]
assert len(frames)==4
paper=Image.new("RGB",(3840,2392),"#10161a")
draw=ImageDraw.Draw(paper)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",40)
caption=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",32)
for row,(place,crew) in enumerate([("canteen","07   04   03   08"),("reception","01   02   05   06   09   10")]):
    y=1196*row
    draw.text((44,y+32),place.upper()+"     /     "+crew,font=font,fill="#ede6dc")
    for j,tick in enumerate(frames[row*2:row*2+2]):
        x=1920*j
        draw.text((x+1634,y+43),f"FRAME  {tick:03d}",font=caption,fill="#dcaa71")
        with Image.open(folder/(place+f"_{tick:03d}.jpg")) as im:
            assert im.size==(3840,2160)
            paper.paste(im.resize((1920,1080),Image.Resampling.LANCZOS),(x,y+106))
paper.save(output,quality=95,subsampling=0)
