"""Compare the production GLB with the untouched reference, before Godot gets to it."""

import json
import struct
import sys
from pathlib import Path


def read(path):
    raw = Path(path).read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    meta = json.loads(raw[20 : 20 + length])
    binary = raw[28 + length :]

    def stream(i):
        item = meta["accessors"][i].copy()
        view = meta["bufferViews"][item.pop("bufferView")]
        start = view.get("byteOffset", 0)
        return item, binary[start : start + view["byteLength"]]

    for clip in meta["animations"]:
        for sampler in clip["samplers"]:
            for k in ("input", "output"):
                sampler[k] = stream(sampler[k])
    for rig in meta["skins"]:
        rig["inverseBindMatrices"] = stream(rig["inverseBindMatrices"])
    for mesh in meta["meshes"]:
        for part in mesh["primitives"]:
            for k in ("POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0"):
                assert k in part["attributes"]
    return meta


def check(old, new):
    a, b = map(read, (old, new))
    for k in ("nodes", "skins", "animations", "scenes", "scene"):
        assert a[k] == b[k], k
    assert [m["name"] for m in a["meshes"]] == [m["name"] for m in b["meshes"]]
    total = 0

    def extent(doc, mesh):
        positions = [doc["accessors"][p["attributes"]["POSITION"]] for p in mesh["primitives"]]
        return [fn(p[key][axis] for p in positions) for key, fn in [("min", min), ("max", max)] for axis in range(3)]

    for oldmesh, m in zip(a["meshes"], b["meshes"]):
        (part,) = m["primitives"]
        n = b["accessors"][part["indices"]]["count"] // 3
        delta = [round(1000 * (right - left)) for left, right in zip(extent(a, oldmesh), extent(b, m))]
        print(m["name"], n, "rest bounds change (mm)", delta)
        total += n
    assert total <= 120000
    print(total, "triangles,", len(b["animations"]), "identical clips and", len(b["skins"][0]["joints"]), "identical binds")


if __name__ == "__main__":
    check(*sys.argv[1:])
