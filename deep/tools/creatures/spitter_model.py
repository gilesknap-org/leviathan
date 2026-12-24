"""Spitter: a host that kept growing. Ribs splayed open round a sac of acid. Sculpt only; forward +Y."""
import numpy as np
from lib import noise as nz
from lib.sdf import Part, vec, unit, rot, spline, frame
from lib.anatomy import hook, segment, talon, eyes, chitin_relief
import skitter_model as S

sm = nz.smooth
A = lambda *a: np.array(a, float)
M = lambda p, s: np.asarray(p, float) * [s, 1, 1]
SHOULDER, ELBOW, WRIST, KNUCK = A(.255, .27, .82), A(.435, .15, .47), A(.405, .335, .145), A(.415, .455, .045)
HIP, KNEE, ANKLE, TOE = A(.165, -.42, .60), A(.315, -.235, .385), A(.285, -.515, .180), A(.30, -.385, .035)
SAC = A(.015, -.115, 1.085)
SPINE = A((0, -.62, .56), (0, -.46, .70), (0, -.22, .80), (0, .06, .875), (0, .28, .865), (0, .44, .79), (0, .58, .745))
MATS = ["flesh", "chitin", "bone", "gum", "amber", "eye", "cloth", "skin", "tooth"]


def body():
    p = Part("body", .0040, ["flesh", "chitin", "bone", "gum", "skin", "cloth", "hide"])
    p.ball((0, .13, .665), (.265, .33, .245), rot(-6), k=.05, mat="flesh")
    p.ball((0, -.19, .60), (.245, .31, .235), k=.08, mat="flesh")
    p.ball((.04, -.14, .47), (.19, .24, .15), k=.07, mat="flesh")
    p.ball((0, -.46, .60), (.17, .15, .14), k=.07, mat="flesh")
    p.tube(SPINE, [.03, .09, .12, .135, .13, .115, .09], n=30, k=.05, mat="flesh")
    # Neck, sunk between the shoulders.
    p.tube([(0, .28, .76), (0, .44, .70), (0, .58, .68)], [.17, .135, .105], k=.06, mat="flesh")
    for s in (-1, 1):
        sh, el = M(SHOULDER, s), M(ELBOW, s)
        p.ball(sh + [0, 0, .01], (.125, .13, .13), k=.06, mat="flesh")
        p.tube([sh, sh * .55 + el * .45 + [s * .018, .012, 0], el, el * .8 + M(WRIST, s) * .2], [.098, .098, .062, .040], k=.05, mat="flesh")
        # Ropes of muscle over the shoulder and down the arm.
        for a, b, c, r in ((( .10, .24, .945), (.27, .30, .935), (.40, .24, .62), .034), ((.09, .06, .93), (.27, .14, .88), (.43, .13, .60), .034), ((.13, .42, .72), (.28, .38, .74), (.41, .23, .56), .028),
                           ((.10, -.10, .86), (.24, .04, .76), (.38, .12, .62), .026)):
            p.tube([M(a, s), M(b, s), M(c, s), el], [r * .5, r, r * .8, r * .4], n=18, k=.022, mat="flesh")
        h, k = M(HIP, s), M(KNEE, s)
        p.ball(h, (.115, .13, .125), k=.06, mat="flesh")
        p.tube([h, h * .5 + k * .5 + [s * .01, .0, .012], k, k * .8 + M(ANKLE, s) * .2], [.105, .090, .056, .034], k=.05, mat="flesh")
        p.tube([M((.10, -.36, .74), s), M((.23, -.33, .63), s), M((.31, -.25, .46), s)], [.02, .034, .014], k=.02, mat="flesh")
        # Swags of loose belly skin.
        for i, y in enumerate((-.33, -.20, -.07, .07)):
            p.tube([M((.235, y, .66), s), M((.225, y + .015, .53), s), M((.13, y + .02, .39 + .015 * i), s), (0, y + .02, .36 + .012 * i)], [.007, .017, .016, .012], n=18, k=.028, mat="flesh")
    # Hide has closed over most of it; the raw places are where it split.
    p.paint(lambda x: sm(.26, .12, nz.fbm(x, .15, 4, .55, 12) + .10 * sm(.12, .0, np.abs(x[:, 2] - .74))), "hide")
    # The cup the sac grows from; raw and wet once it has burst.
    p.tube([(-.21, .10, .93), (-.27, -.10, .95), (-.20, -.32, .90), (0, -.42, .84), (.22, -.32, .90), (.28, -.10, .95), (.21, .10, .93), (0, .20, .95), (-.21, .10, .93)], [.055] * 2, n=50, k=.05, mat="flesh")
    p.cut("ball", SAC, (.255, .315, .27), k=.03, mat="gum")
    for a in np.arange(0, 360, 30):
        c, q = np.cos(np.radians(a)), np.sin(np.radians(a))
        b = SAC + [c * .245, q * .305, -.115]
        p.tube([b + [c * .05, q * .05, -.05], b + [0, 0, .035], b + [-c * .012, -q * .012, .085 + .03 * np.sin(a)]], [.028, .017, .004], k=.02, mat="flesh")
    # Vertebrae standing proud along the neck and the rump.
    for i, t in enumerate((.03, .11, .19, .735, .80, .865, .93)):
        q = spline(SPINE, 101)
        j = int(t * 100)
        c, tan = q[j], unit(q[min(j + 1, 100)] - q[max(j - 1, 0)])
        up = unit(np.cross([1, 0, 0], tan))
        r = np.interp(t, [0, .2, .5, .8, 1], [.05, .11, .135, .12, .09])
        l = (.05, .07, .085, .15, .135, .11, .075)[i]
        b = c + up * r * .92
        p.ball(b - up * .012, (.030, .026, .026), k=.018, mat="chitin")
        hook(p, b, b + up * l * .8 - tan * l * .62 * (1 if t > .4 else -1), up * l * .16 + tan * l * .1 * (1 if t > .4 else -1), l * .15, k=.010)
    # Armour: shoulder pauldrons, haunch plates, collar.
    for s in (-1, 1):
        for c, n, up, r, kz, sd in (((.262, .27, .86), (.62, .12, .78), (0, -1, 0), (.150, .175, .115), .12, 1), ((.335, .235, .74), (.93, .10, .30), (0, -.3, -1), (.120, .130, .085), .24, 4),
                                    ((.190, -.42, .67), (.62, -.35, .70), (0, -1, -.4), (.125, .140, .095), .20, 7), ((.265, -.34, .56), (.92, .05, .38), (0, .2, -1), (.095, .110, .070), .30, 9)):
            R = frame(unit(M(n, s)), M(up, s))
            R = R[:, [1, 0, 2]] * [1, 1, 1]
            if np.linalg.det(R) < 0:
                R[:, 0] *= -1

            def keep(q, kz=kz, sd=sd):
                w = nz.noise(q + sd, .3, 5) * .11 + nz.noise(q + sd, .1, 6) * .05
                return kz - q[:, 2] + w + .10 * np.abs(np.sin(q[:, 0] * 6 + sd))
            p.shell(M(c, s) - R[:, 2] * r[2] * .55, r, R, .0135, keep, lip=.006, k=.005, mat="chitin", sharp=3)
        for c, d, l in (((.300, .30, .965), (.55, -.25, .80), .20), ((.355, .21, .905), (.80, -.35, .55), .155), ((.390, .26, .80), (.92, -.20, .30), .115), ((.235, -.46, .775), (.60, -.60, .55), .125), ((.30, -.38, .67), (.85, -.45, .2), .085)):
            b = M(c, s)
            hook(p, b, b + M(unit(d), s) * l, vec(0, l * .10, l * .16), l * .135, k=.012)
    # What is left of the miner: a drowned arm and a rag of orange round the haunch.
    p.tube([(-.20, .02, .50), (-.265, .06, .43), (-.245, .12, .335)], [.040, .030, .020], k=.02, mat="skin")
    p.ball((-.240, .135, .305), (.018, .030, .034), k=.012, mat="skin")
    for i in range(4):
        b = vec(-.240 + .004 * i, .118 + .013 * i, .285)
        p.tube([b, b + vec(-.004, .008, -.035), b + vec(.010, .010, -.062)], [.0085, .0078, .0055], k=.004, mat="skin")

    def rag(x):
        d = sm(.030, .010, np.abs(x[:, 1] + .46 + .35 * (x[:, 2] - .6) + .10 * np.abs(x[:, 0]) + .05 * nz.fbm(x, .09, 4, .6, 4)) - .035)
        return d * sm(-.02, .03, nz.fbm(x, .10, 4, .6, 9) + .12) * sm(.72, .66, x[:, 2] - .2 * x[:, 0])
    p.paint(rag, "cloth")
    return p


