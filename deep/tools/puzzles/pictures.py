"""Draws the papers of the quiet puzzles: Dr Vance's notes, orders and drawings. Run: python pictures.py [names...]
Her hand is the stroke alphabet of levels/l3_cisterns/pictures.py. Own work, CC0. Output: game/puzzles/pictures"""
import ast
import json
import math
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

GAME = Path(__file__).resolve().parents[2] / "game"
OUT = GAME / "puzzles" / "pictures"
PHRASES = json.loads((GAME / "puzzles" / "phrases.json").read_text())
NOTES = PHRASES["notes"]
INK, RED, BLUE, PENCIL = (38, 34, 40), (158, 50, 34), (30, 66, 112), (84, 82, 88)


def her_hand():
    """The alphabet, the paper and the pen, without running the drawing at the end of that file."""
    src = (GAME / "levels" / "l3_cisterns" / "pictures.py").read_text(); tree = ast.parse(src)
    keep = [n for n in tree.body if isinstance(n, (ast.Import, ast.ImportFrom, ast.ClassDef, ast.FunctionDef))
            or isinstance(n, ast.Assign) and n.targets[0].id in ("ABC", "rng")]
    space = {}; exec(compile(ast.Module(keep, []), "hand", "exec"), space); return space


HAND = her_hand(); Pen, paper = HAND["Pen"], HAND["paper"]


def shape(note, x, y, r):
    """The outline of a note's shape, as in core/note_shape.gd."""
    kind = NOTES[note]["shape"]; a = np.linspace(0, 2 * math.pi, 25); up = math.pi / 2
    pts = {
        "round": lambda: np.stack([np.cos(a), np.sin(a)], 1) * .44,
        "square": lambda: np.array([(-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1)]) * .39,
        "cross": lambda: np.array([(.17, -.17), (.5, -.17), (.5, .17), (.17, .17), (.17, .5), (-.17, .5), (-.17, .17), (-.5, .17), (-.5, -.17), (-.17, -.17), (-.17, -.5), (.17, -.5), (.17, -.17)]),
        "triangle": lambda: np.array([(math.cos(up + 2 * math.pi * i / 3) * .56, math.sin(up + 2 * math.pi * i / 3) * .56 - .08) for i in range(4)]),
        "diamond": lambda: np.array([(0, -.58), (.36, 0), (0, .58), (-.36, 0), (0, -.58)]),
        "star": lambda: np.array([(math.cos(up + math.pi * i / 5) * (.24 if i % 2 else .56), math.sin(up + math.pi * i / 5) * (.24 if i % 2 else .56)) for i in range(11)]),
        "crescent": lambda: np.array([(math.cos(t) * .5, math.sin(t) * .5) for t in np.linspace(math.pi * .32, math.pi * 1.68, 17)]
                                     + [(.2 + math.cos(t) * .4255, math.sin(t) * .4255) for t in np.linspace(math.pi * 1.551, math.pi * .449, 14)] + [(math.cos(math.pi * .32) * .5, math.sin(math.pi * .32) * .5)]),
        "spiral": lambda: np.array([(math.cos(t * 10) * (.52 - .42 * t), math.sin(t * 10) * (.52 - .42 * t)) for t in np.linspace(0, 1, 40)]),
    }[kind]()
    return [(x + px * r, y - py * r) for px, py in pts]


def draw(img, note, x, y, r, color=INK, fill=True, width=4):
    pts = shape(note, x, y, r)
    if fill and NOTES[note]["shape"] != "spiral": ImageDraw.Draw(img).polygon(pts, fill=color)
    p = Pen(img, color, width); p.line(pts, width); p.done()


def height(note): return (NOTES[note]["midi"] - 62) / 12


def write(img, lines, x, y, h, color=INK, gap=1.55, width=None, center=False, slope=0.0):
    p = Pen(img, color, h * .1)
    for i, line in enumerate(lines): p.text(line, x, y + i * h * gap, h, width, center=center, slope=slope)
    p.done()


