"""Skitter: sculpt. Forward is +Y, right is +X, feet at z = 0."""
import numpy as np
from lib import noise as nz
from lib.sdf import Part, vec, rot, unit, frame
from lib.anatomy import hook, talon, eyes, chitin_relief
from lib import shell

LEG = dict(femur=.30, tibia=.27, tarsus=.25)


def widen(v):
    """Tick, not spider: broaden everything behind the face."""
    k = 1 + .20 * nz.smooth(.30, .16, v[:, 1])
    return v * np.stack([k, k * 0 + 1, k * 0 + 1], 1)


def body():
    p = Part("body", .00185, ["flesh", "chitin", "bone", "amber", "eye", "gum"])
    p.xf = widen
    # Belly sac, slung low and swollen to one side.
    p.ball((.004, -.225, .240), (.150, .205, .118), rot(9), k=.02, mat="amber")
    p.ball((.055, -.15, .212), (.105, .12, .09), k=.05, mat="amber")
    p.ball((-.062, -.28, .222), (.095, .11, .092), k=.045, mat="amber")
    p.ball((.02, -.385, .285), (.066, .075, .058), k=.05, mat="amber")
    # Raw thorax.
    p.ball((0, .10, .262), (.112, .19, .078), rot(-4), k=.05, mat="flesh")
    p.ball((0, -.03, .30), (.10, .13, .07), k=.05, mat="flesh")
    for s in (-1, 1):
        # Muscle knots where the legs seat.
        for y, z in ((.205, .245), (.095, .245), (-.02, .25)):
            p.ball((s * .098, y, z), (.052, .044, .042), k=.025, mat="flesh")
            p.tube([(s * .03, y * .9 + .01, .20), (s * .07, y, .205), (s * .118, y, .235)], [.016, .02, .014], k=.014, mat="flesh")
        # Flesh straps gripping the sac.
        for y0, y1, z1 in ((-.05, -.17, .20), (-.02, -.29, .275)):
            p.tube([(s * .09, y0, .27), (s * .150, (y0 + y1) / 2 - .02, .262), (s * .148, y1, z1), (s * .10, y1 - .07, z1 - .055)],
                   [.026, .017, .011, .003], n=16, k=.016, mat="flesh")
    p.tube([(0, .24, .195), (0, .10, .182), (0, -.06, .178), (.02, -.17, .155)], [.03, .034, .022, .006], k=.03, mat="flesh")
    # Amber weeping through: a throat blister and a cluster on one shoulder.
    p.ball((.012, .262, .192), (.042, .045, .034), k=.014, mat="amber")
    p.ball((-.018, .215, .178), (.03, .034, .026), k=.012, mat="amber")
    # Neck and mouth socket.
    p.ball((0, .275, .262), (.075, .085, .062), k=.035, mat="flesh")
    p.ball((0, .345, .252), (.058, .055, .05), k=.02, mat="gum")
    p.cut("ball", (0, .40, .247), (.036, .075, .03), k=.012, mat="gum")
    for a in np.arange(0, 360, 36):
        c, s_ = np.cos(np.radians(a)), np.sin(np.radians(a))
        b = vec(.036 * c, .386, .249 + .032 * s_)
        hook(p, b, b + vec(-.02 * c, .012, -.017 * s_), vec(.004 * c, .008, .004 * s_), .0052, root=None, k=.003, n=8)
    # Tail plates, back to front so each front plate overlaps the next.
    for y, z, rx, rz, w, l, t in ((-.425, .345, -40, 7, .080, .085, .009), (-.355, .372, -28, -4, .116, .095, .0095),
                                  (-.272, .392, -16, 5, .146, .105, .010), (-.180, .400, -8, -3, .160, .110, .0105), (-.085, .392, 0, 2, .150, .105, .0105)):
        R = rot(rx, 0, rz)

        def keep(q, w=w):
            wob = nz.noise(q, .32, 5) * .10 + nz.noise(q, .11, 6) * .045
            back = -.62 + .22 * np.abs(q[:, 0]) - wob - .10 * np.abs(np.sin(q[:, 0] * 7))
            return np.maximum(np.maximum(-.02 - q[:, 2] + wob, back - q[:, 1]), q[:, 1] - .7)
        c = vec(0, y, z - .100)
        p.shell(c, (w * 1.02, l * 1.35, .104), R, t, keep, lip=.004, k=.003, mat="chitin", sharp=3)
        top = c + R @ vec(0, -.02, .106)
        p.tube([top + R @ vec(0, .055, -.008), top + R @ vec(0, -.02, .004), top + R @ vec(0, -.085, -.004)], [.006, .014, .003], k=.014, mat="chitin")
    # Thorax shield: broad, notched, sweeping into a hood over the face.
    def shield(q):
        ax = np.abs(q[:, 0])
        wob = nz.noise(q, .30, 9) * .07 + nz.noise(q, .10, 12) * .03
        scallop = .06 * np.cos(q[:, 1] * 9.5)
        return np.maximum(np.maximum(.16 - q[:, 2] + scallop + wob, -.86 + .30 * ax - q[:, 1] + wob),
                          q[:, 1] - .97 + .35 * ax ** 2)
    p.shell((0, .125, .262), (.150, .235, .108), rot(-9), .0115, shield, lip=.0045, k=.006, mat="chitin", sharp=3)
    # Brow ridges and central keel.
    for s in (-1, 1):
        p.tube([(s * .028, .03, .372), (s * .052, .16, .352), (s * .062, .27, .312), (s * .048, .352, .275)],
               [.008, .017, .016, .005], n=18, k=.02, mat="chitin")
        p.tube([(s * .10, .02, .338), (s * .122, .13, .318), (s * .105, .245, .285)], [.004, .011, .005], n=14, k=.016, mat="chitin")
    p.tube([(0, -.05, .366), (0, .06, .384), (0, .17, .366), (0, .30, .312)], [.004, .013, .012, .004], n=16, k=.018, mat="chitin")
    for x, y, z, r in ((-.094, .075, .345, .030), (-.112, .030, .325, .022), (-.080, .025, .360, .017), (.104, -.03, .338, .019)):
        p.ball((x, y, z), r * 1.25, k=.008, mat="chitin")
        p.ball((x * 1.06, y, z + r * .35), r, k=.004, mat="amber", sharp=4)
    # Back hooks: two uneven rows, plus a broken one.
    for x, y, z, l, r, sd in ((.052, .135, .358, .125, .0165, 1), (-.052, .125, .360, .105, .0155, -1), (.05, .035, .372, .15, .0175, 1),
                              (-.05, .03, .374, .165, .0185, -1), (.042, -.115, .388, .115, .015, 1), (-.044, -.125, .388, .135, .016, -1),
                              (.03, -.215, .396, .080, .012, 1), (-.034, -.23, .394, .10, .0125, -1), (.012, -.32, .376, .065, .010, 1)):
        b = vec(x, y, z)
        hook(p, b, b + vec(sd * l * .33, -l * .78, l * .62), vec(sd * l * .04, l * .10, l * .20), r, k=.009)
    # Side thorns on the shield rim.
    for s in (-1, 1):
        for y, l in ((.215, .05), (.12, .062), (.02, .055)):
            b = vec(s * .145, y, .288)
            hook(p, b, b + vec(s * l * .8, -l * .55, l * .05), vec(s * l * .1, l * .16, l * .05), l * .19, k=.007)
    # Deep carina between the two fans of adductor muscle. Paired armour
    # ridges run down onto the cheeks. Counter-sunk vents behind each ridge.
    p.cut("tube", [(0, -.015, .388), (0, .085, .396), (0, .22, .362), (0, .319, .319)],
          [.006, .007, .005, .003], k=.003, mat="chitin", n=15)
    for s in (-1, 1):
        for i in range(3):
            y = .202 - .075*i
            p.tube([(s*.031, y+.027, .360+.009*i), (s*.084, y, .346+.009*i),
                    (s*.122, y-.031, .327+.005*i), (s*.145, y-.07, .291)],
                   [.004, .013, .012, .002], k=.008, mat="chitin", n=14)
            p.cut("ball", (s*.118, y-.046, .319+.005*i), (.017,.009,.008), rot(-22, s*35, -s*27),
                  k=.003, mat="flesh")
        p.tube([(s*.018, .238, .344), (s*.035, .309, .331), (s*.063, .339, .319),
                (s*.093,.316,.301), (s*.113,.27,.272)], [.008,.017,.014,.011,.004],
               k=.009, mat="chitin", n=18)
        # The branchial arches carry the weight of the sac.
        for i in range(3):
            y = -.14-.076*i
            r = .152 - .008*(i-1)**2
            p.tube([(s*.119,y+.035,.339), (s*r,y,.277), (s*r,y-.025,.230),
                    (s*(r-.036),y-.057,.166), (s*.035,y-.082,.137)],
                   [.016,.012,.010,.007,.0015], k=.006, mat="flesh", n=18)
    # Eyes: uneven beads under the hood.
    sp = []
    for s in (-1, 1):
        for x, y, z, r in ((.052, .356, .302, .0155), (.081, .339, .297, .0098), (.026, .367, .308, .0073), (.064, .347, .281, .0075),
                           (.084, .314, .290, .0062), (.041, .366, .281, .0052)):
            j = s * .0015
            sp.append(((s * x + j, y + j, z + j * 2), r * (1.1 if s > 0 else .95), (s * (.35 + x * 5), 1, .35)))
    eyes(p, sp)
    # Feelers under the mouth.
    for s in (-1, 1):
        p.tube([(s * .03, .335, .212), (s * .042, .385, .185), (s * .036, .425, .182), (s * .022, .45, .196)], [.012, .010, .007, .002], n=14, k=.01, mat="flesh")
    return p


