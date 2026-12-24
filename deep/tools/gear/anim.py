"""Procedural animator: curves, hand targets, two-bone IK, fingers that close on real geometry, baked to actions."""
import math
import numpy as np
import bpy
from mathutils import Matrix, Vector, Quaternion, Euler
from mathutils.bvhtree import BVHTree
import rig

FPS = 30
V = Vector
CH = rig.chains()
DIG = ('thumb',) + rig.FINGERS
RAD = math.radians


# --- curves --------------------------------------------------------------------------------------------------------
def curve(keys, t):
    """Monotone cubic through [(time, value or tuple)]. Holds outside the range."""
    ts = [k[0] for k in keys]
    vs = [np.atleast_1d(np.array(k[1], float)) for k in keys]
    if t <= ts[0]:
        return vs[0]
    if t >= ts[-1]:
        return vs[-1]
    i = next(j for j in range(len(ts) - 1) if t < ts[j + 1])

    def tan(j):
        if j == 0 or j == len(ts) - 1:
            return np.zeros_like(vs[0])
        a = (vs[j] - vs[j - 1]) / (ts[j] - ts[j - 1])
        b = (vs[j + 1] - vs[j]) / (ts[j + 1] - ts[j])
        m = np.where(a * b > 0, 2 * a * b / np.where(np.abs(a + b) < 1e-12, 1, a + b), 0)
        return m
    h = ts[i + 1] - ts[i]
    u = (t - ts[i]) / h
    m0, m1 = tan(i) * h, tan(i + 1) * h
    return ((2 * u ** 3 - 3 * u * u + 1) * vs[i] + (u ** 3 - 2 * u * u + u) * m0
            + (-2 * u ** 3 + 3 * u * u) * vs[i + 1] + (u ** 3 - u * u) * m1)


def ease(u, kind='io'):
    u = min(1, max(0, u))
    if kind == 'io':
        return u * u * u * (u * (u * 6 - 15) + 10)
    if kind == 'out':
        return 1 - (1 - u) ** 3
    if kind == 'in':
        return u ** 2.4
    if kind == 'lin':
        return u
    if kind == 'step':
        return 1. if u >= 1 else 0.
    raise KeyError(kind)


def bump(t, t0, tau):
    """Sharp hit that peaks tau after t0 and dies away; peak 1."""
    u = (t - t0) / tau
    return u * math.exp(1 - u) if u > 0 else 0.


def ringing(t, t0, f, decay):
    """Damped oscillation after t0."""
    u = t - t0
    return math.exp(-decay * u) * math.sin(2 * math.pi * f * u) if u > 0 else 0.


def wave(t, period, n=1, ph=0.):
    return math.sin(2 * math.pi * (n * t / period + ph))


def tr(p=(0, 0, 0), r=(0, 0, 0)):
    return Matrix.Translation(p) @ Euler([RAD(a) for a in r], 'YXZ').to_matrix().to_4x4()


def mlerp(a, b, f):
    pa, qa, _ = a.decompose()
    pb, qb, _ = b.decompose()
    m = qa.slerp(qb, f).to_matrix().to_4x4()
    m.translation = pa.lerp(pb, f)
    return m


def aim(p, d, face, roll=0):
    """Weapon matrix with +Y along d and +X as close to `face` as it goes."""
    y = V(d).normalized()
    x = V(face)
    x = (x - y * x.dot(y)).normalized()
    m = Matrix((x, y, x.cross(y))).transposed().to_4x4()
    m.translation = p
    return m @ Matrix.Rotation(RAD(roll), 4, 'Y')


def held(b):
    """For things held in one fist. b: back of the hand in weapon space. Returns f(p, d, back): weapon matrix at p with
    +Y along d, rolled so the back of the hand faces `back` as nearly as it can."""
    b = V((b[0], 0, b[2]))

    def f(p, d, back):
        m = aim(p, d, (.99, .02, .1))
        t = m.to_3x3().inverted() @ V(back)
        return m @ Matrix.Rotation(math.atan2(t.x, t.z) - math.atan2(b.x, b.z), 4, 'Y')
    return f


def mcurve(keys, t):
    """Smooth path through [(time, matrix)]."""
    ks, prev = [], None
    for tm, m in keys:
        q = m.to_quaternion()
        if prev and q.dot(prev) < 0:
            q = -q
        prev = q
        ks.append((tm, (*m.translation, *q)))
    v = curve(ks, t)
    m = Quaternion(v[3:]).normalized().to_matrix().to_4x4()
    m.translation = v[:3]
    return m


