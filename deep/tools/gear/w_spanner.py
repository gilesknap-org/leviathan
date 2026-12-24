"""Half a metre of forged adjustable spanner: red paint worn off the shaft, bright jaws, taped grip.
Weapon space: +Y up the shaft to the head, flats facing +-X.  Origin: middle of the grip."""
import math
import numpy as np
from mathutils import Matrix, Vector
from geo import rot
import anim
from anim import Clip, Hand, V, bump, ringing, wave, tr, pose, padd, pmix, aim, mcurve

ID = 'fp_spanner'
T = Matrix.Translation
HEAD = T((0, .292, .002)) @ rot(-17)            # jaw frame: +Y out of the opening, +Z towards the fixed jaw
HOLD = aim((.205, .390, -.246), (-.10, .60, .56), (-.62, -.62, .42))
BONES = {'jaw': ('weapon', HEAD)}
EMPTIES = {'muzzle': ('weapon', HEAD @ T((0, .035, .028)))}


def smooth(pts, n=4, corners=()):
    """Closed Catmull-Rom outline with some points kept sharp."""
    out, m = [], len(pts)
    for i in range(m):
        a, b = V((*pts[i], 0)), V((*pts[(i + 1) % m], 0))
        z = a if i in corners else V((*pts[i - 1], 0))
        c = b if (i + 1) % m in corners else V((*pts[(i + 2) % m], 0))
        if i in corners and (i + 1) % m in corners:
            out.append((a.x, a.y))
            continue
        for k in range(n):
            t = k / n
            p = .5 * ((2 * a) + (b - z) * t + (2 * z - 5 * a + 4 * b - c) * t * t + (3 * a - z - 3 * b + c) * t ** 3)
            out.append((p.x, p.y))
    return out


def model(k):
    # shaft: an I-section, so a slab with raised rails
    sh = [(-.128, -.0175), (-.137, -.010), (-.139, .001), (-.137, .012), (-.128, .0185), (-.05, .0165), (.10, .0140), (.205, .0150),
          (.245, .0215), (.262, .0300), (.262, -.0300), (.240, -.0210), (.205, -.0145), (.10, -.0135), (-.05, -.0160)]
    b = k.prism(sh, -.0085, .0085, 'redworn', bevel=0)
    hole = k.cyl((-.05, -.120, 0), (.05, -.120, 0), .0085, 'redworn', seg=16, bevel=0)
    web = [k.prism([(.072, -.0085), (.075, -.0095), (.205, -.0095), (.222, -.0120), (.222, .0120), (.205, .0095), (.075, .0095),
                    (.072, .0085)], s * .0052, s * .02, 'redworn', bevel=0) for s in (-1, 1)]
    k.cut(b, hole, *web)
    k.bevel(b, .0022, 2)
    for s in (-1, 1):
        m = Matrix(((0, 0, s), (1, 0, 0), (0, s, 0))).to_4x4()
        k.text('HALDEN DEEP 24', .0125, T((s * .0052, .140, 0)) @ m, 'steel', depth=.0009)
    # head
    i0 = k.mark()
    body = smooth([(-.058, -.024), (-.040, -.044), (-.014, -.050), (.003, -.048), (.003, .0125), (.052, .0125), (.060, .0165),
                   (.061, .024), (.050, .040), (.026, .053), (-.004, .055), (-.034, .043), (-.058, .026)], 4,
                  corners=(3, 4, 5))
    h = k.prism(body, -.0135, .0135, 'rawsteel', bevel=0)
    win = k.box((0, -.0190, -.0270), (.05, .0245, .0230), 'rawsteel', bevel=0)
    slot = k.box((0, -.0010, -.030), (.0100, .0190, .060), 'rawsteel', bevel=0)
    k.cut(h, win, slot)
    k.bevel(h, .0030, 2, 28)
    for s in (-1, 1):  # raised boss with the size
        k.lathe([(.0150, 0), (.0150, .0010), (.0135, .0022)], (s * .0132, -.018, .024), (s, 0, 0), 'rawsteel', 'weapon', 20)
        m = Matrix(((0, 0, s), (0, 1, 0), (-s, 0, 0))).to_4x4()
        k.text('24', .0145, T((s * .0154, -.018, .024)) @ m, 'dark', depth=.0006)
    # moving jaw
    jaw = smooth([(.0055, -.0165), (.050, -.0165), (.057, -.0200), (.057, -.0270), (.046, -.0400), (.026, -.0500), (.0055, -.0520)], 3,
                 corners=(0, 1, 6))
    k.prism(jaw, -.0128, .0128, 'steel', 'jaw', .0026, 2)
    k.box((0, -.0005, -.032), (.0092, .0140, .040), 'steel', 'jaw', .001, 1)
    # teeth on both faces
    for i in range(9):
        k.box((0, .0105 + i * .0048, -.0162), (.0225, .0024, .0016), 'steel', 'jaw', .0006, 1)
        k.box((0, .0095 + i * .0048, .0122), (.0225, .0024, .0016), 'steel', 'weapon', .0006, 1)
    # worm: stack of knurled discs
    for i in range(6):
        k.lathe([(.0080, -.0013), (.0101, -.0007), (.0101, .0007), (.0080, .0013)], (0, -.0190, -.0361 + i * .0035), (0, 0, 1),
                'cleansteel', 'weapon', 16)
    k.cyl((0, -.019, -.0390), (0, -.019, -.0150), .0070, 'dark', seg=10, bevel=0)
    k.cyl((0, -.019, -.052), (0, -.019, -.040), .0036, 'dark', seg=10)
    k.xform(k.since(i0), HEAD)
    # taped grip, overlapping turns and a loose tail
    t = k.tube([(0, -.108, 0), (0, -.10, 0), (0, -.05, 0), (0, 0, 0), (0, .040, 0), (0, .060, 0), (0, .066, 0)], .0195, 'tape', seg=16, n=4,
               rf=lambda t: 1. - .05 * math.sin(t * 9) - (.10 if t < .03 or t > .97 else 0))
    k.xform(t, Matrix.Diagonal((.74, 1, 1.04, 1)))
    k.tube([(.0130, .058, .006), (.0158, .066, .002), (.0165, .076, -.004), (.0150, .084, -.007)], .0034, 'tape', seg=6, n=3,
           rf=lambda t: 1 - .5 * t)
    # hose clamp and wire lashing above the tape
    cl = k.ring((0, .0700, 0), (0, 1, 0), .0165, .0012, .0075, 'cleansteel', seg=20)
    k.xform(cl, Matrix.Diagonal((.66, 1, 1, 1)))
    k.box((-.0125, .0700, .0060), (.0060, .0090, .0110), 'cleansteel', bevel=.0008, segs=1)
    k.bolt((-.0125, .0700, .0110), (0, 0, 1), .0032, 'cleansteel', kind='slot')
    # lanyard ring
    k.torus((0, -.126, .004), (0, .3, 1), .0125, .0016, 'steel', seg=18, n=6)


