"""Foreman: a dead miner, his cutting suit, and what grew through both.
run.sh blender foreman.py [size=1024] [geo|tex] [noanim]"""
import os
import sys
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdf import *
from build import Model, Part, horn, sheet, loft, log
from hard import *
import skin
from skin import col

args = sys.argv[sys.argv.index('--') + 1:]
opt = dict(a.split('=', 1) for a in args if '=' in a)
bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = skin.MATS + ['paint', 'steel', 'dark', 'lamp', 'cloth', 'skin']
UP, FW = (0, 0, 1), (0, 1, 0)
cols = lambda x, y, z: np.array([x, y, z], F).T
FRONT, BACK = cols((-1, 0, 0), (0, 0, 1), (0, 1, 0)), cols((1, 0, 0), (0, 0, 1), (0, -1, 0))
RIGHT, LEFT, TOP = cols((0, 1, 0), (0, 0, 1), (1, 0, 0)), cols((0, -1, 0), (0, 0, 1), (-1, 0, 0)), np.eye(3, dtype=F)

J = dict(hip=(.40, 0, 1.50), knee=(.48, .20, .88), ankle=(.48, -.06, .25), sole=(.48, .05, 0),
         shoulder=(.92, -.06, 2.72), elbow=(1.08, -.14, 2.02), wrist=(1.04, .34, 1.60), cut=(1.02, .84, 1.26))
j = {k: V(v) for k, v in J.items()}
B = [('root', None, (0, 0, 0), (0, .4, 0), UP), ('hips', 'root', (0, -.02, 1.55), (0, -.02, 1.75), FW),
     ('chest', 'hips', (0, -.02, 1.80), (0, -.10, 2.80), FW),
     ('miner', 'chest', (0, -.08, 2.08), (0, .02, 2.52), FW), ('miner_head', 'miner', (0, .03, 2.56), (0, .12, 2.80), FW),
     ('core_back', 'chest', (0, -.42, 2.42), (0, -.74, 2.42), UP), ('core_chest', 'chest', (0, .16, 1.98), (0, .44, 1.98), UP)]
PL = {'pa': ((.20, -.58, 2.92), (.58, -.42, 3.55), (.50, .40, 2.98)), 'pb': ((.24, -.72, 2.55), (.98, -1.00, 3.10), (1.16, -.44, 2.42))}
for sx, s in ((1, '_r'), (-1, '_l')):
    m = lambda p: (p[0] * sx, p[1], p[2])
    b = lambda n, par, h, t, up=UP: B.append((n + s, par, m(h), m(t), m(up)))
    b('thigh', 'hips', J['hip'], J['knee'], FW)
    b('shin', 'thigh' + s, J['knee'], J['ankle'], FW)
    b('foot', 'shin' + s, J['ankle'], (.48, .40, .06), UP)
    b('uparm', 'chest', J['shoulder'], J['elbow'], FW)
    b('forearm', 'uparm' + s, J['elbow'], J['wrist'], FW)
    b('hand', 'forearm' + s, J['wrist'], J['cut'])
    b('core_arm', 'uparm' + s, (.98, -.08, 2.40), (1.22, -.08, 2.40))
    for n, q in PL.items():
        b(n + '1', 'chest', q[0], q[1])
        b(n + '2', n + '1' + s, q[1], q[2])
B += [('cutter', 'hand_r', J['cut'], (1.22, .84, 1.26), UP),
      ('claw_a', 'hand_l', (-1.03, .60, 1.50), (-1.03, 1.10, 1.40), UP), ('claw_b', 'hand_l', (-1.03, .56, 1.36), (-1.03, 1.02, 1.08), UP),
      ('grip', 'hand_l', (-1.03, 1.10, 1.18), (-1.03, 1.30, 1.10), UP)]
M = Model('foreman', MATS, B)
M.tau = .04
add = M.add_part


def along(a, b, hint=(1, 0, 0)):
    """Frame with local z from a to b and local x near `hint`."""
    z = unit(V(b) - V(a))
    x = V(hint) - z * float(V(hint) @ z)
    x = unit(x)
    return np.stack([x, np.cross(z, x), z], 1).astype(F)


# --- legs ------------------------------------------------------------------------------------
h, k_, a_, so = j['hip'], j['knee'], j['ankle'], j['sole']
Rt, Rs = along(h, k_), along(k_, a_)
add(rod((.20, 0, 1.50), (.60, 0, 1.50), .135, 'steel', 'hips', k=14), mirror=True)
add(box((.25, .27, .54), (h + k_) / 2 + V(0, -.01, 0), Rt, 'dark', 'thigh_r', .03), mirror=True)
add(extrude([(-.20, -.30), (.20, -.30), (.24, .05), (.17, .30), (-.17, .30), (-.24, .05)], 0, .055, (h + k_) / 2 + V(.02, .165, .03),
            np.stack([-Rt[:, 0], -Rt[:, 2], -Rt[:, 1]], 1) if False else cols((-1, 0, 0), -Rt[:, 2], np.cross(V(-1, 0, 0), -Rt[:, 2])), 'paint', 'thigh_r', .014, name='thigh'), mirror=True)