# --- hands ---------------------------------------------------------------------------------------------------------
def pose(thumb=(0, 0, 0, 0, 0), index=None, middle=None, ring=None, pinky=None, **kw):
    """Per digit (flex1, flex2, flex3, splay, twist) in degrees added to the rest pose."""
    d = dict(thumb=thumb, index=index, middle=middle, ring=ring, pinky=pinky)
    last = (0, 0, 0)
    out = {}
    for k in DIG:
        v = d[k] if d[k] is not None else last
        if k != 'thumb':
            last = v
        out[k] = np.array(list(v) + [0] * (5 - len(v)), float)
    return out


OPEN = pose((-4, 4, 4), (4, 6, 4), (6, 8, 5), (9, 10, 6), (12, 12, 8, 3))
RELAX = pose((8, 14, 14), (18, 24, 14), (24, 30, 16), (29, 34, 18), (33, 36, 20))
FIST = pose((14, 18, 18, 0, 8), (80, 96, 56), (80, 96, 56), (80, 96, 56), (80, 94, 54))
FLAT = pose((4, 0, 0, 6), (-4, -6, -4), (-3, -6, -4), (-3, -6, -4), (-2, -6, -4))


def pmix(a, b, f):
    if isinstance(f, dict):
        return {k: a[k] + (b[k] - a[k]) * f[k] for k in DIG}
    return {k: a[k] + (b[k] - a[k]) * f for k in DIG}


def padd(a, **kw):
    out = {k: v.copy() for k, v in a.items()}
    for k, v in kw.items():
        out[k][:len(v)] += v
    return out


REST = {}
for _s in 'rl':
    for _f, (_fr, _tip, _r) in CH.items():
        REST[_f, _s] = ([m if _s == 'r' else rig.mirror(m) for m in _fr], _tip if _s == 'r' else _tip * V((-1, 1, 1)))


def digit(H, side, f, p):
    """World frames of the three bones plus the tip."""
    fr, tip = REST[f, side]
    s = 1 if side == 'r' else -1
    m, prev, out = H, Matrix(), []
    for i in range(3):
        loc = prev.inverted() @ fr[i]
        r = Matrix.Rotation(RAD(-p[i]), 4, 'X')
        if i == 0:
            r = Matrix.Rotation(RAD(p[3] * s), 4, 'Z') @ Matrix.Rotation(RAD(p[4] * s), 4, 'Y') @ r
        m = m @ loc @ r
        out.append(m)
        prev = fr[i]
    out.append(m @ (fr[2].inverted() @ tip))
    return out


def grip(side, c, thumb, back, r, y=.074, skew=0, depth=.0165, roll=0):
    """Hand matrix for holding a bar through c. thumb: bar direction on the thumb side; back: where the back
    of the hand faces; r: bar half thickness under the palm; y: how far from the wrist the bar crosses;
    skew: turn about the back axis; roll: turn about the bar."""
    t = V(thumb).normalized()
    if roll:
        back = Matrix.Rotation(RAD(roll), 3, t) @ V(back)
    x = -t if side == 'r' else t
    z = V(back)
    z = (z - x * z.dot(x)).normalized()
    m = Matrix((x, z.cross(x), z)).transposed()
    if skew:
        m = m @ Matrix.Rotation(RAD(skew if side == 'r' else -skew), 3, 'Z')
    h = m.to_4x4()
    h.translation = V(c) - m @ V((0, y, -(depth + r)))
    return h


def close(H, side, bvh, start=None, digits=rig.FINGERS, lim=(82, 100, 66), squeeze=.0016, fixed=None, mn=(-12, 0, 0)):
    """Curl each finger, joint by joint, until its pad meets the surface."""
    out = {k: v.copy() for k, v in (start or RELAX).items()}
    for f in digits:
        r = CH[f][2]
        p = out[f]
        th = f == 'thumb'
        for j in range(3):
            lo, hi = (mn[j], lim[j]) if not th else ((-14, -8, -8)[j], (40, 50, 60)[j])
            a = lo
            while a < hi:
                p[j] = a
                if j < 2:  # keep later joints loosely curled while testing this one
                    for q in range(j + 1, 3):
                        p[q] = max(p[q], 0)
                fr = digit(H, side, f, p)
                A = fr[j].translation
                B = fr[j + 1].translation if j < 2 else fr[3]
                hit = False
                for k in ((.45, .7, .95) if j == 0 else (.3, .6, .9)):
                    q = A.lerp(B, k)
                    rad = r[j] + (r[j + 1] - r[j]) * k - squeeze
                    loc, n, _, d = bvh.find_nearest(q, .06)
                    if loc and (d < rad or (q - loc).dot(n) < 0 and d < .02):
                        hit = True
                        break
                if hit:
                    break
                a += 1.5
            p[j] = a
    for k, v in (fixed or {}).items():
        out[k] = np.array(list(v) + [0] * (5 - len(v)), float)
    return out


