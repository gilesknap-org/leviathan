"""What each of the cast wears, as meshes on the posed figure. Paint lives in person.py."""
import numpy as np
import cloth
import gear
import lowpoly
from clay import unit
from cloth import tris
from flesh import F, noise, sstep
from wear import HANDS, add, around, band, boundary, grid, hull, outward, piece, ribbon, shell, thicken


def loops(g):
    """The openings of a garment by name."""
    out = {}
    for l in boundary(g['hf']):
        c = g['hv'][l].mean(0)
        if len(l) < 20:
            continue
        s = '_r' if c[0] > 0 else '_l'
        out['neck' if abs(c[0]) < .04 and c[2] > 1 else ('sleeve' if c[2] > .5 else 'hem') + s] = g['hv'][l]
    return out


def collar(fit, g, loop, stand=.026, fall=.046, open_=.36, point=.45, seed=1):
    """A shirt collar lying open: up round the neck, over, and down on the shoulders, longer at the points."""
    n = 44
    P, e1, e2, ax = around(loop, 200)
    t = np.linspace(open_, 2 * np.pi - open_, n)
    base = np.stack([np.interp(t, np.linspace(0, 2 * np.pi, 201), P[:, i]) for i in range(3)], 1)
    for _ in range(12):                                            # the neck of a garment is cut in steps; a collar is not
        base[1:-1] = base[1:-1] * .5 + (base[:-2] + base[2:]) * .25
    c = loop.mean(0)
    base = c + (base - c) * [.87, .87, 1] + [0, 0, .004]
    out = unit((base - c) * [1, 1, 0])
    tip = np.exp(-(np.minimum(t - open_, 2 * np.pi - open_ - t) / .30) ** 2)
    rows = [(-.002, -.006), (.001, stand * .5), (.004, stand), (.009, stand * 1.16), (.014, stand * 1.0), (.019, stand * .45), (.024, stand * -.25), (.028, stand * -.95)]
    G = []
    for k, (o, u) in enumerate(rows):
        s = k / (len(rows) - 1)
        q = base + out * o + np.array([0, 0, 1.0]) * u
        q += (out * .010 + np.array([0, .012, -.030])) * (tip * point * 2 * sstep(.45, 1, s))[:, None]
        G.append(q)
    v, f, uv = grid(np.array(G))
    f, uv = outward(v, f, uv, c)
    f, uv, (v,) = lowpoly.subdivide(f, uv, v)
    solid = cloth.Solid((fit.v, fit.skin), (g['hv'], g['hf']))
    v = v.astype(float) + unit(np.c_[(v - c)[:, :2], v[:, 2] * 0]) * (.0025 * noise(v.astype(F), 40, seed))[:, None]
    hold = sstep(.034, .010, np.linalg.norm(v - v[np.array([np.argmin(((v - b) ** 2).sum(1)) for b in base])][np.argmin(((v[:, None] - base[None]) ** 2).sum(-1), 1)], axis=1))
    v = cloth.drape(v, f, solid, steps=14, g=.12, keep=.10, pin=hold * .9, gap=.0045, bend=.04)
    v, f, uv = thicken(v, f, uv, .0032)
    return piece(v, f, uv, fit.borrow(v, 'chest', 'neck', 'shoulder', src=g))


def cuffs(fit, g, op, tall=.046, thick=.011, seed=3, bones=('upperarm',)):
    """Sleeves rolled up above the elbow."""
    ps = []
    for s in ('_r', '_l'):
        a, b = [np.asarray(fit.m.seg[k + s][0], float) for k in ('upperarm', 'forearm')]
        ax = unit(b - a)
        v, f, uv = band(op['sleeve' + s], tall, thick, ax, 30, seed, up=-.012, start=(0, 1, 0), lumpy=.35)
        ps.append(piece(v, f, uv, fit.borrow(v, *bones, src=g)))
        seed += 1
    return add(*ps)


