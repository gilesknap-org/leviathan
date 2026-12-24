"""Grapple: a winch launcher strapped along the left forearm. The fist holds a D-handle; the claw sits over the knuckles.
Weapon space here is the rest left forearm's frame: +Y to the fist, +Z off the back of the arm, origin at the wrist."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
import rig
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix

ID = 'fp_grapple'
EMIT = 1.5
T = Matrix.Translation
HOLD = T(rig.SHOULDER['l'] + V((0, rig.UPPER + rig.FORE, 0)))
FOLLOW = 'forearm_l'
Z0 = .088                           # barrel height over the arm
BONES = {
    'hook': ('weapon', T((0, .070, Z0))),
    'claw_a': ('hook', T((0, .118, Z0 + .0130))),
    'claw_b': ('hook', T((-.0113, .118, Z0 - .0065))),
    'claw_c': ('hook', T((.0113, .118, Z0 - .0065))),
    'reel': ('weapon', T((0, -.142, Z0 + .004))),
    'pawl': ('weapon', T((.030, -.096, Z0 + .030))),
}
EMPTIES = {'muzzle': ('weapon', T((0, .080, Z0))), 'line': ('hook', T((0, .020, Z0)))}
LEFT = Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))).to_4x4()
TOPR = Matrix(((0, -1, 0), (1, 0, 0), (0, 0, 1))).to_4x4()


def claw(k, a, bone):
    """One hinged fluke, folded back along the shank. a: angle round the shank."""
    pts = [(.112, .0085), (.124, .0085), (.132, .0135), (.120, .0230), (.094, .0290), (.078, .0270), (.072, .0215), (.086, .0225), (.104, .0190), (.112, .0140)]
    m = T((0, 0, Z0)) @ rot(0, a, 0)
    k.prism(pts, -.0036, .0036, 'steel', bone, .0012, 2, m=m)
    k.xform(k.cyl((-.0062, .118, .0120), (.0062, .118, .0120), .0036, 'dark', bone, 10, .0006), m)


def hook(k, bone='hook'):
    k.lathe([(.0060, -.045), (.0075, -.043), (.0075, .020), (.0095, .022), (.0095, .030), (.0070, .032), (.0070, .100)], (0, 0, Z0), (0, 1, 0), 'cleansteel', bone, 14)
    k.lathe([(.0125, .102), (.0140, .104), (.0140, .126), (.0110, .131), (.0105, .140), (.0050, .163), (0, .168)], (0, 0, Z0), (0, 1, 0), 'steel', bone, 16, cap=False)
    k.ring((0, .108, Z0), (0, 1, 0), .0138, .0010, .0040, 'red', bone, 16)
    for a, b in ((0, 'claw_a'), (-120, 'claw_b'), (120, 'claw_c')):
        claw(k, a, b)


def model(k):
    # -- saddle: two curved straps round the sleeve and a bed plate
    for y, r in ((-.092, .0560), (-.196, .0610)):
        k.ring((0, y, 0), (0, 1, 0), r, .0030, .026, 'tape', seg=24, up=(0, 0, 1))
        k.box((-.034, y, r - .004 - .010), (.018, .030, .0050), 'cleansteel', bevel=.0012, segs=1, r=rot(0, -38))
    k.prism([(-.222, .0560), (-.060, .0510), (-.052, .0580), (-.052, .0660), (-.222, .0690)], -.0270, .0270, 'dark', bevel=.0025, segs=2)
    # -- launcher body and barrel
    k.prism([(-.118, .064), (-.040, .064), (-.026, .072), (-.026, .108), (-.040, .116), (-.100, .116), (-.118, .104)], -.0215, .0215, 'ochre', bevel=.0036, segs=2)
    for s in (-1, 1):
        x = s * .0215
        k.prism([(-.108, .072), (-.044, .072), (-.036, .080), (-.036, .100), (-.044, .107), (-.092, .107), (-.108, .098)], x, x + s * .0028, 'dark', bevel=.0009, segs=1)
        for y, z in ((-.102, .077), (-.042, .077), (-.042, .102), (-.090, .102)):
            k.bolt((x + s * .0028, y, z), (s, 0, 0), .0028, 'steel', kind='cap')
    k.pipe((0, -.030, Z0), (0, .078, Z0), .0170, .0110, 'steel', seg=22, depth=.09, bevel=.0012)
    for y, m in ((-.018, 'brass'), (.066, 'brass')):
        k.ring((0, y, Z0), (0, 1, 0), .0168, .0030, .0110, m, seg=22)
    for i in range(3):
        k.ring((0, .012 + i * .014, Z0), (0, 1, 0), .0166, .0016, .0050, 'dark', seg=20)
    k.text('HD', .0150, T((0, -.066, .1164)) @ TOPR, 'stencil')
    k.text('LINE 30 M', .0060, T((-.0246, -.072, .0895)) @ LEFT, 'stencil')
    # gas cartridge on the outside
    k.lathe([(.0040, -.004), (.0100, 0), (.0118, .006), (.0118, .064), (.0098, .070), (.0050, .076)], (.0350, -.110, .083), (0, 1, 0), 'red', seg=16)
    k.ring((.0350, -.078, .083), (0, 1, 0), .0117, .0014, .008, 'steel', seg=16)
    k.hose([(.0350, -.036, .083), (.0360, -.018, .088), (.0290, -.008, .094), (.0170, -.012, .096)], .0036, seg=7, n=4)
    # ready lamp
    k.lathe([(.0068, 0), (.0068, .0030), (.0052, .0044)], (-.0120, -.040, .1150), (0, 0, 1), 'brass', seg=12)
    k.lathe([(.0050, .0040), (.0036, .0062), (0, .0070)], (-.0120, -.040, .1150), (0, 0, 1), 'heat', seg=10, cap=False)
    # -- winch
    for s in (-1, 1):
        k.lathe([(.0300, 0), (.0330, .0010), (.0330, .0044), (.0300, .0054)], (s * .0225 - .0027, -.142, Z0 + .004), (1, 0, 0), 'steel', 'reel', 26)
        for i in range(5):
            a = math.radians(72 * i)
            k.lathe([(.0052, 0), (.0052, .0006), (0, .0006)], (s * .0252, -.142 + math.cos(a) * .0205, Z0 + .004 + math.sin(a) * .0205), (s, 0, 0), 'void', 'reel', 10, cap=False)
        k.prism([(-.176, .062), (-.108, .062), (-.128, .098), (-.142, .104), (-.156, .098)], s * .0268, s * .0308, 'ochre', bevel=.0012, segs=1)
        k.bolt((s * .0308, -.142, Z0 + .004), (s, 0, 0), .0070, 'brass')
    for i in range(7):  # wound cable
        k.torus((-.0165 + i * .0055, -.142, Z0 + .004), (1, 0, 0), .0232, .0029, 'cable', 'reel', 16, 6)
    k.cyl((-.020, -.142, Z0 + .004), (.020, -.142, Z0 + .004), .0215, 'dark', 'reel', 14, 0)
    k.tube([(0, -.142, Z0 + .0300), (0, -.120, Z0 + .0290), (0, -.104, Z0 + .018)], .0026, 'cable', seg=6, n=3)
    k.prism([(-.106, .1160), (-.090, .1160), (-.092, .1210), (-.118, .1260), (-.121, .1225), (-.106, .1195)], .0260, .0310, 'steel', 'pawl', .0008, 1)
    # -- D-handle in the fist, joined to the saddle by a bent bar over the wrist
    for s in (-1, 1):
        k.tube([(s * .0230, -.056, .0600), (s * .0420, -.034, .0560), (s * .0540, .010, .0420), (s * .0560, .052, .0060), (s * .0550, .076, -.0260), (s * .0500, .080, -.0330)], .0052, 'steel', seg=8, n=4)
    k.cyl((-.0520, .080, -.0340), (.0520, .080, -.0340), .0118, 'griprub', seg=14, bevel=.002)
    for s in (-1, 1):
        k.ring((s * .0490, .080, -.0340), (1, 0, 0), .0112, .0022, .006, 'brass', seg=14)
    hook(k)


def V6(*a):
    return np.array(a, float)


O6 = (0,) * 6


def clips(k):
    solid = anim.bvh_of([o for o in k.parts if o['mat'] in ('griprub',)])
    HL = anim.grip('l', (0, .080, -.034), (1, 0, 0), (0, 0, 1), .0118, y=.080)
    # the handle is defined in the straight-wrist frame, so the hand must stay in line with the forearm
    hold = anim.close(Matrix.Translation((0, 0, 0)), 'l', solid, digits=anim.DIG, start=pose((22, 24, 34, -14, 26), (50, 70, 40)))
    if hold['index'][0] > 81:
        hold = pose((24, 30, 36, -12, 24), (58, 80, 44), (60, 82, 46), (62, 82, 46), (64, 82, 46))
    trig = padd(hold, thumb=(10, 12, 10))
    PARKR = tr((.24, .12, -.54), (30, 0, -14))
    rh = Hand('r', [(0, 'cam', PARKR, anim.RELAX)])
    S = V(rig.SHOULDER['l'])
    pole = V((-.75, -.10, -.60))

    def hand(wrist, d, up):
        """Left hand in line with the forearm: wrist position, pointing direction, back of the hand."""
        return rig.frame(V(wrist), V(d), V(up))
    # the forearm points from elbow to wrist, so take the hand's direction from the solved arm
    def straight(wrist, up, tilt=0.):
        """Hand carried on the forearm's own axis, so the launcher and the fist stay in line."""
        w = V(wrist)
        d = V((.2, 1, .2)).normalized()
        for _ in range(6):
            F = anim.solve_arm('l', rig.frame(w, d, V(up)), pole=pole)['forearm_l']
            d = F.col[1].to_3d()
        return rig.frame(w, d, V(up))
    UPV = (.34, -.28, .90)
    H0 = straight((-.165, .430, -.240), UPV)

    def mv(keys):
        """Hand keys from (time, wrist, up, pose[, ease])."""
        return Hand('l', [(q[0], 'cam', straight(q[1], q[2]), q[3], *q[4:]) for q in keys], pole)

    def track(f, L, ps=None):
        """Sampled hand path from f(t) -> (dx, dy, dz) about the hold, always re-solved straight."""
        n = round(L * 30)
        return Hand('l', [(i / 30, 'cam', straight(V((-.165, .430, -.240)) + V(f(i / 30)[:3]), V(UPV) + V((*f(i / 30)[3:5], 0)) if len(f(0)) > 3 else UPV), ps(i / 30) if ps else hold, 'lin') for i in range(n + 1)], pole)
    openc = lambda a: {'claw_a': lambda t: (0, 0, 0, a(t), 0, 0), 'claw_b': lambda t: rotv(-120, a(t)), 'claw_c': lambda t: rotv(120, a(t))}

    def rotv(ang, a):
        """Fluke hinge axis, turned round the shank."""
        ax = rot(0, ang, 0).to_3x3() @ V((1, 0, 0))
        e = Matrix.Rotation(math.radians(a), 3, ax).to_euler('YXZ')
        return (0, 0, 0, *[math.degrees(x) for x in e])
    P4 = 4.
    idle_ = Clip('idle', P4, None, {}, right=rh, left=track(lambda t: (.0012 * wave(t, P4, 1, .3), 0, .0035 * wave(t, P4)), P4), loop=True)
    # fire: the hook leaves in one frame and is parked out of sight; the reel screams
    GONE = 14.

    def fire_h(t):
        a, r = bump(t, 0, .04), ringing(t, .12, 5, 10)
        g = float(anim.curve([(0, 0), (.06, 1), (.5, 1)], t)[0])
        return (.010 * g, .030 * g - .070 * a + .006 * r, .022 * g + .022 * a - .004 * r)
    fly = lambda t: (0, min(GONE, 60 * max(0, t - .0)), 0, 0, 0, 0)
    fire = Clip('fire', .50, None, {'hook': fly, 'reel': lambda t: (0, 0, 0, -2400 * t + 0, 0, 0), 'pawl': lambda t: (0, 0, 0, 22 * bump(t, 0, .05), 0, 0)}, right=rh,
                left=track(fire_h, .5, lambda t: pmix(trig, hold, anim.ease((t - .15) / .2))), marks={'recoil_peak': .04, 'recoil_end': .34, 'hook_away': 0.})
    T0 = V(fire_h(.5))
    loop = Clip('fire_loop', .6667, None, {'hook': lambda t: (0, GONE, 0, 0, 0, 0), 'reel': lambda t: (0, 0, 0, 1080 * t / .6667, 0, 0), 'pawl': lambda t: (0, 0, 0, 8 * abs(wave(t, .6667, 6)), 0, 0)}, right=rh,
                left=track(lambda t: T0 + V((.0016 * wave(t, .6667, 5), .012 + .0030 * wave(t, .6667, 4), .010 + .0020 * wave(t, .6667, 7))), .6667, lambda t: trig), loop=True)
    empty = Clip('fire_empty', .36, None, {'reel': lambda t: (0, 0, 0, -12 * bump(t, .03, .03) + 0, 0, 0), 'pawl': lambda t: (0, 0, 0, 18 * bump(t, .03, .03), 0, 0)}, right=rh,
                 left=track(lambda t: (0, -.004 * bump(t, .03, .03), -.002 * bump(t, .03, .03)), .36, lambda t: pmix(hold, trig, bump(t, .02, .05))), marks={'click': .05})

    # reload: line comes home, hook slams into the barrel, right hand folds the flukes and thumps the pawl down
    def rl(t):
        return anim.curve([(0, T0), (.25, (.020, .010, .030)), (.60, (.040, -.030, .040)), (1.15, (.055, -.040, .050)), (1.45, (.050, -.036, .046)), (1.80, (0, 0, 0))], t) + bump(t, .52, .04) * np.array((0, -.045, .014)) + bump(t, 1.12, .04) * np.array((-.004, -.010, -.016))
    fl = lambda t: float(anim.curve([(0, -62), (.90, -62), (1.12, 4), (1.18, 0), (1.8, 0)], t)[0])
    hk = lambda t: (0, float(anim.curve([(0, GONE), (.10, 9.), (.34, 2.2), (.47, .10), (.52, -.006), (.56, .004), (.60, 0), (1.8, 0)], t)[0]), 0, 0, 0, 0)
    fist = pose((18, 24, 26, -8, 10), (40, 50, 26), (44, 54, 28), (48, 56, 30), (52, 58, 32))
    # right hand cups the folded flukes from the front right
    CUP = anim.grip('r', (0, .098, Z0), (-.25, .9, .35), (.75, .30, .60), .024, y=.092)
    cup_open = pose((-4, 4, 6, 8, 0), (16, 24, 12), (18, 26, 14), (20, 28, 14), (24, 30, 16))
    cup_shut = pose((8, 12, 14, 0, 0), (34, 42, 24), (38, 46, 26), (42, 48, 28), (46, 50, 30))
    reload_ = Clip('reload', 1.80, None, {'hook': hk, 'reel': lambda t: (0, 0, 0, 1440 * float(anim.curve([(0, 0), (.5, 1), (.54, 1)], t)[0]), 0, 0),
                                          'pawl': [(0, (0, 0, 0, 24, 0, 0)), (.52, (0, 0, 0, 24, 0, 0)), (.60, (0, 0, 0, -4, 0, 0)), (.66, O6)], **openc(fl)},
                   right=Hand('r', [(0, 'cam', PARKR, anim.RELAX), (.40, 'cam', PARKR, anim.OPEN), (.86, 'w', CUP @ tr((0, -.02, .035)), cup_open, 'io', (.05, -.02, .02)), (.94, 'w', CUP @ tr((0, 0, .012)), cup_open), (1.12, 'w', CUP, cup_shut, 'in'),
                                    (1.22, 'w', CUP, cup_shut), (1.62, 'cam', PARKR, anim.RELAX, 'io', (.05, 0, 0)), (1.8, 'cam', PARKR, anim.RELAX)]),
                   left=track(rl, 1.8), marks={'hook_home': .52, 'insert': .52, 'close': 1.12, 'ready': 1.45})
    # start of reload matches the end of fire: flukes sprang open in flight
    dn = (-.10, -.24, -.40)
    draw = Clip('draw', .50, None, {}, right=rh, left=track(lambda t: anim.curve([(0, dn), (.27, (.004, .008, .010)), (.38, (0, -.002, -.004)), (.5, (0, 0, 0))], t), .5), marks={'ready': .36})
    holster = Clip('holster', .36, None, {}, right=rh, left=track(lambda t: anim.curve([(0, (0, 0, 0)), (.07, (0, .004, .008)), (.36, dn)], t), .36))
    PS = 2 / 3
    spr = Clip('sprint', PS, None, {}, right=rh, left=track(lambda t: (-.030 + .020 * wave(t, PS), -.075 + .055 * wave(t, PS, 1, .1), -.040 + .030 * wave(t, PS, 1, .05) + .010 * wave(t, PS, 2)), PS), loop=True)
    insp = Clip('inspect', 2.8, None, {'reel': [(0, O6), (1.5, O6), (1.9, (0, 0, 0, 50, 0, 0)), (2.2, (0, 0, 0, 0, 0, 0))], **openc(lambda t: float(anim.curve([(0, 0), (.7, 0), (.86, -62), (.94, -56), (1.35, -58), (1.5, 0), (2.8, 0)], t)[0]))}, right=rh,
                left=track(lambda t: anim.curve([(0, (0, 0, 0, 0, 0)), (.5, (.050, -.050, .080, .10, -.45)), (1.4, (.056, -.052, .084, .20, -.55)), (1.9, (.060, -.050, .078, -.70, -.20)), (2.4, (.050, -.045, .070, -.60, -.1)), (2.8, (0, 0, 0, 0, 0))], t), 2.8))
    melee = Clip('melee', .55, None, {}, right=rh, left=track(lambda t: anim.curve([(0, (0, 0, 0)), (.10, (-.050, -.120, .010)), (.19, (.130, .080, .090)), (.25, (.135, .070, .080)), (.55, (0, 0, 0))], t), .55), marks={'contact': .19})
    return [idle_, fire, loop, empty, reload_, draw, holster, spr, insp, melee]
