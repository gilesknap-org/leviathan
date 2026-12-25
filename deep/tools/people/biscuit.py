"""Biscuit: a warden not yet grown into its feet. Same ivory leaves, milky flesh and light as creatures_b/warden.py.
Modelled over three times life size, so the warden's surface patterns keep their scale, and shrunk on export.
run.sh blender biscuit.py [size=1024] [geo|tex] [noanim] [only=clip,clip]"""
import sys
import os
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import Model
from sdf import *
from build import Part, horn, sheet, loft, log
from skin import col

args = sys.argv[sys.argv.index('--') + 1:]
opt = dict(a.split('=', 1) for a in args if '=' in a)
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = ['plate', 'flesh', 'light', 'frill', 'gum', 'eye', 'pad']
UP, FW = (0, 0, 1), (0, 1, 0)
LIFE = .2755                                            # .41 m to the top of the skull: docs/HEIGHTS_REGISTER.md

J = dict(shoulder=(.185, .28, .80), elbow=(.265, .17, .52), wrist=(.255, .29, .25), hoof=(.255, .32, .0),
         hip=(.16, -.42, .80), knee=(.255, -.24, .52), hock=(.235, -.48, .27), pad=(.235, -.42, .0))
j = {k: V(v) for k, v in J.items()}
SP = [(0, -.54, .84), (0, -.26, .86), (0, .04, .86), (0, .34, .90), (0, .60, 1.12)]
TL = [(0, -.60, .86), (0, -.80, .90), (0, -.97, 1.00), (0, -1.07, 1.15)]
HC = V(0, .80, 1.19)                                    # middle of the skull
EYE, ER = V(.164, .992, 1.205), .106
EA = unit(V(.54, .84, .08))                             # where the eye looks
B = [('root', None, (0, 0, 0), (0, .3, 0), UP),
     ('pelvis', 'root', SP[0], SP[1], UP), ('spine', 'pelvis', SP[1], SP[2], UP), ('chest', 'spine', SP[2], SP[3], UP),
     ('neck', 'chest', SP[3], SP[4], UP), ('head', 'neck', SP[4], (0, 1.10, 1.14), UP),
     ('jaw', 'head', (0, .86, 1.015), (0, 1.12, .985), UP), ('mouth', 'head', (0, 1.135, 1.005), (0, 1.235, 1.005), UP),
     ('ruff', 'chest', (0, .34, 1.02), (0, .20, 1.34), FW)]
for i in range(3):
    B.append((f'tail{i + 1}', 'pelvis' if i == 0 else f'tail{i}', TL[i], TL[i + 1], UP))
FR = [((.150, .66, 1.36), (.42, -.50, .95), .60, .185), ((.205, .63, 1.24), (1, -.42, .30), .66, .195), ((.185, .62, 1.10), (.95, -.36, -.52), .50, .160)]
FIL = [(.085, 1.10, 1.045), (.20, 1.19, .97), (.29, 1.17, .85)]
for sx, s in ((1, '_r'), (-1, '_l')):
    m = lambda p: (float(p[0]) * sx, float(p[1]), float(p[2]))
    b = lambda n, par, h, t, up=UP: B.append((n + s, par, m(h), m(t), m(up)))
    b('upleg', 'chest', J['shoulder'], J['elbow'], FW)
    b('foreleg', 'upleg' + s, J['elbow'], J['wrist'], FW)
    b('hoof', 'foreleg' + s, J['wrist'], J['hoof'], FW)
    b('thigh', 'pelvis', J['hip'], J['knee'], FW)
    b('shin', 'thigh' + s, J['knee'], J['hock'], FW)
    b('foot', 'shin' + s, J['hock'], J['pad'], FW)
    b('lid', 'head', EYE, EYE + EA * .12)
    for i, (p, d, L, W) in enumerate(FR):
        d = unit(d)
        b(f'frill{i + 1}a', 'head', V(p), V(p) + d * L * .42)
        b(f'frill{i + 1}b', f'frill{i + 1}a' + s, V(p) + d * L * .42, V(p) + d * L * .95)
    b('fil1', 'head', FIL[0], FIL[1], FW)
    b('fil2', 'fil1' + s, FIL[1], FIL[2], FW)
M = Model('biscuit', MATS, B)
M.sizes = {1: int(opt.get('size2', 1024))}
M.tau = .05