def bvh_of(obs, exclude=()):
    vs, fs = [], []
    for o in obs:
        if o.get('bone') in exclude or o['mat'].startswith('stencil'):
            continue
        n = len(vs)
        vs += [v.co.copy() for v in o.data.vertices]
        fs += [tuple(n + i for i in p.vertices) for p in o.data.polygons]
    return BVHTree.FromPolygons(vs, fs)


# --- arm solve -----------------------------------------------------------------------------------------------------
def solve_arm(side, H, shoulder=None, pole=None, pull=(0, 0, 0)):
    """{bone: world matrix} for an arm whose hand sits at H."""
    s = 1 if side == 'r' else -1
    S = V(rig.SHOULDER[side]) + V(pull)
    W = H.translation.copy()
    a, b = rig.UPPER, rig.FORE
    d = W - S
    L = d.length
    mx = (a + b) * .992
    if L > mx:  # the shoulder is never seen, so let it reach
        S = W - d * (mx / L)
        d = W - S
        L = mx
    L = max(L, .10)
    n = d.normalized()
    pole = V(pole) if pole else V((.55 * s, -.25, -1.))
    q = (pole - n * pole.dot(n)).normalized()
    ca = (a * a + L * L - b * b) / (2 * a * L)
    ca = max(-1, min(1, ca))
    E = S + n * (a * ca) + q * (a * math.sqrt(1 - ca * ca))
    zh = H.col[2].to_3d()

    def fr(p, to, z):
        y = (to - p).normalized()
        zz = z - y * z.dot(y)
        return rig.frame(p, y, zz if zz.length > .15 else H.col[1].to_3d() * -1)
    fore = fr(E, W, zh)
    up = fr(S, E, fore.col[2].to_3d())
    sh = rig.rest()[f'shoulder_{side}'][1].copy()
    sh.translation = S - V((0, .05, 0))
    return {f'shoulder_{side}': sh, f'upper_arm_{side}': up, f'forearm_{side}': fore, f'hand_{side}': H}


class Hand:
    """Keys: (time, space, matrix, pose[, ease[, arc]]). Matrices are in rest weapon space for any weapon bone,
    or camera space for 'cam'. arc: camera-space offset at the middle of the move that ends at this key."""

    def __init__(self, side, keys, pole=None):
        self.side, self.keys, self.pole = side, keys, pole

    def eval(self, t, space):
        ks = self.keys
        lagged = {}
        for i, d in enumerate(DIG):
            tt = t - (.012 * (i - 1) if d != 'thumb' else .01)
            a, b, f = self.seg(tt)
            lagged[d] = a[3][d] + (b[3][d] - a[3][d]) * f
        a, b, f = self.seg(t)
        A, B = space(a[1], a[2]), space(b[1], b[2])
        m = mlerp(A, B, f)
        if len(b) > 5 and b[5]:
            m.translation += V(b[5]) * (4 * f * (1 - f))
        return m, lagged

    def seg(self, t):
        ks = self.keys
        if t <= ks[0][0]:
            return ks[0], ks[0], 0.
        for a, b in zip(ks, ks[1:]):
            if t < b[0]:
                u = (t - a[0]) / (b[0] - a[0])
                return a, b, ease(u, b[4] if len(b) > 4 else 'io')
        return ks[-1], ks[-1], 0.


class Clip:
    def __init__(self, name, length, weapon=None, parts=None, right=None, left=None, loop=False, marks=None,
                 spring=None, pull=None, path=None):
        """weapon(t) -> (pos, rot deg) offsets from the hold pose; or a key list [(t, (px,py,pz,rx,ry,rz))].
        path(t) -> matrix replaces the hold pose, with weapon still applied on top.
        parts: {bone: fn(t) or keys -> (px,py,pz,rx,ry,rz) in the bone's own frame}."""
        self.name, self.length, self.loop = name, round(length * FPS) / FPS, loop
        self.weapon, self.parts = weapon, parts or {}
        self.right, self.left = right, left
        self.marks, self.spring, self.pull, self.path = marks or {}, spring, pull, path


def val(f, t):
    if f is None:
        return np.zeros(6)
    if callable(f):
        return np.array(f(t), float)
    v = curve(f, t)
    return np.pad(v, (0, 6 - len(v))) if len(v) < 6 else v


