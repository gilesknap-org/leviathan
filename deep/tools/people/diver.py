"""The salvage divers of the Nellie: one maker's suit in two finishes, Marlow's and Moss's. No face is ever seen, and nothing about
the build says man or woman. Metres on the posed figure; +x is the wearer's right, +y the front."""
import numpy as np
import cloth
import gear
import mh
import paint
from clay import normals, unit
from cloth import tris
from dress import under
from flesh import F, Hands, fbm, lin, noise, sstep
from hair import smooth_path
from outfits import belt, loops, only, on_cloth, patch, ring_on, rod, shirt, tall, tape, trousers
from props import box
from wear import HANDS, add, band, grid, outward, piece, thicken

A = lambda *x: np.array(x, float)


def fixed(m, bone, n):
    W = np.zeros((n, len(m.names)), F)
    W[:, m.names.index(bone)] = 1
    return W


def turned(m, prof, at, ax, bone, n=16, ref=(0, 0, 1), W=None):
    """A lathe profile (radius, height) set at a point along a direction, fixed to one bone."""
    v, f, uv = gear.lathe(prof, n)
    z = unit(np.asarray(ax, float))
    ref = np.asarray(ref, float) if abs(z @ np.asarray(ref, float)) < .95 else A(0, 1, 0)
    x = unit(np.cross(ref, z))
    y = np.cross(z, x)
    side = np.sign(np.sum([(b[0] + a[0]) * (b[1] - a[1]) for a, b in zip(prof[:-1], prof[1:])]))      # profiles run either way
    v = np.asarray(at, float) + v[:, :1] * x + v[:, 1:2] * y + v[:, 2:] * z
    if side < 0:
        f, uv = f[:, ::-1], uv[:, ::-1]
    n_ = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    c = np.asarray(at, float) + z * (prof[0][1] + prof[-1][1]) / 2
    vol = (n_ * (v[f].mean(1) - c)).sum()
    if vol < 0:
        f, uv = f[:, ::-1], uv[:, ::-1]
    return piece(v, f, uv, fixed(m, bone, len(v)) if W is None else np.repeat(np.asarray(W)[None], len(v), 0))


def hose(P, r, W=None, n=8, m_=20, m=None, bone='chest'):
    """A round tube along a path."""
    P = smooth_path(np.asarray(P, float), m_)
    T = unit(np.gradient(P, axis=0))
    x = unit(np.cross(T[0], [.2, .1, 1.0]))
    G, t = [], np.linspace(0, 2 * np.pi, n + 1)
    for p, d in zip(P, T):
        x = unit(x - d * (x @ d))
        G.append(p + r * (np.cos(t)[:, None] * x + np.sin(t)[:, None] * np.cross(d, x)))
    v, f, uv = grid(np.array(G))
    c = np.repeat(P, n + 1, 0)
    k = (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v[f].mean(1) - c[f].mean(1))).sum()
    if k < 0:
        f, uv = f[:, ::-1], uv[:, ::-1]
    return piece(v, f, uv, fixed(m, bone, len(v)) if W is None else W)


def ringed(prof, r0, r1, z0, z1, ribs, deep):
    """Ribs between two ends of a sleeve or bellows, for a lathe profile."""
    for i in range(ribs):
        a, b = i / ribs, (i + .5) / ribs
        prof += [(r0 + (r1 - r0) * a - deep, z0 + (z1 - z0) * a), (r0 + (r1 - r0) * b, z0 + (z1 - z0) * b)]
    return prof + [(r1 - deep, z1)]


def spots(piece_, angs, c=(0, .02)):
    """Points on the outside of a belt at the given angles (0 front, + the wearer's right) and the way out."""
    v = piece_['v'] - [c[0], c[1], 0]
    a = np.arctan2(v[:, 0], v[:, 1])
    out = []
    for q in angs:
        k = np.abs(np.angle(np.exp(1j * (a - q)))) < .16
        r = np.hypot(v[k, 0], v[k, 1]).max()
        out.append((A(c[0] + r * np.sin(q), c[1] + r * np.cos(q), v[k, 2].mean()), A(np.sin(q), np.cos(q), 0)))
    return out


def helmet(m, moss):
    """Copper ball, a big round window, a port at each ear, a lamp. All on the head bone."""
    R = .152 if moss else .160
    C = m.to_head((0, -66, -4))
    k = R / .160
    P = lambda *x: [(a * k, b * k) for a, b in x]
    th = np.linspace(0, np.radians(134), 12)
    ball = [(np.sin(t) * .160, np.cos(t) * .160 * 1.03) for t in th]
    prof = ball + [(.124, -.118), (.134, -.120), (.136, -.128), (.134, -.137), (.118, -.139), (.108, -.132), (.104, -.110)]
    parts = [turned(m, P(*prof), C, (0, 0, 1), 'head', 30, ref=(0, 1, 0))]
    front = unit(A(0, 1, -.07))
    rim, glass, bolts, bars = [], [], [], []
    rim.append(turned(m, P((.112, .100), (.112, .139), (.107, .149), (.097, .153), (.090, .149), (.088, .128)), C, front, 'head', 28))
    glass.append(turned(m, P((.093, .128), (.084, .142), (.062, .1540), (.034, .1625), (0, .1655)), C, front, 'head', 24))
    x = A(1, 0, 0)
    y = np.cross(front, x)
    for a in np.arange(8) * np.pi / 4 + np.pi / 8:
        bolts.append(turned(m, P((.0085, .135), (.0085, .1545), (.0055, .1585), (0, .159)), C + (x * np.cos(a) + y * np.sin(a)) * .1015 * k, front, 'head', 6))
    for s in (1, -1):
        d = unit(A(s, -.05, .06))
        rim.append(turned(m, P((.056, .120), (.056, .157), (.051, .163), (.043, .163), (.041, .152)), C, d, 'head', 18))
        glass.append(turned(m, P((.044, .152), (.030, .1590), (0, .1640)), C, d, 'head', 14))
        e = unit(np.cross(d, [0, 0, 1.0]))
        for b in ((e, np.cross(d, e)) if not moss else (e * .7 + np.cross(d, e) * .7,)):
            c = C + d * .1685 * k
            bars.append(rod(c - b * .050 * k, c + b * .050 * k, .0042, fixed(m, 'head', 1)[0], 6))
    if moss:                                                       # a square-shouldered lamp at the left temple, standing off the outline
        at, r, back, ahead = C + A(-.100, .055, .152) * k, .042, .050, .036
    else:                                                          # the lamp of the first-person view, over the brow
        at, r, back, ahead = C + A(0, .088, .176) * k, .033, .046, .030
    f = unit(A(0, 1, -.05))
    shell = [turned(m, [(0, -back), (r * .55, -back), (r * .92, -back * .55), (r * .92, ahead * .45), (r * 1.14, ahead * .55), (r * 1.16, ahead), (r * .98, ahead * 1.06), (r * .94, ahead * .7)], at, f, 'head', 16)]
    foot = C + unit(at - C) * R * .98
    shell.append(rod(foot, at, .012, fixed(m, 'head', 1)[0], 8))
    shell.append(box(foot + unit(at - C) * .004, x, np.cross(unit(at - C), x), unit(at - C), (.046, .038, .010), fixed(m, 'head', 1)[0], .2))
    lens = turned(m, [(r * .96, ahead * .72), (r * .7, ahead * .86), (0, ahead * .94)], at, f, 'head', 14)
    pipe = [hose([C + A(.03, -.13, .10) * k, C + A(.05, -.165, .06) * k, C + A(.045, -.172, -.02) * k, C + A(.03, -.150, -.09) * k], .010, m=m, bone='head', n=6, m_=9)]
    return C, R, dict(helmet=add(*parts), rims=add(*rim, *bolts, *bars, *pipe), glass=add(*glass), lamp=add(*shell), lens=lens), (at + f * ahead, f)


