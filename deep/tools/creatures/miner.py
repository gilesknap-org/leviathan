"""Workings drill, double topstitch, belt kit and miner's boots. +Y is the front."""
import numpy as np
from lib import look, shell, noise
from lib.sdf import Part, rot
from human import suit_grid, sm


def dress(p):
    # Cutter follows the *draped* suit. Roll over the edge of each patch onto
    # the undersuit so it still has a thickness on the inside of a fold.
    field = Part("tailor").grid(*suit_grid()).ops[0].fn

    def patch(x0, z0, w, h, depth, material, tilt=0, bevel=.009):
        def panel(q):
            x, y, z = q.T
            u = x-x0
            a, b = np.abs(u)-w+bevel, np.abs(z-z0-tilt*u)-h+bevel
            border = np.hypot(np.maximum(a,0), np.maximum(b,0)) + np.minimum(np.maximum(a,b),0) - bevel
            d = field(q)
            return np.maximum.reduce((border, d-depth, -.009-d, .026-y))
        p.add(panel, (x0-w-.01,.012,z0-h-.025), (x0+w+.01,.23,z0+h+.025),
              k=.0022, mat=material, sharp=4)

    def surface(x, z, raised):
        v = np.linspace(.22,.017,170, dtype=np.float32)
        d = field(np.column_stack((0*v+x, v, 0*v+z)))
        cross = np.flatnonzero(d < 0)
        return (x, float(v[cross[0]])+raised, z) if len(cross) else None

    # Fold the collar around the neck. A small triangular opening over
    # the slider keeps the two facing edges distinct.
    for side in (-1,1):
        samples = [(side*x,z) for x,z in ((.012,1.445),(.038,1.473),(.060,1.499),(.078,1.517))]
        lapel = [surface(x,z,.005) for x,z in samples]
        if all(lapel):
            p.tube(lapel,[.007,.012,.016,.011],n=16,k=.005,mat="navy")
            p.tube(np.asarray(lapel)+[0,.011,0],[.003,.004,.004,.003],n=16,k=.003,mat="leather")
    # One clean side remains. Sew a deep pocket with a slanted flap and
    # set the press studs on its outermost folds.
    patch(.096, 1.314, .054, .057, .0085, "cloth", -.10)
    patch(.096, 1.359, .057, .018, .015, "navy", -.10)
    patch(-.117, .769, .060, .091, .013, "cloth", .11)
    patch(-.117, .839, .064, .024, .020, "navy", .11)
    for x,z,h in [(.128,1.352,.015),(.066,1.358,.015),(-.152,.831,.02),(-.083,.838,.02)]:
        site = surface(x,z,h)
        if site:
            p.ball(site,(.006,.0045,.006),mat="metal",k=.0015,sharp=4)
    # Repaired knee on the intact leg and a raised double storm flap.
    patch(.111,.508,.059,.083,.0065,"navy",-.045,.025)
    for z in (.466,.491,.516,.541):
        patch(.111,z,.046,.008,.012,"rubber",-.045,.006)
    patch(.006,1.267,.014,.187,.006,"navy",0,.003)
    patch(.005,1.262,.004,.177,.009,"metal",0,.002)
    zip_top = surface(.005,1.419,.012)
    if zip_top:
        p.box(zip_top,(.009,.006,.013),rnd=.003,k=.002,mat="metal")
        p.box(np.asarray(zip_top)+[0,.006,-.018],(.006,.004,.016),rnd=.002,k=.0015,mat="leather")
    for side in (-1,1):
        patch(.075*side,1.054,.012,.035,.015,"leather",0,.004)
    # An inset keeper and tongue on the existing buckle. Ridged battery
    # case on the opposite hip with a steel catch and a short cable loop.
    p.box((.01,.158,1.055),(.020,.004,.014),rnd=.002,k=.0015,mat="rubber")
    p.box((.021,.162,1.055),(.014,.004,.004),rnd=.002,k=.0015,mat="metal")
    for z in (.999,1.015,1.031,1.047,1.063):
        p.box((-.201,-.021,z),(.004,.037,.004),rot(0,0,6),rnd=.002,k=.0015,mat="rubber")
    p.box((-.184,.027,1.079),(.011,.007,.023),rnd=.003,k=.002,mat="metal")
    p.tube([(-.165,.012,1.105),(-.171,.036,1.134),(-.159,.078,1.122),(-.139,.088,1.052)],
           [.006,.005,.005,.006],n=16,k=.004,mat="rubber")

    p.paint(lambda q: sm(.034,.026,q[:,2]),"rubber",(-.22,-.12,-.01),(.22,.25,.052))
    for s in (-1,1):
        # Welt, separate toe guard and four cleats. Kept inside the sole plane.
        p.ball((s*.136,.170,.046),(.048,.055,.038),k=.003,mat="rubber",sharp=4)
        p.tube([(s*.09,.138,.035),(s*.104,.14,.070),(s*.135,.144,.083),
                (s*.167,.142,.068),(s*.18,.14,.036)], [.004,.005,.004,.005,.004],
               n=16,mat="leather",k=.002)
        for j in range(4):
            p.box((s*.135,.072+.029*j,.009),(.044,.010,.008),rot(0,0,6*s),
                  rnd=.004,k=.002,mat="rubber")
        for k in (-1,1):
            p.tube([(s*.124+k*.037,-.064,.025),(s*.124+k*.046,.018,.026),
                    (s*.136+k*.050,.125,.026),(s*.136+k*.043,.182,.028),
                    (s*.136,.219,.031)], [.005]*5,n=18,k=.003,mat="rubber")
            for j in range(4):
                y, z = .022 + j*.022, .121-j*.0115
                a = (.128*s+k*.024,y,z)
                p.ball(a,(.006,.006,.007),mat="metal",k=.002)
                p.tube([a,(.128*s,y+.012,z+.007),(.128*s-k*.024,y+.021,z-.012)],
                       [.0037,.0035,.0037],n=7,mat="leather",k=.003)
    def cut(q):
        # The stores worker carries his weight just above the belt. Warp the
        # clothing and fittings together, stopping at the arm and crotch.
        x,y,z = q.T
        full = np.exp(-((z-1.149)/.154)**2)*sm(.282,.19,np.abs(x))
        # Slack twists from the outside of each hip towards the inseam.
        # Break up long straight flutes left by the cloth collision mesh.
        side = np.sign(x)
        shift = np.abs(x) - (.125 - .043*(z-.48))
        free = sm(.145,.24,z)*sm(1.034,.94,z)*sm(.011,.054,np.abs(x))
        angle = side * free * (.19*np.sin(z*18+side*.45) + .11*np.sin(z*31))
        u = shift*(np.cos(angle)-1) - y*np.sin(angle)
        v = shift*np.sin(angle) + y*(np.cos(angle)-1)
        return np.stack([x*(1+.095*full)+side*u,y+.020*sm(-.058,.110,y)*full+v,z],1)
    p.xf = cut
    return p


