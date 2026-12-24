"""Procedural materials for baking. Each material exposes colour, ORM, emission and a bump+bevel normal;
bake.py switches the output between them."""
import bpy

FAST = False     # skip bevel and occlusion rays, for quick looks


class N:
    """Terse node graph builder. Sockets are passed around as values."""

    def __init__(self, name):
        self.m = bpy.data.materials.new(name)
        self.m.use_nodes = True
        self.t = self.m.node_tree
        self.t.nodes.clear()
        self.obj = self.t.nodes.new('ShaderNodeTexCoord').outputs['Object']

    def node(self, kind, props=None, **inp):
        n = self.t.nodes.new('ShaderNode' + kind)
        for k, v in (props or {}).items():
            setattr(n, k, v)
        for k, v in inp.items():
            self.set(n.inputs[k.replace('_', ' ')], v)
        return n

    def set(self, sock, v):
        if isinstance(v, bpy.types.NodeSocket):
            self.t.links.new(v, sock)
        elif isinstance(v, (tuple, list)) and len(v) == 3 and sock.type == 'RGBA':
            sock.default_value = (*v, 1)
        else:
            sock.default_value = v

    def math(self, op, a, b=0., c=None, clamp=False):
        n = self.node('Math', dict(operation=op, use_clamp=clamp))
        self.set(n.inputs[0], a)
        self.set(n.inputs[1], b)
        if c is not None:
            self.set(n.inputs[2], c)
        return n.outputs[0]

    def mul(self, a, b, clamp=False):
        return self.math('MULTIPLY', a, b, clamp=clamp)

    def add(self, a, b, clamp=False):
        return self.math('ADD', a, b, clamp=clamp)

    def sub(self, a, b, clamp=False):
        return self.math('SUBTRACT', a, b, clamp=clamp)

    def mx(self, a, b):
        return self.math('MAXIMUM', a, b)

    def step(self, v, lo, hi, a=0., b=1.):
        n = self.node('MapRange', dict(interpolation_type='SMOOTHSTEP', clamp=True))
        for i, x in enumerate((v, lo, hi, a, b)):
            self.set(n.inputs[i], x)
        return n.outputs[0]

    def mix(self, a, b, f, mode='MIX'):
        n = self.node('Mix', dict(data_type='RGBA', blend_type=mode, clamp_factor=True))
        self.set(n.inputs[0], f)
        self.set(n.inputs[6], a)
        self.set(n.inputs[7], b)
        return n.outputs[2]

    def lerp(self, a, b, f):
        n = self.node('Mix', dict(data_type='FLOAT', clamp_factor=True))
        for i, x in zip((0, 2, 3), (f, a, b)):
            self.set(n.inputs[i], x)
        return n.outputs[0]

    def scale(self, s, vec=None, off=(0, 0, 0)):
        n = self.node('Mapping')
        self.set(n.inputs[0], vec or self.obj)
        n.inputs['Scale'].default_value = s if isinstance(s, tuple) else (s, s, s)
        n.inputs['Location'].default_value = off
        return n.outputs[0]

    def noise(self, s, detail=4., rough=.55, dist=0., vec=None, stretch=None):
        v = self.scale(stretch, vec) if stretch else (vec or self.obj)
        n = self.node('TexNoise', Vector=v, Scale=s, Detail=detail, Roughness=rough, Distortion=dist)
        return n.outputs[0]

    def voro(self, s, feature='F1', vec=None, rnd=1., out=0):
        n = self.node('TexVoronoi', dict(feature=feature), Vector=vec or self.obj, Scale=s, Randomness=rnd)
        return n.outputs[out]

    def ao(self, d, inside=False, samples=12):
        if FAST:
            v = self.t.nodes.new('ShaderNodeValue')
            v.outputs[0].default_value = 1.
            return v.outputs[0]
        n = self.node('AmbientOcclusion', dict(inside=inside, only_local=True, samples=samples), Distance=d)
        return n.outputs['AO']

    def attr(self, name, out='Fac'):
        return self.node('Attribute', dict(attribute_name=name)).outputs[out]

    def aux(self):
        n = self.node('UVMap', dict(uv_map='aux'))
        s = self.node('SeparateXYZ', Vector=n.outputs[0])
        return s.outputs[0], s.outputs[1]

    def up(self):
        """World up component of the normal."""
        n = self.node('NewGeometry')
        return self.node('SeparateXYZ', Vector=n.outputs['Normal']).outputs[2]

    def finish(self, color, rough, metal, height=None, bump=.001, emit=None, bevel=.0012, ao=None, under=None):
        """height is in units of `bump` metres."""
        b = self.node('NewGeometry').outputs['Normal'] if FAST else self.node('Bevel', dict(samples=8), Radius=bevel).outputs[0]
        nrm = b
        if under:  # broad shape first, fine relief on top
            k = self.node('Bump', Height=under[0], Distance=under[1], Strength=1.)
            self.set(k.inputs['Normal'], b)
            nrm = b = k.outputs[0]
        if height is not None:
            k = self.node('Bump', Height=height, Distance=bump, Strength=1.)
            self.set(k.inputs['Normal'], b)
            nrm = k.outputs[0]
        ao = ao or self.ao(.03)
        orm = self.node('CombineColor')
        for i, x in enumerate((ao, rough, metal)):
            self.set(orm.inputs[i], x)
        p = self.node('BsdfPrincipled')
        self.set(p.inputs['Base Color'], color)
        self.set(p.inputs['Roughness'], rough)
        self.set(p.inputs['Metallic'], metal)
        self.set(p.inputs['Normal'], nrm)
        out = self.t.nodes.new('ShaderNodeOutputMaterial')
        em = self.t.nodes.new('ShaderNodeEmission')
        self.col = self.node('Mix', dict(data_type='RGBA'))
        self.set(self.col.inputs[0], 0.)
        self.set(self.col.inputs[6], color)
        black = (0., 0., 0., 1.)
        self.m['_'] = 1
        self.ch = {'color': self.col.outputs[2], 'orm': orm.outputs[0]}
        e = self.node('Mix', dict(data_type='RGBA'))
        self.set(e.inputs[0], 0.)
        self.set(e.inputs[6], emit if emit is not None else black)
        self.ch['emit'] = e.outputs[2]
        self.out, self.em, self.p = out, em, p
        self.mode('normal')
        return self

    def mode(self, ch):
        for l in list(self.out.inputs[0].links):
            self.t.links.remove(l)
        if ch == 'normal':
            self.t.links.new(self.p.outputs[0], self.out.inputs[0])
        else:
            self.t.links.new(self.ch[ch], self.em.inputs[0])
            self.t.links.new(self.em.outputs[0], self.out.inputs[0])


