"""Warden: the animal's own defence. Ivory petals over milky flesh, light under the skin.
run.sh blender warden.py [size=1024] [geo|tex] [noanim]"""
import os
import sys
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import *
from build import Model, Part, horn, sheet, loft, log
from skin import col

args = sys.argv[sys.argv.index('--') + 1:]
opt = dict(a.split('=', 1) for a in args if '=' in a)
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = ['plate', 'flesh', 'light', 'gland', 'lining']
UP, FW = (0, 0, 1), (0, 1, 0)

J = dict(shoulder=(.36, .40, 1.34), elbow=(.56, .12, .90), wrist=(.52, .47, .42), hoof=(.52, .54, .0),
         hip=(.27, -.60, 1.30), knee=(.47, -.24, .92), hock=(.41, -.76, .47), pad=(.41, -.66, .0))
j = {k: V(v) for k, v in J.items()}
SP = [(0, -.62, 1.36), (0, -.24, 1.44), (0, .12, 1.48), (0, .50, 1.46), (0, .78, 1.52), (0, 1.02, 1.50), (0, 1.20, 1.02)]
TL = [(0, -.70, 1.34), (0, -1.02, 1.28), (0, -1.30, 1.12), (0, -1.50, .90), (0, -1.58, .64)]
B = [('root', None, (0, 0, 0), (0, .3, 0), UP),
     ('pelvis', 'root', SP[0], SP[1], UP), ('spine', 'pelvis', SP[1], SP[2], UP), ('chest', 'spine', SP[2], SP[3], UP),
     ('neck1', 'chest', SP[3], SP[4], UP), ('neck2', 'neck1', SP[4], SP[5], UP), ('head', 'neck2', SP[5], SP[6], FW),
     ('gland', 'spine', (0, -.18, 1.62), (0, -.24, 1.95), FW),
     ('shield', 'chest', (0, .42, 1.62), (0, .46, 2.10), FW), ('sh_top', 'shield', (0, .46, 1.90), (0, .44, 2.60), FW),
     ('sh_front', 'shield', (0, .62, 1.62), (0, .74, 2.10), FW)]
for i in range(4):
    B.append((f'tail{i + 1}', 'pelvis' if i == 0 else f'tail{i}', TL[i], TL[i + 1], UP))
FIL = [(.075, 1.10, 1.30), (.20, 1.24, 1.10), (.30, 1.24, .82), (.34, 1.14, .56), (.35, 1.02, .34)]
for sx, s in ((1, '_r'), (-1, '_l')):
    m = lambda p: (p[0] * sx, p[1], p[2])
    b = lambda n, par, h, t, up=UP: B.append((n + s, par, m(h), m(t), m(up)))
    b('sh_side', 'shield', (.22, .46, 1.72), (.95, .38, 2.02), FW)
    b('sh_low', 'shield', (.24, .55, 1.42), (.80, .55, 1.02), FW)
    b('upleg', 'chest', J['shoulder'], J['elbow'], FW)
    b('foreleg', 'upleg' + s, J['elbow'], J['wrist'], FW)
    b('hoof', 'foreleg' + s, J['wrist'], J['hoof'], FW)
    b('thigh', 'pelvis', J['hip'], J['knee'], FW)
    b('shin', 'thigh' + s, J['knee'], J['hock'], FW)
    b('foot', 'shin' + s, J['hock'], J['pad'], FW)
    for i in range(4):
        b(f'fil{i + 1}', 'head' if i == 0 else f'fil{i}' + s, FIL[i], FIL[i + 1], FW)
M = Model('warden', MATS, B)
M.tau = .06

# --- body: long smooth volumes, like water-worn stone -----------------------------------
S = Scene(MATS)
TR = ['pelvis', 'spine', 'chest']
S.add(Tube([(0, -.74, 1.30), (0, -.45, 1.36), (0, -.10, 1.33), (0, .24, 1.34), (0, .52, 1.42)], [.16, .27, .255, .33, .26], n=12,
           flat=(.94, 1.06), mat='flesh', bone=TR, k=.05))
