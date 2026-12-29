"""Host: a dead miner and what is wearing him. Sculpt only."""
import numpy as np
from lib import noise as nz
from lib.sdf import Part, vec, unit, rot, spline, frame
from lib.anatomy import hook, segment, talon, eyes, chitin_relief
import human as U
import basemesh as B
from lib import shell
import miner
from human import A, M, sm

MATS = ["cloth", "navy", "strip", "leather", "metal", "skin", "flesh", "bone", "gum"]
MATS_B = ["skin", "hair", "flesh", "chitin", "bone", "gum", "amber", "eye", "tooth", "eyeball", "shellhat", "metal", "glass", "leather"]

# Tears in the suit. The right sleeve is gone above the elbow, the left at the forearm.
CHEST = U.blob((-.074, .110, 1.265), (.064, .10, .078), .030, .055, 1)
BACK = U.blob((0, -.15, 1.36), (.105, .11, .19), .024, .06, 5)
KNEE_T = U.blob((-.115, .08, .50), (.060, .075, .075), .022, .05, 8)
THIGH = U.blob((.150, .05, .74), (.045, .08, .085), .022, .05, 11)
HIPT = U.blob((-.15, -.07, .93), (.05, .06, .04), .018, .05, 14)


def right_sleeve(p):
    t = U.along(p, U.SHOULDER, U.UPPER)
    return np.where(p[:, 0] > .17, t - .135 + .030 * nz.fbm(p, .05, 3, seed=21) + .018 * nz.ridged(p, .03, 2, seed=22), -.1)


def left_sleeve(p):
    t = U.along(p, M(U.ELBOW, -1), M(U.FORE, -1))
    return np.where(p[:, 0] < -.30, t - .060 + .034 * nz.fbm(p, .05, 3, seed=31) + .02 * nz.ridged(p, .03, 2, seed=32), -.1)


def left_cuff(p):
    return np.where((p[:, 0] > 0) & (p[:, 2] < .4), .16 - p[:, 2] + .04 * nz.fbm(p, .05, 3, seed=41), -.1)


TEARS = [CHEST, BACK, KNEE_T, THIGH, HIPT, right_sleeve, left_sleeve, left_cuff]


def ribs(p, side, z0, n, dz=.034, a0=8, a1=80):
    for i in range(n):
        z = z0 + dz * i
        k = np.sqrt(max(0, 1 - ((z - 1.33) / .195) ** 2))
        pts = [(side * np.sin(np.radians(a)) * .152 * k, np.cos(np.radians(a)) * .108 * k - .004, z + .020 * (a - a0) / 70) for a in np.linspace(a0, a1, 7)]
        p.tube(pts, [.0058, .0072, .0066], n=18, k=.004, mat="bone", sharp=3)


def body():
    p = Part("body", .0030, MATS)
    U.flesh_body(p, "skin", arms=(.38, .105))
    # Right arm ends in a torn stump under the hook limb.
    d = U.SHOULDER
    p.tube([d, d + U.UPPER * .10, d + U.UPPER * .135], [.046, .043, .036], k=.03, mat="flesh")
    p.tube([d + U.UPPER * .10, d + U.UPPER * .152], [.012, .010], k=.003, mat="bone")
    # Neck stump.
    p.tube([(0, -.030, 1.49), (0, -.024, 1.560)], [.052, .049], k=.015, mat="flesh", bump=(.008, .02))
    p.tube([(0, -.046, 1.52), (0, -.044, 1.578)], [.015, .014], k=.003, mat="bone")
    p.tube([(0, .008, 1.54), (0, .008, 1.572)], [.012, .011], k=.003, mat="gum")
    # Open chest.
    p.cut("ball", (-.074, .102, 1.265), (.050, .050, .070), k=.014, mat="flesh")
    p.ball((-.045, .030, 1.265), (.070, .045, .080), k=.01, mat="gum")
    p.paint(lambda x: sm(-.02, .015, CHEST(x)) * (x[:, 1] > 0), "flesh")
    ribs(p, -1, 1.195, 5)
    # Ruined back under the parasite.
    p.paint(lambda x: sm(-.02, .015, BACK(x)) * (x[:, 1] < -.02), "flesh")
    for i in range(9):
        z = 1.20 + .037 * i
        p.ball((0, -.098 - .012 * np.sin((z - 1.1) * 5), z), (.013, .016, .012), k=.004, mat="bone", sharp=3)
        p.tube([(-.03, -.092, z + .004), (0, -.104, z), (.03, -.092, z + .004)], [.004, .007, .004], k=.004, mat="bone", sharp=3)
    for f in (KNEE_T, THIGH):
        p.paint(lambda x, f=f: sm(.0, .03, f(x) + .02 * nz.noise(x, .03, 3)), "flesh")
    U.suit(p, TEARS)
    U.boots(p)
    U.belt(p)
    return miner.dress(p)


def drips(p, tears, reach=.24):
    """Blood soaked in round each tear, then a few runs down from it."""
    rim = np.max([f(p) for f in tears], 0) + .012 * nz.fbm(p, .03, 4, .6, 51)
    out = sm(-.040, .0, rim)
    streak = sm(.10, .32, nz.fbm(p * [1, 1, .05], .016, 2, seed=50))
    for d in (.03, .06, .10, .15, .20):
        t = np.max([f(p + np.array([0, 0, d], np.float32)) for f in tears], 0)
        out = np.maximum(out, sm(-.02, .01, t) * (1 - d / reach) * streak)
    return out


