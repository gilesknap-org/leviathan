"""Check the render poses and require the original rig, clip and gameplay data."""
import hashlib
from pathlib import Path
import sys


def digest(path):
    return hashlib.sha256(path.read_bytes()).digest()


def poses(path):
    return [line for line in path.read_text(errors='replace').splitlines() if line.startswith("POSE ")]


base = Path(sys.argv[1])
current = Path(__file__).resolve().parents[2] / 'game'
frames = Path(sys.argv[2])
for mask in ('models/gear/fp_*.glb', 'models/gear/fp_*.json', 'core/weapons/*.gd',
             'core/weapons/data/*.tres', 'core/player/player_view.gd'):
    files = sorted(base.glob(mask))
    assert files, mask
    for path in files:
        assert digest(path) == digest(current / path.relative_to(base)), path
    print('Identical to reference', mask, len(files))

for size in ('1920x1080', '3840x2160'):
    old, new = [frames / state / size for state in ('old', 'new')]
    before, after = poses(old / 'log.txt'), poses(new / 'log.txt')
    assert len(before) == 6 and before == after, (before, after)
    assert len(list(old.glob('*.jpg'))) == len(list(new.glob('*.jpg'))) == 12
    materials = [s for s in (new / 'log.txt').read_text(errors='replace').splitlines() if s.startswith('MATERIAL ')]
    assert len(materials) == 6 and all(s.count('res://models/gear/wear/') == 2 for s in materials), materials
    print(size, 'all six held transforms, muzzle positions and FOVs match, six surface materials loaded')

# The original JPEGs remain available for the GLB importer and the ABBA test.
# Count only the surface sets an equipped scene references. Emission is unchanged.
def inventory(game):
    import json
    import re

    gear = game / "models/gear"
    assigned = set()
    triangles = {}
    for model in sorted(gear.glob("fp_*.glb")):
        raw = model.read_bytes()
        doc = json.loads(raw[20:20+int.from_bytes(raw[12:16], "little")])
        triangles[model.stem] = sum(doc["accessors"][prim["indices"]]["count"] // 3
                                    for mesh in doc["meshes"] for prim in mesh["primitives"])
        changed = "res://models/gear/finish.gd" in model.with_suffix(".glb.import").read_text()
        for image in doc["images"]:
            name = image["name"]
            if changed and not name.endswith("_emit"):
                resource = gear / "wear" / (name.removeprefix("fp_") + ".jpg")
            else:
                resource = gear / (model.stem + "_" + name + ".jpg")
            assigned.add(resource)
    imported = set()
    for jpg in sorted(assigned):
        deps = jpg.with_suffix('.jpg.import').read_text()
        destination = re.search(r'^path(?:\.(?:s3tc|bptc))?="res://([^"]+)"', deps, re.M)
        assert destination, jpg
        imported.add(game / destination[1])
    print("Triangles per equipped model including hands", triangles)
    print("Distinct JPEGs", len(assigned), "source bytes", sum(f.stat().st_size for f in assigned),
          "imported MiB", round(sum(f.stat().st_size for f in imported) / 1048576, 3))
    return triangles


assert inventory(base) == inventory(current)
print("Additional source bytes", sum(f.stat().st_size for f in (current / "models/gear/wear").glob("*.jpg")))