def seams(o):
    x,y,z = o.T
    chest = sm(.015,.065,y) * sm(1.07,1.09,z) * sm(1.465,1.44,z)
    front = np.abs(x-.006)
    seam = np.exp(-((front-.011)/.0026)**2)*chest
    side = np.exp(-((y+.009+.011*np.sin(z*19))/.0035)**2) * sm(.14,.19,np.abs(x))*sm(1.06,1.,z)
    knee = np.exp(-((np.abs(z-.510)-.076)/.003)**2)*sm(.05,.085,y)*sm(.04,.06,x)
    cuff = np.exp(-((np.abs(z-.36)-.030)/.003)**2)
    stitching = np.maximum(seam,side)*(.5+.5*np.cos(995*z)) + (knee+cuff)*(.5+.5*np.cos(1035*x))
    return np.minimum(1,seam+side+cuff+knee), stitching, chest*sm(.006,.002,front)


def masks(o):
    x,y,z = o.T
    seam, thread, zipline = seams(o)
    # Coal stays in the hem. The right knee is polished by kneeling.
    knee = np.exp(-((z-.507)/.086)**2 - ((x-.111)/.058)**2)*sm(.02,.084,y)
    yoke = sm(1.390,1.402,z+.12*np.abs(x))*sm(.320,.243,np.abs(x))
    # The fold of the stack of slips has rubbed a pale rectangle into
    # the chest wallet. Leave a line of waxed thread along the side seam.
    wallet = np.maximum(np.abs(x-.099)-.041,np.abs(z-1.302+.1*x)-.033)
    stack = sm(.011,-.002,wallet)*sm(.045,.108,y)
    edge = np.exp(-((wallet-.008)/.0023)**2)*sm(.048,.105,y)
    thread += edge*(.5+.5*np.cos(986*(x+z)))
    return dict(chit=stack, thread=thread, edge=seam, zipteeth=zipline*(.5+.5*np.cos(z*951)),
                yoke=yoke, wear=knee, bias=x+y-vary(z), warp=z+.14*y+.11*x)


