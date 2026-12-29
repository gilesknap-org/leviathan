"""Lay out matched crops of the 4K viewport reads. Never relight or retouch."""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

root, dest = map(Path,sys.argv[1:3])
dest.mkdir(exist_ok=True, parents=True)
paper, text, accent, grey = '#11191f','#fff4d7','#ffbd54','#aac1cb'
font = '/usr/share/fonts/truetype/dejavu/DejaVuSans'
versions = ['old','new']


def title(page, x, y, words, size, color=text, bold=True):
    face = ImageFont.truetype(font+('-Bold' if bold else '')+'.ttf',size)
    ImageDraw.Draw(page).text((x,y),words,fill=color,font=face,anchor='lt')


def crop(page, key, version, x, y, width, height, span):
    source = 'live' if key.startswith('live_') else 'induction' if key.startswith('induction_') else 'final'
    with Image.open(root/source/(key+'_'+version+'.jpg')) as im:
        assert im.size == (3840,2160)
        half = span * width / height / 2
        rect = (1920-half,1080-span/2,1920+half,1080+span/2)
        page.paste(im.resize((width,height),Image.Resampling.LANCZOS,box=rect),(x,y))


def header(page, name, line):
    title(page,48,42,'HALDEN HEIGHTS     /     HAPPY HALDIE',32,accent)
    title(page,48,103,name,63)
    title(page,48,201,line,30,grey,False)


def pair(page, x, y, w, h, label, key, span):
    for i, version in enumerate(versions):
        xx = x+i*(w+6)
        title(page,xx,y,label if not i else 'REBUILT',27,grey if not i else accent)
        crop(page,key,version,xx,y+43,w,h,span)


def distance():
    page = Image.new('RGB',(2662,4160),paper)
    header(page,'Six and fifteen metres','Promenade    /    Original on the left, rebuilt on the right    /    Matched centre crops, 3840 × 2160 High')
    for i,(label,id_,span) in enumerate([
            ('6 m    /    Sunset, lamp off','sun_6.0',2100),
            ('6 m    /    Violet, lamp on','violet_6.0',2100),
            ('15 m    /    Sunset, lamp off','sun_15.0',1180),
            ('15 m    /    Violet, lamp on','violet_15.0',1180)]):
        pair(page,48,296+i*965,1280,880,label,id_,span)
    page.save(dest/'six_haldie.jpg',quality=94,subsampling=0)


def full():
    poses = [('Walk','walk',2),('Run','run',5),('Slap','attack_a',3),('Bounce','attack_b',3),
             ('Throw','throw',5),('Charge','charge',6),('Hit','hit',4),('Death','death_a',7)]
    studies = [
        ('Front','violet_6.0',2030), ('Three-quarter','quarter',2030),
        ('Profile','side',1990), ('Hatch shut','shut',1960),
        ('Hatch open','engine',1500), ('Face','deck_3_2.5_0_1',2030),
        ('Cutting lands','bit',2010), ('I   /   Parade','state_1',1950),
        ('II   /   Broken mount','state_2',1950), ('III   /   Last turn','state_3',1950)]
    studies += [(label,clip+'_'+str(f),2160) for label,clip,f in poses]
    studies += [('Induction','induction_2.5',2020),('Sunset','sun_6.0',2050),
                ('Float','live_200',1620),('Jump down','live_250',1980)]
    shots = sorted((root/'live').glob('live_*_new.jpg'))
    for i in map(int,sys.argv[3:7]):
        key = shots[i].stem[:-4]
        studies.append(('FightParade   /   Frame '+key[5:],key,2160))
    w,h = 816,744
    rows = len(studies)//2
    page = Image.new('RGB',(3408,320+rows*834+8*295+100),paper)
    header(page,'The missing fuse','ORIGINAL    /    REBUILT         •         4K High     /     Same light, pose and lens in each pair     /     Eight-frame strips below')
    for i,(label,key,span) in enumerate(studies):
        pair(page,48+1668*(i%2),296+(i//2)*834,w,h,label,key,span)
    base = 320+rows*834
    title(page,48,base,'MOTION     /     ORIGINAL',29,grey)
    title(page,1716,base,'REBUILT',29,accent)
    for i,(label,clip,_) in enumerate(poses):
        y = base+65+i*295
        title(page,48,y,label,27)
        for j,version in enumerate(versions):
            for frame in range(8):
                crop(page,clip+'_'+str(frame),version,48+j*1668+frame*206,y+42,202,224,2160)
    page.save(dest/'sheet_haldie.jpg',quality=93,subsampling=0)


distance()
if len(sys.argv)==7:
    full()
