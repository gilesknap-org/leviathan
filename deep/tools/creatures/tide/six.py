"""Paired native-pixel crops in the Workings. No sharpening or colour correction."""
from pathlib import Path
import sys
from PIL import Image,ImageDraw,ImageFont

directory,output = map(Path,sys.argv[1:])
width,height = (1080,950) if directory.name.startswith("host") else (1024,600)
paper = Image.new("RGB",(width*2+4,height+80),"#10151b")
draw = ImageDraw.Draw(paper)
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",27)
for i,label in enumerate(["old","new"]):
    x=i*(width+4)
    frame=Image.open(directory/f"six_{label}.jpg")
    paper.paste(frame.crop((1920-width//2,1080-height//2,1920+width//2,1080+height//2)),(x,80))
    draw.text((x+32,23),("ORIGINAL" if not i else "B     /     WATER LINE")+"      ·      6 m      ·      THE WORKINGS",font=font,fill="#e5cea6")
paper.save(output,quality=96,subsampling=0)