def font(size): return ImageFont.truetype(str(next(GAME.rglob("*SemiBold*.otf"))), size)


# ---- papers ----------------------------------------------------------------

def urn_order():
    """A printed order, and the night shift's answer in pencil."""
    img = paper(1040, 720, (226, 216, 188), .7); d = ImageDraw.Draw(img); red = (150, 40, 30)
    d.rectangle((38, 38, 1002, 682), outline=red, width=8); d.rectangle((38, 38, 1002, 178), fill=red)
    d.text((520, 108), "THIS URN ROBS THE MAIN", font=font(66), fill=(238, 228, 204), anchor="mm")
    for i, line in enumerate(("It takes half", "at the fork.", "DO NOT CONNECT.")): d.text((520, 262 + i * 82), line, font=font(58), fill=(44, 36, 34), anchor="mm")
    write(img, ["GOOD TEA THOUGH"], 250, 555, 62, PENCIL, slope=-.03); return img


def post_note():
    """What she wrote the first morning. One mark, then two, then a question."""
    img = paper(930, 1200, (222, 212, 184), .9)
    write(img, ["I PLAY ONE"], 110, 110, 62); draw(img, "D", 270, 330, 130)
    write(img, ["TWO COME BACK"], 110, 480, 62); draw(img, "D", 270, 740, 130, fill=False, width=6)
    p = Pen(img, INK, 6); a = np.linspace(0, 6.6, 40)
    p.line([(560 + 62 * math.cos(t) + 4 * math.sin(3 * t), 680 + 58 * math.sin(t)) for t in a], 6); p.text("?", 542, 645, 74, 7); p.done()
    write(img, ["PIPEWORK?"], 110, 920, 70); q = Pen(img, RED, 6); q.line([(100, 965), (560, 948)], 7); q.done()
    write(img, ["THERE ARE NO PIPES"], 150, 1050, 46, RED); return img


def post_shapes():
    """Her eight rungs, with one of them empty."""
    img = paper(1240, 800, (214, 205, 178), .9); p = Pen(img, PENCIL, 2.4)
    for n in NOTES:
        y = 640 - height(n) * 470
        if n == "F#": [p.line([(140 + i * 46, y), (160 + i * 46, y)], 2.4) for i in range(22)]
        else: p.line([(130, y), (1130, y)], 2.4)
    p.done()
    for i, n in enumerate(NOTES):
        x, y = 185 + i * 125, 640 - height(n) * 470
        if n == "F#": write(img, ["?"], x - 24, y - 46, 84, RED)
        else: draw(img, n, x, y, 96)
    write(img, ["SEVEN I HAVE.  ONE I CANNOT FIND."], 150, 715, 40); return img


def yard_rule():
    """Enamel: what the weighbridge wants."""
    img = Image.new("RGB", (1500, 1000), (34, 66, 84)); d = ImageDraw.Draw(img); cream = (232, 224, 198)
    d.rectangle((30, 30, 1470, 970), outline=cream, width=10)
    d.text((750, 150), "THE GATE LIFTS FOR", font=font(104), fill=cream, anchor="mm"); d.text((750, 275), "ONE FULL WAGON", font=font(130), fill=(236, 178, 60), anchor="mm")
    for i, (word, tons) in enumerate((("Full wagon", "6"), ("Engine", "3"), ("Empty wagon", "1"))):
        y = 445 + i * 125; d.text((250, y), word, font=font(84), fill=cream, anchor="lm"); d.text((1250, y), tons, font=font(100), fill=cream, anchor="rm"); d.line((250, y + 58, 1250, y + 58), fill=(96, 130, 142), width=4)
    d.text((750, 860), "An engine has nothing to say to the gate.", font=font(58), fill=cream, anchor="mm")
    a = np.asarray(img, float); n = rng_().normal(0, 3, a.shape[:2])[..., None]; return Image.fromarray(np.clip(a + n, 0, 255).astype(np.uint8))


