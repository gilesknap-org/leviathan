"""Copy every rig and animation buffer verbatim. Replace only mesh primitives and their maps."""

import io
import json
import struct
from pathlib import Path

import numpy as np
from PIL import Image


def write(cache, charts, images, model="foreman", finish="dunmore", emission_size=1024):
    src = (cache / f"{model}.glb").read_bytes()
    size = struct.unpack_from("<I", src, 12)[0]
    d = json.loads(src[20 : 20 + size])
    src = src[28 + size :]
    views = d["bufferViews"]
    acc = d["accessors"]
    d["bufferViews"] = []
    d["accessors"] = []
    data = bytearray()

    def chunk(b, **extra):
        data.extend(bytes(-len(data) % 4))
        d["bufferViews"].append(dict(buffer=0, byteOffset=len(data), byteLength=len(b), **extra))
        data.extend(b)
        return len(d["bufferViews"]) - 1

    known = {}

    def retain(k):
        if k not in known:
            a = acc[k].copy()
            v = views[a["bufferView"]]
            start = v.get("byteOffset", 0)
            a["bufferView"] = chunk(src[start : start + v["byteLength"]])
            known[k] = len(d["accessors"])
            d["accessors"].append(a)
        return known[k]

    for clip in d["animations"]:
        for s in clip["samplers"]:
            for key in ["input", "output"]:
                s[key] = retain(s[key])
    rig = d["skins"][0]
    rig["inverseBindMatrices"] = retain(rig["inverseBindMatrices"])
    labels = [d["nodes"][i]["name"] for i in rig["joints"]]

    def attribute(k, arr):
        if k == "indices":
            a = {"type": "SCALAR", "componentType": 5125, "bufferView": chunk(arr.astype("<u4").tobytes(), target=34963)}
        else:
            joint = k == "JOINTS_0"
            a = {
                "type": "VEC" + str(arr.shape[1]),
                "componentType": 5121 if joint else 5126,
                "bufferView": chunk(arr.astype("u1" if joint else "<f4").tobytes(), target=34962),
            }
            if k == "POSITION":
                a.update(min=arr.min(0).tolist(), max=arr.max(0).tolist())
        a["count"] = len(arr)
        d["accessors"].append(a)
        return len(d["accessors"]) - 1

    for mesh in d["meshes"]:
        pieces = {k: [] for k in ["POSITION", "NORMAL", "TEXCOORD_0", "JOINTS_0", "WEIGHTS_0", "indices"]}
        start = 0
        for c in charts:
            if c["part"] != mesh["name"]:
                continue
            v = c["pos"]
            j = np.zeros((len(v), 4), dtype="u1")
            w = np.zeros((len(v), 4), dtype="f")
            w[:, 0] = 1
            if isinstance(c["skin"], str):
                j[:, 0] = labels.index(c["skin"])
            else:
                a, b, lo, hi = c["skin"]
                j[:, 0], j[:, 1] = labels.index(a), labels.index(b)
                direction = np.subtract(hi, lo)
                w[:, 1] = np.clip((v - lo) @ direction / (direction @ direction), 0, 1)
                w[:, 0] = 1 - w[:, 1]
            convert = lambda q: q[:, [0, 2, 1]] * [1, 1, -1]
            for k, q in zip(pieces, [convert(v), convert(c["normal"]), c["uv"], j, w, c["tri"].ravel() + start]):
                pieces[k].append(q)
            start += len(v)
        ind = attribute("indices", np.concatenate(pieces.pop("indices")))
        attrs = {k: attribute(k, np.concatenate(q)) for k, q in pieces.items()}
        mesh["primitives"] = [{"attributes": attrs, "indices": ind, "material": 0}]
    d["materials"] = d["materials"][:1]
    d["materials"][0]["name"] = finish
    d["textures"] = d["textures"][:4]
    d["images"] = d["images"][:4]
    for im in d["images"]:
        key = im["name"].split("_")[-1]
        im["name"] = finish + "_" + key
        out = io.BytesIO()
        image = Image.fromarray(images[key])
        # The masks and roughness vary more slowly than pigment. Leave the
        # original eight-texel chart padding around the high resolution colour.
        cap = {"normal": 2048, "orm": 2048, "emit": emission_size, "albedo": 4096}[key]
        if image.width > cap:
            image = image.resize((cap, cap), Image.Resampling.BOX)
        image.save(out, format="JPEG", quality=95, subsampling=0)
        im["bufferView"] = chunk(out.getvalue())
    data.extend(bytes(-len(data) % 4))
    d["buffers"] = [{"byteLength": len(data)}]
    meta = json.dumps(d, separators=(",", ":")).encode()
    meta += b" " * (-len(meta) % 4)
    out = (
        struct.pack("<4sIII4s", b"glTF", 2, 28 + len(meta) + len(data), len(meta), b"JSON")
        + meta
        + struct.pack("<I4s", len(data), b"BIN\0")
        + data
    )
    (Path(__file__).resolve().parents[2] / f"game/models/creatures/{model}.glb").write_bytes(out)
    print("Wrote", len(out), "bytes")
