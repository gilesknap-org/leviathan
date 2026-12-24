"""Shared surface looks for the parasite family: chitin, raw flesh, hooks, membranes, amber."""
import numpy as np
from sdf import F, V, noise, fbm, ridged, worley, sstep, mix, par

MATS = ['chitin', 'flesh', 'bone', 'membrane', 'amber', 'gum']


def col(*rgb):
    """sRGB 0..255 to linear."""
    c = np.array(rgb, F) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4).astype(F)


def spokes(st):
    """Cords along a membrane part, one on each quarter of its width."""
    a = np.abs((st[:, 1] * 4 + 0.5) % 1 - 0.5) / 4
    return sstep(0.022, 0.004, a) * (st[:, 1] > 0)


def parasite_height(scale=1.0, wet=1.0):
    """Fine relief in metres per material."""
    s = 1 / scale

    def h(P, M, st):
        out = np.zeros(len(P), F)
        ch, fl, bo, me, am, gu = (M[:, i] for i in range(6))
        m = ch > 0.02
        if m.any():
            Q = P[m]
            f1, f2, _ = worley(Q, 55 * s, 3)
            pores = sstep(0.28, 0.05, f1) * -0.0009
            lump = fbm(Q, 26 * s, 3, 0.55, 5) * 0.0032
            scratch = ridged(Q * V(1, 0.35, 1), 60 * s, 2, 0.5, 9) ** 3 * 0.0011
            crack = sstep(0.09, 0.0, f2 - f1) * -0.0004
            out[m] += ch[m] * (pores + lump - scratch + crack) * scale
        m = fl > 0.02
        if m.any():
            Q = P[m]
            w = fbm(Q, 9 * s, 2, 0.5, 21)
            # fibres: noise squeezed along a warped direction
            fib = ridged(Q * V(1.0, 0.22, 0.5) + w[:, None] * 0.03, 95 * s, 2, 0.5, 11)
            vein = ridged(Q + w[:, None] * 0.05, 13 * s, 2, 0.5, 31)
            out[m] += fl[m] * (fib * 0.0022 + sstep(0.80, 0.97, vein) * 0.0045
                               + fbm(Q, 34 * s, 3, 0.5, 13) * 0.0032) * scale
        m = bo > 0.02
        if m.any():
            Q = P[m]
            out[m] += bo[m] * (ridged(Q, 70 * s, 2, 0.5, 41) ** 2 * -0.0011 + fbm(Q, 30 * s, 2, 0.5, 43) * 0.0010) * scale
        m = me > 0.02
        if m.any():
            Q = P[m]
            v = ridged(Q, 22 * s, 3, 0.6, 51)
            out[m] += me[m] * (sstep(0.7, 0.95, v) * 0.0028 + fbm(Q, 60 * s, 2, 0.5, 53) * 0.0008
                               + spokes(st[m]) * 0.004) * scale
        m = am > 0.02
        if m.any():
            Q = P[m]
            v = sac_veins(Q, s)
            out[m] += am[m] * (v * 0.0030 + fbm(Q, 25 * s, 2, 0.5, 63) * 0.0016) * scale
        m = gu > 0.02
        if m.any():
            out[m] += gu[m] * fbm(P[m], 45 * s, 3, 0.55, 71) * 0.005 * scale
        return out
    return h


def sac_veins(P, s):
    """Continuous branching net over the amber: trunk vessels plus finer ones between them."""
    Q = P + fbm(P, 12 * s, 2, 0.5, 65)[:, None] * 0.05
    a = sstep(0.80, 0.96, ridged(Q, 6.5 * s, 1, 0.5, 61))
    b = sstep(0.78, 0.95, ridged(Q, 17 * s, 1, 0.5, 63))
    return np.maximum(a, 0.55 * b)


