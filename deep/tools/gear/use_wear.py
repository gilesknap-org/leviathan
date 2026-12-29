"""Assign the import hook to the original gear and compress just the new maps."""
import re
from pathlib import Path

gear = Path(__file__).resolve().parents[2] / 'game/models/gear'
for src in sorted((gear / "wear").glob("*.jpg")):
    imp = src.with_suffix(".jpg.import")
    text = imp.read_text()
    for key, val in {"mipmaps/generate": "true", "compress/mode": 2, "compress/high_quality": "true",
                     "compress/normal_map": 2, "detect_3d/compress_to": 0}.items():
        text = re.sub(rf"^{key}=.*$", f"{key}={val}", text, flags=re.M)
    if text != imp.read_text():
        imp.write_text(text)
        src.touch()
for f in sorted(gear.glob("fp_*.glb")):
    item = f.stem.removeprefix('fp_')
    if not all((gear / 'wear' / f'{name}_{kind}.jpg').exists()
               for name in ('arms', item) for kind in ('color', 'normal', 'orm')):
        continue
    imp = f.with_suffix('.glb.import')
    s = imp.read_text()
    hook = 'import_script/path="res://models/gear/finish.gd"'
    if 'import_script/path=""' in s:
        imp.write_text(s.replace('import_script/path=""', hook))
    elif hook not in s:
        raise RuntimeError(f"Unexpected import hook in {imp}")
    f.touch()
    print(f.name)
