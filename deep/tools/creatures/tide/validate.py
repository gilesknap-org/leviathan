"""Check the rig and all animation tracks byte for byte against the old GLB."""
from pathlib import Path
from transfer import read
import sys


def samples(d, data, i):
    a = d["accessors"][i].copy()
    view = d["bufferViews"][a.pop("bufferView")]
    start = view.get("byteOffset", 0)
    return a, data[start:start+view["byteLength"]]


def inspect(path):
    d,data = read(path)
    skin, = d["skins"]
    rig = [d["nodes"][i] for i in skin["joints"]]
    bind = samples(d,data,skin["inverseBindMatrices"])
    names = sorted(n["name"] for n in d["nodes"] if "mesh" in n)
    clips = d["animations"]
    for clip in clips:
        for s in clip["samplers"]:
            for k in ("input","output"):
                s[k] = samples(d,data,s[k])
    surfaces = [p for m in d["meshes"] for p in m["primitives"]]
    triangles = sum(d["accessors"][p["indices"]]["count"]//3 for p in surfaces)
    print(path.name,len(rig),"bones",len(clips),"clips",names,len(surfaces),"surfaces",
          triangles,"triangles",path.stat().st_size,"bytes")
    for p in surfaces:
        assert {"POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"} <= p["attributes"].keys()
        assert "JOINTS_1" not in p["attributes"]
    return rig,bind,names,clips,len(surfaces),sorted(m["name"] for m in d["materials"])


if __name__=="__main__":
    before,after = map(Path,sys.argv[1:])
    for key,x,y in zip(["rig","bind","meshes","animation samples","draws","materials"],inspect(before),inspect(after)):
        assert x == y,key
    print("PASS: rig, bind matrices, meshes, tracks, surfaces and materials")