def parasite_paint(c, scale=1.0, glow=1.0, gore=None, tint=None):
    """Albedo, roughness, metal and emission for the family."""
    P, m, s = c['P'], c['m'], 1 / scale
    n = len(P)
    n1 = par(lambda p: fbm(p, 5 * s, 4, 0.55, 101), P)
    n2 = par(lambda p: fbm(p, 19 * s, 4, 0.6, 103), P)
    n3 = par(lambda p: fbm(p, 70 * s, 3, 0.6, 107), P)
    f1, f2, cid = par(lambda p: worley(p, 55 * s, 3), P)
    ridge = sstep(12, 60, c['curv'] * scale)
    dent = sstep(-5, -60, c['curv'] * scale)
    ao, cav = c['ao'], c['cav']
    al = np.zeros((n, 3), F)
    ro = np.zeros(n, F)
    me = np.zeros(n, F)
    em = np.zeros((n, 3), F)

    # chitin: blue-black to oxblood, worn paler on the ridges
    a = mix(np.tile(col(19, 18, 25), (n, 1)), col(43, 23, 30), sstep(-0.1, 0.6, n1))
    a = mix(a, col(16, 17, 22), sstep(0.0, 0.5, n2) * 0.7)
    a = mix(a, col(96, 66, 58), sstep(35, 110, c['curv'] * scale) * sstep(-0.35, 0.3, n1) * 0.30)
    a = mix(a, col(70, 18, 24), dent * 0.6)
    a = a * (0.82 + 0.5 * (cid - 0.3) * 0.4)[:, None]
    r = 0.36 + 0.12 * n2 + 0.05 * n3 + 0.10 * ridge
    w = m['chitin']
    al += a * w[:, None]
    ro += r * w

    # raw flesh with fat, bruising and dark blood in the hollows
    fib = par(lambda p: ridged(p * V(1.0, 0.22, 0.5) + fbm(p, 9 * s, 2, 0.5, 21)[:, None] * 0.03, 95 * s, 2, 0.5, 11), P)
    vein = par(lambda p: ridged(p + fbm(p, 9 * s, 2, 0.5, 21)[:, None] * 0.05, 13 * s, 2, 0.5, 31), P)
    a = mix(np.tile(col(84, 20, 28), (n, 1)), col(46, 16, 38), sstep(-0.2, 0.45, n1))
    a = mix(a, col(140, 62, 58), sstep(0.55, 0.95, fib) * 0.35)
    a = mix(a, col(52, 14, 40), sstep(0.8, 0.95, vein) * 0.7)
    a = mix(a, col(30, 6, 12), np.clip(1 - cav * 1.2 + dent * 0.5, 0, 1) * 0.85)
    a = mix(a, col(120, 70, 62), ridge * 0.25)
    if tint is not None:
        a = mix(a, a * V(0.42, 0.40, 0.48), tint(P, n1))
    r = 0.30 + 0.14 * n2 + 0.08 * n3
    w = m['flesh']
    al += a * w[:, None]
    ro += r * w

    # hooks and teeth: st[0] runs root to tip on loose parts
    t = np.where(c['part'], c['st'][:, 0], 0.5)
    crackb = par(lambda p: ridged(p, 60 * s, 2, 0.5, 45), P)
    a = mix(np.tile(col(186, 166, 130), (n, 1)), col(112, 76, 52), sstep(-0.25, 0.4, n2) * 0.8)
    a = mix(a, col(58, 26, 24), sstep(0.80, 0.97, crackb) * 0.75)
    a = mix(a, col(88, 30, 30), sstep(0.05, 0.5, n1) * 0.7 * ~c['part'])
    a = mix(a, col(30, 17, 18), sstep(0.62, 0.12, t) * 0.95 * c['part'])
    a = mix(a, col(222, 210, 180), sstep(0.7, 1.0, t) * c['part'] * 0.6)
    a = mix(a, col(60, 22, 18), np.clip(1 - cav, 0, 1) * 0.8)
    r = 0.36 + 0.14 * n2
    w = m['bone']
    al += a * w[:, None]
    ro += r * w

    # membranes: thin, veined, light bleeding through
    mv = par(lambda p: ridged(p, 22 * s, 3, 0.6, 51), P)
    out = np.where(c['part'], c['st'][:, 0], 0.4)
    cord = spokes(c['st']) * c['part']
    fine = par(lambda p: ridged(p, 48 * s, 3, 0.6, 55), P)
    a = mix(np.tile(col(74, 22, 40), (n, 1)), col(134, 60, 58), sstep(0.35, 1.0, out + 0.25 * n1))
    a = mix(a, col(40, 9, 22), sstep(0.62, 0.92, mv) * 0.85)
    a = mix(a, col(96, 28, 30), sstep(0.7, 0.95, fine) * 0.4)
    a = mix(a, col(26, 14, 19), np.maximum(cord, sstep(0.93, 1.0, out) * c['part']) * 0.85)
    w = m['membrane']
    al += a * w[:, None]
    ro += (0.34 + 0.12 * n2) * w
    lit = sstep(0.75, 0.05, out) * (0.5 + 0.9 * n2) + 0.5 * sstep(0.80, 0.97, fine)
    em += (V(1.0, 0.26, 0.05) * 0.075 * glow)[None] * (w * np.clip(lit, 0, 1.4) * (1 - sstep(0.6, 0.9, mv)) * (1 - cord))[:, None]

    # amber sacs: bright deep inside, dark net on top
    av = par(lambda p: sac_veins(p, s), P)
    # something curled up inside, blocking the light
    young = sstep(0.02, 0.24, par(lambda p: fbm(p, 9 * s, 2, 0.45, 67), P))
    core = np.clip(0.55 + 0.9 * n1 + 0.4 * n2, 0.08, 1.2) * (0.35 + 0.65 * cav)
    a = mix(np.tile(col(176, 88, 24), (n, 1)), col(74, 20, 14), np.maximum(av * .9, young * .75))
    w = m['amber']
    al += a * w[:, None]
    ro += (0.16 + 0.08 * n2) * w
    e = mix(np.tile(V(1.0, 0.24, 0.015), (n, 1)), V(1.0, 0.55, 0.12), sstep(0.5, 1.1, core))
    em += e * (glow * core * w * (1 - 0.94 * av) * (1 - 0.82 * young))[:, None]

    # wet dark lining
    a = mix(np.tile(col(58, 12, 24), (n, 1)), col(24, 6, 14), sstep(-0.2, 0.5, n2))
    w = m['gum']
    al += a * w[:, None]
    ro += (0.2 + 0.1 * n3) * w

    if gore is not None:
        g = np.clip(gore(P, n1, n2, n3), 0, 1)
        al = mix(al, col(66, 5, 7), g * 0.9)
        ro = ro * (1 - g) + 0.16 * g
        em = em * (1 - g)[:, None]
    # Light trapped by dirt and depth
    al = al * (0.45 + 0.55 * np.clip(ao * 1.3, 0, 1))[:, None]
    return dict(albedo=np.clip(al, 0, 1), rough=np.clip(ro, 0.08, 0.95), metal=me, emit=np.clip(em, 0, 1),
                height=parasite_height(scale))
