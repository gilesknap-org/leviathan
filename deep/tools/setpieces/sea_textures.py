"""Water for the opening: python3 sea_textures.py <out folder>. Everything is made here from numbers, nothing is downloaded.
sea_chop.webp    32 moments of an 8 second loop of wind sea on a 36 m tile, 8 by 4: slope x, slope z, height
sea_ripple.webp  the smallest waves on a 5 m tile, still: slope x, slope z, height
sea_foam.webp    foam on a 1 m tile: lace, long streaks (along v), clots
spray.webp       four bursts of thrown water, 2 by 2, brightness as alpha"""
import sys

import numpy as np
from PIL import Image

out = sys.argv[1]
rng = np.random.default_rng(9)
G = 9.81


def pack(*chans):
    return Image.fromarray(np.stack([np.clip(c * 255 + .5, 0, 255).astype(np.uint8) for c in chans], -1))


def spectrum(n, size, lo, hi, slope, spread):
    """Random amplitudes for waves between lo and hi metres long, running mostly towards +z (down the image)."""
    f = np.fft.fftfreq(n, 1 / n) * 2 * np.pi / size
    kx, kz = np.meshgrid(f, f)
    k = np.hypot(kx, kz)
    k[0, 0] = 1
    lam = 2 * np.pi / k
    amp = k ** -slope * np.exp(-(lam / hi) ** 4) * np.exp(-(lo / lam) ** 4)
    way = np.clip(kz / k, 0, 1) ** spread + .06
    a = amp * way * (rng.normal(size=(n, n)) + 1j * rng.normal(size=(n, n)))
    a[0, 0] = 0
    return a, kx, kz, k


def tile(img, n, cols):
    rows = len(img) // cols
    return np.concatenate([np.concatenate(img[r * cols:(r + 1) * cols], 1) for r in range(rows)], 0)


def chop():
    n, size, frames, loop = 256, 36., 32, 8.
    a, kx, kz, k = spectrum(n, size, .75, 15., 2.25, 2.2)
    w = np.maximum(np.round(np.sqrt(G * k) * loop / (2 * np.pi)), 1) * 2 * np.pi / loop
    hs, sx, sz = [], [], []
    for i in range(frames):
        s = a * np.exp(-1j * w * i * loop / frames)
        # Crests drawn together a little, as wind does
        h, dx, dz = (np.fft.ifft2(s * m) for m in (1, -1j * kx / k, -1j * kz / k))
        hs.append(h.real); sx.append(np.fft.ifft2(1j * kx * s).real); sz.append(np.fft.ifft2(1j * kz * s).real)
    h, sx, sz = np.array(hs), np.array(sx), np.array(sz)
    h = h / h.std()
    sh = 1 / np.concatenate([sx.ravel(), sz.ravel()]).std()
    sx, sz = sx * sh, sz * sh
    print("chop peaks", h.min(), h.max(), sz.min(), sz.max())
    enc = lambda q: .5 + q / 8.
    pack(*(tile(list(enc(q)), n, 8) for q in (sx, sz, h))).save(f"{out}/sea_chop.webp", quality=93, method=6)


def ripple():
    n, size = 512, 5.
    a, kx, kz, k = spectrum(n, size, .035, .9, 2.0, 1.2)
    f = lambda s: (lambda q: .5 + q / q.std() / 8)(np.fft.ifft2(s).real)
    pack(f(1j * kx * a), f(1j * kz * a), f(a)).save(f"{out}/sea_ripple.webp", quality=93, method=6)


def fractal(n, base, octs, stretch=1., seed=0):
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(n, 1 / n)
    fx, fy = np.meshgrid(f, f)
    k = np.hypot(fx, fy * stretch)
    k[0, 0] = 1
    s = np.fft.fft2(r.normal(size=(n, n))) * k ** -octs * (1 - np.exp(-(k / base) ** 2))
    s[0, 0] = 0
    q = np.fft.ifft2(s).real
    return q / q.std()


def cells(n, count, seed, wx, wy):
    """Distance to the walls between cells, on a torus, looked up through a warp."""
    r = np.random.default_rng(seed)
    p = r.random((count, 2))
    y, x = np.mgrid[0:n, 0:n] / n
    x, y = x + wx, y + wy
    d1 = np.full((n, n), 9.); d2 = d1.copy()
    for px, py in p:
        dx = np.abs((x - px + .5) % 1 - .5); dy = np.abs((y - py + .5) % 1 - .5)
        d = np.hypot(dx, dy)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d)); d1 = np.minimum(d1, d)
    return (d2 - d1) * np.sqrt(count)


