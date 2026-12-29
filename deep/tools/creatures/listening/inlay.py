"""Rebuild non-emissive surfaces without resampling luminous tissue or flow coordinates."""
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
    else:
        u,v = np.meshgrid(np.linspace(-1,1,w),np.linspace(0,1,h))
        tooth = np.clip(p["albedo"][:,:,0]/100-.55,-.32,.62)
        shell = np.clip(.09+v*.55+tooth*.22+.12*np.abs(u),0,1)
        if mat in ("pearl","filed","lining"):
            # Soft clouding under the glaze and a single milk-white stress line.
            pearl = paint.noise(6*u+tooth*.84,3*v+tooth*.14)
            shell += .047*pearl+.1*np.exp(-((u-.22+.12*np.sin(4*v)+.033*tooth)/.08)**2)
            shell *= 1-.19*np.exp(-((v-.32)/.19)**2)
        shell -= .18*np.exp(-((u+.15+.07*np.sin(v*5))/.19)**2)*np.sin(np.pi*v)
        if mat=="tendon":
            shell *= .37
        if mat=="lining":
            shell *= .54
        base = paint.mix(np.array([50,48,59]),[223,210,186],shell)
        base += tooth[...,None]*19
        glow = .016*(np.abs(u)**12+.29*(1-v))
        if mat=="bead":
            base = base*.78+[21,17,11]
            glow = .011+.004*tooth
        if mat=="filed":
            from PIL import Image
            def field(i):
                return np.asarray(Image.fromarray(piece["points"][:,:,i].astype("f")).resize((w,h)))
            # Alternate exposed layers across a 15 mm pair on just the cut.
            cuts = np.mod((field(0)+.36*field(1))/.015+tooth*.048,1.)
            base += (np.where(cuts>.52,54,-62)*paint.ramp(1.043,1.013,field(2)))[...,None]
        p["albedo"] = base*(.55+.45*p["orm"][:,:,:1]/255)
        p["orm"][:,:,1] = np.clip(137+tooth*31+26*(1-v),97,198)
        p["living"][:] = [35,19,108]
        p["emit"] = np.power(np.maximum(glow[...,None]*np.array([.08,.48,.92]),.00001),.48)*255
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