add(extrude([(-.17, -.24), (.13, -.24), (.17, .12), (.06, .28), (-.17, .24)], 0, .05, (h + k_) / 2 + V(.145, -.02, .0), RIGHT @ rot(0, 0, 16), 'paint', 'thigh_r', .012, name='panel'), mirror=True)
add(rod(h + V(.0, -.18, -.04), h * .45 + k_ * .55 + V(.0, -.17, 0), .055, 'dark', 'thigh_r', k=10), mirror=True)
add(rod(h * .5 + k_ * .5 + V(0, -.17, 0), k_ + V(0, -.12, -.06), .032, 'steel', 'shin_r', k=8), mirror=True)
add(rod(k_ + V(-.19, 0, 0), k_ + V(.19, 0, 0), .115, 'steel', 'shin_r', k=14), mirror=True)
add(extrude([(-.15, -.12), (.15, -.12), (.18, .06), (.10, .19), (-.10, .19), (-.18, .06)], 0, .06, k_ + V(0, .125, .0), FRONT @ rot(-14), 'paint', 'shin_r', .016, name='hazard'), mirror=True)
add(extrude([(.12, .955), (.30, .90), (.27, .62), (.10, .27), (-.15, .26), (-.17, .55), (-.05, .86)], -.135, .135, (.48, 0, 0), RIGHT, 'paint', 'shin_r', .022, name='shin'), mirror=True)
add(extrude([(-.13, -.26), (.13, -.26), (.10, .24), (-.10, .24)], 0, .045, (.48, .235, .60), FRONT @ rot(-24), 'paint', 'shin_r', .012, name='panel'), mirror=True)
for dx in (-.165, .165):
    add(rod((.48 + dx, .20, .80), (.48 + dx, .10, .50), .038, 'dark', 'shin_r', k=8), mirror=True)
    add(rod((.48 + dx, .12, .56), (.48 + dx, .10, .20), .022, 'steel', 'foot_r', k=7), mirror=True)
add(rod(a_ + V(-.17, 0, 0), a_ + V(.17, 0, 0), .095, 'steel', 'foot_r', k=12), mirror=True)
add(extrude([(-.36, .05), (.44, .05), (.50, .10), (.42, .20), (.12, .30), (-.24, .31), (-.38, .20)], -.19, .19, (.48, 0, 0), RIGHT, 'paint', 'foot_r', .024, name='foot'), mirror=True)
add(extrude([(-.21, -.075), (.21, -.075), (.19, .075), (-.19, .075)], 0, .05, (.48, .455, .115), FRONT @ rot(-38), 'paint', 'foot_r', .014, name='hazard'), mirror=True)
for i in range(5):
    add(box((.40, .085, .062), (.48, -.30 + i * .165, .032), None, 'dark', 'foot_r', .012), mirror=True)

# --- hips ---------------------------------------------------------------------------------------
add(box((.62, .46, .28), (0, -.02, 1.56), None, 'dark', 'hips', .03))
add(extrude([(-.24, -.30), (.24, -.30), (.32, .14), (-.32, .14)], 0, .06, (0, .235, 1.58), FRONT @ rot(8), 'paint', 'hips', .016, name='hazard'))
add(extrude([(-.26, -.24), (.26, -.24), (.30, .14), (-.30, .14)], 0, .06, (0, -.27, 1.58), BACK, 'paint', 'hips', .016, name='panel'))
for x in (-1, 1):
    add(box((.12, .30, .26), (x * .37, -.10, 1.70), None, 'steel', 'hips', .02))
add(lathe([(.30, 0), (.34, .02), (.34, .10), (.27, .12)], (0, -.04, 1.69), TOP, 'steel', 'hips', k=20))
for i in range(4):
    a = np.radians(35 + i * 90)
    p = V(np.sin(a) * .30, np.cos(a) * .24 - .04, 0)
    add(hose([p + V(0, 0, 1.60), p * 1.3 + V(0, 0, 1.74), p * 1.05 + V(0, 0, 1.90)], .026, 'dark', ['hips', 'chest'], n=6, k=6))

# --- torso ----------------------------------------------------------------------------------------
add(extrude([(-.52, -.40), (.52, -.40), (.52, .16), (.36, .34), (.24, .34), (.20, .20), (-.20, .20), (-.24, .34), (-.36, .34), (-.52, .16)], -.10, .10, (0, 0, 1.93), TOP, 'paint', 'chest', .022, name='deck'))
add(box((.44, .10, .30), (0, .10, 1.92), None, 'dark', 'chest', .01))
for x in (-1, 1):
    side = RIGHT if x > 0 else LEFT
    s = '_r' if x > 0 else '_l'
    prof = [(-.78, 2.00), (-.26, 1.96), (-.20, 2.92), (-.36, 3.04), (-.66, 3.00), (-.80, 2.84)]
    prof = [(p[0] * x, p[1]) for p in prof]
    add(extrude(prof, -.15, .15, (x * .40, 0, 0), side, 'paint', 'chest', .024, name='flank'))
    add(extrude([(-.19, -.30), (.19, -.30), (.19, .20), (.10, .30), (-.19, .30)], 0, .04, (x * .55, -.50, 2.40), side, 'dark', 'chest', .010, name='vent'))
    # shoulder yoke
    add(box((.34, .42, .40), (x * .68, -.10, 2.74), None, 'dark', 'chest', .035))
    add(rod((x * .70, -.06, 2.72), (x * 1.12, -.06, 2.72), .165, 'steel', 'uparm' + s, k=16))
    # exhaust
    add(lathe([(.065, 0), (.075, .02), (.075, .34), (.055, .36), (.055, .52), (.042, .52), (.042, .30)], (x * .36, -.62, 2.98), TOP @ rot(8, x * 6), 'dark', 'chest', k=12, cap1=False))
    # cage pillars and hoops
    top = [(x * .47, .27, 2.02), (x * .50, .33, 2.40), (x * .45, .24, 2.86), (x * .40, -.02, 3.10), (x * .38, -.40, 3.02)]
    add(hose(top, .042, 'paint', 'chest', n=9, k=8, name='bar'))
    add(rod((x * .40, .00, 3.095), (x * .44, .24, 2.72), .022, 'steel', 'chest', k=7))
    # lamps
    add(lathe([(.04, -.10), (.075, -.06), (.085, .02), (.085, .05), (.072, .05)], (x * .27, .16, 3.17), FRONT @ rot(-6, x * 5), 'dark', 'chest', k=14, cap1=False))
    add(lathe([(.074, .030), (.05, .048), (.02, .054)], (x * .27, .16, 3.17), FRONT @ rot(-6, x * 5), 'lamp' if x > 0 else 'dark', 'chest', k=14, cap0=False, name='lens'))
    add(hose([(x * .30, -.76, 2.14), (x * .52, -.86, 2.36), (x * .58, -.66, 2.66), (x * .66, -.30, 2.72)], .032, 'dark', 'chest', n=9, k=7))
    add(hose([(x * .20, -.74, 2.10), (x * .40, -.92, 2.20), (x * .60, -.80, 2.52), (x * .78, -.26, 2.62)], .024, 'dark', 'chest', n=9, k=6))
