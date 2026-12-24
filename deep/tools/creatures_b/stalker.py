"""Stalker: starved, eyeless, hunts by sound. run.sh blender stalker.py [size=1024] [noanim]"""
import os
import sys
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import *
from build import Model, Part, horn, sheet, loft, log
import skin

args = sys.argv[sys.argv.index('--') + 1:]
opt = dict(a.split('=', 1) for a in args if '=' in a)
bpy.ops.wm.read_factory_settings(use_empty=True)

UP, FW = (0, 0, 1), (0, 1, 0)
# --- skeleton (right side; the left is mirrored) ----------------------------------
J = dict(
    hip=(.125, -.50, 1.00), knee=(.27, -.20, .66), hock=(.235, -.68, .375), ball=(.25, -.53, .065), toe=(.265, -.28, .012),
    scap=(.06, .10, 1.32), shoulder=(.20, .36, 1.13), elbow=(.38, .08, .74), wrist=(.335, .42, .285), knuck=(.34, .555, .165))
FING = dict(  # knuckle, middle, last joint, tip
    a=((.285, .545, .165), (.222, .735, .235), (.200, .865, .125), (.188, .965, .005)),
    b=((.340, .570, .165), (.345, .795, .255), (.352, .940, .130), (.356, 1.055, .005)),
    c=((.392, .545, .160), (.488, .715, .230), (.548, .825, .120), (.585, .915, .005)),
    d=((.290, .430, .235), (.185, .465, .185), (.135, .520, .095), (.105, .590, .005)))
SP = [(0, -.52, 1.02), (0, -.36, 1.12), (0, -.12, 1.22), (0, .12, 1.255), (0, .38, 1.17), (0, .58, 1.12), (0, .78, 1.19),
      (0, 1.34, 1.15)]
B = [('root', None, (0, 0, 0), (0, .25, 0), UP),
     ('pelvis', 'root', SP[0], SP[1], UP), ('spine1', 'pelvis', SP[1], SP[2], UP), ('spine2', 'spine1', SP[2], SP[3], UP),
     ('chest', 'spine2', SP[3], SP[4], UP), ('neck1', 'chest', SP[4], SP[5], UP), ('neck2', 'neck1', SP[5], SP[6], UP),
     ('head', 'neck2', SP[6], SP[7], UP), ('jaw', 'head', (0, .84, 1.125), (0, 1.22, 1.055), UP),
     ('gut', 'spine2', (0, .06, 1.10), (0, .0, .97), FW),
     ('tail1', 'pelvis', (0, -.56, 1.0), (0, -.78, .94), UP), ('tail2', 'tail1', (0, -.78, .94), (0, -1.0, .82), UP),
     ('tail3', 'tail2', (0, -1.0, .82), (0, -1.22, .74), UP)]
for sx, s in ((1, '_r'), (-1, '_l')):
    m = lambda p: (p[0] * sx, p[1], p[2])
    b = lambda n, par, h, t, up=UP: B.append((n + s, par if par in ('head', 'chest', 'pelvis') else par + s, m(h), m(t), m(up)))
    b('podu', 'head', (.035, .82, 1.235), (.075, 1.08, 1.27), (.7, 0, .7))
    b('podu2', 'podu', (.075, 1.08, 1.27), (.02, 1.40, 1.18), (.7, 0, .7))
    b('podd', 'head', (.04, .82, 1.165), (.08, 1.08, 1.12), (.8, 0, -.6))
    b('podd2', 'podd', (.08, 1.08, 1.12), (.02, 1.38, 1.13), (.8, 0, -.6))
    b('scap', 'chest', J['scap'], J['shoulder'])
    b('uparm', 'scap', J['shoulder'], J['elbow'], FW)
    b('forearm', 'uparm', J['elbow'], J['wrist'], FW)
    b('hand', 'forearm', J['wrist'], J['knuck'])
    for f, q in FING.items():
        b('f' + f + '1', 'hand', q[0], q[1])
        b('f' + f + '2', 'f' + f + '1', q[1], q[3])
    b('thigh', 'pelvis', J['hip'], J['knee'], FW)
    b('shin', 'thigh', J['knee'], J['hock'], FW)
    b('foot', 'shin', J['hock'], J['ball'], FW)
    b('toe', 'foot', J['ball'], J['toe'])
