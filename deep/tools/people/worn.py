"""Puts Kit, Lamb, Dobbs and Anselm into their clothes: paint, relief and triangle budget of every piece from outfits.py."""
import numpy as np
import paint
from flesh import F, sstep

KNITTED = ((36, 70, 72), (222, 206, 170), (176, 74, 46), (206, 150, 60))      # Anselm's wools: ground, cream, rust, ochre
YOKE = ['1.......1.......', '.1.....1.1.....1', '..1...1...1...1.', '...1.1.....1.1..', '....1.......1...', '2222222222222222', '................', '..3...3...3...3.', '.333.333.333.333', '..3...3...3...3.', '................',
        '2222222222222222', '....1.......1...', '...111.....111..', '..11.11...11.11.', '.11...11.11...11', '..11.11...11.11.', '...111.....111..', '....1.......1...', '2222222222222222']


def fly(q):
    """The front seam of a pair of trousers, metres."""
    x = q.P[:, 0]
    on = (q.P[:, 1] > .04) & (q.P[:, 2] > .84)
    return on * (sstep(.026, .024, x) * sstep(-.002, .0, x) * F(.0009) - np.exp(-((x - .021) / .0008) ** 2) * F(.0004))


def placket(q):
    """The buttoned edge of a shirt."""
    x = np.abs(q.P[:, 0])
    on = q.P[:, 1] > .04
    return on * (sstep(.016, .014, x) * F(.0009) - np.exp(-((x - .0118) / .0008) ** 2) * F(.0004))


def kit(m, d):
    rust, worn = (186, 122, 42), (214, 172, 108)
    shirt = paint.cloth(rust, worn, wear=.6, dirt=.22, low=.2, extra=paint.flannel((92, 40, 30), (232, 212, 164)))
    olive = paint.cloth((84, 86, 60), (138, 138, 104), wear=.8, dirt=.42, low=.55)
    m.cloth('shirt', d['shirt'], shirt, paint.twill(seam=placket), 2300, uvw=.9)
    m.cloth('collar', d['collar'], shirt, paint.twill(), 380, uvw=.9)
    m.cloth('cuffs', d['cuffs'], shirt, paint.twill(crumple=.0009), 380, uvw=.8)
    m.cloth('trousers', d['trousers'], olive, paint.twill(seam=fly), 1500, uvw=.7)
    m.cloth('waist', d['waist'], olive, paint.twill(), 200, uvw=.6)
    m.cloth('braces', d['braces'], paint.cloth((146, 38, 30), (190, 92, 76), dirt=.2), paint.canvas(), 420, uvw=.6)
    m.cloth('pocket', d['pocket'], shirt, paint.twill(), 110, uvw=.8)
    m.cloth('pencils', d['pencils'], paint.plain((206, 152, 40), .4, vary=.5), None, 280, uvw=.6)
    m.cloth('tube', d['tube'], paint.leather((92, 66, 42), (150, 116, 80)), paint.canvas(), 340, uvw=.7)
    m.cloth('charts', d['charts'], paint.paper, None, 460, uvw=.7)
    m.cloth('strap', d['strap'], paint.leather((74, 50, 32), (136, 100, 66)), paint.grain, 260, uvw=.6)
    m.cloth('boots', d['boots'], paint.leather((128, 82, 44), (184, 140, 92)), paint.grain, 480, uvw=.7, crease=False)
    m.cloth('soles', d['soles'], paint.plain((46, 38, 32), .85, vary=.3), None, 260, uvw=.4)
    m.cloth('laces', d['laces'], paint.plain((176, 60, 40), .9), None, 240, uvw=.4)


def lamb(m, d):
    white = paint.cloth((212, 212, 206), (232, 232, 226), wear=.2, dirt=.16, low=.0, soil=(150, 134, 108))
    suit = paint.cloth((66, 70, 80), (98, 102, 112), wear=.5, dirt=.26, low=.42, extra=paint.pinstripe((130, 134, 144)))
    m.cloth('shirt', d['shirt'], white, paint.twill(.8, .00007, .0003), 1900, uvw=.8)
    m.cloth('collar', d['collar'], white, paint.twill(.8, .00007), 420, uvw=1)
    m.cloth('cuffs', d['cuffs'], white, paint.twill(.8, .00007), 300, uvw=.8)
    m.cloth('trousers', d['trousers'], suit, paint.twill(.8, seam=fly), 1500, uvw=.7)
    m.cloth('waistcoat', d['waistcoat'], suit, paint.twill(.8), 1300, uvw=.9)
    m.cloth('tie', d['tie'], paint.cloth((26, 96, 98), (70, 140, 138), wear=.2, dirt=.05, rough=.55, extra=paint.pinstripe((206, 176, 92), .011)), paint.twill(1.4), 220, uvw=1)
    m.cloth('buttons', d['buttons'], paint.plain((30, 28, 28), .3), None, 130, uvw=.6)
    m.cloth('pocket', d['pocket'], suit, paint.twill(.8), 60, uvw=.7)
    m.cloth('pens', d['pens'], paint.plain((24, 48, 120), .25), None, 110, uvw=.6)
    m.cloth('garters', d['garters'], paint.cloth((40, 40, 46), dirt=.1), paint.canvas(), 200, uvw=.6)
    m.cloth('shoe', d['shoe'], paint.leather((34, 24, 22), (84, 66, 58), scuff=.25, rough=.28), paint.grain, 260, uvw=.8, crease=False)
    m.cloth('soles', d['soles'], paint.plain((36, 30, 27), .8, vary=.3), None, 140, uvw=.4)
    m.cloth('laces', d['laces'], paint.plain((26, 24, 24), .8), None, 90, uvw=.4)
    m.cloth('welly', d['welly'], paint.rubber((44, 84, 42)), None, 560, uvw=.7, crease=False)
    m.cloth('wsole', d['wsole'], paint.plain((150, 120, 74), .8, vary=.3), None, 140, uvw=.4)


