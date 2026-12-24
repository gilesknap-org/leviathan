"""The back: one form, shared by the island and the creature so that their outlines agree.
Sea level z = 0, origin amidships, the hidden head lies towards +Y."""
import math

import numpy as np

from kit import T, Kit
from lib import TAU, fbm, gauss, mix, ridged, smooth, worley

LIGHTHOUSE = (60.0, 96.0)
TERRACE = (47.0, -10.0, 17.5)
JETTY = (93.0, -16.0)
# what shows of her when she sleeps: brow crags ahead, tail knuckles astern
SKERRIES = [(-9, 282, 5.0, 9), (11, 288, 4.2, 8), (2, 300, 2.6, 6), (-20, 270, 2.0, 6), (22, 272, 2.4, 7),
            (1, -212, 3.0, 9), (-3, -246, 1.8, 7), (2, -276, .7, 5)]


def height(x, y):
    """Back surface height, metres."""
    n2 = np.stack([x, y, 0 * x], -1).astype(np.float32)
    kx = 7 * np.sin(y / 52.0)
    ax = 96 * (1 + .10 * y / 150 - .10 * np.clip(-y / 150, 0, 1) ** 2)
    r = ((np.abs(x) / ax) ** 2.3 + (np.abs(y) / 152) ** 2.3) ** (1 / 2.3)
    r = r + .075 * fbm(n2 * .017, 4, seed=21) + .03 * fbm(n2 * .06, 3, seed=22)
    # gullies and buttresses
    r = r + .075 * (ridged(n2 * .030, 3, seed=23) ** 2 - .45) * (1 - .8 * gauss(x, 98, 26) * gauss(y, JETTY[1], 30))
    cove = gauss(x, 98, 20) * gauss(y, JETTY[1], 24)
    c = 12 + 12 * fbm(n2 * .016, 3, seed=5) + 7 * smooth(10, -80, x) + 5 * smooth(60, 130, y)
    c = c * (1 - .88 * cove)
    z = mix(-17.0, c, smooth(1.0, .93 - .10 * cove - .05 * smooth(-.2, .5, fbm(n2 * .02, 2, seed=24)), r))
    inside = smooth(1.0, .80, r)
    z += 19 * np.clip(1 - r ** 2, 0, 1) ** .8
    win = smooth(-135, -45, y) * smooth(138, 75, y)
    rough = ridged(n2 * .028, 4, seed=9)
    z += (15 * np.exp(-(((x - kx) / 13) ** 2)) + 9 * np.exp(-(((x - kx) / 34) ** 2))) * win * (.55 + .7 * rough)
    z += 14 * np.exp(-((x + 5) ** 2 + (y - 38) ** 2) / 20 ** 2) + 7 * np.exp(-((x - 4) ** 2 + (y + 52) ** 2) / 15 ** 2)
    z += 5.5 * np.exp(-(((np.abs(x) - 47) / 9) ** 2)) * win * (.4 + rough) * inside
    # spurs: evenly spaced, always curved the same way
    ph = (y + .0036 * x ** 2) / 31
    spur = (.5 + .5 * np.cos(ph * TAU)) ** 2.5
    z += (spur * 4.2 - 1.2) * inside * smooth(6, 30, np.abs(x - kx)) * (.6 + .5 * rough)
    z += (2.6 * fbm(n2 * .035, 4, seed=31) + 3.0 * (ridged(n2 * .07, 3, seed=33) - .5) * smooth(12, 34, z)) * inside
    # made ground: station terrace, lighthouse knoll, the road up from the cove
    tx, ty, tz = TERRACE
    t = smooth(1.25, .85, (np.abs((x - tx) / 25) ** 3 + np.abs((y - ty) / 37) ** 3) ** (1 / 3))
    z = mix(z, tz + .25 * fbm(n2 * .1, 2, seed=3), t)
    lx, ly = LIGHTHOUSE
    d = np.hypot(x - lx, y - ly)
    z = mix(z, 25 + .2 * fbm(n2 * .2, 2, seed=3), smooth(17, 7, d) * .98)
    s = np.clip((JETTY[0] - 6 - x) / 26, 0, 1)
    road = np.exp(-((y - JETTY[1] - 7 * np.sin(s * 3.1)) / 4.5) ** 4) * smooth(90, 86, x) * smooth(60, 64, x)
    z = mix(z, 3.0 + (tz - 3.0) * s, road)
    return z