HS, HC = 1.24, V(0, .80, 1.19)
big = lambda p: tuple(float(x) for x in (V(p) - HC) * HS + HC)
B = [(n, p, big(h), big(t), u) if n.startswith(('pod', 'jaw')) else (n, p, h, big(t), u) if n == 'head' else (n, p, h, t, u)
     for n, p, h, t, u in B]
M = Model('stalker', skin.MATS, B)


def head(*prims):
    return [Scaled(p, HS, HC) for p in prims]


def headpart(*parts):
    for p in parts:
        p.v = (p.v - HC) * HS + HC
        p.uv = p.uv * HS
        if callable(p.bone):
            p.bone = lambda P, f=p.bone: f((P - HC) / HS + HC)
    return parts


j = {k: V(v) for k, v in J.items()}

# --- body -----------------------------------------------------------------------------
S = Scene(skin.MATS)
SPINE = ['pelvis', 'spine1', 'spine2', 'chest']
NECK = ['chest', 'neck1', 'neck2', 'head']
rng = np.random.default_rng(4)

# soft core of the trunk, kept well inside the ribs
S.add(Tube([(0, -.58, .985), (0, -.42, 1.06), (0, -.2, 1.13), (0, .0, 1.16)], [.055, .072, .056, .05], n=8,
           mat='flesh', bone=SPINE, flat=(1.0, 1.1)))
S.add(Ell((0, .20, 1.09), (.095, .25, .125), rot(-14), mat='gum', bone=SPINE + ['neck1'], k=.05))
S.add(Ell((0, -.49, .985), (.10, .12, .075), rot(28), mat='flesh', bone='pelvis', k=.05))
# hanging gut with light in it
for x, y, z, r in ((.0, .02, 1.03, .068), (.045, -.10, 1.045, .046), (-.04, -.07, 1.01, .05), (.012, -.19, 1.055, .042),
                   (-.035, .10, .985, .05), (.05, .11, .99, .043)):
    S.add(Ell((x, y, z), (r, r * 1.15, r), mat='amber', bone='gut', k=.016))
S.add(Tube([(.03, .16, .93), (.05, .0, .965), (.045, -.16, 1.0), (.06, -.36, .985)], [.012, .017, .015, .01],
           mat='flesh', bone=SPINE, k=.02), mirror=True)
# ribs
N = 9
for i in range(N):
    u = i / (N - 1)
    y = .36 - u * .46
    top = V(0.0, y + .015, np.interp(y, [-.12, .12, .38], [1.215, 1.245, 1.175]))
    wide = [.105, .135, .155, .165, .165, .158, .145, .128, .105][i]
    low = [1.0, .955, .915, .89, .885, .905, .945, .985, 1.03][i]
    back = -.05 - .05 * u
    free = i >= 6                 # floating ribs end in the open
    xe = .012 if not free else [.05, .075, .085][i - 6]
    pts = [top, top + V(wide * .62, back * .3, -.005), (wide, y + back * .8, top[2] - .12 - .02 * u),
           (wide * .86, y + back, low + .055), (xe, y + back + .07 * (1 - u), low)]
    S.add(Tube(pts, [.012, .0135, .0125, .0115, .010 if not free else .006], n=13, mat={'flesh': .35, 'bone': .65},
               bone=['spine1', 'spine2', 'chest'], k=.014, up=FW, flat=(1.35, .85)), mirror=True)
S.add(Tube([(0, .40, 1.03), (0, .27, .915), (0, .10, .875), (0, -.02, .90)], [.02, .021, .018, .008], mat='chitin',
           bone=['chest', 'spine2'], k=.02, disp=lames(6, .008, back=False), amp=.01))
# backbone knuckles
for i in range(17):
    y = -.56 + i * .062
    z = np.interp(y, [-.56, -.36, -.12, .12, .38, .5], [1.03, 1.155, 1.255, 1.29, 1.21, 1.165])
    S.add(Ell((0, y, z), (.024, .021, .032), rot(-18), mat='chitin', bone=SPINE + ['neck1'], k=.014))
# dorsal armour: overlapping saddles
S.add(Tube([(0, -.60, 1.0), (0, -.40, 1.115), (0, -.12, 1.225), (0, .13, 1.255), (0, .36, 1.19), (0, .50, 1.14)],
           [.066, .086, .092, .122, .122, .062], n=12, flat=(1.18, .60), mat='chitin', bone=SPINE + ['neck1'], k=.012,
           disp=lames(11, .017, 0, 1, spread=1.45), amp=.02))
