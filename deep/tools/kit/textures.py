"""Fetch CC0 sources and write the shared kit textures.

    venv/bin/python textures.py <source cache dir> [material ...]

Needs numpy, scipy and pillow. Output: deep/game/world/textures/<material>/{albedo,normal,orm}.jpg
(sRGB albedo, OpenGL normal, ORM = occlusion/roughness/metal). One tile is 2 m.
"""
import subprocess
import sys
import zipfile
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as ndi

OUT = Path(__file__).resolve().parents[2] / "game/world/textures"
CACHE = Path(sys.argv[1])
UA = ["curl", "-sfL", "-A", "asset-fetch/1.0"]
PH = ["concrete_wall_007", "concrete_wall_003", "rough_wood"]
ACG = ["PaintedMetal004", "PaintedMetal012", "Metal038", "Metal007", "Rust006", "DiamondPlate008C",
       "Rubber004", "Rock030", "Fabric030"]


def fetch():
    CACHE.mkdir(parents=True, exist_ok=True)
    for a in PH:
        for m in ("diff", "nor_gl", "arm"):
            f = CACHE / f"{a}_{m}.jpg"
            if not f.exists():
                subprocess.run([*UA, f"https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/{a}/{a}_{m}_2k.jpg", "-o", f], check=True)
    for a in ACG:
        if not (CACHE / a).exists():
            z = CACHE / f"{a}.zip"
            if not z.exists():
                subprocess.run([*UA, f"https://ambientcg.com/get?file={a}_2K-JPG.zip", "-o", z], check=True)
            with zipfile.ZipFile(z) as f:
                f.extractall(CACHE / a, [n for n in f.namelist() if n.endswith(".jpg")])