# --- body: a full, round barrel on short thick legs ------------------------------------------
S = Scene(MATS)
TR = ['pelvis', 'spine', 'chest']
S.add(Tube([(0, -.64, .84), (0, -.42, .84), (0, -.12, .80), (0, .16, .81), (0, .40, .90)], [.150, .235, .262, .250, .190], n=12,
           flat=(1.0, 1.0), mat='flesh', bone=TR, k=.05))
S.add(Tube([(0, .30, .88), (0, .50, 1.00), (0, .70, 1.13)], [.200, .165, .165], n=8, mat='flesh', bone=['chest', 'neck', 'head'], k=.10))
S.add(Tube([(0, -.52, .84)] + TL, [.165, .125, .088, .060, .030], n=14, mat='flesh', bone=['pelvis', 'tail1', 'tail2', 'tail3'], k=.08))
S.add(Tube([(.10, .28, .84), j['shoulder'], j['elbow']], [.13, .150, .108], n=9, mat='flesh', bone=['chest', 'upleg_r', 'foreleg_r'], k=.09), mirror=True)
S.add(Tube([j['elbow'], j['elbow'] * .5 + j['wrist'] * .5, j['wrist']], [.106, .092, .092], n=8, mat='flesh', bone=['upleg_r', 'foreleg_r', 'hoof_r'], k=.05), mirror=True)
S.add(Tube([(.09, -.42, .84), j['hip'], j['knee']], [.13, .170, .115], n=9, mat='flesh', bone=['pelvis', 'thigh_r', 'shin_r'], k=.09), mirror=True)
S.add(Tube([j['knee'], j['knee'] * .5 + j['hock'] * .5 + V(0, .01, .01), j['hock']], [.112, .088, .080], n=8, mat='flesh', bone=['thigh_r', 'shin_r', 'foot_r'], k=.05), mirror=True)
for (a, z0), bn in (((j['wrist'], (.255, .335, .105)), ['foreleg_r', 'hoof_r']), ((j['hock'], (.235, -.415, .100)), ['shin_r', 'foot_r'])):
    S.add(Tube([a, V(z0)], [.090, .125], n=6, mat='flesh', bone=bn, k=.05), mirror=True)
    c = V(z0)
    S.add(Ell(c + V(0, .02, -.022), (.140, .172, .078), mat='pad', bone=bn[1], k=.04), mirror=True)
    for q in (-1, 0, 1):                              # round soft toes
        S.add(Ell(c + V(q * .084, .142 - .030 * abs(q), -.040), (.060, .078, .060), rot(0, 0, -q * 22), mat='pad', bone=bn[1], k=.020), mirror=True)
for p, r, bn in (((.262, .03, .86), .034, 'spine'), ((.262, -.11, .87), .029, 'spine'), ((.250, -.24, .88), .024, 'pelvis'),
                 ((.352, .155, .50), .024, 'foreleg_r'), ((.345, .22, .40), .020, 'foreleg_r'), ((.355, -.29, .49), .024, 'shin_r'), ((.325, -.38, .40), .020, 'shin_r')):
    S.add(Ell(p, (r * .8, r * 1.3, r), rot(-35 if p[2] < .6 else 0), mat='light', bone=bn, k=.022), mirror=True)
# soft first greaves: two or three shallow lames only
S.add(Tube([(.24, .25, .76), (.345, .16, .62), (.350, .15, .53)], [.105, .100, .070], n=10, flat=(1.0, .5), up=(1, 0, .2), mat='plate', bone='upleg_r', k=.014,
           disp=lames(3, .012, 0, 1, spread=1.5), amp=.018), mirror=True)
S.add(Tube([(.215, -.36, .78), (.345, -.24, .63), (.350, -.21, .54)], [.115, .105, .070], n=10, flat=(1.0, .5), up=(1, .1, .2), mat='plate', bone='thigh_r', k=.014,
           disp=lames(3, .012, 0, 1, spread=1.5), amp=.018), mirror=True)
S.add(Tube([(0, -.56, .985), (0, -.78, 1.005), (0, -.97, 1.075), (0, -1.075, 1.17)], [.105, .085, .058, .030], n=16, flat=(1.12, .5), mat='plate',
           bone=['pelvis', 'tail1', 'tail2', 'tail3'], k=.010, disp=lames(5, .016, 0, 1, spread=1.55), amp=.022))