add(box((.50, .46, .26), (0, -.52, 2.88), None, 'paint', 'chest', .024, name='panel'))
add(box((.50, .46, .22), (0, -.52, 2.05), None, 'paint', 'chest', .024, name='panel'))
add(box((.52, .08, .64), (0, -.30, 2.45), None, 'dark', 'chest', .01))
add(extrude([(-.44, -.10), (.44, -.10), (.40, .10), (-.40, .10)], -.16, .16, (0, .04, 3.12), TOP @ rot(0), 'paint', 'chest', .02, name='roof') if False else
    box((.84, .26, .055), (0, .06, 3.115), rot(-7), 'paint', 'chest', .014, name='roof'))
add(hose([(-.49, .33, 2.38), (-.25, .43, 2.33), (0, .46, 2.31), (.25, .43, 2.33), (.49, .33, 2.38)], .027, 'steel', 'chest', n=10, k=7))
add(hose([(-.46, .27, 2.80), (-.30, .37, 2.79), (-.17, .43, 2.70), (-.13, .52, 2.56)], .025, 'steel', 'chest', n=7, k=7))      # torn bar
add(hose([(.46, .27, 2.80), (.36, .35, 2.82), (.27, .42, 2.90)], .025, 'steel', 'chest', n=5, k=7))

# --- right arm: the cutter -----------------------------------------------------------------------------
s_, e_, w_, c_ = j['shoulder'], j['elbow'], j['wrist'], j['cut']
Ru, Rf, Rh = along(s_, e_), along(e_, w_), along(w_, c_)
for sx in (1, -1):
    mir = lambda P: P if sx > 0 else P.mirror()
    s = '_r' if sx > 0 else '_l'
    bn = lambda P: (setattr(P, 'bone', P.bone), add(mir(P)))
    bn(box((.19, .23, .60), (s_ + e_) / 2, Ru, 'dark', 'uparm_r', .03))
    bn(rod(e_ + V(-.17, 0, 0), e_ + V(.17, 0, 0), .125, 'steel', 'forearm_r', k=14))
    bn(rod(s_ + V(.0, -.20, -.10), s_ * .4 + e_ * .6 + V(.0, -.19, 0), .052, 'dark', 'uparm_r', k=10))
    bn(rod(s_ * .5 + e_ * .5 + V(0, -.19, 0), e_ + V(0, -.13, -.10), .030, 'steel', 'forearm_r', k=8))
    bn(hose([s_ + V(-.10, .12, -.05), s_ * .5 + e_ * .5 + V(-.16, .20, 0), e_ + V(-.14, .16, .0), e_ * .5 + w_ * .5 + V(-.17, .06, .0)], .026, 'dark',
            ['uparm_r', 'forearm_r'], n=10, k=6))
add(lathe([(.10, -.06), (.17, -.03), (.19, .02), (.19, .34), (.165, .37), (.165, .46), (.12, .49)], e_ + Rf[:, 2] * .10, Rf, 'paint', 'forearm_r', k=18, name='motor'))
for i in range(5):
    add(lathe([(.150, 0), (.205, .004), (.205, .016), (.150, .02)], e_ + Rf[:, 2] * (.17 + i * .045), Rf, 'steel', 'forearm_r', k=18, cap0=False, cap1=False))
add(box((.30, .16, .22), w_ + V(0, .04, -.02), Rh, 'dark', 'hand_r', .03))
for dx in (-1, 1):
    Rp = along(w_, c_)
    Rq = np.stack([Rp[:, 2], np.cross(V(1, 0, 0), Rp[:, 2]), V(1, 0, 0)], 1)
    add(extrude([(-.06, -.12), (.40, -.09), (.66, -.13), (.76, 0), (.66, .13), (.36, .11), (.0, .17)], -.028, .028, w_ + V(dx * .215, 0, 0), Rq, 'paint', 'hand_r', .010, name='boom'))
    add(rod(c_ + V(dx * .19, 0, 0), c_ + V(dx * .275, 0, 0), .095, 'steel', 'hand_r', k=14))
# drum: axle along x, three staggered rows of picks
Rx = cols((0, 1, 0), (0, 0, 1), (1, 0, 0))
add(lathe([(.10, -.185), (.29, -.175), (.385, -.13), (.405, -.10), (.405, .10), (.385, .13), (.29, .175), (.10, .185)], c_, Rx, 'steel', 'cutter', k=24, name='drum'))
for r_ in range(3):
    for i in range(9):
        a = 2 * np.pi * (i + r_ / 3) / 9
        o = V(0, np.cos(a), np.sin(a))
        t = V(0, -np.sin(a), np.cos(a))
        p = c_ + V((r_ - 1) * .10, 0, 0) + o * .392
        x_ = V((r_ - 1) * .03, 0, 0)
        add(extrude([(-.055, -.035), (.055, -.035), (.055, .035), (-.055, .035)], 0, .062, p, np.stack([t, np.cross(o, t), o], 1), 'dark', 'cutter', .012, back=False))
        q = horn([p + o * .045 - t * .040, p + o * .11 + x_ * .5, p + o * .180 + t * .065 + x_], [.036, .027, .004], 'steel', 'cutter', n=3, k=6)
        q.name = 'pick'
        add(q)
