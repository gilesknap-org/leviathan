"""Original textures: noise, flesh, caustics, ripples, meshes, decals, signs and posters. Usage: textures.py [group...]"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage
from scipy.spatial import cKDTree

OUT = Path(__file__).resolve().parents[2] / "game/world/textures"
NOTO = "/usr/share/fonts/truetype/noto/"
BOLD, HEAVY, PLAIN = NOTO + "NotoSansDisplay-CondensedBold.ttf", NOTO + "NotoSansDisplay-CondensedBlack.ttf", NOTO + "NotoSansDisplay-Condensed.ttf"
MONO = "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf"


def save(path, arr, quality=88):
    p = OUT / path
    p.parent.mkdir(parents=True, exist_ok=True)
    im = arr if isinstance(arr, Image.Image) else Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8))
    im.save(p, quality=quality, exact=True)


def fbm(n, power, seed, lo=1, hi=None):
    """Tileable noise from filtered white noise, 0 to 1."""
    rng = np.random.default_rng(seed)
    f = np.hypot(*np.meshgrid(np.fft.fftfreq(n) * n, np.fft.fftfreq(n) * n, indexing="ij"))
    amp = np.where(f >= lo, 1 / np.maximum(f, 1) ** power, 0)
    if hi:
        amp = np.where(f <= hi, amp, 0)
    a = np.fft.ifft2(np.fft.fft2(rng.normal(size=(n, n))) * amp).real
    a = (a - a.mean()) / a.std()
    return np.clip(a * 0.2 + 0.5, 0, 1)


def worley(n, count, seed, warp=None):
    rng = np.random.default_rng(seed)
    tree = cKDTree(rng.random((count, 2)), boxsize=1.0)
    g = np.stack(np.meshgrid(np.arange(n) / n, np.arange(n) / n, indexing="ij"), -1)
    if warp is not None:
        g = g + warp
    d, _ = tree.query(np.mod(g, 1.0).reshape(-1, 2), k=2)
    d *= math.sqrt(count)
    return d[:, 0].reshape(n, n), d[:, 1].reshape(n, n)


def normal(h, strength):
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(gx * gx + gy * gy + 1)
    return -gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5


def base():
    n = 256
    save("noise/noise.webp", np.dstack([fbm(n, 1.4, 1), fbm(n, 1.0, 2, 4), fbm(n, 1.8, 3), 1 - np.clip(worley(n, 40, 4)[0], 0, 1)]), 95)
    # Flesh: smooth lobes, a net of veins at two sizes, wet pores
    n = 1024
    warp = np.dstack([fbm(n, 2, 5) - 0.5, fbm(n, 2, 6) - 0.5]) * 0.12
    a1, a2 = worley(n, 26, 7, warp); b1, b2 = worley(n, 190, 8, warp * 0.6)
    big = np.exp(-((a2 - a1) * 7) ** 2); small = np.exp(-((b2 - b1) * 6) ** 2) * (0.4 + 0.6 * fbm(n, 1.6, 9))
    lobes = 1 - np.clip(b1, 0, 1) ** 2
    grain = fbm(n, 1.0, 10, 8)
    h = 0.45 * lobes + 0.55 * big + 0.28 * small + 0.12 * grain
    h = (h - h.min()) / (h.max() - h.min())
    pale, meat, vein = np.array([0.72, 0.50, 0.44]), np.array([0.52, 0.20, 0.17]), np.array([0.24, 0.05, 0.09])
    t = np.clip(0.55 * lobes + 0.7 * (fbm(n, 1.8, 11) - 0.35), 0, 1)[..., None]
    c = meat + (pale - meat) * t
    c = c + (vein - c) * (np.clip(big * 0.75 + small * 0.55, 0, 0.9))[..., None]
    c *= (0.85 + 0.3 * grain)[..., None]
    save("flesh/albedo.webp", c)
    nx, ny = normal(ndimage.gaussian_filter(h, 1, mode="wrap"), 22)
    save("flesh/nrh.webp", np.dstack([nx, ny, np.clip(0.32 + 0.3 * grain - 0.12 * big, 0, 1), np.clip(big * 0.8 + small * 0.5, 0, 1)]), 92)
    # Caustics
    n = 512
    warp = np.dstack([fbm(n, 2, 12) - 0.5, fbm(n, 2, 13) - 0.5]) * 0.3
    a, b = worley(n, 30, 14, warp); c1, c2 = worley(n, 30, 15, warp)
    save("noise/caustics.webp", np.clip(np.exp(-(b - a) * 9) * 0.8 + np.exp(-(c2 - c1) * 9) * 0.8, 0, 1) ** 1.6)
    # Water normals: two octaves of ripples in rg, foam in b
    h = fbm(n, 1.6, 16, 3, 60); nx, ny = normal(h, 14)
    f1, _ = worley(n, 420, 17, warp * 0.3)
    save("noise/water.webp", np.dstack([nx, ny, np.clip(f1 * 1.2 - 0.1, 0, 1) * (0.4 + 0.6 * fbm(n, 1.2, 18))]), 94)
    # Grating and chain link, alpha cut
    n = 128
    g = np.zeros((n, n, 4)); y, x = np.mgrid[0:n, 0:n]
    bar = (x % 32 < 6) | (y % 64 < 7); g[..., :3] = 0.32; g[..., 3] = bar
    save("noise/grate.png", g)
    d = np.minimum(np.abs((x + y) % n - n / 2), np.abs((x - y) % n - n / 2)); g[..., :3] = 0.55; g[..., 3] = np.clip(1.6 - np.abs(d - 0) / 5, 0, 1)
    save("noise/wire.png", g)
    # Soft dot for particles, wispy card for fog and shafts
    n = 128; y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]; r = np.hypot(x, y); g = np.ones((n, n, 4)); g[..., 3] = np.clip(1 - r, 0, 1) ** 2
    save("noise/dot.png", g)
    g = np.ones((256, 256, 4)); y, x = np.mgrid[-1:1:256j, -1:1:256j]; g[..., 3] = np.clip(1 - np.hypot(x, y), 0, 1) ** 1.2 * np.clip(fbm(256, 1.7, 21) * 1.9 - 0.45, 0, 1)
    save("noise/wisp.png", g)


def splat(n, seed, drops, spread, streak=(1, 1), core=0.18):
    rng = np.random.default_rng(seed); s = np.full((n, n), 1.0); y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]
    w = (fbm(n, 1.5, seed) - 0.5) * 0.35
    f = np.zeros((n, n))
    f = np.maximum(f, 1.2 - np.hypot(x * streak[0], y * streak[1]) / core + w * 4)
    for _ in range(drops):
        a = rng.uniform(0, 2 * math.pi); d = abs(rng.normal(0, spread)) + core * 0.6; r = rng.uniform(0.008, 0.06) * (1 - min(d, 0.95) * 0.7); px, py = d * math.cos(a), d * math.sin(a)
        u, v = (x - px) * math.cos(a) + (y - py) * math.sin(a), -(x - px) * math.sin(a) + (y - py) * math.cos(a)
        f = np.maximum(f, 1.2 - np.hypot(u / (r * rng.uniform(1.0, 2.6)), v / r) + w * 2)
    return np.clip(f * 2.5, 0, 1)


def decal(name, alpha, colour, thick=None):
    h, w = alpha.shape; c = np.ones((h, w, 4)); c[..., :3] = np.array(colour) * (0.7 + 0.6 * fbm(max(h, w), 1.3, 3)[:h, :w])[..., None]; c[..., 3] = alpha
    save(f"decals/{name}.webp", c, 86)


def rough_text(size, lines, seed, width, font=PLAIN, chalk=0.5):
    """Hand-lettered marks: jittered letters broken up by grain. lines: (x, y, height, text)."""
    rng = np.random.default_rng(seed); im = Image.new("L", size, 0)
    for x, y, h, text in lines:
        f = ImageFont.truetype(font, h)
        for ch in text:
            w = f.getlength(ch); t = Image.new("L", (int(h * 1.6), int(h * 1.8)), 0)
            ImageDraw.Draw(t).text((h * 0.3, h * 0.1), ch, font=f, fill=255, stroke_width=width, stroke_fill=255)
            t = t.rotate(rng.uniform(-7, 7), resample=Image.BICUBIC); im.paste(255, (int(x - h * 0.3), int(y - h * 0.1 + rng.uniform(-0.05, 0.05) * h)), t); x += w * rng.uniform(1.0, 1.14)
    a = np.asarray(im) / 255.0; n = max(size); g = fbm(n if n % 2 == 0 else n + 1, 0.8, seed, 10)[:size[1], :size[0]]
    return np.clip(a * 1.4 - (g > 1 - chalk * 0.75) * 0.8, 0, 1)


def tally(n, seed, groups, across=5):
    rng = np.random.default_rng(seed); im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im); s = n / (across + 0.6)
    for g in range(groups):
        gx, gy = (g % across + 0.4) * s, (g // across + 0.35) * s
        for k in range(4):
            x = gx + k * s * 0.17 + rng.uniform(-2, 2); d.line([(x, gy + rng.uniform(-4, 4)), (x + rng.uniform(-5, 5), gy + s * 0.68 + rng.uniform(-6, 6))], fill=255, width=int(rng.uniform(2, 5)))
        d.line([(gx - s * 0.1, gy + s * 0.5), (gx + s * 0.66, gy + s * 0.14)], fill=255, width=int(rng.uniform(2, 5)))
    return np.clip(np.asarray(im.filter(ImageFilter.GaussianBlur(0.7))) / 255.0 * 1.5 - (fbm(n, 0.8, seed, 10) > 0.72) * 0.7, 0, 1)


def decals():
    Image.new("RGB", (8, 8), (255, 40, 0)).save(OUT / "decals/wet_orm.png")
    blood = (0.16, 0.012, 0.01)
    decal("blood_pool", splat(512, 41, 18, 0.35, core=0.62), blood); decal("blood_splat", splat(512, 42, 120, 0.42), blood); decal("blood_spray", splat(512, 43, 220, 0.5, (1, 1), 0.05), blood)
    n = 512; y, x = np.mgrid[-1:1:n * 1j, -1:1:n * 1j]; streaks = fbm(n, 1.4, 44); streaks = ndimage.gaussian_filter1d(streaks, 60, axis=0, mode="wrap"); streaks = (streaks - streaks.min()) / np.ptp(streaks)
    decal("blood_drag", np.clip((0.52 - np.abs(x + 0.08 * np.sin(y * 3))) * 5, 0, 1) * np.clip(streaks * 2.4 - 0.7, 0, 1) * np.clip((1 - np.abs(y)) * 4, 0, 1), blood)
    decal("blood_drip", np.clip(np.clip((ndimage.gaussian_filter1d(fbm(n, 0.7, 45, 5), 90, axis=0, mode="nearest") - 0.5) * 14, 0, 1) * np.clip(1.3 - (y + 1) * (0.7 + 1.5 * fbm(n, 1.2, 46)[0][None, :]), 0, 1) * np.clip((1 - np.abs(x)) * 5, 0, 1) * np.clip((y + 1) * 9, 0, 1), 0, 1), blood)
    im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im); d.ellipse((190, 230, 330, 390), fill=255)
    for a, l in ((-62, 0), (-28, 150), (-9, 175), (10, 168), (30, 135)):
        t = math.radians(a if a > -60 else -78); px, py = 260 + 70 * math.sin(t), 300 - 60 * math.cos(t); l = l or 105; d.line([(px, py), (px + l * math.sin(t), py - l * math.cos(t))], fill=255, width=36); d.ellipse((px + l * math.sin(t) - 19, py - l * math.cos(t) - 19, px + l * math.sin(t) + 19, py - l * math.cos(t) + 19), fill=255)
    hand = np.asarray(im.filter(ImageFilter.GaussianBlur(3))) / 255.0; smear = np.maximum(hand, ndimage.uniform_filter1d(hand, 160, axis=0, origin=-79) * 0.9)
    decal("blood_hand", np.clip(smear * (0.35 + 1.1 * fbm(n, 1.0, 47)) - 0.12, 0, 1), blood)
    r = np.hypot(x, y); decal("scorch", np.clip(1.1 - r * 1.15 + (fbm(n, 1.4, 48) - 0.5) * 0.7, 0, 1) ** 1.3 * 0.95, (0.015, 0.013, 0.012))
    decal("stain", np.clip(1.0 - r + (fbm(n, 1.5, 49) - 0.5) * 0.9, 0, 1) * 0.65, (0.09, 0.07, 0.045)); decal("rust_run", np.clip((ndimage.gaussian_filter1d(fbm(n, 0.8, 50, 3), 80, axis=0, mode="nearest") - 0.47) * 9, 0, 1) * np.clip(1.1 - (y + 1) / 1.7, 0, 1) * np.clip((1 - np.abs(x)) * 3, 0, 1) * 0.8, (0.24, 0.10, 0.04))
    # Where feet go, along the picture's height: scuffed grey, threadbare at the sides; and what the mop pushed to the wall, thick at the top
    scuff = ndimage.gaussian_filter1d(fbm(n, 1.0, 61, 6), 40, axis=0, mode="wrap"); scuff = (scuff - scuff.min()) / np.ptp(scuff); ends = np.clip((1 - np.abs(y)) * 3, 0, 1)
    decal("worn", np.clip(1.15 - np.abs(x + 0.10 * np.sin(y * 2.3)) * 1.35 + (fbm(n, 1.4, 62) - 0.5) * 1.1, 0, 1) * (0.35 + 0.65 * scuff) * ends * 0.62, (0.27, 0.25, 0.215))
    pool = 0.98 - np.hypot(x * 1.08, y * 1.05) + (fbm(n, 1.6, 65) - 0.5) * 1.1 - np.clip(np.maximum(np.abs(x), np.abs(y)) - 0.72, 0, 1) * 4.5
    decal("puddle", np.clip(pool * 9, 0, 1) * 0.80, (0.020, 0.026, 0.028))
    drift = (y + 1) / 2 + (fbm(n, 1.3, 63) - 0.5) * 0.55 + (fbm(n, 0.7, 64, 6) - 0.5) * 0.25
    decal("edge_dirt", np.clip(1.0 - drift * 1.55, 0, 1) ** 1.3 * np.clip((1 - np.abs(x)) * 7, 0, 1) * 0.85, (0.075, 0.060, 0.042))
    # What a fall of masonry powders the floor with: thick under the heap, thinning out in tongues and specks
    fall = 1.12 - np.hypot(x, y) * 1.25 + (fbm(n, 1.5, 66) - 0.5) * 0.75; speck = fbm(n, 0.25, 67, 6); speck = (speck - speck.min()) / np.ptp(speck)
    decal("dust_fall", np.clip(np.clip(fall, 0, 1) ** 0.9 * 1.25 + np.clip(fall + 0.30, 0, 1) * np.clip((speck - 0.62) * 9, 0, 1) * 0.8, 0, 1) * np.clip((1 - np.hypot(x, y)) * 6, 0, 1) * 0.92, (0.36, 0.35, 0.33))
    im = Image.new("L", (n, n), 0); d = ImageDraw.Draw(im); rng = np.random.default_rng(51)
    for k in range(4):
        x0 = 130 + k * 70; p = [(x0 + 30 * math.sin(t * 2.4 + 0.3) + rng.uniform(-3, 3) + t * 70, 30 + t * 440) for t in np.linspace(0, 1, 24)]
        for i, (a, b) in enumerate(zip(p, p[1:])):
            d.line([a, b], fill=255, width=int(14 * math.sin(math.pi * (i + 1) / 24) + 2))
    decal("claw", np.asarray(im.filter(ImageFilter.GaussianBlur(1.5))) / 255.0, (0.05, 0.045, 0.04))
    pale = (0.72, 0.70, 0.66)
    decal("tally", tally(512, 52, 25), pale); decal("tally_many", tally(1024, 53, 95, 10), pale)
    decal("chalk_nine", rough_text((512, 512), [(60, 60, 120, "9 9 9 9"), (60, 200, 120, "9 9 9 8.9"), (60, 340, 120, "9 9 9 9")], 54, 1), pale)
    decal("chalk_warm", rough_text((512, 512), [(40, 130, 110, "still"), (40, 260, 130, "warm?")], 55, 1), pale)
    decal("chalk_count", rough_text((1024, 1024), [(50, 90, 90, "it never stops"), (50, 240, 90, "it never speeds up"), (50, 390, 90, "it never slows down"), (50, 640, 150, "PUMPS DO"), ], 56, 1), pale)
    decal("chalk_arrow", rough_text((512, 512), [(70, 60, 300, "\u2192")], 57, 3, "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 0.4), (0.85, 0.35, 0.05))
    decal("paint_keepout", rough_text((1024, 512), [(60, 40, 180, "THEY LEARN"), (60, 250, 180, "DOORS")], 58, 4, HEAVY, 0.35), (0.35, 0.02, 0.02))
    decal("chalk_lights", rough_text((1024, 512), [(50, 60, 130, "KEEP THE"), (50, 220, 130, "LIGHTS ON")], 59, 1), pale)
    decal("chalk_shore", rough_text((512, 512), [(50, 70, 100, "Mar"), (50, 190, 100, "Apr"), (50, 310, 100, "May ?!")], 60, 1), pale)
    decal("chalk_goodnight", rough_text((512, 512), [(40, 60, 84, "say hello"), (40, 180, 84, "to the wall"), (40, 320, 84, "it says it back")], 61, 0), pale)


CREAM, TEAL, ORANGE, INK, RED, MUSTARD = (232, 222, 196), (30, 84, 88), (206, 92, 34), (28, 30, 32), (168, 36, 28), (214, 160, 52)


def text(d, xy, s, size, fill, font=BOLD, anchor="mm", width=None):
    f = ImageFont.truetype(font, size)
    while width and d.textlength(s, font=f) > width:
        size -= 2; f = ImageFont.truetype(font, size)
    d.text(xy, s, font=f, fill=fill, anchor=anchor)


def logo(d, x, y, r, a=ORANGE, b=CREAM):
    d.ellipse((x - r, y - r, x + r, y + r), fill=a); d.polygon([(x - r * 0.62, y - r * 0.42), (x + r * 0.62, y - r * 0.42), (x, y + r * 0.72)], fill=b); d.polygon([(x - r * 0.3, y - r * 0.42), (x + r * 0.3, y - r * 0.42), (x, y + r * 0.18)], fill=a)


def age(im, seed, amount=0.5):
    a = np.asarray(im.convert("RGB")) / 255.0; h, w = a.shape[:2]; n = max(w, h); g, s = fbm(n, 1.5, seed)[:h, :w], fbm(n, 0.8, seed + 1, 6)[:h, :w]
    a = a * (0.72 + 0.45 * g)[..., None]; dirt = np.clip((g - 0.55) * 3, 0, 1)[..., None] * amount; a = a * (1 - dirt) + np.array([0.13, 0.10, 0.07]) * dirt
    chip = (s > 0.80)[..., None] * amount; return Image.fromarray((np.clip(a * (1 - chip) + 0.22 * chip, 0, 1) * 255).astype(np.uint8))


def plate(name, w, h, bg, fn, seed=1, amount=0.45):
    im = Image.new("RGB", (w * 2, h * 2), bg); fn(ImageDraw.Draw(im), w * 2, h * 2); save(f"signs/{name}.webp", age(im.resize((w, h), Image.LANCZOS), seed, amount), 86)


def arrow_sign(name, rows, bg=TEAL, seed=1):
    def f(d, w, h):
        d.rectangle((10, 10, w - 10, h - 10), outline=CREAM, width=6); k = (h - 40) / len(rows)
        for i, (arrow, s) in enumerate(rows):
            y = 20 + k * (i + 0.5); text(d, (90 if arrow in "<^v" else w - 90, y), {"<": "\u2190", ">": "\u2192", "^": "\u2191", "v": "\u2193"}[arrow], int(k * 0.8), MUSTARD, "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf")
            text(d, (170, y) if arrow in "<^v" else (w - 170, y), s, int(k * 0.62), CREAM, BOLD, "lm" if arrow in "<^v" else "rm", w - 220)
    plate(name, 512, 64 * len(rows) + 20, bg, f, seed)


def signs():
    def halden(d, w, h):
        logo(d, h * 0.5, h * 0.5, h * 0.36); text(d, (h * 0.98, h * 0.38), "HALDEN DEEP", int(h * 0.42), CREAM, HEAVY, "lm", w - h * 1.05); text(d, (h, h * 0.74), "WE GO FURTHER DOWN", int(h * 0.17), MUSTARD, BOLD, "lm", w - h * 1.1)
    plate("sign_halden", 1024, 256, TEAL, halden, 2)
    plate("sign_station", 1024, 200, INK, lambda d, w, h: (text(d, (w / 2, h * 0.5), "STATION NINE", int(h * 0.8), CREAM, HEAVY, width=w * 0.92),), 3)
    arrow_sign("sign_hub", [("<", "DORMITORIES"), (">", "WORKSHOP  STORES"), ("^", "OVERLOOK  PUMP HALL"), ("v", "SERVICE TUNNEL")], seed=4)
    arrow_sign("sign_canteen", [("^", "CANTEEN")], seed=5); arrow_sign("sign_dorms", [("<", "DORMITORIES")], seed=6); arrow_sign("sign_workshop", [(">", "WORKSHOP")], ORANGE, 7); arrow_sign("sign_service", [("v", "SERVICE TUNNEL")], INK, 8); arrow_sign("sign_overlook", [("^", "SHAFT OVERLOOK"), (">", "PUMP HALL")], seed=9); arrow_sign("sign_shaft", [("v", "UPPER SHAFT  LIFT")], ORANGE, 10); arrow_sign("sign_muster", [("<", "MUSTER POINT")], (20, 110, 60), 11); arrow_sign("sign_firstaid", [("<", "FIRST AID")], (20, 110, 60), 12)
    def days(d, w, h):
        d.rectangle((0, 0, w, h * 0.2), fill=ORANGE); text(d, (w / 2, h * 0.1), "SAFETY IS A JOURNEY!", int(h * 0.13), CREAM, HEAVY, width=w * 0.92); d.rectangle((w * 0.3, h * 0.28, w * 0.7, h * 0.66), fill=INK); text(d, (w / 2, h * 0.47), "152", int(h * 0.34), CREAM, HEAVY); text(d, (w / 2, h * 0.78), "DAYS SINCE LAST INCIDENT", int(h * 0.09), INK, BOLD, width=w * 0.9); text(d, (w / 2, h * 0.9), "previous best: 3", int(h * 0.06), RED, PLAIN)
    plate("sign_days", 512, 512, CREAM, days, 13)
    def survey(d, w, h):
        d.rectangle((0, 0, w, h * 0.24), fill=RED); text(d, (w / 2, h * 0.12), "SURVEY DATUM", int(h * 0.18), CREAM); text(d, (w / 2, h * 0.42), "SHORELINE 0.0 m", int(h * 0.19), INK); text(d, (w / 2, h * 0.65), "DO NOT MOVE", int(h * 0.18), INK); text(d, (w / 2, h * 0.86), "we didn't", int(h * 0.15), (40, 60, 150), PLAIN)
    plate("sign_survey", 384, 256, CREAM, survey, 14)
    def warm(d, w, h):
        d.rectangle((14, 14, w - 14, h - 14), outline=INK, width=8); text(d, (w / 2, h * 0.14), "NOTICE", int(h * 0.14), RED, HEAVY); text(d, (w / 2, h * 0.31), "THIS WALL IS WARM", int(h * 0.11), INK, HEAVY, width=w * 0.88)
        for i, s in enumerate(("Geothermal survey 11/B is under way.", "Warmth is normal and expected.", "Please do not lean, sleep or", "eat your lunch against it.")):
            text(d, (w / 2, h * (0.48 + i * 0.09)), s, int(h * 0.07), INK, PLAIN, width=w * 0.88)
        logo(d, w / 2, h * 0.88, h * 0.05)
    plate("sign_warm", 512, 512, MUSTARD, warm, 15)
    def pump4(d, w, h):
        text(d, (w / 2, h * 0.2), "ABOUT THAT THUMP", int(h * 0.15), CREAM, HEAVY, width=w * 0.92)
        for i, s in enumerate(("It is Pump Four, five levels down.", "It is meant to do that.", "Kindly stop ringing Maintenance.")):
            text(d, (w / 2, h * (0.43 + i * 0.13)), s, int(h * 0.09), CREAM, PLAIN, width=w * 0.9)
        text(d, (w / 2, h * 0.88), "H. Orme, Chief Engineer", int(h * 0.075), MUSTARD, PLAIN)
    plate("sign_pump4", 512, 384, TEAL, pump4, 16)
    def menu(d, w, h):
        d.rectangle((12, 12, w - 12, h - 12), outline=(120, 80, 40), width=16); text(d, (w / 2, h * 0.1), "TODAY", int(h * 0.09), MUSTARD, HEAVY)
        for i, s in enumerate(("Soup (green)", "Soup (other)", "Fish pie", "Not fish pie", "Tinned peaches, 1 each", "ONE EACH, DEV")):
            text(d, (w / 2, h * (0.25 + i * 0.105)), s, int(h * 0.075), CREAM, PLAIN, width=w * 0.86)
        text(d, (w / 2, h * 0.93), "Film night: Thursday", int(h * 0.05), (180, 200, 190), PLAIN)
    plate("sign_menu", 512, 640, (30, 34, 32), menu, 17, 0.25)
    def rota(d, w, h):
        text(d, (w / 2, h * 0.07), "SHIFT ROTA  WEEK 31", int(h * 0.075), INK, HEAVY); names = ["ABARA", "BECK", "CASTELL", "DEVLIN", "EKDAHL", "FINCH", "GRIEVE", "HOLT"]; rng = np.random.default_rng(3)
        for i, s in enumerate(names):
            y = h * (0.18 + i * 0.095); text(d, (w * 0.05, y), s, int(h * 0.055), INK, BOLD, "lm")
            for k in range(7):
                x = w * (0.36 + k * 0.088); d.rectangle((x, y - h * 0.035, x + w * 0.075, y + h * 0.035), outline=(120, 120, 120), width=2)
                if k < 7 - i * 0.7 or rng.random() < 0.2:
                    text(d, (x + w * 0.037, y), "DN"[rng.integers(2)], int(h * 0.05), INK, PLAIN)
                else:
                    d.line((x + 8, y - h * 0.025, x + w * 0.065, y + h * 0.025), fill=RED, width=6)
    plate("sign_rota", 640, 512, CREAM, rota, 18, 0.3)
    def poster(name, bg, head, sub, art, seed, fg=CREAM):
        def f(d, w, h):
            art(d, w, h); text(d, (w / 2, h * 0.1), head, int(h * 0.095), fg, HEAVY, width=w * 0.9); text(d, (w / 2, h * 0.91), sub, int(h * 0.045), fg, BOLD, width=w * 0.9); logo(d, w * 0.5, h * 0.975, h * 0.014)
        plate(name, 512, 720, bg, f, seed, 0.5)
    def amber(d, w, h):
        for r, c in ((0.36, (120, 34, 10)), (0.28, (190, 70, 16)), (0.17, (244, 150, 40))):
            d.polygon([(w / 2 + w * r * math.cos(a) * (1 + 0.18 * (i % 2)), h * 0.5 + w * r * math.sin(a) * (1 + 0.18 * (i % 2))) for i, a in enumerate(np.linspace(0, 2 * math.pi, 9)[:-1])], fill=c)
    poster("poster_amber", (40, 16, 12), "RED AMBER", "The warm heart of tomorrow", amber, 19)
    def down(d, w, h):
        for i in range(9):
            k = 1 - i / 10; d.ellipse((w / 2 - w * 0.42 * k, h * 0.48 - h * 0.3 * k, w / 2 + w * 0.42 * k, h * 0.48 + h * 0.3 * k), fill=tuple(int(a + (b - a) * i / 9) for a, b in zip((206, 92, 34), (20, 14, 16))))
        d.line((w / 2, h * 0.16, w / 2, h * 0.5), fill=CREAM, width=6); d.rectangle((w / 2 - 22, h * 0.47, w / 2 + 22, h * 0.53), fill=CREAM)
    poster("poster_down", TEAL, "LOOK DOWN!", "That is where the bonus is", down, 20)
    def smile(d, w, h):
        d.ellipse((w * 0.2, h * 0.24, w * 0.8, h * 0.24 + w * 0.6), fill=MUSTARD); d.pieslice((w * 0.16, h * 0.17, w * 0.84, h * 0.24 + w * 0.42), 180, 360, fill=CREAM); d.arc((w * 0.32, h * 0.38, w * 0.68, h * 0.6), 20, 160, fill=INK, width=14)
        for x in (0.38, 0.62):
            d.ellipse((w * x - 16, h * 0.44, w * x + 16, h * 0.44 + 44), fill=INK)
    poster("poster_sleep", (150, 52, 40), "SLEEPING BADLY?", "It is only the pumps. Ask for ear plugs!", smile, 21)
    def clock(d, w, h):
        d.ellipse((4, 4, w - 4, h - 4), fill=(236, 232, 220)); c = w / 2
        for i in range(12):
            a = i * math.pi / 6; d.line((c + c * 0.8 * math.sin(a), c - c * 0.8 * math.cos(a), c + c * 0.92 * math.sin(a), c - c * 0.92 * math.cos(a)), fill=INK, width=10)
        d.line((c, c, c + c * 0.45 * math.sin(3.3), c - c * 0.45 * math.cos(3.3)), fill=INK, width=16); d.line((c, c, c + c * 0.7 * math.sin(0.95), c - c * 0.7 * math.cos(0.95)), fill=INK, width=10)
    plate("sign_clock", 256, 256, INK, clock, 22, 0.2)
    def hazard(d, w, h):
        d.rectangle((0, 0, w, h * 0.3), fill=INK); text(d, (w / 2, h * 0.15), "DANGER", int(h * 0.24), MUSTARD, HEAVY); text(d, (w / 2, h * 0.5), "OPEN SHAFT", int(h * 0.2), INK, HEAVY); text(d, (w / 2, h * 0.76), "310 m. Hold the rail.", int(h * 0.12), INK, BOLD)
    plate("sign_shaftdanger", 512, 320, MUSTARD, hazard, 23)
    plate("sign_authorised", 512, 160, RED, lambda d, w, h: (text(d, (w / 2, h * 0.36), "AUTHORISED STAFF", int(h * 0.38), CREAM, HEAVY), text(d, (w / 2, h * 0.74), "You know who you are", int(h * 0.2), CREAM, PLAIN)), 24)
    def temple(d, w, h):
        text(d, (w / 2, h * 0.13), "HERITAGE FEATURE 1", int(h * 0.12), INK, HEAVY)
        for i, s in enumerate(("Arch of the First People, est. 4000 BC.", "Carved from a single piece of an", "unknown stone. Please do not drill it.", "Please do not drill it again.")):
            text(d, (w / 2, h * (0.33 + i * 0.13)), s, int(h * 0.085), INK, PLAIN, width=w * 0.9)
        logo(d, w / 2, h * 0.88, h * 0.06)
    plate("sign_arch", 512, 360, CREAM, temple, 25)
    def kettle(d, w, h):
        d.rectangle((14, 14, w - 14, h - 14), outline=MUSTARD, width=8); text(d, (w / 2, h * 0.36), "KETTLE'S ON", int(h * 0.46), CREAM, HEAVY, width=w * 0.88); text(d, (w / 2, h * 0.76), "Wipe your feet", int(h * 0.24), MUSTARD, PLAIN)
    plate("sign_kettle", 768, 236, (110, 38, 30), kettle, 26, 0.3)
    plate("sign_boiler", 640, 192, ORANGE, lambda d, w, h: (text(d, (w / 2, h * 0.52), "BOILER ROOM", int(h * 0.6), CREAM, HEAVY, width=w * 0.9),), 27)
    # Screens
    def screen(name, lines, colour=(90, 255, 170), size=(512, 384), big=30):
        im = Image.new("RGB", size, (3, 10, 8)); d = ImageDraw.Draw(im); f = ImageFont.truetype(MONO, big)
        for i, s in enumerate(lines):
            d.text((24, 22 + i * big * 1.32), s, font=f, fill=colour)
        a = np.asarray(im.filter(ImageFilter.GaussianBlur(3))).astype(float) * 0.7 + np.asarray(im); a[::3] *= 0.6; save(f"signs/{name}.webp", Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)))
    screen("screen", ["HALDEN DEEP  STN 09", "--------------------", "MAIN BUS      FAULT", "RESERVE       11 %", "PUMP 1        STOP", "PUMP 2        STOP", "PUMP 3        STOP", "PUMP 4        ----"])
    screen("screen_seismic", ["TREMOR LOG  INTERVAL", "02:14:09   9.0 s", "02:14:18   9.0 s", "02:14:27   9.0 s", "02:14:36   9.0 s", "SOURCE: PUMP 4 ?", "> _"], (255, 176, 70))
    im = Image.new("RGB", (256, 512), (20, 30, 40)); d = ImageDraw.Draw(im); rng = np.random.default_rng(8)
    for r in range(5):
        d.rectangle((0, 90 + r * 98, 256, 98 + r * 98), fill=(90, 100, 110))
        for k in range(5):
            if rng.random() < 0.6:
                c = [(230, 70, 50), (240, 190, 60), (90, 200, 150), (240, 240, 230)][rng.integers(4)]; d.rectangle((14 + k * 48, 26 + r * 98, 46 + k * 48, 90 + r * 98), fill=c)
    save("signs/screen_vending.webp", im)


if __name__ == "__main__":
    for g in sys.argv[1:] or ["base", "decals", "signs"]:
        globals()[g]()
