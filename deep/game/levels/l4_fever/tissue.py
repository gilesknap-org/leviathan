"""Living rock for the Fever: the same carving calls as every level, but walls shaped like tissue instead of stone.

Masks per vertex: wet as usual; flesh 1 is living wall, 0 is wall cut and burnt by the drill; mineral is infection.
`duct` is a tunnel with rings round it, `vault` a chamber with ribs that meet at the crown.
"""
import math

import numpy as np
from numba import njit, prange

import field
import solids
from cavekit import Level
from field import CARVE, FILL, K, BOX, MIN, OP, P, FLESH, SEGMENT, WET, _shape, _step


@njit(cache=True, parallel=True)
def shape(grid, prop, ox, oy, oz, h, rings, vaults, seed):
    """Adds folds, rings, ribs, air cells and tumours to a smooth field."""
    nx, ny, nz = grid.shape
    for i in prange(nx):
        x = ox + i * h
        for j in range(ny):
            y = oy + j * h
            for k in range(nz):
                d = grid[i, j, k]
                if abs(d) > 2.6:
                    continue
                z = oz + k * h
                live, sick, flat = prop[1, i, j, k], prop[2, i, j, k], prop[3, i, j, k]
                wall = 1.0 - 0.94 * flat
                big = field.noise(x * 0.075, y * 0.085, z * 0.075, seed)
                mid = field.noise(x * 0.23, y * 0.21, z * 0.23, seed + 1)
                # Soft folds that wander, deeper in some places than others
                w = big * 3.0 + mid * 0.9
                f = math.sin(y * 1.05 + x * 0.42 + z * 0.33 + w)
                fold = f * f * f * f * (0.16 + 0.20 * max(big + 0.2, 0.0))
                f1, f2 = field.cells(x * 0.52, y * 0.52, z * 0.52, seed + 9)
                pillow = (0.5 - min(f1, 1.0)) * 0.34
                s = big * 0.75 + mid * 0.16 + fold + pillow
                near = 0.0
                for n in range(rings.shape[0]):
                    q = rings[n]
                    bx, by, bz = q[3] - q[0], q[4] - q[1], q[5] - q[2]
                    px, py, pz = x - q[0], y - q[1], z - q[2]
                    l = bx * bx + by * by + bz * bz
                    t = (px * bx + py * by + pz * bz) / max(l, 1e-6)
                    if t < 0.0 or t >= 1.0:
                        continue
                    gx, gy, gz = px - t * bx, py - t * by, pz - t * bz
                    r = math.sqrt(gx * gx + gy * gy + gz * gz)
                    if r > q[7] + 3.0:
                        continue
                    a = (q[6] + t * math.sqrt(l)) / q[8] + mid * 0.22
                    c = 0.5 + 0.5 * math.cos(2 * math.pi * a)
                    if l > 36.0:                 # one long piece: let its rings fade at both ends
                        c *= _step(0.0, 1.5, min(t, 1.0 - t) * math.sqrt(l))
                    v = c * c * c * q[9] * _step(q[7] + 3.0, q[7] + 1.4, r)
                    v *= 0.12 + 0.88 * _step(-1.05, -0.35, gy)          # no steps underfoot, least of all on a slope
                    near = max(near, v)
                rib = 0.0
                for n in range(vaults.shape[0]):
                    q = vaults[n]
                    px, py, pz = (x - q[0]) / q[3], (y - q[1]) / q[4], (z - q[2]) / q[5]
                    r = math.sqrt(px * px + py * py + pz * pz)
                    if r > 1.25 or r < 0.6 or py < -0.55:
                        continue
                    a = math.atan2(pz, px) * q[6] / (2 * math.pi) + q[8] + big * 0.25
                    c = 0.5 + 0.5 * math.cos(2 * math.pi * a)
                    c = c * c; c = c * c; c = c * c
                    rib = max(rib, c * q[7] * _step(1.17, 1.03, r))          # and no further, or they would stop up the passages outside
                s = s * (1.0 - 0.55 * min(near / 0.5, 1.0)) + near + rib
                if sick > 0.02:
                    g1, g2 = field.cells(x * 0.40, y * 0.46, z * 0.40, seed + 30)
                    e1, e2 = field.cells(x * 1.15, y * 1.15, z * 1.15, seed + 31)
                    lump = max(0.0, 0.72 - g1) * 1.55 + max(0.0, 0.6 - e1) * 0.42 - 0.22 + big * 0.5
                    s += (lump - s * 0.6) * sick
                if live < 0.98:
                    # Cut by the drill: shallow turned grooves and torn places
                    c1, face = field.facets(x * 0.5, y * 0.7, z * 0.5, seed + 40)
                    cut = 0.10 * math.sin((x * 0.25 + y * 0.35 + z) * 7.0) + face * 0.40 * max(0.0, mid + 0.25) - 0.25 * math.exp(-c1 * 9.0) * max(0.0, big + 0.3)
                    s = cut + near + (s - cut - near) * live
                grid[i, j, k] = d + s * wall