arc = lambda x, y: c_ + V(x, 0, 0) + V(0, np.cos(y), np.sin(y)) * (.625 + .02 * np.cos(x * 9))
add(*bent(lambda u, v: (v * .235, np.radians(118 + u * 58)), 9, 5, arc, .035, 'paint', 'hand_r', mat2='dark', name='shroud'))

# --- left arm: the clamp ----------------------------------------------------------------------------------
mL = V(-1, 1, 1)
eL, wL = e_ * mL, w_ * mL
RfL = along(eL, wL)
add(box((.30, .30, .44), (eL + wL) / 2 + V(0, .02, .02), RfL, 'paint', 'forearm_l', .035, name='motor'))
add(extrude([(-.17, -.20), (.17, -.20), (.14, .22), (-.14, .22)], 0, .04, (eL + wL) / 2 + V(-.155, 0, 0), LEFT @ rot(0, 0, 42), 'paint', 'forearm_l', .010, name='panel'))
for dx in (-.10, .10):
    add(rod(eL + V(dx, .02, .16), (eL + wL) / 2 + V(dx, .12, .24), .042, 'dark', 'forearm_l', k=9))
    add(rod((eL + wL) / 2 + V(dx, .06, .21), wL + V(dx, .16, .10), .024, 'steel', 'hand_l', k=7))
add(rod(wL + V(-.18, 0, 0), wL + V(.18, 0, 0), .11, 'steel', 'hand_l', k=14))
add(extrude([(.0, -.20), (.26, -.24), (.32, -.10), (.32, .06), (.22, .16), (.0, .14)], -.17, .17, wL + V(0, .0, -.04), RIGHT @ rot(0, 0, -22), 'paint', 'hand_l', .025, name='palm'))
claw = [(-.06, -.10), (.20, -.13), (.44, -.02), (.62, -.20), (.70, -.40), (.76, -.18), (.68, .10), (.46, .22), (.16, .15), (-.06, .09)]
for dx in (-.125, .125):
    add(extrude(claw, -.045, .045, (-1.03 + dx, .58, 1.50), RIGHT @ rot(0, 0, -4), 'paint', 'claw_a', .014, name='claw'))
    for i, (y, z) in enumerate(((.30, -.10), (.44, -.05), (.56, -.15))):
        add(horn([(-1.03 + dx, .58 + y, 1.50 + z + .02), (-1.03 + dx, .58 + y + .01, 1.50 + z - .085)], [.034, .006], 'steel', 'claw_a', n=2, k=5))
low = [(x, -y) for x, y in claw]
add(extrude(low, -.075, .075, (-1.03, .55, 1.34), RIGHT @ rot(0, 0, -26), 'paint', 'claw_b', .016, name='claw'))
for y, z in ((.26, -.02), (.40, -.10), (.52, -.08)):
    add(horn([(-1.03, .55 + y, 1.34 + z - .03), (-1.03, .55 + y + .02, 1.34 + z + .09)], [.040, .007], 'steel', 'claw_b', n=2, k=5))
add(rod((-1.21, .58, 1.50), (-.85, .58, 1.50), .062, 'steel', 'hand_l', k=12))
add(rod((-1.19, .55, 1.34), (-.87, .55, 1.34), .062, 'steel', 'hand_l', k=12))

# --- plates that tear off --------------------------------------------------------------------------------------
for sx in (1, -1):
    s = '_r' if sx > 0 else '_l'

    def pauld(a, z, sx=sx):
        r = .36 + .10 * sstep(2.55, 2.0, np.array(z)) + .02 * np.sin(z * 9)
        t = sstep(2.70, 3.02, np.array(z))
        r = r * (1 - .72 * t * t)
        return V((.80 + .02 * (3 - z) + np.sin(a) * r * .98) * sx, -.07 + np.cos(a) * r * 1.05, z + .02 * np.cos(a))
    # angles run front to back round the outside
    out = lambda u, v: (np.radians(90 + v * (88 - 14 * max(u, 0))), 2.50 + u * .52)
    g = bent(out, 11, 11, pauld, .055, 'paint', 'uparm' + s, mat2='dark', obj='plate_arm' + s, name='pauldron')
    if sx < 0:
        g = bent(lambda u, v: out(u, -v), 11, 11, pauld, .055, 'paint', 'uparm' + s, mat2='dark', obj='plate_arm' + s, name='pauldron')
    add(*g)
    # bolted wear strips round the hem and up the leading edge
    hem = lambda a, z: pauld(a, z) + V(np.sin(a) * sx, np.cos(a), 0) * .030
    f_ = (lambda v: v) if sx > 0 else (lambda v: -v)
    add(*bent(lambda u, v: (np.radians(90 + f_(v) * 80), 2.045 + u * .055), 3, 11, hem, .035, 'paint', 'uparm' + s, mat2='dark', obj='plate_arm' + s, name='hem'))
    add(*bent(lambda u, v: (np.radians(90 + f_(v) * 60), 2.86 + u * .030), 3, 9, hem, .030, 'steel', 'uparm' + s, mat2='dark', obj='plate_arm' + s, name='band'))
    add(extrude([(-.17, -.16), (.17, -.16), (.13, .18), (-.13, .18)], 0, .05, (sx * 1.215, -.07, 2.44), (RIGHT if sx > 0 else LEFT) @ rot(-3), 'paint', 'uparm' + s, .014, obj='plate_arm' + s, name='hazard'))
