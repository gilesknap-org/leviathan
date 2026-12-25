"""Dr Vance as she was found: her sculpted head on the seated figure of the kit (tools/kit/props_vance.py, vance_body), as one model
with the same origin, wall and markers. Run after `person.py vance bust`: python3 seat.py <bust.glb> <out.glb>. Needs only numpy.
The head keeps its bones and blend shapes; only the pose of the bones is changed, so the skin stays as it was baked."""
import json
import os
import struct
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, '../../game')
KIND = {5120: 'i1', 5121: 'u1', 5122: 'i2', 5123: 'u2', 5125: 'u4', 5126: 'f4'}
SIZE = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4, MAT4=16)


class Glb:
    def __init__(self, path):
        b = open(path, 'rb').read()
        n = struct.unpack('<I', b[12:16])[0]
        self.j, self.b = json.loads(b[20:20 + n]), bytearray(b[28 + n:])

    def get(self, i):
        a = self.j['accessors'][i]
        w = self.j['bufferViews'][a['bufferView']]
        k = SIZE[a['type']]
        q = np.frombuffer(bytes(self.b), KIND[a['componentType']], a['count'] * k, w.get('byteOffset', 0) + a.get('byteOffset', 0))
        return q.reshape(-1, k).copy()

    def raw(self, data, **more):
        self.b += b'\0' * (-len(self.b) % 4)
        self.j['bufferViews'].append(dict(buffer=0, byteOffset=len(self.b), byteLength=len(data), **more))
        self.b += data
        return len(self.j['bufferViews']) - 1

    def put(self, q, kind, target, bounds=False):
        q = np.asarray(q)
        code = {'f': 5126, 'u': 5125}[q.dtype.kind]
        a = dict(bufferView=self.raw(q.astype(KIND[code]).tobytes(), target=target), componentType=code, count=len(q), type=kind)
        if bounds:
            a.update(min=q.min(0).tolist(), max=q.max(0).tolist())
        self.j['accessors'].append(a)
        return len(self.j['accessors']) - 1

    def save(self, path):
        self.j['buffers'] = [dict(byteLength=len(self.b))]
        t = json.dumps(self.j, separators=(',', ':')).encode()
        t += b' ' * (-len(t) % 4)
        self.b += b'\0' * (-len(self.b) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(t) + len(self.b)) + struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(self.b), 0x004E4942) + bytes(self.b))


def turn(axis, deg):
    a, c, s = 'xyz'.index(axis), np.cos(np.radians(deg)), np.sin(np.radians(deg))
    i, k = (a + 1) % 3, (a + 2) % 3
    m = np.eye(4)
    m[i, i] = m[k, k] = c
    m[i, k], m[k, i] = -s, s
    return m


def move(*p):
    m = np.eye(4)
    m[:3, 3] = p
    return m


def matrix(n):
    if 'matrix' in n:
        return np.array(n['matrix'], float).reshape(4, 4).T
    x, y, z, w = n.get('rotation', (0, 0, 0, 1))
    r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
    m = move(*n.get('translation', (0, 0, 0)))
    m[:3, :3] = r * np.array(n.get('scale', (1, 1, 1)))
    return m


def quat(r):
    w = np.sqrt(max(0, 1 + r[0, 0] + r[1, 1] + r[2, 2])) / 2
    if w > 1e-3:
        q = np.array([r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1], 4 * w * w]) / (4 * w)
    else:
        q = np.append(np.linalg.eigh(r + np.eye(3))[1][:, -1], 0)
    return q / np.linalg.norm(q)


GD = np.array([[1, 0, 0, 0], [0, 0, 1, 0], [0, -1, 0, 0], [0, 0, 0, 1.0]])      # Blender's axes to Godot's


