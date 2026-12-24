"""Her heart, the vessels that hold it, the infection hanging from the wound, and the bore. Sculpted as distance fields.
Vertex colour for heart.gdshader: R sickness, G raised vessel, B thin places where light shows, A openness."""
import math
from functools import lru_cache

import numpy as np
from skimage.measure import marching_cubes

from parts import MAT, at
from solids import Mesh, euler, look_basis, smooth_path

WOUND = at(60, 12.4, 18.2)
SLOPE = math.radians(33)
AXIS = np.array([math.sin(math.radians(60)) * math.cos(SLOPE), math.sin(SLOPE), math.cos(math.radians(60)) * math.cos(SLOPE)])     # up the bore, out of her
rng = np.random.default_rng(9)
_n = rng.random((32, 32, 32)).astype(np.float32)


def noise(p, f):
    """Tileable value noise, -1 to 1."""
    q = p * f; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); out = 0.0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = (t[..., 0] if dx else 1 - t[..., 0]) * (t[..., 1] if dy else 1 - t[..., 1]) * (t[..., 2] if dz else 1 - t[..., 2])
                out = out + w * _n[(i[..., 0] + dx) % 32, (i[..., 1] + dy) % 32, (i[..., 2] + dz) % 32]
    return out * 2 - 1


def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)


