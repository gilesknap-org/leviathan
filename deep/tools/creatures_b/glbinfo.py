"""Summary of an exported creature: python3 glbinfo.py <id>. Checks names, sizes, facing and influences."""
import json
import os
import struct
import sys

base = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/models/creatures')
for cid in sys.argv[1:]:
    b = open(os.path.join(base, cid + '.glb'), 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + n])
    A = j['accessors']
    print(cid, f'{len(b) / 1e6:.1f} MB', 'images', [(i.get('name'), i['mimeType'], j['bufferViews'][i['bufferView']]['byteLength'] // 1000) for i in j.get('images', [])])
    total = 0
    for m in j['meshes']:
        t = sum(A[p['indices']]['count'] // 3 for p in m['primitives'])
        lo, hi = A[m['primitives'][0]['attributes']['POSITION']]['min'], A[m['primitives'][0]['attributes']['POSITION']]['max']
        print('  mesh', m['name'], t, 'tris', [round(x, 2) for x in lo], [round(x, 2) for x in hi], sorted(m['primitives'][0]['attributes']))
        total += t
    print('  total', total, 'tris; nodes', len(j['nodes']), 'joints', [len(s['joints']) for s in j.get('skins', [])])
    for nd in j['nodes']:
        if 'mesh' in nd or nd.get('name') == cid:
            print('  node', nd.get('name'), {k: nd[k] for k in ('rotation', 'scale', 'translation') if k in nd})
    for a in j.get('animations', []):
        print('  anim', a['name'], round(max(A[s['input']]['max'][0] for s in a['samplers']), 3), 's', len(a['channels']), 'channels')