def sdf(p):
    """Signed distance, roughly: height field with undercut, bedded cliffs."""
    x, y, z = p[:, 0], p[:, 1], p[:, 2]
    q = p * np.array([.05, .05, .11], np.float32)
    amp = smooth(-16, -4, z) * smooth(46, 20, z) * 1.0 + .35
    wx, wy = 4.0 * fbm(q, 4, seed=41), 4.0 * fbm(q, 4, seed=42)
    bed = 1.5 * (fbm(np.stack([x * .02, y * .02, z * .55], -1), 3, seed=43))
    rr = np.maximum(np.hypot(x / 95, y / 150), .2)
    flat = smooth(1.35, 1.0, (np.abs((x - TERRACE[0]) / 25) ** 3 + np.abs((y - TERRACE[1]) / 37) ** 3) ** (1 / 3))
    amp = amp * (1 - flat)
    h = height(x + amp * (wx + bed * x / 95 / rr), y + amp * (wy + bed * y / 150 / rr))
    d = (z - h) * .5
    # fallen blocks along the shore
    f1, _, cid = worley(np.stack([x / 8.5, y / 8.5, 0 * x], -1), seed=45)
    rad = 1.2 + 3.6 * cid ** 2.2
    keep = (h < 3) & (cid > .3) & (np.hypot(x - JETTY[0] - 5, y - JETTY[1]) > 17)
    b = np.sqrt((f1 * 8.5) ** 2 + (1.25 * (z + 1.2)) ** 2) - rad + .6 * fbm(p * .5, 3, seed=46)
    return np.where(keep & (h > -14.5), np.minimum(d, b), d)


def ground(x, y):
    return float(height(np.array([float(x)]), np.array([float(y)]))[0])


# ---------------------------------------------------------------- the station
def _gable(k, w, l, h, ridge, x, y, z, rz, wall="render_white", roof="corrugated", lit=(), floors=1, panes=4):
    """Long building, ridge along local Y, with windows down both sides."""
    with k.push(T(x, y, z, 0, 0, rz)):
        k.box(w + .3, l + .3, 1.6, 0, 0, -.4, "concrete")
        k.box(w, l, h, 0, 0, .4 + h / 2, wall)
        zt = h + .4
        for s in (-1, 1):
            k.add([(-w / 2, s * l / 2, zt), (w / 2, s * l / 2, zt), (0, s * l / 2, zt + ridge)], [[0, 1, 2] if s < 0 else [2, 1, 0]], wall)
            sl = math.hypot(w / 2 + .5, ridge * (1 + 1.0 / w))
            k.box(sl, l + .9, .14, s * (w / 4 + .16), 0, zt + ridge / 2 - .02, roof, ry=s * math.degrees(math.atan2(ridge, w / 2)))
        k.box(.4, l + 1, .16, 0, 0, zt + ridge + .06, "steel")
        n = 0
        for f in range(floors):
            fz = .4 + h * (f + .55) / floors
            for i in range(panes):
                yy = -l / 2 + l * (i + .5) / panes
                for s in (-1, 1):
                    k.pane(1.5, 1.5, s * (w / 2 + .03), yy, fz, 90 * s, 2, 3, "window_lit" if n in lit else "window")
                    k.box(.2, 1.8, .14, s * (w / 2 + .06), yy, fz - .84, "concrete")
                    n += 1
        k.box(1.3, .12, 2.2, w * .2, -l / 2 - .04, 1.5, "orange")
        k.box(2.2, 1.3, .12, w * .2, -l / 2 - .6, 2.8, "steel")
        k.cyl(.28, 2.4, -w * .2, l * .2, zt + ridge, "rust", 8)


