"""How Kit, Lamb, Dobbs and Anselm move. The words are those of people_anim.py: places on a figure 1.63 m tall, scaled to each."""
import numpy as np
from people_anim import C, FACE, G, MX, S, bump, face, faces, fit, hold, ramp, settle, sit, st, walk

BOTH = (('r', 1), ('l', -1))


def aim(Q, s, w, goal=None, f=None, u=None, pole=None, grip=None):
    """Bring hand s to a wrist goal with fingers along f and thumb side along u, by the weight w over time."""
    w = np.broadcast_to(np.asarray(w, float), len(Q['br']))[:, None]
    for key, val in (('h' + s, goal), ('h' + s + 'f', f), ('h' + s + 'u', u), ('g' + s, grip)):
        if val is not None:
            Q[key] += (val - Q[key]) * w
    if f is not None:
        Q['h' + s + 'w'][:] = np.maximum(Q['h' + s + 'w'], w)
    if pole is not None:
        Q['h' + s + 'p'] += np.asarray(pole, float) * w


def startle(clip, P, h, back=.055, after=None, high=1.235, L=2.4):
    """Everybody jumps; `after` is what each does with the relief."""
    def f(t, Q):
        k = np.interp(t, [0, .10, .17, .26, .95, 1.5, L], [0, 0, 1.12, 1, .80, .10, 0])
        w = np.clip(k, 0, 1)
        sh = .012 * S(t * 11) * hold(t, .15, .2, .5, .9)
        for s, x in BOTH:
            aim(Q, s, np.clip(k, 0, 1.1), P(.215, .300, high + .03 * x) * [x, 1, 1] + st(sh, sh, 0), G(-.10 * x, .35, 1), G(-1.0 * x, .1, .1))
            Q['h' + s + 'w'][:, 0] = w
            Q['sh'][:, 0 if x > 0 else 1] += 13 * k
        Q['pel'] += st(0, -back, -.022) * h * k[:, None]
        Q['sp'] += st(8, 0, 0) * k[:, None]
        Q['nk'] += st(-7, 0, 0) * k[:, None]
        Q['hd'] += st(3, 0, 0) * k[:, None]
        Q['br'][:, 0] += 2.2 * k + 1.2 * bump(t, 1.0, 1.9)
        Q['frr'][:, 0] += 6 * bump(t, .1, .6)
        face(Q, t, (.09, 1.25), eyes_wide=w, brow_up=.85 * w, mouth_o=.55 * hold(t, .1, .18, .7, 1.2))
        if after:
            after(t, Q)
    clip('startled', L, fn=f, floor=False)


