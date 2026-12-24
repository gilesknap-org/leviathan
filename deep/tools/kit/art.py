"""Draw every poster, sign, dial and decal. venv/bin/python art.py <font dir> [name globs]
Fonts are open (SIL OFL, Apache 2.0) and only ever baked into the pictures; see CREDITS.md. All words and pictures are original."""
import fnmatch
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from scipy import ndimage as ndi

HERE = Path(__file__).resolve().parent
FONTS = Path(sys.argv[1])
ART = HERE / "art"
DECALS = HERE.parents[1] / "game/models/props/decals"
ART.mkdir(exist_ok=True)
DECALS.mkdir(parents=True, exist_ok=True)
SS = 2  # supersampling

INK, CREAM, TEAL, RED, MUST, PALE = (33, 37, 40), (232, 220, 190), (52, 112, 112), (190, 62, 40), (222, 158, 48), (150, 190, 180)
F = dict(bebas="BebasNeue-Regular", bold="BarlowCondensed-Bold", med="BarlowCondensed-Medium", script="Lobster-Regular", fat="PassionOne-Bold",
         type="SpecialElite-Regular", slab="AlfaSlabOne-Regular", hand="ReenieBeanie", crt="VT323-Regular")


def font(n, s):
    return ImageFont.truetype(str(FONTS / f"{F[n]}.ttf"), int(s * SS))


class Card:
    def __init__(self, w, h, bg):
        self.w, self.h = w, h
        self.im = Image.new("RGB", (w * SS, h * SS), bg)
        self.d = ImageDraw.Draw(self.im)

    def s(self, pts):
        return [tuple(v * SS for v in p) for p in pts]

    def poly(self, pts, c):
        self.d.polygon(self.s(pts), fill=c)

    def rect(self, x0, y0, x1, y1, c=None, r=0, line=None, w=0):
        self.d.rounded_rectangle([x0 * SS, y0 * SS, x1 * SS, y1 * SS], r * SS, fill=c, outline=line, width=int(w * SS))

    def disc(self, x, y, r, c=None, line=None, w=0, ry=None):
        ry = ry or r
        self.d.ellipse([(x - r) * SS, (y - ry) * SS, (x + r) * SS, (y + ry) * SS], fill=c, outline=line, width=int(w * SS))

    def line(self, pts, c, w):
        self.d.line(self.s(pts), fill=c, width=max(1, int(w * SS)), joint="curve")

    def text(self, x, y, t, f, size, c, anchor="mm", width=None, spacing=0, stroke=0, sc=None):
        """Centred text, shrunk to fit width."""
        fo = font(f, size)
        if width:
            while self.d.textlength(t, font=fo) > width * SS and size > 6:
                size -= 1
                fo = font(f, size)
        self.d.text((x * SS, y * SS), t, font=fo, fill=c, anchor=anchor, stroke_width=int(stroke * SS), stroke_fill=sc)
        return size

    def rays(self, x, y, r, n, c, spin=0):
        for i in range(n):
            a = math.tau * (i + spin) / n
            b = a + math.tau / n / 2
            self.poly([(x, y), (x + math.cos(a) * r, y + math.sin(a) * r), (x + math.cos(b) * r, y + math.sin(b) * r)], c)

    def out(self):
        return self.im.resize((self.w, self.h), Image.LANCZOS)


def noise(h, w, scale, seed, octaves=4):
    rng = np.random.default_rng(seed)
    out, amp = np.zeros((h, w), np.float32), 1
    for o in range(octaves):
        c = max(1.5, scale / 2 ** o)
        g = rng.random((int(h / c) + 4, int(w / c) + 4)).astype(np.float32)
        out += ndi.zoom(g, (h / (g.shape[0] - 3), w / (g.shape[1] - 3)), order=3)[:h, :w] * amp
        amp *= .5
    return (out - out.min()) / np.ptp(out)


