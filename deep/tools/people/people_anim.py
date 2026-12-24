"""How the people move. Metres on the figure itself; +x is the person's right. A hand is given a place for its wrist and, when it
matters, the way its fingers point (f) and the way its thumb side looks (u); everything else follows from the body."""
import numpy as np
import bpy
from motion import *  # noqa: F401,F403
from motion import Body, curves, track
from rig import between_blend, frame
from human import SHAPES

Z3 = (0, 0, 0)
MX = np.array([-1, 1, 1.0])
S = lambda x: np.sin(2 * np.pi * x)
C = lambda x: np.cos(2 * np.pi * x)
bump = lambda t, a, b: np.where((t > a) & (t < b), np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)) ** 2, 0)
ramp = lambda t, a, b: (lambda u: u * u * (3 - 2 * u))(np.clip((t - a) / (b - a), 0, 1))
hold = lambda t, a, b, c, d: ramp(t, a, b) * (1 - ramp(t, c, d))
st = lambda *c: np.stack(np.broadcast_arrays(*[np.atleast_1d(np.asarray(x, float)) for x in c]), 1)
G = lambda *a: np.array(a, float)
HIPF, HIPU = G(-.42, .85, -.30), G(-.76, -.40, .34)              # a hand on the hip: palm down on it, thumb behind
FACE = [s for s in SHAPES if s != 'mouth_open']                     # the mouth belongs to the voice


def unit(v):
    return v / max(np.linalg.norm(v), 1e-9)


class People(Body):
    """Body for a Human: feet that roll over the ball, hands aimed in the world or left to the wrist, fingers, eyes and face."""

    CALM = dict(work=.85, startled=.85, walk=1.0)

    def clip(self, name, length, loop=False, fn=None, **k):
        """Head and neck are kept gentle everywhere: a performance of the face may be laid over them."""
        c = self.CALM.get(name, .55)

        def soft(t, Q):
            fn(t, Q)
            for key in ('hd', 'nk'):
                Q[key][:] = self.base[key] + (Q[key] - self.base[key]) * c
        return super().clip(name, length, loop, fn=soft if fn else None, **k)

    def solve(self, q):
        rig, m = self.rig, self.m
        p = rig.pose()
        self.torso(p, q)
        for s, k in (('r', 1), ('l', -1)):
            goal = q['h' + s]
            i = rig.ix['upperarm_' + s]
            up = np.clip((goal[2] - p.P[i][2] + .12) / .45, 0, 1) * 20 + q['sh'][0 if k > 0 else 1]
            fw = np.clip((goal - p.P[i]) @ p.D[rig.ix['chest']][:, 1] / .5, 0, 1) * 10
            p.turn('shoulder_' + s, axis((0, 1, 0), -up * k) @ axis((0, 0, 1), fw * k))
            p.fk('shoulder_' + s)
            pole = p.D[rig.ix['chest']] @ (G(.45 * k, -1, -.35) + q['h' + s + 'p'] * [k, 1, 1])
            p.ik('upperarm_' + s, 'forearm_' + s, 'hand_' + s, goal, pole)
            w = q['h' + s + 'w'][0]
            if w > 0:
                D = p.D[rig.ix['hand_' + s]]
                f = unit(q['h' + s + 'f'])
                u = q['h' + s + 'u']
                goal_ = frame(f, unit(u - f * (u @ f))) @ self.hand[s][2].T
                p.setD('hand_' + s, between_blend(goal_ @ D.T, min(w, 1)) @ D)
            p.rot('hand_' + s, *q['h' + s + 'r'])
            a = self.hand[s][3]
            c1, c2, th, idx = q['g' + s]
            for b, d in (('fingers1_', c1), ('fingers2_', c2), ('index1_', c1 * (1 - idx)), ('index2_', c2 * (1 - idx))):
                p.turn(b + s, axis(a, d))
            p.turn('thumb1_' + s, axis(self.hand[s][4], th * .6))
            p.turn('thumb2_' + s, axis(self.hand[s][4], th * .8))
            p.fk('hand_' + s)
            # legs: the goal is the ball of the foot on the floor; a raised toe pivots on the heel
            r = q['f' + s + 'r']
            D = pyr(*r)
            tip = self.ball[s]
            g = q['f' + s] + G(0, 0, max(np.sin(np.radians(r[0])), 0) * self.heel)
            pole = p.D[rig.ix['hips']] @ G(.12 * k, 1, 0)
            p.ik('thigh_' + s, 'shin_' + s, 'foot_' + s, g - D @ (tip - rig.head[rig.ix['foot_' + s]]), pole, D)
            p.rot('toe_' + s, -min(r[0], 0) * .9)
            p.fk('foot_' + s)
        if 'ladle' in rig.ix and q['lad'][0] > 0:
            i, h = rig.ix['ladle'], rig.ix['hand_r']
            j = rig.par[i]
            at = p.point('hand_r', self.hand['r'][0])
            D = p.D[h] @ between((0, 0, 1), self.hand['r'][1])
            base = p.P[j] + p.D[j] @ (rig.head[i] - rig.head[j])
            w = min(q['lad'][0], 1)
            p.T[i] = p.D[j].T @ (at - base) * w
            p.setD('ladle', between_blend(D @ p.D[j].T, w) @ p.D[j])
            p.P[i] = base + (at - base) * w
        return p


