"""Vectorised 3D noise for sculpting. Points are (N, 3) arrays."""
import numpy as np

_rng = np.random.default_rng(7)
_PERM = np.concatenate([_rng.permutation(256)] * 3).astype(np.int32)
_G = _rng.normal(size=(256, 3)).astype(np.float32)
_G /= np.linalg.norm(_G, axis=1, keepdims=True)
_R = _rng.random((256, 3)).astype(np.float32)


def _hash(i, j, k):
    return _PERM[_PERM[_PERM[i & 255] + (j & 255)] + (k & 255)]


def noise(p, scale=1.0, seed=0):
    """Gradient noise, about -1..1. `scale` is the feature size in metres."""
    p = np.asarray(p, np.float32) / np.float32(scale) + np.float32(seed * 17.31 + 100.0)
    c = np.floor(p)
    f = p - c
    c = c.astype(np.int32)
    u = f * f * f * (f * (f * 6 - 15) + 10)
    out = 0
    for dx in (0, 1):
        wx = u[:, 0] if dx else 1 - u[:, 0]
        for dy in (0, 1):
            wy = u[:, 1] if dy else 1 - u[:, 1]
            for dz in (0, 1):
                wz = u[:, 2] if dz else 1 - u[:, 2]
                g = _G[_hash(c[:, 0] + dx, c[:, 1] + dy, c[:, 2] + dz)]
                d = (g[:, 0] * (f[:, 0] - dx) + g[:, 1] * (f[:, 1] - dy) + g[:, 2] * (f[:, 2] - dz))
                out = out + d * (wx * wy * wz)
    return out * 1.6


def fbm(p, scale=1.0, octaves=4, gain=0.5, seed=0):
    out, amp, tot = 0, 1.0, 0
    for o in range(octaves):
        out = out + amp * noise(p, scale / 2 ** o, seed + o)
        tot += amp
        amp *= gain
    return out / tot


def ridged(p, scale=1.0, octaves=3, gain=0.5, seed=0):
    """Sharp creases: 1 on the crease lines, 0 away from them."""
    out, amp, tot = 0, 1.0, 0
    for o in range(octaves):
        out = out + amp * (1 - np.minimum(1, np.abs(noise(p, scale / 2 ** o, seed + o)) * 2.2))
        tot += amp
        amp *= gain
    return out / tot


def cells(p, scale=1.0, seed=0):
    """Worley noise. Returns (nearest, second nearest) distances in cell units."""
    p = np.asarray(p, np.float32) / np.float32(scale) + np.float32(seed * 9.7 + 50.0)
    c = np.floor(p)
    f = p - c
    c = c.astype(np.int32)
    a = np.full(len(p), 9.0, np.float32)
    b = a.copy()
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                o = _R[_hash(c[:, 0] + dx, c[:, 1] + dy, c[:, 2] + dz)] + np.array([dx, dy, dz], np.float32)
                d = ((o - f) ** 2).sum(1)
                b = np.minimum(b, np.maximum(a, d))
                a = np.minimum(a, d)
    return np.sqrt(a), np.sqrt(b)


def smooth(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0, 1)
    return t * t * (3 - 2 * t)