add(extrude([(-.46, -.10), (-.34, -.25), (.34, -.25), (.46, -.10), (.42, .20), (.20, .24), (-.20, .24), (-.42, .20)], 0, .065, (0, .40, 1.99), FRONT @ rot(4), 'paint', 'chest', .018, obj='plate_chest', name='chestplate'))
add(extrude([(-.20, -.08), (.20, -.08), (.17, .08), (-.17, .08)], .06, .10, (0, .405, 1.86), FRONT @ rot(4), 'paint', 'chest', .012, obj='plate_chest', name='hazard'))
for x in (-.36, .36):
    add(rod((x, .28, 2.10), (x, .43, 2.10), .032, 'steel', 'chest', k=8, obj='plate_chest'))
add(extrude([(-.33, -.36), (.33, -.36), (.37, -.20), (.37, .28), (.27, .38), (-.27, .38), (-.37, .28), (-.37, -.20)], 0, .07, (0, -.77, 2.44), BACK, 'paint', 'chest', .020, obj='plate_back', name='backplate'))
for i in range(4):
    add(box((.46, .035, .05), (0, -.862, 2.22 + i * .075), rot(24), 'dark', 'chest', .010, obj='plate_back'))
add(hose([(-.18, -.83, 2.72), (-.10, -.92, 2.74), (.10, -.92, 2.74), (.18, -.83, 2.72)], .020, 'steel', 'chest', n=6, k=6, obj='plate_back'))

# --- growth: what holds it together now ----------------------------------------------------------------------------
skinm = skin.MATS
S = Scene(MATS)
rng = np.random.default_rng(12)
S.add(Ell((0, -.40, 2.98), (.40, .24, .17), mat='flesh', bone='chest', k=.05))
S.add(Ell((.22, -.42, 3.02), (.20, .20, .15), mat='chitin', bone='chest', k=.03, disp=lambda q, P: .012 * np.sin(q[:, 1] * 50), amp=.014), mirror=True)
S.add(Ell((0, -.46, 3.10), (.17, .24, .10), rot(10), mat='chitin', bone='chest', k=.02, disp=lambda q, P: .012 * np.sin(q[:, 1] * 55), amp=.014))
S.add(Ell((0, -.20, 2.44), (.30, .10, .36), mat='flesh', bone='chest', k=.05))
def vine(pts, r, bone, mat='flesh', **kw):
    S.add(Tube(pts, r, n=10, mat=mat, bone=bone, k=.035, **kw))
for x in (-1, 1):
    s = '_r' if x > 0 else '_l'
    vine([(x * .15, -.38, 3.05), (x * .42, -.10, 3.10), (x * .52, .22, 2.86), (x * .52, .33, 2.52), (x * .47, .33, 2.24)], [.07, .055, .042, .032, .018], 'chest')
    vine([(x * .20, -.55, 3.02), (x * .52, -.40, 2.98), (x * .80, -.20, 2.96), (x * .98, .08, 2.78), (x * 1.0, .10, 2.44)], [.08, .07, .055, .04, .02], ['chest', 'uparm' + s])
    vine([(x * .28, -.72, 2.80), (x * .58, -.70, 2.60), (x * .60, -.62, 2.28), (x * .54, -.40, 1.98), (x * .40, -.10, 1.78)], [.06, .05, .045, .035, .02], 'chest')
    vine([(x * .26, .30, 2.02), (x * .30, .28, 1.84), (x * .34, .18, 1.68), (x * .44, .14, 1.42)], [.03, .032, .026, .014], ['chest', 'hips'])
vine([(.96, .04, 2.50), (1.02, .02, 2.20), (.98, .06, 1.98), (.90, .22, 1.80), (.92, .40, 1.62)], [.05, .045, .05, .036, .016], ['uparm_r', 'forearm_r'])
vine([(-.96, .02, 2.55), (-1.0, .0, 2.25), (-.94, .04, 2.02), (-.88, .18, 1.86)], [.055, .05, .05, .02], ['uparm_l', 'forearm_l'])
vine([(-.40, .10, 1.42), (-.46, .24, 1.12), (-.60, .26, .92), (-.62, .10, .64)], [.03, .04, .036, .014], ['hips', 'thigh_l', 'shin_l'])
# the heavy side: a carapace that has swallowed one shoulder and most of the back
for i in range(5):
    u = i / 4
    S.add(Shell((-.34 - .13 * u, -.46 + .10 * u, 2.90 + .05 * np.sin(u * 3)), (.30 - .02 * u, .34, .30), rot(-8 - 10 * u, -30 - 14 * u, 0), th=.022, soft=.02,
                cut=lambda q: smax(.04 - q[:, 2] + .012 * np.sin(q[:, 1] * 38), np.abs(q[:, 0]) - .13, .03), mat='chitin', bone='chest', k=.014))
