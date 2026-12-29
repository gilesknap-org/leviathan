"""Blender. Fit bracing lofts to the listening organs or to the shield's existing hinges."""
import os
import sys
import pickle
from pathlib import Path
import numpy as np
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here),str(here.parent/"bracing"),str(here.parent)]
from transfer import read
import surface as mesh
from mathutils.bvhtree import BVHTree


def main():
    root = Path(os.environ["CREATURE_CACHE"])
    name = sys.argv[-1]
    if name=="stalker":
        from listener import sculpt
    else:
        from fan import sculpt
    sculpt()
    doc,_ = read(root/(name+".glb"))
    names = [doc["nodes"][i]["name"] for i in doc["skins"][0]["joints"]]
    patches = mesh.patches
    for p in patches:
        q = p["points"].reshape(-1,3)
        f = p.pop("bone")
        w = np.zeros((len(q),len(names)))
        for b,val in (f(q) if callable(f) else {f:1}).items():
            w[:,names.index(b)] = val
        ids = np.argsort(-w)[:,:4]
        weights = np.take_along_axis(w,ids,axis=1)
        p.update(joints=ids,weights=weights/weights.sum(axis=1,keepdims=True))
    groups = list(dict.fromkeys(p["group"] for p in patches))
    for group in groups:
        pieces = [p for p in patches if p["group"]==group]
        print(group,sum(len(p["faces"]) for p in pieces),flush=True)
        mesh.patches = pieces
        mesh.occlusion(10 if os.getenv("DRAFT") else 28)
    with (root/(name+".pkl")).open("wb") as out:
        pickle.dump(patches,out)


if __name__=="__main__":
    main()