def kit(M, only=None):
    """All elbows and ideas: weight never in one place, a pencil always in the hand, glasses always sliding down."""
    body = fit(M, dict(face=[.10 if s in ('smile', 'brow_up') else 0 for s in FACE], gr=(48, 54, 30, .35), gl=(12, 18, 4, .1)), only=only)
    h, clip = body.h, body.clip
    P = lambda x, y, z: G(x, y, z) * h
    nose = P(.066, .243, 1.384)                                     # the wrist, when a knuckle is at the bridge of the glasses

    def push(Q, t, a, long=.55):
        """Glasses up, with the knuckle of the pencil hand."""
        w = hold(t, a, a + .42, a + long, a + long + .42)
        up = hold(t, a + .40, a + long, a + long + .1, a + long + .4)
        aim(Q, 'r', w, nose + st(0, 0, .012 * up) + st(.05 * bump(t, a, a + .5), .08 * bump(t, a, a + .5), 0), G(-.38, -.47, .80), G(-.80, .35, -.20), (.5, .2, 0), G(30, 70, 30, .9))
        Q['hd'] += st(-5 * w + 5 * up, 0, 0)
        face(Q, t, (a + .42,), brow_up=.25 * up)
        return w

    # --- idle: rocks on the balls of the feet, reads the ceiling, pushes the glasses up
    L = 8.0

    def f(t, Q):
        settle(Q, t, L, 1.4, 2)
        rock = S(t / 1.6) * hold(t, .2, .8, 2.6, 3.2)
        for s, _ in BOTH:
            Q['f' + s + 'r'][:, 0] -= 7 * np.maximum(rock, 0)
        Q['pel'] += st(0, .012 * rock, .012 * np.maximum(rock, 0)) * h
        look = hold(t, .5, 1.0, 2.4, 2.9)
        away = hold(t, 5.6, 6.0, 7.2, 7.8)
        push(Q, t, 3.2)
        tap = np.maximum(S(t / .27), 0) * hold(t, 5.2, 5.4, 7.0, 7.3)   # the pencil taps his other palm, unlistened to
        g = hold(t, 4.75, 5.25, 7.1, 7.7)
        aim(Q, 'l', g, P(-.045, .235, 1.035), G(.80, .55, -.05), G(-.1, .35, -1), (.35, 0, 0))
        aim(Q, 'r', g, P(.150, .225, 1.115) + st(0, 0, .012 * tap), st(-.45, .75, -.05 + .3 * tap), G(-.8, -.35, -.15), (.35, 0, 0))
        Q['nk'] += st(5 * look, 0, 0)
        Q['hd'] += st(12 * look + 2 * S(t / L), 8 * S(t / 1.6 * .5) * look - 13 * away, 5 * look - 4 * away)
        Q['eye'] += st(-5 * away, 9 * look + 4 * away)
        face(Q, t, (.45, 2.5, 4.9, 6.9), brow_up=.35 * look, press=.25 * away, brow_down=.2 * away)
    clip('idle', L, True, fn=f, floor=False)

    # --- talk_a: a new theory, drawn in the air
    L2 = 5.0

    def f(t, Q):
        settle(Q, t, L2, 1.0, 1)
        big = hold(t, .2, .6, 1.9, 2.4)
        ring = np.clip((t - .6) / 1.2, 0, 1)
        put = hold(t, 2.3, 2.7, 4.2, 4.85)
        hit = sum(bump(t, a, a + .34) for a in (2.75, 3.3, 3.8))
        air = P(.17, .37, 1.24) + st(.10 * C(ring + .25) * 1.0, .02 * S(ring), .10 * S(ring + .25) - .10)
        aim(Q, 'r', big, air, G(-.25, .9, .35), G(-.7, -.2, .6), (.5, .1, 0))
        aim(Q, 'r', put, P(.165, .315, 1.10) + st(0, .02 * hit, -.035 * hit), st(-.25, .9, .2 - .4 * hit), G(-.7, -.1, .7), (.4, 0, 0))
        aim(Q, 'l', np.maximum(big * .75, put), P(-.165, .275, 1.035) + st(-.03 * big, 0, .04 * big + .015 * hit), G(.35, .9, .10), G(-.75, .2, .62), (.4, 0, 0), G(4, 8, 0, 0))
        Q['pel'] += st(0, .015 * big, 0) * h
        Q['sp'] += st(-4 * big - 5 * put - 2 * hit, 5 * S(ring) * big, 0)
        Q['hd'] += st(3 * big - 3 * hit, 4 * S(t / L2 * 2) * (1 - put), 6 * big - 4 * put)
        Q['sh'] += st(4 * big, 6 * big)
        face(Q, t, (.55, 2.35, 4.4), brow_up=.6 * big + .3 * hit, smile=.35 * hold(t, 1.2, 1.8, 2.4, 3.0) + .15 * put, eyes_wide=.35 * big)
    clip('talk_a', L2, True, fn=f, floor=False)

    # --- talk_b: counts the evidence on the fingers, then a shrug that proves it
    L3 = 5.4

    def f(t, Q):
        settle(Q, t, L3, 1.0, 1, .3)
        n = hold(t, .2, .65, 3.0, 3.5)
        k = sum(bump(t, a, a + .42) for a in (.75, 1.45, 2.15))
        sh = hold(t, 3.2, 3.65, 4.2, 4.95)
        aim(Q, 'l', n, P(-.075, .30, 1.135) + st(.012 * k, 0, 0), G(.35, .45, .80), G(-.75, .55, .1), (.35, 0, 0), st(26 - 5 * t, 30 - 6 * t, 4, .5))
        aim(Q, 'r', n, P(.125, .345, 1.150) + st(-.030 * k, 0, .02 * k), G(-.85, .20, .35), G(-.25, .1, .95), (.45, 0, 0), G(52, 60, 20, .75))
        for s, x in BOTH:
            aim(Q, s, sh, P(.31, .23, 1.10) * [x, 1, 1], G(.55 * x, .8, .15), G(.65 * x, -.35, .6), (.2, 0, 0))
            Q['sh'][:, 0 if x > 0 else 1] += 15 * sh
        Q['nk'] += st(-5 * n, 0, 0)
        Q['hd'] += st(-7 * n - 3 * k + 7 * sh, 3 * n, 5 * n - 11 * sh)
        Q['sp'] += st(-3 * n + 3 * sh, -3 * n, 0)
        Q['eye'] += st(0, -9 * n * (1 - hold(t, 2.5, 2.6, 3.4, 3.5)))
        face(Q, t, (.4, 2.55, 4.6), brow_up=.8 * sh + .15 * n, smile=.4 * sh, press=.2 * sh)
    clip('talk_b', L3, True, fn=f, floor=False)

    # --- listen: leaning in, already disagreeing, then the glasses
    L4 = 6.0

    def f(t, Q):
        settle(Q, t, L4, 1.1, 2)
        for s, x in BOTH:                                           # one hand round the strap, the other with the pencil at the chin
            pass
        aim(Q, 'l', 1.0, P(-.085, .185, 1.215) + st(0, 0, .004 * S(2 * t / L4)), G(.55, -.15, .75), G(.55, .3, -.35), (.45, .2, -.2), G(62, 74, 24, 0))
        chin = 1 - hold(t, 2.6, 3.0, 4.3, 4.9)
        aim(Q, 'r', chin, P(.105, .225, 1.215), G(-.50, .05, .86), G(-.80, .30, -.45), (.3, 0, -.4), G(46, 56, 22, .8))
        nod = bump(t, .8, 1.15) + bump(t, 1.15, 1.5) + bump(t, 1.5, 1.85)
        lean = hold(t, .1, .8, 2.4, 3.0)
        Q['sp'] += st(-5 * lean - 2, 0, 0)
        Q['nk'] += st(2 * lean, 0, 2)
        Q['hd'] += st(-4 * nod + 2 * lean, 5 * S(t / L4), 8 * lean - 5 * hold(t, 3.3, 3.9, 5.0, 5.8))
        face(Q, t, (.5, 2.4, 3.7, 5.2), brow_up=.35 * lean, brow_down=.35 * hold(t, 3.2, 3.6, 4.8, 5.4), press=.35 * hold(t, 3.3, 3.8, 4.8, 5.4), eyes_wide=.2 * lean)
    clip('listen', L4, True, fn=f, floor=False)

    # --- wave: the whole arm, up on the toes
    L5 = 2.6

    def f(t, Q):
        settle(Q, t, L5, .5, 1)
        w = hold(t, .05, .45, 1.95, 2.5)
        g = S((t - .45) / .38) * hold(t, .38, .52, 1.85, 2.05)
        aim(Q, 'l', w, P(-.315, .12, 1.70) + st(-.085 * g, 0, -.03 * np.abs(g)), st(-.05 - .45 * g, .10, 1), G(1, .1, 0), (.6, .3, 0), G(2, 4, -4, 0))
        Q['hl'][:, 1] += .14 * h * bump(t, .05, .50) + .12 * h * bump(t, 1.95, 2.5)
        for s, _ in BOTH:
            Q['f' + s + 'r'][:, 0] -= 14 * w
        Q['pel'] += st(.012, 0, .022 * h) * w[:, None]
        Q['sp'] += st(2, 0, 5) * w[:, None]
        Q['hd'] += st(4, 0, -6) * w[:, None]
        face(Q, t, (.35, 1.9), smile=.75 * hold(t, .1, .45, 2.0, 2.6), brow_up=.6 * hold(t, .1, .35, 1.2, 1.8))
    clip('wave', L5, fn=f, floor=False)

    startle(clip, P, h, .075, lambda t, Q: push(Q, t, 1.15, .5), L=2.6)

    # --- work: drawing a chart on a table .92 m high, its near edge .28 m in front
    L7 = 6.0
    table = .92

    def f(t, Q):
        settle(Q, t, L7, .5, 2)
        d = 1 - hold(t, 3.9, 4.25, 5.35, 5.8)                        # drawing, or looking at what he has done
        a = t / 2.0
        line = st(.07 * S(a) + .015 * S(3 * a), .045 * C(a) + .02 * S(2 * a), 0) * h
        at = G(.075 * h, .435 * h, table + .118) + line
        up = np.array([0, 0, .05 * h]) * (1 - d)[:, None]
        aim(Q, 'r', 1.0, at + up + st(.05 * (1 - d), -.06 * (1 - d), .06 * (1 - d)), G(-.52, .72, -.32), G(-.42, .10, -.90), (.7, .2, .2), G(56, 66, 34, .3))
        aim(Q, 'l', 1.0, G(-.165 * h, .400 * h, table + .040), G(.30, .92, -.20), G(.92, -.30, .12), (.6, .3, 0), G(-6, -4, -8, 0))
        Q['pel'] += st(.006 * S(a), .030, -.006) * h
        Q['pr'] += st(-9, 0, 0)
        Q['sp'] += st(-26 + 8 * (1 - d), 3 * S(a), 2 * S(a))
        Q['nk'] += st(-10 + 6 * (1 - d), 0, 0)
        Q['hd'] += st(-8 - 3 * (1 - d), 3 * S(a), 5 * S(t / L7) + 9 * (1 - d))
        Q['eye'] += st(4 * S(a), -12)
        face(Q, t, (.9, 2.9, 4.2, 5.5), press=.4 * d, brow_down=.25 * d, smile=.35 * (1 - d))
    clip('work', L7, True, fn=f, floor=False, info=dict(at='chart table', table_height=table, table_edge=.28))

    # --- habit: the glasses have slid down again
    def f(t, Q):
        settle(Q, t, 2.4, .5, 1)
        push(Q, t, .25, .7)
    clip('habit', 2.4, fn=f, floor=False)

    def jiggle(t, Q):
        Q['frr'][:, 0] -= 7 * np.maximum(S(t / .5), 0) * hold(t, 1.0, 1.3, 6.6, 7.0)
    sit(body, 8.0, foot=jiggle, lean=-4)

    def bounce(t, Q):
        face(Q, t, (.4,), smile=.08)
    walk(body, 1.0, 1.16 * h, lift=.095, sway=.8, swing=.24, lean=3.0, extra=bounce)
    faces(M, body.finish())
    return body.clips


