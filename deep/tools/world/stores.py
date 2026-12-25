"""Steel crates, drums, pipes, pallets and the pillar, made like steelware.py: frame, size and front (-z) of the pieces they stand in for."""
import math

import numpy as np

import fittings as F
from fittings import BARE, CONCRETE, STEEL, TEAL, bolt, plain, sheet, wave
from solids import Mesh, euler, fillet, look_basis, smooth_path

GREY, BRASS, RUST, HAZARD = "mat_steel_painted_grey", "mat_brass", "mat_rust", "mat_hazard"


def crate_steel():
    """A pressed case: ribs and a flat field for the stencil (adopt_scans.gd STAYS), a lid with a rolled lip, over-centre catches, dropped handles."""
    m = Mesh(); y0, y1 = .150, .742
    plain(m, "steel_dark", (-.66, y0 + .01, -.365), (.66, y1, .365), 0, .8)
    def flank(w, z, seed, ribs):
        """A long side or an end, front at -z, before it is turned into place."""
        s = Mesh(); xs = np.unique(np.r_[-w, -w + .004, -w + .016, w - .016, w - .004, w, *[x + q for x in ribs for q in (-.052, -.040, -.030, 0, .030, .040, .052)], np.linspace(-w + .05, w - .05, 9)])
        ys = np.r_[y0, y0 + .004, y0 + .016, np.linspace(y0 + .05, y1 - .05, 7), y1 - .016, y1 - .004, y1]
        X, Y = np.meshgrid(xs, ys, indexing="ij"); near = np.minimum.reduce([X + w, w - X, Y - y0, y1 - Y])
        rib = np.max([np.clip((.052 - np.abs(X - x)) / .022, 0, 1) for x in ribs], 0) * np.clip((near - .012) / .03, 0, 1)
        rng = np.random.default_rng(seed); dent = 0 * X
        for _ in range(3):
            cx, cy, r = rng.uniform(-w, w), rng.uniform(y0, y1), rng.uniform(.05, .12); dent += rng.uniform(.004, .012) * np.exp(-((X - cx) ** 2 + (Y - cy) ** 2) / r ** 2)
        D = z + .016 * rib - .010 * np.clip(1 - near / .010, 0, 1) - dent
        sheet(s, TEAL, np.stack([X, Y, -D], -1), wear=np.clip(.75 * (near < .010) + .55 * (rib > .9) * np.clip(wave(X, Y, seed + 1, .3, 3) + .3, 0, 1), 0, 1), grime=.15 + .35 * np.clip(1 - (Y - y0) / .15, 0, 1), runs=F.runs_down(X, Y, y0, y1, seed + 2, .35))
        return s
    m.merge(flank(.690, .384, 800, (-.445, .445))); m.merge(flank(.690, .384, 804, (-.445, 0, .445)), rot=180)
    for a, k in ((90, 808), (-90, 812)):
        m.merge(flank(.390, .684, k, (-.2, .2)), rot=a)
    # Rolled rims, foot and head; skids; the lid
    for y, h, o in ((.140, .022, .010), (.722, .020, .010)):
        for a, b in (((-.70, -.40), (.70, -.382)), ((-.70, .382), (.70, .40)), ((-.70, -.40), (-.682, .40)), ((.682, -.40), (.70, .40))):
            m.span(BARE, (a[0], y, a[1]), (b[0], y + h, b[1]), bevel=.005, wear=.8, grime=.25)
    for x in (-.5, .5):
        m.span(BARE, (x - .062, .010, -.395), (x + .062, .030, .395), bevel=.006, wear=.8, grime=.5)
        for s in (-1, 1):
            m.span(BARE, (min(x + s * .055, x + s * .064), .012, -.39), (max(x + s * .055, x + s * .064), .142, .39), bevel=.003, wear=.6, grime=.5)
        plain(m, "rubber", (x - .064, 0, -.38), (x + .064, .011, .38), 0, .6)
    plain(m, BARE, (-.69, .136, -.39), (.69, .146, .39), .1, .8)
    F.slab(m, GREY, 1.420, .820, .752, .800, .030, .008, wear=.8, grime=.25); F.slab(m, GREY, 1.28, .68, .796, .814, .06, .010, wear=.5, grime=.3, under=False)
    for x in (-.32, .32):
        F.slab(m, GREY, .13, .60, .808, .820, .03, .005, pos=(x, 0), wear=.9, grime=.2, under=False)
    for x in (-.25, .25):       # catches: plate, lever, the wire loop up over the lid's lip
        m.span(BRASS, (x - .032, .600, -.404), (x + .032, .735, -.392), bevel=.003, wear=.6, grime=.25); m.box(BRASS, (.040, .100, .008), (x, .660, -.413), euler(x=-5), bevel=.003, wear=.9)
        m.tube(STEEL, fillet([(x - .017, .650, -.420), (x - .017, .772, -.420), (x + .017, .772, -.420), (x + .017, .650, -.420)], .008, 3), .003, 6, wear=.8)
        m.span(GREY, (x - .026, .762, -.424), (x + .026, .784, -.405), bevel=.004, wear=.8); m.rod(STEEL, (x - .030, .705, -.408), (x + .030, .705, -.408), .005, 8, wear=.8)
        m.rod(STEEL, (x - .05, .768, .412), (x + .05, .768, .412), .009, 10, wear=.7, grime=.3)
    for s in (-1, 1):
        for z in (-.115, .115):
            m.span(BARE, (min(s * .70, s * .716), .470, z - .022), (max(s * .70, s * .716), .535, z + .022), bevel=.004, wear=.8, grime=.3)
        m.tube(STEEL, fillet([(s * .716, .500, -.115), (s * .732, .400, -.110), (s * .732, .400, .110), (s * .716, .500, .115)], .025, 4), .0085, 8, wear=.8, grime=.2)
    return m