def _lattice(k, a, b, h, z=0, r=.13, bays=5, paint="rust"):
    """Tapering four-legged tower from half-width a to b."""
    c = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    P = [[np.array([sx * w, sy * w, z + h * i / bays]) for sx, sy in c] for i in range(bays + 1) for w in [a + (b - a) * i / bays]]
    for j in range(4):
        k.tube([P[0][j], P[-1][j]], r, paint, 4)
        for i in range(bays):
            n = (j + 1) % 4
            k.tube([P[i + 1][j], P[i + 1][n]], r * .6, paint, 3, caps=False)
            k.tube([P[i][j], P[i + 1][n]] if i % 2 else [P[i][n], P[i + 1][j]], r * .5, paint, 3, caps=False)


def lighthouse(k, x, y, z):
    with k.push(T(x, y, z)):
        k.lathe([(3.9, -1.5), (3.9, .6), (3.4, .7)], paint="concrete", sides=18)
        k.lathe([(3.2, .6), (2.85, 4.0), (2.6, 7.2)], paint="render_white", sides=18, cap=False)
        k.lathe([(2.6, 7.2), (2.42, 10.4)], paint="red", sides=18, cap=False)
        k.lathe([(2.42, 10.4), (2.2, 15.4), (2.25, 15.8), (3.1, 16.3), (3.1, 16.55)], paint="render_white", sides=18)
        for i in range(12):
            a = TAU * i / 12
            k.cyl(.035, 1.1, 2.95 * math.cos(a), 2.95 * math.sin(a), 17.1, "steel", 4)
        k.ring(2.95, .04, 0, 0, 17.6, "steel", 18, 4)
        k.ring(2.95, .03, 0, 0, 17.1, "steel", 18, 4)
        k.cyl(1.55, .9, 0, 0, 17.0, "render_white", 12)
        for i in range(8):
            a = TAU * (i + .5) / 8
            k.box(.09, .09, 2.1, 1.5 * math.cos(a), 1.5 * math.sin(a), 18.5, "steel")
            k.pane(1.16, 2.0, 1.40 * math.cos(a + TAU / 16), 1.40 * math.sin(a + TAU / 16), 18.5, math.degrees(a + TAU / 16) + 90, 1, 2)
        k.lathe([(1.75, 19.5), (1.7, 19.7), (.9, 20.7), (.25, 21.1), (.2, 21.6), (.0, 21.7)], paint="red", sides=16)
        k.cyl(.04, 1.6, 0, 0, 22.3, "steel", 4)
        for h, a in ((3.4, -60), (7.6, -20), (12.4, -70)):
            q = math.radians(a)
            R = 3.0 - .07 * h
            k.pane(.7, 1.1, R * math.cos(q), R * math.sin(q), h, a + 90, 1, 2, "window_lit" if h > 12 else "window")
        k.box(1.1, .2, 2.0, 0, -3.28, 1.6, "orange", rx=3)
    _gable(k, 5.5, 8, 2.9, 1.9, x - 8.0, y - 1, ground(x - 8, y - 1) + .3, 12, panes=2, roof="slate")


