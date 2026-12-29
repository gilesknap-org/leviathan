"""Rebuild non-emissive surfaces without resampling luminous tissue or flow coordinates."""
import os,sys,pickle,copy,re
import numpy as np
from pathlib import Path
here = Path(__file__).resolve().parent
sys.path.insert(0,str(here.parent/"bracing"))
from transfer import read,write
import bake,paint
cache = Path(os.environ["CREATURE_CACHE"])
out = Path("game/models/creatures")
kind = sys.argv[1]
name = kind+"_shell"
raw = paint.bake


def finish(piece,w,h):
    p = raw(piece,w,h)
    mat = piece["finish"]
    if kind=="stalker":
        base = p["albedo"]
        if mat in ("lining","dust","wax","sand"):
            base *= np.array([.88,.79,.68]) if mat=="lining" else np.array([1.16,1.25,1.23])
        elif mat in ("hide","cord","muscle"):
            base *= [.84,.73,.78]
        else:
            base *= [.80,.81,.89]
        p["orm"][:,:,1] = np.clip(p["orm"][:,:,1],136,237)
    return p


def main():
    from PIL import Image
    doc,data = read(cache/(kind+".glb"))
    with open(cache/(kind+".pkl"),"rb") as f:
        parts = pickle.load(f)
    paint.bake = finish
    images = bake.atlas(parts,2048 if os.getenv("DRAFT") else 4096,name)
    views = doc['bufferViews']
    chunks = [data[v.get('byteOffset',0):v.get('byteOffset',0)+v['byteLength']] for v in views]
    def chunk(data,target=None):
        i = len(views)
        views.append(dict(buffer=0))
        if target is not None:
            views[-1]["target"] = target
        chunks.append(data)
        return i
    def texture(suffix):
        image = name+"_"+suffix
        (out/(kind+"_"+image+".jpg")).write_bytes(images[image])
        view = chunk(images[image])
        doc["images"].append(dict(name=image,mimeType="image/jpeg",bufferView=view))
        doc["textures"].append(dict(source=len(doc["images"])-1))
        return {"index":len(doc["textures"])-1}
    albedo,orm,normal = [texture(s) for s in ("albedo","orm","normal")]
    doc["materials"].append(dict(name=name,doubleSided=True,normalTexture=normal,occlusionTexture=orm,
        pbrMetallicRoughness=dict(baseColorTexture=albedo,metallicRoughnessTexture=orm)))
    acc = doc["accessors"]
    def get(i):
        a=acc[i]
        fmt={5126:"<f4",5123:"<u2",5121:"u1",5125:"<u4"}[a["componentType"]]
        return np.frombuffer(chunks[a["bufferView"]],fmt).reshape(a["count"],-1)
    dtype = {5126:"<f4",5123:"<u2",5121:"u1",5125:"<u4"}
    def store(m,field,a):
        a = np.asarray(a)
        if a.ndim==1: a=a[:,None]
        idx = field=="indices"
        entry = m if idx else m["attributes"]
        typ = 5123 if idx else 5121 if field=="JOINTS_0" else 5126
        if field not in entry:
            entry[field]=len(acc)
            acc.append(dict(bufferView=chunk(b"",34963 if idx else 34962)))
        spec = acc[entry[field]]
        spec.update(count=len(a),componentType=typ,type={1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4"}[a.shape[1]])
        if idx: assert a.max()<65536
        if field=="POSITION":
            spec.update(min=a.min(0).tolist(),max=a.max(0).tolist())
        chunks[spec["bufferView"]] = a.astype(dtype[typ]).tobytes()
    prim = doc["meshes"][0]["primitives"][0]
    old = {k:get(i) for k,i in prim["attributes"].items()}
    faces = get(prim["indices"]).reshape(-1,3).astype(int)
    labels = np.array([doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]])
    bone = labels[old["JOINTS_0"][np.arange(len(old["POSITION"])),old["WEIGHTS_0"].argmax(1)]]
    remove = np.char.startswith(bone,"pod" if kind=="stalker" else "sh_")
    faces = faces[~remove[faces].all(axis=1)]
    used, remap = np.unique(faces.ravel(),return_inverse=True)
    old = {k:v[used] for k,v in old.items()}
    faces = remap.reshape(-1,3)
    for k,v in old.items():
        store(prim,k,v)
    store(prim,"indices",faces.ravel())
    print("core",len(faces),flush=True)
    parent = doc["scenes"][0]["nodes"][0]
    for group in dict.fromkeys(p["group"] for p in parts):
        nodes = [p for p in parts if p["group"]==group]
        doc["nodes"][parent]["children"].append(len(doc["nodes"]))
        doc["nodes"].append(dict(name=group,mesh=len(doc["meshes"]),skin=0))
        pr = dict(attributes={},material=1)
        doc["meshes"].append(dict(name=group,primitives=[pr]))
        def join(key,n):
            return np.vstack([p[key].reshape(-1,n) for p in nodes])
        for field,key in [("POSITION","points"),("NORMAL","normals")]:
            store(pr,field,join(key,3)[:,[0,2,1]]*[1,1,-1])
        for field,key,n in [("TEXCOORD_0","uv",2),("JOINTS_0","joints",4),("WEIGHTS_0","weights",4)]:
            store(pr,field,join(key,n))
        offsets = np.cumsum([0]+[len(p["weights"]) for p in nodes])
        store(pr,"indices",np.vstack([p["faces"]+offset for p,offset in zip(nodes,offsets)]).ravel())
    binary = bytearray()
    for v,b in zip(views,chunks,strict=True):
        v.update(byteOffset=len(binary),byteLength=len(b))
        binary.extend(b)
        binary.extend(bytes(-len(binary)%4))
    write(doc,binary,out/(kind+".glb"))
    template = (out/(kind+"_"+kind+"_albedo.jpg.import")).read_text().split("[params]")[1]
    template = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]'+template
    for path in [out/(name+"_living.png.import")]+[out/(kind+"_"+name+"_"+k+".jpg.import") for k in ("albedo","normal","orm")]:
        s = path.read_text() if path.exists() else template
        for k,val in [("compress/mode",2),("compress/high_quality","true"),("compress/normal_map",2),("detect_3d/compress_to",0)]:
            s=re.sub(rf"^{k}=.*$",f"{k}={val}",s,flags=re.M)
        path.write_text(s)


if __name__=="__main__":
    main()
