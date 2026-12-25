"""Skin: colour, relief and gloss as functions of the place on the mean face (millimetres), so everybody's lips, brows
and blushes are painted once. A person is a dict of differences from LOOK."""
import os
import sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'creatures_b'))
from sdf import F, noise, fbm, ridged, worley, sstep  # noqa: E402

LOOK = dict(tone=(206, 160, 134), blood=(196, 92, 74), lip=(178, 96, 86), brow=(74, 52, 38), hair=(74, 52, 38), browfull=.85, browwide=1.0, flush=.5, nose=.5, shade=.35, freckles=0.0, spots=0.0, veins=0.0,
            stubble=0.0, moustache=0.0, age=.5, pores=1.0, gloss=0.0, pale=0.0, liner=.55, grime=0.0, scalp=0.0, asleep=0.0)

# hairline on the mean face: forward to back, then how high it runs
LINE = np.array([(-150, -80), (-118, -62), (-106, -40), (-98, -2), (-76, 12), (-60, -4), (-52, 0), (-26, 24), (0, 45), (18, 56), (24, 59), (40, 62)])


def lin(c):
    c = np.asarray(c, F) / 255
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4).astype(F)


def blob(C, c, r):
    """Soft spot on both sides: 1 in the middle, 0 at the edge."""
    d = (np.abs(C[:, 0]) - c[0]) / r[0], (C[:, 1] - c[1]) / r[1], (C[:, 2] - c[2]) / r[2]
    return np.clip(1 - (d[0] ** 2 + d[1] ** 2 + d[2] ** 2), 0, 1) ** 1.5


UPPER = np.array([(0, -62), (3, -61), (6, -60.2), (12, -62), (20, -65.4), (26, -68.6), (28, -69.2)])
LOWER = np.array([(0, -80.6), (8, -80), (16, -77), (23, -72.8), (28, -69.4)])


def lips(C, soft=.8):
    x, y, z = np.abs(C[:, 0]), C[:, 1], C[:, 2]
    a, b = np.interp(x, *UPPER.T), np.interp(x, *LOWER.T)
    front = sstep(-6, 4, y)
    return sstep(-soft, soft, a - z) * sstep(-soft, soft, z - b) * front * sstep(28.5, 26.5, x)


def brows(C, wide=1.0):
    """Where the brows grow: cover 0-1, place along, place across (-1 to 1)."""
    x, z = np.abs(C[:, 0]), C[:, 2]
    t = (x - 9.5) / 42
    mid = np.interp(x, [6, 10, 20, 30, 38, 46, 54], [17.0, 18.2, 21.4, 23.6, 24.0, 21.6, 17.0])
    w = np.interp(t, [-.05, .05, .35, .7, 1.02], [2.2, 4.1, 3.9, 2.8, .7]) * wide
    s = (z - mid) / w
    return sstep(1.05, .55, np.abs(s)) * sstep(-.06, .06, t) * sstep(1.04, .86, t) * (C[:, 1] > -30), t, s


def strands(a, b, slant, seed, fine=2.0):
    """Hair-like streaks: a runs along the growth, b across, mm."""
    q = np.stack([a * .10, (b + a * slant) * fine, np.zeros_like(a)], 1).astype(F)
    w = noise(np.stack([a * .16, b * .22, a * 0], 1).astype(F), 1, seed + 3) * .9
    q[:, 1] += w * fine
    return np.clip(.5 + .9 * noise(q, 1.0, seed) + .5 * noise(q * F(2.1), 1.0, seed + 1), 0, 1)


def brow_hairs(t, s, seed=13):
    """Streaks across the brow: upright by the nose, lying down toward the temple. t along, s across."""
    a, b = t * 42, s * 3.6
    lean = np.interp(t, [0, .12, .4, .75, 1], [.15, .5, 1.5, 2.6, 3.0])
    a0 = a - b * lean
    q = np.stack([a0 * 1.5, b * .22, np.zeros_like(a)], 1).astype(F)
    return np.clip(.5 + .8 * noise(q, 1, seed) + .55 * noise(q * F([2.2, 1.3, 1]), 1, seed + 1), 0, 1)


