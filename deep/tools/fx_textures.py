#!/usr/bin/env python3
"""Generate the effect textures in game/core/fx/tex. Original work, no inputs."""
import pathlib
import numpy as np
from PIL import Image, ImageFilter

OUT = pathlib.Path(__file__).resolve().parent.parent / "game/core/fx/tex"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(9)


def grid(n):
    a = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(a, a)
    return x, y, np.hypot(x, y), np.arctan2(y, x)


def noise(n, base=4, octaves=5, fall=0.55):
    out = np.zeros((n, n)); amp = 1.0; total = 0
    for o in range(octaves):
        s = min(base * 2 ** o, n)
        img = Image.fromarray(rng.random((s, s)).astype("f4")).resize((n, n), Image.BICUBIC)
        out += np.asarray(img) * amp; total += amp; amp *= fall
    return np.clip(out / total, 0, 1)


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def save(name, rgb, alpha):
    rgb = np.broadcast_to(np.asarray(rgb, float), alpha.shape + (3,))
    img = np.dstack([rgb, alpha])
    Image.fromarray((np.clip(img, 0, 1) * 255).astype("u1"), "RGBA").save(OUT / f"{name}.png", optimize=True)


n = 128
x, y, r, a = grid(n)
save("dot", (1, 1, 1), step(1, 0, r) ** 2)
save("spark", (1, 1, 1), step(1, 0, np.abs(x) * 3.2 + 0.05) * step(1, 0.1, np.abs(y)) )
ring = np.exp(-((r - 0.8) / 0.07) ** 2)
save("ring", (1, 1, 1), ring * step(1.0, 0.92, r))
n = 256
x, y, r, a = grid(n)
for i in range(2):
    m = noise(n, 3, 6)
    save(f"smoke_{i}", np.dstack([0.7 + 0.3 * noise(n, 4)] * 3), step(1.0, 0.25, r + (m - 0.5) * 0.9) * step(0.2, 0.75, m) * step(1, 0.8, r))
# Muzzle star: uneven petals and a hot core.
petals = sum(np.exp(-((np.angle(np.exp(1j * (a - c)))) / w) ** 2) * l for c, w, l in
             [(0.3, 0.16, 1.0), (1.9, 0.12, 0.85), (2.9, 0.2, 0.7), (-0.9, 0.14, 0.95), (-2.1, 0.16, 0.8), (1.1, 0.09, 0.5)])
star = step(1, 0, r / (0.22 + 0.75 * petals)) * (0.7 + 0.3 * noise(n, 8))
core = step(0.45, 0, r)
save("flash", np.dstack([np.ones_like(r), 0.72 + 0.28 * core, 0.35 + 0.65 * core]), np.clip(star + core, 0, 1))


def splat(seed_drops, spread, dark, bright, name, body=0.34):
    field = np.zeros((n, n))
    wob = noise(n, 5, 4)
    field = np.maximum(field, step(body + 0.12, body - 0.02, r + (wob - 0.5) * 0.42))
    for _ in range(seed_drops):
        ang = rng.uniform(-np.pi, np.pi); d = rng.uniform(body * 0.8, spread) ; s = rng.uniform(0.012, 0.07) * (1.2 - d)
        cx, cy = np.cos(ang) * d, np.sin(ang) * d
        lx = (x - cx) * np.cos(ang) + (y - cy) * np.sin(ang); ly = -(x - cx) * np.sin(ang) + (y - cy) * np.cos(ang)
        field = np.maximum(field, step(1.15, 0.8, np.hypot(lx / (s * rng.uniform(1, 3.2)), ly / s)))
    thick = np.asarray(Image.fromarray((field * 255).astype("u1")).filter(ImageFilter.GaussianBlur(7))) / 255.0
    t = (thick * (0.7 + 0.5 * wob))[..., None]
    save(name, np.asarray(bright) * (1 - t) + np.asarray(dark) * t, field * (0.75 + 0.25 * thick))


for i in range(4):
    splat(46, 0.92, (0.10, 0.004, 0.006), (0.34, 0.02, 0.02), f"blood_{i}", rng.uniform(0.24, 0.38))
for i in range(2):
    splat(30, 0.9, (0.24, 0.20, 0.16), (0.62, 0.58, 0.48), f"ichor_{i}", 0.3)
splat(26, 0.92, (0.35, 0.55, 0.05), (0.75, 0.95, 0.15), "acid", 0.6)
# Decals glow by this one, which transparency does not mask
acid = np.asarray(Image.open(OUT / "acid.png"), float) / 255
Image.fromarray((acid[..., :3] * acid[..., 3:] * 255).astype("u1")).save(OUT / "acid_glow.png", optimize=True)
m = noise(n, 6, 5)
hole = step(0.16, 0.10, r + (m - 0.5) * 0.05)
halo = step(0.42, 0.14, r + (m - 0.5) * 0.35)
rim = np.exp(-((r - 0.17) / 0.03) ** 2)
save("hole_metal", np.dstack([0.05 + rim * 0.75] * 3), np.clip(hole + rim * 0.9 + halo * 0.35, 0, 1))
m = noise(n, 10, 4)
chip = step(0.62, 0.3, r + (m - 0.5) * 0.7)
save("hole_stone", np.dstack([(1 - hole) * (0.30 + 0.35 * m)] * 3), np.clip(chip * 0.85 + hole, 0, 1))
rays = 0.5 + 0.5 * np.sin(a * 23 + noise(n, 6) * 9)
save("scorch", (0.02, 0.018, 0.016), np.clip(step(1.0, 0.15, r + (noise(n, 6) - 0.5) * 0.5 + rays * 0.16) * 0.95, 0, 1))
