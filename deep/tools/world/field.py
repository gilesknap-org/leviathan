"""The signed distance field behind every cave: compiled kernels, evaluated block by block.

Sign convention: negative is air, positive is solid. Volumes are carved in authoring order with
smooth minimum and maximum, then noise shapes the rock, then hard station boxes are cut clean.
"""
import math

import numpy as np
from numba import njit, prange

# Primitive table columns
KIND, OP, K, ROUGH, WET, FLESH, MIN = 0, 1, 2, 3, 4, 5, 6
P = 7  # first shape parameter
WIDTH = P + 14
ELLIPSOID, BOX, SEGMENT, CYLINDER, TERRAIN = 0, 1, 2, 3, 4
CARVE, FILL = 0, 1
NONE = -1e9


@njit(cache=True, inline="always")
def _hash(i, j, k, seed):
    h = (i * 374761393 + j * 668265263 + k * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 15)) * 2246822519) & 0xFFFFFFFF
    return (h ^ (h >> 16)) & 0xFFFFFFFF


@njit(cache=True, inline="always")
def _rnd(i, j, k, seed):
    return _hash(i, j, k, seed) / 4294967295.0


@njit(cache=True, inline="always")
def _grad(i, j, k, seed, x, y, z):
    h = _hash(i, j, k, seed) & 15
    u = x if h < 8 else y
    v = y if h < 4 else (x if h == 12 or h == 14 else z)
    return (u if (h & 1) == 0 else -u) + (v if (h & 2) == 0 else -v)


@njit(cache=True)
def noise(x, y, z, seed):
    """Gradient noise, about -1 to 1."""
    i, j, k = math.floor(x), math.floor(y), math.floor(z)
    x -= i; y -= j; z -= k
    i = int(i); j = int(j); k = int(k)
    u = x * x * x * (x * (x * 6 - 15) + 10)
    v = y * y * y * (y * (y * 6 - 15) + 10)
    w = z * z * z * (z * (z * 6 - 15) + 10)
    a = _grad(i, j, k, seed, x, y, z)
    b = _grad(i + 1, j, k, seed, x - 1, y, z)
    c = _grad(i, j + 1, k, seed, x, y - 1, z)
    d = _grad(i + 1, j + 1, k, seed, x - 1, y - 1, z)
    e = _grad(i, j, k + 1, seed, x, y, z - 1)
    f = _grad(i + 1, j, k + 1, seed, x - 1, y, z - 1)
    g = _grad(i, j + 1, k + 1, seed, x, y - 1, z - 1)
    h = _grad(i + 1, j + 1, k + 1, seed, x - 1, y - 1, z - 1)
    a += u * (b - a); c += u * (d - c); e += u * (f - e); g += u * (h - g)
    a += v * (c - a); e += v * (g - e)
    return a + w * (e - a)


@njit(cache=True)
def cells(x, y, z, seed):
    """Distance to the nearest and second nearest cell points."""
    i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(z))
    f1 = 9.0; f2 = 9.0
    for di in range(-1, 2):
        for dj in range(-1, 2):
            for dk in range(-1, 2):
                a, b, c = i + di, j + dj, k + dk
                dx = a + _rnd(a, b, c, seed) - x
                dy = b + _rnd(a, b, c, seed + 1) - y
                dz = c + _rnd(a, b, c, seed + 2) - z
                d = dx * dx + dy * dy + dz * dz
                if d < f1:
                    f2 = f1; f1 = d
                elif d < f2:
                    f2 = d
    return math.sqrt(f1), math.sqrt(f2)


