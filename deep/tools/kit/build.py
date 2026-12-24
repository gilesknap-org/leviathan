"""Build glbs. Run through deep/tools/run.sh blender deep/tools/kit/build.py [name or prefix* ...]"""
import fnmatch
import importlib
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import kitlib  # noqa: E402

for f in sorted(Path(__file__).parent.glob("*_*.py")):
    if f.stem.startswith(("kit_", "props_")):
        importlib.import_module(f.stem)

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, make in kitlib.REGISTRY.items():
    if args and not any(fnmatch.fnmatch(name, a) for a in args):
        continue
    t = time.time()
    a = make()
    out = kitlib.ROOT / "game/models" / a.folder / f"{name}.glb"
    out.parent.mkdir(parents=True, exist_ok=True)
    s = kitlib.export(a, out)
    index = out.parent / "catalogue.json"
    data = json.loads(index.read_text()) if index.exists() else {}
    data[name] = {"use": a.use, "size": s["size"], "tris": s["tris"], "materials": s["mats"], "origin": a.origin, "sockets": a.sockets, "yaw": a.yaw,
                  "min": [round(s["lo"][0], 2), round(s["lo"][2], 2), round(-s["hi"][1], 2)], "max": [round(s["hi"][0], 2), round(s["hi"][2], 2), round(-s["lo"][1], 2)],
                  "nodes": [p.name for p in a.parts] + [e[0] for e in a.empties]}
    index.write_text(json.dumps(dict(sorted(data.items())), indent=1) + "\n")
    print(f"BUILT {name:28} {s['tris']:6} tris {len(s['mats'])} mats {s['size']} {time.time() - t:.1f}s" + ("  OVER BUDGET" if s["tris"] > a.budget else ""), flush=True)
