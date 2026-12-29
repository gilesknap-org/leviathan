"""Window uses the Pearl geometry, packed roughness and normal maps. Recolour only scutes."""
import os
import pickle
import sys
from pathlib import Path

import numpy as np
from PIL import Image

here = Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/"bracing"))
from paint import noise, mix, ramp
from transfer import read

cache = Path(os.environ["CREATURE_CACHE"])
out = Path("game/models/creatures")
source = "warden_warden_shell_"


def charts():
    # Read the actual rectangles of the final baked mesh. Never repack a
    # parallel atlas or change UVs when choosing a costume.
    doc,data = read(out/"warden.glb")
    with (cache/"warden.pkl").open("rb") as f:
        parts = pickle.load(f)
    for mesh in doc["meshes"][2:]:
        prim = mesh["primitives"][0]
        attr = doc["accessors"][prim["attributes"]["TEXCOORD_0"]]
        offset = doc["bufferViews"][attr["bufferView"]]["byteOffset"]
        uv = np.frombuffer(data,"<f4",2*attr["count"],offset).reshape(-1,2)
        at = 0
        for p in parts:
            if p["group"]!=mesh["name"]:
                continue
            end = at+len(p["weights"])
            if p["finish"] in ("pearl","filed","lining"):
                bounds = uv[at:end]*4096
                x,y = np.floor(bounds.min(axis=0)).astype(int)
                w,h = np.ceil(bounds.max(axis=0)).astype(int)-[x,y]
                yield p,x,y,w,h
            at = end
        assert at==len(uv)


def transform(p,w,h,base,light):
    u,v = np.meshgrid(np.linspace(-1,1,w,dtype="f"),np.linspace(0,1,h,dtype="f"))
    def field(i):
        return np.asarray(Image.fromarray(p["points"][:,:,i].astype("f")).resize((w,h)))
    x,y,z = [field(i) for i in range(3)]
    phase = 1.31*p["seed"]
    grain = noise(62*x+77*y,61*z-48*y)
    cloud = noise(8*x+12*y,8*z-6*y)
    # Reuse the exact height field of the overlapping nacre increments.
    q = v*(1+.30*u*u)+.085*u*u+.013*cloud+.003*grain
    q = q*(7.5+.8*np.cos(phase))+.21*np.sin(8*q+phase)
    arc = q-np.floor(q)
    band = np.exp(-((arc-.962)/.075)**2)+.76*np.exp(-(arc/.067)**2)
    rim = ramp(.64,1,np.maximum(abs(u),v**1.5))
    tip = ramp(.60,.95,v+.067*cloud+.022*grain)
    film = ramp(-1.35,1.18,.47*cloud+.43*np.cos(phase)+.37*np.sin(q*4)+1.68*(v-.46))
    # Damson roots, clear rose laminae and a warm, thin lip. A cool
    # reflection across the direction of growth separates the layers.
    dye = mix(np.array([1.05,.405,.49]),[1.25,.82,.36],film)
    horn = base*dye+[11,2,2]
    horn += (tip*.35+.65*rim)[...,None]*[23,21,13]
    horn = mix(horn,[104,47,48],.48*band*(1-.37*rim))
    horn += ramp(.6,.95,arc)[...,None]*[13,6,3]
    # Existing backlighting and clearcoat in the shared living shader.
    living = np.stack([86+92*rim+52*tip,57+59*film+28*rim,19+11*band],axis=2)
    # Cool rose and pale gold route through the existing light map. Neither
    # hue has a red maximum, so these panes do not acquire the amber response.
    linear = np.where(light<=.04045,light/12.92,((light+.055)/1.055)**2.4)
    lum = np.array([.2126,.7152,.0722])
    colour = mix(np.array([.92,.33,1.]),[.89,1.,.35],ramp(.45,.56,film))
    colour[:,:,0] = np.minimum(colour[:,:,0],.915*np.maximum(colour[:,:,1],colour[:,:,2]))
    limit = np.minimum((linear@lum)/(colour@lum),linear.max(axis=2))
    tinted = colour*(limit*(.73+.18*rim))[...,None]
    assert (tinted@lum <= linear@lum+1e-6).all()
    assert (tinted.max(axis=2) <= linear.max(axis=2)+1e-6).all()
    emit = np.where(tinted<.0031308,tinted*12.92,1.055*tinted**(1/2.4)-.055)
    if p["finish"]=="filed":
        horn = mix(horn,base,ramp(.847,.811,z))
    return horn,emit*255,living


def main():
    albedo = Image.open(out/(source+"albedo.jpg")).convert("RGB")
    emit = Image.open(out/(source+"emit.jpg")).convert("RGB")
    living = Image.open(out/"warden_shell_living.png").convert("RGB")
    layers = [albedo,emit.resize(albedo.size),living.resize(albedo.size)]
    count = 0
    for piece,x,y,w,h in charts():
        def pixels(layer):
            return np.asarray(layer.crop((x,y,x+w,y+h)),dtype="f")
        ink = transform(piece,w,h,pixels(layers[0]),pixels(layers[1])/255)
        for sheet,tile in zip(layers,ink):
            b = np.clip(tile+.5,0,255).astype("uint8")
            sheet.paste(Image.fromarray(np.pad(b,((18,18),(18,18),(0,0)),mode="edge")),(x-18,y-18))
        count += 1
    assert count==56
    print(count,"capiz faces with peak and luminance below Pearl before filtering")
    for layer,stem,size in zip(layers,["albedo.jpg","emit.png","living.png"],[2048,2048,1024]):
        path = out/("warden_window_"+stem)
        layer.resize((size,size),Image.Resampling.LANCZOS).save(path,quality=95,subsampling=0)
        settings = Path(str(path)+".import")
        if not settings.exists():
            params = (out/"warden_shell_living.png.import").read_text().split("[params]")[1]
            settings.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]'+params)


if __name__=="__main__":
    main()
