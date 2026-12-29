"""Compress the pictures of the models for the graphics card. Godot takes them out of each .glb and stores them without loss,
which makes them several times larger, in the download and on the card, and slow to load.

Run after `run.sh import` has met a new model, then import again. A model that is built anew keeps its settings.
Only pictures still without loss are touched.
"""
import re
from pathlib import Path

GAME = Path(__file__).resolve().parents[1] / "game"
# BC7: the smaller format leaves blocks and a tint. Normal maps are not marked as such, or their distant sizes come out with
# sharper bumps than the models were made with
WANT = {"compress/mode": "2", "compress/high_quality": "true", "compress/normal_map": "2", "detect_3d/compress_to": "0"}
for f in sorted(GAME.rglob("*.import")):
    s = f.read_text()
    if "generator_parameters" not in s or "compress/mode=0\n" not in s:
        continue
    for k, v in WANT.items():
        s = re.sub(rf"^{k}=.*$", f"{k}={v}", s, flags=re.M)
    f.write_text(s)
    print("set", f.relative_to(GAME))
