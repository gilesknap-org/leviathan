"""One person: posed base, simplified skeleton, layers of skin and clothing, bake, blend shapes and export."""
import os
import numpy as np
import bpy
import common
from common import TMP
import sdf
from sdf import F, V, par, sstep, fbm, noise, unit
import build
from build import Part, log, raster, dilate, srgb, save_jpg, vertex_ao, nearest, F as _F  # noqa: F401
import mh
import face
import flesh
import hair
import lowpoly
import tress
from lowpoly import subdivide, quad_tris, collapse
from rig import axis, pyr, between

UP, FW = (0, 0, 1), (0, 1, 0)
BONEMAP = {'hips': 'root pelvis spine05', 'spine': 'spine04 spine03', 'chest': 'spine02 spine01 breast', 'neck': 'neck01 neck02 neck03', 'shoulder': 'clavicle shoulder01', 'upperarm': 'upperarm01 upperarm02',
           'forearm': 'lowerarm01 lowerarm02', 'hand': 'wrist metacarpal1 metacarpal2 metacarpal3 metacarpal4', 'thumb1': 'finger1-1 finger1-2', 'thumb2': 'finger1-3', 'index1': 'finger2-1', 'index2': 'finger2-2 finger2-3',
           'fingers1': 'finger3-1 finger4-1 finger5-1', 'fingers2': 'finger3-2 finger3-3 finger4-2 finger4-3 finger5-2 finger5-3', 'thigh': 'upperleg01 upperleg02', 'shin': 'lowerleg01 lowerleg02', 'foot': 'foot'}
SIDED = ('shoulder', 'upperarm', 'forearm', 'hand', 'thumb1', 'thumb2', 'index1', 'index2', 'fingers1', 'fingers2', 'thigh', 'shin', 'foot', 'toe')
HAIR = 3                                                       # texture set of the alpha cards
# what is sewn to what: these pieces belong to the garment named; every other piece is an object of its own
PART_OF = dict(olwen=dict(cuffs='suit', collar='suit', buttons='suit', ties='apron', soles='boots', laces='boots'),
               kit=dict(collar='shirt', cuffs='shirt', pocket='shirt', pencils='shirt', waist='trousers', charts='tube', strap='tube', soles='boots', laces='boots'),
               lamb=dict(collar='shirt', cuffs='shirt', garters='shirt', buttons='waistcoat', pocket='waistcoat', pens='waistcoat', soles='shoe', laces='shoe', wsole='welly'),
               dobbs=dict(collar='shirt', waist='trousers', rib='cardigan', buttons='cardigan', soles='slippers', phones='headphones'),
               anselm=dict(rib='jumper', soles='boots', laces='boots'))
_SUIT = dict(jacket='suit', trousers='suit', pads='suit', cuffs='suit', bands='suit', gait='suit', web='belts', strap='belts', buckles='belts', lead='belts', bag='belts', soles='boots', laces='boots', caps='boots',
             rims='helmet', plate='breastplate', ring='breastplate', bell='breastplate', bottles='tanks', valves='tanks', plates='tanks', hoses='tanks')
PART_OF.update(marlow=_SUIT, moss=_SUIT)
SHAPES = ('mouth_open', 'mouth_o', 'smile', 'sad', 'blink_r', 'blink_l', 'eyes_wide', 'brow_up', 'brow_down', 'press')


def bone_of(n):
    base, side = (n[:-2], '_' + n[-1].lower()) if n[-2:] in ('.L', '.R') else (n, '')
    for k, x in BONEMAP.items():
        if base in x.split():
            return k + side if k in SIDED else k
    if base.startswith('toe'):
        return 'toe' + side
    return 'head'


class Look:
    """What paint and relief functions see for a run of texels: P metres, C the part's own painting space (mm on the mean face
    for heads), uv metres, st, N. Relief is measured on slightly moved copies."""

    def __init__(self, P, C, uv, st, N, Tu, Tv, cs, cav=None):
        self.P, self.C, self.uv, self.st, self.N, self.Tu, self.Tv, self.cs, self.cav = P, C, uv, st, N, Tu, Tv, cs, cav

    def moved(self, d):
        return Look(self.P + d, self.C + d * self.cs, self.uv + np.stack([self.Tu @ d, self.Tv @ d], 1), self.st, self.N, self.Tu, self.Tv, self.cs, self.cav)

    def at(self, s):
        return Look(*[a[s] if isinstance(a, np.ndarray) else a for a in (self.P, self.C, self.uv, self.st, self.N, self.Tu, self.Tv, self.cs, self.cav)])

    def __len__(self):
        return len(self.P)


