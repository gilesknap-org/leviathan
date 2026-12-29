"""Bake the shared linear wound mask. From deep, run tools/run.sh python python3 tools/creatures/wound_atlas.py."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

N = 192
rng = np.random.default_rng(22117)
y, x = np.mgrid[-1:1:N*1j, -1:1:N*1j]


def noise(side):
    field = Image.fromarray(rng.normal(size=(side, side)).astype("f"))
    return np.asarray(field.resize((N, N), Image.Resampling.BICUBIC))


def fade(d, low=0.0, high=1.0):
    t = np.clip((high - d) / (high - low), 0.0, 1.0)
    return t * t * (3 - 2 * t)


def pinholes(n, size, spread):
    holes = np.zeros_like(x)
    rag = noise(116) * .16 + noise(N) * .10
    for _ in range(n):
        ox, oy = rng.normal(0, spread, 2)
        if ox * ox + oy * oy > .73:
            continue
        r = rng.uniform(.35, 1.0) * size
        theta = rng.uniform(-np.pi, np.pi)
        u = (x - ox) * np.cos(theta) - (y - oy) * np.sin(theta)
        v = (x - ox) * np.sin(theta) + (y - oy) * np.cos(theta)
        d = np.hypot(u, v * rng.uniform(.56, 1.46)) + r * rag
        holes = np.maximum(holes, fade(d, r * .55, r * 1.25))
    return holes


def fractures():
    im = Image.new("L", (N, N))
    pen = ImageDraw.Draw(im)
    # Cracks branch from the compressed edge of the main split.
    for sign in [-1, 1]:
        for start in [-.45, -.13, .1, .37]:
            u, v = start, 0.
            for i in range(int(rng.integers(3, 8))):
                p = ((u + 1) * N / 2, (v + 1) * N / 2)
                u += rng.uniform(-.13, .11)
                v += sign * rng.uniform(.03, .1)
                q = ((u + 1) * N / 2, (v + 1) * N / 2)
                pen.line([p, q], 250, width=2 if i < 3 else 1)
                if i == 2:
                    pen.line([q, (q[0] + 13, q[1] + sign * 7)], 190, width=1)
    return np.asarray(im) / 255.


def tile(row):
    coarse, fine, grit = noise(12), noise(46), noise(N)
    warp = coarse * .036 + fine * .022 + grit * .008
    radius = np.hypot(x, y)
    # R cavity, G frayed or broken material, B fluid, soot or embers.
    if row == 0:
        # A 34 mm entry point. The upper half of the tile is reserved for
        # the hole, leaving the lower half for a wandering, narrowing thread.
        v = y + .36
        a = np.arctan2(v, x)
        r = np.hypot(x, v) + warp * .44
        rays = np.maximum(0., np.sin(a * 8. + coarse) * np.sin(a * 5. + fine * .6))
        cut = fade(r, .123, .162)
        edge = fade(r - .16 * rays, .173, .25) * (.76 + .28 * fine + .25 * grit)
        track = np.abs(x - .029 * np.sin(9 * v) - .023 * np.sin(17 * v) + .008 * coarse + warp * .23)
        wet = fade(track + v * .018, .018, .045) * fade(v, 1., 1.14) * (v > 0.)
        wet = np.maximum(wet, fade(np.hypot(x, v - 1.07), .015, .043))
        wet = np.maximum(wet, pinholes(16, .026, .29) * .75)
    elif row in (1, 4):
        extent = fade(np.abs(x) + warp, .49, .85)
        track = y + .037 * np.sin(13 * x) + warp
        cut = fade(np.abs(track), .031 * extent, .081 * extent + .005) * extent
        edge = fade(np.abs(track) + warp, .05, .16) * extent * (.78 + .24 * grit)
        if row == 4:
            crack = fractures()
            edge = np.maximum(edge, np.roll(crack, 1, axis=1))
            cut = np.maximum(cut, crack)
        else:
            fibres = np.roll(fine, 4, axis=1) + np.sin(y * 225. + np.sin(x * 21.))
            edge += (fibres > .65) * extent * fade(np.abs(y), .14, .33) * .56
        wet = fade(np.abs(track), .036, .099) * extent
    elif row == 2:
        cut = pinholes(56, .044, .29)
        edge = np.roll(cut, (1, -1), axis=(0, 1)) * (.35 + .31 * fine + .16 * grit)
        wet = fade(radius + warp * 2.1, .03, .95) * (.86 + .31 * coarse + .16 * fine)
    else:
        r = radius + warp * 2. + .09 * noise(6)
        cut = fade(r, .39, .58) * (.91 + .08 * fine + .04 * grit)
        edge = fade(r, .56, .78)
        wet = (grit + .62 * fine + .6 * coarse > 2.18) * fade(np.abs(r - .53), .01, .082)
    return np.stack([cut, edge, wet], axis=2) * fade(radius, .88, .98)[..., None]


if __name__ == "__main__":
    sheet = np.vstack([np.hstack([tile(i) for _ in range(4)]) for i in range(5)])
    target = Path(__file__).resolve().parents[2] / "game/enemies/wound_atlas.png"
    Image.fromarray(np.rint(np.clip(sheet, 0., 1.) * 255).astype("uint8")).save(target)