def yard_level():
    """A card tied to the rail of the lever frame."""
    img = paper(700, 500, (222, 212, 184), .8); write(img, ["IT PUSHES.", "IT CANNOT", "REACH ROUND", "ITSELF."], 70, 50, 62, (44, 60, 92)); write(img, ["D."], 560, 420, 44, (44, 60, 92)); return img


def rng_(): return HAND["rng"]


WORDS = PHRASES["words"]
EVIDENCE = {  # what she wrote down when each answer came: lines, and a red afterthought
    "hello": (["EACH MORNING.", "I OPEN THE DOOR", "AND THERE IT IS,", "BEFORE MY COAT IS OFF."], "NEVER WHEN I LEAVE."),
    "here": (["I KNOCK, AND WALK ON.", "IT COMES FROM THE PLACE", "WHERE I KNOCKED.", "I GO BACK. IT STOPS."], "LIKE A HAND PUT UP."),
    "please": (["WHILE THE DRILL RUNS.", "OVER AND OVER,", "QUIETER EACH TIME."], "HALDEN SAYS IT IS THE BIT."),
    "go": (["TUESDAY. LOUD. TWICE.", "I TOOK MY BAG AND RAN.", "THE ROOF CAME DOWN", "AT FOUR O'CLOCK."], "I WAS THE ONLY ONE WHO LEFT."),
    "thank_you": (["I STOPPED THE DRILL", "FOR ONE HOUR.", "THIS, ONCE.", "THERE IS A HOLE IN IT."], "OR A NOTE I CANNOT HEAR."),
}


def word(name):
    """A word card, as in the laboratory: large, brushed, a little small drawing under some."""
    img = paper(640, 400, (226, 216, 188), .7); text = {"thank_you": "?"}.get(name, WORDS[name]["text"])
    p = Pen(img, (30, 32, 44), dry=.12); h = min(165, 500 / (len(text) * .8)); p.text(text, 320 + h * .08, 200 - h / 2, h, 15, center=True); p.done(); return img


def strip(name):
    """A phrase on a paper strip: each note at its height between two ruled lines, as its shape."""
    notes = [n for n, _ in WORDS[name]["notes"]]; img = paper(900, 400, (232, 224, 198), .5); p = Pen(img, PENCIL, 2)
    xs = [200 + i * 250 for i in range(len(notes))]; y = lambda n: 325 - height(n) * 250
    for n in ("D", "D2"): p.line([(40, y(n)), (860, y(n))], 2, .2)
    p.line([(xs[i], y(n)) for i, n in enumerate(notes) if n != "F#"], 3) if "F#" not in notes else None; p.done()
    for x, n in zip(xs, notes):
        if n == "F#": q = Pen(img, RED, 5); [q.line([(x - 70 + k * 52, y(n)), (x - 42 + k * 52, y(n))], 9) for k in range(3)]; q.done()
        else: draw(img, n, x, y(n), 108)
    return img


def evidence(name):
    """One leaf of the log: the rise and fall of what came back between her two ruled lines, in pencil, and when."""
    lines, after = EVIDENCE[name]; img = paper(860, 1100, (218, 209, 182), 1.0); notes = [n for n, _ in WORDS[name]["notes"]]
    p = Pen(img, PENCIL, 6); xs = [200 + i * 230 for i in range(len(notes))]; y = lambda n: 365 - height(n) * 250
    for n in ("D", "D2"): p.line([(80, y(n)), (780, y(n))], 2, .2)
    if "F#" not in notes: p.line([(x, y(n)) for x, n in zip(xs, notes)], 7)
    for x, n in zip(xs, notes):
        if n != "F#": p.line([(x + 9 * math.cos(t), y(n) + 9 * math.sin(t)) for t in np.linspace(0, 6.4, 12)], 9)
    p.done()
    if "F#" in notes: q = Pen(img, RED, 5); q.text("?", xs[1] - 24, y("A") - 40, 84, 7); q.done()
    write(img, lines, 80, 480, 46); write(img, [after], 80, 940, 38, RED); return img