S.warp = lambda P, M_: noise(P, 6, 1) * .0030
M.add_scene(S, int(opt.get('tris', 3500)), .011, tau=.045, smooth=8)

# --- head: the calm mask of the adult, still a round shell too big for its neck ------------------
HD = Scene(MATS)
HD.add(Ell(HC, (.262, .262, .238), mat='flesh', bone='head', k=.03))
HD.add(Tube([HC + V(0, .08, -.05), (0, 1.02, 1.085), (0, 1.135, 1.055)], [.200, .142, .092], n=8, flat=(1.10, .82), mat='flesh', bone='head', k=.08))
HD.add(Ell((.135, .93, 1.085), (.100, .110, .085), rot(0, 0, -20), mat='flesh', bone='head', k=.07), mirror=True)      # cheeks
# the mask: crown to nose, one smooth leaf with a keel
HD.add(Tube([(0, .60, 1.345), (0, .74, 1.405), (0, .90, 1.370), (0, 1.045, 1.245), (0, 1.145, 1.120), (0, 1.185, 1.055)],
            [.115, .165, .165, .118, .080, .040], n=14, flat=(1.18, .36), mat='plate', bone='head', k=.014))
HD.add(Tube([(0, .60, 1.385), (0, .76, 1.462), (0, .93, 1.420), (0, 1.07, 1.280), (0, 1.165, 1.140), (0, 1.200, 1.060)],
            [.012, .020, .020, .017, .013, .008], n=12, mat='plate', bone='head', k=.06))
# brow of the mask over the eye, and the soft rim round it
RE = look(EA)
HD.add(Ell(EYE - EA * .01, (ER * 1.02,) * 3, mat='gum', bone='head', op='cut', k=.012), mirror=True)
HD.add(Torus(EYE + EA * .026, ER * 1.02, .020, RE @ rot(90), mat='flesh', bone='head', k=.030), mirror=True)
# the rest of the row of lights, running down to the nose
for p, r in (((.118, 1.108, 1.150), .0230), ((.088, 1.160, 1.100), .0185), ((.056, 1.190, 1.060), .0140)):
    HD.add(Ell(V(p), (r, r, r * 1.1), mat='light', bone='head', k=.010), mirror=True)
HD.add(Ell((0, 1.02, .955), (.105, .165, .050), rot(8), mat='gum', bone='head', op='cut', k=.02))                       # roof of the mouth
HD.warp = lambda P, M_: noise(P, 9, 5) * .0022
M.add_scene(HD, 2000, .0075, smooth=1, uvw=1.5)

JW = Scene(MATS)
JW.add(Tube([(0, .84, 1.025), (0, .98, .985), (0, 1.110, .985)], [.105, .088, .052], n=8, flat=(1.25, .62), mat='flesh', bone='jaw', k=.03))
JW.add(Ell((0, 1.04, 1.030), (.085, .130, .028), rot(2), mat='gum', bone='jaw', op='cut', k=.015))
JW.add(Ell((0, 1.03, 1.004), (.050, .095, .016), rot(4), mat='gum', bone='jaw', k=.012))
M.add_scene(JW, 440, .006, smooth=0, uvw=1.2)


