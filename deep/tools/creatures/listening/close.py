"""LATER. Compare the two interiors at full resolution and the quiet adult in both lights."""
from pathlib import Path
import sys
from PIL import Image,ImageDraw,ImageFont
root=Path(sys.argv[1])
font=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",33)
def label(x,y,words):
    ImageDraw.Draw(page).text((x,y),words,fill="#f3c485",font=font)

page=Image.new("RGB",(5298,2446),"#10161a")
label(28,23,"LATER      /      THE LISTENER      /      NAVE     ·     2.5 m     ·     LAMP ON     ·     HIGH     ·     NATIVE PIXELS")
for i,(version,title) in enumerate([("t_orig","ORIGINAL"),("t_final","DUST"),("t_fifth","A FIFTH BELOW")]):
    x=22+1758*i
    for j,(name,crop) in enumerate([("listen_2.5",(1050,116,2790,1210)),("2.5_lit",(1320,630,3060,1724))]):
        y=102+j*1170
        label(x,y,title+"      /      "+("LISTEN AT 0.78 s" if not j else "FOLDED"))
        with Image.open(root/version/("nave_"+name+".jpg")) as source:
            page.paste(source.crop(crop),(x,y+53))
page.save(root/"fan.jpg",quality=95,subsampling=0)

page=Image.new("RGB",(3312,2696),"#10161a")
label(29,22,"LATER      /      WARDEN      /      COURT, MEADOW AND RIB STAIR     ·     4K HIGH")
for i,(prefix,part,title) in enumerate([("old","w_orig","ORIGINAL"),("new","w_final","PEARL")]):
    x=28+i*1640
    for j,(folder,shot,tag) in enumerate([(prefix+"_court","court_bow","COURT  /  BOW"),
            (prefix+"_garden","garden_idle","MEADOW  /  DIRECT LOAD"),(part if i==0 else "w_window","window_edge","WINDOW  /  LOWER EDGE")]):
        y=92+j*858
        label(x,y,tag+"     ·     "+("WINDOW" if i and j==2 else title))
        with Image.open(root/folder/(shot+".jpg")) as source:
            page.paste(source.resize((1616,783),Image.Resampling.LANCZOS,box=(173,230,3667,1923)),(x,y+55))
page.save(root/"quiet.jpg",quality=95,subsampling=0)

page=Image.new("RGB",(3312,1132),"#10161a")
label(29,22,"LATER      /      RIB STAIR      /      LOWER PLATE IN ISOLATION     ·     HIGH")
for i,title in enumerate(["pearl","window"]):
    x=28+i*1640
    label(x,96,"SMOOTH" if not i else "GROUND AT THE WINDOW")
    with Image.open(root/("edge_"+title)/"insert.jpg") as source:
        page.paste(source.resize((1616,960),Image.Resampling.LANCZOS,box=(102,0,3738,2160)),(x,152))
page.save(root/"insert.jpg",quality=95,subsampling=0)

page=Image.new("RGB",(2076,3090),"#10161a")
label(25,18,"LATER      /      RIB STAIR      /      6 m     ·     4K HIGH     ·     NATIVE PIXELS")
for i,(folder,title) in enumerate([("w_final","PEARL"),("w_window","WINDOW")]):
    x=24+i*1020
    label(x,84,title)
    for j,(angle,dark) in enumerate([("0.19",False),("0.19",True),("0.65",False),("0.65",True)]):
        y=140+j*735
        label(x,y,"LAMP OFF" if dark else "LAMP ON")
        stem="window_dark_6_" if dark else "window_6_"
        with Image.open(root/folder/(stem+angle+".jpg")) as source:
            page.paste(source.crop((1416,751,2424,1427)),(x,y+47))
page.save(root/"six_window.jpg",quality=96,subsampling=0)
