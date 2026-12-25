"""The chart on the flap beside the Nellie's wheel: soundings, contours, a coast and a pencilled landing. No words.
helm_chart.py <out.webp>"""
import math
import random
import sys

from PIL import Image, ImageDraw, ImageFilter, ImageFont

random.seed(9)
S = 2
W, H = 870 * S, 1024 * S
im = Image.new("RGB", (W, H), (222, 208, 172))
d = ImageDraw.Draw(im)
font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 17 * S)
C = (int(W * .60), int(H * .36))


def coast(k, wob=1.0):
    out = []
    for i in range(240):
        a = math.tau * i / 240
        r = 150 * S * k * (1 + .22 * math.sin(a * 2 + .6) + wob * (.09 * math.sin(a * 5 + 1) + .05 * math.sin(a * 11 + 2) + .03 * math.sin(a * 23)))
        out.append((C[0] + r * 1.25 * math.cos(a), C[1] + r * math.sin(a)))
    return out


for k, c in ((2.35, (205, 205, 182)), (1.8, (188, 199, 184)), (1.38, (168, 190, 184))):
    d.polygon(coast(k, .5), fill=c, outline=(120, 128, 118))
d.polygon(coast(1), fill=(201, 172, 112))
d.line(coast(1) + coast(1)[:1], fill=(52, 44, 34), width=3 * S)
for k in (.8, .6, .4, .22):
    d.line(coast(k, .7) + coast(k, .7)[:1], fill=(140, 108, 62), width=S)
for x in range(0, W, 145 * S):
    d.line([(x, 0), (x, H)], fill=(150, 140, 112), width=S)
for y in range(0, H, 128 * S):
    d.line([(0, y), (W, y)], fill=(150, 140, 112), width=S)
for _ in range(150):
    x, y = random.randint(30 * S, W - 60 * S), random.randint(30 * S, H - 60 * S)
    r = math.hypot((x - C[0]) / 1.25, y - C[1]) / (150 * S)
    if r > 1.35:
        d.text((x, y), str(int(6 + (r - 1) * 17 + random.random() * 6)), fill=(70, 66, 56), font=font)
# compass rose
cx, cy, R = int(W * .24), int(H * .74), 120 * S
for r in (R, R * .82, R * .3):
    d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=(150, 44, 34), width=2 * S)
for i in range(72):
    a = math.tau * i / 72
    q = .82 if i % 2 else .74
    d.line([(cx + R * math.cos(a), cy + R * math.sin(a)), (cx + R * q * math.cos(a), cy + R * q * math.sin(a))], fill=(150, 44, 34), width=S)
for i in range(8):
    a = math.tau * i / 8 - math.pi / 2
    r = R * (.95 if i % 2 == 0 else .55)
    b = .10 if i % 2 == 0 else .16
    d.polygon([(cx + r * math.cos(a), cy + r * math.sin(a)), (cx + r * .25 * math.cos(a + b * 5), cy + r * .25 * math.sin(a + b * 5)), (cx, cy)], fill=(150, 44, 34))
# the pencil: a course line, a ring round the landing, a cross
def pencil(points, w=3):
    for _ in range(3):
        d.line([(x + random.uniform(-2, 2) * S, y + random.uniform(-2, 2) * S) for x, y in points], fill=(48, 48, 56), width=w * S, joint="curve")


land = (C[0] - 40 * S, C[1] + 172 * S)
pencil([(W * .34, H * .99), (land[0] - 4 * S, land[1] + 44 * S)])
for wob in (0, 5):
    pencil([(land[0] + (42 + wob) * S * math.cos(a / 20 * math.tau + .4), land[1] + (36 + wob) * S * math.sin(a / 20 * math.tau + .4)) for a in range(22)], 2)
pencil([(land[0] - 12 * S, land[1] - 12 * S), (land[0] + 12 * S, land[1] + 12 * S)])
pencil([(land[0] + 12 * S, land[1] - 12 * S), (land[0] - 12 * S, land[1] + 12 * S)])
# folds, damp and a ring from the mug
shade = Image.new("L", (W, H), 0)
s = ImageDraw.Draw(shade)
for x in (W // 3, 2 * W // 3):
    s.line([(x, 0), (x, H)], fill=90, width=5 * S)
s.line([(0, H // 2), (W, H // 2)], fill=90, width=5 * S)
s.ellipse([W * .60, H * .70, W * .60 + 190 * S, H * .70 + 190 * S], outline=120, width=9 * S)
for _ in range(9):
    x, y, r = random.randint(0, W), random.choice((random.randint(0, H // 6), random.randint(5 * H // 6, H))), random.randint(40, 130) * S
    s.ellipse([x - r, y - r, x + r, y + r], fill=26)
shade = shade.filter(ImageFilter.GaussianBlur(5 * S))
im = Image.composite(Image.new("RGB", (W, H), (112, 82, 48)), im, shade)
im.resize((W // S, H // S), Image.LANCZOS).save(sys.argv[1], quality=88)