class Human(common.Model):
    def __init__(self, name, spec, X, arms=26, sole=.028, head=1.05, hands=1.06):
        z = mh.data()
        v = mh.person(**spec)
        self.canon = z['v']                                # the neutral base: landmarks there hold for everybody
        W = np.zeros((len(v), len(z['wbones'])), F)
        W[z['wi'][:, 0], z['wi'][:, 1]] = z['wv']
        mine = ['root', 'hips', 'spine', 'chest', 'neck', 'head'] + [b + s for s in ('_r', '_l') for b in SIDED]
        w = np.zeros((len(v), len(mine)), F)
        for i, n in enumerate(z['wbones']):
            w[:, mine.index(bone_of(str(n)))] += W[:, i]
        s = w.sum(1)
        bad = np.flatnonzero(s < .3)
        ok = np.flatnonzero(s[:13380] >= .3)
        from mathutils.kdtree import KDTree
        kd = KDTree(len(ok))
        for i, p in zip(ok, v[ok].tolist()):
            kd.insert(p, int(i))
        kd.balance()
        for i in bad:                                      # helper layers borrow from the nearest skin
            near = kd.find_n(v[i].tolist(), 4)
            w[i] = np.average(w[[q[1] for q in near]], axis=0, weights=[1 / (q[2] + .004) for q in near])
        w /= np.maximum(w.sum(1, keepdims=True), 1e-6)
        J = mh.joints(v)
        # character's right is +X; the base's own names agree
        g = lambda n, e='head': J[f'{n}____{e}'].astype(float)
        seg = {'root': ((0, 0, 0), (0, .25, 0)), 'hips': (g('spine05'), g('spine04')), 'spine': (g('spine04'), g('spine02')), 'chest': (g('spine02'), g('neck01')), 'neck': (g('neck01'), g('head')), 'head': (g('head'), g('head', 'tail'))}
        for s, S in (('_r', '.R'), ('_l', '.L')):
            seg.update({'shoulder' + s: (g('clavicle' + S), g('upperarm01' + S)), 'upperarm' + s: (g('upperarm01' + S), g('lowerarm01' + S)), 'forearm' + s: (g('lowerarm01' + S), g('wrist' + S)),
                        'hand' + s: (g('wrist' + S), g('finger3-1' + S)), 'thumb1' + s: (g('finger1-1' + S), g('finger1-3' + S)), 'thumb2' + s: (g('finger1-3' + S), g('finger1-3' + S, 'tail')),
                        'index1' + s: (g('finger2-1' + S), g('finger2-2' + S)), 'index2' + s: (g('finger2-2' + S), g('finger2-3' + S, 'tail')),
                        'fingers1' + s: ((g('finger3-1' + S) + g('finger4-1' + S)) / 2, (g('finger3-2' + S) + g('finger4-2' + S)) / 2),
                        'fingers2' + s: ((g('finger3-2' + S) + g('finger4-2' + S)) / 2, (g('finger3-3' + S, 'tail') + g('finger4-3' + S, 'tail')) / 2),
                        'thigh' + s: (g('upperleg01' + S), g('lowerleg01' + S)), 'shin' + s: (g('lowerleg01' + S), g('foot' + S)), 'foot' + s: (g('foot' + S), g('toe1-1' + S)), 'toe' + s: (g('toe1-1' + S), g('toe1-1' + S) + V(0, .06, 0))})
        self.eye = {s: (J[f'eye.{S}____head'].astype(float), unit(J[f'eye.{S}____tail'] - J[f'eye.{S}____head']).astype(float)) for s, S in (('r', 'R'), ('l', 'L'))}
        # stylise: a little more head and hand than nature allows
        def scale(bones, at, k):
            nonlocal v
            m = w[:, [mine.index(b) for b in bones]].sum(1)[:, None]
            m = sstep(.25, .9, m)
            v = (v + (v - at) * (k - 1) * m).astype(F)
            for b in bones:
                seg[b] = tuple(np.asarray(at) + (np.asarray(p) - at) * k for p in seg[b])
        at = seg['head'][0]
        scale(['head'], at, head)
        self.eye = {s: (at + (p - at) * head, a) for s, (p, a) in self.eye.items()}
        for s in ('_r', '_l'):
            scale([b + s for b in SIDED if b in ('hand', 'thumb1', 'thumb2', 'index1', 'index2', 'fingers1', 'fingers2')], seg['hand' + s][0], hands)
        # bring the arms down to a relaxed stance before anything is dressed
        order = [('root', None), ('hips', 'root'), ('spine', 'hips'), ('chest', 'spine'), ('neck', 'chest'), ('head', 'neck')]
        for s in ('_r', '_l'):
            order += [(a + s, (b + s) if b in SIDED else b) for a, b in (('shoulder', 'chest'), ('upperarm', 'shoulder'), ('forearm', 'upperarm'), ('hand', 'forearm'), ('thumb1', 'hand'), ('thumb2', 'thumb1'), ('index1', 'hand'),
                      ('index2', 'index1'), ('fingers1', 'hand'), ('fingers2', 'fingers1'), ('thigh', 'hips'), ('shin', 'thigh'), ('foot', 'shin'), ('toe', 'foot'))]
        D = {b: np.eye(3) for b, _ in order}
        H = {b: np.asarray(seg[b][0], float) for b, _ in order}
        for b, p in order:
            if p:
                D[b] = D[p].copy()
                H[b] = H[p] + D[p] @ (np.asarray(seg[b][0], float) - np.asarray(seg[p][0], float))
            k = 1 if b.endswith('_r') else -1
            if b.startswith('upperarm'):
                a = np.asarray(seg[b][1]) - seg[b][0]
                D[b] = between(a, np.array([k * np.sin(np.radians(arms)), .02, -np.cos(np.radians(arms))])) @ D[b]
            if b.startswith('forearm'):
                a = D[b] @ (np.asarray(seg[b][1]) - seg[b][0])
                D[b] = between(a, np.array([k * np.sin(np.radians(arms * .80)), .26, -np.cos(np.radians(arms * .80))])) @ D[b]
        out = np.zeros_like(v)
        for i, b in enumerate(mine):
            m = np.flatnonzero(w[:, i] > 0)
            out[m] += w[m, i:i + 1] * ((v[m] - np.asarray(seg[b][0], F)) @ D[b].T.astype(F) + H[b].astype(F))
        T = lambda b, p: H[b] + D[b] @ (np.asarray(p, float) - np.asarray(seg[b][0], float))
        seg = {b: (H[b], T(b, seg[b][1])) for b in seg}
        v = out
        floor = float(v[:13380, 2].min()) - sole
        v[:, 2] -= floor
        dz = np.array([0, 0, -floor])
        seg = {b: (a + dz, t + dz) if b != 'root' else (np.zeros(3), np.array([0, .25, 0])) for b, (a, t) in seg.items()}
        self.eye = {s: (p + dz, a) for s, (p, a) in self.eye.items()}
        self.body, self.wbase, self.seg = v, w, seg
        # the sculpted face sits where the base's eyes are
        self.X, self.fk = X, head / 1000
        self.fo = (self.eye['r'][0] + self.eye['l'][0]) / 2 * np.array([0, 1, 1])
        self.eye = {s: (self.to_head(X.ball[s]), np.array([0, 1.0, 0])) for s in 'rl'}
        self.height = float(v[:13380, 2].max())                      # of the base, by which clothes and motion are measured
        self.stature = float(self.to_head(X.v[~X.inside])[:, 2].max())      # of the person: to the crown, in shoes, without hair
        bones = [(b, p, tuple(seg[b][0]), tuple(seg[b][1]), FW if b not in ('root', 'foot_r', 'foot_l', 'toe_r', 'toe_l') else UP) for b, p in order]
        for s in ('_r', '_l'):
            p, a = self.eye[s[1]]
            bones.append(('eye' + s, 'head', tuple(p), tuple(p + a * .03), UP))
            h = seg['hand' + s]
            palm = self.palm(s)
            bones.append(('prop' + s, 'hand' + s, tuple(palm[0]), tuple(palm[0] + palm[1] * .08), tuple(palm[2])))
        super().__init__(name, ['any'], bones)
        self.tau = .02
        self.layers = []
        self.hi = {}
        self.pshape = {}
        self.sizes = {}
        log(f'{name}: {self.height:.2f} m')

    def add_bone(self, name, parent, head, tail, up=UP):
        self.bones.append((name, parent, tuple(head), tuple(tail), tuple(up)))
        self.names.append(name)
        self.segs[name] = (V(head), V(tail))

    def to_head(self, p):
        """Millimetres of the sculpted face to metres of the figure."""
        return self.fo + np.asarray(p, float) * self.fk

    def palm(self, s):
        """Grip centre, direction from little finger to thumb, and the way the palm faces."""
        h, t = self.seg['hand' + s]
        i, f = self.seg['index1' + s][0], self.seg['fingers1' + s][0]
        along = unit(t - h)
        across = unit((i - f) - along * ((i - f) @ along))
        out = np.cross(along, across) * (1 if s == '_r' else -1)
        curl = np.asarray(self.seg['fingers2' + s][1]) - t
        if out @ curl < 0:
            out = -out
        return t * .72 + h * .28 + out * .034 + along * .012, across, out

    # -- skin and clothing layers --------------------------------------------------------------

    def weights(self):
        """Base weights widened to this model's bone list."""
        W = np.zeros((len(self.wbase), len(self.names)), F)
        W[:, :self.wbase.shape[1]] = self.wbase
        return W

    def layer(self, name, f, uv, v, W, tris, C=None, shapes=None, weight=None, obj='body', tset=0, uvw=1.0, level=1, poses=(), lock=None, hi=None, color=None, relief=None, cs=1.0):
        """Add a quad mesh as a reduced part plus a smooth original to bake from. uv in metres. hi: (v, C, f, uv), else
        the mesh is subdivided `level` times. shapes: displacement per blend shape; poses: the ones the reduction respects."""
        v, W = np.asarray(v, F), np.asarray(W, F)
        C = v if C is None else np.asarray(C, F)
        shapes = shapes or {}
        lab = uv_islands(f, uv)
        t, u, src = quad_tris(f, uv, v)
        wt = weight(v, C) if weight else None
        lk = lock(v, C) if lock else None
        T, UV, L = reduced([v] + [v + shapes[k] for k in poses], t, u, lab[src], tris, wt, lk) if tris < len(t) else (t, u, lab[src])
        used, inv = np.unique(T, return_inverse=True)
        T = inv.reshape(-1, 3)
        part = Part(v[used], np.c_[T, np.full(len(T), -1)], np.concatenate([UV, UV[:, :1]], 1), np.zeros((len(used), 2)), 'any', 'root', obj=obj, uvw=uvw, name=name)
        part.W, part.tset, part.C, part.used = W[used], tset, C[used], used
        part.shapes = {k: np.asarray(d, F)[used] for k, d in shapes.items()}
        part.color, part.relief, part.cs = color, relief, cs
        if hi is None:
            ff, uu, A = f, uv, [v, C]
            for _ in range(level):
                ff, uu, A = subdivide(ff, uu, *A)
            hi = (A[0], A[1], ff, uu)
        part.hi = hi
        self.parts.append(part)
        log(f'  {name}: {len(t)} -> {len(T)} tris, original {len(hi[2])} quads')
        return part

    def rigid(self, bone, n):
        W = np.zeros((n, len(self.names)), F)
        W[:, self.names.index(bone)] = 1
        return W

    def head_weights(self, C):
        """Head, neck and chest over the sculpted head, by height on the mean face: the jaw stays with the head."""
        y, z = C[:, 1], C[:, 2]
        t = z - np.interp(y, [-120, -60, -20, 10, 40], [12, 4, -8, -24, -40]) * .8
        h = sstep(-128, -88, t)
        c = sstep(-150, -186, z + .25 * (y + 60)) * (1 - h)
        W = np.zeros((len(C), len(self.names)), F)
        W[:, self.names.index('head')], W[:, self.names.index('chest')] = h, c
        W[:, self.names.index('neck')] = 1 - h - c
        return W

    def head(self, tris=4600, keep=None, look=None, tset=1, uvw=1.0):
        """The face, its eyes and its mouth. keep(C) says which skin is ever seen."""
        X = self.X
        look = {**flesh.LOOK, **getattr(X, 'look', {}), **(look or {})}
        z = face.base()
        n0 = len(z['vf'])
        self.D = X.expressions()
        flesh.gullet(X.C[:1].astype(F))                            # worked out once, before the painters fork
        f, uv = z['f'], z['uv'].astype(F)
        k = keep(X.C[:n0])[f].any(1) if keep else np.ones(len(f), bool)
        f, uv = f[k], uv[k]
        size = lambda q, u: F(np.linalg.norm(q[:, 0] - q[:, 1], axis=1).sum() / np.linalg.norm(u[:, 0] - u[:, 1], axis=1).sum())
        v = self.to_head(X.v[:n0])
        m = size(v[f], uv)
        kh = keep(X.C)[X.f].any(1) if keep else np.ones(len(X.f), bool)
        dense = lambda v, C: 1 + 7 * np.maximum(flesh.blob(C, (33, 10, 0), (26, 26, 17)), .9 * flesh.blob(C, (0, 26, -68), (36, 34, 24))) + 2.0 * flesh.blob(C, (0, 34, -34), (24, 26, 18)) + 1.2 * (C[:, 1] > -5) * (C[:, 2] > -110)
        p = self.layer('face', f, uv * m, v, self.head_weights(X.C[:n0]), tris, X.C[:n0], {k: d[:n0] * self.fk for k, d in self.D.items()}, dense, 'head', tset, uvw,
                       poses=['mouth_open', 'blink_r', 'blink_l', 'smile'], hi=(self.to_head(X.v).astype(F), X.C.astype(F), X.f[kh], X.uv[kh] * m),
                       color=lambda q: (*flesh.color(q.C, look), 0.0), relief=lambda q: flesh.height(q.C, look) * F(self.fk), cs=1 / self.fk)
        self.eyes(tset)
        self.teeth(tset)
        return p

    def eyes(self, tset=1, uvw=1.7):
        """Two balls with a cornea on their own bones; st = (degrees from the pole / 100, turn)."""
        X = self.X
        for s in 'rl':
            c, rad = self.to_head(X.ball[s]), X.R[s] * self.fk
            nv = 20
            deg = np.array([0, 7, 14, 19, 25, 36, 52, 72, 95.])
            t = np.arange(nv) / nv * 2 * np.pi
            ring = lambda d, k: np.stack([np.sin(np.radians(d)) * np.cos(t), np.full(nv, np.cos(np.radians(d))), np.sin(np.radians(d)) * np.sin(t)], 1) * k
            bulge = lambda d: rad * (1 + .05 * (1 - float(sstep(16, 30, np.array(d)))))
            v = np.vstack([[c + np.array([0, bulge(0), 0])]] + [c + ring(d, bulge(d)) for d in deg[1:]])
            st = np.vstack([[(0, 0)]] + [np.stack([np.full(nv, d / 100), np.arange(nv) / nv], 1) for d in deg[1:]])
            fl = np.vstack([[(0, 0)]] + [np.stack([np.cos(t), np.sin(t)], 1) * rad * np.radians(d) for d in deg[1:]])
            f = []
            for k in range(nv):
                k2 = (k + 1) % nv
                f.append((0, 1 + k, 1 + k2, -1))
                for i in range(len(deg) - 2):
                    a0, a1 = 1 + i * nv, 1 + (i + 1) * nv
                    f.append((a0 + k, a1 + k, a1 + k2, a0 + k2))
            f = np.array(f)
            if np.cross(v[f[1, 1]] - v[f[1, 0]], v[f[1, 2]] - v[f[1, 0]]) @ (v[f[1]].mean(0) - c) < 0:
                f = np.where(f[:, 3:] >= 0, f[:, ::-1], np.c_[f[:, 2], f[:, 1], f[:, 0], f[:, 3]])
            P = Part(v, f, fl[np.maximum(f, 0)], st, 'any', 'eye_' + s, obj='head', uvw=uvw, name='eye')
            P.tset, P.C, P.cs, P.relief = tset, (v - c) / rad, 1 / rad, None
            iris = getattr(X, 'iris', (.10, .08, .04))
            P.color = lambda q, iris=iris: (face.eye_paint(np.arccos(np.clip(q.C[:, 1] / np.linalg.norm(q.C, axis=1), -1, 1)), np.arctan2(q.C[:, 2], q.C[:, 0]), iris), np.full(len(q.C), .055, F), 0.0)
            self.parts.append(P)

    def teeth(self, tset=1):
        """Two arches with painted gaps, and a tongue; the lower ones ride on the jaw."""
        X = self.X
        jaw = lambda v: self.jaw_moves(v)
        for up in (1, -1):
            a = np.linspace(-1, 1, 21)
            x = 23.5 * np.sin(a * np.pi / 2 * .93) * (1 if up > 0 else .93)
            y = 20.5 - 25 * (1 - np.cos(a * np.pi / 2 * .93)) - (0 if up > 0 else 2.0)
            G = []
            for z, back in (((-55, 1.5), (-62, .4), (-71.8, .6), (-71.2, 3.2)) if up > 0 else ((-86, 1.5), (-78.5, .4), (-71.8, .5), (-72.2, 3.0))):
                G.append(np.stack([x * (1 - back * .02), y - back, float(z) + 1.6 * a * a * (up > 0) * (z < -60)], 1))
            G = np.array(G)
            v = G.reshape(-1, 3)
            L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[1], axis=0), axis=1))]
            L -= L.mean()
            f = [(i * 21 + j, i * 21 + j + 1, (i + 1) * 21 + j + 1, (i + 1) * 21 + j) for i in range(3) for j in range(20)]
            h = np.r_[0, np.cumsum(np.linalg.norm(np.diff(G[:, 10], axis=0), axis=1))]
            uvv = np.array([(L[j], h[i]) for i in range(4) for j in range(21)])
            f = np.array(f)
            if np.cross(v[f[10, 1]] - v[f[10, 0]], v[f[10, 2]] - v[f[10, 0]])[1] < 0:
                f = f[:, ::-1]
            P = Part(self.to_head(v), f, uvv[f] / 1000, np.zeros((len(v), 2)), 'any', 'head', obj='head', uvw=.8, name='teeth')
            P.C, P.cs, P.tset = np.c_[uvv, np.zeros(len(v))], 1.0, tset
            P.shapes = {} if up > 0 else {k: jaw(v)[k] * self.fk for k in ('mouth_open', 'mouth_o')}
            P.color, P.relief = (lambda q, up=up: tooth_paint(q.uv * 1000, up)), None
            self.parts.append(P)
        # tongue
        t = np.linspace(0, 1, 6)
        g = np.linspace(-1, 1, 7)
        T = np.array([[(gg * (13 - 4 * tt ** 3) * (1 if tt < 1 else .75), -22 + 38 * tt - 2 * gg * gg, -77 - 5.5 * gg * gg + 3 * np.sin(tt * 2.6)) for gg in g] for tt in t]).reshape(-1, 3)
        f = np.array([(i * 7 + j, i * 7 + j + 1, (i + 1) * 7 + j + 1, (i + 1) * 7 + j) for i in range(5) for j in range(6)])
        if np.cross(T[f[10, 1]] - T[f[10, 0]], T[f[10, 2]] - T[f[10, 0]])[2] < 0:
            f = f[:, ::-1]
        P = Part(self.to_head(T), f, T[f][:, :, :2] / 1000, np.zeros((len(T), 2)), 'any', 'head', obj='head', uvw=.5, name='tongue')
        P.C, P.cs, P.tset, P.relief = T.copy(), 1 / self.fk, tset, None
        P.shapes = {k: jaw(T)[k] * self.fk for k in ('mouth_open', 'mouth_o')}
        deep = lambda C: (.12 + .88 * sstep(-16, 14, C[:, 1])) * (1 - .8 * sstep(5, 12.5, np.abs(C[:, 0])))       # it fades into the dark behind it
        P.color = lambda q: (flesh.lin((84, 32, 31)) * (deep(q.C) * (1 + .15 * noise(q.C.astype(F), .5, 3)))[:, None], np.full(len(q.C), .42, F), 0.0)
        self.parts.append(P)

    def jaw_moves(self, v):
        out = {}
        for k, deg in (('mouth_open', self.X.JAW), ('mouth_o', self.X.JAW * .41)):
            a = -np.radians(deg)
            y, z = v[:, 1] + 62, v[:, 2] + 22
            out[k] = np.stack([v[:, 0] * 0, y * (np.cos(a) - 1) - z * np.sin(a), y * np.sin(a) + z * (np.cos(a) - 1)], 1)
        return out

    def piece(self, q, color, relief=None, obj='hair', tset=2, uvw=.6, tris=None, bone='head', shapes=False, weight=None, stack=0):
        """A hair.Piece on the head. With tris it is reduced and baked from its smooth original."""
        v = self.to_head(q.v)
        D = {k: hair.follow(self.X, q, d) * self.fk for k, d in self.D.items()} if shapes else {}
        D = {k: d for k, d in D.items() if np.abs(d).max() > 2e-5}
        C = getattr(q, 'C', q.v)
        if tris:
            return self.layer(q.name, q.f, q.uv / 1000, v, self.rigid(bone, len(v)), tris, C, D, weight, obj, tset, uvw, 1, color=color, relief=relief, cs=1 / self.fk)
        P = Part(v, q.f, q.uv / 1000, q.st, 'any', bone, obj=obj, uvw=uvw, name=q.name)
        P.stack = stack
        P.C, P.cs, P.tset, P.color, P.relief, P.shapes = C, 1 / self.fk, tset, color, relief, D
        self.parts.append(P)
        return P

    def cloth(self, name, d, color, relief=None, tris=None, tset=0, uvw=1.0, crevice=.8, weight=None, obj=None, crease=True):
        """A piece from dress.py. With hv it is baked from its finely draped original. It becomes an object of its own, or part of the one PART_OF names."""
        obj = obj or PART_OF.get(self.name.split('_')[0], {}).get(name, name)
        hi = (d['hv'].astype(F), d['hv'].astype(F), d['hf'], d['huv']) if 'hv' in d else None
        if 'p' in d:                                                 # a garment of Fit.garment is a clean mesh already
            tris = None
        W = d['W'][:, :len(self.names)]
        p = self.layer(name, d['f'], d['uv'], d['v'], W, tris or 10 ** 9, None, None, weight, obj, tset, uvw, 0, hi=hi, color=color, relief=relief)
        p.crevice, p.fabric, p.crease = crevice, hi is not None, hi is None and crease
        return p

    def arms(self, tris, look, start=.80, tset=1, uvw=.8, **kw):
        """Bare forearms and hands of the base, from `start` along the upper arm, painted like the face."""
        from wear import ARM, HANDS, Fit
        z = mh.data()
        m = mh.group('body')
        f, ft = z['f'][m].astype(int), z['ft'][m]
        W = self.weights()
        t = Fit.along(type('B', (), {'m': self})(), self.body.astype(float), ARM)[0]
        w = W[:, [i for i, n in enumerate(self.names) if n.split('_')[0] in ARM + HANDS]].sum(1)
        k = ((w > .5) & (t > start))[f].all(1)
        f, uv = f[k], z['vt'][ft[k]].astype(F)
        u, inv = np.unique(f, return_inverse=True)
        f = inv.reshape(-1, 4)
        v, C = self.body[u], self.canon[u]
        uv = uv * F(np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1).sum() / np.linalg.norm(uv[:, 0] - uv[:, 1], axis=1).sum())
        H = flesh.Hands(self.canon, mh.joints(self.canon))
        tips = np.array([P[3] for _, _, P, _, _ in H.fingers])
        near = lambda v, C: 1 + 2.5 * sstep(.16, .06, np.linalg.norm(C[:, None] - tips[None], axis=2).min(1))
        p = self.layer('arms', f, uv, v, W[u], tris, C, None, near, 'arms', tset, uvw, 2, color=lambda q: (*H.color(q.C, look, **kw), 0.0), relief=lambda q: H.height(q.C, look))
        return p

    # -- assembling ------------------------------------------------------------------------------

    def assemble(self):
        super().assemble()
        # parts were appended in order after the scenes
        names = sorted({k for p in self.parts for k in getattr(p, 'shapes', {})}, key=SHAPES.index)
        n = len(self.v)
        self.C = self.v.copy()
        S = np.zeros((n, len(names) * 3), F)
        at = n - sum(len(p.v) for p in self.parts)
        for p in self.parts:
            s = slice(at, at + len(p.v))
            at += len(p.v)
            if hasattr(p, 'W'):
                w = p.W.copy()
                o = np.argsort(-w, 1)
                np.put_along_axis(w, o[:, 4:], 0, 1)
                w[w < .02] = 0
                self.W[s] = w / np.maximum(w.sum(1, keepdims=True), 1e-9)
            if hasattr(p, 'C'):
                self.C[s] = p.C
            for i, k in enumerate(names):
                if k in getattr(p, 'shapes', {}):
                    S[s, i * 3:i * 3 + 3] = p.shapes[k]
        self.shape_names, self.S = np.array(names, dtype='U24'), S
        lab, top = np.zeros(len(self.f), int), 0                   # islands as the texture coordinates have them
        for pi in range(len(self.parts)):
            m = np.flatnonzero(self.pidx == pi)
            l = uv_islands(self.f[m], self.luv[m])
            lab[m] = l + top
            top += l.max() + 1
        self.lab[self.pidx >= 0] = lab[self.pidx >= 0] + self.lab[self.pidx < 0].max(initial=-1) + 1

    KEEP = common.Model.KEEP + ('C', 'S', 'shape_names', 'copy')

    # -- texture layout ---------------------------------------------------------------------------

    def unwrap(self, margin=0.004):
        """Own layout: the two halves of the face are welded and opened out as one, hairs share strips, and every sheet is filled."""
        uv = self.luv.astype(float).copy()
        lab = self.lab.copy()
        self.copy = np.zeros(len(lab), bool)                         # triangles whose strip another hair paints
        for pi, p in enumerate(self.parts):
            m = np.flatnonzero(self.pidx == pi)
            if p.name == 'face':
                uv[m], lab[m] = self.weld(m, uv[m], lab[m])
            if getattr(p, 'stack', 0):                              # strip k of n: hairs lie on top of each other
                ids, inv = np.unique(lab[m], return_inverse=True)
                size = np.array([np.prod(np.ptp(uv[m[inv == i]].reshape(-1, 2), 0)) for i in range(len(ids))])
                rank = np.empty(len(ids), int)
                rank[np.argsort(-size)] = np.arange(len(ids))
                ids, inv = ids[np.argsort(rank)], rank[inv]                # biggest first
                for i in range(len(ids)):
                    q = m[inv == i]
                    uv[q] -= uv[q].reshape(-1, 2).min(0)
                    lab[q] = ids[i % p.stack]
                    self.copy[q] = i >= p.stack
            elif p.name != 'face' and p.tset != HAIR:
                uv[m], lab[m] = self.cut_bad(m, uv[m], lab[m], lab.max() + 1)
        lab = np.unique(lab, return_inverse=True)[1]
        v, f = self.v, self.f
        a3 = np.linalg.norm(np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]), axis=1)
        cr = lambda u: np.abs((u[:, 1, 0] - u[:, 0, 0]) * (u[:, 2, 1] - u[:, 0, 1]) - (u[:, 1, 1] - u[:, 0, 1]) * (u[:, 2, 0] - u[:, 0, 0]))
        k = np.sqrt(np.bincount(lab, a3) / np.maximum(np.bincount(lab, cr(uv)), 1e-12)) * np.bincount(lab, self.uvw) / np.bincount(lab)
        uv *= k[lab][:, None, None]
        self.fuv = np.zeros_like(uv, dtype=F)
        for ts in np.unique(self.tset):
            m = np.flatnonzero(self.tset == ts)
            if ts == HAIR:                                       # cards already lie on their painted sheet
                self.fuv[m] = self.luv[m]
                continue
            ids, l = np.unique(lab[m], return_inverse=True)
            self.fuv[m], used = pack(uv[m], l, len(ids))
            log(f'  sheet {ts}: {len(ids)} islands, {used:.0%} used')
        me = bpy.data.meshes.new('low')
        me.from_pydata(self.v.tolist(), [], self.f.tolist())
        me.uv_layers.new(name='UVMap').data.foreach_set('uv', self.fuv.reshape(-1))
        me.update()
        self.me = me

    def cut_bad(self, m, uv, lab, first):
        """Triangles that simplifying has folded over or squashed on the sheet each get a flat place of their own."""
        a, b, c = [self.v[self.f[m, i]].astype(float) for i in range(3)]
        cr = (uv[:, 1, 0] - uv[:, 0, 0]) * (uv[:, 2, 1] - uv[:, 0, 1]) - (uv[:, 1, 1] - uv[:, 0, 1]) * (uv[:, 2, 0] - uv[:, 0, 0])
        a3 = np.maximum(np.linalg.norm(np.cross(b - a, c - a), axis=1), 1e-12)
        l = np.unique(lab, return_inverse=True)[1]
        r = cr * np.sign(np.bincount(l, cr))[l] / a3
        bad = np.flatnonzero(r < .15 * np.median(r))
        if len(bad):
            e1, e2 = (b - a)[bad], (c - a)[bad]
            L = np.maximum(np.linalg.norm(e1, axis=1), 1e-9)
            x = (e1 * e2).sum(1) / L
            y = a3[bad] / L
            k = np.sqrt(np.median(r))
            uv[bad] = np.stack([np.zeros((len(bad), 2)), np.stack([L, L * 0], 1), np.stack([x, y], 1)], 1) * k
            lab[bad] = first + np.arange(len(bad))
        return uv, lab

    def weld(self, m, uv, lab):
        """Join the islands that meet along the middle of the face and unwrap the result afresh."""
        f = self.f[m]
        x, y = self.C[f].mean(1)[:, 0], self.C[f].mean(1)[:, 1]
        ids, inv = np.unique(lab, return_inverse=True)
        area = np.bincount(inv, np.linalg.norm(np.cross(self.v[f[:, 1]] - self.v[f[:, 0]], self.v[f[:, 2]] - self.v[f[:, 0]]), axis=1))
        a, b = np.argsort(-area)[:2]
        pick = np.flatnonzero((inv == a) | (inv == b))
        g = f[pick]
        used, gi = np.unique(g, return_inverse=True)
        gi = gi.reshape(-1, 3)
        me = bpy.data.meshes.new('w')
        me.from_pydata(self.v[used].tolist(), [], gi.tolist())
        me.update()
        ob = bpy.data.objects.new('w', me)
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        me.uv_layers.new(name='UVMap')
        # the seam stays at the back and under the chin, and opens where the old border was not on the middle line
        bpy.ops.object.mode_set(mode='EDIT')
        bpy.ops.mesh.select_all(action='SELECT')
        bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=0.0)
        bpy.ops.uv.select_all(action='SELECT')
        bpy.ops.uv.minimize_stretch(fill_holes=False, blend=.0, iterations=60)
        bpy.ops.object.mode_set(mode='OBJECT')
        q = np.empty(len(me.loops) * 2, F)
        me.uv_layers[0].data.foreach_get('uv', q)
        bpy.data.objects.remove(ob)
        uv, lab = uv.copy(), lab.copy()
        uv[pick] = q.reshape(-1, 3, 2)
        lab[pick] = lab[pick[0]]
        e1, e2 = uv[pick][:, 1] - uv[pick][:, 0], uv[pick][:, 2] - uv[pick][:, 0]
        c = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]
        log(f'  face welded: {len(pick)} tris, flipped {min((c > 0).sum(), (c < 0).sum())}')
        return uv, lab

    # -- bake -------------------------------------------------------------------------------------

    def shade_normals(self):
        super().shade_normals()
        own = [(pi, p.nrm) for pi, p in enumerate(self.parts) if getattr(p, 'nrm', None) is not None]
        sharp = [pi for pi, p in enumerate(self.parts) if getattr(p, 'crease', False)]
        if own or sharp:                                           # hair is lit as one soft mass, not card by card
            nor = np.empty(len(self.me.loops) * 3, F)
            self.me.loops.foreach_get('normal', nor)
            nor = nor.reshape(-1, 3, 3)
            first = np.cumsum([len(self.v) - sum(len(p.v) for p in self.parts)] + [len(p.v) for p in self.parts])
            for pi, q in own:
                m = np.flatnonzero(self.pidx == pi)
                nor[m] = q[self.f[m] - first[pi]]
            for pi in sharp:                                       # straps, soles and props keep their edges
                m = np.flatnonzero(self.pidx == pi)
                nor[m] = creased(self.v, self.f[m])
            self.me.normals_split_custom_set(nor.reshape(-1, 3).tolist())
            self.me.update()

    def opens(self, P):
        """1 in the armpits and at the crotch, 0 elsewhere."""
        a = lambda b: np.asarray(self.seg[b][0], F)
        k = self.height / 1.7
        c = (a('thigh_r') + a('thigh_l')) / 2 - F([0, 0, .07 * k])
        w = sstep(.12 * k, .05 * k, np.linalg.norm(P - c, axis=1))
        for s in ('_r', '_l'):
            c = a('upperarm' + s) + F([np.sign(a('upperarm' + s)[0]) * .03 * k, 0, -.08 * k])
            w = np.maximum(w, sstep(.17 * k, .09 * k, np.linalg.norm(P - c, axis=1)))
        return w * .85

    def tress(self, q, bone='head', obj='hair', shapes=False):
        """Cards of hair, on the sheet painted for this person."""
        P = Part(self.to_head(q.v), q.f, q.uv, q.st, 'any', bone, obj=obj, uvw=1, name=q.name)
        if shapes:                                                  # a beard goes with the jaw
            D = {k: hair.follow(self.X, q, d) * self.fk for k, d in self.D.items()}
            P.shapes = {k: d for k, d in D.items() if np.abs(d).max() > 2e-5}
        P.tset, P.C, P.nrm = HAIR, q.v, q.nrm.astype(F)
        self.parts.append(P)
        return P

    def _bake(self, paint, ts, size, cage=.012, sdf_ao=.03):
        """As the creature baker, but skin and cloth read their smooth original through the shared texture coordinates."""
        me = self.me
        for p in me.polygons:
            p.use_smooth = True
        if not getattr(self, 'normed', False):
            self.shade_normals()
            self.normed = True
        if ts == HAIR:
            t = tress.sheet(*self.X.hairs, size=size)
            save_png(os.path.join(TMP, f'{self.name}{ts}_albedo.png'), np.dstack([srgb(t['albedo']), t['alpha']])[::-1])
            save_jpg(os.path.join(TMP, f'{self.name}{ts}_normal.jpg'), (t['normal'] * .5 + .5)[::-1], 90)
            save_jpg(os.path.join(TMP, f'{self.name}{ts}_orm.jpg'), t['orm'][::-1], 88)
            return
        me.calc_tangents(uvmap='UVMap')
        n = len(me.loops)
        nor, tan, sgn = np.empty(n * 3, F), np.empty(n * 3, F), np.empty(n, F)
        me.loops.foreach_get('normal', nor)
        me.loops.foreach_get('tangent', tan)
        me.loops.foreach_get('bitangent_sign', sgn)
        nor, tan, sgn = nor.reshape(-1, 3, 3), tan.reshape(-1, 3, 3), sgn.reshape(-1, 3)
        if getattr(self, 'vao', None) is None:
            self.vao = vertex_ao(self.v, self.f, nor, rays=40, reach=.25)
        tri, bar = np.full(size * size, -1), np.zeros((size * size, 3), F)
        for sel in (~self.copy, self.copy):                          # a strip is painted by its owner; longer hairs fill what is left
            mine = np.flatnonzero((self.tset == ts) & sel)
            if len(mine):
                t_, b_ = praster(self.fuv[mine], size)
                new = (t_ >= 0) & (tri < 0)
                tri[new], bar[new] = mine[t_[new]], b_[new]
        hit = np.flatnonzero(tri >= 0)
        T, B = tri[hit], bar[hit]
        lerp = lambda a: (a[T] * B.reshape(B.shape + (1,) * (a.ndim - 2))).sum(1)
        P = lerp(self.v[self.f])
        N0, Tn, sg = lerp(nor), lerp(tan), sgn[T, 0]
        Nn = N0 / np.maximum(np.linalg.norm(N0, axis=1, keepdims=True), 1e-9)
        A = lerp(self.vao[self.f])
        st = np.clip(lerp(self.st[self.f]), 0, 1)
        M = lerp(self.vmat[self.f])
        C = lerp(self.C[self.f])
        luv = lerp(self.luv)
        sid, pidx = self.sid[T], self.pidx[T]
        G, cav = Nn.copy(), np.ones(len(P), F)
        curv = np.zeros(len(P), F)
        # directions of u and v across each triangle
        e1, e2 = self.v[self.f[:, 1]] - self.v[self.f[:, 0]], self.v[self.f[:, 2]] - self.v[self.f[:, 0]]
        d1, d2 = self.luv[:, 1] - self.luv[:, 0], self.luv[:, 2] - self.luv[:, 0]
        det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)[:, None]
        tu = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) / det
        tv = (e2 * d1[:, :1] - e1 * d2[:, :1]) / det
        tu /= np.maximum((tu * tu).sum(1, keepdims=True), 1e-9)
        tv /= np.maximum((tv * tv).sum(1, keepdims=True), 1e-9)
        for si, sc in enumerate(self.vox):
            scene = sc[0]
            m = np.flatnonzero(sid == si)
            if not len(m):
                continue
            q, nn = P[m], Nn[m]
            s = np.full(len(m), cage, F)
            live = np.arange(len(m))
            for _ in range(7):
                e = np.clip(scene.eval(q[live] + nn[live] * s[live, None]), -cage, cage)
                s[live] -= e * .9
                live = live[np.abs(e) > 2e-4]
                if not len(live):
                    break
            q = q + nn * np.clip(s, -cage * 1.5, cage)[:, None]
            P[m] = q
            C[m] = q
            d, mm = scene.eval(q, mat=True)
            M[m] = mm
            g, _s = scene.normal(q, .0007)
            ok = (np.abs(d) < .004) & ((g * nn).sum(1) > .05)
            G[m] = np.where(ok[:, None], g, nn)
            c = np.zeros(len(m), F)
            for h in (sdf_ao * .25, sdf_ao * .7):
                c += np.clip(scene.eval(q + G[m] * h, band=sdf_ao + .02) / h, 0, 1)
            cav[m] = c / 2
        for pi in np.unique(pidx[pidx >= 0]):
            hi = getattr(self.parts[pi], 'hi', None)
            if hi is None:
                continue
            m = np.flatnonzero(pidx == pi)
            hv, hc, hf, huv = hi
            huv, lookup = closed_up(hf, huv, luv[m])
            t, u, _ = quad_tris(hf, huv, hv)
            lo, ext = u.reshape(-1, 2).min(0), float(np.ptp(u.reshape(-1, 2), 0).max()) * 1.002
            res = 2048
            ht, hb = praster((u - lo) / ext, res)
            fn = np.cross(hv[t[:, 1]] - hv[t[:, 0]], hv[t[:, 2]] - hv[t[:, 0]])
            hn = np.zeros_like(hv)
            for c in range(3):
                np.add.at(hn, t[:, c], fn)
            hn /= np.maximum(np.linalg.norm(hn, axis=1, keepdims=True), 1e-12)
            dent = hollow(hv, hf, hn)
            x = np.clip(((lookup - lo) / ext * res), .5, res - .5)
            ix = x.astype(int)
            k = ht[ix[:, 1] * res + ix[:, 0]]
            b = hb[ix[:, 1] * res + ix[:, 0]].astype(F)
            # exact place inside the found triangle, not the texel centre
            good = k >= 0
            k, m, xy = k[good], m[good], ((lookup - lo) / ext)[good]
            a_, b_, c_ = [((u[k, i] - lo) / ext) for i in range(3)]
            dd = (b_[:, 0] - a_[:, 0]) * (c_[:, 1] - a_[:, 1]) - (b_[:, 1] - a_[:, 1]) * (c_[:, 0] - a_[:, 0])
            dd = np.where(np.abs(dd) < 1e-14, 1e-14, dd)
            w1 = ((xy[:, 0] - a_[:, 0]) * (c_[:, 1] - a_[:, 1]) - (xy[:, 1] - a_[:, 1]) * (c_[:, 0] - a_[:, 0])) / dd
            w2 = ((b_[:, 0] - a_[:, 0]) * (xy[:, 1] - a_[:, 1]) - (b_[:, 1] - a_[:, 1]) * (xy[:, 0] - a_[:, 0])) / dd
            bb = np.clip(np.stack([1 - w1 - w2, w1, w2], 1), -.3, 1.3)
            bb /= bb.sum(1, keepdims=True)
            hl = lambda a: (a[t[k]] * bb.reshape(bb.shape + (1,) * (a.ndim - 1))).sum(1)
            P[m], C[m] = hl(hv), hl(hc)
            g = (creased(hv, t)[k] * bb[..., None]).sum(1) if getattr(self.parts[pi], 'crease', False) else hl(hn)
            g /= np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
            if getattr(self.parts[pi], 'fabric', False):              # deep folds bend the simple mesh's normal only so far, without a seam
                lean = np.maximum(.55 - (g * Nn[m]).sum(1), 0)[:, None]
                g = g + Nn[m] * lean * 1.4
                calm = self.opens(P[m])[:, None]                       # folds pressed into a joint are not there once it opens
                g = g * (1 - calm) + Nn[m] * calm
                G[m] = g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-9)
                A[m] = .45 + .55 * np.clip(A[m], 0, 1)
            else:
                G[m] = np.where(((g * Nn[m]).sum(1) > .1)[:, None], g, Nn[m])
            curv[m] = hl(dent)
            cav[m] = np.clip(1 - np.maximum(curv[m], 0) * 55 * getattr(self.parts[pi], 'crevice', 1.0), .25, 1)
            if getattr(self.parts[pi], 'fabric', False):              # above .93 only where a fold stands out
                cav[m] = np.where(curv[m] < 0, .93 + .07 * np.clip(-curv[m] * 40, 0, 1), cav[m] * .93)
        alb, rough, metal, gh = np.full((len(P), 3), .2, F), np.full(len(P), .6, F), np.zeros(len(P), F), np.zeros((len(P), 3), F)
        jobs = [(self.parts[i], np.flatnonzero(pidx == i)) for i in np.unique(pidx[pidx >= 0])]
        jobs += [(self.vox[i][0], np.flatnonzero(sid == i)) for i in np.unique(sid[sid >= 0])]
        e = F(.00015)
        todo = [(p, m[i:i + 40000]) for p, m in jobs for i in range(0, len(m), 40000)]
        shared = [sdf.shared(a.shape) for a in (alb, rough, metal, gh)]

        def work(job):
            p, m = job
            q = Look(P[m].astype(F), C[m].astype(F), luv[m].astype(F), st[m], G[m], tu[T[m]].astype(F), tv[T[m]].astype(F), F(getattr(p, 'cs', 1.0)), cav[m])
            q.M = M[m]
            a, r, me_ = p.color(q)
            shared[0][m], shared[1][m], shared[2][m] = a, r, me_
            if p.relief:
                h0 = p.relief(q)
                shared[3][m] = np.stack([p.relief(q.moved(e * x)) - h0 for x in np.eye(3, dtype=F)], 1) / e
        sdf.forked(todo, work, 6)
        alb, rough, metal, gh = [np.array(a) for a in shared]
        gh -= (gh * G).sum(1, keepdims=True) * G
        gl = np.linalg.norm(gh, axis=1, keepdims=True)
        gh *= np.minimum(1, 1.2 / np.maximum(gl, 1e-9))
        res = dict(albedo=alb, rough=rough, metal=metal)
        shared_ = np.array([bool(getattr(p, 'stack', 0)) for p in self.parts] + [False])[pidx]
        ao = np.where(shared_, .80, np.clip(A, 0, 1)) * (.3 + .7 * cav)            # hairs that share a strip share their shade
        D = G - gh
        D /= np.linalg.norm(D, axis=1, keepdims=True)
        Bn = np.cross(N0, Tn) * sg[:, None]
        det = (Tn * np.cross(Bn, N0)).sum(1)
        det = np.where(np.abs(det) < 1e-6, 1e-6, det)
        tn = np.stack([(D * np.cross(Bn, N0)).sum(1) / det, (D * np.cross(N0, Tn)).sum(1) / det, np.maximum((D * np.cross(Tn, Bn)).sum(1) / det, .02)], 1)
        tn /= np.linalg.norm(tn, axis=1, keepdims=True)
        orm = np.stack([ao, res['rough'], res['metal']], 1)
        for key, val, bg in (('albedo', srgb(res['albedo']), None), ('orm', orm, None), ('normal', tn * .5 + .5, (.5, .5, 1))):
            img = np.zeros((size * size, 3), F)
            img[hit] = np.clip(val, 0, 1)
            mask = np.zeros(size * size, bool)
            mask[hit] = True
            img = dilate(img.reshape(size, size, 3), mask.reshape(size, size), 8, bg)
            save_jpg(os.path.join(TMP, f'{self.name}{ts or ""}_{key}.jpg'), img[::-1], {'normal': 91}.get(key, 88))
        log(f'  textures {ts}: {len(P)} texels')

    # -- objects ------------------------------------------------------------------------------------

    def build_objects(self, **kw):
        blank = os.path.join(TMP, 'black.jpg')
        if not os.path.exists(blank):
            save_jpg(blank, np.zeros((8, 8, 3), F))
        for ts, t in self.tex.items():
            t['emit'] = blank
            if ts == HAIR:
                t['albedo'] = t['albedo'].replace('.jpg', '.png')
        super().build_objects(emission=0.0)
        for m in {s.material for o in self.meshes for s in o.material_slots}:
            nt = m.node_tree
            m.use_backface_culling = not (m.name == self.name or m.name.endswith(('_3', f'_{HAIR + 1}')))      # hair and cloth are seen from both sides
            if m.name.endswith(f'_{HAIR + 1}'):
                img = next(n for n in nt.nodes if n.type == 'TEX_IMAGE' and n.image and 'albedo' in n.image.filepath)
                nt.links.new(img.outputs['Alpha'], nt.nodes['Principled BSDF'].inputs['Alpha'])
            for l in list(nt.nodes['Principled BSDF'].inputs['Emission Color'].links):
                nt.nodes.remove(l.from_node)
            nt.nodes['Principled BSDF'].inputs['Emission Color'].default_value = (0, 0, 0, 1)
        if len(self.shape_names):
            for o in self.meshes:
                oi = self.objs.index(o.name)
                used = np.unique(self.f[self.obj == oi])
                S = self.S[used]
                if np.abs(S).max() < 1e-6:
                    continue
                o.shape_key_add(name='Basis')
                base = self.v[used]
                for i, k in enumerate(self.shape_names):
                    key = o.shape_key_add(name=str(k), from_mix=False)
                    key.data.foreach_set('co', (base + S[:, i * 3:i * 3 + 3]).astype(F).reshape(-1))
        for o in self.meshes:                                       # a mesh called head would take the bone's name from it in Godot
            o.name = f'{self.name}_{o.name}'


