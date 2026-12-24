"""Draws the papers of this level: Vance's word cards, chart, drawings and notes. Run: python pictures.py
Her lettering is a small stroke alphabet drawn with a wobbling brush, so no font is needed."""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

OUT = Path(__file__).parent / "textures"
rng = np.random.default_rng(3)
# Letters on a 0..1 wide, 0 top..1 bottom box; a tuple of polylines
ABC = {
 "A": (((0, 1), (.45, 0), (.95, 1)), ((.2, .62), (.75, .6))), "B": (((.1, 0), (.1, 1)), ((.1, 0), (.7, .1), (.65, .42), (.1, .48), (.85, .62), (.75, .95), (.1, 1))),
 "C": (((.9, .15), (.5, 0), (.08, .35), (.1, .75), (.5, 1), (.92, .82)),), "D": (((.1, 0), (.1, 1)), ((.1, 0), (.65, .1), (.92, .5), (.65, .92), (.1, 1))),
 "E": (((.85, 0), (.1, .02), (.1, 1), (.88, .98)), ((.1, .5), (.7, .48))), "F": (((.85, 0), (.1, .02), (.1, 1)), ((.1, .5), (.7, .48))),
 "G": (((.9, .15), (.5, 0), (.08, .4), (.15, .85), (.55, 1), (.9, .85), (.9, .55), (.55, .55)),), "H": (((.1, 0), (.1, 1)), ((.85, 0), (.85, 1)), ((.1, .52), (.85, .48))),
 "I": (((.5, 0), (.5, 1)),), "J": (((.75, 0), (.75, .8), (.45, 1), (.1, .8)),), "K": (((.1, 0), (.1, 1)), ((.85, 0), (.12, .55), (.88, 1))), "L": (((.12, 0), (.1, 1), (.85, .98)),),
 "M": (((.02, 1), (.12, 0), (.5, .7), (.88, 0), (.98, 1)),), "N": (((.1, 1), (.1, 0), (.85, 1), (.85, 0)),), "O": (((.5, 0), (.08, .35), (.15, .85), (.5, 1), (.9, .7), (.85, .2), (.5, 0)),),
 "P": (((.1, 1), (.1, 0), (.75, .06), (.8, .42), (.1, .55)),), "Q": (((.5, 0), (.08, .35), (.15, .85), (.5, 1), (.9, .7), (.85, .2), (.5, 0)), ((.6, .7), (.95, 1.05))),
 "R": (((.1, 1), (.1, 0), (.75, .06), (.78, .42), (.12, .52), (.88, 1)),), "S": (((.85, .12), (.45, 0), (.12, .22), (.5, .5), (.88, .75), (.5, 1), (.08, .86)),), "T": (((.02, .02), (.95, 0)), ((.48, .02), (.5, 1))),
 "U": (((.1, 0), (.1, .7), (.45, 1), (.82, .75), (.85, 0)),), "V": (((.05, 0), (.45, 1), (.92, 0)),), "W": (((0, 0), (.22, 1), (.5, .35), (.75, 1), (1, 0)),), "X": (((.08, 0), (.9, 1)), ((.88, 0), (.05, 1))),
 "Y": (((.05, 0), (.48, .5), (.9, 0)), ((.48, .5), (.45, 1))), "Z": (((.08, .02), (.88, 0), (.08, 1), (.92, .98)),), "?": (((.12, .2), (.45, 0), (.85, .2), (.5, .5), (.48, .72)), ((.48, .94), (.5, .98))),
 ".": (((.45, .95), (.5, 1)),), ",": (((.5, .9), (.38, 1.12)),), "-": (((.2, .52), (.75, .5)),), "'": (((.5, 0), (.45, .18)),), "/": (((.8, 0), (.15, 1)),),
 "0": (((.5, 0), (.1, .4), (.2, .9), (.5, 1), (.85, .7), (.85, .25), (.5, 0)),), "1": (((.25, .2), (.52, 0), (.5, 1)),), "2": (((.12, .22), (.5, 0), (.82, .25), (.1, 1), (.9, .97)),),
 "3": (((.12, .08), (.75, .05), (.45, .42), (.85, .7), (.5, 1), (.1, .88)),), "4": (((.68, 1), (.65, 0), (.05, .68), (.95, .66)),), "5": (((.82, 0), (.2, .02), (.15, .45), (.7, .45), (.82, .8), (.4, 1), (.08, .88)),),
 "6": (((.75, 0), (.2, .45), (.12, .85), (.5, 1), (.82, .75), (.5, .52), (.15, .68)),), "7": (((.08, .02), (.9, 0), (.4, 1)),), "8": (((.5, .48), (.15, .25), (.5, 0), (.82, .22), (.5, .48), (.1, .75), (.5, 1), (.88, .75), (.5, .48)),), "9": (((.82, .3), (.45, .5), (.15, .25), (.5, 0), (.82, .25), (.6, 1)),),
}