def apron(fit, g, over=None, top=1.205, waist=.985, hem=.47, bib=.125, side=.255, seed=5):
    """A canvas bib apron, its neck strap, and its ties with a bow behind."""
    k = fit.m.height / 1.63
    top, waist, hem, bib, side = [a * k for a in (top, waist, hem, bib, side)]
    pts = g['hv']
    body = pts[fit.of(g['hW'], 'upperarm', 'forearm') < .45]
    z = np.linspace(top, hem, 38)
    ang = np.linspace(-1.9, 1.9, 61)
    c = np.array([0, .02])
    R = shell(body, z, ang, c)
    H = hull(R, ang)
    R += (H - R) * sstep(waist, waist - .12 * k, z)[:, None] * sstep(1.75, 1.2, np.abs(ang))
    u = np.linspace(-1, 1, 25)
    G = []
    for i, zz in enumerate(z):
        w = bib + (side - bib) * sstep(top - .10 * k, waist, zz) if zz > waist else side + .02 * (waist - zz) / (waist - hem)
        s = np.r_[0, np.cumsum(np.hypot(np.diff(R[i] * np.sin(ang)), np.diff(R[i] * np.cos(ang))))]
        s -= np.interp(0, ang, s)
        a = np.interp(u * w, s, ang)
        r = np.interp(a, ang, R[i]) + .010 + .010 * sstep(waist, hem, zz)
        G.append(np.stack([c[0] + r * np.sin(a), c[1] + r * np.cos(a), np.full(25, zz)], 1))
    v, f, uv = grid(np.array(G))
    f, uv = outward(v, f, uv, np.array([0, -.05, .9]))
    row, col = np.repeat(np.arange(38), 25), np.tile(np.abs(u), 38)
    iw = int(np.abs(z - waist).argmin())
    hold = np.maximum((row == 0) * (col > .9), (np.abs(row - iw) < 1) * (col > .9)).astype(float)
    solid = cloth.Solid((g['hv'], g['hf']), keep=lambda p, n: (p[:, 2] > waist - .10 * k) | (n[:, 1] > .45) | (np.abs(p[:, 0]) > .15 * k))      # it does not feel the inside of the legs
    for l in range(2):
        v = cloth.drape(v, f, solid, slack=lambda a, d: 1.0 + .05 * np.abs(d[:, 0]) * sstep(waist - .02, hem, a[:, 2]) + .012, steps=(60, 30)[l], g=(.35, .25)[l], inner=12, pin=np.clip(hold, 0, 1), keep=(.03, .015)[l], gap=.0075, bend=(.05, .02)[l], seed=seed + l)
        if not l:
            low = v, f, uv
            f, uv, (v, hold) = lowpoly.subdivide(f, uv, v, hold[:, None])
            v, hold = v.astype(float), hold[:, 0]
    n1 = len(low[0])

    def weigh(v):
        W = np.zeros((len(v), len(fit.m.names)), F)
        i = fit.m.names.index
        t = .95 * sstep(waist - .08 * k, waist - .34 * k, v[:, 2])
        x = sstep(-.11, .11, v[:, 0])
        up = fit.borrow(v, 'hips', 'spine', 'chest', src=g)
        W += up * (1 - t)[:, None]
        W[:, i('thigh_r')] += t * x
        W[:, i('thigh_l')] += t * (1 - x)
        s = .95 * sstep(.02, .085, np.abs(v[:, 0]))[:, None]          # over hips and thighs it goes with the cloth beneath, or a seated leg comes through
        return W * (1 - s) + fit.borrow(v, 'hips', 'spine', 'chest', 'thigh', src=g) * s
    main = piece(v[:n1], low[1], low[2], weigh(v[:n1]), hv=v, hf=f, huv=uv, hW=weigh(v))
    # straps and ties
    on = cloth.Solid((g['hv'], g['hf']), (v, f))
    over = cloth.Solid((g['hv'], g['hf']), (v, f), (over['v'], over['f']), keep=lambda p, n: (p[:, 2] < 1.32 * k) | ((n * unit((p - [0, -.01, 1.36 * k]) * [1, 1, .6])).sum(1) > .15)) if over else on
    ps = []

    def tape(P, wide, m=26, gap=.0095, lay=True, on=on, keep=14):
        P = np.asarray(P, float)
        t = np.linspace(0, len(P) - 1, m)
        from hair import smooth_path
        P = smooth_path(P, m)
        if lay:
            for _ in range(3):
                j = on.near(P)
                P = P + on.n[j] * (gap - ((P - on.v[j]) * on.n[j]).sum(1))[:, None]
                P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25
            N = on.n[on.near(P)]
            for _ in range(3):
                N[1:-1] = unit(N[1:-1] * .5 + (N[:-2] + N[2:]) * .25)
        else:
            N = np.cross(np.gradient(P, axis=0), [1.0, 0, 0])
        del t
        k = np.linspace(0, m - 1, keep).round().astype(int)          # final already: thin tape does not survive simplifying
        return P[k], unit(N[k])
    neck = boundary(g['hf'])
    back = np.array([0, -.075, 1.385]) * k
    for s in (1, -1):
        a = v[np.argmin(((v - [bib * .86 * s, .3, top]) ** 2).sum(1))]
        P, N = tape([a + [0, .001, -.012], a + [.004 * s, -.01, .05], np.array([.110 * s, .045, 1.335]) * k, np.array([.094 * s, -.02, 1.385]) * k, np.array([.045 * s, -.062, 1.395]) * k, back], .022, 34, on=over, keep=20)
        r = ribbon(P, N, .022)
        ps.append(piece(*r, fit.borrow(r[0], 'chest', 'shoulder', 'spine', 'upperarm', src=g)))
        e = v[np.argmin(((v - [side * s * .8, 0, waist]) ** 2).sum(1) + (np.abs(v[:, 2] - waist) > .015) * 9 - .5 * v[:, 0] * s)]
        rb = np.interp([2.0, 2.4, 2.8, 3.1], ang, R[iw]) * 0
        A = np.linspace(np.arctan2(abs(e[0]), e[1] - c[1]), 3.10, 7)
        rad = shell(body, np.array([waist]), A * s, c, soft=0)[0] + .004
        P, N = tape(np.stack([rad * np.sin(A * s), c[1] + rad * np.cos(A), np.full(7, waist) + .004 * np.sin(A * 3)], 1), .024, 30)
        P[0] = e
        r = ribbon(P, N, .024)
        ps.append(piece(*r, fit.borrow(r[0], 'hips', 'spine', src=g)))
        q = np.array([0, P[-1][1] - .008, waist])
        for L in (([0, 0, 0], [.030 * s, -.020, .020], [.066 * s, -.020, .012], [.070 * s, -.014, -.012], [.034 * s, -.012, -.012], [0, 0, 0]), ([0, 0, 0], [.014 * s, -.016, -.030], [.026 * s, -.012, -.085], [.034 * s, -.016, -.15 - .03 * (s > 0)])):
            P = q + np.array(L)
            from hair import smooth_path
            P = smooth_path(P, 11)
            t = np.gradient(P, axis=0)
            N = np.cross(t, np.array([0, .25, 1.0]) if len(L) == 6 else np.array([1.0, 0, 0]))
            if len(L) == 6:
                N = np.cross(np.array([0, -.35, 1.0]), t)
            N = np.where(np.linalg.norm(N, axis=1, keepdims=True) < 1e-7, [[0, -1.0, 0]], N)
            r = ribbon(P, unit(N), .022)
            ps.append(piece(*r, fit.borrow(r[0], 'hips', 'spine', src=g)))
            del rb
            rb = 0
    del neck
    return main, add(*ps)


