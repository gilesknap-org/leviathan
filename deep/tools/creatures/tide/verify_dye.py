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
    # Only the previously unused mask alpha may change. Reprojecting the
    # archived blank is optional on a machine without the fitting cache.
    from io import BytesIO
    import os
    from PIL import Image
    import numpy as np
    mask_path = Path("game/models/creatures/host_body_living.png")
    old_png = subprocess.check_output(["git", "show", f"{commit}:deep/{mask_path}"])
    original = np.asarray(Image.open(BytesIO(old_png)).convert("RGB"))
    current = np.asarray(Image.open(mask_path))
    assert current.shape == (1024, 1024, 4)
    assert np.array_equal(current[:, :, :3], original)
    assert current[:, :, 3].min() < 20 and current[:, :, 3].max() == 255
    print("PASS original material RGB channels preserved")
    blank = Path(os.environ.get("CREATURE_CACHE", "."))/"shift/blank.glb"
    if blank.is_file():
        from coal import apply
        assert np.array_equal(apply(*read(blank), original), current)
        print("PASS reproduced soot mask from the bind pose")
