"""Meshes the rock cannot make: thin living sheets, ribs, bronchi, curtains. All return or fill a solids.Mesh.

Vertex colour for the membrane shader: R rib (thick, dark), G how freely it moves, B a random tone, A lit from within.
UV is in metres along the sheet, v upwards.
"""
import math

import numpy as np

import field
import solids

MAT = "../../levels/l4_fever/materials/"
VEIL, LAMP, RIB, SICK, VESSEL = (MAT + n for n in ("veil", "lamp", "rib", "sick", "vessel"))


def sheet(m, material, p, rib=0.0, free=0.0, tone=0.5, lit=1.0, uv=None, keep=None, both=True, outward=None):
    """A grid of points (n, k, 3) as a smooth surface. keep: (n-1, k-1) mask of quads. both: a second face for the back."""
    n, k = p.shape[:2]
    v = p.reshape(-1, 3)
    i = np.arange((n - 1) * k).reshape(n - 1, k)[:, :-1]
    quads = np.stack([i, i + 1, i + k + 1, i + k], -1)
    if keep is not None:
        quads = quads[keep]
    quads = quads.reshape(-1, 4)
    idx = np.concatenate([quads[:, [0, 1, 2]], quads[:, [0, 2, 3]]])
    nrm = solids.normals(v, idx)
    if outward is not None and ((v - np.asarray(outward)) * nrm).sum() < 0:
        idx, nrm = idx[:, ::-1], -nrm
    full = lambda a: np.broadcast_to(np.asarray(a, float), (n, k)).ravel()
    m.add(material, v, nrm, idx, full(rib), full(free), full(tone), full(lit), uv)
    if both:
        m.add(material, v - nrm * 0.015, -nrm, idx[:, ::-1], full(rib), full(free), full(tone), full(lit), uv)
    return m


def tube(m, material, path, r, seg=8, rib=0.4, free=0.0, tone=0.5, lit=0.6, cap=False):
    return m.tube(material, path, r, seg, cap=cap, wear=rib, grime=free, wet=tone)


NECK = 1.05


# How wide a lobe is at each height: a bud that swells low and draws in to a stem
def _profile(t, belly=0.42, foot=0.55):
    s = np.clip(t, 0, 1)
    return (foot + (1 - foot) * np.sin(np.clip(s / belly, 0, 1) * math.pi / 2)) * np.where(s < belly, 1.0, np.cos(np.clip((s - belly) / (1 - belly), 0, 1) * math.pi / 2) ** NECK)


