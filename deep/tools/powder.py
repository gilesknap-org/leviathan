"""Bake the muzzle gas and the bare metal left by a glancing round. No source images."""
from pathlib import Path

import numpy as np
from PIL import Image

OUT = Path(__file__).resolve().parents[1] / "game/core/fx/tex"
OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(177)
N = 256
y, x = np.mgrid[-1:1:256j, -1:1:256j]
radius = np.hypot(x, y)


def noise(scale, rough=0.64):
    result = np.zeros_like(x)
    for i in range(6):
        side = min(scale << i, N)
        octave = Image.fromarray(rng.standard_normal((side, side)).astype("f4"))
        result += np.asarray(octave.resize((N, N), Image.Resampling.BICUBIC)) * rough**i
    return result


def smooth(lo, hi, v):
    t = np.clip((v - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def write(name, data):
    Image.fromarray((np.clip(data, 0, 1) * 255).astype("u1")).save(OUT / (name + ".png"), optimize=True)


def jet():
    # The centre of the bore is at (0,0). Gas jets off to one side,
    # tears into wisps at its edges and curls back into the wake.
    u = x + 0.065 * noise(5) * (0.3 + radius)
    v = y + 0.065 * noise(6) * (0.3 + radius)
    density = noise(11, 0.72)
    cloud = np.exp(-22 * (u**2 + v**2))
    for i in range(10):
        angle = rng.normal(0, 0.54) if i < 6 else rng.uniform(-np.pi, np.pi)
        length = rng.uniform(0.42, 0.94) * (1 if i < 6 else 0.65)
        side = u * np.sin(angle) + v * np.cos(angle)
        t = (u * np.cos(angle) - v * np.sin(angle)) / length
        side += 0.09 * np.sin(t * 4.2 + angle)
        width = rng.uniform(0.045, 0.15) * (1 - 0.65 * np.clip(t, 0, 1))
        plume = np.exp(-(side / width) ** 2) * smooth(1.12, 0.14, t) * smooth(-0.15, 0.12, t)
        cloud = np.maximum(cloud, plume * rng.uniform(0.55, 1.16))
    cloud *= np.clip(0.94 + density * 0.34, 0, 1.6) * smooth(0.98, 0.72, radius)
    core = np.exp(-64 * radius**2)
    # Linear channels for the orange veil, the hottest gas and the white core.
    return np.dstack([smooth(0, 0.58, cloud) + 0.18 * np.exp(-6 * radius**2),
                      smooth(0.22, 1.14, cloud) + core, smooth(0.54, 1.1, cloud) * 0.54 + core])


def scar():
    grit = noise(23, 0.66)
    r = radius + noise(9) * 0.016
    pit = smooth(0.18, 0.12, r)
    edge = np.exp(-((r - 0.18) / 0.042) ** 2)
    cuts = np.zeros_like(x)
    for i in range(13):
        angle = rng.normal(0, 0.16) if i < 8 else rng.uniform(-3, 3)
        along = x * np.cos(angle) + y * np.sin(angle)
        side = y * np.cos(angle) - x * np.sin(angle)
        side += rng.uniform(-0.1, 0.1) + 0.005 * grit
        length = 0.92 if i == 0 else rng.uniform(0.22, 0.73)
        width = 0.054 if i == 0 else rng.uniform(0.012, 0.034)
        cuts = np.maximum(cuts, smooth(width, 0, abs(side)) * smooth(length, length * 0.48, along)
                          * smooth(0.02, 0.17, along))
    bright = (edge + cuts) * np.clip(0.89 + grit * 0.24, 0.32, 1.12)
    shade = 0.046 + 0.92 * bright
    alpha = pit + edge + cuts + smooth(0.43, 0.19, r) * 0.49
    write("hole_metal", np.dstack([shade * 0.94, shade * 0.98, shade, alpha]))
    write("score", np.dstack([bright * 0.83, bright * 0.94, bright]))


def timber():
    # Fibre breaks around a dark centre, peeling up narrow pale strips.
    grain = noise(24)
    q = np.hypot(x * 0.94, y * 1.55) + 0.038 * grain
    splinter = np.zeros_like(x)
    for i in range(22):
        slope = rng.uniform(-0.15, 0.15)
        offset = rng.uniform(-0.19, 0.19)
        length = rng.uniform(0.36, 0.93)
        width = rng.uniform(0.01, 0.046)
        v = abs(y + x * slope - offset + grain * 0.002)
        streak = smooth(width, 0, v) * smooth(length, 0.24, abs(x + offset))
        splinter = np.maximum(splinter, streak)
    body = smooth(0.44, 0.21, q)
    pit = smooth(0.20, 0.08, q)
    tint = (body * 0.76 + splinter) * (1 - pit) * (0.8 + grain * 0.14)
    write("hole_wood", np.dstack([0.075 + tint, 0.036 + tint * 0.76,
                                 0.021 + tint * 0.48, body + splinter]))


def bake():
    write("flash", np.vstack([np.hstack([jet() for _ in range(4)]) for _ in range(4)]))
    scar()
    timber()


if __name__ == "__main__":
    bake()