def body():
    """The kit's figure without its head: a list of (material, positions, normals, uv, shade, triangles)."""
    g = Glb(os.path.join(GAME, 'models/props/vance_body.glb'))
    mesh = g.j['meshes'][next(n['mesh'] for n in g.j['nodes'] if n['name'] == 'vance_body')]
    out, gone = [], 0
    for p in mesh['primitives']:
        a = p['attributes']
        v, n, uv, c = [g.get(a[k]).astype(float) for k in ('POSITION', 'NORMAL', 'TEXCOORD_0', 'COLOR_0')]
        if g.j['accessors'][a['COLOR_0']]['componentType'] != 5126:
            c /= np.iinfo(KIND[g.j['accessors'][a['COLOR_0']]['componentType']]).max
        f = g.get(p['indices']).astype(int).reshape(-1, 3)
        _, weld = np.unique(np.round(v, 5), axis=0, return_inverse=True)
        weld = weld.reshape(-1)
        t, lab = weld[f], np.arange(weld.max() + 1)
        while True:                                                 # which triangles hang together
            low = lab[t].min(1)
            new = lab.copy()
            np.minimum.at(new, t.reshape(-1), np.repeat(low, 3))
            new = new[new]
            if (new == lab).all():
                break
            lab = new
        part = lab[t[:, 0]]
        for k in np.unique(part):
            q = v[f[part == k]].reshape(-1, 3)
            if q[:, 1].max() > .92 and np.linalg.norm(q.mean(0) - [-.03, .86, -.12]) < .12:
                f, part, gone = f[part != k], part[part != k], gone + (part == k).sum()
        hand = np.zeros(len(f), bool)
        for k in np.unique(part):                                  # her hands take the colour of her face
            q = v[f[part == k]].mean((0, 1))
            hand |= (part == k) & (min(np.linalg.norm(q - [.318, .96, -.02]), np.linalg.norm(q - [.275, .26, -.335])) < .06) & ((part == k).sum() > 300)
        if hand.any():
            used, inv = np.unique(f[hand], return_inverse=True)
            out.append((dict(name='mat_hands'), v[used], n[used], uv[used], 1 - .5 * np.clip(c[used, 1:2], 0, 1), inv.reshape(-1, 3)))
            f = f[~hand]
        used, inv = np.unique(f, return_inverse=True)
        out.append((g.j['materials'][p['material']], v[used], n[used], uv[used], 1 - .6 * np.clip(c[used, 1:2], 0, 1), inv.reshape(-1, 3)))
    print('old head removed:', gone, 'triangles')
    return out, [n for n in g.j['nodes'] if 'mesh' not in n]