S.add(Ell((0, .16, 1.14), (.21, .42, .20), rot(8), mat='flesh', bone=['spine', 'chest'], k=.14))
S.add(Tube([(0, .42, 1.46), (0, .72, 1.50), (0, .93, 1.52), (0, 1.03, 1.47)], [.22, .145, .115, .105], n=9, mat='flesh',
           bone=['chest', 'neck1', 'neck2', 'head'], k=.10))
for x, y0, z0, y1, z1, r in ((.10, .36, 1.62, .94, 1.58, .045), (.13, .40, 1.40, .96, 1.47, .042), (.06, .44, 1.28, .98, 1.40, .040)):
    S.add(muscle((x * 1.5, y0, z0), (x * .55, y1, z1), r, (.012, 0, 0), ends=.6, bone=['chest', 'neck1', 'neck2', 'head'], k=.035),
          mirror=True)
# tail
S.add(Tube([(0, -.60, 1.34)] + TL, [.20, .165, .125, .092, .060, .022], n=16, mat='flesh', bone=['pelvis', 'tail1', 'tail2', 'tail3', 'tail4'],
           k=.08))
# front leg
S.add(Tube([(.24, .36, 1.42), j['shoulder'], j['elbow']], [.20, .205, .115], n=9, mat='flesh', bone=['chest', 'upleg_r', 'foreleg_r'], k=.10),
      mirror=True)
S.add(muscle((.30, .50, 1.36), (.555, .24, .84), .085, (.03, .06, .0), ends=.35, bone=['upleg_r', 'foreleg_r'], k=.05), mirror=True)
S.add(muscle((.34, .16, 1.38), (.575, .03, .90), .085, (.03, -.06, .0), ends=.35, bone=['upleg_r', 'foreleg_r'], k=.05), mirror=True)
S.add(Tube([j['elbow'], j['elbow'] * .5 + j['wrist'] * .5 + V(.008, .015, .01), j['wrist']], [.108, .080, .066], n=8, mat='flesh',
           bone=['upleg_r', 'foreleg_r', 'hoof_r'], k=.05), mirror=True)
S.add(muscle(j['elbow'] + V(0, .07, .0), j['wrist'] + V(0, .035, .06), .058, (0, .03, .02), ends=.3, bone='foreleg_r', k=.04, peak=.35),
      mirror=True)
S.add(muscle(j['elbow'] + V(0, -.05, -.06), j['wrist'] + V(0, -.045, .02), .048, (0, -.02, -.04), ends=.3, bone='foreleg_r', k=.03,
             peak=.35), mirror=True)
S.add(Tube([j['wrist'], (.52, .485, .22), (.52, .50, .05)], [.066, .054, .060], n=7, mat='flesh', bone=['foreleg_r', 'hoof_r'], k=.05),
      mirror=True)
# hind leg
S.add(Tube([(.17, -.56, 1.36), j['hip'], j['knee']], [.17, .20, .112], n=9, mat='flesh', bone=['pelvis', 'thigh_r', 'shin_r'], k=.10),
      mirror=True)
S.add(muscle((.24, -.42, 1.42), (.47, -.16, .97), .085, (.05, .07, .03), ends=.3, bone=['pelvis', 'thigh_r'], k=.05), mirror=True)
S.add(muscle((.22, -.78, 1.32), (.46, -.34, .86), .085, (.05, -.06, -.05), ends=.3, bone=['pelvis', 'thigh_r'], k=.05), mirror=True)
S.add(Tube([j['knee'], j['knee'] * .5 + j['hock'] * .5 + V(0, .01, .01), j['hock']], [.108, .074, .060], n=8, mat='flesh',
           bone=['thigh_r', 'shin_r', 'foot_r'], k=.05), mirror=True)
S.add(muscle(j['knee'] + V(0, -.06, -.02), j['hock'] + V(0, -.045, .05), .056, (0, -.03, -.05), ends=.25, bone='shin_r', k=.03, peak=.3),
      mirror=True)
S.add(Tube([j['hock'], (.41, -.735, .24), (.41, -.69, .05)], [.058, .048, .055], n=7, mat='flesh', bone=['shin_r', 'foot_r'], k=.05),
      mirror=True)