def leaf(make, name):
    f = lambda: make(name)
    f.__name__ = f"{make.__name__}_{name}"; return f


def card_print(lines, size, ground, ink, head=None, height=58, gap=1.42, top=None):
    """A printed notice: lines in the game's lettering, the first in red if `head`."""
    img = paper(*size, ground, .6); d = ImageDraw.Draw(img); d.rectangle((24, 24, size[0] - 24, size[1] - 24), outline=ink, width=5)
    y = top or (size[1] - (len(lines) - 1) * height * gap) / 2
    for i, line in enumerate(lines): d.text((size[0] / 2, y + i * height * gap), line, font=font(height), fill=(150, 40, 30) if head and i == 0 else ink, anchor="mm")
    return img


def lens_rule():
    """The keepers' rule, and somebody's sketch of what a prism does."""
    img = card_print(["FOUR MARKS WANT LIGHT", "One bar to each. Not one bar more.", "What misses goes out to sea,", "and ships will believe it."], (1350, 930), (226, 216, 188), (44, 36, 34), True, 66, top=130)
    p = Pen(img, PENCIL, 7); tri = [(560, 830), (760, 830), (660, 610), (560, 830)]; p.line(tri, 7, .4); p.done(); q = Pen(img, RED, 7)
    q.line([(300, 700), (618, 700)], 8, .4); q.line([(705, 712), (1010, 800)], 8, .4); q.line([(1010, 800), (975, 772)], 8, .3); q.line([(1010, 800), (965, 806)], 8, .3); q.done()
    write(img, ["TO THE FAT SIDE"], 800, 640, 34, PENCIL); return img


def rail_sign(name, word, tone):
    def make():
        img = Image.new("RGB", (1040, 480), tone); d = ImageDraw.Draw(img); cream = (236, 228, 204); d.rectangle((22, 22, 1018, 458), outline=cream, width=8)
        d.text((520, 150), name, font=font(118), fill=cream, anchor="mm"); d.text((520, 330), word, font=font(76), fill=(246, 206, 120), anchor="mm")
        a = np.asarray(img, float) + rng_().normal(0, 3, (480, 1040))[..., None]; return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    make.__name__ = "rail_" + name.lower(); return make


def post_2_note():
    """What she wrote about the gallery."""
    img = paper(930, 1200, (220, 210, 182), .9); write(img, ["IT TURNS CORNERS,", "IF YOU GIVE IT", "A CORNER."], 100, 110, 62)
    p = Pen(img, PENCIL, 9); p.line([(200, 660), (520, 660)], 9, .5); p.line([(520, 660), (520, 900)], 9, .5); p.line([(520, 900), (485, 855)], 9, .5); p.line([(520, 900), (556, 856)], 9, .5); p.done()
    q = Pen(img, INK, 16); q.line([(440, 580), (600, 740)], 20, .4); q.done(); write(img, ["AWAY FROM IT FIRST?"], 100, 1010, 46, RED); return img


def locks_note():
    """Left on the kerb by the locks."""
    img = paper(1290, 930, (214, 205, 178), .9); write(img, ["WATER ONLY COMES DOWN.", "THE BOAT ONLY WANTS UP."], 90, 90, 62)
    p = Pen(img, BLUE, 7); x, y = 130, 780
    for i in range(4): p.line([(x, y), (x + 210, y)], 7); p.line([(x + 210, y), (x + 210, y - 110)], 5); x += 240; y -= 110
    p.line([(x, y), (x + 130, y)], 7); p.done(); q = Pen(img, RED, 6); q.line([(185, 745), (225, 772), (285, 772), (325, 745), (185, 745)], 7); q.done()
    write(img, ["START AT THE WRONG END?"], 420, 830, 38, PENCIL); return img


