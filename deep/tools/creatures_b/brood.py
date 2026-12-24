"""Brood mother: a womb that grew a neck and six hooks to hold it still.
run.sh blender brood.py [size=1024] [geo|tex] [noanim]"""
import os
import sys
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import *
from build import Model, Part, horn, sheet, loft, log
import skin
from skin import col

args = sys.argv[sys.argv.index('--') + 1:]
opt = dict(a.split('=', 1) for a in args if '=' in a)
bpy.ops.wm.read_factory_settings(use_empty=True)
UP, FW = (0, 0, 1), (0, 1, 0)

# --- frames and skeleton ------------------------------------------------------------------------------
NK = [(0, .50, 2.80), (0, 1.12, 3.42), (0, 1.40, 4.20), (0, 1.36, 5.00), (0, 1.52, 5.62), (0, 2.02, 5.98)]
HR = rot(-24)
HO = V(NK[-1]) + HR @ V(0, .42, 0)                       # head frame: +Y down the gullet, origin inside the skull
hd = lambda *p: tuple(float(x) for x in HO + HR @ V(*p))
ANG = dict(u=0, a=58, b=118, d=180)                      # jaws, degrees round from the top
LIMB = dict(  # coxa, knee, wrist, tip
    f=((.78, .62, 2.80), (2.05, 1.15, 4.45), (2.62, 2.45, 1.75), (2.35, 3.30, .0)),
    m=((1.02, -.30, 2.70), (2.80, -.35, 4.05), (3.62, -.25, 1.40), (3.70, .15, .0)),
    h=((.95, -1.25, 2.65), (2.45, -2.55, 3.65), (3.05, -3.75, 1.25), (3.05, -4.35, .0)))
SAC = {1: ((.98, .92, 1.22), .56), 3: ((1.62, -1.00, 1.36), .74)}
jaw_dir = lambda a: V(np.sin(np.radians(a)), 0, np.cos(np.radians(a)))


def jaw_pts(a, L=1.0):
    u = jaw_dir(a)
    return [u * .30 + V(0, .22, 0), u * (.56 * L) + V(0, .30 + .52 * L, 0), u * (.50 * L) + V(0, .30 + 1.02 * L, 0), u * .13 + V(0, .30 + 1.38 * L, 0)]


JL = dict(u=1.02, a=1.10, b=.94, d=.78)
B = [('root', None, (0, 0, 0), (0, .4, 0), UP), ('anchor', 'root', (0, -.6, .0), (0, -3.0, .0), UP),
     ('body', 'root', (0, -.35, 2.45), (0, .50, 2.70), UP), ('belly', 'body', (0, -.55, 2.30), (0, -2.55, 2.05), UP),
     ('belly2', 'belly', (0, -2.55, 2.05), (0, -5.0, .80), UP), ('womb', 'belly', (0, -1.70, 1.75), (0, -1.70, .70), FW), ('host', 'body', (0, 1.05, 1.60), (0, 1.55, 2.15), UP)]
for i in range(5):
    B.append((f'neck{i + 1}', f'neck{i}' if i else 'body', NK[i], NK[i + 1], (0, -1, .3)))
B.append(('head', 'neck5', NK[-1], hd(0, .5, 0), tuple(HR[:, 2])))
for i, p in enumerate(((0, 1.72, 4.05), (0, 1.70, 4.80), (0, 1.86, 5.36))):
    B.append((f'gul{i + 1}', f'neck{i + 3}', (p[0], p[1] - .18, p[2]), (p[0], p[1] + .10, p[2]), UP))
for k, a in ANG.items():
    for sx, s in ((1, '_r'), (-1, '_l')) if 0 < a < 180 else ((1, ''),):
        p = jaw_pts(a * sx, JL[k])
        B.append((f'jaw_{k}{s}', 'head', hd(*p[0]), hd(*p[1]), tuple(HR @ jaw_dir(a * sx))))
        B.append((f'jat_{k}{s}', f'jaw_{k}{s}', hd(*p[1]), hd(*p[3]), tuple(HR @ jaw_dir(a * sx))))
for sx, s in ((1, '_r'), (-1, '_l')):
    m = lambda p: (p[0] * sx, p[1], p[2])
    b = lambda n, par, h, t, up=UP: B.append((n + s, par, m(h), m(t), m(up)))
    b('crown', 'head', hd(.12, -.25, .12), hd(.75, -.70, .75), tuple(HR @ V(0, 1, 0)))
    b('arm1', 'body', (.36, 1.02, 2.62), (.80, 1.42, 2.20))
    b('arm2', 'arm1' + s, (.80, 1.42, 2.20), (.42, 1.92, 2.34))
    for n, q in LIMB.items():
        b('femur_' + n, 'belly' if n == 'h' else 'body', q[0], q[1], FW)
        b('tibia_' + n, 'femur_' + n + s, q[1], q[2], FW)
        b('claw_' + n, 'tibia_' + n + s, q[2], q[3], FW)
for i, ((x, y, z), r) in SAC.items():
    for n, sx in ((i, 1), (i + 1, -1)):
        B.append((f'sac_{n}', 'body' if i == 1 else 'belly', (x * sx * .72, y * .9, z + r * .5), (x * sx * 1.1, y, z - r * .5), UP))
M = Model('brood', skin.MATS, B)
M.tau = .12
M.quality = dict(normal=80, albedo=80, orm=76, emit=76)      # four sets have to fit in 16 MB
SK = 3.0                                                 # size of skin features against the stalker's
rng = np.random.default_rng(21)
CB = lambda v, st: {'chitin': 1 - sstep(.45, .95, st[:, 0]), 'bone': sstep(.45, .95, st[:, 0])}


