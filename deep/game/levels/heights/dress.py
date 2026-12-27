"""What makes it a seaside: stalls with stock, a tram, deckchairs, huts, puppets, cabinets, litter. Sets, not single props."""
import math

import numpy as np

from make import awning, ball, box, bulbs, cone, cord, drum, quad, rod, string, wall
from palette import M
from signs import sign
from solids import Mesh, euler

GAY = ["coral", "butter", "mint", "sky", "pink", "lilac"]


class Spot:
    """Draws in a small frame of its own: x right, z towards the customer, turned by yaw (0 faces +z)."""
    def __init__(self, B, x, z, yaw=0.0, y=0.0, surface="wood", name="stalls"):
        self.B, self.o, self.r, self.yaw = B, np.array([x, y, z], float), euler(y=yaw), yaw
        self.solid = B(name, surface); self.air = B.near(x, z)

    def at(self, *p):
        return self.r @ np.array(p, float) + self.o

    def box(self, mat, lo, hi, bevel=0.012, solid=False, rot=None):
        lo, hi = np.array(lo, float), np.array(hi, float)
        (self.solid if solid else self.air).box(M(mat), np.abs(hi - lo), self.at(*((lo + hi) / 2)), self.r if rot is None else self.r @ rot, bevel=bevel)

    def rod(self, mat, a, b, r=0.02, seg=6, solid=False):
        (self.solid if solid else self.air).rod(M(mat), self.at(*a), self.at(*b), r, seg, wear=0)

    def ball(self, mat, r, p, squash=(1, 1, 1), detail=1):
        ball(self.air, mat, r, self.at(*p), squash, detail)

    def lathe(self, mat, prof, p, seg=12, rot=None):
        self.air.lathe(M(mat), prof, self.at(*p), rot=self.r if rot is None else self.r @ rot, seg=seg, wear=0)

    def quad(self, mat, pts, both=True):
        quad(self.air, mat, [self.at(*p) for p in pts], both=both)

    def sign(self, key, p, turn=0.0, **kw):
        sign(self.air, key, tuple(self.at(*p)), yaw=180 + self.yaw + turn, **kw)


def rng(*k):
    return np.random.default_rng(abs(hash(tuple(round(float(q), 2) for q in k))) % (2 ** 31))


TALL = 1.31      # Tully is 1.30 m: docs/HEIGHTS_REGISTER.md


def height_board(B, x, z, yaw, far=False):
    """Haldie holding out an arm, for measuring children against. The underside of arm and glove is at exactly TALL.
    The one at the wheel is filmed: cutscenes/cs_heights.gd ends on its small print, so it stays where it is (sign at -38.45, 1.02, 4.9)."""
    s = Spot(B, x, z, yaw, name="heights"); arm = TALL + 0.05
    s.box("red", (-1.5, 0, -0.34), (1.05, 0.05, 0.3), 0.02)
    for k in (-1, 1):
        s.ball("red", 0.15, (k * 0.14, 0.12, 0.05), (1, 0.7, 1.4)); s.rod("ink", (k * 0.12, 0.12, 0), (k * 0.1, 0.5, 0), 0.04)
    for i, (y0, y1, r0, r1) in enumerate(((1.5, 1.64, 0.31, 0.235), (1.64, 1.78, 0.235, 0.16), (1.78, 1.92, 0.16, 0.08), (1.92, 2.06, 0.08, 0.0))):
        s.lathe(["orange", "butter"][i % 2], [(r0, y0), (r1, y1)], (0, 0, 0), 18)
    s.lathe("butter", [(0, 0.42), (0.2, 0.42), (0.28, 0.5), (0.31, 1.5)], (0, 0, 0), 18); s.solid.box(M("butter"), (0.4, 1.4, 0.4), s.at(0, 0.8, 0), s.r)
    for k in (-1, 1):
        s.ball("white", 0.085, (k * 0.1, 1.3, 0.27), (1, 1.25, 0.5), 2); s.ball("ink", 0.035, (k * 0.1 + 0.02, 1.29, 0.315), (1, 1.3, 0.5)); s.ball("coral", 0.05, (k * 0.19, 1.12, 0.235), (1, 0.8, 0.4))
    s.ball("ink", 0.12, (0, 1.06, 0.255), (1, 0.62, 0.4), 2); s.box("white", (-0.08, 1.075, 0.29), (0.08, 1.11, 0.31), 0.008)
    for k in (-1, 1):
        s.quad("red", [(0, 0.82, 0.31), (k * 0.17, 0.9, 0.3), (k * 0.17, 0.74, 0.3)])
    s.ball("red", 0.04, (0, 0.82, 0.31))
    # The arm, dead level, and a flat glove on the end of it
    s.rod("ink", (0.24, arm, 0), (0.74, arm, 0), 0.05, 10, True); s.box("white", (0.7, TALL, -0.09), (0.98, TALL + 0.1, 0.09), 0.03, True); s.rod("white", (0.76, TALL + 0.09, 0.05), (0.72, TALL + 0.2, 0.06), 0.03, 8)
    # Behind whoever is being measured: a rule in decimetres
    s.box("sky", (0.68, 0, -0.32), (1.0, TALL + 0.35, -0.28), 0.01, True)
    for i in range(1, 17):
        s.box("red" if i % 5 == 0 else "white", (0.68, i * 0.1 - 0.004, -0.282), (0.88 if i % 5 == 0 else 0.78, i * 0.1 + 0.004, -0.276), 0.0)
    s.rod("ink", (-0.24, 1.0, 0), (-0.5, 0.95, 0.1), 0.04, 8); s.ball("white", 0.09, (-0.54, 0.97, 0.12))
    s.rod("white", (-1.0, 0, -0.1), (-1.0, 1.9, -0.1), 0.035); s.sign("height", (-1.0, 1.5 if far else 1.02, -0.03), back="coral")
    if far:
        s.sign("height_far", (-1.0, 0.72, -0.03), back="coral")


# ---- stalls ------------------------------------------------------------

def stall(B, x, z, yaw, kind, a="coral", b="white", w=2.9, d=1.9, y=0.0):
    """Counter, back shelf, striped roof with a scalloped edge, sign, bulbs, and the stock that belongs to it."""
    s = Spot(B, x, z, yaw, y); h = 2.35
    s.box(a, (-w / 2, 0, d / 2 - 0.5), (w / 2, 0.88, d / 2 - 0.05), solid=True); s.box("white", (-w / 2 - 0.06, 0.88, d / 2 - 0.56), (w / 2 + 0.06, 0.94, d / 2 + 0.02), solid=True)
    n = 7
    for i in range(n):                                                    # panelled front
        c = -w / 2 + (i + 0.5) * w / n; s.box([b, "butter"][i % 2], (c - w / n * 0.36, 0.12, d / 2 - 0.05), (c + w / n * 0.36, 0.78, d / 2 - 0.02), 0.006)
    s.box(a, (-w / 2, 0, -d / 2), (w / 2, h, -d / 2 + 0.08), solid=True)
    for sx in (-1, 1):
        s.box(b, (sx * w / 2 - 0.04, 0, -d / 2), (sx * w / 2 + 0.04, 0.95, d / 2 - 0.3), solid=True); s.rod("white", (sx * w / 2, 0, d / 2 - 0.08), (sx * w / 2, h + 0.23, d / 2 - 0.08), 0.045, 8, True)
    s.box(a, (-w / 2, h - 0.01, -d / 2 + 0.01), (w / 2, h + 0.13, -d / 2 + 0.06), 0.0)
    n = 10
    for i in range(n):
        p, q = -w / 2 - 0.2 + i * (w + 0.4) / n, -w / 2 - 0.2 + (i + 1) * (w + 0.4) / n; c = a if i % 2 == 0 else b; m_ = (p + q) / 2; f = d / 2 + 0.45
        s.quad(c, [(p, h + 0.55, 0), (q, h + 0.55, 0), (q, h, f), (p, h, f)]); s.quad(c, [(p, h + 0.55, 0), (q, h + 0.55, 0), (q, h + 0.05, -d / 2 - 0.15), (p, h + 0.05, -d / 2 - 0.15)])
        s.quad(c, [(p, h, f), (q, h, f), (q, h - 0.2, f), (m_, h - 0.3, f)]); s.quad(c, [(p, h, f), (m_, h - 0.3, f), (p, h - 0.2, f)])
    s.sign("s_" + kind, (0, h + 0.42, d / 2 + 0.36), back=a); bulbs(s.air, [s.at(-w / 2, h + 0.14, d / 2 + 0.44), s.at(w / 2, h + 0.14, d / 2 + 0.44)], 0.3, 0.05)
    s.sign(["price1", "price2", "price3"][int(abs(x * 3 + z)) % 3], (w / 2 - 0.42, 1.2, d / 2 - 0.2)); s.rod("white", (w / 2 - 0.42, 0.94, d / 2 - 0.23), (w / 2 - 0.42, 1.0, d / 2 - 0.23), 0.015)
    STOCK[kind](s, w, d)
    r = rng(x, z)                                                         # what gathers round the foot of a stall
    for _ in range(5):
        px, pz = r.uniform(-w / 2 - 0.4, w / 2 + 0.4), d / 2 + r.uniform(0.05, 0.9); ticket(s, px, pz, r)
    s.box("timber", (-w / 2 - 0.62, -0.13, -0.3), (-w / 2 - 0.14, 0.42, 0.2)); s.box("timber", (-w / 2 - 0.56, 0.42, -0.24), (-w / 2 - 0.2, 0.76, 0.12), rot=euler(y=14))