O6 = (0,) * 6


def clips(k):
    solid = anim.bvh_of(k.parts)
    back = HOLD.to_3x3().inverted() @ V((.90, -.36, .10))
    RH = anim.grip('r', (0, 0, 0), (0, 1, 0), back, .0165, y=.078, skew=9)
    r_hold = anim.close(RH, 'r', solid, digits=anim.DIG, start=pose((12, 20, 30, -12, 22), (40, 60, 30)))
    tight = padd(r_hold, index=(3, 3, 2), middle=(3, 3, 2), ring=(3, 3, 2), pinky=(3, 3, 2))
    loose = padd(r_hold, index=(-9, -10, -4), middle=(-5, -5, -2), thumb=(-6, -6, 0))
    rk = [(0, 'w', RH, r_hold)]
    # left arm waits below the frame
    PARK = tr((-.24, .16, -.52), (30, 0, 14))
    lk = [(0, 'cam', PARK, anim.RELAX)]
    lh = Hand('l', lk)

    def idle(t, P=4.):
        return (.0012 * wave(t, P, 1, .25), .0010 * wave(t, P, 2), .0035 * wave(t, P), .9 * wave(t, P, 1, -.12), .5 * wave(t, P, 1, .3), .5 * wave(t, P, 1, .1))
    idle_ = Clip('idle', 4., idle, right=Hand('r', [(0, 'w', RH, r_hold), (.9, 'w', RH, loose), (1.5, 'w', RH, tight), (2.2, 'w', RH, r_hold), (4., 'w', RH, r_hold)]),
                 left=lh, loop=True)

    def path(keys):
        return lambda t: mcurve(keys, t)
    # forehand: wind up over the right shoulder, down across to the left
    A = [(0, HOLD), (.12, aim((.275, .235, -.090), (.30, -.10, .80), (-.35, -.80, .10))),
         (.17, aim((.215, .360, -.060), (.10, .55, .72), (-.35, -.75, .40))),
         (.215, aim((.085, .450, -.130), (-.42, .86, .10), (-.30, -.25, .90))),
         (.26, aim((-.045, .430, -.215), (-.86, .42, -.22), (-.10, -.20, .95))),
         (.33, aim((-.105, .370, -.290), (-.92, -.05, -.42), (.10, -.35, .90))),
         (.46, aim((.060, .330, -.330), (-.45, .52, .20), (-.55, -.60, .55))), (.62, HOLD)]
    swing_a = Clip('swing_a', .62, lambda t: np.array((0, .010, .012, 9, 0, 4)) * bump(t, .215, .03), right=Hand('r', [(0, 'w', RH, r_hold), (.1, 'w', RH, loose), (.17, 'w', RH, tight), (.5, 'w', RH, tight), (.62, 'w', RH, r_hold)]),
                   left=lh, path=path(A), marks={'contact': .215}, pull=lambda t, s: (0, .05 * bump(t, .1, .11), 0) if s == 'r' else (0, 0, 0))
    # backhand: from the left hip, up and across to the right
    B = [(0, HOLD), (.13, aim((-.085, .300, -.215), (-.80, .05, .30), (-.10, -.75, .60))),
         (.18, aim((-.045, .400, -.170), (-.62, .70, .25), (-.10, -.60, .78))),
         (.225, aim((.070, .460, -.135), (.05, .97, .20), (-.15, -.20, .95))),
         (.27, aim((.200, .420, -.120), (.72, .62, .28), (-.40, -.10, .90))),
         (.34, aim((.300, .330, -.130), (.92, .10, .38), (-.35, -.40, .80))),
         (.46, aim((.250, .310, -.220), (.30, .45, .62), (-.62, -.62, .42))), (.62, HOLD)]
    swing_b = Clip('swing_b', .62, lambda t: np.array((0, .010, .010, 7, 0, -4)) * bump(t, .225, .03), right=Hand('r', [(0, 'w', RH, r_hold), (.1, 'w', RH, loose), (.18, 'w', RH, tight), (.5, 'w', RH, tight), (.62, 'w', RH, r_hold)]),
                   left=lh, path=path(B), marks={'contact': .225}, pull=lambda t, s: (0, .05 * bump(t, .1, .12), 0) if s == 'r' else (0, 0, 0))
    # heavy: both hands, overhead
    LH2 = anim.grip('l', (0, -.085, 0), (0, 1, 0), HOLD.to_3x3().inverted() @ V((-.80, -.55, .10)), .0165, y=.078, skew=9)
    l_two = anim.close(LH2, 'l', solid, digits=anim.DIG, start=pose((12, 20, 30, -12, 22), (40, 60, 30)))
    H = [(0, HOLD), (.24, aim((.120, .240, .020), (.10, -.30, .92), (-.75, -.35, -.10))), (.42, aim((.115, .200, .050), (.12, -.62, .80), (-.80, -.35, -.10))),
         (.485, aim((.095, .330, .060), (.02, .45, .88), (-.85, -.30, .10))), (.53, aim((.060, .450, -.110), (-.10, .97, .02), (-.92, -.15, .20))),
         (.575, aim((.045, .435, -.235), (-.14, .88, -.34), (-.92, -.20, .10))), (.68, aim((.050, .425, -.225), (-.13, .90, -.26), (-.92, -.20, .10))),
         (.86, aim((.150, .350, -.260), (-.10, .70, .30), (-.75, -.50, .30))), (1.05, HOLD)]
    lift = tr((-.20, .22, -.42), (20, 0, -10))
    heavy = Clip('heavy', 1.05, lambda t: np.array((0, .004, .014, 7, 0, 0)) * bump(t, .53, .03) + np.array((.003, 0, .006, 2.4, 0, 1)) * ringing(t, .56, 9, 10),
                 right=Hand('r', [(0, 'w', RH, r_hold), (.42, 'w', RH, tight), (.86, 'w', RH, tight), (1.05, 'w', RH, r_hold)]),
                 left=Hand('l', [(0, 'cam', PARK, anim.RELAX), (.06, 'cam', PARK, anim.OPEN), (.24, 'w', LH2, l_two, 'io', (-.04, .02, 0)), (.70, 'w', LH2, l_two),
                                 (.98, 'cam', PARK, anim.RELAX, 'io', (-.03, 0, 0)), (1.05, 'cam', PARK, anim.RELAX)]),
                 path=path(H), marks={'charge_hold': .42, 'contact': .53})
    # shove: open left palm, spanner drawn back
    def palm(p, fwd=(0, 1, .12), up=(.18, -.10, 1)):
        """Left palm facing forwards, fingers up."""
        z = -V(fwd).normalized()
        y = V(up)
        y = (y - z * y.dot(z)).normalized()
        m = Matrix((y.cross(z), y, z)).transposed().to_4x4()
        m.translation = p
        return m
    brace = pose((0, 6, 8, 14), (-10, 4, 4, 4), (-9, 4, 4), (-8, 5, 4, -2), (-6, 8, 6, -6))
    shove = Clip('shove', .60, [(0, O6), (.10, (.020, -.030, -.020, -4, 0, -8)), (.20, (.060, -.050, -.045, -8, 6, -16)), (.30, (.055, -.040, -.040, -6, 5, -14)), (.46, (.004, .004, -.004, 1, 0, 1)), (.60, O6)],
                 right=Hand('r', rk), left=Hand('l', [(0, 'cam', PARK, anim.RELAX), (.105, 'cam', palm((-.17, .215, -.26), (.1, 1, .3)), pmix(anim.OPEN, anim.RELAX, .5), 'io'),
                                                     (.20, 'cam', palm((-.055, .475, -.165)), brace, 'in'), (.25, 'cam', palm((-.060, .462, -.170)), brace, 'out'),
                                                     (.32, 'cam', palm((-.064, .450, -.180)), brace), (.52, 'cam', PARK, anim.RELAX, 'io', (-.03, -.02, 0)), (.60, 'cam', PARK, anim.RELAX)]),
                 marks={'contact': .20})
    down = (.06, -.10, -.36, -50, 0, -20)
    draw = Clip('draw', .50, [(0, down), (.24, (-.006, .008, .014, 9, 0, 4)), (.36, (.001, 0, -.004, -2, 0, -1)), (.50, O6)],
                right=Hand('r', [(0, 'w', RH, tight), (.26, 'w', RH, tight), (.32, 'w', RH, loose), (.42, 'w', RH, r_hold)]), left=lh, marks={'ready': .34})
    holster = Clip('holster', .34, [(0, O6), (.06, (0, 0, .008, 3, 0, 0)), (.34, down)], right=Hand('r', rk), left=lh)
    P = 2 / 3

    def run(t):
        s, c = wave(t, P), wave(t, P, 2, .1)
        return (-.020 + .022 * s, .010 + .035 * wave(t, P, 1, .1), -.055 + .014 * c, -24 + 6 * wave(t, P, 1, .15), 4 * s, 14 + 5 * s)

    def pump(t):
        s = wave(t, P, 1, .62)
        return tr((-.225 + .025 * s, .285 + .085 * s, -.290 + .045 * s + .010 * wave(t, P, 2)), (30 + 16 * s, -72, 14))
    ts = [i / 60 for i in range(41)]
    spr = Clip('sprint', P, run, right=Hand('r', rk), left=Hand('l', [(t, 'cam', pump(t), pmix(anim.RELAX, anim.FIST, dict(thumb=0, index=.35, middle=.45, ring=.5, pinky=.5)), 'lin') for t in ts]), loop=True)
    # inspect: lay it across the left palm, thumb the worm, jaw closes a little
    LAY = aim((.150, .330, -.120), (-.88, .30, .16), (-.10, -.55, .80))
    LAY2 = aim((.148, .325, -.112), (-.90, .28, .12), (-.05, -.30, .95))
    cup = anim.grip('l', (0, .185, 0), (0, 1, 0), LAY.to_3x3().inverted() @ V((-.15, .35, -.92)), .0145, y=.082, skew=-10)
    l_cup = anim.close(cup, 'l', solid, digits=anim.DIG, start=pose((0, 8, 10, 10), (20, 30, 16)))
    I = [(0, HOLD), (.50, LAY), (1.0, LAY2), (1.5, LAY), (1.9, LAY2), (2.35, aim((.170, .320, -.150), (-.35, .45, .75), (.55, -.75, .30))),
         (2.75, aim((.180, .335, -.190), (-.20, .52, .66), (.10, -.85, .50))), (3.2, HOLD)]
    insp = Clip('inspect', 3.2, lambda t: np.array((0, 0, -.003, -1.5, 0, 0)) * (bump(t, 1.05, .05) + bump(t, 1.35, .05)), {
        'jaw': [(0, O6), (1.0, O6), (1.18, (0, 0, .004, 0, 0, 0)), (1.3, (0, 0, .004, 0, 0, 0)), (1.5, (0, 0, .008, 0, 0, 0)), (2.1, (0, 0, .008, 0, 0, 0)), (2.9, O6), (3.2, O6)]},
        right=Hand('r', [(0, 'w', RH, r_hold), (2.1, 'w', RH, r_hold), (2.35, 'w', RH, loose), (2.6, 'w', RH, tight), (3.2, 'w', RH, r_hold)]),
        left=Hand('l', [(0, 'cam', PARK, anim.RELAX), (.12, 'cam', PARK, anim.OPEN), (.52, 'w', cup, l_cup, 'io', (-.05, 0, -.03)), (1.0, 'w', cup, l_cup), (1.18, 'w', cup, padd(l_cup, thumb=(8, 10, 10))),
                        (1.3, 'w', cup, padd(l_cup, thumb=(-4, 0, 0))), (1.5, 'w', cup, padd(l_cup, thumb=(8, 10, 10))), (1.95, 'w', cup, l_cup), (2.35, 'cam', PARK, anim.RELAX, 'io', (-.04, 0, 0)), (3.2, 'cam', PARK, anim.RELAX)]),
        path=path(I))
    return [idle_, swing_a, swing_b, heavy, shove, draw, holster, spr, insp]