def body_masks(o, n, w, cav):
    X, Y, Z = o.T
    cup = np.exp(-np.maximum(np.linalg.norm((o - SAC.astype(np.float32)) / [1, 1.2, 1], axis=1) - .25, 0) / .06)
    return dict(blood=np.clip(.55 * w["bone"] * (nz.noise(o, .05, 3) > -.1) + .55 * w["cloth"] + .5 * cup * (1 - w["chitin"]), 0, 1), grime=.5 + .3 * sm(.5, .3, Z), glow=0)


def body_relief(p, n, w):
    d = chitin_relief(p, n, w, 1.7)
    d += (w["skin"] + w["hide"]) * (nz.fbm(p, .06, 4, seed=8) * .007 - nz.ridged(p * [1, 1, .6], .075, 3, seed=5) ** 4 * .008)
    return d + w["cloth"] * (.004 + nz.fbm(p, .03, 3, seed=2) * .004)


def sac_relief(p, n, w):
    d = w["ambersac"] * (nz.fbm(p, .14, 3, seed=4) * .012 + nz.ridged(p, .16, 2, seed=2) ** 7 * .007)
    return d + chitin_relief(p, n, {"flesh": w["flesh"]}, 1.3)


def ribs():
    """His ribcage, opened like a hand to hold the sac."""
    p = Part("ribs", .0030, ["bone", "flesh", "chitin"])
    rng = np.random.default_rng(3)
    for i, (y, wd, h) in enumerate(((.165, .235, .36), (.055, .300, .47), (-.065, .325, .53), (-.185, .315, .49), (-.30, .265, .39))):
        for s in (-1, 1):
            j = rng.normal(0, .014, 4)
            z0 = .905 - .10 * abs(y + .05)
            broken = (i, s) in ((3, 1),)
            pts = [(s * .10, y, z0 - .02), (s * (wd * .82), y + j[0] * .5, z0 + .015), (s * (wd * 1.06), y - .015 + j[0], z0 + h * .42 + j[1]),
                   (s * wd * .86, y - .035 + j[2], z0 + h * .80), (s * wd * .42, y - .05 + j[3], z0 + h * 1.12 + j[1])]
            if broken:
                pts = pts[:3] + [(s * wd * 1.0, y - .03, z0 + h * .60)]
            r = [.026, .027, .021, .015, .003] if not broken else [.026, .027, .021, .014]
            p.tube(pts, r, n=34, flat=((0, 1, 0), .8) if False else None, k=.004, mat="bone", bump=(.0025, .04, i))
            # Gristle climbing the lower third.
            p.tube(pts[:2] + [tuple(np.array(pts[1]) * .72 + np.array(pts[2]) * .28)], [.042, .038, .012], n=14, k=.012, mat="flesh", bump=(.006, .04, i + 3))
            q = np.array(pts[1]) * .3 + np.array(pts[2]) * .7
            if i in (1, 2, 3):
                hook(p, q, q + [s * .055, -.02, .045], vec(s * .004, 0, .012), .0095, root=None, k=.006)
    return p