def drum(m, mat, seed, foul, dents=1.0):
    """A 200 litre drum somebody has kicked: rolled chines, two hoops, a sunken lid with its bungs."""
    a = np.linspace(0, 2 * math.pi, 33)
    y = np.r_[.004, .012, .022, .030, np.linspace(.05, .27, 5), .285, .297, .309, .321, .333, np.linspace(.35, .55, 5), .567, .579, .591, .603, .615, np.linspace(.64, .85, 5), .868, .878, .886, .894]
    r = np.where(y < .026, .299, .288) ; r = np.where(y > .872, .299, r)
    for h in (.309, .591):
        r = r + .0125 * np.clip(1 - np.abs(y - h) / .022, 0, 1) ** .7 * (np.abs(y - h) < .022)
    A, Y = np.meshgrid(a, y, indexing="ij"); R = np.broadcast_to(r, A.shape).copy()
    rng = np.random.default_rng(seed)
    for _ in range(5):
        c, h, w, k = rng.uniform(0, 6.28), rng.uniform(.10, .8), rng.uniform(.05, .13), dents * rng.uniform(.008, .026)
        q = np.angle(np.exp(1j * (A - c))) * .29; R -= k * np.exp(-(q ** 2 + (Y - h) ** 2) / w ** 2)
    X, Z = np.cos(A) * R, np.sin(A) * R
    p = np.stack([X, Y, Z], -1); ring = np.stack([A * .29, Y], -1)
    w = np.maximum(foul * np.clip(wave(ring[..., 0], Y * .45, seed + 1, .5, 3) + .35, 0, 1), .85 * np.clip(1 - Y / (.10 + .05 * np.sin(A * 3 + seed)), 0, 1)) + .4 * np.clip(wave(ring[..., 0], Y, seed + 2, .22, 3) - .5, 0, 1); w[-1] = w[0]
    v = p.reshape(-1, 3); nv = len(y); g = np.arange(32)[:, None] * nv + np.arange(nv - 1); g = g.ravel()
    i = np.vstack([np.stack([g, g + 1, g + nv + 1], 1), np.stack([g, g + nv + 1, g + nv], 1)]); n = F.normals(v, i)
    if (n * v * (1, 0, 1)).sum() < 0:
        i, n = i[:, ::-1], -n
    n = n.reshape(33, nv, 3); n[0] = n[-1] = n[0] + n[-1]; n = n.reshape(-1, 3); n /= np.linalg.norm(n, axis=1, keepdims=True)
    hoop = (np.abs(Y - .309) < .008) | (np.abs(Y - .591) < .008) | (Y > .885) | (Y < .01)
    m.add(mat, v, n, i, (.75 * hoop * np.clip(wave(ring[..., 0], Y, seed + 3, .3, 2) + .7, 0, 1)).ravel(), (.18 + .3 * np.clip(1 - Y / .2, 0, 1)).ravel(), 0, np.clip(w, 0, .9).ravel(), np.stack([A * .145, -Y * .5], -1).reshape(-1, 2))
    m.lathe(mat, [(.299, .894), (.288, .900), (.284, .896), (.282, .882), (.12, .884), (0, .882)], seg=32, wear=.5, grime=.4)
    for x, z, q in ((.16, -.08, .034), (-.17, .06, .018)):
        m.lathe(BRASS, [(q + .006, 0), (q + .004, .006), (q, .007), (q, .014), (q * .7, .015), (q * .68, .009), (0, .009)], (x, .882, z), seg=16, wear=.7, grime=.3); m.box(BRASS, (q * 1.35, .006, .006), (x, .893, z), 30, bevel=.002, wear=.9)
    return m