class Placed(Prim):
    """A shape authored in the head frame, set into the world."""

    def __init__(self, p):
        self.src = p
        c = np.array([[(p.lo, p.hi)[i][0], (p.lo, p.hi)[j][1], (p.lo, p.hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)], F) @ HR.T + HO
        self.lo, self.hi = c.min(0), c.max(0)
        self.mat, self.bone, self.k, self.op, self.detail, self.w = p.mat, p.bone, p.k, p.op, p.detail, p.w

    def d(self, P):
        return self.src.d((P - HO) @ HR)

    def spine(self):
        q = self.src.spine()
        return q and (q[0] @ HR.T + HO, q[1] @ HR.T + HO, q[2])


def hp(*parts, ts=1):
    for p in parts:
        p.v = p.v @ HR.T + HO
        p.tset = ts
        M.add_part(p)


def add(p, mirror=False, ts=0):
    for q in p if isinstance(p, (list, tuple)) else [p]:
        q.tset = ts
        q.uvw = q.uvw if q.uvw != 1 else 1.0
        M.add_part(q, mirror=mirror)


warpS = lambda P, M_: noise(P, 3.4, 1) * .022 + noise(P, 8.5, 2) * .011
# =========================================================================== trunk
S = Scene(skin.MATS)
S.add(Ell((0, .10, 2.58), (.86, .98, .70), rot(12), mat='flesh', bone='body', k=.18))
AB = [(0, -.45, 2.35), (0, -1.60, 2.10), (0, -2.80, 1.78), (0, -4.00, 1.30), (0, -5.00, .80)]
AR = [.86, 1.42, 1.30, .74, .20]
GLOW = {'membrane': .80, 'amber': .20}
S.add(Tube(AB, AR, n=12, mat=GLOW, bone=['belly', 'belly2'], k=.12))
S.add(Tube([(0, -.55, 2.20), (0, -1.6, 1.56), (0, -2.6, 1.34), (0, -3.6, 1.12)], [.80, 1.44, 1.20, .60], n=10, mat='membrane', bone=['belly', 'belly2'], k=.2))
# the hanging womb, crowded with eggs
S.add(Ell((0, -1.85, 1.14), (1.42, 1.42, .82), mat='membrane', bone='womb', k=.22))
for i in range(64):
    a, u = rng.uniform(0, 2 * np.pi), rng.uniform(-.80, .35)
    c = V(np.cos(a) * np.sqrt(1 - u * u) * 1.44, np.sin(a) * np.sqrt(1 - u * u) * 1.44, u * .82) + V(0, -1.85, 1.12)
    if c[2] < .16:
        continue
    r = rng.uniform(.10, .27)
    S.add(Ell(c, (r, r, r * 1.15), mat='amber', bone='womb', k=.05))
# abdomen armour: seven saddles, each riding up over the next, lit skin showing where they part
def saddles(t, th, P, n=7):
    x = t * n * 1.04
    seg = np.floor(x)
    x = x - seg
    a = np.abs(th)
    edge = 1.22 + .10 * np.sin(seg * 2.3) + .10 * np.sin(P[:, 1] * 11 + seg) - .30 * sstep(.75, 1.0, x) - .25 * sstep(.25, .0, x)
    lift = .055 + .125 * x ** 1.5 + .045 * sstep(.16, .0, a) - .02 * np.abs(np.sin(a * 6 + seg))
    on = sstep(.0, .05, x) * sstep(1.0, .93, x) * sstep(edge + .05, edge - .05, a)
    return -.16 + (.16 + lift) * on


S.add(Tube(AB, AR, n=20, mat='chitin', bone=['belly', 'belly2'], k=.015, disp=saddles, amp=.24))
# ribs grown outside the skin, holding the swelling in
for i in range(7):
    y = -.62 - i * .53
    r = float(np.interp(y, [-5.0, -4.0, -2.8, -1.6, -.45], [.26, .82, 1.40, 1.50, .95]))
    z = float(np.interp(y, [-5.0, -4.0, -2.8, -1.6, -.45], [.80, 1.30, 1.62, 1.75, 2.2]))
    lean = -.10 - .06 * i
    S.add(Tube([(r * .74, y, z + r * .70), (r * 1.05, y + lean * .3, z + r * .14), (r * 1.02, y + lean, z - r * .40), (r * .72, y + lean * 1.8, max(z - r * .80, .34)), (r * .50, y + lean * 2.0 + .10, max(z - r * .92, .26))],
               [.10, .105, .090, .065, .018], n=13, flat=(.75, 1.2), up=(1, 0, .2), mat='chitin', bone=['belly', 'belly2', 'womb'], k=.04, disp=lames(6, .022, 0, 1, spread=1.8), amp=.03), mirror=True)
for i in range(9):
    y = -.75 - i * .36
    x = 1 if i % 2 else -1
    r = float(np.interp(y, [-5.0, -4.0, -2.8, -1.6, -.45], [.26, .82, 1.40, 1.50, .95]))
    S.add(Tube([(x * r * .85, y, 2.3 - .05 * i), (x * r * 1.02, y - .16, 1.75), (x * r * 1.0, y + .10, 1.2), (x * r * .7, y - .05, .55)], [.035, .05, .045, .02], n=9, mat='flesh', bone=['belly', 'womb'], k=.06))
# thorax plates
S.add(Tube([(0, .72, 2.92), (0, .30, 3.02), (0, -.20, 2.98), (0, -.62, 2.86)], [.52, .80, .86, .72], n=10, flat=(1.08, .66), mat='chitin', bone='body', k=.03, disp=lames(4, .10, 0, 1, spread=1.35), amp=.12))
for x in (-1, 1):
    for i in range(4):
        S.add(Tube([(x * .12, .95 - i * .14, 3.0 - i * .05), (x * .46, .98 - i * .20, 2.80 - i * .10), (x * .66, .96 - i * .20, 2.40 - i * .10), (x * .34, 1.10 - i * .12, 1.98 - i * .12)], [.05, .10, .09, .04], n=9, mat='flesh', bone='body', k=.05))
# keel under the neck
S.add(Tube([(0, .80, 2.75), (0, 1.02, 2.20), (0, .82, 1.45), (0, .15, .95), (0, -.7, .85)], [.46, .44, .46, .46, .60], n=9, mat='flesh', bone=['body', 'belly'], k=.15))
for i in range(9):
    x = -1 if i % 2 else 1
    z = 2.5 - i * .15
    S.add(Tube([(x * .05, 1.35 - .03 * i, z + .1), (x * .36, 1.22 - .04 * i, z), (x * .52, .90 - .06 * i, z - .16), (x * .60, .45 - .05 * i, z - .22)], [.03, .05, .06, .05], n=8, mat='flesh' if i % 3 else 'gum', bone='body', k=.05))
for x in (-1, 1):
    for i in range(4):
        z = 2.62 - i * .30
        S.add(Tube([(x * .10, 1.40 - i * .05, z + .16), (x * .42, 1.30 - i * .06, z + .10), (x * .66, .98 - i * .07, z - .04), (x * .72, .60 - i * .07, z - .16)], [.035, .085, .10, .05], n=9, flat=(1.3, .6), up=(x * .5, 1, 0),
                   mat='chitin', bone='body', k=.03, disp=lames(3, .03, 0, 1, spread=1.6), amp=.04))
# hip sockets: collars the limbs grow from
for n, q in LIMB.items():
    c, k_ = V(q[0]), V(q[1])
    bn = 'belly' if n == 'h' else 'body'
    d = unit(k_ - c)
    S.add(Ell(c - d * .02, (.36, .40, .36), look(d), mat='flesh', bone=bn, k=.12), mirror=True)
    S.add(Torus(c + d * .20, .27, .075, look(d) @ rot(90), mat='chitin', bone=bn, k=.05), mirror=True)
    S.add(muscle(c + V(-.35, -.25, -.45), c + d * .30 + V(0, -.1, -.1), .17, (.06, -.05, -.02), ends=.4, bone=bn, k=.06), mirror=True)
    S.add(muscle(c + V(-.40, .30, -.35), c + d * .30 + V(0, .12, -.08), .16, (.06, .08, -.02), ends=.4, bone=bn, k=.06), mirror=True)
# cradles round the four sacs: a rim and the cords that hold them
for i, (c, r) in SAC.items():
    c = V(c)
    bn = 'body' if i == 1 else 'belly'
    o = unit(V(c[0], .55 * (1 if i == 1 else -.05), -.12))
    S.add(Torus(c - o * r * .42, r * .92, .085, look(o) @ rot(90), mat='flesh', bone=bn, k=.07), mirror=True)
    S.add(Cyl(c - o * r * .72, r * .98, r * .30, look(o) @ rot(90), r=.1, mat='flesh', bone=bn, k=.16), mirror=True)
    L = look(o)
    for a in (0, 74, 142, 215, 288):
        a = np.radians(a + 11 * i)
        w = L @ V(np.cos(a), 0, np.sin(a))
        w2 = L @ V(np.cos(a + .55), 0, np.sin(a + .55))
        end = c + (w2 * .30 + o * .95) * r * 1.03
        S.add(Tube([c + (w * .95 - o * .45) * r, c + (w * 1.02 + o * .10) * r * 1.0, c + (w * .74 + o * .70) * r * 1.02, end], [.062, .040, .026, .012], n=9, mat='flesh', bone=bn, k=.030, detail=.4), mirror=True)
# roots: she has not moved in years
for i, (a, L) in enumerate(((18, 1.9), (62, 2.2), (118, 2.3), (160, 1.7), (205, 1.8), (245, 2.4), (298, 2.2), (340, 1.9), (90, 2.7), (270, 2.6))):
    a = np.radians(a)
    d, e = V(np.cos(a), np.sin(a) * 1.05, 0), V(-np.sin(a), np.cos(a), 0)
    c = V(0, -1.6, 0)
    w = rng.uniform(-.25, .25)
    S.add(Tube([c + d * .75 + V(0, 0, .62), c + d * 1.12 + e * w * .5 + V(0, 0, .30), c + d * (L * .5 + .75) + e * w + V(0, 0, .07), c + d * (L * .78 + .55) - e * w * .3 + V(0, 0, .04), c + d * (L + .4) - e * w + V(0, 0, .0)],
               [.20, .15, .10, .07, .03], n=14, flat=(1.35, .8), mat='flesh', bone=['womb', 'anchor'], k=.12))
    for s_ in (-1, 1):
        S.add(Tube([c + d * (L * .45 + .75) + e * w + V(0, 0, .06), c + d * (L * .62 + .75) + e * (w + s_ * .28) + V(0, 0, .05), c + d * (L * .8 + .7) + e * (w + s_ * .42) + V(0, 0, .0)], [.07, .05, .02], n=6, flat=(1.3, .8), mat='flesh', bone='anchor', k=.06))
S.add(Ell((0, -1.65, .22), (1.35, 1.45, .28), mat='gum', bone=['womb', 'anchor'], k=.18))
# birth canal at the tail end
S.add(Torus((0, -4.98, .82), .20, .075, rot(90 + 28), mat='flesh', bone='belly2', k=.06, disp=lambda q, P: .025 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 11), amp=.03))
S.add(Ell((0, -5.10, .77), (.14, .24, .15), rot(28), mat='gum', bone=None, op='cut', k=.06))
S.warp = warpS
M.add_scene(S, int(opt.get('tris', 11000)), .034, tau=.22, smooth=6, tset=0)