def body_masks(o, n, w, cav):
    X, Y, Z = o.T
    wet = drips(o, [CHEST, KNEE_T, THIGH, HIPT, right_sleeve, left_sleeve])
    wet = np.maximum(wet, .8 * drips(o, [BACK]))
    skin = w["skin"] + w["flesh"] + w["bone"]
    blood = np.clip(wet * .85, 0, 1) * (1 - .45 * skin)
    grime = .42 * sm(.60, .08, Z) + .12 * sm(.02, -.12, Y) * sm(1.1, .8, Z) + .22 * sm(1.32, 1.54, Z) + .16
    return dict(blood=.80*blood, grime=grime, **miner.masks(o))


def dressed_relief(p, n, w):
    seam, stitch, teeth = miner.seams(p)
    woven = w["cloth"]+w["navy"]+w["strip"]
    x,y,z = p.T
    # Let the cloth simulation carry the long planes. Compressed drill
    # buckles on the bias at the waistband, inner knee and ankle.
    relax = (w["cloth"]+w["strip"])*(.67*U.creases(p))
    gather = np.zeros(len(p), np.float32)
    for h,slant,width in ((.185,-.12,.071),(.545,.38,.073),(.947,-.55,.066),(1.114,.40,.049)):
        bias = z-h+slant*(np.abs(x)-.105)+y*.18+.019*nz.noise(p,.14,12)
        gather += .0042*np.exp(-((z-h)/width)**2)*np.sin(134*bias+.65*np.sin(72*bias))
    return (body_relief(p,n,w)-relax + woven*(.00165*seam+.00095*stitch+gather)
            + w["metal"]*teeth*.0011*np.cos(p[:,2]*951))


def body_relief(p, n, w):
    d = (w["cloth"] + w["strip"]) * U.suit_relief(p, n)
    d += chitin_relief(p, n, {"flesh": w["flesh"]}, .8)
    d += w["skin"] * nz.fbm(p, .03, 4, seed=8) * .002
    return d + w["leather"] * nz.fbm(p, .03, 3, seed=6) * .0016


# The parasite ------------------------------------------------------------------

SPINE = A((0, -.105, 1.03), (0, -.168, 1.16), (0, -.205, 1.33), (0, -.178, 1.50), (.004, -.118, 1.645), (.010, -.060, 1.775))
_far = None


def surface_push(pts, off, it=6):
    """Move points to a distance `off` from the dressed body."""
    global _far
    if _far is None:
        q = Part("far", .012)
        a, lo, h = U.suit_grid()
        q.grid(a, lo, h)
        from lib.sdf import from_mesh
        v, f, _ = q.surface()
        _far = Part("f").grid(*(lambda r: (r[0], r[1]))(from_mesh(v, np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]]), .012, 14)), .012).ops[0].fn
    pts = np.array(pts, np.float32)
    off = np.asarray(off, np.float32)
    for _ in range(it):
        d = _far(pts)
        g = np.stack([_far(pts + e) - _far(pts - e) for e in np.eye(3, dtype=np.float32) * .012], 1)
        g /= np.linalg.norm(g, axis=1, keepdims=True) + 1e-6
        pts = pts - g * (d - off)[:, None]
    return pts.astype(float)


def back_frame(t):
    q = spline(SPINE, 41)
    i = int(round(t * 40))
    c, tan = q[i], unit(q[min(i + 1, 40)] - q[max(i - 1, 0)])
    out = unit(np.cross([1, 0, 0], tan))
    out = out if out[1] < 0 or out[2] > .8 else -out
    return c, np.stack([np.cross(tan, out), tan, out], 1).astype(np.float32)


# height on the back, radius, side, how far the tip climbs or drops
RIB_LEGS = [(1.44, .0165, 1, .035), (1.32, .0175, 1, -.030), (1.18, .0160, 1, -.085), (1.46, .0165, -1, .045), (1.35, .0175, -1, -.012), (1.16, .0160, -1, -.070)]


