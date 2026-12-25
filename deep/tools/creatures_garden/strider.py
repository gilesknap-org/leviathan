"""The Garden's strider: a walker as tall as a church, with room on its back. Kin to the wardens, warm where they are cold.
Modelled at a quarter of its size, like everything here in Blender's axes (forward +y); points below are full metres from the middle
of its back. garden_strider.gd moves the bones.
run.sh blender ../tools/creatures_garden/strider.py [size=2048] [geo|tex]"""
import os
import sys
import numpy as np
import bpy
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '../creatures_b'))
import build
from sdf import *
from build import Model, horn, sheet
from skin import col

build.OUT = os.path.join(build.ROOT, 'deep/game/levels/garden/creatures')
args = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
opt = dict(a.split('=', 1) for a in args if '=' in a)
bpy.ops.wm.read_factory_settings(use_empty=True)
Q = .25
MATS = ['plate', 'flesh', 'light', 'moss', 'lining', 'eye']
UP, FW = (0, 0, 1), (0, 1, 0)
p_ = lambda *a: V(*a) * Q

# --- bones. Legs rest as they mostly stand, so that the knee bends little from here ---------------------------------
NECK = [(0, 2.6, -.8), (0, 3.7, .0), (0, 4.15, 1.4), (0, 4.2, 2.9), (0, 4.6, 4.3), (0, 5.6, 5.1), (0, 7.6, 4.75)]
B = [('root', None, p_(0, 0, -1), p_(0, 1.5, -1), UP)]
for i in range(5):
    B.append((f'neck{i + 1}', 'root' if i == 0 else f'neck{i}', p_(NECK[i]), p_(NECK[i + 1]), UP if i == 0 else FW))
B.append(('head', 'neck5', p_(NECK[5]), p_(NECK[6]), UP))
LEG = {}
for tag, sy in (('f', 1), ('b', -1)):
    hip = V(2.3, 2.3 if sy > 0 else -2.4, -1.0)
    ank = hip + V(1.9, 1.0 * sy, 0); ank[2] = -19.2
    l = np.linalg.norm(ank - hip); a, b = max(9.6, l * .52), max(11.8, l * .54)
    d = (ank - hip) / l; x = (l * l + a * a - b * b) / (2 * l); bend = np.sqrt(a * a - x * x)
    out = V(1, .55 * sy, 0); side = unit(out - d * float(out @ d)); knee = hip + d * x + side * bend
    LEG[tag] = hip, knee.astype(F), ank, side
    for sx, s in ((1, '_r'), (-1, '_l')):
        m = V(sx, 1, 1)
        B += [('thigh' + tag + s, 'root', hip * m * Q, knee * m * Q, FW), ('shin' + tag + s, 'thigh' + tag + s, knee * m * Q, ank * m * Q, FW),
              ('foot' + tag + s, 'shin' + tag + s, ank * m * Q, (ank * m - V(0, 0, .8)) * Q, FW)]
DROP = [((.75, 1.3, -2.1), 3.0), ((1.25, -.2, -2.0), 3.9), ((.7, -1.6, -2.0), 2.7)]
for i, (at, ln) in enumerate(DROP):
    for sx, s in ((1, '_r'), (-1, '_l')):
        q = V(at) * V(sx, 1, 1)
        for k in range(3):
            B.append((f'drop{i}{"abc"[k]}{s}', 'root' if k == 0 else f'drop{i}{"abc"[k - 1]}{s}', (q - V(0, 0, ln * k / 3)) * Q, (q - V(0, 0, ln * (k + 1) / 3)) * Q, FW))
M = Model('strider', MATS, B)
M.tau = .07


# --- the body: a shallow boat with a level, mossy back, open fore and aft ---------------------------------------------
def rim(x, y):
    r = np.hypot(x / 3.2, y / 3.65); a = np.abs(x) / np.maximum(np.hypot(x, y), 1e-6)
    return .62 * sstep(.76, .97, r) * sstep(.58, .86, a)


