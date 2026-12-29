"""Use the existing GLB's rest transforms and exact animation samples, even for grounded clips."""
import json
import struct


def read(path):
    with path.open("rb") as f:
        assert f.read(8) == b"glTF\2\0\0\0"
        _, size, tag = struct.unpack("<II4s", f.read(12))
        assert tag == b"JSON"
        doc = json.loads(f.read(size))
        size, tag = struct.unpack("<I4s", f.read(8))
        assert tag == b"BIN\0"
        return doc, f.read(size)


def transplant(reference, fresh, output):
    old, data = read(reference)
    doc, new = read(fresh)
    # Blender may enumerate the mesh objects in a different order. Bone order must match.
    joints = lambda d: [d["nodes"][i]["name"] for i in d["skins"][0]["joints"]]
    assert joints(old) == joints(doc)
    for i in old["skins"][0]["joints"]:
        assert doc["nodes"][i]["name"] == old["nodes"][i]["name"]
        doc["nodes"][i] = old["nodes"][i]
    binary = bytearray(new)
    copied = {}

    def copy(index):
        if index not in copied:
            accessor = old["accessors"][index].copy()
            view = old["bufferViews"][accessor["bufferView"]].copy()
            off = view.get("byteOffset", 0)
            view["byteOffset"] = len(binary)
            binary.extend(data[off:off + view["byteLength"]])
            binary.extend(bytes(-len(binary) % 4))
            accessor["bufferView"] = len(doc["bufferViews"])
            doc["bufferViews"].append(view)
            copied[index] = len(doc["accessors"])
            doc["accessors"].append(accessor)
        return copied[index]

    doc["skins"][0]["inverseBindMatrices"] = copy(old["skins"][0]["inverseBindMatrices"])
    doc["animations"] = old["animations"]
    for clip in doc["animations"]:
        for s in clip["samplers"]:
            for key in ("input", "output"):
                s[key] = copy(s[key])
    write(doc,binary,output)


def write(doc,binary,output):
    doc["buffers"][0]["byteLength"] = len(binary)
    raw = json.dumps(doc, separators=(",", ":")).encode()
    raw += b" " * (-len(raw) % 4)
    output.write_bytes(struct.pack("<4sIII4s", b"glTF", 2, 28 + len(raw) + len(binary), len(raw), b"JSON")
                       + raw + struct.pack("<I4s", len(binary), b"BIN\0") + binary)