S.add(Ell((-.44, -.42, 2.98), (.27, .30, .17), rot(0, -24, 0), mat='flesh', bone='chest', k=.05))
S.add(Ell((-.18, -.66, 2.74), (.20, .16, .26), rot(0, 20, 0), mat='flesh', bone='chest', k=.05))
vine([(-.60, -.50, 2.86), (-.82, -.28, 2.98), (-1.02, -.02, 2.92), (-1.14, .06, 2.62), (-1.10, .10, 2.22)], [.10, .09, .075, .055, .025], ['chest', 'uparm_l'])
vine([(-1.0, .10, 2.06), (-1.16, .08, 1.86), (-1.20, .30, 1.70), (-1.14, .48, 1.62), (-1.08, .62, 1.62)], [.055, .06, .05, .04, .02], ['uparm_l', 'forearm_l', 'hand_l'])
vine([(-.92, -.10, 2.0), (-.88, .06, 1.72), (-.90, .32, 1.52), (-1.0, .52, 1.42)], [.04, .05, .042, .018], ['forearm_l', 'hand_l'])
vine([(1.18, -.02, 2.14), (1.24, .10, 1.92), (1.20, .30, 1.78), (1.10, .40, 1.70)], [.03, .045, .04, .016], ['uparm_r', 'forearm_r'])
vine([(.30, .24, 1.70), (.36, .20, 1.40), (.56, .28, 1.14), (.66, .20, .90), (.62, .12, .60), (.52, .16, .36)], [.04, .05, .045, .04, .034, .014], ['hips', 'thigh_r', 'shin_r'])
vine([(-.24, -.20, 1.70), (-.34, -.22, 1.40), (-.56, -.20, 1.12), (-.60, -.02, .86), (-.50, -.12, .56), (-.42, -.20, .34)], [.05, .065, .055, .05, .04, .016], ['hips', 'thigh_l', 'shin_l'])
vine([(-.30, .34, 2.02), (-.10, .36, 1.90), (.06, .34, 1.78), (.16, .26, 1.64)], [.03, .036, .03, .014], ['chest', 'hips'])
vine([(-.46, .30, 2.70), (-.34, .30, 2.56), (-.30, .22, 2.40), (-.28, .10, 2.22)], [.035, .026, .024, .03], 'chest')
vine([(.40, .10, 3.06), (.22, .20, 2.98), (.10, .16, 2.90), (.06, .02, 2.86)], [.035, .028, .024, .03], 'chest')
S.add(Tube([(0, -.28, 2.98), (0, -.10, 2.92), (0, .02, 2.86)], [.10, .07, .05], n=6, mat='gum', bone=['chest', 'miner_head'], k=.04))
# sacs forced between the panels
for x, y, z, r, bn in ((.56, -.22, 2.90, .085, 'chest'), (.62, -.30, 2.99, .06, 'chest'), (-.56, -.66, 2.86, .10, 'chest'), (-.46, -.74, 2.98, .075, 'chest'), (-.60, -.52, 2.96, .07, 'chest'),
                       (.56, -.70, 2.12, .085, 'chest'), (.50, -.76, 2.24, .06, 'chest'), (-.42, .24, 2.10, .055, 'chest'), (-.36, .28, 2.17, .042, 'chest'), (.95, .10, 2.10, .055, 'uparm_r'),
                       (-.62, .20, .98, .065, 'shin_l'), (-.61, .10, 1.04, .05, 'shin_l'), (-.93, .10, 1.92, .06, 'forearm_l'), (.14, -.52, 3.20, .06, 'chest'), (-.10, -.60, 3.18, .075, 'chest'),
                       (-.74, -.52, 2.78, .12, 'chest'), (-.66, -.66, 2.66, .085, 'chest'), (-.78, -.40, 2.64, .07, 'chest'), (-.70, .02, 3.06, .075, 'chest'), (-.80, .06, 2.98, .055, 'chest'),
                       (-1.22, .22, 1.84, .075, 'forearm_l'), (-1.20, .34, 1.76, .055, 'forearm_l'), (-.52, -.18, 1.20, .07, 'thigh_l'), (-.58, -.12, 1.12, .05, 'thigh_l'),
                       (.60, .30, 1.10, .055, 'thigh_r'), (.40, -.12, 1.74, .055, 'hips'), (.44, -.02, 1.70, .04, 'hips')):
    S.add(Ell((x, y, z), (r, r, r * 1.12), mat='amber', bone=bn, k=.022))
    S.add(Torus((x * .985, y * .97, z - r * .35), r * .85, r * .32, look(V(x, y * .4, 0) + V(0, 0, .3)) @ rot(90), mat='flesh', bone=bn, k=.03))
# rims round the four cores
for p, r, R, bn in (((0, -.60, 2.42), .235, BACK, 'chest'), ((0, .235, 1.98), .165, FRONT, 'chest'), ((1.055, -.08, 2.40), .155, RIGHT, 'uparm_r'), ((-1.055, -.08, 2.40), .155, LEFT, 'uparm_l')):
    S.add(Torus(p, r, .042, R, mat='flesh', bone=bn, k=.04, disp=lambda q, P: .014 * np.sin(np.arctan2(q[:, 0], q[:, 1]) * 9), amp=.016))
    S.add(Cyl(V(p) - R[:, 2] * .07, r * 1.05, .07, R, r=.03, mat='flesh', bone=bn, k=.03))
# parasite limbs over the shoulders
for n, q in PL.items():
    q = [V(x) for x in q]
    ch = ['chest', n + '1_r', n + '2_r']
    r0 = .062 if n == 'pa' else .055
    S.add(Tube([q[0] - V(0, .02, .10), q[0], q[0] * .5 + q[1] * .5 + V(.05, -.03, .03), q[1]], [r0 * 1.2, r0, r0 * .62, r0 * .78], n=9, mat='chitin', bone=ch, k=.03,
               disp=lames(5, .012, .1, 1, spread=2.4), amp=.016), mirror=True)
    S.add(Tube([q[1], q[1] * .5 + q[2] * .5 + V(.06, .03, .08), q[2]], [r0 * .78, r0 * .52, .016], n=9, mat='chitin', bone=ch[1:], k=.02, disp=lames(6, .010, 0, 1, spread=2.4), amp=.014),
          mirror=True)