# neck: cords over a ringed windpipe
S.add(Tube([(0, .34, 1.13), (0, .56, 1.095), (0, .80, 1.18)], [.068, .046, .052], n=10, mat='flesh', bone=NECK, k=.03))
S.add(Tube([(0, .36, 1.05), (0, .55, 1.035), (0, .76, 1.115)], [.024, .021, .024], n=10, mat='gum', bone=NECK, k=.012,
           disp=lambda t, th, P: .0045 * np.sin(t * 95), amp=.006))
for x, dz, a in ((.055, -.03, .1), (.062, .035, .0), (.03, -.055, .14)):
    S.add(muscle((x * .6, .80, 1.17 + dz * .6), (x * 1.8, .30 + a * .3, 1.10 + dz * 1.4), .019, (.008, 0, -.012), ends=.45,
                 bone=NECK, k=.012), mirror=True)
S.add(Tube([(0, .42, 1.175), (0, .57, 1.135), (0, .72, 1.18), (0, .82, 1.225)], [.052, .042, .044, .04], n=10,
           flat=(1.05, .72), mat='chitin', bone=NECK, k=.010, disp=lames(6, .012, 0, 1, spread=1.5), amp=.015))

# skull: narrow wedge that lives inside the pod
S.add(*head(Tube([(0, .76, 1.19), (0, .92, 1.205), (0, 1.08, 1.18), (0, 1.22, 1.145)], [.056, .062, .042, .017], n=10, mat='gum',
           bone='head', k=.02, flat=(.85, 1.0), detail=.5)))
S.add(*head(Tube([(0, .80, 1.25), (0, .94, 1.275), (0, 1.08, 1.235), (0, 1.235, 1.155)], [.02, .018, .012, .008], n=8, mat={'bone': .8, 'flesh': .2},
           bone='head', k=.016, detail=.5)))
S.add(*head(Tube([(.03, .84, 1.20), (.052, .95, 1.215), (.034, 1.08, 1.185), (.008, 1.22, 1.145)], [.016, .017, .012, .006], n=8,
           mat='bone', bone='head', k=.014, detail=.5)), mirror=True)
S.add(*head(Ell((.036, .955, 1.18), (.022, .05, .017), rot(-8, 0, -8), mat='amber', bone='head', k=.012, detail=.5)), mirror=True)
S.add(*head(Tube([(0, .90, 1.142), (0, 1.02, 1.135), (0, 1.17, 1.123)], [.026, .024, .01], n=6, mat='amber', bone='head', op='cut',
           k=.02)))
S.add(*head(Ell((0, .84, 1.18), (.075, .055, .072), mat='chitin', bone='head', k=.02)))

# skin stretched over the skull, cheek cords down to the jaw
S.add(*head(Tube([(.012, .86, 1.262), (.030, .97, 1.258), (.022, 1.08, 1.222), (.004, 1.20, 1.165)], [.013, .015, .011, .006], n=8,
                 mat='flesh', bone='head', k=.012, detail=.5, disp=lambda t, th, P: .003 * np.sin(t * 60), amp=.004)), mirror=True)
for y0, y1, z0 in ((.85, .90, 1.21), (.875, .955, 1.205), (.90, 1.01, 1.195)):
    S.add(*head(muscle((.050, y0, z0), (.040, y1, 1.095), .0095, (.014, -.008, 0), ends=.5, bone=['head', 'jaw'], k=.008, detail=.5)),
          mirror=True)
S.add(*head(Ell((.040, .93, 1.235), (.016, .034, .012), rot(-6, 24, 0), mat='gum', bone=None, op='cut', k=.014)), mirror=True)
# --- arm
AR = ['scap_r', 'uparm_r', 'forearm_r', 'hand_r']
S.add(Tube([(.05, .10, 1.27), (.12, .22, 1.23), j['shoulder']], [.035, .040, .046], n=6, mat='flesh', bone=['chest', 'scap_r'],
           k=.04, flat=(1.2, .8)), mirror=True)
