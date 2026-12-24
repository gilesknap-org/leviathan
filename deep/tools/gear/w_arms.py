"""The bare arms, for hands-only moments: nothing held, plus reaching out to use something."""
import anim
import rig
from anim import Clip, Hand, V, wave, pmix, pose, padd, bump

ID = 'fp_arms'
HOLD = None


def at(side, x, y, z, d, back):
    """Hand whose wrist is at x (outwards), y, z, pointing along d with its back towards `back`. Mirrored for the left."""
    s = 1 if side == 'r' else -1
    m = lambda v: V((v[0] * s, v[1], v[2]))
    return rig.frame(m((x, y, z)), m(d), m(back))


def clips(k):
    REST = lambda s: at(s, .185, .330, -.290, (-.18, .92, .34), (.42, -.42, .80))
    DOWN = lambda s: at(s, .24, .14, -.56, (-.20, .85, .50), (.40, -.45, .80))
    easy = pose((8, 14, 14), (20, 28, 16), (27, 34, 18), (33, 38, 20), (38, 40, 22))
    loose = padd(easy, index=(-7, -6, 0), middle=(-5, -5, 0), ring=(-3, -4, 0))

    def both(f, L, ps=None, loop=False, marks=None, name=''):
        """f(t, side) -> wrist offset, sampled."""
        n = round(L * 30)
        h = {}
        for s in 'rl':
            q = []
            for i in range(n + 1):
                m = REST(s)
                o = f(i / 30, s)
                m.translation += V((o[0] * (1 if s == 'r' else -1), o[1], o[2]))
                q.append((i / 30, 'cam', m, ps(i / 30, s) if ps else easy, 'lin'))
            h[s] = Hand(s, q)
        return Clip(name, L, right=h['r'], left=h['l'], loop=loop, marks=marks)
    side = lambda s: 0. if s == 'r' else .13
    idle = both(lambda t, s: (.0014 * wave(t, 4, 1, .3 + side(s)), 0, .0042 * wave(t, 4, 1, side(s))), 4.,
                lambda t, s: pmix(easy, loose, .5 + .5 * wave(t, 4, 1, .4 + side(s))), True, name='idle')
    P = 2 / 3

    def run(t, s):
        w = wave(t, P) * (1 if s == 'r' else -1)
        return (-.030 + .012 * w, .050 + .085 * w, .070 + .052 * w + .012 * wave(t, P, 2))
    sprint = both(run, P, lambda t, s: pmix(easy, anim.FIST, .8), True, name='sprint')
    pose_down = lambda s: [(0, 'cam', DOWN(s), easy)]
    draw = Clip('draw', .40, right=Hand('r', pose_down('r') + [(.30, 'cam', REST('r'), loose), (.40, 'cam', REST('r'), easy)]),
                left=Hand('l', pose_down('l') + [(.05, 'cam', DOWN('l'), easy), (.34, 'cam', REST('l'), loose), (.40, 'cam', REST('l'), easy)]), marks={'ready': .30})
    holster = Clip('holster', .30, right=Hand('r', [(0, 'cam', REST('r'), easy), (.30, 'cam', DOWN('r'), easy)]), left=Hand('l', [(0, 'cam', REST('l'), easy), (.30, 'cam', DOWN('l'), easy)]))
    # press a button or lift something in front: one finger out, then a flat push
    REACH = at('r', .055, .430, -.150, (-.10, .96, .20), (.25, -.25, .93))
    poke = pose((22, 30, 30, -8, 14), (6, 10, 6), (60, 74, 40), (66, 78, 42), (70, 78, 42))
    use = Clip('use', .80, right=Hand('r', [(0, 'cam', REST('r'), easy), (.20, 'cam', anim.tr((0, -.030, .004)) @ REACH, poke), (.28, 'cam', REACH, poke, 'in'), (.34, 'cam', REACH, padd(poke, index=(6, 10, 4))),
                                            (.44, 'cam', anim.tr((0, -.035, .006)) @ REACH, poke), (.80, 'cam', REST('r'), easy)]),
               left=Hand('l', [(0, 'cam', REST('l'), easy)]), marks={'contact': .28})
    PUSH = lambda s: at(s, .110, .400, -.135, (-.22, .50, .84), (.10, -.82, .56))
    shove = Clip('shove', .60, right=Hand('r', [(0, 'cam', REST('r'), easy), (.10, 'cam', anim.tr((.02, -.11, -.01)) @ PUSH('r'), anim.OPEN), (.19, 'cam', PUSH('r'), anim.OPEN, 'in'), (.27, 'cam', anim.tr((0, -.012, 0)) @ PUSH('r'), anim.OPEN), (.60, 'cam', REST('r'), easy)]),
                 left=Hand('l', [(0, 'cam', REST('l'), easy), (.11, 'cam', anim.tr((-.02, -.11, -.01)) @ PUSH('l'), anim.OPEN), (.20, 'cam', PUSH('l'), anim.OPEN, 'in'), (.28, 'cam', anim.tr((0, -.012, 0)) @ PUSH('l'), anim.OPEN), (.60, 'cam', REST('l'), easy)]), marks={'contact': .19})
    return [idle, use, shove, draw, holster, sprint]
