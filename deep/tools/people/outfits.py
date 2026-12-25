"""Clothes of Kit, Lamb, Dobbs, Anselm and Dr Vance, cut and draped like Olwen's in dress.py."""
import numpy as np
import cloth
import gear
from clay import unit
from cloth import tris
from dress import collar, cuffs, under
from flesh import F, noise, sstep
from hair import smooth_path
from wear import add, band, boundary, grid, outward, piece, ribbon, shell

UP = np.array([0, 0, 1.0])


def loops(g):
    """The openings of a garment by name: neck, hem (or hem_r, hem_l of trousers), sleeve_r, sleeve_l."""
    v, out = g['hv'], {}
    top = v[:, 2].max()
    for l in boundary(g['hf']):
        if len(l) < 20:
            continue
        c = v[l].mean(0)
        if abs(c[0]) < .05:
            k = 'neck' if c[2] > top - .25 else 'hem'
        else:
            k = ('sleeve' if c[2] > .6 else 'hem') + ('_r' if c[0] > 0 else '_l')
        out.setdefault(k, v[l])
    return out


def tall(fit):
    return fit.m.height / 1.63


def neckline(h, deep=0.0, wide=.082):
    """Cloth stays below the root of the neck, `deep` lower in front."""
    return lambda p: (p[:, 2] < (1.385 - deep) * h - .10 * np.clip(p[:, 1], 0, .2)) | ((np.hypot(p[:, 0], p[:, 1] - .02) > wide * h) & (p[:, 1] < .05))


def shirt(fit, to=1.86, low=.93, loose=.016, sleeve=.012, belly=.0, seed=1, wide=.082, deep=0.0, puff=.05, held=True, tuck=0.0, neck=None, line=None, taper=0.0, **k):
    """A shirt or a jumper: sleeves as far as `to` (1 shoulder, 2 elbow, 3 wrist), hem at height `low` of a 1.63 m figure."""
    h = tall(fit)
    ok = neck or neckline(h, deep, wide)
    top = lambda p, arm: sstep(1.31 * h, 1.36 * h, p[:, 2]) * (arm < 1)

    def slack(a, d):
        up = np.abs(d[:, 2])
        ar = sstep(.17, .20, np.abs(a[:, 0]) / h) * (a[:, 2] > 1.0 * h)
        return 1.01 + puff * up * sstep(1.3 * h, 1.2 * h, a[:, 2]) + (.05 + puff) * ar * up

    def trim(q, arm, leg):
        q = q.copy()
        k = (arm < 1) & (q[:, 2] < low * h + .08)
        q[k, 2] = low * h
        return q if line is None else line(q, arm)
    hem = lambda p: sstep(max(low, tuck) * h + .035 * (not tuck), max(low, tuck) * h - .015 * bool(tuck), p[:, 2]) * held
    return fit.garment(keep=lambda p, arm, leg: (arm < to) & (p[:, 2] > low * h) & ok(p),
                       ease=lambda p, arm, leg: ((loose + sleeve * (arm > 0)) * (1 - taper * sstep(to - .55, to - .03, arm)) + belly * np.exp(-((p[:, 2] / h - .99) / .12) ** 2) * (arm < 1)) * (1 - .6 * top(p, arm)) * (1 - .92 * (arm < 1) * sstep(tuck * h + .02, tuck * h - .015, p[:, 2])),
                       hold=lambda p, arm, leg: np.maximum(np.maximum(hem(p), top(p, arm)), sstep(to - .06, to - .01, arm)), slack=slack, seed=seed, trim=trim, **k)


def trousers(fit, waist=.985, hem=.085, loose=.012, leg_ease=.014, flare=.0, long=.07, seed=2, over=(), **k):
    h = tall(fit)
    lo = lambda z: sstep(.62 * h, .22 * h, z)

    def trim(q, arm, leg):
        q = q.copy()
        k = q[:, 2] < hem + .12
        q[k, 2] = hem + .10 * (q[k, 1] - np.median(q[k, 1])).clip(-.05, .06)
        q[~k, 2] = waist * h
        return q
    return fit.garment(keep=lambda p, arm, leg: (arm < 1) & (p[:, 2] < waist * h) & (p[:, 2] > hem),
                       ease=lambda p, arm, leg: loose + leg_ease * (leg > 0) * sstep(.92 * h, .6 * h, p[:, 2]) + flare * lo(p[:, 2]),
                       hold=lambda p, arm, leg: np.maximum(sstep(waist * h - .05, waist * h - .012, p[:, 2]), sstep(hem + .03, hem + .004, p[:, 2]) * .6),
                       slack=lambda a, d: 1.01 + long * lo(a[:, 2]) * np.abs(d[:, 2]), seed=seed, over=over, trim=trim, **k)