def rim(C, ball=32.9, R=12.0):
    """Edge of the lids: 1 on the wet edge, and the ring just outside it where the lashes root."""
    p = np.stack([np.abs(C[:, 0]) - ball, C[:, 1], C[:, 2]], 1)
    d = np.linalg.norm(p, axis=1)
    m = (C[:, 1] > 0) & (d < R * 1.6)
    return sstep(R + 1.7, R + .7, d) * m, sstep(R + 3.2, R + 1.6, d) * m, p


_hole = []


def gullet(C, step=2.0):
    """1 on the lining of the mouth, 0 on the skin outside: which of the two lies nearer on the mean face."""
    lo, hi = np.array([-46, -72, -104.]), np.array([46, 22, -24.])
    n = ((hi - lo) / step).astype(int) + 1
    if not _hole:
        import face
        import lowpoly
        z = face.base()
        k = len(z['vf'])
        v = (z['vf'] + z['vm']) * 500.0
        e = lowpoly.edges(z['f'])[0]
        ok = v[:, 1] < 15.5 - .010 * v[:, 0] ** 2
        s = np.zeros(k, bool)
        s[np.argmin(np.linalg.norm(v - [0, -62, -77], axis=1))] = True
        while True:                                                # grows from the throat as far as the lips
            m = s.copy()
            m[e[s[e].any(1) & ok[e].all(1)]] = True
            if (m == s).all():
                break
            s = m
        near = ((v > lo - 12) & (v < hi + 12)).all(1)
        a, b = v[s], v[near & ~s]
        G = np.stack(np.meshgrid(*[lo[i] + step * np.arange(n[i]) for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
        gap = lambda g, p: np.sqrt(((g[:, None] - p[None]) ** 2).sum(-1).min(1))
        _hole.append(np.concatenate([gap(g, b) - gap(g, a) for g in np.array_split(G, 200)]).reshape(n).astype(F))
    out = np.zeros(len(C), F)
    k = np.flatnonzero(((C > lo) & (C < hi - step)).all(1))
    q = (C[k] - lo) / step
    i = q.astype(int)
    w = q - i
    d = 0
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1])
        d = d + _hole[0][tuple((i + o).T)] * np.prod(np.where(o, w, 1 - w), 1)
    out[k] = sstep(-1.0, 1.5, d)
    return out


def color(C, L=None, N=None):
    """Linear albedo and roughness."""
    L = {**LOOK, **(L or {})}
    C = C.astype(F)
    x, y, z = C.T
    ax = np.abs(x)
    tone, blood = lin(L['tone']), lin(L['blood'])
    big = fbm(C, .022, 3, .55, 3)
    mid = fbm(C, .11, 3, .55, 5)
    small = fbm(C, .55, 2, .6, 9)
    c = np.tile(tone, (len(C), 1))
    c *= (1 + .09 * big + .06 * mid + .025 * small)[:, None]
    # the three zones: golden brow, ruddy middle, cool jaw
    c *= 1 + sstep(22, 60, z)[:, None] * np.array([.02, .03, -.10], F)
    c *= 1 - (sstep(-52, -84, z) * sstep(-40, 10, y))[:, None] * np.array([.09, .045, .01], F)
    red = L['flush'] * (.95 * blob(C, (40, 12, -33), (27, 40, 22)) + .30 * blob(C, (0, 25, -100), (18, 26, 14)) + .5 * blob(C, (80, -80, -26), (28, 40, 42)))
    red += L['nose'] * (.75 * blob(C, (0, 40, -32), (17, 26, 13)) + .45 * blob(C, (14, 24, -36), (8, 14, 9)))
    red += .22 * blob(C, (33, 10, -9), (22, 22, 9)) + .16 * blob(C, (33, 14, 10), (22, 22, 8))
    red *= 1 + .8 * mid + .5 * small
    c += (blood - c) * np.clip(red, 0, .75)[:, None] * .62
    # thin skin: bluish under the eyes and at the temples
    sh = L['shade'] * (.9 * blob(C, (25, 14, -12), (17, 20, 9)) + .5 * blob(C, (18, 10, 4), (9, 20, 12)) + .35 * blob(C, (60, -20, 12), (18, 24, 20)))
    c *= 1 - np.clip(sh, 0, 1)[:, None] * np.array([.42, .46, .30], F)
    if L['veins']:
        v = ridged(C * F([1, 1, .7]) + small[:, None] * 1.2, .20, 2, .5, 31)
        w = sstep(.80, .97, v) * (blob(C, (38, 14, -32), (24, 40, 18)) + blob(C, (10, 34, -34), (12, 26, 10))) * L['veins']
        c += (lin((168, 52, 48)) - c) * np.clip(w, 0, .6)[:, None]
    if L['freckles'] or L['spots']:
        f1, _, cid = worley(C, .42, 71)
        f = sstep(.34, .18, f1) * (cid > .62) * L['freckles'] * (blob(C, (24, 28, -18), (44, 60, 34)) * .9 + .1)
        g1, _, gid = worley(C + mid[:, None] * 3, .085, 77)
        g = sstep(.32, .16, g1 + small * .06) * (gid > .62) * L['spots'] * (sstep(-20, 30, z) * .8 + .2 + .6 * blob(C, (56, -10, -10), (26, 40, 40)))
        c *= 1 - np.clip(f * .30 + g * .34, 0, .6)[:, None] * np.array([.75, 1, 1.2], F)
    pore = worley(C, 1.05, 81)[0]
    zone = .35 + .65 * np.clip(blob(C, (12, 38, -28), (22, 30, 26)) + blob(C, (32, 18, -28), (22, 26, 20)) + .5 * blob(C, (0, 26, 40), (50, 40, 34)), 0, 1)
    c *= 1 - (sstep(.30, .08, pore) * zone * .13 * L['pores'])[:, None]
    # lips: darker toward the seam, lit fullness, vertical folds
    m = lips(C)
    lipc = lin(L['lip']) * (1 + .16 * mid + .12 * noise(C * F([1.5, .1, .16]), 1, 91))[:, None]
    seam = sstep(4.5, 0, np.abs(z + 69 - .010 * (ax - 0) * 0))
    lipc = lipc * (1 - .42 * seam)[:, None]
    c += (lipc - c) * (m * .86)[:, None]
    c *= 1 - (sstep(3.4, 0, np.hypot(ax - 27.5, z + 69.5)) * .30 * (y > -10))[:, None]
    hole = gullet(C)[:, None]
    deep = sstep(12, -30, y)[:, None]
    c += (lin((74, 24, 22)) * (1 - deep) + lin((24, 9, 9)) * deep - c) * hole
    # lids
    wet, root, p = rim(C)
    c += (lin((190, 118, 104)) - c) * (wet * .42 * (1 - .8 * L['asleep']))[:, None]
    up = sstep(-1, 2.5, p[:, 2])
    c *= 1 - (np.clip(root - wet, 0, 1) * (L['liner'] * (.35 + .65 * up)))[:, None] * np.array([.62, .72, .74], F)
    c = np.where(((p * p).sum(1) < 11.6 ** 2)[:, None] & (y > -14)[:, None], lin((150, 70, 62)), c)
    # hairs drawn in the skin
    bw, t, s = brows(C, L['browwide'])
    st = brow_hairs(t, s)
    hair = lin(L['brow'])
    c += (hair - c) * np.clip(bw * (.34 + .62 * sstep(.30, .75, st)) * L['browfull'], 0, .92)[:, None]
    if L['scalp']:
        h = z - np.interp(y, *LINE.T)
        s_ = strands(z * .8 + y * .6, x + .2 * z, .0, 17, 2.6)
        m2 = sstep(-5, 15, h + 13 * (s_ - .55) + 2.5 * noise(C, .12, 19)) * L['scalp']            # thins out toward the brow
        c += (lin(L['hair']) * (.6 + .5 * s_)[:, None] - c) * m2[:, None]
    beard = L['stubble'] * beard_zone(C)
    if L['stubble']:
        g = worley(C, 1.5, 95)[0]
        c += (lin((74, 78, 84)) * .8 - c) * (beard * .30)[:, None]
        c *= 1 - (sstep(.30, .12, g) * beard * .55)[:, None]
    if L['grime']:
        g = sstep(.05, .45, fbm(C, .045, 4, .6, 101) + .22 * sstep(-90, -140, z) + .25 * blob(C, (30, 22, 40), (30, 40, 20)) * (x > 0)) * L['grime']
        c *= 1 - np.clip(g, 0, .8)[:, None] * np.array([.50, .54, .58], F)
    if L['pale']:
        g = c.mean(1, keepdims=True)
        c += (g * np.array([1.04, .985, .97], F) * 1.02 - c) * L['pale']
    rough = .50 - .10 * blob(C, (0, 36, -10), (26, 40, 60)) + .04 * mid + .04 * sstep(.3, .1, pore) - .10 * L['gloss']
    rough = rough * (1 - m) + (.36 + .08 * seam) * m
    rough += (.42 - rough) * hole[:, 0]
    rough = rough * (1 - wet * (1 - L['asleep'])) + .13 * wet * (1 - L['asleep'])
    rough = rough + bw * .15 * (1 - m)
    return np.clip(c, .003, .9).astype(F), np.clip(rough, .08, .9).astype(F)


def beard_zone(C):
    x, y, z = C.T
    ax = np.abs(x)
    line = np.interp(y, [-70, -40, -10, 15, 35], [-20, -34, -46, -52, -48])        # upper edge from ear to lip
    m = sstep(3, -5, z - line) * sstep(-150, -122, z) * sstep(-86, -70, y)
    return m * (1 - lips(C, 1.5)) * (1 - .7 * blob(C, (0, 30, -86), (9, 20, 6)))


def height(C, L=None):
    """Fine relief in millimetres: pores, crosshatch, lip folds, brow hairs."""
    L = {**LOOK, **(L or {})}
    C = C.astype(F)
    x, y, z = C.T
    zone = .30 + .70 * np.clip(blob(C, (12, 38, -28), (22, 30, 26)) + blob(C, (32, 18, -28), (22, 26, 20)) + .6 * blob(C, (0, 26, 40), (50, 40, 34)), 0, 1)
    f1, f2, _ = worley(C, 1.05, 81)
    h = -sstep(.34, .05, f1) * .055 * zone * L['pores']
    g1, g2, _ = worley(C * F([1, 1, 1.5]), .62, 83)
    h -= sstep(.13, .0, g2 - g1) * .016 * zone * L['pores']
    h += fbm(C, .45, 1, .5, 85) * .030 + fbm(C, .16, 2, .5, 87) * .13 * L['age']
    fine = ridged(C * F([.35, .35, 1.0]) + noise(C, .1, 89)[:, None] * 1.5, .55, 2, .5, 90)
    h -= sstep(.62, .95, fine) * .075 * L['age'] * (blob(C, (46, 6, 0), (26, 30, 30)) + .5 * blob(C, (30, 14, -14), (24, 24, 10)) + .35 * sstep(-110, -130, z))
    m = lips(C)
    h -= m * sstep(.45, .92, ridged(C * F([1, .1, .13]), .42, 2, .5, 91)) * .16
    bw, t, s = brows(C, L['browwide'])
    h += bw * brow_hairs(t, s) * .26 * L['browfull']
    if L['stubble']:
        h += beard_zone(C) * sstep(.30, .12, worley(C, 1.5, 95)[0]) * .10 * L['stubble']
    return h


class Hands:
    """Forearms and hands on the neutral base (metres): where knuckles, nails and veins are."""

    def __init__(self, canon, joints):
        J = lambda n, e='head': np.asarray(joints[f'{n}____{e}'], float)
        self.fingers = []
        self.sides = {}
        for s, S in (('r', 'R'), ('l', 'L')):
            wrist, elbow = J(f'wrist.{S}'), J(f'lowerarm01.{S}')
            mid = J(f'finger3-1.{S}')
            a = (mid - wrist) / np.linalg.norm(mid - wrist)
            across = J(f'finger2-1.{S}') - J(f'finger5-1.{S}')
            back = np.cross(a, across)
            back /= np.linalg.norm(back)
            thumb = J(f'finger1-3.{S}') - wrist
            if back @ thumb > 0:                                    # the thumb lies on the palm's side
                back = -back
            across = np.cross(back, a)
            self.sides[s] = (wrist, elbow, a, back, across)
            for k in range(1, 6):
                P = [J(f'finger{k}-{i}.{S}') for i in (1, 2, 3)] + [J(f'finger{k}-3.{S}', 'tail')]
                d = P[3] - P[2]
                d /= np.linalg.norm(d)
                b = back - d * (back @ d)
                if k == 1:                                          # a thumb's nail looks to the side
                    side = across * np.sign((P[2] - wrist) @ across)
                    b = .75 * side + .55 * back
                    b = b - d * (b @ d)
                b /= np.linalg.norm(b)
                self.fingers.append((s, k, P, d, b))

    def color(self, C, L, dirt=0.0, ink=0.0):
        """Linear albedo and roughness; C on the neutral base in metres."""
        L = {**LOOK, **L}
        q = C.astype(F) * F(1000)
        tone, blood = lin(L['tone']), lin(L['blood'])
        big, mid, small = fbm(q, .016, 3, .55, 3), fbm(q, .07, 3, .55, 5), fbm(q, .4, 2, .6, 9)
        c = np.tile(tone * F(.97), (len(C), 1)) * (1 + .08 * big + .07 * mid + .03 * small)[:, None]
        red, nail, rim_, crease = np.zeros(len(C), F), np.zeros(len(C), F), np.zeros(len(C), F), np.zeros(len(C), F)
        for s, k, P, d, b in self.fingers:
            near = np.linalg.norm(C - P[2], axis=1) < .16
            m = np.flatnonzero(near)
            X = C[m]
            for i in (0, 1, 2):
                r = np.linalg.norm(X - P[i] - b * .006, axis=1)
                red[m] = np.maximum(red[m], (.75, .55, .40)[i] * sstep(.017, .004, r))
                if i:
                    t = (X - P[i]) @ (P[i + 1] - P[i]) / np.linalg.norm(P[i + 1] - P[i])
                    on = np.linalg.norm(X - P[i], axis=1) < .013
                    crease[m] = np.maximum(crease[m], on * np.exp(-(np.abs(np.abs(t) - .0011) / .0005) ** 2) * .4)
            r = np.linalg.norm(X - P[3], axis=1)
            red[m] = np.maximum(red[m], .55 * sstep(.018, .004, r))
            w = X - P[3]
            al, up = w @ d, w @ b
            la = np.linalg.norm(w - al[:, None] * d - up[:, None] * b, axis=1)
            big_ = 1.25 if k == 1 else (.8 if k == 5 else 1.0)
            e = np.hypot(np.maximum(np.abs(al + .0045 * big_) - .0028 * big_, 0) / 1.0, np.maximum(la - .0032 * big_, 0))
            on = (up > .0008)
            nail[m] = np.maximum(nail[m], on * sstep(.0022, .0014, e))
            rim_[m] = np.maximum(rim_[m], on * np.exp(-((e - .0024) / .0006) ** 2))
        for s, (wr, el, a, b, ac) in self.sides.items():
            m = np.flatnonzero((C[:, 0] * wr[0]) > 0)
            X = C[m] - wr
            t, y, u = X @ a, X @ ac, X @ b
            palm = sstep(.004, -.010, u) * sstep(-.01, .02, t)
            red[m] = np.maximum(red[m], palm * .42 * (1 + .6 * mid[m]))
            c[m] *= 1 + palm[:, None] * np.array([.10, .06, .02], F)
            dorsal = sstep(-.002, .010, u)
            sun = dorsal * sstep(.10, -.03, t)
            c[m] *= 1 - sun[:, None] * np.array([.06, .11, .15], F)
            v = ridged(np.stack([y * 26 + .3 * mid[m], t * 7, u * 0], 1).astype(F), 1.0, 2, .5, 31 + (s == 'l'))
            c[m] *= 1 - (sstep(.60, .98, v) * dorsal * .05 * (.4 + L['veins'] + .5 * L['age']))[:, None] * np.array([1.2, .7, .5], F)
        c += (blood - c) * (np.clip(red * (1 + .5 * small), 0, .8) * .55)[:, None]
        if L['spots'] or L['freckles']:
            f1, _, cid = worley(q, .22, 71)
            c *= 1 - (sstep(.34, .18, f1) * (cid > .84) * (.24 * L['spots'] + .12 * L['freckles']))[:, None] * np.array([.7, 1, 1.2], F)
        c *= 1 - (crease * .30)[:, None]
        nc = lin((214, 164, 148)) * (1 + .08 * small)[:, None]
        c += (nc - c) * (nail * .8)[:, None]
        c *= 1 - (rim_ * (.28 + .5 * dirt))[:, None]
        if dirt:
            g = sstep(.1, .6, fbm(q, .05, 4, .6, 111)) * dirt
            c *= 1 - (g * .45)[:, None]
        if ink:
            for s, k, P, d, b in self.fingers:
                if s == 'r' and k in (1, 2, 3):
                    r = np.linalg.norm(C - P[2] * .35 - P[3] * .65, axis=1)
                    g = sstep(.013, .004, r + .004 * small) * sstep(-.1, .35, fbm(q, .16, 3, .6, 120 + k)) * ink
                    c += (lin((34, 40, 74)) - c) * (g * .8)[:, None]
        rough = .54 + .05 * mid - .05 * red - .20 * nail
        return np.clip(c, .003, .9).astype(F), np.clip(rough, .2, .9).astype(F)

    def height(self, C, L):
        """Skin crosshatch, creases and nails, in metres."""
        L = {**LOOK, **L}
        q = C.astype(F) * F(1000)
        g1, g2, _ = worley(q * F([1, 1, 1.4]), .75, 83)
        h = -sstep(.14, 0, g2 - g1) * .030 + fbm(q, .3, 2, .5, 87) * .05 * L['age']
        nail, rim_, cr = [np.zeros(len(C), F) for _ in range(3)]
        for s, k, P, d, b in self.fingers:
            m = np.flatnonzero(np.linalg.norm(C - P[2], axis=1) < .05)
            if not len(m):
                continue
            X = C[m]
            for i in (1, 2):
                t = (X - P[i]) @ (P[i + 1] - P[i]) / np.linalg.norm(P[i + 1] - P[i])
                w = X - P[i]
                on = (np.linalg.norm(w, axis=1) < .012) * sstep(-.001, .003, w @ b)
                cr[m] = np.maximum(cr[m], on * (.5 + .5 * np.cos(t * 4200)) * sstep(.0045, .001, np.abs(t)))
            w = X - P[3]
            al, up = w @ d, w @ b
            la = np.linalg.norm(w - al[:, None] * d - up[:, None] * b, axis=1)
            big_ = 1.25 if k == 1 else (.8 if k == 5 else 1.0)
            e = np.hypot(np.maximum(np.abs(al + .0045 * big_) - .0028 * big_, 0), np.maximum(la - .0032 * big_, 0))
            on = up > .0008
            nail[m] = np.maximum(nail[m], on * sstep(.0024, .0012, e))
            rim_[m] = np.maximum(rim_[m], on * np.exp(-((e - .0024) / .0005) ** 2))
        h = h * (1 - nail) + nail * .10 - rim_ * .16 - cr * .22
        return (h * F(.001)).astype(F)