# --- leaves ---------------------------------------------------------------------------------------
def petal(base, d, n, L, W, bone, curl=-.5, cup=.45, th=.020, nu=8, nv=6, tip=2.8, foot=.6, seed=0, blunt=.985, wave=0, mat='plate', mat2='plate', **kw):
    """The warden's scute: grows along d, faces n, bends towards n by `curl` radians. `wave` ruffles the free edge."""
    d = unit(d)
    n = unit(V(n) - d * float(V(n) @ d))
    x = np.cross(d, n)
    rg = np.random.default_rng(seed)
    f1, f2 = rg.uniform(0, 6, 2)
    G = np.zeros((nu, nv, 3), F)
    T = np.zeros((nu, nv), F)
    for i, u in enumerate(1 - (1 - np.linspace(0, 1, nu)) ** 1.6):      # closer rings at the round end
        a = curl * u
        al = L * (np.sin(a) / curl if abs(curl) > 1e-3 else u)
        out = L * ((1 - np.cos(a)) / curl if abs(curl) > 1e-3 else 0)
        w = W * (foot + (1 - foot) * sstep(0, .5, u)) * max(1 - blunt * u ** tip, 0) ** .5
        nn = n * np.cos(a) - d * np.sin(a)
        for k, v in enumerate(np.linspace(-1, 1, nv)):
            wob = 1 + (.030 * np.sin(u * 9 + f1 + (v > 0)) + rg.uniform(-.03, .025)) * abs(v)
            rf = wave * np.sin(u * 13 + f1 + (2.2 if v > 0 else 0)) * abs(v) ** 2 * u
            G[i, k] = V(base) + d * al + n * out + x * w * v * wob - nn * cup * w * v * v + nn * (.008 * np.sin(u * 7 + f2) + rf)
            T[i, k] = 0 if i in (0, nu - 1) or k in (0, nv - 1) else th * (1 - .7 * v * v) * (1 - .6 * u)
    return sheet(G[:, ::-1], T, mat, bone, mat2=mat2, **kw)


def both(*a, **k):
    M.add_part(*petal(*a, **k), mirror=True)


def top(y):
    return float(np.interp(y, [-.64, -.42, -.12, .16, .40, .52], [.965, 1.055, 1.050, 1.052, 1.085, 1.150]))


# rows of round scales down the back, laid like tiles so that they close when it curls
BN = lambda y: 'chest' if y > .16 else 'spine' if y > -.14 else 'pelvis'
for i in range(6):
    y = .36 - i * .175
    r = float(np.interp(y, [-.64, -.42, -.12, .16, .40], [.19, .245, .262, .256, .225]))
    zc = float(np.interp(y, [-.64, -.42, -.12, .16, .40], [.84, .84, .80, .81, .88]))
    tilt = .24 if i < 4 else .24 - .13 * (i - 3)            # the last rows lie down over the rump
    M.add_part(*petal((0, y + .06, zc + r + .006), (0, -1, tilt), (0, .2, 1), .36, .175, BN(y), curl=-.24, cup=.28, nu=6, nv=6, seed=i))
    for a, W, L in ((42, .155, .34), (80, .145, .31)):
        yy = y + (-.02 if a < 60 else .02)
        if a > 60 and i > 4:
            continue
        o = V(np.sin(np.radians(a)), 0, np.cos(np.radians(a)))
        both(V(0, yy + .06, zc) + o * (r + .004), V(0, -1, -.06) + o * (tilt - (.04 if i == 3 else 0)), o, L, W, BN(yy), curl=-.24, cup=.28, nu=6, nv=5, seed=10 + i * 3 + int(a > 60))
# the shield that will be: a short ruff of upright leaves on the shoulders
rf = dict(nu=7, nv=5, foot=.62, tip=2.9, mat2='frill')
M.add_part(*petal((0, .36, 1.04), (0, -.42, 1), (0, 1, .3), .40, .170, 'ruff', curl=-.75, seed=40, **rf))
both((.10, .36, 1.02), (.55, -.44, .9), (.25, 1, .3), .38, .160, 'ruff', curl=-.78, seed=41, **rf)
both((.17, .35, .96), (1, -.46, .35), (.4, 1, .1), .35, .150, 'ruff', curl=-.80, seed=42, **rf)
both((.185, .35, .87), (.95, -.46, -.35), (.4, 1, 0), .30, .130, 'chest', curl=-.7, seed=43, **rf)
# crest behind the mask
M.add_part(*petal((0, .640, 1.375), (0, -.55, 1), (0, 1, .5), .30, .085, 'head', curl=-.8, nu=7, nv=5, seed=50))
both((.062, .635, 1.365), (.35, -.62, .9), (.2, 1, .5), .25, .075, 'head', curl=-.8, nu=7, nv=5, seed=51)
# feet: a loose cuff of leaves over each great paw
for (hx, hy), bn, s_ in (((.255, .315), 'hoof_r', 1.0), ((.235, -.435), 'foot_r', .97)):
    for i in range(6):
        a_ = 2 * np.pi * (i + .5) / 6
        o = V(np.sin(a_), np.cos(a_), 0)
        both(V(hx, hy, .285 * s_) + o * .088, o * .70 + V(0, 0, -1), o + V(0, 0, .6), .200 * s_, .078 * s_, bn, curl=-.55, cup=.50, th=.014, nu=5, nv=4, foot=.8,
             tip=3.4, blunt=.92, seed=60 + i)