def ribs_masks(o, n, w, cav):
    return dict(blood=np.clip(.9 * sm(1.10, .96, o[:, 2]) + .25 * (nz.fbm(o, .06, 3, seed=2) > .12), 0, 1))


def sac():
    p = Part("sac", .0042, ["ambersac", "flesh"])
    p.ball(SAC, (.272, .325, .275), rot(4, 5, 0), k=.02, mat="ambersac")
    for c, r in (((-.13, .055, 1.17), (.16, .17, .165)), ((.14, -.02, 1.20), (.155, .18, .17)), ((-.07, -.24, 1.20), (.18, .17, .17)), ((.13, -.27, 1.10), (.15, .15, .15)), ((.02, .03, 1.27), (.14, .15, .13)), ((-.18, -.12, 1.06), (.13, .17, .15))):
        p.ball(c, r, k=.035, mat="ambersac")
    # Tight cords of flesh across the skin.
    rng = np.random.default_rng(8)
    for a in np.arange(10, 370, 45):
        c, q = np.cos(np.radians(a)), np.sin(np.radians(a))
        l = .35 + .5 * rng.random()
        pts = []
        for t in np.linspace(-.42, l, 6):
            th = a + 24 * t + rng.normal(0, 5)
            c, q = np.cos(np.radians(th)), np.sin(np.radians(th))
            f = np.sqrt(max(.02, 1 - t * t))
            pts.append(SAC + [c * .285 * f, q * .338 * f, t * .305])
        p.tube(pts, [.024, .015, .009, .003], n=26, k=.022, mat="flesh")
    return p