def dobbs(m, d):
    blue = paint.cloth((156, 168, 182), (196, 204, 212), wear=.4, dirt=.14, low=.0)
    wine = (122, 54, 50)
    m.cloth('shirt', d['shirt'], blue, paint.twill(.8, .00008, seam=placket), 1100, uvw=.8)
    m.cloth('collar', d['collar'], blue, paint.twill(.8, .00008), 380, uvw=.9)
    m.cloth('trousers', d['trousers'], paint.cloth((106, 90, 68), (150, 132, 106), wear=.7, dirt=.25, low=.35), paint.cord(), 1500, uvw=.7)
    m.cloth('waist', d['waist'], paint.leather((62, 42, 30), (120, 88, 62)), paint.grain, 90, uvw=.6)
    m.cloth('cardigan', d['cardigan'], paint.wool(wine, .0052, dirt=.16), paint.knit(.0052, .0008), 2700, uvw=1)
    m.cloth('rib', d['rib'], paint.wool((104, 44, 42), .0048, dirt=.16), paint.knit(.0048, .0008, ribs=2), 900, uvw=.9)
    m.cloth('buttons', d['buttons'], paint.plain((150, 112, 68), .3), None, 130, uvw=.6)
    m.cloth('slippers', d['slippers'], paint.cloth((62, 74, 100), (110, 120, 140), wear=.7, dirt=.4, rough=.95, extra=paint.flannel((40, 40, 60), (170, 150, 110), .03)), paint.canvas(), 440, uvw=.7, crease=False)
    m.cloth('soles', d['soles'], paint.plain((126, 104, 78), .9, vary=.3), None, 240, uvw=.4)
    m.cloth('phones', d['phones'], paint.plain((32, 30, 29), .42, vary=.2), None, None, uvw=.9)


def anselm(m, d):
    h = m.height
    ground, cream, rust, ochre = KNITTED
    size = .0082
    bands = [(.665 * h, (cream, rust, ochre), YOKE)]
    m.cloth('jumper', d['jumper'], paint.wool(ground, size, dirt=.2, bands=bands), paint.knit(size, .0012), 3300, uvw=1)
    m.cloth('rib', d['rib'], paint.wool(cream, .0074, dirt=.3), paint.knit(.0074, .0011, ribs=2), 1150, uvw=.8)
    m.cloth('trousers', d['trousers'], paint.cloth((74, 62, 50), (124, 108, 88), wear=.9, dirt=.5, low=.7), paint.canvas(1.3, .0002, seam=fly), 1500, uvw=.7)
    m.cloth('boots', d['boots'], paint.leather((52, 40, 33), (122, 100, 80), scuff=.9), paint.grain, 500, uvw=.7, crease=False)
    m.cloth('soles', d['soles'], paint.plain((40, 35, 31), .85, vary=.3), None, 260, uvw=.4)
    m.cloth('laces', d['laces'], paint.plain((160, 132, 84), .9), None, 240, uvw=.4)


# -- things in the hand: meshes of their own, named <who>_<obj> in the file, so that a clip's "hide" and "show" can switch them

def _form(q):
    """A Halden form: ruled lines, a crest nobody reads, a red stamp on the top sheet."""
    c, r, m = paint.paper(q)
    u = q.uv * 100
    n = paint.noise(np.c_[u, u[:, :1] * 0].astype(F), .9, 6)
    text = (np.mod(u[:, 1], .9) < .34) * (np.mod(u[:, 0] * .31 + np.floor(u[:, 1] / .9) * .37, 1) < .86) * (n > -.35)
    c = c * .6 + .4 * np.array([.74, .72, .66], F)
    return (c * (1 - .55 * text)[:, None]).astype(F), r, m


def props(m, d):
    k = dict(uvw=.8, tset=2)
    if 'pencil' in d:
        m.cloth('pencil', d['pencil'], paint.plain((206, 152, 40), .4, vary=.3), None, 40, obj='pencil', **k)
    if 'board' in d:
        m.cloth('board', d['board'], paint.leather((96, 66, 40), (140, 106, 70), rough=.5), None, 90, obj='clipboard', **k)
        m.cloth('forms', d['forms'], _form, None, 200, obj='clipboard', **k)
        m.cloth('clip', d['clip'], paint.steel, None, 110, obj='clipboard', **k)
        m.cloth('pen', d['pen'], paint.plain((22, 40, 104), .25), None, 50, obj='pen', **k)
    if 'stamp' in d:
        m.cloth('stamp', d['stamp'], paint.leather((122, 70, 38), (170, 120, 74), rough=.35), None, 180, obj='stamp', **k)
        m.cloth('stampfoot', d['stampfoot'], paint.leather((98, 60, 36), (150, 104, 64)), None, 80, obj='stamp', **k)
    if 'knitting' in d:
        ac = m.palm('_l')[1]
        rust, cream, ochre = (176, 74, 46), (222, 206, 170), (206, 150, 60)
        stripe = [(z, (cream, ochre), ['1' * 8] * 5) for z in (.10, .30)] + [(z, (cream, ochre), ['2' * 8] * 3) for z in (.20, .40)]
        top = float((d['knitting']['v'] @ ac).max())
        m.cloth('knitting', d['knitting'], paint.wool(rust, .0060, dirt=.05, bands=stripe, height=lambda p: top - p @ ac.astype(F)), paint.knit(.0060, .0010), 520, obj='knitting', **k)
        m.cloth('needles', d['needles'], paint.plain((182, 132, 78), .3), None, 160, obj='knitting', **k)
