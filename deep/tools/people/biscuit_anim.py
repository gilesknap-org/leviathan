"""Biscuit in motion: every part arrives slightly later than intended. Lengths in modelling units (3 = 1 m)."""
import numpy as np
from motion import *

Z3 = (0, 0, 0)
MX = np.array([-1, 1, 1])
S = lambda x: np.sin(2 * np.pi * x)
C = lambda x: np.cos(2 * np.pi * x)
bump = lambda t, a, b: np.where((t > a) & (t < b), np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)) ** 2, 0)
ramp = lambda t, a, b: (lambda u: u * u * (3 - 2 * u))(np.clip((t - a) / (b - a), 0, 1))
st = lambda *c: np.stack(np.broadcast_arrays(*[np.atleast_1d(np.asarray(x, float)) for x in c]), 1)
G = lambda *a: np.array(a, float)

FT, HT = G(.255, .32, 0), G(.235, -.42, 0)            # rest contact points
FN, HN = G(.225, .30, 0), G(.225, -.40, 0)            # standing places
BASE = dict(pel=(0, 0, -.02), pr=Z3, sp=Z3, nk=Z3, hd=Z3, jaw=(0,), lid=(0, 0), frl=(0, 0, 0, 0), lay=(0,), ruff=(0,), tail=(0, 0), fil=(0, 0), curl=(0,),
            fr=FN, fl=FN * MX, hr=HN, hl=HN * MX, frr=Z3, flr=Z3, hrr=Z3, hlr=Z3, frp=Z3, flp=Z3, hrp=Z3, hlp=Z3)
B = lambda k, *d: np.asarray(BASE[k], float) + (np.asarray(d, float) if d else 0)
# (fold back, droop) for the right and left frills
EARS = lambda f=0, d=0, f2=None, d2=None: (f, d, f if f2 is None else f2, d if d2 is None else d2)


def blink(t, *at):
    return sum(bump(t, a, a + .20) for a in at)