def sac_masks(o, n, w, cav):
    d = np.linalg.norm((o - SAC.astype(np.float32)) / [.30, .35, .31], axis=1)
    return dict(glow=w["ambersac"] * (.35 + .65 * sm(.90, 1.10, o[:, 2])) * (1 - .35 * sm(1.28, 1.42, o[:, 2])), blood=.55 * sm(.95, .86, o[:, 2]))


HEAD_AT = A(0, .58, .72)
JAW = A(.082, .655, .665)


def head():
    p = Part("head", .0026, ["flesh", "chitin", "bone", "gum", "amber", "eye", "tooth", "hide"])
    p.tube([(0, .42, .70), (0, .55, .70), (0, .66, .69)], [.115, .115, .098], k=.03, mat="flesh")
    p.ball((0, .63, .735), (.118, .15, .075), rot(-10), k=.04, mat="flesh")
    p.paint(lambda x: sm(.30, .16, nz.fbm(x, .10, 4, .55, 15) + .12 * sm(.66, .74, x[:, 1])) * (1 - pouch(x)), "hide")
    # Mouth: a wet funnel behind the jaws.
    p.ball((0, .735, .655), (.092, .075, .080), k=.03, mat="gum")
    p.cut("tube", [(0, .84, .650), (0, .70, .655), (0, .56, .66)], [.078, .052, .030], n=12, k=.015, mat="gum")
    for r, l, n_, y in ((.066, .034, 13, .782), (.048, .024, 9, .735)):
        for a in np.arange(0, 360, 360 / n_):
            c, q = np.cos(np.radians(a)), np.sin(np.radians(a))
            b = vec(r * c, y, .653 + r * q)
            hook(p, b, b + vec(-l * .8 * c, l * .45, -l * .8 * q), vec(l * .1 * c, l * .25, l * .1 * q), l * .19, root=None, k=.004, n=8, mat="tooth")
    # Brow shield, swept into horns.
    def shield(q):
        w = nz.noise(q, .3, 3) * .07 + nz.noise(q, .1, 6) * .035
        return np.maximum(np.maximum(.10 - q[:, 2] + w + .05 * np.cos(q[:, 1] * 9), -.88 + .35 * np.abs(q[:, 0]) - q[:, 1] + w), q[:, 1] - .93 + .30 * np.abs(q[:, 0]) ** 2)
    p.shell((0, .615, .715), (.142, .185, .108), rot(-13), .0125, shield, lip=.006, k=.005, mat="chitin", sharp=3)
    for s in (-1, 1):
        p.tube([(s * .03, .48, .835), (s * .055, .60, .822), (s * .070, .70, .778), (s * .052, .775, .728)], [.010, .021, .019, .007], n=20, k=.024, mat="chitin")
        hook(p, (s * .098, .555, .79), (s * .205, .405, .905), (s * .030, -.012, -.028), .029, k=.014, n=20)
        hook(p, (s * .122, .60, .735), (s * .215, .505, .765), (s * .018, .012, -.018), .020, k=.012)
        hook(p, (s * .110, .665, .715), (s * .165, .625, .745), (s * .008, .010, -.006), .012, k=.010)
        # Cheek muscle to the jaw.
        p.tube([(s * .095, .56, .72), (s * .118, .63, .69), (s * .095, .70, .66)], [.030, .036, .028], k=.02, mat="flesh")
    p.tube([(0, .46, .845), (0, .60, .842), (0, .72, .795), (0, .79, .742)], [.006, .017, .016, .006], n=18, k=.024, mat="chitin")
    sp = []
    for s in (-1, 1):
        for x, y, z, r in ((.046, .772, .747, .0165), (.074, .742, .752, .0130), (.028, .787, .757, .0100), (.064, .764, .724, .0105), (.092, .715, .742, .0092), (.044, .785, .724, .0080), (.082, .738, .727, .0076)):
            sp.append(((s * x, y, z), r * (1.08 if s < 0 else .94), (s * (.3 + 4 * x), 1, .3)))
    eyes(p, sp)
    # Gular pouch.
    p.ball((0, .545, .535), (.128, .150, .125), k=.035, mat="flesh")
    p.ball((.045, .60, .505), (.075, .085, .080), k=.03, mat="flesh")
    p.ball((-.05, .56, .49), (.075, .09, .075), k=.03, mat="flesh")
    p.paint(lambda x: pouch(x) * sm(.10, .30, nz.fbm(x, .06, 4, .55, 7) + .30), "amber")
    for i, a in enumerate((-60, -30, 0, 30, 60)):
        q = np.radians(a)
        p.tube([(np.sin(q) * .115, .66, .60), (np.sin(q) * .150, .60, .50 - .03 * np.cos(q)), (np.sin(q) * .125, .50, .44 + .02 * abs(np.sin(q))), (np.sin(q) * .10, .40, .52)], [.006, .010, .009, .005], n=20, k=.016, mat="flesh")
    return p