# gill-frills: the thing you look at. Thin, ruffled, veined with light
for i, (p, d, L, W) in enumerate(FR):
    nn = [(.35, 1, .25), (.30, 1, .10), (.20, 1, .15)][i]
    both(p, d, nn, L, W, [f'frill{i + 1}a_r', f'frill{i + 1}b_r'], curl=-.62, cup=.26, th=.020, nu=10, nv=7, tip=3.0, foot=.42, seed=80 + i, wave=.030,
         mat='frill', mat2='frill', obj='frills', uvw=1.0)
for a_ in range(5):                                   # tail tuft
    t = 2 * np.pi * a_ / 5
    ax = unit(V(TL[3]) - V(TL[2]))
    s1 = V(1, 0, 0)
    s2 = np.cross(ax, s1)
    o = s1 * np.sin(t) + s2 * np.cos(t)
    M.add_part(*petal(V(TL[3]) - ax * .05 + o * .020, ax + o * .45, o - ax * .4, .26, .070, 'tail3', curl=-.7, cup=.45, th=.012, nu=7, nv=5, seed=90 + a_,
                      mat='frill', mat2='frill', obj='frills', uvw=.8))
# short feelers and a few whiskers on the chin
M.add_part(horn([V(p) for p in FIL], [.019, .013, .005], lambda v, st: {'flesh': 1 - sstep(.45, .9, st[:, 0]), 'light': sstep(.45, .9, st[:, 0])},
                ['fil1_r', 'fil2_r'], n=9, k=6), mirror=True)
for i in range(3):
    x = (i - 1) * .038
    M.add_part(horn([(x, 1.075, .960), (x * 1.4, 1.080, .905), (x * 1.6, 1.055, .865)], [.010, .007, .002],
                    lambda v, st: {'flesh': 1 - sstep(.4, 1, st[:, 0]), 'light': sstep(.4, 1, st[:, 0])}, 'jaw', n=4, k=5))


# --- eyes: the topmost pair of the adult's lights, grown huge and wet --------------------------------
def dome(c, ax, r, half, mat, bone, nu, nv, up=(0, 0, 1), th=0, **kw):
    """Cap of a sphere about the axis; st runs from the pole outwards."""
    R = look(ax, up)
    rings = []
    for i in range(nu):
        a = np.radians(half) * (i + 1) / nu
        t = np.arange(nv) / nv * 2 * np.pi
        q = np.stack([np.sin(a) * np.cos(t), np.full(nv, np.cos(a)), np.sin(a) * np.sin(t)], 1) * r
        rings.append(V(c) + q.astype(F) @ R.T)
    v = np.vstack([[V(c) + unit(ax) * r]] + rings)
    st = np.vstack([[(0, 0)]] + [np.stack([np.full(nv, (i + 1) / nu), np.arange(nv) / nv], 1) for i in range(nu)])
    f, uv = [], []
    plane = np.vstack([[(0, 0)]] + [np.stack([np.cos(np.arange(nv) / nv * 2 * np.pi), np.sin(np.arange(nv) / nv * 2 * np.pi)], 1) * r * np.radians(half) * (i + 1) / nu
                                    for i in range(nu)])
    for k in range(nv):
        k2 = (k + 1) % nv
        f.append((0, 1 + k2, 1 + k, -1))
        for i in range(nu - 1):
            a0, a1 = 1 + i * nv, 1 + (i + 1) * nv
            f.append((a0 + k, a0 + k2, a1 + k2, a1 + k))
    uv = [[plane[q] if q >= 0 else (0, 0) for q in t] for t in f]
    return Part(v, f, uv, st, mat, bone, **kw)


M.add_part(dome(EYE, EA, ER, 105, 'eye', 'head', 6, 18, obj='frills', uvw=1.7), mirror=True)
RL = look(EA)
nu, nv = 6, 9
G = np.zeros((nu, nv, 3), F)
for i, a in enumerate(np.radians(np.linspace(-26, 84, nu))):      # a leaf of a sphere hinged at the corners of the eye
    for k, b_ in enumerate(np.radians(np.linspace(-82, 82, nv))):
        q = V(np.sin(b_), np.cos(b_) * np.cos(a), np.cos(b_) * np.sin(a)) * (ER * 1.07)
        G[i, k] = EYE + q @ RL.T
