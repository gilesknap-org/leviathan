"""Lists files that scenes and resources of the project ask for and that are not there: missing.py <game folder>

Godot leaves out whatever fails to load and carries on, so a level without its buildings still exports and starts.
"""
import pathlib
import re
import struct
import subprocess
import sys

game = pathlib.Path(sys.argv[1])
wanted = re.compile(rb'res://([\w./-]+\.(?:res|scn|tres|tscn|glb|gd|gdshader|ogg|webp|jpg|png|json))(?!\w)')
skip = {'.godot', 'tests', 'test', 'build', 'example'}


def content(path):
    data = path.read_bytes()
    if data[:4] != b'RSCC':
        return data
    # Godot's compressed container: mode, block size, whole size, the size of each block, the blocks
    _, block, whole = struct.unpack_from('<3I', data, 4)
    count = whole // block + 1
    sizes = struct.unpack_from('<%dI' % count, data, 16)
    start = 16 + 4 * count
    return subprocess.run(['zstd', '-dcq'], input=data[start:start + sum(sizes)], capture_output=True, check=True).stdout


bad = 0
for path in sorted(game.rglob('*')):
    if path.suffix in ('.scn', '.res', '.tscn', '.tres') and not skip & set(path.relative_to(game).parts):
        for name in sorted(set(wanted.findall(content(path)))):
            if not (game / name.decode()).exists():
                print(f'{path.relative_to(game)} needs {name.decode()}, which is missing')
                bad += 1
sys.exit(1 if bad else 0)
