"""How the two divers move: heavy boots, a round head that turns before the shoulders do. Places are on a figure 1.63 m tall."""
import numpy as np
from cast_anim import BOTH, aim
from people_anim import C, G, MX, S, bump, fit, hold, ramp, settle, st, walk
from rig import frame, loco


def places(body):
    """Turns a place for the grip into the place for the wrist that holds it."""
    H = lambda b: body.rig.head[body.rig.ix[b]]

    def wrist(s, grip, f, u):
        f = f / np.linalg.norm(f)
        u = u - f * (u @ f)
        D = frame(f, u / np.linalg.norm(u)) @ body.hand[s][2].T
        return np.asarray(grip, float) - D @ (body.hand[s][0] - H('hand_' + s))
    return wrist


def kneel(body, Q, w=1.0, side='r', fwd=.06, low=0.0):
    """Down on one knee: that knee on the floor behind, the other foot flat in front. w is how far down over time."""
    h = body.h
    w = np.broadcast_to(np.asarray(w, float), len(Q['br']))[:, None]
    k = 1 if side == 'r' else -1
    o = 'l' if side == 'r' else 'r'
    hip = body.rig.head[body.rig.ix['hips']][2]
    Q['pel'] += (G(-.01 * k * h, fwd * h, .520 * h - hip - low * h) - Q['pel'] * 0) * w
    Q['f' + side] += (G(.125 * k * h, -.330 * h, .040 * h) - Q['f' + side]) * w
    Q['f' + side + 'r'] += G(-62, 0, 0) * w
    Q['f' + o] += (G(-.135 * k * h, .345 * h, 0) - Q['f' + o]) * w


