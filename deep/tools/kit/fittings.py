"""Small parts shared by props: instruments, handles, wheels, fixings. Prop fronts face +Y here (Godot -Z)."""
import math

from mathutils import Matrix

from kitlib import V, asset, fillet, frame, rot, variant  # noqa: F401
from kit_rooms import (BRASS, COLD, CON, CREAM, GLASS, GRATE, GREEN, GREY, HAZ, RED, RUB, RUST, STEEL, TEAL, TREAD, WARM,  # noqa: F401
                       grating_field, sorted_box, wheel)

PRED, TIMBER, FAB, AMBER, GROW, BONE, ROCK, SIGN = ("mat_steel_painted_red", "mat_timber", "mat_fabric", "mat_amber", "mat_growth", "mat_bone",
                                                    "mat_rock", "mat_sign")
DIALS, SCREEN = "own_dials", "own_screen"


def prop(**k):
    d = dict(ao=.5, yaw=28, wet=[], origin="floor centre", budget=4000)
    d.update(k)
    return asset("props", **d)


def panel(p, c, tilt=0):
    """Local frame on a front panel: x to the viewer's right, y up the panel, z out of it. tilt 0 = upright, 90 = lying flat."""
    t = math.radians(tilt)
    m = Matrix(((-1, 0, 0), (0, -math.sin(t), math.cos(t)), (0, math.cos(t), math.sin(t))))
    return p.at(c, m)


def px(x0, y0, x1, y1):
    return x0 / 1024, 1 - y1 / 1024, x1 / 1024, 1 - y0 / 1024


def card(p, x, y, w, h, uv, mat=DIALS, z=.002):
    p.quad((x, y, z), w, h, mat, (0, 0, 1), (0, 1, 0), uv)