# spines down the back
for i in range(17):
    u = i / 16
    y = .55 - 4.95 * u
    z = np.interp(y, [-4.6, -4.0, -2.8, -1.6, -.6, .1, .55], [1.45, 2.12, 3.22, 3.62, 3.55, 3.55, 3.35])
    for x in ((0,) if i % 2 else (-1, 1)):
        L = (.95 if x == 0 else .60) * (1 - .55 * abs(u - .42) / .58)
        x0 = x * .42 * (1 - .4 * u)
        z0 = z - abs(x0) * .30
        bn = 'body' if y > -.55 else 'belly' if y > -2.5 else 'belly2'
        add(horn([(x0, y + .05, z0 - .16), (x0 * 1.25, y - .10, z0 + L * .45), (x0 * 1.5, y - L * .62, z0 + L * .88)], [.095, .062, .004], CB, bn, n=5, k=5, flat=(.65, 1.25)))
# hanging threads of slime and tissue
for i in range(18):
    x, y, z, bn = [(1.0, -.2, 1.9, 'body'), (.55, 1.02, 1.75, 'body'), (1.25, -2.2, 1.5, 'belly'), (.35, -3.6, 1.0, 'belly2'), (1.25, .7, 1.0, 'body'), (1.95, -1.1, 1.05, 'belly')][i % 6]
    x = (x + rng.uniform(-.15, .15)) * (1 if (i // 6) % 2 else -1)
    y += rng.uniform(-.25, .25)
    L = rng.uniform(.3, .8)
    L = min(L, z - .22)
    add(horn([(x, y, z + .12), (x + rng.uniform(-.05, .05), y, z - L * .5), (x + rng.uniform(-.07, .07), y, z - L)], [.034, .018, .008], 'gum' if i % 3 else 'flesh', bn, n=4, k=4))

# =========================================================================== the six hooks
for n, q in LIMB.items():
    c, k_, w, t = (V(x) for x in q)
    big = {'f': 1.12, 'm': 1.0, 'h': .95}[n]
    F1, T1, C1 = f'femur_{n}_r', f'tibia_{n}_r', f'claw_{n}_r'
    out = unit(V(k_[0], k_[1] - c[1], 0) * V(1, .6, 0) + V(0, 0, .35))
    L = Scene(skin.MATS)
    fm = c * .5 + k_ * .5
    sag = V(0, 0, -.10)
    L.add(Tube([c - (k_ - c) * .06, fm + sag * .4, k_], [.24 * big, .17 * big, .13 * big], n=9, mat='flesh', bone=[F1, T1], k=.05))
    L.add(muscle(c + V(0, .10, -.10), k_ * .92 + c * .08 + V(0, .03, -.08), .135 * big, (0, .10, -.12), ends=.25, bone=F1, k=.035, peak=.38))
    L.add(muscle(c + V(0, -.12, -.08), k_ * .90 + c * .10 + V(0, -.04, -.06), .125 * big, (0, -.11, -.10), ends=.25, bone=F1, k=.035, peak=.42))
    L.add(Tube([c * .86 + k_ * .14 + V(0, 0, .10), fm + V(0, 0, .10), k_ + V(0, 0, .02)], [.23 * big, .185 * big, .13 * big], n=12, flat=(1.05, .72), up=UP, mat='chitin', bone=[F1, T1], k=.02, disp=lames(6, .055, 0, 1, spread=1.45), amp=.07))
    # knee: a raised boss with a spur
    L.add(Ell(k_ + V(0, 0, .02), (.17 * big, .20 * big, .20 * big), mat='chitin', bone=[F1, T1], k=.05))
    # tibia: a blade edged on the inside
    tm = k_ * .5 + w * .5 + out * .10
    L.add(Tube([k_, tm, w], [.165 * big, .135 * big, .090 * big], n=12, flat=(.72, 1.25), up=out, mat='chitin', bone=[F1, T1, C1], k=.025, disp=lambda t, th, P, f=lames(5, .060, 0, 1, spread=1.55), b=big: f(t, th, P) + .045 * b * sstep(.40, .0, np.abs(th)) * (1 - .6 * t), amp=.10))
    ins = -out
    L.add(muscle(k_ + ins * .10 + (w - k_) * .05, w + ins * .06 - (w - k_) * .10, .095 * big, ins * .10, ends=.25, bone=[T1], k=.03, peak=.28))
    L.add(Tube([k_ * .8 + w * .2 + ins * .12, tm + ins * .16, w + ins * .10], [.032, .036, .030], n=8, mat={'bone': .5, 'flesh': .5}, bone=[T1, C1], k=.03))
    L.add(Ell(w, (.14 * big, .15 * big, .15 * big), mat='chitin', bone=[T1, C1], k=.05))
    L.add(Tube([w, w * .75 + t * .25 + out * .04], [.13 * big, .115 * big], n=5, mat='chitin', bone=C1, k=.05, disp=lames(3, .03, 0, 1, spread=3), amp=.04))
    L.warp = lambda P, M_: noise(P, 5, 1) * .012 + noise(P, 12, 2) * .008
    M.add_scene(L, 1250, .022, tau=.09, smooth=4, tset=2)
    M.vox[-1][0].prims = L.prims
    R_ = Scene(skin.MATS)
    for p in L.prims:
        R_.prims.append(Mirror(p))
    R_.warp = lambda P, M_: noise(P * V(-1, 1, 1), 5, 1) * .012 + noise(P * V(-1, 1, 1), 12, 2) * .008
    M.add_scene(R_, 1250, .022, tau=.09, smooth=4, tset=2)
    d = t - w
    fwd = unit(V(d[0], d[1], 0) + V(0, 1e-3, 0))
    add(horn([w - d * .05, w + d * .28 + fwd * .10 * big, w + d * .66 + fwd * .16 * big, t], [.115 * big, .105 * big, .070 * big, .006], CB, C1, n=11, k=8, flat=(.72, 1.25), up=fwd), True, 2)
    add(horn([w + d * .16, w + d * .30 - fwd * .20, w + d * .52 - fwd * .26], [.06 * big, .042 * big, .003], CB, C1, n=5, k=6), True, 2)
    for x in (-1, 1):
        s_ = unit(np.cross(d, fwd)) * x
        add(horn([w + d * .10 + s_ * .05, w + d * .24 + s_ * .22 + fwd * .05, w + d * .46 + s_ * .20 + fwd * .10], [.055 * big, .040 * big, .003], CB, C1, n=5, k=6), True, 2)
    add(horn([k_ + V(0, 0, .05), k_ + out * .12 + V(0, 0, .34 * big), k_ + out * .10 - unit(w - k_) * .55 * big + V(0, 0, .12)], [.105 * big, .070 * big, .004], CB, T1, n=6, k=7, flat=(.8, 1.2)), True, 2)
    for i in range(7 if n == 'f' else 5):     # saw
        u = .10 + i * (.12 if n == 'f' else .16)
        p = k_ * (1 - u) + w * u + ins * (.13 + .05 * np.sin(np.pi * u))
        l = (.30 if n == 'f' else .20) * (1 - .45 * u)
        add(horn([p - ins * .05, p + ins * l * .5 + unit(w - k_) * l * .22, p + ins * l * .8 + unit(w - k_) * l * .75], [.052, .036, .003], CB, T1, n=4, k=5, flat=(.6, 1.3)), True, 2)
    for i in range(4):
        u = .28 + i * .17
        p = c * (1 - u) + k_ * u + V(0, 0, .22 * big)
        add(horn([p - V(0, 0, .08), p + out * .06 + V(0, 0, .13), p - unit(k_ - c) * .16 + V(0, 0, .24)], [.05, .034, .003], CB, F1, n=3, k=4), True, 2)

# =========================================================================== neck
N = Scene(skin.MATS)
NB = ['body'] + [f'neck{i + 1}' for i in range(5)] + ['head']
nk = [V(p) for p in NK]
root = [V(0, .18, 2.62)] + nk
N.add(Tube(root, [.46, .42, .34, .28, .25, .235, .22], n=20, mat='gum', bone=NB, k=.05))
off = lambda f, s: [p + V(0, f * a, f * b) + V(s, 0, 0) for p, (a, b) in zip(root, ((.35, -.35), (.45, -.42), (.75, -.25), (.95, .0), (.95, -.12), (.80, -.45), (.45, -.75)))]
for s_, f, r in ((.20, .16, .115), (.30, -.02, .125), (.11, .27, .085), (.24, -.16, .11)):
    N.add(Tube([p * V(1.0 if i > 1 else 1.35, 1, 1) for i, p in enumerate(off(f, s_))], np.array([.13, .125, .11, .095, .085, .08, .065]) * r / .1, n=20, mat='flesh', bone=NB, k=.035,
               disp=lambda t, th, P: .010 * np.sin(t * 55), amp=.012), mirror=True)
N.add(Tube(off(.31, 0), [.12, .125, .115, .105, .10, .095, .09], n=22, mat='gum', bone=NB, k=.03, disp=lambda t, th, P: .020 * np.sin(t * 130), amp=.022))
# armour over the nape
N.add(Tube(off(-.06, 0), [.50, .50, .415, .350, .315, .300, .285], n=26, up=(0, -1, .35), flat=(1.0, .98), mat='chitin', bone=NB, k=.02, disp=lames(15, .060, 0, 1, spread=1.42), amp=.08))
for i in range(3):           # crop: three glands that swell in turn
    p = V([(0, 1.80, 4.05), (0, 1.76, 4.80), (0, 1.92, 5.34)][i])
    for x in (-1, 1):
        N.add(Ell(p + V(x * .10, -.02, .05), (.11, .09, .15), mat='amber', bone=f'gul{i + 1}', k=.035))
    N.add(Ell(p + V(0, .02, -.10), (.10, .10, .13), mat='amber', bone=f'gul{i + 1}', k=.035))
    N.add(Torus(p + V(0, -.07, -.02), .20, .055, rot(84), mat='flesh', bone=f'neck{i + 3}', k=.05, disp=lambda q, P: .014 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 9), amp=.016))
    for x in (-1, 1):
        N.add(Tube([p + V(x * .22, -.10, .12), p + V(x * .08, .10, .06), p + V(-x * .06, .13, -.10), p + V(-x * .16, -.02, -.22)], [.035, .022, .020, .03], n=8, mat='flesh', bone=f'neck{i + 3}', k=.02))
# --- skull
P_ = lambda *pr, mirror=False: N.add(*[Placed(p) for p in pr], mirror=mirror)
P_(Tube([(0, -.52, .0), (0, -.15, .03), (0, .22, .0), (0, .48, 0)], [.26, .36, .36, .30], n=9, mat='gum', bone='head', k=.06))
P_(Tube([(0, .02, 0), (0, .35, 0), (0, .75, 0)], [.10, .22, .30], n=6, mat='amber', bone=None, op='cut', k=.05))
P_(Tube([(0, -.55, .20), (0, -.20, .30), (0, .18, .27), (0, .46, .20)], [.24, .31, .29, .20], n=11, flat=(1.12, .62), mat='chitin', bone='head', k=.03, disp=lames(5, .045, 0, 1, spread=1.6), amp=.06))
for a in (32, 62, 92, 122, 152):
    u = jaw_dir(a)
    P_(muscle(u * .24 + V(0, -.42, 0), u * .35 + V(0, .34, 0), .075, u * .10, ends=.5, bone='head', k=.03), mirror=True)
P_(Ell((.20, -.02, .27), (.09, .16, .06), rot(0, 40, 14), mat='gum', bone=None, op='cut', k=.05), mirror=True)       # where eyes might have been
P_(Torus((0, .34, 0), .315, .060, rot(90), mat='flesh', bone='head', k=.04, disp=lambda q, P: .018 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 14), amp=.02))
N.warp = lambda P, M_: noise(P, 6, 1) * .012 + noise(P, 15, 2) * .007
M.add_scene(N, 5400, .020, tau=.13, smooth=5, tset=1)
for i in range(13):          # nape spines
    u = i / 12
    p = crom(nk, 24)[int(round(u * 23))]
    bk = unit(V(0, -1, .15 + .9 * sstep(.75, 1, u) + .6 * sstep(.2, 0, u)))
    p = p + bk * np.interp(u, [0, 1], [.46, .27])
    L = .42 + .22 * np.sin(np.pi * u) - (.12 if i % 2 else 0)
    add(horn([p - bk * .08, p + bk * L * .5 + V(0, 0, -.04), p + bk * L + V(0, 0, -.24)], [.060, .042, .003], CB, f'neck{min(5, int(u * 5) + 1)}', n=4, k=5, flat=(.65, 1.25)), ts=1)

