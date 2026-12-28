"""The water line. All dimensions here are metres in the original +Y-facing rest pose."""
import numpy as np
import host
import host_model as H
from lib.sdf import frame, rot, vec, unit
from lib.noise import smooth as sm


def colony(p, foot, normal, r, seed):
    """Crowded, fluted calcareous plates, with a dark mantle recessed inside each lip."""
    c = vec(foot)
    R = frame(normal) @ rot(rz=seed * 59)
    h = r * (1.10 + .17 * np.sin(seed))
    p.ball(c - R[:, 2] * .004, (r * 1.16, r * 1.14, r * .75), R, k=.006, mat="flesh")

    def walls(v):
        x, y, z = ((v - c) @ R).T
        x = x - .21 * z
        a = np.arctan2(y, x)
        u = z / h
        # Six broad plates, smaller crenellations and a crooked, tooth-like aperture.
        t = np.hypot(x, y) + r * (.079 * np.cos(6*a + .25*u) + .024 * np.cos(18*a))
        rim = h * (1 + .12 * np.sin(3*a) + .06 * np.sin(7*a))
        return np.maximum.reduce([t - r * (1 - .48*u), r * (.12 + .22*u) - t, z - rim, -z - .22*r])
    p.add(walls, c - 2*r, c + 2*r, k=.0013, mat="calcite", sharp=4)
    p.ball(c + R[:, 2]*h*.47, (r*.43, r*.43, h*.25), R, k=.001, mat="gum")
    return p


def crown():
    p = H.head()
    p.h = .00125
    # One crowded bank, from behind the lamp diagonally down to the exposed temple.
    for i, (x, y, z, r) in enumerate([
            (.046, .057, 1.855, .025), (.077, .038, 1.840, .017), (.078, .066, 1.810, .022),
            (.057, .085, 1.823, .013), (.073, .072, 1.781, .012), (.090, .026, 1.797, .018),
            (.085, -.002, 1.821, .010), (.094, .013, 1.765, .012), (.078, .052, 1.749, .010),
            (.049, .025, 1.874, .012), (.030, .083, 1.848, .011)]):
        colony(p, (x,y,z), (x, y+.01, z-1.774), r, i)
    # Strands splaying from behind the ear to the lip and under the chin.
    for i in range(3):
        p.tube([(.083, .043, 1.775), (.079-i*.005, .057+i*.006, 1.721),
                (.066-i*.006, .076+i*.006, 1.68), (.06-i*.006, .080+i*.007, 1.658),
                (.043-i*.004, .088, 1.614+i*.006)], [.009, .004, .005, .003, .001],
               k=.0025, n=24, mat="flesh")
    # A heavy, pale bag under the remaining eye.
    p.tube([(-.016,.093,1.706), (-.034,.091,1.700), (-.051,.083,1.705), (-.061,.075,1.715)],
           [.002,.004,.003,.001], n=16, k=.003, mat="skin")
    return p


def mantle():
    p = H.parasite()
    p.h = .0024
    for i, (x,y,z,r) in enumerate([
            (.049,-.263,1.452,.031), (.083,-.245,1.475,.021), (.071,-.251,1.423,.019),
            (.026,-.261,1.481,.014), (.006,-.270,1.445,.018), (.026,-.285,1.402,.013),
            (-.043,-.245,1.210,.021), (-.072,-.239,1.239,.014), (-.022,-.224,1.185,.012),
            (-.079,-.184,1.567,.018), (-.102,-.171,1.544,.013)]):
        colony(p, (x,y,z), (x*7,-1,.65), r, i+12)
    # Veins on the two large posterior bladders. Sink the ends back under the plates.
    for s,z in ((1,1.36),(-1,1.31)):
        for j in range(3):
            a = np.linspace(-1.27,1.47,9)
            u = .21 + .36*j + .2*np.cos(a*3+j)
            pts = np.stack([s*(.064+.065*np.cos(a)*np.sin(u)),
                            -.230-.068*np.cos(a)*np.cos(u), z+.086*np.sin(a)],1)
            p.tube(pts, [.009,.005,.003,.002,.005], k=.002, n=24, mat="flesh")
    return p