def foam():
    n = 1024
    a, b = fractal(n, 2, 2.0, seed=3), fractal(n, 2, 2.0, seed=4)
    big = cells(n, 70, 5, a * .020, b * .020)
    small = cells(n, 620, 6, b * .010, a * .010)
    tear = fractal(n, 3, 1.5, seed=7)
    fine = fractal(n, 30, .7, seed=8)
    # How soon each spot turns white: walls of the holes first, then the small holes, then all of it
    wall = np.exp(-big * 5.5) * .62 + np.exp(-small * 4.) * .40
    lace = np.clip(wall * (1 + .28 * tear) + .10 * tear + .05 * fine + .12, 0, 1)
    long_ = fractal(n, 5, 1.35, stretch=.10, seed=11) + .7 * fractal(n, 22, 1.0, stretch=.13, seed=12)
    long_ = long_ / long_.std() + .55 * (np.exp(-small * 3.5) * 2 - .8)
    streak = np.clip(.40 + .17 * long_, 0, 1)
    clots = np.clip(.45 + .16 * fractal(n, 4, 1.4, seed=13) + .05 * fractal(n, 60, .5, seed=14), 0, 1)
    pack(lace, streak, clots).save(f"{out}/sea_foam.webp", quality=90, method=6)


def spray():
    n = 512
    frames = []
    for s in range(4):
        r = np.random.default_rng(40 + s)
        img = np.zeros((n, n))
        # Threads of water thrown from one side, each breaking into beads, finer the further it has gone
        for _ in range(230):
            ang = r.normal(0, .55) - np.pi / 2
            reach = r.beta(1.6, 2.2) * .92 * n
            curl = r.normal(0, .6)
            width = r.uniform(.6, 2.0)
            m = int(reach * 1.4)
            t = np.linspace(0, 1, m) ** .8
            aa = ang + curl * t * t
            x = n * .5 + r.normal(0, 26) + np.cumsum(np.cos(aa)) * reach / m
            y = n * .93 + r.normal(0, 9) + np.cumsum(np.sin(aa)) * reach / m + (t * t) * r.uniform(0, 60)
            gap = r.random(m) < np.clip(1.15 - t * 1.1, .10, 1)
            jit = t * r.uniform(1, 9)
            x, y = x + r.normal(size=m) * jit, y + r.normal(size=m) * jit
            q = gap & (x > 3) & (x < n - 4) & (y > 3) & (y < n - 4)
            np.add.at(img, (y[q].astype(int), x[q].astype(int)), (width * (1 - .55 * t) * r.uniform(.3, 1.))[q])
        for _ in range(420):
            ang = r.normal(0, .7) - np.pi / 2
            d = r.beta(2, 1.6) * .9 * n
            x, y, w = n * .5 + np.cos(ang) * d, n * .93 + np.sin(ang) * d, r.pareto(3.5) * .5 + .7
            if 6 < x < n - 7 and 6 < y < n - 7:
                yy, xx = np.mgrid[int(y) - 5:int(y) + 6, int(x) - 5:int(x) + 6]
                img[int(y) - 5:int(y) + 6, int(x) - 5:int(x) + 6] += 1.6 * np.exp(-((yy - y) ** 2 + (xx - x) ** 2) / min(w, 1.5) ** 2)
        F = np.fft.fft2(img)
        f = np.fft.fftfreq(n)
        kk = np.hypot(*np.meshgrid(f, f))
        blur = lambda px: np.fft.ifft2(F * np.exp(-2 * (np.pi * px * kk) ** 2)).real
        mist = blur(22) * 1.1 + blur(5) * .5
        q = blur(.8) * .85 + mist * (.75 + .25 * fractal(n, 6, 1.2, seed=60 + s))
        yy, xx = np.mgrid[0:n, 0:n] / n - .5
        q *= np.clip((.5 - np.maximum(abs(xx), abs(yy))) / .07, 0, 1)
        frames.append(1 - np.exp(-np.clip(q, 0, None) * .75))
    q = tile(frames, n, 2)
    pack(q, q, q).convert("L").save(f"{out}/spray.webp", quality=88, method=6)


chop(); ripple(); foam(); spray()