S.add(Ell(j['hock'] + V(0, -.035, .01), (.04, .05, .06), rot(15), mat='flesh', bone='foot_r', k=.05), mirror=True)
# light organs: a chain of soft swellings down flank and limb
for p, r, bn in (((.262, .02, 1.30), .034, 'spine'), ((.268, -.12, 1.32), .029, 'spine'), ((.275, -.26, 1.33), .024, 'pelvis'),
                 ((.10, 0.86, 1.56), .017, 'neck2'), ((.125, .76, 1.555), .020, 'neck1'), ((.148, .66, 1.555), .023, 'neck1'),
                 ((.645, .09, .86), .022, 'foreleg_r'), ((.632, .19, .755), .019, 'foreleg_r'), ((.612, .29, .65), .016, 'foreleg_r'),
                 ((.548, -.33, .83), .021, 'shin_r'), ((.528, -.44, .74), .018, 'shin_r'), ((.505, -.55, .65), .015, 'shin_r')):
    S.add(Ell(p, (r * .8, r * 1.35, r), rot(-35 if p[2] < 1 else 0), mat='light', bone=bn, k=.022), mirror=True)
# plated greaves and segmented tail
S.add(Tube([(.52, .34, 1.27), (.62, .20, 1.08), (.62, .10, .93)], [.115, .125, .075], n=12, flat=(1.0, .55), up=(1, 0, .3), mat='plate',
           bone='upleg_r', k=.012, disp=lames(4, .018, 0, 1, spread=1.5), amp=.024), mirror=True)
S.add(Tube([(.57, .20, .87), (.545, .37, .66), (.528, .50, .47)], [.080, .072, .050], n=12, flat=(1.0, .7), up=(.35, 1, .5), mat='plate',
           bone='foreleg_r', k=.010, disp=lames(4, .013, 0, 1, spread=1.5), amp=.018), mirror=True)
S.add(Tube([(.40, -.50, 1.28), (.545, -.32, 1.10), (.545, -.19, .95)], [.115, .115, .070], n=12, flat=(1.0, .5), up=(1, .1, .2), mat='plate',
           bone='thigh_r', k=.012, disp=lames(4, .018, 0, 1, spread=1.5), amp=.024), mirror=True)
S.add(Tube([(.47, -.24, .85), (.445, -.48, .67), (.42, -.665, .52)], [.066, .060, .044], n=12, flat=(1.0, .7), up=(.3, 1, .8), mat='plate',
           bone='shin_r', k=.010, disp=lames(4, .012, 0, 1, spread=1.5), amp=.016), mirror=True)
S.add(Tube([(0, -.58, 1.50), (0, -.76, 1.475), (0, -1.04, 1.38), (0, -1.33, 1.19), (0, -1.545, .93), (0, -1.60, .66)],
           [.15, .145, .115, .082, .054, .018], n=22, flat=(1.12, .5), mat='plate', bone=['pelvis', 'tail1', 'tail2', 'tail3', 'tail4'], k=.010,
           disp=lames(9, .020, 0, 1, spread=1.55), amp=.028))
S.warp = lambda P, M_: noise(P, 6, 1) * .0035 + noise(P, 17, 2) * .0010
M.add_scene(S, int(opt.get('tris', 7000)), .012, tau=.05, smooth=8)

# head: a calm mask, no mouth, no eyes, a double row of dim lights
HD = Scene(MATS)
HD.add(Tube([(0, .99, 1.55), (0, 1.12, 1.46), (0, 1.20, 1.28), (0, 1.215, 1.08), (0, 1.17, .92)], [.085, .125, .118, .080, .028], n=12,
            flat=(.95, .72), up=(0, 1, .4), mat='plate', bone='head', k=.02))
HD.add(Tube([(0, 1.03, 1.50), (0, 1.08, 1.32), (0, 1.09, 1.10)], [.10, .095, .045], n=8, mat='flesh', bone='head', k=.03))
HD.add(Tube([(0, 1.06, 1.63), (0, 1.215, 1.50), (0, 1.29, 1.28), (0, 1.27, 1.06), (0, 1.19, .90)], [.022, .026, .022, .016, .008], n=12,
            mat='plate', bone='head', k=.05))