def on_cloth(P, solid, gap=.004, rounds=3, m=26):
    """A path laid on a surface, with the surface's direction along it."""
    P = smooth_path(np.asarray(P, float), m)
    for _ in range(rounds):
        j = solid.near(P)
        P = P + solid.n[j] * (gap - ((P - solid.v[j]) * solid.n[j]).sum(1))[:, None]
        P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25
    N = solid.n[solid.near(P)]
    for _ in range(3):
        N[1:-1] = unit(N[1:-1] * .5 + (N[:-2] + N[2:]) * .25)
    return P, N


def tape(fit, src, solid, P, wide, *bones, gap=.004, m=26, thick=.0022):
    P, N = on_cloth(P, solid, gap, m=m)
    r = ribbon(P, N, wide, thick)
    return piece(*r, fit.borrow(r[0], *bones, src=src))


def belt(fit, src, z, wide=.034, gap=.005, tilt=0.0, soft=2):
    """A strap round the body at one height, closed."""
    a = np.linspace(-np.pi, np.pi, 41)
    pts = src['hv'][fit.of(src['hW'], 'upperarm', 'forearm') < .45]
    R = shell(pts, np.array([z - .012, z, z + .012]), a, (0, .02), soft=0)
    r = np.nanmax(np.where(np.isfinite(R), R, 0), 0)
    for _ in range(soft):
        r = np.maximum(r, r * .5 + (np.roll(r[:-1], 1)[np.r_[0:40, 0]] + np.roll(r[:-1], -1)[np.r_[0:40, 0]]) * .25)
    r[-1] = r[0]
    P = np.stack([(r + gap) * np.sin(a), .02 + (r + gap) * np.cos(a), z + tilt * np.cos(a)], 1)
    N = np.stack([np.sin(a), np.cos(a), a * 0], 1)
    v, f, uv = ribbon(P, N, wide, .003)
    return piece(v, f, uv, fit.borrow(v, 'hips', 'spine', src=src))


def ring_on(fit, src, at_, ax, wide, gap, *bones, reach=.13, n=26, thick=.003):
    """An elastic band round a limb, on the outermost folds of its sleeve."""
    p = src['hv'] - at_
    t = p @ ax
    k = (np.abs(t) < wide) & (np.linalg.norm(p, axis=1) < reach)
    e1 = unit(np.array([0, 1.0, 0]) - ax * ax[1])
    e2 = np.cross(ax, e1)
    a, r = np.arctan2(p[k] @ e2, p[k] @ e1), np.linalg.norm(p[k] - t[k, None] * ax, axis=1)
    th = np.linspace(0, 2 * np.pi, n + 1)
    R = np.array([r[np.abs(np.angle(np.exp(1j * (a - q)))) < .30].max(initial=0) for q in th])
    R = np.where(R > 0, R, np.median(R[R > 0]))
    for _ in range(3):
        c = (np.roll(R[:-1], 1) + np.roll(R[:-1], -1)) / 2
        R[:-1] = R[:-1] * .5 + c * .5
        R[-1] = R[0]
    N = np.cos(th)[:, None] * e1 + np.sin(th)[:, None] * e2
    r = ribbon(at_ + N * (R + gap)[:, None], N, wide, thick)
    return piece(*r, fit.borrow(r[0], *bones, src=src))


def waistband(fit, legs, top, z, wide=.036, gap=.005):
    """Covers the join of shirt and trousers."""
    both = dict(hv=np.concatenate([legs['hv'], top['hv']]), hW=np.concatenate([legs['hW'], top['hW']]))
    return belt(fit, both, z, wide, gap)


def patch(fit, src, solid, at, w, tall_, gap=.0045, n=7, sag=.0, drop=UP, round_=0.0, bones=('chest', 'spine', 'shoulder')):
    """A patch pocket: a small sheet laid on the cloth about the point `at`."""
    j = solid.near(np.array([at], float))[0]
    N = unit(solid.n[j] * [1, 1, .2])
    x = unit(np.cross(N, drop))
    y = np.cross(x, N)
    u, t = np.linspace(-1, 1, n), np.linspace(1, -1, n)
    U_, T_ = u[None] * np.sqrt(1 - round_ * t[:, None] ** 2), t[:, None] * np.sqrt(1 - round_ * u[None] ** 2)      # round_ takes the corners off
    G = solid.v[j] + x * (U_ * w / 2)[..., None] + y * (T_ * tall_ / 2)[..., None]
    G = G.reshape(-1, 3) + N * .01
    for _ in range(2):
        k = solid.near(G)
        G = G + N * ((gap - ((G - solid.v[k]) * solid.n[k]).sum(1)) / np.maximum((solid.n[k] @ N), .3))[:, None]
    G = G.reshape(n, n, 3)
    G[0] += N * sag
    v, f, uv = grid(G)
    f, uv = outward(v, f, uv, solid.v[j] - N * .1)
    from wear import thicken
    v, f, uv = thicken(v, f, uv, .003)
    return piece(v, f, uv, fit.borrow(v, *bones, src=src)), (solid.v[j], x, y, N)