def body_masks(o, n, w, cav):
    y, z = o[:, 1], o[:, 2]
    # A dark limbus protects each light organ. Leave a brighter ring around
    # the slit facing forwards beneath the brow.
    facing = n[:, 1] * .87 + .42 * n[:, 0] * np.sign(o[:, 0]) + n[:, 2] * .25
    pupil = np.exp(-((np.abs(n[:, 0])-.42)/.145)**2 - ((n[:, 2]-.25)/.47)**2)
    eye = nz.smooth(.18, .63, facing) * (1. - .94 * pupil)
    glow = w["amber"] * (.25 + .75 * nz.smooth(.33, .20, z)) + w["eye"] * (.055 + eye)
    blood = w["bone"] * .25 + w["gum"] * .15 + .75 * nz.smooth(.27, .36, y) * nz.smooth(.30, .22, z) * (1 - w["eye"])
    a = np.abs(o[:, 0])
    growth = y - .055 * np.cos(16 * a) + .09 * (z - .32)
    fan = np.exp(-(np.sin(39 * growth) / .27)**2) * nz.smooth(.27, .35, z)
    edge = nz.smooth(.12, .166, a) * nz.smooth(.39,.32,z)
    return dict(glow=np.clip(glow, 0, 1), blood=blood*.62, band=.57*fan + edge*.75)


