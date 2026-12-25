"""A small cloth solver in numpy, so that clothes hang, bunch and crease by themselves: threads that keep their length, gravity,
and a body they may not enter. Metres. The result is deterministic and needs no Blender slot."""
import numpy as np
import lowpoly
from clay import unit, normals

F = np.float32


def tris(f):
    q = f[f[:, 3] >= 0] if f.shape[1] == 4 else f[:0]
    return np.concatenate([f[:, :3], q[:, [0, 2, 3]]]) if f.shape[1] == 4 else f


def spread(e, x, n):
    """Sum of per-edge vectors +x at the first end and -x at the second."""
    return np.stack([np.bincount(e[:, 0], x[:, c], n) - np.bincount(e[:, 1], x[:, c], n) for c in range(3)], 1)


def relax(v, f, n, k=.5, hold=None):
    """Plain smoothing."""
    e = lowpoly.edges(f)[0]
    d = np.maximum(np.bincount(e.reshape(-1), minlength=len(v)), 1)[:, None]
    for _ in range(n):
        m = -spread(e, v[e[:, 0]] - v[e[:, 1]], len(v)) / d * k
        v = v + (m if hold is None else m * hold[:, None])
    return v


class Solid:
    """What the cloth lies on: the nearest point's plane."""

    def __init__(self, *parts, keep=None):
        from mathutils.kdtree import KDTree
        V, N = [], []
        for v, f in parts:
            t = tris(f)
            used = np.unique(t)
            V.append(v[used]), N.append(normals(v, t)[used])
        self.v, self.n = np.concatenate(V).astype(float), np.concatenate(N).astype(float)
        if keep is not None:
            k = keep(self.v, self.n)
            self.v, self.n = self.v[k], self.n[k]
        self.kd = KDTree(len(self.v))
        if hasattr(self.kd, 'fill'):
            self.kd.fill(self.v)
        else:
            for i, p in enumerate(self.v.tolist()):
                self.kd.insert(p, i)
            self.kd.balance()

    def near(self, P):
        if hasattr(self.kd, 'near'):
            return self.kd.near(P)
        return np.array([self.kd.find(p)[1] for p in P.tolist()])

    def push(self, P, near, gap):
        """How far each point must move to stay `gap` outside, and whether it touches."""
        d = ((P - self.v[near]) * self.n[near]).sum(1)
        need = np.maximum(gap - d, 0)
        return self.n[near] * need[:, None], need > 0


def drape(v, f, solid, rest=None, slack=1.0, steps=60, inner=8, g=1.0, gap=.004, pin=None, bend=.05, target=None, pull=None, keep=0.0, every=6, grip=.6, tight=None, ground=None, seed=None):
    """Let quads (v, f) fall into place. slack scales every thread's rest length (number, or a function of edge middles and
    directions). pin 0..1 holds points at their place (or at `target`). tight = [(indices, length)] draws loops together.
    keep pulls weakly back to the start, so that a garment keeps its cut."""
    v = np.asarray(v, float).copy()
    n = len(v)
    e = lowpoly.edges(f)[0]
    q = f[f[:, 3] >= 0]
    dg = np.concatenate([q[:, [0, 2]], q[:, [1, 3]]])
    E = np.concatenate([e, dg])
    src = v if rest is None else np.asarray(rest, float)
    d0 = src[E[:, 1]] - src[E[:, 0]]
    L = np.linalg.norm(d0, axis=1)
    k = slack(src[E].mean(1), d0 / np.maximum(L, 1e-9)[:, None]) if callable(slack) else slack
    L = L * k
    stiff = np.r_[np.ones(len(e)), np.full(len(dg), .35)]
    deg = np.maximum(np.bincount(E.reshape(-1), np.repeat(stiff, 2), n), 1e-6)[:, None]
    de = np.maximum(np.bincount(e.reshape(-1), minlength=n), 1)[:, None]
    free = 1 - (np.zeros(n) if pin is None else np.asarray(pin, float))[:, None]
    home = v.copy() if target is None else np.asarray(target, float)
    if seed is not None:
        v = v + unit(np.random.default_rng(seed).normal(0, 1, v.shape)) * .0012 * free
    old = v.copy()
    near = solid.near(v)
    for s in range(steps):
        vel = (v - old) * .90
        old = v.copy()
        v = v + (vel + np.array([0, 0, -g * .0011])) * free
        if s % every == 0:
            near = solid.near(v)
        for _ in range(inner):
            d = v[E[:, 1]] - v[E[:, 0]]
            l = np.linalg.norm(d, axis=1)
            c = d * (stiff * (l - L) / np.maximum(l, 1e-9) * .5)[:, None]
            v += spread(E, c, n) / deg * 1.55 * free
            for ix, length in tight or ():
                loop = v[ix]
                r = np.linalg.norm(loop - np.roll(loop, 1, 0), axis=1).sum()
                if r > length:
                    v[ix] = loop.mean(0) + (loop - loop.mean(0)) * (1 - .25 * (1 - length / r))
            out, touch = solid.push(v, near, gap)
            v += out * np.maximum(free, .0)
        v[touch] = old[touch] + (v[touch] - old[touch]) * (1 - grip * .5)
        lap = -spread(e, v[e[:, 0]] - v[e[:, 1]], n) / de
        v += (lap + spread(e, lap[e[:, 0]] - lap[e[:, 1]], n) / de * .5) * bend * free
        if keep:
            v += (home - v) * keep * free
        if ground is not None:
            v[:, 2] = np.maximum(v[:, 2], ground)
        v = v * free + home * (1 - free)
    out, _ = solid.push(v, solid.near(v), gap)
    return v + out * free