def diver(M, only=None, light=False):
    """light is Moss: the same moves, a little quicker and bouncier."""
    body = fit(M, dict(gr=(20, 26, 10, .15), gl=(20, 26, 10, .15)), only=only)
    h, hang, clip = body.h, body.hang, body.clip
    P = lambda x, y, z: G(x, y, z) * h
    wrist = places(body)
    out = G(.030 * h, .010 * h, 0)                                  # arms hang clear of the suit
    k_ = 1.12 if light else 1.0
    eye = np.asarray(M.eye['r'][0], float) * [0, 1, 1]
    neck = body.rig.head[body.rig.ix['neck']]

    def loose(Q, w=1.0):
        w = np.broadcast_to(np.asarray(w, float), len(Q['br']))[:, None]
        for s, k in BOTH:
            Q['h' + s] += out * [k, 1, 1] * w

    # --- idle: the weight of the bottles, shifted; a look along the wall, a look up
    L = 8.0

    def f(t, Q):
        settle(Q, t, L, 1.1 * k_, 2)
        loose(Q)
        a, b = hold(t, 1.0, 1.7, 3.1, 3.8), hold(t, 4.6, 5.2, 6.3, 7.1)
        Q['nk'] += st(2 * b, 9 * a - 8 * b, 0)
        Q['hd'] += st(10 * b, 20 * a - 17 * b, -3 * a)
        Q['sp'] += st(-2 + 2 * b, 6 * a - 5 * b, 0)
        hitch = bump(t, 3.7, 4.5)                                   # shrugs the harness straight
        Q['sh'] += st(9 * hitch, 9 * hitch)
        Q['sp'] += st(-2 * hitch, 0, 0)
        for s, k in BOTH:
            Q['g' + s] += st(12 * hitch, 14 * hitch, 5 * hitch, 0)
    clip('idle', L, True, fn=f, floor=False)

    # --- walk and run
    walk(body, 1.0 / k_ ** .5, 1.28 * h, lift=.095, sway=1.15, swing=.19, lean=3.5, extra=lambda t, Q: loose(Q, .8))

    T = round(.66 / k_ ** .5 * 30) / 30
    speed = 4.6

    def f(t, Q):
        ph = t / T
        f.on = {}
        duty = .34
        for s, k, o in (('r', 1, 0), ('l', -1, .5)):
            x = ph - o
            y, z, _ = loco(x, duty, speed, T, .20 * h)
            c = np.mod(x, 1)
            pitch = np.interp(c, [0, .06, .18, duty, duty + .10, .62, .86, 1.0], [8, 0, -8, -42, -70, -62, 0, 8])
            for _ in range(2):
                pitch = np.convolve(np.pad(pitch[:-1], 2, 'wrap'), [.25, .5, .25], 'same')[2:-2]
                pitch = np.append(pitch, pitch[0])
            Q['f' + s][:] = st(body.foot[0] * k * .62, body.foot[1] - .10 * h + y, z)
            Q['f' + s + 'r'][:, 0] = pitch
            f.on['f' + s] = (c < duty) & (c > .06)
            a = C(x + .03)                                          # elbows bent, fists low, against the leg
            goal = st((.250 - .035 * np.maximum(-a, 0)) * k * h, (.115 - .215 * a) * h, (1.035 + .075 * np.maximum(-a, 0) - .02 * np.maximum(a, 0)) * h)
            Q['h' + s][:] = goal
            Q['h' + s + 'w'][:] = .9
            Q['h' + s + 'f'][:] = st(-.10 * k - .18 * k * np.maximum(-a, 0), .9, -.10 - .45 * a)
            Q['h' + s + 'u'][:] = st(-.12 * k, .3, 1)
            Q['h' + s + 'p'] += G(.25, -.2, .1)
            Q['g' + s][:] = G(58, 66, 34, 0)
        Q['pel'] += st(-.010 * S(ph + .02) * h * -1, 0, (-.045 + .030 * C(2 * ph - .62)) * h)
        Q['pr'] += st(-7, 7.5 * C(ph), 3 * S(ph + .02))
        Q['sp'] += st(-9 + 1.5 * C(2 * ph), -13 * C(ph - .02), -3 * S(ph))
        Q['nk'] += st(9, 4 * C(ph - .03), 0)
        Q['hd'] += st(9 - 1.5 * C(2 * ph - .1), 4 * C(ph - .06), 0)
        Q['br'][:, 0] += -C(ph)
    toe = {k: ('foot_' + k[1], body.ball[k[1]]) for k in ('fr', 'fl')}
    clip('run', T, True, fn=f, floor=False, check=(toe, speed, f), info=dict(speed=speed))

    # --- crouch: one knee down, a hand on the raised one, the lamp going round
    L2 = 6.0

    def f(t, Q):
        kneel(body, Q)
        Q['br'][:, 0] += -C(2 * t / L2)
        Q['pel'] += st(.006 * S(t / L2), 0, -.002 * C(2 * t / L2)) * h
        Q['sp'] += st(-11, 5 * S(t / L2), 0)
        look = S(t / L2)
        Q['nk'] += st(6, 7 * look, 0)
        Q['hd'] += st(5 + 4 * C(2 * t / L2), 19 * look, -2 * look)
        aim(Q, 'l', 1, P(-.140, .325, .640), G(.18, .92, -.40), G(.9, .0, .3), (.45, 0, 0), G(26, 34, 10, 0))
        aim(Q, 'r', 1, P(.225, .165, .600), G(-.08, .70, -.70), G(-.6, .55, .5), (.3, 0, 0), G(34, 40, 18, .1))
    clip('crouch', L2, True, fn=f, floor=False)

    # --- sit: forward on the edge of the seat, because of the bottles; elbows on the knees
    L3, seat = 8.0, .46

    def f(t, Q):
        Q['br'][:, 0] += -C(2 * t / L3)
        Q['pel'] += st(.004 * S(t / L3), -.10, seat + .135 * h - body.rig.head[body.rig.ix['hips']][2])
        Q['pr'] += st(-4, 0, 0)
        Q['sp'] += st(-17 + S(t / L3), 2 * S(t / L3 + .2), 0)
        rub = hold(t, 4.3, 4.8, 6.4, 7.0) * S((t - 4.4) / .55)
        for s, x in BOTH:
            Q['f' + s] += st(.05 * x, .34 + .03 * x, 0) * h
            Q['h' + s + 'p'] += G(.55, .1, 0)
        aim(Q, 'r', 1, P(.030, .400, 0) + G(0, 0, seat + .215 * h) + st(0, .012 * rub, 0), G(-.75, .62, -.28), G(.15, .45, .85), None, G(34, 40, 14, 0))
        aim(Q, 'l', 1, P(-.040, .385, 0) + G(0, 0, seat + .200 * h) + st(0, -.012 * rub, 0), G(.70, .66, -.30), G(-.15, .40, .90), None, G(26, 34, 8, 0))
        up = hold(t, 1.4, 2.0, 3.3, 4.0)
        Q['nk'] += st(6 + 4 * up, 5 * up, 0)
        Q['hd'] += st(4 + 12 * up, 15 * up + 2 * S(t / L3), 2 * up)
    clip('sit', L3, True, fn=f, floor=False, info=dict(seat_height=seat, seated=True))

    # --- lookout: at the rail, one hand on it, a boot forward, the whole sea to look at
    L4, rail = 10.0, 1.02

    def f(t, Q):
        settle(Q, t, L4, .6, 2)
        loose(Q)
        Q['fl'] += P(-.01, .13, 0)
        Q['frr'][:] = G(0, -14, 0)
        Q['pel'] += st(0, .035, -.012) * h
        Q['pr'] += st(-2, 0, 0)
        Q['sp'] += st(-6, -4, 0)
        aim(Q, 'l', 1, G(-.27 * h, .345 * h, rail + .035), G(.30, .92, -.18), G(.92, -.30, .10), (.35, 0, 0), G(38, 58, 34, 0))
        shade = hold(t, 5.0, 5.9, 7.7, 8.7)                         # the other goes up to the edge of the window, against the light
        aim(Q, 'r', shade, P(.215, .200, 1.530), G(-.86, .36, .16), G(-.30, .80, -.50), (.55, 0, .1), G(8, 12, 4, 0))
        a = S(t / L4)
        Q['nk'] += st(1, 6 * a, 0)
        Q['hd'] += st(2 + 5 * shade, 16 * a, -2 * a)
    clip('lookout', L4, True, fn=f, floor=False, info=dict(rail_height=rail, rail_forward=round(.345 * h + .07, 2)))

    # --- wave: overhead and slow, the way one signals between boats
    L5 = 3.0

    def f(t, Q):
        settle(Q, t, L5, .5, 1)
        loose(Q)
        w = hold(t, .05, .62, 2.25, 2.95)
        g = S((t - .6) / .62) * hold(t, .5, .75, 2.1, 2.4)
        aim(Q, 'r', w, P(.300, .090, 1.640) + st(.095 * g, 0, -.030 * np.abs(g)) * h, st(.12 + .45 * g, .10, 1), G(-1, .15, 0), (.6, .3, 0), G(6, 8, 2, 0))
        Q['hr'][:, 1] += .12 * h * (bump(t, .05, .62) + bump(t, 2.25, 2.95))
        Q['sp'] += st(2, 0, -5 - 2 * g) * w[:, None]
        Q['pel'] += st(-.014, 0, 0) * h * w[:, None]
        Q['hd'] += st(4, 0, 4) * w[:, None]
    clip('wave', L5, fn=f, floor=False)

    # --- point: there. No, there
    L6 = 2.6

    def f(t, Q):
        settle(Q, t, L6, .4, 1)
        loose(Q)
        w = hold(t, .05, .42, 1.95, 2.5)
        jab = bump(t, .95, 1.35)
        aim(Q, 'r', w, P(.190, .475, 1.300) + st(0, .040 * jab, .006 * jab) * h, G(-.06, 1, .06), G(-.55, 0, .85), (.2, 0, 0), G(74, 88, 40, .92))
        Q['sp'] += st(-3 - 2 * jab, -9, 0) * w[:, None]
        Q['pel'] += st(0, .018, 0) * h * w[:, None]
        Q['nk'] += st(0, 4, 0) * w[:, None]
        Q['hd'] += st(0, 7 - 20 * hold(t, 1.35, 1.55, 1.95, 2.2), 0) * w[:, None]      # and a look back to see that you saw
    clip('point', L6, fn=f, floor=False)

    # --- use: a hand put out, a grip, a quarter turn
    L7 = 1.6

    def f(t, Q):
        settle(Q, t, L7, .3, 1)
        loose(Q)
        w, turn = hold(t, .0, .42, 1.12, 1.58), hold(t, .50, .85, 1.12, 1.4)
        grip = hold(t, .34, .50, 1.05, 1.22)
        aim(Q, 'r', w, P(.115, .375, 1.110), st(-.10, 1, .02), st(-.25 - .85 * turn, 0, 1 - .75 * turn), (.3, 0, 0), st(20 + 46 * grip, 24 + 54 * grip, 10 + 30 * grip, 0))
        Q['sp'] += st(-7, 7, 0) * w[:, None]
        Q['pel'] += st(0, .022, -.008) * h * w[:, None]
        Q['nk'] += st(-4, 0, 0) * w[:, None]
        Q['hd'] += st(-7, 2, 0) * w[:, None]
    clip('use', L7, fn=f, floor=False, info=dict(reach=[round(.115 * h, 2), round(1.11 * h, 2), round(-.375 * h - .09, 2)], touch=.5))

    # --- aim: both hands on a weapon held as in first person, seen from the eye: right hand on the grip, left under the barrel
    L8 = 4.0
    for name, pitch in (('aim', 0.0), ('aim_up', 45.0), ('aim_down', -45.0)):
        def f(t, Q, pitch=pitch):
            Q['br'][:, 0] += -.8 * C(t / L8)
            a = np.radians(pitch)
            D = np.array([[1, 0, 0], [0, np.cos(a), -np.sin(a)], [0, np.sin(a), np.cos(a)]])
            back = pitch * .40                                      # the back takes its share of the angle
            Q['fl'] += P(-.02, .13, 0)
            Q['fr'] += P(.03, -.09, 0)
            Q['frr'][:] = G(0, -24, 0)
            Q['pel'] += st(0, .0 - .03 * np.sin(a), -.035 + .002 * C(t / L8)) * h
            Q['pr'] += st(0, -10, 0)
            Q['sp'] += st(-5 + back, -6, 0)
            Q['nk'] += st(3 + pitch * .28, 8, 0)
            Q['hd'] += st(2 + pitch * .34, 8, 0)
            Q['sh'] += st(4, 4)
            b = np.radians(back)
            hip = body.rig.head[body.rig.ix['spine']]
            r = eye - hip                                           # where the eye goes when the back bends
            e = hip + G(0, r[1] * np.cos(b) - r[2] * np.sin(b) + .07 * h * np.cos(a), r[1] * np.sin(b) + r[2] * np.cos(b) - .035 * h)
            sway = st(.003 * S(t / L8), 0, .004 * C(t / L8))
            for s, at, fd, up, g in (('r', G(.13, .30, -.30), G(-.10, 1, -.12), G(-.20, .10, 1), G(62, 70, 40, .55)), ('l', G(-.02, .47, -.29), G(.72, .70, .18), G(-.62, .45, .60), G(50, 58, 24, 0))):
                fd, up = D @ fd, D @ up
                aim(Q, s, 1, wrist(s, e + D @ at, fd, up) + sway, fd, up, G(.55, .1, -.3) if s == 'r' else G(.35, 0, -.5), g)
        clip(name, L8, True, fn=f, floor=False, info=dict(pitch=pitch))

    # --- revive: kneeling over somebody, both hands at the valve on the chest, and one last hard turn
    L9 = 3.2

    def f(t, Q):
        kneel(body, Q, fwd=.10, low=.015)
        Q['br'][:, 0] += -C(3 * t / L9)
        w = S(t / .8)
        push = np.maximum(w, 0)
        Q['pr'] += st(-8, 0, 0)
        Q['sp'] += st(-27 - 4 * push, 3 * w, 0)
        Q['nk'] += st(-3, 0, 0)
        Q['hd'] += st(-9, 3 * S(t / L9), 0)
        Q['pel'] += st(0, .006 * push, -.004 * push) * h
        aim(Q, 'r', 1, P(.080, .500, .430) + st(.022 * w, 0, -.012 * push) * h, st(-.45, .55, -.70), st(-.55 - .30 * w, .35, .60), (.45, 0, 0), G(50, 60, 34, 0))
        aim(Q, 'l', 1, P(-.095, .480, .420) + st(0, 0, -.010 * push) * h, G(.45, .60, -.66), G(.55, -.10, .80), (.45, 0, 0), G(22, 26, 8, 0))
    clip('revive', L9, True, fn=f, floor=False, info=dict(over=[0.0, round(.36 * h, 2), round(-.56 * h, 2)]))

    # --- downed: on the knees, sunk back on the heels, one hand on a knee, one pressed to the ribs; not much air
    L10 = 4.0
    hip = body.rig.head[body.rig.ix['hips']][2]

    def f(t, Q):
        gasp = -C(2 * t / L10)
        Q['br'][:, 0] += 2.4 * gasp
        Q['pel'] += st(.02 + .004 * S(t / L10), -.030, .372 - hip / h + .004 * gasp) * h
        Q['pr'] += st(-4, 0, -4)
        for s, x in BOTH:
            Q['f' + s][:] = P(.115 * x, -.185 - .02 * x, .045)
            Q['f' + s + 'r'][:] = G(-74, -6 * x, 0)
        Q['sp'] += st(-44 + 2.5 * gasp, 4, -6)
        Q['nk'] += st(-9 + 1.5 * gasp, 0, -3)
        Q['hd'] += st(-17 + 3 * gasp, 3 * S(t / L10), -5)
        aim(Q, 'l', 1, P(-.185, .365, .245), G(-.05, .78, -.62), G(.95, .10, .1), (.5, 0, 0), G(4, 6, 0, 0))
        aim(Q, 'r', 1, P(.120, .400, .470) + st(0, .004 * gasp, .004 * gasp) * h, G(-.90, .20, -.10), G(.05, .35, .9), (.5, .1, 0), G(30, 36, 14, 0))
        Q['sh'] += st(5 + 3 * gasp, 8 + 3 * gasp)
    clip('downed', L10, True, fn=f, floor=False)
    body.finish()
    return body.clips


def marlow(M, only=None):
    return diver(M, only)


def moss(M, only=None):
    return diver(M, only, True)