def export(m, info):
    """Write the glb with blend shapes, and its description."""
    import json
    os.makedirs(build.OUT, exist_ok=True)
    path = os.path.join(build.OUT, m.name + '.glb')
    bpy.ops.object.select_all(action='DESELECT')
    for o in [m.arm] + m.meshes:
        o.select_set(True)
    bpy.context.scene.render.fps = 30
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_tangents=True, export_image_format='AUTO', export_animations=True, export_animation_mode='ACTIONS',
        export_force_sampling=True, export_optimize_animation_size=True, export_skins=True, export_influence_nb=4, export_def_bones=False, export_rest_position_armature=True, export_anim_slide_to_zero=True,
        export_morph=True, export_morph_normal=True, export_morph_tangent=False, export_morph_animation=True)
    masked(path)
    json.dump(info, open(os.path.join(build.OUT, m.name + '.json'), 'w'), indent='\t')
    log(f'exported {path} {os.path.getsize(path) / 1e6:.1f} MB')


def masked(path):
    """Hair is marked as blended: Godot then draws its solid part with depth first and blends only the soft edges, where a cut-out shows sawteeth."""
    import json
    import struct
    b = open(path, 'rb').read()
    n = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + n])
    for m in j['materials']:
        if m['name'].endswith(f'_{HAIR + 1}'):
            m.pop('alphaCutoff', None)
            m.update(alphaMode='BLEND', doubleSided=True)
    t = json.dumps(j, separators=(',', ':')).encode()
    t += b' ' * (-len(t) % 4)
    rest = b[20 + n:]
    open(path, 'wb').write(struct.pack('<4sII', b'glTF', 2, 20 + len(t) + len(rest)) + struct.pack('<I4s', len(t), b'JSON') + t + rest)