S.add(Tube([(.045, .02, 1.345), (.085, .14, 1.355), (.155, .27, 1.26), (.225, .36, 1.15)], [.018, .038, .046, .050], n=9,
           flat=(.62, 1.15), up=(-.4, 0, 1), mat='chitin', bone='scap_r', k=.022, disp=lames(4, .010, 0, 1, spread=1.6), amp=.014),
      mirror=True)
S.add(Shell((.110, .24, 1.165), (.118, .22, .130), rot(-22, 28, -20), th=.013, soft=.012,
            cut=lambda q: smax(.008 - q[:, 2] + .25 * np.abs(q[:, 0]) + .012 * np.sin(q[:, 1] * 60), q[:, 1] - .16, .02),
            mat='chitin', bone='scap_r', k=.010), mirror=True)
S.add(Tube([j['shoulder'], j['shoulder'] * .5 + j['elbow'] * .5 + V(.0, .008, 0), j['elbow']], [.050, .038, .032], n=8,
           mat='gum', bone=['scap_r', 'uparm_r', 'forearm_r'], k=.02), mirror=True)
S.add(muscle((.10, .20, 1.25), (.315, .17, .88), .036, (.045, .02, .03), bone=['scap_r', 'uparm_r'], k=.012), mirror=True)
S.add(muscle((.15, .10, 1.17), (.375, .055, .755), .032, (-.01, -.04, .0), ends=.3, bone=['scap_r', 'uparm_r'], k=.010,
             peak=.4), mirror=True)
S.add(muscle((.18, .37, 1.08), (.36, .15, .74), .029, (.0, .032, .0), ends=.25, bone=['uparm_r', 'forearm_r'], k=.010), mirror=True)
S.add(muscle((.02, .32, 1.02), (.25, .27, .99), .030, (.03, .03, -.01), ends=.5, bone=['chest', 'uparm_r'], k=.02), mirror=True)
S.add(muscle((.13, -.02, 1.08), (.245, .25, 1.0), .026, (.03, -.02, -.02), ends=.4, bone=['spine2', 'uparm_r'], k=.02), mirror=True)
e, w = j['elbow'], j['wrist']
S.add(Ell(e + V(.004, -.022, .012), (.026, .042, .040), rot(30), mat='chitin', bone='forearm_r', k=.014), mirror=True)
S.add(Tube([e + V(.012, -.02, .0), e * .5 + w * .5 + V(.022, -.012, .0), w + V(.018, .0, .01)], [.022, .0135, .018], n=7,
           mat={'bone': .5, 'flesh': .5}, bone=['uparm_r', 'forearm_r', 'hand_r'], k=.012), mirror=True)
S.add(Tube([e + V(-.012, .012, -.005), e * .5 + w * .5 + V(-.016, .012, .0), w + V(-.016, .0, .005)], [.022, .0145, .018], n=7,
           mat={'bone': .4, 'flesh': .6}, bone=['uparm_r', 'forearm_r', 'hand_r'], k=.012), mirror=True)
S.add(muscle(e + V(0, .035, .03), w + V(-.01, .015, .05), .026, (0, .018, .02), ends=.22, bone=['forearm_r'], k=.010, peak=.3),
      mirror=True)
S.add(muscle(e + V(-.01, -.02, -.02), w + V(0, -.018, .03), .023, (-.012, -.018, 0), ends=.25, bone=['forearm_r'], k=.010,
             peak=.3), mirror=True)
# gauntlet with a sawn back edge
S.add(Tube([e + V(.012, .008, -.045), e * .55 + w * .45 + V(.018, .004, 0), w + V(.010, .012, .045)], [.034, .032, .021], n=10,
           flat=(1.0, .8), up=(1, -.55, 0), mat='chitin', bone='forearm_r', k=.010,
           disp=lames(6, .012, 0, 1, spread=1.25), amp=.015), mirror=True)
S.add(Tube([j['shoulder'] + V(.035, .0, -.07), j['shoulder'] * .5 + e * .5 + V(.030, .0, 0), e + V(.024, -.004, .08)],
           [.030, .034, .022], n=9, flat=(1.0, .7), up=(1, 0, 0), mat='chitin', bone='uparm_r', k=.010,
           disp=lames(4, .012, 0, 1, spread=1.3), amp=.015), mirror=True)