def parasite():
    p = Part("para", .00225, ["chitin", "flesh", "bone", "amber"])
    p.tube(SPINE, [.03, .072, .090, .076, .056, .050], n=24, flat=((0, 1, 0), .85), k=.01, mat="flesh")
    # Amber, pressed out between the plates and riding high on the shoulders.
    for c, r in (((.062, -.232, 1.36), (.066, .070, .085)), ((-.066, -.228, 1.31), (.066, .068, .090)), ((.050, -.215, 1.21), (.05, .055, .06)),
                 ((-.080, -.172, 1.515), (.050, .052, .050)), ((.088, -.160, 1.525), (.042, .044, .040)), ((-.036, -.20, 1.13), (.038, .042, .045))):
        p.ball(c, r, k=.016, mat="amber")
        p.ball(np.array(c) * [1.02, .86, 1], np.array(r) * [1.1, .8, 1.1], k=.02, mat="flesh")
    # Overlapping back plates, bottom to top.
    for i, (t, wd, ln) in enumerate(((.06, .050, .055), (.17, .072, .07), (.29, .088, .08), (.42, .094, .085), (.55, .090, .08), (.67, .078, .072), (.78, .066, .062))):
        c, R = back_frame(t)
        R = R @ rot(-13, 0, (-1) ** i * 5)

        def keep(q, i=i):
            wob = nz.noise(q + i, .32, 5) * .10 + nz.noise(q + i, .11, 6) * .045
            tail = -.60 + .25 * np.abs(q[:, 0]) - wob - .10 * np.abs(np.sin(q[:, 0] * 6))
            return np.maximum(np.maximum(.22 - q[:, 2] + wob, tail - q[:, 1]), q[:, 1] - .75)
        k = c - R[:, 2] * .010
        p.shell(k, (wd * 1.02, ln * 1.35, .088), R, .0095, keep, lip=.004, k=.003, mat="chitin", sharp=3)
        top = k + R[:, 2] * .092
        p.tube([top + R[:, 1] * .05 - R[:, 2] * .01, top + R[:, 2] * .003, top - R[:, 1] * ln * 1.0], [.006, .015, .004], k=.014, mat="chitin")
        # Paired flutes catch the lamp across each overlapping plate. Rake
        # these towards the root of the spike rather than parallel to it.
        for side in (-1,1):
            path = [top + R[:,0]*wd*side*u + R[:,1]*ln*v - R[:,2]*d
                    for u,v,d in ((.13,.61,.010),(.33,.22,.006),(.54,-.15,.014),(.74,-.58,.031))]
            p.tube(path,[.004,.007,.005,.002],n=14,k=.004,mat="chitin")
        l = [.05, .075, .105, .135, .150, .125, .09][i]
        for s in ((-1, 1) if i in (2, 3, 4, 5) else (0,)):
            b = top + R[:, 0] * s * wd * .42 - R[:, 2] * (.006 if s else 0) - R[:, 1] * ln * .3
            hook(p, b, b + R[:, 2] * l * .80 + R[:, 1] * l * .42 * (1 if i > 2 else -.6) + R[:, 0] * s * l * .28, R[:, 2] * l * .10 - R[:, 1] * l * .16 * (1 if i > 2 else -.6), l * .118, k=.009)
    # Three little fingers root in the wall of each dorsal bladder.
    for side, z in ((1,1.36),(-1,1.31)):
        for j in (-1,0,1):
            p.tube([(side*.051,-.25,z+j*.058), (side*.085,-.282,z+j*.039),
                    (side*.118,-.251,z+j*.036-.011), (side*.129,-.207,z+j*.028-.026)],
                   [.009,.006,.004,.002],n=16,k=.004,mat="flesh")
    # Six legs hooked round the ribs.
    for z, r, s, drop in RIB_LEGS:
        ang = np.radians([26, 46, 70, 94, 116, 136, 153])
        off = np.array([.034, .070, .100, .092, .066, .032, -.034])
        dz = np.array([0, .030, .045, .040, .022, -.002, -.030]) + drop * np.linspace(0, 1, 7) ** 1.3
        pts = surface_push([(s * np.sin(a) * .20, -np.cos(a) * .16 - .005, z + d) for a, d in zip(ang, dz)], off)
        p.tube(np.vstack([[s * .05, -.17, z - .01], pts[:4]]), [r * 1.2, r * 1.0, r * .85, r * .74, r * .6], n=22, k=.010, mat="flesh")
        p.tube(pts[:3] + np.array([s * .003, 0, .002]), [r * .8, r * 1.25, r * .78], n=14, k=.002, mat="chitin", sharp=3)
        p.tube(pts[2:4] + np.array([s * .003, 0, .001]), [r * 1.05, r * .80], n=10, k=.002, mat="chitin", sharp=3)
        # Top pair holds the shoulder back. The lower pair braces against
        # the belt. Leave the point long enough to disappear into the coat.
        load = 1.34 if z>1.4 else (1.10 if z<1.25 else .94)
        roof = pts[1:4]+np.asarray([[s*.002,0,.002],[s*.011,0,.009],[s*.013,0,.018]])
        p.tube(roof, [r*1.1,r*1.69*load,r*.08], flat=((0,0,1),.65), n=16,
               k=.006,mat="chitin",sharp=4)
        p.tube(pts[3:], [r * 1.02, r * .81, r * .54, r * .07], n=18, k=.002, mat="bone", sharp=4)
        # The folded flexor and little opposed tine load the same joint.
        p.tube([pts[3],pts[4]+[.004*s,.001,-.013],pts[5]+[.005*s,.005,-.007]],
               [r*.70,r*.48,r*.15],n=10,k=.003,mat="flesh")
        if z>1.4 or z<1.25:
            p.tube([pts[4],pts[5]+[s*.011,.001,.022],pts[6]+[s*.020,-.008,.024]],
                   [r*.56,r*.45,.001],n=10,k=.002,mat="bone",sharp=4)
        p.tube(np.vstack([pts[2:4], pts[3] * .55 + pts[4] * .45]), [r * .9, r * 1.02, r * .3], n=9, k=.003, mat="chitin", sharp=3)
        for j, l in ((1, .044), (2, .056), (3, .030)):
            o = unit(pts[j] - [0, 0, pts[j][2]])
            hook(p, pts[j] + o * r * .8, pts[j] + o * (r * .8 + l * .75) + [0, 0, l * .7], o * .004 - [0, 0, l * .18], l * .17, k=.005)
    # Roots worming into him.
    rng = np.random.default_rng(4)
    for s, z0, z1, a0, a1 in ((1, 1.50, 1.44, 25, 95), (-1, 1.46, 1.40, 25, 88), (1, 1.12, 1.03, 15, 80), (-1, 1.10, 1.02, 10, 70), (1, 1.38, 1.36, 30, 86), (-1, 1.24, 1.24, 30, 95)):
        n = 7
        a = np.radians(np.linspace(a0, a1, n) + rng.normal(0, 4, n))
        z = np.linspace(z0, z1, n) + rng.normal(0, .012, n)
        pts = surface_push([(s * np.sin(q) * .2, -np.cos(q) * .16, k) for q, k in zip(a, z)], [.012] + [.004] * (n - 1))
        p.tube(pts, [.017, .011, .007, .002], n=30, k=.010, mat="flesh")
    return p