@njit(cache=True, parallel=True)
def carve(ox, oy, oz, h, nx, ny, nz, prims, H, hx, hz, hs):
    """field.evaluate without the rock noise, and with the pieces of one passage or shelf joined before they blend:
    blending each piece with the next would sink every floor by half a metre."""
    out = np.empty((nx, ny, nz), np.float32)
    prop = np.zeros((4, nx, ny, nz), np.float32)
    joined = np.zeros(prims.shape[0], np.bool_)
    for n in range(1, prims.shape[0]):
        a, b = prims[n - 1], prims[n]
        if a[OP] != b[OP] or a[0] != b[0]:
            continue
        joined[n] = b[OP] == FILL or (b[0] == SEGMENT and abs(a[P + 3] - b[P]) + abs(a[P + 4] - b[P + 1]) + abs(a[P + 5] - b[P + 2]) < 0.01)
    for i in prange(nx):
        x = ox + i * h
        for j in range(ny):
            y = oy + j * h
            for k in range(nz):
                z = oz + k * h
                d = 1e3; wet = 0.0; fl = 0.0; mi = 0.0; flat = 0.0
                v = 1e3; f = 0.0; at = 0
                for n in range(prims.shape[0]):
                    q = prims[n]
                    if q[OP] == FILL and q[0] == BOX:
                        # A shelf may slope along its length, and its top is for feet
                        y1 = y - q[P + 10] * (q[P + 7] * (x - q[P]) - q[P + 8] * (z - q[P + 2]))
                        v1, f1 = _shape(q, x, y1, z, H, hx, hz, hs)
                        top = q[P + 1] + q[P + 4]
                        f1 = _step(top - 1.0, top - 0.3, y1)
                    else:
                        v1, f1 = _shape(q, x, y, z, H, hx, hz, hs)
                    if not joined[n] or v1 < v:
                        v, f, at = v1, f1, n
                    if n + 1 < prims.shape[0] and joined[n + 1]:
                        continue
                    q = prims[at]
                    b = q[K]
                    if q[OP] == CARVE:
                        b = max(0.05, b * (1.0 - f * flat))      # two floors at one height stay at that height
                        if v - d > b:
                            continue
                        t = min(1.0, max(0.0, 0.5 + 0.5 * (d - v) / b))
                        d = d + (v - d) * t - b * t * (1 - t)
                    else:
                        if d + v > b:
                            continue
                        t = min(1.0, max(0.0, 0.5 + 0.5 * (-v - d) / b))
                        d = d + (-v - d) * t + b * t * (1 - t)
                    wet += (q[WET] - wet) * t
                    fl += (q[FLESH] - fl) * t
                    mi += (q[MIN] - mi) * t
                    flat += (f - flat) * t
                out[i, j, k] = d
                prop[0, i, j, k] = wet
                prop[1, i, j, k] = fl
                prop[2, i, j, k] = mi
                prop[3, i, j, k] = flat
    return out, prop


