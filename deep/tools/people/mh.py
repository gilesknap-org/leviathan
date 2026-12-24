"""The shared human base: MakeHuman's CC0 base mesh and morph targets, read from base/human.npz, in metres, +Z up, facing +Y.

It gives the builds under the clothes, the hands, the skeleton and its weights; the faces come from face.py.
human.npz holds only what cast.py uses. To add a target, set MAKEHUMAN to an unpacked copy of
github.com/makehumancommunity/makehuman (makehuman/data) and run `python3 mh.py` with a python that has numpy."""
import json
import os
import sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
PACK = os.path.join(HERE, 'base/human.npz')
SRC = os.environ.get('MAKEHUMAN', '')
F = np.float32
USED = set()
_cache = {}


def axes(v):
    return np.stack([-v[:, 0], v[:, 2], v[:, 1]], 1) / 10


def _read_base():
    v, vt, f, ft, grp, names = [], [], [], [], [], []
    for line in open(os.path.join(SRC, '3dobjs/base.obj')):
        t = line.split()
        if not t:
            continue
        if t[0] == 'v':
            v.append([float(x) for x in t[1:4]])
        elif t[0] == 'vt':
            vt.append([float(x) for x in t[1:3]])
        elif t[0] == 'g':
            if t[1] not in names:
                names.append(t[1])
            g = names.index(t[1])
        elif t[0] == 'f':
            q = [x.split('/') for x in t[1:]]
            f.append([int(x[0]) - 1 for x in q])
            ft.append([int(x[1]) - 1 for x in q])
            grp.append(g)
    skel = json.load(open(os.path.join(SRC, 'rigs/default.mhskel')))
    w = json.load(open(os.path.join(SRC, 'rigs/default_weights.mhw')))['weights']
    bones = sorted(w)
    wi = np.concatenate([np.array([(int(i), b) for i, _ in w[n]], np.int32).reshape(-1, 2) for b, n in enumerate(bones)])
    wv = np.concatenate([np.array([x for _, x in w[n]], F) for n in bones])
    joints = {k: x for k, x in skel['joints'].items()}
    jn = sorted(joints)
    return dict(v=axes(np.array(v)).astype(F), vt=np.array(vt, F), f=np.array(f, np.int32), ft=np.array(ft, np.int32), grp=np.array(grp, np.int32), groups=np.array(names),
                wi=wi, wv=wv, wbones=np.array(bones), jnames=np.array(jn), jlen=np.array([len(joints[k]) for k in jn], np.int32),
                jverts=np.concatenate([np.array(joints[k], np.int32) for k in jn]),
                bones=np.array([json.dumps({k: (x['head'], x['tail'], x['parent']) for k, x in skel['bones'].items()})]))


def _read_target(name):
    ix, d = [], []
    for line in open(os.path.join(SRC, 'targets', name + '.target')):
        if line[0] != '#' and line.strip():
            t = line.split()
            ix.append(int(t[0]))
            d.append([float(x) for x in t[1:4]])
    return np.array(ix, np.int32), axes(np.array(d, F).reshape(-1, 3)).astype(F)


def data():
    if 'z' not in _cache:
        _cache['z'] = _read_base() if SRC else dict(np.load(PACK))
    return _cache['z']


def target(name):
    USED.add(name)
    if name not in _cache:
        if SRC:
            _cache[name] = _read_target(name)
        else:
            z = data()
            _cache[name] = z['i:' + name], z['d:' + name].astype(F) / 1e5
    return _cache[name]


def group(*names):
    z = data()
    ids = [i for i, g in enumerate(z['groups']) if g in names]
    return np.isin(z['grp'], ids)


def mix2(x, lo, mid, hi):
    """Weights of three stations at 0, .5 and 1."""
    return {lo: max(0, 1 - 2 * x), mid: 1 - abs(2 * x - 1), hi: max(0, 2 * x - 1)}


def person(gender=1, age=.5, muscle=.5, weight=.5, height=.5, ideal=.5, race=None, morphs=None):
    """gender 0 woman to 1 man; age .5 is 25 years and 1 is 90. morphs: {'nose/nose-hump-incr': .5}; '*' stands for both l- and r-."""
    v = data()['v'].copy()

    def add(name, w):
        if abs(w) > 1e-4:
            i, d = target(name)
            v[i] += d * F(w)
    race = race or dict(caucasian=1)
    ages = {'young': 1 - max(0, 2 * age - 1), 'old': max(0, 2 * age - 1)}
    for g, wg in (('male', gender), ('female', 1 - gender)):
        for a, wa in ages.items():
            for r, wr in race.items():
                add(f'macrodetails/{r}-{g}-{a}', wg * wa * wr)
            for m, wm in mix2(muscle, 'minmuscle', 'averagemuscle', 'maxmuscle').items():
                for k, wk in mix2(weight, 'minweight', 'averageweight', 'maxweight').items():
                    w = wg * wa * wm * wk
                    if w < 1e-4:
                        continue
                    add(f'macrodetails/universal-{g}-{a}-{m}-{k}', w)
                    add(f'macrodetails/height/{g}-{a}-{m}-{k}-' + ('maxheight' if height > .5 else 'minheight'), w * abs(2 * height - 1))
                    add(f'macrodetails/proportions/{g}-{a}-{m}-{k}-' + ('idealproportions' if ideal > .5 else 'uncommonproportions'), w * abs(2 * ideal - 1))
    for n, w in (morphs or {}).items():
        d, b = n.split('/')
        for x in ((b.replace('*', 'l'), b.replace('*', 'r')) if '*' in b else (b,)):
            add(f'{d}/{x}', w)
    return v


def delta(name, like=None):
    """Displacement of every vertex for one target, or a dict of weighted targets."""
    out = np.zeros_like(data()['v'])
    for n, w in ({name: 1.0} if isinstance(name, str) else name).items():
        d, b = n.rsplit('/', 1)
        for x in ((b.replace('*', 'left'), b.replace('*', 'right')) if '*' in b else (b,)):
            i, dd = target(f'{d}/{x}')
            out[i] += dd * F(w)
    return out


def joints(v):
    z = data()
    at = np.concatenate([[0], np.cumsum(z['jlen'])])
    return {n: v[z['jverts'][at[i]:at[i + 1]]].mean(0) for i, n in enumerate(z['jnames'])}


def pack(names):
    z = _read_base()
    out = {k: x for k, x in z.items()}
    for n in sorted(names):
        i, d = _read_target(n)
        keep = np.abs(d).max(1) > 5e-6
        out['i:' + n], out['d:' + n] = i[keep], np.round(np.clip(d[keep] * 1e5, -32767, 32767)).astype(np.int16) if np.abs(d).max(initial=0) < .32 else (d[keep] * 1e5).astype(F)
    os.makedirs(os.path.dirname(PACK), exist_ok=True)
    np.savez_compressed(PACK, **out)
    print('packed', len(names), 'targets', os.path.getsize(PACK) // 1000, 'KB')


if __name__ == '__main__':
    from cast import CAST
    for spec in CAST.values():
        person(**spec)
    pack(USED)