def para_masks(o, n, w, cav):
    tip = w["bone"] * sm(.02, .10, o[:, 1])
    seam = sm(-.13, -.09, o[:, 1]) * .35
    band = np.exp(-((np.sin(53*o[:,2]+np.abs(o[:,0])*21)-.40)/.24)**2)
    x,y,z = o.T
    rim = sm(-.25,-.16,y)*.82
    brood = np.maximum(np.exp(-((x-.077)/.021)**2-((z-1.351)/.033)**2),
                       np.exp(-((x+.081)/.023)**2-((z-1.312)/.029)**2))
    return dict(band=band, rim=rim, brood=brood*.85, glow=np.clip(w["amber"] * (.35 + .65 * sm(-.17, -.24, o[:, 1]) + .4 * sm(1.45, 1.5, o[:, 2])), 0, 1), blood=.75 * tip + seam * w["flesh"])


def head_gone(x):
    """Ragged removal mask for the helmet: only the front left half is left."""
    q = x - np.array([0, -.004, 1.772], np.float32)
    return np.maximum(q[:, 0] - .020, -.045 - q[:, 1] - .35 * q[:, 0]) + .016 * nz.fbm(x, .04, 4, .6, 7) + .010 * nz.ridged(x, .03, 2, seed=8)


def peel(x):
    """Skin and muscle gone from one cheek, down to the teeth."""
    X, Y, Z = x.T
    n = .011 * nz.fbm(x, .030, 4, .6, 3) + .004 * nz.ridged(x, .012, 2, seed=5)
    cheek = 1 - np.sqrt(((X - .060) / .032) ** 2 + ((Y - .062) / .040) ** 2 + ((Z - 1.650 - .30 * (X - .06)) / .036) ** 2)
    return np.clip(cheek * .034 + n, 0, .0105) * sm(-.02, .01, Y)