def breastplate(m, fit, top, C, R):
    """A copper yoke hammered to the shoulders, a ring for the helmet, and rubber bellows between the two."""
    h = tall(fit)
    solid = cloth.Solid((top['hv'], top['hf']), (fit.v, fit.skin))
    k = R / .160
    z0 = C[2] - .168 * k
    cy = C[1] - .004
    a = np.linspace(-np.pi, np.pi, 37)
    rows = np.linspace(0, 1, 9)
    G = []
    for t in rows:
        wide = .128 * k + (.180 * h - .128 * k) * t ** .9
        deep = .128 * k + (.150 * h - .128 * k) * t ** .9
        drop = .012 + .165 * h * t ** 1.5 * np.cos(a).clip(0, 1) ** .8 + .125 * h * t ** 1.4 * (-np.cos(a)).clip(0, 1) ** .8 + .070 * h * t ** 2 * np.abs(np.sin(a)) ** 2
        G.append(np.stack([wide * np.sin(a), cy + deep * np.cos(a), z0 - drop], 1))
    G = np.array(G)
    shape = G.shape
    for i in range(16):
        P = G.reshape(-1, 3)
        push, _ = solid.push(P, solid.near(P), .017)
        P = P + push
        G = P.reshape(shape)
        s = G.copy()
        s[1:-1, 1:-1] = (G[:-2, 1:-1] + G[2:, 1:-1] + G[1:-1, :-2] + G[1:-1, 2:]) / 4
        s[-1, 1:-1] = (G[-1, :-2] + G[-1, 2:]) / 2
        s[1:, [0, -1]] = (G[1:, 1:2] + G[1:, -2:-1]) / 2
        w = np.linspace(0, 1, len(G))[:, None, None] ** .5 * (.6 if i < 14 else .25)
        G = G * (1 - w) + s * w
    P = G.reshape(-1, 3)
    G = (P + solid.push(P, solid.near(P), np.repeat(np.linspace(.013, .021, len(G)), shape[1]))[0]).reshape(shape)      # the hem stands off the cloth a little more
    G[:, -1] = G[:, 0]
    v, f, uv = grid(G)
    f, uv = outward(v, f, uv, A(0, cy, z0 - .15))
    hem = G[-1]
    N = normals(v, tris(f)).reshape(shape)[-2]
    sheet = dict(hv=v, hf=f)
    v, f, uv = thicken(v, f, uv, .005)
    W = fit.borrow(v, 'chest', 'shoulder', src=top)
    W = .75 * fixed(m, 'chest', len(v)) + .25 * W                  # it rides on the chest, and gives a little to a raised arm
    plate = piece(v, f, uv, W)
    ring = turned(m, [(.120 * k, -.030), (.140 * k, -.030), (.150 * k, -.022), (.150 * k, -.004), (.142 * k, .003), (.124 * k, .003), (.118 * k, -.004)], A(0, cy, z0), (0, 0, 1), 'chest', 30, ref=(0, 1, 0))
    zt = C[2] - .130 * k
    prof = ringed([], .126 * k, .118 * k, z0 - .012, zt, 3, .010)
    v, f, uv = gear.lathe(prof, 26)
    v = v + [0, cy, 0]
    f, uv = outward(v, f, uv, A(0, cy, (z0 + zt) / 2))
    t = sstep(z0 - .004, zt - .002, v[:, 2])[:, None]
    bell = piece(v, f, uv, (fixed(m, 'chest', len(v)) * (1 - t) + fixed(m, 'head', len(v)) * t).astype(F))
    nuts = []
    for q in np.radians([12, 42, 72, 106, 142]):
        for s in (1, -1):
            j = int(np.argmin(np.abs(np.angle(np.exp(1j * (a - q * s))))))
            p = G[-2, j] * .55 + hem[j] * .45
            nuts.append(turned(m, [(.0105, -.004), (.0105, .004), (.0065, .0055), (.0060, .011), (0, .0125)], p, N[j], 'chest', 6, W=W[(len(G) - 1) * shape[1] + j]))
    under(top, sheet, deep=.012, margin=.030, spare=.075)                     # the canvas lies flat beneath it
    return plate, add(ring, *nuts), bell, G, z0