# hand
k_ = j['knuck']
S.add(Tube([w + V(0, 0, .015), k_ + V(0, -.03, .012)], [.029, .036], n=4, flat=(1.35, .72), mat='flesh', bone=['forearm_r', 'hand_r'],
           k=.02, curve=False, detail=.6), mirror=True)
S.add(Ell(w * .45 + k_ * .55 + V(0, -.005, .022), (.045, .072, .020), look(k_ - w), mat='chitin', bone='hand_r', k=.012, detail=.6),
      mirror=True)
for f, q in FING.items():
    q = V(q)
    fb = ['hand_r', f'f{f}1_r', f'f{f}2_r']
    S.add(Tube([w * .3 + q[0] * .7, q[0], q[1], q[2]], [.020, .0185, .0155, .012], n=12, mat='flesh', bone=fb, k=.012,
               detail=.8, up=UP), mirror=True)
    S.add(Tube([q[0] + V(0, 0, .010), q[1] + V(0, .0, .008), q[2] + V(0, .006, .006)], [.0165, .0145, .012], n=12, mat='chitin',
               bone=fb, k=.006, disp=lames(4, .006, 0, 1, spread=1.5), amp=.01, detail=.8), mirror=True)
    for p, r in ((q[0], .022), (q[1], .0185)):
        S.add(Ell(p + V(0, 0, .009), r, mat='chitin', bone=fb, k=.010, detail=.8), mirror=True)

# --- leg
LG = ['pelvis', 'thigh_r', 'shin_r', 'foot_r']
h, kn, ho, ba, to = (j[x] for x in ('hip', 'knee', 'hock', 'ball', 'toe'))
S.add(Tube([h + V(-.02, 0, .0), h * .5 + kn * .5 + V(.012, -.01, .01), kn], [.066, .048, .034], n=8, mat='gum',
           bone=['pelvis', 'thigh_r', 'shin_r'], k=.03), mirror=True)
S.add(muscle((.07, -.40, 1.09), kn + V(.0, .015, .03), .045, (.055, .06, .045), ends=.25, bone=['pelvis', 'thigh_r'], k=.012,
             peak=.4), mirror=True)
S.add(muscle((.075, -.58, 1.0), kn * .75 + ho * .25 + V(.0, .0, .0), .040, (.045, -.055, -.04), ends=.22,
             bone=['pelvis', 'thigh_r', 'shin_r'], k=.012, peak=.35), mirror=True)
S.add(muscle((.04, -.52, .95), kn + V(-.02, -.02, .0), .034, (.0, .0, -.03), ends=.3, bone=['pelvis', 'thigh_r'], k=.014), mirror=True)
S.add(Tube([kn, kn * .5 + ho * .5 + V(0, .012, .01), ho], [.030, .0175, .024], n=8, mat={'bone': .45, 'flesh': .55},
           bone=['thigh_r', 'shin_r', 'foot_r'], k=.014), mirror=True)
S.add(muscle(kn + V(.012, -.05, -.02), ho + V(.0, -.035, .045), .031, (.008, -.012, -.055), ends=.16, bone=['shin_r'], k=.008,
             peak=.28), mirror=True)
S.add(muscle(kn + V(-.012, -.03, -.03), ho + V(-.008, .012, .02), .023, (-.018, .01, -.03), ends=.25, bone=['shin_r'], k=.008,
             peak=.3), mirror=True)
S.add(Ell(kn + V(.0, .022, .004), (.032, .026, .042), rot(-40), mat='chitin', bone=['thigh_r', 'shin_r'], k=.012), mirror=True)
S.add(Ell(ho + V(.0, -.026, .012), (.019, .032, .030), rot(20), mat='chitin', bone='foot_r', k=.012), mirror=True)
S.add(Shell((.125, -.40, .87), (.118, .13, .225), rot(38, -8, 10), th=.013, soft=.012,
            cut=lambda q: smax(.020 - q[:, 0] + .10 * np.abs(q[:, 1]) + .010 * np.sin(q[:, 2] * 45), q[:, 2] - .155, .02),
            mat='chitin', bone='thigh_r', k=.010), mirror=True)
S.add(Tube([kn + V(.012, .018, -.05), kn * .5 + ho * .5 + V(.014, .022, .02), ho + V(.006, .022, .04)], [.024, .024, .018], n=9,
           up=(.6, 1, .6), flat=(1.0, .7), mat='chitin', bone='shin_r', k=.008, disp=lames(5, .010, 0, 1, spread=1.3), amp=.012),
      mirror=True)