S.warp = lambda P, M_: noise(P, 9, 1) * .009 + noise(P, 24, 2) * .004
S.tset = 1
M.add_scene(S, int(opt.get('tris', 13500)), .0125, tau=.05, smooth=4, tset=1)
for n, q in PL.items():
    q = [V(x) for x in q]
    d = unit(q[2] - q[1])
    p = horn([q[2] - d * .06, q[2] + d * .06 + V(0, .03, 0), q[2] + d * .20 + V(-.05, .0, -.06)], [.022, .019, .002], 'bone', n + '2_r', n=6, k=6)
    p.tset = 1
    add(p, mirror=True)
    for i in range(3):
        o = q[1] * (1 - i * .22) + q[2] * i * .22
        p = horn([o, o + V(.03, -.02, .07), o + V(.05, -.08, .13 - i * .02)], [.018, .012, .001], lambda v, st: {'chitin': 1 - sstep(.4, .9, st[:, 0]), 'bone': sstep(.4, .9, st[:, 0])}, n + '2_r', n=4, k=5)
        p.tset = 1
        add(p, mirror=True)
# spines on the hump, strands hanging from it
for i in range(9):
    u = i / 8
    p = V(-.12 - .62 * u, -.62 + .22 * u + rng.uniform(-.05, .05), 3.10 - .08 * u)
    q = horn([p, p + V(-.03, -.05, .10), p + V(-.09, -.15, rng.uniform(.16, .26))], [.030, .021, .002],
             lambda v, st: {'chitin': 1 - sstep(.4, .95, st[:, 0]), 'bone': sstep(.4, .95, st[:, 0])}, 'chest', n=5, k=6)
    q.tset = 1
    add(q)
for i in range(16):
    x, y, z, bn = [(-.62, -.40, 2.55, 'chest'), (.92, .30, 1.66, 'forearm_r'), (-.96, .30, 1.62, 'forearm_l'), (.30, .34, 1.86, 'chest'), (-.24, .36, 1.88, 'chest'), (.0, -.74, 2.02, 'chest'),
                   (-.44, .16, 1.34, 'thigh_l'), (.50, .30, 1.10, 'thigh_r')][i % 8]
    x, y = x + rng.uniform(-.07, .07), y + rng.uniform(-.06, .06)
    L = rng.uniform(.10, .30)
    q = horn([(x, y, z + .06), (x + rng.uniform(-.02, .02), y + .01, z - L * .5), (x + rng.uniform(-.03, .03), y, z - L)], [.013, .008, .004], 'gum' if i % 3 else 'flesh', bn, n=5, k=5)
    q.tset = 1
    add(q)
# cores
for n, c, r, bn in (('core_back', (0, -.62, 2.42), (.21, .115, .23), 'core_back'), ('core_chest', (0, .27, 1.98), (.15, .095, .15), 'core_chest'),
                    ('core_arm_r', (1.085, -.08, 2.40), (.085, .14, .15), 'core_arm_r'), ('core_arm_l', (-1.085, -.08, 2.40), (.085, .14, .15), 'core_arm_l')):
    T = Scene(MATS)
    r = V(r)
    T.add(Ell(c, r, mat='amber', bone=bn, k=.02))
    for i in range(9):
        d = rng.normal(size=3)
        d /= np.linalg.norm(d)
        T.add(Ell(V(c) + r * d * .74, r * rng.uniform(.34, .56), mat='amber', bone=bn, k=.018))
    T.warp = lambda P, M_: noise(P, 16, 3) * .009
    M.add_scene(T, 420, .012, obj=n, tset=1, smooth=0, uvw=1.3)

# --- the miner ------------------------------------------------------------------------------------------------------
W = Scene(MATS)
MB = ['miner', 'miner_head']
W.add(Tube([(0, -.12, 2.04), (0, -.10, 2.24), (0, -.05, 2.44), (0, .0, 2.55)], [.145, .135, .165, .085], n=8, flat=(1.12, .78), up=FW, mat='cloth', bone='miner', k=.04))
W.add(Ell((0, .055, 2.345), (.085, .075, .115), mat='gum', bone=None, op='cut', k=.02))
W.add(Ell((.01, .0, 2.34), (.062, .05, .085), mat='amber', bone='miner', k=.01))
for i in range(5):
    z = 2.43 - i * .042
    for x in (-1, 1):
        W.add(Tube([(x * .10, .035, z + .01), (x * .085, .085, z), (x * (.030 + .006 * i), .115 + .012 * (i % 2), z - .012)], [.010, .0095, .006], n=6, mat='bone', bone='miner', k=.008))
W.add(Tube([(.17, -.04, 2.50), (.27, .06, 2.38), (.31, .14, 2.26)], [.062, .052, .044], n=6, mat='cloth', bone='miner', k=.03))
W.add(Tube([(.31, .14, 2.26), (.33, .24, 2.20), (.31, .33, 2.21)], [.043, .034, .024], n=6, mat='skin', bone='miner', k=.012))
W.add(Tube([(-.17, -.04, 2.50), (-.26, .03, 2.33), (-.30, .16, 2.18)], [.062, .052, .046], n=6, mat='cloth', bone='miner', k=.03))
W.add(Tube([(-.30, .16, 2.18), (-.31, .25, 2.14), (-.30, .29, 2.13)], [.040, .034, .03], n=5, mat='flesh', bone='miner', k=.012))
for i in range(4):
    W.add(Tube([(.285 + i * .017, .32, 2.215), (.278 + i * .019, .375, 2.205), (.276 + i * .020, .385, 2.165)], [.0095, .009, .006], n=5, mat='skin', bone='miner', k=.006))