def tanks(m, fit, top, moss):
    """What feeds the helmet: twin bottles for Marlow; for Moss one fat one with a rope coiled over it."""
    h = tall(fit)
    v = top['hv'][fit.of(top['hW'], 'upperarm', 'forearm') < .3]
    k = (np.abs(v[:, 2] - 1.17 * h) < .14) & (np.abs(v[:, 0]) < .10)
    back = np.percentile(v[k, 1], 1.5)
    bottles, brass, straps, rope = [], [], [], []
    W = fixed(m, 'chest', 1)[0]
    if moss:
        spec, L, zc = ((0, .108),), .50, 1.170 * h
    else:
        spec, L, zc = ((.084, .076), (-.084, .076)), .56, 1.165 * h
    r = spec[0][1]
    y = back - .022 - r
    for x, r in spec:
        a, b = -L / 2, L / 2
        prof = [(0, a), (r * .72, a + .002), (r * .95, a + r * .22), (r, a + r * .55), (r, a + .10), (r, 0), (r, b - r * .9), (r * .93, b - r * .5), (r * .70, b - r * .16), (r * .34, b), (.020, b + .004), (0, b + .005)]
        bottles.append(turned(m, prof, A(x, y, zc), (0, 0, 1), 'chest', 20, ref=(0, 1, 0)))
        brass.append(turned(m, [(.020, b - .004), (.021, b + .016), (.014, b + .020), (.014, b + .040), (.019, b + .042), (.019, b + .056), (0, b + .058)], A(x, y, zc), (0, 0, 1), 'chest', 10))
        for z in (-L * .34, L * .25):
            straps.append(turned(m, [(r - .001, z - .021), (r + .004, z - .020), (r + .004, z + .020), (r - .001, z + .021)], A(x, y, zc), (0, 0, 1), 'chest', 20, ref=(0, 1, 0)))
    top_ = A(0, y, zc + L / 2 + .030)
    if not moss:
        brass.append(rod(top_ - [spec[0][0], 0, 0], top_ + [spec[0][0], 0, 0], .009, W, 8))
    brass.append(turned(m, [(0, -.034), (.026, -.033), (.030, -.020), (.030, .010), (.022, .018), (0, .019)], top_ + [0, .012, 0], (0, 1, 0), 'chest', 14))
    straps.append(box(A(0, back - .012, zc), A(1, 0, 0), A(0, 0, 1), A(0, 1, 0), (.17, L * .62, .020), W, .3))
    if moss:                                                       # five turns of climbing rope, slung on the bottle
        t = np.linspace(0, 2 * np.pi * 4, 97)
        u = t / t[-1]
        q = np.stack([(.152 + .008 * np.sin(t * .5)) * np.cos(t), -r - .010 - .020 * u - .006 * np.sin(t * 1.5), (.158 + .010 * np.sin(t * .37 + 1)) * np.sin(t) - .02], 1)
        n = 6
        s = np.linspace(0, 2 * np.pi, n + 1)
        c = q + [0, y, zc]
        T = unit(np.gradient(c, axis=0))
        e = np.broadcast_to(A(0, 1, 0), T.shape)
        o = unit(np.cross(T, e))
        G = c[:, None] + .0085 * (np.cos(s)[None, :, None] * o[:, None] + np.sin(s)[None, :, None] * np.cross(T, o)[:, None])
        v, f, uv = grid(G)
        k = (np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]) * (v[f].mean(1) - np.repeat(c, n + 1, 0)[f].mean(1))).sum()
        f, uv = (f, uv) if k > 0 else (f[:, ::-1], uv[:, ::-1])
        rope.append(piece(v, f, uv, fixed(m, 'chest', len(v))))
        for x, z in ((0, .138), (.02, -.178)):
            rope.append(box(A(x, y - r - .022, zc + z), A(1, 0, 0), A(0, 0, 1), A(0, 1, 0), (.030, .055, .050), W, .3))
    return bottles, brass, straps, rope, top_, (spec, y, zc, L)


