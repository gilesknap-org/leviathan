"""Finds the rock where it really is, and hangs things on it."""
import json
import math
from pathlib import Path

import numpy as np


SEATS = Path(__file__).parent / "seats.json"
_known = json.loads(SEATS.read_text()) if SEATS.exists() else {}
asked = {}


def seat(p, d, guess, far=12.0):
    """How far it is from p along d to the rock as it was built. The rock is a mesh, simplified, and up to half a metre from the field it was cut
    from; seats.json holds the distances measured on it (test/seats.py writes it). `guess` holds for a place that is not in there."""
    d = np.array(d, float); d /= np.linalg.norm(d); key = " ".join(f"{v:.2f}" for v in (*p, *d)); asked[key] = (tuple(map(float, p)), tuple(map(float, d)), float(guess), float(far)); return _known.get(key, guess)


def end(p, d, guess, deep=0.0, far=12.0):
    """The point on the built rock from p along d, or that much deeper in."""
    d = np.array(d, float); d /= np.linalg.norm(d); return np.array(p, float) + d * (seat(p, d, guess, far) + deep)


def ground(x, z, guess, top=5.0, under=4.0):
    """The height of the built rock at x, z, near `guess`."""
    return guess + top - seat((x, guess + top, z), (0, -1, 0), top, top + under)


def arch(L, p, f, scale):
    """A ring of cartilage across a vein, both feet in the floor. p: on the floor, f: along the vein."""
    s = np.array([-f[2], 0, f[0]]) / math.hypot(f[0], f[2]); o = np.array([f[0], 0, f[2]]) / math.hypot(f[0], f[2]); low = []
    for a in (-2.0, -1.5, 1.5, 2.0):
        for b in (-0.65, 0.65): q = p + (s * a + o * b) * scale; low.append(ground(q[0], q[2], p[1] - 0.3, 1.2, 1.6))
    L.piece("cartilage_arch", *(float(v) for v in (p[0], max(min(low) - 0.02, p[1] - 1.0), p[2])), math.degrees(math.atan2(-f[0], -f[2])), scale=scale, collide=False)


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


# How far a hanging piece goes up over its origin
TOP = dict(thread_curtain=0.02)


def hang(L, name, p, d, grow=False, sink=0.08, roll=0.0, scale=1.0, far=9.0, face=None):
    """A piece with its back on the wall (grow: with its foot on it, +Y out). Returns where it went."""
    if name == "hanging_sacs":              # three on stalks of their own: the piece of that name hangs from a flat patch, and no roof here is flat
        for a, r, k in ((0.4, 0.30, 0.95), (2.6, 0.42, 0.75), (4.6, 0.38, 0.6)): out = hang(L, "hanging_sac", np.array(p, float) + np.array((math.cos(a), 0, math.sin(a))) * r * scale, d, grow, sink, roll, scale * k, far, face)
        return out
    h = hit(L, p, d, far)
    if h is None: return None
    q, n = h; p = np.array(p, float); d = np.array(d, float); d /= np.linalg.norm(d); q = p + d * seat(p, d, np.linalg.norm(q - p), far + 1)
    if face is not None: q, n = q + d * (0.03 if name == "thread_curtain" else -0.006 - TOP.get(name, 0.0) * scale), np.array(face, float); sink = 0.0      # it hangs by its tip
    yaw = math.degrees(math.atan2(-n[0], -n[2])); up = math.degrees(math.asin(np.clip(n[1], -1, 1))); q = q - n * sink
    L.piece(name, *q, yaw + (roll if grow else 0), scale=scale, tilt=(-90 + up, 0) if grow else (min(max(up, -25), 25), roll), collide=False); return q, n
