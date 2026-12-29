"""Count source and imported file bytes. Run after paired.sh prepare and Godot import."""
from pathlib import Path
import re


def measure(folder, kind):
    total = 0
    for ext in ["glb", "jpg", "png"]:
        files = list(folder.glob(kind + ("." if ext == "glb" else "_*.") + ext))
        imported = []
        for path in files:
            settings = path.with_suffix(path.suffix + ".import").read_text()
            target = re.search(r'^path(?:\.bptc)?="res://([^"]+)"', settings, re.M)
            imported.append(Path("game") / target[1])
        size = sum(f.stat().st_size for f in imported)
        print(kind, folder, ext, len(files), "source", sum(f.stat().st_size for f in files), "imported", size)
        total += size
    return total


if __name__ == "__main__":
    delta = 0
    for name in ["host", "skitter"]:
        old = measure(Path("game/tide_donors"), name)
        new = measure(Path("game/models/creatures"), name)
        print(name, old, new, "delta", new - old)
        delta += new - old
    print("Imported change", delta, "bytes", round(delta / 2**20, 2), "MiB")