def lamb(M, only=None):
    """Upright and buttoned, elbows in, a clipboard between himself and the world; every movement has been approved."""
    body = fit(M, dict(face=[.12 if s == 'press' else 0 for s in FACE]), only=only)
    h, clip = body.h, body.clip
    P = lambda x, y, z: G(x, y, z) * h
    hug = dict(goal=P(-.075, .235, 1.075), f=G(.86, .22, .42), u=G(-.40, .10, .92), pole=(.15, .15, 0), grip=G(30, 26, 10, 0))       # the board flat to his chest
    read = dict(goal=P(-.120, .285, 1.040), f=G(.80, .50, .10), u=G(-.35, .65, .67), pole=(.25, .1, 0), grip=G(34, 30, 12, 0))
    pen = G(46, 52, 28, .35)

    def write(t, on, rows=(0, .5)):
        """Pen on the board."""
        x = np.mod(t / 1.0, 1)
        return P(.085, .325, 1.155) + st(.022 * S(t / .5) - .03 * x + .015, .006 * S(t / .25), .006 * S(t / .25 + .3) - .010 * np.floor(np.mod(t, 2))) * on[:, None]

    # --- idle: squares the papers, straightens the tie, regards the wellington
    L = 8.0

    def f(t, Q):
        settle(Q, t, L, .55, 2)
        sq = hold(t, .3, .8, 2.2, 2.8)
        k = sum(bump(t, a, a + .30) for a in (.95, 1.35, 1.75))
        for key in ('goal',):
            aim(Q, 'l', 1.0, hug['goal'] + (read['goal'] - hug['goal']) * sq[:, None] + st(0, 0, .010 * k), hug['f'] + (read['f'] - hug['f']) * sq[:, None], hug['u'] + (read['u'] - hug['u']) * sq[:, None], hug['pole'], hug['grip'])
        aim(Q, 'r', sq, P(.115, .335, 1.085) + st(-.018 * k, 0, 0), G(-.45, .75, .45), G(-.5, -.35, .8), (.3, 0, 0), G(8, 12, 4, 0))
        tie = hold(t, 3.3, 3.8, 4.7, 5.2)
        aim(Q, 'r', tie, P(.045, .225, 1.255) + st(.006 * S(t / .4), 0, .008 * S(t / .4 + .2)), G(-.55, -.05, .82), G(-.65, .45, -.35), (.5, 0, 0), G(44, 52, 30, .2))
        foot = hold(t, 5.6, 6.0, 7.0, 7.5)
        Q['fl' + 'r'][:, 0] += 13 * hold(t, 5.8, 6.1, 6.5, 6.9)
        Q['nk'] += st(-7 * sq - 10 * foot + 5 * tie, 0, 0)
        Q['hd'] += st(-9 * sq - 14 * foot + 7 * tie, 5 * foot + 4 * S(t / L), -4 * foot)
        Q['eye'] += st(0, -7 * sq - 8 * foot)
        face(Q, t, (.4, 2.3, 3.4, 5.5, 7.1), press=.35 * foot + .15 * sq, brow_down=.25 * foot, brow_up=.3 * tie)
    clip('idle', L, True, fn=f, floor=False)

    # --- talk_a: item one, item two; the pen marks each
    L2 = 5.0

    def f(t, Q):
        settle(Q, t, L2, .5, 1)
        aim(Q, 'l', 1.0, read['goal'], read['f'], read['u'], read['pole'], read['grip'])
        k = sum(bump(t, a, a + .40) for a in (.7, 1.7, 2.6))
        out = hold(t, 3.2, 3.55, 4.1, 4.7)
        aim(Q, 'r', 1.0, P(.115, .325, 1.175) + st(.01, .02 * k, -.030 * k) + (P(.215, .33, 1.10) - P(.115, .325, 1.175)) * out[:, None], st(-.40 + .5 * out, .85, .10 - .35 * k), G(-.6, -.2, .75), (.3, 0, 0), pen)
        up = np.maximum(hold(t, 1.05, 1.3, 1.5, 1.75), out)
        Q['nk'] += st(-6 + 6 * up, 0, 0)
        Q['hd'] += st(-9 + 10 * up - 2 * k, 3 * S(t / L2), 2 * S(t / L2 * 2))
        Q['eye'] += st(0, -8 + 8 * up)
        face(Q, t, (1.0, 1.8, 3.15, 4.6), brow_up=.45 * up, press=.15 * k)
    clip('talk_a', L2, True, fn=f, floor=False)

    # --- talk_b: there is really no cause for alarm
    L3 = 5.0

    def f(t, Q):
        settle(Q, t, L3, .5, 1, .4)
        aim(Q, 'l', 1.0, **hug)
        calm = hold(t, .25, .7, 2.6, 3.1)
        pat = bump(t, .8, 1.3) + bump(t, 1.35, 1.85) + bump(t, 1.9, 2.4)
        fin = hold(t, 3.0, 3.4, 4.1, 4.6)
        aim(Q, 'r', calm, P(.185, .31, 1.12) + st(0, .01, -.035) * pat[:, None], st(-.05, .75, .55 - .45 * pat), G(-1, 0, .1), (.2, 0, 0), G(2, 4, 0, 0))
        aim(Q, 'r', fin, P(.135, .255, 1.235), G(-.15, .10, 1), G(-.85, .5, 0), (.2, 0, -.2), G(66, 78, 34, .95))
        Q['sp'] += st(2 * calm, 0, 0)
        Q['hd'] += st(1.5 * calm - 2 * pat - 3 * fin, 5 * S(t / L3 * 2) * calm, 5 * calm - 3 * fin)
        face(Q, t, (.6, 2.9, 4.4), brow_up=.5 * calm, smile=.30 * calm, press=.25 * fin, brow_down=.25 * fin)
    clip('talk_b', L3, True, fn=f, floor=False)

    # --- listen: takes it down in writing
    L4 = 6.0

    def f(t, Q):
        settle(Q, t, L4, .5, 2)
        aim(Q, 'l', 1.0, read['goal'], read['f'], read['u'], read['pole'], read['grip'])
        on = 1 - hold(t, 3.4, 3.7, 4.9, 5.5)
        aim(Q, 'r', 1.0, write(t, on) + st(.02, 0, .05) * (1 - on)[:, None], G(-.48, .70, -.40), G(-.55, -.05, .85), (.35, 0, 0), pen)
        nod = bump(t, 3.9, 4.3) + .7 * bump(t, 4.3, 4.65)
        Q['nk'] += st(-8 * on, 0, 0)
        Q['hd'] += st(-10 * on - 5 * nod, 3 * S(t / L4), 3 * (1 - on))
        Q['eye'] += st(2 * S(t), -8 * on)
        face(Q, t, (1.2, 3.45, 5.3), press=.3 * nod, brow_up=.35 * (1 - on), brow_down=.15 * on)
    clip('listen', L4, True, fn=f, floor=False)

    # --- wave: correct, at shoulder height, twice
    L5 = 2.4

    def f(t, Q):
        settle(Q, t, L5, .3, 1)
        aim(Q, 'l', 1.0, **hug)
        w = hold(t, .1, .5, 1.7, 2.3)
        g = S((t - .5) / .55) * hold(t, .45, .6, 1.55, 1.75)
        aim(Q, 'r', w, P(.215, .215, 1.265) + st(.010 * g, 0, 0), st(.03 + .30 * g, .08, 1), G(-1, .1, 0), (.2, 0, -.3), G(2, 4, -2, 0))
        Q['hd'] += st(-3 * bump(t, .5, 1.1), 0, 4) * w[:, None]
        face(Q, t, (.4, 1.8), smile=.35 * w, brow_up=.4 * w)
    clip('wave', L5, fn=f, floor=False)

    def after(t, Q):
        k = hold(t, .10, .22, .95, 1.5)
        aim(Q, 'l', 1 - k, **hug)
        aim(Q, 'l', k, P(-.09, .29, 1.30), G(.75, .25, .60), G(-.55, .2, .8), (.4, 0, 0), hug['grip'])      # the clipboard is a shield
        s = hold(t, 1.35, 1.6, 2.1, 2.55)
        aim(Q, 'r', s, P(.075, .235, 1.10) + st(0, 0, -.05 * S((t - 1.6) / 1.0) * s), G(-.80, .30, -.35), G(-.2, .3, .9), (.45, 0, 0), G(4, 6, 0, 0))
        Q['hd'] += st(6, 0, 0) * s[:, None]
        face(Q, t, (), press=.4 * s)
    startle(clip, P, h, .05, after, L=2.7)

    # --- work: stamping forms at a counter .92 m high: ink, stamp, turn the page
    L7 = 4.8
    table = .92

    def f(t, Q):
        settle(Q, t, L7, .3, 2)
        c = np.mod(t, 2.4)
        z = np.interp(c, [0, .30, .42, .55, .95, 1.10, 1.22, 1.45, 2.0, 2.4], [.09, .05, .0, .05, .13, .13, .0, .02, .09, .09])
        x = np.interp(c, [0, .30, .55, 1.05, 1.45, 2.4], [.20, .235, .235, .06, .06, .20])
        z, x = [np.convolve(np.r_[a[:-1], a[:-1], a], [.25, .5, .25], 'same')[2 * (len(a) - 1):] for a in (z, x)]
        z[-1], x[-1] = z[0], x[0]
        aim(Q, 'r', 1.0, st(x * h, .355 * h, table + .150 + z), G(-.18, .62, -.76), G(-.70, .50, .50), (.5, 0, .2), G(52, 60, 36, 0))
        slide_ = hold(c, 1.40, 1.75, 1.95, 2.35)
        aim(Q, 'l', 1.0, st(-.110 * h - .12 * slide_, .350 * h, table + .038 + .012 * bump(c, 1.95, 2.38)), G(.45, .88, -.18), G(.85, -.40, .20), (.4, 0, 0), G(0, 2, -4, 0))
        hit = bump(c, 1.08, 1.45)
        Q['pr'] += st(-5, 0, 0)
        Q['pel'] += st(0, .02, 0) * h
        Q['sp'] += st(-13 - 2.5 * hit, 0, 0)
        Q['nk'] += st(-8, 0, 0)
        Q['hd'] += st(-12 - 2 * hit, np.interp(x, [.06, .235], [2, -7]), 0)
        Q['eye'] += st(0, -9)
        face(Q, t, (.8, 3.2), press=.25 + .3 * hit, brow_up=.2 * slide_)
    clip('work', L7, True, fn=f, floor=False, info=dict(at='desk', table_height=table, table_edge=.26, pad=[.235, .47], form=[.06, .47], stamps=[1.22, 3.62], show=['lamb_stamp'], hide=['lamb_clipboard', 'lamb_pen']))

    # --- habit: three boxes, three ticks
    def f(t, Q):
        settle(Q, t, 3.6, .3, 1)
        g = hold(t, .1, .6, 2.9, 3.5)
        aim(Q, 'l', 1.0, hug['goal'] + (read['goal'] - hug['goal']) * g[:, None], hug['f'] + (read['f'] - hug['f']) * g[:, None], hug['u'] + (read['u'] - hug['u']) * g[:, None], hug['pole'], hug['grip'])
        k = np.floor(np.clip((t - .75) / .65, 0, 2.999))
        c = np.clip((t - .75) / .65, 0, 3) - k
        tick = np.interp(c, [0, .25, .45, 1], [0, -1, .0, 0]) * (t < 2.7)
        aim(Q, 'r', g, P(.080, .325, 1.175) + st(.022 * np.interp(c, [0, .25, .5, 1], [0, .4, -1, 0]), 0, .014 * tick - .014 * k + .012 * np.interp(c, [.4, .7, 1], [0, 1, 0])), G(-.48, .70, -.40), G(-.55, -.05, .85), (.35, 0, 0), pen)
        Q['nk'] += st(-9 * g, 0, 0)
        Q['hd'] += st(-12 * g, 0, 0)
        Q['eye'] += st(0, -9 * g)
        face(Q, t, (.5, 2.9), press=.25 * g, brow_up=.3 * bump(t, 2.6, 3.4))
    clip('habit', 3.6, fn=f, floor=False)

    def desk(t, Q, lap):
        aim(Q, 'l', 1.0, lap * MX + st(.055, .02, .045) * h, G(.60, .75, .10), G(.30, -.25, .90), (.2, 0, 0), hug['grip'])
    sit(body, 8.0, hands=desk, lean=3)

    def limp(t, Q):                                                 # one heel is a wellington's
        aim(Q, 'l', 1.0, **hug)
        Q['pr'] += st(0, 0, 1.2 * S(t / 1.0))
    walk(body, 1.0, .98 * h, lift=.075, sway=.6, swing=.13, lean=1.0, extra=limp)
    faces(M, body.finish())
    return body.clips