def hexc(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c)


GRIME = hexc('1c1712')
RUST = hexc('6a3517')


def _scratch(g, s=1.):
    """Fine directional scratches, two layers, 0..1."""
    a = g.noise(60 * s, 2, .5, 1.5, stretch=(1, .06, 1.6))
    b = g.noise(85 * s, 2, .5, 2., stretch=(1.4, .9, .08))
    return g.mx(g.step(a, .655, .70), g.step(b, .675, .72))


def _edges(g, d=.003):
    return g.sub(1., g.ao(d, inside=True))


def _cav(g, d=.012):
    return g.sub(1., g.ao(d))


def metal(name, col, col2, rough=.34, wear=.5, rust=.0, grime=.7, brushed=0., bump=.0004, tarnish=None):
    g = N(name)
    big, mid, fine = g.noise(14, 5, .6), g.noise(70, 5, .65), g.noise(420, 3, .6)
    edge = g.step(g.mul(_edges(g), g.lerp(.5, 1.5, mid)), .22, .6)
    cav = _cav(g)
    scr = _scratch(g)
    c = g.mix(col, col2, g.step(g.add(g.mul(big, .7), g.mul(mid, .3)), .35, .65))
    if tarnish:
        t = g.step(g.add(g.mul(big, .55), g.mul(g.noise(38, 6, .7), .45)), .46, .60)
        c = g.mix(c, tarnish, g.mul(t, g.sub(1., g.mul(edge, .9))))
    c = g.mix(c, tuple(min(1, x * 1.45 + .05) for x in col), g.mul(edge, wear, True))
    c = g.mix(c, tuple(min(1, x * 1.3 + .04) for x in col), g.mul(scr, .5))
    r = g.add(g.mul(g.sub(mid, .5), .32), rough)
    r = g.add(r, g.mul(g.sub(fine, .5), .16))
    r = g.sub(r, g.mul(edge, .1))
    m = 1.
    pit = 0.
    if rust:
        ru = g.step(g.add(g.add(g.mul(big, .5), g.mul(g.noise(120, 6, .7), .4)), g.mul(cav, .45)), .70 - rust * .3,
                    .78 - rust * .25)
        ru = g.mul(ru, g.sub(1., g.mul(edge, .8)))
        c = g.mix(c, g.mix(RUST, hexc('3a2114'), fine), g.mul(ru, .85))
        r = g.lerp(r, .85, ru)
        m = g.sub(1., g.mul(ru, .8))
        pit = g.mul(ru, .8)
    d = g.mul(g.step(g.add(cav, g.mul(g.sub(big, .5), .5)), .18, .62), grime)
    c = g.mix(c, GRIME, d)
    r = g.lerp(r, .82, d)
    m = g.mul(m, g.sub(1., g.mul(d, .85)))
    h = g.sub(g.add(g.mul(fine, .25), g.mul(mid, .5)), g.add(g.mul(scr, .35), pit if rust else 0.))
    return g.finish(c, g.math('MINIMUM', g.mx(r, .12), .95), m, h, bump)