def head():
    p = Part("head", .00128, MATS_B)
    U.face(p, "skin", 19, peel, painted_iris=False)
    p.paint(lambda x: sm(.0, .012, (1.536 - x[:, 2]) + .010 * nz.fbm(x, .03, 3, seed=5)), "flesh")
    # A sag at the corners of the mouth. Carve the space behind the
    # upper lip so the inner cheek cannot plug the open mouth in frontal view.
    p.cut("ball",(0,.102,1.615),(.030,.033,.018),rot(19,0,0),mat="gum",k=.003,sharp=3)
    for s in (-1,1):
        p.tube([(s*.028,.096,1.626),(s*.025,.093,1.611),(s*.018,.089,1.602),
                (s*.006,.091,1.600)], [.003,.003,.004,.004],n=13,mat="skin",k=.003)
    # Lip pulled up by one mandible. Keep the tips clear of the lower
    # lip even when the jaw bone closes during the run.
    p.tube([(-.027,.096,1.633),(-.017,.103,1.636),(-.002,.108,1.637),
            (.018,.104,1.636),(.027,.096,1.633)], [.004,.004,.004,.004,.003],
           n=18,mat="gum",k=.002)
    for j,x in enumerate((-.022,-.016,-.010,-.0035,.0035,.010,.016,.022)):
        y = .109-20*x*x
        h = (.005,.004,.0033,.005,.0052,.0042,.003,.0056)[j]
        p.box((x,y,1.635-h),(.0031,.0032,h+.001),rot(6,(-1)**j*6,-x*2020),
              rnd=.00155,mat="tooth",k=.0008,sharp=5)
    # The lip is turned out on the slack side. The tongue drops away
    # from the upper incisors. Keep a strip of dark space between the rows.
    p.tube([(-.026,.092,1.609),(-.015,.095,1.604),(-.002,.097,1.602),
            (.012,.095,1.603),(.024,.090,1.608)], [.003,.005,.005,.004,.002],
           n=17,mat="skin",k=.003)
    p.tube([(-.022,.088,1.609),(-.006,.092,1.606),(.013,.089,1.607),
            (.022,.085,1.610)], [.003,.004,.004,.003], n=14,mat="gum",k=.002)
    p.ball((.002,.077,1.606),(.019,.013,.008),rot(-8,0,0),mat="gum",k=.003)
    for j,x in enumerate((-.018,-.012,-.006,-.001,.0045,.015)):
        h = (.003,.0034,.0028,.0036,.0031,.0026)[j]
        p.box((x,.091-17*x*x,1.607+.13*abs(x)),(.00245,.0028,h+.001),
              rot(-12,5*(-1)**j,-x*1930),rnd=.0014,mat="tooth",k=.00065,sharp=5)
    # What is left of the muscle over the bared jaw.
    for a, b, r in (((.066, .052, 1.682), (.052, .020, 1.606), .0062), ((.069, .040, 1.680), (.054, .008, 1.612), .0058), ((.060, .064, 1.680), (.050, .034, 1.604), .0046),
                    ((.056, .078, 1.676), (.034, .096, 1.634), .0032), ((.072, .024, 1.690), (.060, .000, 1.628), .0060), ((.071, .040, 1.735), (.070, .030, 1.690), .0070)):
        a, b = np.array(a), np.array(b)
        p.tube([a, (a + b) / 2 + [.004, .002, 0], b], [r * .8, r, r * .55], n=12, k=.004, mat="flesh", bump=(.0012, .008, 4))
    # The uninjured orbit retains its weight. A hood of skin falls across
    # the cornea, leaving the lower tear line clear of the cheek.
    p.tube([(-.051,.082,1.713),(-.043,.093,1.717),(-.035,.096,1.718),
            (-.026,.095,1.717),(-.020,.092,1.712)],[.003,.003,.0024,.002,.0016],
           n=17,k=.0018,mat="skin")
    p.tube([(-.051,.083,1.713),(-.043,.092,1.709),(-.034,.095,1.708),
            (-.024,.093,1.709),(-.019,.092,1.713)], [.002,.002,.0015,.0017,.001],
           n=16,k=.0016,mat="skin")
    p.tube([(-.016,.094,1.729),(-.029,.094,1.733),(-.046,.089,1.734),(-.061,.077,1.729)],
           [.002,.0055,.004,.0015],n=14,k=.005,mat="skin")
    # The right eye has been replaced.
    p.ball((.0355, .084, 1.714), (.018, .013, .016), k=.004, mat="chitin")
    eyes(p, [((.030, .096, 1.719), .0068, (.0, 1, .2)), ((.0415, .092, 1.716), .0058, (.3, 1, 0)), ((.034, .095, 1.7065), .0052, (.1, 1, -.4))])
    U.helmet(p, head_gone)
    # Parasite's head, moulded over the skull.
    c = vec(.012, -.012, 1.778)

    def hood(q):
        wob = nz.noise(q, .30, 9) * .08 + nz.noise(q, .10, 12) * .035
        left = -.34 - q[:, 0] + .9 * sm(.2, -.5, q[:, 1]) * -1 + wob
        front = q[:, 1] - .80 + .5 * np.abs(q[:, 0] - .35) ** 2 + wob * .6
        low = -.18 + .42 * sm(-.2, .7, q[:, 1]) - q[:, 2] + .10 * np.cos(q[:, 1] * 8)
        return np.maximum(np.maximum(left, front), low)
    p.shell(c, (.102, .124, .112), rot(6, 0, 0), .010, hood, lip=.004, k=.004, mat="chitin", sharp=3)
    p.ball((.030, -.055, 1.80), (.070, .075, .075), k=.02, mat="flesh")
    for pts, r in (([(.02, -.12, 1.862), (.022, -.03, 1.895), (.028, .045, 1.868), (.032, .084, 1.822)], [.006, .015, .014, .005]),
                   ([(.075, -.09, 1.835), (.088, -.02, 1.845), (.078, .045, 1.822), (.055, .080, 1.798)], [.005, .012, .012, .005]),
                   ([(-.030, -.11, 1.845), (-.030, -.05, 1.878), (-.018, .01, 1.888)], [.005, .011, .004])):
        p.tube(pts, r, n=20, k=.016, mat="chitin")
    eyes(p, [((x, y + .008, z + .004), r, (.25 + x * 3, 1, .45)) for x, y, z in
             ((.030, .092, 1.806), (.046, .090, 1.800), (.040, .086, 1.822), (.058, .078, 1.812), (.062, .080, 1.793), (.024, .090, 1.825), (.072, .066, 1.803))
             for r in [.0100 - .0009 * int(x * 100)]])
    p.ball((.085, -.045, 1.80), (.030, .034, .032), k=.008, mat="chitin")
    p.ball((.094, -.045, 1.805), (.026, .030, .028), k=.004, mat="amber", sharp=4)
    # Mandibles closed on the face.
    hook(p, (.098, .036, 1.782), (.050, .120, 1.672), (.030, .034, .006), .0165, k=.008, flat=.75, n=20)
    hook(p, (.094, -.016, 1.742), (.050, .092, 1.618), (.036, .032, -.006), .0135, k=.008, flat=.75, n=20)
    hook(p, (-.090, -.040, 1.735), (-.052, .106, 1.676), (-.042, .026, .004), .0135, k=.008, flat=.75, n=20)
    hook(p, (-.074, -.066, 1.665), (-.044, .052, 1.592), (-.040, .016, -.006), .0115, k=.008, flat=.75, n=20)
    hook(p, (.074, -.066, 1.655), (.040, .052, 1.585), (.042, .016, -.006), .0110, k=.008, flat=.75, n=20)
    p.tube([(-.060, -.085, 1.76), (-.086, -.058, 1.74), (-.094, -.030, 1.735)], [.024, .020, .013], k=.012, mat="flesh")
    # Feeding cords follow the cheekbone and disappear under the jaw.
    for side in (-1,1):
        p.tube([(side*.081,-.068,1.796),(side*.100,-.033,1.742),
                (side*.086,-.014,1.690),(side*.074,-.028,1.638),(side*.058,-.06,1.584)],
               [.015,.011,.006,.004,.008],n=23,mat="flesh",k=.004)
        p.tube([(side*.081,-.07,1.773),(side*.093,-.042,1.746),
                (side*.086,.002,1.704),(side*.070,.027,1.676)],
               [.008,.006,.004,.0025],n=17,mat="flesh",k=.005)
    # Crown spines, swept back.
    for x, y, z, l, r in ((.024, -.020, 1.888, .105, .0135), (.066, -.030, 1.862, .080, .0115), (-.022, -.065, 1.872, .085, .0115), (.040, -.090, 1.858, .12, .0135)):
        b = vec(x, y, z)
        hook(p, b, b + vec((x - .015) * 1.1, -l * .82, l * .55), vec(0, l * .06, l * .20), r, k=.008)
    # Sinew strapping his neck.
    for s in (-1, 1):
        p.tube([(s * .030, -.085, 1.70), (s * .058, -.045, 1.63), (s * .060, .0, 1.57), (s * .045, .02, 1.525)], [.016, .014, .011, .005], n=20, k=.012, mat="flesh")
    return p


