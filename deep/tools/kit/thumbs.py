"""Thumbnails for the catalogue. thumbs.py <out dir> [names or globs]"""
import fnmatch
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import preview as P  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
out = Path(args[0])
size = 400
for folder in ("kit", "props"):
    f = P.MODELS / folder / "catalogue.json"
    if not f.exists():
        continue
    for name, d in json.loads(f.read_text()).items():
        if args[1:] and not any(fnmatch.fnmatch(name, a) for a in args[1:]):
            continue
        (out / folder).mkdir(parents=True, exist_ok=True)
        path = out / folder / f"{name}.png"
        inside = {"corridor": (0, -1.95 - 1.9, 1.75, 0, 2, 1.5), "mine_tunnel": (0, -3.6, 1.7, 0, 2, 1.5), "vent_duct": (0, -3.4, .7, 0, 2, .6)}
        key = next((k for k in inside if name.startswith(k) and name != "corridor_bulkhead"), None)
        if key:
            P.setup((size, size), 24, .5)
            P.load(name, folder)
            c = inside[key]
            if name.endswith("_end") or name.endswith("_corner"):
                c = (c[0], -c[1], c[2], c[3], -c[4], c[5])
            if name.endswith("_corner"):
                P.light("POINT", (.6, .2, 2.3), 60, (1, .9, .75), .2)
            P.light("POINT", (0, .2, 2.3 if key != "vent_duct" else .9), 70 if key != "vent_duct" else 12, (1, .9, .75), .2)
            P.light("AREA", (c[0], c[1], 2.2), 60, (.7, .85, 1), 1, (0, 0, 1.4))
            P.shoot(path, c[:3], c[3:], 19)
        else:
            pitch = d.get("pitch", 18)
            if name.startswith("ceiling"):
                pitch = -28
            if name.startswith("floor"):
                pitch = 38
            P.thumb(name, folder, path, d.get("yaw", 30), pitch, (size, size))