HD.add(Tube([(.05, 1.07, 1.61), (.105, 1.19, 1.48), (.095, 1.255, 1.27), (.05, 1.235, 1.05)], [.014, .020, .016, .008], n=10, mat='plate',
            bone='head', k=.03), mirror=True)
for i, (y, z, x, r) in enumerate(((1.222, 1.445, .062, .0190), (1.254, 1.345, .064, .0170), (1.268, 1.250, .057, .0145), (1.263, 1.165, .047, .012), (1.247, 1.090, .036, .0095))):
    HD.add(Ell((x, y - .004, z), (r * .85, r, r * 1.25), rot(-10), mat='light', bone='head', op='cut', k=.012), mirror=True)
    HD.add(Ell((x, y - .012, z), (r * .75, r * .8, r * 1.1), rot(-10), mat='light', bone='head', k=.006), mirror=True)
for i in range(6):
    z = 1.43 - i * .085
    HD.add(Tube([(.018, float(np.interp(z, [.95, 1.1, 1.3, 1.5], [1.235, 1.285, 1.31, 1.235])), z + .015), (.075, float(np.interp(z, [.95, 1.1, 1.3, 1.5], [1.20, 1.245, 1.255, 1.17])), z - .010),
                 (.128, float(np.interp(z, [.95, 1.1, 1.3, 1.5], [1.13, 1.16, 1.16, 1.09])), z - .055)], [.004, .0065, .004], n=6, mat=None, op='cut', k=.010), mirror=True)
HD.warp = lambda P, M_: noise(P, 13, 5) * .002
M.add_scene(HD, 1700, .0065, smooth=1, uvw=1.5)

# glands: a clutch of lit sacs behind the shield
GL = Scene(MATS)
rng = np.random.default_rng(3)
for x, y, z, r in ((0, -.10, 1.74, .135), (.145, -.20, 1.67, .115), (-.145, -.20, 1.67, .115), (0, -.33, 1.70, .125), (.105, -.42, 1.64, .092),
                   (-.105, -.42, 1.64, .092), (.215, -.05, 1.60, .085), (-.215, -.05, 1.60, .085), (0, -.55, 1.60, .075)):
    GL.add(Ell((x, y, z), (r, r * 1.02, r * 1.22), rot(rng.uniform(-15, 5), x * 90, 0), mat='gland', bone='gland', k=.028))
GL.add(Tube([(0, .02, 1.62), (0, -.30, 1.58), (0, -.62, 1.53)], [.08, .13, .06], n=6, flat=(1.7, .6), mat='flesh', bone=['spine', 'pelvis'], k=.03))
GL.warp = lambda P, M_: noise(P, 12, 9) * .006
M.add_scene(GL, 1800, .010, obj='glands', tau=.03, smooth=2)


# --- petals ---------------------------------------------------------------------------------
def petal(base, d, n, L, W, bone, curl=-.5, cup=.45, th=.022, nu=11, nv=7, tip=2.4, foot=.45, seed=0, blunt=.985, **kw):
    """Leaf-shaped plate: grows along d, faces n, bends towards n by `curl` radians, convex across."""
    d = unit(d)
    n = unit(V(n) - d * float(V(n) @ d))
    x = np.cross(d, n)
    rg = np.random.default_rng(seed)
    f1, f2 = rg.uniform(0, 6, 2)
    G = np.zeros((nu, nv, 3), F)
    T = np.zeros((nu, nv), F)
    for i, u in enumerate(np.linspace(0, 1, nu)):
        a = curl * u
        al = L * (np.sin(a) / curl if abs(curl) > 1e-3 else u)
        out = L * ((1 - np.cos(a)) / curl if abs(curl) > 1e-3 else 0)
        w = W * (foot + (1 - foot) * sstep(0, .5, u)) * max(1 - blunt * u ** tip, 0) ** .5
        nn = n * np.cos(a) - d * np.sin(a)
        for k, v in enumerate(np.linspace(-1, 1, nv)):
            wob = 1 + (.045 * np.sin(u * 9 + f1 + (v > 0)) + rg.uniform(-.055, .045)) * abs(v)
            G[i, k] = V(base) + d * al + n * out + x * w * v * wob - nn * cup * w * v * v + nn * .010 * np.sin(u * 7 + f2)
            T[i, k] = 0 if i in (0, nu - 1) or k in (0, nv - 1) else th * (1 - .7 * v * v) * (1 - .6 * u)
    return sheet(G[:, ::-1], T, 'plate', bone, mat2='lining', **kw)


