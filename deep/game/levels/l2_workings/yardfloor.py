"""The yard's floor, broken up: ballast along the rails, what came off the pillars, ruts, a puddle under a drip.
In patches with bare ground between them, and nothing on it to walk round but one heap at each pillar."""
import math

import numpy as np

import settle
from solids import smooth_path

YARD = [(33, 0, 15.4), (26, 0, 17), (18, 0, 24), (6, 0, 27.5), (-8, 0, 27), (-20, 0, 24), (-25, 0, 19)]
INCLINE = [(6, 0, 27.5), (13, 0, 31), (16, 0, 38), (17, -1.2, 45), (18.8, -5, 54), (20, -8.6, 63)]


def lay(L, name, x, z, yaw, scale, collide=False):
    if settle.ground(L, x, 0, z, 1.0) is not None:
        L.piece(name, x, 0, z, yaw, scale, collide=collide); L.pieces[-1]["drop"] = True


def mark(L, kind, x, z, size, roll, **k):
    """A picture on the ground, at the height the ground has there."""
    y = settle.ground(L, x, 0, z, 1.0); L.decal(kind, x, y or 0, z, size, roll=roll, **k)


def ballast(L, pts, rng, skip=0):
    p = smooth_path(pts, 0.65); t = np.gradient(p, axis=0); wave = rng.uniform(0, 6)
    for i in range(skip, len(p)):
        # A few metres of it, then a gap where it was trodden in
        if math.sin(i * 0.55 + wave) + rng.uniform(-0.5, 0.5) < -0.4:
            continue
        side = np.array((-t[i][2], t[i][0])) / math.hypot(t[i][0], t[i][2]); off = rng.choice((-1, 1)) * rng.uniform(0.5, 0.95) if i % 3 else rng.uniform(-0.12, 0.12)
        x, z = np.array((p[i][0], p[i][2])) + side * off
        lay(L, "pebbles" if rng.random() < 0.88 else "rock_b", x, z, rng.uniform(0, 360), rng.uniform(0.5, 0.85) if abs(off) > 0.2 else rng.uniform(0.4, 0.55))


def spill(L, x, z, r, towards, rng):
    """Broken off a pillar: the heap on one side of it, thinner and smaller away from there."""
    a = math.radians(towards); lay(L, "rubble", x + (r + 0.35) * math.sin(a), z + (r + 0.35) * math.cos(a), towards, 0.7, True)
    for name, n, far, wide, scale in (("rock_a", 3, 0.9, 40, (0.4, 0.75)), ("rock_b", 6, 1.5, 60, (0.5, 1.1)), ("pebbles", 6, 1.6, 65, (0.7, 1.2))):
        for _ in range(n):
            b = a + math.radians(rng.normal(0, wide)); q = r + rng.uniform(0.3, far)
            lay(L, name, x + q * math.sin(b), z + q * math.cos(b), rng.uniform(0, 360), rng.uniform(*scale))


def ruts(L, a, b):
    """Two wheels wide, from a to b (x, z)."""
    a, b = np.array(a, float), np.array(b, float); d = b - a; n = np.linalg.norm(d); d /= n; roll = math.degrees(math.atan2(d[0], d[1]))
    for s in (-0.42, 0.42):
        x, z = (a + b) / 2 + np.array((-d[1], d[0])) * s; mark(L, "worn", x, z, (0.62, n), roll, modulate="4a3226")


def build(L):
    rng = np.random.default_rng(29)
    ballast(L, YARD, rng); ballast(L, INCLINE[:3], rng, 3)
    spill(L, -14.5, 31, 1.5, 150, rng); spill(L, 15.5, 29.5, 1.7, -140, rng)
    for a, b in (((-1.0, 22.6), (-3.4, 25.6)), ((8.6, 29.6), (4.0, 28.4)), ((-6.2, 31.0), (-4.4, 28.0)), ((20.6, 27.4), (17.6, 24.6))):
        ruts(L, a, b)
    mark(L, "puddle", -3.4, 24.4, (3.0, 2.0), 80); L.effect("drip", -3.4, 7.4, 24.4, size=(0.6, 1, 0.6))