def station(k):
    """Everything Halden Deep left standing. Tags let the ruined version treat parts apart."""
    tx, ty, z = TERRACE
    _gable(k, 12, 27, 7.2, 3.4, tx - 6, ty + 14, z, 6, lit=(3, 9), floors=2, panes=6)
    _gable(k, 8.5, 21, 3.4, 2.4, tx + 13.5, ty + 17, z, 6, wall="corr_red", lit=(5,), panes=5)
    # workshop with a saw-tooth roof
    with k.push(T(tx + 10, ty - 13, z, 0, 0, 6)):
        k.box(16.4, 14.4, 1.4, 0, 0, -.35, "concrete")
        k.box(16, 14, 5.4, 0, 0, 3.0, "corrugated")
        for i in range(4):
            x0 = -8 + 4 * i
            v = [(x0, -7, 5.7), (x0 + 4, -7, 5.7), (x0, -7, 8.0), (x0, 7, 5.7), (x0 + 4, 7, 5.7), (x0, 7, 8.0)]
            k.add(v, [[0, 1, 2], [5, 4, 3], [1, 4, 5, 2]], "corrugated")
            k.pane(13.4, 2.0, x0 - .03, 0, 6.85, -90, 9, 1)
        k.box(.15, 5, 4.2, 8.02, 1, 2.6, "orange")
        k.box(1.0, 1.0, 9, -5, 7.3, 4.8, "brick")
    # headframe over the main shaft, sheave wheels on top
    with k.push(T(tx - 13, ty - 9, z, 0, 0, 6)):
        k.box(9, 9, 1.2, 0, 0, .1, "concrete")
        _lattice(k, 3.4, 1.7, 18, .5, .17, 5)
        for s in (-1, 1):
            k.tube([(s * 1.6, -1.5, 18.3), (s * 2.6, -13, .4)], .2, "rust", 4)
            k.ring(1.75, .11, s * .7, 0, 20.4, "steel", 18, 4, "x")
            for i in range(4):
                k.box(.06, 3.4, .09, s * .7, 0, 20.4, "steel", rx=45 * i)
        for i in range(1, 6):
            f = i / 6
            k.tube([(-1.6 - f, -1.5 - 11.5 * f, 18.3 - 17.9 * f), (1.6 + f, -1.5 - 11.5 * f, 18.3 - 17.9 * f)], .08, "rust", 3)
        k.box(4.4, 4.4, .25, 0, 0, 18.5, "steel")
        k.box(.2, .5, 2.2, -1.5, 0, 19.6, "rust")
        k.box(.2, .5, 2.2, 1.5, 0, 19.6, "rust")
        k.box(6, 7, 5, 0, 1, 3.0, "corrugated")
        k.box(5, 5, 4.4, 0, -14.5, 2.0, "corr_red")
        for s in (-.4, .4):
            k.tube([(s, 0, 22.1), (s, -13, 4.2)], .03, "steel", 3)
    # tanks, stacks, mast, water tower
    for i in range(3):
        k.lathe([(2.6, -.6), (2.6, 4.6), (2.3, 5.0), (.3, 5.6)], tx + 21.5, ty - 6 + i * 6.2 - 22, z, "rust" if i == 1 else "enamel", 16)
        k.tube([(tx + 21.5, ty - 25 + i * 6.2, z + .6), (tx + 17, ty - 25 + i * 6.2, z + .6)], .14, "steel", 5)
    with k.push(T(tx - 19, ty + 28, z + 1.0)):
        _lattice(k, .55, .28, 27, 0, .06, 9, "red")
        k.cyl(.05, 5, 0, 0, 29, "steel", 4)
        k.lathe([(0, -.25), (.9, .1), (1.15, .35)], .7, -.5, 23, "enamel", 12, ry=80, rz=-30)
        for i in range(3):
            a = TAU * i / 3 + .5
            gx, gy = 15 * math.cos(a), 15 * math.sin(a)
            k.tube([(0, 0, 24), (gx, gy, ground(tx - 19 + gx, ty + 28 + gy) - z - 1)], .025, "steel", 3)
    with k.push(T(tx + 1, ty + 33, z)):
        _lattice(k, 1.9, 1.5, 8, 0, .13, 2)
        k.lathe([(2.2, 8), (2.4, 8.3), (2.4, 11.2), (.2, 12.6)], paint="corrugated", sides=16)
    # yard: containers, lamps, pipe run
    for x, y, a, p in ((tx + 1, ty - 27, 12, "corr_red"), (tx - 5, ty - 28, 4, "corrugated"), (tx - 1, ty - 27.6, 40, "corrugated")):
        k.box(2.4, 6, 2.5, x, y, z + (1.3 if a != 40 else 3.8), p, .04, rz=a)
    for x, y in ((tx + 4, ty + 1), (tx + 19, ty + 3), (tx - 3, ty - 21), (tx + 20, ty - 1.5)):
        k.tube([(x, y, z - .3), (x, y, z + 5.6), (x + .9, y, z + 6.0)], .07, "steel", 5)
        k.box(.5, .26, .16, x + 1.0, y, z + 5.95, "lamp")
    k.tube([(tx - 9, ty - 4, z + 2.5), (tx + 2, ty - 4, z + 2.5), (tx + 2, ty - 8, z + 2.5)], .35, "rust", 7)