def runs(o, z0, length, size=.0045, seed=3):
    """Blood in runs: each streak has its own start, length and weight, and thins out on the way down."""
    wander = o + np.stack([.004 * nz.noise(o * [0, 0, 1], .03, seed + 5), o[:, 0] * 0, o[:, 0] * 0], 1)
    c = nz.fbm(wander * [1, 1, .03], size, 2, seed=seed)
    n = np.clip(nz.fbm(o * [1, 1, .03], size * 2.2, 2, seed=seed + 1) + .4, 0, 1)
    top = z0 - .02 * nz.fbm(o * [1, 1, .03], size * 1.6, 2, seed=seed + 2)
    t = np.clip((top - o[:, 2]) / (length * (.2 + 1.3 * n)), -1, 2)
    return sm(.04 + .10 * np.clip(t, 0, 1), .30, c) * sm(1.0, .75, t) * sm(-.02, .06, t) * (.95 - .3 * np.clip(t, 0, 1))


def mouth_masks(o, w, lip=1.636, seed=3):
    """Blood out of the mouth, and the dark behind the teeth."""
    X, Y, Z = np.abs(o[:, 0]), o[:, 1], o[:, 2]
    front = sm(.045, .075, Y) * sm(.046, .030, X)
    b = np.maximum(runs(o, lip, .075, seed=seed), runs(o, lip - .012, .05, .009, seed + 7)) * front
    b = np.maximum(b, .55 * np.exp(-((X / .030) ** 2 + ((Z - lip + .012) / .012) ** 2)) * front * (.5 + .9 * nz.fbm(o, .012, 3, seed=seed)))
    dark = w["gum"] * np.clip(.30 + 1.1 * sm(.096, .060, Y), 0, 1)
    return b, dark


def head_masks(o, n, w, cav):
    X, Y, Z = o.T
    hooks = np.max([np.exp(-(np.linalg.norm(o - np.array(c, np.float32), axis=1) / .014) ** 2) for c in
                    ((.050, .116, 1.672), (.050, .090, 1.62), (-.052, .104, 1.676), (-.044, .052, 1.592), (.04, .052, 1.585), (.035, .092, 1.714))], 0)
    b, dark = mouth_masks(o, w)
    left = runs(o, 1.672, .06, seed=11) * np.exp(-((X + .052) / .016) ** 2) * (Y > .03)
    right = runs(o, 1.70, .10, seed=15) * sm(.026, .040, X) * (Y > .02)
    b = np.max([hooks * .75, b, .42 * w["flesh"] * (Z > 1.56), left, right * .8, .55 * sm(1.550, 1.525, Z)], 0)
    flush, stubble, dirt = U.skin_zones(o)
    keep = 1 - w["flesh"]
    left_eye = np.hypot(X+.0358,Z-1.7127)
    eye = np.exp(-((X+.035)/.024)**2-((Z-1.714)/.016)**2)*sm(.042,.08,Y)
    lip = np.exp(-((Z-1.637+.12*np.abs(X))/.005)**2-(X/.026)**4)*sm(.090,.109,Y)
    brow = np.exp(-((Z-1.733+9*(X+.037)**2)/.0038)**2-((X+.037)/.022)**4)*sm(.058,.087,Y)
    lip = np.maximum(lip,.72*np.exp(-((Z-1.601-.16*np.abs(X))/.004)**2-(X/.021)**4)*sm(.086,.095,Y))
    band = np.exp(-((Z-1.829+.23*X+.19*Y)/.0037)**2)
    pupil = np.exp(-((n[:,0]-.28)/.16)**2-((n[:,2]-.16)/.51)**2)
    sheen = sm(.17,.68,n[:,1]+n[:,0]*.35+n[:,2]*.22)
    glow = w["amber"] + w["eye"]*(.085+sheen*(1-.90*pupil))
    throat = sm(.108,.084,Y)*sm(.032,.020,np.abs(X))*sm(.026,.015,np.abs(Z-1.617))
    brow = np.maximum(brow,.65*sm(.045,.084,Y)*np.exp(-((Z-1.736-0.18*(X+.027))/.004)**2-((X+.038)/.019)**4))
    return dict(band=band, throat=throat, socket=.91*eye, brow=brow, lip=lip,
                iris=sm(.0061,.0050,left_eye),pupil=sm(.0031,.0019,left_eye),
                blood=.87*b * (1 - w["eye"]) * (1 - .6 * w["chitin"]) * (1 - w["tooth"] * .96), glow=glow, grime=np.maximum(w["skin"] * dirt + .05 * w["shellhat"] + .1, dark),
                flush=flush * keep, stubble=np.clip(1.45*stubble * keep,0,1))