S.add(Tube([ho, ho * .5 + ba * .5 + V(0, .012, 0), ba], [.024, .019, .026], n=7, mat='flesh', bone=['shin_r', 'foot_r', 'toe_r'],
           k=.014, flat=(1.15, .9)), mirror=True)
S.add(Tube([ho + V(0, .018, -.03), ho * .5 + ba * .5 + V(0, .030, 0), ba + V(0, .02, .03)], [.018, .021, .022], n=9, up=(0, 1, .4),
           flat=(1.1, .7), mat='chitin', bone='foot_r', k=.008, disp=lames(4, .008, 0, 1, spread=1.3), amp=.01), mirror=True)
TOES = (((-.022, .0, .0), (-.055, .13, .045), (-.070, .205, -.040)), ((.004, .01, .0), (.012, .155, .050), (.018, .24, -.040)),
        ((.028, .0, .0), (.070, .125, .040), (.100, .185, -.040)))
for a in TOES:
    p = [ba + V(x) for x in a]
    S.add(Tube([p[0], p[1], p[2] + V(0, 0, .02)], [.022, .018, .013], n=9, mat='chitin', bone=['foot_r', 'toe_r'], k=.012, detail=.4,
               disp=lames(4, .006, 0, 1, spread=1.8), amp=.01), mirror=True)

# tail: bare vertebrae
S.add(Tube([(0, -.52, 1.0), (0, -.78, .94), (0, -1.0, .82), (0, -1.21, .745)], [.045, .024, .016, .007], n=14, mat='flesh',
           bone=['pelvis', 'tail1', 'tail2', 'tail3'], k=.02,
           disp=lambda t, th, P: .008 * (1 - .6 * t) * (np.abs(np.sin(t * 38)) - .5), amp=.01))
S.add(Tube([(0, -.56, 1.03), (0, -.78, .962), (0, -1.0, .838), (0, -1.21, .750)], [.034, .018, .012, .007], n=14, mat='chitin',
           bone=['pelvis', 'tail1', 'tail2', 'tail3'], k=.006, flat=(1.2, .7), disp=lames(12, .009, 0, 1, spread=1.6), amp=.012))


def warp(P, M_):
    """Medium relief: dents, tendons, gnawed plates."""
    a = noise(P, 11, 1) * .0045 + noise(P, 27, 2) * .0028
    if M_ is None:
        return a
    return a


S.warp = warp
M.add_scene(S, int(opt.get('tris', 12500)), .0065, tau=.022, smooth=5)

# --- pod petals: four long shells hinged behind the skull ----------------------------------
PC = (0, 1.09, 1.19)


def pod_r(y):
    """Pod radius along its length, -0.29..0.33 around the centre."""
    u = np.clip((y + .29) / .62, 0, 1)
    return .118 * np.sin(np.pi * np.minimum(u ** .72, .9995)) ** .75 * (1 - .25 * u) + .004


def petal(a0, a1, seed):
    """Quarter shell between two angles (degrees from straight up, to the right)."""
    a0, a1 = np.radians(a0), np.radians(a1)

    def f(q):
        x, y, z = q[:, 0], q[:, 1], q[:, 2] + .10 * (q[:, 1]) ** 2
        l = np.sqrt((x * 1.10) ** 2 + z ** 2)
        th = np.arctan2(x * 1.10, z)
        r = pod_r(y)
        rib = .0055 * np.cos((th - a0) / (a1 - a0) * 2 * np.pi * 3) * sstep(.0, .05, r)
        wart = .006 * np.maximum(noise(q, 38, seed), 0)
        d = np.abs(l - r - (rib + wart) * (l > r)) - .0065
        edge = .010 * np.sin(y * 70 + seed) * sstep(-.1, .2, y)
        side = np.maximum((a0 - th) * l, (th - a1) * l) + .004 + edge * .5
        cut = np.maximum(side, np.maximum(-.275 - y, y - .325))
        return smax(d * .85, cut, .007)
    return f