def jetty(k):
    """The stub that is left, and the road's edge posts."""
    x0, y0 = JETTY[0] - 8, JETTY[1]
    k.box(12, 7, 5.5, x0 - 1, y0, .6, "concrete", .1)
    L = 26
    rng = np.random.default_rng(4)
    for i in range(9):
        x = x0 + 5 + i * L / 8
        for s in (-1, 1):
            top = 2.9 if i < 7 else rng.uniform(.4, 2.4)
            k.tube([(x, y0 + s * 2.1, -9), (x + rng.uniform(-.2, .2), y0 + s * 2.0, top)], .24, "wood", 6)
        if i < 7:
            k.box(.35, 5.0, .35, x, y0, 2.75, "wood")
            k.tube([(x, y0 - 2, -1.4), (x, y0 + 2, 2.4)], .09, "wood", 4)
    for i in range(66):
        x = x0 + 5 + i * .36
        if i > 50 and rng.random() < .15 + (i - 50) * .06 or rng.random() < .05:
            continue
        k.box(.31, 4.6 + rng.uniform(-.3, .3), .09, x, y0 + rng.uniform(-.1, .1), 3.05, "planks", rz=rng.uniform(-2, 2) * (1 + (i > 48) * 3),
              rx=rng.uniform(-1, 1) * (1 + (i > 48) * 5))
    for i in range(5):
        k.cyl(.17, .5, x0 + 6 + i * 4.4, y0 + 2.0, 3.3, "rust", 8)
    # hand derrick, a light post, the landing sign
    k.tube([(x0 + 3, y0 - 2.4, 3), (x0 + 3, y0 - 2.4, 8.6)], .16, "orange", 7)
    k.tube([(x0 + 3, y0 - 2.4, 4.2), (x0 + 8.6, y0 - 1.4, 8.4)], .11, "orange", 6)
    k.tube([(x0 + 3, y0 - 2.4, 8.5), (x0 + 8.6, y0 - 1.4, 8.4), (x0 + 8.6, y0 - 1.4, 5.2)], .03, "steel", 3)
    k.tube([(x0 + 1, y0 + 2.8, 3), (x0 + 1, y0 + 2.8, 7.4), (x0 + 1.8, y0 + 2.8, 7.8)], .07, "steel", 5)
    k.box(.5, .26, .16, x0 + 1.9, y0 + 2.8, 7.74, "lamp")
    k.box(.12, 3.6, 1.3, x0 - 3, y0 + 5.6, 5.6, "enamel", rz=8)
    for s in (-1.4, 1.4):
        k.cyl(.07, 3.2, x0 - 3.05 - s * .14, y0 + 5.6 + s, 4.0, "steel", 5)
    for i in range(12):
        x = x0 - 7 - i * 1.9
        s = np.clip((JETTY[0] - 6 - x) / 26, 0, 1)
        y = y0 + 7 * math.sin(s * 3.1) + 3.6
        k.cyl(.07, 1.3, x, y, ground(x, y) + .4, "planks", 5)


LIGHTS = {"lamp_lighthouse": (*LIGHTHOUSE, 25 + 18.5), "lamp_mast": (TERRACE[0] - 19, TERRACE[1] + 28, TERRACE[2] + 32.6),
          "lamp_jetty": (JETTY[0] - 6.1, JETTY[1] + 2.8, 7.6), "lamp_yard_1": (TERRACE[0] + 5, TERRACE[1] + 1, TERRACE[2] + 5.8),
          "lamp_yard_2": (TERRACE[0] + 20, TERRACE[1] + 3, TERRACE[2] + 5.8), "jetty_end": (JETTY[0] + 18, JETTY[1], 3.1)}