def paint(name, col, wear=.5, under='71706c', grime=.7, rough=.5, primer='7a3b22', col2=None, s=1., dent=0.):
    """s scales the detail for big objects; dent is the depth in metres of broad knocks."""
    g = N(name)
    big, mid, fine = g.noise(11 * s, 5, .6), g.noise(55 * s, 6, .68), g.noise(500 * s, 2, .6)
    chip = g.noise(150 * s, 5, .7)
    edge = _edges(g, .0035 / s)
    cav = _cav(g, .012 / s)
    scr = _scratch(g)
    w = g.add(g.mul(edge, g.lerp(.35, 1.9, mid)), g.mul(g.sub(chip, .5), .55))
    w = g.add(w, g.mul(g.sub(big, .5), .55))
    bare = g.step(w, .60 - wear * .3, .64 - wear * .3)
    prim = g.step(w, .53 - wear * .3, .57 - wear * .3)
    # isolated chips and long scrapes away from edges
    sp = g.step(g.add(chip, g.mul(big, .5)), 1.02 - wear * .12, 1.05 - wear * .12)
    bare = g.mx(bare, g.mx(sp, g.mul(scr, g.step(big, .5, .62))))
    prim = g.mx(prim, g.mx(sp, scr))
    c = g.mix(col, col2 or tuple(x * .62 for x in col), g.step(g.add(g.mul(big, .6), g.mul(mid, .4)), .40, .66))
    c = g.mix(c, tuple(min(1, x * 1.25 + .035) for x in col), g.mul(g.step(g.up(), .3, 1.), .35))  # sun fade
    c = g.mix(c, g.mix(tuple(x * .55 for x in col), hexc(primer), .55), g.mul(prim, .85))
    st = g.mix(hexc(under), hexc('3b3835'), g.step(mid, .4, .62))
    c = g.mix(c, st, bare)
    d = g.mul(g.step(g.add(cav, g.mul(g.sub(mid, .5), .6)), .15, .62), grime)
    streak = g.mul(g.step(g.noise(40, 4, .6, .6, stretch=(1, 1, .12)), .56, .74), .38 * grime)
    c = g.mix(c, GRIME, g.mx(d, streak))
    r = g.add(rough, g.add(g.mul(g.sub(mid, .5), .35), g.mul(g.sub(fine, .5), .08)))
    r = g.lerp(r, .36, bare)
    r = g.lerp(r, .85, g.mul(d, .9))
    m = g.mul(bare, g.sub(1., g.mul(d, .9)))
    h = g.add(g.mul(g.sub(1., prim), 1.), g.mul(fine, .10))
    under_n = None
    if dent:
        v = g.voro(5.5, 'SMOOTH_F1', vec=None)
        d1 = g.step(v, .10, .55)
        ridge = g.noise(9, 2, .5)
        under_n = (g.add(g.mul(d1, 1.), g.mul(ridge, .5)), dent)
    return g.finish(c, g.mx(r, .15), m, h, .00035, under=under_n, ao=g.ao(.03 / s) if s != 1 else None)


