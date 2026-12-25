"""Flat 1950s pictures for the posters, drawn with PIL."""
import math

from PIL import Image, ImageDraw


def c(h, a=255):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4)) + (a,)


def haldie(d, x, y, s):
    """Happy Haldie: a drill bit with a face, gloves, boots and a bow tie. (x, y): middle of the feet, s: height."""
    P = lambda *q: [(x + a * s, y - b * s) for a, b in q]; ink = c("22162e"); w = max(3, int(s * 0.012))
    for k in (-1, 1):
        d.line(P((k * 0.1, 0.2), (k * 0.12, 0.05)), fill=ink, width=w * 3); d.ellipse(P((k * 0.13 - 0.09, 0.09)) + P((k * 0.13 + 0.09, 0.0)), fill=c("e2231f"), outline=ink, width=w)
        d.line(P((k * 0.2, 0.42), (k * 0.34, 0.5 if k < 0 else 0.62)), fill=ink, width=w * 3); d.ellipse(P((k * 0.38 - 0.06, (0.55 if k < 0 else 0.7) + 0.05)) + P((k * 0.38 + 0.06, (0.55 if k < 0 else 0.7) - 0.07)), fill=c("fffdf6"), outline=ink, width=w)
    d.polygon(P((-0.23, 0.2), (0.23, 0.2), (0.25, 0.62), (0.2, 0.7), (0.0, 1.02), (-0.2, 0.7), (-0.25, 0.62)), fill=c("ffc93c"), outline=ink, width=w)
    for i in range(3):
        d.polygon(P((-0.17 + i * 0.055, 0.745 + i * 0.075), (0.17 - i * 0.055, 0.785 + i * 0.075), (0.14 - i * 0.055, 0.83 + i * 0.07), (-0.14 + i * 0.055, 0.79 + i * 0.07)), fill=c("ff8420"))
    for k in (-1, 1):
        d.ellipse(P((k * 0.085 - 0.07, 0.68)) + P((k * 0.085 + 0.07, 0.5)), fill=c("fffdf6"), outline=ink, width=w); d.ellipse(P((k * 0.07 - 0.028, 0.61)) + P((k * 0.07 + 0.028, 0.53)), fill=ink)
        d.ellipse(P((k * 0.17 - 0.035, 0.49)) + P((k * 0.17 + 0.035, 0.43)), fill=c("ff7f5c"))
    d.chord([*P((-0.15, 0.56))[0], *P((0.15, 0.32))[0]], 0, 180, fill=c("7a1020"), outline=ink, width=w); d.rectangle([*P((-0.12, 0.44))[0], *P((0.12, 0.405))[0]], fill=c("fffdf6"))
    d.polygon(P((0, 0.27), (-0.16, 0.34), (-0.16, 0.2)), fill=c("e2231f"), outline=ink, width=w); d.polygon(P((0, 0.27), (0.16, 0.34), (0.16, 0.2)), fill=c("e2231f"), outline=ink, width=w); d.ellipse(P((-0.035, 0.305)) + P((0.035, 0.235)), fill=c("e2231f"), outline=ink, width=w)


def rays(d, box, cx, cy, a, b, n=22):
    r = 2 * max(box[2] - box[0], box[3] - box[1])
    for i in range(n):
        t0, t1 = 2 * math.pi * i / n, 2 * math.pi * (i + 0.5) / n
        d.polygon([(cx, cy), (cx + r * math.cos(t0), cy + r * math.sin(t0)), (cx + r * math.cos(t1), cy + r * math.sin(t1))], fill=c(a))


def swan(d, x, y, s):
    white, ink = c("fffdf6"), c("22162e"); d.ellipse((x - s, y - s * 0.5, x + s * 0.8, y + s * 0.45), fill=white)
    d.polygon([(x - s, y - s * 0.05), (x - s * 1.35, y - s * 0.5), (x - s * 0.5, y - s * 0.35)], fill=white)
    pts = [(x + s * (0.55 + 0.28 * math.sin(t * 5.2)), y - s * (0.1 + 1.35 * t)) for t in [i / 24 for i in range(25)]]
    for p in pts:
        d.ellipse((p[0] - s * 0.13, p[1] - s * 0.13, p[0] + s * 0.13, p[1] + s * 0.13), fill=white)
    hx, hy = pts[-1]; d.ellipse((hx - s * 0.2, hy - s * 0.19, hx + s * 0.26, hy + s * 0.17), fill=white); d.polygon([(hx + s * 0.2, hy - s * 0.08), (hx + s * 0.58, hy + s * 0.06), (hx + s * 0.2, hy + s * 0.12)], fill=c("ff8420")); d.ellipse((hx + s * 0.04, hy - s * 0.08, hx + s * 0.12, hy), fill=ink)