def dobbs(M, only=None):
    """Seventy-odd and courteous: shoulders forward, small slow gestures, a hand that always goes back to the headphones."""
    body = fit(M, dict(face=[.12 if s in ('smile', 'brow_up') else 0 for s in FACE], sp=(-6, 0, 0), nk=(-7, 0, 0), hd=(9, 0, 0), pel=(0, -.012, -.030)), only=only)
    h, clip = body.h, body.clip
    P = lambda x, y, z: G(x, y, z) * h
    cup = dict(goal=P(.135, .235, 1.160), f=G(-.42, -.25, .87), u=G(-.75, .45, -.30), pole=(.2, 0, -.2), grip=G(30, 36, 18, 0))       # the headphone on his collarbone
    ear = dict(goal=P(.150, .175, 1.350), f=G(-.35, -.35, .87), u=G(-.35, .90, .10), pole=(.7, .2, 0), grip=G(26, 34, 14, 0))
    tremble = lambda t: .0016 * S(t * 5.5)

    L = 9.0

    def f(t, Q):
        settle(Q, t, L, .7, 3)
        a = hold(t, 1.0, 1.7, 3.6, 4.3)
        aim(Q, 'r', a, **cup)
        Q['hr'][:, 2] += .012 * h * bump(t, 2.0, 2.6) + tremble(t)
        b = hold(t, 5.4, 6.1, 7.6, 8.4)                             # hands folded a while
        aim(Q, 'r', b, P(.055, .235, .985), G(-.80, .45, -.30), G(.1, .3, .95), (.35, 0, 0), G(30, 34, 10, 0))
        aim(Q, 'l', b, P(-.050, .250, .960), G(.80, .45, -.25), G(-.1, .3, .95), (.35, 0, 0), G(20, 26, 8, 0))
        l_ = hold(t, 1.9, 2.5, 3.6, 4.4)
        Q['hd'] += st(2 * S(t / L), -10 * l_ + 7 * hold(t, 6.2, 6.8, 7.6, 8.6), -6 * l_)
        Q['eye'] += st(-5 * l_, 3 * l_)
        face(Q, t, (.7, 2.2, 4.4, 6.0, 6.3, 8.2), brow_up=.4 * l_, blink=.35 * hold(t, 2.4, 2.8, 3.4, 3.8), smile=.12 * b)
    clip('idle', L, True, fn=f, floor=False)

    L2 = 5.6

    def f(t, Q):
        settle(Q, t, L2, .6, 1)
        a = hold(t, .2, .9, 4.4, 5.3)
        g = S((t - .9) / 2.0) * hold(t, .9, 1.4, 3.8, 4.4)
        aim(Q, 'r', a, P(.150, .295, 1.055) + st(.035 * g, .015 * g, .018 * np.abs(g) + tremble(t)), st(-.10 + .3 * g, .95, .20), G(.55, -.1, .8), (.15, 0, 0), G(12, 16, 0, .1))
        aim(Q, 'l', a, P(-.075, .235, .985) + st(0, 0, .008 * g), G(.75, .55, -.20), G(-.1, .2, .95), (.25, 0, 0), G(18, 24, 6, 0))
        Q['sp'] += st(-2 * a, 2 * g, 0)
        Q['hd'] += st(-2.5 * bump(t, 1.2, 1.7) - 2.5 * bump(t, 3.0, 3.5), 4 * S(t / L2), 5 * a + 2 * g)
        face(Q, t, (.9, 2.4, 4.6), brow_up=.35 * a, smile=.18 * hold(t, 2.8, 3.4, 4.6, 5.4))
    clip('talk_a', L2, True, fn=f, floor=False)

    L3 = 5.6

    def f(t, Q):
        settle(Q, t, L3, .6, 1, .3)
        heart = hold(t, .2, .8, 2.3, 2.9)
        up = hold(t, 2.8, 3.4, 4.1, 5.0)
        aim(Q, 'r', heart, P(.035, .215, 1.190) + st(0, 0, tremble(t)), G(-.93, .1, .32), G(.2, .1, 1), (.35, 0, 0), G(8, 12, 2, 0))
        aim(Q, 'r', up, P(.205, .255, 1.300) + st(.01 * S(t / .9), 0, tremble(t)), G(.10, .30, .95), G(-.8, .5, 0), (.1, 0, -.2), G(52, 62, 28, .9))
        Q['nk'] += st(3 * up, 0, 0)
        Q['hd'] += st(-3 * heart + 9 * up, 3 * heart - 6 * up, 7 * heart - 2 * up)
        Q['eye'] += st(0, 8 * up)
        face(Q, t, (.4, 2.6, 4.7), sad=.30 * heart, smile=.20 * up, brow_up=.35 * up, blink=.4 * hold(t, 1.0, 1.3, 1.8, 2.1))
    clip('talk_b', L3, True, fn=f, floor=False)

    L4 = 7.0

    def f(t, Q):
        settle(Q, t, L4, .6, 2)
        aim(Q, 'l', 1.0, P(-.065, .230, .975), G(.80, .45, -.25), G(-.1, .3, .95), (.25, 0, 0), G(20, 26, 8, 0))
        a = hold(t, .4, 1.1, 3.6, 4.4)                              # a hand behind the good ear
        aim(Q, 'r', a, P(.165, .125, 1.365), G(-.25, .05, .95), G(-.35, .90, 0), (.8, .4, 0), G(10, 16, 6, 0))
        nod = bump(t, 4.7, 5.2) + .7 * bump(t, 5.2, 5.6)
        Q['sp'] += st(-3 * a, -4 * a, 0)
        Q['hd'] += st(-4 * nod, 12 * a, 6 * a + 2 * S(t / L4))
        face(Q, t, (.9, 3.4, 4.6, 6.2), brow_up=.4 * a, brow_down=.15 * a, smile=.22 * hold(t, 4.4, 4.9, 6.0, 6.8))
    clip('listen', L4, True, fn=f, floor=False)

    L5 = 2.8

    def f(t, Q):
        settle(Q, t, L5, .4, 1)
        w = hold(t, .1, .65, 1.35, 1.75)
        o = hold(t, 1.30, 1.62, 2.0, 2.7)                           # two fingers to the brow, and off
        aim(Q, 'r', w, P(.170, .200, 1.420), G(-.55, -.15, .82), G(-.50, .75, -.30), (.7, .2, 0), G(10, 14, 20, 0))
        aim(Q, 'r', o, P(.255, .270, 1.420), G(-.05, .30, .95), G(-.90, .4, 0), (.5, .1, 0), G(8, 12, 10, 0))
        Q['hd'] += st(-5 * bump(t, .7, 1.5), 0, 4 * np.maximum(w, o))
        face(Q, t, (.8, 2.1), smile=.5 * hold(t, .3, .8, 2.0, 2.8), brow_up=.35 * w)
    clip('wave', L5, fn=f, floor=False)

    def after(t, Q):
        s = hold(t, 1.0, 1.4, 2.1, 2.7)
        aim(Q, 'r', s, P(.030, .215, 1.200), G(-.93, .1, .32), G(.2, .1, 1), (.35, 0, 0), G(8, 12, 2, 0))
        Q['hd'] += st(-5, 0, 4) * s[:, None]
        face(Q, t, (1.6,), smile=.3 * s)
    startle(clip, P, h, .035, after, high=1.20, L=2.9)

    # --- work: tuning a set on a bench .85 m high; one cup held to the ear, the dial moved a hair at a time
    L7 = 7.2
    dial = G(.10 * h, .47 * h, 1.02)

    def f(t, Q):
        settle(Q, t, L7, .3, 2)
        a = 9 * S(t / 2.4) + 4 * S(t / 1.2)
        found = hold(t, 4.5, 4.9, 6.0, 6.7)
        aim(Q, 'r', 1.0, dial + st(0, -.150 * h, .035 + tremble(t)), G(-.10, .97, -.20), G(-.75, -.10, .65), (.3, 0, 0), G(34, 44, 26, .1))
        Q['hrr'][:, 1] += a * (1 - found)
        aim(Q, 'l', 1.0, ear['goal'] * MX, ear['f'] * MX, ear['u'] * MX, ear['pole'], ear['grip'])
        Q['pr'] += st(-4, 0, 0)
        Q['sp'] += st(-12 - 3 * found, 0, 0)
        Q['nk'] += st(-2, 0, 0)
        Q['hd'] += st(-4 + 2 * found, 6 + 3 * S(t / L7), -7 - 3 * found)
        Q['eye'] += st(-3 * S(t / 2.4), -7 + 7 * found)
        face(Q, t, (1.1, 3.5, 4.4), blink=.75 * hold(t, 4.9, 5.2, 6.0, 6.3), brow_down=.2 * (1 - found), brow_up=.45 * found, smile=.22 * found)
    clip('work', L7, True, fn=f, floor=False, info=dict(at='radio', dial=[round(float(dial[0]), 3), round(float(dial[1]), 3), round(float(dial[2]), 3)], table_edge=.30))

    # --- habit: settles the headphones, then lifts a cup to his ear, in case
    def f(t, Q):
        settle(Q, t, 4.4, .4, 1)
        a, b = hold(t, .1, .7, 1.4, 1.9), hold(t, 1.3, 1.9, 3.1, 4.2)
        aim(Q, 'r', a, **cup)
        aim(Q, 'l', hold(t, .1, .7, 1.3, 2.0), cup['goal'] * MX, cup['f'] * MX, cup['u'] * MX, cup['pole'], cup['grip'])
        for s in 'rl':
            Q['h' + s][:, 2] += .012 * h * bump(t, .7, 1.3)
        aim(Q, 'r', b, ear['goal'], ear['f'], ear['u'], ear['pole'], ear['grip'])
        Q['hr'][:, 2] += tremble(t)
        Q['hd'] += st(-3 * b, 8 * b, 7 * b)
        face(Q, t, (.5, 3.4), blink=.5 * hold(t, 2.0, 2.4, 2.9, 3.2), brow_up=.35 * b)
    clip('habit', 4.4, fn=f, floor=False)

    def folded(t, Q, lap):
        aim(Q, 'r', 1.0, G(.060 * h, lap[1] + .01, lap[2] + .035), G(-.88, .42, -.10), G(-.05, .1, 1), (.3, 0, 0), G(28, 32, 10, 0))
        aim(Q, 'l', 1.0, G(-.060 * h, lap[1] + .02, lap[2] + .008), G(.88, .42, -.08), G(.05, .1, 1), (.3, 0, 0), G(20, 26, 8, 0))
    sit(body, 9.0, hands=folded, lean=2)

    walk(body, 1.2, .72 * h, lift=.050, sway=.9, swing=.09, duty=.66, lean=3.0)
    faces(M, body.finish())
    return body.clips