class Field:
    def __init__(self, lo, hi, h):
        self.lo, self.h = np.array(lo, float), h; self.n = np.ceil((np.array(hi) - lo) / h).astype(int) + 1; self.d = np.full(self.n, 9.0, np.float32)

    def _box(self, lo, hi):
        a = np.clip(np.floor((np.array(lo) - self.lo) / self.h).astype(int), 0, self.n); b = np.clip(np.ceil((np.array(hi) - self.lo) / self.h).astype(int) + 1, 0, self.n)
        s = tuple(slice(i, j) for i, j in zip(a, b)); g = np.stack(np.meshgrid(*[self.lo[k] + self.h * np.arange(a[k], b[k]) for k in range(3)], indexing="ij"), -1); return s, g

    def blob(self, c, r, k=2.0, rot=None, cut=False):
        c, r = np.array(c, float), np.array(r, float); R = max(r) + 3 * k; s, g = self._box(c - R, c + R)
        if g.size == 0: return
        q = (g - c) if rot is None else (g - c) @ rot; l = np.linalg.norm(q / r, axis=-1); d = l * (l - 1) / np.maximum(np.linalg.norm(q / r ** 2, axis=-1), 1e-6)
        self.d[s] = -smin(-self.d[s], d, k) if cut else smin(self.d[s], d, k)

    def tube(self, pts, r, k=1.2, flat=None, cut=False, smooth=1.5):
        """r: one radius or one per point. flat: top planed off at that share of the radius above the middle."""
        p = np.array(pts, float); r = np.broadcast_to(np.asarray(r, float), len(p))
        if smooth and len(p) > 2:
            f = smooth_path(np.c_[p[:, :3]], smooth); t = np.linspace(0, 1, len(f)); r = np.interp(t, np.linspace(0, 1, len(r)), r); p = f
        lo, hi = p.min(0) - r.max() - 2 * k, p.max(0) + r.max() + 2 * k; s, g = self._box(lo, hi)
        if g.size == 0: return
        best = np.full(g.shape[:-1], 1e6, np.float32); top = np.zeros_like(best)
        for a, b, ra, rb in zip(p, p[1:], r, r[1:]):
            e = b - a; t = np.clip(((g - a) @ e) / max(e @ e, 1e-9), 0, 1); d = np.linalg.norm(g - a - t[..., None] * e, axis=-1) - (ra + (rb - ra) * t); m = d < best; best[m] = d[m]
            if flat is not None: top[m] = (a[1] + e[1] * t + flat * (ra + (rb - ra) * t))[m]
        if flat is not None: best = -smin(-best, -(g[..., 1] - top), 0.35)
        self.d[s] = -smin(-self.d[s], best, k) if cut else smin(self.d[s], best, k)

    def at(self, p):
        """Trilinear value at points."""
        q = np.clip((p - self.lo) / self.h, 0, self.n - 1.001); i = q.astype(int); t = q - i; out = 0
        for dx in (0, 1):
            for dy in (0, 1):
                for dz in (0, 1):
                    out = out + np.abs(1 - dx - t[:, 0]) * np.abs(1 - dy - t[:, 1]) * np.abs(1 - dz - t[:, 2]) * self.d[i[:, 0] + dx, i[:, 1] + dy, i[:, 2] + dz]
        return out

    def rough(self, f, amp):
        s, g = self._box(self.lo, self.lo + self.h * self.n); near = self.d < 2.5; self.d[near] += noise(g[near], f) * amp

    def surface(self):
        v, i, n, _ = marching_cubes(np.pad(self.d, 1, constant_values=5.0), 0.0); v = (v - 1) * self.h + self.lo
        f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]]); e = 0.4 * self.h
        n = np.stack([self.at(v + d) - self.at(v - d) for d in np.eye(3) * e], 1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        if (f * n[i[:, 0]]).sum() < 0: i = i[:, ::-1]
        return v, n, i


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


# Vessels: points, radii, planed top
WEST = [(-10, 31.4, -3), (-20, 32.6, -8), (-31, 32.4, -11.5), (-46, 32.2, -15)]          # from the wardens' shelf to the shoulder
NORTH = [(5, 31.2, -8), (9, 30.6, -18), (12.5, 27.8, -29), (15.5, 25.2, -44)]             # from the shoulder to the north ledge
AORTA = [(0, 29, 0), (2.0, 37, -1), (0.5, 43.5, -5), (-6, 48.5, -12), (-13, 51.5, -21), (-22, 54, -33)]
SHOULDER = [(-10.5, 31.2, -3.5), (-8.5, 31.2, -8.5), (-3, 31.2, -11), (3, 31.2, -10.8), (7.5, 31.2, -8)]


def heart_field(h):
    f = Field((-47, -6, -47), (47, 58, 47), h)
    body = Field((-20, -6, -20), (20, 42, 20), h)
    for g in (f, body):
        g.blob((-1.0, 11.5, -0.5), (9.2, 15.5, 8.8), 3.0, euler(z=8)); g.blob((3.6, 15.5, 2.4), (9.0, 12.5, 8.6), 3.0, euler(z=-10, x=6))
        g.blob((-2.2, -1.0, 0.4), (3.6, 4.5, 3.6), 3.0); g.blob((0, 26, -1), (10.5, 6.5, 9), 3.0)
        g.blob((-8.0, 28.0, -1.5), (6.4, 6.0, 7.0), 1.6); g.blob((8.6, 27.0, -1.5), (6.2, 6.4, 7.0), 1.6); g.blob((-10, 24.5, 5.0), (4.0, 3.4, 4.2), 1.2); g.blob((9.6, 24.5, 5.4), (4.2, 3.2, 3.6), 1.2)
        # The groove between the chambers, and the belt under the atria
        g.tube([(6.5, 25, 9.0), (3.0, 18, 11.8), (-1.5, 10, 10.6), (-4.0, 2, 6.0)], 0.9, 1.4, cut=True); g.tube([(-12, 21, 6), (-6, 21.4, 10.5), (2, 22, 11.5), (10, 21.4, 9), (13, 21, 2), (10, 21, -7), (0, 21, -10.5), (-9, 21, -8), (-12, 21, 0), (-12, 21, 6)], 0.6, 1.2, cut=True)
    f.tube(AORTA, [4.0, 3.6, 3.4, 3.3, 3.2, 3.2], 1.6)
    f.tube([(-7, 30, -1), (-9.5, 40, 2), (-11.5, 49, 6), (-14, 60, 9)], [2.8, 2.3, 2.2, 2.4], 1.4)
    f.tube([(8.5, 29, -1), (20, 33.5, -7), (33, 36.5, -15), (46, 38, -22)], [2.6, 2.1, 2.2, 3.0], 1.4)
    f.tube([(3, 30, 5), (6, 35, 14), (4, 38, 26), (-2, 39, 42)], [2.2, 1.8, 1.7, 2.4], 1.4)
    f.tube([(-5, 5, 2), (-14, 5.4, 7), (-24, 12.6, 14), (-39, 21.0, 24)], [2.4, 1.9, 1.9, 2.8], 1.4)
    f.tube([(4, 6, -4), (12, 5.6, -13), (20, 8.4, -22), (28, 11.0, -34)], [2.2, 1.7, 1.7, 2.6], 1.4)
    f.tube([(-6, 4, -4), (-14, 6.5, -16), (-22, 11, -27), (-28, 14, -38)], [2.0, 1.4, 1.4, 2.2], 1.2)
    f.tube(WEST, [3.2, 2.9, 2.9, 4.2], 1.2, flat=0.55); f.tube(NORTH, [3.0, 2.8, 2.8, 4.0], 1.2, flat=0.55); f.tube(SHOULDER, 2.9, 0.8, flat=0.62)
    return f, body


CORONARY = [[(5.5, 25.5, 9.5), (2.6, 18, 12.2), (-1.6, 10, 11.2), (-4.2, 2, 6.8)], [(2.6, 18, 12.2), (7, 14, 11.4), (9.5, 9, 7.5), (8, 4, 4)], [(-1.6, 10, 11.2), (-6, 9, 8.8), (-9.4, 5, 4)], [(2.6, 18, 12.2), (-3, 16.4, 11.4), (-8.6, 14.5, 6.8), (-10.6, 9, 1)],
    [(-12.4, 21.5, 5), (-6, 22, 11), (3, 22.4, 12.2)], [(11, 22, 8), (13.6, 19, 1), (12, 11, -4), (7, 3, -4)], [(0, 21.6, -10.8), (-1, 14, -10.4), (-2, 5, -7)], [(-1, 14, -10.4), (-7, 9, -7.4)], [(-1, 14, -10.4), (6, 10, -8)], [(13.6, 19, 1), (13, 14, 5.5), (10.4, 8.6, 6.6)]]


@lru_cache
def heart(h=0.36):
    f, body = heart_field(h)
    f.rough(0.16, 0.55); f.rough(0.45, 0.14)
    for path in CORONARY:
        f.tube(path, [0.62, 0.5, 0.42, 0.3][:len(path)], 0.35)
    f.blob(WOUND + AXIS * 0.6, (2.6, 2.6, 2.6), 0.9, cut=True); f.tube([WOUND + AXIS * 2, WOUND - AXIS * 7], 1.0, 0.4, cut=True, smooth=0)
    v, n, i = f.surface()
    # Drop the ends that run on into the rock beyond the chamber
    out = np.linalg.norm((v - (0, 22, 0)) / (47.5, 39.5, 47.5), axis=1) > 1; i = i[~out[i].all(1)]
    d = np.linalg.norm(v - WOUND, axis=1) + noise(v, 0.35) * 2.2 + noise(v, 1.1) * 0.8
    below = np.clip((v[:, 1] - WOUND[1]) / 9, -1, 1); sick = 1 - step(2.5, 8.5, d + 1.5 * below)
    # and it runs in the great cracks downward
    side = np.abs(np.degrees(np.arctan2(v[:, 0], v[:, 2])) - 60); sick = np.maximum(sick, 0.75 * step(17, 5, side + noise(v, 0.5) * 7) * step(19, 12, v[:, 1]) * step(-4, 4, v[:, 1]))
    ves = np.zeros(len(v))
    for path in CORONARY:
        p = smooth_path(path, 0.6); dd = np.min(np.linalg.norm(v[:, None] - p[None], axis=2), 1) if len(v) < 1 else np.concatenate([np.min(np.linalg.norm(c[:, None] - p[None], axis=2), 1) for c in np.array_split(v, 60)]); ves = np.maximum(ves, step(1.15, 0.55, dd))
    thin = np.clip(0.5 + 0.9 * noise(v, 0.21) + 0.35 * noise(v, 0.6), 0, 1) * step(-3, 3, v[:, 1])
    open_ = np.clip(f.at(v + n * 1.3) / 1.2, 0, 1) * 0.6 + np.clip(f.at(v + n * 3.4) / 3.2, 0, 1) * 0.4
    inside = body.at(np.clip(v, body.lo, body.lo + body.h * (body.n - 2))) < 1.3; inside &= np.all(np.abs(v[:, [0, 2]]) < 19, axis=1) & (v[:, 1] < 35.5)
    whole = inside[i].sum(1) >= 2
    parts = {}
    for name, keep in (("heart", whole), ("vessels", ~whole)):
        t = i[keep]; used, inv = np.unique(t, return_inverse=True); m = Mesh()
        m.add(MAT + "heart", v[used], n[used], inv.reshape(-1, 3), wear=sick[used], grime=ves[used], wet=thin[used], cavity=open_[used]); parts[name] = m
    r = np.hypot(*(WOUND[[0, 2]])); band = (np.abs(v[:, 1] - WOUND[1]) < 0.5) & (side < 12); print("heart", len(i), "tris; wall at the wound r %.1f to %.1f (bore %.1f)" % (np.hypot(v[band, 0], v[band, 2]).min(), np.hypot(v[band, 0], v[band, 2]).max(), r))
    return parts


def trunk(h=0.3):
    """The infection: a root as thick as a tree from the wound to the ring, with a bracket half way and feelers over the floor."""
    f = Field((0, -2, -6), (32, 23, 28), h); w = WOUND
    f.tube([w + (0.4, 0.2, 0.2), at(60, 14.4, 14.5), at(63, 14.6, 9), at(58, 14.0, 4), at(60, 14.2, -1)], [1.7, 1.5, 1.7, 1.6, 2.6], 0.8)
    for k in range(5):
        a = rng.uniform(-16, 16); f.tube([w + rng.uniform(-1.4, 1.4, 3), at(60 + a, 14.6, 13), at(60 - a * 0.7, 15.0, 7), at(60 + a * 1.4, 14.8, -1)], [0.7, 0.45, 0.5, 0.9], 0.5)
    f.tube([at(60, 13.6, 4.5), at(60, 16.2, 6.4), at(60, 18.4, 7.2)], [1.4, 1.5, 1.8], 0.8); f.blob(at(60, 17.4, 7.0), (2.6, 0.95, 2.6), 0.6)
    for k in range(9):
        a = 60 + (k - 4) * 9 + rng.uniform(-3, 3); r1 = rng.uniform(19, 25); f.tube([at(60, 14.4, 1.0), at(60 + (a - 60) * 0.8, 17, 0.35), at(a + rng.uniform(-6, 6), r1, 0.05)], [1.2, 0.6, 0.15], 0.5)
    f.rough(0.5, 0.3); f.rough(1.3, 0.12)
    v, n, i = f.surface(); keep = v[:, 1] > -1.2; i = i[keep[i].all(1)]
    m = Mesh(); m.add(MAT + "infection", v, n, i, wear=1.0, grime=0.0, wet=np.clip(0.5 + noise(v, 0.4), 0, 1), cavity=np.clip(f.at(v + n * 0.9) / 0.85, 0, 1)); return m


def shell(h=0.22):
    """The case she sleeps in, half see-through ribs."""
    c = at(60, 17.6, 2.3); f = Field(c - 6, c + 6, h); s, g = f._box(c - 6, c + 6); q = (g - c) / (3.5, 5.0, 3.5); l = np.linalg.norm(q, axis=-1); d = np.abs((l - 1) * 3.6) - 0.16
    ang = np.arctan2(q[..., 0], q[..., 2]); rib = np.abs(((ang * 11 / (2 * math.pi) + 0.25 * noise(g, 0.3)) % 1) - 0.5) * 2; gap = 0.75 - rib - 0.4 * noise(g, 0.5); f.d[s] = np.maximum(d, gap * 0.9 - 0.12).astype(np.float32); f.rough(0.8, 0.1)
    v, n, i = f.surface(); keep = v[:, 1] > -0.5; i = i[keep[i].all(1)]; m = Mesh(); m.add(MAT + "infection", v, n, i, wear=1.0, grime=0.0, wet=1.0, cavity=1.0); return m


def bore():
    """The drill string in its own frame: the origin where it enters her, +Y up the bore. Expected of models/setpieces/bore.glb too."""
    m = Mesh(); top = 26.5
    m.cyl("steel", 0.52, top + 7, (0, -7, 0), seg=28, wear=0.8, grime=0.35)
    for y in np.arange(2.8, top, 3.4):
        m.lathe("steel_dark", [(0.52, 0), (0.70, 0.08), (0.70, 0.62), (0.52, 0.70)], (0, y, 0), None, 28, grime=0.4)
        for k in range(8):
            a = k * math.pi / 4; m.cyl("steel_galv", 0.045, 0.12, (0.70 * math.cos(a), y + 0.35, 0.70 * math.sin(a)), look_basis((math.cos(a), 0, math.sin(a))) @ euler(x=0), 6)
    # Flights and teeth at the business end
    t = np.linspace(0, 1, 90); 
    for s in (0, math.pi):
        p = np.c_[0.62 * np.cos(t * 16 + s), -7.4 + t * 7.0, 0.62 * np.sin(t * 16 + s)]; m.tube("steel", p, 0.16, 6, wear=1.0, grime=0.5)
    m.lathe("steel_dark", [(0, -9.0), (0.35, -8.7), (0.95, -7.6), (0.98, -7.1), (0.5, -6.8)], (0, 0, 0), None, 24, wear=1.0, grime=0.6)
    for k in range(18):
        a = k * 2.4; r = 0.25 + 0.7 * (k / 18); m.lathe("brass", [(0, 0.26), (0.05, 0.2), (0.09, 0)], (r * math.cos(a), -9.0 + 1.35 * (k / 18) ** 1.2, r * math.sin(a)), look_basis((math.cos(a) * 0.7, -1, math.sin(a) * 0.7)), 8)
    # Warning bands, long since worn
    for y in (1.6, 8.6, 15.4):
        m.cyl("paint_yellow", 0.525, 0.5, (0, y, 0), seg=28, wear=1.0, grime=0.5); m.cyl("paint_red", 0.527, 0.18, (0, y + 0.16, 0), seg=28, wear=1.0, grime=0.5)
    return m


def to_level(m, slide=0.0):
    """From the bore's own frame into the level."""
    y = AXIS; x = np.cross(y, (0, 1, 0)); x /= np.linalg.norm(x); z = np.cross(x, y); out = Mesh(); out.merge(m, WOUND + AXIS * slide, np.stack([x, y, z], 1)); return out


def _kept(f):
    """Sculpting takes half a minute: keep the result until this file changes."""
    import hashlib
    import pickle
    from pathlib import Path
    here = Path(__file__).resolve(); store = here.parents[3] / "tools/world/.tools/build/l5_engine"; key = hashlib.md5(here.read_bytes()).hexdigest()[:10]

    def g():
        p = store / f"sculpt_{f.__name__}_{key}.pkl"
        if p.exists(): return pickle.loads(p.read_bytes())
        out = f(); store.mkdir(parents=True, exist_ok=True)
        for old in store.glob(f"sculpt_{f.__name__}_*.pkl"): old.unlink()
        p.write_bytes(pickle.dumps(out)); return out
    return g


heart, trunk, shell, bore = _kept(heart), _kept(trunk), _kept(shell), _kept(bore)


@lru_cache
def _tops():
    v, i = next((np.asarray(v), np.asarray(i).reshape(-1, 3)) for _, v, n, c, uv, i in heart()["vessels"].surfaces()); return v[i]


def stand(x, z, near=33.0):
    """How high the top of a vessel is here, for things that stand on it."""
    a, b, c = _tops().transpose(1, 0, 2); e, f = b - a, c - a; det = e[:, 0] * f[:, 2] - e[:, 2] * f[:, 0]; px, pz = x - a[:, 0], z - a[:, 2]; ok = np.abs(det) > 1e-9; det = np.where(ok, det, 1.0)
    u = (px * f[:, 2] - pz * f[:, 0]) / det; w = (e[:, 0] * pz - e[:, 2] * px) / det; k = ok & (u >= 0) & (w >= 0) & (u + w <= 1); y = (a[:, 1] + u * e[:, 1] + w * f[:, 1])[k]
    return float(y[np.argmin(np.abs(y - near))]) if len(y) else near