LIDOPEN = 58.0                                       # lids are built shut and stored open
hinge = RL[:, 0]
K = np.array([[0, -hinge[2], hinge[1]], [hinge[2], 0, -hinge[0]], [-hinge[1], hinge[0], 0]])
RO = np.eye(3) + np.sin(np.radians(LIDOPEN)) * K + (1 - np.cos(np.radians(LIDOPEN))) * K @ K
G = ((G - EYE) @ RO.T.astype(F) + EYE).astype(F)
th = np.full((nu, nv), .010, F)
th[[0, -1]] = 0
th[:, [0, -1]] = 0
M.add_part(*sheet(G, th, 'flesh', 'lid_r', uvw=1.2), mirror=True)


# --- surface ------------------------------------------------------------------------------------------
def leafveins(s, w):
    x = (s[:, 1] - .5) * 2 + w * .16
    r = s[:, 0]
    out = np.zeros(len(s), F)
    for n, r0, r1, g in ((2.5, -.1, .55, 1.0), (5.0, .30, .85, .75), (10.0, .62, 1.05, .5)):
        k = np.abs((x * n + .5) % 1 - .5) / n
        out = np.maximum(out, np.exp(-(k / (.020 + .010 * (1 - r))) ** 2) * g * sstep(r0, r0 + .2, r) * sstep(r1 + .15, r1 - .1, r))
    return out


def terrace(s, w):
    """Only a few seasons of growth so far."""
    x = (s[:, 1] - .5) * 2
    q = s[:, 0] * (1 + .30 * x * x) + .10 * x * x + w * .035
    return (q * 4.2) % 1, q


def height(P, M_, st):
    out = np.zeros(len(P), F)
    pl, fl, li, fr, gu, ey, pa = (M_[:, i] for i in range(7))
    m = pl > .02
    if m.any():
        Q, s = P[m], st[m]
        w = fbm(Q, 6, 2, .5, 3)
        sheetish = (s[:, 0] > 0) | (s[:, 1] > 0)
        ph, q = terrace(s, w + .5 * fbm(Q, 24, 2, .5, 4))
        step = sstep(0, .86, ph) * (1 - sstep(.88, 1.0, ph))
        mid = np.exp(-((s[:, 1] - .5) / .06) ** 2)
        a = (step * .0034 * sstep(.04, .3, s[:, 0]) + np.cos(q * 4.2 * 2 * np.pi * 6) * .0003 + mid * .0045 * (1 - .6 * s[:, 0]) + leafveins(s, w) * .0012
             + fbm(Q, 12, 3, .55, 8) * .0026) * sheetish
        a += fbm(Q, 40, 3, .5, 5) * .0006
        out[m] += pl[m] * a
    m = fr > .02
    if m.any():
        Q, s = P[m], st[m]
        w = fbm(Q, 6, 2, .5, 3)
        out[m] += fr[m] * (leafveins(s, w) * .0045 + fbm(Q, 30, 3, .5, 9) * .0008 + np.cos((s[:, 1] - .5) * 95 + w * 5) * .0007 * sstep(.4, 1, s[:, 0]))
    m = fl + li + gu > .02
    if m.any():
        Q = P[m]
        out[m] += (fl + li + gu)[m] * (fbm(Q, 22, 3, .5, 11) * .0018 + sstep(.80, .97, ridged(Q, 8, 2, .5, 12)) * .0020 + ridged(Q * V(1, .4, .5), 60, 2, .5, 13) * .0006)
    m = pa > .02
    if m.any():
        f1, f2, _ = worley(P[m], 34, 6)
        out[m] += pa[m] * (sstep(.0, .22, f2 - f1) * .0022 + fbm(P[m], 30, 2, .5, 7) * .0010)
    return out


