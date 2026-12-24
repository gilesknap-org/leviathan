"""Give every kit texture sensible 3D import settings (VRAM compression, mipmaps). Run after `run.sh import`, then import again."""
import re
from pathlib import Path

G = Path(__file__).resolve().parents[2] / "game"
for f in [*G.glob("world/textures/*/*.import"), *G.glob("models/props/**/*.import"), *G.glob("models/kit/*.import")]:
    if f.name.endswith(".glb.import"):
        continue
    s = f.read_text()
    want = {"compress/mode": "2", "mipmaps/generate": "true", "detect_3d/compress_to": "0", "compress/normal_map": "1" if f.name.startswith("normal") else "0",
            "compress/high_quality": "true" if "decals" in str(f) else "false"}
    new = s
    for k, v in want.items():
        new = re.sub(rf"^{k}=.*$", f"{k}={v}", new, flags=re.M)
    if new != s:
        f.write_text(new)
        print("set", f.relative_to(G))