def make(M, eye, life, only=None):
    rig = Rig(M)
    hinge = np.asarray(eye['eye_axis'], float)
    shut = eye['shut']

    def torso(p, q):
        c = q['curl'][0]
        p.loc('pelvis', q['pel'])
        p.rot('pelvis', *(q['pr'] + G(62, 0, 0) * c))
        p.rot('spine', *(q['sp'] * .5 - G(64, 0, 0) * c))
        p.rot('chest', *(q['sp'] * .5 - G(72, 0, 0) * c))
        p.rot('neck', *(q['nk'] - G(74, 0, 0) * c))
        p.rot('head', *(q['hd'] - G(48, 0, 0) * c))
        for n, d in (('spine', .04), ('chest', .06), ('neck', .07), ('head', .06)):      # and draws itself in
            p.loc(n, (0, -d * c, 0))
        p.rot('jaw', -q['jaw'][0])
        p.rot('ruff', q['ruff'][0])
        for s, k, i in (('_r', 1, 0), ('_l', -1, 1)):
            p.turn('lid' + s, axis(hinge * (1, k, k), -shut * np.clip(q['lid'][i], -.25, 1.06)))
            f, d = q['frl'][2 * i:2 * i + 2]
            for n, wf, wd in ((1, 1, 1), (2, 1, .75), (3, .9, .5)):
                p.rot(f'frill{n}a' + s, q['lay'][0] * (.8, .5, .1)[n - 1], -f * wf * .55 * k, d * wd * .55 * k)
                p.rot(f'frill{n}b' + s, q['lay'][0] * (.3, .1, 0)[n - 1], -f * wf * .45 * k, d * wd * .45 * k)
            for n in (1, 2):
                p.rot(f'fil{n}' + s, q['fil'][0] * .5, 0, q['fil'][1] * k * .5)
        for i in range(3):
            p.rot(f'tail{i + 1}', q['tail'][0] / 3 - 58 * c, q['tail'][1] / 3)
        p.fk()

    limbs = {}
    for s, k in (('r', 1), ('l', -1)):
        m = G(k, 1, 1)
        limbs['f' + s] = dict(a='upleg_' + s, b='foreleg_' + s, c='hoof_' + s, tip=FT * m, pole=(.45 * k, -1, .1), frame='chest')
        limbs['h' + s] = dict(a='thigh_' + s, b='shin_' + s, c='foot_' + s, tip=HT * m, pole=(.40 * k, 1, .15), frame='pelvis')
    groups = dict(body=('pelvis', 'spine', 'chest', 'upleg', 'thigh', 'ruff', 'neck'), head=('head', 'jaw'), tail=('tail',),
                  fr=('hoof_r', 'foreleg_r'), fl=('hoof_l', 'foreleg_l'), hr=('foot_r', 'shin_r'), hl=('foot_l', 'shin_l'))

    def carry(Q, g, x):
        if g == 'body':
            Q['pel'][:, 2] += x * .8
        elif g == 'head':
            c = np.clip(Q['curl'][:, 0], 0, 1)        # a ball is lifted whole, a neck only bends
            Q['pel'][:, 2] += x * c
            Q['nk'][:, 0] += x * 90 * (1 - c)
        elif g == 'tail':
            Q['tail'][:, 0] -= x * 120
    springs = [(['tail1', 'tail2', 'tail3'], 2.6, .28, 26), (['ruff'], 4.0, .25, 9)]
    for s in ('_r', '_l'):
        for n, hz in ((1, 2.5), (2, 2.8), (3, 3.1)):
            springs.append(([f'frill{n}a' + s, f'frill{n}b' + s], hz, .24, 24))
        springs.append((['fil1' + s, 'fil2' + s], 2.4, .24, 45))
    body = Body(rig, BASE, limbs, torso, groups, springs, carry)
    clip = body.clip
    body.only = only
    CON = dict(fr=('hoof_r', FT), fl=('hoof_l', FT * MX), hr=('foot_r', HT), hl=('foot_l', HT * MX))

    def gait(Q, t, T, v, duty, off, lift, fn, hn, flick, wide=.03, sloppy=0):
        planted = {}
        for s, k in (('r', 1), ('l', -1)):
            for limb, n0, up in (('f', fn, lift[0]), ('h', hn, lift[1])):
                ph = t / T - off[limb + s]
                y, z, u = loco(ph, duty, v, T, up)
                on = np.mod(ph, 1) < duty
                planted[limb + s] = on
                sw = np.sin(np.pi * u ** .75)
                n = np.asarray(n0, float) * G(k, 1, 1)
                Q[limb + s] = st(n[0] + k * wide * sw, n[1] + y, n[2] + z)
                Q[limb + s + 'r'][:, 0] += -flick * np.where(on, 0, np.sin(np.pi * u ** .65)) + flick * .45 * np.sin(np.pi * np.clip((u - .55) / .45, 0, 1))
                Q[limb + s + 'r'][:, 1] += -k * sloppy * sw
        return planted

    look_about = lambda t, L: 6 * S(t / L) + 4 * S(2 * t / L + .2)

    # --- idle: a small body breathing quickly, frills lifting, one blink and a slow look
    def f(t, Q):
        L = 4.0
        b = -C(2 * t / L)
        lag = lambda d: -C(2 * (t / L) - d)
        Q['pel'] += st(.012 * S(t / L), .006 * S(t / L + .1), .010 * b)
        Q['pr'] += st(.8 * b, 0, 1.4 * S(t / L))
        Q['sp'] += st(2.0 * lag(.05), 2 * S(t / L), 0)
        Q['nk'] += st(2.0 * lag(.10), look_about(t - .1, L), 0)
        Q['hd'] += st(-2 * lag(.16) + 2, look_about(t - .2, L) * .7, 4 * S(t / L - .15))
        Q['frl'] += st(4 * lag(.14), 6 * lag(.18), 4 * lag(.16), 6 * lag(.20))
        Q['ruff'][:, 0] += 3 * lag(.1)
        Q['tail'] += st(4 * lag(.2), 26 * S(3 * t / L))
        Q['lid'] += blink(t, 1.05, 3.1)[:, None]
        Q['fil'] += st(8 * lag(.2), 5 * S(t / L))
    clip('idle', 4.0, True, fn=f, info=dict(glow=.6))

    # --- idle_curious: head on one side, then the other; one frill up
    def f(t, Q):
        Q['pel'][:, 2] += .008 * -C(t / 1.2)
        Q['tail'][:, 1] += 22 * S(t / .6)
        Q['lid'] += blink(t, .72, 2.35, 2.62)[:, None]
    clip('idle_curious', 3.6, True, fn=f, info=dict(glow=.85),
         pel=[(0, B('pel')), (.4, B('pel', 0, .05, .01)), (1.6, B('pel', .02, .06, .01)), (2.2, B('pel', -.02, .05, 0)), (3.1, B('pel', -.02, .04, 0)), (3.6, B('pel'))],
         sp=[(0, Z3), (.4, (5, 6, 0)), (1.6, (5, 8, 0)), (2.2, (4, -8, 0)), (3.1, (3, -6, 0)), (3.6, Z3)],
         nk=[(0, Z3), (.4, (10, 8, 0)), (1.6, (12, 10, 0)), (2.1, (8, -10, 0)), (3.1, (8, -8, 0)), (3.6, Z3)],
         hd=[(0, Z3), (.45, (2, 6, 24)), (.60, (2, 6, 21)), (1.6, (3, 7, 22)), (2.15, (2, -8, -25)), (2.3, (2, -8, -21)), (3.1, (3, -6, -21)), (3.6, Z3)],
         frl=[(0, EARS()), (.35, EARS(-22, -16, -8, 22)), (1.6, EARS(-20, -14, -6, 20)), (2.05, EARS(-8, 22, -22, -16)), (3.1, EARS(-6, 20, -20, -14)), (3.6, EARS())],
         fr=[(0, FN), (2.0, FN), (3.6, FN)], tail=[(0, (0, 0)), (.5, (22, 0)), (3.1, (20, 0)), (3.6, (0, 0))])

    # --- walk
    T, v = .60, 1.55
    def f(t, Q):
        ph = t / T
        f.on = gait(Q, t, T, v, .62, dict(hl=0, fl=.20, hr=.5, fr=.70), (.15, .13), FN + [0, .02, 0], HN + [0, .03, 0], 46, .035, 12)
        Q['pel'] += st(-.030 * S(ph + .08), .010 * S(2 * ph), -.012 + .016 * C(2 * ph - .3))
        Q['pr'] += st(1.5 * S(2 * ph), 5 * C(ph + .02), 6 * S(ph + .1))
        Q['sp'] += st(2 * S(2 * ph - .2), -9 * C(ph - .02), -8 * S(ph - .05))
        Q['nk'] += st(4 + 4 * S(2 * ph - .3), 5 * C(ph - .06), 0)
        Q['hd'] += st(-3 * S(2 * ph - .4), 2 * C(ph - .1), 6 * S(ph - .12))
        Q['frl'] += st(8 + 6 * S(2 * ph - .4), 8 * S(2 * ph - .45), 8 + 6 * S(2 * ph - .4), 8 * S(2 * ph - .45))
        Q['tail'] += st(14 + 5 * S(2 * ph), 24 * S(ph - .1))
        Q['fil'] += st(-14 + 10 * S(2 * ph - .3), 0)
        Q['jaw'][:, 0] += 2
    clip('walk', T, True, fn=f, check=(CON, v, f), info=dict(speed=round(v * life, 2), glow=.7))

    # --- run: four bounds, and on the third the front feet do not agree with the plan
    T2, v2, N = .40, 7.5, 5
    def g(t, Q):
        ph = t / T2
        L = N * T2
        trip = bump(t, 2.05 * T2, 3.6 * T2)
        g.on = gait(Q, t, T2, v2, .23, dict(hl=0, hr=.10, fl=.46, fr=.60), (.26, .24), FN + [0, .06, 0], HN + [0, .10, 0], 70, .06, 22)
        ext = C(ph - .34)
        Q['pel'] += st(.03 * S(ph / N * 2), .04 * S(ph - .1), .015 + .075 * C(2 * ph - .62) * .5 + .028 * C(ph - .25) - .03 * trip)
        Q['pr'] += st(6.5 * C(ph - .42) - 3 * trip, 4 * S(ph / N * 2 + .1) + 9 * trip, 5 * S(ph / N * 3) + 9 * trip)
        Q['sp'] += st(11 * ext - 6 * trip, -5 * S(ph / N * 2), 5 * S(ph / N * 3 + .1))
        Q['nk'] += st(5 - 8 * C(ph - .50) - 5 * trip, 4 * S(ph / N), 0)
        Q['hd'] += st(-2 - 6 * C(ph - .60) - 5 * trip, 0, 9 * S(ph / N * 2 - .1) - 8 * trip)
        Q['frl'] += st(34 + 12 * C(ph - .7), 20 * C(ph - .65), 34 + 12 * C(ph - .75), 20 * C(ph - .7))
        Q['ruff'][:, 0] += 8 + 5 * C(ph - .6)
        Q['tail'] += st(20 - 22 * C(ph - .5), 26 * S(ph / N * 4))
        Q['fil'] += st(-60, 18)
        Q['jaw'][:, 0] += 13 + 5 * C(ph - .5)
        Q['lid'] += (.9 * bump(t, 2.3 * T2, 3.3 * T2))[:, None]
    clip('run', N * T2, True, fn=g, check=(CON, v2, g), info=dict(speed=round(v2 * life, 2), glow=1.0, stumble=round(2.7 * T2, 2)))

    # --- sitting
    SIT = dict(pel=G(0, -.05, -.32), pr=G(25, 0, 0), sp=G(6, 0, 0), nk=G(-4, 0, 0), hd=G(-20, 0, 0), hr=G(.27, -.17, 0), hl=G(-.27, -.17, 0), fr=FN + [-.03, -.03, 0], fl=FN * MX + [.03, -.03, 0], tail=G(-32, 0))
    WALKUP = lambda T0, dt, a, b, h=.07: [(0, a), (T0, a), (T0 + dt / 2, (a + b) / 2 + G(0, 0, h)), (T0 + dt, b)]
    def keys(P, L, seq, **more):
        """Move from standing to pose P over seq=(start, end) with a little overshoot, or back again when reversed."""
        out = {}
        for k, x in P.items():
            z = B(k)
            t0, t1 = seq
            if k in ('fr', 'fl', 'hr', 'hl'):
                off = {'fr': 0, 'fl': .08, 'hr': .02, 'hl': .12}[k]
                out[k] = WALKUP(t0 + off, .22, z, x) + [(L, x)]
            else:
                out[k] = [(0, z), (t0, z), (t1, x + (x - z) * .09), (t1 + .18, x - (x - z) * .02), (L, x)]
        out.update(more)
        return out
    clip('sit_down', 1.0, info=dict(glow=.6), **keys(SIT, 1.0, (.06, .52), frl=[(0, EARS()), (.35, EARS(-6, -14)), (.60, EARS(4, 16)), (1.0, EARS())]))

    def f(t, Q):
        L = 4.0
        for k, x in SIT.items():
            Q[k][:] = x
        b = -C(2 * t / L)
        Q['pel'][:, 2] += .006 * b
        Q['sp'][:, 0] += 2 * b
        look = 14 * ramp(t, .6, .9) - 26 * ramp(t, 1.9, 2.25) + 12 * ramp(t, 3.3, 3.8)
        Q['nk'] += st(1.5 * b, look * .5, 0)
        Q['hd'] += st(0, look * .7, -look * .6)
        Q['frl'] += st(4 * b - .3 * look, 5 * b, 4 * b + .3 * look, 5 * b)
        Q['tail'][:, 1] += 34 * S(t / .5) * (bump(t, .5, 1.9) + bump(t, 2.3, 3.8))
        Q['lid'] += blink(t, .62, 2.0, 3.35)[:, None]
    clip('sit', 4.0, True, fn=f, info=dict(glow=.65))
    clip('sit_up', .8, info=dict(glow=.6), **{k: [(0, x), (.10, x), (.45, B(k) + (B(k) - x) * .08 * (k in ('pel', 'pr', 'sp'))), (.8, B(k))] if k not in ('fr', 'fl', 'hr', 'hl')
                                               else [(0, x), (.15, x), (.27, (x + B(k)) / 2 + G(0, 0, .06)), (.40, B(k)), (.8, B(k))] for k, x in SIT.items()})

    # --- asleep, wound round itself like a dog on a cold night
    ZZ = dict(pel=G(-.06, -.04, -.395), pr=G(-2, 14, 14), sp=G(-10, 44, 6), nk=G(-58, 34, 0), hd=G(22, 30, 14), lay=G(60), lid=G(1, 1), frl=G(*EARS(66, 30)), ruff=G(-6), tail=G(-30, -150),
              fr=G(.12, .34, .06), fl=G(-.36, .26, .06), hr=G(.34, -.14, .06), hl=G(-.30, -.30, .06), frr=G(-62, 50, 0), flr=G(-70, 30, 0), hrr=G(14, 30, 0), hlr=G(12, 20, 0), fil=G(20, 0))
    def f(t, Q):
        L = 4.0
        for k, x in ZZ.items():
            Q[k][:] = x
        b = -C(t / L)
        Q['pel'][:, 2] += .012 * b
        Q['sp'][:, 0] += 3.0 * b
        Q['hd'][:, 0] += -1.5 * -C(t / L - .1)
        Q['frl'] += (5 * -C(t / L - .12))[:, None]
        tw = bump(t, 2.5, 2.7) + bump(t, 2.75, 2.95)                  # chasing something
        Q['frl'][:, 0] += -22 * tw
        Q['fr'][:, 1] += .04 * tw
        Q['tail'][:, 1] += 10 * bump(t, 2.6, 3.2)
    clip('sleep', 4.0, True, fn=f, floor=True, info=dict(glow=.2))
    lie = lambda t0, t1, L: {k: [(0, B(k)), (t0, B(k)), (t1, x), (L, x)] for k, x in ZZ.items()}
    D = lie(.1, 1.1, 1.5)
    D['lid'] = [(0, (0, 0)), (.5, (.3, .3)), (.8, (.2, .2)), (1.4, (1, 1)), (1.5, (1, 1))]
    clip('lie_down', 1.5, info=dict(glow=.4), **D)
    U = {k: [(0, x), (.35, x), (1.15, B(k)), (1.4, B(k))] for k, x in ZZ.items()}
    U['lid'] = [(0, (1, 1)), (.2, (.4, .4)), (.35, (.8, .8)), (.6, (0, 0)), (1.4, (0, 0))]
    U['jaw'] = [(0, (0,)), (.2, (4,)), (.55, (26,)), (.8, (24,)), (1.05, (0,)), (1.4, (0,))]
    clip('wake', 1.4, info=dict(glow=.5), **U)

    # --- sniff: nose along the ground, whiskers first
    def f(t, Q):
        s = np.maximum(S(t / .24), 0) * ramp(t, .3, .5) * ramp(t, 2.4, 2.1)
        Q['nk'][:, 0] += 2.5 * s
        Q['hd'][:, 0] += 5 * s
        Q['frl'] += st(-5 * s, 4 * s, -5 * s, 4 * s)
        Q['tail'][:, 1] += 20 * S(t / .55) * ramp(t, .2, .5) * ramp(t, 2.6, 2.2)
        Q['lid'] += blink(t, 1.3)[:, None]
    low = dict(pel=G(0, .02, -.10), pr=G(-12, 0, 0), sp=G(-20, 0, 0), nk=G(-48, 0, 0), hd=G(8, 0, 0))
    m = lambda k, y: np.asarray(low[k]) + G(0, y, 0)
    clip('sniff', 2.6, fn=f, info=dict(glow=.7), pel=[(0, B('pel')), (.45, low['pel']), (1.4, low['pel'] + [.03, .05, 0]), (2.1, low['pel'] + [-.02, .06, 0]), (2.6, B('pel'))],
         pr=[(0, Z3), (.45, low['pr']), (2.1, low['pr']), (2.6, Z3)], sp=[(0, Z3), (.45, low['sp']), (1.0, m('sp', 14)), (1.7, m('sp', -16)), (2.1, m('sp', -4)), (2.6, Z3)],
         nk=[(0, Z3), (.5, low['nk']), (1.0, m('nk', 16)), (1.7, m('nk', -18)), (2.1, low['nk']), (2.6, Z3)],
         hd=[(0, Z3), (.5, low['hd']), (1.0, m('hd', 8)), (1.7, m('hd', -10)), (2.1, low['hd']), (2.6, Z3)],
         frl=[(0, EARS()), (.5, EARS(-18, -4)), (2.1, EARS(-18, -4)), (2.6, EARS())], tail=[(0, (0, 0)), (.5, (26, 0)), (2.1, (26, 0)), (2.6, (0, 0))],
         fr=[(0, FN), (.95, FN), (1.05, FN + [0, .05, .07]), (1.16, FN + [0, .10, 0]), (2.2, FN + [0, .10, 0]), (2.32, FN + [0, .05, .06]), (2.44, FN), (2.6, FN)])

    # --- point: one paw up, everything else an arrow
    def f(t, Q):
        on = ramp(t, .5, .7) * ramp(t, 3.0, 2.7)
        Q['pel'][:, 2] += .003 * S(t * 7) * on
        Q['hd'][:, 1] += .8 * S(t * 6) * on
        Q['tail'][:, 1] += 5 * S(t * 5) * on
        Q['lid'] += (blink(t, .08, 2.72) - .2 * on)[:, None]
    clip('point', 3.0, fn=f, info=dict(glow=1.0, hold=[.7, 2.6]), pel=[(0, B('pel')), (.16, B('pel', 0, -.05, -.05)), (.5, B('pel', -.05, .06, .0)), (2.6, B('pel', -.05, .06, .0)), (3.0, B('pel'))],
         pr=[(0, Z3), (.5, (2, 0, 4)), (2.6, (2, 0, 4)), (3.0, Z3)], sp=[(0, Z3), (.16, (-6, 0, 0)), (.5, (4, 0, 3)), (2.6, (4, 0, 3)), (3.0, Z3)],
         nk=[(0, Z3), (.16, (10, 0, 0)), (.48, (-12, 0, 0), 'over'), (2.6, (-12, 0, 0)), (3.0, Z3)], hd=[(0, Z3), (.5, (14, 0, 0)), (2.6, (14, 0, 0)), (3.0, Z3)],
         frl=[(0, EARS()), (.12, EARS(12, 10)), (.5, EARS(-30, -14), 'over'), (2.6, EARS(-28, -14)), (3.0, EARS())], tail=[(0, (0, 0)), (.5, (-10, 0), 'over'), (2.6, (-10, 0)), (3.0, (0, 0))],
         fr=[(0, FN), (.2, FN), (.46, G(.20, .47, .27)), (2.6, G(.20, .47, .27)), (2.85, FN), (3.0, FN)], frr=[(0, Z3), (.2, Z3), (.46, (-72, 0, 0)), (2.6, (-72, 0, 0)), (2.85, Z3), (3.0, Z3)])

    # --- steal: butter would not melt; then it is gone
    def f(t, Q):
        k = bump(t, 1.15, 1.85)
        Q['hd'][:, 2] += 16 * S((t - 1.15) / .28) * k
        Q['nk'][:, 1] += 10 * S((t - 1.18) / .28) * k
        Q['tail'][:, 1] += 40 * S(t / .28) * ramp(t, .9, 1.2)
        Q['lid'] += (blink(t, .15) + .5 * bump(t, .5, .85))[:, None]
    clip('steal', 2.2, fn=f, info=dict(contact=.68, glow=1.0, jaw_hold=14), pel=[(0, B('pel')), (.35, B('pel', 0, -.03, -.03)), (.64, B('pel', 0, .10, -.15)), (.76, B('pel', 0, .08, -.14)), (1.05, B('pel', 0, -.06, .01)), (2.2, B('pel'))],
         pr=[(0, Z3), (.64, (-14, 0, 0)), (.76, (-14, 0, 0)), (1.05, (5, 0, 0)), (2.2, (2, 0, 0))], sp=[(0, Z3), (.35, (3, 16, 0)), (.64, (-20, 0, 0)), (.76, (-20, 0, 0)), (1.05, (8, 0, 0)), (2.2, (5, 0, 0))],
         nk=[(0, Z3), (.35, (4, 18, 0)), (.64, (-50, 0, 0), 'in'), (.78, (-48, 0, 0)), (1.08, (18, 0, 0), 'over'), (2.2, (12, 0, 0))], hd=[(0, Z3), (.35, (0, 14, -10)), (.64, (12, 0, 0)), (.78, (6, 0, 0)), (1.08, (6, 0, 0)), (2.2, (4, 0, 0))],
         jaw=[(0, (0,)), (.42, (0,)), (.62, (34,)), (.72, (12,), 'in'), (.95, (16,)), (2.2, (14,))], frl=[(0, EARS()), (.35, EARS(16, 14)), (.64, EARS(-10, 0)), (1.08, EARS(-16, -18), 'over'), (2.2, EARS(-8, -8))],
         tail=[(0, (0, 0)), (.6, (-6, 0)), (1.1, (30, 0)), (2.2, (24, 0))])

    # --- happy: front feet cannot stay on the floor
    def f(t, Q):
        T = .5
        ph = t / T
        up = np.maximum(S(ph), 0) ** 1.2
        side = np.where(np.mod(t / T, 2) < 1, 1, -1)
        w = S(ph * 2) * 0 + S(t / .25)
        Q['pel'] += st(.03 * w, -.05 * up, -.03 + .03 * up)
        Q['pr'] += st(11 * up, 7 * w, 6 * w)
        Q['sp'] += st(7 * up - 3, -14 * w + 6 * side * up, 0)
        Q['nk'] += st(6 + 6 * S(ph - .1), 8 * side * up, 0)
        Q['hd'] += st(4 - 6 * S(ph - .16), 0, 12 * S(ph / 2 - .05))
        for s, k in (('r', 1), ('l', -1)):
            Q['f' + s] += st(k * .05 * up, .04 * up, .17 * up * (1 + .25 * k * side))
            Q['f' + s + 'r'][:, 0] += -48 * up
        Q['frl'] += st(-14 - 8 * S(ph - .2), -10 + 12 * S(ph - .25), -14 - 8 * S(ph - .22), -10 + 12 * S(ph - .27))
        Q['tail'] += st(28, 46 * w)
        Q['jaw'][:, 0] += 15 + 5 * S(ph - .1)
        Q['lid'] += (.10 + .42 * bump(np.mod(t, 2), .55, 1.45))[:, None]
        Q['ruff'][:, 0] += 4 * S(ph - .2)
    clip('happy', 2.0, True, fn=f, info=dict(glow=1.0))

    # --- scared: as small as it can be made
    def f(t, Q):
        L = 2.0
        tr = S(t * 11) * (.7 + .3 * S(t / L))
        Q['pel'] += st(.004 * tr, -.10, -.20 + .006 * -C(t / L * 3))
        Q['pr'] += st(4, 0, .8 * tr)
        Q['sp'] += st(-10 + 2 * -C(t / L * 3), 0, 0)
        Q['nk'] += st(-12, 5 * S(t / L), 0)
        Q['hd'] += st(12, 7 * S(t / L - .05), .8 * tr)
        Q['frl'] += st(62 + 2 * tr, 26 + 2 * tr, 62 - 2 * tr, 26 - 2 * tr)
        Q['ruff'][:, 0] += -12
        Q['lay'][:, 0] += 46
        Q['tail'] += st(-105, 8 * S(t / L))
        Q['fil'] += st(24, -10)
        Q['lid'] += (-.2 + 1.1 * bump(t, 1.2, 1.36))[:, None]
        Q['fr'] += [.03, -.02, 0]
        Q['fl'] += [-.03, -.02, 0]
        Q['hr'] += [.03, .06, 0]
        Q['hl'] += [-.03, .06, 0]
    clip('scared', 2.0, True, fn=f, floor=False, info=dict(glow=.15))

    # --- the ball
    BALL = dict(curl=G(1), pel=G(0, .10, -.12), lid=G(1, 1), frl=G(*EARS(74, 30)), lay=G(92), ruff=G(-16), fil=G(40, 0),
                fr=G(.09, .14, .24), fl=G(-.09, .14, .24), hr=G(.10, .04, .22), hl=G(-.10, .04, .22), frr=G(-86, 0, 0), flr=G(-86, 0, 0), hrr=G(64, 0, 0), hlr=G(64, 0, 0))
    at = lambda k, u: B(k) + (BALL[k] - B(k)) * u
    K = {k: [(0, B(k)), (.08, at(k, -.04)), (.42, at(k, 1.0), 'in'), (.62, at(k, 1)), (.9, at(k, 1))] for k in BALL}
    K['pel'] = [(0, B('pel')), (.10, B('pel', 0, 0, .05)), (.42, BALL['pel'], 'in'), (.52, BALL['pel'] + [0, .03, .02]), (.66, BALL['pel'] + [0, -.015, 0]), (.9, BALL['pel'])]
    K['lid'] = [(0, (0, 0)), (.10, (-.2, -.2)), (.24, (1, 1)), (.9, (1, 1))]
    K['pr'] = [(0, Z3), (.42, Z3), (.54, (-9, 0, 0)), (.70, (5, 0, 0)), (.9, Z3)]
    clip('curl', .9, info=dict(closed=.42, glow=.1), **K)
    def f(t, Q):
        b = -C(t / 2.0)
        for k, x in BALL.items():
            Q[k][:] = x
        Q['curl'][:, 0] += -.012 * b
        Q['pel'][:, 2] += .004 * b
        Q['pr'][:, 2] += .8 * S(t * 9)
    clip('curled', 2.0, True, fn=f, floor=True, info=dict(glow=.1, radius=.124))
    K = {k: [(0, at(k, 1)), (.35, at(k, .97)), (.75, at(k, .82)), (1.15, at(k, .80)), (1.6, at(k, 0)), (2.0, B(k))] for k in BALL}
    K['lid'] = [(0, (1, 1)), (.70, (1, 1)), (.85, (.35, .35)), (1.0, (.6, .6)), (1.2, (0, 0)), (2.0, (0, 0))]
    K['nk'] = [(0, Z3), (.6, Z3), (.9, (24, 0, 0)), (1.15, (24, 10, 0)), (1.6, (6, -8, 0)), (2.0, Z3)]
    K['hd'] = [(0, Z3), (.6, Z3), (.9, (26, 0, 0)), (1.15, (26, 8, 0)), (1.6, (4, 0, 14)), (2.0, Z3)]
    K['frl'] = [(0, BALL['frl']), (.9, EARS(56, 20)), (1.2, EARS(50, 18)), (1.6, EARS(-14, -10), 'over'), (2.0, EARS())]
    clip('uncurl', 2.0, info=dict(peek=.9, glow=.5), **K)

    # --- stroke: pushes back against the palm and melts
    def f(t, Q):
        L = 3.0
        u = S(t / L)
        Q['pel'] += st(.045 * u, .05, -.035)
        Q['pr'] += st(3, 3 * u, 6 * u)
        Q['sp'] += st(4, 10 * u, 8 * S(t / L - .05))
        Q['nk'] += st(12 + 4 * C(2 * t / L), 14 * S(t / L - .06), 0)
        Q['hd'] += st(6 + 5 * C(2 * t / L - .1), 8 * S(t / L - .1), 22 * S(t / L - .08))
        Q['frl'] += st(30 + 14 * S(t / L - .1), 24 + 8 * S(t / L - .1), 30 - 14 * S(t / L - .1), 24 - 8 * S(t / L - .1))
        Q['lid'] += (.90 + .12 * C(2 * t / L))[:, None]
        Q['tail'] += st(18, 24 * S(3 * t / L))
        Q['jaw'][:, 0] += 5 + 4 * C(2 * t / L)
        k = bump(t, 1.3, 2.7)                      # one hind foot joins in
        Q['hr'] += st(.06 * k, .10 * k, .11 * k + .035 * k * S(t * 7))
        Q['hrr'][:, 0] += -30 * k + 14 * k * S(t * 7)
    clip('stroke', 3.0, True, fn=f, info=dict(glow=.95))

    # --- jump, on the spot
    def f(t, Q):
        air = np.clip((t - .30) / .44, 0, 1)
        h = .85 * 4 * air * (1 - air)
        for k in ('pel', 'fr', 'fl', 'hr', 'hl'):
            Q[k][:, 2] += h
    tuck = lambda n, y, z: [(0, n), (.30, n), (.40, n + G(0, y * .4, -.05)), (.54, n + G(0, y, z)), (.70, n + G(0, -y * .3, .02)), (.74, n), (1.1, n)]
    clip('jump', 1.1, fn=f, info=dict(takeoff=.30, land=.74, height=round(.85 * life, 2), glow=1.0),
         pel=[(0, B('pel')), (.20, B('pel', 0, -.04, -.19)), (.30, B('pel', 0, .02, .02), 'in'), (.54, B('pel')), (.74, B('pel', 0, 0, 0)), (.82, B('pel', 0, .02, -.20)), (.98, B('pel', 0, 0, .02)), (1.1, B('pel'))],
         pr=[(0, Z3), (.20, (-4, 0, 0)), (.34, (9, 0, 0)), (.54, (2, 0, 0)), (.72, (-14, 0, 0)), (.84, (-4, 0, 0)), (1.1, Z3)], sp=[(0, Z3), (.20, (-14, 0, 0)), (.34, (14, 0, 0)), (.54, (-8, 0, 0)), (.72, (4, 0, 0)), (.84, (-14, 0, 0)), (1.1, Z3)],
         nk=[(0, Z3), (.20, (10, 0, 0)), (.36, (8, 0, 0)), (.72, (8, 0, 0)), (.86, (-22, 0, 0)), (1.0, (6, 0, 0)), (1.1, Z3)], hd=[(0, Z3), (.20, (12, 0, 0)), (.54, (0, 0, 8)), (.86, (-10, 0, 0)), (1.1, Z3)],
         frl=[(0, EARS()), (.20, EARS(-8, -6)), (.40, EARS(26, 38)), (.60, EARS(4, -30)), (.84, EARS(10, 26)), (1.1, EARS())], tail=[(0, (0, 0)), (.2, (14, 0)), (.4, (-40, 0)), (.7, (40, 0)), (.9, (-16, 0)), (1.1, (0, 0))],
         jaw=[(0, (0,)), (.4, (18,)), (.74, (10,)), (1.1, (0,))], fr=tuck(FN, .10, .16), fl=tuck(FN * MX, .10, .16), hr=tuck(HN, -.10, .13), hl=tuck(HN * MX, -.10, .13),
         frr=[(0, Z3), (.30, Z3), (.44, (-54, 0, 0)), (.66, (10, 0, 0)), (.74, Z3), (1.1, Z3)], flr=[(0, Z3), (.30, Z3), (.44, (-54, 0, 0)), (.66, (10, 0, 0)), (.74, Z3), (1.1, Z3)],
         hrr=[(0, Z3), (.24, Z3), (.40, (-58, 0, 0)), (.70, Z3), (1.1, Z3)], hlr=[(0, Z3), (.24, Z3), (.40, (-58, 0, 0)), (.70, Z3), (1.1, Z3)])

    # --- shake, from the nose to the tail, and one step to stay upright
    def f(t, Q):
        w = lambda a, b, d: bump(t, a, b) * S((t - d) * 6.2)
        Q['hd'][:, 2] += 34 * w(.15, 1.05, 0)
        Q['nk'][:, 2] += 14 * w(.15, 1.1, .02)
        Q['sp'][:, 2] += 26 * w(.25, 1.25, .05)
        Q['pr'][:, 2] += 15 * w(.35, 1.35, .10)
        Q['pel'][:, 0] += .030 * w(.35, 1.35, .10)
        Q['tail'][:, 1] += 70 * w(.45, 1.5, .16)
        Q['lid'] += (ramp(t, .12, .22) * ramp(t, 1.15, 1.0))[:, None]
        Q['pel'][:, 2] += -.05 * bump(t, .1, 1.35)
        Q['frl'] += (st(1, 1, 1, 1) * (16 * bump(t, .1, 1.2))[:, None])
        Q['pr'][:, 2] += 9 * bump(t, 1.2, 1.75)
        Q['pel'][:, 0] += .07 * bump(t, 1.2, 1.75)
    clip('shake', 1.9, fn=f, info=dict(glow=.9), fr=[(0, FN), (.05, FN), (.14, FN + [.03, 0, .05]), (.22, FN + [.06, 0, 0]), (1.3, FN + [.06, 0, 0]), (1.42, FN + [.08, .02, .09]), (1.54, FN + [.10, .03, 0]), (1.66, FN + [.05, 0, .06]), (1.78, FN), (1.9, FN)],
         hl=[(0, HN * MX), (.10, HN * MX), (.20, HN * MX + [-.03, 0, .05]), (.28, HN * MX + [-.05, 0, 0]), (1.55, HN * MX + [-.05, 0, 0]), (1.66, HN * MX + [-.02, 0, .05]), (1.76, HN * MX), (1.9, HN * MX)])

    body.finish()
    return dict(height=.41, height_frills=.483, height_shoulder=.265, radius=.13, length=.595, radius_curled=.124, head_bone='head', mouth_bone='mouth', weak_bones=[], scale_from_author=life,
                meshes=dict(body='body', frills='frills'), glow_mesh='frills', glow_material='biscuit_2', flow_uv2=True,
                notes='glow is a suggested emission multiplier for glow_material (1 = as exported); frills and eyes share it. Held things hang from the bone mouth, jaw_hold degrees open.',
                **body.clips)