def skerry_sdf(p):
    """Crags that break the surface ahead and astern, rooted well below it."""
    w = p + 1.6 * np.stack([fbm(p * .16, 3, seed=s) for s in (51, 52, 53)], 1)
    d = np.full(len(p), 30.0, np.float32)
    for x, y, top, r in SKERRIES:
        q = w - np.array([x, y, 0], np.float32)
        rad = np.hypot(q[:, 0] * 1.1, q[:, 1] * .85)
        d = np.minimum(d, np.maximum((rad - r * (.55 + .055 * (top - q[:, 2]))) * .8, (q[:, 2] - top + rad * .55) * .8))
    return d - 1.5 * (ridged(w * .13, 4, seed=55) - .5)


def ground_paint(g, texel=1.0):
    """Extra for nature.rock: turf on the shoulders, gravel on made ground."""
    x, y, z = g.xyz()
    up, n = g.up(), g.noise(.05 * texel, 6, .62)
    f = g.noise(1.1 * texel, 5, .7)
    m = g.attr("made")
    turf = (up * 1.25 + n * .9 + f * .25).step(1.50, 1.60) * z.step(6, 11) * (1 - m)
    c = g.mix((.026, .042, .012), (.105, .115, .036), (f * .8 + n * .7 - .3).clamp())
    c = g.mix(c, (.13, .062, .038), g.noise(.12 * texel, 5, .7).step(.54, .66) * .75)
    # bird cliffs, and rain-black faces
    drop = g.noise(.5, 5, .7, v=g.scale(g.pos(), (1, 1, .16)))
    face = up.step(.75, .45) * z.step(3, 7)
    g.color = g.mix(g.color, (.42, .41, .36), face * drop.step(.60, .74) * n.step(.42, .6) * .7)
    g.color = g.mix(g.color, (.010, .011, .012), face * drop.step(.46, .34) * .75)
    g.color = g.mix(g.color, c, turf * .95)
    grav = g.mix((.085, .078, .068), (.16, .15, .13), f)
    g.color = g.mix(g.color, grav, m * (n * .5 + .6).clamp())
    g.rough = g.math("MAXIMUM", g.rough, turf.max(m) * .93)
    g.bump(turf * (.5 + f), .35 / texel, .8)


def made(p):
    tx, ty, _ = TERRACE
    t = smooth(1.12, .95, (np.abs((p[:, 0] - tx) / 25) ** 3 + np.abs((p[:, 1] - ty) / 37) ** 3) ** (1 / 3))
    lx, ly = LIGHTHOUSE
    t = np.maximum(t, smooth(11, 8, np.hypot(p[:, 0] - lx, p[:, 1] - ly)))
    s = np.clip((JETTY[0] - 6 - p[:, 0]) / 26, 0, 1)
    return np.maximum(t, smooth(4, 2.4, np.abs(p[:, 1] - JETTY[1] - 7 * np.sin(s * 3.1))) * smooth(92, 86, p[:, 0]) * smooth(58, 62, p[:, 0]))


def banded(fn_h, fn, band=13.0):
    """Evaluate fn only near the height field fn_h; elsewhere return a signed clamp."""
    def f(p):
        z0 = fn_h(p[:, 0], p[:, 1])
        d = np.clip((p[:, 2] - z0) * .5, -9, 9).astype(np.float32)
        m = np.abs(p[:, 2] - z0) < band
        if m.any():
            d[m] = fn(p[m])
        return d
    return f


def cached_height(vox):
    """Height looked up from a 2D table, for the wide cull."""
    X = np.arange(-240, 241, 1.0)
    Y = np.arange(-330, 331, 1.0)
    gx, gy = np.meshgrid(X, Y, indexing="ij")
    H = height(gx.ravel(), gy.ravel()).reshape(gx.shape).astype(np.float32)

    def f(x, y):
        i = np.clip((x + 240).astype(int), 0, len(X) - 1)
        j = np.clip((y + 330).astype(int), 0, len(Y) - 1)
        return H[i, j]
    return f
