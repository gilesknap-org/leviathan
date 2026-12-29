"""Measure screen luma, local contrast and colour separation over a matched silhouette."""
from pathlib import Path
from PIL import Image, ImageFilter
import numpy as np
import sys
import csv
from functools import lru_cache

folder=Path(sys.argv[1])
matte=Path(sys.argv[2]) if len(sys.argv)>2 else folder
rooms=["canteen","tunnel","dorm","timber","yard"]


def load(name):
    im=Image.open(folder/(name+".jpg")).convert("RGB")
    return np.asarray(im.convert("L"),dtype="f"), np.asarray(im)


def expand(tag,r):
    # Integral image of the silhouette. The square annulus scales with the body.
    summed=np.pad(tag,((r+1,r),(r+1,r))).cumsum(0,dtype="i").cumsum(1,dtype="i")
    k=2*r+1
    return summed[k:,k:]+summed[:-k,:-k] > summed[:-k,k:]+summed[k:,:-k]


srgb=np.arange(256,dtype="f")/255
linear=np.where(srgb<=.04045,srgb/12.92,((srgb+.055)/1.055)**2.4)
to_xyz=np.array([[.4124564,.3575761,.1804375],[.2126729,.7151522,.0721750],
                 [.0193339,.1191920,.9503041]],dtype="f")/np.array([[.95047],[1],[1.08883]],dtype="f")


def lab(rgb):
    # CIELAB, D65 white, for display-referred sRGB captures.
    xyz=linear[rgb] @ to_xyz.T
    x,y,z=np.where(xyz>(6/29)**3,np.cbrt(xyz),xyz*(29/6)**2/3+4/29).T
    return np.stack([116*y-16,500*(x-y),200*(y-z)],1)


@lru_cache(None)
def windows(a,d,i):
    img=Image.open(matte/f"tag_{a}_{d}_{i}.jpg")
    r,g,b=np.asarray(img,dtype="f").transpose(2,0,1)
    tag=(g>125)&(g>r+28)&(g>b+52)
    valid=np.asarray(Image.fromarray(tag).convert("L").filter(ImageFilter.MinFilter(3)))>0
    y,x=np.nonzero(valid)
    if len(y)<100:
        raise ValueError(f"missing silhouette {a} {d} {i} {len(y)}")
    top,bottom=np.percentile(y,[.3,99.8])
    sy=(y-top)/(bottom-top)
    sx=(x-img.width/2)/(bottom-top)
    centre=np.abs(sx)
    # Upper 23% on-axis includes head or rear rider. Lower limit excludes belt.
    h=bottom-top
    rim=expand(tag,round(h*.06)) & ~expand(tag,max(2,round(h*.012)))
    return np.nonzero(rim), [(y,x),(y[(sy>.23)&(sy<.53)&(centre<.13)],x[(sy>.23)&(sy<.53)&(centre<.13)]),
            (y[(sy<=.23)&(centre<.098)],x[(sy<=.23)&(centre<.098)])]


def sample(place,a,d,l):
    prefix=f"{place}_{a}_{d}_{l}_"
    bg,back=load(prefix+"bg")
    for i in range(11):
        if not (folder/f"{prefix}{i}.jpg").exists():
            continue
        im,colour=load(prefix+str(i))
        scores=[]
        ring,regions=windows(a,d,i)
        for y,x in regions:
            light=im[y,x]
            empty=bg[y,x]
            scores.extend(map(float,[np.median(light),np.median(abs(light-empty))]))
        field=np.median(lab(back[ring]),axis=0)
        body=lab(colour[regions[0]])
        delta=np.linalg.norm(body-field,axis=1)
        scores.extend([float(np.median(delta)),float(np.linalg.norm(np.median(body,axis=0)-field))])
        if i==0:
            base=np.array(scores)
        assert np.all(base>0)
        ratio=np.array(scores)/base
        yield [place,a,d,l,i,*scores,*np.round(ratio,4)]


rows=[]
for room in rooms:
    for a in [0,180]:
        for d in [2,4,8,15]:
            for l in [0,1]:
                if (folder/f"{room}_{a}_{d}_{l}_0.jpg").exists():
                    rows.extend(sample(room,a,d,l))
assert len(rows)>0
fields=["Y","C","torso_Y","torso_C","head_Y","head_C","dE","centroid_dE"]
with (folder/"meter.csv").open("w") as out:
    w=csv.writer(out)
    w.writerow(["room","angle","metres","lamp","cut",*fields,*["ratio_"+k for k in fields]])
    w.writerows(rows)
for place in rooms+list(range(1,11))+["all"]:
    rr=[r for r in rows if r[4]>0 and place in (r[0],r[4],"all")]
    if rr:
        a=np.array([r[-len(fields):] for r in rr])
        print(place,len(rr),"median",np.median(a,axis=0).round(2),"min",a.min(0).round(2),"below",(a<[.9]*6+[.8]*2).sum(0))