def vary(z):
    return .015*np.sin(19*z)


def twill(g):
    a = g.attr("warp")*2780
    b = g.attr("bias")*2730
    return (a+b).sin()*.24 + (a*2-b).sin()*.18 + .5


def drill(g,p,f,a):
    faded = g.noise(p,.18,4,seed=4)
    c = g.mix(faded,(.107,.040,.014),(.414,.207,.082))
    c = g.mix(g.attr("yoke"),c,(.038,.029,.022))
    c = g.mix(a["cav"].step(.5,.75)*.25,c,(.62,.26,.082))
    c,d = look._dirt(g,p,a,c,.78)
    polished = g.attr("chit")
    c = g.mix(polished*.71,c,(.516,.318,.148))
    c = g.mix(g.attr("thread")*.87,c,(.62,.44,.22))
    grain = twill(g)
    c = g.tint(c,.83+.31*grain)
    h = .00026*twill(g) + .0005*g.noise(p,.007,3)
    return c, .80+.12*d-.16*polished, 0., None, h


def canvas(g,p,f,a):
    c,m = look._dirt(g,p,a,g.mix(g.noise(p,.12,3),(.016,.011,.009),(.090,.062,.042)),.72)
    c = g.mix(g.attr("thread")*.8,c,(.44,.32,.19))
    return c,.81+.11*m,0.,None,.00031*twill(g)+.00035*g.noise(p,.006,3)


def rubber(g,p,f,a):
    grain = g.noise(p,.005,3)
    polish = (g.attr("wear")*.75 + a["cav"].step(.55,.77)*.65).clamp()
    c = g.mix(polish,(.013,.015,.018),(.092,.083,.066))
    c,d = look._dirt(g,p,a,c,.57)
    return c, .78+.10*grain-.22*polish, 0., None, .00034*grain


def steel(g,p,f,a):
    teeth = g.attr("zipteeth")
    chip = (g.noise(p,.013,4,seed=13)+.28*a["cav"].step(.48,.7)+teeth*.5).step(.57,.66)
    c = g.mix(chip,(.065,.074,.062),(.48,.434,.37))
    c = g.tint(c,1.-teeth*.68)
    return c,.57-.31*chip,.29+.69*chip,None,.00038*chip-.001*teeth


def skin(g,p,f,a):
    c,r,m,e,h = look._skin(g,p,a,(.239,.216,.186),(.406,.315,.24),(.268,.10,.097),
                            (.096,.039,.058),(.065,.080,.117),.58,.43)
    c = g.mix(g.attr("thin")*.23,c,(.474,.172,.110))
    c = g.mix(g.attr("socket")*.64,c,(.083,.047,.063))
    c = g.mix(g.attr("brow")*.9,c,(.022,.015,.012))
    c = g.mix(g.attr("lip")*.64,c,(.255,.089,.072))
    return c,r,m,e,h*.65


def blind(g,p,f,a):
    c,r,m,e,h = look.eyeball(g,p,f,a)
    haze = g.noise(p,.0026,3,seed=16)
    c = g.mix(g.attr("iris"),c,g.mix(haze,(.066,.075,.072),(.203,.288,.259)))
    c = g.mix(g.attr("pupil"),c,(.023,.021,.028))
    return c,.123,0.,None,.00005*g.noise(p,.0013,2)


def silver(g,p,f,a):
    c,r,m,e,h = look.hair(g,p,f,a)
    strand = g.noise(f,.0024,3,seed=69)
    return g.mix(strand.step(.37,.67),c,(.218,.203,.174)),.63,0.,None,h*.60


def mouth(g,p,f,a):
    c,r,m,e,h = look.gum(g,p,f,a)
    return g.mix(g.attr("throat")*.86,c,(.034,.004,.006)),r,m,e,h


def install():
    look.LOOKS.update(cloth=drill, navy=canvas, metal=steel, rubber=rubber, skin=skin, eyeball=blind, hair=silver, gum=mouth)