def rod(a, b, r, W, n=8, tip=None, rings=2):
    """A straight round bar from a to b; `tip` is the length of a sharpened end at b."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    x = unit(np.cross(d, [.3, .9, .1]))
    y = np.cross(d, x)
    L = np.linalg.norm(b - a)
    prof = [(0, 0), (r, 0)] + [(r, L * i / rings) for i in range(1, rings)] + ([(r, L), (0, L)] if not tip else [(r, L - tip), (0, L)])
    v, f, uv = gear.lathe(prof, n)
    v = a + v[:, :1] * x + v[:, 1:2] * y + v[:, 2:] * d
    f, uv = outward(v, f, uv, (a + b) / 2)
    return piece(v, f, uv, np.repeat(np.asarray(W)[None], len(v), 0))


def scroll(a, b, r, W, turns=1.6, n=26, seed=0):
    """A rolled sheet of paper: a spiral, seen from its open ends."""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    x = unit(np.cross(d, [.3, .9, .1]))
    y = np.cross(d, x)
    t = np.linspace(0, 2 * np.pi * turns, n) + seed
    q = r * np.linspace(.62, 1, n)
    P = (np.cos(t) * q)[:, None] * x + (np.sin(t) * q)[:, None] * y
    v, f, uv = grid(np.array([a + P, (a + b) / 2 + P, b + P * 1.03]))
    f, uv = outward(v, f, uv, (a + b) / 2)
    from wear import thicken
    v, f, uv = thicken(v, f, uv, .0008)
    return piece(v, f, uv, np.repeat(np.asarray(W)[None], len(v), 0))


def kit(fit):
    """A check shirt too big at the shoulders, braces, trousers that stopped too soon, a quiver of rolled charts, a pocket of pencils."""
    m, h = fit.m, tall(fit)
    top = shirt(fit, to=2.42, low=.93, tuck=.985, loose=.022, sleeve=.017, puff=.07, seed=11)
    op = loops(top)
    legs = trousers(fit, waist=.995, hem=.135 * h, loose=.018, leg_ease=.022, long=.10, seed=12)
    under(top, legs, deep=.012, margin=.034)
    on = cloth.Solid((top['hv'], top['hf']), (legs['hv'], legs['hf']))
    ps = []
    for s in (1, -1):                                              # braces, crossed behind
        P = np.array([[.088 * s, .16, .950], [.082 * s, .16, 1.08], [.080 * s, .14, 1.22], [.085 * s, .07, 1.335], [.080 * s, -.02, 1.375], [.055 * s, -.09, 1.32], [.0, -.13, 1.20], [-.05 * s, -.13, 1.08], [-.075 * s, -.14, .950]]) * h
        ps.append(tape(fit, top, on, P, .030, 'chest', 'spine', 'hips', 'shoulder', 'upperarm', gap=.0055 + .0015 * (s > 0), m=40))
    band_ = waistband(fit, legs, top, .987 * h)
    pocket, (c, x, y, N) = patch(fit, top, on, np.array([.112, .16, 1.235]) * h, .088, .105, sag=.004)
    Wc = fit.borrow(np.array([c]), 'chest', src=top)[0]
    pens = []
    rng = np.random.default_rng(4)
    for i, u in enumerate(np.linspace(-.030, .030, 6)):
        a = c + x * u + N * .008 - y * .02
        b = c + x * (u * 1.25 + rng.normal(0, .004)) + N * (.010 + rng.uniform(0, .004)) + y * (.078 + rng.uniform(-.012, .022))
        pens.append(rod(a, b, .0037, Wc, 6, tip=.012))
    # the quiver on the back: a canvas tube on a strap, charts standing out of it over the left shoulder
    ch = np.asarray(m.seg['chest'][0], float)
    j = on.near(np.array([[0, -.3, 1.18 * h]]))[0]
    mid = on.v[j] + on.n[j] * [0, 1, 0] * .062
    d = unit(np.array([-.50, .02, 1.0]))
    a, b = mid - d * .27, mid + d * .27
    Wb = np.zeros(len(m.names), F)
    Wb[m.names.index('chest')] = 1
    prof = [(0, 0), (.044, .002), (.050, .012), (.050, .05), (.0525, .052), (.0525, .072), (.050, .074), (.050, .47), (.0535, .472), (.0535, .54), (.0465, .54), (.0455, .44), (0, .43)]
    v, f, uv = gear.lathe(prof, 18)
    ex = unit(np.cross(d, [0, 1.0, 0]))
    v = a + v[:, :1] * ex + v[:, 1:2] * np.cross(d, ex) + v[:, 2:] * d
    f, uv = outward(v, f, uv, mid)
    tube = piece(v, f, uv, np.repeat(Wb[None], len(v), 0))
    charts = []
    ey = np.cross(d, ex)
    for i, (px, py, r, L) in enumerate(((-.020, .012, .021, .20), (.021, .010, .019, .27), (.002, -.024, .017, .15), (-.004, .004, .012, .32))):
        q = ex * px + ey * py
        charts.append(scroll(b + q - d * .10, b + q * 1.25 + d * L, r, Wb, seed=i * 1.7))
    strap = tape(fit, top, on, np.array([(b - d * .05 + [0, .055, 0]) / h, [-.085, -.02, 1.385], [-.06, .09, 1.33], [.02, .16, 1.20], [.11, .15, 1.08], [.17, .05, 1.045], [.12, -.10, 1.04], (a + d * .06 + [0, .055, 0]) / h]) * h, .036, 'chest', 'spine', 'shoulder', 'upperarm', gap=.0085, m=44)
    up, sole, lace = gear.boots(m, tall=1.05, long=1.06)
    return dict(shirt={**top, 'tint': (.40, .20, .06)}, collar={**collar(fit, top, op['neck'], seed=4), 'tint': (.40, .20, .06)}, cuffs={**cuffs(fit, top, op, tall=.040, seed=8, bones=('upperarm', 'forearm')), 'tint': (.34, .17, .06)},
                trousers={**legs, 'tint': (.09, .10, .06)}, waist={**band_, 'tint': (.085, .095, .055)}, braces={**add(*ps), 'tint': (.28, .035, .02)}, pocket={**pocket, 'tint': (.40, .20, .06)}, pencils={**add(*pens), 'tint': (.55, .33, .04)},
                tube={**tube, 'tint': (.10, .07, .045)}, charts={**add(*charts), 'tint': (.62, .56, .43)}, strap={**strap, 'tint': (.10, .07, .045)},
                boots={**up, 'tint': (.16, .085, .035)}, soles={**sole, 'tint': (.03, .027, .025)}, laces={**lace, 'tint': (.35, .10, .05)})


def sloped(legs, tall_, deep, rows=5):
    """Trousers as another garment feels them: their open top edge continues inward, so that nothing catches on it."""
    v, f = legs['hv'], legs['hf']
    l = max(boundary(f), key=lambda l: v[l][:, 2].mean())
    P, c = v[l], v[l].mean(0) * [1, 1, 0]
    t = np.linspace(0, 1, rows + 1)[1:, None, None]
    ring = P + (c - P * [1, 1, 0]) * (deep * t ** .7 / .13) + np.array([0, 0, tall_]) * t
    V = np.concatenate([v, ring.reshape(-1, 3)])
    n = len(l)
    at = np.concatenate([[l], len(v) + np.arange(rows * n).reshape(rows, n)])
    a, b = at[:-1], at[1:]
    q = np.stack([a, np.roll(a, -1, 1), np.roll(b, -1, 1), b], -1).reshape(-1, 4)
    N = np.cross(V[q[:, 1]] - V[q[:, 0]], V[q[:, 3]] - V[q[:, 0]])
    if (N * (V[q].mean(1) - c) * [1, 1, 0]).sum() < 0:
        q = q[:, ::-1]
    return V, np.concatenate([f, q])


def lamb(fit):
    """Shirt, tie, waistcoat and creased trousers, all exactly right down to one polished shoe; the other foot is in a wellington."""
    m, h = fit.m, tall(fit)
    top = shirt(fit, to=2.93, low=.93, tuck=.985, loose=.013, sleeve=.013, puff=.05, seed=21)
    op = loops(top)
    legs = trousers(fit, waist=1.0, hem=.092, loose=.012, leg_ease=.018, long=.02, seed=22)
    under(top, legs, deep=.010, margin=.012)
    z0 = 1.135 * h
    vee = lambda p: (p[:, 2] < z0 + np.abs(p[:, 0]) * 2.6 * (p[:, 1] > .0) + 9 * (p[:, 1] <= .0)) & ((np.hypot(p[:, 0], p[:, 1] - .02) > .080 * h) | (p[:, 2] < 1.37 * h))

    def line(q, arm):                                              # the edges of the V run straight
        k = (q[:, 1] > .03) & (np.abs(q[:, 0]) < .10 * h) & (q[:, 2] > z0 - .04)
        x = np.abs(q[k, 0])
        zz = z0 + 2.2 * x + .3 * (q[k, 2] - z0 - 2.2 * x)
        q[k, 0] = np.sign(q[k, 0]) * np.clip((q[k, 2] - z0) / 2.4, 0, .1 * h)
        q[k, 2] = q[k, 2] * .7 + zz * .3
        for s in (1, -1):                                          # each armhole is one flat cut, not the steps of the quads
            i = np.flatnonzero((q[:, 0] * s > .105 * h) & (q[:, 2] > 1.10 * h))
            if len(i) > 6:
                c = q[i].mean(0)
                n = np.linalg.svd(q[i] - c)[2][2]
                q[i] -= ((q[i] - c) @ n)[:, None] * n * .92
                e = unit(np.cross(n, [0, 1.0, 0]))
                b = np.stack([(q[i] - c) @ e, (q[i] - c) @ np.cross(n, e)], 1)
                a, r = np.arctan2(b[:, 1], b[:, 0]), np.linalg.norm(b, axis=1)
                w = np.exp(-(np.angle(np.exp(1j * (a[:, None] - a))) / .42) ** 2)
                q[i] += ((b / r[:, None] * ((w @ r) / w.sum(1))[:, None] - b) * .9) @ np.stack([e, np.cross(n, e)])
        lo = q[:, 2] < .95 * h
        q[lo, 2] -= .035 * np.exp(-((np.abs(q[lo, 0]) - .045) / .035) ** 2) * (q[lo, 1] > 0)      # two points in front
        return q
    vest = shirt(fit, to=1.10, low=.935, loose=.026, sleeve=.0, puff=.012, held=False, neck=vee, seed=23, over=((top['hv'], top['hf'][top['hv'][top['hf']][..., 2].min(1) > 1.045 * h]), sloped(legs, .07 * h, .010)), gap=.008, line=line)
    on = cloth.Solid((top['hv'], top['hf']))
    c = op['neck'].mean(0)
    front = lambda z: np.array([0, .3, z * h])
    P, N = on_cloth([front(1.352), front(1.30), front(1.24), front(1.16), front(1.10)], on, .0055, m=22)
    zz = np.linspace(1.352 * h, 1.105 * h, 22)                       # it hangs straight, over the folds
    P = np.stack([0 * zz, np.interp(-zz, -P[:, 2], P[:, 1]), zz], 1)
    for _ in range(6):
        P[1:-1, 1] = np.maximum(P[1:-1, 1], (P[:-2, 1] + P[2:, 1]) / 2)
    P[:, 1] -= .007 * np.linspace(1, 0, 22) ** 3                    # the knot sits back between the collar points
    N = unit(np.cross([1.0, 0, 0], np.gradient(P, axis=0)))
    N *= np.sign(N[:, 1:2])
    t = np.linspace(0, 1, 22)
    tie = piece(*(r := ribbon(P, N, .030 + .034 * t, .0035)), fit.borrow(r[0], 'chest', 'spine', src=top))
    kn = gear.lathe([(0, .021), (.010, .020), (.0185, .012), (.0165, -.004), (.0115, -.017), (0, -.019)], 10)
    v = kn[0] * [1, .62, 1] + P[0] + N[0] * .005 + [0, 0, -.004]
    f, uv = outward(v, kn[1], kn[2], v.mean(0))
    knot = piece(v, f, uv, fit.borrow(v, 'chest', src=top))
    tie = add(tie, knot)
    under(legs, vest, deep=.013, margin=.022, spare=.075)
    under(top, vest, deep=.006, margin=.04)
    ov = cloth.Solid((vest['hv'], vest['hf']))
    dots = []
    for z in (1.095, 1.055, 1.015, .975):
        i = np.argmin(np.linalg.norm(vest['hv'] - [0, .3, z * h], axis=1) + (vest['hv'][:, 1] < 0) * 9)
        dots.append(gear.button(vest['hv'][i] + [0, .0005, 0], [0, 1.0, .1], vest['hW'][i], .0068))
    pocket, (q, x, y, N) = patch(fit, vest, ov, np.array([-.085, .16, 1.17]) * h, .070, .016, gap=.004, n=5)
    Wc = fit.borrow(np.array([q]), 'chest', src=vest)[0]
    pens = [rod(q + x * u - y * .03 + N * .006, q + x * u + y * .042 + N * .008, .0045, Wc, 8) for u in (.004, .017)]
    bands = []
    for s in ('_r', '_l'):                                         # sleeve garters
        a, b = [np.asarray(m.seg[k + s][0], float) for k in ('upperarm', 'forearm')]
        bands.append(ring_on(fit, top, a + (b - a) * .58, unit(b - a), .015, .002, 'upperarm', 'forearm'))
    cu = []
    for s in ('_r', '_l'):
        a, b = [np.asarray(m.seg[k + s][0], float) for k in ('forearm', 'hand')]
        v, f, uv = band(op['sleeve' + s], .050, .0045, unit(b - a), 26, 7, up=.010, start=(0, 1, 0), lumpy=.04)
        cu.append(piece(v, f, uv, fit.borrow(v, 'forearm', src=top)))
    up, sole, lace = gear.boots(m, tall=.55, long=1.0, wide=.92, laces=3)
    welly, wsole = wellington(m, '_l', legs)
    left = lambda p: only(p, m, '_r')
    return dict(shirt={**top, 'tint': (.62, .62, .60)}, collar={**collar(fit, top, op['neck'], stand=.028, fall=.044, open_=.26, point=.45, seed=6), 'tint': (.66, .66, .64)}, cuffs={**add(*cu), 'tint': (.66, .66, .64)},
                trousers={**legs, 'tint': (.075, .08, .095)}, waistcoat={**vest, 'tint': (.055, .06, .075)}, tie={**tie, 'tint': (.03, .16, .17)}, buttons={**add(*dots), 'tint': (.02, .02, .02)},
                pocket={**pocket, 'tint': (.05, .055, .07)}, pens={**add(*pens), 'tint': (.02, .05, .20)}, garters={**add(*bands), 'tint': (.03, .03, .035)},
                shoe={**left(up), 'tint': (.018, .013, .012)}, soles={**left(sole), 'tint': (.03, .027, .025)}, laces={**left(lace), 'tint': (.02, .02, .02)}, welly={**welly, 'tint': (.05, .10, .035)}, wsole={**wsole, 'tint': (.16, .11, .05)})


def only(p, m, s):
    """The half of a pair that belongs to one foot."""
    j = 1 if s == '_r' else -1
    f = p['f'][(p['v'][p['f']][:, :, 0].mean(1) * j) > 0]
    keep = (p['v'][p['f']][:, :, 0].mean(1) * j) > 0
    u, inv = np.unique(f, return_inverse=True)
    return dict(p, v=p['v'][u], f=inv.reshape(f.shape), uv=p['uv'][keep], W=p['W'][u])


def wellington(m, s, legs=None):
    """A rubber boot to below the knee, too wide for the leg in it; trousers are tucked in."""
    n = m.names.index
    old = gear.UPPER
    gear.UPPER = [((-.048, .118), (.060, .140), .046), ((-.050, .112), (.062, .134), .048)] + old[2:3] + [((b[0] - .004, b[1]), (t[0] + .006, t[1] + .006), w + .004) for b, t, w in old[3:]]
    up, sole, _ = gear.boots(m, tall=1.0, long=1.08, wide=1.12, laces=1)
    gear.UPPER = old
    up, sole = only(up, m, s), only(sole, m, s)
    a, k = np.asarray(m.seg['foot' + s][0], float), np.asarray(m.seg['shin' + s][0], float)
    ax = unit(k - a)
    t = np.linspace(0, 2 * np.pi, 21)
    ring = lambda q, rx, ry, dy=0: a + ax * q + np.stack([rx * np.sin(t), dy + ry * np.cos(t), 0 * t], 1)
    L = np.linalg.norm(k - a)
    rows = [(-.012, .044, .050, .010), (.045, .057, .062, .004), (.10, .058, .063, -.002), (.16, .062, .066, -.010), (.22, .067, .070, -.014), (.27, .070, .073, -.014), (.30, .071, .074, -.013), (.304, .074, .077, -.013), (.318, .074, .077, -.013), (.322, .070, .073, -.013), (.27, .066, .069, -.013)]
    G = [ring(q * L / .40, x, y, d) for q, x, y, d in rows]
    v, f, uv = grid(np.array(G))
    f, uv = outward(v, f, uv, a + ax * .15)
    W = np.zeros((len(v), len(m.names)), F)
    W[:, n('shin' + s)] = sstep(.02, .10, (v - a) @ ax)
    W[:, n('foot' + s)] = 1 - W[:, n('shin' + s)]
    if legs is not None:                                           # the trouser leg goes in at the top
        for a_, b_ in (('v', 'f'), ('hv', 'hf')):
            p = legs[a_]
            side = p[:, 0] * (1 if s == '_r' else -1) > 0
            q = (p - a) @ ax
            o = p - a - q[:, None] * ax - np.array([0, -.012, 0])
            r = np.linalg.norm(o, axis=1)
            w = side * sstep(.345 * L / .40, .300 * L / .40, q)
            legs[a_] = p + o / np.maximum(r, 1e-6)[:, None] * ((np.minimum(r, .056) - r) * w)[:, None]
            ok = ~(side & (q < .25 * L / .40))[legs[b_]].all(1)
            key = 'uv' if b_ == 'f' else 'huv'
            legs[b_], legs[key] = legs[b_][ok], legs[key][ok]
    return add(up, piece(v, f, uv, W)), sole


def dobbs(fit):
    """A cardigan as old as his radio, buttoned shirt, slack trousers, felt slippers, headphones round his neck."""
    m, h = fit.m, tall(fit)
    top = shirt(fit, to=2.70, low=.93, tuck=.985, loose=.012, sleeve=.010, puff=.04, seed=31)
    op = loops(top)
    legs = trousers(fit, waist=1.0, hem=.070, loose=.020, leg_ease=.024, long=.12, seed=32)
    under(top, legs, deep=.010, margin=.012)
    gapf = lambda p: ~((p[:, 1] > .02) & (np.abs(p[:, 0]) < .040 + .055 * sstep(1.12 * h, 1.34 * h, p[:, 2])))
    neck = lambda p: neckline(h, 0, .092)(p) & gapf(p)
    card = shirt(fit, to=2.90, low=.855, loose=.034, sleeve=.024, puff=.10, held=False, neck=neck, taper=.6, seed=33, over=((top['hv'], top['hf']), (legs['hv'], legs['hf'])), gap=.007)
    under(top, card, deep=.006, margin=.03)
    under(legs, card, deep=.010, margin=.07)
    edge = max(boundary(card['hf']), key=len)
    E = card['hv'][edge]
    v = card['hv']
    # the ribbed front band runs up one side, round the neck, and down the other
    on = cloth.Solid((card['hv'], card['hf']))
    low = v[:, 2].min()
    k = E[:, 2] > low + .012
    o = np.r_[E, E]
    kk = np.r_[k, k]
    st = np.flatnonzero(kk & ~np.r_[False, kk[:-1]])
    best = max(((s, next((i for i in range(s, len(kk)) if not kk[i]), len(kk))) for s in st), key=lambda q: q[1] - q[0])
    P = smooth_path(o[best[0]:best[1]][::3], 84)
    for _ in range(4):
        P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25
    N = on.n[on.near(P)]
    for _ in range(6):
        N[1:-1] = unit(N[1:-1] * .5 + (N[:-2] + N[2:]) * .25)
    r = ribbon(P, N, .036, .0055)
    rib = [piece(*r, fit.borrow(r[0], 'chest', 'shoulder', 'spine', 'hips', 'thigh', src=card))]
    n_ = len(E)                                                    # and a ribbed hem from front to front
    H_ = o[(best[1] - 2):(best[0] + n_ + 2)] if best[0] + n_ > best[1] else o[(best[1] - 2 - n_):(best[0] + 2)]
    H_ = smooth_path(H_[::3], 72)
    H_[:, 2] = np.convolve(np.pad(H_[:, 2], 8, 'edge'), np.ones(17) / 17, 'valid') + .010
    for _ in range(6):
        H_[1:-1] = H_[1:-1] * .5 + (H_[:-2] + H_[2:]) * .25
    N_ = on.n[on.near(H_)] * [1, 1, .2]
    for _ in range(6):
        N_[1:-1] = unit(N_[1:-1] * .5 + (N_[:-2] + N_[2:]) * .25)
    r = ribbon(H_ + unit(N_) * .001, unit(N_), .052, .0065)
    rib.append(piece(*r, fit.borrow(r[0], 'spine', 'hips', 'thigh', src=card)))
    for s in ('_r', '_l'):
        a, b = [np.asarray(m.seg[k_ + s][0], float) for k_ in ('forearm', 'hand')]
        lo = sorted(boundary(card['hf']), key=len)
        lp = [card['hv'][l] for l in lo if len(l) > 12 and abs(card['hv'][l].mean(0)[0]) > .15 and (card['hv'][l].mean(0)[0] > 0) == (s == '_r')]
        q = band(lp[0], .050, .006, unit(b - a), 26, 9, up=-.004, start=(0, 1, 0), lumpy=.08)
        rib.append(piece(*q, fit.borrow(q[0], 'forearm', src=card)))
    dots = []
    for z in (1.12, 1.05, .98, .91):
        i = np.argmin(np.abs(P[:, 2] - z * h) + (P[:, 0] < 0) * 9)
        dots.append(gear.button(P[i] + N[i] * .0055, N[i], fit.borrow(P[i:i + 1], 'chest', 'spine', 'hips', src=card)[0], .010))
    up, sole, _ = gear.boots(m, tall=.40, long=1.03, wide=1.06, laces=1)
    strap = waistband(fit, legs, top, .992 * h, gap=.002)
    k = strap['v'][strap['f']][:, :, 1].mean(1) > .05               # only what the cardigan leaves open
    strap['f'], strap['uv'] = strap['f'][k], strap['uv'][k]
    return dict(shirt={**top, 'tint': (.42, .46, .50)}, collar={**collar(fit, top, op['neck'], stand=.026, open_=.30, point=.40, seed=6), 'tint': (.42, .46, .50)}, trousers={**legs, 'tint': (.13, .10, .07)}, waist={**strap, 'tint': (.05, .03, .02)},
                cardigan={**card, 'tint': (.16, .055, .05)}, rib={**add(*rib), 'tint': (.13, .04, .038)}, buttons={**add(*dots), 'tint': (.25, .16, .08)}, slippers={**up, 'tint': (.10, .12, .16)}, soles={**sole, 'tint': (.12, .09, .06)}, phones=headphones(fit, card))


def headphones(fit, src):
    """An operator's headset hung round the neck, cups on the collarbones."""
    m, h = fit.m, tall(fit)
    n = m.names.index
    W = np.zeros(len(m.names), F)
    W[n('chest')] = 1
    solid = cloth.Solid((src['hv'], src['hf']), (fit.v, fit.skin))
    ps = []
    at_ = []
    for s in (1, -1):
        q = np.array([.082 * s, .2, 1.315]) * h
        j = solid.near(q[None])[0]
        N = unit(solid.n[j] + [0, .3, .1])
        c = solid.v[j] + N * .017
        x = unit(np.cross(N, UP))
        y = np.cross(x, N)
        for prof, sc in (([(0, -.010), (.022, -.010), (.026, -.015), (.038, -.015), (.044, -.009), (.043, -.002), (.036, .000), (.037, .003), (.036, .011), (.031, .014), (.012, .015), (.010, .012), (0, .012)], 1.0),):
            v, f, uv = gear.lathe(prof, 18)
            v = c + v[:, :1] * x * sc + v[:, 1:2] * y * sc + v[:, 2:] * N
            f, uv = outward(v, f, uv, c)
            ps.append(piece(v, f, uv, np.repeat(W[None], len(v), 0)))
        at_.append((c, N))
    (a, Na), (b, Nb) = at_
    H = np.array([a + Na * .004 + [.030, 0, .020], [.118 * h, .035, 1.372 * h], [.106 * h, -.055, 1.405 * h], [0, -.115, 1.400 * h], [-.106 * h, -.055, 1.405 * h], [-.118 * h, .035, 1.372 * h], b + Nb * .004 + [-.030, 0, .020]])
    P = smooth_path(H, 34)
    out = unit((P - [0, .0, 1.39 * h]) * [1, 1, .4])
    r = ribbon(P, out, .016, .003)
    ps.append(piece(*r, np.repeat(W[None], len(r[0]), 0)))
    return {**add(*ps), 'tint': (.03, .028, .026)}


