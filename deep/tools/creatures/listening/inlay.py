"""Rebuild the shell without resampling the original gland, listening light or pulse."""
import os,sys,pickle,re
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


def polish(piece,p,w,h):
    """Wet only the exposed roll. Keep the dark field between the fibres."""
    u,v = np.meshgrid(np.linspace(0,1,w,dtype="f"),np.linspace(0,1,h,dtype="f"))
    width,length = piece["size"]
    q = piece["points"]
    phase = q[0,0] @ [29,13,21]
    bow = u+.012*np.sin(v*6+phase)+.006*np.sin(v*15+phase*2)
    hair = paint.noise(bow*width*237+phase,v*length*11)
    bundle = paint.noise(bow*width*101+phase,v*length*5)
    chip = paint.ramp(1.55,2.26,paint.noise(u*width*39,v*length*52+phase)+.24*hair)
    roll = np.exp(-((u-(.937 if piece["finish"]=="brow" else .51))/.066)**2)
    wax = roll*paint.ramp(.045,.18,v)*paint.ramp(.98,.80,v)*paint.ramp(-1.4,.51,bundle+.55)
    p["albedo"] *= np.clip(.96+.13*hair+.18*bundle,.47,1.48)[...,None]
    p["albedo"] += chip[...,None]*[66,48,28]
    dy,dx = np.gradient(.16*hair+.19*bundle-.39*chip)
    n = p["normal"]/127.5-1
    n[:,:,0] = .54*n[:,:,0]-dx
    n[:,:,1] = .54*n[:,:,1]+dy
    p["normal"] = 127.5*(1+n/np.linalg.norm(n,axis=2,keepdims=True))
    p["orm"][:,:,1] = np.clip(156+13*hair+12*bundle-78*wax+32*chip,88,215)
    p["living"][:,:,1] = 9+86*wax


def finish(piece,w,h):
    p = raw(piece,w,h)
    mat = piece["finish"]
    if kind=="stalker":
        base = p["albedo"]
        if mat in ("lining","dust","wax","sand"):
            base[:] = np.minimum(base*.39+[118.,77.,42.],210)
            p["living"][:,:,0:2] = [127,46]
        elif mat=="knuckle":
            base[:] = base*.48+[58.,39.,23.]
            p["living"][:] = [79,34,77]
        elif mat in ("hide","cord","muscle"):
            base *= [.73,.55,.56]
        else:
            base *= [.48,.46,.58]
        p["orm"][:,:,1] = np.clip(p["orm"][:,:,1],116,231)
        if mat in ("plate","brow") and piece["size"][1]>.44:
            polish(piece,p,w,h)
    else:
        import nacre
        nacre.coat(piece,p,w,h)
    return p


def main():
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
        if suffix in ("orm","emit") and not os.getenv("DRAFT"):
            import io
            from PIL import Image
            source=Image.open(io.BytesIO(images[image]))
            buf=io.BytesIO()
            source.resize((2048,2048),Image.Resampling.LANCZOS).save(buf,"JPEG",quality=94,subsampling=0)
            images[image]=buf.getvalue()
        (out/(kind+"_"+image+".jpg")).write_bytes(images[image])
        view = chunk(images[image])
        doc["images"].append(dict(name=image,mimeType="image/jpeg",bufferView=view))
        doc["textures"].append(dict(source=len(doc["images"])-1))
        return {"index":len(doc["textures"])-1}
    albedo,orm,normal = [texture(s) for s in ("albedo","orm","normal")]
    doc["materials"].append(dict(name=name,doubleSided=True,normalTexture=normal,occlusionTexture=orm,
        pbrMetallicRoughness=dict(baseColorTexture=albedo,metallicRoughnessTexture=orm)))
    if kind=="warden":
        doc["materials"][-1].update(emissiveTexture=texture("emit"),emissiveFactor=[1,1,1],
                                     extensions=doc["materials"][0]["extensions"])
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
    # The whole old throat, light-bearing fan and under-leaves occlude
    # the teeth until the existing hinges open. Never light the new shell.
    if kind=="warden":
        assert np.all(bone[faces[13108:14452]]=="neck1")
        keep = ~remove[faces].all(axis=1)
        keep[13108:14452] = False
        faces = faces[keep]
    else:
        import webbing
        old,faces = webbing.rebuild(old,faces,chunks,doc)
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
        if kind=="warden":
            flow = np.linalg.norm(join("points",3)-[0,-.2,1.68],axis=1)/3
            store(pr,"TEXCOORD_1",np.stack([flow,np.zeros_like(flow)],axis=1))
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
    maps = ["albedo","normal","orm"]
    paths = [out/(name+"_living.png.import")]
    # Leave the old light images (including their import settings) and the
    # gland texture set untouched. Compress every new or repainted map.
    if kind=="stalker":
        paths += [out/(kind+"_"+kind+"_"+k+".jpg.import") for k in maps]
    else:
        maps.append("emit")
    paths += [out/(kind+"_"+name+"_"+k+".jpg.import") for k in maps]
    for path in paths:
        s = path.read_text() if path.exists() else template
        for k,val in [("compress/mode",2),("compress/high_quality","true"),("compress/normal_map",2),("detect_3d/compress_to",0)]:
            s=re.sub(rf"^{k}=.*$",f"{k}={val}",s,flags=re.M)
        path.write_text(s)


if __name__=="__main__":
    main()