class Fever(Level):
    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.rings, self.vaults = [], []

    def _prim(self, kind, op, params, lo, hi, **look):
        super()._prim(kind, op, params, lo, hi, **{"flesh": 1.0, "wet": 0.45, "blend": 1.6, **look})

    def duct(self, points, radius=2.2, ring=0.28, every=1.9, floor=1.2, stretch=1.12, **look):
        """A tunnel with rings of cartilage. Points on the floor, as for tunnel()."""
        p = np.array([(*q, radius) if len(q) == 3 else q for q in points], float)
        fine = solids.smooth_path(p, 0.6)
        run = np.hypot(np.diff(fine[:, 0]), np.diff(fine[:, 2]))
        if floor and floor < 2 and np.max(np.abs(np.diff(fine[:, 1])) / np.maximum(run, 0.01)) > 0.22:
            # Each piece of a tunnel is level for a stride before it starts, which makes stairs of a slope: many short ones make a ramp
            n = len(fine) - 1
            for i in range(n):
                self.tunnel(fine[i:i + 2], radius=radius, floor=floor, stretch=stretch, smooth=False, **(look if i in (0, n - 1) else {**look, "blend": 0.12}))
        else:
            self.tunnel(points, radius=radius, floor=floor, stretch=stretch, **look)
        p = solids.smooth_path(p, 2.0) if len(p) > 1 else p
        s = 0.0
        for a, b in zip(p, p[1:]):
            lift = np.array([0, floor or 0.0, 0])
            aa, bb = a[:3] + lift, b[:3] + lift
            self.rings.append([*aa, *bb, s, max(a[3], b[3]), every, ring])
            s += np.linalg.norm(bb - aa)

    def vault(self, pos, size, ribs=12, rib=0.7, turn=0.0, **look):
        self.chamber(pos, size, **look)
        if ribs:
            self.vaults.append([*pos, *size, ribs, rib, turn])

    def arc(self, centre, radius, a0, a1, y0, y1=None, width=4.0, thick=2.0, **look):
        """A shelf that follows a circle. Angles in compass degrees: 0 north, 90 east. y0 to y1: the height of its top."""
        y1 = y0 if y1 is None else y1
        n = max(1, int(abs(math.radians(a1 - a0)) * radius / 2.2))
        for i in range(n):
            p, q = (ring_at(centre, radius, a0 + (a1 - a0) * (i + t) / n, y0 + (y1 - y0) * (i + t) / n) for t in (0, 1))
            self.shelf(p, q, width, thick, **look)

    def shelf(self, a, b, width=3.0, thick=1.6, **look):
        a, b = np.array(a, float), np.array(b, float)
        c = (a + b) / 2
        run, rise = math.hypot(b[0] - a[0], b[2] - a[2]), b[1] - a[1]
        self.hall((c[0], c[1] - thick / 2, c[2]), (run / 2 + 0.35, thick / 2, width / 2), yaw=math.degrees(math.atan2(a[2] - b[2], b[0] - a[0])),
            round=min(0.7, thick * 0.4), op=FILL, **{"blend": 0.7, **look})
        slope = rise / max(run, 0.01)
        self.prims[-1][P + 10] = slope
        tall = np.array([0, abs(slope) * (run / 2 + width + 1), 0])
        self.boxes[-1] = (np.asarray(self.boxes[-1][0]) - tall, np.asarray(self.boxes[-1][1]) + tall)

    def sample(self, lo, shape_, step, detail=True):
        hi = np.asarray(lo) + np.asarray(shape_) * step
        prims, hards = self._tables(lo, hi)
        if not len(prims) and not len(hards):
            return np.full(shape_, 9.0, np.float32), np.zeros((4, *shape_), np.float32)
        lo = [float(v) for v in lo]
        grid, prop = carve(*lo, step, *shape_, prims, self.heights, *self.height_info)
        if detail:
            box = lambda rows, pad: np.array([r for r in rows if np.all(np.array(r[:3]) - pad(r) <= hi) and np.all(np.array(r[:3]) + pad(r) >= np.array(lo))], np.float64).reshape(-1, 10)
            rings = box(self.rings, lambda r: r[7] + 6.0)
            vaults = box([[*v, 0.0] for v in self.vaults], lambda v: max(v[3:6]) * 1.3)
            shape(grid, prop, *lo, step, rings, vaults, self.seed)
        if len(hards):
            axes = [lo[a] + np.arange(shape_[a]) * step for a in range(3)]
            for q in hards:
                e = [np.maximum(q[a] - axes[a], axes[a] - q[a + 3]) for a in range(3)]
                a = np.maximum(np.maximum(e[0][:, None, None], e[1][None, :, None]), e[2][None, None, :]).astype(np.float32)
                grid = np.minimum(grid, a) if q[6] == CARVE else np.maximum(grid, -a)
        return grid, prop


def ring_at(centre, radius, a, y):
    """Point on a circle by compass angle: 0 north (-Z), 90 east (+X)."""
    r = math.radians(a)
    return (centre[0] + radius * math.sin(r), y, centre[-1] - radius * math.cos(r))
