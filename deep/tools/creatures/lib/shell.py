"""The skitter and its attached adult. All detail is baked into standard glTF maps."""
import numpy as np
from mathutils.bvhtree import BVHTree
from . import mesh, noise, look
from .sdf import Part
from .anatomy import segment, talon


def thickness(ob):
    # Inward ray to the next wall, clipped at 45 mm. Use actual displaced
    # positions so even the flutes on the teeth affect the transmitted colour.
    me = ob.data
    v, t = mesh.coords(me), mesh.triangles(me)
    bvh = BVHTree.FromPolygons(v, t, all_triangles=True)
    n = mesh.vertex_normals(v, t)
    def sample():
        for p, d in zip(v - n * .00015, -n):
            yield bvh.ray_cast(p, d, .045)[3] or .045
    th = np.fromiter(sample(), np.float32, len(v)) / .045
    mesh.put(me, "thin", 1 - mesh.Lap(len(v), t).blur(th, 3))


def carapace(g, p, f, a):
    scale = g.noise(p, .15, 3, seed=7)
    thin = g.attr("thin")
    wear = a["cav"].step(.56, .83)
    # Cross-growth bands. Break up the edge, leave the broad faces quiet.
    bands = g.attr("band")
    grain = g.noise(f, .0055, 3, .53, seed=5)
    c = g.mix(scale.step(.32, .69), (.012, .004, .008), (.091, .027, .032))
    c = g.mix((thin * .36 + bands * 1.1).clamp(), c, (.204, .076, .037))
    c = g.mix((wear * .68 + bands * .30) * grain.step(.19, .67), c, (.48, .253, .124))
    rub = (g.attr("scuff")*(.63+.54*grain) + .13*wear).clamp()
    c = g.mix(rub,c,(.54,.303,.138))
    pores = g.cells(p, .0047).step(.31, .08)
    scratch = g.veins(f, .021, .012, 1, 4) * scale.step(.48, .61)
    c = g.mix(scratch * .6, c, (.42, .32, .185))
    c = g.tint(c, .78 + grain * .4 - pores * .35)
    h = grain * .00045 - pores * .00027 - scratch * .00023
    return c, .52 + .225 * scale - .12 * wear + .1 * pores, 0., None, h


def horn(g, p, f, a):
    thin = g.attr("thin")
    fibre = g.noise(f, .005, 4, seed=10)
    edge = a["cav"].step(.47, .73)
    c = g.mix((thin * .65 + fibre * .34 + edge * .32).step(.3, 1), (.24, .109, .045), (.91, .78, .56))
    crack = g.veins(f, .016, .012, 2, 2)
    c = g.mix(crack * .55, c, (.12, .043, .015))
    c = g.tint(c, .62 + .55 * fibre + .14 * thin)
    return c, .59 + fibre * .22 - edge * .12, 0., None, fibre * .0004 - crack * .00029


def wet(g, p, f, a):
    fibres = g.noise(f, .008, 3, .58)
    vein = g.veins(f, .028, .034, 2, 2)
    thin = g.attr("thin")
    c = g.mix((fibres + thin * .14).step(.34, .83), (.020, .001, .003), (.115, .012, .018))
    c = g.mix(vein * .72, c, (.057, .006, .024))
    return c, .208 + .145 * fibres, 0., None, fibres * .001 + vein * .00045


def membrane(g,p,f,a):
    # The surface film is quiet. The shadows below it use broader, softer
    # gradients than the capillaries, so they read behind the wet surface.
    milk = g.noise(p,.124,3,.47,seed=8)
    cloud = g.noise(p,.063,3,.52,seed=11)
    vein = g.veins(p,.094,.022,2,2) * cloud.step(.25,.64)
    brood = g.attr("brood")
    hem = g.attr("rim")
    dark = (brood*.75 + hem*.66 + vein*.57).clamp()
    c = g.mix(milk,(.22,.041,.008),(.65,.193,.023))
    c = g.mix(dark,c,(.11,.014,.003))
    e = g.mix((milk*.65+cloud*.35-hem*.41-brood*.42).step(.05,.83),
              (.43,.053,.003),(1.,.406,.048))
    light = a["glow"]*(.51+.59*milk)*(1.-.95*dark)
    return c,.197+.096*cloud,0.,(e,light),vein*.00024+cloud*.00038


def install():
    look.LOOKS.update(chitin=carapace, bone=horn, flesh=wet, amber=membrane)


def joint(name, length, r0, belly, r1, bow, seed, spike, count):
    # Open on the flexor side. A heavy outer leaf slides past a smaller
    # terminal one. The exposed tendon curls round the hinge on either side.
    upper = name in ("femur","arm1","claw1")
    rake = 1 if seed % 2 else -1
    p = segment(Part(name,.00135),length,r0,belly,r1,bow=bow,crest=0,
                flat=.76 if upper else .64,knee=1.06,seed=seed)
    for s in (-1,1):
        t = length
        p.tube([(bow*.71,s*r1*.54,t*.69),(bow*.35,s*r1*.79,t*.84),
                (-r1*.24,s*r1*.84,t*.966),(-r1*.60,s*r1*.45,t*1.01)],
               [.005,.008,.006,.003],n=10,mat="flesh",k=.003)
    # A blade growing out of the dorsal edge, with an undercut on its free
    # end and a smaller, protected lamella tucked inside. No circular pin.
    height = spike*(1.22 if upper else .81)
    for j in range(2 if count>=2 else 1):
        u = .12+.33*j
        d = (1-.47*j)*height
        x = bow*(.80-.10*j)+belly*(.48-.16*j)
        path = [(x*.58,0,u*length),(x+d*.30,0,(u+.135)*length),
                (x+d*.75,rake*d*.12,(u+.278)*length),
                (x+d,rake*d*.21,(u+.415)*length)]
        scale = belly*(.86-.24*j)
        p.tube(path, [scale*.58,scale,scale*.70,scale*.06],n=12,
               flat=((0,1,0),.50),mat="chitin",k=.0045,sharp=4)
        rim = np.array(path)+np.array([[0,0,0],[scale*.79,0,0],[scale*.53,0,0],[.001,0,0]])
        p.tube(rim,[scale*.23,scale*.23,scale*.19,.0015],n=11,
               flat=((0,1,0),.71),mat="bone",k=.003,sharp=4)
    return p


def blade(name, length, radius, bow, seed):
    p = talon(Part(name, .00115), length, radius, bow, serr=5, seed=seed, sleeve=.83)
    for s in (-1, 1):
        # The scythe edge emerges from under a swept cheek.
        p.tube([(0, .012*s, 0), (.7*bow, .019*s, length*.22), (bow, .012*s, length*.46),
                (.85*bow, .006*s, length*.64)], [.014, .009, .0045, .001], k=.004, mat="chitin")
    return p


def fluting(p, n, w, size=1):
    grain = noise.noise(p * [1, 1, .32], .009, 17)
    wrinkle = np.sin(475 * p[:, 2] + 165 * np.abs(p[:, 1]) + 3.8 * noise.noise(p, .024, 8))
    return (w.get("chitin", 0) * (.00055 * grain + .0013 * noise.noise(p, .026, 5)) +
            w.get("bone", 0) * grain * .00042 + w.get("flesh", 0) * (.00046 * wrinkle + grain * .001)) * size


def leg_masks(o, n, w, cav):
    x, y, z = o.T
    u = z / z.max() + .39 * x - .66 * np.abs(y)
    band = np.exp(-((u - .745) / .024)**2) + .62 * np.exp(-((u - .69) / .009)**2)
    return dict(band=band)