def diver(fit, moss=False):
    m, h = fit.m, tall(fit)
    C, R, d, lamp = helmet(m, moss)
    top = shirt(fit, to=2.86, low=.93, tuck=.985, loose=.030, sleeve=.026, puff=.075, belly=.006, seed=61, taper=.45)
    op = loops(top)
    legs = trousers(fit, waist=1.0, hem=.150, loose=.022, leg_ease=.024, long=.12, seed=62)
    under(top, legs, deep=.014, margin=.02)
    on = cloth.Solid((top['hv'], top['hf']), (legs['hv'], legs['hf']))
    plate, ring, bell, G, z0 = breastplate(m, fit, top, C, R)
    bottles, valves, plates, rope, mani, shape = tanks(m, fit, top, moss)
    # air: from the manifold round the neck to a union on each side of the breastplate, or on one
    air, unions = [], []
    a = np.linspace(-np.pi, np.pi, 37)
    for s in ((1, -1) if not moss else (1,)):
        j = int(np.argmin(np.abs(a - s * .62)))
        p, n = G[5, j], unit(G[5, j] - A(0, C[1], z0 - .22))
        e = p + n * .030
        unions.append(turned(m, [(.022, -.004), (.022, .010), (.016, .014), (.016, .034), (0, .036)], p, n, 'chest', 10))
        air.append(hose([mani + A(.030 * s, .012, 0), mani + A(.115 * s, .010, .035), A(.215 * s * R / .16, C[1] - .075, z0 + .060), A(.232 * s * R / .16, C[1] + .050, z0 + .022), e + n * .070 + A(.012 * s, 0, .034), e + n * .030 + A(0, 0, .008), e], .0165, m=m, m_=20))
    # harness and belt
    web = []
    for s in (1, -1):
        web.append(tape(fit, top, on, A([.098 * s, .2, 1.255], [.100 * s, .2, 1.16], [.112 * s, .2, 1.06], [.120 * s, .2, .965]) * h, .040, 'chest', 'spine', 'hips', gap=.0060, m=16, thick=.003))
    web.append(tape(fit, top, on, A([-.165, .035, 1.120], [-.07, .2, 1.108], [0, .2, 1.105], [.07, .2, 1.108], [.165, .035, 1.120]) * h, .032, 'chest', 'spine', gap=.0085, m=16, thick=.003))
    both = dict(hv=np.concatenate([legs['hv'], top['hv']]), hW=np.concatenate([legs['hW'], top['hW']]))
    strap = belt(fit, both, .985 * h, .058, .007, soft=6)
    metal, lead = [], []
    i = int(np.argmin(np.linalg.norm(web[2]['v'] - A(0, .3, 1.105 * h), axis=1)))
    metal.append(box(web[2]['v'][i] + A(0, .004, 0), A(1, 0, 0), A(0, 0, 1), A(0, 1, 0), (.058, .046, .009), web[2]['W'][i], .25))
    for (p, n) in spots(strap, [0]):
        metal.append(box(p + n * .003, np.cross([0, 0, 1.0], n), A(0, 0, 1), n, (.070, .066, .010), fit.borrow(p[None], 'hips', 'spine', src=both)[0], .25))
    for (p, n) in spots(strap, np.radians([34, -34, 63, -63] if not moss else [34, -34])):
        lead.append(box(p + n * .010, np.cross([0, 0, 1.0], n), A(0, 0, 1), n, (.066, .078, .030), fit.borrow(p[None], 'hips', src=both)[0], .22))
    bag, hooks = [], []
    for (p, n) in spots(strap, np.radians([100 if not moss else -100])):       # a pouch on one hip
        Wb = fit.borrow((p - [0, 0, .06])[None], 'hips', 'thigh', src=both)[0]
        x = np.cross([0, 0, 1.0], n)
        bag += [box(p + n * .024 - A(0, 0, .075), x, A(0, 0, 1), n, (.125, .135, .056), Wb, .3), box(p + n * .032 - A(0, 0, .035), x, A(0, 0, 1), n, (.132, .062, .062), Wb, .3)]
    for (p, n) in spots(strap, np.radians([-96] if not moss else [80, 96, 112])):       # snap hooks on the other
        x = np.cross([0, 0, 1.0], n)
        t = np.linspace(0, 2 * np.pi, 13)
        o = p + n * .012 - A(0, 0, .062)
        hooks.append(hose(o + np.cos(t)[:, None] * x * .021 + np.sin(t)[:, None] * A(0, 0, .040), .0046, n=5, m_=16, W=np.repeat(fit.borrow(o[None], 'hips', src=both), 16 * 6, 0)))
    # pads, cuffs
    pads = []
    for s in ('_r', '_l'):
        kn = np.asarray(m.seg['shin' + s][0], float)
        q, _ = patch(fit, legs, on, kn + A(0, .2, -.005 * h), .128, .165 * h, gap=.0065, n=8, bones=('thigh', 'shin'), round_=.42)
        pads.append(q)
    cu, brass = [], []
    for s in ('_r', '_l'):
        e, w = [np.asarray(m.seg[k + s][0], float) for k in ('forearm', 'hand')]
        ax = unit(w - e)
        loop = op['sleeve' + s]
        r = np.linalg.norm((loop - loop.mean(0)) - ((loop - loop.mean(0)) @ ax)[:, None] * ax, axis=1).mean()
        at = loop.mean(0)
        r = np.clip(r, .036, .050) + .003
        prof = ringed([(r - .012, -.030), (r + .001, -.030), (r + .001, -.022)], r + .001, r - .002, -.014, .058, 5, .004) + [(r - .005, .066), (r - .014, .067)]
        q = turned(m, prof, at, ax, 'forearm' + s, 18)
        q['W'] = fit.borrow(q['v'], 'forearm', 'hand', src=top)
        cu.append(q)
        for z, o in ((-.018, 0), (.062, .0035)):
            q = turned(m, [(r - .008, z - .005), (r + .0035 - o, z - .005), (r + .0050 - o, z), (r + .0035 - o, z + .005), (r - .008, z + .005)], at, ax, 'forearm' + s, 18)
            q['W'] = fit.borrow(q['v'], 'forearm', 'hand', src=top)
            brass.append(q)
    up, sole, lace = gear.boots(m, tall=1.12, long=1.10, wide=1.20, laces=4)
    rows = up['v'].reshape(2, 14, 19, 3)                             # brass toe caps, over the last rows of the upper
    caps = []
    for i in range(2):
        g = rows[i, 8:]
        c = g.mean(1, keepdims=True)
        g = c + (g - c) * (1 + .0045 / np.maximum(np.linalg.norm(g - c, axis=2, keepdims=True), .012)) + (rows[i, 11].mean(0) - rows[i, 8].mean(0)) * .03
        v, f, uv = grid(g)
        f, uv = outward(v, f, uv, v.mean(0))
        W = up['W'].reshape(2, 14, 19, -1)[i, 8:].reshape(len(v), -1)
        caps.append(piece(v, f, uv, W))
    gait = []
    for s in ('_r', '_l'):                                         # a strap gathers each trouser leg over the boot
        a_, b_ = [np.asarray(m.seg[k + s][0], float) for k in ('shin', 'foot')]
        ax = unit(b_ - a_)
        gait.append(ring_on(fit, legs, b_ + (a_ - b_) * ((.205 - b_[2]) / (a_[2] - b_[2])), ax, .030, .004, 'shin'))
    canvas_, steel_ = ((.05, .19, .17), (.62, .56, .43)) if moss else ((.25, .13, .026), (.40, .17, .07))
    black, brs = (.018, .018, .02), (.45, .28, .10)
    t = lambda q, c: {**q, 'tint': c}
    out = dict(jacket=t(top, canvas_), trousers=t(legs, canvas_), web=t(add(*web), (.05, .045, .035)), strap=t(strap, (.03, .025, .02)), buckles=t(add(*metal, *hooks), (.4, .4, .4)), lead=t(add(*lead), (.12, .12, .13)), bag=t(add(*bag), (.10, .06, .03)),
               pads=t(add(*pads), black), cuffs=t(add(*cu), black), bands=t(add(*brass), brs), gait=t(add(*gait), (.05, .035, .02)), boots=t(up, (.045, .035, .03)), soles=t(sole, (.02, .02, .02)), laces=t(lace, (.25, .2, .12)), caps=t(add(*caps), brs),
               plate=t(plate, steel_), ring=t(add(ring, *unions), brs), bell=t(bell, black), helmet=t(d['helmet'], steel_), rims=t(d['rims'], brs), glass=t(d['glass'], (.006, .008, .01)), lamp=t(d['lamp'], brs), lens=t(d['lens'], (.8, .8, .75)),
               bottles=t(add(*bottles), (.42, .10, .03) if moss else (.28, .05, .025)), valves=t(add(*valves), brs), plates=t(add(*plates), black), hoses=t(add(*air), black))
    if rope:
        out['rope'] = t(add(*rope), (.55, .16, .03))
    m.diver = dict(C=C, R=R, lamp=lamp, tanks=shape, h=h, z0=z0)
    return out


