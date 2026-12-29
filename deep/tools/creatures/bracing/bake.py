"""Pack the charts, bake the living masks and rebuild the two original glTF materials."""
import io
import os
import pickle
import re
from pathlib import Path
import numpy as np
from PIL import Image
import paint
from transfer import read, write

S = Path(os.environ["CREATURE_CACHE"])
OUT = Path("game/models/creatures")
FULL = not os.getenv("DRAFT")


def atlas(nodes, size, name):
    pad = size//256+2
    ordered = sorted(nodes,key=lambda p:-p["size"][1])

    def pack(scale):
        sky = np.zeros(size,int)
        for p in ordered:
            w,h = np.maximum(10,np.ceil(np.array(p["size"])*scale).astype(int))
            width = w+2*pad
            if width>size:
                return False
            starts = np.where(np.diff(sky,prepend=-1)!=0)[0]
            left = starts[starts+width<=size]
            y,x = min((sky[i:i+width].max(),i) for i in left)
            if y+h+2*pad>size:
                return False
            sky[x:x+width] = y+h+2*pad
            p["rect"] = x+pad,y+pad,w,h
        return True

    scale = size
    while not pack(scale):
        scale *= .97
    print(name,len(nodes),"charts",round(scale),"px/m",flush=True)
    layers = {k:Image.new("RGB",(size,size),(128,128,255) if k=="normal" else "black")
              for k in ["albedo","normal","orm","emit","living"]}
    for p in ordered:
        x,y,w,h = p["rect"]
        rows,cols = p["points"].shape[:2]
        p["uv"] = np.stack(np.meshgrid(np.linspace(x+.5,x+w-.5,cols),np.linspace(y+.5,y+h-.5,rows)),2)/size
        for k,grid in paint.bake(p,w,h).items():
            pixels = np.clip(grid+.5,0,255).astype('u1')
            layer = Image.fromarray(np.pad(pixels,((pad,pad),(pad,pad),(0,0)),mode="edge"))
            layers[k].paste(layer,(x-pad,y-pad))
    images = {}
    for k,image in layers.items():
        if k=="living":
            image.resize((size//4,)*2,Image.Resampling.LANCZOS).save(OUT/(name+"_living.png"))
        else:
            if k in ("emit","orm") and name=="spitter":
                image = image.resize((size//2,)*2,Image.Resampling.LANCZOS)
            b = io.BytesIO()
            image.save(b,format="JPEG",quality=91 if k=="albedo" else 94,subsampling=0)
            images[name+"_"+k] = b.getvalue()
    return images


def assemble(parts,images):
    doc, data = read(S/"spitter.glb")
    views = doc["bufferViews"]
    buffers = [data[v.get("byteOffset",0):v.get("byteOffset",0)+v["byteLength"]] for v in views]
    for image in doc["images"]:
        buffers[image["bufferView"]] = images[image["name"]]
    for group in dict.fromkeys(p["group"] for p in parts):
        if group not in ("body","sac"):
            mesh_id = len(doc["meshes"])
            doc["meshes"].append(dict(name=group,primitives=[dict(attributes={},material=0)]))
            doc["nodes"][27]["children"].append(len(doc["nodes"]))
            doc["nodes"].append(dict(name=group,skin=0,mesh=mesh_id))
        else:
            mesh_id = int(group=="sac")
        prim = doc["meshes"][mesh_id]["primitives"][0]
        nodes = [p for p in parts if p["group"]==group]
        def join(label,n):
            return np.vstack([p[label].reshape(-1,n) for p in nodes])
        def attr(label,array,dtype="<f4"):
            entries = prim if label=="indices" else prim["attributes"]
            if label not in entries:
                entries[label] = len(doc["accessors"])
                doc["accessors"].append(dict(bufferView=len(views)))
                views.append(dict(buffer=0,target=34963 if label=="indices" else 34962))
                buffers.append(None)
            info = doc["accessors"][entries[label]]
            info.update(type={1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4"}[array.shape[1]],
                        componentType={"u1":5121,"<u2":5123,"<f4":5126}[dtype],count=len(array))
            if label=="POSITION":
                info.update(min=array.min(axis=0).tolist(),max=array.max(axis=0).tolist())
            buffers[info["bufferView"]] = array.astype(dtype).tobytes()
        for label,key in [("POSITION","points"),("NORMAL","normals")]:
            attr(label,join(key,3)[:,[0,2,1]]*[1,1,-1])
        attr("TEXCOORD_0",join("uv",2))
        attr("JOINTS_0",join("joints",4),"u1")
        attr("WEIGHTS_0",join("weights",4))
        offsets = np.cumsum([0]+[len(p["weights"]) for p in nodes])
        assert offsets[-1]<65536
        faces = np.vstack([p["faces"]+off for off,p in zip(offsets,nodes)])
        attr("indices",faces.reshape(-1,1),"<u2")
    binary = bytearray()
    for view,chunk in zip(views,buffers,strict=True):
        view.update(byteOffset=len(binary),byteLength=len(chunk))
        binary.extend(chunk)
        binary.extend(bytes(-len(binary)%4))
    write(doc,binary,OUT/"spitter.glb")


def compress():
    for path in OUT.glob("spitter_*.jpg.import"):
        s = path.read_text()
        for key,val in [("compress/mode","2"),("compress/high_quality","true"),
                        ("compress/normal_map","2"),("detect_3d/compress_to","0")]:
            s = re.sub(rf"^{key}=.*$",f"{key}={val}",s,flags=re.M)
        path.write_text(s)
    for name in ("spitter","spitter_sac"):
        path = OUT/(name+"_living.png.import")
        if not path.exists():
            path.write_text('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n'+s.split("[params]")[1])


if __name__=="__main__":
    with (S/"skin.pkl").open("rb") as f:
        parts = pickle.load(f)
    images = atlas([p for p in parts if p["group"]!="sac"],4096 if FULL else 2048,"spitter")
    images.update(atlas([p for p in parts if p["group"]=="sac"],2048 if FULL else 1024,"spitter_sac"))
    assemble(parts,images)
    compress()