def seat(bust, path, info):
    g = Glb(bust)
    j = g.j
    ix = {n['name']: i for i, n in enumerate(j['nodes'])}
    up = {c: i for i, n in enumerate(j['nodes']) for c in n.get('children', [])}
    world = {}

    def at(i):
        if i not in world:
            world[i] = (at(up[i]) if i in up else np.eye(4)) @ matrix(j['nodes'][i])
        return world[i]
    for i in range(len(j['nodes'])):
        at(i)
    rest = dict(world)
    # millimetres of the face to where they are on the standing bust: from the eyes, which are set on it
    e = [rest[ix['eye_' + s]][:3, 3] for s in 'rl']
    mid = (e[0] + e[1]) / 2
    fk = info['fk']
    face = np.eye(4)
    face[:3, :3], face[:3, 3] = GD[:3, :3] * fk, mid               # x right, y forward, z up, from between the eyes
    # the kit's head: built facing +X with its middle at 0, leaned on the wall
    kit = move(-.012, .125, .865) @ turn('y', 12) @ turn('z', -14) @ turn('x', 26)
    mine = np.eye(4)
    mine[:3, :3] = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1.0]]) * fk
    mine[:3, 3] = (.056, 0, .002)
    head = GD @ kit @ mine @ np.linalg.inv(face)
    # the neck goes down into the knitted collar
    root = np.array([-.054, .172, .690])
    low = kit.copy()
    low[:3, :3] = (turn('y', 6) @ turn('z', -5) @ turn('x', 5))[:3, :3]
    chest = low @ mine @ np.linalg.inv(face)
    chest = GD @ chest
    p = face @ [0, -84, -172, 1]
    chest[:3, 3] += (GD @ np.append(root, 1) - chest @ p)[:3]
    skins = {}
    for s in j['skins']:
        for k, b in enumerate(s['joints']):
            skins[b] = k
    # the bust ends in shoulders; hers are under the jacket
    un = np.linalg.inv(face)
    for m in j['meshes']:
        for q in m['primitives']:
            v = np.c_[g.get(q['attributes']['POSITION']).astype(float), np.ones(g.j['accessors'][q['attributes']['POSITION']]['count'])] @ un.T
            f = g.get(q['indices']).astype(np.uint32).reshape(-1, 3)
            off = ((np.hypot(v[:, 0], .8 * (v[:, 1] + 62)) > 54) & (v[:, 2] < -114)) | (v[:, 2] < -158)
            if off.any() and m['name'] == 'head':
                q['indices'] = g.put(f[~off[f].any(1)].reshape(-1, 1), 'SCALAR', 34963)
    # the lowest point of her hair and skin must clear the wall, z = 0
    B = {b: np.linalg.inv(m) for b, m in rest.items()}
    push = 0
    for _ in range(2):
        head[2, 3] -= push
        far = -9
        for m in j['meshes']:
            for q in m['primitives']:
                v = g.get(q['attributes']['POSITION']).astype(float)
                w = g.get(q['attributes']['WEIGHTS_0']).astype(float)
                t = g.get(q['attributes']['JOINTS_0']).astype(int)
                hd = (w * (t == skins[ix['head']])).sum(1) / w.sum(1) > .9
                far = max(far, ((np.c_[v[hd], np.ones(hd.sum())] @ head.T)[:, 2]).max())
        push = far + .004
    print('moved off the wall by %.3f' % push if push else 'touches the wall')
    want = {'head': head @ rest[ix['head']], 'chest': chest @ rest[ix['chest']]}
    a, b = head[:3, :3], chest[:3, :3]
    qa, qb = quat(a), quat(b)
    qm = qa + qb * np.sign(qa @ qb)
    n = matrix(dict(rotation=(qm / np.linalg.norm(qm)).tolist()))
    o = rest[ix['neck']]
    n[:3, 3] = (chest @ o[:, 3])[:3] - n[:3, :3] @ o[:3, 3]
    want['neck'] = n @ o
    pose = dict(want)

    def settle(i, parent):
        name = j['nodes'][i]['name']
        m = pose.get(name)
        if m is None:
            m = parent @ matrix(j['nodes'][i])
        d = np.linalg.inv(parent) @ m
        k = j['nodes'][i]
        k.pop('matrix', None)
        k['translation'], k['rotation'] = d[:3, 3].tolist(), quat(d[:3, :3]).tolist()
        for c in k.get('children', []):
            if 'mesh' not in j['nodes'][c]:
                settle(c, m)
    settle(ix['root'], rest[up[ix['root']]] if ix['root'] in up else np.eye(4))
    # her body, with the kit's own colours laid in
    parts, marks = body()
    for key in ('images', 'textures', 'samplers'):
        j.setdefault(key, [])
    prims = []
    for mat, v, n, uv, c, f in parts:
        m = json.loads(json.dumps(mat))
        m['name'] = 'vance_' + m['name'].replace('mat_', '')
        if mat['name'] == 'mat_home':
            tex = []
            for t in ('albedo', 'orm', 'normal'):
                j['images'].append(dict(bufferView=g.raw(open(os.path.join(GAME, f'world/textures/mat_home/{t}.jpg'), 'rb').read()), mimeType='image/jpeg', name=f'vance_home_{t}'))
                j['textures'].append(dict(source=len(j['images']) - 1, sampler=0))
                tex.append(len(j['textures']) - 1)
            m['pbrMetallicRoughness'] = dict(baseColorTexture=dict(index=tex[0]), metallicRoughnessTexture=dict(index=tex[1]), roughnessFactor=1, metallicFactor=1)
            m['normalTexture'], m['occlusionTexture'] = dict(index=tex[2]), dict(index=tex[1])
        elif mat['name'] == 'mat_hands':
            m['pbrMetallicRoughness'] = dict(baseColorFactor=[.50, .295, .215, 1], metallicFactor=0, roughnessFactor=.55)
        j['materials'].append(m)
        F = np.float32
        prims.append(dict(material=len(j['materials']) - 1, indices=g.put(f.reshape(-1, 1).astype(np.uint32), 'SCALAR', 34963),
                          attributes=dict(POSITION=g.put(v.astype(F), 'VEC3', 34962, True), NORMAL=g.put(n.astype(F), 'VEC3', 34962), TEXCOORD_0=g.put(uv.astype(F), 'VEC2', 34962), COLOR_0=g.put(np.c_[c, c, c, c * 0 + 1].astype(F), 'VEC4', 34962))))
    if not j['samplers']:
        j['samplers'].append(dict(magFilter=9729, minFilter=9987))
    j['meshes'].append(dict(name='vance_clothes', primitives=prims))
    j['nodes'].append(dict(name='vance_clothes', mesh=len(j['meshes']) - 1))
    j['scenes'][0]['nodes'].append(len(j['nodes']) - 1)
    for k in marks:
        j['nodes'].append(dict(name=k['name'], translation=k['translation']))
        j['scenes'][0]['nodes'].append(len(j['nodes']) - 1)
    g.save(path)
    print('triangles', sum(j['accessors'][p['indices']]['count'] // 3 for m in j['meshes'] for p in m['primitives']), os.path.getsize(path) // 1024, 'KB')


if __name__ == '__main__':
    out = sys.argv[2]
    seat(sys.argv[1], out, dict(fk=1.05e-3))
    json.dump(dict(height=1.70, seated=True, head_bone='head', head_objects=['vance_head', 'vance_hair'], jaw_shape='mouth_open', eye_bones=['eye_r', 'eye_l'], skin_material='vance_2', hair_material='vance_4',
                   notes='Seated: origin on the floor on the wall plane, wall z = 0, facing +X, as the kit prop vance_body. Markers palm and lap. No clips.'), open(out[:-4] + '.json', 'w'), indent='\t')