def fit(M, base=None, springs=(), only=None):
    """A People body with everything measured off the figure."""
    rig = Rig(M)
    h = M.height / 1.63
    H = lambda b: rig.head[rig.ix[b]]
    hand, ball = {}, {}
    for s in 'rl':
        grip, across, out = M.palm('_' + s)
        along = unit(H('fingers1_' + s) - H('hand_' + s))
        a = across if np.cross(across, along) @ out > 0 else -across
        t = unit(rig.tail[rig.ix['thumb2_' + s]] - H('thumb1_' + s))
        ta = np.cross(t, unit(out * .6 - across * .8))
        hand[s] = (grip, across, frame(along, unit(across - along * (across @ along))), a, unit(ta))
        ball[s] = H('toe_' + s) * [1, 1, 0]
    F0 = ball['r'].copy()
    hang = G(H('upperarm_r')[0] + .115 * h, .055 * h, H('upperarm_r')[2] - .455 * h)
    B0 = dict(pel=(0, 0, -.012 * h), pr=Z3, sp=Z3, nk=Z3, hd=Z3, eye=(0, 0), sh=(0, 0), face=np.zeros(len(FACE)), lad=(0,), br=(0,),
              hr=hang, hl=hang * MX, hrr=Z3, hlr=Z3, hrf=(0, 1, 0), hlf=(0, 1, 0), hru=(0, 0, 1), hlu=(0, 0, 1), hrw=(0,), hlw=(0,), hrp=Z3, hlp=Z3, gr=(16, 22, 8, .25), gl=(16, 22, 8, .25),
              fr=F0, fl=F0 * MX, frr=Z3, flr=Z3)
    B0.update(base or {})

    def torso(p, q):
        b = q['br'][0]                                             # breath: chest rises, shoulders follow, belly fills
        p.loc('hips', q['pel'])
        p.rot('hips', *q['pr'])
        p.rot('spine', *(q['sp'] * .45 + G(.6 * b, 0, 0)))
        p.rot('chest', *(q['sp'] * .55 + G(1.1 * b, 0, 0)))
        p.rot('neck', *(q['nk'] - G(.9 * b, 0, 0)))
        p.rot('head', *(q['hd'] - G(.6 * b, 0, 0)))
        p.fk()
        for s in ('_r', '_l'):
            p.rot('eye' + s, q['eye'][1], q['eye'][0])
        p.fk('head')
    groups = dict(fr=('foot_r', 'toe_r'), fl=('foot_l', 'toe_l'))
    body = People(rig, B0, dict(fr=0, fl=0), torso, groups, list(springs), lambda Q, g, x: None)
    body.m, body.hand, body.ball, body.heel = M, hand, ball, .165 * h
    body.keep, body.only = ('face',), only
    body.h, body.hang, body.foot, body.B0 = h, hang, F0, B0
    return body


def faces(M, tracks):
    """Write the blend shape tracks beside the bone tracks, in the same actions."""
    for o in M.meshes:
        k = o.data.shape_keys
        if not k:
            continue
        for name, keep in tracks.items():
            act = bpy.data.actions[name]
            slot = act.slots.new('KEY', k.name)
            bag = act.layers[0].strips[0].channelbag(slot, ensure=True)
            for i, s in enumerate(FACE):
                if s in k.key_blocks:
                    curves(act, bag.fcurves, f'key_blocks["{s}"].value', None, np.clip(keep['face'][:, i:i + 1], 0, 1), len(keep['face']))
            track(k, act, slot, name)
        k.animation_data.action = None
        for b in k.key_blocks:
            b.value = 0