def paint(c):
    P, st, m = c['P'], c['st'], c['m']
    n = len(P)
    n1 = par(lambda p: fbm(p, 3.2, 4, .55, 101), P)
    n2 = par(lambda p: fbm(p, 13, 4, .6, 103), P)
    n3 = par(lambda p: fbm(p, 60, 3, .6, 107), P)
    part = c['part'] & ((st[:, 0] > 0) | (st[:, 1] > 0))
    ao, cav = c['ao'], c['cav']
    cy, deep = V(.10, .70, .95), V(.02, .28, .85)
    al, em, ro = np.zeros((n, 3), F), np.zeros((n, 3), F), np.zeros(n, F)
    edge = np.where(part, np.maximum(np.abs(st[:, 1] * 2 - 1), st[:, 0] ** 1.5), 0)
    w3 = par(lambda p: fbm(p, 6, 2, .5, 3), P)
    lv = leafveins(st, w3) * part

    # ivory, cleaner and creamier than the adult's, blue where it is still thin
    u = np.where(part, st[:, 0], .62)
    a = mix(np.tile(col(104, 138, 160), (n, 1)), col(212, 204, 186), sstep(-.1, .26, u + .25 * n1))
    a = mix(a, col(246, 241, 228), sstep(.28, .8, u + .3 * n2))
    a = mix(a, col(228, 206, 182), sstep(.05, .6, n1) * .40)
    ph, q = terrace(st, w3 + .5 * par(lambda p: fbm(p, 24, 2, .5, 4), P))
    line = np.maximum(sstep(.80, .92, ph) * (1 - sstep(.96, 1.0, ph)), sstep(.10, 0, ph) * .8)
    a = mix(a, col(140, 128, 120), line * .34 * part * sstep(.06, .3, u))
    a = mix(a, col(150, 172, 188), lv * .30)
    a = mix(a, col(168, 206, 222), sstep(.72, 1.0, edge) * .80)
    a = mix(a, col(112, 130, 148), np.clip(1.08 - cav, 0, 1) * .7)
    w = m['plate']
    al += a * w[:, None]
    ro += (.34 + .12 * n2 + .05 * n3 + .08 * line * part) * w
    thin = sstep(.80, 1.0, edge) * .055 + sstep(.40, .0, st[:, 0]) * part * .05 + lv * sstep(.95, .1, st[:, 0]) * .08
    em += cy * (w * np.clip(thin, 0, 1))[:, None]

    # frills: sea-glass at the root running to blush at the lip, veins lit from inside
    r = st[:, 0]
    a = mix(np.tile(col(58, 112, 150), (n, 1)), col(120, 168, 188), sstep(.05, .6, r + .2 * n1))
    a = mix(a, col(226, 158, 160), sstep(.55, 1.0, r + .35 * (np.abs(st[:, 1] * 2 - 1) ** 2) + .15 * n2) * .85)
    a = mix(a, col(190, 222, 230), lv * .4)
    w = m['frill']
    al += a * w[:, None]
    ro += (.30 + .10 * n2) * w
    net = par(lambda p: ridged(p, 20, 2, .5, 35), P)
    lit = .045 + .46 * lv * (1.1 - .5 * r) + .10 * sstep(.80, .97, net) + .10 * sstep(.86, 1.0, edge) + .20 * sstep(.5, 0, r)
    em += mix(np.tile(deep, (n, 1)), cy * 1.05, sstep(.05, .5, lit)) * (w * lit)[:, None]

    # milky flesh
    ch = par(lambda p: ridged(p + fbm(p, 5, 2, .5, 31)[:, None] * .05, 5.5, 3, .5, 32), P)
    a = mix(np.tile(col(146, 160, 172), (n, 1)), col(98, 120, 146), sstep(-.3, .5, n1))
    a = mix(a, col(184, 160, 160), sstep(.0, .6, n2) * .40)
    a = mix(a, col(204, 190, 184), sstep(.80, .55, P[:, 2]) * sstep(.30, .1, np.abs(P[:, 0])) * .8 * (P[:, 1] < .5))       # pale tummy
    a = mix(a, col(70, 92, 122), np.clip(1.05 - cav, 0, 1) * .75)
    w = m['flesh']
    al += a * w[:, None]
    ro += (.38 + .12 * n2 + .05 * n3) * w
    vein = sstep(.82, .97, ch) + .12 * sstep(.45, .85, ch)
    em += (mix(np.tile(deep, (n, 1)), cy, sstep(.2, .9, vein)) * (w * vein * .14 * (.55 + .8 * n1))[:, None])

    # paw pads and mouth
    a = mix(np.tile(col(226, 206, 190), (n, 1)), col(196, 160, 158), sstep(.045, .005, P[:, 2]))
    a = mix(a, col(120, 118, 134), np.clip(1.1 - cav, 0, 1) * .8)
    al += a * m['pad'][:, None]
    ro += (.48 + .1 * n2) * m['pad']
    al += mix(np.tile(col(150, 92, 112), (n, 1)), col(74, 50, 84), np.clip(1.2 - cav, 0, 1)) * m['gum'][:, None]
    ro += .24 * m['gum']

    w = m['light']
    al += col(150, 206, 224) * w[:, None]
    ro += .2 * w
    em += V(.22, .80, 1.0) * (w * (.55 + .3 * n2) * (.4 + .6 * cav))[:, None]

    # eye: a dark pool, a broad ring of light, a pale rim
    w = m['eye']
    t = st[:, 1] * 2 * np.pi
    e = r * 105                                      # degrees from the pole
    fibre = .5 + .5 * np.sin(t * 34 + 3 * np.sin(t * 5)) * np.sin(t * 21 + 1.3)
    pupil = sstep(39.5, 35.0, e)
    iris = sstep(36, 39, e) * sstep(62, 57, e)
    a = mix(np.tile(col(168, 196, 208), (n, 1)), col(24, 84, 136), iris)
    a = mix(a, col(92, 190, 214), iris * sstep(40, 54, e) * (.35 + .65 * fibre))
    a = mix(a, col(10, 26, 50), sstep(54.5, 58, e) * sstep(66, 60, e) * .95)
    a = mix(a, col(3, 6, 14), pupil)
    al += a * w[:, None]
    ro += .055 * w
    em += (V(.05, .50, .80) * (iris * (.05 + .20 * fibre * sstep(39, 52, e)))[:, None] + V(.001, .006, .016) * pupil[:, None]) * w[:, None]
    shade = (.44 + .56 * np.clip(ao * 1.25, 0, 1)) * (1 - w) + (.75 + .25 * ao) * w
    al = al * shade[:, None]
    return dict(albedo=al, rough=np.clip(ro, .05, .95), metal=np.zeros(n, F), emit=np.clip(em, 0, 1), height=height)


