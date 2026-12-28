"""Compares what the game's scenes and resources hold in the project and in the finished pack:

  stored.py <game folder> <values of the project> <values of the pack>      both written by stored.gd

Godot can lose a value in the export without a word: once every fight in every level had lost its enemies.
"""
import pathlib
import re
import sys

game = pathlib.Path(sys.argv[1])
number = re.compile(r'-?\d+\.?\d*(?:e-?\d+)?')


def values(path):
    out = {}
    for line in open(path, errors='replace'):
        file, node, what, value, without = line.rstrip('\n').split('\t')
        out[file, node, what] = value, without
    if ('END', '', '') not in out:
        sys.exit(f'{path} is not complete')
    return out


def left_out(file):
    parts = file.split('/')
    return '.godot' in parts or 'tests' in parts or 'test' in parts or 'example' in parts


def uniforms(shader, seen):
    path = game / shader.removeprefix('res://')
    if path in seen or not path.exists():
        return {}
    seen.add(path)
    text = re.sub(r'(?<!:)//.*', '', path.read_text())  # not the // of an include's res://
    out = {}
    for name in re.findall(r'#include\s+"([^"]+)"', text):
        out |= uniforms(name if name.startswith('res://') else str(path.parent.relative_to(game) / name), seen)
    for kind, name, value in re.findall(r'uniform\s+(?:(?:lowp|mediump|highp)\s+)?(\w+)\s+(\w+)[^=;]*(?:=\s*([^;]+))?;', text):
        out[name] = kind, value
    return out


shaders = {}


def as_the_shader_says(what, unset, value):
    shader = unset.removeprefix('UNSET ')
    kind, default = shaders.setdefault(shader, uniforms(shader, set())).get(what.removeprefix('shader_parameter/'), ('', ''))
    default = default.replace('true', '1').replace('false', '0')
    value = value.replace('true', '1').replace('false', '0')
    want = [float(n) for n in number.findall(re.sub(r'\b[iub]?vec\d', '', default))] or [0.0]
    have = [float(n) for n in number.findall(value.split('(', 1)[-1])]
    if len(want) == 1:
        want *= len(have)
        if kind == 'vec3' and len(have) == 4:
            want[3] = 1.0
    return bool(have) and all(abs(a - b) < 1e-4 for a, b in zip(want, have))


def same(what, value, now):
    if value.startswith('UNSET ') and as_the_shader_says(what, value, now):
        return True
    # A material kept inside a scene is filled in the same way, one setting at a time
    was, became = value.split('; '), now.split('; ')
    if '=UNSET ' not in value or len(was) != len(became):
        return False
    for a, b in zip(was, became):
        name, _, unset = a.partition('=UNSET ')
        if a != b and not (unset and b.startswith(name + '=') and as_the_shader_says(name, 'UNSET ' + unset.rstrip('>'), b[len(name) + 1:].rstrip('>'))):
            return False
    return True


project, pack = values(sys.argv[2]), values(sys.argv[3])
packed = {file for file, _, _ in pack}
bad = []
for (file, node, what), (value, without) in project.items():
    if left_out(file) or file == 'END':
        continue
    where = f'{file} {node} {what}'
    if file not in packed:
        bad.append(f'{file} is not in the pack')
    elif (file, node, what) not in pack:
        # A value the node has anyway need not be stored
        if value != without:
            bad.append(f'LOST     {where} = {value[:120]}')
    else:
        now = pack[file, node, what][0]
        if now != value and not same(what, value, now):
            bad.append(f'CHANGED  {where}: {value[:120]} became {now[:120]}')
for (file, node, what), (value, without) in pack.items():
    # The editor writes these two out for whatever fills the screen
    if (file, node, what) not in project and value != without and not what.startswith('grow_'):
        bad.append(f'NEW      {file} {node} {what} = {value[:120]}')
bad = list(dict.fromkeys(bad))
print('\n'.join(bad[:60]))
print(f'{len(project)} values of the project compared with the pack: {len(bad)} lost or changed')
sys.exit(1 if bad else 0)