def anselm(M, only=None):
    """So large that he has learnt to move slowly near people. The needles hardly ever stop."""
    body = fit(M, dict(face=[.08 if s == 'smile' else 0 for s in FACE], sp=(-3, 0, 0), nk=(-4, 0, 0), hd=(5, 0, 0), gr=(26, 32, 12, .1), gl=(26, 32, 12, .1)), only=only)
    h, clip = body.h, body.clip
    P = lambda x, y, z: G(x, y, z) * h
    F_, U_ = G(-.90, .40, -.16), G(-.10, .12, 1)                      # a needle in each fist, points together

    def knit(Q, t, w=1.0, pace=.8, at=(.150, .285, 1.02)):
        """One stitch each `pace` seconds: in, round, off."""
        a = t / pace
        w = np.broadcast_to(np.asarray(w, float), len(t))
        g = P(*at)
        aim(Q, 'r', w, g + st(-.010 * S(a), .010 * C(a), .012 * S(a + .25)), F_ + st(0, .16 * S(a), .20 * C(a)), U_, (.4, 0, 0), G(62, 70, 34, .35))
        aim(Q, 'l', w, g * MX + st(.004 * S(a + .5), 0, .006 * C(a)), F_ * MX + st(0, 0, .06 * S(a)), U_, (.4, 0, 0), G(62, 70, 34, .2))

    L = 8.0

    def f(t, Q):
        settle(Q, t, L, .9, 2)
        stop = hold(t, 4.9, 5.4, 6.7, 7.3)                          # holds it up and counts
        knit(Q, t, 1.0)
        for s, x in BOTH:
            Q['h' + s] += st(.03 * x, .05, .13) * h * stop[:, None]
        down = 1 - hold(t, 2.4, 2.8, 3.9, 4.4)
        Q['nk'] += st(-8 * down, 0, 0)
        Q['hd'] += st(-10 * down + 5 * stop, 9 * (1 - down) + 2 * S(t / L), 4 * stop)
        Q['eye'] += st(0, -9 * down + 5 * stop)
        face(Q, t, (1.0, 2.5, 4.3, 5.6, 7.0), smile=.22 * hold(t, 5.8, 6.2, 7.0, 7.7), press=.15 * down)
    clip('idle', L, True, fn=f, floor=False)

    L2 = 5.6

    def f(t, Q):
        settle(Q, t, L2, .8, 1)
        knit(Q, t, 1.0, .7, (.150, .270, .985))
        a = hold(t, .5, 1.1, 2.3, 3.0)
        aim(Q, 'r', a, P(.225, .300, 1.04), G(-.05, .95, .15), G(.65, -.1, .7), (.2, 0, 0), G(20, 24, 6, .1))
        up = hold(t, .3, .8, 3.8, 4.6)
        Q['nk'] += st(-6 * (1 - up), 0, 0)
        Q['hd'] += st(-9 * (1 - up) - 2 * bump(t, 1.4, 1.9), 4 * S(t / L2), 5 * a)
        Q['eye'] += st(0, -7 * (1 - up))
        face(Q, t, (.4, 2.4, 4.0), brow_up=.35 * a, smile=.18 * hold(t, 2.6, 3.2, 4.2, 5.0))
    clip('talk_a', L2, True, fn=f, floor=False)

    # --- talk_b: the east spur. He looks at his hands
    L3 = 6.3

    def f(t, Q):
        settle(Q, t, L3, .6, 1, .4)
        w = hold(t, .3, 1.0, 4.4, 5.4)
        knit(Q, t, 1.0, .9, (.150, .260, .960))
        for s, x in BOTH:
            Q['h' + s] += st(0, 0, -.035) * h * w[:, None]
        rub = hold(t, 2.4, 3.0, 4.0, 4.7)                           # the back of the neck
        aim(Q, 'r', rub, P(.115, -.020, 1.420) + st(0, 0, .010 * S(t / .7)), G(-.75, -.60, .25), G(-.3, .2, -.9), (1.2, .9, .2), G(24, 28, 8, 0))
        Q['sp'] += st(-3 * w, 0, 0)
        Q['nk'] += st(-8 * w, 0, 0)
        Q['hd'] += st(-9 * w + 3 * rub, 5 * w - 9 * rub, 4 * w)
        Q['eye'] += st(-4 * rub, -9 * w)
        face(Q, t, (.8, 2.3, 4.2, 5.4), sad=.40 * w, press=.20 * rub, brow_up=.15 * w)
    clip('talk_b', L3, True, fn=f, floor=False)

    L4 = 6.4

    def f(t, Q):
        settle(Q, t, L4, .8, 2)
        knit(Q, t, 1.0, .8, (.150, .270, .985))
        nod = bump(t, 1.6, 2.2) + bump(t, 4.4, 5.0)
        Q['hd'] += st(-5 * nod - 2, 4 * S(t / L4), 7 * hold(t, .3, 1.0, 3.4, 4.2))
        Q['sp'] += st(-2, 0, 0)
        face(Q, t, (1.2, 3.6, 5.3), brow_up=.3 * hold(t, .6, 1.2, 3.0, 3.8), smile=.15 * nod)
    clip('listen', L4, True, fn=f, floor=False)

    L5 = 2.8

    def f(t, Q):
        settle(Q, t, L5, .5, 1)
        aim(Q, 'l', 1.0, P(-.150, .260, .985), F_ * MX, U_, (.4, 0, 0), G(62, 70, 34, .2))
        w = hold(t, .1, .65, 2.0, 2.7)
        g = S((t - .65) / .75) * hold(t, .55, .8, 1.8, 2.1)
        aim(Q, 'r', w, P(.285, .200, 1.340) + st(.015 * g, 0, 0), st(.05 + .25 * g, .10, 1), G(-1, .1, 0), (.3, .1, -.2), G(4, 8, 0, 0))
        Q['hd'] += st(-4 * w, 0, 6 * w)
        face(Q, t, (.5, 2.0), smile=.5 * w, brow_up=.35 * w)
    clip('wave', L5, fn=f, floor=False)

    def after(t, Q):
        k = 1 - hold(t, .12, .20, 1.3, 1.9)
        knit(Q, t, k, .8, (.150, .265, .975))
        s = hold(t, .10, .24, 1.2, 1.8)
        for hnd, x in BOTH:                                         # he saves the knitting first
            aim(Q, hnd, s, P(.085, .185, 1.170) * [x, 1, 1], G(-.78 * x, .15, .55), G(.3 * x, .3, .9), (.5, 0, 0), G(50, 56, 24, 0))
        Q['sp'] += st(-9, 0, 0) * s[:, None]
    startle(clip, P, h, .04, after, L=2.8)

    # --- work: knitting in a chair; its seat is .46 m high, its front edge under his knees
    L7 = 8.0
    seat = .46

    def f(t, Q):
        Q['br'][:, 0] += -C(2 * t / L7)
        rock = S(t / 4.0)
        Q['pel'] += st(0, -.10, seat + .125 - body.rig.head[body.rig.ix['hips']][2]) + st(0, 0, .002 * rock)
        Q['pr'] += st(7 + .6 * rock, 0, 0)
        Q['sp'] += st(-5 + 1.0 * rock, 1.5 * S(t / L7), 0)
        for s, x in BOTH:
            Q['f' + s] += st(.045 * x, .36, 0) * h
        Q['fr' + 'r'][:, 0] += 9 * np.maximum(S(t / 1.0), 0) * hold(t, .2, .6, 7.2, 7.8)          # a foot keeps time
        a = t / .8
        lap = G(.150 * h, .165 * h, seat + .36)
        aim(Q, 'r', 1.0, lap + st(-.010 * S(a), .010 * C(a), .012 * S(a + .25)), F_ + st(0, .16 * S(a), .20 * C(a)), U_, (.5, 0, 0), G(62, 70, 34, .35))
        aim(Q, 'l', 1.0, lap * MX + st(.004 * S(a + .5), 0, .006 * C(a)), F_ * MX + st(0, 0, .06 * S(a)), U_, (.5, 0, 0), G(62, 70, 34, .2))
        up = hold(t, 3.4, 3.9, 5.2, 5.8)
        Q['nk'] += st(-13 + 11 * up, 0, 0)
        Q['hd'] += st(-13 + 13 * up, 10 * up, 3 * S(t / L7) + 3 * up)
        Q['eye'] += st(0, -8 + 8 * up)
        face(Q, t, (1.2, 3.5, 5.4, 7.0), smile=.18 * up + .06, brow_up=.2 * up)
    clip('work', L7, True, fn=f, floor=False, info=dict(at='chair', seat_height=seat, seated=True))

    # --- habit: holds the knitting up and counts
    def f(t, Q):
        settle(Q, t, 4.0, .5, 1)
        up = hold(t, .3, .9, 3.0, 3.8)
        knit(Q, t, 1.0)
        for s, x in BOTH:
            Q['h' + s] += st(.03 * x, .05, .14) * h * up[:, None]
        Q['nk'] += st(-6 * (1 - up), 0, 0)
        Q['hd'] += st(-8 * (1 - up) - 1.5 * S(t / .6) * up, 3 * S(t / 2.0) * up, 4 * up)
        Q['eye'] += st(3 * S(t / 1.2) * up, -8 * (1 - up) + 2 * up)
        face(Q, t, (1.0, 3.2), press=.2 * up, smile=.25 * hold(t, 2.4, 2.8, 3.4, 3.9))
    clip('habit', 4.0, fn=f, floor=False)

    def rest(t, Q, lap):
        for s, x in BOTH:
            aim(Q, s, 1.0, G(lap[0] * 1.05 * x, lap[1] - .01, lap[2] + .075), F_ * [x, 1, 1], U_, (.5, 0, 0), G(62, 70, 34, .3))
    sit(body, 8.0, hands=rest)

    def carry(t, Q):
        aim(Q, 'l', .9, P(-.120, .235, 1.015), F_ * MX, U_, (.4, 0, 0), G(62, 70, 34, .2))
    walk(body, 1.2, .98 * h, lift=.080, sway=1.4, swing=.13, lean=2.0, extra=carry)
    faces(M, body.finish())
    return body.clips
