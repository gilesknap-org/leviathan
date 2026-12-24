"""Marine hand flare, thrown with the left hand. The burning core is its own bone: it sits inside the tube until lit.
Space: +Y along the stick to the burning end, origin where the fist closes."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix, aim, mcurve

ID = 'fp_flare'
EMIT = 9.
SIZE = 1024
T = Matrix.Translation
HOLD = aim((-.165, .350, -.205), (.22, .42, .80), (.85, -.45, 0))
BONES = {'cap': ('weapon', T((0, .118, 0))), 'ember': ('weapon', T((0, .105, 0)))}
EMPTIES = {'muzzle': ('weapon', T((0, .128, 0)))}


def model(k, world=False):
    Y = (0, 1, 0)
    k.lathe([(.0135, -.092), (.0150, -.0905), (.0150, .100), (.0142, .102)], (0, 0, 0), Y, 'wax', seg=20)
    k.lathe([(.0095, -.1010), (.0150, -.0995), (.0162, -.0975), (.0162, -.0820), (.0150, -.0805)], (0, 0, 0), Y, 'steel', seg=20)
    k.lathe([(.0142, .0960), (.0163, .0965), (.0163, .1130), (.0148, .1140), (.0120, .1140), (.0115, .1050), (0, .1050)], (0, 0, 0), Y, 'steel', seg=20, cap=False)
    k.ring((0, .062, 0), Y, .0149, .0004, .024, 'paper', seg=20, bevel=0)
    for y in (.0455, .0785):
        k.ring((0, y, 0), Y, .0149, .0004, .0030, 'ink', seg=20, bevel=0)
    for i, x in enumerate((-.0068, 0, .0068)):  # warning arrows
        k.box((x * .0 - .0154, .062, x), (.0004, .014, .0026), 'dialred', bevel=0)
    # crimps and taped grip
    k.tube([(0, -.074, 0), (0, -.04, 0), (0, 0, 0), (0, .034, 0)], .0163, 'tape', seg=16, n=4, rf=lambda t: 1 + .02 * math.sin(t * 14))
    # pull ring and lanyard at the base
    k.torus((0, -.1090, 0), (1, 0, 0), .0095, .0014, 'steel', seg=16, n=6)
    # burning core
    k.lathe([(.0110, -.030), (.0110, 0), (.0085, .0050), (.0040, .0085), (0, .0100)], (0, .100, 0), Y, 'ember', 'ember', 14, cap=False, sharp=80)
    # striker cap
    if not world:
        k.lathe([(.0166, .1050), (.0182, .1055), (.0182, .1290), (.0165, .1310), (.0070, .1310), (.0060, .1330), (0, .1330)], (0, 0, 0), Y, 'ochre', 'cap', 20, cap=False)
        for i in range(10):
            a = 2 * math.pi * i / 10
            k.box((.0182 * math.cos(a), .118, .0182 * math.sin(a)), (.0024, .019, .0034), 'ochre', 'cap', .0008, 1, rot(0, -math.degrees(a)))


def V6(*a):
    return np.array(a, float)


O6 = (0,) * 6
LIT = (0, .0135, 0, 0, 0, 0)


def clips(k):
    solid = anim.bvh_of(k.parts, exclude=('cap', 'ember'))
    back = HOLD.to_3x3().inverted() @ V((-.80, -.55, .10))
    LH = anim.grip('l', (0, -.015, 0), (0, 1, 0), back, .0155, y=.080, skew=8)
    hold = anim.close(LH, 'l', solid, digits=anim.DIG, start=pose((14, 20, 26, -8, 18), (40, 60, 30)))
    thumb_cap = padd(hold, thumb=(-22, -14, -6, 6, 0))
    flick = padd(hold, thumb=(-26, -20, -16, 22, 0))
    loose = padd(hold, index=(-8, -8, 0), middle=(-4, -4, 0))
    PARKR = tr((.24, .12, -.54), (30, 0, -14))
    rh = Hand('r', [(0, 'cam', PARKR, anim.RELAX)])
    DOWN = aim((-.24, .14, -.56), (.10, .85, .30), (.85, -.35, .2))

    def path(ks):
        return lambda t: mcurve(ks, t)

    def idle(t, P=4.):
        return (.001 * wave(t, P, 1, .3), 0, .0032 * wave(t, P), .8 * wave(t, P, 1, -.1), .5 * wave(t, P, 1, .3), .4 * wave(t, P, 1, .1))
    idle_ = Clip('idle', 4., idle, right=rh, left=Hand('l', [(0, 'w', LH, hold), (1.2, 'w', LH, loose), (1.9, 'w', LH, hold), (4, 'w', LH, hold)]), loop=True)
    # lit variant for anyone who wants to carry the light
    hold_lit = Clip('idle_lit', 4., lambda t: idle(t) + V6(.0006 * wave(t, 4, 37), 0, .0006 * wave(t, 4, 29), 0, 0, 0), {
        'ember': lambda t: LIT, 'cap': lambda t: (-.3, -.4, -.8, 0, 0, 0)}, right=rh, left=Hand('l', [(0, 'w', LH, hold)]), loop=True)

    def cap_track(t0):
        """Flicked off to the right by the thumb, spins out of sight, stays gone."""
        def f(t):
            u = t - t0
            if u <= 0:
                return O6
            u = min(u, .8)
            return (.55 * u, .55 * u, .9 * u - 4.2 * u * u, 900 * u, 0, 500 * u) if u < .55 else (-.3, -.4, -.8, 0, 0, 0)
        return f

    def ember(t0):
        return lambda t: tuple(float(x) for x in anim.curve([(t0 + .01, O6), (t0 + .07, LIT)], t))

    def throw(t0, name, length, pre, post, marks):
        """Wind back past the ear, whip through and let go high. t0: start of the wind-up."""
        ks = pre + [(t0 + .14, aim((-.250, .215, -.020), (-.15, -.30, .90), (.60, -.70, .1))), (t0 + .20, aim((-.255, .195, .010), (-.10, -.55, .80), (.60, -.70, .1))),
                    (t0 + .27, aim((-.150, .360, .030), (.05, .55, .80), (.75, -.55, .2))), (t0 + .315, aim((-.070, .480, -.040), (.12, .95, .20), (.85, -.35, .3))),
                    (t0 + .37, aim((-.020, .470, -.170), (.20, .85, -.45), (.85, -.30, .3))), (t0 + .46, aim((.010, .400, -.290), (.30, .60, -.75), (.80, -.2, .4)))] + post
        rel = t0 + .30

        def fly(t):
            return None
        opened = pose((-6, 0, 0, 10), (4, 8, 4), (6, 8, 4), (8, 10, 6), (10, 12, 8))
        # after release the flare bone leaves the hand, so the hand gets its own path
        return Clip(name, length, None, {'cap': cap_track(marks['ignite'] - .02), 'ember': ember(marks['ignite'])}, right=rh,
                    left=None, path=path(ks), marks={**marks, 'release': rel}), rel, opened, ks

    def make(name, length, pre, post, t0, marks, lk):
        c, rel, opened, ks = throw(t0, name, length, pre, post, marks)
        hand_path = path(ks)
        n = round(length * 30)
        keys = [(a, 'w', m, p) for a, m, p in lk]
        r = round(rel * 30) / 30
        c.marks['release'] = r
        keys = [q for q in keys if q[0] < r - .001] + [(r, 'cam', hand_path(r) @ LH, hold, 'lin')]
        for i in range(round(r * 30) + 1, n + 1):
            t = i / 30
            keys.append((t, 'cam', hand_path(t) @ LH, pmix(hold, opened, anim.ease((t - r) / .07)) if t < r + .25 else pmix(opened, anim.RELAX, anim.ease((t - r - .25) / .2)), 'lin'))
        M0 = hand_path(r)
        v = (hand_path(r) .translation - hand_path(r - .03).translation) / .03

        def flight(t):
            if t <= r:
                return hand_path(t)
            u = t - r
            if u > .32:
                return T((0, 2.0, -3.))
            return T(M0.translation + V((.35, 9.0, 1.2)) * u + V((0, 0, -4.9)) * u * u) @ M0.to_quaternion().to_matrix().to_4x4() @ rot(-1000 * u)
        c.path = flight
        c.left = Hand('l', keys)
        return c
    fire = make('fire', .95, [(0, HOLD), (.10, HOLD @ tr((0, 0, .012), (5, 0, 0)))], [(.80, aim((-.10, .30, -.50), (.2, .8, .1), (.85, -.3, .3))), (.95, DOWN)], .22, {'ignite': .10},
                [(0, LH, hold), (.06, LH, thumb_cap), (.11, LH, flick), (.24, LH, hold)])
    use = make('use', 1.30, [(0, DOWN), (.26, HOLD @ tr((0, 0, .015), (6, 0, 0))), (.34, HOLD), (.42, HOLD @ tr((0, 0, .008), (4, 0, 0)))],
               [(1.12, aim((-.10, .30, -.50), (.2, .8, .1), (.85, -.3, .3))), (1.30, DOWN)], .52, {'ignite': .38},
               [(0, LH, hold), (.28, LH, hold), (.34, LH, thumb_cap), (.39, LH, flick), (.52, LH, hold)])
    draw = Clip('draw', .42, None, path=path([(0, DOWN), (.24, HOLD @ tr((0, 0, .015), (8, 0, 0))), (.42, HOLD)]), right=rh, left=Hand('l', [(0, 'w', LH, hold)]), marks={'ready': .30})
    holster = Clip('holster', .32, None, path=path([(0, HOLD), (.32, DOWN)]), right=rh, left=Hand('l', [(0, 'w', LH, hold)]))
    P = 2 / 3
    spr = Clip('sprint', P, lambda t: (-.03 + .018 * wave(t, P), -.05 + .04 * wave(t, P, 1, .1), -.05 + .012 * wave(t, P, 2), -16 + 6 * wave(t, P), 0, -14 + 4 * wave(t, P)), right=rh, left=Hand('l', [(0, 'w', LH, hold)]), loop=True)
    insp = Clip('inspect', 2.4, None, path=path([(0, HOLD), (.5, aim((-.110, .300, -.110), (.85, .25, .35), (.2, -.8, .5))), (1.1, aim((-.115, .295, -.105), (.88, .20, .30), (.1, -.4, .9))), (1.6, aim((-.120, .300, -.115), (.55, .1, .8), (.7, -.7, .1))), (2.4, HOLD)]),
                right=rh, left=Hand('l', [(0, 'w', LH, hold), (1.2, 'w', LH, loose), (1.6, 'w', LH, hold), (2.4, 'w', LH, hold)]))
    return [idle_, hold_lit, fire, use, draw, holster, spr, insp]