def both(*a, **k):
    M.add_part(*petal(*a, **k), mirror=True)


# rear tier: tall, wide scutes leaning back over the glands
big = dict(foot=.55, tip=2.7, nu=11, nv=7)
M.add_part(*petal((0, .44, 1.58), (0, -.10, 1), (0, 1, .1), 1.10, .33, 'sh_top', curl=-0.81, seed=1, **big))
both((.15, .43, 1.56), (.36, -.18, 1), (.18, 1, .1), 1.03, .33, 'sh_top', curl=-0.86, seed=2, **big)
both((.24, .42, 1.52), (.86, -.32, .88), (.32, 1, .1), 1.00, .325, 'sh_side_r', curl=-0.96, seed=3, **big)
both((.29, .41, 1.45), (1, -.42, .36), (.40, 1, .1), .95, .31, 'sh_side_r', curl=-1.07, seed=4, **big)
both((.30, .43, 1.36), (1, -.46, -.18), (.42, 1, .1), .82, .285, 'sh_side_r', curl=-1.10, seed=5, **big)
# middle tier
both((.10, .61, 1.55), (.20, .0, 1), (.10, 1, .0), .80, .265, 'sh_front', curl=-0.81, seed=6, **big)
both((.19, .59, 1.49), (.70, -.06, .80), (.26, 1, .0), .77, .265, 'sh_front', curl=-0.91, seed=7, **big)
both((.23, .58, 1.40), (1, -.10, .18), (.36, 1, .0), .71, .25, 'sh_low_r', curl=-1.04, seed=8, **big)
both((.22, .58, 1.31), (.92, -.06, -.46), (.34, 1, .0), .68, .235, 'sh_low_r', curl=-1.01, seed=9, **big)
both((.15, .59, 1.24), (.42, -.02, -.90), (.20, 1, .1), .66, .215, 'sh_low_r', curl=-0.81, seed=10, **big)
# collar
mid = dict(foot=.6, tip=2.8, nu=8, nv=7)
both((.06, .74, 1.60), (.20, .16, 1), (.06, 1, -.1), .48, .165, 'neck1', curl=-.65, seed=11, **mid)
both((.13, .72, 1.53), (.80, .10, .58), (.32, 1, 0), .45, .16, 'neck1', curl=-.75, seed=12, **mid)
both((.14, .72, 1.43), (.95, .06, -.25), (.42, 1, 0), .43, .15, 'neck1', curl=-.75, seed=13, **mid)
both((.07, .73, 1.35), (.36, .05, -1), (.15, 1, .1), .46, .14, 'neck1', curl=-.6, seed=14, **mid)
# crown behind the mask
M.add_part(*petal((0, 1.045, 1.60), (0, -.30, 1), (0, 1, .3), .40, .075, 'head', curl=-.7, nu=8, seed=15))
both((.05, 1.03, 1.585), (.42, -.40, .9), (.2, 1, .3), .34, .065, 'head', curl=-.7, nu=8, seed=16)
both((.085, 1.03, 1.54), (.85, -.45, .45), (.4, 1, .3), .27, .055, 'head', curl=-.7, nu=7, seed=17)
# flank ribs, overlapping backwards over the barrel, open round the glands
for i in range(5):
    y = .20 - i * .185
    r = .40 - .022 * i
    both((r * .60, y + .10, 1.60 - .015 * i), (.78, -.38, -1), (1, .1, .62), .62 - .05 * i, .150 - .008 * i,
         'chest' if i == 0 else 'spine' if i < 3 else 'pelvis', curl=-1.05, cup=.30, nu=9, seed=20 + i)
