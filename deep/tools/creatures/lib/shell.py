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
    c = g.mix(scale.step(.32, .69), (.008, .012, .022), (.053, .104, .119))
    c = g.mix((thin * .36 + bands * 1.1).clamp(), c, (.236, .086, .032))
    c = g.mix((wear * .68 + bands * .30) * grain.step(.19, .67), c, (.61, .356, .142))
    pores = g.cells(p, .0047).step(.31, .08)
    scratch = g.veins(f, .021, .012, 1, 4) * scale.step(.48, .61)
    c = g.mix(scratch * .6, c, (.42, .32, .185))
    c = g.tint(c, .78 + grain * .4 - pores * .35)
    h = grain * .00045 - pores * .00027 - scratch * .00023
    return c, .51 + .245 * scale - .15 * wear + .1 * pores, 0., None, h


def horn(g, p, f, a):
    thin = g.attr("thin")
    fibre = g.noise(f, .005, 4, seed=10)
    edge = a["cav"].step(.47, .73)
    c = g.mix((thin * .65 + fibre * .34 + edge * .32).step(.3, 1), (.24, .109, .045), (.91, .78, .56))
    crack = g.veins(f, .016, .012, 2, 2)
    c = g.mix(crack * .55, c, (.12, .043, .015))
    c = g.tint(c, .62 + .55 * fibre + .14 * thin)
    return c, .33 + fibre * .18 - edge * .13, 0., None, fibre * .0004 - crack * .00029


def wet(g, p, f, a):
    fibres = g.noise(f, .008, 3, .58)
    vein = g.veins(f, .028, .034, 2, 2)
    thin = g.attr("thin")
    c = g.mix((fibres + thin * .14).step(.34, .83), (.071, .005, .017), (.342, .051, .038))
    c = g.mix(vein * .72, c, (.057, .006, .024))
    return c, .145 + .16 * fibres, 0., None, fibres * .001 + vein * .00045


def install():
    look.LOOKS.update(chitin=carapace, bone=horn, flesh=wet)


def joint(name, length, r0, belly, r1, bow, seed, spike, count):
    p = segment(Part(name, .0013), length, r0, belly, r1, bow=bow, crest=count, spike=spike, seed=seed)
    # Paired condyles with inset crescents and a hood projecting over the pivot.
    for s in (-1, 1):
        h = (0, s * r1 * .82, length * .985)
        p.ball(h, (r1 * .82, r1 * .45, r1 * .86), k=.004, mat="chitin")
        p.cut("ball", (0, s * r1 * 1.29, length * .985), (r1 * .61, r1 * .28, r1 * .61), k=.002, mat="flesh")
        p.ball((0, s * r1 * 1.13, length * .985), (r1 * .39, r1 * .19, r1 * .39), k=.002, mat="chitin")
    # A lower lip and recessed ribs protect the tendon.
    for t in (.215, .331, .452, .545):
        x = bow * np.sin(t * np.pi) - belly * (.85 - t * .19)
        p.tube([(x + .011, -.46 * belly, t * length - .009),
                (x - .002, 0, t * length), (x + .011, .46 * belly, t * length - .009)],
               [.004, .0047, .004], k=.003, mat="flesh", n=8)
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