# The hook limb -------------------------------------------------------------------

HOOK_DIR = unit((.30, .26, -.92))
HOOK_L, BLADE_L = .34, .52
HOOK_WRIST = U.ELBOW + HOOK_DIR * HOOK_L
BLADE_DIR = unit((-.10, .60, -.79))
DEAD_DIR = unit((-.02, .34, -.94))
DEAD_AT = U.ELBOW + [-.004, .045, .02]


def hook_upper():
    """From inside the sleeve to the elbow, in model space."""
    p = Part("hook_upper", .0022, ["flesh", "skin", "chitin", "bone", "amber"])
    S, D, E = U.SHOULDER, U.UPPER, U.ELBOW
    p.tube([S + D * .100, S + D * .16, S + D * .23, E], [.050, .058, .064, .058], n=18, k=.01, mat="flesh", bump=(.010, .05, 3))
    p.paint(lambda x: sm(.0, .012, .165 - U.along(x, S, D) + .03 * nz.fbm(x, .04, 4, .6, 3)), "skin")
    side = np.cross(D, [0, 1, 0])
    for a in range(5):
        th = a * 1.25
        o = lambda r: (np.cos(th) * side + np.sin(th) * np.cross(D, side)) * r
        p.tube([S + D * .13 + o(.046), S + D * .20 + o(.060), S + D * .27 + o(.055), E + HOOK_DIR * .05 + o(.040)], [.008, .014, .013, .006], n=16, k=.012, mat="flesh")
    p.paint(lambda x: sm(-.12, .10, nz.fbm(x, .06, 4, .6, 13) + .8 * (x[:, 0] - E[0] + .02)), "hide")
    # Armour breaking through.
    R = frame(unit((.75, -.55, .35)), D)
    p.shell(E - D * .035, (.085, .062, .070), R, .008, lambda q: .30 - q[:, 2] + .09 * nz.noise(q, .3, 3), lip=.004, k=.003, mat="chitin", sharp=3)
    p.shell(E - D * .105, (.062, .054, .062), frame(unit((.6, -.75, .3)), D), .007, lambda q: .42 - q[:, 2] + .10 * nz.noise(q, .3, 6), lip=.004, k=.003, mat="chitin", sharp=3)
    for c, l, d in ((E + [.052, -.040, .030], .115, (.55, -.62, .55)), (E - D * .07 + [.045, -.036, .024], .080, (.55, -.55, .62)), (E - D * .13 + [.036, -.036, .02], .05, (.5, -.6, .6))):
        hook(p, c, c + unit(d) * l, unit(np.cross(d, [1, .3, 0])) * l * .10, l * .15, k=.008)
    for c, r in ((E + [-.050, -.022, .040], .026), (E + [-.052, .008, .008], .020), (E - D * .075 + [-.05, .012, -.022], .022)):
        p.ball(c, r * 1.2, k=.010, mat="flesh")
        p.ball(np.array(c) + [-.006, 0, 0], r, k=.004, mat="amber", sharp=4)
    # His own bone, pushed out of the way.
    p.tube([E - D * .06 + [-.01, .040, 0], E + [.0, .072, -.004], E + [.004, .092, -.03]], [.013, .011, .003], k=.004, mat="bone", sharp=3)
    return p


def hook_fore():
    return shell.joint("hook_fore", HOOK_L, .046, .064, .042, .034, 21, .066, 4)


def hook_blade():
    p = talon(Part("hook_blade", .0016), BLADE_L, .050, .115, serr=6, seed=22, collar=1.2, sleeve=.62)
    for s in (-1,1):
        p.tube([(.008,s*.035,.018),(.073,s*.034,.121),(.115,s*.023,.235),(.101,s*.011,.321)],
               [.017,.013,.009,.002],n=22,k=.007,mat="chitin")
    return p