# --- jaws: seven hooked blades in a ring
for kk, a in ANG.items():
    for sx, s in ((1, '_r'), (-1, '_l')) if 0 < a < 180 else ((1, ''),):
        l = JL[kk]
        p = jaw_pts(a, l)
        u = jaw_dir(a)
        e = V(u[2], 0, -u[0])
        bn = [f'jaw_{kk}' + ('_r' if s else ''), f'jat_{kk}' + ('_r' if s else '')]
        Jw = Scene(skin.MATS)
        w_ = {'u': 1.0, 'a': 1.0, 'b': .92, 'd': 1.15}[kk]
        ps = [Tube([p[0] - V(0, .10, 0), p[1], p[2], p[3]], np.array([.105, .150, .105, .040]) * w_, n=14, flat=(1.0, .55), up=u, mat='chitin', bone=bn, k=.02, disp=lames(6, .030, 0, 1, spread=1.6), amp=.04),
              Tube([p[0] - u * .04, p[1] - u * .075, p[2] - u * .055, p[3] - V(0, .06, 0)], np.array([.08, .105, .070, .025]) * w_, n=12, flat=(1.0, .5), up=u, mat='flesh', bone=bn, k=.02,
                   disp=lambda t, th, P: .010 * np.sin(t * 60), amp=.012)]
        for x in (-1, 1):
            ps.append(Tube([p[0] + e * x * .06, p[1] + e * x * .13 * w_ - u * .04, p[2] + e * x * .088 * w_ - u * .03, p[3]], [.035, .040, .030, .015], n=12, mat={'bone': .7, 'flesh': .3}, bone=bn, k=.02))
        for q in ps:
            q = Placed(q)
            Jw.add(q)
        if sx < 0:
            Jw.prims = [Mirror(q) for q in Jw.prims]
        Jw.warp = lambda P, M_: noise(P, 14, 1) * .006
        M.add_scene(Jw, 500, .014, tau=.09, smooth=3, tset=1, uvw=1.3)
        T_ = []
        tp = unit(p[3] - p[2])
        T_.append(horn([p[3] - tp * .16, p[3] + tp * .04 + u * .03, p[3] + tp * .20 - u * .10, p[3] + tp * .22 - u * .26], [.050, .046, .030, .002], CB, bn[1], n=7, k=7, uvw=1.3))
        cv = crom(p, 20)
        for i in range(6):
            q0 = cv[5 + i * 2 + (i > 2)]
            for x in (-1, 1):
                wd = np.interp(i, [0, 2, 5], [.10, .13, .075]) * w_
                b0 = q0 + e * x * wd - u * .05
                Lt = (.17, .20, .15, .18, .13, .10)[i] * (1.1 if x > 0 else .9)
                T_.append(horn([b0 + u * .03, b0 - u * Lt * .5 + e * x * .012, b0 - u * Lt - V(0, Lt * .45, 0)], [.022, .016, .001], 'bone', bn[0] if i < 2 else bn[1], n=3, k=4, uvw=1.3))
        for q in T_:
            hp(q if sx > 0 else q)
            if sx < 0:
                M.parts[-1] = None
                q.v = (q.v - HO) @ HR
                m_ = q.mirror()
                M.parts.pop()
                m_.tset = 1
                hp(m_)