def dial(p, x, y, r, i, rim=BRASS, seg=12):
    """Round gauge i (0..15) of the atlas."""
    p.lathe([(r * 1.18, 0), (r * 1.18, r * .22), (r * 1.06, r * .34), (r * .98, r * .3), (r * .98, r * .06)], rim, (x, y, 0), (0, 0, 1), seg, worn=(1,), wear=None)
    u, v = (i % 8 + .5) / 8, 1 - (i // 8 + .5) / 8
    n = seg
    vs = [(x, y, r * .1)] + [(x + math.cos(math.tau * k / n) * r, y + math.sin(math.tau * k / n) * r, r * .1) for k in range(n)]
    uv = [(u, v)] + [(u + math.cos(math.tau * k / n) * .061, v + math.sin(math.tau * k / n) * .061) for k in range(n)]
    p.mesh(vs, [(0, k + 1, (k + 1) % n + 1) for k in range(n)], DIALS, uv)


def meter(p, x, y, w, i):
    """Strip meter i (0..3), 2:1."""
    h = w / 2
    p.box((x, y, .012), (w + .02, h + .02, .024), GREY, .005, skip="z")
    card(p, x, y, w, h, px(i * 256 + 4, 260, i * 256 + 252, 380), z=.026)


def label(p, x, y, w, i, z=.002):
    card(p, x, y, w, w / 8, px(i % 4 * 256 + 1, 385 + i // 4 * 32, i % 4 * 256 + 255, 415 + i // 4 * 32), z=z)


def screen(p, x, y, w, h, i, housing=GREY, depth=.03, live=True):
    """CRT i: 0 pulse, 1 section, 2 status, 3 static, 4 radio, 5 doors, 6 and 7 off."""
    b = w * .09
    for a, c, d, e in ((0, h / 2 + b / 2, w + 2 * b, b), (0, -h / 2 - b / 2, w + 2 * b, b), (w / 2 + b / 2, 0, b, h), (-w / 2 - b / 2, 0, b, h)):
        p.box((x + a, y + c, depth / 2), (d, e, depth), housing, min(.008, b * .3), skip="z")
    # slightly domed tube
    c, r = i % 4 * 256, i // 4 * 256 + 512
    u0, v0, u1, v1 = px(c + 2, r + 2, c + 254, r + 254)
    n = 4
    vs, uv, fs = [], [], []
    for j in range(n + 1):
        for k in range(n + 1):
            s, t = k / n * 2 - 1, j / n * 2 - 1
            vs.append((x + s * w / 2, y + t * h / 2, depth * .25 + w * .07 * (1 - s * s) * (1 - t * t)))
            uv.append((u0 + (u1 - u0) * k / n, v0 + (v1 - v0) * j / n))
    for j in range(n):
        for k in range(n):
            a = j * (n + 1) + k
            fs.append((a, a + 1, a + n + 2, a + n + 1))
    p.mesh(vs, fs, SCREEN if live else DIALS, uv)


def button(p, x, y, r=.014, mat=PRED, h=.012):
    p.lathe([(r * 1.4, 0), (r * 1.3, .005), (r, .005), (r, h * .8), (r * .8, h + .003)], mat, (x, y, 0), (0, 0, 1), 8, cap1=True, wear=.3)


def lamp(p, x, y, r=.012, mat=RED):
    p.lathe([(r * 1.5, 0), (r * 1.4, .006), (r, .006)], BRASS, (x, y, 0), (0, 0, 1), 6, wear=.3)
    p.lathe([(r, .005), (r * .85, .013), (r * .3, .018)], mat, (x, y, 0), (0, 0, 1), 6, cap1=True)


def knob(p, x, y, r=.022, mat=RUB):
    p.lathe([(r * 1.25, 0), (r * 1.2, .006), (r, .006), (r * .88, .028)], mat, (x, y, 0), (0, 0, 1), 10, cap1=True, wear=.3)
    p.box((x, y + r * .5, .03), (r * .16, r * .8, .004), CREAM, 0, skip="z")


def toggle(p, x, y, up=True, s=1.0):
    p.lathe([(.012 * s, 0), (.012 * s, .008), (.007 * s, .012)], STEEL, (x, y, 0), (0, 0, 1), 6, cap1=True, wear=.4)
    k = 1 if up else -1
    p.tube([(x, y, .008), (x, y + .016 * s * k, .038 * s)], .004 * s, STEEL, 5, radii=[1, 1.5], wear=.5)


def lever(p, x, y, L=.12, mat=PRED, up=True):
    k = 1 if up else -1
    p.box((x, y, .012), (.05, L * .9, .024), GREY, .006, skip="z")
    p.tube([(x, y, .015), (x, y + L * .45 * k, .015 + L * .55)], .008, STEEL, 6, wear=.5)
    p.blob((x, y + L * .47 * k, .02 + L * .58), .021, mat, 1, wear=.25)


def handle(p, a, b, out, r=.008, mat=STEEL):
    """Bow handle between two points, standing off along out."""
    a, b, out = V(*a), V(*b), V(*out)
    p.tube(fillet([a, a + out, b + out, b], out.length * .5, 2), r, mat, 6, wear=.6)


def feet(p, w, d, h=.05, s=.06, mat=STEEL):
    for x in (-1, 1):
        for y in (-1, 1):
            p.box((x * (w / 2 - s / 2), y * (d / 2 - s / 2), h / 2), (s, s, h), mat, .006)


def caged(p, c, n, r, h, mat=STEEL, bars=6, wire=.005, hoops=2):
    """Bulkhead-lamp cage: bars over a dome."""
    c, m = V(*c), frame(n)
    for i in range(bars // 2):
        t = math.pi * i / (bars // 2)
        u = V(math.cos(t), math.sin(t), 0)
        pts = [c + m @ (u * r * k + V(0, 0, z)) for k, z in ((-1, 0), (-1, h * .62), (-.62, h), (.62, h), (1, h * .62), (1, 0))]
        p.tube(fillet(pts, r * .25, 1), wire, mat, 5, caps=False, wear=.5)
    for i in range(hoops):
        z = h * (.08 + .5 * i / max(1, hoops - 1))
        p.tube([c + m @ V(math.cos(t) * r * 1.01, math.sin(t) * r * 1.01, z) for t in [math.tau * k / 12 for k in range(12)]], wire, mat, 5, closed=True, wear=.5)