W.add(Tube([(.09, -.08, 2.05), (.14, .12, 2.09), (.14, .22, 2.04)], [.085, .072, .055], n=6, mat='cloth', bone='miner', k=.03), mirror=True)
# neck and skull, one side swallowed
W.add(Tube([(0, .0, 2.53), (0, .035, 2.62)], [.052, .047], n=4, mat='skin', bone=MB, k=.02))
HC = V(0, .065, 2.715)
W.add(Ell(HC + V(0, -.012, .025), (.075, .092, .088), mat='skin', bone='miner_head', k=.02, detail=.9))
W.add(Ell(HC + V(0, .052, -.045), (.052, .044, .058), mat='skin', bone='miner_head', k=.03, detail=.9))
W.add(Tube([HC + V(-.055, .015, -.055), HC + V(-.036, .070, -.118), HC + V(0, .090, -.128), HC + V(.036, .070, -.118), HC + V(.055, .015, -.055)], [.016, .017, .020, .017, .016], n=10, mat='skin', bone='miner_head', k=.018, detail=.9))
W.add(Ell(HC + V(0, .088, -.082), (.028, .040, .028), mat='gum', bone=None, op='cut', k=.012))
for x in (-1, 1):
    W.add(Ell(HC + V(x * .031, .090, .010), (.020, .026, .017), mat='gum', bone=None, op='cut', k=.010))
    W.add(Tube([HC + V(x * .010, .090, .030), HC + V(x * .035, .088, .034), HC + V(x * .062, .062, .022)], [.010, .011, .009], n=5, mat='skin', bone='miner_head', k=.012, detail=.9))
    W.add(Ell(HC + V(x * .047, .062, -.026), (.019, .026, .014), mat='skin', bone='miner_head', k=.014, detail=.9))
W.add(Tube([HC + V(0, .092, .020), HC + V(0, .108, -.018)], [.010, .013], n=4, mat='skin', bone='miner_head', k=.012, detail=.9))
for i in range(6):
    W.add(Ell(HC + V((i - 2.5) * .010, .100 - abs(i - 2.5) * .003, -.058), (.0048, .005, .010), mat='bone', bone='miner_head', k=.003, detail=.9))
    W.add(Ell(HC + V((i - 2.5) * .010, .096 - abs(i - 2.5) * .003, -.106), (.0048, .005, .009), mat='bone', bone='miner_head', k=.003, detail=.9))
for d in ((-.055, .045, .045, .034), (-.072, .010, .010, .038), (-.058, .055, -.005, .022), (-.050, -.02, .075, .036), (-.075, .03, -.045, .024)):
    W.add(Ell(HC + V(d[:3]), d[3], mat='amber', bone='miner_head', k=.014))
W.add(Tube([HC + V(-.05, .06, .03), HC + V(-.02, .10, .05), HC + V(.02, .098, .055)], [.014, .010, .004], n=6, mat='flesh', bone='miner_head', k=.012))
W.add(Tube([HC + V(-.07, .02, -.05), (-.10, .04, 2.58), (-.15, -.02, 2.46), (-.24, -.16, 2.34)], [.024, .028, .032, .03], n=8, mat='flesh', bone=MB, k=.02))
W.add(Tube([(.14, -.02, 2.50), (.20, -.12, 2.62), (.24, -.24, 2.74)], [.02, .028, .035], n=6, mat='flesh', bone=['miner', 'chest'], k=.02))
# helmet, cracked, lamp still on
Hm = Scene(MATS)
RH = rot(-6, 5, 0)
Hm.add(Shell(HC + V(0, -.014, .040), (.098, .118, .100), RH, th=.006, cut=lambda q: -q[:, 2] - .012, soft=.008, mat='paint', bone='miner_head', k=.006))
Hm.add(Cyl(HC + V(0, .010, .034), .128, .005, RH, r=.004, mat='paint', bone='miner_head', k=.012))
Hm.add(Cyl(HC + V(0, .0, .030), .098, .06, RH, r=.01, mat=None, bone=None, op='cut', k=.004))
Hm.add(Tube([HC + V(0, -.11, .10), HC + V(0, 0, .148), HC + V(0, .09, .105)], [.010, .012, .010], n=8, mat='paint', bone='miner_head', k=.012))
M.add_scene(W, 4200, .0065, tau=.03, smooth=2, tset=1, uvw=2.0)
M.add_scene(Hm, 700, .005, tau=.03, smooth=0, uvw=1.6)
add(lathe([(.012, -.02), (.026, -.015), (.030, .012), (.024, .016)], HC + V(0, .128, .090), FRONT @ rot(-10), 'dark', 'miner_head', k=10))
add(lathe([(.024, .012), (.010, .020)], HC + V(0, .128, .090), FRONT @ rot(-10), 'lamp', 'miner_head', k=10, cap0=False, name='lens'))
for x in (-1, 1):
    add(rod((x * .30, .30, 2.02), (x * .30, .36, 2.24), .014, 'steel', 'chest', k=7))
# straps
for x in (-1, 1):
    st_ = sheet(np.array([[(x * .09 - .018, .035 + .05 * np.sin(u * 3), 2.52 - u * .40), (x * .09 + .018, .035 + .05 * np.sin(u * 3), 2.52 - u * .40)] for u in np.linspace(0, 1, 7)])[:, ::(-1)], .008, 'dark', 'miner')
    add(*st_)

NAMES = [p.name for p in M.parts]


# --- surface --------------------------------------------------------------------------------------------------------------
import foreman_paint

if __name__ == '__main__':
    M.make(args, foreman_paint.painter(M), size=int(opt.get('size', 2048)), cage=.02, sdf_ao=.07)
    M.armature()
    M.build_objects(emission=float(opt.get('emission', 4)))
    info = {}
    if 'noanim' not in args:
        import foreman_anim
        info = foreman_anim.make(M)
    M.export(info)
