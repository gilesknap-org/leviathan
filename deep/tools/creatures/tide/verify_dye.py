"""Check the entire outfit byte stream outside vertex colours, against the film cut.

From deep/ use tools/run.sh python python3 tools/creatures/tide/verify_dye.py [commit]
"""
from pathlib import Path
import subprocess
import sys
from transfer import read


def check(path, baseline):
    doc, buf = read(path)
    fitted = bytearray(path.read_bytes())
    original = subprocess.check_output(["git", "show", f"{baseline}:deep/{path}"])
    assert fitted != original, f"{path} still has the previous dyes"
    start = len(fitted) - len(buf)
    for mesh in doc["meshes"]:
        for primitive in mesh["primitives"]:
            attr = doc["accessors"][primitive["attributes"]["COLOR_0"]]
            view = doc["bufferViews"][attr["bufferView"]]
            assert attr["type"] == "VEC4" and attr["componentType"] == 5121
            assert view["byteLength"] == attr["count"] * 4
            assert not view.get("byteStride") and not attr.get("byteOffset")
            lo = start + view.get("byteOffset", 0)
            hi = lo + view["byteLength"]
            fitted[lo:hi] = original[lo:hi]
    assert fitted == original, f"{path} has changes outside COLOR_0"
    print(path, "only COLOR_0 changed")


if __name__ == "__main__":
    commit = sys.argv[1] if len(sys.argv) > 1 else "c6ee34f3"
    for number in range(1, 11):
        check(Path(f"game/models/creatures/miner_{number}.glb"), commit)