def picture(im, kind, box):
    x0, y0, x1, y1 = [int(v) for v in box]; w, h = x1 - x0, y1 - y0
    if w < 8 or h < 8:
        return
    p = Image.new("RGBA", (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(p); B = (0, 0, w, h)
    if kind == "haldie":
        d.rectangle(B, fill=c("ffd23f")); rays(d, B, w / 2, h * 0.55, "ffef9a", ""); haldie(d, w / 2, h * 0.97, h * 0.9)
    elif kind == "sun":
        d.rectangle(B, fill=c("4fb9f0")); rays(d, B, w / 2, h * 0.42, "6fccf8", ""); d.arc((-w * 0.1, h * 0.36, w * 1.1, h * 1.9), 180, 360, fill=c("fffdf6"), width=int(h * 0.03))
        r = h * 0.24; d.ellipse((w / 2 - r, h * 0.42 - r, w / 2 + r, h * 0.42 + r), fill=c("ffd23f")); d.ellipse((w * 0.5 - r * 0.45, h * 0.36, w * 0.5 - r * 0.2, h * 0.42), fill=c("22162e")); d.ellipse((w * 0.5 + r * 0.2, h * 0.36, w * 0.5 + r * 0.45, h * 0.42), fill=c("22162e")); d.arc((w / 2 - r * 0.55, h * 0.36, w / 2 + r * 0.55, h * 0.56), 20, 160, fill=c("22162e"), width=int(h * 0.018))
        d.rectangle((0, h * 0.82, w, h), fill=c("ffdf95")); d.rectangle((0, h * 0.72, w, h * 0.82), fill=c("1f8fd0"))
    elif kind == "home":
        d.rectangle(B, fill=c("8fdcff")); d.rectangle((0, h * 0.78, w, h), fill=c("5ecb45")); d.rectangle((w * 0.2, h * 0.42, w * 0.8, h * 0.82), fill=c("fff3d4")); d.polygon([(w * 0.12, h * 0.44), (w * 0.5, h * 0.12), (w * 0.88, h * 0.44)], fill=c("ff5f4e"))
        d.rectangle((w * 0.44, h * 0.56, w * 0.56, h * 0.82), fill=c("12876b"))
        for a in (0.27, 0.62):
            d.rectangle((w * a, h * 0.52, w * (a + 0.12), h * 0.66), fill=c("ffd23f"), outline=c("22162e"), width=4)
        for a in (0.05, 0.86):
            d.ellipse((w * a, h * 0.6, w * (a + 0.12), h * 0.84), fill=c("2c8f3a"))
    elif kind == "wheel":
        d.rectangle(B, fill=c("ff7f5c")); d.rectangle((0, 0, w, h * 0.5), fill=c("ffab4e")); r = min(w, h) * 0.42; cx, cy = w / 2, h * 0.48
        for i in range(12):
            t = math.pi * i / 6; q = (cx + r * math.cos(t), cy + r * math.sin(t)); d.line((cx, cy, *q), fill=c("fffdf6"), width=5); d.ellipse((q[0] - 22, q[1] - 8, q[0] + 22, q[1] + 34), fill=c(["e2231f", "ffd23f", "12876b"][i % 3]))
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=c("fffdf6"), width=9); d.line((cx, cy, cx - r * 0.5, h), fill=c("22162e"), width=12); d.line((cx, cy, cx + r * 0.5, h), fill=c("22162e"), width=12)
    elif kind == "swan":
        d.rectangle(B, fill=c("ff7fb0"))
        t = [2 * math.pi * i / 60 for i in range(61)]; s = h * 0.024
        d.polygon([(w / 2 + 16 * math.sin(a) ** 3 * s, h * 0.42 - (13 * math.cos(a) - 5 * math.cos(2 * a) - 2 * math.cos(3 * a) - math.cos(4 * a)) * s) for a in t], fill=c("e2231f")); d.rectangle((0, h * 0.76, w, h), fill=c("1f8fd0")); swan(d, w * 0.5, h * 0.72, h * 0.22)
    elif kind == "cards":
        kinds = ["sun", "home", "wheel", "swan", "haldie", "sun", "wheel", "home"]
        for i in range(8):
            a, b = i % 4, i // 4; q = (int(w * (a * 0.25 + 0.01)), int(h * (b * 0.5 + 0.03)), int(w * (a * 0.25 + 0.24)), int(h * (b * 0.5 + 0.47))); d.rectangle(q, fill=c("fffdf6")); picture(p, kinds[i], (q[0] + 8, q[1] + 8, q[2] - 8, q[3] - 8))
    elif kind == "map":
        X = lambda x: (x + 58) / 122 * w; Z = lambda z: (z + 40) / 90 * h
        d.rectangle(B, fill=c("8fdcff")); d.rectangle((X(-58), Z(-38), X(64), Z(6)), fill=c("ffe9c2")); d.rectangle((X(-58), Z(6), X(64), Z(14)), fill=c("ffdf95")); d.rectangle((X(-58), Z(14), X(64), Z(50)), fill=c("2b9fe0"))
        d.rectangle((X(15), Z(-30), X(46), Z(-8)), fill=c("36a83c")); d.rectangle((X(6), Z(22), X(38), Z(42)), fill=c("7c1fa0")); d.rectangle((X(14), Z(6), X(22), Z(22)), fill=c("d79a5b")); d.rectangle((X(-50), Z(25), X(-24), Z(44)), fill=c("ff7fb0")); d.rectangle((X(-36), Z(-34), X(-2), Z(-14)), fill=c("9be8c8"))
        d.ellipse((X(-52), Z(-11), X(-32), Z(9)), outline=c("e2231f"), width=9); d.rectangle((X(-1), Z(-28), X(13), Z(-8)), fill=c("1c3b7c")); d.ellipse((X(48) - 14, Z(0) - 14, X(48) + 14, Z(0) + 14), fill=c("e2231f"), outline=c("fffdf6"), width=5)
    im.paste(p, (x0, y0), p)