def lobe(pos, radius, height, lean=(0.0, 0.0), seed=1, doors=(), material=VEIL, stem=0.13, foot=0.80, belly=0.24, free=1.0, lumps=1.0, boughs=5, cell=1.5, segs=None, lit=1.0, heart=0.30):
    """A lung lobe standing on the floor: air cells like a cluster of bubbles, and airways that branch down over it from the
    stem. doors: (compass angle, width, height) cut arches one can walk through. lit: how strong its light is; heart: how high
    up it burns, from which it dies away to dark."""
    m, ribs_m = solids.Mesh(), solids.Mesh(); g = np.random.default_rng(seed)
    seg = segs or int(min(110, max(30, radius * 22))); rows = int(min(64, max(14, height * 3.4)))
    t = np.linspace(0, 1, rows); a = np.linspace(0, 2 * math.pi, seg + 1); a[-1] = 0.0
    T, A = np.meshgrid(t, a, indexing="ij")
    c = np.array(pos, float)
    # Three broad swellings, so that no two sides are alike
    wide = [(g.uniform(0, 2 * math.pi), g.uniform(0.18, 0.75), g.uniform(0.10, 0.22)) for _ in range(4)]

    def surface(T, A):
        r = radius * (_profile(T, belly, foot) * (1 - stem) + stem)
        for q, h, k in wide:
            r = r * (1 + k * np.exp(-((((A - q + math.pi) % (2 * math.pi)) - math.pi) / 0.9) ** 2 - ((T - h) / 0.2) ** 2))
        x, z, y = np.sin(A) * r, -np.cos(A) * r, T * height
        d = np.empty(T.shape); e = np.empty(T.shape); s = cell * (0.55 + radius * 0.10)
        for i in np.ndindex(T.shape):
            f1, f2 = field.cells(x[i] / s + seed, y[i] / s, z[i] / s, seed + 5); d[i] = f1; e[i] = f2 - f1
        bump = (0.55 - np.minimum(d, 1.0)) * lumps * s * 0.62 * np.sin(np.clip(T * 1.05, 0.05, 1) * math.pi) ** 0.35
        r2 = r + bump + radius * 0.35 * np.exp(-T * height / 0.55)         # a skirt where it grows out of the floor
        bend = T ** 1.7
        return np.stack([c[0] + np.sin(A) * r2 + lean[0] * bend, c[1] + y, c[2] - np.cos(A) * r2 + lean[1] * bend], -1), np.clip(1 - e * 5.0, 0, 1), d
    P, seam, d = surface(T, A)
    keep = np.ones((rows - 1, seg), bool)
    am = (np.arange(seg) + 0.5) / seg * 2 * math.pi; ym = (t[1:] + t[:-1]) / 2 * height
    ym, am = np.meshgrid(ym, am, indexing="ij")
    for angle, w, tall in doors:
        off = (am - math.radians(angle) + math.pi) % (2 * math.pi) - math.pi
        across = off * radius * _profile(ym / height, belly, foot)
        keep &= ~((np.abs(across) < w / 2 * np.sqrt(np.clip(1 - (ym / tall) ** 2.6, 0, 1))) & (ym < tall))
        # A lip round the arch
        q = np.linspace(-math.pi / 2, math.pi / 2, 33); u, yy = np.sign(np.sin(q)) * np.abs(np.sin(q)) ** 0.8, tall * np.cos(q) ** (2 / 2.6 * 0.95)
        foot_ = np.abs(np.sin(q)) ** 6
        for grow, r, mat in ((0.0, 0.17, RIB), (0.34, 0.13, VESSEL), (0.62, 0.09, VESSEL)):
            ys = np.maximum(yy * (1 + grow / tall) - 0.25 * foot_, -0.3); wd = w / 2 + grow
            Pl, _, _ = surface((np.clip(ys, 0, None) / height)[None], (math.radians(angle) + u * wd / (radius * _profile(np.clip(ys, 0, None) / height, belly, foot)))[None])
            Pl = Pl[0]; Pl[:, 1] = c[1] + ys; Pl = np.stack([np.convolve(np.pad(Pl[:, k], 2, "edge"), np.ones(5) / 5, "valid") for k in range(3)], 1)
            ribs_m.tube(mat, solids.smooth_path(Pl, 0.15), np.interp(np.linspace(0, 1, 9), np.linspace(0, 1, 33), r * (1 + 1.3 * foot_)), 9, cap=False, wear=0.12, grime=0.2, wet=0.6)
    move = free * np.sin(np.clip(T, 0, 1) * math.pi) ** 0.7
    sheet(m, material, P, rib=0.9 * seam ** 1.5, free=move, tone=np.clip(1.1 - d, 0, 1), lit=lit * (0.10 + 0.90 * np.exp(-((T - heart) / 0.24) ** 2)) * (0.35 + 0.65 * np.clip(0.5 + 0.8 * np.cos(A - wide[0][0]), 0, 1)), uv=None, keep=keep, outward=c + (0, height * 0.4, 0))

    def branch(t0, a0, t1, da, r0, depth):
        n = max(5, int((t0 - t1) * height / 0.45)); q = np.linspace(0, 1, n)
        tt, aa = t0 + (t1 - t0) * q, a0 + da * q ** 1.3 + 0.10 * np.sin(q * 5 + a0 * 3) * (1 + depth * 0.5)
        ok = np.ones(n, bool)
        for angle, w, tall in doors:
            off = (aa - math.radians(angle) + math.pi) % (2 * math.pi) - math.pi
            ok &= ~((np.abs(off) * radius < w * 0.7) & (tt * height < tall * 1.1))
        n = int(np.argmin(ok)) if not ok.all() else n
        if n > 3:
            # A dark vessel over the light: round, riding clear of the cells, drawn out to nothing at the tip
            w = np.linspace(0, 1, n); near = [surface(tt[None, :n], aa[None, :n] + k)[0][0] for k in (-0.10, -0.05, 0.0, 0.05, 0.10)]
            ax = np.stack([c[0] + lean[0] * tt[:n] ** 1.7, near[2][:, 1], c[2] + lean[1] * tt[:n] ** 1.7], 1)
            R = np.max([np.linalg.norm((q - ax)[:, [0, 2]], axis=1) for q in near], 0); R = np.maximum(R, np.convolve(np.pad(R, 2, "edge"), np.ones(5) / 5, "valid"))
            r = r0 * (1 - w) ** 0.7 * (1 + 0.8 * np.exp(-w * 7)) + 0.012
            Pb = ax + np.stack([np.sin(aa[:n]), np.zeros(n), -np.cos(aa[:n])], 1) * (R - r * 0.15)[:, None]
            ribs_m.tube(VESSEL, solids.smooth_path(Pb, 0.2), r, 9, cap=False, wear=0.10, grime=0.5, wet=0.4)
            for j in range(1, n - 1, 3):                     # roots, by which it holds on to the skin where that draws back
                skin = near[2][j] - (Pb[j] - near[2][j]) * 0.05 - (Pb[j] - ax[j]) / np.linalg.norm(Pb[j] - ax[j]) * 0.12
                ribs_m.tube(VESSEL, [Pb[j], (Pb[j] + skin) / 2 - (0, 0.05, 0), skin], [r[j] * 0.8, r[j] * 0.5 + 0.01, r[j] * 0.7 + 0.02], 6, cap=False, wear=0.10, grime=0.5, wet=0.4)
        if depth < 2 and height > 5:
            for sgn in (-1, 1):
                k = g.uniform(0.45, 0.62) if sgn < 0 else 1.0
                branch(t0 + (t1 - t0) * min(k, 0.72), float(np.interp(min(k, 0.72), q, aa)), max(0.04, t1 - (t0 - t1) * g.uniform(0.7, 1.1)), sgn * g.uniform(0.28, 0.5), r0 * 0.6, depth + 1)
    if boughs:
        for i in range(boughs):
            branch(0.985, i / boughs * 2 * math.pi + g.uniform(-.2, .2), g.uniform(0.55, 0.68) if height > 5 else 0.1, g.uniform(-.25, .25), 0.26 * (radius / 4.5) ** 0.5, 0)
    return m, ribs_m, P[-1].mean(0)


