"""Measure the change in outline on the original bones. Run through run.sh blender."""
from pathlib import Path
import sys
import numpy as np
from mathutils.bvhtree import BVHTree
sys.path.insert(0, str(Path(__file__).resolve().parent))
from transfer import read


def shapes(path):
    d, data = read(path)

    def array(i):
        a = d["accessors"][i]
        view = d["bufferViews"][a["bufferView"]]
        assert "byteStride" not in view
        off = view.get("byteOffset", 0) + a.get("byteOffset", 0)
        dtype = {5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
        n = {"VEC3":3,"SCALAR":1}[a["type"]]
        return np.frombuffer(data, dtype, count=a["count"]*n, offset=off).reshape((-1,3))

    out = {}
    verts,faces = [],[]
    offset = 0
    for node in d["nodes"]:
        if "mesh" in node:
            p, = d["meshes"][node["mesh"]]["primitives"]
            xyz = array(p["attributes"]["POSITION"])
            tris = array(p["indices"])
            verts.append(xyz)
            faces.append(tris.astype(np.int32)+offset)
            offset += len(xyz)
            out[node["name"]] = (xyz,BVHTree.FromPolygons(xyz.tolist(), tris.tolist(), all_triangles=True))
    if len(verts)>1:
        v = np.vstack(verts)
        out["assembly"] = (v,BVHTree.FromPolygons(v.tolist(),np.vstack(faces).tolist(),all_triangles=True))
    return out


if __name__ == "__main__":
    a,b = map(Path,sys.argv[sys.argv.index("--")+1:])
    old,new = shapes(a),shapes(b)
    for src,dst in [(new,old),(old,new)]:
        for name,(v,_) in src.items():
            tree = dst[name][1]
            dist = np.array([tree.find_nearest(p)[3] for p in v])
            print(name,"new to old" if src is new else "old to new",
                  "p50,p95,p99,max mm",np.round(1000*np.percentile(dist,[50,95,99,100]),2),
                  "max at",v[dist.argmax()])