# hip and shoulder caps, hooves
both((.30, .34, 1.56), (.72, -.12, -1), (1, .15, .7), .50, .20, 'upleg_r', curl=-.8, cup=.3, nu=8, seed=30)
both((.22, -.50, 1.53), (.72, -.05, -1), (1, .0, .75), .46, .18, 'thigh_r', curl=-.8, cup=.3, nu=8, seed=31)
for (hx, hy), bn, s_ in (((.52, .50), 'hoof_r', 1.0), ((.41, -.695), 'foot_r', .90)):
    for tier, (z0, L, W, r0, n_) in enumerate(((.315, .25, .070, .060, 5), (.205, .215, .078, .058, 6))):
        for i in range(n_):
            a_ = 2 * np.pi * (i + (.5 if tier else 0)) / n_
            o = V(np.sin(a_), np.cos(a_), 0)
            both(V(hx, hy, z0 * s_) + o * r0 * s_, o * .50 + V(0, 0, -1), o + V(0, 0, .5), L * s_, W * s_, bn, curl=-.62, cup=.55,
                 th=.014, nu=6, nv=5, foot=.75, tip=4, blunt=.9, seed=60 + tier * 8 + i)
# long feelers either side of the mask, a fringe beneath it
M.add_part(horn([V(.06, 1.08, 1.36)] + [V(p) for p in FIL], [.026, .021, .016, .012, .009, .005], lambda v, st: {
    'flesh': 1 - sstep(.55, .95, st[:, 0]), 'light': sstep(.55, .95, st[:, 0])}, ['head', 'fil1_r', 'fil2_r', 'fil3_r', 'fil4_r'], n=16, k=6), mirror=True)
for i in range(7):
    x = (i - 3) * .021
    y = 1.115 + .012 * abs(i - 3)
    M.add_part(horn([(x, y, 1.12), (x * 1.25, y - .035, .98), (x * 1.1, y + .01, .84 + .012 * abs(i - 3))], [.008, .0062, .002],
                    lambda v, st: {'flesh': 1 - sstep(.5, 1, st[:, 0]), 'light': sstep(.5, 1, st[:, 0])}, 'head', n=6, k=5))
# spines of light between the plates down the back
for i in range(6):
    y = -.62 - i * .16
    z = float(np.interp(-y, [.6, 1.02, 1.30, 1.55], [1.55, 1.40, 1.22, .92]))
    M.add_part(*petal((0, y + .05, z), (0, -1, .75 - i * .22), (0, .7, 1), .24 - i * .022, .055 - .005 * i,
                      ['pelvis', 'tail1', 'tail1', 'tail2', 'tail3', 'tail3'][i], curl=.5, nu=6, nv=5, seed=40 + i))


for i in range(5):
    a_ = 2 * np.pi * i / 5
    o = V(np.sin(a_), np.cos(a_) * .9, .15)
    M.add_part(*petal(V(0, -1.575, .70) + o * .022, o * .55 + V(0, -.12, -1), o + V(0, 0, .5), .30, .062, 'tail4', curl=-.9, cup=.5, th=.012,
                      nu=7, nv=5, seed=80 + i))

# --- surface ------------------------------------------------------------------------------------
def leafveins(s, w):
    """Vessels fanning out from the root of a scute and forking, 0..1."""
    x = (s[:, 1] - .5) * 2 + w * .16
    r = s[:, 0]
    out = np.zeros(len(s), F)
    for n, r0, r1, g in ((2.5, -.1, .55, 1.0), (5.0, .30, .85, .75), (10.0, .62, 1.05, .5)):
        k = np.abs((x * n + .5) % 1 - .5) / n
        out = np.maximum(out, np.exp(-(k / (.020 + .010 * (1 - r))) ** 2) * g * sstep(r0, r0 + .2, r) * sstep(r1 + .15, r1 - .1, r))
    return out


def terrace(s, w):
    """Growth steps following the outline of a scute: phase within a step and distance from the root."""
    x = (s[:, 1] - .5) * 2
    q = s[:, 0] * (1 + .30 * x * x) + .10 * x * x + w * .035
    return (q * 8.5) % 1, q