def marlow(fit):
    return diver(fit)


def moss(fit):
    return diver(fit, True)


# -- paint --------------------------------------------------------------------------------------------

LETTERS = dict(A=[(0, 0, 2, 6), (2, 6, 4, 0), (.8, 2, 3.2, 2)], E=[(0, 0, 0, 6), (0, 6, 4, 6), (0, 3, 3.2, 3), (0, 0, 4, 0)], G=[(4, 4.8, 3, 6), (3, 6, 1, 6), (1, 6, 0, 5), (0, 5, 0, 1), (0, 1, 1, 0), (1, 0, 3, 0), (3, 0, 4, 1), (4, 1, 4, 2.7), (4, 2.7, 2.3, 2.7)],
               I=[(2, 0, 2, 6)], L=[(0, 6, 0, 0), (0, 0, 4, 0)], N=[(0, 0, 0, 6), (0, 6, 4, 0), (4, 0, 4, 6)], S=[(4, 5, 3, 6), (3, 6, 1, 6), (1, 6, 0, 5), (0, 5, 0, 4), (0, 4, 1, 3.2), (1, 3.2, 3, 2.8), (3, 2.8, 4, 2), (4, 2, 4, 1), (4, 1, 3, 0), (3, 0, 1, 0), (1, 0, 0, 1)], V=[(0, 6, 2, 0), (2, 0, 4, 6)])


def stencil(text, u, v, tall_, seed=0):
    """How much paint a sprayed stencil left at (u, v) metres from the middle of the words, whose capitals stand tall_ high."""
    k = 6 / tall_
    wide = {c: (3.2 if c in 'I ' else 6.1) for c in text}
    at, out = -sum(wide[c] for c in text) / 2, np.zeros(len(u), F)
    x, y = (u * k).astype(F), (v * k + 3).astype(F)
    for c in text:
        i = np.flatnonzero((np.abs(x - at - wide[c] / 2) < 3.4) & (np.abs(y - 3) < 4.2))
        if c != ' ' and len(i):
            px, py = x[i] - at - (wide[c] - 4) / 2, y[i]
            d = np.full(len(i), 9, F)
            for a, b, e, g in LETTERS[c]:
                L = (e - a) ** 2 + (g - b) ** 2
                t = np.clip(((px - a) * (e - a) + (py - b) * (g - b)) / L, 0, 1)
                d = np.minimum(d, np.hypot(px - a - t * (e - a), py - b - t * (g - b)))
            on = sstep(.62, .46, d)
            if c in 'AEGNS':                                       # the bridges that hold a stencil together
                on *= sstep(.16, .30, np.abs(px - 2 - .25 * (py - 3)))
            out[i] = np.maximum(out[i], on)
        at += wide[c]
    return out


def sprayed(c, p, on, rgb, fade=.55, seed=0):
    """Lay old paint over a colour: thin in places, gone where it is rubbed."""
    gone = sstep(-.35, .35, fbm(p, .55, 4, .65, 31 + seed) + .5 * noise(p, 3.0, 32 + seed))
    return c + (lin(rgb) - c) * (on * (1 - fade * gone))[:, None]


def stitched(d, s, gap=.0065):
    """A double row of thread along a seam: d metres across it, s metres along."""
    row = sstep(.0013, .0007, np.abs(np.abs(d) - .0042))
    return row * sstep(.30, .22, np.abs(np.mod(s / gap, 1) - .5))


def metal(base, tarnish, green=.0, rough=.36, coat=None, seed=0, dull=.35, deep=(26, 20, 16), bare=None):
    """Hammered copper or brass that has been in the sea; with coat, enamel worn through to it in spots, and wherever bare(P) says."""
    def f(q):
        p = paint.at(q)
        a, b, s = fbm(p, .16, 4, .6, seed + 1), fbm(p, .9, 4, .6, seed + 2), noise(p * F([5, 5, 5]), 1, seed + 3)
        c = np.tile(lin(base), (len(p), 1)) * (1 + .10 * b + .05 * s)[:, None]
        t = np.clip(sstep(-.2, .5, a + .5 * b) * .75 + sstep(.75, .35, q.cav) * .5, 0, 1) * dull * 1.6
        c += (lin(tarnish) - c) * np.clip(t, 0, .9)[:, None]
        r = rough + .26 * t + .08 * b
        g = np.clip(sstep(.80, .45, q.cav) * .8 + sstep(.35, .8, b - .3 * a) * .7, 0, 1) * green
        c += (lin((84, 132, 112)) - c) * (g * .8)[:, None]
        me = .95 * (1 - .75 * g) * (1 - .25 * t)
        if coat is not None:
            keep = sstep(.36, .24, b * .62 + .22 * a + (0 if bare is None else bare(q.P)))
            e = np.tile(lin(coat), (len(p), 1)) * (1 + .10 * a + .05 * b)[:, None]
            run = sstep(.1, .6, fbm(p * F([1, 1, .16]), .5, 3, .6, seed + 9))
            e += (lin((126, 74, 38)) - e) * (run * .38 * sstep(.95, .55, q.cav + .25 * run))[:, None]
            c, r, me = c + (e - c) * keep[:, None], r + (.42 + .1 * b - r) * keep, me * (1 - keep)
        c *= (.45 + .55 * sstep(.25, .95, q.cav))[:, None]
        c += (lin(deep) - c) * (sstep(.55, .25, q.cav) * .5)[:, None]
        return np.clip(c, .003, .95).astype(F), np.clip(r, .16, .95).astype(F), np.clip(me, 0, 1).astype(F)
    return f


def dented(deep=.0010, rivets=None):
    """The beaten surface of a hand-raised ball, and rivets where asked: rivets(P) gives the distance to the nearest, metres."""
    def f(q):
        p = paint.at(q)
        h = fbm(p, .55, 2, .5, 41) * F(deep) + fbm(p, .16, 2, .5, 42) * F(deep * 1.6)
        if rivets:
            h = h + rivets(q.P)
        return h.astype(F)
    return f