# throat teeth, two rings
for r_, (rad, y, Lt, n_) in enumerate(((.265, .46, .17, 14), (.20, .30, .12, 11))):
    for i in range(n_):
        u = jaw_dir(360 * (i + .5 * r_) / n_)
        b0 = u * rad + V(0, y, 0)
        hp(horn([b0 + u * .03, b0 - u * Lt * .45 + V(0, .05, 0), b0 - u * Lt + V(0, .01, 0)], [.024, .017, .001], 'bone', 'head', n=3, k=5, uvw=1.3))
# webs between the jaws
ring = [('jaw_u', 0), ('jaw_a_r', 58), ('jaw_b_r', 118), ('jaw_d', 180), ('jaw_b_l', 242), ('jaw_a_l', 302), ('jaw_u', 360)]
KEY = lambda n: n.split('_')[1]
for (n0, a0), (n1, a1) in zip(ring[:-1], ring[1:]):
    G = np.zeros((6, 7, 3), F)
    c0, c1 = crom(jaw_pts(a0, JL[KEY(n0)]), 20), crom(jaw_pts(a1, JL[KEY(n1)]), 20)
    for j_, v in enumerate(np.linspace(0, 1, 7)):
        depth = 6.8 - 3.6 * np.sin(np.pi * v)
        for i, s_ in enumerate(np.linspace(0, 1, 6)):
            f = s_ * depth
            i0 = int(f)
            g = f - i0
            A = c0[i0] * (1 - g) + c0[i0 + 1] * g
            B_ = c1[i0] * (1 - g) + c1[i0 + 1] * g
            a = np.radians(a0 + (a1 - a0) * v)
            r = (np.hypot(A[0], A[2]) * (1 - v) + np.hypot(B_[0], B_[2]) * v) - .045 - .05 * np.sin(np.pi * v)
            G[i, j_] = (np.sin(a) * r, A[1] * (1 - v) + B_[1] * v, np.cos(a) * r)
    G = G[:, ::-1]

    def web(P, a0=a0, a1=a1, n0=n0, n1=n1):
        q = (P - HO) @ HR
        a = np.degrees(np.arctan2(q[:, 0], q[:, 2])) % 360
        if a1 == 360:
            a = np.where(a < 100, a + 360, a)
        if a0 == 0:
            a = np.where(a > 260, a - 360, a)
        v = np.clip((a - a0) / (a1 - a0), 0, 1)
        h_ = .45 * sstep(.45, .22, q[:, 1])
        return [(n0, (1 - v) * (1 - h_)), (n1, v * (1 - h_)), ('head', h_)]
    pa = sheet(G, .014, 'membrane', None, uvw=1.3)
    for q in pa:
        q.bone = web
    hp(*pa)