def charts_note():
    """Kit's verdict. Kit presses hard."""
    img = paper(1020, 810, (232, 226, 206), .4); write(img, ["CORNERS MATCH.", "COASTS DON'T."], 90, 90, 74, BLUE); write(img, ["THE PAPER HAS SHRUNK."], 90, 400, 56, BLUE); write(img, ["(DAMP)", "K.S."], 90, 540, 60, BLUE)
    p = Pen(img, BLUE, 7); p.line([(84, 478), (830, 470)], 8); p.done(); return img


# The island as Kit drew it, metres on the board from its middle. The rest must agree with charts/charts.gd.
COAST = [(-.36, .055), (-.33, .075), (-.27, .06), (-.23, .085), (-.215, .13), (-.17, .165), (-.12, .15), (-.10, .175), (-.03, .20), (.03, .185), (.07, .155), (.08, .10), (.055, .06), (.075, .045),
         (.115, .075), (.16, .085), (.21, .065), (.24, .02), (.31, -.015), (.37, -.08), (.385, -.135), (.36, -.13), (.33, -.075), (.27, -.055), (.20, -.075), (.17, -.12), (.10, -.145), (.075, -.185),
         (.02, -.19), (-.01, -.15), (-.06, -.145), (-.10, -.175), (-.16, -.165), (-.20, -.11), (-.185, -.065), (-.215, -.035), (-.28, -.03), (-.32, .01)]
CHART = {1: ((0, 0, 0), "SPRING", (46, 42, 44)), 2: ((2, 1, 1), "SUMMER", (22, 74, 132)), 3: ((3, 2, 3), "AUTUMN", (166, 48, 28))}


def smooth(points, n=9):
    """A closed soft line through points, with the small unevenness of a shore."""
    p = np.array(points); out = []; r = np.random.default_rng(3)
    for k in range(2): q = np.empty((len(p) * 2, 2)); q[::2] = p; q[1::2] = (p + np.roll(p, -1, 0)) / 2 + r.normal(0, .0055 / (k + 1), p.shape); p = q
    for i in range(len(p)):
        a, b, c, d = p[i - 1], p[i], p[(i + 1) % len(p)], p[(i + 2) % len(p)]
        for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out)


RED = (166, 28, 18)


def light(img, x, y):
    """The lighthouse, the same small one on every sheet: its lamp and gallery over a tapering tower with one band."""
    d = ImageDraw.Draw(img); at = lambda *q: [(x + u, y + v) for u, v in q]
    d.polygon(at((-15, -18), (15, -18), (24, 48), (-24, 48)), fill=RED); d.polygon(at((-18, 5), (18, 5), (20.5, 23), (-20.5, 23)), fill=img.getpixel((int(x) + 40, int(y) + 40)))
    d.line(at((-18.5, 5), (-20.5, 23)), fill=RED, width=5); d.line(at((18, 5), (20, 23)), fill=RED, width=5)
    d.rectangle([x - 23, y - 25, x + 23, y - 18], fill=RED); d.rectangle([x - 11, y - 44, x + 11, y - 25], outline=RED, width=5); d.polygon(at((-17, -44), (17, -44), (0, -62)), fill=RED)
    for s in (-1, 1):
        for v in (-46, -34, -22): d.line(at((s * 28, -34 + (v + 34) * .5), (s * 46, v)), fill=RED, width=5)


