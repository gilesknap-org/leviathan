"""Arc lance: a salvage welder that should have been retired. A glowing chamber inside a copper coil sits where you can
watch it; two bent electrodes on ceramic insulators at the front; vents along the top open to dump heat.
Origin: web of the grip."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix

ID = 'fp_arc'
EMIT = 2.5
T = Matrix.Translation
LEFT = Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))).to_4x4()
HOLD = T((.208, .392, -.240)) @ rot(4, -4, 4)
CZ = .068                           # chamber axis height
BONES = {
    'core': ('weapon', T((0, .135, CZ))),
    'vent_l': ('weapon', T((-.0215, .012, .1040))),
    'vent_r': ('weapon', T((.0215, .012, .1040))),
    'handle': ('weapon', T((-.036, .020, .062))),
    'prong_l': ('weapon', T((-.024, .268, CZ))),
    'prong_r': ('weapon', T((.024, .268, CZ))),
    'trigger': ('weapon', T((0, .036, .012))),
    'needle': ('weapon', None),
}
_g = V((-.024, -.044, .118))
_z = (HOLD.inverted() @ V((0, 0, 0)) - _g).normalized() + V((0, 0, .35))
_z.normalize()
_y = (V((0, 0, 1)) - _z * _z.z).normalized()
GAUGE = Matrix((_y.cross(_z), _y, _z)).transposed().to_4x4()
GAUGE.translation = _g
BONES['needle'] = ('weapon', GAUGE)
EMPTIES = {'muzzle': ('weapon', T((0, .420, CZ))), 'eject': ('weapon', T((0, .012, .115)) @ rot(90))}
META = {'magazine': 0, 'heat': True}


def gauge(k):
    i0 = k.mark()
    k.prism([(-.0190, -.0150), (.0190, -.0150), (.0190, .0110), (.0150, .0150), (-.0150, .0150), (-.0190, .0110)], -.008, .005, 'dark', bevel=.0016, segs=2,
            m=Matrix(((0, 1, 0, 0), (0, 0, 1, 0), (1, 0, 0, 0), (0, 0, 0, 1))))
    # heat bar: ten lit segments over a dial, needle in front
    k.box((0, -.0010, .0051), (.0320, .0230, .0006), 'dial_dim', bevel=0)
    for i in range(11):
        a = 62 - 124 * i / 10
        r = rot(0, 0, a)
        k.box(V((0, -.0095, 0)) + r @ V((0, .0168, .0056)), (.0022, .0042, .0006), 'heat' if i > 7 else 'ink', 'weapon', 0, 1, r)
    r = V((0, -.0095, .0066))
    k.box(r + V((0, .0080, 0)), (.0012, .0165, .0007), 'dialred', 'needle', 0)
    k.cyl(r - V((0, 0, .001)), r + V((0, 0, .0016)), .0030, 'dark', 'needle', 10, .0004)
    k.xform(k.since(i0), GAUGE)


def prong(k, s):
    b = 'prong_l' if s < 0 else 'prong_r'
    x = s * .024
    for i, (r, y) in enumerate(((.0125, .262), (.0112, .2715), (.0100, .2805))):  # stacked insulator skirts
        k.lathe([(r * .66, 0), (r, .0012), (r, .0040), (r * .7, .0082)], (x, y, CZ), (0, 1, 0), 'ceramic', b, 18, cap=False, sharp=60)
    k.lathe([(.0070, 0), (.0070, .0075), (.0052, .009)], (x, .2885, CZ), (0, 1, 0), 'copper', b, 6)
    k.tube([(x, .292, CZ), (x + s * .004, .318, CZ), (x + s * .003, .350, CZ), (x - s * .008, .380, CZ), (x - s * .0135, .404, CZ)], .0052, 'copper', b, 10, 5,
           rf=lambda t: 1 if t < .7 else 1 - (t - .7) * 1.5)
    k.ring((x + s * .003, .342, CZ), (0, 1, 0), .0050, .0016, .010, 'steel', b, 12)


def model(k):
    # -- body: a transformer case with a cut-down welder's frame
    body = [(-.076, .036), (-.060, .016), (.020, .016), (.026, .009), (.074, .009), (.088, .024), (.088, .098), (.076, .104), (-.058, .104), (-.076, .088)]
    b = k.prism(body, -.0290, .0290, 'cream', bevel=0)
    sl = [k.box((s * .0140, .012, .108), (.0150, .092, .020), 'cream', bevel=0) for s in (-1, 1)]
    k.cut(b, *sl)
    k.bevel(b, .0036, 2)
    for s in (-1, 1):
        k.box((s * .0140, .012, .0985), (.0140, .090, .001), 'void', bevel=0)
        for i in range(8):  # hot fins under the vent flaps
            k.box((s * .0140, -.026 + i * .0108, .1005), (.0130, .0022, .0050), 'heat' if i % 2 else 'copper', bevel=0)
        n = 'vent_l' if s < 0 else 'vent_r'
        k.box((s * .0140, .012, .1055), (.0148, .0920, .0026), 'steel', n, .0008, 1)
        for i in range(5):
            k.box((s * .0140, -.024 + i * .018, .1072), (.0110, .0060, .0016), 'dark', n, .0005, 1)
        x = s * .0290
        k.prism([(-.062, .028), (.066, .028), (.078, .040), (.078, .086), (-.062, .086)], x, x + s * .0030, 'dark', bevel=.0010, segs=2)
        for y, z in ((-.056, .034), (-.056, .080), (.072, .080), (.062, .034)):
            k.bolt((x + s * .0030, y, z), (s, 0, 0), .0032, 'steel', kind='slot')
        for i in range(5):  # hazard chevrons
            k.prism([(-.048 + i * .022, .070), (-.038 + i * .022, .070), (-.030 + i * .022, .082), (-.040 + i * .022, .082)], x + s * .0028, x + s * .0034, 'ochre', bevel=0)
    k.text('ARC-3', .0120, T((-.0322, .036, .049)) @ LEFT, 'stencil')
    k.text('DO NOT LOOK AT TIP', .0048, T((-.0322, .010, .036)) @ LEFT, 'stencil')
    # crank handle for the vents, left side
    k.lathe([(.0120, 0), (.0120, .0040), (.0080, .0060)], (-.0320, .020, .062), (-1, 0, 0), 'steel', seg=18)
    k.box((-.0400, .002, .062), (.0050, .046, .0085), 'steel', 'handle', .0014, 2)
    k.cyl((-.0360, .020, .062), (-.0440, .020, .062), .0072, 'dark', 'handle', 14)
    k.lathe([(.0050, 0), (.0078, .003), (.0082, .012), (.0070, .020), (.0040, .022)], (-.0420, -.017, .062), (-1, 0, 0), 'redrub', 'handle', 14)
    # -- rear: cable gland and breaker
    k.lathe([(.0220, 0), (.0220, .008), (.0180, .012), (.0150, .012)], (0, -.074, .062), (0, -1, 0), 'steel', seg=24)
    for i in range(5):
        a = math.radians(72 * i + 20)
        k.bolt((math.cos(a) * .0185, -.0850, .062 + math.sin(a) * .0185), (0, -1, 0), .0022, 'dark', kind='cap')
    k.lathe([(.0145, -.002), (.0145, .006), (.0110, .008), (.0110, .012), (0, .012)], (0, -.084, .062), (0, -1, 0), 'copper', seg=18, cap=False)
    # -- chamber: glowing tube, glass ends, coil of copper bar round it
    k.lathe([(.0130, -.046), (.0165, -.040), (.0178, -.020), (.0180, 0), (.0178, .020), (.0165, .040), (.0130, .046)], (0, .135, CZ), (0, 1, 0), 'arcglow', 'core', 20, sharp=80)
    turns, n = 6.0, 84
    pts = []
    for i in range(n + 1):
        a = 2 * math.pi * turns * i / n
        pts.append((.0290 * math.cos(a), .0965 + .078 * i / n, CZ + .0290 * math.sin(a)))
    k.tube(pts, .0046, 'copper', seg=8, n=1)
    for y in (.0905, .1800):
        k.lathe([(.0350, 0), (.0372, .001), (.0372, .0070), (.0350, .0080)], (0, y, CZ), (0, 1, 0), 'ceramic', seg=28)
    for i in range(3):  # cage bars
        a = math.radians(30 + 120 * i)
        c = V((math.cos(a) * .0385, 0, CZ + math.sin(a) * .0385))
        k.cyl(c + V((0, .088, 0)), c + V((0, .192, 0)), .0032, 'steel', seg=10)
        for y in (.090, .190):
            k.bolt(c + V((0, y, 0)), (0, -1 if y < .1 else 1, 0), .0042, 'brass')
    # -- front block and shroud
    k.prism([(.188, .034), (.246, .038), (.258, .050), (.258, .086), (.246, .098), (.188, .102)], -.0400, .0400, 'cream', bevel=.0070, segs=3)
    k.box((0, .2575, CZ), (.066, .006, .032), 'dark', bevel=.002)
    for s in (-1, 1):
        for z in (.046, .090):
            k.bolt((s * .0400, .222, z), (s, 0, 0), .0036, 'steel')
        k.prism([(.200, .058), (.240, .058), (.246, .066), (.240, .078), (.200, .078)], s * .0398, s * .0424, 'dark', bevel=.0008, segs=1)
        prong(k, s)
    # gas nozzle between the prongs
    k.pipe((0, .255, CZ), (0, .322, CZ), .0085, .0055, 'brass', seg=14, depth=.03)
    k.ring((0, .318, CZ), (0, 1, 0), .0084, .0014, .0060, 'steel', seg=14)
    # -- fore-grip: transverse-ribbed tube under the coil
    k.lathe([(.0150, 0), (.0170, .002), (.0170, .108), (.0150, .110)], (0, .088, .012), (0, 1, 0), 'ribrub', seg=20)
    for y in (.086, .194):
        k.box((0, y, .026), (.020, .010, .038), 'steel', bevel=.0016)
    # -- cables: body to front block on the left, power lead from the rear under the arm
    k.hose([(-.0300, .058, .092), (-.044, .076, .106), (-.056, .120, .116), (-.054, .170, .110), (-.044, .200, .094), (-.0400, .212, .084)], .0062, 'cable', seg=9, n=4, end='copper')
    k.hose([(.0300, .060, .092), (.046, .080, .100), (.054, .125, .104), (.050, .175, .100), (.0405, .205, .088)], .0050, 'hose', seg=8, n=4)
    k.hose([(.012, -.080, .046), (.022, -.112, .020), (.030, -.120, -.050), (.040, -.090, -.150), (.050, -.060, -.300)], .0085, 'cable', seg=10, n=4, end='copper')
    # sight
    k.box((0, .082, .1060), (.016, .010, .005), 'dark', bevel=.001)
    k.prism([(.078, .107), (.086, .107), (.084, .1160), (.080, .1160)], -.0014, .0014, 'dark', bevel=.0005, segs=1)
    gauge(k)
    k.cyl((-.0200, -.046, .100), (-.0230, -.045, .113), .0050, 'steel', seg=10)
    # -- grip
    k.prism([(-.026, .022), (.020, .022), (.017, .004), (.010, -.014), (.0055, -.034), (-.002, -.070), (-.007, -.092), (-.016, -.099), (-.044, -.092), (-.046, -.084),
             (-.036, -.050), (-.031, -.024), (-.034, -.006), (-.042, .008)], -.0160, .0160, 'dark', bevel=.0065, segs=3)
    for s in (-1, 1):
        k.prism([(-.024, -.012), (.004, -.012), (-.001, -.036), (-.0085, -.072), (-.0125, -.086), (-.035, -.080), (-.029, -.052), (-.0245, -.028)], s * .0145, s * .0188, 'griprub', bevel=.0020, segs=2)
    k.tube([(0, .018, .012), (0, .0195, -.006), (0, .026, -.021), (0, .042, -.0265), (0, .060, -.021), (0, .068, -.004), (0, .069, .012)], .0042, 'steel', seg=8, n=3)
    k.prism([(.030, .016), (.040, .016), (.0405, .002), (.0445, -.012), (.0400, -.0135), (.0345, -.004), (.032, .006)], -.0042, .0042, 'copper', 'trigger', .0014, 2)


def V6(*a):
    return np.array(a, float)


O6 = (0,) * 6


def clips(k):
    solid = anim.bvh_of(k.parts, exclude=('vent_l', 'vent_r', 'handle', 'trigger', 'needle', 'core'))
    RH = anim.grip('r', (0, -.012, -.030), (0, .22, .975), (1, -.18, 0), .018, y=.080)
    r_hold = anim.close(RH, 'r', solid, digits=('middle', 'ring', 'pinky', 'thumb'), start=pose((6, 10, 20, -8, 10), (30, 40, 20)), fixed={'index': (34, 52, 26, -2)})
    r_fire = padd(r_hold, index=(2, 14, 12))
    r_off = padd(r_hold, index=(-22, -30, -10))
    LH = anim.grip('l', (0, .146, .012), (0, -1, 0), (-.70, 0, -.71), .0165, y=.078, skew=-16)
    l_hold = anim.close(LH, 'l', solid, digits=anim.DIG, start=pose((0, 10, 16, 8, -8), (30, 40, 20)))
    # pinch on the crank knob
    KH = anim.grip('l', (-.052, -.017, .062), (0, .35, .95), (-1, -.15, .1), .008, y=.122, skew=4, depth=.014)
    l_knob = pose((24, 24, 22, -6, 0), (40, 46, 26), (46, 50, 28), (52, 54, 30), (56, 56, 32))
    rk, lk = [(0, 'w', RH, r_hold)], [(0, 'w', LH, l_hold)]

    def hum(t, P):
        return {'core': lambda t: (0, 0, 0, 0, 0, 0)}

    def idle(t, P=4.):
        return (.0010 * wave(t, P, 1, .2), .0012 * wave(t, P, 2, .1), .0030 * wave(t, P), .35 * wave(t, P, 1, .15), .35 * wave(t, P, 1, .4), .25 * wave(t, P, 1, .55))
    nd = lambda a: (0, 0, 0, 0, 0, a)
    COLD = 50.
    idle_ = Clip('idle', 4., idle, {'needle': lambda t: nd(COLD + 1.5 * wave(t, 4, 5) + .8 * wave(t, 4, 11)), 'core': lambda t: (0, 0, 0, 0, 90 * t, 0)},
                 right=Hand('r', [(0, 'w', RH, r_hold), (2, 'w', RH, padd(r_hold, index=(-3, -4, 0))), (4, 'w', RH, r_hold)]),
                 left=Hand('l', [(0, 'w', LH, l_hold), (1.7, 'w', LH, padd(l_hold, index=(-4, -4, 0))), (2.3, 'w', LH, l_hold), (4, 'w', LH, l_hold)]), loop=True)

    def shake(t, L):
        return V6(.0011 * wave(t, L, 13), .0016 * wave(t, L, 9, .3) - .010, .0013 * wave(t, L, 11, .1) + .002, .35 * wave(t, L, 7) + 1.1, .4 * wave(t, L, 9, .2), .3 * wave(t, L, 8, .6))
    fire = Clip('fire', .40, lambda t: V6(0, -.026, .007, 3.6, -1.6, .8) * bump(t, 0, .045) + shake(0, 1.) * float(anim.curve([(0, 0), (.06, 1), (.24, 1), (.4, 0)], t)[0]) + ringing(t, .16, 7, 9) * V6(0, .003, 0, -.8, 0, 0), {
        'needle': lambda t: nd(float(anim.curve([(0, COLD), (.10, 22), (.4, COLD)], t)[0])), 'core': lambda t: (0, 0, 0, 0, 900 * t, 0),
        'prong_l': lambda t: (0, 0, 0, 0, 0, 3 * bump(t, 0, .04)), 'prong_r': lambda t: (0, 0, 0, 0, 0, -3 * bump(t, 0, .04)),
        'trigger': [(0, (0, 0, 0, 18, 0, 0)), (.18, (0, 0, 0, 18, 0, 0)), (.28, O6)]},
        right=Hand('r', [(0, 'w', RH, r_fire), (.18, 'w', RH, r_fire), (.3, 'w', RH, r_hold)]), left=Hand('l', lk), marks={'recoil_peak': .045, 'recoil_end': .30})
    loop = Clip('fire_loop', 1., lambda t: shake(t, 1.), {
        'needle': lambda t: nd(4 + 5 * wave(t, 1, 6) + 3 * wave(t, 1, 11)), 'core': lambda t: (0, 0, 0, 0, 1080 * t, 0),
        'prong_l': lambda t: (0, 0, 0, 0, 0, .8 * wave(t, 1, 14)), 'prong_r': lambda t: (0, 0, 0, 0, 0, .8 * wave(t, 1, 13)), 'trigger': lambda t: (0, 0, 0, 18, 0, 0)},
        right=Hand('r', [(0, 'w', RH, r_fire)]), left=Hand('l', lk), loop=True)
    empty = Clip('fire_empty', .36, lambda t: (0, -.003 * bump(t, .02, .03), 0, -.9 * bump(t, .02, .03), 0, 0), {
        'needle': lambda t: nd(COLD - 90 * bump(t, .03, .05) + 6 * ringing(t, .1, 10, 9)), 'trigger': [(0, O6), (.04, (0, 0, 0, 18, 0, 0)), (.14, (0, 0, 0, 18, 0, 0)), (.24, O6)]},
        right=Hand('r', [(0, 'w', RH, r_hold), (.04, 'w', RH, r_fire, 'out'), (.15, 'w', RH, r_fire), (.28, 'w', RH, r_hold)]), left=Hand('l', lk), marks={'click': .04})

    # overheat vent, 1.95 s: crank down, flaps spring, let it breathe, crank back
    def rel_w(t):
        a = anim.curve([(0, O6), (.24, (-.030, -.026, .034, 13, 22, 8)), (.50, (-.034, -.034, .036, 17, 17, 9)), (.95, (-.026, -.026, .040, 11, 20, 8)), (1.22, (-.030, -.030, .036, 14, 24, 9)),
                        (1.46, (-.026, -.026, .030, 11, 20, 8)), (1.70, (.001, -.004, -.004, -2, -3, 0)), (1.95, O6)], t)
        a = a + bump(t, .44, .04) * V6(-.004, 0, -.012, -5, 3, 0) + bump(t, .50, .09) * V6(0, -.012, -.010, 3, 0, 0)
        a = a + .4 * V6(.002, .003, .002, .8, .8, .3) * ringing(t, .5, 13, 3.5)
        return a + bump(t, 1.40, .04) * V6(.004, 0, -.010, -4, -4, 0)
    crank = [(0, O6), (.30, O6), (.44, (0, 0, 0, -78, 0, 0)), (.50, (0, 0, 0, -72, 0, 0)), (1.22, (0, 0, 0, -74, 0, 0)), (1.40, (0, 0, 0, 3, 0, 0)), (1.46, O6), (1.95, O6)]

    def flap(s):
        return lambda t: (0, 0, 0, 0, s * float(anim.curve([(0, 0), (.42, 0), (.49, 112), (.56, 96), (.62, 104), (1.24, 102), (1.38, 0), (1.95, 0)], t)[0]), 0)
    KN = KH

    def on_crank(a):
        """Hand on the knob with the crank turned by a: it goes with the knob but only leans a little with the turn."""
        c, k0 = V((-.036, .020, .062)), V((-.014, -.037, 0))
        p = c + rot(a).to_3x3() @ k0
        return T(p) @ rot(a * .22) @ T(-c - k0) @ KN
    away = T((-.085, -.050, -.075)) @ LH @ rot(0, 0, 10)     # clear of the vents while they dump heat
    keys = [(0, 'w', LH, l_hold), (.03, 'w', LH, l_hold), (.28, 'w', KN, l_knob, 'io', (-.05, -.02, -.01)), (.31, 'w', KN, l_knob), (.375, 'w', on_crank(-42), l_knob, 'in'), (.44, 'w', on_crank(-78), l_knob, 'lin'),
            (.50, 'w', on_crank(-72), l_knob), (.74, 'w', away, anim.RELAX, 'io', (-.03, 0, .01)), (.98, 'w', away, anim.RELAX), (1.20, 'w', on_crank(-74), l_knob, 'io', (-.03, 0, .01)), (1.31, 'w', on_crank(-38), l_knob, 'in'),
            (1.40, 'w', on_crank(3), l_knob, 'lin'), (1.48, 'w', KN, l_knob), (1.72, 'w', LH, l_hold, 'io', (-.045, 0, -.01)), (1.95, 'w', LH, l_hold)]
    reload_ = Clip('reload', 1.95, rel_w, {
        'handle': crank, 'vent_l': flap(-1), 'vent_r': flap(1), 'core': lambda t: (0, 0, 0, 0, 720 * (1 - math.exp(-1.2 * t)), 0),
        'needle': lambda t: nd(float(anim.curve([(0, -58), (.5, -58), (1.35, COLD - 6), (1.5, COLD), (1.95, COLD)], t)[0]) + 3 * ringing(t, .5, 9, 5))},
        right=Hand('r', [(0, 'w', RH, r_hold), (.2, 'w', RH, r_off), (1.55, 'w', RH, r_off), (1.85, 'w', RH, r_hold)]), left=Hand('l', keys),
        marks={'open': .46, 'insert': 1.40, 'close': 1.40, 'ready': 1.72})
    down = (.02, -.10, -.36, -44, 12, -14)
    loose = padd(l_hold, index=(-20, -20, 0), middle=(-20, -20, 0), ring=(-20, -20, 0), pinky=(-20, -20, 0))
    draw = Clip('draw', .62, [(0, down), (.30, (.004, .010, .008, 6, -4, 2)), (.46, (0, -.002, -.005, -2, 1, 0)), (.62, O6)],
                {'needle': lambda t: nd(float(anim.curve([(0, 64), (.25, 64), (.42, COLD - 6), (.55, COLD)], t)[0])), 'core': lambda t: (0, 0, 0, 0, 300 * t, 0)},
                right=Hand('r', rk), left=Hand('l', [(0, 'w', LH @ tr((0, 0, -.03)), loose), (.14, 'w', LH @ tr((0, 0, -.03)), loose), (.36, 'w', LH, l_hold)]), marks={'ready': .46})
    holster = Clip('holster', .40, [(0, O6), (.08, (0, .004, .008, 2, 0, 0)), (.40, down)], {'needle': lambda t: nd(COLD)}, right=Hand('r', rk), left=Hand('l', lk))
    P = 2 / 3

    def sprint(t):
        s, c = wave(t, P), wave(t, P, 2, .1)
        return (-.055 + .017 * s, -.050 + .006 * c, -.032 + .012 * c, -13 + 2.6 * c, 15 + 3.5 * s, 33 + 3 * s)
    spr = Clip('sprint', P, sprint, {'needle': lambda t: nd(COLD + 3 * wave(t, P, 2))}, right=Hand('r', rk), left=Hand('l', lk), loop=True)
    insp = Clip('inspect', 3.2, [(0, O6), (.45, (-.050, -.014, .050, 14, 44, 16)), (1.05, (-.056, -.014, .054, 15, 51, 20)), (1.35, (-.054, -.014, .054, 15, 48, 18)), (1.90, (-.046, .018, .056, 8, -36, -16)),
                                 (2.40, (-.045, .020, .058, 7, -42, -19)), (2.90, (.002, 0, -.002, -1, 2, 1)), (3.2, O6)],
                {'needle': lambda t: nd(COLD + 3 * wave(t, 3.2, 4)), 'core': lambda t: (0, 0, 0, 0, 112.5 * t, 0)}, right=Hand('r', rk), left=Hand('l', lk), spring=(3.2, .62))
    melee = Clip('melee', .66, [(0, O6), (.12, (.030, -.080, .010, 6, -10, -10)), (.22, (-.115, .110, .050, 6, 34, 30)), (.28, (-.122, .098, .046, 5, 32, 28)), (.48, (-.010, -.018, -.006, -3, 4, 2)), (.66, O6)],
                 {'needle': lambda t: nd(COLD + 12 * ringing(t, .22, 9, 7))}, right=Hand('r', rk), left=Hand('l', lk), marks={'contact': .22})
    return [idle_, fire, loop, empty, reload_, draw, holster, spr, insp, melee]