def mandible():
    """Right half of the snout: outer armour, wet inside, two ranks of teeth. Hinge at the origin."""
    p = Part("jaw", .00105, ["chitin", "gum", "bone", "flesh"])
    c = [(.006, -.012, .004), (.034, .045, .004), (.036, .105, -.004), (.018, .158, -.016), (-.010, .205, -.028)]
    p.ball((.006, .0, .002), (.026, .03, .034), k=.01, mat="flesh")
    p.tube(c, [.031, .040, .036, .023, .006], n=20, flat=((1, 0, 0), .62), k=.008, mat="chitin", bump=(.0025, .03, 4))
    p.cut("tube", [(a[0] - .030, a[1], a[2]) for a in c], [.026, .030, .026, .018, .006], n=20, k=.005, mat="gum")
    p.tube([(a[0] + .018, a[1], a[2] + .006) for a in c[:4]], [.006, .010, .008, .003], n=14, k=.008, mat="chitin")
    # The outer half is a bare bone blade, splitting out of the armour.
    p.paint(lambda x: nz.smooth(.070, .098, x[:, 1] + .5 * x[:, 0] + .012 * nz.noise(x, .02, 3) + .35 * np.abs(x[:, 2])) * nz.smooth(-.014, .004, x[:, 0] - .036 + .22 * np.maximum(x[:, 1], 0)), "bone")
    for row, (dz, l0) in enumerate(((.021, .030), (-.021, .036))):
        for i, t in enumerate(np.linspace(.16, .86, 7)):
            q = np.array([np.interp(t, [0, .27, .57, .84, 1], [a[j] for a in c]) for j in range(3)])
            f = np.interp(t, [0, .5, 1], [.9, 1.0, .45])
            l = l0 * f * (1.25 if (i + row) % 3 == 1 else .85)
            b = q + vec(-.007, 0, dz * f)
            hook(p, b, b + vec(-l * .92, l * .22, -dz * .30), vec(-l * .05, -l * .20, 0), l * .17, root=None, k=.003, n=9)
    # Two enamel ribs grow through the shell. Flute the cheek between them.
    for side in (-1, 1):
        pts = [(x+.014, y, z + side*h) for (x,y,z),h in zip(c[1:], (.026,.024,.014,.002))]
        p.tube(pts, [.003,.006,.004,.001], k=.003, n=14, mat="bone")
    p.cut("tube", [(x+.027,y,z+.006) for x,y,z in c[1:4]], [.002,.004,.0015],
          mat="chitin", k=.002, n=12)
    # Fang.
    hook(p, (-.002, .180, -.022), (-.046, .222, -.034), (.012, .012, -.002), .0095, k=.004)
    for t, l in ((.3, .026), (.52, .03), (.72, .02)):
        q = np.array([np.interp(t, [0, .27, .57, .84, 1], [a[j] for a in c]) for j in range(3)])
        b = q + vec(.02, 0, .010)
        hook(p, b, b + vec(l * .75, -l * .6, l * .35), vec(l * .1, l * .15, 0), l * .22, k=.004, n=9)
    return p


