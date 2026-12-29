"""Check the rig and all animation tracks byte for byte against the old GLB."""
from pathlib import Path
from transfer import read
import sys
import struct


def samples(d, data, i):
    a = d["accessors"][i].copy()
    view = d["bufferViews"][a.pop("bufferView")]
    start = view.get("byteOffset", 0)
    return a, data[start:start+view["byteLength"]]


def check_surface(doc, data, surface):
    # The Blender export here uses separate, tightly packed buffer views.
    def unpack(index, width):
        info, raw = samples(doc, data, index)
        dtype = {5121:"B", 5123:"H", 5125:"I", 5126:"f"}[info["componentType"]]
        chunk = struct.Struct("<" + str(width) + dtype)
        start = info.get("byteOffset", 0)
        count = info["count"] // (width if info["type"] == "SCALAR" else 1)
        return chunk.iter_unpack(raw[start:start + count * chunk.size])

    attributes = surface["attributes"]
    weights = unpack(attributes["WEIGHTS_0"], 4)
    joints = unpack(attributes["JOINTS_0"], 4)
    limit = len(doc["skins"][0]["joints"])
    for w, j in zip(weights, joints, strict=True):
        assert min(w) >= 0 and abs(sum(w)-1) < .0001 and max(j) < limit
    uv = list(unpack(attributes["TEXCOORD_0"], 2))
    smallest = 1.
    for i,j,k in unpack(surface["indices"], 3):
        (x,y),(a,b),(u,v) = uv[i],uv[j],uv[k]
        area = abs((a-x)*(v-y) - (b-y)*(u-x)) / 2
        assert area > 0, "Collapsed UV triangle"
        smallest = min(smallest, area)
    print("  minimum UV area", smallest, "weight sums and joint indices valid")


def inspect(path, verify=False):
    d,data = read(path)
    skin, = d["skins"]
    rig = [d["nodes"][i] for i in skin["joints"]]
    bind = samples(d,data,skin["inverseBindMatrices"])
    names = sorted(n["name"] for n in d["nodes"] if "mesh" in n)
    clips = d.get("animations", [])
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
        if verify:
            check_surface(d, data, p)
    return rig,bind,names,clips,len(surfaces),sorted(m["name"] for m in d["materials"])


if __name__=="__main__":
    before,after = map(Path,sys.argv[1:])
    for key,x,y in zip(["rig","bind","meshes","animation samples","draws","materials"],inspect(before),inspect(after, True)):
        assert x == y,key
    print("PASS: rig, bind matrices, meshes, tracks, surfaces and materials")
