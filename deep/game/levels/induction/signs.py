"""The induction's posters. `python signs.py` draws signs.webp; dress.gd hangs them by their place in ORDER.

Lettering: Lobster and Alfa Slab One (SIL OFL), rendered here to pictures. Haldie is drawn by the Heights' own art.py."""
import os
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "heights"))
import art  # noqa: E402

FONTS = Path(os.environ.get("FONTS", Path.home() / "tools/fonts"))
SLAB, HAND = "AlfaSlabOne-Regular.ttf", "Lobster-Regular.ttf"
W, H = 512, 716
CREAM, RED, NAVY, TEAL, MUSTARD, ORANGE, INK = "f6ead0 c8321e 1c3b5c 2f7f78 f0b429 e8762c 22202a".split()

# face, border, headline ink, small ink, headline (one or two lines), what it says under the picture
ORDER = {
    "two": (CREAM, RED, RED, NAVY, ["TWO", "BY TWO"], ["A lone miner", "is a late miner"]),
    "accident": (MUSTARD, INK, INK, INK, ["DAYS SINCE", "AN ACCIDENT"], ["Please ask", "somebody else"]),
    "damp": (TEAL, CREAM, CREAM, CREAM, ["IT IS", "ONLY DAMP"], ["Wipe it", "and move along"]),
    "cost": (CREAM, ORANGE, ORANGE, NAVY, ["SAFETY COSTS", "NOTHING"], ["So that is", "what we spent"]),
    "partner": (NAVY, MUSTARD, MUSTARD, CREAM, ["MIND YOUR", "PARTNER"], ["A new one", "takes six weeks"]),
}


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def line(d, text, font, ink, y, tall, wide):
    f = ImageFont.truetype(str(FONTS / font), tall)
    q = f.getbbox(text)
    f = ImageFont.truetype(str(FONTS / font), int(tall * min(1.0, wide / (q[2] - q[0]))))
    d.text((W, y), text, font=f, fill=rgb(ink), anchor="mm")


def poster(face, border, ink, small, head, foot, rng):
    im = Image.new("RGBA", (W * 2, H * 2), rgb(border))
    d = ImageDraw.Draw(im)
    d.rectangle((36, 36, W * 2 - 37, H * 2 - 37), fill=rgb(face))
    for i, text in enumerate(head):
        line(d, text, SLAB, ink, 130 + i * 122, 124, W * 2 - 150)
    art.picture(im, "haldie", (90, 330, W * 2 - 90, 1060))
    for i, text in enumerate(foot):
        line(d, text, HAND, small, 1140 + i * 118, 118, W * 2 - 160)
    im = im.resize((W, H), Image.LANCZOS)
    a = np.asarray(im).astype(np.float32)
    # Years of steam: blotches, and a tide mark along the foot.
    n = rng.random((12, 9))
    n = np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC)).astype(np.float32) / 255
    y = np.linspace(0, 1, H)[:, None]
    stain = np.clip((y - 0.84 + n * 0.14) * 7, 0, 1)[..., None]
    a[..., :3] *= 0.8 + 0.2 * n[..., None]
    a[..., :3] = a[..., :3] * (1 - 0.4 * stain) + np.array([74, 66, 48]) * 0.4 * stain
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).convert("RGB")


rng = np.random.default_rng(4)
sheet = Image.new("RGB", (W * len(ORDER), H))
for i, spec in enumerate(ORDER.values()):
    sheet.paste(poster(*spec, rng), (i * W, 0))
sheet.save(HERE / "signs.webp" if len(sys.argv) < 2 else sys.argv[1], quality=88, method=6)