def pouch(x):
    """1 on the throat pouch."""
    d = np.linalg.norm((x - np.array([0, .555, .525], np.float32)) / np.array([.165, .185, .150], np.float32), axis=1)
    return sm(1.12, .82, d) * sm(.63, .56, x[:, 2])


def head_masks(o, n, w, cav):
    return dict(glow=np.clip(w["eye"] + .75 * w["amber"], 0, 1), blood=.5 * w["tooth"] + .35 * w["gum"] * (nz.noise(o, .03, 2) > 0) + .4 * w["bone"] * (nz.noise(o, .05, 4) > .1), grime=.2)


def nozzle():
    """The siphon that throws the acid, along +Z."""
    p = Part("nozzle", .0018, ["gum", "flesh", "bone"])
    p.tube([(0, 0, -.06), (0, 0, .02), (.004, 0, .085), (0, 0, .125)], [.034, .028, .022, .027], n=16, k=.004, mat="gum", bump=(.003, .02))
    for z in (-.02, .005, .03, .055, .08):
        p.tube([(np.cos(t) * (.029 - .08 * abs(z)), np.sin(t) * (.029 - .08 * abs(z)), z) for t in np.linspace(0, 2 * np.pi, 13)], [.0055] * 2, n=25, k=.007, mat="gum")
    p.cut("tube", [(0, 0, .06), (0, 0, .15)], [.008, .021], curve=False, k=.004, mat="gum")
    for a in np.arange(0, 360, 60):
        c, q = np.cos(np.radians(a)), np.sin(np.radians(a))
        hook(p, (c * .024, q * .024, .112), (c * .014, q * .014, .152), (c * .008, q * .008, .003), .0055, root=None, k=.003, n=8)
    return p