def hull(q):
    P = q / F(Q); x, y, z = P.T
    th = np.arctan2(x, y)
    keel = .10 * np.cos(th * 12) * sstep(-.2, -1.0, z) * sstep(.10, .5, np.hypot(x / 3.2, y / 3.7))
    d = d_ell(P - V(0, -.05, -.45), V(3.42, 3.85, 1.95)) - keel
    top = (z - rim(x, y) - .02 * np.sin(x * 2.1 + 1) * np.cos(y * 1.7)) * .85
    return (smax(d, top, .22) * F(Q)).astype(F)


S = Scene(MATS)
S.add(Fn(hull, (0, 0, 0), p_(3.7, 4.1, 2.7), mat='flesh', bone='root', k=.02, detail=.35))
deck = lambda q: np.maximum((np.hypot(q[:, 0] / 2.95, q[:, 1] / 3.45) - F(Q)) * 2.5, np.abs(q[:, 2]) - .14).astype(F)
S.add(Fn(deck, (0, 0, .04), p_(3.2, 3.7, .7), mat='moss', op='paint', k=.05))
S.add(Tube([p_(p) for p in [(0, 1.3, -1.35)] + NECK[:6] + [(0, 6.0, 5.12)]], [.30, .245, .135, .108, .092, .083, .085, .09], n=34, mat='flesh', bone=['root', 'neck1', 'neck2', 'neck3', 'neck4', 'neck5'],
           k=.12, disp=lambda t, th, P: .006 * np.cos(t * 190) * sstep(.12, .3, t) * sstep(2.8, 1.6, np.abs(th)), amp=.01))
for x in (.16, -.16):                                              # two sinews run up the throat
    S.add(Tube([p_(x * 3, 2.4, -1.5), p_(x * 1.6, 4.05, -.1), p_(x * 1.2, 4.5, 1.6), p_(x, 4.5, 3.1), p_(x, 4.95, 4.3)], [.07, .045, .03, .024, .012], n=18, mat='flesh', bone=['root', 'neck1', 'neck2', 'neck3', 'neck4'], k=.05))
# head: long, soft and level, broad in the brow
S.add(Tube([p_(0, 5.5, 5.12), p_(0, 6.15, 5.2), p_(0, 6.9, 5.0), p_(0, 7.6, 4.68), p_(0, 7.95, 4.5)], [.080, .125, .108, .078, .050], n=14, flat=([1, 1.08, .98, 1.02, 1.1], [1, .92, .9, .8, .75]), mat='flesh', bone='head', k=.06))
S.add(Ell(p_(0, 6.35, 5.52), p_(.36, .62, .22), rot(-8), mat='plate', bone='head', k=.05))
S.add(Ell(p_(0, 7.35, 4.42), p_(.24, .62, .16), rot(-22), mat='flesh', bone='head', k=.04))       # chin
S.add(Tube([p_(.36, 7.0, 4.62), p_(.27, 7.55, 4.42), p_(.05, 8.0, 4.32)], [.004, .006, .004], n=8, op='cut', mat='lining', k=.012), mirror=True)
S.add(Ell(p_(.44, 6.55, 5.10), p_(.24, .34, .29), None, mat='flesh', bone='head', k=.03), mirror=True)          # the lids
S.add(Ell(p_(.555, 6.61, 5.07), p_(.17, .235, .19), None, mat='eye', bone='head', k=.004, detail=.8), mirror=True)
S.add(Ell(p_(.17, 7.86, 4.60), p_(.04, .07, .03), rot(0, 0, 30), op='cut', mat='lining', k=.01), mirror=True)
for i in range(6):                                                 # lamps up either side of the neck
    a = crom(NECK[:6], 40)[8 + i * 5]
    S.add(Ell(p_(a + V(.37 - .025 * i, .08, .0)), p_(.10, .13, .17 - .012 * i), mat='light', bone=['neck1', 'neck2', 'neck3', 'neck4', 'neck5'], k=.02), mirror=True)
S.add(Ell(p_(0, -.1, -2.42), p_(1.0, 1.35, .28), mat='light', bone='root', k=.05))
for i in range(7):                                                 # and a row of them along the flank
    y = 2.6 - i * .87; S.add(Ell(p_(3.32 * np.sqrt(1 - (y / 3.9) ** 2), y, -.72), p_(.13, .20, .13), mat='light', bone='root', k=.02), mirror=True)