for i, (a0, a1, bn) in enumerate(((3, 80, 'podu'), (92, 152, 'podd'))):
    for sx, sf in ((1, '_r'), (-1, '_l')):
        T = Scene(skin.MATS)
        fn = petal(a0, a1, 7 + i)
        pr = Fn(fn, PC, (.15, .345, .15), mat='chitin', bone=[bn + '_r', bn + '2_r'], k=.004)
        # lining on the inside
        li = Fn(lambda q: np.sqrt((q[:, 0] * 1.1) ** 2 + (q[:, 2] + .1 * q[:, 1] ** 2) ** 2) - pod_r(q[:, 1]) + .0015, PC,
                (.15, .345, .15), mat='membrane', bone=None, k=.003, op='paint')
        for p in head(pr, li):
            T.add(p) if sx > 0 else T.add(p, mirror=True)
        if sx < 0:
            T.prims = [p for p in T.prims if isinstance(p, Mirror)]
        M.add_scene(T, 900, .0055, tau=.05, smooth=3, uvw=1.25)


# folded fans between upper and lower petals
def fan(sx):
    nu, nv = 10, 25
    G = np.zeros((nu, nv, 3), F)
    rg = np.random.default_rng(5 + sx)
    for k, v in enumerate(np.linspace(0, 1, nv)):
        # spokes reach further than the skin between them; the free edge is ragged
        sp = abs((v * 4) % 1 - .5) * 2
        end = .60 + .22 * sp ** 1.5 + .10 * abs(v * 2 - 1) ** 3 + rg.uniform(-.018, .018) * (sp < .9)
        for i, u in enumerate(np.linspace(0.04, end, nu)):
            y = -.27 + u * .60
            th = np.radians(26 + v * 108)
            r = pod_r(np.array(y)) - .012 - (.013 if k % 2 else 0) * min(1, u * 4) * (0 < k < nv - 1)
            G[i, k] = (sx * r * np.sin(th) / 1.1, PC[1] + y, PC[2] + r * np.cos(th) - .1 * y * y)
    s = '_r' if sx > 0 else '_l'

    def w(P):
        th = np.arctan2(np.abs(P[:, 0]) * 1.1, P[:, 2] - PC[2] + .1 * (P[:, 1] - PC[1]) ** 2)
        v = sstep(np.radians(38), np.radians(122), th)
        t = sstep(1.02, 1.16, P[:, 1])
        return [('podu' + s, (1 - v) * (1 - t)), ('podu2' + s, (1 - v) * t), ('podd' + s, v * (1 - t)), ('podd2' + s, v * t)]
    return sheet(G if sx > 0 else G[:, ::-1], .003, 'membrane', w, uvw=1.5)


M.add_part(*headpart(*fan(1), *fan(-1)))

# jaw
JW = Scene(skin.MATS)
JW.add(*head(Tube([(0, .82, 1.115), (0, .96, 1.075), (0, 1.10, 1.062), (0, 1.235, 1.080)], [.03, .030, .023, .011], n=9, mat='chitin',
            bone='jaw', k=.01, flat=(1.45, .62), disp=lames(5, .006, 0, 1, back=False), amp=.01)))
JW.add(*head(Tube([(.045, .83, 1.14), (.05, .96, 1.095), (.034, 1.10, 1.082), (.008, 1.225, 1.092)], [.012, .013, .010, .006], n=9,
            mat='chitin', bone='jaw', k=.012)), mirror=True)
JW.add(*head(Tube([(0, .88, 1.10), (0, 1.0, 1.092), (0, 1.12, 1.088)], [.026, .024, .012], n=6, mat='gum', bone='jaw', k=.01, flat=(1.3, .6))))
JW.warp = warp
M.add_scene(JW, 700, .005, smooth=2, uvw=1.2)

# --- hooks, teeth, spines ---------------------------------------------------------------------
for f, q in FING.items():
    q = V(q)
    d = q[2] - q[1]
    M.add_part(horn([q[2] - d * .18 + V(0, .0, .004), q[2] + d * .30 + V(0, .012, .012), q[3] + (q[2] - q[3]) * .4 + V(0, .022, .008), q[3]],
                    [.0135, .0125, .0085, .0012], 'bone', f'f{f}2_r', n=8, k=7, flat=(.75, 1.15), uvw=1.2), mirror=True)
for a in TOES:
    p = [ba + V(x) for x in a]
    M.add_part(horn([p[2] + V(0, -.02, .035), p[2] + V(0, .022, .032), p[2] + V(.0, .055, -.02)], [.013, .011, .001], 'bone', 'toe_r',
                    n=6, k=6, flat=(.8, 1.1)), mirror=True)
