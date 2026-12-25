"""The yard's floor, broken up: ballast along the rails, what came off the pillars, a puddle under a drip.
In patches with bare ground between them, and nothing on it to walk round but one heap at each pillar."""
import math

import numpy as np

import settle
from solids import smooth_path

YARD = [(33, 0, 15.4), (26, 0, 17), (18, 0, 24), (6, 0, 27.5), (-8, 0, 27), (-20, 0, 24), (-25, 0, 19)]
INCLINE = [(6, 0, 27.5), (13, 0, 31), (16, 0, 38), (17, -1.2, 45), (18.8, -5, 54), (20, -8.6, 63)]
EAST = [(33, 0, 15.4), (38, -0.2, 14), (45, -1, 9), (52, -2, 5), (57, -2, 2)]
SWITCHYARD = [(18, 0, 24), (20.5, 0, 31), (22.5, 0, 37.4), (31, 0, 42), (36, 0, 46.4), (39.4, 0, 47)]
# tracks.webp: how far every place is from the nearest rails, white from 2.5 m. The rock lays coal dust and trodden ruts by it (materials.gd).
# After a change of the points above: PYTHONPATH=tools/world python3 game/levels/l2_workings/yardfloor.py
AREA, CELL = (-32, -4, 64, 68), 0.125


def lay(L, name, x, z, yaw, scale, collide=False):
    if settle.ground(L, x, 0, z, 1.0) is not None:
        L.piece(name, x, 0, z, yaw, scale, collide=collide); L.pieces[-1]["drop"] = True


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
    a = math.radians(towards); lay(L, "rubble_rock", x + (r + 0.35) * math.sin(a), z + (r + 0.35) * math.cos(a), towards, 0.7, True)
    for name, n, far, wide, scale in (("rock_a", 3, 0.9, 40, (0.4, 0.75)), ("rock_b", 6, 1.5, 60, (0.5, 1.1)), ("pebbles", 6, 1.6, 65, (0.7, 1.2))):
        for _ in range(n):
            b = a + math.radians(rng.normal(0, wide)); q = r + rng.uniform(0.3, far)
            lay(L, name, x + q * math.sin(b), z + q * math.cos(b), rng.uniform(0, 360), rng.uniform(*scale))


def build(L):
    rng = np.random.default_rng(29)
    ballast(L, YARD, rng); ballast(L, INCLINE[:3], rng, 3)
    spill(L, -14.5, 31, 1.5, 150, rng); spill(L, 15.5, 29.5, 1.7, -140, rng)
    # Water in the one real dip there, between the track and the crates: the ground gives it its edge
    L.water(-3.5, 27.1, 1.9, 33.2, -0.27, "puddle", depth=0.1, wade=False)
    L.effect("drip", -1.6, 7.4, 30.0, size=(0.6, 1, 0.6))


if __name__ == "__main__":
    from pathlib import Path

    from PIL import Image
    x0, z0, x1, z1 = AREA; X, Z = np.meshgrid(np.arange(x0, x1, CELL) + CELL / 2, np.arange(z0, z1, CELL) + CELL / 2); near = np.full(X.shape, 9.0)
    for pts in (YARD, INCLINE, EAST, SWITCHYARD):
        p = smooth_path(pts, 0.4)[:, (0, 2)]
        for a, b in zip(p, p[1:]):
            d = b - a; t = np.clip(((X - a[0]) * d[0] + (Z - a[1]) * d[1]) / (d @ d), 0, 1)
            near = np.minimum(near, np.hypot(X - a[0] - t * d[0], Z - a[1] - t * d[1]))
    Image.fromarray((np.clip(near / 2.5, 0, 1) * 255).round().astype(np.uint8)).convert("RGB").save(Path(__file__).parent / "textures/tracks.webp", lossless=True)