@njit(cache=True)
def facets(x, y, z, seed):
    """Broken blocks: distance to the nearest joint, and how far this block's own tilted face stands out (about -0.5 to 0.5)."""
    i, j, k = int(math.floor(x)), int(math.floor(y)), int(math.floor(z))
    f1 = 9.0; f2 = 9.0; face = 0.0
    for di in range(-1, 2):
        for dj in range(-1, 2):
            for dk in range(-1, 2):
                a, b, c = i + di, j + dj, k + dk
                dx = a + _rnd(a, b, c, seed) - x
                dy = b + _rnd(a, b, c, seed + 1) - y
                dz = c + _rnd(a, b, c, seed + 2) - z
                d = dx * dx + dy * dy + dz * dz
                if d < f1:
                    f2 = f1; f1 = d
                    face = (_rnd(a, b, c, seed + 3) - 0.5) * 0.9 + (_rnd(a, b, c, seed + 4) - 0.5) * dx * 1.3 + (_rnd(a, b, c, seed + 5) - 0.5) * dy * 1.3 + (_rnd(a, b, c, seed + 6) - 0.5) * dz * 1.3
                elif d < f2:
                    f2 = d
    return math.sqrt(f2) - math.sqrt(f1), face


@njit(cache=True, inline="always")
def _step(a, b, x):
    t = min(1.0, max(0.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


@njit(cache=True, inline="always")
def _smax(a, b, k):
    h = max(k - abs(a - b), 0.0) / k
    return max(a, b) + h * h * k * 0.25


@njit(cache=True)
def _shape(q, x, y, z, H, hx, hz, hs):
    """Distance to one primitive and how much its floor plane rules the result (0 to 1)."""
    kind = int(q[KIND])
    floor = NONE
    if kind == ELLIPSOID:
        c, s = q[P + 7], q[P + 8]
        dx, dy, dz = x - q[P], y - q[P + 1], z - q[P + 2]
        dx, dz = c * dx - s * dz, s * dx + c * dz
        rx, ry, rz = q[P + 3], q[P + 4], q[P + 5]
        a = math.sqrt((dx / rx) ** 2 + (dy / ry) ** 2 + (dz / rz) ** 2)
        b = math.sqrt((dx / (rx * rx)) ** 2 + (dy / (ry * ry)) ** 2 + (dz / (rz * rz)) ** 2)
        d = a * (a - 1.0) / max(b, 1e-5) if a > 1e-4 else -min(rx, ry, rz)
        floor = q[P + 6]
    elif kind == BOX:
        c, s = q[P + 7], q[P + 8]
        dx, dy, dz = x - q[P], y - q[P + 1], z - q[P + 2]
        dx, dz = c * dx - s * dz, s * dx + c * dz
        r = q[P + 9]
        ax, ay, az = abs(dx) - q[P + 3] + r, abs(dy) - q[P + 4] + r, abs(dz) - q[P + 5] + r
        d = math.sqrt(max(ax, 0.0) ** 2 + max(ay, 0.0) ** 2 + max(az, 0.0) ** 2) + min(max(ax, max(ay, az)), 0.0) - r
        floor = q[P + 6]
    elif kind == SEGMENT:
        # a xyz, b xyz, radius a and b, vertical stretch, floor drop below the centre line
        bx, by, bz = q[P + 3] - q[P], q[P + 4] - q[P + 1], q[P + 5] - q[P + 2]
        px, py, pz = x - q[P], y - q[P + 1], z - q[P + 2]
        steep = q[P + 10]
        if steep > 0.5:
            t = (px * bx + py * by + pz * bz) / max(bx * bx + by * by + bz * bz, 1e-6)
        else:
            t = (px * bx + pz * bz) / max(bx * bx + bz * bz, 1e-6)
        t = min(1.0, max(0.0, t))
        r = q[P + 6] + t * (q[P + 7] - q[P + 6])
        dy = (py - t * by) / q[P + 8]
        dx, dz = px - t * bx, pz - t * bz
        d = math.sqrt(dx * dx + dy * dy + dz * dz) - r
        if q[P + 9] > NONE * 0.5:
            floor = q[P + 1] + t * by - q[P + 9]
    elif kind == CYLINDER:
        dx, dz = x - q[P], z - q[P + 2]
        t = min(1.0, max(0.0, (y - q[P + 4]) / max(q[P + 5] - q[P + 4], 1e-3)))
        r = q[P + 3] + t * (q[P + 9] - q[P + 3])
        a = math.sqrt(dx * dx + dz * dz) - r
        b = max(q[P + 4] - y, y - q[P + 5])
        d = _smax(a, b, 1.0)
        floor = q[P + 6]
    else:
        fx, fz = (x - hx) / hs, (z - hz) / hs
        fx = min(max(fx, 0.0), H.shape[0] - 1.001); fz = min(max(fz, 0.0), H.shape[1] - 1.001)
        i, k = int(fx), int(fz)
        fx -= i; fz -= k
        h = (H[i, k] * (1 - fx) + H[i + 1, k] * fx) * (1 - fz) + (H[i, k + 1] * (1 - fx) + H[i + 1, k + 1] * fx) * fz
        gx = (H[i + 1, k] - H[i, k]) / hs; gz = (H[i, k + 1] - H[i, k]) / hs
        return (h - y) / math.sqrt(1 + gx * gx + gz * gz), _step(1.3, 0.5, math.sqrt(gx * gx + gz * gz))
    if floor > NONE * 0.5:
        f = floor - y
        flat = _step(-1.2, 0.0, f - d)
        return _smax(d, f, 0.7), flat
    return d, 0.0


@njit(cache=True)
def rock_noise(x, y, z, seed, flesh):
    """Displacement in metres, positive pushes rock into the air."""
    # Beds of rock with their own depth, tilted and warped so they never read as rings
    warp = noise(x * 0.06, y * 0.05, z * 0.06, seed) * 2.2
    s = (y + warp + 0.13 * x + 0.05 * z) / 1.35
    i = math.floor(s); f = s - i; i = int(i)
    a, b = _rnd(i, 7, 3, seed), _rnd(i + 1, 7, 3, seed)
    beds = (a + (b - a) * _step(0.80, 0.97, f) - 0.5) * (0.55 + 0.45 * noise(x * 0.11, y * 0.03, z * 0.11, seed + 5))
    s2 = (y + warp * 1.1 + 0.13 * x) / 0.42
    i2 = math.floor(s2); f2 = s2 - i2; i2 = int(i2)
    a, b = _rnd(i2, 9, 3, seed), _rnd(i2 + 1, 9, 3, seed)
    fine = (a + (b - a) * _step(0.6, 0.95, f2) - 0.5)
    big = noise(x * 0.09, y * 0.12, z * 0.09, seed + 11)
    mid = noise(x * 0.31, y * 0.36, z * 0.31, seed + 12)
    small = noise(x * 0.9, y * 1.1, z * 0.9, seed + 13)
    joint, face = facets(x * 0.40 + mid * 0.25, y * 0.62, z * 0.40 + mid * 0.25, seed + 20)
    crack = math.exp(-joint * 11.0)
    stone = big * 0.95 + beds * 1.25 + fine * 0.24 + mid * 0.22 + small * 0.08 + face * 0.75 - crack * 0.36
    if flesh <= 0.01:
        return stone
    # Folded, rounded, tendon-like
    w = noise(x * 0.16, y * 0.16, z * 0.16, seed + 31) * 2.4
    fold = 1.0 - abs(math.sin((y * 0.9 + x * 0.35 + z * 0.25 + w * 1.7)))
    lobes, _ = cells(x * 0.55, y * 0.55, z * 0.55, seed + 40)
    soft = big * 0.8 + fold * fold * 0.42 - 0.2 + (0.45 - lobes) * 0.55
    return stone + (soft - stone) * flesh


@njit(cache=True)
def seam(x, y, z, seed):
    """0 to 1 around the sheets where amber or mineral shows. The shader draws the veins; this says how near the heart is."""
    n = noise(x * 0.12, y * 0.17, z * 0.12, seed + 50) + 0.30 * noise(x * 0.45, y * 0.45, z * 0.45, seed + 51)
    patch = _step(-0.12, 0.30, noise(x * 0.045, y * 0.06, z * 0.045, seed + 52))
    return _step(0.17, 0.0, abs(n)) * patch


@njit(cache=True, parallel=True)
def evaluate(ox, oy, oz, h, nx, ny, nz, prims, hards, H, hx, hz, hs, seed, detail):
    """Distance, plus (wet, flesh, mineral, floor) properties, on a grid. hards: min xyz, max xyz, op."""
    out = np.empty((nx, ny, nz), np.float32)
    prop = np.zeros((4, nx, ny, nz), np.float32)
    for i in prange(nx):
        x = ox + i * h
        for j in range(ny):
            y = oy + j * h
            for k in range(nz):
                z = oz + k * h
                d = 1e3; rough = 1.0; wet = 0.0; fl = 0.0; mi = 0.0; flat = 0.0
                for n in range(prims.shape[0]):
                    q = prims[n]
                    v, f = _shape(q, x, y, z, H, hx, hz, hs)
                    b = q[K]
                    if q[OP] == CARVE:
                        if v - d > b:
                            continue
                        t = min(1.0, max(0.0, 0.5 + 0.5 * (d - v) / b))
                        d = d + (v - d) * t - b * t * (1 - t)
                    else:
                        v = -v
                        if d - v > b:
                            continue
                        t = min(1.0, max(0.0, 0.5 + 0.5 * (v - d) / b))
                        d = d + (v - d) * t + b * t * (1 - t)
                    rough += (q[ROUGH] - rough) * t
                    wet += (q[WET] - wet) * t
                    fl += (q[FLESH] - fl) * t
                    mi += (q[MIN] - mi) * t
                    flat += (f - flat) * t
                if detail and abs(d) < 3.2 and rough > 0.0:
                    near = 1.0
                    for n in range(hards.shape[0]):
                        q = hards[n]
                        a = max(q[0] - x, x - q[3], q[1] - y, y - q[4], q[2] - z, z - q[5])
                        if a < 1.6:
                            near = min(near, _step(0.0, 1.6, a) * 0.85 + 0.15)
                    s = rock_noise(x, y, z, seed, fl)
                    m = seam(x, y, z, seed) * mi if mi > 0 else 0.0
                    mi = m
                    d += (s * (1.0 - 0.88 * flat) + 0.05 * flat * noise(x * 1.7, 0.0, z * 1.7, seed + 60) + 0.30 * m * m * (1.0 - flat)) * rough * near
                for n in range(hards.shape[0]):
                    q = hards[n]
                    a = max(q[0] - x, x - q[3], q[1] - y, y - q[4], q[2] - z, z - q[5])
                    if q[6] == CARVE:
                        d = min(d, a)
                    else:
                        d = max(d, -a)
                out[i, j, k] = d
                prop[0, i, j, k] = wet
                prop[1, i, j, k] = fl
                prop[2, i, j, k] = mi
                prop[3, i, j, k] = flat
    return out, prop


@njit(cache=True, parallel=True)
def paint(v, n, seed, wet, flesh, mineral, flat):
    """Per-vertex wetness, organic, mineral masks with natural break-up."""
    out = np.empty((v.shape[0], 3), np.float32)
    for i in prange(v.shape[0]):
        x, y, z = v[i, 0], v[i, 1], v[i, 2]
        drip = noise(x * 0.8, y * 0.09, z * 0.8, seed + 70) * 0.5 + 0.5
        pool = noise(x * 0.22, y * 0.22, z * 0.22, seed + 71) * 0.5 + 0.5
        w = wet[i] * (0.35 + 0.95 * (drip if n[i, 1] < 0.5 else pool)) + max(0.0, wet[i] - 0.8) * 2.0
        edge = noise(x * 0.35, y * 0.35, z * 0.35, seed + 72) * 0.35
        f = flesh[i]
        f = _step(0.0, 1.0, f + edge * 4.0 * f * (1 - f)) if f > 0 else 0.0
        out[i, 0] = min(1.0, max(0.0, w))
        out[i, 1] = f
        out[i, 2] = min(1.0, max(0.0, mineral[i]))
    return out
