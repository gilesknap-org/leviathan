"""Brood mother motion: the body cannot leave, so everything happens at the end of the neck and the six hooks."""
import numpy as np
from rig import *

Z3 = (0, 0, 0)
S = lambda x: np.sin(2 * np.pi * x)
C = lambda x: np.cos(2 * np.pi * x)
bump = lambda t, a, b: np.where((t > a) & (t < b), np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)) ** 2, 0)
ramp = lambda t, a, b: np.clip((t - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((t - a) / (b - a), 0, 1))
st = lambda *c: np.stack(np.broadcast_arrays(*[np.atleast_1d(np.asarray(x, float)) for x in c]), 1)
G = lambda x, y, z: np.array([x, y, z], float)
MX = np.array([-1, 1, 1])
JAWS = ['jaw_u', 'jaw_a_r', 'jaw_b_r', 'jaw_d', 'jaw_b_l', 'jaw_a_l']


def shake(t, a, b, hz=9):
    e = ramp(t, a, a + .15) * (1 - ramp(t, b - .3, b))
    return e * np.sin(2 * np.pi * hz * t), e * np.sin(2 * np.pi * hz * .79 * t + 1.1), e


def build(M, LIMB, NK, HO, HR, ANG, jaw_dir):
    HO, HR = np.asarray(HO, float), np.asarray(HR, float)
    rig = Rig(M)
    fwd = HR[:, 1]
    mouth = HO + HR @ np.array([0, 1.25, 0])
    # sagittal chain: body pivot, five neck joints, head joint, mouth
    J = np.array([rig.head[rig.ix['body']]] + [np.asarray(p, float) for p in NK] + [mouth])[:, 1:]
    seg = np.diff(J, axis=0)
    W = np.array([.55, .7, .9, 1.0, 1.0, .8])            # how gladly each joint turns

    def fk2(a, pel, pr):
        p = J[0] + pel
        c = np.radians(pr)
        for i in range(7):
            if i > 0:
                c = c + np.radians(a[i - 1])
            v = seg[i]
            p = p + np.array([np.cos(c) * v[0] - np.sin(c) * v[1], np.sin(c) * v[0] + np.cos(c) * v[1]])
        return np.array([p[0], p[1], (-24 + np.degrees(c)) / 40])

    def reach(y, z, face, pel=(0, 0), pr=0, start=None):
        """Neck and head pitches that bring the mouth to (y, z) looking `face` degrees above the horizon."""
        a = np.zeros(6)
        goal = np.array([y, z, face / 40])
        for _ in range(60):
            r = np.concatenate([(fk2(a, pel, pr) - goal) * 6, a / W / 45])
            Jm = np.stack([(np.concatenate([(fk2(a + d, pel, pr) - goal) * 6, (a + d) / W / 45]) - r) / .1 for d in np.eye(6) * .1], 1)
            s = np.linalg.lstsq(np.vstack([Jm, np.eye(6) * .02]), np.concatenate([-r, np.zeros(6)]), rcond=None)[0]
            a = a + np.clip(s, -12, 12)
        e = np.linalg.norm((fk2(a, pel, pr) - goal)[:2])
        if e > .15:
            print(f'  neck short by {e:.2f} for', y, z, face)
        return a

    A0 = reach(3.25, 4.05, -40)
    BASE = dict(pel=Z3, pr=Z3, bl=(0, 0), wo=(1,), nk=A0[:5], hd=(A0[5], 0, 0), ny=(0, 0), jw=(13, 2), jo=np.zeros(6), cr=(0, 0), gu=(1, 1, 1), sc=(1, 1, 1, 1), ho=Z3, ar=(0, 0), an=(0, 1))
    limbs, TIP = {}, {}
    for n, q in LIMB.items():
        for s, k in (('r', 1), ('l', -1)):
            m = np.array([k, 1, 1])
            key = n + s
            TIP[key] = np.asarray(q[3], float) * m
            BASE[key], BASE[key + 'r'], BASE[key + 'p'] = TIP[key], Z3, Z3
            limbs[key] = dict(a=f'femur_{n}_{s}', b=f'tibia_{n}_{s}', c=f'claw_{n}_{s}', tip=TIP[key], pole=(.45 * k, {'f': .1, 'm': 0, 'h': -.25}[n], 1), frame='body')
    ja = {}
    for k, a in ANG.items():
        for sx, s in ((1, '_r'), (-1, '_l')) if 0 < a < 180 else ((1, ''),):
            u = HR @ np.asarray(jaw_dir(a * sx), float)
            ja[f'{k}{s}'] = np.cross(fwd, u)
    JO = ['u', 'a_r', 'b_r', 'd', 'b_l', 'a_l']

    def torso(p, q):
        ix = rig.ix
        p.loc('body', q['pel'])
        p.rot('body', *q['pr'])
        p.rot('belly', q['bl'][0] * .5, q['bl'][1] * .5)
        p.rot('belly2', q['bl'][0], q['bl'][1])
        p.rot('host', *q['ho'])
        for i in range(5):
            y = q['ny'][0] * (.55, .45)[i] if i < 2 else q['ny'][1] / 3
            p.rot(f'neck{i + 1}', q['nk'][i], y, 0)
        p.rot('head', *q['hd'])
        for i, k in enumerate(JO):
            o = q['jw'][0] + q['jo'][i]
            p.turn('jaw_' + k, axis(ja[k], o))
            p.turn('jat_' + k, axis(ja[k], q['jw'][1] + q['jo'][i] * .5))
        for s, k in (('_r', 1), ('_l', -1)):
            p.turn('crown' + s, axis(HR[:, 0], -q['cr'][0]) @ axis(fwd, q['cr'][1] * k))
            p.rot('arm1' + s, q['ar'][0], q['ar'][1] * k)
            p.rot('arm2' + s, q['ar'][0] * .8, q['ar'][1] * k * 1.2)
        if q['an'][0] or q['an'][1] != 1:                # only a climb pulls the roots off the floor
            p.loc('anchor', (0, 0, q['an'][0]))
            p.S[ix['anchor']] = (q['an'][1],) * 3
        w = q['wo'][0]
        p.S[ix['womb']] = (1 + (w - 1), 1 + (w - 1) * .6, 1 + (w - 1))
        for i in range(3):
            p.S[ix[f'gul{i + 1}']] = q['gu'][i]
        for i in range(4):
            p.S[ix[f'sac_{i + 1}']] = q['sc'][i]
        p.fk()

    groups = dict(body=('body', 'femur', 'host'), head=('head', 'jaw', 'jat', 'neck'), crown=('crown',), arm=('arm',))
    groups.update({n + s: (f'claw_{n}_{s}', f'tibia_{n}_{s}') for n in LIMB for s in 'rl'})

    def carry(Q, g, x):
        if g == 'body':
            Q['pel'][:, 2] += x * .9
        elif g in ('head', 'crown'):
            Q['nk'][:, 0] += x * 13
        elif g == 'arm':
            Q['ar'][:, 0] += x * 50
    springs = [(['crown_r'], 2.1, .2, 14), (['crown_l'], 1.9, .2, 14), (['belly2'], 1.2, .25, 10)]
    for i in range(4):
        springs.append(([f'sac_{i + 1}'], 1.5 + .1 * i, .16, 13))
    for s in ('_r', '_l'):
        springs.append((['arm1' + s, 'arm2' + s], 2.2, .22, 24))
    body = Body(rig, BASE, limbs, torso, groups, springs, carry)
    B = lambda k, d=0: np.asarray(BASE[k], float) + np.asarray(d, float)

    def clip(name, length, loop=False, fn=None, info=None, neck=None, **k):
        """neck: (t, (y, z, face, yaw low, yaw high, head yaw, head roll)[, ease]); None is the resting pose."""
        if neck:
            ts = np.array([e[0] for e in neck], float)
            pel = curve(k.get('pel', [(0, BASE['pel'])]), ts)
            pr = curve(k.get('pr', [(0, BASE['pr'])]), ts)
            nk, hd_, ny = [], [], []
            for e, pe, r in zip(neck, pel, pr):
                v = (3.25, 4.05, -40) if e[1] is None else e[1]
                v = tuple(v) + (0,) * (7 - len(v))
                a = reach(*v[:3], pe[1:], r[0])
                nk.append((e[0], a[:5]) + tuple(e[2:]))
                hd_.append((e[0], (a[5], v[5], v[6])) + tuple(e[2:]))
                ny.append((e[0], v[3:5]) + tuple(e[2:]))
            k.update(nk=nk, hd=hd_, ny=ny)
        c = body.clip(name, length, loop, fn, info=info, **k)
        return c

    def life(t, Q, L, a=1.0, n=1):
        """Heartbeat through the sacs, ripples round the jaws, the womb breathing. Loops over L."""
        beat = lambda d: np.maximum(S(4 * n * t / L - d), 0) ** 3 + .6 * np.maximum(S(4 * n * t / L - d - .22), 0) ** 3
        for i in range(4):
            Q['sc'][:, i] += a * (.055 * beat(.06 * i) + .02 * S(n * t / L - .1 * i))
        Q['wo'][:, 0] += a * (.030 * -C(n * t / L) + .012 * beat(.1))
        for i in range(6):
            Q['jo'][:, i] += a * (3.0 * S(3 * n * t / L - i / 6) + 2.0 * S(n * t / L + i * .37))
        Q['ar'] += a * st(7 * S(3 * n * t / L), 6 * S(2 * n * t / L + .2))
        Q['ho'] += a * st(2.5 * S(n * t / L), 3 * S(2 * n * t / L), 0)
        Q['gu'] += a * st(.05 * S(2 * n * t / L), .05 * S(2 * n * t / L - .12), .05 * S(2 * n * t / L - .24))

    F = lambda k, x=0, y=0, z=0: TIP[k] + G(x * (1 if k[1] == 'r' else -1), y, z)

    # --- idle: she sways like something under water; now and then a hook lets go and bites again
    def f(t, Q):
        L = 6.0
        b = -C(2 * t / L)
        Q['pel'] += st(.07 * S(t / L), .05 * S(t / L + .2), .035 * b)
        Q['pr'] += st(1.2 * b, 1.6 * S(t / L), 1.8 * S(t / L + .05))
        Q['bl'] += st(1.8 * -C(2 * t / L - .12), 2.4 * S(t / L - .2))
        Q['nk'] += st(2.0 * b, 2.6 * -C(2 * t / L - .08), 3.2 * -C(2 * t / L - .16), 3.4 * -C(2 * t / L - .24), 3.0 * -C(2 * t / L - .32))
        Q['ny'] += st(13 * S(t / L - .05), 17 * S(t / L - .16))
        Q['hd'] += st(4 * -C(2 * t / L - .40), 13 * S(t / L - .26) - 8 * bump(t, 3.6, 4.4), 10 * S(t / L - .30) + 9 * bump(t, 3.6, 4.6))
        Q['jw'] += st(3 * -C(2 * t / L - .4) + 20 * bump(t, 1.0, 2.4) + 12 * bump(t, 3.7, 4.3), 8 * bump(t, 1.0, 2.4))
        Q['cr'] += st(5 * -C(2 * t / L - .45), 4 * S(t / L))
        life(t, Q, L)
        for k, a in (('fr', .5), ('ml', 2.6), ('fl', 3.9)):
            h = bump(t, a, a + .95)
            Q[k] += st(0, .14 * h, .42 * h)
            Q[k + 'r'] += st(16 * h, 0, 0)
    clip('idle', 6.0, True, fn=f)

    # --- alert: the whole neck goes up like a struck snake, the hood opens
    def f(t, Q):
        a, b, e = shake(t, .45, 1.6, 11)
        life(t, Q, 2.2, .8)
        Q['cr'] += st(3 * a, 3 * b)
        Q['jo'] += np.stack([4 * e * np.sin(2 * np.pi * 7 * t + i) for i in range(6)], 1)
    clip('alert', 2.2, fn=f, info=dict(up=.6),
         pel=[(0, Z3), (.22, G(0, .06, -.14)), (.62, G(0, -.18, .20)), (2.2, G(0, -.12, .12))], pr=[(0, Z3), (.22, (-3, 0, 0)), (.62, (7, 0, 0)), (2.2, (5, 0, 0))],
         neck=[(0, None), (.24, (3.3, 3.5, -52, 0, 0, 0, 0)), (.62, (2.0, 6.1, -14, 4, 10, 6, 10)), (1.1, (2.3, 5.9, -24, -4, -12, -8, -12)), (1.6, (2.5, 5.6, -32)), (2.2, (2.7, 5.3, -36))],
         jw=[(0, (13, 2)), (.3, (0, 0)), (.68, (30, 10), 'over'), (1.3, (18, 4)), (2.2, (14, 2))], cr=[(0, (0, 0)), (.3, (-10, -6)), (.68, (26, 16), 'over'), (2.2, (18, 11))],
         fr=[(0, F('fr')), (.25, F('fr')), (.55, F('fr', .1, .2, .9)), (1.3, F('fr', .1, .25, .8)), (1.55, F('fr', .05, .1, 0), 'in'), (2.2, F('fr', .05, .1, 0))], frr=[(0, Z3), (.25, Z3), (.55, (30, 0, 0)), (1.3, (26, 0, 0)), (1.55, Z3, 'in'), (2.2, Z3)],
         fl=[(0, F('fl')), (.35, F('fl')), (.7, F('fl', .1, .15, .7)), (1.0, F('fl', .1, .1, 0), 'in'), (2.2, F('fl', .1, .1, 0))], flr=[(0, Z3), (.35, Z3), (.7, (22, 0, 0)), (1.0, Z3, 'in'), (2.2, Z3)])

    # --- roar: swallows the air of the hall, then gives it back
    def f(t, Q):
        a, b, e = shake(t, 1.12, 2.95, 10)
        life(t, Q, 3.8, 1.2)
        Q['nk'] += st(.6 * a, .8 * b, 1.0 * a, 1.3 * b, 1.6 * a)
        Q['hd'] += st(3.5 * b, 4.5 * a, 5 * b)
        Q['pel'] += st(.014 * a, 0, .016 * b)
        Q['cr'] += st(6 * a, 6 * b)
        Q['jo'] += np.stack([6 * e * np.sin(2 * np.pi * 9 * t + i * 1.7) for i in range(6)], 1)
        Q['wo'][:, 0] += .10 * bump(t, .2, 1.2) - .07 * ramp(t, 1.05, 1.4) * (1 - ramp(t, 2.8, 3.5)) + .012 * a
        Q['gu'] += st(.5 * bump(t, .3, 1.0), .5 * bump(t, .45, 1.1), .5 * bump(t, .6, 1.2)) + .06 * st(a, b, a)
        Q['sc'] += .10 * e[:, None]
        Q['ar'] += st(14 * a, 26 * e + 10 * b)
        Q['ho'] += st(12 * e + 4 * a, 5 * b, 0)
    clip('roar', 3.8, fn=f, info=dict(contact=1.12, end=2.8),
         pel=[(0, Z3), (.80, G(0, -.34, -.22)), (1.12, G(0, .26, .18), 'over'), (2.7, G(0, .22, .14)), (3.8, Z3)], pr=[(0, Z3), (.80, (9, 0, 0)), (1.12, (-6, 0, 0), 'over'), (2.7, (-5, 0, 0)), (3.8, Z3)],
         neck=[(0, None), (.55, (2.3, 5.0, -50)), (.88, (1.9, 5.3, -58)), (1.14, (4.3, 4.7, -6), 'over'), (1.6, (4.35, 4.4, -10, 12, 16, 6, 14)), (2.15, (4.35, 4.4, -10, -12, -16, -6, -14)), (2.7, (4.3, 4.3, -14)), (3.2, (3.4, 3.6, -46)), (3.8, None)],
         jw=[(0, (13, 2)), (.8, (-3, -4)), (1.10, (62, 14), 'over'), (2.75, (58, 12)), (3.15, (0, 0)), (3.8, (13, 2))], cr=[(0, (0, 0)), (.8, (-14, -10)), (1.14, (38, 26), 'over'), (2.7, (34, 22)), (3.8, (0, 0))],
         fr=[(0, F('fr')), (.5, F('fr')), (.85, F('fr', .1, -.3, .7)), (1.15, F('fr', .9, .5, 2.7), 'over'), (2.65, F('fr', .9, .4, 2.5)), (3.0, F('fr', 0, 0, 0), 'in'), (3.8, F('fr'))], frr=[(0, Z3), (.5, Z3), (.85, (10, 0, 0)), (1.15, (64, 0, -20), 'over'), (2.65, (58, 0, -18)), (3.0, Z3, 'in'), (3.8, Z3)],
         fl=[(0, F('fl')), (.6, F('fl')), (.92, F('fl', .1, -.3, .6)), (1.20, F('fl', .9, .5, 2.6), 'over'), (2.75, F('fl', .9, .4, 2.4)), (3.12, F('fl', 0, 0, 0), 'in'), (3.8, F('fl'))], flr=[(0, Z3), (.6, Z3), (.92, (10, 0, 0)), (1.20, (62, 0, 20), 'over'), (2.75, (56, 0, 18)), (3.12, Z3, 'in'), (3.8, Z3)])

    # --- attack_a: neck strike. Draws the bow, holds, looses, bites, worries it
    def f(t, Q):
        life(t, Q, 2.6, .8)
        w = ramp(t, 1.08, 1.2) * (1 - ramp(t, 1.65, 1.8))
        Q['hd'] += st(0, 20 * S(t * 3.4) * w, 24 * S(t * 3.4 + .2) * w)
        Q['ny'] += st(0, 9 * S(t * 3.4 - .1) * w)
        a, b, e = shake(t, .45, .95, 12)
        Q['jo'] += np.stack([4 * e * np.sin(2 * np.pi * 10 * t + i * 2) for i in range(6)], 1)
        Q['gu'] += st(.25 * bump(t, 1.5, 2.1), .25 * bump(t, 1.35, 1.95), .25 * bump(t, 1.2, 1.8))
    clip('attack_a', 2.6, fn=f, info=dict(contact=1.04, tell=.85, reach=5.3, radius=1.0),
         pel=[(0, Z3), (.55, G(0, -.42, .10)), (.88, G(0, -.48, .12)), (1.06, G(0, .52, -.24), 'in'), (1.7, G(0, .40, -.20)), (2.6, Z3)], pr=[(0, Z3), (.55, (9, 0, 0)), (.88, (10, 0, 0)), (1.06, (-13, 0, 0), 'in'), (1.7, (-10, 0, 0)), (2.6, Z3)],
         neck=[(0, None), (.52, (1.9, 5.0, -30, 5, 8)), (.88, (1.55, 5.2, -26, 6, 10)), (.97, (3.6, 3.6, -34, 2, 3), 'in'), (1.05, (5.35, 1.25, -30), 'lin'), (1.16, (5.45, 1.05, -26)), (1.65, (4.9, 1.45, -34)), (2.05, (3.9, 3.0, -52)), (2.6, None)],
         jw=[(0, (13, 2)), (.5, (34, 6)), (.90, (54, 12)), (1.0, (60, 14)), (1.08, (-2, -8), 'in'), (1.65, (0, -6)), (1.9, (16, 0)), (2.6, (13, 2))], cr=[(0, (0, 0)), (.6, (20, 14)), (.9, (24, 16)), (1.06, (-24, -12), 'in'), (1.7, (-12, -6)), (2.6, (0, 0))],
         fr=[(0, F('fr')), (.80, F('fr')), (.94, F('fr', .15, .2, .35)), (1.06, F('fr', .25, .45, 0), 'in'), (1.9, F('fr', .25, .45, 0)), (2.15, F('fr', .1, .2, .4)), (2.4, F('fr'), 'in'), (2.6, F('fr'))],
         fl=[(0, F('fl')), (.84, F('fl')), (.98, F('fl', .15, .2, .3)), (1.10, F('fl', .25, .40, 0), 'in'), (2.0, F('fl', .25, .40, 0)), (2.25, F('fl', .1, .2, .4)), (2.5, F('fl'), 'in'), (2.6, F('fl'))],
         ar=[(0, (0, 0)), (.8, (-14, 20)), (1.1, (26, -16)), (2.6, (0, 0))])

    # --- attack_b: the right hook comes round flat along the floor
    clip('attack_b', 2.8, fn=lambda t, Q: life(t, Q, 2.8, .8), info=dict(contact=1.22, tell=.9, reach=5.6, arc=[-75, 55], limb='claw_f_r'),
         pel=[(0, Z3), (.65, G(.26, -.14, -.02)), (.95, G(.30, -.16, -.02)), (1.24, G(-.16, .20, -.22), 'io'), (1.5, G(-.34, .14, -.16)), (2.8, Z3)], pr=[(0, Z3), (.65, (4, -13, 8)), (.95, (4, -16, 9)), (1.24, (-5, 8, -4), 'io'), (1.52, (-5, 19, -7)), (2.8, Z3)],
         neck=[(0, None), (.65, (2.6, 4.8, -40, 12, 22, 12, 8)), (.95, (2.5, 5.0, -40, 14, 24, 14, 10)), (1.25, (3.4, 3.9, -40, -6, -12, -14, -10)), (1.55, (3.4, 3.7, -40, -14, -20, -10, -12)), (2.8, None)],
         fr=[(0, F('fr')), (.25, F('fr', .1, -.05, .5)), (.65, G(4.6, .9, 1.7)), (.95, G(4.9, .55, 1.5)), (1.10, G(4.4, 2.9, .35), 'in'), (1.22, G(1.8, 5.1, .10), 'lin'), (1.36, G(-1.0, 4.7, .16), 'lin'), (1.56, G(-2.2, 4.1, .55), 'out'), (1.95, G(-.4, 4.0, 1.5)), (2.35, F('fr', .1, .1, .4)), (2.55, F('fr'), 'in'), (2.8, F('fr'))],
         frr=[(0, Z3), (.25, (14, 0, 0)), (.65, (34, -40, -20)), (.95, (30, -56, -24)), (1.10, (40, -34, -10), 'in'), (1.22, (52, 14, 0), 'lin'), (1.36, (46, 44, 8), 'lin'), (1.56, (40, 56, 10), 'out'), (1.95, (34, 20, 0)), (2.35, (12, 0, 0)), (2.55, Z3), (2.8, Z3)],
         fl=[(0, F('fl')), (.98, F('fl')), (1.12, F('fl', .1, -.2, .3)), (1.24, F('fl', .3, -.45, 0), 'in'), (2.1, F('fl', .3, -.45, 0)), (2.3, F('fl', .1, -.2, .35)), (2.5, F('fl'), 'in'), (2.8, F('fl'))],
         jw=[(0, (13, 2)), (.8, (22, 4)), (1.25, (40, 10)), (1.7, (12, 0)), (2.8, (13, 2))], cr=[(0, (0, 0)), (.8, (14, 10)), (1.3, (-10, -6)), (2.8, (0, 0))], bl=[(0, (0, 0)), (.9, (0, 8)), (1.5, (0, -10)), (2.8, (0, 0))])

    # --- slam: both front hooks to the roof of the hall, and down
    def f(t, Q):
        life(t, Q, 3.2, .8)
        d = np.exp(-np.maximum(t - 1.42, 0) * 5) * (t >= 1.42)
        Q['pel'] += st(0, 0, .06 * d * np.cos((t - 1.42) * 26))
        Q['nk'] += st(0, 1, 1.5, 2, 2.5) * (3.0 * d * np.sin((t - 1.42) * 24))[:, None]
        Q['sc'] += (.14 * d * np.sin((t - 1.42) * 20))[:, None]
        Q['wo'][:, 0] += .09 * d * np.cos((t - 1.42) * 18)
    clip('slam', 3.2, fn=f, info=dict(contact=1.42, tell=1.15, reach=4.4, radius=5.0),
         pel=[(0, Z3), (.35, G(0, .10, -.22)), (1.0, G(0, -.55, .55)), (1.22, G(0, -.58, .60)), (1.42, G(0, .42, -.42), 'in'), (2.0, G(0, .34, -.34)), (3.2, Z3)], pr=[(0, Z3), (.35, (-4, 0, 0)), (1.0, (20, 0, 0)), (1.22, (22, 0, 0)), (1.42, (-14, 0, 0), 'in'), (2.0, (-11, 0, 0)), (3.2, Z3)],
         neck=[(0, None), (.35, (3.3, 3.5, -50)), (1.0, (1.8, 6.6, -14)), (1.22, (1.6, 6.8, -10)), (1.43, (3.9, 3.0, -36), 'in'), (2.0, (3.7, 3.1, -40)), (2.6, (3.2, 4.2, -46)), (3.2, None)],
         **{k: v for s in 'rl' for k, v in {
             'f' + s: [(0, F('f' + s)), (.35, F('f' + s, 0, -.05, 0)), (.70, F('f' + s, .5, -.3, 2.3)), (1.02, F('f' + s, .3, -.4, 5.0)), (1.24, F('f' + s, .2, -.7, 5.35)), (1.42, F('f' + s, -.6, .95, 0), 'in'), (2.05, F('f' + s, -.6, .95, 0)), (2.4, F('f' + s, -.2, .5, .7)), (2.75, F('f' + s), 'in'), (3.2, F('f' + s))],
             'f' + s + 'r': [(0, Z3), (.35, Z3), (.70, (40, 0, 0)), (1.02, (96, 0, 0)), (1.24, (108, 0, 0)), (1.42, (-8, 0, 0), 'in'), (2.05, (-8, 0, 0)), (2.4, (18, 0, 0)), (2.75, Z3), (3.2, Z3)]}.items()},
         jw=[(0, (13, 2)), (1.0, (40, 10)), (1.25, (46, 12)), (1.45, (14, 0), 'in'), (2.2, (22, 4)), (3.2, (13, 2))], cr=[(0, (0, 0)), (1.0, (28, 18)), (1.45, (-22, -10), 'in'), (1.9, (4, 2)), (3.2, (0, 0))],
         bl=[(0, (0, 0)), (1.1, (-8, 0)), (1.5, (9, 0)), (3.2, (0, 0))], ar=[(0, (0, 0)), (1.1, (24, 30)), (1.5, (-26, -10)), (3.2, (0, 0))], ho=[(0, Z3), (1.1, (10, 0, 0)), (1.5, (-14, 0, 0)), (3.2, Z3)])

    # --- spit: three swallows the wrong way, then a whip of the head
    def f(t, Q):
        life(t, Q, 2.6, .7)
        for i, d in enumerate((0, .10, .20)):
            Q['gu'][:, i] += .55 * bump(t, .10 + d, .50 + d) + .75 * bump(t, .42 + d, .86 + d) + .95 * bump(t, .74 + d, 1.22 + d * .4)
        a, b, e = shake(t, .5, 1.2, 8)
        Q['hd'] += st(3 * a, 4 * b, 4 * a)
        Q['wo'][:, 0] += .07 * bump(t, .1, .7) - .06 * bump(t, .6, 1.4)
    clip('spit', 2.6, fn=f, info=dict(contact=1.28, release=1.28, tell=1.05, bone='head', count=3),
         pel=[(0, Z3), (.55, G(0, -.10, -.16)), (1.08, G(0, -.36, .06)), (1.28, G(0, .30, -.06), 'in'), (2.6, Z3)], pr=[(0, Z3), (.55, (-3, 0, 0)), (1.08, (8, 0, 0)), (1.28, (-7, 0, 0), 'in'), (2.6, Z3)],
         neck=[(0, None), (.30, (2.9, 4.2, -56)), (.50, (2.7, 4.5, -42)), (.72, (2.5, 4.4, -62)), (1.08, (1.7, 5.4, -40)), (1.28, (4.5, 4.1, -14), 'in'), (1.42, (4.5, 3.6, -34)), (1.9, (3.7, 3.4, -58)), (2.6, None)],
         jw=[(0, (13, 2)), (.7, (-3, -6)), (1.10, (4, -8)), (1.24, (56, 16), 'in'), (1.5, (40, 8)), (1.75, (13, 2)), (1.95, (22, 0)), (2.6, (13, 2))], cr=[(0, (0, 0)), (1.05, (-16, -10)), (1.3, (24, 16), 'in'), (2.6, (0, 0))])

    # --- birth: she folds over her own belly and the sacs answer one after another
    def f(t, Q):
        life(t, Q, 4.4, .7, 2)
        for i in range(4):
            d = (0, .16, .36, .52)[i]
            for k, h in ((.55, .14), (1.15, .20), (1.75, .28)):
                Q['sc'][:, i] += h * bump(t, k + d - .28, k + d + .34)
            Q['sc'][:, i] += .42 * ramp(t, 2.25, 2.72) * (1 - ramp(t, 2.78, 2.95)) - .20 * ramp(t, 2.80, 3.0) * (1 - ramp(t, 3.4, 4.4))
        Q['wo'][:, 0] += -.10 * bump(t, .3, .9) - .13 * bump(t, .95, 1.55) - .15 * bump(t, 1.6, 2.2) + .12 * ramp(t, 2.2, 2.7) * (1 - ramp(t, 2.75, 3.0))
        for k in (.55, 1.15, 1.75):
            h = bump(t, k - .25, k + .4)
            Q['pel'] += st(0, .03 * h, -.10 * h)
            Q['bl'] += st(-7 * h, 0)
            Q['nk'] += st(-1, -2, -2, -2, -3) * h[:, None]
        a, b, e = shake(t, 2.1, 2.95, 9)
        Q['pel'] += st(.02 * a, 0, .02 * b)
        Q['hd'] += st(4 * a, 5 * b, 0)
        Q['ar'] += st(16 * a, 14 * b)
        Q['ho'] += st(8 * a, 6 * b, 0)
        Q['jo'] += np.stack([5 * e * np.sin(2 * np.pi * 8 * t + i * 1.7) for i in range(6)], 1)
    clip('birth', 4.4, fn=f, info=dict(contact=2.8, release=2.8, pulses=[.55, 1.15, 1.75]),
         pel=[(0, Z3), (.5, G(0, .05, .10)), (2.2, G(0, .10, .02)), (2.72, G(0, .18, .34)), (2.86, G(0, .10, -.20), 'in'), (3.3, G(0, .06, -.14)), (4.4, Z3)], pr=[(0, Z3), (.5, (-4, 0, 0)), (2.2, (-5, 0, 0)), (2.72, (9, 0, 0)), (2.86, (-5, 0, 0), 'in'), (4.4, Z3)],
         neck=[(0, None), (.6, (3.4, 3.1, -76, 8, 14)), (1.3, (3.3, 2.7, -84, -6, -12)), (2.1, (3.3, 2.5, -86, 4, 6)), (2.7, (2.5, 5.9, 18)), (2.9, (3.6, 4.4, -10), 'in'), (3.5, (3.4, 3.0, -58)), (4.4, None)],
         jw=[(0, (13, 2)), (2.1, (10, 0)), (2.7, (58, 14)), (2.95, (50, 10)), (3.4, (8, 0)), (4.4, (13, 2))], cr=[(0, (0, 0)), (2.1, (-12, -8)), (2.7, (32, 22)), (3.4, (-4, 0)), (4.4, (0, 0))])

    # --- climb: tears her roots loose, goes hand over hand, three hooks at a time, and drops into the new perch.
    # The game carries her there in 3 s, slowest at both ends. 1.2 to 1.8 is one full round that ends as it began, so it can repeat.
    P, ST = .6, .54                                     # one full round of a hook, and its share of it spent pulling
    # first bite, last bite and landing of each hook; where it takes hold and lets go; how high it swings
    HAUL = dict(fl=(.70, 1.90, 2.48, (.45, 1.95, .35), (-.40, -1.20, 0), 2.7), mr=(.76, 1.96, 2.56, (.30, 1.55, .15), (-.25, -1.45, 0), 1.6), hl=(.82, 2.02, 2.64, (.15, 1.45, .05), (-.15, -1.05, 0), 1.4),
                fr=(1.00, 2.20, 2.76, (.45, 1.95, .35), (-.40, -1.20, 0), 2.7), ml=(1.06, 2.26, 2.84, (.30, 1.55, .15), (-.25, -1.45, 0), 1.6), hr=(1.12, 2.32, 2.90, (.15, 1.45, .05), (-.15, -1.05, 0), 1.4))

    def haul(t, k):
        """Where hook k is, and its pitch."""
        t0, t1, t2, a, b, up = HAUL[k]
        a, b, r = F(k, *a), F(k, *b), TIP[k]
        x, ang = np.repeat(r[None], len(t), 0), np.zeros(len(t))
        for i, s in enumerate(t):
            if s < t0:
                g, h, u = r, a, (s - t0 + .36) / .36
            else:
                u = (min(s, t1 + P * .98) - t0) / P % 1
                if s >= t1:
                    u = (s - t1) / P
                if u < ST:
                    x[i] = a + (b - a) * (.75 * u / ST + .25 * (u / ST) ** 2)
                    ang[i] = -14 * S(u / ST / 2)
                    continue
                e = t2 if s >= t1 else t0 + np.ceil((s - t0) / P + 1e-9) * P
                off = e - (1 - ST) * P if s < t1 else t1 + ST * P
                g, h, u = b, r if s >= t1 else a, (s - off) / (e - off)
            if u <= 0:
                x[i] = g
            elif u >= 1:
                x[i] = h
            else:
                w = u * u * (3 - 2 * u)
                lift = np.sin(np.pi * u ** .85) ** 1.3
                x[i] = g + (h - g) * w + G((.55 if k[1] == 'r' else -.55) * lift, 0, up * lift)
                ang[i] = 64 * lift
        return x, ang

    def f(t, Q):
        e = ramp(t, .55, .95) * (1 - ramp(t, 2.2, 2.65))
        c = (t - .70) / P                                # whole numbers: left front bites; halves: right front
        for i in range(4):
            Q['sc'][:, i] += .05 * S(2 * c - .12 * i)
        for i in range(6):
            Q['jo'][:, i] += 3 * S(2 * c - i / 6) + 2 * S(c + i * .37)
        Q['pel'] += st(.16 * S(c - .05), .28 * S(2 * c - .02), .20 * S(2 * c - .27)) * e[:, None]
        Q['pr'] += st(3.2 * S(2 * c - .15), 5.0 * S(c + .02), 6.0 * S(c - .10)) * e[:, None]
        Q['bl'] += st(4.0 * S(2 * c - .32), -9.0 * S(c - .12)) * e[:, None]
        Q['nk'] += st(1.5 * S(2 * c - .25), 2.0 * S(2 * c - .32), 2.4 * S(2 * c - .39), 2.6 * S(2 * c - .46), 2.6 * S(2 * c - .53)) * e[:, None]
        Q['ny'] += st(-7 * S(c - .06), -9 * S(c - .16)) * e[:, None]
        Q['hd'] += st(4 * S(2 * c - .6), 6 * S(c - .28), -9 * S(c - .20)) * e[:, None]
        Q['jw'] += st(7 * S(2 * c - .3), 3 * S(2 * c - .35)) * e[:, None]
        Q['wo'][:, 0] += .05 * S(2 * c - .4) * e
        Q['ar'] += st(12 * S(2 * c - .3), 14 * S(c)) * e[:, None]
        Q['ho'] += st(8 * S(2 * c - .35), 0, 5 * S(c - .2)) * e[:, None]
        Q['an'] += st(.07 * S(2 * c - .45), .04 * S(2 * c - .2)) * e[:, None]
        a, b, r = shake(t, .28, .75, 11)                 # the roots give
        Q['pel'] += st(.035 * a, 0, .03 * b)
        Q['jo'] += np.stack([5 * r * np.sin(2 * np.pi * 9 * t + i * 1.7) for i in range(6)], 1)
        d = np.exp(-np.maximum(t - 2.80, 0) * 8) * (t >= 2.80)
        Q['nk'] += st(0, 1, 1.5, 2, 2.5) * (2.0 * d * np.sin((t - 2.80) * 22))[:, None]
        Q['wo'][:, 0] += .10 * d * np.sin((t - 2.80) * 17)
        for k in HAUL:
            x, ang = haul(t, k)
            Q[k] = x
            Q[k + 'r'] = Q[k + 'r'] + st(ang, 0, 0) * (.6 if k[0] == 'h' else 1)
    calm = [(b, hz, .5, a) for b, hz, _, a in springs]      # settled before the part that repeats
    clip('climb', 3.4, fn=f, springs=calm, info=dict(release=.52, move=[.5, 2.8], loop_part=[1.2, 1.8], bites=[.7, 1.0, 1.3, 1.6, 1.9, 2.2, 2.5, 2.8], land=2.8, settled=3.0),
         pel=[(0, Z3), (.34, G(0, -.34, -.24)), (.64, G(0, .34, .86), 'io'), (.95, G(0, .20, .72)), (2.2, G(0, .20, .72)), (2.55, G(0, -.10, .74)), (2.82, G(0, .14, -.28), 'in'), (3.06, G(0, .02, .05)), (3.4, Z3)],
         pr=[(0, Z3), (.34, (-6, 0, 0)), (.64, (10, 0, 0), 'io'), (.95, (3, 0, 0)), (2.2, (3, 0, 0)), (2.55, (9, 0, 0)), (2.82, (-7, 0, 0), 'in'), (3.06, (1.5, 0, 0)), (3.4, Z3)],
         neck=[(0, None), (.34, (2.2, 4.9, -34, 4, 6, 4, 6)), (.68, (4.5, 4.9, -4), 'io'), (.95, (4.9, 4.0, -12)), (2.2, (4.9, 4.0, -12)), (2.55, (3.0, 5.6, -20)), (2.86, (4.2, 3.1, -36), 'in'), (3.08, (3.4, 4.2, -38)), (3.4, None)],
         jw=[(0, (13, 2)), (.34, (2, -2)), (.62, (52, 12), 'over'), (.95, (24, 4)), (2.2, (24, 4)), (2.55, (40, 10)), (2.86, (6, -4), 'in'), (3.4, (13, 2))],
         cr=[(0, (0, 0)), (.34, (-12, -8)), (.62, (32, 20), 'over'), (.95, (-14, -8)), (2.2, (-14, -8)), (2.55, (28, 18)), (2.88, (-10, -4), 'in'), (3.4, (0, 0))],
         bl=[(0, (0, 0)), (.36, (5, 0)), (.70, (-7, 0)), (.95, (-3, 0)), (2.2, (-3, 0)), (2.55, (-5, 0)), (2.88, (6, 0), 'in'), (3.4, (0, 0))],
         an=[(0, (0, 1)), (.36, (0, 1)), (.60, (.60, .72), 'over'), (.95, (.72, .60)), (2.2, (.72, .60)), (2.58, (.62, .68)), (2.84, (0, 1.06), 'in'), (3.1, (0, 1)), (3.4, (0, 1))])

    # --- hit
    clip('hit', .8, fn=lambda t, Q: (life(t, Q, .8, .5), Q['sc'].__iadd__((-.12 * bump(t, 0, .3) + .10 * bump(t, .2, .6))[:, None])),
         pel=[(0, Z3), (.12, G(.08, -.16, -.06), 'out'), (.36, G(.02, .03, -.04)), (.8, Z3)], pr=[(0, Z3), (.12, (4, -3, 3), 'out'), (.36, (-3, 1, -1)), (.8, Z3)],
         neck=[(0, None), (.14, (2.3, 4.7, -4, -12, -20, -16, 16), 'out'), (.40, (3.5, 3.7, -52, 4, 8, 8, -6)), (.8, None)], jw=[(0, (13, 2)), (.13, (44, 12), 'out'), (.45, (4, -4)), (.8, (13, 2))], cr=[(0, (0, 0)), (.14, (18, 14), 'out'), (.42, (-10, -4)), (.8, (0, 0))],
         ar=[(0, (0, 0)), (.14, (24, 26), 'out'), (.8, (0, 0))], ho=[(0, Z3), (.14, (12, 0, 0), 'out'), (.8, Z3)])

    # --- stagger: the front hooks slide out from under her, the neck comes down across the floor
    def f(t, Q):
        k = ramp(t, 1.0, 1.4) * (1 - ramp(t, 2.9, 3.4))
        life(t, Q, 4.2, 1.0, 2)
        Q['pel'] += st(0, 0, .035 * S(t / .9) * k)
        Q['wo'][:, 0] += .04 * S(t / .9 - .1) * k
        Q['sc'] += (k * (.08 + .16 * np.maximum(S(t / .55), 0) ** 2))[:, None]
        Q['hd'] += st(0, 7 * S(t / 1.3) * k, 5 * S(t / 1.1) * k)
        Q['jw'] += st(8 * S(t / .9 - .2) * k, 0)
    clip('stagger', 4.2, fn=f, info=dict(open=[1.0, 3.2], down=.95),
         pel=[(0, Z3), (.18, G(.14, -.30, .06), 'out'), (.55, G(.05, -.06, -.12)), (.95, G(-.06, .28, -.46), 'in'), (1.12, G(-.06, .26, -.37)), (1.3, G(-.06, .27, -.45)), (3.1, G(-.06, .25, -.43)), (3.7, G(0, -.04, .06), 'io'), (4.2, Z3)],
         pr=[(0, Z3), (.18, (9, -5, 5), 'out'), (.55, (2, 0, 4)), (.95, (-12, 5, -8), 'in'), (1.2, (-9, 5, -7)), (3.1, (-10, 5, -7)), (3.7, (3, 0, 0), 'io'), (4.2, Z3)],
         neck=[(0, None), (.20, (1.9, 5.6, 26, -10, -18, -14, 20), 'out'), (.58, (3.2, 4.9, 6, 4, 10, 0, -10)), (.96, (5.2, .66, -14, 14, 16, 6, 34), 'in'), (1.10, (5.2, .98, -8, 14, 16, 6, 38)), (1.28, (5.2, .64, -12, 15, 17, 6, 40)), (3.05, (5.1, .66, -12, 14, 18, 10, 38)), (3.5, (4.0, 2.4, -50, 4, 6)), (4.2, None)],
         jw=[(0, (13, 2)), (.2, (56, 14), 'out'), (.8, (18, 0)), (1.0, (16, 0)), (1.4, (7, 0)), (3.0, (6, 0)), (4.2, (13, 2))], cr=[(0, (0, 0)), (.2, (28, 20), 'out'), (.97, (-52, -22)), (1.2, (-40, -12)), (3.0, (-46, -16)), (4.2, (0, 0))],
         fr=[(0, F('fr')), (.20, F('fr')), (.42, F('fr', .3, .1, .7)), (.70, F('fr', .5, .1, 0), 'in'), (1.0, F('fr', 1.5, .3, .05)), (3.05, F('fr', 1.5, .3, .05)), (3.4, F('fr', .7, .2, .7)), (3.65, F('fr'), 'in'), (4.2, F('fr'))], frr=[(0, Z3), (.70, Z3), (1.0, (10, -20, -34)), (3.05, (10, -20, -34)), (3.4, (16, 0, -10)), (3.65, Z3), (4.2, Z3)],
         fl=[(0, F('fl')), (.55, F('fl')), (.95, F('fl', 1.2, .7, .05)), (3.15, F('fl', 1.2, .7, .05)), (3.55, F('fl', .5, .3, .6)), (3.85, F('fl'), 'in'), (4.2, F('fl'))], flr=[(0, Z3), (.55, Z3), (.95, (16, 14, 32)), (3.15, (16, 14, 32)), (3.55, (16, 0, 10)), (3.85, Z3), (4.2, Z3)],
         ar=[(0, (0, 0)), (.2, (30, 34), 'out'), (1.0, (-20, 10)), (3.0, (-14, 6)), (4.2, (0, 0))], ho=[(0, Z3), (.2, (14, 0, 0)), (1.0, (-16, 0, 0)), (3.1, (-10, 0, 0)), (4.2, Z3)], bl=[(0, (0, 0)), (.3, (-8, 4)), (1.0, (8, -4)), (3.1, (6, -3)), (4.2, (0, 0))])

    # --- death_a: one last scream at the roof, the hooks let go and fold in like a dead spider's, the neck falls last
    def f(t, Q):
        k = 1 - ramp(t, 3.4, 5.6)
        life(t, Q, 1.8, 1.0)
        for n in ('sc', 'wo', 'gu'):
            Q[n] = np.asarray(BASE[n], float) + (Q[n] - np.asarray(BASE[n], float)) * k[:, None]
        Q['jo'] *= k[:, None]
        Q['ar'] *= k[:, None]
        Q['ho'] *= k[:, None]
        a, b, e = shake(t, .55, 2.5, 8)
        Q['nk'] += st(.6 * a, 1.0 * b, 1.4 * a, 1.8 * b, 2.2 * a)
        Q['hd'] += st(5 * b, 7 * a, 7 * b)
        Q['pel'] += st(.03 * a, 0, .03 * b)
        for i in range(4):
            d = (.0, .35, .9, 1.4)[i]
            Q['sc'][:, i] += .38 * bump(t, .5 + d, 1.3 + d) - .42 * ramp(t, .95 + d, 1.5 + d)
        Q['wo'][:, 0] += .10 * bump(t, .4, 1.6) - .24 * ramp(t, 2.4, 5.8)
        Q['gu'] += -.35 * ramp(t, 3, 5)[:, None]
        for lk, d in (('fr', 0), ('ml', .4), ('hr', .2)):           # nerves
            Q[lk][:, 2] += .10 * bump(t, 5.4 + d, 5.7 + d) + .06 * bump(t, 6.0 + d, 6.2 + d)
    fold = lambda k, x, y, z: G(x * (1 if k[1] == 'r' else -1), y, z)
    clip('death_a', 7.0, fn=f, info=dict(collapse=3.15, fall=3.75, bursts=[.95, 1.3, 1.85, 2.35]),
         pel=[(0, Z3), (.25, G(.12, -.34, .10), 'out'), (.8, G(0, -.10, .34)), (1.5, G(.18, .10, .20)), (2.1, G(-.20, -.05, .26)), (2.6, G(0, .10, .10)), (3.15, G(.04, .18, -.50), 'in'), (3.35, G(.04, .18, -.40)), (3.6, G(.04, .18, -.50)), (7.0, G(.04, .18, -.54))],
         pr=[(0, Z3), (.25, (9, 4, -5), 'out'), (.8, (13, 0, 0)), (1.5, (6, -10, 9)), (2.1, (8, 10, -9)), (2.6, (4, 0, 0)), (3.15, (-6, 3, 5), 'in'), (3.4, (-3, 3, 5)), (7.0, (-5, 3, 6))],
         neck=[(0, None), (.25, (1.8, 5.8, 30, -10, -16, -12, 18), 'out'), (.8, (1.9, 6.7, 40, 6, 10, 0, -10)), (1.45, (2.3, 6.3, 24, -26, -30, -10, -20)), (2.1, (2.1, 6.5, 32, 26, 30, 12, 20)), (2.7, (1.9, 6.9, 46)), (3.1, (2.2, 6.0, 20, 0, 8)), (3.76, (4.9, .62, -12, 16, 26, 10, 56), 'in'), (3.92, (4.9, .92, -6, 16, 27, 10, 60)), (4.12, (4.9, .60, -10, 17, 28, 10, 66)), (7.0, (4.95, .54, -12, 17, 30, 12, 74))],
         jw=[(0, (13, 2)), (.25, (50, 14), 'out'), (.8, (66, 18)), (2.7, (62, 18)), (3.6, (20, 2)), (3.8, (26, 4)), (4.4, (12, 0)), (5.6, (15, -2)), (7.0, (17, -4))], cr=[(0, (0, 0)), (.25, (28, 20), 'out'), (2.7, (36, 26)), (3.76, (-50, -20)), (4.0, (-38, -12)), (5.5, (-56, -24)), (7.0, (-60, -26))],
         **{k: v for lk, t0, tgt, r in (('fr', 2.55, (.95, 2.15, .55), (-46, 26, 0)), ('fl', 2.75, (1.25, 2.45, .45), (-38, 30, 0)), ('mr', 2.7, (1.95, .55, .50), (-20, 0, 52)), ('ml', 2.5, (2.15, .35, .42), (-16, 0, 48)), ('hr', 2.85, (1.75, -2.95, .45), (40, 0, 34)), ('hl', 2.65, (2.0, -3.15, .40), (34, 0, 30)))
            for k, v in {
                lk: [(0, TIP[lk]), (t0 - 1.75, TIP[lk]), (t0 - 1.45, F(lk, .4, 0, 1.2 if lk[0] == 'f' else .7)), (t0 - 1.1, F(lk, .5, 0, 0), 'in'), (t0, F(lk, .5, 0, 0)), (t0 + .5, F(lk, .7, 0, 1.0)), (t0 + 1.0, fold(lk, tgt[0] + .3, tgt[1], tgt[2] + .5)), (t0 + 2.4, fold(lk, *tgt)), (7.0, fold(lk, tgt[0] - .05, tgt[1], tgt[2] - .02))],
                lk + 'r': [(0, Z3), (t0, Z3), (t0 + .5, (r[0] * .3, r[1] * .3 * (1 if lk[1] == 'r' else -1), r[2] * .3 * (1 if lk[1] == 'r' else -1))), (t0 + 2.4, (r[0], r[1] * (1 if lk[1] == 'r' else -1), r[2] * (1 if lk[1] == 'r' else -1))), (7.0, (r[0] * 1.05, r[1] * (1 if lk[1] == 'r' else -1), r[2] * (1 if lk[1] == 'r' else -1)))]}.items()},
         ar=[(0, (0, 0)), (.3, (30, 34), 'out'), (2.6, (26, 30)), (3.3, (-30, 0)), (7.0, (-44, -20))], ho=[(0, Z3), (.3, (16, 0, 0)), (2.6, (12, 0, 0)), (3.3, (-20, 0, 0)), (7.0, (-26, 0, 6))], bl=[(0, (0, 0)), (.8, (-10, 0)), (2.6, (-8, 0)), (3.3, (8, 0)), (7.0, (6, 0))])

    return dict(height=7.0, radius=2.2, length=8.5, head_bone='head', weak_bones=[f'sac_{i}' for i in range(1, 5)], mouth=dict(bone='head', offset=1.7), static=True,
                meshes=dict(body='body', sacs=[f'sac_{i}' for i in range(1, 5)]), **body.clips)