def face(Q, t, blinks=(), **amount):
    """Add to the face: smile=.3 or an array over time; blinks at the given seconds."""
    for k, v in amount.items():
        for n in (('blink_r', 'blink_l') if k == 'blink' else (k,)):
            Q['face'][:, FACE.index(n)] += v
    for a in blinks:
        b = np.clip(np.interp(t, [a, a + .07, a + .10, a + .22], [0, 1, 1, 0]), 0, 1)
        for n in ('blink_r', 'blink_l'):
            i = FACE.index(n)
            Q['face'][:, i] = np.maximum(Q['face'][:, i], b)


def settle(Q, t, L, sway=1.0, breaths=2, seed=0.0):
    """What a body never stops doing: breathing, and moving its weight from foot to foot."""
    Q['br'][:, 0] += -C(breaths * t / L)
    lag = lambda d: -C(breaths * (t / L - d))
    Q['pel'] += st(.012 * sway * S(t / L + seed), .004 * S(t / L + .2 + seed), -.002 * C(2 * t / L))
    Q['pr'] += st(0, 1.2 * sway * S(t / L + .1 + seed), -1.3 * sway * S(t / L + seed))
    Q['sp'] += st(0, -.8 * sway * S(t / L + .05 + seed), 1.5 * sway * S(t / L - .03 + seed))
    Q['sh'] += st(1.2 * lag(.03), 1.2 * lag(.03))
    Q['hr'][:, 2] += .004 * lag(.05)
    Q['hl'][:, 2] += .004 * lag(.07)
    Q['hr'][:, 0] += .010 * sway * S(t / L - .06 + seed)
    Q['hl'][:, 0] += .010 * sway * S(t / L - .06 + seed)
    Q['eye'] += st(2.2 * S(t / L * 3 + .3) * (S(t / L * 2) > .2), 1.0 * S(t / L * 2 + .1))


def walk(body, T, speed, lift=.085, sway=1.0, swing=.20, duty=.60, lean=2.0, **more):
    """A walk on the spot; the ground moves back at `speed`. T is one full cycle, two steps."""
    T = round(T * 30) / 30                                          # whole frames, or the loop's end is bent to its start and the feet skid
    h = body.h

    def f(t, Q):
        ph = t / T
        f.on = {}
        for s, k, o in (('r', 1, 0), ('l', -1, .5)):
            x = ph - o
            y, z, u = loco(x, duty, speed, T, lift * h)
            on = np.mod(x, 1) < duty
            c = np.mod(x, 1)
            pitch = np.interp(c, [0, .10, .36, .50, duty, duty + .10, .86, 1.0], [17, 0, 0, -16, -44, -56, 2, 17])
            for _ in range(2):
                pitch = np.convolve(np.pad(pitch[:-1], 2, 'wrap'), [.25, .5, .25], 'same')[2:-2]
                pitch = np.append(pitch, pitch[0])
            Q['f' + s][:] = st(body.foot[0] * k * .74, body.foot[1] - .03 * h + y, z)
            Q['f' + s + 'r'][:, 0] = pitch
            f.on['f' + s] = on & (c > .08)
            a = C(x + .02)                                          # the arm goes against its leg
            Q['h' + s] += st(-.025 * k * h + .012 * k * a, -a * swing * h + .03 * h, (.030 * np.abs(a) + .025 * np.maximum(-a, 0)) * h)
            Q['h' + s + 'r'][:, 0] += -8 * C(x - .06)
        Q['pel'] += st(-.020 * sway * S(ph + .02) * h * -1, 0, (-.002 + .017 * -C(2 * ph - .04)) * h)
        Q['pr'] += st(-lean * .4, 6 * C(ph), 3.2 * sway * S(ph + .02))
        Q['sp'] += st(-lean + 1.0 * C(2 * ph), -10 * C(ph - .02), -4.0 * sway * S(ph))
        Q['nk'] += st(lean * .7 - .8 * C(2 * ph - .1), 3 * C(ph - .03), 0)
        Q['hd'] += st(lean * .5, 1.5 * C(ph - .06), 1.2 * sway * S(ph - .05))
        Q['br'][:, 0] += -C(ph) * .5
        face(Q, t, (.45,))
        if 'extra' in more:
            more['extra'](t, Q)
    toe = {k: ('foot_' + k[1], body.ball[k[1]]) for k in ('fr', 'fl')}
    body.clip('walk', T, True, fn=f, floor=False, check=(toe, speed, f), info=dict(speed=round(speed, 2)))


