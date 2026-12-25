"""The faces of the instruments round Marlow's wheel in the opening: six gauges, the radio's scale, the compass card.
helm_dials.py <out.webp>"""
import math
import random
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

C, S = 512, 2                       # a cell, and how much larger it is drawn
R = .97 * C * S / 2
FONT = str(Path(__file__).resolve().parents[2] / "game/ui/fonts/Aileron-SemiBold.otf")
INK, PAPER, RED = (30, 25, 20), (206, 190, 150), (150, 34, 22)
SPAN = 125                          # a needle goes from -125 to 125 degrees, 0 is up


def at(a, r):
    a = math.radians(a)
    return C * S / 2 + math.sin(a) * r * R, C * S / 2 - math.cos(a) * r * R


def text(im, words, a, r, size, fill=INK, turn=0.0):
    f = ImageFont.truetype(FONT, int(size * R))
    side = int(size * R * (len(words) + 2))
    t = Image.new("RGBA", (side, side), fill + (0,))
    ImageDraw.Draw(t).text((side / 2, side / 2), words, font=f, fill=fill + (255,), anchor="mm")
    t = t.rotate(-turn, Image.BICUBIC)
    x, y = at(a, r)
    im.alpha_composite(t, (int(x - side / 2), int(y - side / 2)))


def ticks(d, n, sub, span=SPAN, ink=INK, r=.93):
    for i in range(n * sub + 1):
        a = -span + 2 * span * i / (n * sub)
        big = i % sub == 0
        d.line([at(a, r), at(a, r - (.15 if big else .08))], fill=ink, width=int(R * (.022 if big else .010)))


def aged(im, seed, dark=.55):
    """Yellower towards the rim, with a few specks of rust and a stain."""
    rnd = random.Random(seed)
    veil = Image.new("L", im.size, 0)
    d = ImageDraw.Draw(veil)
    for i in range(24):
        q = 1 - i / 60
        d.ellipse([at(-90, q)[0], at(0, q)[1], at(90, q)[0], at(180, q)[1]], fill=int(150 * (1 - i / 23) ** 1.5))
    for _ in range(9):
        a, r, s = rnd.uniform(0, 360), rnd.uniform(.3, 1), rnd.uniform(.02, .16) * R
        x, y = at(a, r)
        d.ellipse([x - s, y - s * .7, x + s, y + s * .7], fill=rnd.randint(25, 70))
    veil = veil.filter(ImageFilter.GaussianBlur(R * .035))
    d = ImageDraw.Draw(veil)
    for _ in range(26):
        x, y = at(rnd.uniform(0, 360), rnd.uniform(.5, 1) ** .5)
        s = rnd.uniform(.002, .008) * R
        d.ellipse([x - s, y - s, x + s, y + s], fill=rnd.randint(110, 230))
    im.paste((70, 44, 20), (0, 0), veil.point(lambda v: int(v * dark)))


def gauge(seed, marks, unit, sub, red=None):
    im = Image.new("RGBA", (C * S, C * S), PAPER + (255,))
    d = ImageDraw.Draw(im)
    if red:
        box = [at(-90, .91)[0], at(0, .91)[1], at(90, .91)[0], at(180, .91)[1]]
        d.arc(box, red[0] - 90, red[1] - 90, fill=RED, width=int(R * .06))
    ticks(d, len(marks) - 1, sub)
    for i, m in enumerate(marks):
        text(im, m, -SPAN + 2 * SPAN * i / (len(marks) - 1), .62, .17)
    text(im, unit, 180, .50, .125)
    aged(im, seed)
    return im


def compass():
    ink = (205, 192, 158)
    im = Image.new("RGBA", (C * S, C * S), (15, 15, 16, 255))
    d = ImageDraw.Draw(im)
    for a in range(0, 360, 5):
        n = 0 if a % 10 else 1
        d.line([at(a, .95), at(a, .88 - .05 * n)], fill=ink, width=int(R * (.018 if n else .008)))
    for a in range(0, 360, 30):
        if a % 90:
            text(im, str(a // 10), a, .70, .13, ink, a)
    for a, w in ((0, "N"), (90, "E"), (180, "S"), (270, "W")):
        text(im, w, a, .67, .24, (196, 60, 38) if w == "N" else ink, a)
    for a in range(0, 360, 45):
        r = .46 if a % 90 == 0 else .30
        d.polygon([at(a, r), at(a + 22.5, .12), (C * S / 2, C * S / 2)], fill=ink)
        d.polygon([at(a, r), at(a - 22.5, .12), (C * S / 2, C * S / 2)], fill=(84, 78, 64))
    aged(im, 8, .3)
    return im


if __name__ == "__main__":
    faces = [
        gauge(1, ["E", "1/2", "F"], "", 4, (-SPAN, -95)),
        gauge(2, ["0", "4", "8", "12", "16", "20"], "RPM × 100", 4, (100, SPAN)),
        gauge(3, ["0", "2", "4", "6", "8"], "bar", 4, (-SPAN, -94)),
        gauge(4, ["40", "60", "80", "100", "120"], "°C", 4, (62, SPAN)),
        gauge(5, ["8", "10", "12", "14", "16"], "V", 4),
        gauge(6, ["−30", "0", "+30"], "A", 6),
        gauge(7, ["1.6", "2.0", "2.4", "2.8", "3.2", "3.6", "4.0"], "MHz", 4),
        compass(),
    ]
    out = Image.new("RGB", (C * 4, C * 2))
    for i, f in enumerate(faces):
        out.paste(f.convert("RGB").resize((C, C), Image.LANCZOS), (i % 4 * C, i // 4 * C))
    out.save(sys.argv[1], quality=90, method=6)