# needle hooks round the mouth
for i in range(7):
    u = i / 6
    y = .955 + u * .245
    x = .038 * (1 - u) ** .7 + .006
    z = 1.148 - .012 * u
    L = (.050, .062, .046, .058, .044, .052, .064)[i]
    M.add_part(*headpart(horn([(x, y, z + .012), (x + .008, y + .012, z - L * .45), (x - .003, y - .002, z - L)],
                              [.0062, .0046, .0008], 'bone', 'head', n=4, k=5)), mirror=True)
    z2 = 1.088 + .004 * u
    M.add_part(*headpart(horn([(x * 1.1, y - .01, z2 - .01), (x * 1.1 + .007, y + .008, z2 + L * .4),
                               (x * 1.1 - .004, y - .004, z2 + L * .85)], [.0058, .0042, .0008], 'bone', 'jaw', n=4, k=5)),
               mirror=True)
# back spines, raked, tallest over the shoulders
for i in range(13):
    y = -.50 + i * .078 + rng.uniform(-.008, .008)
    z = np.interp(y, [-.56, -.36, -.12, .12, .38, .5], [1.05, 1.17, 1.275, 1.31, 1.225, 1.18])
    L = .055 + .15 * np.exp(-((y - .14) / .20) ** 2) * (1 if i % 2 else .72)
    b = SPINE[int(np.clip(np.searchsorted([-.36, -.12, .12], y), 0, 3))]
    x = rng.uniform(-.008, .008)
    M.add_part(horn([(x, y + .012, z - .025), (x * 2, y - .02, z + L * .45), (x * 3, y - L * .85, z + L * .95)], [.015, .011, .001],
                    lambda v, st: {'chitin': 1 - sstep(.55, .98, st[:, 0]), 'bone': sstep(.55, .98, st[:, 0])}, b, n=6, k=6,
                    flat=(.6, 1.3)))
# torn strips under the ribs and pelvis
for i in range(11):
    y = rng.uniform(-.55, .34)
    x = rng.uniform(.0, .10) * (1 if i % 2 else -1)
    z = float(np.interp(y, [-.55, -.3, .0, .34], [.95, 1.0, .925, .96]))
    L = rng.uniform(.07, .20)
    c = V(rng.uniform(-.02, .02), rng.uniform(-.03, .03), 0)
    M.add_part(horn([(x, y, z + .05), V(x, y, z - L * .45) + c, V(x, y, z - L) - c * .6], [.010, .0065, .0025],
                    'gum' if i % 3 else 'flesh', 'gut' if -.2 < y < .2 else 'pelvis' if y < -.3 else 'chest', n=5, k=5,
                    flat=(1.5, .6)))
# forearm saw and elbow spur
for i, (u, L) in enumerate(((0.02, .13), (.24, .07), (.42, .055), (.6, .04))):
    p = e + (w - e) * u + V(.014, -.03, .0)
    d = unit(V(.12, -1, .35 if i == 0 else -.15))
    M.add_part(horn([p + V(-.004, .02, 0), p + d * L * .5 + V(0, 0, .012), p + d * L], [.015, .011, .001],
                    lambda v, st: {'chitin': 1 - sstep(.5, .95, st[:, 0]), 'bone': sstep(.5, .95, st[:, 0])}, 'forearm_r', n=5, k=6,
                    flat=(.6, 1.2)), mirror=True)

if __name__ == '__main__':
    def gore(P, n1, n2, n3):
        hand = sstep(.30, .02, P[:, 2]) * sstep(.45, .6, P[:, 1])
        mouth = sstep(.25, .05, np.linalg.norm(P - V(0, 1.12, 1.08), axis=1))
        return sstep(.38, .62, hand * .75 + mouth * .55 + n1 * .5 + n2 * .35)

    M.make(args, lambda c: skin.parasite_paint(c, 1.0, gore=gore, tint=lambda P, n: sstep(1.05, .80, P[:, 2] + n * .12)), size=int(opt.get('size', 2048)), cage=.014)
    M.armature()
    M.build_objects(emission=float(opt.get('emission', 4)))
    if 'noanim' not in args:
        import stalker_anim
        info = stalker_anim.make(M)
    else:
        info = {}
    M.export(info)