# --- the crown: nine swept horns with a veined hood hung between them
CA = np.linspace(-86, 86, 9)
CL = [.86, 1.05, 1.22, 1.36, 1.46, 1.36, 1.22, 1.05, .86]


def crown_pts(a, L):
    u = jaw_dir(a)
    return [u * .24 + V(0, -.16, 0), u * .56 + V(0, -.52, 0), u * (.98 * L) + V(0, -.62 - .22 * L, 0), u * (1.36 * L) + V(0, -.66 - .14 * L, 0)]


def crown_w(P):
    q = (P - HO) @ HR
    a = np.degrees(np.arctan2(q[:, 0], np.maximum(q[:, 2], -.25 * np.abs(q[:, 0]))))
    w = sstep(4, 40, np.abs(a)) * sstep(.20, .45, np.linalg.norm(q[:, [0, 2]], axis=1))
    return [('crown_r', w * (a > 0)), ('crown_l', w * (a <= 0)), ('head', 1 - w)]


for a, L in zip(CA, CL):
    hp(horn(crown_pts(a, L), [.095, .078, .050, .003], CB, crown_w, n=10, k=6, flat=(.8, 1.2), up=tuple(jaw_dir(a)), uvw=1.2))
nv = 8 * 4 + 1
G = np.zeros((9, nv, 3), F)
for j_ in range(nv):
    v = j_ / 4
    i0 = min(int(v), 7)
    g = v - i0
    A, B_ = crom(crown_pts(CA[i0], CL[i0]), 30), crom(crown_pts(CA[i0 + 1], CL[i0 + 1]), 30)
    end = .80 - .30 * np.sin(np.pi * g) + rng.uniform(-.04, .04) * (0 < g < 1)
    for i, s_ in enumerate(np.linspace(.04, end, 9)):
        f = s_ * 30
        i1 = min(int(f), 29)
        h_ = f - i1
        pa, pb = A[i1] * (1 - h_) + A[i1 + 1] * h_, B_[i1] * (1 - h_) + B_[i1 + 1] * h_
        a = np.radians(CA[i0] + (CA[i0 + 1] - CA[i0]) * g)
        r = np.hypot(pa[0], pa[2]) * (1 - g) + np.hypot(pb[0], pb[2]) * g
        G[i, j_] = (np.sin(a) * r, pa[1] * (1 - g) + pb[1] * g - .10 * np.sin(np.pi * g) * s_, np.cos(a) * r)
