"""LATER. Matched eight-frame run and fall strips. The upper row is the source cut."""
from pathlib import Path
import sys
from PIL import Image, ImageDraw, ImageFont

folder=Path(sys.argv[1])
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",29)
for trade in ("storm","stamp"):
    sheet=Image.new("RGB",(3840,3852),"#14181d")
    draw=ImageDraw.Draw(sheet)
    for row,clip in enumerate(("run","death_a","death_b")):
        offset=row*1284
        draw.text((20,offset+12),f"LATER    /    {trade.upper()}    /    {clip.upper()}    /    ORIGINAL ABOVE     ·     FITTED BELOW",font=font,fill="#e2dbc4")
        for frame in range(8):
            for i in range(2):
                with Image.open(folder/f"{trade}_{clip}_{frame}_{i}.jpg") as im:
                    panel=im.crop((1070,0,2770,2160)).resize((478,607),Image.Resampling.LANCZOS)
                    sheet.paste(panel,(frame*480,offset+60+610*i))
    sheet.save(folder.parent/(trade+"_motion.jpg"),quality=94,subsampling=0)