def jaw_masks(o, n, w, cav):
    return dict(blood=.05 * w["bone"] + .44 * w["gum"] + .13 * nz.smooth(.13, .03, o[:, 1]))


def coxa():
    p = Part("coxa", .0016)
    p.tube([(0, 0, -.02), (0, 0, .03), (.002, 0, .062)], [.030, .032, .024], k=.004, mat="flesh")
    p.tube([(.010, 0, -.006), (.012, 0, .03), (.008, 0, .054)], [.027, .031, .025], flat=((0, 1, 0), .85), k=.004, mat="chitin", bump=(.004, .03), sharp=3)
    return p


def femur():
    return shell.joint("femur", LEG["femur"], .029, .040, .025, .024, 1, .034, 3)


def tibia():
    return shell.joint("tibia", LEG["tibia"], .028, .030, .019, .016, 5, .028, 2)


def tarsus():
    return talon(Part("tarsus", .0012), LEG["tarsus"], .0225, .020, seed=3)


def arm_upper():
    return shell.joint("arm1", .17, .027, .037, .027, .014, 8, .026, 2)


def arm_fore():
    return shell.joint("arm2", .20, .027, .037, .026, .018, 13, .040, 3)


def arm_scythe():
    return shell.blade("arm3", .27, .029, .062, 9)


def relief(p, n, w, size=1.):
    x, y, z = p.T
    phase = y - .055 * np.cos(16 * x) + .09 * (z - .32)
    rib = np.exp(-(np.sin(39 * phase) / .28)**2)
    return (.55 * chitin_relief(p, n, w, size) + w["chitin"] * nz.smooth(.278, .34, z)
            * (.0034 * rib + .00057 * np.sin(phase * 780)))