def ticket(s, px, pz, r, y=0.012):
    c = ["pink", "white", "butter", "sky"][r.integers(4)]; t = r.uniform(0, math.tau); u = np.array([math.cos(t), 0, math.sin(t)]) * 0.06; v = np.array([-math.sin(t), 0, math.cos(t)]) * 0.03; p = np.array([px, y, pz])
    s.quad(c, [p - u - v, p + u - v, p + u + v, p - u + v])


def _shelves(s, w, d, n=2, y0=1.15, step=0.5):
    for k in range(n):
        s.box("white", (-w / 2 + 0.05, y0 + k * step, -d / 2 + 0.08), (w / 2 - 0.05, y0 + k * step + 0.03, -d / 2 + 0.36))
    return [y0 + k * step + 0.03 for k in range(n)]


def _floss(s, w, d):
    s.lathe("steel", [(0, 0), (0.42, 0.02), (0.46, 0.22), (0.44, 0.22), (0.4, 0.06), (0, 0.06)], (-0.75, 0.94, d / 2 - 0.32), 20); s.lathe("pink", [(0, 0), (0.36, 0.02), (0.3, 0.12), (0, 0.16)], (-0.75, 1.0, d / 2 - 0.32), 16)
    for i in range(9):
        x, z = 0.05 + (i % 5) * 0.28, d / 2 - 0.42 + (i // 5) * 0.2; c = ["pink", "sky", "rose"][i % 3]; s.rod("white", (x, 0.94, z), (x, 1.3, z), 0.01, 5)
        for k, (dy, r) in enumerate(((1.36, 0.13), (1.5, 0.15), (1.64, 0.1))):
            s.ball(c, r, (x + 0.02 * math.sin(k * 2 + i), dy, z), (1, 0.85, 1))
    for y in _shelves(s, w, d):
        for i in range(8):
            x = -w / 2 + 0.3 + i * 0.33; s.lathe("white", [(0, 0), (0.1, 0), (0.1, 0.2), (0.07, 0.25), (0, 0.25)], (x, y, -d / 2 + 0.22), 10); s.ball(GAY[i % 6], 0.085, (x, y + 0.13, -d / 2 + 0.24)); s.lathe("red", [(0, 0.25), (0.08, 0.25), (0.08, 0.3), (0, 0.3)], (x, y, -d / 2 + 0.22), 10)


def _ducks(s, w, d):
    s.lathe("blue", [(0, 0), (0.62, 0), (0.66, 0.24), (0.6, 0.24), (0.58, 0.16), (0, 0.16)], (0, 0.94, d / 2 - 0.55), 22)
    for i in range(9):
        t = i * 0.7; r = 0.42 if i % 2 else 0.22; x, z = r * math.cos(t), d / 2 - 0.55 + r * math.sin(t); s.ball("butter", 0.075, (x, 1.13, z), (1.2, 0.8, 1)); s.ball("butter", 0.05, (x + 0.05, 1.21, z)); s.ball("orange", 0.02, (x + 0.1, 1.2, z)); s.rod("steel", (x, 1.18, z), (x, 1.29, z), 0.006, 4)
    for i in range(5):
        s.rod("timber", (1.1 + i * 0.07, 0.94, d / 2 - 0.2), (1.0 + i * 0.1, 2.1, d / 2 - 0.4), 0.012, 5)
    _bears(s, w, d)


def _bears(s, w, d):
    for k, y in enumerate(_shelves(s, w, d)):
        for i in range(7):
            bear(s, -w / 2 + 0.32 + i * 0.37, y, -d / 2 + 0.22, GAY[(i * 2 + k) % 6], 0.8 + 0.2 * ((i + k) % 2))


def bear(s, x, y, z, c, k=1.0):
    """The prize: a small stuffed Haldie, or something that was meant to be one."""
    s.ball(c, 0.12 * k, (x, y + 0.11 * k, z), (1, 1.05, 0.85)); s.ball(c, 0.09 * k, (x, y + 0.28 * k, z)); s.lathe("steel", [(0.06 * k, 0), (0.03 * k, 0.08 * k), (0, 0.14 * k)], (x, y + 0.34 * k, z), 7)
    for q in (-1, 1):
        s.ball("ink", 0.013 * k, (x + q * 0.035 * k, y + 0.3 * k, z + 0.085 * k)); s.ball(c, 0.045 * k, (x + q * 0.1 * k, y + 0.03 * k, z + 0.09 * k)); s.ball(c, 0.04 * k, (x + q * 0.13 * k, y + 0.15 * k, z + 0.04 * k))
    s.ball("red", 0.025 * k, (x, y + 0.2 * k, z + 0.1 * k), (2, 1, 0.6))


def _coconut(s, w, d):
    for i in range(5):
        x = -1.05 + i * 0.52; s.lathe(["red", "white"][i % 2], [(0, 0), (0.07, 0), (0.05, 1.45), (0.12, 1.55), (0.09, 1.52), (0, 1.5)], (x, 0, -0.35), 10); s.ball("timber", 0.12, (x, 1.62, -0.35), (1, 1.15, 1)); [s.ball("ink", 0.016, (x + q, 1.67, -0.24)) for q in (-0.03, 0.03)]
    s.lathe("rope", [(0, 0), (0.2, 0), (0.24, 0.18), (0.2, 0.18), (0.18, 0.05), (0, 0.05)], (0.5, 0.94, d / 2 - 0.3), 14); [s.ball(["red", "butter", "sky"][i % 3], 0.05, (0.42 + 0.08 * (i % 3), 1.035 + 0.05 * (i // 4), d / 2 - 0.34 + 0.07 * (i % 4 - 1.5))) for i in range(9)]
    s.box("jade", (-w / 2 + 0.08, 0.2, -d / 2 + 0.06), (w / 2 - 0.08, 2.3, -d / 2 + 0.09), 0.0)


def _hats(s, w, d):
    for k, y in enumerate(_shelves(s, w, d, 2)):
        for i in range(6):
            x = -w / 2 + 0.36 + i * 0.44; c = GAY[(i + k * 2) % 6]
            if k:
                s.lathe("butter", [(0, 0.16), (0.09, 0.15), (0.11, 0.03), (0.21, 0.0), (0.21, 0.01), (0.11, 0.045), (0, 0.17)], (x, y, -d / 2 + 0.22), 14); s.lathe(c, [(0.112, 0.03), (0.118, 0.03), (0.112, 0.07), (0.106, 0.07)], (x, y, -d / 2 + 0.22), 14)
            else:
                pail(s, x, y, -d / 2 + 0.22, c)
    for i in range(4):
        pail(s, -1.1 + i * 0.3, 0.94, d / 2 - 0.3, GAY[i]); s.rod("white", (0.35 + i * 0.2, 0.94, d / 2 - 0.3), (0.35 + i * 0.2, 1.4, d / 2 - 0.34), 0.008, 4)
        for q in range(4):                                                # paper windmills
            t = q * math.pi / 2 + i; c = np.array([0.35 + i * 0.2, 1.4, d / 2 - 0.32]); s.quad(GAY[(q + i) % 6], [c, c + (0.1 * math.cos(t), 0.1 * math.sin(t), 0.01), c + (0.09 * math.cos(t + 0.8), 0.09 * math.sin(t + 0.8), 0.02)])
    for i in range(5):                                                    # hats on strings from the roof
        x = -1.1 + i * 0.55; s.rod("white", (x, 2.56, d / 2 - 0.05), (x, 2.09, d / 2 - 0.05), 0.004, 4); s.lathe(GAY[i], [(0, 0.12), (0.09, 0.11), (0.1, 0.02), (0.18, 0.0), (0.1, 0.03), (0, 0.13)], (x, 1.98, d / 2 - 0.05), 12)


def pail(s, x, y, z, c, tipped=0):
    r = euler(z=tipped); s.lathe(c, [(0, 0.0), (0.07, 0), (0.1, 0.17), (0.092, 0.17), (0.064, 0.012), (0, 0.012)], (x, y, z), 12, r); s.lathe("white", [(0.1, 0.165), (0.108, 0.165), (0.108, 0.18), (0.1, 0.18)], (x, y, z), 12, r)


def _hoopla(s, w, d):
    s.box("timber", (-w / 2 - 0.05, -0.4, -d / 2 - 0.02), (w / 2 + 0.05, 0.004, d / 2 - 0.02), 0.01)           # a floor: the stall stands half off the prom
    for i in range(12):
        x, z = -1.0 + (i % 6) * 0.4, -0.45 + (i // 6) * 0.45; s.box(GAY[i % 6], (x - 0.13, 0, z - 0.13), (x + 0.13, 0.5 + 0.2 * (i // 6 == 0), z + 0.13)); y = 0.5 + 0.2 * (i // 6 == 0)
        s.lathe(["jade", "timber", "red"][i % 3], [(0, 0), (0.05, 0), (0.05, 0.16), (0.018, 0.24), (0.018, 0.31), (0, 0.31)], (x, y, z), 9)
    for i in range(7):
        x = -0.9 + i * 0.15; s.lathe(["red", "butter", "white"][i % 3], [(0.085, 0), (0.1, 0.0), (0.1, 0.02), (0.085, 0.02)], (x, 0.945 + 0.02 * i, d / 2 - 0.3), 14)
    _bears(s, w, d)


def _whelks(s, w, d):
    s.box("steel", (-1.2, 0.94, d / 2 - 0.5), (0.7, 1.02, d / 2 - 0.08)); s.box("white", (-1.15, 1.0, d / 2 - 0.46), (0.65, 1.05, d / 2 - 0.12))
    for i in range(14):
        x, z = -1.05 + (i % 7) * 0.26, d / 2 - 0.38 + (i // 7) * 0.18; s.lathe("sky" if i % 2 else "white", [(0, 0), (0.07, 0.0), (0.08, 0.02), (0, 0.015)], (x, 1.05, z), 10); [s.ball(["rose", "orange", "cream"][q], 0.026, (x + 0.025 * math.cos(q * 2.1), 1.085, z + 0.025 * math.sin(q * 2.1))) for q in range(3)]
    for y in _shelves(s, w, d):
        for i in range(9):
            x = -w / 2 + 0.28 + i * 0.29
            for q in range(1 + (i * 7) % 3):
                s.lathe("steel", [(0, 0), (0.085, 0), (0.085, 0.13), (0, 0.13)], (x, y + q * 0.135, -d / 2 + 0.22), 10); s.lathe(["navy", "red", "jade"][i % 3], [(0.0855, 0.02), (0.087, 0.02), (0.087, 0.11), (0.0855, 0.11)], (x, y + q * 0.135, -d / 2 + 0.22), 10)
    s.lathe("white", [(0, 0), (0.1, 0), (0.09, 0.18), (0.03, 0.25), (0, 0.25)], (1.0, 0.94, d / 2 - 0.3), 10); s.lathe("orange", [(0, 0), (0.05, 0), (0.05, 0.2), (0.02, 0.26), (0, 0.26)], (1.2, 0.94, d / 2 - 0.36), 8)


def _toffee(s, w, d):
    for i in range(18):
        x, z = -1.15 + (i % 9) * 0.21, d / 2 - 0.42 + (i // 9) * 0.22; s.ball("red", 0.075, (x, 1.02, z)); s.rod("white", (x, 1.05, z), (x, 1.24, z), 0.008, 4)
    for y in _shelves(s, w, d):
        for i in range(6):
            x = -w / 2 + 0.36 + i * 0.44; s.box(["pink", "white", "butter"][i % 3], (x - 0.16, y, -d / 2 + 0.12), (x + 0.16, y + 0.18 + 0.1 * (i % 2), -d / 2 + 0.32)); s.box("red", (x - 0.165, y + 0.07, -d / 2 + 0.12), (x + 0.165, y + 0.1, -d / 2 + 0.325), 0.002)


def _news(s, w, d):
    for i in range(6):
        x = -1.05 + i * 0.42; n = 3 + (i * 5) % 6; s.box("white", (x - 0.16, 0.94, d / 2 - 0.45), (x + 0.16, 0.94 + n * 0.02, d / 2 - 0.12), 0.004); s.box("ink", (x - 0.13, 0.941 + n * 0.02, d / 2 - 0.42), (x + 0.13, 0.944 + n * 0.02, d / 2 - 0.37), 0.0); s.box("grey", (x - 0.13, 0.941 + n * 0.02, d / 2 - 0.34), (x + 0.0, 0.943 + n * 0.02, d / 2 - 0.16), 0.0)
    for k, y in enumerate(_shelves(s, w, d, 2, 1.1, 0.55)):
        for i in range(8):
            x = -w / 2 + 0.3 + i * 0.33; s.box(GAY[(i + 2 * k) % 6], (x - 0.12, y, -d / 2 + 0.12), (x + 0.12, y + 0.34, -d / 2 + 0.14), 0.003, rot=euler(x=-8)); s.box(["white", "ink"][i % 2], (x - 0.09, y + 0.24, -d / 2 + 0.15), (x + 0.09, y + 0.29, -d / 2 + 0.16), 0.0)


def _fortune(s, w, d):
    for i in range(12):                                                    # curtains, and somebody's idea of a seer
        x = -w / 2 + 0.12 + i * 0.24; s.lathe(["lilac", "plum"][i % 2], [(0.13, 0), (0.1, 1.2), (0.13, 2.3)], (x, 0, -d / 2 + 0.2), 8)
    s.box("timber", (-0.24, 0, -0.45), (0.24, 0.46, -0.05)); s.lathe("plum", [(0, 0), (0.34, 0), (0.3, 0.8), (0.16, 1.0), (0, 1.02)], (0, 0.45, -0.25), 14); s.ball("rose", 0.15, (0, 1.62, -0.25), (0.9, 1.1, 1), 2); s.lathe("red", [(0, 0), (0.17, 0), (0.18, 0.1), (0.1, 0.2), (0, 0.24)], (0, 1.68, -0.25), 14); s.ball("gold", 0.035, (0, 1.78, -0.08))
    for q in (-1, 1):
        s.ball("white", 0.03, (q * 0.055, 1.65, -0.115)); s.ball("ink", 0.014, (q * 0.055, 1.65, -0.088)); s.rod("plum", (q * 0.25, 1.3, -0.25), (q * 0.3, 1.02, 0.2), 0.055, 7); s.ball("rose", 0.055, (q * 0.28, 1.02, 0.26))
    s.lathe("gold", [(0, 0), (0.16, 0), (0.1, 0.07), (0, 0.07)], (0, 0.94, d / 2 - 0.3), 14); s.ball("screen_glow", 0.17, (0, 1.16, d / 2 - 0.3), detail=2)
    for i in range(5):
        s.box("white", (-0.95 + i * 0.13, 0.942 + i * 0.002, d / 2 - 0.36), (-0.85 + i * 0.13, 0.946 + i * 0.002, d / 2 - 0.2), 0.0, rot=euler(y=i * 7))


def _balloon(s, w, d):
    r = rng(*s.o)
    for i in range(20):
        x, z, y = r.uniform(-1.3, 1.3), r.uniform(-0.6, 0.9), r.uniform(2.9, 4.2); c = GAY[i % 6]; s.ball(c, 0.2, (x, y, z), (1, 1.2, 1), 2); s.rod("white", (x, y - 0.24, z), (x * 0.3, 0.95, d / 2 - 0.3), 0.004, 3)
    s.lathe("steel", [(0, 0), (0.14, 0), (0.14, 1.1), (0.05, 1.25), (0, 1.25)], (-1.0, 0, -0.3), 12); s.lathe("steel", [(0, 0), (0.14, 0), (0.14, 1.1), (0.05, 1.25), (0, 1.25)], (-0.65, 0, -0.4), 12)
    _bears(s, w, d)


STOCK = dict(floss=_floss, ducks=_ducks, coconut=_coconut, hats=_hats, hoopla=_hoopla, whelks=_whelks, toffee=_toffee, news=_news, fortune=_fortune, balloon=_balloon)


# ---- the beach ---------------------------------------------------------

def deckchair(s, x, z, yaw, c, y=0.0, flat=False):
    r = euler(y=yaw); at = lambda *p: tuple(r @ np.array(p, float) + (x, y, z)); k = 0.55 if flat else 1.0
    for q in (-0.3, 0.3):
        s.rod("timber", at(q, -0.03, 0.55), at(q, 0.95 * k, -0.5), 0.022, 5); s.rod("timber", at(q * 0.9, -0.03, -0.45), at(q * 0.9, 0.42 * k, 0.5), 0.022, 5)
    for a, b in (((0.95 * k, -0.5), (0.95 * k, -0.5)), ((0.42 * k, 0.5), (0.42 * k, 0.5))):
        s.rod("timber", at(-0.32, *a), at(0.32, *b), 0.022, 5)
    line = [(0.93 * k, -0.5), (0.5 * k, -0.3), (0.22 * k, -0.02), (0.22 * k, 0.22), (0.41 * k, 0.5)]
    for (ya, za), (yb, zb) in zip(line, line[1:]):
        for i in range(5):
            a, b = -0.27 + i * 0.108, -0.27 + (i + 1) * 0.108; s.quad([c, "white"][i % 2], [at(a, ya, za), at(b, ya, za), at(b, yb, zb), at(a, yb, zb)])


def parasol(s, x, z, c, y=0.0, h=2.2, lean=0.0):
    top = np.array([x + lean, y + h, z]); j = np.array([x, y - 0.12, z]) + (top - (x, y - 0.12, z)) * 0.55; s.rod("white", (x, y - 0.12, z), j, 0.036, 7); s.rod("white", j - (top - j) * 0.06, top + (lean * 0.03, 0.07, 0), 0.025, 6)      # a pole in two parts
    for i in range(10):
        t0, t1 = math.tau * i / 10, math.tau * (i + 1) / 10; p = [top + (1.25 * math.cos(t) - lean * 0.2, -0.42 - lean * 0.35 * math.cos(t), 1.25 * math.sin(t)) for t in (t0, t1)]; s.quad([c, "white"][i % 2], [top + (0, 0.03, 0), p[0], p[1]]); m = (p[0] + p[1]) / 2 - (0, 0.13, 0); s.quad([c, "white"][i % 2], [p[0], p[1], m])
    s.ball("butter", 0.05, top + (0, 0.05, 0))


def windbreak(s, x, z, yaw, c, y=0.0, n=4):
    r = euler(y=yaw); at = lambda *p: tuple(r @ np.array(p, float) + (x, y, z))
    for i in range(n + 1):
        s.rod("timber", at(i * 0.8 - n * 0.4, -0.1, 0.12 * (i % 2)), at(i * 0.8 - n * 0.4, 1.05, 0.12 * (i % 2)), 0.02, 5)
    for i in range(n):
        for j in range(4):
            a, b = i * 0.8 - n * 0.4 + j * 0.2, i * 0.8 - n * 0.4 + (j + 1) * 0.2; za, zb = [0.12 * ((i % 2) * (1 - u) + ((i + 1) % 2) * u) for u in (j / 4, (j + 1) / 4)]; s.quad([c, "white", "butter", "white"][j], [at(a, 0.12, za), at(b, 0.12, zb), at(b, 0.98, zb), at(a, 0.98, za)])


def castle(s, x, z, y=0.0, k=1.0):
    s.lathe("sand", [(0.75, 0.0), (0.55, 0.2), (0, 0.22)], (x, y - 0.02, z), 12)
    for i in range(5):
        t = i * math.tau / 5; px, pz = x + 0.42 * k * math.cos(t), z + 0.42 * k * math.sin(t); s.lathe("sand", [(0.1, 0.0), (0.075, 0.2), (0, 0.2)], (px, y + 0.18, pz), 9)
    s.lathe("sand", [(0.15, 0), (0.1, 0.36), (0, 0.36)], (x, y + 0.18, z), 10); s.rod("white", (x, y + 0.5, z), (x, y + 0.82, z), 0.006, 4); s.quad("red", [(x, y + 0.82, z), (x, y + 0.7, z), (x + 0.16, y + 0.76, z)])


def cornet(s, x, z, y=0.0, turn=0.0, c="pink"):
    """Dropped, and nobody sorry."""
    d = np.array([math.cos(turn), 0, math.sin(turn)]); p = np.array([x, y + 0.045, z]); s.ball(c, 0.07, p, (1.1, 0.7, 1.1)); s.lathe(c, [(0.15, -0.05), (0.15, 0), (0.13, 0.004), (0, 0.012)], (x, y + 0.004, z), 11); s.air.rod(M("orange"), s.at(*(p + d * 0.05)), s.at(*(p + d * 0.24 - (0, 0.02, 0))), 0.03, 7, wear=0)


def beach_party(B, x, z, height, seed=0, w=4.2):
    """One family's pitch: windbreak, parasol, chairs, towel, castle, buckets, shoes. The family is not here."""
    s = Spot(B, x, z, 0); r = rng(x, z, seed); g = lambda px, pz: float(height(x + px, z + pz)); c, c2 = GAY[seed % 6], GAY[(seed + 2) % 6]
    windbreak(s, r.uniform(-0.3, 0.3), 1.7, r.uniform(-12, 12), c, g(0, 1.7)); parasol(s, -0.5, 0.2, c2, g(-0.5, 0.2), lean=r.uniform(-0.25, 0.25))
    for k, dx in enumerate((-1.35, 0.55, 1.5)[:2 + seed % 2]):
        deckchair(s, dx, 0.55 + r.uniform(-0.2, 0.2), 180 + r.uniform(-25, 25), [c, c2][k % 2], g(dx, 0.55), flat=(seed + k) % 5 == 4)
    q = g(0.6, -0.9) + 0.015; s.box(c, (-0.1, q, -1.5), (0.9, q + 0.012, 0.0), 0.0, rot=euler(y=r.uniform(-20, 20))); s.box("white", (0.05, q + 0.01, -1.1), (0.75, q + 0.016, -0.9), 0.0)
    castle(s, -1.3, -1.1, g(-1.3, -1.1)); pail(s, -0.75, g(-0.75, -1.35), -1.35, c2, 80 if seed % 2 else 0); s.rod("red", (-0.6, g(-0.6, -1) + 0.006, -1.0), (-0.35, g(-0.35, -0.8) + 0.008, -0.8), 0.012, 5); s.ball("red", 0.05, (-0.3, g(-0.3, -0.76) + 0.005, -0.76), (1, 0.3, 1.2))
    for i in range(2):                                                    # shoes, side by side
        s.box("timber", (1.2 + i * 0.13, g(1.2, -0.5) - 0.04, -0.6), (1.3 + i * 0.13, g(1.2, -0.5) + 0.07, -0.33), 0.03)
    s.lathe(["red", "jade"][seed % 2], [(0, 0), (0.06, 0), (0.06, 0.22), (0.04, 0.26), (0, 0.26)], (-0.1, g(-0.1, 0.4), 0.45), 9); s.ball("butter" if seed % 2 else "sky", 0.17, (1.75, g(1.75, -1.2) + 0.16, -1.2), detail=2); cornet(s, 0.2, -1.7, g(0.2, -1.7), r.uniform(0, 6), c2)


def hut(B, x, z, yaw, c, key, y=0.0, open_=False):
    s = Spot(B, x, z, yaw, y, name="huts"); w, d = 1.8, 1.7
    s.box("white", (-w / 2, 0, -d), (w / 2, 0.16, 0.5), solid=True)
    for i in range(6):
        a = -w / 2 + i * w / 6
        if open_ and 1 <= i <= 4:
            continue
        s.box([c, "white"][i % 2], (a, 0.16, -0.06), (a + w / 6, 2.1, 0.0), 0.004, True)
    for q in (-1, 1):
        s.box(c, (q * w / 2 - 0.03, 0.16, -d), (q * w / 2 + 0.03, 2.1, 0), solid=True); s.quad("white", [(q * (w / 2 + 0.18), 2.02, 0.22), (q * (w / 2 + 0.18), 2.02, -d - 0.1), (0, 2.85, -d - 0.1), (0, 2.85, 0.22)])
    s.box(c, (-w / 2, 0.16, -d), (w / 2, 2.1, -d + 0.05), solid=True); s.quad(c, [(-w / 2, 2.08, 0.0), (w / 2, 2.08, 0.0), (0, 2.82, 0.0)]); s.sign(key, (0, 2.28, 0.008), scale=0.75)
    if open_:                                                             # kettle, towel, two mugs: just popped out
        s.box("timber", (-0.7, 0.7, -d + 0.03), (0.7, 0.75, -d + 0.5)); s.lathe("red", [(0, 0), (0.12, 0), (0.13, 0.12), (0.06, 0.2), (0, 0.22)], (-0.3, 0.75, -d + 0.3), 12); [s.lathe("white", [(0, 0), (0.04, 0), (0.045, 0.09), (0.038, 0.09), (0, 0.02)], (0.1 + i * 0.16, 0.75, -d + 0.3), 9) for i in range(2)]; s.box("sky", (0.35, 1.0, -d + 0.06), (0.75, 1.8, -d + 0.09)); deckchair(s, 0, -0.7, 0, c, 0.16)
    else:
        s.ball("gold", 0.04, (0.15, 1.1, 0.03))


def puppets(B, x, z, yaw, height):
    """Mr Haldie's Puppets: the booth, the crocodile, and four rows of chairs that face it."""
    y = float(height(x, z)); s = Spot(B, x, z, yaw, y, name="puppets"); w = 1.5
    for i in range(8):
        a = -w / 2 + i * w / 8; s.box(["red", "white"][i % 2], (a, 0, 0.36), (a + w / 8, 1.35, 0.42), 0.0, True)
        for q in (-1, 1):
            s.box(["red", "white"][i % 2], (q * w / 2 - 0.03, 0, -0.42 + i * 0.105), (q * w / 2 + 0.03, 2.6, -0.315 + i * 0.105), 0.0, True)
    s.box("red", (-w / 2, 0, -0.45), (w / 2, 2.6, -0.4), solid=True); s.box("gold", (-w / 2 - 0.08, 1.35, 0.3), (w / 2 + 0.08, 1.42, 0.55), 0.01); s.box("navy", (-w / 2 + 0.05, 1.42, -0.36), (w / 2 - 0.05, 2.35, -0.33), 0.0); s.quad("red", [(-w / 2 - 0.05, 2.35, 0.42), (w / 2 + 0.05, 2.35, 0.42), (0, 3.05, 0.42)]); s.box("red", (-w / 2, 2.35, 0.36), (w / 2, 2.6, 0.42), 0.0); s.sign("puppet", (0, 2.55, 0.46), scale=0.72, back="gold")
    for q, c in ((-0.35, "butter"), (0.35, "green")):
        s.ball(c, 0.13, (q, 1.72, 0.22), (1, 1.1, 1), 2); s.lathe(c, [(0.16, 0), (0.1, 0.24), (0, 0.26)], (q, 1.4, 0.22), 10); s.ball("ink", 0.02, (q - 0.045, 1.76, 0.34)); s.ball("ink", 0.02, (q + 0.045, 1.76, 0.34))
    s.lathe("steel", [(0.11, 0), (0.05, 0.12), (0, 0.2)], (-0.35, 1.83, 0.22), 9); s.box("green", (0.24, 1.62, 0.3), (0.46, 1.7, 0.6), 0.02); s.rod("timber", (-0.3, 1.5, 0.27), (0.1, 1.9, 0.34), 0.025, 6)
    for k in range(3):
        for i in range(4):
            px, pz = -1.35 + i * 0.9, 1.9 + k * 1.05; q = s.at(px, 0, pz); deckchair(s, px, pz, 0 + (i * 7 + k * 5) % 13 - 6, GAY[(i + k) % 6], float(height(q[0], q[2])) - y, flat=(i, k) == (2, 1))


# ---- the front ---------------------------------------------------------

def tram(L, B, x, z):
    """A toast-rack tram: benches all the way across, no sides, brass everywhere. Good cover, too."""
    m = B("tram", "metal"); a = B("tram_air", solid=False, far=0); w, h = 1.0, 3.0; long = 4.3
    box(m, "red", (x - long, 0.35, z - w), (x + long, 0.62, z + w), 0.04); box(m, "deck", (x - long, 0.62, z - w), (x + long, 0.66, z + w), 0.0); box(m, "ink", (x - long + 0.8, 0.08, z - 0.6), (x + long - 0.8, 0.36, z + 0.6), 0.02)
    for sx in (-1, 1):
        for k in (1.4, 2.6):
            for sz in (-0.62, 0.62):
                m.cyl(M("steel"), 0.24, 0.08, (x + sx * k, 0.25, z + sz - 0.04), rot=euler(x=90), seg=14)
        box(m, "red", (x + sx * long - 0.06, 0.6, z - w), (x + sx * long + 0.06, 1.55, z + w), 0.04); box(m, "cream", (x + sx * long - 0.07, 1.2, z - w * 0.9), (x + sx * long + 0.07, 1.5, z + w * 0.9), 0.02); ball(a, "bulb", 0.13, (x + sx * (long + 0.08), 1.0, z)); a.cyl(M("brass"), 0.05, 0.9, (x + sx * (long - 0.35), 0.66, z + 0.5)); rod(a, "brass", (x + sx * (long - 0.35), 1.56, z + 0.5), (x + sx * (long - 0.35), 1.56, z + 0.22), 0.02)
        sign(a, "tram", (x + sx * long + (0.086 if sx > 0 else -0.056), h + 0.243, z), yaw=-90 * sx, scale=0.46); box(m, "ink", (x + sx * long - 0.05, h - 0.02, z - 0.95), (x + sx * long + 0.08, h + 0.34, z + 0.95), 0.02)
    for i in range(7):
        q = x - long + 0.95 + i * 1.1
        for sz in (-0.94, 0.94):
            rod(m, "brass", (q, 0.66, z + sz), (q, h, z + sz), 0.028, 7)
        if i < 6:
            box(m, "timber", (q + 0.2, 1.02, z - 0.92), (q + 0.62, 1.07, z + 0.92), 0.01); box(m, "timber", (q + 0.6, 1.1, z - 0.92), (q + 0.65, 1.55, z + 0.92), 0.01); [(box(a, "red", (q + 0.32, 0.64, z + k - 0.02), (q + 0.52, 1.04, z + k + 0.02), 0.005), box(a, "red", (q + 0.605, 0.64, z + k - 0.02), (q + 0.645, 1.2, z + k + 0.02), 0.0)) for k in (-0.8, 0.0, 0.8)]
    box(m, "cream", (x - long - 0.2, h, z - w - 0.1), (x + long + 0.2, h + 0.12, z + w + 0.1), 0.04); box(m, "cream", (x - long + 0.3, h + 0.12, z - w + 0.3), (x + long - 0.3, h + 0.24, z + w - 0.3), 0.04)
    for sz, yaw in ((-1, 0), (1, 180)):
        bulbs(a, [(x - long - 0.2, h - 0.03, z + sz * (w + 0.12)), (x + long + 0.2, h - 0.03, z + sz * (w + 0.12))], 0.4, 0.045); box(a, "red", (x - 1.57, 0.35, min(z + sz * (w - 0.05), z + sz * (w + 0.004))), (x + 1.57, 0.63, max(z + sz * (w - 0.05), z + sz * (w + 0.004))), 0.0); sign(a, "tram_side", (x, 0.49, z + sz * (w + 0.009)), yaw=yaw, scale=0.62)
        for i in range(16):
            p, q = x - long + i * long / 8, x - long + (i + 1) * long / 8; quad(a, ["coral", "white"][i % 2], [(p, h, z + sz * (w + 0.1)), (q, h, z + sz * (w + 0.1)), ((p + q) / 2, h - 0.24, z + sz * (w + 0.1))], (0, 0, sz), both=True)
    # Rails let into the paving, and the buffers at each end of the line
    g = B("tram_rails", solid=False)
    for dz in (-0.62, 0.62):
        box(g, "steel", (13.6, 0.002, z + dz - 0.045), (56.6, 0.012, z + dz + 0.045), 0.0); box(g, "ink", (13.6, 0.001, z + dz - 0.09), (56.6, 0.008, z + dz - 0.05), 0.0)
    for bx in (13.4, 56.8):
        box(m, "timber", (bx - 0.14, 0, z - 0.9), (bx + 0.14, 0.95, z + 0.9), 0.03); [m.cyl(M("red"), 0.18, 0.2, (bx + (0.14 if bx < 30 else -0.34), 0.72, z + dz), rot=euler(z=-90), seg=14) for dz in (-0.5, 0.5)]
    quad(g, "butter", [(x - 5.0, 0.006, z + 1.3), (x + 5.0, 0.006, z + 1.3), (x + 5.0, 0.006, z + 1.42), (x - 5.0, 0.006, z + 1.42)], (0, 1, 0))


def cart(B, x, z, yaw):
    """The tea-and-ices tricycle."""
    s = Spot(B, x, z, yaw, name="cart"); s.box("sky", (-0.5, 0.35, -0.4), (0.5, 1.0, 0.45), 0.04, True); s.box("white", (-0.54, 1.0, -0.44), (0.54, 1.06, 0.49), 0.02, True); s.sign("icecream", (0, 0.68, 0.456), scale=0.3)
    for q in (-0.56, 0.56):
        s.lathe("ink", [(0.3, -0.02), (0.34, -0.02), (0.34, 0.02), (0.3, 0.02)], (q, 0.34, 0.15), 18, euler(z=90)); [s.rod("steel", (q, 0.34, 0.15), (q, 0.34 + 0.3 * math.cos(t), 0.15 + 0.3 * math.sin(t)), 0.008, 4) for t in np.linspace(0, math.tau, 9)[:-1]]
    s.lathe("ink", [(0.3, -0.02), (0.34, -0.02), (0.34, 0.02), (0.3, 0.02)], (0, 0.34, -1.5), 18, euler(z=90)); s.rod("red", (0, 0.55, -0.4), (0, 0.6, -1.3), 0.03); s.rod("red", (0, 0.34, -1.5), (0, 0.95, -1.2), 0.03); s.box("ink", (-0.12, 0.95, -1.35), (0.12, 1.02, -1.05), 0.03); parasol(s, 0.3, 0.0, "pink", 1.0, 1.4)


def bin_(B, x, z, c="mint"):
    s = Spot(B, x, z, 0); s.lathe(c, [(0.26, 0), (0.3, 0.75), (0.32, 0.78), (0.27, 0.78), (0, 0.7)], (0, 0, 0), 14); r = rng(x, z); [s.ball(["white", "pink", "butter", "timber"][i % 4], 0.07, (r.uniform(-0.15, 0.15), 0.75 + 0.008 * i, r.uniform(-0.15, 0.15)), (1, 0.7, 1.2)) for i in range(5)]; [ticket(s, r.uniform(-0.8, 0.8), r.uniform(-0.8, 0.8), r) for _ in range(5)]


def litter(B, lo, hi, n, seed=1, y=0.0):
    """Tickets, cornets, sticks and petals; most of it blown against the edges."""
    r = np.random.default_rng(seed)
    for i in range(n):
        x = r.uniform(lo[0], hi[0]); z = r.uniform(lo[1], hi[1]); u = r.random()
        if u < 0.6:
            z = lo[1] + (hi[1] - lo[1]) * (0.12 * r.random() if r.random() < 0.5 else 1 - 0.12 * r.random())
        s = Spot(B, x, z, 0, y)
        if i % 9 == 0:
            cornet(s, 0, 0, 0, r.uniform(0, 6), GAY[i % 6])
        elif i % 7 == 0:
            s.quad("white", [(0, 0.012, 0), (0.24, 0.014, 0.05), (0.2, 0.05, 0.32), (-0.05, 0.012, 0.28)])
        else:
            [ticket(s, r.uniform(-0.3, 0.3), r.uniform(-0.3, 0.3), r) for _ in range(3)]


def photo_board(B, x, z, yaw):
    """Put your face in the hole. One hole is a good deal higher than the other."""
    s = Spot(B, x, z, yaw, name="photo_board"); s.box("sky", (-1.0, 0.1, -0.05), (1.0, 2.2, 0.0), solid=True); s.box("sand", (-1.0, 0.1, 0.0), (1.0, 0.5, 0.012), 0.0); s.sign("photo_board", (0, 2.34, 0.02), back="red"); [s.box("timber", (q - 0.05, -0.01, -0.1), (q + 0.05, 1.2, -0.04)) for q in (-0.6, 0.6)]
    for q, y, c, k in ((-0.45, 1.5, "red", 1.0), (0.45, 1.15, "butter", 0.85)):
        s.lathe(c, [(0, 0), (0.3 * k, 0), (0.24 * k, 0.8 * k), (0, 0.8 * k)], (q, y - 1.0 * k, 0.0), 12, None); s.lathe("ink", [(0, 0), (0.16, 0), (0.16, 0.02), (0, 0.02)], (q, y, 0.004), 18, euler(x=90)); s.lathe("orange", [(0.16, 0), (0.2, 0), (0.2, 0.03), (0.16, 0.03)], (q, y, 0.004), 18, euler(x=90)); [s.rod("rose", (q + e * 0.2 * k, y - 0.35 * k, 0.05), (q + e * 0.42 * k, y - 0.1 * k + (0.2 if e > 0 else 0), 0.05), 0.05, 6) for e in (-1, 1)]
    for q in (-0.9, 0.9):
        s.rod("timber", (q, 0.0, -0.7), (q, 1.6, -0.06), 0.03)


def piano(B, x, z, yaw, y=0.0):
    s = Spot(B, x, z, yaw, y, name="piano"); s.box("coral", (-0.75, 0.1, -0.35), (0.75, 1.25, 0.05), 0.03, True); s.box("coral", (-0.75, 0.62, 0.0), (0.75, 0.72, 0.36), 0.02, True); s.box("white", (-0.68, 0.72, 0.1), (0.68, 0.745, 0.34), 0.004)
    for i in range(24):
        s.box("ink", (-0.67 + i * 0.0567, 0.722, 0.34), (-0.668 + i * 0.0567, 0.747, 0.1), 0.0)
        if i % 7 not in (2, 6):
            s.box("ink", (-0.655 + i * 0.0567 + 0.02, 0.745, 0.1), (-0.655 + i * 0.0567 + 0.045, 0.76, 0.24), 0.002)
    for q in (-0.7, 0.7):
        s.box("butter", (q - 0.05, 0, 0.24), (q + 0.05, 0.64, 0.34), 0.02); s.lathe("brass", [(0, 0), (0.05, 0), (0.02, 0.05), (0.02, 0.16), (0.04, 0.18), (0, 0.18)], (q, 1.25, -0.1), 9); s.ball("bulb", 0.03, (q, 1.46, -0.1), (1, 1.5, 1))
    s.box("white", (-0.3, 0.82, 0.055), (0.0, 1.16, 0.065), 0.0); s.box("white", (0.02, 0.82, 0.055), (0.32, 1.16, 0.065), 0.0); s.sign("piano", (0, 1.55, -0.15), scale=0.7, back="gold"); [s.rod("brass", (q, 1.2, -0.18), (q, 1.6, -0.18), 0.015) for q in (-0.2, 0.2)]; s.lathe("red", [(0, 0.44), (0.19, 0.44), (0.2, 0.5), (0, 0.52)], (0, 0, 0.75), 14); s.rod("ink", (0, 0, 0.75), (0, 0.45, 0.75), 0.04)


def telescope(B, x, z, yaw):
    s = Spot(B, x, z, yaw, name="telescope"); s.lathe("mint", [(0, 0), (0.24, 0), (0.2, 0.08), (0.07, 0.14), (0.06, 1.15), (0.1, 1.2), (0, 1.22)], (0, 0, 0), 14); s.rod("brass", (0, 1.38, 0.35), (0, 1.52, -0.45), 0.085, 14); s.rod("ink", (0, 1.37, 0.4), (0, 1.38, 0.33), 0.05, 12); s.lathe("brass", [(0.09, 0), (0.12, 0), (0.12, 0.06), (0.09, 0.06)], (0, 1.52, -0.44), 14, euler(x=-80)); s.box("red", (-0.1, 1.15, -0.08), (0.1, 1.36, 0.12), 0.03); s.solid.cyl(M("mint"), 0.12, 1.3, s.at(0, 0, 0), seg=8)


def gramophone(B, x, z, yaw, y):
    s = Spot(B, x, z, yaw, y, name="gramophone"); s.box("timber", (-0.24, 0, -0.24), (0.24, 0.2, 0.24), 0.02); s.lathe("ink", [(0, 0), (0.18, 0), (0.18, 0.012), (0, 0.012)], (0, 0.21, 0.02), 24); s.lathe("coral", [(0, 0), (0.06, 0), (0.06, 0.004), (0, 0.004)], (0, 0.222, 0.02), 16); s.rod("brass", (0, 0.18, -0.2), (0, 0.32, -0.2), 0.035); s.rod("brass", (0, 0.15, 0.02), (0, 0.24, 0.02), 0.008); s.lathe("brass", [(0.03, 0), (0.05, 0.25), (0.14, 0.45), (0.34, 0.6), (0.33, 0.6), (0.12, 0.44)], (0, 0.28, -0.2), 16, euler(x=28)); s.rod("brass", (0.12, 0.3, -0.18), (0.06, 0.24, 0.08), 0.012)


# ---- the arcade --------------------------------------------------------

CAB = ["coral", "jade", "navy", "orange", "lilac", "sky"]
CABINETS = []                                                             # (x, y, z, yaw, game) of every live screen


def cabinet(B, x, z, yaw, k, y=0.0, live=True):
    s = Spot(B, x, z, yaw, y, name="cabinets"); c = CAB[k % 6]; w = 0.36
    s.box(c, (-w, 0, -0.42), (w, 0.78, 0.3), 0.02, True); s.box("ink", (-w + 0.02, 0.78, -0.42), (w - 0.02, 1.85, -0.05), 0.01, True)
    for q in (-1, 1):
        s.box(c, (q * w - 0.025, 0.7, -0.42), (q * w + 0.025, 1.9, 0.06), 0.01); s.box("butter", (q * w - 0.03, 0.05, -0.1), (q * w + 0.03, 0.7, -0.04), 0.004)
    s.box("ink", (-w, 0.78, -0.05), (w, 0.86, 0.36), 0.015); s.rod("steel", (-0.16, 0.86, 0.18), (-0.16, 0.98, 0.18), 0.012); s.ball("red", 0.035, (-0.16, 1.0, 0.18)); [s.lathe(["butter", "red", "sky"][i], [(0, 0), (0.028, 0), (0.024, 0.02), (0, 0.022)], (0.02 + i * 0.1, 0.86, 0.17 + 0.02 * (i % 2)), 9) for i in range(3)]
    s.sign(f"cab{k % 6}", (0, 1.96, 0.05), lit=True, back=c); s.box("brass", (-0.12, 0.42, 0.3), (0.12, 0.62, 0.315), 0.004); s.box("ink", (-0.02, 0.5, 0.315), (0.02, 0.58, 0.32), 0.0)
    if live:
        p = s.at(0, 1.36, 0.0); CABINETS.append((float(p[0]), float(p[1]), float(p[2]), yaw, k))


def stool(s, x, z, c, fallen=False):
    if fallen:
        s.rod("steel", (x, 0.18, z), (x + 0.6, 0.12, z + 0.15), 0.03); s.ball(c, 0.18, (x, 0.18, z), (0.35, 1, 1)); return
    s.lathe("steel", [(0, 0), (0.18, 0), (0.03, 0.05), (0.03, 0.6), (0, 0.6)], (x, 0, z), 10); s.lathe(c, [(0, 0.6), (0.17, 0.6), (0.18, 0.68), (0, 0.7)], (x, 0, z), 12)


def claw(B, x, z, yaw, y):
    s = Spot(B, x, z, yaw, y, name="cabinets"); s.box("pink", (-0.5, 0, -0.45), (0.5, 0.85, 0.45), 0.03, True); s.box("red", (-0.52, 1.85, -0.47), (0.52, 2.15, 0.47), 0.03, True); s.box("red", (-0.42, 1.845, 0.44), (0.42, 2.155, 0.474), 0.0); s.sign("claw", (0, 2.0, 0.478), lit=True)
    for a in (-0.48, 0.48):
        for b in (-0.43, 0.43):
            s.box("white", (a - 0.03, 0.85, b - 0.03), (a + 0.03, 1.85, b + 0.03), 0.004, True)
    r = rng(x, z)
    for i in range(22):
        bear(s, r.uniform(-0.36, 0.36), 0.85 + 0.12 * (i // 9), r.uniform(-0.32, 0.3), GAY[i % 6], 0.75)
    s.rod("steel", (0.1, 1.85, 0), (0.1, 1.5, 0), 0.012); [s.rod("steel", (0.1, 1.5, 0), (0.1 + 0.09 * math.cos(t), 1.4, 0.09 * math.sin(t)), 0.01) for t in (0, 2.1, 4.2)]; s.box("neon_pink", (-0.46, 1.8, -0.4), (0.46, 1.84, -0.36), 0.0)


def pusher(B, x, z, y):
    """Penny falls, six sided."""
    m = B("cabinets", "wood"); a = B.near(x, z); m.lathe(M("red"), [(0, 0), (1.25, 0), (1.25, 0.8), (1.1, 0.95), (0, 0.95)], (x, y, z), seg=6, wear=0); m.lathe(M("gold"), [(1.0, 2.1), (1.3, 2.1), (1.2, 2.5), (0, 2.7)], (x, y, z), seg=6, wear=0); m.cyl(M("ink"), 0.35, 1.71, (x, y + 0.94, z), seg=6); a.lathe(M("steel"), [(0, 0.96), (1.0, 0.96), (1.0, 0.98), (0.7, 0.98), (0.7, 1.08), (0, 1.08)], (x, y, z), seg=6, wear=0); r = rng(x, z)
    for i in range(110):
        t, q = r.uniform(0, math.tau), r.uniform(0.4, 0.97); e = q * math.cos(t % (math.pi / 3) - math.pi / 6); q *= 0.92 if 0.56 < e < 0.65 else min(1.0, 0.82 / e); a.cyl(M(["brass", "gold"][i % 2]), 0.035, 0.008, (x + q * math.cos(t), y + (0.979 if e > 0.605 else 1.079) + 0.006 * (i % 3), z + q * math.sin(t)), seg=8)
    bulbs(a, [(x + 1.32 * math.cos(t), y + 2.14, z + 1.32 * math.sin(t)) for t in np.linspace(0, math.tau, 7)], 0.3, 0.04)


def arcade_fill(L, B):
    y = 0.63; CABINETS.clear()
    for i in range(6):                                                    # back to back, two islands
        cabinet(B, 8.6 + i * 0.86, 25.35, 0, i, y); cabinet(B, 8.6 + i * 0.86, 24.45, 180, i + 3, y)
    for i in range(5):
        cabinet(B, 21.3, 24.6 + i * 0.86, 90, i + 1, y); cabinet(B, 20.4, 24.6 + i * 0.86, -90, i + 4, y)
    for i in range(7):
        cabinet(B, 7.4 + i * 0.95, 36.35, 180, i * 5 + 2, y)
    for i in range(6):
        cabinet(B, 19.0 + i * 0.95, 36.35, 180, i + 1, y)
    for i in range(4):
        cabinet(B, 25.35, 29.6 + i * 0.95, -90, i + 2, y)
    for x, z, yaw in ((6.95, 28.0, 90), (6.95, 29.2, 90), (6.95, 34.3, 90)):
        claw(B, x, z, yaw, y)
    pusher(B, 9.8, 32.6, y); pusher(B, 21.4, 32.8, y)
    s = Spot(B, 0, 0, 0, y); r = np.random.default_rng(4)
    for i, (x, z) in enumerate(((9.4, 26.5), (11.6, 26.4), (12.7, 26.6), (19.3, 25.4), (22.4, 26.3), (22.5, 27.9), (9.2, 35.2), (12.0, 35.1), (20.2, 35.2), (22.9, 35.1), (24.2, 31.2), (24.1, 33.0))):
        stool(s, x, z, GAY[i % 6], fallen=i in (3, 7, 9))
    for i in range(46):
        ticket(s, r.uniform(6.8, 25.4), r.uniform(22.8, 36.0), r)
    for x, z in ((15.4, 26.2), (17.0, 34.2), (11.1, 29.8)):               # popcorn
        s.lathe("white", [(0, 0), (0.09, 0), (0.12, 0.24), (0, 0.2)], (x, 0.11, z), 8, euler(z=88)); [s.ball("butter", 0.022, (x + r.uniform(0.1, 0.7), 0.02, z + r.uniform(-0.3, 0.3))) for _ in range(16)]
    # The cashier's window and what is behind it
    w = B("arcade", "wood"); box(w, "red", (18.6, y, 38.4), (22.4, y + 0.98, 39.0), 0.03); box(w, "gold", (18.5, y + 0.98, 38.3), (22.5, y + 1.05, 39.1), 0.02); p = Spot(B, 20.5, 41.55, 180, y); p.sign("prizes", (0, 3.1, 0.1), lit=True, back="red")
    for k in range(4):
        p.box("white", (-3.4, 0.5 + k * 0.62, -0.17), (3.4, 0.54 + k * 0.62, 0.32)); [bear(p, -3.15 + i * 0.42, 0.54 + k * 0.62, 0.1, GAY[(i + 2 * k) % 6], 1.0 + 0.35 * ((i * 3 + k) % 4 == 0)) for i in range(16)]
    q = Spot(B, 14.0, 41.0, 180, y); q.box("timber", (-1.3, 0, -0.3), (1.3, 0.78, 0.5), 0.02, True); [q.lathe("brass", [(0, 0), (0.04, 0), (0.04, 0.03 + 0.02 * (i % 4)), (0, 0.03 + 0.02 * (i % 4))], (-1.0 + 0.1 * i, 0.78, 0.2 + 0.05 * (i % 3)), 9) for i in range(14)]; q.lathe("white", [(0, 0), (0.045, 0), (0.05, 0.1), (0.04, 0.1), (0, 0.02)], (0.9, 0.78, 0.2), 10); q.sign("lost", (0, 1.8, -0.635), back="timber"); [q.box(["timber", "ink", "timber"][i], (-1.3 + i * 0.9, 0, -0.95), (-0.55 + i * 0.9, 0.5, -0.5), 0.02) for i in range(3)]
    sign(B("arcade_air", solid=False), "gallery", (32.0, y + 4.05, 28.0), yaw=0, lit=True, back="ink"); sign(B("arcade_air", solid=False), "scores", (37.62, y + 2.2, 25.2), yaw=90, back="gold"); sign(B("arcade_air", solid=False), "change", (15.7, y + 2.85, 36.78), yaw=0, lit=True, back="ink")
    # Prizes hung along the gallery's side
    g = Spot(B, 37.3, 31.0, -90, y); [bear(g, -1.6 + i * 0.5, 1.3 + 0.7 * (k), 0.05, GAY[(i + k) % 6], 1.3) for i in range(7) for k in range(3)]; [g.box("gold", (-1.9, 1.27 + 0.7 * k, -0.42), (1.7, 1.3 + 0.7 * k, 0.25)) for k in range(3)]
    m = B("machinery", solid=False)                                       # chains and cogs behind the ducks
    for k, z in enumerate((33.0, 35.2, 37.4)):
        h = y + 0.42 + 0.8 * k; rod(m, "steel", (26.1, h, z), (37.72, h, z), 0.04, 6); [rod(m, "steel", (x, [0.6, 1.1, 1.85][k] - 0.02, z + 0.05), (x, h, z + 0.02), 0.035, 6) for x in (28.0, 30.0, 34.0, 36.0)]; [m.cyl(M("brass"), 0.2, 0.05, (x, h, z - 0.025), rot=euler(x=90), seg=12) for x in (26.6, 32, 37.4)]
    # Hunting backdrop: painted hills and a night of bulbs
    for i in range(12):
        x = 26.4 + i * 1.0; m.lathe(M(["navy", "plum"][i % 2]), [(0, 0), (1.1, 0), (0.9, 0.7), (0.4, 1.15), (0, 1.25)], (x, y + 2.2, 41.4), rot=euler(x=0), seg=14, wear=0); ball(m, "bulb", 0.05, (x + 0.4, y + 4.2 + 0.35 * math.sin(i * 2.2), 41.5), detail=1); rod(m, "ink", (x + 0.4, y + 4.2 + 0.35 * math.sin(i * 2.2), 41.5), (x + 0.4, y + 4.2 + 0.35 * math.sin(i * 2.2), 41.72), 0.015, 5)


def dress(L, B, seabed):
    # Along the sea side, then the town side. Nothing stands on x -36..-13, z -3..3 (the float) or in front of the stairs
    for x, z, yaw, kind, a in ((-0.9, 4.6, 180, "floss", "pink"), (13.0, 4.7, 180, "whelks", "navy"), (-17.3, 4.9, 180, "balloon", "mint"), (31.6, 4.2, 180, "toffee", "red"), (38.4, 4.2, 180, "hats", "butter"), (-30.8, 11.2, 180, "ducks", "sky"),
            (43.4, 7.6, 90, "hoopla", "red"), (-49.6, 7.4, 90, "coconut", "green"), (56.2, 8.0, 180, "fortune", "lilac"), (-16.4, 11.4, -90, "news", "coral")):
        stall(B, x, z, yaw, kind, a)
    tram(L, B, 31.0, -3.5)
    cart(B, 18.6, 3.4, 150); cart(B, -11.2, 4.1, 200)
    for i, (x, z, yaw, c) in enumerate(((-52.6, -10.6, 90, "coral"), (-52.6, -8.5, 90, "sky"), (-52.6, -6.4, 90, "butter"), (-52.6, -4.3, 90, "mint"), (58.6, 8.6, 180, "pink"), (60.8, 8.6, 180, "sky"))):
        hut(B, x, z, yaw, c, ["huts", "huts2", "huts3"][i % 3], open_=i in (1, 4))
    for i, (x, z) in enumerate(((-6.0, 11.2), (0.4, 14.6), (-3.2, 17.6), (12.2, 15.6), (24.5, 11.6), (45.0, 13.0), (45.4, 18.4), (56.8, 13.4), (-1.2, 10.6))):
        beach_party(B, x, z, seabed, i)
    puppets(B, 25.4, 18.4, 180, seabed); height_board(B, -37.45, 4.93, 0); height_board(B, 52.4, 3.4, 65, far=True)
    photo_board(B, -9.6, -5.9, 0); piano(B, 7.6, 10.9, 205, 0.46); telescope(B, 27.9, 4.9, 180)
    for i, (x, z) in enumerate(((-32, -3.9), (-11.9, -6.1), (14.0, 2.6), (21.6, 5.4), (29.0, -6.4), (41.6, 4.8), (55.2, -3.0), (-19.6, 5.4), (-38.4, 9.8))):
        bin_(B, x, z, GAY[i % 6])
    litter(B, (-53, -6.6), (13, 5.7), 70, 1); litter(B, (13, -7), (61, 5.8), 60, 2); litter(B, (-33, 6.5), (-15, 12.6), 24, 3)
    arcade_fill(L, B)
    # Shop fronts and walls that would be blank
    a = B("shop_air", solid=False)
    for key, x, scale in (("p_sun", -27.94, 0.82), ("p_parade", -35.2, 1.0)):
        sign(a, key, (x, 1.75, -6.79), yaw=180, scale=scale, back="white")
    t = B("tunnel_bits", solid=False)
    for i, x in enumerate((-38.4, -34.0, -29.6)):                          # cherubs on wires, facing the boats
        z = 32.9 if i % 2 else 36.9; cord((x, 4.66, z), (x, 2.9, z), r=0.01); ball(t, "rose", 0.24, (x, 2.5, z), (1, 1.2, 0.9)); ball(t, "rose", 0.15, (x, 2.88, z)); ball(t, "butter", 0.155, (x, 2.93, z + 0.03), (1, 0.8, 1)); [ball(t, "white", 0.2, (x + q * 0.27, 2.62, z + 0.1), (0.9, 1.2, 0.25)) for q in (-1, 1)]; rod(t, "gold", (x - 0.3, 2.5, z - 0.2), (x + 0.3, 2.7, z - 0.2), 0.012, 4)
    for i in range(16):                                                    # paper roses round the island
        x = -40.6 + i * 0.88
        for z in (32.55, 37.25):
            ball(t, ["red", "pink", "white"][i % 3], 0.12, (x, 0.3, z), detail=1); ball(t, "green", 0.09, (x + 0.2, 0.25, z), detail=1)


def tower(L, B, x, z, y):
    """The lifeguard's tower after whatever happened: legs folded, box down at an angle, a flag still up."""
    m = B("lifeguard", "wood"); a = B("lifeguard_air", solid=False); r = euler(z=13, x=-6); at = lambda *p: r @ np.array(p, float) + (x, y + 1.5, z)
    m.box(M("white"), (2.6, 0.14, 2.4), at(0, 0, 0), r, bevel=0.02); m.box(M("red"), (2.6, 1.0, 0.1), at(0, 0.55, 1.15), r, bevel=0.02); m.box(M("red"), (0.1, 1.0, 2.3), at(1.25, 0.55, 0), r, bevel=0.02); m.box(M("white"), (0.1, 2.5, 0.1), at(1.2, 1.25, -1.1), r); m.box(M("white"), (0.1, 2.5, 0.1), at(-1.2, 1.25, 1.1), r); m.box(M("white"), (0.1, 2.5, 0.1), at(1.2, 1.25, 1.1), r); m.box(M("butter"), (2.9, 0.1, 2.7), at(0.1, 2.5, 0.1), r @ euler(x=7), bevel=0.02)
    for p, q in (((-1.1, 0, -1.0), (-1.9, -1.9, -1.4)), ((1.1, 0, -1.0), (1.5, -1.6, -1.2)), ((1.1, 0, 1.0), (1.9, -1.6, 1.6)), ((-1.1, 0, 1.0), (-0.2, -1.9, 1.9))):
        m.beam(M("jade"), at(*p), at(*q), (0.12, 0.12))
    foot, head = (x - 4.0, y - 0.2, z - 0.4), tuple(at(-1.25, 0.08, -0.2)); L.slope(foot, head, 1.8, 0.1, "wood")
    d = np.array(head) - np.array(foot)
    for s in (-0.7, 0.7):
        rod(m, "white", np.array(foot) - d * 0.14 + (0, 0, s), np.array(head) + d * 0.03 + (0, 0, s), 0.05, 6); q = np.array(foot) + d * 0.02 + (0, 0, s); rod(m, "white", q, (q[0], -2.6, q[2]), 0.06, 6)
    for i in range(12):
        q = np.array(foot) + d * (i + 0.5) / 12; box(a, ["white", "sky"][i % 2], q - (0.1, 0.025, 0.72), q + (0.1, 0.025, 0.72), 0.01)
    sign(a, "lifeguard", tuple(at(0, 0.6, -1.0)), yaw=180, back="red"); [rod(a, "white", at(q, 0.0, -1.16), at(q, 0.9, -1.16), 0.04, 6) for q in (-0.5, 0.5)]; a.tube(M("red"), [at(0.7 + 0.32 * math.cos(t), 0.6 + 0.32 * math.sin(t), 1.05) for t in np.linspace(0, math.tau, 20)], 0.07, 8); a.lathe(M("white"), [(0, 0), (0.14, 0), (0.12, 1.6), (0.07, 4.2), (0, 4.25)], (x + 2.6, y - 0.8, z + 1.4), seg=8, wear=0.2); quad(a, "red", [(x + 2.6, y + 3.4, z + 1.4), (x + 2.6, y + 2.8, z + 1.4), (x + 3.5, y + 2.95, z + 1.5)], both=True); quad(a, "butter", [(x + 2.6, y + 2.8, z + 1.4), (x + 2.6, y + 2.3, z + 1.4), (x + 3.4, y + 2.45, z + 1.5)], both=True)
