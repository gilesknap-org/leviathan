"""The painted dome and the sun's rail."""
import math

import numpy as np

from make import box, quad, rod
from palette import M
from solids import Mesh

RX, RZ, H, CZ, P = 64.0, 44.0, 33.0, 6.0, 2.6


def dome(theta, y):
    """Point of the sky at an angle (0 = east, 90 = south) and height."""
    rho = (1 - min(max(y / H, 0), 1) ** P) ** (1 / P)
    c, s = math.cos(theta), math.sin(theta)
    r = (abs(c / RX) ** P + abs(s / RZ) ** P) ** (-1 / P)
    return np.array([r * c * rho, y, CZ + r * s * rho])


def edge(x=None, z=None, y=0.0, side=1):
    """Where the sky meets height y, given x (returns z) or z (returns x)."""
    rho = (1 - min(max(y / H, 0), 1) ** P)
    if x is not None:
        return CZ + side * RZ * max(rho - abs(x / RX) ** P, 0) ** (1 / P)
    return side * RX * max(rho - abs((z - CZ) / RZ) ** P, 0) ** (1 / P)


# Openings in the sky: name -> corners. The way in, the cable car, the doors behind the scenery, hole nine.
HOLES = {"way in": ((60, -1, -3), (66, 5, 3)), "cable": ((0.6, 3.3, -41), (11.4, 9.2, -34)), "crescent door": ((-25.6, 3.3, -40), (-23.4, 5.9, -34)),
    "control": ((1.4, 9.9, -42), (8.2, 12.5, -30)), "gantry": ((13.0, 9.6, -40), (17.0, 13.0, -33)), "golf": ((40.6, 0.4, -36), (43.4, 3.0, -27))}


def build(L):
    m = Mesh(); nt = 220
    ys = H * np.sin(np.linspace(0, math.pi / 2, 44)); ys[0] = -2.4
    th = np.linspace(0, 2 * math.pi, nt + 1); v, idx = [], []
    for y in ys:
        for t in th:
            v.append(dome(t, y) if y > 0 else dome(t, 0) + (0, y, 0))
    v = np.array(v); w = nt + 1
    for j in range(len(ys) - 1):
        for i in range(nt):
            a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
            mid = (v[a] + v[b] + v[c] + v[d]) / 4
            if any(np.all(mid > np.array(lo)) and np.all(mid < np.array(hi)) for lo, hi in HOLES.values()):
                continue
            idx += [(a, b, c), (a, c, d)]
    idx = np.array(idx); n = -(v - (0, 6, CZ)) / np.array([RX, H, RZ]) ** 1.5; n /= np.linalg.norm(n, axis=1, keepdims=True)
    f = np.cross(v[idx[:, 1]] - v[idx[:, 0]], v[idx[:, 2]] - v[idx[:, 0]])
    flip = (f * n[idx[:, 0]]).sum(1) < 0; idx[flip] = idx[flip][:, ::-1]
    m.add(M("dome"), v, n, idx)
    L.mesh(m, solid=False, name="air__sky")
    rails(L)


def sun_path(u):
    """The sun's rail: 0 at the turnstile end, 1 behind the wheel. Hangs just inside the sky."""
    a = math.radians(10 + 157 * u); c, s = math.cos(a), math.sin(a)
    k = 0.94 * (abs(c) ** P + abs(s) ** P) ** (-1 / P)
    return np.array([c * k * RX, s * k * H, CZ])


def rails(L):
    m = Mesh(); pts = np.array([sun_path(u) for u in np.linspace(0.0, 1.0, 60)])
    for off in (-0.45, 0.45):
        m.tube(M("brass"), pts + (0, 0.9, off), 0.07, 6)
    for i in range(0, 60, 2):
        rod(m, "white", pts[i] + (0, 0.9, -0.5), pts[i] + (0, 0.9, 0.5), 0.04, 6); rod(m, "white", pts[i] + (0, 0.9, 0), (pts[i] - (0, 0, CZ)) / 0.938 + (0, 0, CZ), 0.11, 8)
    L.mesh(m, solid=False, name="air__sun_rail")