def rubber(name, col=(.018, .018, .02), pattern=None, rough=.68, grime=.5, s=1.):
    g = N(name)
    big, fine, mid = g.noise(20, 4, .6), g.noise(700, 3, .7), g.noise(90, 4, .6)
    cav, edge = _cav(g, .008), _edges(g)
    h = g.mul(fine, .3)
    pat = None
    if pattern:
        if pattern == 'diamond':
            u = g.node('SeparateXYZ', Vector=g.obj)
            a = g.add(u.outputs[1], u.outputs[2])
            b = g.sub(u.outputs[1], u.outputs[2])
            k = 1100 * s
            pa = g.math('ABSOLUTE', g.math('SINE', g.mul(a, k)))
            pb = g.math('ABSOLUTE', g.math('SINE', g.mul(b, k)))
            pat = g.step(g.math('MINIMUM', pa, pb), .15, .5)
        else:  # ribs along v
            _, v = g.aux()
            pat = g.step(g.math('SINE', g.mul(v, 6.2832 / (.004 / s))), -.5, .3)
        h = g.add(h, g.mul(pat, 2.2))
    c = g.mix(col, tuple(x * 2.4 + .012 for x in col), g.mul(edge, g.step(mid, .4, .65)))
    c = g.mix(c, hexc('5b5348'), g.mul(g.step(g.add(g.mul(big, .6), g.mul(mid, .4)), .5, .72), .30 * grime))
    if pat:
        c = g.mix(tuple(x * .5 for x in col), c, g.lerp(.25, 1., pat))
        c = g.mix(c, hexc('4a4237'), g.mul(g.sub(1., pat), g.mul(g.step(big, .45, .6), .5 * grime)))
    c = g.mix(c, GRIME, g.mul(cav, .5))
    r = g.add(rough, g.mul(g.sub(mid, .5), .3))
    r = g.sub(r, g.mul(edge, .12))
    return g.finish(c, r, 0., h, .0004)


def hose(name, col=hexc('2a2a2b'), braid=True, thread=hexc('8a2f1c')):
    """Woven hose cover using the aux uv."""
    g = N(name)
    u, v = g.aux()
    k = 6.2832
    a = g.math('SINE', g.add(g.mul(u, k * 6), g.mul(v, k * 260)))
    b = g.math('SINE', g.sub(g.mul(u, k * 6), g.mul(v, k * 260)))
    w = g.mx(a, b)
    mid = g.noise(60, 4, .6)
    c = g.mix(tuple(x * .35 for x in col), col, g.step(w, .1, .8))
    tr = g.step(g.math('SINE', g.add(g.mul(u, k), g.mul(v, k * 43))), .80, .86)
    c = g.mix(c, thread, g.mul(tr, .85))
    c = g.mix(c, hexc('5b5348'), g.mul(g.step(mid, .48, .7), .4))
    c = g.mix(c, GRIME, g.mul(_cav(g, .01), .7))
    return g.finish(c, g.add(.62, g.mul(g.sub(mid, .5), .3)), 0., w, .0006)


def plain(name, col, rough=.5, metallic=0., emit=None, grime=.4):
    g = N(name)
    mid, fine = g.noise(80, 5, .65), g.noise(500, 3, .6)
    c = g.mix(col, tuple(x * .7 for x in col), g.step(mid, .42, .66))
    c = g.mix(c, GRIME, g.mul(g.mx(_cav(g, .008), g.step(mid, .60, .78)), grime))
    r = g.add(rough, g.mul(g.sub(mid, .5), .3))
    return g.finish(c, r, metallic, fine, .0001, emit=emit)


def stencil(name, col, under, wear=.5):
    """Worn stencilled paint, showing `under` where it has rubbed off."""
    g = N(name)
    mid, chip = g.noise(60, 6, .7), g.noise(260, 5, .7)
    w = g.step(g.add(g.mul(mid, .6), g.mul(chip, .4)), .50 + .1 * (1 - wear), .545 + .1 * (1 - wear))
    c = g.mix(col, under, w)
    return g.finish(c, g.lerp(.55, .5, w), 0., g.sub(1., w), .0002)