def barrel():
    return drum(Mesh(), GREY, 820, .95)


def pipe_straight():
    """Two metres of water pipe out of the rack: flanged, gasketed at one end, a repair clamp round its middle."""
    m = Mesh(); z = np.linspace(-.97, .97, 13)
    a = np.linspace(0, 2 * math.pi, 25); A, Z = np.meshgrid(a, z, indexing="ij"); w = np.clip(.8 * np.clip(wave(A * .3, Z, 840, .5, 3) + .1, 0, 1) + .6 * (np.abs(Z) > .9), 0, .85); w[-1] = w[0]
    P = np.stack([.150 * np.cos(A), .150 * np.sin(A), Z], -1); N = np.stack([np.cos(A), np.sin(A), 0 * A], -1); nv = 13
    g = (np.arange(24)[:, None] * nv + np.arange(nv - 1)).ravel(); i = np.vstack([np.stack([g, g + 1, g + nv + 1], 1), np.stack([g, g + nv + 1, g + nv], 1)])
    m.add(TEAL, P.reshape(-1, 3), N.reshape(-1, 3), F.face(P.reshape(-1, 3), N.reshape(-1, 3), i), .05, .25, 0, w.ravel(), np.stack([A * .075, Z * .5], -1).reshape(-1, 2))
    for s in (-1, 1):
        r = look_basis((0, 0, s))
        m.lathe(BARE, [(.151, .935), (.168, .945), (.172, .950), (.228, .950), (.228, .985), (.175, .985), (.175, .992), (.136, .992), (.130, .985), (.130, .80)], (0, 0, 0), r, 24, wear=.8, grime=.3)
        for k in range(8):
            q = 2 * math.pi * (k + .5) / 8; c = (.200 * math.cos(q), .200 * math.sin(q))
            m.rod(BARE, (*c, s * .938), (*c, s * 1.006), .013, 6, wear=.7, grime=.35); m.rod("steel_dark", (*c, s * .944), (*c, s * .951), .019, 6, wear=.5)
        m.lathe("steel_dark", [(.130, 0), (0, .001)], (0, 0, s * .80), r, 20, wear=0, grime=1)
    m.lathe(RUST, [(.151, -.05), (.160, -.05), (.160, .05), (.151, .05)], (0, 0, 0), look_basis((0, 0, 1)), 24, wear=.4, grime=.3)
    for z0 in (-.03, .03):
        m.lathe(STEEL, [(.160, -.006), (.1635, -.006), (.1635, .006), (.160, .006)], (0, 0, z0), look_basis((0, 0, 1)), 24, wear=.8)
        m.rod(STEEL, (-.03, .168, z0), (.04, .168, z0), .005, 6, wear=.8)
    return m


