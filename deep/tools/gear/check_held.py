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