def gloves(m, tris_=2100, trim=(96, 60, 36), pad=(74, 80, 84)):
    """Rubberised work gloves over the figure's own hands: leather palms, pads on the knuckles, thread."""
    from wear import ARM, Fit
    z = mh.data()
    g = mh.group('body')
    f, ft = z['f'][g].astype(int), z['ft'][g]
    W = m.weights()
    t = Fit.along(type('B', (), {'m': m})(), m.body.astype(float), ARM)[0]
    w = W[:, [i for i, n in enumerate(m.names) if n.split('_')[0] in ARM + HANDS]].sum(1)
    k = ((w > .5) & (t > 1.80))[f].all(1)
    f, uv = f[k], z['vt'][ft[k]].astype(F)
    u, inv = np.unique(f, return_inverse=True)
    f = inv.reshape(-1, 4)
    v, C = m.body[u].astype(float), m.canon[u]
    v = cloth.relax(v, f, 2, .5)                                    # no nails, no sinews
    v = v + normals(v, tris(f)) * .0042
    uv = uv * F(np.linalg.norm(v[f[:, 0]] - v[f[:, 1]], axis=1).sum() / np.linalg.norm(uv[:, 0] - uv[:, 1], axis=1).sum())
    H = Hands(m.canon, mh.joints(m.canon))

    def where(C):
        """Per point: how far it looks to the back of the hand (-1 palm .. 1), nearest knuckle pad, seam and place along its finger."""
        C = C.astype(float)
        best, up, along = np.full(len(C), 9.0), np.zeros(len(C)), np.zeros(len(C))
        pads = np.full(len(C), 9.0)
        for s, k_, P, d, b in H.fingers:
            wr, el, a, back, ac = H.sides[s]
            S_ = ([wr] if k_ > 1 else []) + list(P)
            for i in range(len(S_) - 1):
                x, y = S_[i], S_[i + 1]
                L = np.linalg.norm(y - x)
                e = (y - x) / L
                tt = np.clip((C - x) @ e, 0, L)
                r = C - x - tt[:, None] * e
                dist = np.linalg.norm(r, axis=1)
                n = b if (i or k_ == 1) else back
                n = n - e * (n @ e)
                n = n / np.linalg.norm(n)
                m_ = dist < best
                best[m_] = dist[m_]
                up[m_] = (r[m_] @ n) / np.maximum(dist[m_], .003)
                along[m_] = tt[m_] / L + i
            for i, j in ((0, .0), (0, .55), (1, .55)):              # pads over the big knuckle and along the finger
                x = P[i] * (1 - j) + P[i + 1] * j
                e = unit(P[i + 1] - P[i])
                q = C - x
                n = unit(b - e * (b @ e))
                sd = np.cross(e, n)
                o = np.maximum(np.maximum(np.abs(q @ e) - (.0085 if j else .0095), np.abs(q @ sd) - .0072), np.where(q @ n > .002, 0, .02))
                pads = np.minimum(pads, o)
        for s, (wr, el, a, back, ac) in H.sides.items():
            r = C - wr
            on = (np.linalg.norm(r, axis=1) < .26) & ((r @ a) < .0) & (best > .03)
            up[on] = ((r @ back) / np.maximum(np.linalg.norm(r - (r @ a)[:, None] * a, axis=1), .01))[on]
        return up.astype(F), pads.astype(F), along.astype(F)

    def colour(q):
        up, pads, along = where(q.C)
        p = paint.at(q)
        a, b, s = fbm(p, .4, 4, .6, 3), fbm(p, 1.6, 3, .6, 5), noise(p, 6.0, 7)
        c = np.tile(lin((46, 46, 48)), (len(p), 1)) * (1 + .22 * a + .15 * s)[:, None]
        c += (lin((98, 94, 88)) - c) * (sstep(.1, .7, b + .5 * a) * .30)[:, None]
        r = .74 + .08 * b
        palm = sstep(-.30, -.40, up)
        l = np.tile(lin(trim), (len(p), 1)) * (1 + .3 * a + .14 * b)[:, None]
        l += (lin((160, 118, 78)) - l) * (sstep(.0, .6, b + .4 * a) * .4)[:, None]
        c, r = c + (l - c) * palm[:, None], r + (.62 - r) * palm
        on = sstep(.0008, -.0004, pads)
        c, r = c + (lin(pad) * (1 + .15 * b)[:, None] - c) * on[:, None], r + (.46 - r) * on
        th = sstep(.045, .02, np.abs(up + .27)) * sstep(.30, .2, np.abs(np.mod(along * 9, 1) - .5)) * (pads > .001)
        c += (lin((206, 186, 142)) - c) * (th * .8)[:, None]
        c *= (.5 + .5 * sstep(.2, .9, q.cav))[:, None]
        return np.clip(c, .003, .8).astype(F), np.clip(r, .2, .95).astype(F), 0.0

    def relief(q):
        up, pads, along = where(q.C)
        return (sstep(.0012, -.0006, pads) * F(.0016) - np.exp(-((up + .33) / .05) ** 2) * F(.0007) + fbm(paint.at(q), 1.1, 3, .55, 8) * F(.0006)).astype(F)
    tips = np.array([P[3] for _, _, P, _, _ in H.fingers])
    near = lambda v, C: 1 + 2.0 * sstep(.16, .06, np.linalg.norm(C[:, None] - tips[None], axis=2).min(1))
    p = m.layer('gloves', f, uv, v, W[u], tris_, C, None, near, 'gloves', 1, .8, 1, color=colour, relief=relief)
    return p