def height(P, M_, st):
    out = np.zeros(len(P), F)
    pl, fl, li, gl, ln = (M_[:, i] for i in range(5))
    m = pl > .02
    if m.any():
        Q, s = P[m], st[m]
        w = fbm(Q, 6, 2, .5, 3)
        sheetish = (s[:, 0] > 0) | (s[:, 1] > 0)
        # growth lines across the leaf, fine ribs along it
        ph, q = terrace(s, w + .5 * fbm(Q, 24, 2, .5, 4))
        step = sstep(0, .86, ph) * (1 - sstep(.90, 1.0, ph))
        fine_ = np.cos(q * 8.5 * 2 * np.pi * 5) * .00045
        ribs = np.cos((s[:, 1] - .5) * 150 + w * 5)
        mid = np.exp(-((s[:, 1] - .5) / .05) ** 2)
        a = (step * .0062 * sstep(.04, .3, s[:, 0]) + fine_ + ribs * .0005 * sstep(0, .2, s[:, 0]) + mid * .0065 * (1 - .6 * s[:, 0])
             + leafveins(s, w) * .0016 + fbm(Q, 12, 3, .55, 8) * .0050) * sheetish
        z = np.abs((fbm(Q, 9, 2, .5, 7) * 7) % 1 - .5) * 2
        a += sstep(.0, .5, z) * .0010 * ~sheetish
        a += fbm(Q, 40, 3, .5, 5) * .0009 - sstep(.90, .99, ridged(Q, 7, 2, .5, 6)) * .0018
        out[m] += pl[m] * a
    m = ln > .02
    if m.any():
        Q, s = P[m], st[m]
        w = fbm(Q, 6, 2, .5, 3)
        out[m] += ln[m] * (leafveins(s, w) * .0040 + fbm(Q, 30, 3, .5, 9) * .0010)
    m = fl + li > .02
    if m.any():
        Q = P[m]
        out[m] += (fl[m] + li[m]) * (fbm(Q, 22, 3, .5, 11) * .0028 + sstep(.80, .97, ridged(Q, 8, 2, .5, 12)) * .0040
                                     + ridged(Q * V(1, .4, .5), 60, 2, .5, 13) * .0009)
    m = gl > .02
    if m.any():
        Q = P[m]
        out[m] += gl[m] * (sstep(.72, .95, ridged(Q, 11, 3, .6, 21)) * .0035 + fbm(Q, 30, 2, .5, 22) * .0012)
    return out