def save_png(path, img):
    import OpenImageIO as oiio
    a = np.ascontiguousarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8))
    out = oiio.ImageOutput.create(path)
    spec = oiio.ImageSpec(a.shape[1], a.shape[0], a.shape[2], 'uint8')
    if a.shape[2] == 4:
        spec.alpha_channel = 3
        spec.attribute('oiio:UnassociatedAlpha', 1)
    out.open(path, spec)
    out.write_image(a)
    out.close()


def tooth_paint(uv, up):
    """Teeth on an unrolled arch: x along it, y from the gum edge down."""
    x, y = np.abs(uv[:, 0]), uv[:, 1]
    wide = np.cumsum([8.4, 6.6, 7.6, 7.0, 6.8, 9.5]) if up > 0 else np.cumsum([5.4, 5.8, 6.8, 7.0, 7.0, 10])
    gap = np.min(np.abs(x[:, None] - np.r_[0, wide]), 1)
    gum = sstep(5.6, 4.2, y + 1.3 * np.cos(gap * .8))
    c = flesh.lin((206, 192, 164)) * (1 - .62 * sstep(9, 26, x))[:, None] * (1 - .55 * sstep(.7, .1, gap))[:, None]
    c = c * (1 - gum)[:, None] + flesh.lin((112, 44, 42)) * gum[:, None]
    return np.clip(c, .004, .9).astype(F), np.full(len(c), .22, F), 0.0