def glow(name, col, strength=1., pattern=None):
    """Emissive surface; the strength is applied by the exporter."""
    g = N(name)
    n = g.noise(90, 4, .7)
    e = g.mix(tuple(x * .25 for x in col), col, g.step(n, .3, .6))
    if pattern == 'amber':
        ve = g.voro(130, 'DISTANCE_TO_EDGE')
        deep = g.noise(45, 6, .7, 1.2)
        e = g.mix(tuple(x * .06 for x in col), col, g.step(deep, .42, .74))
        e = g.mix(e, hexc('ffb257'), g.mul(g.step(ve, .10, .0), g.step(deep, .42, .7)))
        c = g.mix(hexc('5a1206'), hexc('c4541a'), deep)
        return g.finish(c, g.lerp(.12, .4, n), 0., g.add(g.mul(deep, 2.), g.step(ve, 0., .1)), .0012, emit=e)
    return g.finish(tuple(x * .5 for x in col), .35, 0., None, emit=e)


def tape(name, col=hexc('2b2622')):
    """Cloth tape wound around the aux v axis."""
    g = N(name)
    u, v = g.aux()
    t = g.math('FRACT', g.add(g.mul(v, 1 / .017), u))
    mid = g.noise(70, 5, .6)
    weave = g.math('SINE', g.mul(v, 5200))
    lap = g.step(t, .93, 1.)
    c = g.mix(col, tuple(min(1, x * 2.6) for x in col), g.step(mid, .42, .7))
    c = g.mix(c, tuple(x * .3 for x in col), g.mul(lap, .9))
    c = g.mix(c, GRIME, g.mul(_cav(g, .006), .6))
    h = g.add(g.mul(t, 2.4), g.add(g.mul(weave, .10), g.mul(mid, .8)))
    return g.finish(c, g.add(.72, g.mul(g.sub(mid, .5), .3)), 0., h, .0006)


def ceramic(name, col=hexc('c9c0ab')):
    g = N(name)
    mid, big = g.noise(60, 5, .65), g.noise(16, 4, .6)
    crack = g.step(g.voro(55, 'DISTANCE_TO_EDGE', vec=None), .018, .0)
    crack = g.mul(crack, g.step(big, .5, .56))
    c = g.mix(col, tuple(x * .55 for x in col), g.step(mid, .45, .7))
    c = g.mix(c, hexc('2a1a12'), g.mx(crack, g.mul(g.step(g.add(_cav(g, .01), g.mul(big, .3)), .3, .7), .9)))
    return g.finish(c, g.add(.32, g.mul(g.sub(mid, .5), .5)), 0., g.sub(g.mul(mid, .3), crack), .0004)


def wood(name, col=hexc('5a3318')):
    g = N(name)
    gr = g.noise(60, 6, .7, 1.2, stretch=(1, .07, 1))
    mid = g.noise(30, 4, .6)
    c = g.mix(col, tuple(x * .35 for x in col), g.step(gr, .42, .62))
    c = g.mix(c, tuple(min(1, x * 1.9) for x in col), g.mul(_edges(g), .7))
    c = g.mix(c, GRIME, g.mul(g.mx(_cav(g), g.step(mid, .55, .75)), .6))
    return g.finish(c, g.add(.48, g.mul(g.sub(gr, .5), .5)), 0., gr, .0005)


STEEL = hexc('9b9a97')