def bronchus(path, r0, r1, seg=12, bump=0.05, seed=1):
    """An airway: rings all along it, narrowing from r0 to r1."""
    p = solids.smooth_path(path, 0.35)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    r = np.interp(s, [0, s[-1]], [r0, r1]) * (1 + 0.10 * np.clip(np.cos(s / 0.62 * 2 * math.pi), 0, 1) ** 2)
    m = solids.Mesh()
    m.tube(VESSEL, p, r, seg, cap=False, bump=bump, seed=seed, wear=0.3, grime=0.35, wet=0.5)
    return m


def bulb(m, at, r, material=LAMP, seg=10, rows=7, long=1.35, up=(0, 1, 0), tone=0.5):
    """A round lamp organ. at: its middle. up: the way its stalk leaves."""
    t = np.linspace(0, math.pi, rows + 1); a = np.linspace(0, 2 * math.pi, seg + 1)
    T, A = np.meshgrid(t, a, indexing="ij")
    swell = 1 + 0.07 * np.abs(np.sin(A * 2.5))
    P = np.stack([np.sin(T) * np.cos(A) * swell, -np.cos(T) * long + 0.25 * (T / math.pi) ** 4, np.sin(T) * np.sin(A) * swell], -1) * r
    P = P @ solids.look_basis(np.asarray(up, float)).T + np.asarray(at, float)
    uv = np.stack([A * r, T * r], -1).reshape(-1, 2)
    return sheet(m, material, P, rib=0.0, free=0.15, tone=tone, lit=1.0, uv=uv, both=False, outward=at)


def cluster(m, cords, W, top, n, spread, drop, size, seed=1, material=LAMP, stalk=VESSEL):
    """Lamp organs hanging on threads from about one point. Each thread goes up into the crown (W), or on to the rim of an airway: W is then
    (its mesh, radius, height above `top`). The threads go into the mesh `cords`: only a mesh of that name is asked whether both its ends are held."""
    g = np.random.default_rng(seed); top = np.asarray(top, float); out = []
    for i in range(n):
        a, q = i * 2.399 + g.uniform(-.3, .3), math.sqrt((i + 0.5) / n) * spread
        d = drop * g.uniform(0.45, 1.0); end = top + (math.cos(a) * q, -d, math.sin(a) * q)
        r = size * g.uniform(0.6, 1.15)
        root = top + (math.cos(a) * q * 0.55, 0.5, math.sin(a) * q * 0.55)
        if isinstance(W, tuple):
            root = nearest(W[0], top + (math.cos(a) * W[1], W[2], math.sin(a) * W[1]))
        elif hit := W.ray(root - (0, 1.6, 0), (0, 1, 0), 9):
            root = hit[0] + (0, 0.3, 0)
        t = np.linspace(0, 1, 7)[:, None]
        path = root + (end + (0, r * 1.5, 0) - root) * t + np.array([math.cos(a), 0, math.sin(a)]) * np.sin(t * math.pi) * q * 0.10
        cords.tube(stalk, path, [0.05, 0.03, 0.05], 5, cap=False, wear=0.5, grime=0.3, wet=0.4)
        bulb(m, end, r, material, tone=g.uniform(0, 1)); out.append(end)
    return out


def nearest(mesh, p, material=None):
    """The point of a mesh nearest to p, for something that has to touch it."""
    v = np.concatenate([q[0] for k, items in mesh.parts.items() for q in items if material in (None, k)]); return v[np.argmin(np.linalg.norm(v - np.asarray(p, float), axis=1))].astype(float)


def into(hit, deep=0.3):
    """Under the skin at a place Walls found: where a tendon ends."""
    return hit[0] - hit[1] * deep


