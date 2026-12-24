"""Cloth, leather, steel: paint and relief for the baker. A paint takes a Look and returns (albedo, rough, metal); P in metres."""
import numpy as np
from flesh import F, fbm, lin, noise, ridged, sstep, worley

at = lambda q: (q.P * F(100)).astype(F)                             # centimetres


def cloth(rgb, worn=(0, 0, 0), wear=.5, dirt=.4, low=.35, rough=.86, soil=(70, 56, 42), extra=None, seed=0):
    """Dyed cloth: paler on folds that rub, darker in creases, dirtier toward the floor."""
    def f(q):
        p = at(q)
        big, mid, fine = fbm(p, .06, 3, .55, seed + 3), fbm(p, .35, 3, .6, seed + 5), noise(np.c_[q.uv * 1000, q.uv[:, :1] * 0].astype(F), .7, seed + 7)
        c = np.tile(lin(rgb), (len(p), 1)) * (1 + .07 * big + .04 * mid + .06 * fine)[:, None]
        ridge = sstep(.935, .995, q.cav) * (.55 + .45 * sstep(-.3, .4, mid)) + .16 * sstep(-.1, .7, big + .4 * mid)
        c += (lin(worn) - c) * (wear * .55 * ridge)[:, None]
        c *= (.62 + .38 * sstep(.25, .95, q.cav))[:, None]
        d = sstep(low * 100, 0, p[:, 2]) * .55 + sstep(.25, .75, fbm(p, .09, 4, .6, seed + 11)) * .45
        c += (lin(soil) - c) * np.clip(d * dirt * (1 + .6 * mid), 0, .8)[:, None]
        r = np.full(len(p), rough, F) - .05 * ridge
        if extra:
            c, r = extra(q, p, c, r)
        return np.clip(c, .003, .85).astype(F), np.clip(r, .2, .98).astype(F), 0.0
    return f


def twill(scale=1.0, deep=.00012, crumple=.0004, seam=None):
    """Diagonal weave and a little crumpling, metres."""
    def f(q):
        u = q.uv.astype(F) * F(1000 / scale)
        h = np.sin((u[:, 0] + u[:, 1] * .8) * 3.1) * deep * .7 + fbm(at(q), .9, 3, .5, 7) * F(crumple)
        return (h if seam is None else h + seam(q)).astype(F)
    return f


def canvas(scale=1.0, deep=.00016, crumple=.0004, seam=None):
    def f(q):
        u = q.uv.astype(F) * F(1000 / scale)
        h = np.sin(u[:, 0] * 2.6) * np.sin(u[:, 1] * 2.6) * deep + fbm(at(q), .8, 3, .5, 9) * F(crumple)
        return (h if seam is None else h + seam(q)).astype(F)
    return f


def leather(rgb, worn, scuff=.6, seed=0, rough=.55):
    def f(q):
        p = at(q)
        a, b = fbm(p, .25, 4, .6, seed + 2), fbm(p, 1.6, 3, .6, seed + 4)
        c = np.tile(lin(rgb), (len(p), 1)) * (1 + .25 * a + .12 * b)[:, None]
        w = np.clip(sstep(.05, .5, b + .6 * a) * .6 + sstep(.90, 1.0, q.cav) * .3, 0, 1) * scuff
        c += (lin(worn) - c) * (w * .55)[:, None]
        c *= (.55 + .45 * sstep(.2, .9, q.cav))[:, None]
        mud = sstep(9, 1, p[:, 2] + 4 * a) * .5
        c += (lin((78, 66, 52)) - c) * np.clip(mud, 0, .6)[:, None]
        return np.clip(c, .003, .8).astype(F), np.clip(rough + .22 * w + .25 * mud - .06 * b, .25, .95).astype(F), 0.0
    return f


def grain(q):
    f1, f2, _ = worley(at(q), 3.2, 3)
    return ((sstep(.0, .22, f2 - f1) - 1) * .00012 + fbm(at(q), .7, 3, .55, 4) * .0004).astype(F)