def under(g, top, deep=.013, margin=.035, spare=0.0):
    """Draw a garment in where another covers it, so that it never shows through when they move."""
    solid = cloth.Solid((top['hv'], top['hf']))
    rim = np.concatenate([top['hv'][l] for l in boundary(top['hf'])])
    from mathutils.kdtree import KDTree
    kd = KDTree(len(rim))
    for i, p in enumerate(rim.tolist()):
        kd.insert(p, i)
    kd.balance()
    v = g['hv']
    j = solid.near(v)
    d = ((solid.v[j] - v) * solid.n[j]).sum(1)
    near = np.linalg.norm(solid.v[j] - v, axis=1) < .05
    edge = np.array([kd.find(p)[2] for p in v.tolist()])
    k = near * (d > -.002) * sstep(margin * .4, margin, edge)
    e = lowpoly.edges(g['hf'])[0]
    deg = np.maximum(np.bincount(e.reshape(-1), minlength=len(v)), 1)
    for _ in range(14):                                            # faded in, or the cloth tears along the edge
        k = .3 * k + .7 * (np.bincount(e[:, 0], k[e[:, 1]], len(v)) + np.bincount(e[:, 1], k[e[:, 0]], len(v))) / deg
    g['hv'] = v - solid.n[j] * (deep * k)[:, None]
    g['v'] = g['v'] - solid.n[j[:len(g['v'])]] * (deep * k)[:len(g['v']), None]
    seen = ((k < .93) | (edge < spare))[g['f']].any(1)                                # what is well covered is left out of the game's mesh
    g['f'], g['uv'] = g['f'][seen], g['uv'][seen]