def sit(body, L=8.0, seat=.46, hands=None, foot=None, lean=0.0):
    """In a chair whose front edge is under the knees. Hands rest on the thighs unless hands(t, Q, lap) places them; lap is a wrist's place over the right thigh."""
    h = body.h
    lap = G(.135 * h, .190 * h, seat + .205 * h)

    def f(t, Q):
        Q['br'][:, 0] += -C(2 * t / L)
        Q['pel'] += st(.004 * S(t / L), -.10, seat + .125 * h - body.rig.head[body.rig.ix['hips']][2])
        Q['pr'] += st(6, 0, 0)
        Q['sp'] += st(-4 + lean + .8 * S(t / L), 1.2 * S(t / L + .2), 0)
        for s, x in (('r', 1), ('l', -1)):
            Q['f' + s] += st(.04 * x, .36, 0) * h
            Q['h' + s][:] = lap * [x, 1, 1] + st(0, 0, .002 * -C(2 * t / L))
            Q['h' + s + 'f'][:], Q['h' + s + 'u'][:], Q['h' + s + 'w'][:] = G(-.22 * x, .95, -.12), G(-1.0 * x, -.15, .25), 1
            Q['h' + s + 'p'] += G(.25, 0, 0)
            Q['g' + s][:] = G(14, 18, 4, .1)
        look = hold(t, L * .30, L * .38, L * .58, L * .68)
        Q['hd'] += st(2 * look, 12 * look + 2 * S(t / L), 3 * look)
        Q['eye'] += st(4 * look, 0)
        face(Q, t, (L * .12, L * .33, L * .66, L * .85), smile=.10 * look, brow_up=.15 * look)
        if hands:
            hands(t, Q, lap)
        if foot:
            foot(t, Q)
    body.clip('sit', L, True, fn=f, floor=False, info=dict(seat_height=seat, seated=True))