for tag in 'fb':
    h = LEG[tag][0]; S.add(Ell(p_(h + V(-.05, 0, .05)), p_(.95, .95, .85), mat='flesh', bone='root', k=.14), mirror=True)
S.tset = 0

# --- legs, thin for their height ----------------------------------------------------------------------------------
S2 = Scene(MATS)
for tag in 'fb':
    hip, knee, ank, side = LEG[tag]; t_, s_, f_ = 'thigh' + tag + '_r', 'shin' + tag + '_r', 'foot' + tag + '_r'
    mid = lambda a, b, t, o: (a + (b - a) * F(t) + side * F(o)) * F(Q)
    S2.add(Tube([hip * Q, mid(hip, knee, .10, .05), mid(hip, knee, .35, .12), mid(hip, knee, .72, .05), mid(hip, knee, .94, .02), knee * Q], [.165, .145, .096, .070, .078, .092], n=26, mat='flesh', bone=[t_, s_], k=.06), mirror=True)
    S2.add(muscle(mid(hip, knee, .02, .35), mid(hip, knee, .62, .22), .060, side * .02, ends=.3, bone=t_, k=.06, n=12), mirror=True)
    S2.add(muscle(mid(hip, knee, .02, -.30), mid(hip, knee, .55, -.18), .066, side * -.02, ends=.3, bone=t_, k=.06, n=12), mirror=True)
    S2.add(Ell(knee * Q + side * .02, p_(.40, .40, .48), look(knee - hip), mat='plate', bone=[t_, s_], k=.05), mirror=True)
    S2.add(Tube([knee * Q, mid(knee, ank, .05, .03), mid(knee, ank, .25, .24), mid(knee, ank, .60, .20), mid(knee, ank, .93, .02), ank * Q], [.092, .080, .066, .047, .040, .060], n=30, mat='flesh', bone=[t_, s_, f_], k=.05,
                disp=lambda t, th, P: .004 * np.cos(t * 150) * sstep(.1, .3, t), amp=.006), mirror=True)
    S2.add(muscle(mid(knee, ank, .03, -.22), mid(knee, ank, .42, .02), .050, side * -.02, ends=.25, bone=s_, k=.05, n=12, peak=.3), mirror=True)
    for i in range(4):
        S2.add(Ell(mid(knee, ank, .10 + .09 * i, .50 - .02 * i), p_(.075, .075, .20 - .02 * i), look(side, ank - knee), mat='light', bone=s_, k=.02), mirror=True)
    for i in range(5):                                             # soft toes
        a = i / 5 * 2 * np.pi + .4; o = V(np.cos(a), np.sin(a), 0)
        S2.add(Tube([ank * Q, p_(ank + o * .45 - V(0, 0, .22)), p_(ank + o * .95 - V(0, 0, .60)), p_(ank + o * 1.35 - V(0, 0, .70))], [.055, .050, .038, .030], n=10, mat='flesh', bone=[f_], k=.04), mirror=True)
        S2.add(Ell(p_(ank + o * 1.34 - V(0, 0, .66)), p_(.19, .19, .13), mat='plate', bone=f_, k=.03), mirror=True)
M.add_scene(S, int(opt.get('body', 17000)), .0125, uvw=1.5)
M.add_scene(S2, int(opt.get('legs', 15000)), .0125, uvw=.8, tset=0)


