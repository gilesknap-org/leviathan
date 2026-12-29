"""Export a replacement skin on the shipped rig. Run in Blender after the model step.

The clip scripts re-seat feet and dying bodies against each new mesh. For a
purely visual replacement copy the shipped tracks, including root corrections,
verbatim instead. The current game file can be used as its own reference.
"""
import numpy as np
import json
import struct
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from lib import build


def read(path):
    raw = path.read_bytes()
    n, = struct.unpack_from("<I", raw, 12)
    return json.loads(raw[20:20+n]), raw[28+n:]


def replace(path, reference, extra_images=()):
    original, source = read(reference)
    model, data = read(path)
    assert not model.get("animations")
    assert len(model["meshes"]) == len(original["meshes"])
    for material in model["materials"]:
        assert "normalTexture" in material and "occlusionTexture" in material, material["name"]
        assert "metallicRoughnessTexture" in material["pbrMetallicRoughness"]
    assert sorted(i["name"] for i in model["images"]) == sorted([i["name"] for i in original["images"]] + list(extra_images))
    assert [n["name"] for n in original["nodes"]] == [n["name"] for n in model["nodes"]]
    assert original["skins"][0]["joints"] == model["skins"][0]["joints"]
    for old, new in zip(original["nodes"], model["nodes"]):
        for key in ("children", "skin", "mesh"):
            assert old.get(key) == new.get(key), (old["name"], key)
        for key, default in (("translation", [0]*3), ("rotation", [0,0,0,1]), ("scale", [1]*3)):
            assert np.allclose(old.get(key, default), new.get(key, default), atol=1e-6), (old["name"], key)
    model["nodes"] = original["nodes"]
    payload = bytearray(data)
    def binds(doc):
        accessor = doc["accessors"][doc["skins"][0]["inverseBindMatrices"]]
        view = doc["bufferViews"][accessor["bufferView"]]
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        return slice(start, start + accessor["count"] * 64)
    old_bind = source[binds(original)]
    assert np.allclose(np.frombuffer(old_bind, "<f4"), np.frombuffer(data[binds(model)], "<f4"), atol=1e-6)
    payload[binds(model)] = old_bind
    # Each Blender animation accessor has its own tightly packed view.
    remap = {}
    for clip in original["animations"]:
        for sampler in clip["samplers"]:
            for key in ("input", "output"):
                idx = sampler[key]
                if idx not in remap:
                    a = original["accessors"][idx].copy()
                    view = original["bufferViews"][a["bufferView"]].copy()
                    start = view.get("byteOffset", 0)
                    view["byteOffset"] = len(payload)
                    payload.extend(source[start:start+view["byteLength"]])
                    payload.extend(bytes(-len(payload) % 4))
                    a["bufferView"] = len(model["bufferViews"])
                    model["bufferViews"].append(view)
                    remap[idx] = len(model["accessors"])
                    model["accessors"].append(a)
                sampler[key] = remap[idx]
    model["animations"] = original["animations"]
    model["buffers"][0]["byteLength"] = len(payload)
    header = json.dumps(model, separators=(",", ":")).encode()
    header += b" " * (-len(header) % 4)
    return (struct.pack("<4sIII4s", b"glTF", 2, len(header)+len(payload)+28, len(header), b"JSON")
            + header + struct.pack("<I4s", len(payload), b"BIN\0") + payload)


if __name__ == "__main__":
    name, *args = sys.argv[sys.argv.index("--")+1:]
    target = HERE.parents[1] / "game/models/creatures" / (name + ".glb")
    build.load(name)
    fresh = build.CACHE / (name + "_skin.glb")
    build.export(fresh)
    fresh.write_bytes(replace(fresh, Path(args[0]) if args else target))
    if args:
        from fit import check
        check(Path(args[0]), fresh)
    target.write_bytes(fresh.read_bytes())
    if "turn" in args[1:]:
        import runpy
        sys.argv = [str(HERE / "verify.py"), "--", name, "turn"]
        runpy.run_path(sys.argv[0], run_name="__main__")