def library():
    """Every named material. Built lazily by get()."""
    return {
        'steel': lambda: metal('steel', hexc('8d8b87'), hexc('6a6764'), .36, .6, .10),
        'cleansteel': lambda: metal('cleansteel', hexc('b4b3b0'), hexc('8f8d8a'), .24, .6, .0, .5),
        'rawsteel': lambda: metal('rawsteel', hexc('7d7973'), hexc('56524d'), .42, .9, .42, .8, bump=.0006),
        'dark': lambda: metal('dark', hexc('3a3a3c'), hexc('28282a'), .44, .8, .05),
        'brass': lambda: metal('brass', hexc('ae8a48'), hexc('7d6030'), .40, .5, 0., .9, tarnish=hexc('47371f')),
        'copper': lambda: metal('copper', hexc('c4754a'), hexc('8d4a2c'), .30, .7, 0., .7, tarnish=hexc('4b2a22')),
        'teal': lambda: paint('teal', hexc('2f5f5b'), .55),
        'red': lambda: paint('red', hexc('8c2a1b'), .6),
        'redmine': lambda: paint('redmine', hexc('5e1f17'), 1.1, grime=1.),
        'redworn': lambda: paint('redworn', hexc('8c2a1b'), .95, grime=.9),
        'ochre': lambda: paint('ochre', hexc('b98326'), .55),
        'grey': lambda: paint('grey', hexc('5f6462'), .5),
        'olive': lambda: paint('olive', hexc('4d5138'), .55),
        'cream': lambda: paint('cream', hexc('b7ac8d'), .5),
        'rubber': lambda: rubber('rubber'),
        'griprub': lambda: rubber('griprub', (.022, .021, .021), 'diamond'),
        'ribrub': lambda: rubber('ribrub', (.022, .021, .021), 'rib'),
        'redrub': lambda: rubber('redrub', hexc('6b1d14'), None, .6),
        'hose': lambda: hose('hose'),
        'dial': lambda: plain('dial', hexc('d8cfb4'), .4, 0., emit=hexc('8a5722'), grime=.35),
        # printed plastic: too thin for the paint shader, whose edge wear would cover it
        'card': lambda: plain('card', hexc('cfcabb'), .35, 0., grime=.5),
        'cardred': lambda: plain('cardred', hexc('9c2a1c'), .35, 0., grime=.4),
        'cardgrey': lambda: plain('cardgrey', hexc('767f80'), .35, 0., grime=.4),
        'dial_dim': lambda: plain('dial_dim', hexc('d8cfb4'), .4, 0., emit=tuple(x * .04 for x in hexc('8a5722')), grime=.35),
        'ink': lambda: plain('ink', hexc('151310'), .5),
        'dialred': lambda: plain('dialred', hexc('b3200f'), .45, emit=hexc('5a0c05')),
        'stencil': lambda: stencil('stencil', hexc('d9d2bb'), hexc('2b5552')),
        'stencil_dk': lambda: stencil('stencil_dk', hexc('191613'), hexc('6d6a65'), .6),
        'tape': lambda: tape('tape'),
        'ceramic': lambda: ceramic('ceramic'),
        'wood': lambda: wood('wood'),
        'void': lambda: plain('void', (.006, .006, .006), .9, grime=0.),
        'fluid': lambda: glow('fluid', hexc('35ff9a')),
        'ember': lambda: glow('ember', hexc('ff5a2a')),
        'arcglow': lambda: glow('arcglow', hexc('5ab4ff')),
        'heat': lambda: glow('heat', hexc('ff9a2e')),
        'wax': lambda: plain('wax', hexc('a3271a'), .42, grime=.7),
        'paper': lambda: plain('paper', hexc('c9bd9c'), .75, grime=.8),
        'white': lambda: paint('white', hexc('b9b6a8'), .4),
        'glass': lambda: plain('glass', hexc('24332f'), .08, grime=.3),
        'cable': lambda: hose('cable', hexc('26221f'), thread=hexc('b08a2a')),
        # Tully, painted like a boat
        'hull': lambda: paint('hull', hexc('c3b896'), .62, s=.45, dent=.010, col2=hexc('9a9075'), grime=.8),
        'hullred': lambda: paint('hullred', hexc('7e2d1e'), .60, s=.45, dent=.008, grime=.8),
        'patchteal': lambda: paint('patchteal', hexc('35645f'), .55, s=.45, dent=.005),
        'patchochre': lambda: paint('patchochre', hexc('b57f28'), .60, s=.45, dent=.006),
        'patchgrey': lambda: paint('patchgrey', hexc('666b69'), .55, s=.45, dent=.005),
        'stencil_blk': lambda: stencil('stencil_blk', hexc('1d1c1b'), hexc('a89d80'), .55),
        'iris': lambda: glow('iris', hexc('ffb765')),
        'lamp': lambda: plain('lamp', hexc('d9d3bf'), .2, emit=hexc('6a5f48')),
        'rag': lambda: plain('rag', hexc('8f2a1d'), .85, grime=.5),
        'crust': lambda: plain('crust', hexc('3b2c24'), .9, grime=.6),
        'bone': lambda: ceramic('bone', hexc('c8b998')),
        'screen': lambda: plain('screen', hexc('0c1a1c'), .15, emit=hexc('0d3038'), grime=.2),
        'screenline': lambda: glow('screenline', hexc('7fe3e8')),
        'amber': lambda: glow('amber', hexc('f03c08'), pattern='amber'),
    }


_cache = {}


def get(name):
    if name not in _cache or _cache[name].m.name not in bpy.data.materials:
        _cache[name] = library()[name]()
    return _cache[name]