hp(*sheet(G, .014, 'membrane', crown_w, uvw=1.0))

# =========================================================================== sacs, host, nurse arms
for i, (c, r) in SAC.items():
    for n, sx in ((i, 1), (i + 1, -1)):
        T = Scene(skin.MATS)
        c_ = V(c) * V(sx, 1, 1)
        g2 = np.random.default_rng(40 + i)
        T.add(Ell(c_, (r * .93, r * .97, r * 1.10), mat='amber', bone=f'sac_{n}', k=.05))
        for _ in range(5):
            d = g2.normal(size=3)
            d /= np.linalg.norm(d)
            T.add(Ell(c_ + d * V(sx, 1, 1) * r * .42, r * g2.uniform(.54, .66), mat='amber', bone=f'sac_{n}', k=.12))
        # what is inside pushes at the wall: back, head and folded legs of a young one
        o = unit(V(c[0], .8 * (1 if i == 1 else .25), .05)) * V(sx, 1, 1)
        R_ = look(o)
        at = lambda x, z, d=.985: c_ + (R_ @ V(x * sx, 0, z) + o * np.sqrt(max(1 - x * x - z * z, .05))) * r * d
        T.add(Tube([at(-.1, .62), at(.34, .45), at(.50, .02), at(.28, -.42), at(-.12, -.50)], np.array([.11, .17, .19, .14, .05]) * r, n=12, mat={'amber': .30, 'flesh': .70}, bone=f'sac_{n}', k=.05, disp=lambda t, th, P: .012 * np.sin(t * 60), amp=.014))
        T.add(Ell(at(-.22, .50), (.18 * r, .18 * r, .23 * r), mat={'amber': .30, 'flesh': .70}, bone=f'sac_{n}', k=.05))
        for x, z in ((-.35, .18), (-.40, -.08), (-.30, -.30)):
            T.add(Tube([at(.30, z), at(-.05, z + .12), at(x, z)], [.030 * r / .56, .034 * r / .56, .012], n=7, mat={'amber': .35, 'flesh': .65}, bone=f'sac_{n}', k=.03))
        T.warp = lambda P, M_, sx=sx: noise(P * V(sx, 1, 1), 6, 3) * .014
        M.add_scene(T, 1000, .022, obj=f'sac_{n}', tset=3, smooth=0, uvw=1.0)

Hs = Scene(skin.MATS)
hc = V(0, 1.62, 2.16)
Hs.add(Tube([(0, 1.02, 1.30), (0, 1.22, 1.52), (0, 1.36, 1.80), (0, 1.42, 1.96), (0, 1.54, 2.10)], [.20, .15, .13, .06, .055], n=10, mat='flesh', bone='host', k=.05))
Hs.add(Ell((0, 1.48, 1.70), (.095, .08, .19), rot(-20), mat='amber', bone='host', k=.03))
for i in range(7):       # ribcage sprung open like a gate
    z = 1.90 - i * .070
    y = 1.34 - i * .034
    for x in (-1, 1):
        Hs.add(Tube([(x * .02, y - .03, z), (x * .15, y + .0, z + .02), (x * (.25 + .012 * i), y + .12, z + .02 - .01 * i), (x * (.225 - .006 * i), y + .26 + .02 * (i % 2), z + .02)], [.014, .017, .015, .008], n=8, mat='bone', bone='host', k=.012, detail=.5))
for x in (-1, 1):        # arms drawn out sideways and drunk by the flesh
    Hs.add(Tube([(x * .10, 1.40, 1.96), (x * .26, 1.40, 1.93), (x * .44, 1.30, 1.72), (x * .54, 1.10, 1.52), (x * .58, .94, 1.44)], [.05, .062, .045, .045, .07], n=10, mat='flesh', bone=['host', 'body'], k=.03, detail=.3))
Hs.add(Ell(hc + V(0, -.012, .03), (.080, .100, .095), mat='bone', bone='host', k=.02, detail=.9))
Hs.add(Ell(hc + V(0, .055, -.045), (.055, .046, .060), mat='bone', bone='host', k=.03, detail=.9))
Hs.add(Tube([hc + V(-.06, .015, -.09), hc + V(-.04, .075, -.165), hc + V(0, .095, -.180), hc + V(.04, .075, -.165), hc + V(.06, .015, -.09)], [.017, .018, .021, .018, .017], n=10, mat='bone', bone='host', k=.018, detail=.9))
Hs.add(Ell(hc + V(0, .09, -.115), (.034, .05, .045), mat='gum', bone=None, op='cut', k=.012))
for x in (-1, 1):
    Hs.add(Ell(hc + V(x * .034, .100, .012), (.023, .032, .021), mat='amber', bone=None, op='cut', k=.010))
    Hs.add(Tube([hc + V(x * .055, .02, .12), hc + V(x * .085, .0, .02), hc + V(x * .075, -.05, -.12)], [.018, .022, .03], n=7, mat='flesh', bone='host', k=.02))
