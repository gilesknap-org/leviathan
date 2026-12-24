"""Draws this level's own tissue maps, tiling: run once with deep/tools/world/.tools/venv/bin/python textures.py

veins.webp   R great vessels (soft profile), G the whole net down to capillaries, B air cells (bright in the middle), A thickness clouds
tissue.webp  normal xy, roughness, height, packed like the world's nrh maps
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

HERE = Path(__file__).parent / "textures"
N = 1024
rng = np.random.default_rng(7)


def grow(step=0.0055):
    """Two great vessels cross a square that wraps round; branches fill it, coarse ones first. Returns positions, parents, radii."""
    at, up = [], []
    for y0, phase in ((0.24, 0.3), (0.77, 2.1)):
        n = 190
        for i in range(n):
            t = i / n
            at.append((t, y0 + 0.055 * math.sin(2 * math.pi * t + phase) + 0.03 * math.sin(6 * math.pi * t + phase * 2) + 0.012 * math.sin(14 * math.pi * t)))
            up.append(len(at) - 2 if i else -1)
    for points, reach, kill in ((26, 0.5, 0.03), (130, 0.3, 0.02), (900, 0.15, 0.013), (9000, 0.09, 0.0075)):
        want = rng.random((points, 2))
        for _ in range(500):
            tree = cKDTree(np.array(at) % 1.0, boxsize=1.0)
            d, i = tree.query(want, distance_upper_bound=reach)
            ok = np.isfinite(d)
            if not ok.any():
                break
            way = np.zeros((len(at), 2)); near = np.array(at)[i[ok]]
            v = (want[ok] - near + 0.5) % 1.0 - 0.5
            v /= np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-6)
            np.add.at(way, i[ok], v)
            l = np.linalg.norm(way, axis=1)
            before = len(at)
            for k in np.nonzero(l > 0.2)[0]:
                go = way[k] / l[k]
                if up[k] >= 0:
                    old = np.array(at[k]) - at[up[k]]; go = go + 0.55 * old / max(np.linalg.norm(old), 1e-6)
                at.append(tuple(np.array(at[k]) + go / np.linalg.norm(go) * step + rng.normal(0, step * 0.22, 2))); up.append(int(k))
            if len(at) == before or len(at) > 60000:
                break
            d, _ = cKDTree(np.array(at[before:]) % 1.0, boxsize=1.0).query(want, distance_upper_bound=kill)
            want = want[~np.isfinite(d)]
            if not len(want):
                break
    flow = np.zeros(len(at)); kids = np.zeros(len(at), int)
    for p in up:
        if p >= 0:
            kids[p] += 1
    flow[kids == 0] = 1.0
    for k in range(len(at) - 1, -1, -1):
        if up[k] >= 0:
            flow[up[k]] += flow[k]
    flow[:380] = flow[:380].max() * 0.8     # the two great ones keep their width all the way round
    return np.array(at), np.array(up), flow ** 0.45


def draw(at, up, rad, unit, least, most, big=2):
    s = N * big
    im = Image.new("L", (s, s)); d = ImageDraw.Draw(im)
    for k in np.argsort(rad):
        if up[k] < 0 or rad[k] * unit < least:
            continue
        a, b = np.array(at[up[k]]) * s, np.array(at[k]) * s
        w = min(rad[k] * unit, most) * big
        for ox in (-s, 0, s):
            for oy in (-s, 0, s):
                p, q = a + (ox, oy), b + (ox, oy)
                if max(p[0], q[0]) < -40 or min(p[0], q[0]) > s + 40 or max(p[1], q[1]) < -40 or min(p[1], q[1]) > s + 40:
                    continue
                d.line([*p, *q], fill=255, width=max(1, round(w)))
                d.ellipse([q[0] - w / 2, q[1] - w / 2, q[0] + w / 2, q[1] + w / 2], fill=255)
    return np.asarray(im.resize((N, N), Image.BOX), np.float32) / 255


def cells(count, seed):
    p = np.random.default_rng(seed).random((count, 2))
    # Relax twice so the cells are even
    g = (np.stack(np.meshgrid(np.arange(N), np.arange(N), indexing="xy"), -1).reshape(-1, 2) + 0.5) / N
    for _ in range(3):
        _, i = cKDTree(p, boxsize=1.0).query(g[::7])
        off = (g[::7] - p[i] + 0.5) % 1.0 - 0.5
        s = np.zeros_like(p); c = np.zeros(count)
        np.add.at(s, i, off); np.add.at(c, i, 1)
        p = (p + s / np.maximum(c, 1)[:, None]) % 1.0
    d, _ = cKDTree(p, boxsize=1.0).query(g, k=2)
    f = (d[:, 1] - d[:, 0]).reshape(N, N) * math.sqrt(count)
    return np.clip(f, 0, 1)


def clouds(seed, size):
    n = np.random.default_rng(seed).normal(size=(N, N))
    f = gaussian_filter(n, size, mode="wrap"); f = (f - f.mean()) / f.std()
    return np.clip(f * 0.22 + 0.5, 0, 1)


def main():
    at, up, rad = grow()
    print(len(at), "vessel points, thickest", rad.max())
    print(np.percentile(rad, [50, 90, 97, 99, 99.9]))
    great = draw(at, up, rad, 0.72, 4.5, 20)
    soft = np.clip(gaussian_filter(great, 2.2, mode="wrap") * 0.65 + gaussian_filter(great, 7, mode="wrap") * 0.55, 0, 1)
    net = np.clip(gaussian_filter(draw(at, up, rad, 0.72, 0.0, 18), 0.6, mode="wrap") * 1.15, 0, 1)
    big, small = cells(150, 3), cells(1100, 5)
    dome = lambda f: 1 - (1 - np.clip(f * 1.6, 0, 1)) ** 2
    air = np.clip(dome(big) * 0.65 + dome(small) * 0.35, 0, 1)
    thick = clouds(11, 60) * 0.6 + clouds(12, 18) * 0.4
    Image.fromarray((np.stack([soft, net, air, thick], -1) * 255).astype(np.uint8), "RGBA").save(HERE / "veins.webp", quality=88)
    height = dome(big) * 0.45 + dome(small) * 0.16 + gaussian_filter(great, 3, mode="wrap") * 0.65 + net * 0.10 + clouds(13, 5) * 0.12 + clouds(14, 1.5) * 0.05
    height = gaussian_filter(height, 0.8, mode="wrap"); height = (height - height.min()) / (height.max() - height.min())
    k = 26.0
    dx = (np.roll(height, 1, 1) - np.roll(height, -1, 1)) * k; dy = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) * k
    l = np.sqrt(dx * dx + dy * dy + 1)
    # Same handedness as the world's maps: green up
    rough = np.clip(0.38 + 0.25 * (1 - dome(big)) + (clouds(15, 3) - 0.5) * 0.35 - net * 0.12, 0.05, 1)
    out = np.stack([dx / l * 0.5 + 0.5, -dy / l * 0.5 + 0.5, rough, height], -1)
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8), "RGBA").save(HERE / "tissue.webp", quality=92)


main()