def dress_up(m, d, moss=False):
    """Paint and triangle budget of every piece."""
    h, info = m.diver['h'], m.diver
    C, R = info['C'], info['R']
    if moss:
        ground, worn, soil, mend, thread = (44, 112, 104), (120, 172, 158), (40, 44, 38), (206, 98, 32), (226, 208, 168)
    else:
        ground, worn, soil, mend, thread = (142, 104, 50), (200, 164, 104), (54, 40, 26), (120, 78, 34), (226, 206, 160)
    knee = [np.asarray(m.seg['shin' + s][0], float) for s in ('_r', '_l')]
    el = [(np.asarray(m.seg['forearm' + s][0], float), unit(np.asarray(m.seg['hand' + s][0], float) - np.asarray(m.seg['forearm' + s][0], float))) for s in ('_r', '_l')]

    def seams(q, trousers_):
        """Lines of double thread: signed distance and run along each."""
        P = q.P
        if trousers_:
            out = [(P[:, 2] - knee[0][2] - s * .135 * h, P[:, 0]) for s in (1, -1)]
            out.append((np.abs(P[:, 0]) - .028, P[:, 2] + 9 * ((P[:, 1] < .03) | (P[:, 2] < .82 * h))))
            return out
        out = []
        for e, a in el:
            t = (P - e) @ a
            k = np.sign(P[:, 0]) == np.sign(e[0])
            far = 9 * ~(k & (np.linalg.norm(P - e, axis=1) < .20))
            out += [(t - .075 + far, P[:, 2] + P[:, 1]), (t + .075 + far, P[:, 2] + P[:, 1])]
        arm = np.abs(P[:, 0]) > .19 * h
        out.append((np.abs(P[:, 0]) - .036 + 9 * ((P[:, 1] < .03) | arm), P[:, 2]))
        return out

    def patches(q, p, trousers_):
        """The square mends that every suit collects: 1 inside, and their edge."""
        P, on, edge = q.P, np.zeros(len(p), F), np.zeros(len(p), F)
        spec = ([(.12, .74, .052, .064, .25, 1), (-.13, .30, .050, .044, -.2, 1), (.11, .78, .060, .050, .1, -1)] if trousers_ else [(-.30, 1.21, .046, .052, .3, 1), (.12, 1.04, .040, .030, -.2, 1)])
        for x, z, a, b, turn, side in spec:
            u, w = P[:, 0] - x * h, P[:, 2] - z * h
            u, w = u * np.cos(turn) + w * np.sin(turn), w * np.cos(turn) - u * np.sin(turn)
            d = np.maximum(np.abs(u) - a, np.abs(w) - b) + 9 * (P[:, 1] * side < .0)
            on = np.maximum(on, sstep(.001, -.001, d))
            edge = np.maximum(edge, sstep(.0013, .0007, np.abs(d + .005)) * sstep(.30, .2, np.abs(np.mod((u + w) / .009, 1) - .5)))
        return on, edge

    def canvas_(trousers_):
        def extra(q, p, c, r):
            b, a = fbm(p, .8, 4, .6, 17), fbm(p, .12, 4, .6, 18)
            on, edge = patches(q, p, trousers_)
            c = c + (lin(mend) * (1 + .2 * b)[:, None] - c) * (on * .88)[:, None]
            oil = sstep(.12, .55, a + .35 * b)
            c = c + (lin(soil) - c) * (oil * .52)[:, None]
            c = c * (1 - .30 * sstep(.55, .95, fbm(p * F([1, 1, .2]), .30, 4, .6, 19) + .5))[:, None]
            s = edge
            for d, l in seams(q, trousers_):
                s = np.maximum(s, stitched(d, l))
            return c + (lin(thread) - c) * (s * .85)[:, None], r - .10 * sstep(.2, .7, a) * (1 - s)
        return paint.cloth(ground, worn, wear=1.0, dirt=.62, low=.60, rough=.80, soil=soil, extra=extra)

    def felled(trousers_):
        def f(q):
            out = np.zeros(len(q.P), F)
            for d, _ in seams(q, trousers_):
                out += np.exp(-(d / .0075) ** 4).astype(F) * F(.0009) - np.exp(-((np.abs(d) - .0042) / .0010) ** 2).astype(F) * F(.0004)
            on, _ = patches(q, paint.at(q)[:1].repeat(len(q.P), 0), trousers_)
            return out + on * F(.0009)
        return f
    cl = lambda k, *a, **kw: m.cloth(k, d[k], *a, **kw)
    cl('jacket', canvas_(False), paint.canvas(1.2, .0002, .0007, seam=felled(False)), None, uvw=1)
    cl('trousers', canvas_(True), paint.canvas(1.2, .0002, .0007, seam=felled(True)), None, uvw=.85)
    web = paint.cloth((64, 60, 48) if not moss else (58, 52, 44), (126, 118, 96), wear=.9, dirt=.3, low=0)
    cl('web', web, paint.canvas(1.3, .00014), None, uvw=.6)
    cl('strap', paint.leather((52, 38, 28), (118, 92, 66)), paint.grain, 260, uvw=.6)
    cl('bag', paint.leather((92, 62, 38), (150, 112, 74)), paint.grain, None, uvw=.6)
    cl('gait', paint.leather((58, 42, 30), (124, 98, 70)), paint.grain, 220, uvw=.5)
    cl('boots', paint.leather((50, 44, 40), (120, 104, 86), scuff=.9), paint.grain, 520, uvw=.75, crease=False)
    cl('soles', paint.plain((34, 32, 31), .85, vary=.3), None, 280, uvw=.4)
    cl('laces', paint.plain((190, 168, 124) if not moss else (206, 98, 32), .9), None, 260, uvw=.4)
    if 'rope' in d:
        cl('rope', paint.cloth((212, 112, 40), (232, 178, 110), wear=.5, dirt=.3, low=0, extra=lambda q, p, c, r: (c * (.62 + .38 * np.sin((q.uv[:, 0] * 90 + q.uv[:, 1] * 420)) ** 2)[:, None], r)), lambda q: (np.sin(q.uv[:, 0] * 90 + q.uv[:, 1] * 420) * .0008).astype(F), 1500, uvw=.45)
    black = paint.rubber((34, 35, 37), mud=.35)
    knurl = lambda q: (np.sin(q.P[:, 2] * F(420)).clip(-.4, .6) * F(.0012)).astype(F)
    k1 = dict(tset=1)
    cl('pads', black, knurl, 420, uvw=.55, **k1)
    cl('cuffs', black, None, 640, uvw=.6, crease=False, **k1)
    cl('bell', black, None, 300, uvw=.5, crease=False, **k1)
    ribs = lambda q: (np.sin(q.uv[:, 1] * F(2 * np.pi / .010)) * F(.0016)).astype(F)
    cl('hoses', black, ribs, 560, uvw=.5, crease=False, **k1)
    cl('plates', paint.plain((44, 42, 40), .55, vary=.3), None, 420, uvw=.35, **k1)
    copper, brass_ = ((196, 118, 80), (92, 52, 34)), ((206, 164, 92), (112, 80, 40))
    cream = (206, 196, 164)
    z0 = info['z0']

    def band_rivets(P):
        """Two riveted straps over the ball, one round it and one from ear to ear, and a crown plate."""
        r = P - C.astype(F)
        rr = np.linalg.norm(r, axis=1)
        lat, lon = np.arcsin(np.clip(r[:, 2] / rr, -1, 1)), np.arctan2(r[:, 0], r[:, 1])
        out = np.zeros(len(P), F)
        ball = rr < R * 1.06
        for along, across, half in ((lon, lat + .02, .105), (np.arctan2(r[:, 2], r[:, 0]), np.arcsin(np.clip((r[:, 1] + .012) / rr, -1, 1)), .105)):
            s = sstep(half, half - .018, np.abs(across))
            out = np.maximum(out, s * F(.0016))
            n = 34
            e = (np.mod(along / (2 * np.pi) * n, 1) - .5) * 2 * np.pi / n
            q_ = np.hypot(e * np.cos(across), np.abs(across) - half * .62) * R
            out = out + F(.0022) * np.sqrt(np.clip(1 - (q_ / .0042) ** 2, 0, 1))
        return out * ball


    def rubbed(P):
        """Rivet heads, the brow and the foot of the helmet have lost their paint."""
        r = P - C.astype(F)
        return .5 * sstep(.0028, .0036, band_rivets(P)) + .45 * sstep(.022, .006, np.abs(r[:, 2] + .128 * R / .16)) * (np.hypot(r[:, 0], r[:, 1]) < .15)
    shell = metal(*copper, green=.45, coat=cream if moss else None, seed=3, dull=.55, bare=rubbed)

    def plate_look(q):
        c, r, me = shell(q)
        p = paint.at(q)
        on = stencil('NELLIE', -q.P[:, 0], q.P[:, 2] - (z0 - .105 * h), .024) * (q.P[:, 1] > 0)
        c2 = sprayed(c, p, on, (30, 26, 24) if moss else (224, 210, 172), .45)
        w = on * .8
        return c2, r + (.7 - r) * w, me * (1 - w)
    cl('helmet', shell, dented(.0007, band_rivets), 900, uvw=1.1, crease=False, **k1)
    cl('plate', plate_look, dented(.0008), 760, uvw=1.1, crease=False, **k1)
    yellow = metal(*brass_, green=.35, seed=7, dull=.38, rough=.32)
    for k, n, u in (('rims', 900, .8), ('ring', 700, .7), ('bands', 360, .5), ('caps', 240, .7), ('valves', 340, .5), ('lamp', 300, .8)):
        cl(k, yellow, None, n, uvw=u, crease=k not in ('caps',), obj='lamp' if k == 'lamp' else None, **k1)
    cl('buckles', paint.steel, None, 300, uvw=.5, **k1)
    cl('lead', metal((120, 122, 126), (70, 70, 74), seed=5, rough=.6, dull=.6), dented(.0010), 260, uvw=.5, **k1)
    spec, ty, tz, L = info['tanks']
    paint_of = (214, 104, 36) if moss else (138, 46, 30)
    enamel = metal((150, 148, 144), (90, 70, 56), seed=11, coat=paint_of, rough=.5, bare=lambda P: .30 * sstep(.03, .0, np.abs(np.abs(P[:, 2] - tz) - L * .47)))

    def tank_look(q):
        c, r, me = enamel(q)
        p = paint.at(q)
        on = np.zeros(len(p), F)
        both = [(x, rad, w, 0) for (x, rad), w in zip(spec, ('SALVAGE', 'NELLIE'))] if len(spec) > 1 else [(*spec[0], 'NELLIE', .024), (*spec[0], 'SALVAGE', -.024)]
        for x, rad, word, o in both:
            a = np.arctan2(q.P[:, 0] - x, -(q.P[:, 1] - ty))
            k = np.hypot(q.P[:, 0] - x, q.P[:, 1] - ty) < rad * 1.3
            on = np.maximum(on, stencil(word, q.P[:, 2] - tz + .045 * L, -a * rad - o, .040 if len(spec) > 1 else .032) * k)
        band_ = sstep(.012, .010, np.abs(q.P[:, 2] - tz - L * .36))      # a cream ring under the shoulder
        c = sprayed(c, p, np.maximum(on, band_), (232, 222, 190), .30)
        return c, r, me
    cl('bottles', tank_look, None, 760, uvw=.95, crease=False, **k1)
    glassy = lambda q: (np.tile(lin((34, 42, 46)), (len(q.P), 1)) * (1 + .25 * fbm(paint.at(q), .3, 3, .6, 5))[:, None].astype(F), (.07 + .10 * sstep(.15, .6, fbm(paint.at(q), .5, 4, .6, 6))).astype(F), .90)
    cl('glass', glassy, None, 260, uvw=1, crease=False, obj='visor', tset=2)
    cl('lens', lambda q: (np.tile(lin((226, 230, 226)), (len(q.P), 1)), np.full(len(q.P), .12, F), 0.0), None, None, uvw=1, crease=False, obj='lens', tset=2)
    gloves(m, pad=(74, 80, 84) if not moss else (190, 92, 34))


def about(m, r):
    """What Godot needs to know that a talking person's file does not say."""
    at, f = m.diver['lamp']
    return dict(height=round(m.stature, 2), height_helmet=round(float(m.diver['C'][2] + m.diver['R'] * 1.03), 2), radius=.32, head_bone='head', eye_height=round(float(m.eye['r'][0][2]), 3), hand_bones=['prop_r', 'prop_l'], lamp_bone='lamp',
                visor_object=f'{m.name}_visor', lens_object=f'{m.name}_lens',
                notes='No face and no blend shapes. The bone lamp lies in the lens of the helmet lamp, its y axis along the beam: hang the SpotLight3D there, and make the material of the object <id>_lens glow while it is lit. prop_r and prop_l lie in the grip, x from palm to back, y toward the thumb.')