# --- petals: shingles down the flanks, over hips and knees, a ruff behind the head ---------------------------------------
def petal(base, d, n, L, W, bone, curl=-.5, cup=.45, th=.02, nu=8, nv=5, tip=2.4, foot=.45, seed=0, blunt=.985, **kw):
    """After the warden's: grows along d, faces n, bends towards n by `curl` radians, convex across."""
    L, W, base = L * Q, W * Q, V(base) * Q
    d = unit(d); n = unit(V(n) - d * float(V(n) @ d)); x = np.cross(d, n)
    rg = np.random.default_rng(seed); f1, f2 = rg.uniform(0, 6, 2)
    G, T = np.zeros((nu, nv, 3), F), np.zeros((nu, nv), F)
    for i, u in enumerate(np.linspace(0, 1, nu)):
        a = curl * u
        al, out = (L * np.sin(a) / curl, L * (1 - np.cos(a)) / curl) if abs(curl) > 1e-3 else (L * u, 0)
        w = W * (foot + (1 - foot) * sstep(0, .5, u)) * max(1 - blunt * u ** tip, 0) ** .5; nn = n * np.cos(a) - d * np.sin(a)
        for k, v in enumerate(np.linspace(-1, 1, nv)):
            wob = 1 + (.045 * np.sin(u * 9 + f1 + (v > 0)) + rg.uniform(-.055, .045)) * abs(v)
            G[i, k] = base + d * al + n * out + x * w * v * wob - nn * cup * w * v * v + nn * .01 * np.sin(u * 7 + f2)
            T[i, k] = 0 if i in (0, nu - 1) or k in (0, nv - 1) else th * (1 - .7 * v * v) * (1 - .6 * u)
    return sheet(G[:, ::-1], T, 'plate', bone, mat2='lining', **kw)


both = lambda *a, **k: M.add_part(*petal(*a, **k), mirror=True)
for tier, (z, L, W, n, r) in enumerate(((-.95, 1.5, .70, 9, 1.0), (-.10, 1.45, .66, 10, 1.03), (.22, 1.15, .62, 10, .90))):
    for i in range(n):
        a = np.radians(24 + 132 * (i + .3 * (tier % 2 == 0)) / (n - .7)); o = V(np.sin(a), np.cos(a), 0)
        if tier == 2 and abs(np.sin(a)) < .66:                      # the way on and off stays clear
            continue
        at = V(o[0] * 3.25 * r, o[1] * 3.65 * r, z)
        both(at, o * (.62, .50, .9)[tier] + V(0, 0, (-1, -1, .8)[tier]), o + V(0, 0, (.45, .45, -.6)[tier]), L, W, 'root', curl=(.5, .45, -.45)[tier], cup=.35, tip=3.2, foot=.62, seed=tier * 20 + i)
for tag in 'fb':
    hip, knee, ank, side = LEG[tag]; down = unit(knee - hip); up = -unit(ank - knee); across = np.cross(down, side)
    for i, (r, L, W) in enumerate(((0, 2.4, .62), (-.75, 2.0, .52), (.75, 2.0, .52))):       # over the hip, on the thigh
        n = unit(side + across * r); both(hip + n * .80 + down * .25, down + n * .12, n, L, W, 'thigh' + tag + '_r', curl=-.22, cup=.55, seed=80 + i, tip=3)
    for i, r in enumerate((0, -1.0, 1.0)):                          # the knee: a cap that stands off it like a bud
        n = unit(side + across * r); both(knee + n * .30 + down * -.55, down * .8 + n * .35, n, 1.35, .36, 'thigh' + tag + '_r', curl=-.35, cup=.6, seed=90 + i)
        both(knee + n * .24 + up * -.25, -up + n * .12, n, 1.9 - .3 * abs(r), .28, 'shin' + tag + '_r', curl=-.15, cup=.6, seed=95 + i)
for i, (x, L) in enumerate(((0, 1.25), (.75, 1.1), (1.5, .85))):
    n = V(np.sin(x), -.25, np.cos(x)); (both if i else lambda *a, **k: M.add_part(*petal(*a, **k)))(V(np.sin(x) * .30, 5.95, 5.25 + np.cos(x) * .30), V(np.sin(x) * .55, -1, .42 * np.cos(x)), n, L, .30, 'head', curl=-.55, cup=.4, seed=60 + i)
for i in range(5):                                                 # a mane down the back of the neck
    a, b = crom(NECK[:6], 40)[13 + i * 5], crom(NECK[:6], 40)[14 + i * 5]; t = unit(b - a); n = unit(np.cross(V(1, 0, 0), t)); n = n if n[1] < 0 else -n
    M.add_part(*petal(a + n * .28, n * .7 - t * .8, n + t * .5, .95 - .06 * i, .24, f'neck{min(5, 2 + i // 2 + (i > 0))}', curl=-.5, seed=70 + i))