def chart(sheet):
    """One survey. The first on paper, the others on film: plain, dashed and dotted lines, so that colour is not needed."""
    (x, y, turn), season, ink = CHART[sheet]; k = 1500; size = (1950, 1350); a = math.radians(6 * turn)  # the answer turns the sheet by -a
    back = lambda q: (np.asarray(q) - np.array([x, y]) * .05) @ np.array([[math.cos(a), math.sin(a)], [-math.sin(a), math.cos(a)]])
    px = lambda q: [(975 + u * k, 675 - v * k) for u, v in np.atleast_2d(q)]
    img = paper(*size, (228, 219, 192), .5) if sheet == 1 else Image.new("RGB", size, (255, 255, 255)); p = Pen(img, ink, 6, dry=.12)
    if sheet == 1: land = Image.new("L", size, 0); ImageDraw.Draw(land).polygon(px(smooth(COAST, 3)), fill=70); img.paste((150, 140, 96), (0, 0), land)

    def stroke(pts, w):
        if sheet == 1: return p.line(pts, w, .3)
        d = np.array(pts); run = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(d, axis=0).T))]); on, off = (34, 20) if sheet == 2 else (2, 21)
        for s in np.arange(0, run[-1], on + off):
            t = np.linspace(s, min(s + on, run[-1]), 4); p.line(list(zip(np.interp(t, run, d[:, 0]), np.interp(t, run, d[:, 1]))), w * (1 if sheet == 2 else 1.25), .1)
    ring = smooth(COAST, 3); closed = lambda c: px(back(np.vstack([c, c[:1]])))
    stroke(closed(ring), 9); stroke(closed(ring * .72 + [.004, .004]), 4.5); stroke(closed(ring * .42 + [-.03, .02]), 4.5)
    f = 60; box = [(f, f), (size[0] - f, f), (size[0] - f, size[1] - f), (f, size[1] - f), (f, f)]; [p.line([a_, b_], 5, .2) for a_, b_ in zip(box, box[1:])]
    for cx, sx in ((f, 1), (size[0] - f, -1)):  # corner crosses: what Kit tries to match
        for cy in (f, size[1] - f): p.line([(cx - 38, cy), (cx + 38, cy)], 6, .1); p.line([(cx, cy - 38), (cx, cy + 38)], 6, .1)
    p.done(); write(img, [season], 560 + 330 * sheet, 1195, 60, ink); m = px([(-.5, .32)])[0]; light(img, *m)
    write(img, ["LIGHT ON THE MAINLAND"], m[0] + 58, m[1] - 14, 34, RED)
    if sheet == 1: return img
    # Film: what is not ink is nearly clear.
    c = np.asarray(img, float) / 255; ink_ = 1 - c.min(2); alpha = np.clip(ink_ * 1.25, 0, 1); rgb = np.where(alpha[..., None] > .02, np.clip((c - (1 - ink_[..., None])) / np.maximum(ink_[..., None], .02), 0, 1), 1)
    solid = np.ones((size[1], size[0], 3)) * np.array(ink) / 255; solid[90:275, 120:900] = np.array(RED) / 255  # the light is the same red on all three
    rgb = np.where(alpha[..., None] > .02, rgb * .3 + solid * .7, [.93, .95, .92]); alpha = np.maximum(alpha * .96, .13)
    return Image.fromarray((np.dstack([rgb, alpha]) * 255).astype(np.uint8), "RGBA")


PAPERS = [urn_order, post_note, post_shapes, yard_rule, yard_level] + [leaf(m, n) for m in (word, strip, evidence) for n in WORDS] + [
    lens_rule, post_2_note, locks_note, charts_note, rail_sign("SCHOOL", "wants its books", (44, 74, 120)), rail_sign("HARBOUR", "wants its fish", (128, 44, 36)),
    rail_sign("BAKERY", "wants its flour", (142, 98, 28)), rail_sign("QUARRY", "shut", (84, 82, 80))] + [leaf(chart, n) for n in (1, 2, 3)]


def main(only):
    OUT.mkdir(exist_ok=True)
    for make in PAPERS:
        if only and make.__name__ not in only: continue
        HAND["rng"] = np.random.default_rng(zlib.crc32(make.__name__.encode()))
        img = make(); img = img if img.mode == "RGBA" else img.convert("RGB"); f = OUT / f"{make.__name__}.webp"; img.save(f, quality=84, method=6); print(make.__name__, img.size, f.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main(sys.argv[1:])