LF, LS = float(np.linalg.norm(WRIST - ELBOW)), float(np.linalg.norm(ANKLE - KNEE))
LH, LT = float(np.linalg.norm(KNUCK - WRIST)), float(np.linalg.norm(TOE - ANKLE))


def forearm():
    return segment(Part("fore", .0026), LF, .074, .116, .070, bow=.040, crest=4, spike=.105, seed=31, knee=1.12, flat=.78)


def fist():
    """Knuckle pad with three stabbing claws. Along +Z from the wrist, back of the hand +X; the ground is on -X."""
    p = Part("fist", .0024, ["flesh", "chitin", "bone"])
    p.tube([(0, 0, -.02), (.004, 0, .07), (-.006, 0, LH + .01)], [.070, .076, .060], flat=((1, 0, 0), .80), k=.01, mat="flesh")
    p.tube([(.024, 0, -.03), (.034, 0, .05), (.020, 0, LH)], [.060, .071, .050], flat=((1, 0, 0), .62), k=.006, mat="chitin", bump=(.007, .06, 2), sharp=3)
    for y, l, a in ((-.060, .255, -20), (.0, .310, 0), (.060, .255, 20)):
        d = A(.545, .84 * np.sin(np.radians(a)), .84 * np.cos(np.radians(a)))
        b = A(.004, y * .8, LH - .02)
        p.ball(b + [.010, 0, 0], (.030, .025, .034), k=.012, mat="chitin")
        hook(p, b, b + d * l, (.066, 0, -.042), .031, k=.010, flat=.72, n=18)
    hook(p, (-.012, .058, .02), (-.034, .125, .085), (.024, .010, 0), .017, k=.010)
    return p


def shin():
    return segment(Part("shin", .0024), LS, .056, .062, .040, bow=-.020, crest=3, spike=.050, seed=41, knee=1.2)


def foot():
    p = Part("foot", .0022, ["flesh", "chitin", "bone"])
    p.tube([(0, 0, -.015), (.004, 0, LT * .5), (-.004, 0, LT)], [.043, .045, .038], flat=((1, 0, 0), .8), k=.01, mat="flesh")
    p.tube([(.016, 0, -.02), (.024, 0, LT * .5), (.014, 0, LT)], [.038, .044, .034], flat=((1, 0, 0), .62), k=.005, mat="chitin", bump=(.005, .05, 7), sharp=3)
    for y, l, a in ((-.036, .165, -24), (.004, .20, 2), (.040, .150, 26)):
        d = A(.67, .74 * np.sin(np.radians(a)), .74 * np.cos(np.radians(a)))
        b = A(.0, y * .8, LT - .01)
        p.ball(b + [.006, 0, 0], (.021, .019, .024), k=.010, mat="chitin")
        hook(p, b, b + d * l, (.030, 0, -.034), .021, k=.008, flat=.75, n=16)
    hook(p, (-.010, 0, .0), (-.055, 0, -.060), (-.004, 0, -.014), .015, k=.008)
    return p


def limb_masks(o, n, w, cav):
    return dict(blood=.5 * w["bone"] * (nz.fbm(o, .05, 3, seed=4) > 0), grime=.4)


def big_relief(p, n, w):
    return chitin_relief(p, n, w, 1.1)