# --- threads that carry light ---------------------------------------------------------------------------------------
lit = lambda t0: (lambda v, st: {'flesh': 1 - sstep(t0, t0 + .12, st[:, 0]), 'light': sstep(t0, t0 + .12, st[:, 0])})
for i, (at, ln) in enumerate(DROP):
    q = V(at); w = V(.0, .10, 0)
    M.add_part(horn([p_(q + V(0, 0, .3)), p_(q - V(0, 0, ln * .33)), p_(q + w - V(0, 0, ln * .68)), p_(q + w * 1.5 - V(0, 0, ln * .92)), p_(q + w * 1.5 - V(0, 0, ln))], [.032, .017, .011, .030, .004], lit(.74), [f'drop{i}{c}_r' for c in 'abc'], n=18, k=7), mirror=True)
M.add_part(horn([p_(0, 6.35, 5.65), p_(0, 6.65, 6.5), p_(0, 7.5, 7.0), p_(0, 8.25, 6.75), p_(0, 8.4, 6.4)], [.022, .012, .009, .050, .006], lit(.72), 'head', n=20, k=9))
for y, z, dx, L, s in ((7.45, 4.75, .9, 1.9, 0), (7.1, 4.6, 1.2, 1.5, 1)):
    M.add_part(horn([p_(.25, y, z), p_(.25 + dx * .5, y + .5, z - .1), p_(.25 + dx, y + .5, z - .5 * L), p_(.25 + dx * .9, y + .2, z - L)], [.016, .010, .007, .003], lit(.7), 'head', n=14, k=6), mirror=True)


# --- surface ---------------------------------------------------------------------------------------------------------
def leafveins(s, w):
    x = (s[:, 1] - .5) * 2 + w * .16; r = s[:, 0]; out = np.zeros(len(s), F)
    for n, r0, r1, g in ((2.5, -.1, .55, 1.0), (5.0, .30, .85, .75), (10.0, .62, 1.05, .5)):
        k = np.abs((x * n + .5) % 1 - .5) / n
        out = np.maximum(out, np.exp(-(k / (.020 + .010 * (1 - r))) ** 2) * g * sstep(r0, r0 + .2, r) * sstep(r1 + .15, r1 - .1, r))
    return out


def height(P, m, st):
    pl, fl, li, mo, ln, ey = m.T; w = fbm(P, 6, 2, .5, 3); leaf = (st[:, 0] > 0) | (st[:, 1] > 0); lv = leafveins(st, w)
    h = pl * ((lv * .0022 + np.cos((st[:, 1] - .5) * 120 + w * 5) * .0005) * leaf + fbm(P, 14, 3, .5, 8) * .0030)
    h += ln * lv * .0030 + fl * (fbm(P, 20, 3, .5, 11) * .0030 + sstep(.80, .97, ridged(P, 7, 2, .5, 12)) * .0035)
    d = worley(P, 26, 5); d = d[0] if isinstance(d, tuple) else d
    return h + mo * (sstep(.0, .6, 1 - d) * .0050 + fbm(P, 60, 2, .5, 9) * .0012)