def plain(rgb, rough=.7, metal=0.0, vary=.12, seed=0):
    def f(q):
        p = at(q)
        a = fbm(p, .8, 3, .6, seed)
        c = np.tile(lin(rgb), (len(p), 1)) * (1 + vary * a)[:, None] * (.7 + .3 * sstep(.3, .95, q.cav))[:, None]
        return np.clip(c, .003, .9).astype(F), np.clip(rough + .12 * a, .1, .98).astype(F), metal
    return f


def steel(q):
    """Used kitchen steel: fine scratches, water spots, a film near the rivets."""
    p = at(q)
    a = fbm(p, .7, 3, .6, 5)
    s = noise(p * F([9, 9, 1.2]), 1, 6)
    c = np.tile(lin((186, 180, 170)), (len(p), 1)) * (1 + .10 * a + .06 * s)[:, None]
    g = sstep(.1, .5, a)
    c += (lin((104, 88, 70)) - c) * (g * .35)[:, None]
    return np.clip(c, .01, .9).astype(F), np.clip(.30 + .14 * g + .08 * s, .12, .8).astype(F), .92


def stains(q, p, c, r):
    """An apron's history: wiped hands at the hips, splashes of soup, a burn, flour."""
    x, z = p[:, 0], p[:, 2]
    n = fbm(p, .22, 4, .6, 21)
    wipe = (np.exp(-((np.abs(x) - 14) / 6.5) ** 2 - ((z - 84) / 9) ** 2)) * sstep(-.25, .45, n + .5 * noise(p * F([.5, .5, .12]), 1, 22))
    c += (lin((120, 88, 58)) - c) * (wipe * .62)[:, None]
    f1, _, cid = worley(p + noise(p, .5, 23)[:, None] * F(.8), .14, 24)
    spot = sstep(.30, .16, f1 * (1.0 + cid)) * (cid > .45) * sstep(118, 90, z)
    ring = np.exp(-((f1 * (1.0 + cid) - .27) / .03) ** 2) * (cid > .45) * sstep(118, 90, z)
    c += (lin((142, 92, 46)) - c) * np.clip(spot * .30 + ring * .28, 0, .6)[:, None]
    g1, _, gid = worley(p, .42, 25)
    c += (lin((112, 58, 34)) - c) * (sstep(.24, .12, g1) * (gid > .80) * .5 * np.exp(-((z - 95) / 18) ** 2))[:, None]
    fl = sstep(.05, .5, fbm(p, .12, 4, .65, 27)) * np.exp(-((x + 5) / 12) ** 2 - ((z - 105) / 12) ** 2)
    c += (lin((232, 226, 212)) - c) * (fl * .45)[:, None]
    return c, r


def check(c, r, u, tone, thin, size=.052):
    """A woven check over a cloth colour: broad bands of `tone`, a fine line of `thin`; u in metres."""
    a = np.mod(u / F(size), 1)
    wide = sstep(.05, .07, a) * sstep(.47, .45, a)
    line = sstep(.72, .735, a) * sstep(.785, .77, a)
    c = c * (1 - .42 * wide.mean(1))[:, None] + lin(tone) * (.42 * wide.mean(1))[:, None]
    return c * (1 - .5 * line.max(1))[:, None] + lin(thin) * (.5 * line.max(1))[:, None], r


def flannel(tone, thin, size=.052):
    return lambda q, p, c, r: check(c, r, q.uv.astype(F), tone, thin, size)


def pinstripe(tone, gap=.014):
    def f(q, p, c, r):
        a = np.abs(np.mod(q.uv[:, 0] / gap, 1) - .5) * gap
        return c + (lin(tone) - c) * (.5 * sstep(.0007, .0003, a))[:, None], r
    return f


def stitches(u, size):
    """Knitted V's: height 0..1 and the stitch's row and column. u in metres, size = width of one stitch."""
    x, y = u[:, 0] / size, u[:, 1] / (size * .78)
    col = np.floor(x)
    s = np.abs(x - col - .5) * 2                                    # 0 in the middle of the stitch, 1 between two
    v = np.mod(y + s * .62, 1)
    h = np.sin(np.pi * np.clip(s, .02, .98)) ** .7 * (.55 + .45 * np.sin(np.pi * v) ** .6)
    return h.astype(F), np.floor(y + s * .62), col