def aged(im, seed, paper=True, amount=1.0):
    """Print grain, folds, stains and torn edges for paper; chips and rust for enamel."""
    a = np.asarray(im, np.float32) / 255
    h, w = a.shape[:2]
    n, fine = noise(h, w, w / 3, seed), noise(h, w, 3, seed + 1, 2)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    edge = np.minimum(np.minimum(xx, w - xx), np.minimum(yy, h - yy)) / w
    if paper:
        a = a * .92 + .05  # inks fade
        a *= (.93 + .10 * fine)[..., None]
        for f, ax in ((.5, yy / h), (.5, xx / w)):
            d = np.abs(ax - f + .002 * np.sin(yy / 9)) * (h if ax is not xx / w else w)
            a *= (1 - .16 * amount * np.exp(-(d / 1.6) ** 2))[..., None]
        stain = np.clip((n - .55) * 3, 0, 1)
        rim = np.exp(-((n - .60) / .012) ** 2)
        a = a * (1 - (stain * .22 * amount)[..., None] * np.array([.4, .7, 1.2])) - (rim * .07 * amount)[..., None]
        a *= (1 - .35 * np.exp(-edge / .012))[..., None]
    else:
        spots = noise(h, w, w / 14, seed + 3, 5)
        chip = np.clip((spots + .35 * np.exp(-edge / .02) - (1.02 - .1 * amount)) * 14, 0, 1)
        halo = np.clip(ndi.gaussian_filter(chip, w / 120) * 2.2, 0, 1)
        run = ndi.gaussian_filter1d(np.maximum(chip, 0), w / 60, axis=0)
        run = np.clip(ndi.shift(run, (w / 60, 0), order=0) * 1.3, 0, 1)
        rust, dark = np.array([.46, .22, .10]), np.array([.14, .10, .08])
        a *= (.88 + .14 * n)[..., None]
        for m, c, k in ((run, rust, .45), (halo, rust, .7), (chip, dark, 1)):
            a = a * (1 - (m * k)[..., None]) + c * (m * k)[..., None]
        a *= (1 - .3 * np.exp(-edge / .02))[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


JOBS = {}


def art(name, w, h, kind="paper", amount=1.0):
    def wrap(fn):
        def go():
            c = fn(w, h)
            im = c.out() if isinstance(c, Card) else c
            if kind in ("paper", "enamel"):
                im = aged(im, len(name) * 13 + ord(name[-1]), kind == "paper", amount)
            im.save(ART / f"{name}.jpg", quality=88)
        JOBS[name] = go
        return fn
    return wrap


def footer(c, colour=INK, fg=CREAM):
    c.rect(0, c.h - 62, c.w, c.h, colour)
    logo(c, 44, c.h - 31, 20, fg, colour)
    c.text(76, c.h - 30, "HALDEN DEEP", "bebas", 38, fg, "lm")
    c.text(c.w - 24, c.h - 30, "Going further down, for you.", "med", 21, fg, "rm")


def logo(c, x, y, r, fg, bg):
    """Halden Deep mark: a ring, a shaft and three strata."""
    c.disc(x, y, r, fg)
    c.disc(x, y, r * .82, bg)
    c.poly([(x - r * .16, y - r * .82), (x + r * .16, y - r * .82), (x, y + r * .66)], fg)
    for i, k in enumerate((-.2, .12, .44)):
        w = r * (.7 - i * .14)
        c.rect(x - w, y + k * r - r * .05, x - r * .2, y + k * r + r * .05, fg)
        c.rect(x + r * .2, y + k * r - r * .05, x + w, y + k * r + r * .05, fg)


def miner(c, x, y, k, body=TEAL, face=CREAM, lamp=MUST, wave=False):
    """Flat cut-out miner, feet at y."""
    c.poly([(x - 26 * k, y), (x - 22 * k, y - 62 * k), (x + 22 * k, y - 62 * k), (x + 26 * k, y), (x + 6 * k, y), (x, y - 44 * k), (x - 6 * k, y)], INK)
    c.poly([(x - 34 * k, y - 58 * k), (x - 28 * k, y - 126 * k), (x + 28 * k, y - 126 * k), (x + 34 * k, y - 58 * k)], body)
    c.line([(x - 30 * k, y - 118 * k), (x - 46 * k, y - 78 * k)], body, 17 * k)
    if wave:
        c.line([(x + 30 * k, y - 116 * k), (x + 52 * k, y - 142 * k), (x + 46 * k, y - 182 * k)], body, 17 * k)
        c.disc(x + 46 * k, y - 192 * k, 11 * k, face)
    else:
        c.line([(x + 30 * k, y - 118 * k), (x + 46 * k, y - 78 * k)], body, 17 * k)
    c.disc(x, y - 148 * k, 23 * k, face)
    c.d.pieslice([(x - 29 * k) * SS, (y - 182 * k) * SS, (x + 29 * k) * SS, (y - 126 * k) * SS], 180, 360, fill=lamp)
    c.rect(x - 36 * k, y - 157 * k, x + 36 * k, y - 151 * k, lamp, 3 * k)
    c.disc(x, y - 168 * k, 7 * k, (255, 246, 214))
    c.disc(x - 8 * k, y - 145 * k, 2.6 * k, INK), c.disc(x + 8 * k, y - 145 * k, 2.6 * k, INK)
    c.d.arc([(x - 10 * k) * SS, (y - 148 * k) * SS, (x + 10 * k) * SS, (y - 132 * k) * SS], 20, 160, fill=INK, width=int(2.6 * k * SS))


@art("poster_deeper_together", 512, 724)
def _(w, h):
    c = Card(w, h, TEAL)
    c.rays(256, 300, 700, 18, (62, 126, 124))
    c.poly([(150, 662), (196, 0), (316, 0), (362, 662)], MUST)
    c.poly([(205, 662), (226, 0), (286, 0), (307, 662)], (240, 196, 96))
    for x, y, k in ((112, 640, 1.35), (400, 640, 1.35), (256, 662, 1.9)):
        miner(c, x, y, k, RED if k > 1.5 else CREAM, (238, 206, 170), CREAM if k > 1.5 else RED)
    c.rect(26, 26, w - 26, 172, INK, 6)
    c.text(256, 74, "DEEPER,", "slab", 66, CREAM, width=420), c.text(256, 134, "TOGETHER", "slab", 66, MUST, width=430)
    footer(c)
    return c


@art("poster_pump_four", 512, 724)
def _(w, h):
    c = Card(w, h, (236, 206, 140))
    c.rays(256, 380, 700, 24, (228, 188, 112))
    # a smiling pump
    c.rect(118, 296, 394, 560, TEAL, 40), c.rect(96, 540, 416, 584, INK, 8)
    c.rect(210, 236, 302, 306, TEAL), c.rect(192, 222, 320, 246, INK, 6)
    c.line([(394, 360), (452, 360), (452, 560)], INK, 30), c.line([(118, 420), (62, 420), (62, 560)], INK, 30)
    for x in (206, 306):
        c.disc(x, 392, 32, CREAM), c.disc(x + 6, 396, 13, INK), c.disc(x + 11, 390, 4, CREAM)
    c.d.arc([190 * SS, 390 * SS, 322 * SS, 500 * SS], 20, 160, fill=INK, width=9 * SS)
    c.disc(178, 452, 15, (214, 120, 92)), c.disc(334, 452, 15, (214, 120, 92))
    c.text(256, 524, "No. 4", "script", 40, CREAM)
    for k in range(3):
        for s in (-1, 1):
            r = 200 + k * 26
            c.d.arc([(256 - r) * SS, (400 - r) * SS, (256 + r) * SS, (400 + r) * SS], -18 if s > 0 else 162, 18 if s > 0 else 198, fill=RED, width=7 * SS)
    c.text(256, 62, "HEAR A THUMP?", "fat", 78, RED, width=440)
    c.text(256, 128, "It's only Pump Four!", "script", 54, INK, width=440)
    c.text(256, 624, "Every nine seconds, day and night, keeping your feet dry.", "med", 24, INK, width=460)
    footer(c)
    return c


@art("poster_warm_walls", 512, 724)
def _(w, h):
    c = Card(w, h, CREAM)
    c.rect(0, 0, w, 176, RED)
    c.text(256, 62, "WARM WALLS", "slab", 62, CREAM, width=440), c.text(256, 128, "ARE HAPPY WALLS", "slab", 46, MUST, width=440)
    for i, col in enumerate(((120, 60, 44), (150, 74, 46), (186, 92, 48), (214, 122, 54))):
        pts = [(0, 470 + i * 42)] + [(x, 470 + i * 42 + 12 * math.sin(x / 60 + i * 1.7)) for x in range(0, w + 1, 16)] + [(w, 662), (0, 662)]
        c.poly(pts, col)
    miner(c, 190, 480, 1.55, TEAL)
    c.rect(292, 200, 512, 480, (178, 168, 146))
    for y in range(200, 480, 56):
        c.line([(292, y), (512, y)], (146, 136, 116), 4)
        for x in range(292 + (y // 56 % 2) * 40, 512, 80):
            c.line([(x, y), (x, y + 56)], (146, 136, 116), 4)
    c.line([(238, 300), (292, 306)], TEAL, 26), c.disc(296, 306, 16, (238, 206, 170))
    for i in range(3):
        x = 340 + i * 52
        c.line([(x + 10 * math.sin(t / 9), 430 - t) for t in range(0, 170, 4)], RED, 9)
    c.text(256, 628, "Natural geothermal comfort. Geology says so!", "bold", 29, CREAM, width=460)
    footer(c)
    return c


@art("poster_red_amber", 512, 724)
def _(w, h):
    c = Card(w, h, (44, 38, 40))
    c.rays(256, 350, 640, 28, (92, 44, 32))
    c.disc(256, 350, 176, (140, 60, 34)), c.disc(256, 350, 150, (186, 82, 36))
    g = [(256, 208), (346, 280), (330, 430), (256, 498), (182, 430), (166, 280)]
    c.poly(g, (222, 104, 30))
    c.poly([g[0], g[1], (256, 330)], (246, 160, 60)), c.poly([g[0], (256, 330), g[5]], (252, 190, 96))
    c.poly([g[1], g[2], (256, 330)], (206, 84, 26)), c.poly([g[5], (256, 330), g[4]], (232, 128, 42)), c.poly([(256, 330), g[2], g[3], g[4]], (172, 58, 24))
    c.text(256, 74, "RED AMBER", "slab", 76, MUST, width=460), c.text(256, 136, "Tomorrow's warmth, today", "script", 42, CREAM, width=440)
    c.text(256, 574, "LIGHTS HOMES. HEATS HEARTS.", "bold", 40, CREAM, width=450)
    c.text(256, 622, "Please do not taste the product.", "med", 26, PALE)
    footer(c, RED)
    return c


@art("poster_report", 512, 724)
def _(w, h):
    c = Card(w, h, MUST)
    c.rect(24, 24, w - 24, 640, CREAM, 8)
    c.text(256, 84, "SAW SOMETHING", "slab", 54, INK, width=420), c.text(256, 146, "ODD?", "slab", 74, RED)
    # an eye that is only a miner's lamp
    c.disc(256, 316, 168, INK, ry=92), c.disc(256, 316, 152, CREAM, ry=78), c.disc(256, 316, 66, TEAL), c.disc(256, 316, 32, INK), c.disc(276, 294, 12, CREAM)
    c.text(256, 452, "Have a glass of water", "script", 48, TEAL, width=420), c.text(256, 506, "and a sit-down.", "script", 48, TEAL, width=420)
    c.text(256, 574, "Most sightings pass within the hour.", "bold", 30, INK, width=420), c.text(256, 610, "Form 27-B is available from your shift lead.", "med", 23, INK, width=420)
    footer(c)
    return c


@art("poster_tidy_shaft", 512, 724)
def _(w, h):
    c = Card(w, h, PALE)
    c.rect(0, 420, w, 662, (120, 158, 150))
    c.poly([(60, 662), (180, 420), (332, 420), (452, 662)], (86, 122, 118))
    for t in np.linspace(0, 1, 7):
        x = 180 - 120 * t ** 1.5
        y = 420 + 242 * t ** 1.5
        c.line([(x + 20, y), (512 - x - 20, y)], (150, 104, 60), 5 + 10 * t)
    c.line([(214, 420), (150, 662)], INK, 9), c.line([(298, 420), (362, 662)], INK, 9)
    miner(c, 256, 610, 2.0, RED)
    c.line([(166, 470), (120, 620)], (150, 104, 60), 12), c.poly([(96, 612), (146, 622), (132, 668), (74, 656)], MUST)
    c.text(256, 74, "A TIDY SHAFT", "slab", 60, TEAL, width=450), c.text(256, 146, "is a happy shaft!", "script", 62, RED, width=430)
    footer(c, TEAL)
    return c


@art("poster_temple", 512, 724)
def _(w, h):
    c = Card(w, h, (246, 214, 160))
    c.disc(256, 330, 150, (240, 170, 84))
    for i in range(6):
        k = 1 - i * .15
        x0, x1, y0 = 256 - 230 * k, 256 + 230 * k, 610 - i * 26
        shade = tuple(int(v * (1 - i * .09)) for v in (238, 230, 206))
        for s in (-1, 1):
            base = 256 + s * 230 * k
            pts = [(base - s * (t ** 2.2) * 190 * k, y0 - math.sin(t * math.pi / 2) * 420 * k) for t in np.linspace(0, 1, 24)]
            c.line(pts, shade, 30 * k)
    c.poly([(0, 610), (w, 560), (w, 662), (0, 662)], (150, 116, 78))
    miner(c, 214, 646, .55, TEAL), miner(c, 262, 650, .55, RED, wave=True), miner(c, 306, 645, .48, CREAM)
    c.text(256, 62, "TEMPLE OF THE", "bebas", 60, INK), c.text(256, 122, "First People", "script", 74, RED, width=440)
    c.text(256, 168, "SUNDAY TOURS FROM LEVEL TWO, WEATHER PERMITTING", "bold", 22, INK, width=440)
    footer(c)
    return c


@art("poster_family", 512, 724)
def _(w, h):
    c = Card(w, h, RED)
    c.rays(256, 420, 700, 20, (204, 78, 50))
    i = 0
    for row, (y, k, n) in enumerate(((430, .62, 9), (500, .74, 8), (580, .9, 6), (664, 1.12, 5))):
        for j in range(n):
            x = 256 + (j - (n - 1) / 2) * 440 / n * (1 + .1 * row)
            miner(c, x, y, k, (TEAL, CREAM, (86, 98, 110), PALE)[(i + row) % 4], ((238, 206, 170), (170, 118, 84), (212, 160, 120))[i % 3])
            i += 1
    c.text(256, 70, "41 OF US.", "slab", 74, CREAM, width=440), c.text(256, 146, "One family.", "script", 74, MUST)
    c.text(256, 208, "STATION NINE  -  VOTED FRIENDLIEST DEEP SITE", "bold", 24, CREAM, width=440)
    footer(c)
    return c


@art("notice_geothermal", 384, 512)
def _(w, h):
    c = Card(w, h, (236, 230, 212))
    logo(c, 50, 48, 24, INK, (236, 230, 212))
    c.text(90, 40, "HALDEN DEEP", "bebas", 34, INK, "lm"), c.text(90, 66, "Survey Office, Station Nine", "type", 15, INK, "lm")
    c.line([(26, 90), (358, 90)], INK, 2)
    c.text(26, 120, "GEOTHERMAL SURVEY NOTICE", "type", 21, INK, "lm")
    for i, t in enumerate(["Staff have remarked that walls below", "Level One are warm to the touch.", "", "This is ordinary ground heat. 36.8 C at", "all depths and in all seasons is within", "what we expect.", "",
                           "Staff are asked NOT to lean on walls", "for long periods, NOT to listen to", "them, and NOT to bring bedding."]):
        c.text(26, 158 + i * 25, t, "type", 16.5, INK, "lm")
    c.text(40, 440, "R. Osk, Survey", "hand", 40, (30, 50, 120), "lm")
    c.d.ellipse([250 * SS, 390 * SS, 350 * SS, 490 * SS], outline=RED, width=4 * SS), c.text(300, 440, "APPROVED", "bold", 22, RED)
    return c


def triangle(c, x, y, r, sym):
    a = [(x, y - r), (x + r * .95, y + r * .68), (x - r * .95, y + r * .68)]
    c.poly(a, INK)
    k = .8
    c.poly([(x + (p - x) * k, y + (q - y) * k) for p, q in a], MUST)
    sym(c, x, y + r * .12, r)


def bolt(c, x, y, r):
    c.poly([(x + r * .12, y - r * .5), (x - r * .26, y + r * .1), (x - r * .02, y + r * .1), (x - r * .12, y + r * .5), (x + r * .28, y - r * .1), (x + r * .02, y - r * .1)], INK)


def drop(c, x, y, r):
    c.poly([(x - r * .34, y - r * .44), (x + r * .02, y - r * .44), (x + r * .02, y + r * .4), (x - r * .34, y + r * .4)], INK)
    c.disc(x + r * .22, y - r * .1, r * .09, INK), c.line([(x + r * .22, y), (x + r * .3, y + r * .2), (x + r * .2, y + r * .42)], INK, r * .1)
    c.line([(x + r * .1, y + r * .12), (x + r * .4, y - r * .02)], INK, r * .08)


def bang(c, x, y, r):
    c.poly([(x - r * .1, y - r * .42), (x + r * .1, y - r * .42), (x + r * .05, y + r * .18), (x - r * .05, y + r * .18)], INK), c.disc(x, y + r * .36, r * .09, INK)


def flame(c, x, y, r):
    pts = [(0, -.5), (.2, -.2), (.3, .1), (.22, .36), (0, .46), (-.22, .36), (-.3, .1), (-.16, -.12), (-.06, -.02)]
    c.poly([(x + a * r, y + b * r) for a, b in pts], INK)


def warning(name, head, lines, sym, colour=MUST):
    @art(name, 512, 384, "enamel")
    def _(w, h):
        c = Card(w, h, CREAM)
        c.rect(0, 0, w, 96, colour), c.rect(0, 92, w, 100, INK)
        c.text(256, 52, head, "slab", 66, INK if colour == MUST else CREAM, width=460)
        triangle(c, 116, 234, 88, sym)
        for i, t in enumerate(lines):
            y = 234 + (i - (len(lines) - 1) / 2) * 62
            c.text(352, y, t, "bold", 58, INK, width=270)
        c.text(500, 366, "HALDEN DEEP SAFETY", "med", 16, INK, "rm")
        c.rect(6, 6, w - 6, h - 6, None, 10, INK, 4)
        return c


warning("sign_high_voltage", "DANGER", ["HIGH", "VOLTAGE"], bolt, RED)
warning("sign_open_shaft", "DANGER", ["OPEN SHAFT", "CLIP ON"], drop, RED)
warning("sign_no_flame", "WARNING", ["GAS", "NO NAKED", "FLAME"], flame)
warning("sign_pressure", "CAUTION", ["WALLS MAY", "MOVE"], bang)
warning("sign_wet_floor", "CAUTION", ["FLOOR WET", "ALWAYS"], bang)


@art("sign_authorised", 512, 384, "enamel")
def _(w, h):
    c = Card(w, h, RED)
    c.rect(14, 14, w - 14, h - 14, None, 12, CREAM, 7)
    c.text(256, 104, "AUTHORISED", "slab", 70, CREAM, width=420), c.text(256, 186, "STAFF ONLY", "slab", 70, CREAM, width=420)
    c.rect(60, 240, 452, 246, CREAM)
    c.text(256, 282, "If you are lost, stay where you are.", "bold", 32, CREAM, width=410), c.text(256, 322, "Somebody will come.", "bold", 32, CREAM, width=410)
    return c


@art("sign_days", 512, 384, "enamel", .7)
def _(w, h):
    c = Card(w, h, (40, 96, 74))
    c.rect(14, 14, w - 14, h - 14, None, 12, CREAM, 6)
    c.text(256, 58, "THIS STATION HAS WORKED", "bold", 40, CREAM, width=430)
    for x, t in ((156, "0"), (256, "0"), (356, "0")):
        c.rect(x - 44, 92, x + 44, 222, CREAM, 6), c.line([(x - 44, 157), (x + 44, 157)], (170, 160, 140), 2)
        c.text(x, 158, t, "bebas", 128, INK)
    c.text(256, 256, "DAYS", "slab", 48, MUST), c.text(256, 306, "WITHOUT AN INCIDENT", "bold", 44, CREAM, width=430)
    c.text(256, 348, "Well done, everyone!", "script", 28, CREAM)
    return c


@art("sign_station_nine", 1024, 256, "enamel")
def _(w, h):
    c = Card(w, h, TEAL)
    c.rect(12, 12, w - 12, h - 12, None, 12, CREAM, 6)
    logo(c, 128, 128, 84, CREAM, TEAL)
    c.text(620, 104, "STATION NINE", "slab", 118, CREAM, width=740), c.text(620, 200, "A HALDEN DEEP COMMUNITY", "bold", 48, MUST, width=700)
    return c


ICONS = {
    "dormitories": lambda c, x, y: (c.rect(x - 46, y + 4, x + 46, y + 18, CREAM), c.rect(x - 46, y - 34, x - 36, y + 38, CREAM), c.rect(x + 36, y - 6, x + 46, y + 38, CREAM), c.disc(x - 20, y - 8, 11, CREAM), c.rect(x - 4, y - 12, x + 36, y + 4, CREAM, 6)),
    "workshop": lambda c, x, y: (c.line([(x - 30, y + 34), (x + 14, y - 14)], CREAM, 16), c.disc(x + 22, y - 22, 24, CREAM), c.poly([(x + 14, y - 30), (x + 34, y - 56), (x + 56, y - 34), (x + 30, y - 14)], None)),
    "service_tunnel": lambda c, x, y: (c.disc(x, y, 42, CREAM), c.disc(x, y, 28, TEAL), c.rect(x - 42, y + 14, x + 42, y + 44, TEAL), c.rect(x - 46, y + 16, x + 46, y + 26, CREAM)),
    "shaft": lambda c, x, y: (c.rect(x - 30, y - 42, x + 30, y + 42, None, 0, CREAM, 8), c.poly([(x, y + 30), (x - 18, y + 4), (x + 18, y + 4)], CREAM), c.poly([(x, y - 30), (x - 18, y - 4), (x + 18, y - 4)], CREAM)),
    "pump_hall": lambda c, x, y: (c.disc(x, y, 34, CREAM), c.disc(x, y, 12, TEAL), c.rect(x, y - 44, x + 46, y - 22, CREAM), c.rect(x - 46, y + 22, x, y + 44, CREAM)),
    "infirmary": lambda c, x, y: (c.rect(x - 13, y - 40, x + 13, y + 40, CREAM), c.rect(x - 40, y - 13, x + 40, y + 13, CREAM)),
    "arrow": lambda c, x, y: None,
}


def way(name, label, bg=TEAL):
    @art(f"sign_way_{name}", 1024, 224, "enamel")
    def _(w, h):
        c = Card(w, h, bg)
        c.rect(10, 10, w - 10, h - 10, None, 12, CREAM, 5)
        c.rect(196, 34, 201, h - 34, CREAM)
        if name == "workshop":
            c.disc(134, 82, 34, CREAM), c.poly([(134, 82), (150, 30), (190, 60)], bg), c.line([(122, 96), (72, 150)], CREAM, 24), c.disc(78, 146, 5, bg)
        else:
            ICONS[name](c, 104, 112)
        c.text(612, 118, label, "bebas", 168, CREAM, width=760)
        return c


for n, t in (("dormitories", "DORMITORIES"), ("workshop", "WORKSHOP"), ("service_tunnel", "SERVICE TUNNEL"), ("shaft", "SHAFT"), ("pump_hall", "PUMP HALL"), ("infirmary", "INFIRMARY")):
    way(n, t, RED if n == "infirmary" else TEAL)


@art("sign_arrow", 224, 224, "enamel")
def _(w, h):
    c = Card(w, h, MUST)
    c.rect(10, 10, w - 10, h - 10, None, 12, INK, 5)
    c.poly([(40, 112), (112, 44), (112, 84), (184, 84), (184, 140), (112, 140), (112, 180)], INK)
    return c


@art("noticeboard", 1024, 640, None)
def _(w, h):
    rng = np.random.default_rng(3)
    cork = np.array([158, 116, 74]) * (.75 + .5 * noise(h, w, 4, 1, 2))[..., None] * (.85 + .3 * noise(h, w, 200, 2))[..., None]
    base = Image.fromarray(np.clip(cork, 0, 255).astype(np.uint8))

    def pin(card, x, y, a, seed):
        im = aged(card.out(), seed, True, .8).convert("RGBA").rotate(a, expand=True, resample=Image.BICUBIC)
        sh = Image.new("RGBA", im.size, (0, 0, 0, 0))
        sh.putalpha(im.getchannel("A").point(lambda v: v // 2))
        base.paste(sh.filter(ImageFilter.GaussianBlur(4)), (x + 5, y + 7), sh.filter(ImageFilter.GaussianBlur(4)))
        base.paste(im, (x, y), im)
        d = ImageDraw.Draw(base)
        px, py = x + im.size[0] // 2, y + 14
        d.ellipse([px - 6, py - 6, px + 6, py + 6], fill=[(180, 40, 30), (40, 90, 150), (210, 160, 40)][seed % 3])

    def paper(w, h, head, lines, f="type", s=15, bg=(238, 232, 214), hf="bebas", hs=30, hc=INK):
        c = Card(w, h, bg)
        c.text(w / 2, 34, head, hf, hs, hc, width=w - 24)
        for i, t in enumerate(lines):
            c.text(16, 66 + i * s * 1.5, t, f, s, INK, "lm")
        return c

    pin(paper(210, 290, "SHIFT ROTA", ["A  Osk, Pell, Dray", "B  Hume, Tarn, Vey", "C  Lunt, Abbas, Roe", "D  Sorley (sick)", "D  Mott (sick)", "D  Kerr (sick)", "", "Night shift cancelled", "until further notice."]), 40, 40, 3, 1)
    pin(paper(230, 160, "LOST", ["One left boot, size 9.", "Last seen on Level 2,", "standing up. - Pell"], "hand", 27, (246, 230, 150), "hand", 44, RED), 290, 60, -4, 2)
    pin(paper(230, 210, "CHOIR", ["Thursdays, canteen.", "All voices welcome.", "We will not be doing", "the low one again."], "hand", 28, (206, 224, 226), "script", 38, TEAL), 282, 270, 2, 3)
    pin(paper(240, 330, "MEMO: PUMP FOUR", ["To: all shifts", "From: Site Manager", "", "Please stop asking", "Maintenance to turn", "off Pump Four.", "", "Pump Four is working", "perfectly.", "", "           H. Garrick"], s=16), 560, 36, -2, 4)
    pin(paper(180, 130, "FOR SALE", ["Accordion. Will", "swap for ear plugs."], "hand", 28, (240, 238, 226), "hand", 40), 40, 390, -5, 5)
    c = Card(190, 150, CREAM)
    c.rect(8, 8, 182, 142, (90, 130, 140)), c.poly([(8, 142), (70, 70), (120, 100), (182, 60), (182, 142)], (70, 84, 70)), c.disc(140, 42, 16, (250, 236, 190))
    pin(c, 826, 60, 5, 7)
    pin(paper(176, 200, "TIDE TABLE", ["In    04:11", "Out   04:20", "In    04:29", "Out   04:38", "In    04:47"], s=16), 824, 250, -3, 8)
    pin(paper(220, 130, "REMINDER", ["The dog on Level One is", "not a dog. Do not feed."], s=13.5, hc=RED), 560, 420, 3, 9)
    pin(paper(200, 120, "CAKE FRIDAY", ["(if Friday)"], "hand", 30, (248, 212, 200), "script", 36, RED), 806, 484, 4, 10)
    return base


# -- dials and screens -----------------------------------------------------------------------------
@art("dials", 1024, 1024, None)
def _(w, h):
    """8 x 8 cells of 128. Rows 0-1: round gauges. 2: meters. 3: label plates. 4-7: screens (2 x 2 cells each)."""
    c = Card(w, h, (24, 26, 26))
    units = ["BAR", "AMP", "VOLT", "deg C", "RPM", "FLOW", "DEPTH", "kPa"]
    for i in range(16):
        x, y = (i % 8 + .5) * 128, (i // 8 + .5) * 128
        dark = i >= 8
        bg, fg = ((30, 32, 32), (230, 222, 196)) if dark else ((234, 226, 202), (34, 34, 34))
        c.disc(x, y, 63, bg)
        for k in range(31):
            a = math.radians(135 + k * 9)
            r0 = 44 if k % 5 == 0 else 50
            c.line([(x + math.cos(a) * r0, y + math.sin(a) * r0), (x + math.cos(a) * 56, y + math.sin(a) * 56)], fg, 3 if k % 5 == 0 else 1.4)
        c.d.arc([(x - 57) * SS, (y - 57) * SS, (x + 57) * SS, (y + 57) * SS], 340, 405, fill=(200, 50, 34), width=7 * SS)
        c.text(x, y + 24, units[i % 8], "bold", 19, fg), c.text(x, y + 42, "HALDEN", "med", 10, fg)
        a = math.radians(135 + [40, 118, 160, 214, 255, 20, 232, 96, 2, 0, 5, 200, 12, 262, 80, 30][i])
        c.line([(x - math.cos(a) * 14, y - math.sin(a) * 14), (x + math.cos(a) * 48, y + math.sin(a) * 48)], (190, 40, 28) if dark else (20, 20, 20), 4)
        c.disc(x, y, 7, (60, 56, 50))
    for i in range(4):  # strip meters, 256 x 128
        x, y = i * 256, 256
        c.rect(x + 4, y + 4, x + 252, y + 124, (236, 214, 150), 8)
        c.d.arc([(x + 28) * SS, (y + 30) * SS, (x + 228) * SS, (y + 230) * SS], 215, 325, fill=INK, width=4 * SS)
        for k in range(12):
            a = math.radians(218 + k * 9.5)
            c.line([(x + 128 + math.cos(a) * 92, y + 130 + math.sin(a) * 92), (x + 128 + math.cos(a) * 104, y + 130 + math.sin(a) * 104)], INK, 3)
        a = math.radians([232, 300, 222, 270][i])
        c.line([(x + 128, y + 124), (x + 128 + math.cos(a) * 98, y + 130 + math.sin(a) * 98)], (190, 40, 28), 3.5)
        c.text(x + 128, y + 94, ["LOAD", "PRESSURE", "DRAIN", "PULSE"][i], "bold", 24, INK)
    labels = ["PUMP 1", "PUMP 2", "PUMP 3", "PUMP 4", "DORMITORIES", "WORKSHOP", "SHAFT", "MAIN BUS", "LIGHTING", "LIFT", "INFIRMARY", "SERVICE TUNNEL", "VENT", "RADIO", "EMERGENCY", "DO NOT"]
    for i, t in enumerate(labels):  # 256 x 32
        x, y = i % 4 * 256, 384 + i // 4 * 32
        c.rect(x + 1, y + 1, x + 255, y + 31, RED if i >= 14 else INK), c.text(x + 128, y + 17, t, "bold", 27, CREAM, width=236)
    im = c.out().convert("RGB")
    scr = Image.new("RGB", (1024, 512), (4, 14, 9))
    d = ImageDraw.Draw(scr)
    G, DIM = (110, 255, 150), (34, 110, 62)
    crt = lambda s: ImageFont.truetype(str(FONTS / "VT323-Regular.ttf"), s)
    # 0 the nine second pulse
    for k in range(0, 256, 32):
        d.line([(k, 0), (k, 255)], fill=(12, 44, 26)), d.line([(0, k), (255, k)], fill=(12, 44, 26))
    pts = []
    for x in range(256):
        t = (x % 96) / 96
        v = 70 * math.exp(-((t - .3) / .03) ** 2) - 34 * math.exp(-((t - .38) / .03) ** 2) + 18 * math.exp(-((t - .62) / .06) ** 2)
        pts.append((x, 150 - v))
    d.line(pts, fill=G, width=3), d.text((8, 4), "PUMP 4 VIBRATION", font=crt(24), fill=G), d.text((8, 226), "PERIOD 9.0 s", font=crt(24), fill=G)
    # 1 depth map
    d.text((264, 4), "SECTION A-A", font=crt(24), fill=G)
    for i in range(5):
        y = 60 + i * 38
        d.line([(280 + i * 6, y), (490 - i * 14, y + 8)], fill=DIM if i % 2 else G, width=3)
    d.rectangle([376, 34, 392, 240], outline=G, width=2)
    d.arc([300, 120, 470, 330], 190, 350, fill=G, width=2), d.arc([316, 140, 454, 330], 190, 350, fill=DIM, width=2)
    # 2 status text
    for i, t in enumerate(["STATION NINE", "AIR ........ OK", "WATER ...... OK", "PUMP 1 ..... OFF", "PUMP 2 ..... OFF", "PUMP 3 ..... OFF", "PUMP 4 ..... --", "CREW ....... 41", "CREW ....... ?", "> _"]):
        d.text((520, 6 + i * 24), t, font=crt(26), fill=G if i != 8 else (255, 170, 80))
    # 3 static
    s = np.random.default_rng(5).random((64, 64)) ** 2
    st = Image.fromarray((s * 200).astype(np.uint8)).resize((256, 256), Image.NEAREST)
    scr.paste(Image.merge("RGB", (st.point(lambda v: v * .5), st, st.point(lambda v: v * .65))), (768, 0))
    # row two: radio dial, door plan, off screens
    d.text((8, 262), "2182 kHz", font=crt(34), fill=(255, 186, 90))
    for k in range(26):
        d.line([(8 + k * 9.4, 330), (8 + k * 9.4, 330 + (26 if k % 5 == 0 else 14))], fill=(255, 186, 90), width=2)
    d.line([(150, 316), (150, 370)], fill=(255, 60, 40), width=3)
    pts = [(x, 440 + 26 * math.sin(x / 7) * math.sin(x / 41) ** 2) for x in range(6, 250)]
    d.line(pts, fill=(255, 186, 90), width=2)
    d.rectangle([276, 280, 496, 490], outline=G, width=2), d.rectangle([330, 280, 420, 370], outline=G, width=2), d.rectangle([276, 410, 400, 490], outline=DIM, width=2)
    d.line([(420, 330), (496, 330)], fill=G, width=2), d.ellipse([440, 440, 456, 456], fill=(255, 90, 60)), d.text((282, 262), "DOORS", font=crt(22), fill=G)
    for k in range(2):
        d.rectangle([512 + k * 256, 256, 767 + k * 256, 511], fill=(9, 12, 12))
    a = np.asarray(scr, np.float32)
    a = a + ndi.gaussian_filter(a, (3, 3, 0)) * .7
    a *= (.78 + .22 * (np.arange(512) % 4 < 2))[:, None, None]
    im.paste(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), (0, 512))
    return im


# -- vending, medicine, crates ---------------------------------------------------------------------
@art("vending", 512, 1024, None)
def _(w, h):
    c = Card(w, h, RED)
    c.rays(256, 200, 700, 22, (206, 78, 46))
    c.rect(0, 0, w, 330, None)
    c.text(256, 92, "Fizz", "script", 150, CREAM), c.text(256, 208, "HOPPER", "slab", 84, MUST, width=440)
    c.text(256, 282, "the drink that goes down", "bold", 40, CREAM, width=440)
    c.rect(36, 330, 476, 850, (24, 30, 32), 14)
    for r in range(4):
        for k in range(6):
            x, y = 80 + k * 70, 352 + r * 122
            col = [(196, 70, 44), (66, 130, 128), (222, 164, 60), (130, 150, 80)][(r + k // 3) % 4]
            if (r * 6 + k) % 7 == 3:
                continue
            c.rect(x - 24, y, x + 24, y + 86, col, 8), c.rect(x - 24, y + 26, x + 24, y + 56, CREAM), c.text(x, y + 42, "Fizz", "script", 20, col)
            c.rect(x - 20, y - 4, x + 20, y + 3, (190, 190, 184), 3)
        c.rect(40, 352 + r * 122 + 90, 472, 352 + r * 122 + 100, (120, 120, 116))
    c.rect(36, 872, 476, 1000, INK, 10), c.text(256, 906, "EXACT TOKENS ONLY", "bold", 34, MUST)
    c.text(256, 960, "Now with minerals", "script", 38, CREAM)
    return aged(c.out(), 4, False, .8)


@art("stencil", 512, 512, None)
def _(w, h):
    """Crate and drum labels, 2 x 2 cells of 256."""
    c = Card(w, h, (206, 196, 168))
    c.rect(0, 0, 256, 256, (206, 196, 168)), logo(c, 128, 92, 58, INK, (206, 196, 168)), c.text(128, 182, "HALDEN DEEP", "bebas", 46, INK), c.text(128, 222, "STATION NINE STORES", "bold", 24, INK)
    c.rect(256, 0, 512, 256, MUST), triangle(c, 384, 108, 78, flame), c.text(384, 206, "EXPLOSIVE", "slab", 38, INK, width=230), c.text(384, 238, "Keep cool. Do not shoot.", "bold", 21, INK)
    c.rect(0, 256, 256, 512, CREAM), c.rect(103, 286, 153, 426, RED), c.rect(58, 331, 198, 381, RED), c.text(128, 466, "MEDICAL", "slab", 42, RED)
    c.rect(256, 256, 512, 512, TEAL), c.text(384, 330, "RATIONS", "slab", 50, CREAM, width=220), c.text(384, 390, "Stew, assorted", "script", 34, MUST), c.text(384, 440, "24 x 400 g", "bold", 34, CREAM)
    return aged(c.out(), 8, False, .6)


# -- Dr Vance's papers --------------------------------------------------------------------------------
PENCIL, SEPIA, INKB = (74, 70, 72), (104, 74, 50), (38, 50, 86)


def pencil(c, pts, col=PENCIL, w=1.6, seed=0, wob=1.6, passes=2):
    """Hand-drawn line: resampled, wobbled, gone over twice."""
    rng = random.Random(seed + len(pts) * 7 + int(pts[0][0]))
    for k in range(passes):
        out, ph = [], rng.uniform(0, 9)
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            n = max(1, int(math.hypot(x1 - x0, y1 - y0) / 7))
            for i in range(n):
                t = i / n
                out.append((x0 + (x1 - x0) * t + wob * math.sin(ph + len(out) * .45), y0 + (y1 - y0) * t + wob * math.cos(ph * 1.7 + len(out) * .37)))
        out.append(pts[-1])
        c.line(out, col, w * (1 if k == 0 else .6))


def curve(cx, cy, rx, ry, a0, a1, n=24, spin=0):
    s, k = math.sin(spin), math.cos(spin)
    out = []
    for i in range(n + 1):
        t = math.radians(a0 + (a1 - a0) * i / n)
        x, y = rx * math.cos(t), ry * math.sin(t)
        out.append((cx + x * k - y * s, cy + x * s + y * k))
    return out


def scribble(c, x, y, w, lines, col=INKB, size=22, gap=26):
    for i, t in enumerate(lines):
        c.text(x, y + i * gap, t, "hand", size, col, "lm", width=w)


def hatch(c, x, y, w, h, n, col=(150, 142, 134)):
    for i in range(n):
        c.line([(x + w * i / n, y + h), (x + w * i / n + h * .5, y)], col, 1)


@art("vance_papers", 1024, 1024, None)
def _(w, h):
    P1, P2 = (234, 224, 198), (226, 214, 184)
    c = Card(w, h, P2)
    # sketchbook spread 0..512 x 0..384
    c.rect(0, 0, 255, 384, P1), c.rect(257, 0, 512, 384, P1), c.rect(250, 0, 262, 384, (190, 176, 148))
    x, y = 122, 150  # the pale one, resting
    pencil(c, curve(x, y, 78, 44, 175, 365)), pencil(c, curve(x - 14, y - 4, 56, 30, 180, 350)), pencil(c, curve(x - 62, y + 14, 34, 40, 90, 290, spin=.3))
    for k in range(5):
        pencil(c, curve(x - 10 + k * 20, y - 4, 10, 40 - k * 4, 200, 330), seed=k)
    for k, (dx, l) in enumerate(((-52, 60), (-24, 66), (14, 64), (48, 58), (70, 46))):
        pencil(c, [(x + dx, y + 14), (x + dx - 12 + k * 6, y + 36), (x + dx - 4 + k * 4, y + 14 + l)], seed=k + 9)
    hatch(c, x - 40, y + 8, 90, 26, 16)
    scribble(c, 22, 262, 220, ["it was asleep, I think", "the plates are warm", "carries its dead home", "I sat with it an hour"])
    for i in range(3):  # shells and a frond on the right page
        px_, py = 330 + i * 62, 74 + (i % 2) * 26
        for k in range(4):
            pencil(c, curve(px_, py, 24 - k * 6, 20 - k * 5, 0, 330), seed=i * 5 + k, w=1.2)
    pencil(c, [(384, 330), (380, 270), (392, 210), (420, 160)])
    for k in range(9):
        t = k / 9
        for s_ in (-1, 1):
            pencil(c, [(384 + 20 * t * t * 1.6, 330 - 165 * t), (384 + s_ * (46 - 34 * t), 312 - 165 * t)], w=1.1, seed=k)
    scribble(c, 276, 130, 220, ["gives light when touched"], size=20), scribble(c, 276, 356, 220, ["Middle Pool, day 71"], size=20)
    # notes 512..1024 x 0..384
    c.rect(514, 0, 766, 384, (238, 232, 214)), c.rect(770, 0, 1024, 384, (232, 226, 206))
    c.text(526, 26, "Pump Four, my own timing", "hand", 24, INKB, "lm")
    for k in range(14):  # pulse trace, one night
        x0, y0 = 528 + (k % 7) * 33, 84 + (k // 7) * 74
        c.line([(x0, y0), (x0 + 10, y0), (x0 + 13, y0 - 30), (x0 + 17, y0 + 14), (x0 + 21, y0), (x0 + 33, y0)], RED, 1.8)
    scribble(c, 526, 206, 230, ["9 s.  9 s.  9 s.", "after blasting: 6 s", "next morning: 9 s", "", "machines do not flinch."], size=26, gap=32)
    for k in range(5):
        c.line([(784, 60 + k * 12), (1010, 60 + k * 12)], INK, 1)
    for k, (dx, dy) in enumerate(((20, 24), (62, 12), (110, 36), (160, 48), (204, 60))):
        c.disc(790 + dx, 60 + dy, 7, INK if k < 3 else None, INK, 2, ry=5), c.line([(797 + dx, 60 + dy), (797 + dx, 26 + dy)], INK, 1.6)
    scribble(c, 786, 150, 226, ["I hum this", "it hums that", "always a fifth below", "", "try words?", "who taught it manners"], size=26, gap=33)
    # flashcards, 256 x 160 each
    for i, t in enumerate(("HELLO", "PLEASE", "", "")):
        x0 = i * 256
        c.rect(x0 + 1, 386, x0 + 255, 543, (240, 232, 210) if i != 3 else (226, 210, 176)), c.rect(x0 + 9, 394, x0 + 247, 535, None, 6, RED if i < 2 else (196, 180, 150), 3)
        if t:
            c.text(x0 + 128, 466, t, "slab", 60, INK, width=212)
    # photograph 0..256 x 544..736: two people and a boat on a beach
    c.rect(0, 544, 256, 736, (236, 228, 208)), c.rect(12, 556, 244, 724, (190, 166, 130)), c.rect(12, 640, 244, 668, (150, 126, 94)), c.rect(12, 668, 244, 724, (206, 184, 148))
    c.poly([(150, 676), (232, 670), (222, 694), (162, 696)], (92, 72, 52)), c.line([(188, 672), (190, 590)], (92, 72, 52), 3), c.poly([(192, 594), (192, 662), (226, 658)], (222, 206, 176))
    for x0, k, d in ((78, 1.0, (70, 52, 40)), (112, .62, (110, 84, 62))):
        c.poly([(x0 - 13 * k, 708), (x0 - 16 * k, 652 + (1 - k) * 60), (x0 + 16 * k, 652 + (1 - k) * 60), (x0 + 13 * k, 708)], d), c.disc(x0, 640 + (1 - k) * 62, 11 * k, (214, 188, 150))
        c.d.pieslice([(x0 - 13 * k) * SS, (640 + (1 - k) * 62 - 14 * k) * SS, (x0 + 13 * k) * SS, (640 + (1 - k) * 62 + 12 * k) * SS], 170, 370, fill=(74, 48, 34))
    c.line([(92, 672), (104, 684)], (70, 52, 40), 5)
    # pressed plants, three sheets 256 x 340 from (256, 544)
    G = [(96, 104, 52), (126, 98, 58), (74, 96, 70)]
    for i in range(3):
        x0, y0 = 256 + i * 256, 544
        c.rect(x0 + 1, y0, x0 + 255, y0 + 340, (238, 230, 206)), c.rect(x0 + 60, y0 + 296, x0 + 240, y0 + 328, (250, 244, 224), 0, (170, 150, 120), 1)
        c.text(x0 + 150, y0 + 312, ("no Latin name yet", "likes the warm wall", "opens at low tide")[i], "hand", 24, INKB, width=170)
        cx, g = x0 + 128, G[i]
        stem = [(cx + 14 * math.sin(t * 2.2 + i), y0 + 280 - 236 * t) for t in [k / 16 for k in range(17)]]
        c.line(stem, g, 4)
        for k in range(3, 17):
            sx, sy = stem[k]
            for s_ in (-1, 1):
                if i == 0:
                    L = 64 * math.sin(math.pi * k / 18)
                    c.poly([(sx, sy), (sx + s_ * L * .5, sy - 16), (sx + s_ * L, sy - 10), (sx + s_ * L * .5, sy - 2)], g)
                elif i == 1 and k % 3 == 0:
                    c.d.polygon(c.s(curve(sx + s_ * 34, sy - 12, 32, 17, 0, 360, spin=-s_ * .5)), fill=g), c.line([(sx, sy), (sx + s_ * 60, sy - 24)], (90, 66, 40), 1.5)
                elif i == 2:
                    c.line([(sx, sy), (sx + s_ * 30, sy - 22), (sx + s_ * (44 - k), sy - 44)], g, 2.4), c.disc(sx + s_ * (44 - k), sy - 46, 4, (150, 176, 150))
        for yy_ in (70, 200):
            c.rect(cx - 26, y0 + yy_, cx + 26, y0 + yy_ + 9, (246, 240, 222), 0, (204, 192, 160), 1)
    # jar labels, 128 x 64
    for i, t in enumerate(("pool 1", "pool 2", "warm!", "sings", "day 64", "do not eat", "asleep", "mine")):
        x0, y0 = i % 2 * 128, 740 + i // 2 * 70
        c.rect(x0 + 3, y0 + 3, x0 + 125, y0 + 65, (240, 230, 200), 6, RED, 2), c.text(x0 + 64, y0 + 35, t, "hand", 34, INKB, width=104)
    # strips: a ruler and a spare lined page
    c.rect(256, 886, 1024, 1024, (232, 224, 200))
    for k in range(6):
        c.line([(262, 908 + k * 20), (1018, 908 + k * 20)], (170, 186, 200), 1)
    scribble(c, 280, 900, 720, ["Supplies: tea (last), film, lamp oil, pencils, patience", "Tell the station about the drill. Tell them again.", "It stops when I stop. It waits for me to start.", "If anyone finds this, please water the plants."], size=30, gap=32)
    return aged(c.out(), 21, True, .35)


@art("vance_chart", 1024, 683, None)
def _(w, h):
    """Her chart of drift: a coast, a track that hugs it, and a small moon at every night's rest."""
    c = Card(w, h, (214, 200, 164))
    for k in range(1, 8):
        c.line([(k * 128, 24), (k * 128, h - 24)], (188, 176, 146), 1)
    for k in range(1, 5):
        c.line([(24, k * 136), (w - 24, k * 136)], (188, 176, 146), 1)
    c.rect(22, 22, w - 22, h - 22, None, 0, INKB, 2), c.rect(28, 28, w - 28, h - 28, None, 0, INKB, 1)
    rng = random.Random(8)
    coast = []
    for i in range(120):
        t = i / 119
        coast.append((40 + 940 * t, 250 - 120 * math.sin(t * 3.0 + .2) + 34 * math.sin(t * 17) + rng.uniform(-6, 6) + 120 * t))
    c.poly([(40, 34), *coast, (990, 34)], (198, 178, 132))
    c.line(coast, INK, 3.2)
    for k in range(3):
        c.line([(x, y + 9 + k * 8) for x, y in coast], (120, 140, 156), 1)
    for x, y, r in ((300, 330, 20), (560, 300, 22), (596, 326, 10), (842, 400, 16)):
        pts = [(x + math.cos(a) * r * rng.uniform(.7, 1.2), y + math.sin(a) * r * .7 * rng.uniform(.7, 1.2)) for a in [math.tau * j / 14 for j in range(14)]]
        c.poly(pts, (198, 178, 132)), c.line([*pts, pts[0]], INK, 2)
    # the track
    tr = [(90 + 860 * t, 520 - 110 * math.sin(t * 3.1) + 40 * math.sin(t * 9.4) + 40 * t) for t in [i / 60 for i in range(61)]]
    for i in range(0, 60, 1):
        if i % 2 == 0:
            c.line([tr[i], tr[i + 1]], RED, 3.4)
    for n, i in enumerate(range(3, 60, 6)):
        (x, y), (x2, y2) = tr[i], tr[i + 1]
        a = math.atan2(y2 - y, x2 - x)
        c.disc(x, y, 11, (240, 232, 208), INKB, 2), c.disc(x + 4, y - 3, 8, (214, 200, 164))  # a moon: she slept here
        c.text(x, y + 25, f"{(n * 11) % 30 + 1}/{4 + n // 3}", "hand", 24, INKB)
        # the island itself, always the same way round
        ox, oy = x + 30 * math.sin(a), y - 34
        c.d.polygon(c.s(curve(ox, oy, 15, 6.5, 0, 360, spin=a)), outline=INK, width=3)
    c.text(74, 74, "DRIFT", "hand", 74, INKB, "lm"), c.text(76, 124, "since spring, by the stars", "hand", 34, INKB, "lm")
    c.text(150, 630, "forty kilometres", "hand", 40, INKB, "lm"), c.text(400, 634, "never at night. not an inch.", "hand", 34, RED, "lm")
    c.text(560, 84, "why does it", "hand", 34, INKB), c.text(560, 114, "follow the coast?", "hand", 34, INKB)
    cx, cy = 930, 92
    for i in range(8):
        a, r = math.tau * i / 8 - math.pi / 2, 40 if i % 2 == 0 else 20
        c.poly([(cx + math.cos(a) * r, cy + math.sin(a) * r), (cx + math.cos(a + .3) * 9, cy + math.sin(a + .3) * 9), (cx + math.cos(a - .3) * 9, cy + math.sin(a - .3) * 9)], INKB)
    c.text(cx, cy - 52, "N", "hand", 30, INKB)
    im = np.asarray(aged(c.out(), 33, True, .8), np.float32)
    yy, xx = np.mgrid[0:h, 0:w]
    im *= (.95 + .05 * np.sin(xx * 2.1) * np.sin(yy * 2.1))[..., None]  # canvas
    return Image.fromarray(np.clip(im, 0, 255).astype(np.uint8))


@art("growth_rings", 1024, 1024, None)
def _(w, h):
    """End grain of a pillar that turns out to have grown: rings in pairs, thick and thin, one for every year."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = xx / 512 - 1.06, yy / 512 - .97
    a = np.arctan2(y, x)
    r = np.hypot(x, y) * (1 + .035 * np.sin(a * 3 + 1) + .025 * np.sin(a * 7) + .02 * np.sin(a * 13 + 2)) + .035 * (noise(h, w, 240, 61) - .5)
    ph = r * 34 + 1.6 * np.sin(r * 9)
    f = ph % 1
    dark = np.exp(-((f - .5) / .10) ** 2) + .45 * np.exp(-((f - .82) / .05) ** 2)
    n, fine = noise(h, w, 200, 62), noise(h, w, 6, 63, 3)
    scar = np.exp(-((r - .62) / .012) ** 2) * (np.abs(a - .6) < .7)
    col = np.array([206, 194, 168], np.float32) * (.86 + .16 * n + .08 * fine)[..., None]
    col = col * (1 - .52 * np.clip(dark, 0, 1)[..., None] * np.array([.75, .95, 1.15])) * (1 - .5 * scar)[..., None]
    rad = np.exp(-((np.sin(a * 23 + 3 * noise(h, w, 90, 64))) / .05) ** 2) * (r > .12)
    col = col * (1 - .10 * rad)[..., None] * (1 - .45 * np.exp(-(r / .07) ** 2))[..., None]
    return Image.fromarray(np.clip(col, 0, 255).astype(np.uint8))


STAKES = {"walls": ("PLEASE DO NOT", "TOUCH THE WALLS", "They are drying!", MUST), "progress": ("PARDON OUR", "PROGRESS", "Tomorrow comes through here", CREAM),
          "smile": ("YOU ARE NOW", "4 KM DEEP", "Smile! It suits you.", CREAM), "bucket": ("AMBER IS MONEY", "MIND THE DRIPS", "One drop, one hour's pay", MUST)}
for _k, (_a, _b, _c, _bg) in STAKES.items():
    @art(f"stake_{_k}", 512, 320, "enamel", .7)
    def _(w, h, a=_a, b=_b, t=_c, bg=_bg):
        c = Card(w, h, bg)
        c.rect(10, 10, w - 10, h - 10, None, 14, TEAL if bg == CREAM else INK, 8)
        c.text(256, 74, a, "bebas", 66, INK, width=440), c.text(256, 154, b, "slab", 62, RED if bg == CREAM else INK, width=450)
        c.text(256, 222, t, "script", 38, TEAL if bg == CREAM else RED, width=440)
        logo(c, 60, 272, 20, INK, bg), c.text(92, 274, "HALDEN DEEP", "bebas", 34, INK, "lm"), c.disc(446, 266, 26, MUST if bg == CREAM else CREAM), c.disc(437, 260, 3, INK), c.disc(455, 260, 3, INK)
        c.d.arc([(432) * SS, 256 * SS, 460 * SS, 282 * SS], 20, 160, fill=INK, width=3 * SS)
        return c


@art("rig_plates", 1024, 1024, "enamel", .8)
def _(w, h):
    """Plates for the rig: three feed lines, the capsule, the cabin, a dial without a needle, hoses."""
    c = Card(w, h, INK)

    def plate(x, y, pw, ph, bg, line):
        c.rect(x + 3, y + 3, x + pw - 3, y + ph - 3, bg), c.rect(x + 14, y + 14, x + pw - 14, y + ph - 14, None, 10, line, 6)
    for i, (x, y, name, tag) in enumerate(((0, 0, "ONE", "Turn right to shut. Sign the book."), (512, 0, "TWO", "Turn right to shut. Then say why."), (0, 256, "THREE", "Turn right to shut. Nobody ever has."))):
        plate(x, y, 512, 256, CREAM, TEAL)
        c.text(x + 256, y + 58, "AMBER FEED LINE", "bebas", 54, INK), c.text(x + 256, y + 132, name, "slab", 82, RED), c.text(x + 256, y + 206, tag, "med", 30, INK, width=450)
    plate(512, 256, 512, 256, RED, CREAM)
    c.text(768, 318, "ESCAPE CAPSULE", "bebas", 74, CREAM, width=450), c.text(768, 390, "SEATS SIX. FLOATS ANYWAY.", "bold", 40, CREAM, width=440), c.text(768, 450, "Please queue in order of seniority", "script", 32, (240, 200, 120), width=440)
    # dial without a needle
    c.rect(0, 512, 256, 768, (24, 26, 28)), c.disc(128, 640, 122, CREAM)
    c.d.arc([(128 - 96) * SS, (640 - 96) * SS, (128 + 96) * SS, (640 + 96) * SS], -35, 45, fill=RED, width=13 * SS)
    for i in range(31):
        t = math.radians(135 + 270 * i / 30)
        k = 78 if i % 5 == 0 else 90
        c.line([(128 + math.cos(t) * k, 640 + math.sin(t) * k), (128 + math.cos(t) * 104, 640 + math.sin(t) * 104)], INK, 5 if i % 5 == 0 else 2)
    c.text(128, 700, "FLOW", "bebas", 34, INK), c.text(128, 728, "HALDEN", "med", 18, INK)
    plate(256, 512, 768, 256, TEAL, CREAM)
    c.text(640, 590, "DRILL CONTROL", "slab", 78, CREAM, width=690), c.text(640, 672, "Knock. Wait. Wipe your boots. Tea is at four.", "med", 32, CREAM, width=700)
    plate(0, 768, 512, 256, MUST, INK)
    c.text(256, 850, "DRILLING MUD", "slab", 54, INK, width=440), c.text(256, 930, "NOT CHOCOLATE", "bebas", 58, RED, width=440)
    plate(512, 768, 512, 256, CREAM, RED)
    c.text(768, 846, "FIRE HOSE", "slab", 62, RED, width=440), c.text(768, 926, "For fires. Not for football.", "script", 40, INK, width=440)
    return c


@art("crew_papers", 1024, 1024, None)
def _(w, h):
    """Everything the crew pinned up, read, posted and played with. Becomes the shared material mat_papers."""
    c = Card(w, h, (206, 192, 160))
    P1, P2, P3 = (232, 224, 202), (222, 208, 172), (238, 232, 216)
    blue, sea, skin = (74, 112, 150), (96, 150, 160), (222, 178, 142)
    R = random.Random(9)

    def lines(x0, x1, y, n, dy=7, col=(120, 116, 108), t=2):
        for i in range(n):
            c.line([(x0, y + i * dy), (x1 - (R.random() * .3 * (x1 - x0) if i % 5 == 4 else 0), y + i * dy)], col, t)
    # house newspaper 0-256 x 0-352
    c.rect(0, 0, 256, 352, P2), c.text(128, 30, "The Ninth", "script", 46, INK), c.line([(10, 54), (246, 54)], INK, 2), c.text(128, 64, "THE PAPER OF STATION NINE", "med", 13, INK)
    c.text(128, 96, "DEEPER THAN EVER!", "slab", 25, INK, width=236), c.rect(12, 116, 132, 206, (150, 146, 134)), c.poly([(12, 206), (60, 140), (84, 170), (104, 150), (132, 206)], (84, 82, 78)), miner(c, 96, 204, .42, (60, 60, 60), (200, 196, 184), (230, 226, 210))
    lines(142, 246, 122, 13), lines(12, 122, 218, 18), lines(134, 246, 218, 8), c.text(190, 286, "WHO TOOK THE", "bebas", 20, INK), c.text(190, 306, "CUSTARD?", "slab", 22, RED, width=108), lines(134, 246, 324, 3)
    # rota 256-512 x 0-352
    c.rect(256, 0, 512, 352, P3), c.rect(256, 0, 512, 40, TEAL), c.text(384, 21, "WASHING-UP ROTA", "bebas", 32, CREAM)
    for i in range(9):
        c.line([(264, 74 + i * 30), (504, 74 + i * 30)], INK, 1.5)
    for i in range(6):
        c.line([(330 + i * 34.8, 50), (330 + i * 34.8, 314)], INK, 1.5)
    for i, n in enumerate(("Pavel", "Ines", "Big Tom", "Little Tom", "Maud", "Ravi", "Astrid", "Chief")):
        c.text(268, 90 + i * 30, n, "hand", 25, blue, "lm", width=60)
        for d in range(5):
            if (i * 3 + d * 5) % 7 < 3:
                c.line([(340 + d * 34.8, 88 + i * 30), (346 + d * 34.8, 95 + i * 30), (356 + d * 34.8, 80 + i * 30)], RED if n == "Chief" else INK, 2.5)
    c.text(384, 334, "Chief: YOU LIVE HERE TOO", "hand", 27, RED, width=240)
    # a child's drawing 512-768 x 0-256: dad goes to work
    c.rect(512, 0, 768, 256, P3), c.rect(512, 112, 768, 256, (150, 112, 78))
    for i in range(26):
        c.line([(514 + i * 10, 113), (517 + i * 10, 100 + (i * 7) % 5)], (120, 168, 92), 4)
    c.rect(536, 62, 588, 112, (240, 214, 150), 0, (120, 80, 50), 4), c.poly([(528, 64), (562, 34), (596, 64)], (196, 70, 50)), c.rect(556, 84, 570, 112, (120, 80, 50))
    c.disc(740, 22, 18, (240, 190, 60))
    c.rect(644, 104, 694, 214, (84, 66, 54)), c.line([(669, 56), (669, 160)], INK, 3), c.line([(646, 112), (669, 54), (692, 112)], INK, 4)
    c.rect(650, 160, 688, 208, (222, 208, 172), 0, INK, 3), c.disc(669, 176, 9, skin), c.poly([(658, 172), (680, 172), (669, 160)], (240, 190, 60)), c.line([(669, 185), (669, 204)], blue, 6), c.line([(658, 184), (669, 192), (680, 184)], blue, 4)
    for x, y in ((610, 92), (600, 96)):
        c.disc(x, y, 6, skin), c.line([(x, y + 6), (x, y + 18)], (196, 70, 50), 5)
    c.text(616, 20, "MY DAD GOS DOWN", "hand", 30, RED, width=190), c.text(576, 236, "to werk", "hand", 38, CREAM)
    # darts league 768-1024 x 0-256
    c.rect(768, 0, 1024, 256, MUST), c.rect(778, 10, 1014, 246, None, 6, INK, 3), c.text(896, 38, "DARTS LEAGUE", "slab", 28, INK, width=216)
    for i, (n, v) in enumerate((("Drills", "24"), ("Pumps", "22"), ("Kitchen", "31"), ("Survey", "9"), ("Management", "0"))):
        c.text(794, 78 + i * 32, n, "bold", 26, INK, "lm"), c.text(996, 78 + i * 32, v, "bold", 28, RED, "rm"), c.line([(792, 94 + i * 32), (998, 94 + i * 32)], (170, 116, 30), 1.5)
    # postcard 512-768 x 256-416
    c.rect(512, 256, 768, 416, P3), c.rect(520, 264, 760, 408, (240, 196, 140)), c.disc(690, 330, 26, (240, 120, 70)), c.rect(520, 336, 760, 408, sea), c.poly([(560, 336), (590, 290), (596, 336)], CREAM), c.poly([(552, 336), (612, 336), (602, 348), (562, 348)], RED)
    c.text(640, 386, "Wish you were up here", "script", 25, CREAM, width=220)
    # birthday card 768-1024 x 256-416
    c.rect(768, 256, 1024, 416, (196, 92, 74)), c.rect(850, 320, 942, 384, CREAM), c.rect(850, 340, 942, 352, MUST)
    for i in range(5):
        c.line([(862 + i * 17, 320), (862 + i * 17, 302)], (120, 170, 180), 4), c.disc(862 + i * 17, 297, 4, (255, 226, 130))
    c.text(896, 278, "FORTY!", "fat", 34, CREAM), c.text(896, 401, "and still no sunlight", "script", 21, CREAM)
    # photographs 0-512 x 352-512
    for i in range(4):
        x = i * 128
        c.rect(x, 352, x + 128, 512, P3)
        sky, gr = ((196, 178, 142), (124, 104, 78)) if i % 2 == 0 else ((178, 184, 170), (92, 100, 88))
        c.rect(x + 9, 361, x + 119, 480, sky), c.rect(x + 9, 440, x + 119, 480, gr)
        if i == 0:  # two on a bench
            for dx, col in ((44, (92, 70, 58)), (80, (70, 84, 92))):
                c.disc(x + dx, 408, 13, (206, 170, 136)), c.d.pieslice([(x + dx - 15) * SS, 392 * SS, (x + dx + 15) * SS, 420 * SS], 180, 360, fill=(70, 50, 40)), c.poly([(x + dx - 20, 474), (x + dx - 15, 422), (x + dx + 15, 422), (x + dx + 20, 474)], col)
        elif i == 1:  # a dog
            c.d.ellipse([(x + 36) * SS, 418 * SS, (x + 92) * SS, 456 * SS], fill=(110, 78, 50)), c.disc(x + 92, 412, 14, (110, 78, 50)), c.poly([(x + 84, 402), (x + 78, 424), (x + 90, 412)], (70, 48, 32))
            for dx in (46, 56, 78, 86):
                c.line([(x + dx, 446), (x + dx, 470)], (110, 78, 50), 6)
            c.line([(x + 38, 428), (x + 22, 408)], (110, 78, 50), 6), c.disc(x + 97, 409, 2, INK)
        elif i == 2:  # the crew
            for k in range(5):
                miner(c, x + 24 + k * 20, 474 - (k % 2) * 8, .44, ((90, 110, 110), (130, 80, 60))[k % 2], (212, 178, 144), (206, 160, 80))
        else:  # a house by the sea
            c.rect(x + 40, 408, x + 92, 452, (216, 206, 184)), c.poly([(x + 34, 410), (x + 66, 384), (x + 98, 410)], (140, 66, 50)), c.rect(x + 60, 428, x + 72, 452, (80, 60, 48)), c.rect(x + 46, 418, x + 56, 428, (90, 110, 130))
        c.text(x + 64, 496, ("Mum & Sol", "PILCHARD", "shift B!!", "home")[i], "hand", 27, blue)
    # menu 512-768 x 416-768
    c.rect(512, 416, 768, 768, (54, 58, 56)), c.rect(520, 424, 760, 760, None, 4, (150, 110, 70), 6), c.text(640, 456, "TODAY", "script", 42, CREAM)
    for i, (t, col) in enumerate((("soup", CREAM), ("pie (don't ask)", CREAM), ("mash", CREAM), ("mash, fried", CREAM), ("tinned peaches", (244, 190, 120)), ("tea", CREAM), ("more tea", CREAM))):
        c.text(640, 500 + i * 33, t, "hand", 38, col)
    c.text(640, 740, "NO AMBER IN THE KITCHEN", "bebas", 22, (240, 130, 100))
    # lost notice 768-1024 x 416-608
    c.rect(768, 416, 1024, 608, P1), c.text(896, 442, "LOST", "slab", 44, RED), c.text(896, 480, "one boot, left, size 11", "hand", 34, INK)
    c.poly([(850, 500), (884, 500), (886, 540), (930, 552), (934, 572), (850, 572)], (96, 62, 40)), c.rect(846, 570, 938, 580, INK), c.text(896, 594, "It went into the wall. I am not joking.", "hand", 24, INKB, width=240)
    # playing cards 0-480 x 512-648 (five, 96 x 136), then a beer mat
    for i, (n, suit) in enumerate((("A", 0), ("9", 1), ("Q", 0), ("4", 1), ("", 2))):
        x = i * 96
        c.rect(x, 512, x + 96, 648, (244, 238, 224))
        if suit == 2:
            c.rect(x + 7, 519, x + 89, 641, (158, 52, 44), 4)
            for k in range(6):
                for m in range(8):
                    c.disc(x + 17 + k * 12.4, 530 + m * 14.4, 3, (232, 200, 170))
            continue
        col = INK if suit == 0 else (178, 44, 36)
        c.text(x + 16, 534, n, "bold", 30, col), c.text(x + 80, 628, n, "bold", 30, col)
        if suit == 0:
            c.poly([(x + 48, 548), (x + 76, 586), (x + 20, 586)], col), c.disc(x + 34, 588, 14, col), c.disc(x + 62, 588, 14, col), c.poly([(x + 48, 586), (x + 58, 612), (x + 38, 612)], col)
        else:
            c.poly([(x + 48, 544), (x + 74, 580), (x + 48, 616), (x + 22, 580)], col)
    c.rect(480, 512, 512, 648, (140, 96, 60))
    # magazine 0-256 x 648-1000
    c.rect(0, 648, 256, 1000, (212, 120, 70)), c.text(128, 684, "DEEP LIVING", "fat", 48, CREAM, width=236), c.rect(24, 716, 232, 900, (240, 206, 140)), c.disc(128, 806, 60, (196, 92, 66)), c.disc(128, 806, 40, (240, 180, 90))
    c.rect(40, 860, 216, 892, (110, 70, 50)), c.rect(60, 842, 116, 862, TEAL), c.rect(130, 836, 196, 862, (150, 60, 50))
    c.text(128, 924, "10 rugs for a windowless room", "bold", 22, INK, width=236), c.text(128, 954, "Curtains: do you need them?", "script", 25, CREAM, width=236), c.text(128, 982, "No. 41", "med", 18, INK)
    # crossword 256-512 x 648-1000
    c.rect(256, 648, 512, 1000, P1), c.text(384, 672, "CROSSWORD", "bebas", 34, INK)
    for i in range(9):
        for j in range(9):
            black = (i * 5 + j * 3 + i * j) % 4 == 0
            c.rect(276 + i * 24, 694 + j * 24, 299 + i * 24, 717 + j * 24, INK if black else (244, 240, 228))
            if not black and R.random() < .5:
                c.text(288 + i * 24, 707 + j * 24, R.choice("ABDEHILNORSTU"), "hand", 27, blue)
    lines(276, 380, 926, 9), lines(392, 494, 926, 9)
    # letter 768-1024 x 608-768
    c.rect(768, 608, 1024, 768, P3)
    for i, t in enumerate(("Dear Lena,", "Tinned peaches again. Big Tom is", "teaching me darts. I hit the cook.", "Home by the ninth.", "Keep the porch light on.   P.")):
        c.text(782, 630 + i * 28, t, "hand", 27, blue, "lm", width=232)
    # book spines 512-1024 x 768-896, 16 of 32
    cols = [(120, 48, 40), (52, 80, 92), (180, 140, 70), (70, 90, 62), (96, 62, 84), (200, 186, 150), (44, 48, 56), (160, 84, 50)]
    for i in range(16):
        x = 512 + i * 32
        c.rect(x, 768, x + 32, 896, cols[(i * 3) % 8]), c.line([(x, 768), (x, 896)], (30, 26, 24), 3)
        k = (232, 214, 170) if (i * 3) % 8 != 5 else INK
        c.line([(x + 4, 782), (x + 28, 782)], k, 2), c.line([(x + 4, 882), (x + 28, 882)], k, 2), c.rect(x + 11, 794 + (i % 3) * 6, x + 21, 860 - (i % 4) * 8, k)
    # tin labels 512-1024 x 896-1024
    for i, (t, bg, fg) in enumerate((("BEANS", (62, 120, 116), CREAM), ("PEACHES", (236, 170, 90), RED), ("TEA", (150, 48, 38), CREAM), ("SOUP", (226, 214, 180), (150, 48, 38)))):
        x = 512 + i * 128
        c.rect(x, 896, x + 128, 1024, bg), c.rect(x, 908, x + 128, 914, fg), c.rect(x, 1006, x + 128, 1012, fg), c.disc(x + 64, 960, 38, None, fg, 3), c.text(x + 64, 960, t, "fat", 34, fg, width=112)
    c.rect(0, 1000, 512, 1024, (150, 120, 84))
    a = np.asarray(c.out(), np.float32) / 255
    a = a * .93 + .04
    a *= (.90 + .13 * noise(h, w, 60, 5) + .04 * noise(h, w, 3, 6, 2))[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


@art("late_papers", 512, 512, None)
def _(w, h):
    """The three papers that hint at the ending. Only the late_* models carry them."""
    c = Card(w, h, (206, 192, 160))
    P3, blue, skin = (238, 232, 216), (74, 112, 150), (222, 178, 142)
    c.rect(0, 0, 256, 256, P3)
    for y in range(150, 256, 7):
        c.line([(i * 16, y + 4 * math.sin(i * .9 + y)) for i in range(17)], (92, 150, 190), 4)
    isl = [(36 + 92 * (1 - math.cos(t)), 158 - 62 * math.sin(t)) for t in [math.pi * i / 14 for i in range(15)]]
    c.poly(isl, (120, 168, 92)), c.line(isl, (52, 92, 48), 4)
    c.disc(84, 128, 6, INK), c.disc(118, 128, 6, INK), c.d.arc([82 * SS, 126 * SS, 120 * SS, 154 * SS], 15, 165, fill=INK, width=4 * SS)
    c.line([(164, 118), (164, 74)], (120, 80, 50), 6), c.rect(152, 62, 178, 86, (196, 70, 50)), c.disc(226, 34, 22, (240, 190, 60))
    for i in range(8):
        a = math.tau * i / 8
        c.line([(226 + math.cos(a) * 26, 34 + math.sin(a) * 26), (226 + math.cos(a) * 36, 34 + math.sin(a) * 36)], (240, 190, 60), 4)
    c.line([(194, 150), (194, 118)], blue, 5), c.disc(194, 108, 9, skin), c.line([(182, 130), (206, 124)], blue, 4), c.text(96, 26, "DADS ILAND", "hand", 40, RED, width=180), c.text(78, 236, "it is smileing", "hand", 32, INKB)
    c.rect(0, 256, 256, 416, P3)
    for i, t in enumerate(("Dear Lena,", "Dreamt of the big heart again.", "Everyone has now. Cook says it is", "the cheese. Home by the ninth.", "Keep the porch light on.   P.")):
        c.text(14, 278 + i * 28, t, "hand", 27, blue, "lm", width=232)
    c.rect(256, 0, 512, 352, (212, 120, 70)), c.text(384, 36, "DEEP LIVING", "fat", 48, CREAM, width=236), c.rect(280, 68, 488, 252, (240, 206, 140)), c.disc(384, 158, 60, (196, 92, 66)), c.disc(384, 158, 40, (240, 180, 90))
    c.rect(296, 212, 472, 244, (110, 70, 50)), c.rect(316, 194, 372, 214, TEAL), c.rect(386, 188, 452, 214, (150, 60, 50))
    c.text(384, 276, "Is your ceiling breathing?", "script", 27, CREAM, width=236), c.text(384, 306, "10 rugs for a windowless room", "bold", 22, INK, width=236), c.text(384, 334, "No. 42", "med", 18, INK)
    a = np.asarray(c.out(), np.float32) / 255
    a = a * .93 + .04
    a *= (.90 + .13 * noise(h, w, 60, 5) + .04 * noise(h, w, 3, 6, 2))[..., None]
    return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


# -- decals ----------------------------------------------------------------------------------------
def decal(name, w, h):
    def wrap(fn):
        def go():
            thick = np.clip(fn(w, h), 0, 1.4)  # thickness of the film
            fine = noise(h, w, 5, 77, 3)
            alpha = np.clip(thick * 2.6, 0, 1) * (.86 + .14 * fine)
            t = np.clip(thick, 0, 1)[..., None]
            thin, deep = COLOURS.get(name.split("_")[0], ((.23, .014, .009), (.045, .004, .004)))
            rgb = np.array(thin) * (1 - t) + np.array(deep) * t
            rgb = rgb * (.85 + .3 * fine[..., None])
            out = np.dstack([np.clip(rgb, 0, 1) ** (1 / 2.2), alpha])
            Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(DECALS / f"{name}.png", optimize=True)
        JOBS["decal_" + name] = go
        return fn
    return wrap


COLOURS = {"rust": ((.24, .085, .03), (.09, .035, .018)), "damp": ((.05, .045, .035), (.02, .018, .015)), "scorch": ((.02, .018, .016), (.006, .006, .006)),
           "paint": ((.78, .14, .04), (.62, .09, .03)), "amber": ((.62, .20, .02), (.30, .06, .01))}


def splat(w, h, x, y, r, seed, spread=1.0, drops=60, direction=None):
    """Blob with ragged rim and thrown droplets."""
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ang = np.arctan2(yy - y, xx - x)
    d = np.hypot(xx - x, yy - y)
    rim = 1 + (noise(h, w, r * 1.5, seed + 100, 5) - .5) * 1.1 + sum(rng.uniform(.01, .045) * np.sin(ang * k + rng.uniform(0, 6)) for k in range(3, 19))
    out = np.clip((rim * r - d) / (r * .12), 0, 1) * (.35 + .5 * np.exp(-(d / r) ** 2) + .25 * np.exp(-((d - r * .82) / (r * .12)) ** 2))
    for _ in range(drops):
        a = rng.uniform(0, math.tau) if direction is None else direction + rng.normal(0, .45)
        L = r * (1 + abs(rng.normal(0, .7)) * spread + .1)
        s = r * rng.uniform(.012, .085) * (1.3 - min(1, (L / r - 1) / 3))
        px, py = x + math.cos(a) * L, y + math.sin(a) * L
        u, v = (xx - px) * math.cos(a) + (yy - py) * math.sin(a), -(xx - px) * math.sin(a) + (yy - py) * math.cos(a)
        out = np.maximum(out, np.clip((1 - np.hypot(u / (s * rng.uniform(1.2, 3)), v / s)) * 3, 0, 1) * .75)
    return out


def smear(w, h, x0, y0, x1, y1, width, seed, fade=1.0):
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    L = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / L, (y1 - y0) / L
    u, v = ((xx - x0) * ux + (yy - y0) * uy) / L, (-(xx - x0) * uy + (yy - y0) * ux)
    v = v + width * .22 * np.sin(u * 5 + seed)
    lanes = noise(h, w, 7, seed, 1)
    idx = np.clip((v / width + 1) * 40, 0, 79)
    prof = ndi.gaussian_filter1d(rng.random(80), 1.1)
    prof = (prof - prof.min()) / np.ptp(prof)
    lane = np.interp(idx.ravel(), np.arange(80), prof).reshape(idx.shape)
    end = .55 + .5 * lane
    body = np.clip((1 - np.abs(v) / width) * 5, 0, 1) * np.clip((u + .02) * 30, 0, 1) * np.clip((end * fade - u) * 5, 0, 1)
    return body * (.12 + .95 * lane * (1 - u * .75)) * (.75 + .4 * lanes)


def drips(base, n, seed, reach=.4):
    """Runs of liquid down from the wet parts."""
    h, w = base.shape
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    ys, xs = np.where(base > .45)
    for _ in range(n):
        i = rng.integers(len(xs))
        x, y, L, s = xs[i], ys[i], rng.uniform(.3, 1) * reach * h, rng.uniform(2.2, 5) * w / 512
        cx = x + 2.5 * np.sin(yy / 30 + i)
        ww = s * (1 + .9 * np.exp(-((yy - y - L) / (s * 2)) ** 2))
        m = np.clip((1 - np.abs(xx - cx) / ww) * 2.4, 0, 1) * (yy > y) * np.clip((y + L + s * 2.4 - yy) / s, 0, 1)
        base = np.maximum(base, m * .7)
    return base


def hand(w, h, cx, cy, k, seed, spin=0, left=False):
    """Palm and five fingers pressed on a wall; patchy where the skin did not touch."""
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    x, y = (xx - cx) / k, (yy - cy) / k
    a = math.radians(spin)
    x, y = x * math.cos(a) + y * math.sin(a), -x * math.sin(a) + y * math.cos(a)
    x = -x if left else x

    def cap(x0, y0, x1, y1, r0, r1):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((x - x0) * dx + (y - y0) * dy) / (dx * dx + dy * dy), 0, 1)
        return np.hypot(x - x0 - t * dx, y - y0 - t * dy) - (r0 + (r1 - r0) * t)

    fs = [(-.33, -.42, -.46, -.98, .1, .085), (-.12, -.5, -.16, -1.2, .105, .09), (.1, -.5, .14, -1.16, .105, .09), (.3, -.4, .42, -.92, .095, .08)]
    d = np.minimum(cap(-.12, -.1, .1, .12, .36, .32), cap(-.2, .2, .1, .28, .27, .24))
    out = np.clip(-d * 16, 0, 1) * np.clip(.45 + 1.1 * np.clip((np.hypot(x, y - .02) - .16) * 3, 0, 1), 0, 1)
    for f in fs:
        x0, y0, x1, y1, r0, r1 = f
        for p, q in ((.0, .30), (.38, .62), (.72, 1.0)):  # three pads per finger
            e = cap(x0 + (x1 - x0) * p, y0 + (y1 - y0) * p, x0 + (x1 - x0) * q, y0 + (y1 - y0) * q, r0, r1)
            out = np.maximum(out, np.clip(-e * 18, 0, 1))
    for p, q in ((.15, .5), (.62, 1.0)):
        out = np.maximum(out, np.clip(-cap(.3 + .38 * p, .1 - .42 * p, .3 + .38 * q, .1 - .42 * q, .12, .1) * 18, 0, 1))
    n = noise(h, w, k * .22, seed, 4)
    edge = ndi.gaussian_filter(out, k * .02)
    return np.clip(edge * (.25 + 1.0 * n), 0, 1) * np.clip((n - .16) * 6, 0, 1)


decal("blood_splat_1", 1024, 1024)(lambda w, h: splat(w, h, 512, 512, 210, 3, 1.1, 90))
decal("blood_splat_2", 1024, 1024)(lambda w, h: np.maximum(splat(w, h, 250, 512, 130, 8, 2.6, 130, 0), splat(w, h, 360, 470, 80, 9, 2, 30, .1)))
decal("blood_pool", 1024, 1024)(lambda w, h: np.maximum.reduce([splat(w, h, 480, 520, 300, 21, .2, 14), splat(w, h, 700, 600, 170, 22, .3, 8), splat(w, h, 360, 330, 130, 23, .3, 8)]) * 1.25)
decal("blood_smear_1", 1024, 512)(lambda w, h: np.maximum(smear(w, h, 70, 250, 960, 280, 110, 4), splat(w, h, 100, 250, 74, 5, .8, 20) * .8))
decal("blood_smear_2", 1024, 512)(lambda w, h: np.maximum(smear(w, h, 90, 120, 930, 400, 74, 6), smear(w, h, 60, 230, 700, 440, 40, 7)))
decal("blood_drag", 512, 1024)(lambda w, h: np.maximum(smear(w, h, 230, 1000, 270, 20, 120, 11, 1.7), smear(w, h, 330, 1010, 330, 60, 34, 12, 1.4)))
decal("blood_drips", 512, 1024)(lambda w, h: drips(splat(w, h, 256, 230, 110, 14, .9, 50), 13, 15, .6))
decal("blood_hand_1", 512, 512)(lambda w, h: hand(w, h, 256, 300, 180, 31))
decal("blood_hand_2", 512, 512)(lambda w, h: drips(hand(w, h, 250, 260, 160, 32, 24, True), 7, 33, .4))
decal("blood_hand_slide", 512, 1024)(lambda w, h: np.maximum(hand(w, h, 250, 270, 160, 34, -8), np.maximum.reduce([smear(w, h, 250 + dx, 250 + dy, 262 + dx * .7, 980, 17, 40 + i, 1.2) for i, (dx, dy) in enumerate(((-68, -100), (-24, -140), (22, -130), (66, -90), (0, 20)))]) * .8))
decal("blood_hands_many", 1024, 1024)(lambda w, h: np.maximum.reduce([hand(w, h, x, y, k, 50 + i, s, l) for i, (x, y, k, s, l) in enumerate(((210, 260, 120, -20, 0), (470, 330, 124, 8, 1), (760, 230, 118, 25, 0), (330, 640, 122, -35, 1), (610, 690, 126, 5, 0), (850, 600, 116, 40, 1)))]))
decal("rust_streaks", 512, 1024)(lambda w, h: drips(np.maximum.reduce([splat(w, h, x, 60 + x % 50, 26, x, .2, 4) * .8 for x in (90, 170, 260, 350, 430)]), 34, 5, .8) * .55 * (.5 + noise(h, w, 60, 5)))
decal("damp_patch", 1024, 1024)(lambda w, h: (lambda n, d: np.clip((1.05 - d + (n - .5) * .7) * 2.2, 0, 1) * .45 + .3 * np.exp(-((1.05 - d + (n - .5) * .7) / .05) ** 2))(noise(h, w, 300, 61, 6), np.hypot(*(np.mgrid[0:h, 0:w] / 512 - 1)) * 1.5))
decal("scorch", 1024, 1024)(lambda w, h: (lambda n, d: np.clip((1 - d * 1.15 + (n - .5) * .6), 0, 1) ** 1.3 * 1.1)(noise(h, w, 120, 71, 6), np.hypot(*(np.mgrid[0:h, 0:w] / 512 - 1))))
decal("amber_seep", 512, 1024)(lambda w, h: drips(splat(w, h, 256, 170, 90, 81, .3, 12), 16, 82, .7))


def survey(w, h):
    """Level mark sprayed on a wall: a line with an arrow up to it, dated by hand."""
    c = Card(w, h, (0, 0, 0))
    W = (255, 255, 255)
    c.line([(96, 92), (416, 88)], W, 20)
    for x, y in ((256, 396), (136, 372), (376, 368)):
        c.line([(256, 128), (x, y)], W, 20)
    c.text(256, 468, "P9  14/7", "hand", 100, W, stroke=2, sc=W)
    a = np.asarray(c.out().convert("L"), np.float32) / 255
    a = ndi.gaussian_filter(a, 3.2)
    return drips(a, 7, 9, .16) * .5 * (.75 + .4 * noise(h, w, 30, 91))


decal("paint_survey", 512, 512)(survey)


def crack(w, h):
    rng = random.Random(4)
    c = Card(w, h, (0, 0, 0))

    def go(x, y, a, L, t):
        while L > 0 and t > .4:
            nx, ny = x + math.cos(a) * 15, y + math.sin(a) * 15
            c.line([(x, y), (nx, ny)], (255,) * 3, t)
            if rng.random() < .13:
                go(nx, ny, a + rng.choice((-1, 1)) * rng.uniform(.5, 1.1), L * .5, t * .6)
            x, y, a, L, t = nx, ny, a + rng.gauss(0, .28), L - 15, t * .986
    for i in range(5):
        go(512, 512, i * 1.26 + rng.uniform(-.3, .3), 560, 8)
    return ndi.gaussian_filter(np.asarray(c.out().convert("L"), np.float32) / 255, .8)


COLOURS["crack"] = ((.02, .018, .016), (.008, .007, .006))
decal("crack", 1024, 1024)(crack)

want = sys.argv[2:]
for k, f in JOBS.items():
    if not want or any(fnmatch.fnmatch(k, x) for x in want):
        f()
        print(k)