# --- helpers ---

def creased(v, t, fold=.6):
    """A normal per corner of each triangle, shared across gentle bends and broken at sharp edges."""
    c = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]).astype(float)
    n = c / np.maximum(np.linalg.norm(c, axis=1, keepdims=True), 1e-14)
    at, face = t.reshape(-1), np.repeat(np.arange(len(t)), 3)
    o = np.argsort(at, kind='stable')
    first = np.searchsorted(at[o], np.arange(len(v)))
    many = np.bincount(at, minlength=len(v))
    s = c[face].copy() * 1e-3
    for i in range(many.max()):                                    # the i-th triangle round each corner's point
        has = i < many[at]
        g = face[o[np.minimum(first[at] + i, len(o) - 1)]]
        s += c[g] * (has & ((n[g] * n[face]).sum(1) > fold))[:, None]
    return (s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-14)).reshape(-1, 3, 3).astype(F)


def closed_up(f, uv, *others, gap=.25, leave=.03):
    """Pull the panels of a pattern together where nothing lies between them, and the points of others with them."""
    out = [np.array(a, float) for a in (uv, *others)]
    for c in (0, 1):
        a = out[0][..., c].reshape(len(f), -1)
        lo, hi = a.min(1), a.max(1)
        o = np.argsort(lo)
        lo, end = lo[o][1:], np.maximum.accumulate(hi[o])[:-1]       # empty from where every earlier face has ended to where the next begins
        j = np.flatnonzero(lo - end > gap)
        mid, cut = (end[j] + lo[j]) / 2, np.r_[0, np.cumsum(lo[j] - end[j] - leave)]
        out = [np.stack([a[..., d] - (cut[np.searchsorted(mid, a[..., c])] if d == c else 0) for d in (0, 1)], -1) for a in out]
    return [a.astype(F) for a in out]


