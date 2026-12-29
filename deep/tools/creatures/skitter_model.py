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


def bladder():
    # Keep the flexible sac on a separate projection cage. Rays from its
    # underside must never hit a hard leaf or a finger from the other side.
    p = Part("bladder", .00225, ["amber"])
    p.xf = widen
    p.ball((.004,-.233,.241),(.151,.214,.123),rot(-6),k=.018,mat="amber")
    p.ball((.047,-.163,.215),(.107,.13,.090),k=.047,mat="amber")
    p.ball((-.047,-.287,.229),(.103,.119,.101),k=.046,mat="amber")
    return p


def sac_masks(o,n,w,cav):
    x,y,z = o.T
    # Transmitted light collects at each visible pole and dies away in
    # the thick hem at the attachments. Three curled shadows hang in it.
    rim = nz.smooth(.195,.313,z)*1.1 + nz.smooth(.180,.127,z)*.98
    rim += nz.smooth(-.13,-.03,y)*.52
    brood = np.zeros(len(o),np.float32)
    for u,v,h,k,tilt,bend in ((x-.021,z-.216,.069,.041,-.53,nz.smooth(-.27,-.391,y)),
                             (x+.096,z-.240,.030,.021,.9,nz.smooth(-.27,-.391,y)),
                             (y+.224,z-.211,.059,.036,.55,nz.smooth(.095,.151,np.abs(x)))):
        a = (u*np.cos(tilt)+v*np.sin(tilt))/h
        b = (-u*np.sin(tilt)+v*np.cos(tilt))/k
        arc = np.exp(-((np.hypot(a,b)-.70)/.28)**2)*nz.smooth(.56,-.35,a+b*.34)
        dot = np.exp(-((a+.36)/.48)**2-((b-.32)/.52)**2)
        brood = np.maximum(brood,bend*(.75*arc+.65*dot))
    return dict(glow=np.ones(len(o),np.float32), rim=np.clip(rim,0,1),brood=np.clip(brood,0,1))


def body():
    p = Part("body", .00185, ["flesh", "chitin", "bone", "amber", "eye", "gum"])
    p.xf = widen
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
    # The back slides under the rim of a pipe. The polished groove runs
    # down the centre, with a high, swept lip either side of it. The
    # blade ends are free of the plate underneath, casting a deep shadow.
    for i,(y,z,w,l,rake) in enumerate(((.172,.316,.142,.151,-12),
                                       (.049,.335,.177,.171,-17),
                                       (-.109,.342,.174,.154,-13),
                                       (-.246,.326,.148,.122,4))):
        def edge(q):
            x,y,z = q.T
            aft = -.86 + .43*np.abs(x)**1.4 + .095*np.cos(8*x)
            return np.maximum.reduce((aft-y,y-.57,.085-z+.22*y))
        p.shell((0,y,z),(w,l,.097),rot(rake,0,(-1)**i*4),.007,edge,
                lip=.003,k=.003,mat="chitin",sharp=4)
        for s in (-1,1):
            # Lateral aprons end in a hooked corner above the planted legs.
            v = np.array([(s*w*.67,y+.055,z+.039),(s*w*.90,y-.008,z+.029),
                          (s*w*1.12,y-.072,z+.015),(s*w*1.20,y-.123,z-.023)])
            p.tube(v,[.029,.044,.032,.004],n=14,flat=((0,0,1),.43),
                   k=.006,mat="chitin")
            p.tube(v+np.array([[0,0,0],[s*.031,0,.007],[s*.021,0,.004],[0,0,0]]),
                   [.007,.011,.007,.002],n=12,mat="bone",k=.003)
    for s in (-1,1):
        high = .555 if s>0 else .493
        path = [(s*.029,.205,.353),(s*.041,.130,.409),(s*.054,.040,high-.098),
                (s*.080,-.069,high-.028),(s*.127,-.165 if s>0 else -.133,high)]
        p.tube(path,[.021,.052,.065,.030,.002],n=20,flat=((1,0,0),.41),k=.009,mat="chitin")
        p.tube(np.array(path)+[[0,0,0],[0,0,.030],[0,0,.041],[0,0,.030],[0,0,0]],
               [.005,.012,.011,.007,.0015],n=18,k=.004,mat="bone")
        # The flat cheek of each vane is split from its neighbour by the
        # worn central channel. Outboard, a pale folded edge curls under it.
        p.tube([(s*.060,.096,.371),(s*.082,.038,.421),(s*.119,-.049,high-.078),
                (s*.143,-.136,high-.045)], [.024,.040,.031,.002],
               n=16,flat=((1,0,0),.48),mat="chitin",k=.007)
    # A short second vane supports the main one, followed by a bare run
    # of quiet plate. The snapped stub on the left has a worn buff end.
    for s in (-1,1):
        b = vec(s*.047,-.118,.414)
        hook(p,b,b+vec(s*.053,-.129,.060 if s>0 else .043),
             vec(s*.011,.023,.026),.022,k=.008)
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
        for i in range(2):
            y = -.132-.101*i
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
    # A worn chevron runs off the lip of the head shield and two more
    # marks follow the ridge above each eye. Keep the centre dark.
    groove = y-.255+.52*a
    arch = np.exp(-((groove-.025)/.024)**2)*nz.smooth(.303,.353,z)
    rail = np.exp(-((a-.064-.15*(.21-y))/.021)**2)*nz.smooth(.4,.51,z)
    return dict(glow=np.clip(glow,0,1),blood=blood*.62,band=.57*fan+edge*.75,
                scuff=np.clip(arch+.89*rail,0,1))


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
    return shell.joint("femur", LEG["femur"], .028, .051, .024, .024, 1, .039, 3)