def load(path, size, mode="RGB"):
    im = Image.open(path).convert(mode).resize((size, size), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255


def source(name, size):
    """albedo, normal, ao, rough, metal"""
    if name in PH:
        arm = load(CACHE / f"{name}_arm.jpg", size)
        return [load(CACHE / f"{name}_diff.jpg", size), load(CACHE / f"{name}_nor_gl.jpg", size), arm[..., 0], arm[..., 1], arm[..., 2]]
    d = CACHE / name
    get = lambda m, mode: load(d / f"{name}_2K-JPG_{m}.jpg", size, mode) if (d / f"{name}_2K-JPG_{m}.jpg").exists() else None
    ao, metal = get("AmbientOcclusion", "L"), get("Metalness", "L")
    one = np.ones((size, size), np.float32)
    return [get("Color", "RGB"), get("NormalGL", "RGB"), one if ao is None else ao, get("Roughness", "L"),
            one * 0 if metal is None else metal]


def grey(a):
    return a @ np.array([.3, .59, .11], np.float32)


def blur(a, s):
    return ndi.gaussian_filter(a, s if a.ndim == 2 else (s, s, 0), mode="wrap")


def flat_field(a, s):
    """Remove broad light and dark areas so that the tile does not read as a repeat."""
    return a / np.maximum(blur(a, s), 1e-3) * a.mean((0, 1))


def tint(lum, colour, contrast=1.0):
    lum = 1 + (lum / lum.mean() - 1) * contrast
    return np.clip(lum[..., None] * np.array(colour, np.float32) / 255, 0, 1)


def normal_from(height, strength):
    dy, dx = np.gradient(np.pad(height, 1, mode="wrap"))
    dx, dy = dx[1:-1, 1:-1] * strength, dy[1:-1, 1:-1] * strength
    n = np.stack([-dx, dy, np.ones_like(dx)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * .5 + .5


def soften(n, k):
    v = (n * 2 - 1) * np.array([k, k, 1], np.float32)
    return v / np.linalg.norm(v, axis=-1, keepdims=True) * .5 + .5


def noise(size, cells, seed, octaves=4):
    rng, out, amp = np.random.default_rng(seed), np.zeros((size, size), np.float32), 1.0
    for o in range(octaves):
        c = cells * 2 ** o
        if c > size // 2:
            break
        g = rng.random((c, c)).astype(np.float32)
        big = ndi.zoom(np.pad(g, 3, mode="wrap"), size / c, order=3, mode="grid-wrap", grid_mode=True)
        p = 3 * size // c
        out += big[p:p + size, p:p + size] * amp
        amp *= .5
    out -= out.min()
    return out / out.max()


def worley(size, n, seed):
    """Tileable cell pattern: distance to border (0 at the border) and cell id."""
    rng = np.random.default_rng(seed)
    p = rng.random((n, 2)) * size
    pts = np.concatenate([p + [i * size, j * size] for i in (-1, 0, 1) for j in (-1, 0, 1)])
    from scipy.spatial import cKDTree
    yy, xx = np.mgrid[0:size, 0:size]
    warp = [(noise(size, 6, seed + k) - .5) * size * .07 for k in (1, 2)]
    d, i = cKDTree(pts).query(np.stack([yy + warp[0], xx + warp[1]], -1).reshape(-1, 2), k=2)
    return (d[:, 1] - d[:, 0]).reshape(size, size).astype(np.float32) / size, i[:, 0].reshape(size, size) % n


def save(name, albedo, normal, ao, rough, metal):
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    s = albedo.shape[0]
    full = lambda v: np.broadcast_to(np.asarray(v, np.float32), (s, s))
    for f, a, q in (("albedo", albedo, 88), ("normal", normal, 90), ("orm", np.stack([full(ao), full(rough), full(metal)], -1), 86)):
        Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(d / f"{f}.jpg", quality=q, subsampling=0 if f == "normal" else 2)
    print(name, s)


def paint(name, size, colour, src, chips, flip=False, stripes=None, rough=.42):
    """Enamel over steel: chips come from the scanned source, colour is ours."""
    alb, nor, ao, rgh, met = source(src, size)
    if src == "PaintedMetal004":
        paintmask = np.clip((alb[..., 0] - alb[..., 1]) * 2.2, 0, 1)
    else:
        paintmask = np.clip((grey(alb) - .62) * 6, 0, 1) * np.clip(1 - (alb[..., 0] - alb[..., 2]) * 3, 0, 1)
    # Keep only the heart of each chip; edge wear is the shader's job.
    chip = np.clip((blur(1 - paintmask, size / 700) - chips) * 5, 0, 1)
    if flip:
        chip, nor = np.rot90(chip), np.rot90(nor)
        nor = np.stack([1 - nor[..., 1], nor[..., 0], nor[..., 2]], -1)
    grime = noise(size, 5, 7, 6)
    streak = ndi.gaussian_filter(noise(size, 64, 9, 4), (size / 14, 1.2), mode="wrap")
    streak = (streak - streak.min()) / np.ptp(streak)
    lum = .86 + .16 * grime + .10 * (streak - .5)
    base = np.array(colour, np.float32) / 255
    if stripes is not None:
        yy, xx = np.mgrid[0:size, 0:size] / size
        u = ((xx + yy) * 4) % 1
        k = np.clip((np.abs(u - .5) - .25) * size / 8 + .5, 0, 1)[..., None]
        base = base * k + np.array(stripes, np.float32) / 255 * (1 - k)
    col = lum[..., None] * base
    # A little yellowing and dirt in the hollows.
    col *= 1 - (np.clip(grime - .62, 0, 1) * .8)[..., None] * np.array([.5, .62, .8])
    steel = tint(.8 + .4 * noise(size, 24, 3, 5), (92, 82, 74))
    rim = np.clip(blur(chip, size / 500) * 2, 0, 1) * (1 - chip)
    col = col * (1 - rim[..., None] * .35)
    col = col * (1 - chip[..., None]) + steel * chip[..., None]
    r = rough + .22 * (grime - .4) + .1 * streak
    save(name, col, soften(nor, .8), 1 - rim * .3, r * (1 - chip) + .55 * chip, chip * .85)


def build(want):
    def concrete():
        a, n, ao, r, m = source("concrete_wall_007", 2048)
        a = flat_field(a, 260)
        g = grey(a)
        col = tint(g, (134, 131, 123), 1.15) * .75 + a * .25 * (.5 / a.mean())
        save("mat_concrete", col, n, ao, np.clip(r * .95 + .03, .5, 1), 0)

    def bare():
        a, n, ao, r, m = source("Metal038", 1024)
        g = grey(flat_field(a, 120)) * (.8 + .4 * noise(1024, 6, 5, 6))
        save("mat_steel_bare", tint(g, (126, 124, 119), 1.4), n, ao, np.clip(r + .12, 0, 1), .6)

    def grating():
        a, n, ao, r, m = source("Metal038", 1024)
        rust = source("Rust006", 1024)[0]
        k = np.clip((noise(1024, 9, 11, 6) - .52) * 5, 0, 1)[..., None]
        col = tint(grey(a) * (.75 + .5 * noise(1024, 12, 5, 6)), (96, 97, 94), 1.3) * (1 - k) + rust * .75 * k
        save("mat_grating", col, n, ao, .5 + .3 * k[..., 0], .6 - .5 * k[..., 0])

    def rust():
        a, n, ao, r, m = source("Rust006", 2048)
        a = flat_field(a, 300)
        save("mat_rust", np.clip(a * [.86, .92, 1.0], 0, 1), n, ao, np.clip(r, .6, 1), np.clip(m * .3, 0, .3))

    def brass():
        a, n, ao, r, m = source("Metal007", 1024)
        g = grey(flat_field(a, 120))
        t = np.clip((noise(1024, 8, 21, 6) - .5) * 3, 0, 1)
        save("mat_brass", tint(g, (176, 134, 66), 1.5) * (1 - .55 * t[..., None]), n, ao, .34 + .34 * t, .95 - .25 * t)

    def tread():
        a, n, ao, r, m = source("DiamondPlate008C", 2048)
        g = grey(flat_field(a, 300)) * (.8 + .4 * noise(2048, 5, 31, 6))
        save("mat_steel_tread", tint(g, (98, 98, 95), 1.3), n, ao, np.clip(r + .1, .3, 1), .55)

    def rubber():
        a, n, ao, r, m = source("Rubber004", 1024)
        save("mat_rubber", tint(grey(a), (38, 37, 37), 1), n, ao, r, 0)

    def timber():
        a, n, ao, r, m = source("rough_wood", 2048)
        save("mat_timber", np.clip(flat_field(a, 400) * [.92, .86, .78], 0, 1), n, ao, r, 0)

    def rock():
        a, n, ao, r, m = source("Rock030", 2048)
        a = flat_field(a, 260)
        save("mat_rock", tint(grey(a), (92, 88, 82), 1.2) * .6 + a * .4 * .8, n, ao, np.clip(r, .55, 1), 0)

    def fabric():
        a, n, ao, r, m = source("Fabric030", 1024)
        g = grey(a) * (.8 + .4 * noise(1024, 6, 41, 5))
        save("mat_fabric", tint(g, (108, 106, 86), 1.2), n, ao, np.clip(r, .8, 1), 0)

    def bone():
        a, n, ao, r, m = source("concrete_wall_003", 2048)
        g = grey(flat_field(a, 160))
        col = tint(g, (206, 198, 178), .8)
        col = col * (1 - .25 * np.clip(noise(2048, 6, 51, 5) - .5, 0, 1)[..., None] * np.array([.6, .9, 1.4]))
        save("mat_bone", col, n, ao, np.clip(r * .8, .4, .9), 0)

    def flesh():  # parasite growth: veined, wet, amber brown
        s = 1024
        d, i = worley(s, 70, 5)
        d2, _ = worley(s, 500, 6)
        vein = np.exp(-(d / .008) ** 2)
        fine = np.exp(-(d2 / .0035) ** 2)
        h = np.sqrt(np.clip(d * 22, 0, 1)) * .8 - fine * .1 + noise(s, 24, 8, 4) * .15
        n = noise(s, 5, 9, 5)
        col = np.array([.40, .17, .09]) * (.6 + .8 * n[..., None])
        col = col * (1 - vein[..., None] * .55) + np.array([.30, .05, .06]) * vein[..., None] * .55 + fine[..., None] * np.array([.12, .05, .02])
        save("mat_growth", col, normal_from(h, s / 60), .55 + .45 * np.clip(d * 40, 0, 1), .28 + .2 * n, 0)

    def amber():
        s = 1024
        d, _ = worley(s, 40, 15)
        d2, _ = worley(s, 260, 16)
        vein = np.maximum(np.exp(-(d / .007) ** 2), .6 * np.exp(-(d2 / .003) ** 2))
        n = noise(s, 4, 19, 6)
        col = np.array([.86, .42, .08]) * (.55 + .7 * n[..., None])
        col = col * (1 - vein[..., None] * .8) + np.array([.28, .04, .02]) * vein[..., None] * .8
        save("mat_amber", col, normal_from(-vein * .5 + n * .3, s / 130), 1, .16 + .15 * n, 0)

    def tile():  # 16 glazed tiles per 2 m: crazed, chipped at the edges, dirt in the grout
        s, n = 2048, 16
        c = s // n
        yy, xx = np.mgrid[0:s, 0:s]
        iy, ix = yy // c, xx // c
        rng = np.random.default_rng(77)
        per = lambda: rng.random((n, n)).astype(np.float32)[iy, ix]
        u, v = (xx % c + .5) / c - .5, (yy % c + .5) / c - .5
        edge = .5 - np.maximum(np.abs(u), np.abs(v))  # distance to the tile edge in tile widths
        fine, broad = noise(s, 40, 71, 5), noise(s, 5, 72, 6)
        bite = np.where(per() > .86, .11, .0) * np.clip(noise(s, 26, 73, 4) - .5, 0, 1) * 3.2  # a few tiles have bitten edges
        grout = np.clip((.022 - edge) * c / 1.6 + .5, 0, 1)
        chip = np.clip((bite + .022 - edge + (fine - .5) * .02) * c / 2.5, 0, 1) * (1 - grout)
        d, _ = worley(s, 260, 74)
        cracked = per() > .92
        crack = np.exp(-(d / .0011) ** 2) * cracked * (1 - grout)
        craze = np.exp(-(worley(s, 2600, 75)[0] / .0007) ** 2) * (per() > .7) * (1 - grout)
        pillow = np.clip((edge - .02) / .07, 0, 1) ** .5
        streak = ndi.gaussian_filter(noise(s, 64, 76, 4), (s / 18, 1.5), mode="wrap")
        streak = np.clip((streak - streak.min()) / np.ptp(streak) * 2 - 1.05, 0, 1)
        hue = per()
        glaze = np.array([.87, .875, .84]) * (.92 + .08 * per())[..., None] * (1 - np.array([.0, .01, .045]) * hue[..., None])
        dirt = np.clip(.12 * broad + .5 * np.exp(-edge / .04) * (.4 + .8 * broad) + .5 * streak, 0, .85)
        col = glaze * (1 - dirt[..., None] * np.array([.42, .52, .68]))
        col *= 1 - (.5 * crack + .16 * craze)[..., None] * np.array([.8, .95, 1.1])
        body = np.array([.50, .40, .31]) * (.7 + .5 * fine)[..., None]
        col = col * (1 - chip[..., None]) + body * chip[..., None]
        col = col * (1 - grout[..., None]) + np.array([.27, .25, .21]) * (.6 + .7 * fine)[..., None] * grout[..., None]
        tilt = ((per() - .5) * u + (per() - .5) * v) * .5
        h = (pillow * .6 + tilt) * (1 - grout) * (1 - chip) + chip * (.15 + .2 * fine) - crack * .15 + noise(s, 48, 78, 2) * .05
        rough = (.16 + .3 * dirt + .1 * broad) * (1 - grout) + .9 * grout
        save("mat_tile", col, normal_from(blur(h, 1.2), 9), 1 - .5 * grout, rough * (1 - chip) + .85 * chip, 0)

    jobs = dict(
        mat_tile=tile,
        mat_concrete=concrete, mat_steel_bare=bare, mat_grating=grating, mat_rust=rust, mat_brass=brass, mat_steel_tread=tread,
        mat_rubber=rubber, mat_timber=timber, mat_rock=rock, mat_fabric=fabric, mat_bone=bone, mat_growth=flesh, mat_amber=amber,
        mat_steel_painted_teal=lambda: paint("mat_steel_painted_teal", 2048, (80, 119, 120), "PaintedMetal004", .68),
        mat_steel_painted_cream=lambda: paint("mat_steel_painted_cream", 2048, (198, 188, 158), "PaintedMetal012", .93),
        mat_steel_painted_red=lambda: paint("mat_steel_painted_red", 1024, (146, 40, 30), "PaintedMetal004", .55, True),
        mat_steel_painted_grey=lambda: paint("mat_steel_painted_grey", 1024, (96, 104, 104), "PaintedMetal012", .9, True),
        mat_hazard=lambda: paint("mat_hazard", 1024, (206, 150, 28), "PaintedMetal004", .5, True, (34, 32, 30)),
        mat_sign=lambda: paint("mat_sign", 1024, (222, 216, 200), "PaintedMetal004", .72, True),
    )
    for k, f in jobs.items():
        if not want or k in want:
            f()


fetch()
build(sys.argv[2:])