def pack(uv, lab, n, G=320, steps=8):
    """Lay islands on one square sheet as large as they will go: biggest first, each at the lowest free place."""
    pts = [uv[lab == i] for i in range(n)]
    isl = []
    for q in pts:
        a = q.reshape(-1, 2)
        best = None
        for deg in range(0, 90, 6):
            c, s_ = np.cos(np.radians(deg)), np.sin(np.radians(deg))
            w = np.ptp(a @ np.array([[c, -s_], [s_, c]]).T, 0)
            if best is None or w[0] * w[1] < best[0] * .97:
                best = (w[0] * w[1], deg)
        c, s_ = np.cos(np.radians(best[1])), np.sin(np.radians(best[1]))
        r = q @ np.array([[c, -s_], [s_, c]]).T
        r = r - r.reshape(-1, 2).min(0)
        if np.ptp(r[..., 1]) > np.ptp(r[..., 0]):
            r = np.stack([r[..., 1].max() - r[..., 1], r[..., 0]], -1)
        isl.append(r)
    order = np.argsort([-np.prod(np.ptp(r.reshape(-1, 2), 0)) for r in isl])

    def mask(r, k):
        w, h = np.ceil(r.reshape(-1, 2).max(0) * k).astype(int) + 3
        if max(w, h) > G:
            return None
        m = np.zeros((h, w), bool)
        t = r * k + 1
        # sample every triangle densely enough to touch all its cells
        L = np.abs(t - np.roll(t, 1, 1)).max((1, 2))
        for step in np.unique(np.ceil(np.log2(np.maximum(L, .5))).astype(int)):
            j = np.ceil(np.log2(np.maximum(L, .5))).astype(int) == step
            c = max(2, int(2.0 ** step * 1.5) + 1)
            a, b = np.meshgrid(np.linspace(0, 1, c), np.linspace(0, 1, c))
            o = a + b <= 1.0001
            a, b = a[o], b[o]
            p = t[j][:, None, 0] * (1 - a - b)[None, :, None] + t[j][:, None, 1] * a[None, :, None] + t[j][:, None, 2] * b[None, :, None]
            p = p.reshape(-1, 2).astype(int)
            m[p[:, 1], p[:, 0]] = True
        g = m.copy()
        g[1:] |= m[:-1]
        g[:-1] |= m[1:]
        m = g.copy()
        g[:, 1:] |= m[:, :-1]
        g[:, :-1] |= m[:, 1:]
        return g

    def lay(k):
        occ = np.zeros((G, G), F)
        at = {}
        for i in order:
            m = mask(isl[i], k)
            if m is None:
                return None
            h, w = m.shape
            if h * w < 200:                                        # small ones: look at windows of the sum table
                S_ = np.pad(occ.cumsum(0).cumsum(1), ((1, 0), (1, 0)))
                hit = S_[h:, w:] - S_[:-h, w:] - S_[h:, :-w] + S_[:-h, :-w]
            else:
                sz = 2 * G
                hit = np.fft.irfft2(np.fft.rfft2(occ, (sz, sz)) * np.conj(np.fft.rfft2(m.astype(F), (sz, sz))), (sz, sz))[:G - h + 1, :G - w + 1]
            free = np.argwhere(hit < .5)
            if not len(free):
                return None
            y, x = free[(free[:, 0] + free[:, 1] * .001).argmin()]
            occ[y:y + h, x:x + w] = np.maximum(occ[y:y + h, x:x + w], m)
            at[i] = (x, y)
        return at
    area = sum(np.abs((r[:, 1, 0] - r[:, 0, 0]) * (r[:, 2, 1] - r[:, 0, 1]) - (r[:, 1, 1] - r[:, 0, 1]) * (r[:, 2, 0] - r[:, 0, 0])).sum() / 2 for r in isl)
    hi = G / np.sqrt(area) * 1.0
    lo, best = hi * .30, None
    while best is None:
        best = lay(lo)
        if best is None:
            hi, lo = lo, lo * .7
    for _ in range(steps):
        k = (lo + hi) / 2
        a = lay(k)
        if a is None:
            hi = k
        else:
            lo, best = k, a
    out = np.zeros_like(uv, dtype=F)
    for i in range(n):
        out[lab == i] = (isl[i] * lo + 1 + np.array(best[i])) / G
    return out, area * lo * lo / G / G


