"""Compare original skin binds and samples, and posed surfaces including alternate listening leaves or shield wear."""
import os
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"bracing"))
from mathutils import Matrix, Quaternion, Vector
from mathutils.bvhtree import BVHTree
import numpy as np
from transfer import read

cache = Path(os.environ["CREATURE_CACHE"])
kind = sys.argv[-1]
old = read(cache/(kind+".glb"))
new = read(Path("game/models/creatures")/(kind+".glb"))


def array(asset,i):
    doc,data = asset
    a = doc["accessors"][i]
    view = doc["bufferViews"][a["bufferView"]]
    start = view.get("byteOffset",0)+a.get("byteOffset",0)
    dtype = {5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
    width = {"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
    return np.frombuffer(data,dtype,count=a["count"]*width,offset=start).reshape(-1,width)


def geometry(asset):
    doc,_ = asset
    verts,faces,groups,weights,names = [],[],[],[],[]
    offset = 0
    for m in doc["meshes"]:
        p, = m["primitives"]
        a = {k:array(asset,i) for k,i in p["attributes"].items()}
        tri = array(asset,p["indices"]).astype(int).reshape(-1,3)
        print(m["name"],len(tri),"triangles")
        x,y,z = a["TEXCOORD_0"][tri].transpose(1,0,2)
        u,v = (y-x).T
        i,j = (z-x).T
        if asset is new and m["name"] not in ("body","glands"):
            assert np.min(abs(u*j-v*i))>0
        assert np.allclose(a["WEIGHTS_0"].sum(axis=1),1,atol=.0001)
        assert a["JOINTS_0"].max()<len(doc["skins"][0]["joints"])
        verts.append(a["POSITION"])
        faces.append(tri+offset)
        groups.append(a["JOINTS_0"])
        weights.append(a["WEIGHTS_0"])
        offset += len(verts[-1])
        names.extend([m["name"]]*len(verts[-1]))
    return np.vstack(verts),np.vstack(faces),np.vstack(groups),np.vstack(weights),np.array(names)


def poses(doc):
    skin, = doc["skins"]
    joints = skin["joints"]
    inv = array(old,skin["inverseBindMatrices"]).reshape(-1,4,4).transpose(0,2,1)
    yield "bind",np.repeat(np.eye(4)[None],len(joints),axis=0)
    if "bind" in sys.argv:
        return
    for clip in doc["animations"]:
        for f in range(8):
            parts = [x.copy() for x in doc["nodes"]]
            for channel in clip["channels"]:
                s = clip["samplers"][channel["sampler"]]
                target = channel["target"]
                keys = array(old,s["output"])
                parts[target["node"]][target["path"]] = keys[round(f*(len(keys)-1)/7)]
            world = {}
            def visit(i,parent):
                n = parts[i]
                x,y,z,w = n.get("rotation",(0,0,0,1))
                transform = Matrix.LocRotScale(Vector(n.get("translation",(0,0,0))),
                                               Quaternion((w,x,y,z)),Vector(n.get("scale",(1,1,1))))
                world[i] = parent@transform
                for j in n.get("children",[]):
                    visit(j,world[i])
            visit(joints[0],Matrix.Identity(4))
            yield clip["name"]+"_"+str(f),np.stack([np.array(world[i]) for i in joints])@inv


def pose(g,bones):
    points,_,joints,weights,_ = g
    transform = (bones[joints]*weights[:,:,None,None]).sum(axis=1)
    return (transform[:,:3,:3]@points[:,:,None])[:,:,0]+transform[:,:3,3]


def run():
    a,b = old[0],new[0]
    for name in ["skins","animations"]:
        assert a[name]==b[name],name
    assert a["nodes"][:-1]==b["nodes"][:len(a["nodes"])-1]
    assert a["materials"]==b["materials"][:1]
    if kind=="stalker":
        assert "emissiveTexture" not in b["materials"][1]
    for im in a["images"]:
        if kind=="stalker" and not im["name"].endswith("_emit"):
            continue
        def payload(asset):
            d,data = asset
            view = d["bufferViews"][im["bufferView"]]
            start = view.get("byteOffset",0)
            return data[start:start+view["byteLength"]]
        assert payload(old)==payload(new)
    if kind=="warden":
        for slot in ("POSITION","TEXCOORD_1","JOINTS_0","WEIGHTS_0"):
            i = a["meshes"][1]["primitives"][0]["attributes"][slot]
            assert np.array_equal(array(old,i),array(new,i))
        print("Gland bind geometry, weights and UV2 flow identical")
    for i in [a["skins"][0]["inverseBindMatrices"]]+[s[k] for c in a["animations"] for s in c["samplers"] for k in ("input","output")]:
        assert np.array_equal(array(old,i),array(new,i))
    print("Identical joints, inverse binds, animation tracks and samples")
    donor,skin = geometry(old),geometry(new)
    labels = np.array([a["nodes"][i]["name"] for i in a["skins"][0]["joints"]])
    dominant = labels[skin[2][np.arange(len(skin[2])),skin[3].argmax(axis=1)]]
    masks = {name:skin[4]==name for name in np.unique(skin[4])}
    masks.update({"joint "+name:(dominant==name)&(skin[4]!="body") for name in np.unique(dominant)})
    worst = {}
    exterior = {}
    directions = np.array(list(np.ndindex(3,3,3)),float)-1
    directions = directions[np.any(directions,axis=1)]
    for frame,bones in poses(a):
        before,after = pose(donor,bones),pose(skin,bones)
        tree = BVHTree.FromPolygons(before.tolist(),donor[1].tolist(),all_triangles=True)
        d = np.array([tree.find_nearest(v)[3] for v in after])*1000
        for name,mask in masks.items():
            if mask.any():
                k = np.argmax(d*mask)
                if d[k]>worst.get(name,(0,))[0]:
                    worst[name] = round(d[k],2),frame,np.round(skin[0][k]*[1,1,-1],4)
        # Reject buried overlaps. A point with a clear ray through the old
        # assembly in any sampled direction is a candidate exterior change.
        for group in masks:
            limit = max(45,exterior.get(group,(0,))[0])
            ids = np.where(masks[group]&(d>limit))[0]
            for i in ids[np.argsort(-d[ids])]:
                if any(tree.ray_cast(after[i],v)[0] is None for v in directions):
                    exterior[group] = round(d[i],2),frame,np.round(skin[0][i]*[1,1,-1],4)
                    break
        if frame=="bind":
            print("New to old bind distances in mm, by mesh and dominant bone",flush=True)
            for name,row in worst.items():
                print(name,*row)
    print("Exposed above 45 mm",exterior,flush=True)
    print("Peaks in mm, bind and sampled animation, rest x/z/y")
    for name,row in worst.items():
        print(name,*row)

    assert all(row[0]<=120 for row in exterior.values()),"thin edge beyond 12 cm"


if __name__=="__main__":
    run()
