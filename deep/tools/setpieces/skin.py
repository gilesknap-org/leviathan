"""Seamless tissue textures made in numpy: noise read off a torus, so both axes wrap."""
import bpy
import numpy as np

import lib
from lib import TAU, fbm, mix, norm, ridged, smooth, worley


def torus(n, m, big=3.0, small=1.0):
    """(n, m) grid of points on a torus; row index runs along v."""
    v, u = np.meshgrid(np.arange(n) / n * TAU, np.arange(m) / m * TAU, indexing="ij")
    r = big + small * np.cos(u)
    return np.stack([r * np.cos(v), r * np.sin(v), small * np.sin(u)], -1).reshape(-1, 3).astype(np.float32), u, v


def normal_map(h, sx, sy, k=1.0):
    """h in metres, texel sizes in metres."""
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * sx) * k
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * sy) * k
    return norm(np.stack([-dx, -dy, np.ones_like(h)], -1)) * .5 + .5


def image(name, a, srgb=True):
    n, m = a.shape[:2]
    im = bpy.data.images.new(name, m, n, alpha=False)
    im.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    x = np.ones((n, m, 4), np.float32)
    a = np.clip(a, 0, 1)
    if srgb:
        a = np.where(a <= .0031308, a * 12.92, 1.055 * np.maximum(a, 1e-6) ** (1 / 2.4) - .055)
    x[..., :3] = a
    lib.set_pixels(im, x)
    im.pack()
    return im


def lerp3(a, b, t):
    return np.asarray(a) + (np.asarray(b) - np.asarray(a)) * t[..., None]


def vessel_texture(name, n, dark, pale, glow, circ=3.0, length=5.0, rings=1.0, net=1.0):
    """Wall of a vessel: rings, long folds, fine capillaries, light from within."""
    p, u, v = torus(n, n)
    sh = u.shape
    a = fbm(p * 1.3, 4, seed=501).reshape(sh)
    b = fbm(p * 6, 4, seed=502).reshape(sh)
    ring = 1 - rings * (1 - np.abs(np.sin(v * 9 + 1.6 * a)) ** .5)
    f1, f2, _ = worley(p * 4.2 + .25 * b.reshape(-1, 1), seed=503)
    net = net * smooth(.09, .0, f2 - f1).reshape(sh)
    h = .10 * ring + .06 * b + .05 * net
    t = np.clip(.45 + .8 * a + .35 * b, 0, 1)
    c = lerp3(dark, pale, t)
    c = lerp3(c, (.05, .004, .012), net * .6)
    c = lerp3(c, np.asarray(dark) * .35, (1 - ring) * .7)
    ao = np.clip(.45 + .55 * ring, 0, 1)
    rough = np.clip(.40 + .35 * b + .25 * a, .2, 1)
    e = np.asarray(glow) * (np.clip(.35 + a, 0, 1) * (1 - net) * ring)[..., None]
    return dict(color=image(name + "_color", c), orm=image(name + "_orm", np.stack([ao, rough, 0 * ao], -1), False),
                normal=image(name + "_normal", normal_map(h, circ / n, length / n, .8), False), emit=image(name + "_emit", e))
