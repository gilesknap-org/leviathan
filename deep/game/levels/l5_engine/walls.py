"""Finds the rock where it really is, and hangs things on it."""
import math

import numpy as np


def _d(L, p):
    g = L.sample(tuple(float(v) for v in p), (1, 1, 1), 0.25, False)[0]; return float(g[0, 0, 0])


def hit(L, p, d, far=9.0):
    """From a point in the air along d: where the rock is, and which way it faces. None if it is further off."""
    p, d = np.array(p, float), np.array(d, float); d /= np.linalg.norm(d); t = 0.0; last = _d(L, p)
    if last > 0: return None
    while t < far:
        step = min(max(-last * 0.8, 0.12), 0.8); t += step; now = _d(L, p + d * t)
        if now >= 0:
            q = p + d * (t - step * now / (now - last + 1e-6)); n = -np.array([_d(L, q + e) - _d(L, q - e) for e in np.eye(3) * 0.35]); return q, n / (np.linalg.norm(n) + 1e-9)
        last = now
    return None


def hang(L, name, p, d, grow=False, sink=0.08, roll=0.0, scale=1.0, far=9.0, face=None):
    """A piece with its back on the wall (grow: with its foot on it, +Y out). Returns where it went."""
    h = hit(L, p, d, far)
    if h is None: return None
    q, n = h; n = n if face is None else np.array(face, float); yaw = math.degrees(math.atan2(-n[0], -n[2])); up = math.degrees(math.asin(np.clip(n[1], -1, 1))); q = q - n * sink
    L.piece(name, *q, yaw + (roll if grow else 0), scale=scale, tilt=(-90 + up, 0) if grow else (min(max(up, -25), 25), roll), collide=False); return q, n
