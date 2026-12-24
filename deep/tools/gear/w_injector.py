"""Trauma injector. The left fist drives it into the self-sealing patch on the right forearm; the plunger empties a lit vial.
Space: +Y towards the needle, origin where the fist closes, plunger at -Y under the thumb."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
import rig
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix, aim, mcurve

ID = 'fp_injector'
EMIT = 2.
SIZE = 1024
T = Matrix.Translation
BACK_ = V((-1, 0, 0))             # back of the hand, weapon space
held = anim.held(BACK_)
HOLD = held((-.190, .390, -.165), (.62, .26, -.74), (-.80, -.30, -.52))
BONES = {'plunger': ('weapon', T((0, -.062, 0))), 'fluid': ('weapon', T((0, .078, 0))), 'needle': ('weapon', T((0, .108, 0)))}
EMPTIES = {'muzzle': ('needle', T((0, .140, 0)))}


def model(k, world=False):
    Y = (0, 1, 0)
    # grip barrel
    k.lathe([(.0120, -.058), (.0165, -.0565), (.0178, -.053), (.0178, -.046), (.0165, -.044), (.0165, .040), (.0178, .042), (.0178, .050), (.0160, .0520)], (0, 0, 0), Y, 'white', seg=20)
    k.lathe([(.0163, -.040), (.0174, -.039), (.0174, .035), (.0163, .036)], (0, 0, 0), Y, 'ribrub', seg=20, cap=False)
    # vial behind two guard bars
    k.lathe([(.0118, .050), (.0118, .094)], (0, 0, 0), Y, 'glass', seg=18)
    k.lathe([(.0121, .0), (.0121, .0380)], (0, .0530, 0), Y, 'fluid', 'fluid', 18)
    for i in range(3):
        a = 2 * math.pi * i / 3 + .5
        k.box((.0148 * math.cos(a), .072, .0148 * math.sin(a)), (.0034, .048, .0060), 'steel', bevel=.0010, segs=1, r=rot(0, -math.degrees(a)))
        k.bolt((.0165 * math.cos(a), .053, .0165 * math.sin(a)), (math.cos(a), 0, math.sin(a)), .0020, 'dark', kind='cap')
    k.lathe([(.0140, .0905), (.0172, .0920), (.0172, .1010), (.0150, .1050), (.0120, .1080), (.0060, .1080)], (0, 0, 0), Y, 'steel', seg=20)
    k.ring((0, .0965, 0), Y, .0170, .0006, .0040, 'red', seg=20, bevel=0)
    # sprung needle and its shroud
    k.lathe([(.0052, .100), (.0052, .1120), (.0034, .1140), (.0010, .1150), (.0010, .1360), (0, .1400)], (0, 0, 0), Y, 'cleansteel', 'needle', 10, cap=False)
    # plunger
    k.cyl((0, -.050, 0), (0, -.078, 0), .0070, 'cleansteel', 'plunger', 14)
    k.lathe([(.0100, -.0780), (.0150, -.0790), (.0160, -.0810), (.0160, -.0850), (.0140, -.0880), (0, -.0890)], (0, 0, 0), Y, 'red', 'plunger', 20, cap=False)
    # dose lever, stencil, tag
    k.box((.0182, .0300, 0), (.0040, .022, .0050), 'steel', bevel=.001, segs=1)
    m = Matrix(((0, 0, -1), (0, 1, 0), (1, 0, 0))).to_4x4()
    for i in range(5):
        k.box((-.0158, .059 + i * .0066, .0062), (.0006, .0010, .0050), 'ink', bevel=0)
    k.box((0, .0470, .0180), (.0040, .0085, .0012), 'red', bevel=0)
    k.box((0, .0470, .0180), (.0095, .0032, .0012), 'red', bevel=0)


def V6(*a):
    return np.array(a, float)


O6 = (0,) * 6


def clips(k):
    solid = anim.bvh_of(k.parts, exclude=('plunger', 'needle'))
    # fist with the thumb at the plunger end (-Y)
    LH = anim.grip('l', (0, -.004, 0), (0, -1, 0), BACK_, .0170, y=.080, skew=6)
    hold = anim.close(LH, 'l', solid, digits=anim.DIG, start=pose((14, 20, 26, -8, 18), (40, 60, 30)))
    on = padd(hold, thumb=(-12, -4, 4, 4, -4))
    press = padd(hold, thumb=(-4, 8, 14, 2, -4))
    # right forearm raised across the view, back of the arm to the light
    PARKR = tr((.24, .12, -.54), (30, 0, -14))
    ARM = rig.frame(V((-.080, .440, -.215)), V((-.90, .28, .14)), V((.04, -.34, .94)))
    pole = lambda t: (.8, -.2, -.6)
    fist = pose((20, 30, 34, -10, 18), (52, 66, 36), (56, 70, 38), (58, 70, 38), (60, 70, 38))
    # where the needle goes: the patch, .150 up the arm from the wrist
    W = anim.solve_arm('r', ARM, pole=(.8, -.2, -.6))
    F = W['forearm_r']
    hit = F @ V((0, rig.FORE - .150, .0590))
    nrm = F.col[2].to_3d()
    d = (-nrm + V((.34, .10, 0))).normalized()
    FACE = (-.93, .22, .15)    # hammer grip, so the forearm follows on from the left
    IN = held(hit - d * .126, d, FACE)
    BACK = held(hit - d * .190 + V((-.030, .010, .010)), (d + V((.12, 0, .05))).normalized(), FACE)
    DOWN = held((-.29, .24, -.52), (.55, .40, -.60), (-.80, -.35, -.30))

    def path(ks):
        return lambda t: mcurve(ks, t)

    def idle(t, P=4.):
        return (.001 * wave(t, P, 1, .3), 0, .0032 * wave(t, P), .8 * wave(t, P, 1, -.1), .5 * wave(t, P, 1, .3), .4 * wave(t, P, 1, .1))
    rp = Hand('r', [(0, 'cam', PARKR, anim.RELAX)], pole)
    idle_ = Clip('idle', 4., idle, right=rp, left=Hand('l', [(0, 'w', LH, hold), (1.4, 'w', LH, on), (2.2, 'w', LH, hold), (4, 'w', LH, hold)]), loop=True)

    def stab(name, L, t0, pre, post, lpre):
        """t0: contact."""
        ks = pre + [(t0 - .16, BACK), (t0 - .10, BACK @ tr((0, -.018, 0))), (t0, IN), (t0 + .06, IN @ tr((0, -.004, 0))), (t0 + .10, IN), (t0 + .55, IN), (t0 + .66, BACK), ] + post
        rk = [(0, 'cam', PARKR, anim.RELAX), (t0 - .40, 'cam', PARKR, anim.RELAX), (t0 - .15, 'cam', ARM, fist, 'io', (.04, 0, 0)), (t0, 'cam', ARM, fist),
              (t0 + .035, 'cam', T((.004, .004, -.016)) @ ARM, padd(fist, index=(8, 6, 4), middle=(8, 6, 4), ring=(8, 6, 4), pinky=(8, 6, 4)), 'out'), (t0 + .14, 'cam', ARM, fist),
              (t0 + .50, 'cam', ARM, pmix(fist, anim.RELAX, .2)), (t0 + .62, 'cam', T((0, 0, .004)) @ ARM, pmix(fist, anim.OPEN, .8)), (t0 + .78, 'cam', ARM, pmix(fist, anim.RELAX, .4)), (t0 + 1.0, 'cam', PARKR, anim.RELAX), (L, 'cam', PARKR, anim.RELAX)]
        if rk[-2][0] >= L:
            rk = rk[:-2] + [(L, 'cam', PARKR, anim.RELAX)]
        return Clip(name, L, lambda t: V6(0, 0, 0, 0, 0, 0) + ringing(t, t0, 11, 14) * V6(.002, .003, .003, 1.2, 0, .8), {
            'needle': [(t0 - .02, (0, -.020, 0)), (t0 + .02, (0, .006, 0)), (t0 + .60, (0, .006, 0)), (t0 + .68, (0, -.020, 0))],
            'plunger': [(t0 + .08, O6), (t0 + .16, (0, .004, 0, 0, 0, 0)), (t0 + .46, (0, .026, 0, 0, 0, 0))],
            'fluid': [(t0 + .10, O6), (t0 + .46, (0, .034, 0, 0, 0, 0))]},
            right=Hand('r', rk, pole), left=Hand('l', lpre + [(t0 - .06, 'w', LH, on), (t0 + .10, 'w', LH, on), (t0 + .46, 'w', LH, press), (t0 + .70, 'w', LH, hold), (L, 'w', LH, hold)]),
            path=path(ks), marks={'contact': t0, 'heal_start': t0 + .10, 'heal_end': t0 + .46})
    fire = stab('fire', 1.45, .42, [(0, HOLD)], [(1.45, DOWN)], [(0, 'w', LH, hold)])
    use = stab('use', 1.60, .52, [(0, DOWN)], [(1.60, DOWN)], [(0, 'w', LH, hold)])
    draw = Clip('draw', .42, None, path=path([(0, DOWN), (.24, HOLD @ tr((0, -.012, 0), (8, 0, 0))), (.42, HOLD)]), right=rp, left=Hand('l', [(0, 'w', LH, hold)]), marks={'ready': .30})
    holster = Clip('holster', .32, None, path=path([(0, HOLD), (.32, DOWN)]), right=rp, left=Hand('l', [(0, 'w', LH, hold)]))
    insp = Clip('inspect', 2.4, None, path=path([(0, HOLD), (.5, held((-.160, .350, -.130), (.92, .20, -.28), (-.10, .70, -.70))), (1.1, held((-.160, .345, -.125), (.92, .24, -.16), (-.20, .45, -.85))), (1.7, held((-.170, .350, -.140), (.78, .10, -.60), (-.85, -.10, -.50))), (2.4, HOLD)]),
                right=rp, left=Hand('l', [(0, 'w', LH, hold), (1.2, 'w', LH, on), (1.6, 'w', LH, hold), (2.4, 'w', LH, hold)]))
    for c in (idle_, draw, holster, insp):
        c.parts['needle'] = lambda t: (0, -.020, 0, 0, 0, 0)
    P = 2 / 3
    spr = Clip('sprint', P, lambda t: (-.03 + .018 * wave(t, P), -.05 + .04 * wave(t, P, 1, .1), -.05 + .012 * wave(t, P, 2), -10 + 6 * wave(t, P), 0, -14 + 4 * wave(t, P)), {'needle': lambda t: (0, -.020, 0, 0, 0, 0)}, right=rp, left=Hand('l', [(0, 'w', LH, hold)]), loop=True)
    return [idle_, fire, use, draw, holster, spr, insp]