def paint(c):
    P, st, m, ao, cav = c['P'], c['st'], c['m'], c['ao'], c['cav']; n = len(P)
    one = lambda *q: np.tile(V(*q) if len(q) == 3 else q[0], (n, 1)).astype(F)
    n1, n2, n3 = (par(lambda p, f=f, o=o, s=s: fbm(p, f, o, .55, s), P) for f, o, s in ((3, 4, 101), (13, 4, 103), (55, 3, 107)))
    part = c['part'] & ((st[:, 0] > 0) | (st[:, 1] > 0)); lv = leafveins(st, par(lambda p: fbm(p, 6, 2, .5, 3), P)) * part
    edge = np.where(part, np.maximum(np.abs(st[:, 1] * 2 - 1), st[:, 0] ** 1.5), 0); u = np.where(part, st[:, 0], .6)
    hue = (np.sin(c['lab'] * 12.9898) * 43758.5453 % 1) * part
    amber, rose = V(1.0, .50, .15), V(.9, .16, .20); al, em, ro = np.zeros((n, 3), F), np.zeros((n, 3), F), np.zeros(n, F)
    # petals: plum at the root, shell pink, cream towards an apricot rim
    a = mix(one(col(116, 66, 98)), col(214, 150, 148), sstep(.02, .45, u + .2 * n1)); a = mix(a, col(244, 220, 196), sstep(.35, .85, u + .25 * n2))
    a = mix(a, col(226, 176, 190), hue * .45); a = mix(a, col(255, 214, 160), sstep(.80, 1, edge) * .7); a = mix(a, col(158, 92, 112), lv * .5); w = m['plate']
    al += a * w[:, None]; ro += (.36 + .12 * n2) * w; em += amber * (w * (sstep(.86, 1, edge) * .10 + lv * sstep(.9, .1, u) * .10))[:, None]
    # their inner face, lit through
    a = mix(one(col(196, 110, 110)), col(250, 206, 170), sstep(.1, .9, st[:, 0] + .2 * n1)); w = m['lining']
    al += a * w[:, None]; ro += .42 * w; em += amber * (w * (.05 + .16 * lv))[:, None]
    # skin: dove grey and lilac, freckled, light in the channels
    ch = par(lambda p: ridged(p + fbm(p, 5, 2, .5, 31)[:, None] * .05, 4.5, 3, .5, 32), P)
    a = mix(one(col(196, 172, 186)), col(142, 120, 158), sstep(-.35, .45, n1)); a = mix(a, col(226, 204, 196), sstep(.15, .6, n2) * .6)
    a = mix(a, col(110, 78, 116), sstep(.30, .55, par(lambda p: fbm(p, 32, 2, .5, 55), P)) * .6); low = sstep(-.6, -4.6, P[:, 2] + .25 * n1); a = mix(a, col(96, 62, 122), low * .75); a = mix(a, col(104, 66, 118), sstep(.0, -.55, c['N'][:, 2]) * sstep(-.1, -.4, P[:, 2]) * .45)
    a = mix(a, col(74, 48, 92), np.clip(1.05 - cav, 0, 1) * .8); w = m['flesh']
    al += a * w[:, None]; ro += (.46 + .12 * n2 + .05 * n3) * w; em += mix(one(rose), amber, sstep(.8, .97, ch)) * (w * (sstep(.80, .97, ch) * .16 + .02))[:, None]
    # its back: moss with small lights in it
    d = par(lambda p: (lambda q: q[0] if isinstance(q, tuple) else q)(worley(p, 26, 5)), P); a = mix(one(col(92, 128, 100)), col(188, 184, 124), sstep(-.3, .5, n1 + .4 * n2)); a = mix(a, col(214, 160, 156), sstep(.25, .6, n2) * .5)
    a = a * (.55 + .6 * sstep(.75, .1, d))[:, None]; w = m['moss']; al += a * w[:, None]; ro += .82 * w; em += V(1, .78, .35) * (w * sstep(.16, .06, d) * sstep(.1, .5, n1 + n2) * .5)[:, None]
    w = m['light']; al += col(255, 222, 170) * w[:, None]; ro += .25 * w; em += amber * (w * (.62 + .3 * n2) * (.45 + .55 * cav))[:, None]
    w = m['eye']; al += col(24, 14, 26) * w[:, None]; ro += .06 * w
    return dict(albedo=al * (.42 + .58 * np.clip(ao * 1.25, 0, 1))[:, None], rough=np.clip(ro, .05, .95), metal=np.zeros(n, F), emit=np.clip(em, 0, 1), height=height)


if __name__ == '__main__':
    M.make(args, paint, size=int(opt.get('size', 2048)), cage=.03, sdf_ao=.10)
    M.armature()
    M.build_objects(emission=float(opt.get('emission', 3)))
    M.export({})
    os.remove(os.path.join(build.OUT, 'strider.json'))          # nothing to say: garden_strider.gd moves it