def pillar():
    """Poured round its bars, its arrises gone, striped to the hip, a band of steel at either end."""
    m = Mesh(); r = .345
    for k in range(4):
        s = Mesh(); xs, ys = np.array([-r, -r + .012, -r + .035, -r + .08, -.12, .12, r - .08, r - .035, r - .012, r]), np.r_[.30, np.linspace(.42, 3.55, 24), 3.62]
        X, Y = np.meshgrid(xs, ys, indexing="ij"); e = r - np.abs(X); chip = np.clip(wave(Y, np.sign(X) * 3 + k, 850 + k // 2, .6, 3) - .35, 0, 1) * (Y > 1.32)
        D = r - .012 * np.clip(1 - e / .012, 0, 1) - .055 * chip * np.clip(1 - e / .085, 0, 1) + .003 * np.sin(np.floor(Y / .31) * 5.1 + k)
        hole = 0 * X
        if k == 0:
            q = np.hypot(X - .10, (Y - 2.35) * .8) / .20 + .25 * wave(X, Y, 855, .2, 3); hole = np.clip((1 - q) * 5, 0, 1); D = D - .035 * hole
        sheet(s, CONCRETE, np.stack([X, Y, -D], -1), grime=np.clip(.16 + .35 * np.clip(1 - (Y - .3) / .5, 0, 1) + .45 * hole + .25 * np.clip(wave(X, Y, 858 + k, .9, 3) - .3, 0, 1), 0, 1))
        if k == 0:
            for x in (.02, .16):
                s.rod(RUST, (x, 2.10, -r + .020), (x + .01, 2.62, -r + .020), .009, 7, grime=.3)
            s.rod(RUST, (-.06, 2.36, -r + .012), (.25, 2.37, -r + .012), .006, 6, grime=.3)
        # Stripes on sheet steel, bent round the foot
        X, Y = np.meshgrid(np.array([-r - .008, -r + .004, -.1, .1, r - .004, r + .008]), np.r_[.29, .30, np.linspace(.4, 1.2, 7), 1.29, 1.30], indexing="ij"); hit = np.clip(wave(X, Y, 862 + k, .35, 3) - .6, 0, 1)
        sheet(s, HAZARD, np.stack([X, Y, -(r + .010 - .008 * (np.abs(X) > r) - .016 * hit)], -1), wear=np.clip(.5 * (np.abs(X) > r - .01) + hit, 0, 1), grime=.15 + .3 * np.clip(1 - (Y - .3) / .3, 0, 1), runs=F.runs_down(X, Y, .3, 1.3, 866 + k, .3))
        for x in (-.27, .27):
            for y in (.42, 1.18):
                bolt(s, x, y, r + .009, .011)
        F.kerb(s, CONCRETE, -.41, .41, 0, .30, .41, seed=870 + k, back=.3)
        m.merge(s, rot=90 * k)
    F.slab(m, BARE, .74, .74, 3.60, 3.72, .02, .006, wear=.6, grime=.3); F.slab(m, CONCRETE, .82, .82, 3.72, 4.0, .02, .012, wear=0, grime=.3)
    return m


def pallet(boards):
    """Boards on three bearers, each a different plank, nailed."""
    wood = []
    for x in (-.60, -.40, -.20, 0, .20, .40, .60):
        t = .004 * math.sin(x * 40)
        wood.append(boards((x - .068, .119, -.598 + t), (x + .068, .141, .598 - abs(t)), 2, 1))
    for z in (-.525, 0, .525):
        wood.append(boards((-.668, .020, z - .045), (.668, .121, z + .045), 0, -3))
    for x in (-.6, 0, .6):
        wood.append(boards((x - .066, .0, -.59), (x + .066, .021, .59), 2, 1))
    m = Mesh()
    for x in (-.60, -.40, -.20, 0, .20, .40, .60):
        for z in (-.525, 0, .525):
            for q in (-.03, .03):
                m.cyl("steel_dark", .0045, .0015, (x + q, .1405, z + q * .4), seg=6, bevel=.0005, wear=.5)
    return m, wood


def barrel_teal():
    """No dents: the artist's label goes round it (adopt_scans.gd STAYS)."""
    return drum(Mesh(), TEAL, 824, .5, 0)


def barrel_group(boards):
    """Two standing, one lying across the front, on a pallet."""
    m, wood = pallet(boards)
    m.merge(drum(Mesh(), TEAL, 828, .5, 0), (-.32, .142, .30), 20); m.merge(drum(Mesh(), RUST, 832, .3), (.34, .142, .28), 200)
    lying = drum(Mesh(), GREY, 836, .9); lying.lathe(GREY, [(0, .018), (.282, .018), (.286, .004), (.299, .004)], seg=32, wear=.6, grime=.5)
    m.merge(lying, (-.45, .142 + .3015, -.33), euler(x=40) @ look_basis((1, 0, 0)))
    for x in (-.27, .27):       # chocks
        m.box("wood", (.09, .06, .05), (x, .172, -.33 + .20), euler(x=30), bevel=.004, grime=.4); m.box("wood", (.09, .06, .05), (x, .172, -.33 - .20), euler(x=-30), bevel=.004, grime=.4)
    return m, wood


def cylinder(m, mat, band, x, top, seed, z=0.0):
    """A gas bottle: a foot ring, a drawn shoulder, the neck ring, valve and handwheel. top: where the shoulder ends."""
    r = .1125
    m.lathe(mat, [(.100, .012), (.104, 0), (.1125, .002), (.1135, .050), (r, .058), (r, top - .150), (.1105, top - .125), (.103, top - .090), (.088, top - .055), (.066, top - .028), (.042, top - .010), (.034, top)], (x, 0, z), seg=28, wear=.45, grime=.25)
    m.lathe(mat, [(r + .0008, top - .262), (r + .0008, top - .255)], (x, 0, z), seg=28, wear=.9)
    if band:
        m.lathe(band, [(r + .0012, .785), (r + .0012, .895)], (x, 0, z), seg=28, wear=.3, grime=.25)
    m.lathe(BARE, [(.034, top - .004), (.036, top), (.036, top + .014), (.030, top + .018), (.020, top + .018)], (x, 0, z), seg=20, wear=.7, grime=.3)
    m.lathe(BRASS, [(.022, top + .010), (.022, top + .030), (.017, top + .034), (.017, top + .058), (.012, top + .064), (.010, top + .080)], (x, 0, z), seg=14, wear=.7, grime=.25)
    f = look_basis((0, 0, -1)); m.lathe(BRASS, [(.012, 0), (.012, .036), (.018, .038), (.018, .060), (.013, .062), (.012, .056), (0, .056)], (x, top + .044, z - .010), f, 14, wear=.7, grime=.25)
    # The wheel: a rim on four spokes
    h = top + .092; m.tube(mat, [(x + .044 * math.cos(q), h, z + .044 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 21)[:-1]], .0062, 7, closed=True, wear=.8)
    for q in (0, .5):
        a = np.array([math.cos(q * math.pi + seed), 0, math.sin(q * math.pi + seed)]) * .043; m.rod(mat, (x, h, z) - a, (x, h, z) + a, .0042, 6, wear=.8)
    m.cyl(STEEL, .009, .012, (x, h - .003, z), seg=6, bevel=.002, wear=.8)
    return m


RED, HAZ = "mat_steel_painted_red", "mat_hazard"


def gas_bottle():
    return cylinder(Mesh(), RED, HAZ, 0, 1.195, 0)


def gas_bottles():
    """Oxygen and fuel on a bottle trolley, chained, a gauge set and hoses on each."""
    m = Mesh(); cylinder(m, RED, HAZ, .135, 1.195, .4); cylinder(m, GREY, None, -.135, 1.350, 1.1)
    # Trolley: toe plate, two bent uprights that end in the grips, cross bars, bands, axle and wheels
    for s in (-1, 1):
        m.tube(TEAL, fillet([(s * .200, .030, .150), (s * .200, 1.00, .150), (s * .200, 1.33, .370), (s * .200, 1.355, .385)], .10, 6), .0135, 12, wear=.7, grime=.25)
    m.tube(TEAL, [(-.200, 1.350, .380), (.200, 1.350, .380)], .0125, 12, wear=.8); m.tube("rubber", [(-.175, 1.350, .380), (.175, 1.350, .380)], .0170, 12, grime=.35)
    F.plain(m, BARE, (-.250, .001, -.140), (.250, .009, .180), .6, .5); m.span(BARE, (-.250, 0, -.140), (.250, .034, -.133), bevel=.002, wear=.9)
    for y in (.050, .495, .945):
        m.beam(TEAL, (-.200, y, .152), (.200, y, .152), (.012, .040), (0, 1, 0), bevel=.003, wear=.6, grime=.25)
    for y in (.488, .938):      # a band that goes round both, bolted at the uprights
        q = [(-.205, y, .145), (-.255, y, .06), (-.252, y, -.050), (-.190, y, -.120), (-.100, y, -.122), (0, y, -.085), (.100, y, -.122), (.190, y, -.120), (.252, y, -.050), (.255, y, .06), (.205, y, .145)]
        m.tube(BARE, smooth_path(q, .03), .0045, 6, squash=3.2, wear=.7, grime=.3)
        for s in (-1, 1):
            m.rod(STEEL, (s * .190, y, .135), (s * .222, y, .135), .0075, 6, wear=.8)
    for s in (-1, 1):
        r = euler(z=-90 * s); m.lathe("rubber", [(.070, -.022), (.092, -.022), (.100, -.012), (.100, .012), (.092, .022), (.070, .022)], (s * .286, .100, .160), r, 28, grime=.5); m.lathe(GREY, [(.071, -.016), (.066, -.004), (.030, .002), (.026, .022), (.012, .024), (.012, .030), (0, .030)], (s * .286, .100, .160), r, 20, wear=.5, grime=.4)
        m.lathe(GREY, [(.071, .016), (.066, .004), (.030, -.002), (0, -.002)], (s * .286, .100, .160), r, 20, wear=.5, grime=.4)
    m.rod(BARE, (-.300, .100, .160), (.300, .100, .160), .0095, 10, wear=.6, grime=.4)
    # Gauges, and a hose from each hung over the handle in one loop
    for x, top, mat, hang in ((.135, 1.195, RED, .72), (-.135, 1.350, TEAL, .74)):
        y = top + .044; f = look_basis((0, 0, -1)); m.lathe(BRASS, [(.011, .055), (.020, .058), (.030, .066), (.030, .092), (.022, .100), (.010, .102), (.010, .125), (0, .125)], (x, y, -.010), f, 16, wear=.7, grime=.25)
        for s in (-1, 1):
            c = np.array([x + s * .034, y + .034, -.095]); m.rod(BRASS, (x + s * .016, y + .010, -.090), c, .0055, 8, wear=.7); fr = look_basis((s * .25, .15, -1)); m.lathe(BRASS, [(0, -.010), (.024, -.010), (.026, -.006), (.026, .008), (.022, .010), (.021, .006)], c, fr, 18, wear=.6, grime=.25)
            m.lathe("paper", [(.021, .0062), (0, .0064)], c, fr, 18, wear=0, grime=.2)
        s = 1 if x > 0 else -1; p = [(x, y - .02, -.100), (x, y - .10, -.150), (x + s * .055, y - .30, -.165), (x + s * .030, hang + .02, -.170), (x - s * .035, hang, -.168), (x - s * .055, hang + .16, -.150), (x - s * .010, hang + .28, -.142), (x + s * .045, hang + .15, -.152), (x + s * .020, hang + .045, -.150), (x - s * .02, hang + .06, -.140)]
        m.tube(mat, smooth_path(p, .025), .0072, 8, wear=0, grime=.35)
    return m


BAGS = [(.235, 0, -.12), (-.215, 0, -.125), (-.685, 0, -.145), (-.475, .15, -.135), (-.455, .45, -.015), (-.005, .45, .015), (-.45, .15, .135), (-.245, .60, .02), (-.675, 0, .12), (.225, 0, .12), (.705, .60, 0), (-.245, .30, .02), (.445, .45, .01), (-.015, .15, .15), (.445, .15, .14), (.695, 0, -.14), (.245, .30, 0), (-.24, 0, .12), (.69, .30, 0), (-.685, .60, .015), (.22, .60, -.015), (-.01, .15, -.125), (.47, .15, -.135), (.69, 0, .135), (-.70, .30, .005)]


def sandbags():
    """Every bag filled and laid by hand: slumped over the two below it, its mouth folded and sewn, some split or damp at the foot."""
    m = Mesh(); u = np.linspace(-1, 1, 19); a = np.linspace(0, 2 * math.pi, 25); U, A = np.meshgrid(u, a, indexing="ij")
    for k, (x, y, z) in enumerate(BAGS):
        g = np.random.default_rng(850 + k); full = np.clip(1 - np.abs(U) ** 5, 0, 1) ** .42; c, s = np.cos(A), np.sin(A)
        # a cushion: the sides square off, the top falls in a little where the next course sits
        lump = 1 + .035 * wave(U * .5 + k * 3, A * .3, 852 + k, .35, 2) * full; lump[:, -1] = lump[:, 0]
        W = .158 * np.sign(c) * np.abs(c) ** .72 * (.80 + .20 * full) * lump; H = .088 * np.sign(s) * np.abs(s) ** .80 * (.12 + .88 * full) * lump
        pleat = .0035 * np.sin(A * 9 + k) * np.clip((np.abs(U) - .55) / .3, 0, 1) * full
        X = U * (.258 + .006 * np.sin(A * 2 + k)); Y = .0835 + H + pleat - .008 * np.cos(U * 2.4 + g.uniform(-1, 1)) * (s > 0) * full - .006
        Y = np.maximum(Y, .0015 if y < .01 else -.004); r = euler(y=g.uniform(-4, 4)); r = r if g.random() < .5 else r @ euler(y=180)
        P = np.stack([X, Y, W + pleat], -1); v = P.reshape(-1, 3) @ r.T; n = len(a); q = (np.arange(len(u) - 1)[:, None] * n + np.arange(n - 1)).ravel()
        i = np.vstack([np.stack([q, q + 1, q + n + 1], 1), np.stack([q, q + n + 1, q + n], 1)]); N = F.normals(v, i)
        if (N * (v - v.mean(0))).sum() < 0:
            i, N = i[:, ::-1], -N
        N = N.reshape(len(u), n, 3); N[:, 0] = N[:, -1] = N[:, 0] + N[:, -1]; N = N.reshape(-1, 3); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
        dirt = np.clip(.15 + .30 * wave(U, A * .4, 880 + k, .6, 3) + (.35 if y < .01 else 0) * np.clip(-s, 0, 1) + .35 * np.clip((np.abs(U) - .9) / .1, 0, 1), 0, 1); dirt[:, -1] = dirt[:, 0]
        m.add("mat_fabric", v + (x, y, z), N, i, 0, dirt.ravel(), 0, 1, np.stack([U * .13 + k * .37, A * .055 + k * .21], -1).reshape(-1, 2))
        # The sewn mouth: a flat ear either end, with its string
        for e in (-1, 1):
            T, Q = np.meshgrid(np.linspace(-1, 1, 9), np.linspace(0, 1, 3), indexing="ij"); d = .026 if e > 0 else .012
            E = np.stack([e * (.250 + d * Q), .078 - .010 * Q + .005 * np.sin(T * 5 + k), T * .122 * (1 - .06 * Q)], -1) @ r.T + (x, y, z)
            for o in (1, -1):
                sheet(m, "mat_fabric", E + (0, .0012 * o, 0), out=(0, o, 0), grime=.45, uv=np.stack([Q * .02 + k * .37, T * .06], -1).reshape(-1, 2))
            if e > 0:
                m.tube("linen", [np.array([.262, .0755 + .005 * math.sin(t * 5 + k) + .002 * (-1) ** j, t * .118]) @ r.T + (x, y, z) for j, t in enumerate(np.linspace(-1, 1, 15))], .0013, 4, grime=.5)
    return m


PIECES = {f.__name__: f for f in (crate_steel, barrel, barrel_teal, gas_bottle, gas_bottles, sandbags, pipe_straight, pillar)}
