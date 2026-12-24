"""Pose solving in numpy and baking to actions. Rotations are deltas from rest in character axes:
pitch (about +X, nose up), yaw (about +Z, to the left), roll (about +Y, right side down)."""
import bpy
import numpy as np
from build import log

FPS = 30


def rx(d):
    a = np.radians(d); c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(d):
    a = np.radians(d); c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(d):
    a = np.radians(d); c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def pyr(p, y=0, r=0):
    return rz(y) @ rx(p) @ ry(r)


def axis(v, d):
    v = np.asarray(v, float) / np.linalg.norm(v)
    a = np.radians(d)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + np.sin(a) * K + (1 - np.cos(a)) * K @ K


def between(a, b, limit=None):
    """Smallest rotation taking a to b, optionally clamped in degrees."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    c = np.cross(a, b)
    s = np.linalg.norm(c)
    ang = np.degrees(np.arctan2(s, a @ b))
    if s < 1e-7:
        return np.eye(3)
    if limit is not None:
        ang = limit * np.tanh(ang / limit)
    return axis(c, ang)


def between_blend(M, w):
    """Fraction w of rotation M."""
    from mathutils import Matrix, Quaternion
    if w > .999:
        return M
    return np.array(Quaternion().slerp(Matrix(M.tolist()).to_quaternion(), w).to_matrix())


def frame(y, hint):
    y = y / np.linalg.norm(y)
    x = np.cross(y, hint)
    x /= max(np.linalg.norm(x), 1e-9)
    return np.stack([x, y, np.cross(x, y)], 1)


# --- curves -------------------------------------------------------------------------

EASE = {
    'io': lambda u: u * u * (3 - 2 * u), 'lin': lambda u: u, 'in': lambda u: u ** 2.4, 'in3': lambda u: u ** 3.5,
    'out': lambda u: 1 - (1 - u) ** 2.4, 'out3': lambda u: 1 - (1 - u) ** 4, 'hold': lambda u: u * 0,
    'over': lambda u: 1 + 2.2 * (u - 1) ** 3 + 1.2 * (u - 1) ** 2,
}


def curve(keys, t):
    """Keys (time, value[, ease into this key]); default is a flowing monotone cubic."""
    t = np.asarray(t, float)
    T = np.array([k[0] for k in keys], float)
    X = np.array([np.atleast_1d(np.asarray(k[1], float)) for k in keys])
    if len(keys) == 1:
        return np.repeat(X, len(t), 0)
    h = np.diff(T)[:, None]
    d = np.diff(X, axis=0) / h
    m = np.zeros_like(X)
    a, b = d[:-1], d[1:]
    w1, w2 = 2 * h[1:] + h[:-1], h[1:] + 2 * h[:-1]
    same = a * b > 0
    with np.errstate(divide='ignore', invalid='ignore'):
        m[1:-1] = np.where(same, (w1 + w2) / (w1 / a + w2 / b), 0)
    m = np.nan_to_num(m)
    i = np.clip(np.searchsorted(T, t, 'right') - 1, 0, len(T) - 2)
    u = np.clip((t - T[i]) / np.diff(T)[i], 0, 1)[:, None]
    H = np.diff(T)[i][:, None]
    out = ((2 * u ** 3 - 3 * u ** 2 + 1) * X[i] + (u ** 3 - 2 * u ** 2 + u) * H * m[i]
           + (-2 * u ** 3 + 3 * u ** 2) * X[i + 1] + (u ** 3 - u ** 2) * H * m[i + 1])
    for s in range(len(keys) - 1):
        if len(keys[s + 1]) > 2:
            q = i == s
            e = EASE[keys[s + 1][2]](u[q])
            out[q] = X[s] + (X[s + 1] - X[s]) * e
    return out


# --- skeleton -------------------------------------------------------------------------

class Rig:
    def __init__(self, model):
        arm = model.arm
        self.arm = arm
        self.names = [b[0] for b in model.bones]
        self.ix = {n: i for i, n in enumerate(self.names)}
        self.par = [self.ix[b[1]] if b[1] else -1 for b in model.bones]
        self.head = np.array([np.asarray(b[2], float) for b in model.bones])
        self.tail = np.array([np.asarray(b[3], float) for b in model.bones])
        self.R = np.array([np.array(arm.data.bones[n].matrix_local)[:3, :3] for n in self.names])
        self.err = 0.0
        self.v, self.W = model.v, model.W
        arm.rotation_mode = 'QUATERNION'
        for pb in arm.pose.bones:
            pb.rotation_mode = 'QUATERNION'

    def pose(self):
        return Pose(self)


class Pose:
    def __init__(self, rig):
        self.rig = rig
        n = len(rig.names)
        self.L = np.tile(np.eye(3), (n, 1, 1))
        self.T = np.zeros((n, 3))
        self.S = np.ones((n, 3))        # scale, for bones without children only
        self.D = self.L.copy()
        self.P = rig.head.copy()

    def rot(self, b, p=0, y=0, r=0):
        i = self.rig.ix[b]
        self.L[i] = self.L[i] @ pyr(p, y, r)

    def turn(self, b, M):
        i = self.rig.ix[b]
        self.L[i] = self.L[i] @ M

    def loc(self, b, v):
        self.T[self.rig.ix[b]] += np.asarray(v, float)

    def fk(self, start=None):
        r = self.rig
        for i in range(r.ix[start] if start else 0, len(r.names)):
            p = r.par[i]
            if p < 0:
                self.D[i] = self.L[i]
                self.P[i] = r.head[i] + self.T[i]
            else:
                self.D[i] = self.D[p] @ self.L[i]
                self.P[i] = self.P[p] + self.D[p] @ (r.head[i] - r.head[p] + self.T[i])
        return self

    def point(self, b, rest):
        """Where a rest-space point carried by bone b is now."""
        i = self.rig.ix[b]
        return self.P[i] + self.D[i] @ (np.asarray(rest, float) - self.rig.head[i])

    def setD(self, b, M):
        """Give a bone a world delta; call fk afterwards for its children."""
        i = self.rig.ix[b]
        p = self.rig.par[i]
        self.L[i] = self.D[p].T @ M
        self.D[i] = M

    def ik(self, a, b, c, target, pole, end=None, soft=0.985):
        """Two-segment chain a-b reaching for the head of c. `pole` is a world direction for the middle joint."""
        r = self.rig
        ia, ib, ic = r.ix[a], r.ix[b], r.ix[c]
        S = self.P[ia]
        v = np.asarray(target, float) - S
        l1, l2 = np.linalg.norm(r.head[ib] - r.head[ia]), np.linalg.norm(r.head[ic] - r.head[ib])
        d = np.linalg.norm(v)
        m = (l1 + l2) * soft
        if d > m:
            r.err = max(r.err, d - m)
            v = v / d * m
            d = m
        lo = abs(l1 - l2) * 1.05 + 0.02
        if d < lo:
            r.err = max(r.err, lo - d)
            v = v / max(d, 1e-6) * lo
            d = lo
        u = v / d
        x = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
        h = np.sqrt(max(l1 * l1 - x * x, 0))
        pole = np.asarray(pole, float)
        q = pole - (pole @ u) * u
        q /= max(np.linalg.norm(q), 1e-6)
        K = S + u * x + q * h
        W = S + v
        # Rest frame of the bend plane
        ra, rb, rc = r.head[ia], r.head[ib], r.head[ic]
        ru = (rc - ra) / np.linalg.norm(rc - ra)
        rq = (rb - ra) - ((rb - ra) @ ru) * ru
        self.setD(a, frame(K - S, q) @ frame(rb - ra, rq).T)
        self.P[ib] = K
        self.D[ib] = np.eye(3)
        self.setD(b, frame(W - K, q) @ frame(rc - rb, rq).T)
        if end is not None:
            self.setD(c, end)
        self.fk(a)


def lowest(rig, poses, groups, step=1):
    """Lowest skinned height per frame for each group of bones (matched by name prefix)."""
    top = rig.W.argmax(1)
    out = {}
    for g, pre in groups.items():
        ids = [i for i, n in enumerate(rig.names) if n.startswith(pre)]
        vi = np.flatnonzero(np.isin(top, ids))[::step]
        v, W = rig.v[vi].astype(float), rig.W[vi].astype(float)
        use = np.flatnonzero(W.max(0) > 0)
        z = np.zeros((len(poses), len(vi)))
        for k, p in enumerate(poses):
            for b in use:
                z[k] += W[:, b] * (p.P[b][2] + (v - rig.head[b]) @ p.D[b][2])
        out[g] = z.min(1)
    return out


def ease_up(x, w=3):
    """Smooth envelope that never falls below x."""
    n = len(x)
    m = np.array([x[max(0, i - w):i + w + 1].max() for i in range(n)])
    k = np.hanning(2 * w + 3)[1:-1]
    return np.convolve(np.pad(m, w, 'edge'), k / k.sum(), 'valid')


class Clip:
    def __init__(self, rig, name, length, loop=False):
        self.rig, self.name, self.loop = rig, name, loop
        self.n = int(round(length * FPS)) + 1
        self.t = np.arange(self.n) / FPS
        self.length = (self.n - 1) / FPS

    def bake(self, poses, springs=(), root_only=()):
        """springs: (chain of bones, frequency Hz, damping, clamp degrees)."""
        rig = self.rig
        L = np.array([p.L for p in poses])
        T = np.array([p.T for p in poses])
        Sc = np.array([p.S for p in poses])
        if self.loop:
            Sc[-1] = Sc[0]
            L[-1], T[-1] = L[0], T[0]
        for spec in springs:
            self._spring(L, T, *spec)
        self.min_z = None
        act = bpy.data.actions.new(self.name)
        act.use_fake_user = True
        ad = rig.arm.animation_data or rig.arm.animation_data_create()
        slot = act.slots.new('OBJECT', rig.arm.name)
        ad.action = act
        ad.action_slot = slot
        fr = np.arange(self.n, dtype=np.float32)
        for i, n in enumerate(rig.names):
            R = rig.R[i]
            B = np.einsum('ji,njk,kl->nil', R, L[:, i], R)
            q = quats(B)
            for ch, val, idle in (('rotation_quaternion', q, np.array([1, 0, 0, 0])),
                                  ('location', T[:, i] @ R, np.zeros(3)), ('scale', Sc[:, i], np.ones(3))):
                if ch != 'rotation_quaternion' and np.abs(val - idle).max() < 1e-6:
                    continue
                for k in range(val.shape[1]):
                    fc = act.fcurves.new(f'pose.bones["{n}"].{ch}', index=k, action_group=n)
                    fc.keyframe_points.add(self.n)
                    co = np.stack([fr, val[:, k].astype(np.float32)], 1).reshape(-1)
                    fc.keyframe_points.foreach_set('co', co)
                    fc.keyframe_points.foreach_set('interpolation', np.ones(self.n, np.int32))
                    fc.update()
        ad.action = None
        tr = ad.nla_tracks.new()
        tr.name = self.name
        st = tr.strips.new(self.name, 0, act)
        st.action_slot = slot
        tr.mute = True
        for pb in rig.arm.pose.bones:
            pb.matrix_basis.identity()
        self.L, self.T = L, T
        return self

    def solve(self):
        """World deltas and joint positions of the final motion."""
        out = []
        for l, t in zip(self.L, self.T):
            p = Pose(self.rig)
            p.L, p.T = l, t
            out.append(p.fk())
        return out

    def _spring(self, L, T, chain, hz, damp, limit):
        rig = self.rig
        n = self.n
        idx = np.arange(n)
        if self.loop:
            seq = np.concatenate([np.arange(n - 1)] * 3 + [[0]])
            keep = 2 * (n - 1)
        else:
            seq, keep = idx, 0
        poses = []
        for i in idx:
            p = Pose(rig)
            p.L, p.T = L[i].copy(), T[i]
            poses.append(p.fk())
        ci = [rig.ix[b] for b in chain]
        x = [None] * len(ci)
        v = [np.zeros(3)] * len(ci)
        w = 2 * np.pi * hz
        sub = 6
        dt = 1 / FPS / sub
        prev = [None] * len(ci)
        for s, i in enumerate(seq):
            p = poses[i]
            Dp, Pp = p.D[rig.par[ci[0]]], p.P[rig.par[ci[0]]]
            for j, b in enumerate(ci):
                par = rig.par[b]
                base = Pp + Dp @ (rig.head[b] - rig.head[par] + T[i][b])
                goalD = Dp @ L[i, b]
                rest = rig.tail[b] - rig.head[b]
                goal = base + goalD @ rest
                if x[j] is None:
                    x[j], prev[j] = goal.copy(), goal.copy()
                for q in range(sub):
                    g = prev[j] + (goal - prev[j]) * (q + 1) / sub
                    a = w * w * (g - x[j]) - 2 * damp * w * v[j]
                    v[j] = v[j] + a * dt
                    x[j] = x[j] + v[j] * dt
                    if x[j][2] < .02 and base[2] > .02:      # rests on the floor
                        x[j][2], v[j] = .02, v[j] * np.array([.9, .9, 0])
                prev[j] = goal
                D = between(goalD @ rest, x[j] - base, limit if x[j][2] > .021 else 150) @ goalD
                if s >= keep:
                    self._new = getattr(self, '_new', {})
                    self._new[(s - keep, b)] = Dp.T @ D
                Pp, Dp = base, D
        for (i, b), l in self._new.items():
            L[i, b] = l
        self._new = {}


def quats(M):
    """Rotation matrices to continuous quaternions."""
    from mathutils import Matrix
    q = np.array([Matrix(m).to_quaternion()[:] for m in M.tolist()])
    for i in range(1, len(q)):
        if q[i] @ q[i - 1] < 0:
            q[i] *= -1
    return q


def loco(phase, duty, speed, period, lift, swing_ease=0.5):
    """Foot travel for a gait: returns forward offset, height and swing progress (0 while planted).

    phase runs 0..1 with touchdown at 0. Planted feet move back at exactly `speed`."""
    ph = np.mod(phase, 1.0)
    half = speed * period * duty / 2
    st = ph < duty
    u = np.where(st, 0, (ph - duty) / (1 - duty))
    # swing starts and ends with the ground's speed so the foot neither drags nor stabs
    m = -speed * period * (1 - duty)
    h00, h10 = 2 * u ** 3 - 3 * u ** 2 + 1, u ** 3 - 2 * u ** 2 + u
    h01, h11 = -2 * u ** 3 + 3 * u ** 2, u ** 3 - u ** 2
    y = np.where(st, half - speed * period * ph, h00 * -half + h10 * m * swing_ease + h01 * half + h11 * m * swing_ease)
    z = np.where(st, 0, lift * np.sin(np.pi * np.clip(u, 0, 1) ** 0.8) ** 1.3)
    return y, z, u


class Body:
    """Controls to pose: `torso(p, q)` sets the free bones, then every limb is solved to its goal.

    limbs: key -> dict(a, b, c, tip, pole, frame, toe). `tip` is the rest contact point carried by bone c;
    q[key] is its goal and q[key + 'r'] its (pitch, yaw, roll)."""

    def __init__(self, rig, base, limbs, torso, groups, springs, carry=None):
        self.rig, self.base, self.limbs, self.torso = rig, base, limbs, torso
        self.groups, self.springs, self.carry = groups, springs, carry
        self.clips = {}

    def solve(self, q):
        rig = self.rig
        p = rig.pose()
        self.torso(p, q)
        for key, l in self.limbs.items():
            goal, D = q[key], pyr(*q[key + 'r'])
            if l.get('space'):          # carried by a body bone, as far as q[key + 'w'] says
                w, sp = q[key + 'w'][0], l['space']
                if w > 0:
                    goal = goal + w * (p.point(sp, goal) - goal)
                    D = between_blend(p.D[rig.ix[sp]], w) @ D
            c = goal - D @ (np.asarray(l['tip'], float) - rig.head[rig.ix[l['c']]])
            pole = p.D[rig.ix[l['frame']]] @ (np.asarray(l['pole'], float) + q[key + 'p'])
            if l.get('toe'):
                p.rot(l['toe'], -q[key + 'r'][0] - q[key + 't'][0])
            if l.get('pre'):
                l['pre'](p, goal)
            p.ik(l['a'], l['b'], l['c'], c, pole, D)
        return p

    def clip(self, name, length, loop=False, fn=None, springs=None, floor=None, info=None, **keys):
        rig = self.rig
        c = Clip(rig, name, length, loop)
        rig.err = 0
        Q = {}
        for k, base in self.base.items():
            v = keys.pop(k, None)
            Q[k] = np.repeat(np.atleast_2d(np.asarray(base, float)), c.n, 0) if v is None else curve(v, c.t)
        assert not keys, keys
        if fn:
            fn(c.t, Q)
        run = lambda: [self.solve({k: v[i] for k, v in Q.items()}) for i in range(c.n)]
        poses = run()
        if floor if floor is not None else not loop:
            for _ in range(6):
                low = {k: np.maximum(-.003 - z, 0) for k, z in lowest(rig, poses, self.groups, 3).items()}
                if max(x.max() for x in low.values()) < .008:
                    break
                for g, x in low.items():
                    self.carry(Q, g, ease_up(x)) if g not in self.limbs else Q[g].__setitem__(
                        (slice(None), 2), Q[g][:, 2] + ease_up(x, 2))
                poses = run()
            left = {k: round(float(x.max()), 3) for k, x in low.items() if x.max() > .015}
            if left:
                log('  floor', left)
        c.bake(poses, self.springs if springs is None else springs)
        self.clips[name] = dict(info or {}, length=round(c.length, 3), loop=loop)
        log(f'clip {name} {c.length:.2f}s reach error {rig.err:.3f}')
        return c


def slide(clip, points, speed, planted):
    """Worst drift in metres/second of planted contact points against the moving ground."""
    P = clip.solve()
    worst = 0
    for name, (bone, rest) in points.items():
        w = np.array([p.point(bone, rest) for p in P])
        vel = np.diff(w, axis=0) * FPS
        on = planted[name]
        on = on[:-1] & on[1:]
        if on.any():
            e = np.linalg.norm(vel[on][:, :2] - np.array([0, -speed]), axis=1)
            worst = max(worst, e.max())
    log(f'  {clip.name}: slide {worst:.3f} m/s')
    return worst
