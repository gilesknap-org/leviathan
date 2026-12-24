"""The creature motion library with clips solved side by side in forked workers, and blend shape tracks."""
import os
import numpy as np
import bpy
import rig as _rig
from rig import *  # noqa: F401,F403
from build import TMP, log

WORKERS = int(os.environ.get('WORKERS', 6))


def compute(c, poses, springs):
    c.L = np.array([p.L for p in poses])
    c.T = np.array([p.T for p in poses])
    c.Sc = np.array([p.S for p in poses])
    if c.loop:
        c.Sc[-1], c.L[-1], c.T[-1] = c.Sc[0], c.L[0], c.T[0]
    m = c.n - 1
    reps = int(np.ceil(1.6 / c.length)) if c.loop else 1
    if reps > 1:                    # a short loop is played several times over until its springs have settled
        long = Clip(c.rig, c.name, c.length * reps, True)
        ix = np.append(np.tile(np.arange(m), reps), 0)
        L, T = c.L[ix].copy(), c.T[ix].copy()
        for spec in springs:
            long._spring(L, T, *spec)
        c.L[:] = L[-(m + 1):]
        c.L[-1] = c.L[0]
        return
    for spec in springs:
        c._spring(c.L, c.T, *spec)


def curves(act, slot_curves, path, group, val, n):
    fr = np.arange(n, dtype=np.float32)
    for k in range(val.shape[1]):
        fc = slot_curves.new(path, index=k, action_group=group) if group else slot_curves.new(path)
        fc.keyframe_points.add(n)
        fc.keyframe_points.foreach_set('co', np.stack([fr, val[:, k].astype(np.float32)], 1).reshape(-1))
        fc.keyframe_points.foreach_set('interpolation', np.ones(n, np.int32))
        fc.update()


def track(owner, act, slot, name):
    ad = owner.animation_data or owner.animation_data_create()
    tr = ad.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 0, act)
    st.action_slot = slot
    tr.mute = True


def write(rig, name, n, L, T, Sc):
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    ad = rig.arm.animation_data or rig.arm.animation_data_create()
    slot = act.slots.new('OBJECT', rig.arm.name)
    ad.action = act
    ad.action_slot = slot
    for i, b in enumerate(rig.names):
        R = rig.R[i]
        q = quats(np.einsum('ji,njk,kl->nil', R, L[:, i], R))
        for ch, val, idle in (('rotation_quaternion', q, None), ('location', T[:, i] @ R, 0.0), ('scale', Sc[:, i], 1.0)):
            if idle is not None and np.abs(val - idle).max() < 1e-6:
                continue
            curves(act, act.fcurves, f'pose.bones["{b}"].{ch}', b, val, n)
    ad.action = None
    track(rig.arm, act, slot, name)
    for pb in rig.arm.pose.bones:
        pb.matrix_basis.identity()


class Body(_rig.Body):
    """clip() starts a worker and returns at once; finish() collects them all. check=(contacts, speed, fn) measures foot slide.
    `shapes` maps blend shape names to a control and column, written to every mesh that has them."""
    only = None

    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.jobs, self.running = [], []

    def clip(self, name, length, loop=False, fn=None, springs=None, floor=None, info=None, check=None, **keys):
        n = int(round(length * FPS)) + 1
        self.clips[name] = dict(info or {}, length=round((n - 1) / FPS, 3), loop=loop)
        if self.only and name not in self.only:
            return
        while len(self.running) >= WORKERS:
            self._reap()
        path = os.path.join(TMP, f'clip_{self.rig.arm.name}_{name}.npz')
        if os.path.exists(path):
            os.remove(path)
        pid = os.fork()
        if pid == 0:
            code = 1
            try:
                self._solve_clip(path, name, length, loop, fn, springs, floor, check, keys)
                code = 0
            except BaseException:
                import traceback
                traceback.print_exc()
            finally:
                import sys
                sys.stdout.flush()
                sys.stderr.flush()
                os._exit(code)
        self.running.append(pid)
        self.jobs.append((name, n, path))

    def _reap(self):
        pid = self.running.pop(0)
        if os.waitpid(pid, 0)[1]:
            raise RuntimeError('a clip failed')

    def _solve_clip(self, path, name, length, loop, fn, springs, floor, check, keys):
        rig = self.rig
        c = Clip(rig, name, length, loop)
        rig.err = 0
        Q = {}
        for k, base in self.base.items():
            v = keys.pop(k, None)
            Q[k] = np.repeat(np.atleast_2d(np.asarray(base, float)), c.n, 0) if v is None else curve(v, c.t)
        assert not keys, (name, keys)
        if fn:
            fn(c.t, Q)
        run = lambda: [self.solve({k: v[i] for k, v in Q.items()}) for i in range(c.n)]
        poses = run()
        note = ''
        if floor if floor is not None else not loop:
            for _ in range(6):
                low = {k: np.maximum(-.003 - z, 0) for k, z in lowest(rig, poses, self.groups, 3).items()}
                if max(x.max() for x in low.values()) < .008:
                    break
                for g, x in low.items():
                    if g in self.limbs:
                        Q[g][:, 2] += ease_up(x, 2)
                    else:
                        self.carry(Q, g, ease_up(x))
                poses = run()
            left = {k: round(float(x.max()), 3) for k, x in low.items() if x.max() > .015}
            note = f' FLOOR {left}' if left else ''
        compute(c, poses, self.springs if springs is None else springs)
        if check:
            con, speed, f = check
            slide(c, con, speed, f.on)
        extra = {'q_' + k: v for k, v in Q.items() if k in getattr(self, 'keep', ())}
        np.savez(path, L=c.L, T=c.T, Sc=c.Sc, **extra)
        if rig.err > .03:
            note += f' reach error {rig.err:.3f}'
        log(f'clip {name} {c.length:.2f}s{note}')

    def finish(self):
        while self.running:
            self._reap()
        out = {}
        for name, n, path in self.jobs:
            z = np.load(path)
            write(self.rig, name, n, z['L'], z['T'], z['Sc'])
            out[name] = {k[2:]: z[k] for k in z.files if k.startswith('q_')}
        log(f'{len(self.jobs)} clips written')
        return out