def paper(w, h, tone=(214, 203, 172), age=1.0):
    y, x = np.mgrid[0:h, 0:w]
    n = np.zeros((h, w))
    for s, a in ((9, 1.0), (31, .7), (4, .5)):
        n += a * np.asarray(Image.fromarray(rng.uniform(0, 255, (s, max(2, s * w // h))).astype(np.uint8)).resize((w, h), Image.BICUBIC), float) / 255
    n = (n - n.mean()) / n.std()
    edge = np.minimum.reduce([x, y, w - 1 - x, h - 1 - y]) / (0.12 * min(w, h))
    k = 1 + 0.035 * n * age - 0.25 * age * np.exp(-edge * 3) + rng.normal(0, 0.012, (h, w))
    img = np.array(tone)[None, None] * k[..., None]
    for _ in range(int(3 * age)):  # water rings
        cx, cy, r = rng.uniform(0, w), rng.uniform(0, h), rng.uniform(.12, .35) * min(w, h)
        d = np.abs(np.hypot(x - cx, y - cy) + n * 5 - r)
        img *= (1 - 0.14 * np.exp(-(d / 4) ** 2) - 0.04 * (np.hypot(x - cx, y - cy) < r))[..., None]
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


class Pen:
    def __init__(self, img, color=(38, 34, 40), width=5.0, dry=0.25):
        self.img, self.color, self.width, self.dry = img, color, width, dry
        self.mask = Image.new("L", img.size, 0); self.d = ImageDraw.Draw(self.mask)

    def line(self, pts, width=None, wobble=1.0):
        w0 = width or self.width
        pts = np.array(pts, float)
        if len(pts) > 2:  # round the corners a little
            out = [pts[0]]
            for a, b, c in zip(pts, pts[1:], pts[2:]):
                out += [b + (a - b) * .28, b + (a - b) * .07 + (c - b) * .07, b + (c - b) * .28]
            pts = np.array(out + [pts[-1]])
        seed = rng.uniform(0, 9)
        run = 0.0
        for a, b in zip(pts, pts[1:]):
            l = np.linalg.norm(b - a); n = max(2, int(l / max(1.0, w0 * .14)))
            for s in np.linspace(0, 1, n):
                run += l / n
                p = a + (b - a) * s + np.array([math.sin(run * .05 + seed), math.cos(run * .043 + seed)]) * w0 * .16 * wobble
                r = w0 * .5 * (1 + .22 * math.sin(run * .031 + seed * 3) + rng.normal(0, .05))
                self.d.ellipse((p[0] - r, p[1] - r, p[0] + r, p[1] + r), fill=int(255 * (1 - self.dry * rng.random())))

    def text(self, s, x, y, h, width=None, gap=.28, slope=0.0, center=False):
        w = h * .62
        size = lambda c: .5 if c == " " else (.35 if c in "I.,'1" else 1.0)
        if center:
            x -= sum(size(c) * w + gap * w for c in s) / 2
        for c in s:
            k = size(c); jx, jy, js = rng.normal(0, .025), rng.normal(0, .03), 1 + rng.normal(0, .04)
            for poly in ABC.get(c, ()):
                self.line([(x + (px - (.5 - k / 2) + jx) * w, y + (py * js + jy) * h + slope * x) for px, py in poly], width or h * .085)
            x += (k + gap) * w
        return x

    def done(self, blur=.6):
        self.img.paste(Image.new("RGB", self.img.size, self.color), mask=self.mask.filter(ImageFilter.GaussianBlur(blur)))
        return self.img


def save(img, name, q=82):
    img.save(OUT / f"{name}.webp", quality=q, method=6); print(name, img.size, (OUT / f"{name}.webp").stat().st_size // 1024, "KB")


def cards(words=("HELLO", "PLEASE", "YES", "NO", "LIGHT", "WATER", "SLEEP", "SORRY")):
    for word in words:
        img = paper(512, 320, (222, 212, 184), .8); p = Pen(img, (30, 32, 44), dry=.12)
        h = min(130, 400 / (len(word) * .8)); p.text(word, 256 + h * .08, 143 - h / 2, h, 13, center=True); p.done()
        q = Pen(img, (150, 88, 30))
        {"LIGHT": lambda: [q.line([(256 + 26 * math.cos(a), 266 + 26 * math.sin(a)), (256 + 42 * math.cos(a), 266 + 42 * math.sin(a))], 4) for a in np.linspace(0, 6.28, 9)[:-1]],
         "WATER": lambda: [q.line([(170 + i * 9, 258 + k * 18 + 6 * math.sin(i * .9)) for i in range(20)], 4) for k in (0, 1)],
         "HELLO": lambda: q.line([(200, 262), (225, 278), (256, 284), (287, 278), (312, 262)], 5),
         "SLEEP": lambda: (q.line([(210, 262), (232, 276), (254, 262)], 5), q.line([(268, 262), (290, 276), (312, 262)], 5))}.get(word, lambda: None)()
        save(q.done(), "card_" + word.lower())


def chart():
    """Forty kilometres of drift, with a knot at every night. The dots stop between dusk and dawn."""
    w, h = 1400, 1000; img = paper(w, h, (206, 201, 178), 1.2)
    p = Pen(img, (92, 112, 122), 1.6)
    for x in range(100, w, 100): p.line([(x, 40), (x, h - 40)], 1.5)
    for y in range(100, h, 100): p.line([(40, y), (w - 40, y)], 1.5)
    # soundings and a coast that belongs to somewhere else
    p.line([(40, 210), (140, 190), (190, 120), (300, 130), (340, 40)], 5)
    for _ in range(60):
        x, y = rng.uniform(60, w - 90), rng.uniform(60, h - 70); p.text(str(rng.integers(400, 3900)), x, y, 13, 1.4)
    p.done()
    n = 27; s = np.linspace(0, 1, n)
    path = np.stack([170 + 1010 * s + 30 * np.sin(s * 9), 830 - 560 * s - 90 * np.sin(s * 5.2) + 24 * np.sin(s * 17)], 1)
    ink = Pen(img, (32, 34, 46), 4)
    ink.line(path, 3.2)
    for i, q in enumerate(path):
        for a in np.linspace(0, 12.6, 22): ink.line([q + 7 * np.array([math.cos(a), math.sin(a)]) * (.4 + a / 14), q + 7 * np.array([math.cos(a + .5), math.sin(a + .5)]) * (.4 + a / 14)], 2)
        if i % 3 == 0: ink.text(str(12 + i * 3 + (i > 12)), q[0] + 14, q[1] + 12, 20, 2.4)
    ink.text("STATION NINE", 130, 880, 30, 3.5)
    ink.text("40 KM", 640, 700, 62, 6); ink.line([(300, 790), (620, 735)], 3); ink.line([(850, 700), (1130, 420)], 3)
    ink.done()
    red = Pen(img, (158, 50, 34), 5)
    red.text("NIGHTS", 880, 130, 40, 5); red.line([(960, 185), tuple(path[17] + (0, -18))], 3); red.line([(990, 185), tuple(path[21] + (-4, -18))], 3)
    red.text("IT STOPS. WHY?", 820, 190 - 110, 34, 4.2)
    for q in path[-1:]:
        a = np.linspace(0, 6.6, 30); red.line(np.stack([q[0] + 34 * np.cos(a), q[1] + 30 * np.sin(a)], 1), 4)
    red.text("HERE", path[-1][0] + 44, path[-1][1] - 14, 34, 4.5)
    save(red.done(), "chart", 84)


def rings():
    """The pillar: growth rings, counted."""
    img = paper(700, 900); p = Pen(img, (52, 44, 40), 3)
    for k in range(1, 23):
        r = 11 * k + 3 * math.sin(k * 1.3); a = np.linspace(0, 6.35, 60)
        p.line(np.stack([350 + r * np.cos(a) * (1 + .05 * np.sin(3 * a + k * .2)), 380 + r * .86 * np.sin(a) + 4 * np.sin(5 * a)], 1), 1.5 + (k % 5 == 0) * 2)
    p.text("PILLAR, MIDDLE POOL", 90, 710, 34, 3.6); p.text("RINGS. ONE A YEAR?", 90, 765, 34, 3.6); p.text("STOPPED AT 900", 90, 820, 34, 3.6); p.done()
    r = Pen(img, (158, 50, 34), 4); r.line([(350, 380), (600, 330)], 3); r.text("STONE?", 470, 85, 44, 5); save(r.done(), "rings")


def hand():
    """A hand flat on a wall, and the light under it."""
    img = paper(700, 900); g = Pen(img, (70, 120, 130), 3, .5); c = np.array([350, 520])
    for i in range(70):
        a = rng.uniform(0, 6.28); r0, r1 = rng.uniform(215, 260), rng.uniform(280, 410); b = np.linspace(0, 1, 8)
        g.line([c + (r0 + (r1 - r0) * s) * np.array([math.cos(a + .25 * s), math.sin(a + .25 * s)]) for s in b], 2.2)
    g.done(); p = Pen(img, (44, 38, 40), 5)
    out = [(255, 740), (235, 610), (150, 520), (128, 455), (165, 440), (245, 515), (238, 330), (232, 225), (262, 205), (285, 230), (300, 415), (312, 415), (312, 190), (325, 150), (355, 150), (366, 190), (366, 415), (378, 415), (402, 215), (425, 190), (450, 212), (438, 425), (450, 440), (492, 300), (518, 290), (534, 318), (500, 500), (470, 620), (458, 745)]
    p.line(out, 5); p.line([(290, 560), (350, 590), (420, 560)], 2.5); p.line([(300, 640), (360, 610), (430, 630)], 2.5)
    p.text("IT COMES TO MY HAND", 110, 800, 40, 4.2); save(p.done(), "hand")


def pale():
    """A warden, drawn kindly."""
    img = paper(700, 900); p = Pen(img, (58, 54, 60), 4)
    p.line([(200, 330), (240, 210), (350, 165), (470, 210), (505, 330), (520, 480), (450, 560), (350, 580), (250, 560), (185, 480), (200, 330)], 5)
    for k in range(6): p.line([(215 + k * 6, 260 + k * 48), (350, 235 + k * 50), (490 - k * 6, 260 + k * 48)], 3)
    for s in (-1, 1):
        p.line([(350 + s * 150, 380), (350 + s * 225, 480), (350 + s * 215, 640), (350 + s * 180, 720)], 7); p.line([(350 + s * 70, 565), (350 + s * 95, 680), (350 + s * 80, 770)], 8)
    for k in range(40): x = rng.uniform(210, 480); y = rng.uniform(230, 540); p.line([(x, y), (x + 22, y + 26)], 1.4)
    p.text("THEY ONLY TIDY UP.", 120, 815, 38, 4); save(p.done(), "pale")


def crew():
    """Station Nine, all of them, on the last good day."""
    img = paper(900, 620, (206, 184, 146), .6); d = Pen(img, (92, 74, 54), 3, .2); d.line([(40, 40), (860, 40), (860, 520), (40, 520), (40, 40)], 5)
    for x in range(48, 856, 5): d.line([(x, 46 + 6 * math.sin(x * .02)), (x + 2, 160 + 14 * math.sin(x * .013))], 3)
    d.done(); n = 0
    for row, (y, count, h) in enumerate(((255, 14, 60), (320, 14, 66), (395, 13, 74))):
        for i in range(count):
            x = 90 + (i + .5 * (row % 2)) * (720 / 13.5) + rng.uniform(-5, 5); s = h * rng.uniform(.88, 1.1); tone = int(rng.uniform(40, 90)); n += 1
            p = Pen(img, (tone + 18, tone, tone - 14), 5)
            for k in range(5): p.line([(x - s * .30 + k * s * .15, y + s * .2), (x - s * .34 + k * s * .17, y + s * 1.5)], 10)
            p.done(); q = Pen(img, (222, 200, 166), 4)
            for k in range(3): q.line([(x - s * .12 + k * s * .10, y - s * .16), (x - s * .10 + k * s * .10, y + s * .12)], 9)
            q.done(); c = Pen(img, (70, 56, 42), 3); c.line([(x - s * .24, y - s * .14), (x - s * .12, y - s * .34), (x + s * .14, y - s * .34), (x + s * .26, y - s * .13)], 5); c.done()
    p = Pen(img, (70, 56, 42), 4); p.text("STATION NINE. ALL 41 OF US.", 190, 548, 32, 3.4); save(p.done(), "crew")


def breath():
    """Tide and air on one axis: the same curve twice."""
    img = paper(900, 640); p = Pen(img, (60, 60, 66), 3); p.line([(90, 60), (90, 560)], 3); p.line([(90, 560), (840, 560)], 3)
    x = np.linspace(95, 830, 90)
    p.text("SECONDS", 380, 602, 24, 2.8)
    for i in range(4): p.text(str(36 * i), 90 + i * 225, 575, 20, 2.4)
    p.done(); a = Pen(img, (30, 80, 120), 5); a.line(np.stack([x, 230 - 90 * np.sin((x - 95) / 225 * 6.283)], 1), 5); a.text("WATER", 700, 80, 34, 4); a.done()
    b = Pen(img, (158, 70, 34), 5); b.line(np.stack([x, 430 - 80 * np.sin((x - 95) / 225 * 6.283 - .1)], 1), 5); b.text("AIR", 760, 300, 34, 4); b.text("NOT A TIDE THEN", 300, 40, 34, 4); save(b.done(), "breath")


def notes():
    for i in range(3):
        img = paper(420, 594); p = Pen(img, (50, 48, 58), 2); y = 60
        while y < 540:
            x = 45
            while x < 370:
                l = rng.uniform(14, 60); k = int(l / 5) + 2
                p.line([(x + l * s, y + rng.normal(0, 3.5)) for s in np.linspace(0, 1, k)], 2); x += l + 12
            y += 26 + (rng.random() < .15) * 24
        save(p.done(), f"notes_{i}")


def copies():
    """For whoever missed a listening post: what came back there, as shapes at their heights. The word is not on it."""
    for name, where, notes in (("hello", "STATION NINE, LANDING", (("round", 0), ("triangle", 7), ("crescent", 8))), ("here", "THE WORKINGS, GALLERY", (("crescent", 8), ("triangle", 7), ("cross", 3)))):
        img = paper(720, 480, (232, 224, 198), .6); at = [(150 + i * 200, 285 - h / 12 * 190) for i, (_, h) in enumerate(notes)]
        p = Pen(img, (92, 90, 96), 2.4); p.line([(40, 285), (680, 285)], 2.4); p.line([(40, 95), (680, 95)], 2.4); p.line(at, 3.5); p.done(); p = Pen(img, (38, 34, 40), 4, .05)
        for (x, y), (s, _) in zip(at, notes):
            r = 44
            if s == "round": p.d.ellipse((x - r, y - r, x + r, y + r), fill=255)
            elif s == "triangle": p.d.polygon([(x, y - r), (x + r * 1.05, y + r * .8), (x - r * 1.05, y + r * .8)], fill=255)
            elif s == "cross": p.d.rectangle((x - r, y - r * .36, x + r, y + r * .36), fill=255); p.d.rectangle((x - r * .36, y - r, x + r * .36, y + r), fill=255)
            else: p.d.ellipse((x - r, y - r, x + r, y + r), fill=255); p.d.ellipse((x - r * .45, y - r * .8, x + r * 1.2, y + r * .8), fill=0)
        p.done(); q = Pen(img, (158, 50, 34), 3); q.text(where, 60, 385, 32, 3.4); q.done(); save(img, "copy_" + name)


OUT.mkdir(exist_ok=True)
cards(); chart(); rings(); hand(); pale(); crew(); breath(); notes(); cards(("HERE",)); copies()