def dead_hand():
    q = U.hand("dead_hand", curl=1.35, h=.00125, length=.195, z0=.175)
    # Forearm opened to the bone.
    q.cut("ball", (.018, .010, .075), (.024, .022, .070), k=.006, mat="flesh")
    q.tube([(.004, .008, .0), (.010, .010, .075), (.004, .006, .15)], [.0075, .0062, .0070], k=.003, mat="bone", sharp=3)
    q.paint(lambda x: sm(.0, .012, .055 - x[:, 2] + .03 * nz.fbm(x, .03, 4, .6, 5)), "flesh")
    return q


def limb_masks(o, n, w, cav):
    g = lambda k: w.get(k, 0)
    return dict(glow=g("amber") * np.ones(len(o)), blood=.55 * g("bone") * nz.smooth(.2, .5, .5 + nz.fbm(o, .05, 3, seed=4)) + .3 * g("flesh") * (nz.noise(o, .05, 5) > .1) + .45 * g("skin") * (nz.fbm(o, .05, 3, seed=9) > .05))


def left_hand():
    return U.hand("hand_l", curl=.95, h=.00116, length=.215)


def hand_masks(o, n, w, cav, curl=.95):
    joints = B.hand_mesh(curl)[5]
    near = lambda c, r: np.exp(-(((o - np.asarray(c, np.float32)) / r) ** 2).sum(1))
    kn = np.max([near(j[i], .010) for j in joints.values() for i in (0, 1, 2)], 0) * sm(-.3, .4, n[:, 0])
    tips = np.max([near(j[3], .012) for j in joints.values()], 0)
    blood = .8 * tips * (.35 + 1.1 * nz.fbm(o, .02, 3, seed=2)) + .6 * sm(-.13, -.20, o[:, 2]) + .55 * sm(.06, .2, nz.fbm(o * [1, 1, .3], .03, 3, seed=6))
    return dict(blood=blood * (1 - .5 * w["bone"]), grime=.55 + .5 * tips + .4 * w["bone"], flush=np.clip(.75 * kn + .5 * tips, 0, 1), stubble=.10 * sm(.02, -.05, o[:, 2]))


def hand_relief(p, n, w, curl=.95):
    """Tendons and veins over the back of the hand and wrist."""
    joints = B.hand_mesh(curl)[5]
    back = sm(.1, .7, n[:, 0]) * w["skin"]
    d = np.zeros(len(p), np.float32)
    for f, y0 in (("index", .008), ("middle", .003), ("ring", -.004), ("little", -.010), ("thumb", .018)):
        a, b = np.array([.012, y0, -.055]), np.array([.010, y0 * 1.25, .012])
        k = joints[f][0]
        for q0, q1, h in ((a, b, .0009), (b, k, .0021)):
            t = np.clip(((p - q0) @ (q1 - q0)) / ((q1 - q0) @ (q1 - q0)), 0, 1)
            r = p - q0 - t[:, None] * (q1 - q0)
            d = np.maximum(d, h * np.exp(-(r[:, 1] / .0032) ** 2) * sm(.03, .015, np.abs(r[:, 0])))
    vein = nz.ridged(p * [1, 1, .55], .034, 2, seed=12) ** 6
    return ((d + .0011 * vein * sm(.075, .05, p[:, 2])) * back + w["skin"] * (nz.fbm(p, .006, 3, seed=8) * .0003)).astype(np.float32)


def dead_relief(p,n,w):
    return hand_relief(p-[0,0,.175],n,w,1.35) + chitin_relief(p,n,w,.65)


def dead_masks(o,n,w,cav):
    a = hand_masks(o-[0,0,.175],n,w,cav,1.35)
    a["blood"] = np.maximum(.55*a["blood"],.77*w["flesh"])
    return a


def hinge_masks(o,n,w,cav):
    return dict(**limb_masks(o,n,w,cav), **shell.leg_masks(o,n,w,cav))


def limb_relief(p, n, w):
    d = chitin_relief(p, n, w, .8)
    return d + w.get("skin", 0) * nz.fbm(p, .010, 4, seed=8) * .0004


def head_relief(p, n, w):
    x,y,z = p.T
    d = chitin_relief(p, n, w, .5)
    # Drooping nasolabial fold and two creases sweeping out of the
    # uninjured eye. Leave the nose and upper lid as clean planes.
    line = x+.023+(1.66-z)*.49
    cheek = (.0019*np.exp(-((line+.005)/.006)**2)-.0017*np.exp(-(line/.0028)**2))
    d += cheek*w["skin"]*sm(.061,.084,y)*np.exp(-((z-1.645)/.032)**2)
    for k in (.16,.38):
        d -= .0014*w["skin"]*np.exp(-((x+.055)/.018)**2-((z-1.707-k*(x+.045))/.00165)**2)*sm(.021,.063,y)
    return d + head_relief_plain(p, n, w) + w["shellhat"] * nz.fbm(p, .03, 3, seed=2) * .0008


def head_relief_plain(p, n, w):
    return w["skin"] * (nz.fbm(p, .010, 4, seed=8) * .0005 - nz.ridged(p * [1, 1, 1.6], .014, 2, seed=5) ** 6 * .0006) + w["hair"] * (nz.ridged(p * [1, .5, .2], .006, 2, seed=9) - .4) * .0018


def strands(p):
    """Grain of the hair and of torn muscle on the head: mostly downward."""
    return p * np.array([1, .5, .16], np.float32)