Hs.add(Tube([hc + V(.02, -.08, .10), hc + V(.10, -.24, .16), (.16, 1.12, 2.36)], [.03, .035, .06], n=7, mat='flesh', bone=['host', 'body'], k=.03))
Hs.add(Tube([hc + V(-.03, -.08, .09), hc + V(-.12, -.22, .13), (-.20, 1.12, 2.30)], [.026, .032, .06], n=7, mat='flesh', bone=['host', 'body'], k=.03))
HS_, HC_ = 1.32, V(0, .78, 1.72)
Hs.prims = [Scaled(p, HS_, HC_) for p in Hs.prims]
M.add_scene(Hs, 2600, .014, tau=.06, smooth=3, tset=3, uvw=1.8)
for i in range(7):
    for z, sg in ((-.075, -1), (-.150, 1)):
        x = (i - 3) * .0115
        add(horn([(q - HC_) * HS_ + HC_ for q in (hc + V(x, .108 - abs(x) * .5, z - sg * .010), hc + V(x, .110 - abs(x) * .5, z + sg * .022))], [.0082, .004], 'bone', 'host', n=1, k=4, uvw=1.6), ts=3)
for sx in (1,):
    A_ = Scene(skin.MATS)
    a0, a1, a2 = V(.36, 1.02, 2.62), V(.80, 1.42, 2.20), V(.42, 1.92, 2.34)
    bn = ['arm1_r', 'arm2_r']
    for q in (Tube([a0 - V(.12, .12, 0), a0 * .5 + a1 * .5 + V(.05, 0, .03), a1], [.095, .070, .045], n=8, mat='flesh', bone=bn, k=.02),
              Tube([a1, a1 * .5 + a2 * .5 + V(.04, .02, -.02), a2], [.045, .044, .030], n=8, mat={'flesh': .6, 'bone': .4}, bone=bn, k=.02),
              Tube([a0 + V(.02, 0, .04), a0 * .5 + a1 * .5 + V(.06, 0, .07), a1 + V(.02, 0, .02)], [.07, .062, .045], n=9, flat=(1, .6), mat='chitin', bone=bn, k=.01, disp=lames(4, .018, 0, 1, spread=1.5), amp=.025),
              Ell(a2, (.042, .05, .036), mat='chitin', bone='arm2_r', k=.02)):
        A_.add(q, mirror=True)
    M.add_scene(A_, 900, .012, tau=.05, smooth=3, tset=3, uvw=1.3)
    for d in ((.06, .30, .02), (-.05, .32, -.06), (-.14, .22, -.13), (.03, .15, -.20)):
        d = V(d)
        add(horn([a2 - d * .1, a2 + d * .5 + V(0, .02, .05), a2 + d + V(-.03, -.02, -.06)], [.022, .017, .002], CB, 'arm2_r', n=5, k=5, uvw=1.3), True, 3)


def gore(P, n1, n2, n3):
    q = (P - HO) @ HR
    mouth = sstep(.55, .15, np.abs(np.linalg.norm(q - V(0, .95, 0), axis=1) - .2)) * .55
    claws = sstep(1.1, .1, P[:, 2]) * sstep(2.0, 2.4, np.abs(P[:, 0])) * .75
    host = sstep(.55, .1, np.linalg.norm(P - V(0, 1.45, 1.8), axis=1)) * .45
    return sstep(.42, .66, mouth + claws + host + n1 * .5 + n2 * .35)


def paint(c):
    r = skin.parasite_paint(c, SK, glow=.9, gore=gore, tint=lambda P, n: sstep(1.6, .3, P[:, 2] + n * .3) * .8)
    m, P = c['m'], c['P']
    # old amber: deep, smoky, lit from the middle, with dark young curled in it
    fog = sstep(-.35, .40, par(lambda p: fbm(p, 2.6, 3, .55, 301), P))
    am = m['amber']
    r['albedo'] = mix(r['albedo'], r['albedo'] * V(.50, .26, .12), am)
    r['emit'] = r['emit'] * mix(np.ones((len(P), 3), F), V(.85, .52, .22) * (.10 + .62 * fog)[:, None], am)
    r['emit'] = r['emit'] * np.where((c['tset'] == 0) & (am > .05), .42, 1.0)[:, None]          # the four sacs must read first
    dim = 1 - .92 * sstep(.25, .6, m['flesh']) * (am > .05)
    r['emit'] = r['emit'] * dim[:, None]
    # hoods and webs: thin, dark, with the light caught in the veins
    me = m['membrane'] * c['part']
    v = np.maximum(sstep(.78, .95, par(lambda p: ridged(p + fbm(p, 4, 2, .5, 303)[:, None] * .12, 3.2, 2, .5, 305), P)), .5 * sstep(.80, .95, par(lambda p: ridged(p, 9, 1, .5, 307), P)))
    r['albedo'] = mix(r['albedo'], mix(np.tile(col(64, 16, 22), (len(P), 1)), col(22, 6, 12), v), me * .85)
    r['emit'] = r['emit'] + V(1.0, .22, .03) * (.10 * me * (1 - v) * sstep(.9, .1, c['st'][:, 0]))[:, None]
    r['rough'] = np.clip(r['rough'] + .10 * m['chitin'] + .05 * m['flesh'], .08, .95)
    h = r['height']
    r['height'] = lambda p, mm, s_: h(p, mm, s_) * .72
    return r


if __name__ == '__main__':
    M.make(args, paint, size=int(opt.get('size', 2048)), cage=.05, sdf_ao=.20)
    M.armature()
    M.build_objects(emission=float(opt.get('emission', 4)))
    info = {}
    if 'noanim' not in args:
        import brood_anim
        info = brood_anim.build(M, LIMB, NK, HO, HR, ANG, jaw_dir)
    M.export(info)