def anselm(fit):
    """A jumper he knitted himself, pattern across the yoke, sleeves shoved up his forearms; miner's trousers and very large boots."""
    m, h = fit.m, tall(fit)
    nk, hd = np.asarray(m.seg['neck'][0], float), np.asarray(m.seg['head'][0], float)
    ax = unit(hd - nk)

    def neck(p):                                                   # all but the neck itself
        t = (p - nk) @ ax
        return (np.linalg.norm(p - nk - t[:, None] * ax, axis=1) > .078) | (t < .005)
    top = shirt(fit, to=2.52, neck=neck, low=.87, loose=.034, sleeve=.028, belly=.012, puff=.13, held=False, wide=.066, taper=.62, seed=41, gap=.012)
    op = loops(top)
    legs = trousers(fit, waist=1.0, hem=.120, loose=.018, leg_ease=.026, long=.10, seed=42)
    rib = []
    v, f, uv = band(op['hem'], .062, .009, UP, 52, 3, up=.010, lumpy=.10, even=0)
    rib.append(piece(v, f, uv, fit.borrow(v, 'hips', 'spine', 'thigh', src=top)))
    t = np.linspace(0, 2 * np.pi, 60)[:-1]                         # the rolled collar
    e1 = unit(np.array([0, 1.0, 0]) - ax * ax[1])
    c = nk + ax * .030
    ring = c + np.outer(np.cos(t), e1) * .088 + np.outer(np.sin(t), np.cross(ax, e1)) * .086
    v, f, uv = band(ring, .070, .016, ax, 40, 4, up=0, lumpy=.10, even=.2)
    rib.append(piece(v, f, uv, fit.borrow(v, 'chest', 'neck', 'shoulder', src=top)))
    for s in ('_r', '_l'):
        a, b = [np.asarray(m.seg[k + s][0], float) for k in ('forearm', 'hand')]
        v, f, uv = band(op['sleeve' + s], .060, .010, unit(b - a), 28, 5, up=-.006, start=(0, 1, 0), lumpy=.22)
        rib.append(piece(v, f, uv, fit.borrow(v, 'forearm', src=top)))
    up, sole, lace = gear.boots(m, tall=1.12, long=1.06, wide=1.12)
    return dict(jumper={**top, 'tint': (.10, .16, .15)}, rib={**add(*rib), 'tint': (.42, .36, .26)}, trousers={**legs, 'tint': (.09, .07, .05)},
                boots={**up, 'tint': (.06, .045, .035)}, soles={**sole, 'tint': (.03, .027, .025)}, laces={**lace, 'tint': (.30, .24, .14)})