def reduced(*a):
    """collapse(), remembered on disk: it is the slow step, and most rebuilds do not change the shape."""
    import hashlib
    h = hashlib.sha1(b'3')                                          # raise when collapse() changes
    for x in a:
        for y in (x if isinstance(x, list) else [x]):
            h.update(np.round(np.asarray(0 if y is None else y, float), 6).tobytes())
    p = os.path.join(TMP, f'low_{h.hexdigest()[:16]}.npz')
    if os.path.exists(p):
        z = np.load(p)
        return z['a'], z['b'], z['c']
    r = collapse(*a)
    np.savez(p, a=r[0], b=r[1], c=r[2])
    return r

def praster(uv, size, workers=6):
    """raster(), in forked strips of the triangle list."""
    n = len(uv)
    if n < 3000:
        return raster(uv, size)
    cut = np.array_split(np.arange(n), workers)
    T = [sdf.shared(size * size, np.int32) for _ in cut]
    B = [sdf.shared((size * size, 3)) for _ in cut]

    def run(i):
        t, b = raster(uv[cut[i]], size)
        T[i][:], B[i][:] = t, b
    pids = []
    for i in range(workers):
        pid = os.fork()
        if pid == 0:
            code = 1
            try:
                run(i)
                code = 0
            finally:
                os._exit(code)
        pids.append(pid)
    if any([os.waitpid(p, 0)[1] for p in pids]):
        raise RuntimeError('raster failed')
    tri, bar = np.full(size * size, -1, np.int32), np.zeros((size * size, 3), F)
    best = np.full(size * size, -9, F)
    for c, t, b in zip(cut, T, B):                     # where strips meet, the triangle that really holds the texel wins
        k = np.where(t >= 0, b.min(1), -9)
        w = k > best
        tri[w], bar[w], best[w] = c[0] + t[w], b[w], k[w]
    return tri, bar