def dressed():
    p = H.body()
    # Pressure at the knees and under a loaded belt. The patch and flap are separate thicknesses.
    for s in (-1,1):
        x = s*.117
        R = rot(-4, s*4, -s*8)
        p.box((x,.079,.704), (.061,.023,.079), R, rnd=.011, k=.004, mat="cloth")
        p.box((x,.094,.754), (.063,.018,.026), R, rnd=.008, k=.003, mat="navy")
        for d in (-1,1):
            p.ball((x+d*.038, .112-s*d*.005, .750), (.006,.0035,.006), R, mat="metal", k=.001)
        # Boot welt, separate lug soles, toe protection and a raised heel.
        p.tube([(s*.124,-.052,.029),(s*.127,.035,.027),(s*.133,.105,.026),(s*.136,.17,.029)],
               [.047,.043,.052,.046],flat=((0,0,1),.18), mat="rubber", k=.002)
        for i in range(6):
            y = .049+.025*i
            p.box((s*(.13+i*.001),y,.009),(.042 if i<5 else .034,.008,.009),
                  rot(0,0,(-1)**i*6), rnd=.003, mat="rubber", k=.001)
        p.ball((s*.136,.157,.046),(.050,.064,.041), mat="rubber", k=.002, sharp=3)
        p.tube([(s*.124,-.069,.028),(s*.124,-.072,.075),(s*.124,-.059,.145)],
               [.020,.014,.011], mat="rubber", k=.004)
        # Brass belt keepers, with webbing tucked back into the cloth.
        for d in (-1,1):
            p.box((s*.096,d*.111,1.055),(.012,.018,.037),rot(0,0,-s*d*28),rnd=.004,mat="navy",k=.002)
        p.tube([(s*.17,-.028,1.054),(s*.156,.063,1.055),(s*.1,.112,1.055),
                (s*.046,.143,1.055),(0,.146,1.055)], [.020]*2, n=22, flat=((0,1,0),.51), k=.003,mat="leather")
    p.box((.002,.158,1.055),(.036,.008,.023),rnd=.004,mat="metal",k=.002)
    p.box((.002,.165,1.055),(.025,.004,.014),rnd=.002,mat="rubber",k=.001)
    p.box((.013,.169,1.055),(.023,.004,.004),rnd=.002,mat="metal",k=.001)
    # Radio pouch. The outer pleat kicks forward from the loaded pocket.
    p.box((.084,.091,1.344),(.058,.029,.073),rot(0,-4,-18),rnd=.011,k=.006,mat="navy")
    p.box((.087,.113,1.389),(.060,.015,.025),rot(0,-4,-18),rnd=.007,k=.003,mat="cloth")
    p.ball((.085,.129,1.380),(.008,.005,.008),mat="metal",k=.001)
    p.tube([(.135,.070,1.375),(.154,.058,1.450),(.143,.021,1.504)], [.009,.006,.005],k=.003,mat="rubber")
    # Raised storm flap and zip, following the draped chest.
    for s in (-1,1):
        pts = H.surface_push([(s*.013,.15,z) for z in np.linspace(1.08,1.48,14)],.002)
        p.tube(pts,[.007,.010,.008],flat=((0,1,0),.62), k=.003,mat="cloth",n=36)
    return p


def face_relief(v,n,w):
    x,y,z = v.T
    eye = np.exp(-((z-1.704)/.018)**2-((x+.037)/.023)**2)
    cheek = np.exp(-((z-1.657)/.022)**2-((x+.056)/.023)**2)
    crease = np.exp(-((np.abs(x)-.017-(1.681-z)*.45)/.003)**2-((z-1.66)/.027)**2)
    d = (.0013*eye - .004*cheek - .0018*crease)*sm(.04,.083,y)
    return H.head_relief(v,n,w)*.53 + w["skin"]*d


def suit_relief(v,n,w):
    x,y,z=v.T
    # Draped folds turning on the outside of the knee and crushed back beneath the belt.
    phi = z + .024*np.sin(x*26+z*8) + .63*y
    knee = np.exp(-((z-.51)/.10)**2)*sm(.055,-.01,y)
    belt = np.exp(-((z-1.11)/.06)**2)
    crease = np.sin(92*phi+.7*np.sin(137*phi))
    return H.body_relief(v,n,w)*.72 + w["cloth"]*(.005*knee+.003*belt)*crease


def pieces(rig):
    ps = host.pieces(rig)
    counts = [18400,3400,12800,10000,800,800,640,2300,1600,1040,2350]
    for p, count in zip(ps, counts, strict=True):
        p.tris = count
    ps[0].make, ps[0].detail = dressed, suit_relief
    ps[2].make, ps[2].detail = crown, face_relief
    ps[3].make = mantle
    ps[2].density = lambda v: 1.45 + .85*sm(.032,.07,v[:,1])
    return ps