def olwen(fit):
    h = fit.m.height / 1.63
    top = lambda p, arm: sstep(1.31 * h, 1.36 * h, p[:, 2]) * (arm < 1)
    lo = lambda z: sstep(.62 * h, .30 * h, z)

    def slack(a, d):
        up = np.abs(d[:, 2])
        ar = sstep(.17, .20, np.abs(a[:, 0])) * (a[:, 2] > 1.0 * h)
        return 1.012 + .05 * up * sstep(1.3 * h, 1.2 * h, a[:, 2]) * sstep(.95 * h, 1.05 * h, a[:, 2]) + .12 * lo(a[:, 2]) * up + .10 * ar * up
    g = fit.garment(keep=lambda p, arm, leg: (arm < 1.86) & (p[:, 2] > .10) & ((p[:, 2] < 1.385 * h - .10 * np.clip(p[:, 1], 0, .2)) | ((np.hypot(p[:, 0], p[:, 1] - .02) > .082 * h) & (p[:, 1] < .05))),
                    ease=lambda p, arm, leg: (.018 + .012 * (leg > 0) * sstep(.9, .5, p[:, 2]) + .012 * np.exp(-((p[:, 2] - .98) / .10) ** 2) * (arm < 1) + .010 * (arm > 0)) * (1 - .6 * top(p, arm)),
                    hold=lambda p, arm, leg: np.maximum(np.maximum(sstep(.21, .16, p[:, 2]), top(p, arm)), sstep(1.80, 1.85, arm)), slack=slack)
    op = loops(g)
    coll = collar(fit, g, op['neck'], stand=.0215, fall=.036, open_=.34, point=.40)
    main, ties = apron(fit, g, coll)                              # the strap goes over the collar
    m = fit.m
    under(g, main)
    skin = g['hv']
    dots = []
    for z in (1.335, 1.285, 1.235):                               # buttons down the front
        i = np.argmin(np.linalg.norm(skin - [0, .25, z * h], axis=1) + (skin[:, 1] < 0) * 9)
        N = np.array([0, 1.0, .25])
        dots.append(gear.button(skin[i] + [0, .0005, 0], N, g['hW'][i]))
    # the ladle hangs from the apron string at her right hip, bowl down
    j = np.argmin(np.linalg.norm(skin - [.24, -.055, .985 * h], axis=1) + 9 * (fit.of(g['hW'], 'upperarm', 'forearm') > .2))
    if 'ladle' not in m.names:
        hang = skin[j] + np.array([.016, -.004, -.075])
        m.add_bone('ladle', 'hips', hang, hang + [0, 0, .08], (0, 1, 0))
        for d in (g, main, ties, coll):
            for k in ('W', 'hW'):
                if k in d:
                    d[k] = np.pad(d[k], ((0, 0), (0, 1)))
        dots = [{**d, 'W': np.pad(d['W'], ((0, 0), (0, 1)))} for d in dots]
        fit.W = np.pad(fit.W, ((0, 0), (0, 1)))
    hang = np.asarray(m.segs['ladle'][0], float)
    L = gear.ladle(m)
    turn = np.array([[0, 1.0, 0], [-1, 0, 0], [0, 0, 1]])           # the bowl opens outward
    L['v'] = L['v'] @ turn.T + hang
    up, sole, lace = gear.boots(m)
    return dict(ladle={**L, 'tint': (.5, .48, .45)}, buttons={**add(*dots), 'tint': (.3, .26, .2)}, boots={**up, 'tint': (.10, .055, .03)}, soles={**sole, 'tint': (.03, .027, .025)}, laces={**lace, 'tint': (.16, .12, .08)}, suit=g, cuffs=cuffs(fit, g, op), collar=coll, apron={**main, 'tint': (.42, .38, .30)}, ties={**ties, 'tint': (.40, .36, .28)})