def hollow(v, f, n):
    """How far each point lies below the mean of its neighbours, in metres: positive in creases."""
    e, _, _ = lowpoly.edges(f)
    s, k = np.zeros_like(v), np.zeros(len(v))
    for a, b in ((0, 1), (1, 0)):
        np.add.at(s, e[:, a], v[e[:, b]])
        np.add.at(k, e[:, a], 1)
    d = ((s / np.maximum(k, 1)[:, None] - v) * n).sum(1)
    for _ in range(2):
        t = np.zeros(len(v))
        for a, b in ((0, 1), (1, 0)):
            np.add.at(t, e[:, a], d[e[:, b]])
        d = d * .5 + .5 * t / np.maximum(k, 1)
    return d.astype(F)


def uv_islands(f, uv):
    """Faces joined where they share an edge with equal texture coordinates."""
    k = f.shape[1]
    e, fe, side = lowpoly.edges(f)
    fl = fe.reshape(-1)
    o = np.argsort(fl, kind='stable')
    pair = np.flatnonzero(fl[o][1:] == fl[o][:-1])
    A, B = o[pair], o[pair + 1]
    nxt = lambda s: s // k * k + (s % k + 1) % k
    U, V_ = uv.reshape(-1, 2), f.reshape(-1)
    flip = V_[A] != V_[B]
    b0, b1 = np.where(flip, nxt(B), B), np.where(flip, B, nxt(B))
    same = (np.abs(U[A] - U[b0]).max(1) < 1e-5) & (np.abs(U[nxt(A)] - U[b1]).max(1) < 1e-5)
    p, q = A[same] // k, B[same] // k
    lab = np.arange(len(f))
    while True:
        m = np.minimum(lab[p], lab[q])
        n = lab.copy()
        np.minimum.at(n, p, m)
        np.minimum.at(n, q, m)
        n = n[n]
        if (n == lab).all():
            return np.unique(lab, return_inverse=True)[1]
        lab = n