def sprung(f, length, freq, zeta, resp=1.):
    """Drive a second-order system with a track: gives overlap and settle. Returns sampled values per frame."""
    dt = 1 / 480
    k1, k2, k3 = zeta / (math.pi * freq), 1 / (2 * math.pi * freq) ** 2, resp * zeta / (2 * math.pi * freq)
    x0 = val(f, 0)
    y, yd, xp = x0.copy(), np.zeros(6), x0
    n = round(length * FPS)
    out = [y.copy()]
    for i in range(n):
        for s in range(480 // FPS):
            x = val(f, (i + (s + 1) * FPS / 480) / FPS)
            xd = (x - xp) / dt
            xp = x
            y = y + yd * dt
            yd = yd + (x + xd * k3 - y - yd * k1) / k2 * dt
        out.append(y.copy())
    # land exactly on the target
    end = val(f, length)
    for i in range(6):
        if n - i > 0:
            w = ease(i / 6)
            out[n - i] = end + (out[n - i] - end) * w
    return out


class Animator:
    def __init__(self, arm, hold, bones, follow=None):
        """bones: {name: (parent, pivot matrix in weapon space)}; 'weapon' is implied.
        follow: forearm bone that carries the weapon; hand keys must then be in camera space."""
        self.arm, self.hold, self.bones, self.follow = arm, hold, bones, follow
        self.R = {b.name: b.matrix_local.copy() for b in arm.data.bones}
        self.P = {b.name: b.parent.name if b.parent else None for b in arm.data.bones}
        self.order = [b.name for b in arm.data.bones]
        self.piv = {'weapon': Matrix(), **{k: v[1] for k, v in bones.items()}}

    def frame(self, c, t, i, sp):
        W = {'root': self.R['root']}

        def place():
            o = sp[i] if sp else val(c.weapon, t)
            hold = c.path(t) if c.path else self.hold
            if self.follow:
                hold = W[self.follow] @ self.R[self.follow].inverted() @ self.hold
            W['weapon'] = Matrix.Translation(o[:3]) @ hold @ tr((0, 0, 0), o[3:6])
            for b, (par, piv) in self.bones.items():
                v = val(c.parts.get(b), t)
                pp = self.piv[par]
                W[b] = W[par] @ pp.inverted() @ piv @ tr(v[:3], v[3:6])
        if self.hold is not None and not self.follow:
            place()

        def space(s, m):
            return m if s == 'cam' else W['weapon' if s == 'w' else s] @ self.piv['weapon' if s == 'w' else s].inverted() @ m
        for h in (c.left, c.right) if self.follow == 'forearm_l' else (c.right, c.left):
            if h is None:
                continue
            if self.follow and h is c.right:
                place()     # the right hand may be working on the thing the left arm carries
            H, p = h.eval(t, space)
            pull = c.pull(t, h.side) if c.pull else (0, 0, 0)
            pole = h.pole(t) if callable(h.pole) else h.pole
            W.update(solve_arm(h.side, H, pole=pole, pull=pull))
            for f in DIG:
                fr = digit(H, h.side, f, p[f])
                for k in range(3):
                    W[f'{f}_{k + 1}_{h.side}'] = fr[k]
        if self.follow:
            place()
        return W

    def bake(self, c):
        n = round(c.length * FPS)
        sp = sprung(c.weapon, c.length, *c.spring) if c.spring else None
        data = {b: np.empty((n + 1, 7)) for b in self.order}
        prev = {}
        for i in range(n + 1):
            W = self.frame(c, i / FPS, i, sp)
            for b in self.order:
                w = W.get(b)
                pa = self.P[b]
                if w is None:
                    w = (W[pa] @ self.R[pa].inverted() @ self.R[b]) if pa else self.R[b]
                    W[b] = w
                rl = self.R[pa].inverted() @ self.R[b] if pa else self.R[b]
                loc = rl.inverted() @ (W[pa].inverted() @ w if pa else w)
                p, q, _ = loc.decompose()
                if b in prev and prev[b].dot(q) < 0:
                    q = -q
                prev[b] = q
                data[b][i] = (*p, *q)
        act = bpy.data.actions.new(c.name)
        act.use_fake_user = True
        fr = np.arange(n + 1, dtype='f')
        for b in self.order:
            d = data[b]
            for path, off, cnt in (('location', 0, 3), ('rotation_quaternion', 3, 4)):
                for k in range(cnt):
                    fc = act.fcurves.new(f'pose.bones["{b}"].{path}', index=k, action_group=b)
                    fc.keyframe_points.add(n + 1)
                    co = np.empty((n + 1) * 2, 'f')
                    co[0::2], co[1::2] = fr, d[:, off + k]
                    fc.keyframe_points.foreach_set('co', co)
                    fc.keyframe_points.foreach_set('interpolation', np.ones(n + 1, 'i'))
                    fc.update()
        act.frame_range = (0, n)
        act.use_frame_range = True
        self.arm.animation_data_create()
        self.arm.animation_data.action = act     # binds the slot, without which the exporter skips it
        return act
