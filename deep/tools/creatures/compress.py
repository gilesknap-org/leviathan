"""Set BC7 only for the rebuilt creature's embedded textures and projected tissue masks, between two imports."""
import re
import sys
from pathlib import Path

folder = Path(__file__).resolve().parents[2] / "game/models/creatures"
for name in sys.argv[1:]:
    for f in sorted(folder.glob(name + "_*.import")):
        if not f.name.endswith((".jpg.import", "_living.png.import")):
            continue
        s = f.read_text()
        if name != "case_shared" and "generator_parameters" not in s and not f.name.endswith("_living.png.import"):
            continue
        for key, val in {"mipmaps/generate": "true", "compress/mode": 2, "compress/high_quality": "true",
                         "compress/normal_map": 2, "detect_3d/compress_to": 0}.items():
            s = re.sub(rf"^{key}=.*$", f"{key}={val}", s, flags=re.M)
        if f.read_text() != s:
            f.write_text(s)
        if '"vram_texture": false' in s:
            # The editor caches a generated file by its source mtime.
            f.with_suffix("").touch()
        print(f.name)