GC = V(0, -.2, 1.68)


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

    # ivory: horn-brown and blue-grey at the root, bone at the heart, thinning to a pearly rim
    w3 = par(lambda p: fbm(p, 6, 2, .5, 3), P)
    u = np.where(part, st[:, 0], .55)
    lv = leafveins(st, w3) * part
    a = mix(np.tile(col(74, 102, 126), (n, 1)), col(184, 176, 158), sstep(.02, .55, u + .25 * n1))
    a = mix(a, col(236, 230, 216), sstep(.30, .85, u + .3 * n2))
    a = mix(a, col(206, 184, 158), sstep(.05, .6, n1) * .45)
    crack = par(lambda p: ridged(p, 7, 2, .5, 6), P)
    a = mix(a, col(112, 98, 92), sstep(.90, .995, crack) * .5)
    ph, q = terrace(st, w3 + .5 * par(lambda p: fbm(p, 24, 2, .5, 4), P))
    line = 1 - np.maximum(sstep(.80, .92, ph) * (1 - sstep(.96, 1.0, ph)), sstep(.10, 0, ph) * .8)
    shade = np.sin(c['lab'] * 12.9898) * 43758.5453 % 1
    a = a * mix(np.ones((n, 3), F), np.tile(V(.80, .84, .90), (n, 1)), shade * part)
    a = mix(a, col(238, 232, 220), sstep(.45, .85, ph) * .45 * part * sstep(.1, .4, u))      # worn lip of every step
    a = mix(a, col(104, 96, 92), (1 - line) * .60 * part * sstep(.06, .3, u))
    a = mix(a, col(122, 128, 134), sstep(.1, .6, n2) * sstep(.0, .5, n1) * .5)
    a = mix(a, col(140, 160, 176), lv * .45)
    a = mix(a, col(158, 196, 214), sstep(.78, 1.0, edge) * .75)
    a = mix(a, col(92, 106, 122), np.clip(1.1 - cav, 0, 1) * .8)
    w = m['plate']
    al += a * w[:, None]
    ro += (.30 + .14 * n2 + .06 * n3 + .16 * (1 - line) * part - .08 * shade * part) * w
    thin = sstep(.84, 1.0, edge) * .045 + sstep(.40, .0, st[:, 0]) * part * .05 + lv * sstep(.95, .1, st[:, 0]) * .10 \
        + (~part) * sstep(.75, .35, cav) * .06
    em += cy * (w * np.clip(thin, 0, 1))[:, None]

    # inner faces: thin and backlit, a net of lit veins
    net2 = par(lambda p: ridged(p, 20, 2, .5, 35), P)
    a = mix(np.tile(col(120, 138, 150), (n, 1)), col(172, 170, 158), sstep(.1, .9, st[:, 0] + .2 * n1))
    a = mix(a, col(186, 200, 204), lv * .5)
    w = m['lining']
    al += a * w[:, None]
    ro += (.32 + .12 * n2) * w
    em += (mix(np.tile(deep, (n, 1)), cy, sstep(.3, 1, lv)) * (w * (.025 + .15 * lv * sstep(1.15, .1, st[:, 0])
           + .07 * sstep(.82, .97, net2) + .05 * sstep(.8, 1, edge)))[:, None])

    # milky flesh: blue shadows, light running in branching channels
    ch = par(lambda p: ridged(p + fbm(p, 5, 2, .5, 31)[:, None] * .05, 5.5, 3, .5, 32), P)
    fine = par(lambda p: ridged(p + fbm(p, 9, 2, .5, 33)[:, None] * .03, 17, 2, .5, 34), P)
    a = mix(np.tile(col(158, 166, 170), (n, 1)), col(108, 126, 146), sstep(-.3, .5, n1))
    a = mix(a, col(168, 162, 158), sstep(.1, .6, n2) * .5)
    a = mix(a, col(44, 62, 92), np.clip(1.08 - cav, 0, 1) * .85)
    w = m['flesh']
    al += a * w[:, None]
    ro += (.36 + .12 * n2 + .05 * n3) * w
    vein = sstep(.80, .97, ch) + .35 * sstep(.86, .98, fine) + .16 * sstep(.45, .85, ch)
    em += (mix(np.tile(deep, (n, 1)), cy, sstep(.2, .9, vein)) * (w * vein * .24 * (.55 + .8 * n1))[:, None])

    # light organs
    w = m['light']
    al += col(130, 190, 214) * w[:, None]
    ro += .2 * w
    em += V(.22, .80, 1.0) * (w * (.55 + .3 * n2) * (.4 + .6 * cav))[:, None]

    # glands: brighter within, dark net over
    net = par(lambda p: ridged(p, 11, 3, .6, 21), P)
    w = m['gland']
    core = np.clip(.62 + .5 * n1 + .5 * n2, .15, 1.1) * (.30 + .70 * cav)
    al += mix(np.tile(col(120, 196, 214), (n, 1)), col(58, 84, 110), sstep(.68, .93, net)) * w[:, None]
    ro += (.14 + .08 * n2) * w
    em += (mix(np.tile(V(.02, .26, .85), (n, 1)), V(.16, .72, 1.0), sstep(.45, 1.05, core)) * (w * core * .55 * (1 - .8 * sstep(.68, .92, net)))[:, None])
    al = al * (.40 + .60 * np.clip(ao * 1.25, 0, 1))[:, None]
    return dict(albedo=al, rough=np.clip(ro, .08, .95), metal=np.zeros(n, F), emit=np.clip(em, 0, 1), height=height)


if __name__ == '__main__':
    M.make(args, paint, size=int(opt.get('size', 2048)), cage=.025, sdf_ao=.10)
    M.armature()
    # second uv: x is how far a pulse from the glands has travelled, for an animated glow
    M.uv2 = np.stack([np.linalg.norm(M.v - GC, axis=1) / 3.0, np.zeros(len(M.v))], 1)
    M.build_objects(emission=float(opt.get('emission', 3)))
    info = {}
    if 'noanim' not in args:
        import warden_anim
        info = warden_anim.make(M)
    M.export(info)