def curtain(m, top, drop, material=VEIL, folds=5, depth=0.35, seed=1, ragged=0.35, lit=0.8, free=0.8):
    """A sheet hanging from a line of points, gathered in folds, with a scalloped lower edge that tapers at both ends."""
    p = solids.smooth_path(np.array(top, float), 0.3)
    n, k = len(p), max(6, int(drop / 0.4)); s, t = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, k), indexing="ij")
    f = np.gradient(p, axis=0); side = np.stack([-f[:, 2], np.zeros(n), f[:, 0]], 1); side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-6)
    q = np.linspace(0, 1, n)
    edge = np.array([1 - ragged * (0.6 + 0.8 * field.noise(x * 4.0 + seed * 3.1, seed, 0.0, seed)) for x in q]) * (0.80 + 0.20 * np.abs(np.sin(q * folds * math.pi))) * np.clip(np.sin(q * math.pi), 0.02, 1) ** 0.75
    wave = np.sin(s * folds * 2 * math.pi + seed + t * 0.8) * depth * (0.25 + 0.75 * t)
    P = p[:, None] - np.array([0, 1, 0]) * (drop * t * edge[:, None])[..., None] + side[:, None] * wave[..., None]
    sheet(m, material, P, rib=np.clip(1 - t * 6, 0, 1) * 0.8 + 0.5 * np.clip(t * 12 - 11, 0, 1), free=free * t, tone=0.5 + 0.3 * np.sin(s * 9), lit=lit * (1 - 0.35 * t))
    m.tube(RIB, p, 0.10, 6, cap=False, wear=0.6, grime=0.0, wet=0.4)
    return m


def strand(m, a, b, r=0.06, sag=0.4, material=VESSEL, seed=1, seg=6):
    """A tendon or vessel from wall to wall, thick where it takes hold."""
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.linspace(0, 1, 14)
    g = np.random.default_rng(seed); w = g.normal(size=3) * 0.12 * np.linalg.norm(b - a) * 0.3
    p = a + (b - a) * t[:, None] - np.array([0, 1, 0]) * (sag * np.sin(t * math.pi))[:, None] + w * np.sin(t * 2 * math.pi)[:, None]
    m.tube(material, p, r * (1 + 2.6 * np.abs(2 * t - 1) ** 5), seg, cap=False, wear=0.35, grime=0.2, wet=0.5)
    return p


class Walls:
    """Finds the carved surface, so that things can take hold of it."""
    BLOCK, STEP = 6.0, 0.25          # the field is sampled in blocks of 6 m and kept: a ray at a time is far too slow

    def __init__(self, L):
        self.L = L
        if not hasattr(L, "wall_blocks"):
            L.wall_blocks = {}
        self.blocks = L.wall_blocks

    def at(self, p):
        """The field (above 0 is solid) and the way out of the wall."""
        p = np.asarray(p, float); key = tuple(np.floor(p / self.BLOCK).astype(int)); n = int(self.BLOCK / self.STEP) + 2
        if key not in self.blocks:
            self.blocks[key] = self.L.sample(np.array(key) * self.BLOCK, (n, n, n), self.STEP)[0]
        q = (p - np.array(key) * self.BLOCK) / self.STEP; i = np.minimum(q.astype(int), n - 2); f = q - i
        c = self.blocks[key][i[0]:i[0] + 2, i[1]:i[1] + 2, i[2]:i[2] + 2].astype(float)
        x = c[0] * (1 - f[0]) + c[1] * f[0]; dx = c[1] - c[0]; y = x[0] * (1 - f[1]) + x[1] * f[1]
        lerp = lambda s: (s[0] * (1 - f[1]) + s[1] * f[1]) @ (1 - f[2], f[2])
        d = np.array([lerp(dx), (x[1] - x[0]) @ (1 - f[2], f[2]), y[1] - y[0]])
        return float(y @ (1 - f[2], f[2])), -d / max(np.linalg.norm(d), 1e-6)

    def ray(self, o, d, far=40.0):
        """First wall from o along d: (point, normal), or None."""
        o, d = np.asarray(o, float), np.asarray(d, float); d = d / np.linalg.norm(d)
        s = 0.0
        while s < far:
            v, n = self.at(o + d * s)
            if v > -0.04:
                return o + d * s, n
            s += max(0.08, min(-v * 0.7, 2.5))
        return None

    def hang(self, points, up=6.0):
        """Moves each point of a line up to the surface above it. Points with nothing above are left out."""
        p = solids.smooth_path(np.array(points, float), 1.2); out = []
        for q in p:
            hit = self.ray(q, (0, 1, 0), up)
            if hit:
                out.append(hit[0] + (0, 0.10, 0))
        return out if len(out) > 2 else None
