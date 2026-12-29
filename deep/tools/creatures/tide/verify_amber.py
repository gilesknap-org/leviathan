"""Compare every triangle touching the six amber sacs with the accepted shift GLBs.

Before the test extract the old miner_*.glb from 942a6896 under $CREATURE_CACHE/amber.
Use the original emission map shared between the accepted and new models.
"""
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from shift import cache
from transfer import read

m=Path("game/models/creatures")
red=np.asarray(Image.open(m/"host_host_parasite_emit.jpg").getchannel(0))
mask=red.reshape(512,8,512,8).max(axis=(1,3))>7
sums=np.pad(mask.astype(int),((1,0),(1,0))).cumsum(0).cumsum(1)


def amber(path):
    doc,buf=read(path)
    head=next(q for q in doc["meshes"] if q["name"]=="head")["primitives"][0]
    def stream(key):
        a=doc["accessors"][head["indices"] if key=="indices" else head["attributes"][key]]
        v=doc["bufferViews"][a["bufferView"]]
        start=v.get("byteOffset",0)+a.get("byteOffset",0)
        width=dict(SCALAR=1,VEC2=2,VEC3=3,VEC4=4)[a["type"]]
        return np.frombuffer(buf,{5126:"<f4",5123:"<u2",5121:"u1"}[a["componentType"]],
                             a["count"]*width,start).reshape(-1,width)
    faces=stream("indices").reshape(-1,3)
    uv=stream("TEXCOORD_0")
    q=np.floor(512*uv[faces]).astype(int)
    x,y=np.maximum(0,q.min(1)-1).T
    u,v=np.minimum(512,q.max(1)+2).T
    hits=(sums[v,u]-sums[y,u]-sums[v,x]+sums[y,x])>0
    # A bounding rectangle can pick up a neighbouring chart. Rasterise
    # the actual face and check its emission. Do not select by current
    # coordinates. A moving triangle would invalidate that comparison.
    chosen=[]
    for face in faces[hits]:
        pixels=(4096*uv[face]).astype(int)
        x,y=pixels.min(0)
        u,v=pixels.max(0)+1
        inside=Image.new("L",(int(u-x),int(v-y)),0)
        ImageDraw.Draw(inside).polygon((pixels-[x,y]).ravel().tolist(),255)
        if (red[y:v,x:u][np.asarray(inside)>0]>7).any():
            chosen.append(face)
    assert len(chosen)>320
    return {k:stream(k)[chosen] for k in ("POSITION","TEXCOORD_0","JOINTS_0","WEIGHTS_0")}


for row in json.loads((m/"host.looks.json").read_text())["looks"]:
    if "model" not in row:
        continue
    name=row["model"]
    old=amber(cache.parent/"amber"/("miner_"+row["parts"].get("cut",row["name"])+".glb"))
    now=amber(m/(name+".glb"))
    for key in old:
        assert np.array_equal(now[key],old[key]),(name,key)
    print(name,len(now["POSITION"]),"identical emissive triangles including UVs, bones and weights")
