"""Compare the skinned silhouettes at animation keys, including the haul loop and contacts.

For these two GLBs the binds, nodes and motion buffers have already been proven
identical by check.py. This tool compares the skin itself, in the rig's space.
"""

import json
import struct
import sys
from pathlib import Path

import numpy as np


def load(path):
    raw = Path(path).read_bytes()
    size = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20 : 20 + size])

    def data(i):
        a = doc["accessors"][i]
        view = doc["bufferViews"][a["bufferView"]]
        dtype = {5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]]
        return np.frombuffer(memoryview(raw)[28 + size + view.get("byteOffset", 0) :][: view["byteLength"]], dtype).reshape(
            a["count"], -1
        )

    return doc, data


def skins(doc, data):
    out = []
    for mesh in doc["meshes"]:

        def read(key, mesh=mesh):
            return np.vstack([data(p["attributes"][key]) for p in mesh["primitives"]])

        points = read("POSITION")
        points = np.column_stack((points, np.ones(len(points), "f")))
        w = read("WEIGHTS_0")
        j = read("JOINTS_0")
        out.append([(points[ids] * w[ids, k, None], j[ids, k], ids) for k in range(4) if len(ids := np.flatnonzero(w[:, k]))])
    return out


def extent(skin, mat, axis=None):
    x = np.zeros((max(int(i.max()) for _, _, i in skin) + 1, 3), "f")
    for p, j, ids in skin:
        x[ids] += np.einsum("ijk,ik->ij", mat[j, :3, :], p)
    if axis is not None:
        index = (x.argmin(0) if axis < 3 else x.argmax(0))[axis % 3]
        # Return the offending point in Blender rest coordinates.
        rest = sum((points[np.searchsorted(ids, index)] for points, _, ids in skin if index in ids), np.zeros(4))
        return (rest[[0, 2, 1]] * [1, -1, 1]).round(3).tolist()
    return np.r_[x.min(0), x.max(0)]


def poses(doc, data, clip):
    rig = doc["skins"][0]
    joint = rig["joints"]
    inv = data(rig["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    nodes = doc["nodes"]
    parent = {i: j for j, n in enumerate(nodes) for i in n.get("children", [])}
    keys = []
    for target in clip["channels"]:
        chan = clip["samplers"][target["sampler"]]
        key = target["target"]
        keys.append((key["node"], key["path"], data(chan["input"]).ravel(), data(chan["output"])))
    for t in sorted(set(np.concatenate([k[2] for k in keys]))):
        vals = [n.copy() for n in nodes]
        for i, name, times, values in keys:
            vals[i][name] = values[max(0, times.searchsorted(t, side="right") - 1)]
        mats = {}

        def world(i, mats=mats, vals=vals):
            if i not in mats:
                n = vals[i]
                x, y, z, w = n.get("rotation", (0, 0, 0, 1))
                m = np.eye(4, dtype="f")
                m[:3, :3] = np.array(
                    [
                        [1 - 2 * (y * y + z * z), 2 * (x * y - w * z), 2 * (x * z + w * y)],
                        [2 * (x * y + w * z), 1 - 2 * (x * x + z * z), 2 * (y * z - w * x)],
                        [2 * (x * z - w * y), 2 * (y * z + w * x), 1 - 2 * (x * x + y * y)],
                    ]
                ) * n.get("scale", [1, 1, 1])
                m[:3, 3] = n.get("translation", [0, 0, 0])
                mats[i] = world(parent[i]) @ m if i in parent else m
            return mats[i]

        yield t, np.stack([world(i) for i in joint]) @ inv


def main(a, b):
    doc, data = load(a)
    old = skins(doc, data)
    new = skins(*load(b))
    worst = 0.0
    for clip in doc["animations"]:
        diff = []
        samples = []
        for t, mat in poses(doc, data, clip):
            samples.append((t, mat))
            diff.append(np.stack([extent(y, mat) - extent(x, mat) for x, y in zip(old, new)]))
        diff = np.array(diff)
        worst = max(worst, np.abs(diff).max())
        delta = np.rint(1000 * diff).astype(int)
        for axis, largest in enumerate(abs(delta[:, 0]).max(0)):
            if largest > 80:
                idx = abs(delta[:, 0, axis]).argmax()
                t, mat = samples[idx]
                print(axis, delta[idx, 0, axis], round(float(t), 2), extent(old[0], mat, axis), extent(new[0], mat, axis))
        print(clip["name"], len(diff), "keys; body mm", abs(delta[:, 0]).max(0), "sacs mm", abs(delta[:, 1:]).max(), flush=True)
    if worst > 0.08:
        raise SystemExit(f"Posed mesh bounds moved {worst * 1000:.1f} mm, exceeding the 80 mm limit")


if __name__ == "__main__":
    main(*sys.argv[1:])