def tibia():
    return shell.joint("tibia", LEG["tibia"], .023, .024, .014, .016, 5, .022, 1)


def tarsus():
    return talon(Part("tarsus", .0012), LEG["tarsus"], .016, .021, serr=2, sleeve=.54, seed=3)


def arm_upper():
    return shell.joint("arm1", .17, .028, .047, .026, .014, 8, .042, 2)


def arm_fore():
    p = shell.joint("arm2", .20, .025, .041, .024, .018, 13, .045, 2)
    # A backward-facing spur on each raised sickle gives the folding limb
    # a counterweight. The buff knife edge stops short of the worn tip.
    p.tube([(.034,0,.171),(.062,0,.139),(.084,0,.073),(.100,0,.022),
            (.094,0,-.021)], [.020,.038,.033,.021,.0025],n=19,
           flat=((0,1,0),.62),k=.005,mat="chitin")
    p.tube([(.055,0,.166),(.093,0,.135),(.110,0,.076),(.114,0,.034),(.095,0,-.020)],
           [.006,.015,.016,.011,.0025],n=17,flat=((0,1,0),.81),k=.004,mat="bone")
    return p


def arm_scythe():
    return shell.blade("arm3", .27, .029, .062, 9)


def relief(p, n, w, size=1.):
    x, y, z = p.T
    phase = y - .055*np.cos(16*x) + .09*(z-.32) + .009*nz.noise(p,.083,11)
    rib = np.exp(-(np.sin(39 * phase) / .28)**2)
    return (.55 * chitin_relief(p, n, w, size) + w["chitin"] * nz.smooth(.278, .34, z)
            * (.0022 * rib + .00018*np.sin(phase*705)*nz.smooth(.045,.142,np.abs(x))))



def armour_masks(o,n,w,cav):
    m = shell.leg_masks(o,n,w,cav)
    x,y,z = o.T
    u = z/z.max()
    # Wear follows the sweeping upper face, broken at the flexible end.
    dorsal = nz.smooth(.01,.047,x) * nz.smooth(.91,.5,u)
    outside = nz.smooth(.15,.83,n[:,0]+np.abs(n[:,1])*.50)
    m["scuff"] = np.clip(dorsal*(.33+.69*outside),0,1)
    return m
