"""The photograph of the whole crew, forty-one of them, drawn: python photograph.py
Writes res://people/textures/crew.webp (needs Pillow and numpy)."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "game" / "people" / "textures"
W, H, S = 1024, 704, 2
R = np.random.default_rng(12)


def person(d, x, y, k, look):
    """x, y: middle of the face. k: head height in pixels. look: hat, beard, wide, glasses, tone, coat."""
    skin, coat = look["tone"], look["coat"]
    wide = look.get("wide", 1.0)
    d.polygon([(x - k * 1.25 * wide, y + k * 3.2), (x - k * 1.08 * wide, y + k * 1.05), (x - k * 0.45, y + k * 0.66), (x + k * 0.45, y + k * 0.66), (x + k * 1.08 * wide, y + k * 1.05), (x + k * 1.25 * wide, y + k * 3.2)], fill=coat)
    d.polygon([(x - k * 0.3, y + k * 0.62), (x, y + k * 1.15), (x + k * 0.3, y + k * 0.62)], fill=min(coat + 60, 225))
    if look.get("tie"):
        d.polygon([(x - k * 0.09, y + k * 0.75), (x + k * 0.09, y + k * 0.75), (x + k * 0.13, y + k * 1.7), (x - k * 0.13, y + k * 1.7)], fill=40)
    if look.get("apron"):
        d.rectangle([x - k * 0.7, y + k * 1.3, x + k * 0.7, y + k * 3.2], fill=205)
    d.rectangle([x - k * 0.2, y + k * 0.35, x + k * 0.2, y + k * 0.8], fill=int(skin * 0.82))
    hair = look["hair"]
    d.ellipse([x - k * 0.43, y - k * 0.6, x + k * 0.43, y + k * 0.35], fill=hair)
    d.ellipse([x - k * 0.36, y - k * 0.47, x + k * 0.36, y + k * 0.52], fill=skin)
    d.ellipse([x - k * 0.36, y - k * 0.47, x + k * 0.02, y + k * 0.52], fill=int(skin * 0.9))
    for s in (-1, 1):
        d.ellipse([x + s * k * 0.15 - k * 0.055, y - k * 0.06, x + s * k * 0.15 + k * 0.055, y + k * 0.03], fill=45)
        if look.get("glasses"):
            d.ellipse([x + s * k * 0.17 - k * 0.15, y - k * 0.16, x + s * k * 0.17 + k * 0.15, y + k * 0.14], outline=35, width=max(2, int(k * 0.05)))
    d.arc([x - k * 0.14, y + k * 0.1, x + k * 0.14, y + k * 0.32], 20, 160, fill=70, width=max(2, int(k * 0.045)))
    if look.get("beard"):
        d.pieslice([x - k * 0.4, y - k * 0.15, x + k * 0.4, y + k * 0.8], 5, 175, fill=hair)
    if look.get("moustache"):
        d.ellipse([x - k * 0.2, y + k * 0.1, x + k * 0.2, y + k * 0.22], fill=hair)
    hat = look.get("hat")
    if hat == "helmet":
        d.pieslice([x - k * 0.5, y - k * 0.85, x + k * 0.5, y + k * 0.2], 180, 360, fill=190); d.rectangle([x - k * 0.56, y - k * 0.36, x + k * 0.56, y - k * 0.27], fill=160); d.ellipse([x - k * 0.1, y - k * 0.68, x + k * 0.1, y - k * 0.46], fill=240)
    elif hat == "knit":
        d.pieslice([x - k * 0.46, y - k * 0.8, x + k * 0.46, y + k * 0.15], 180, 360, fill=95); d.ellipse([x - k * 0.12, y - k * 0.95, x + k * 0.12, y - k * 0.72], fill=150)
    elif hat == "scarf":
        d.pieslice([x - k * 0.48, y - k * 0.68, x + k * 0.48, y + k * 0.25], 175, 365, fill=175)


def main():
    im = Image.new("L", (W * S, H * S), 120); d = ImageDraw.Draw(im)
    for y in range(H * S):   # the mine mouth behind them
        d.line([(0, y), (W * S, y)], fill=int(168 - 60 * y / (H * S)))
    d.rectangle([0, H * S * 0.84, W * S, H * S], fill=98)
    d.pieslice([W * S * 0.24, H * S * 0.05, W * S * 0.76, H * S * 1.3], 180, 360, fill=58); d.pieslice([W * S * 0.27, H * S * 0.09, W * S * 0.73, H * S * 1.3], 180, 360, fill=24)
    for i in range(9):
        x = W * S * (0.06 + 0.11 * i); d.line([(x, 0), (x + 20, H * S * 0.4)], fill=130, width=5)
    known = {(1, 5): dict(hat="scarf", wide=1.12, tone=196, hair=120, coat=100), (0, 2): dict(glasses=True, tone=205, hair=110, coat=130), (3, 1): dict(tie=True, tone=208, hair=80, coat=52),
             (2, 8): dict(moustache=True, tone=200, hair=215, coat=140), (0, 7): dict(beard=True, hat="knit", wide=1.35, tone=190, hair=70, coat=115)}
    for row, n in enumerate((9, 11, 11, 10)):   # back to front: 41
        k = (46 + row * 5) * S * 0.86; y = H * S * (0.33 + row * 0.128)
        for i in range(n):
            x = W * S * (0.5 + (i - (n - 1) / 2) * 0.083) + R.normal(0, 5 * S)
            look = known.get((row, i)) or dict(tone=int(R.integers(125, 215)), hair=int(R.integers(35, 170)), coat=int(R.integers(60, 150)), wide=R.uniform(0.9, 1.15),
                                              hat=str(R.choice(["", "", "helmet", "helmet", "knit"])), beard=bool(R.random() < 0.2), glasses=bool(R.random() < 0.12), moustache=bool(R.random() < 0.12))
            person(d, x, y + R.normal(0, 4 * S) - (k * 0.35 if look.get("wide", 1) > 1.3 else 0), k, look)
    im = im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.1))
    a = np.asarray(im, float) / 255; yy, xx = np.mgrid[0:H, 0:W]
    a = a * (1 - 0.42 * (((xx / W - 0.5) * 1.6) ** 2 + ((yy / H - 0.5) * 1.6) ** 2)) + R.normal(0, 0.022, a.shape)
    a = np.clip(0.07 + a * 0.93, 0, 1) ** 1.05
    rgb = np.stack([a * 1.0 + 0.03, a * 0.9 + 0.015, a * 0.74], -1)
    crease = np.abs(xx - W * 0.63 - (yy - H / 2) * 0.05) < 1.3; rgb[crease] = rgb[crease] * 0.5 + 0.42
    b = 26; rgb[:b] = rgb[-b:] = (0.88, 0.84, 0.74); rgb[:, :b] = rgb[:, -b:] = (0.88, 0.84, 0.74)
    OUT.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(rgb, 0, 1) * 255).astype(np.uint8)).save(OUT / "crew.webp", quality=88)


main()