def knit(size=.0068, deep=.0011, ribs=0):
    """Relief of knitted wool; with ribs, of a knit-two purl-two border."""
    def f(q):
        u = q.uv.astype(F)
        h, _, _ = stitches(u, size)
        out = h * F(deep) + fbm(at(q), 2.2, 3, .6, 13) * F(.0003)
        if ribs:
            out = out * .7 + np.sin(u[:, 0] / size * np.pi / 2).clip(-.6, .6) * F(.0016)
        return out.astype(F)
    return f


def wool(rgb, size=.0068, dirt=.2, seed=0, bands=None, height=lambda p: p[:, 2]):
    """Knitted wool. bands = [(bottom, colours, rows of a chart as strings)] in metres of height; '.' is the ground, 1.. the colours."""
    def f(q):
        p, u = at(q), q.uv.astype(F)
        h, row, col = stitches(u, size)
        c = np.tile(lin(rgb), (len(p), 1)) * (1 + .16 * fbm(p, .15, 3, .6, seed + 1) + .14 * noise(p, 3.0, seed + 2))[:, None]
        for z0, cols, chart in bands or ():
            z = height(q.P)
            k = np.floor((z - z0) / (size * 1.5)).astype(int)
            i = np.flatnonzero((k >= 0) & (k < len(chart)))
            g = np.array([[(-1 if ch == '.' else int(ch) - 1) for ch in l] for l in chart])[::-1]
            t = g[k[i], np.floor(col[i] / 1.0).astype(int) % g.shape[1]]
            on = t >= 0
            c[i[on]] = np.array([lin(x) for x in cols])[t[on]] * (1 + .14 * noise(p[i[on]], 3.0, seed + 3))[:, None]
        c *= (.45 + .55 * h)[:, None] * (.62 + .38 * sstep(.2, .95, q.cav))[:, None]
        fuzz = sstep(.1, .6, fbm(p, 1.1, 3, .6, seed + 5)) * .10
        c += (c.mean(1, keepdims=True) * 1.4 - c) * fuzz[:, None]
        d = sstep(.0, .6, fbm(p, .08, 4, .6, seed + 7)) * dirt * .4
        c += (lin((70, 58, 44)) - c) * d[:, None]
        return np.clip(c, .003, .85).astype(F), np.full(len(p), .95, F), 0.0
    return f


def cord(scale=.0042, deep=.0007):
    """Corduroy: ridges down the leg."""
    return lambda q: ((np.abs(np.sin(q.uv[:, 0].astype(F) * F(np.pi / scale))) ** .6) * F(deep) + fbm(at(q), .8, 3, .5, 9) * F(.0004)).astype(F)


def paper(q):
    """Used chart paper: cream, foxed, faint ruled contour lines."""
    p = at(q)
    a = fbm(p, .3, 4, .6, 3)
    c = np.tile(lin((222, 208, 176)), (len(p), 1)) * (1 + .10 * a)[:, None]
    g = fbm(np.c_[q.uv * 100, q.uv[:, :1] * 0].astype(F), .22, 3, .5, 8) * 5
    c += (lin((96, 110, 120)) - c) * (.40 * sstep(.10, .03, np.abs(np.mod(g, 1) - .5)))[:, None]
    c += (lin((150, 112, 66)) - c) * (.4 * sstep(.25, .7, a))[:, None]
    return np.clip(c, .01, .9).astype(F), np.full(len(p), .85, F), 0.0


def rubber(rgb, mud=.6):
    def f(q):
        p = at(q)
        a, b = fbm(p, .22, 4, .6, 2), fbm(p, 1.4, 3, .6, 4)
        c = np.tile(lin(rgb), (len(p), 1)) * (1 + .12 * a)[:, None] * (.6 + .4 * sstep(.2, .95, q.cav))[:, None]
        d = np.clip(sstep(20, 2, p[:, 2] + 8 * a) * mud + sstep(.2, .6, b + .4 * a) * .15, 0, .85)
        c += (lin((104, 88, 66)) - c) * d[:, None]
        return np.clip(c, .003, .8).astype(F), np.clip(.30 + .10 * b + .5 * d, .15, .95).astype(F), 0.0
    return f