for p in M.parts:
    if p.obj == 'frills':
        p.tset = 1

HEAD = {'head', 'jaw', 'mouth', 'lid', 'fil', 'frill'}
BIG, NEAR = 1.10, V(0, .66, 1.14)


def grow(M):
    """Puppy proportions: shorter legs under everything, and a bigger head."""
    def low(p):
        z = p[..., 2]
        p[..., 2] = np.where(z < .12, z, np.where(z < .60, .12 + (z - .12) * .78, z - .1056))
        return p
    ishead = np.array([any(n.startswith(h) for h in HEAD) for n in M.names])
    w = M.W[:, ishead].sum(1)[:, None]
    M.v = low(M.v + w * (NEAR + (M.v - NEAR) * F(BIG) - M.v))
    out = []
    for (n, p, h, t, up), hd in zip(M.bones, ishead):
        h, t = V(h), V(t)
        if hd:
            h, t = NEAR + (h - NEAR) * F(BIG), NEAR + (t - NEAR) * F(BIG)
        out.append((n, p, low(h.copy()), low(t.copy()), up))
    M.bones = out
    M.segs = {b[0]: (V(b[2]), V(b[3])) for b in out}


Scene.curvature = lambda self, P, eps=0: np.zeros(len(P), F)      # unused by paint, and a quarter of the bake

if __name__ == '__main__':
    M.make(args, paint, size=int(opt.get('size', 2048)), cage=.02, sdf_ao=.08)
    grow(M)
    M.armature()
    M.uv2 = np.stack([np.linalg.norm(M.v - V(0, .3, 1.0), axis=1) / 1.8, np.zeros(len(M.v))], 1)
    M.build_objects(emission=float(opt.get('emission', 3)))
    info = {}
    if 'noanim' not in args:
        import biscuit_anim
        info = biscuit_anim.make(M, dict(eye_axis=RL[:, 0], shut=LIDOPEN), LIFE, opt['only'].split(',') if 'only' in opt else None)
    M.rescale(LIFE)
    M.export(info)
