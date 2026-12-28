"""Report triangle, surface and image counts and real imported file sizes after run.sh import."""
import json
import re
import struct
import sys
from pathlib import Path

game = Path(__file__).resolve().parents[2] / "game"
for cid in sys.argv[1:]:
    path = game / "models/creatures" / (cid + ".glb")
    with path.open("rb") as stream:
        stream.seek(12)
        length, tag = struct.unpack("<I4s", stream.read(8))
        assert tag == b"JSON"
        model = json.loads(stream.read(length))
    primitives = [p for m in model["meshes"] for p in m["primitives"]]
    print(cid, "tris", sum(model["accessors"][p["indices"]]["count"]//3 for p in primitives),
          "draw surfaces", len(primitives), "GLB", path.stat().st_size, "bytes")
    total = 0
    for image in model["images"]:
        f = path.parent / (cid + "_" + image["name"] + ".jpg")
        settings = Path(str(f) + ".import").read_text()
        dest = re.search(r'^path(?:\.(?:s3tc|bptc))?="res://(.+)"', settings, re.M)[1]
        ctex = game/dest
        with ctex.open("rb") as stream:
            magic, version, w, h = struct.unpack("<4sIII", stream.read(16))
            assert magic == b"GST2"
        total += ctex.stat().st_size
        print("  ", image["name"], w, h, "BC7" if ".bptc." in dest else "other", "source", f.stat().st_size, "ctex", ctex.stat().st_size)
    print("Imported textures %.3f MiB" % (total/2**20))