def olwen(M, only=None):
    """Broad and unhurried; hands that are never idle and never clean."""
    body = fit(M, dict(face=[.14 if s == 'smile' else 0 for s in FACE]), springs=[(['ladle'], 1.5, .16, 35)], only=only)
    h, hang, clip = body.h, body.hang, body.clip
    P = lambda x, y, z: G(x, y, z) * h
    wipe = P(.105, .262, .965)
    hip = P(.222, -.012, 1.018)

    # --- idle: weight from foot to foot, and every few seconds the hands are wiped on the apron
    L = 8.0

    def f(t, Q):
        settle(Q, t, L, 1.2, 2)
        w = hold(t, 2.3, 2.95, 5.0, 5.7)
        for s, k, o in (('r', 1, 0), ('l', -1, .5)):
            rub = S((t - 2.9) / .62 + o)
            goal = wipe * [k, 1, 1] + st(k * .016 * rub, .006 * np.abs(rub), .050 * rub)
            Q['h' + s] += (goal - Q['h' + s]) * w[:, None]
            Q['h' + s + 'w'][:, 0] = w
            Q['h' + s + 'f'][:] = st(-.45 * k, .45, -.55 + .25 * rub)
            Q['h' + s + 'u'][:] = st(-.60 * k, .25, .75)
            Q['h' + s + 'p'] += st(.55, .3, 0) * w[:, None]
            Q['g' + s] += st(-6, -12, 0, 0) * w[:, None]
        look = hold(t, 2.5, 2.9, 4.1, 4.5)
        Q['nk'] += st(-9 * look, 0, 0)
        Q['hd'] += st(-13 * look + 1.5 * S(t / L), 9 * hold(t, 5.4, 5.9, 7.0, 7.7) - 6 * hold(t, .3, .8, 1.6, 2.2), 2 * S(t / L + .1))
        Q['eye'] += st(5 * hold(t, 5.3, 5.45, 7.0, 7.3) - 4 * hold(t, .2, .3, 1.6, 1.8), -7 * look)
        face(Q, t, (1.1, 2.45, 4.25, 6.3, 6.62), smile=.08 * S(t / L), press=.35 * hold(t, 2.8, 3.1, 4.4, 4.9))
    clip('idle', L, True, fn=f, floor=False)

    # --- talk_a: telling you how it is; the right hand does the serving, the left stays on her hip
    def beat(t, at, w=.34):
        return sum(np.where(t < a, bump(t, a - w * .8, a + w * .8), np.exp(-((t - a) / (w * .55)) ** 2)) for a in at)
    L2 = 5.0

    def f(t, Q):
        settle(Q, t, L2, .8, 1)
        Q['hl'][:] = hip * MX
        Q['hlw'][:, 0], Q['hlf'][:], Q['hlu'][:] = 1, HIPF * MX, HIPU * MX
        Q['hlp'] += st(.8, .55, .1)
        Q['gl'][:] = G(22, 34, 4, 0)
        b = beat(t, (.55, 1.45, 2.05, 3.5))
        out = hold(t, 2.3, 2.7, 3.3, 3.9)
        Q['hr'][:] = P(.235, .285, 1.055) + st(.050 * out + .012 * S(t / L2), .045 * out + .02 * b, .010 - .050 * b + .02 * out)
        Q['hrw'][:, 0] = .92
        Q['hrf'][:] = st(.10 + .45 * out, 1, .18 - .55 * b)
        Q['hru'][:] = st(.72 + .3 * out, 0, .62 - .4 * out)
        Q['gr'][:] = st(16 - 8 * out, 20 - 8 * out, 0, .45)
        Q['pr'] += st(0, 3, -1.5)
        Q['sp'] += st(-2.5 - 2 * b, 3 * out, 0)
        Q['hd'] += st(-3 * b + 1, 5 * S(t / L2 + .1) - 7 * out, 4 * S(t / L2 * 2) + 5 * out)
        Q['nk'] += st(-1.5 * b, 0, 0)
        face(Q, t, (.9, 2.35, 4.2), brow_up=.55 * beat(t, (.5, 2.0), .5) + .3 * out, smile=.16 * hold(t, 2.4, 3.0, 4.0, 4.8))
    clip('talk_a', L2, True, fn=f, floor=False)

    # --- talk_b: orders. A finger, then both hands thrown a little wide, then done
    L3 = 5.0

    def f(t, Q):
        settle(Q, t, L3, .8, 1, .4)
        a = hold(t, .25, .65, 2.0, 2.45)
        c = hold(t, 2.35, 2.8, 3.5, 4.1)
        wag = S((t - .6) / .42) * hold(t, .55, .75, 1.75, 2.0)
        rest = P(.13, .235, .965)
        for s, k in (('r', 1), ('l', -1)):
            fold = rest * [k * (.62 if k > 0 else .5), 1, 1] + [0, .012 * k, 0]
            wide = P(.33, .255, 1.02) * [k, 1, 1]
            g = fold + (wide - fold) * c[:, None]
            if k > 0:
                g = g + (P(.165, .33, 1.165) + st(.020 * wag, .012 * wag, -.012 * np.abs(wag)) - g) * a[:, None]
            Q['h' + s][:] = g
            Q['h' + s + 'w'][:, 0] = .95
            f0, u0 = G(-.85 * k, .45, -.12), G(0, .25, 1)
            f1, u1 = G(.35 * k, 1, .10), G(.95 * k, 0, .35)
            ff, uu = f0 + (f1 - f0) * c[:, None], u0 + (u1 - u0) * c[:, None]
            if k > 0:
                ff, uu = ff + (st(-.12 + .28 * wag, .55, .85) - ff) * a[:, None], uu + (G(-.9, .1, .1) - uu) * a[:, None]
                Q['gr'][:] = st(38 + 34 * a - 26 * c, 40 + 46 * a - 28 * c, 14 + 26 * a, .9 * a + .1)
            else:
                Q['gl'][:] = st(34 - 22 * c, 36 - 24 * c, 10, .1)
            Q['h' + s + 'f'][:], Q['h' + s + 'u'][:] = ff, uu
            Q['h' + s + 'p'] += st(.35, 0, 0)
            Q['sh'][:, 0 if k > 0 else 1] += 7 * c
        Q['sp'] += st(-3 * a + 2 * c, -4 * a, 0)
        Q['nk'] += st(-3 * a, 2 * a, 0)
        Q['hd'] += st(-2 * a + 4 * c - 1.5 * np.abs(wag), 3 * a - 3 * wag, -3 * a + 7 * c)
        face(Q, t, (.3, 2.3, 3.9, 4.15), brow_down=.35 * a, brow_up=.75 * c, press=.25 * hold(t, 3.8, 4.1, 4.5, 4.9), smile=.14 * hold(t, 3.7, 4.2, 4.6, 4.95))
    clip('talk_b', L3, True, fn=f, floor=False)

    # --- listen: fists on hips, head on one side, a nod when it deserves one
    L4 = 6.0

    def f(t, Q):
        settle(Q, t, L4, .9, 2)
        for s, k in (('r', 1), ('l', -1)):
            Q['h' + s][:] = hip * [k, 1, 1] + st(0, 0, .004 * S(2 * t / L4))
            Q['h' + s + 'w'][:, 0] = 1
            Q['h' + s + 'f'][:], Q['h' + s + 'u'][:] = HIPF * [k, 1, 1], HIPU * [k, 1, 1]
            Q['h' + s + 'p'] += G(.8, .55, .1)
            Q['g' + s][:] = G(22, 34, 4, 0)
        nod = bump(t, 1.7, 2.15) + .6 * bump(t, 2.15, 2.5) + .8 * bump(t, 4.6, 5.1)
        tilt = 7 * hold(t, .2, .9, 3.2, 3.9) - 5 * hold(t, 3.6, 4.3, 5.2, 5.95)
        Q['nk'] += st(-3 * nod, 0, tilt * .4)
        Q['hd'] += st(-6 * nod - 1, -tilt * .5, tilt)
        Q['sp'] += st(-1.5, 0, 0)
        face(Q, t, (.8, 2.55, 3.55, 5.3), brow_up=.35 * hold(t, .4, .9, 1.6, 2.0), brow_down=.25 * hold(t, 3.4, 3.9, 4.6, 5.0), smile=.18 * hold(t, 4.7, 5.1, 5.6, 5.98), press=.25 * hold(t, 2.4, 2.8, 3.6, 4.2))
    clip('listen', L4, True, fn=f, floor=False)

    # --- wave: a cook's wave, big enough to be seen through steam
    L5 = 2.6

    def f(t, Q):
        settle(Q, t, L5, .5, 1)
        w = hold(t, .05, .50, 1.95, 2.5)
        g = S((t - .5) / .46) * hold(t, .42, .60, 1.85, 2.05)
        top = P(.315, .165, 1.505) + st(.045 * g, 0, -.012 * np.abs(g))
        Q['hr'] += (top - Q['hr']) * w[:, None]
        Q['hr'][:, 1] += .14 * h * bump(t, .05, .55) + .12 * h * bump(t, 1.95, 2.5)
        Q['hrw'][:, 0] = w
        Q['hrf'][:], Q['hru'][:] = st(.05 + .42 * g, .12, 1), G(-1, .1, 0)
        Q['gr'] += st(-10, -14, -6, 0) * w[:, None]
        Q['hrp'] += st(.5, .4, -.2) * w[:, None]
        Q['sp'] += st(1.5, 0, -4) * w[:, None]
        Q['pel'] += st(-.012, 0, 0) * w[:, None]
        Q['hd'] += st(3, 0, 6) * w[:, None]
        face(Q, t, (.35, 1.9), smile=.52 * hold(t, .1, .5, 2.0, 2.6), brow_up=.5 * hold(t, .1, .35, 1.0, 1.7))
    clip('wave', L5, fn=f, floor=False)

    # --- startled: hands up before she knows it, then a breath and a hand on her heart
    L6 = 2.4

    def f(t, Q):
        k = np.interp(t, [0, .10, .17, .26, .95, 1.5, L6], [0, 0, 1.12, 1, .80, .10, 0])
        heart = hold(t, .95, 1.35, 1.85, 2.38)
        sh = .012 * S(t * 11) * hold(t, .15, .2, .5, .9)
        for s, x in (('r', 1), ('l', -1)):
            up = P(.215, .300, 1.235 + .03 * x) * [x, 1, 1]
            Q['h' + s] += (up + st(sh, sh, 0) - Q['h' + s]) * np.clip(k, 0, 1.1)[:, None]
            Q['h' + s + 'w'][:, 0] = np.clip(k, 0, 1)
            Q['h' + s + 'f'][:], Q['h' + s + 'u'][:] = G(-.10 * x, .35, 1), G(-1.0 * x, .1, .1)
            Q['g' + s] += st(-14, -16, -10, 0) * np.clip(k, 0, 1)[:, None]
            Q['sh'][:, 0 if x > 0 else 1] += 13 * k
        Q['hr'] += (P(.012, .205, 1.215) - Q['hr']) * heart[:, None]
        Q['hrw'][:, 0] = np.maximum(Q['hrw'][:, 0], heart)
        Q['hrf'] += (G(-.95, .1, .28) - Q['hrf']) * heart[:, None]
        Q['hru'] += (G(.2, .1, 1) - Q['hru']) * heart[:, None]
        Q['pel'] += st(0, -.055, -.022) * h * k[:, None]
        Q['sp'] += st(8, 0, 0) * k[:, None] - st(3, 0, 0) * heart[:, None]
        Q['nk'] += st(-7, 0, 0) * k[:, None]
        Q['hd'] += st(3, 0, 0) * k[:, None] + st(-5, 0, 3) * heart[:, None]
        Q['br'][:, 0] += 2.2 * k + 1.2 * bump(t, 1.0, 1.9)
        Q['frr'][:, 0] += 6 * bump(t, .1, .6)
        face(Q, t, (.09, 1.25), eyes_wide=np.clip(k, 0, 1), brow_up=.85 * np.clip(k, 0, 1), mouth_o=.55 * hold(t, .1, .18, .7, 1.2), smile=.30 * heart - .14 * np.clip(k, 0, 1))
    clip('startled', L6, fn=f, floor=False)

    # --- work: stirring. The pot's rim is at .93 m, its middle .40 m in front of her
    L7 = 4.8
    pot = P(.055, .400, .93)

    def f(t, Q):
        settle(Q, t, L7, .5, 1)
        a = t / 1.6
        scrape = bump(t, 3.3, 4.4)
        r = .058 * h
        Q['lad'][:, 0] = 1
        Q['hr'][:] = pot + P(.045, -.115, .205) + st(r * C(a), r * .8 * S(a), .010 * S(a + .2) - .022 * h * scrape)
        Q['hrw'][:, 0] = 1
        tilt = st(.10 * C(a + .5), .14 * S(a + .5), 0)
        Q['hrf'][:] = G(-.55, .85, -.05) + tilt
        Q['hru'][:] = G(.10, -.18, 1) - tilt * 1.2
        Q['gr'][:] = G(74, 82, 42, 0)
        Q['hrp'] += G(.75, .2, .1)
        Q['hl'][:] = P(-.150, .285, 1.005)                          # the left hand steadies the handle
        Q['hlw'][:, 0], Q['hlf'][:], Q['hlu'][:] = 1, G(.35, .9, -.35), G(.8, -.1, .55)
        Q['gl'][:] = G(52, 60, 30, 0)
        Q['pel'] += st(.010 * C(a), .018 + .006 * S(a), 0) * h
        Q['pr'] += st(-3, 2 * S(a + .1), 1.0 * C(a))
        Q['sp'] += st(-9 + 1.2 * S(a) - 3 * scrape, 3.0 * S(a + .05), 1.5 * C(a))
        up = hold(t, 1.7, 2.2, 2.9, 3.4)                            # an eye on the room
        Q['nk'] += st(-8 + 9 * up, 0, 0)
        Q['hd'] += st(-14 + 17 * up, 14 * up + 2 * C(a), 3 * S(t / L7))
        Q['eye'] += st(4 * up, -8 + 8 * up)
        face(Q, t, (1.65, 3.35), press=.3 * scrape, brow_up=.25 * up, smile=.12 * up)
    clip('work', L7, True, fn=f, floor=False, springs=[], info=dict(at='stove', prop='ladle', rim_height=round(float(pot[2]), 3), pot=[round(float(pot[0]), 3), round(float(pot[1]), 3)], pot_radius=.15))

    def heavy(t, Q):
        Q['gr'] += G(10, 10, 6, 0)
        Q['gl'] += G(10, 10, 6, 0)
        face(Q, t, (.45,), smile=-.05)
    sit(body, 8.0)
    walk(body, 1.06, 1.02 * h, sway=1.5, swing=.15, lean=2.5, extra=heavy)
    faces(M, body.finish())
    return body.clips
