"""The Eye. Origin at the centre of the eyeball, looking along +Y (Godot -Z).

The wall is one grid of rings round the opening: u runs round (0 outer corner, a
quarter top, a half inner corner), s runs outwards (-1..0 lining behind the lid,
0..1 rounded lid edge, 1..2 lid, 2..3 brow, cheek and wall). base(u, s, state) gives
any lid pose exactly, so shape keys, bake mesh and game mesh all come from it."""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import G, TAU, fbm, gauss, mix, norm, ridged, smax, smooth, worley

R = 12.0            # eyeball
RI = 6.6            # iris at the limbus
BULGE = .55         # cornea above the ball
quick = "quick" in lib.args()

# lid states: up, lo opening 0..1; line shifts the closed seam; sad, squeeze 0..1
CLOSED = dict(up=0, lo=0, line=0, sad=0, sq=0)
TIGHT = dict(up=0, lo=0, line=.5, sad=0, sq=1)
HALF = dict(up=.46, lo=.34, line=0, sad=0, sq=0)
OPEN = dict(up=1, lo=1, line=0, sad=0, sq=0)
BLINK = dict(up=0, lo=0, line=1.5, sad=0, sq=.55)
SAD = dict(up=.80, lo=.80, line=0, sad=1, sq=0)


def margin(u, up, lo, line, sad, **_):
    """Lid edge in the (x, z) plane. +x is the outer corner."""
    x = 10.7 * np.cos(u)
    a = np.abs(np.cos(u))
    f = np.clip(1 - a ** 2.15, 0, 1) ** .82
    top = np.sin(u) >= 0
    cant = -.085 * x - .010 * x * np.abs(x)                  # outer corner hangs
    seam = cant - (2.3 - line) * f
    # apex of the upper lid sits towards the nose, the outer half is hooded
    skew = 1.02 - .36 * smooth(-5, 9, x) - sad * (.34 * smooth(-7, 9, x) - .10)
    zu = cant + 6.15 * f * skew
    zl = cant - 5.0 * f * (1 + .10 * smooth(-4, 8, x)) + sad * .9 * f
    return x, np.where(top, seam + (zu - seam) * up, seam + (zl - seam) * lo)


def rim(u):
    return 13.9 * np.cos(u), np.where(np.sin(u) >= 0, 11.2, 9.6) * np.sin(u) - .9 * np.cos(u)


def border(u):
    c, s = np.cos(u), np.sin(u)
    k = (np.abs(c) ** 5 + np.abs(s) ** 5) ** (-1 / 5)
    return 34 * c * k, 26 * s * k


def wall(x, z, sad=0, sq=0, **_):
    """Depth of brow, bag, cheek and rock face without the ball."""
    r = np.hypot(x / 34, z / 26)
    y = 5.2 - 8.5 * smooth(.45, 1.05, r)
    p = np.stack([x, z, 0 * x], -1)
    y = y + 2.2 * fbm(p * .055, 3, seed=71)
    inner = smooth(4, -12, x)
    zb = 13.0 - .026 * (x + 3) ** 2 + sad * 2.4 * inner - sad * .9 * smooth(0, 14, x) - sq * 1.6
    zb = zb + 1.0 * fbm(p * [.12, 0, 0], 2, seed=72)
    w = np.where(z > zb, 5.6, 3.3)
    y = y + (8.2 + 1.2 * sad * inner + .8 * sq) * np.exp(-((z - zb) / w) ** 2) * smooth(24, 9, np.abs(x + 1))
    # second, softer ridge above and a furrow between
    y = y + 2.6 * np.exp(-((z - zb - 7.5) / 2.4) ** 2) * smooth(26, 8, np.abs(x + 4))
    # bag under the eye, then the cheek fold
    zg = -10.6 + .022 * x ** 2 - .10 * x + sad * .7
    y = y + (4.6 + 1.0 * sad) * np.exp(-((z - zg) / 1.7) ** 2) * smooth(17, 6, np.abs(x - 1))
    zc = -16.2 + .016 * x ** 2 - .16 * x + sad * .5
    y = y + 2.0 * np.exp(-((z - zg + 2.9 - .01 * x ** 2) / .95) ** 2) * smooth(14, 4, np.abs(x - 1))
    y = y + 3.8 * np.exp(-((z - zc) / 2.1) ** 2) * smooth(24, 8, np.abs(x))
    # nose side buttress, tear furrow
    y = y + 3.4 * np.exp(-((x + 18.5) / 4.2) ** 2 - ((z + 1) / 9) ** 2)
    y = y - 1.7 * np.exp(-((x + 12.2 + .30 * (z + 9)) / 1.3) ** 2) * smooth(-2, -6, z) * smooth(-25, -14, z)
    return y


def base(u, s, st):
    mx, mz = margin(u, **st)
    ox, oz = rim(u)
    bx, bz = border(u)
    L = np.hypot(ox - mx, oz - mz) + 1e-6
    nx, nz = (ox - mx) / L, (oz - mz) / L
    m0x, m0z = margin(u, **CLOSED)
    comp = np.clip(1 - L / np.hypot(ox - m0x, oz - m0z), 0, 1)
    top = smooth(-.12, .12, np.sin(u))
    A, e, c, d = np.clip(-s, 0, 1), np.clip(s, 0, 1), np.clip(s - 1, 0, 1), np.clip(s - 2, 0, 1)
    off = A * 2.6 + .60 * (1 - np.cos(e * TAU / 4))
    c1 = c ** 1.12
    qx = mix(mx + nx * off, ox, c1)
    qz = mix(mz + nz * off, oz, c1)
    d1 = d ** 1.25
    qx, qz = mix(qx, bx, d1), mix(qz, bz, d1)
    rr = np.hypot(qx, qz)
    lift = (BULGE + .22) * smooth(RI + 2.6, 2.0, rr)
    rad = R + .16 + lift + 1.05 * np.sin(e * TAU / 4) + .55 * np.sin(np.pi * c) * (s > 1)
    sph = np.sqrt(np.maximum(rad ** 2 - rr ** 2, .0)) - 3 * np.clip(rr - rad + .4, 0, 9)
    w = wall(qx, qz, **st)
    y = mix(sph, smax(sph, w, 1.6), smooth(.30, .95, c))
    # skin gathers as the lid withdraws
    n = 3.4
    ph = n * c + .35 * np.sin(u * 3 + 1) + .25 * np.sin(u * 7)
    g = np.abs(np.cos(np.pi * ph)) ** .62
    env = np.sin(np.pi * np.clip(c, 0, 1)) ** .6
    y = y + env * comp * (g - .35) * mix(1.2, 1.9, top)
    # the heavy hood over the open eye
    hood = np.exp(-((c - .62) / .20) ** 2) * comp * top * (2.5 + 1.5 * smooth(-4, 9, qx))
    y = y + hood
    qz = qz - hood * .62
    y = y + env * st["sq"] * .55 * (np.abs(np.cos(np.pi * (4 * c + .3 * np.sin(u * 5)))) ** .6 - .4)
    return np.stack([qx, y, qz], -1)


def grid_normals(P):
    du = np.roll(P, -1, 0) - np.roll(P, 1, 0)
    dv = np.gradient(P, axis=1)
    return norm(np.cross(dv, du))


# ---------------------------------------------------------------- surface detail
def fields(P0, u, s):
    """Masks and heights, anchored to the half-open pose so detail sticks to the skin."""
    p = P0.reshape(-1, 3).astype(np.float32)
    s, u = s.ravel(), u.ravel()
    ox, oz = rim(u)
    ell = np.hypot(p[:, 0] - ox, p[:, 2] - oz) * (s > 2) + np.clip(s - 1, 0, 1) * 6 - 6
    lid = smooth(1.15, 1.6, s) * smooth(2.25, 1.9, s)
    edge = smooth(1.03, .55, s)
    rimless = smooth(1.45, .9, s)
    n1 = fbm(p * .11, 4, seed=81)
    x, z = p[:, 0], p[:, 2]
    brow = np.exp(-((z - 14.5 + .026 * (x + 3) ** 2) / 4.8) ** 2) * smooth(26, 12, np.abs(x))
    stone = smooth(.30, .62, brow * .85 + n1 * 1.1 + .22 * smooth(13, 30, np.hypot(x, z * 1.2)) + .12 * smooth(8, 16, x) + lid * (.34 + .8 * n1)) * (1 - rimless)
    warp = 1.5 * fbm(p * .16, 3, seed=82) + .35 * fbm(p * .7, 2, seed=83)
    lam = 2.3
    wr = np.abs(np.sin(np.pi * (ell / lam + warp))) ** .55
    f1, f2, cid = worley(p * [.30, .22, .30] + .25 * warp[:, None], seed=84)
    plate = smooth(.0, .16, f2 - f1)
    macro = (wr - .7) * .62 * (1 - rimless) * (1 - .55 * stone) * smooth(1.6, 2.1, s)
    macro += stone * (.30 + .70 * cid) * plate * (1 - .45 * lid) + .55 * fbm(p * .3, 3, seed=85) * (1 - rimless)
    # a row of worn scutes behind each lid edge
    arc = x * 1.02 + .16 * np.sin(x * 1.7) + np.where(np.sin(u) > 0, 0, .4)
    sc = np.abs(np.sin(np.pi * arc)) ** .5
    sid = np.sin(np.floor(arc) * 12.9898 + 4) * .5 + .5
    macro += .42 * (sc - .3) * (.55 + .6 * sid) * smooth(1.0, 1.05, s) * smooth(1.24, 1.13, s) * smooth(10.6, 9.4, np.abs(x))
    stone = np.maximum(stone, .75 * sc * smooth(1.0, 1.04, s) * smooth(1.26, 1.14, s))
    # deep radial creases at the outer corner and below the inner one
    ang = np.arctan2(z + 1.5, x - 9)
    crow = np.abs(np.sin(ang * 6.5 + 1.2 * fbm(p * .2, 2, seed=86))) ** .4
    m = gauss(x, 16.5, 4.8) * smooth(1.05, .3, np.abs(ang))
    macro += (crow - .8) * 1.15 * m
    return dict(s=s, p=p, macro=macro, stone=stone, wr=wr, plate=plate, edge=edge, lid=lid, warp=warp, ell=ell, n1=n1)


def micro(F):
    p, stone, edge, lid = F["p"], F["stone"], F["edge"], F["lid"]
    skin = (1 - stone) * smooth(1.0, 1.25, F["s"])
    fine = np.abs(np.sin(np.pi * (F["ell"] / .62 + F["warp"] * 2.2 + .5 * fbm(p * 1.1, 3, seed=90)))) ** .6
    a1, a2, _ = worley(p * [1.5, 1.5, 2.3] + .3 * F["warp"][:, None], seed=91)
    crk = smooth(0, .22, a2 - a1)
    b1, b2, bid = worley(p * 1.25 + .2 * fbm(p * 2, 2, seed=95)[:, None], seed=92)
    chips = smooth(0, .12, b2 - b1)
    h = skin * ((fine - .75) * .17 + (crk - .8) * .085) + stone * ((chips - .8) * .16 + .22 * bid + .16 * fbm(p * 2.2, 4, seed=93)
                                                                   + .30 * (ridged(p * .8, 3, seed=94) - .5))
    h += edge * .035 * fbm(p * 2.4, 3, seed=96)
    # barnacles: cones with a mouth, in colonies on the stone
    col = smooth(.02, .25, fbm(p * .24, 3, seed=97) + .35 * stone - .16) * smooth(1.7, 2.1, 2 - lid) * (1 - edge) * (stone * .8 + .2)
    barn = np.zeros(len(p))
    mouth = np.zeros(len(p))
    for f, sd in ((.95, 98), (1.9, 99)):
        c1, _, cid = worley(p * f, seed=sd, jitter=.75)
        r = .30 + .20 * cid
        q = c1 / r
        on = (cid < .30 + .55 * col) * (col > .12)
        cone = np.clip(1 - q, 0, 1) ** .75
        ribs = 1 + .10 * np.sin(np.arctan2(p[:, 2] * f % 1 - .5, p[:, 0] * f % 1 - .5) * 9)
        k = np.where(q < .34, (.66 ** .75) * smooth(.05, .34, q) * .9, cone) * on * ribs
        h += k * .62 / f
        barn = np.maximum(barn, on * smooth(1.0, .85, q))
        mouth = np.maximum(mouth, on * smooth(.33, .22, q))
    return h, dict(barn=barn, mouth=mouth, fine=fine * skin + (1 - skin), crk=crk)


def skin_graph():
    g = G("eye_skin")
    stone, barn, mouth, edge, crease = [g.attr(a) for a in ("stone", "barn", "mouth", "edge", "crease")]
    n0, n1, n2 = g.noise(.13, 5, .6, .5), g.noise(.9, 6, .62), g.noise(6, 5, .65)
    c = g.mix((.030, .037, .042), (.115, .115, .108), (n1 * .8 + n0 * .5 - .15).clamp())
    c = g.mix(c, (.105, .062, .058), n0.step(.48, .72) * .55)              # old bruised violet-brown
    c = g.mix(c, (.16, .165, .15), (n2 * n1).step(.28, .48) * .4)
    st = g.mix((.075, .072, .062), (.25, .235, .195), (n1 * .7 + n2 * .5 - .1).clamp())
    st = g.mix(st, (.20, .115, .035), g.noise(.55, 5, .7).step(.56, .70) * .55)
    st = g.mix(st, (.055, .080, .055), g.noise(.8, 5, .7, v=g.scale(g.pos(), (1, 1.3, .6))).step(.54, .68) * .7)
    c = g.mix(c, st, stone)
    c = g.mix(c, g.mix((.42, .38, .30), (.24, .21, .165), n2), barn * .85)
    c = g.mix(c, (.02, .014, .012), mouth)
    dark = (1 - crease).max((1 - g.ao(2.2, 10)) * 1.05)
    c = g.mix(c, (.010, .008, .009), dark.step(.12, .95) * .88)
    vein = g.voro(.9, "DISTANCE_TO_EDGE", v=g.scale(g.pos(), (1, 1, 1))).step(.05, .0) * n1.step(.35, .6)
    muc = g.mix((.062, .028, .032), (.150, .082, .076), n1)
    muc = g.mix(muc, (.075, .010, .015), vein * .8)
    c = g.mix(c, muc, edge * .92)
    g.color = c
    wet = edge.max(n0.step(.42, .6) * .55 * (1 - barn))
    g.rough = (.74 + stone * .16 + barn * .1 - wet * .5 + (n2 - .5) * .2).clamp().max(.12)
    g.bump(n1 + n2 * .35, .10, .7)
    g.bump(n2 * .7 + g.noise(30, 3, .6) * .35, .02, .8)
    g.ao_dist = 3.0
    g.finish()
    return g


def rows(n_edge, n_lid, n_wall, n_in):
    return np.r_[np.linspace(-1, 0, n_in, endpoint=False), np.linspace(0, 1, n_edge, endpoint=False),
                 1 + np.linspace(0, 1, n_lid, endpoint=False), 2 + np.linspace(0, 1, n_wall)]


def ring_u(n):
    """Angles, denser towards the corners."""
    t = np.linspace(0, TAU, n, endpoint=False)
    return t - .16 * np.sin(2 * t)


def uv_map(u, s):
    """Annulus in the unit square, roughly even texel size."""
    c, si = np.cos(u), np.sin(u)
    k = (np.abs(c) ** 5 + np.abs(si) ** 5) ** (-1 / 5)
    rho = np.interp(s, [-1, 0, 1, 2, 3], [.105, .155, .185, .30, .495])
    sq = mix(1.0, k, smooth(1.5, 3, s))
    return np.stack([.5 + c * rho * sq, .5 + si * rho * sq], -1)


def lids():
    f = .5 if quick else 1
    nu, S_ = int(1920 * f), rows(int(60 * f), int(300 * f), int(560 * f), 8)
    U, S = np.meshgrid(ring_u(nu), S_, indexing="ij")
    P0 = base(U, S, HALF)
    F = fields(P0, U, S)
    P1 = P0 + grid_normals(P0) * F["macro"].reshape(U.shape)[..., None]
    h, X = micro(F)
    P2 = P1 + grid_normals(P1) * h.reshape(U.shape)[..., None]
    hi = lib.mesh("wall_hi", P2.reshape(-1, 3), lib.grid_faces(nu, len(S_), True, flip=False))
    lib.put(hi, "stone", F["stone"])
    lib.put(hi, "barn", X["barn"])
    lib.put(hi, "mouth", X["mouth"])
    lib.put(hi, "edge", F["edge"])
    lib.put(hi, "crease", np.clip(F["wr"] * .7 + .3 * X["fine"] + F["stone"] * (F["plate"] - .6) * .4, 0, 1))
    lib.log("wall high", len(hi.data.vertices))

    nl, Sl = 176, rows(4, 22, 40, 2)
    U, S = np.meshgrid(ring_u(nl), Sl, indexing="ij")
    Fl = fields(base(U, S, HALF), U, S)
    # game mesh takes the same relief, blurred to what its grid can carry
    m = (F["macro"] + h).reshape(nu, len(S_))
    ku, kv = nu // nl, max(3, int(260 * f) // 22)
    for _ in range(2):
        m = sum(np.roll(m, i, 0) for i in range(-ku // 2, ku // 2 + 1)) / (ku // 2 * 2 + 1)
        c_ = np.cumsum(np.pad(m, ((0, 0), (kv + 1, kv)), "edge"), 1)
        m = (c_[:, 2 * kv:][:, :len(S_)] - c_[:, :len(S_)]) / (2 * kv)
    iu, iv = np.arange(nl) * nu / nl, np.interp(Sl, S_, np.arange(len(S_)))
    i0, j0 = iu.astype(int), np.minimum(iv.astype(int), len(S_) - 2)
    fu, fv = (iu - i0)[:, None], (iv - j0)[None]
    q = m[i0] * (1 - fu) + m[(i0 + 1) % nu] * fu
    mac = (q[:, j0] * (1 - fv) + q[:, j0 + 1] * fv)[..., None]
    faces = lib.grid_faces(nl, len(Sl), True)

    # free-standing barnacles, carried by the skin
    rng = np.random.default_rng(8)
    lump = []
    HH = base(U, S, HALF)
    for i in rng.permutation(nl * len(Sl)):
        if len(lump) >= 74:
            break
        a, b = divmod(int(i), len(Sl))
        if Fl["stone"][i] > .5 and 26 < b < len(Sl) - 6 and all(np.linalg.norm(HH[a, b] - HH[c, d]) > 1.0 for c, d, _, _ in lump):
            lump.append((a, b, rng.uniform(.35, .85) * (1.25 if rng.random() < .15 else 1), rng.uniform(0, TAU)))
    ns = 8
    prof = [(1.0, -.25), (.74, .45), (.42, .86), (.27, .80), (.16, .30)]

    def pose(st):
        P = base(U, S, st)
        N = grid_normals(P)
        P = P + N * mac
        N = grid_normals(P)
        out = [P.reshape(-1, 3)]
        for a, b, r, tw in lump:
            c, n = P[a, b], N[a, b]
            t = norm(P[(a + 1) % nl, b] - c)
            t = norm(t - n * (t @ n))
            w = np.cross(n, t)
            for q, z in prof:
                an = tw + np.arange(ns) * TAU / ns
                out.append(c + n * z * r * .95 + r * q * (np.cos(an)[:, None] * t + np.sin(an)[:, None] * w))
        return np.vstack(out)
    f2, uv2 = [], [uv_map(U, S).reshape(-1, 2)]
    n0 = nl * len(Sl)
    for k, (a, b, r, tw) in enumerate(lump):
        o = n0 + k * ns * len(prof)
        for i in range(len(prof) - 1):
            for j in range(ns):
                f2.append([o + i * ns + j, o + i * ns + (j + 1) % ns, o + (i + 1) * ns + (j + 1) % ns, o + (i + 1) * ns + j])
        an = tw + np.arange(ns) * TAU / ns
        for i_ in range(len(prof)):
            q = .46 - .09 * i_
            uv2.append(.5 + q * np.stack([np.cos(an), np.sin(an)], 1))
    allf = np.vstack([faces, np.array(f2)])
    lo = lib.mesh("eye_wall", pose(HALF), allf, uv=np.vstack([uv2[0], np.vstack(uv2[1:]) - 40]))
    lo["barnacle_faces"] = len(f2)
    lib.log("wall low", lib.tris(lo), "tris,", len(lump), "barnacles")
    return hi, lo, pose, n0


# ---------------------------------------------------------------- the ball
def pupil(a, hw, hh, dip=1.0):
    """Horizontal pupil with rounded ends and a lid of iris hanging into it from above."""
    c, s = np.cos(a), np.sin(a)
    x = hw * np.sign(c) * np.abs(c) ** .78
    q = np.clip(np.abs(x) / hw, 0, 1)
    z = np.sign(s) * hh * (1 - q ** 3.6) ** .5 * (.80 + .27 * q ** 2)
    top = s > 0
    lobes = .05 * hh ** .3 * np.sin(x * 4.4 + .6) * (1 - q ** 2)
    z = z - np.where(top, dip * .13 * hh * np.exp(-(x / (hw * .55)) ** 2) + lobes, 0)
    # the ends hang: a slot bowed like a tired brow
    return x, z - .62 * min(1, 1.3 / hh) * (q ** 2 - .35)


REST, DILATE, CONSTRICT = (3.5, 1.05), (4.75, 3.5), (2.9, .27)


def iris_pos(A, T, st):
    px, pz = pupil(A, *st)
    w = T ** .92
    x, z = mix(px, RI * 1.012 * np.cos(A), w), mix(pz, RI * 1.012 * np.sin(A), w)
    r = np.hypot(x, z) / RI
    y = 9.05 + .85 * smooth(0, .5, T) * smooth(1.05, .45, T) * .9 + .25 * r - .75 * (1 - np.clip(T / .07, 0, 1)) ** 2
    return np.stack([x, y, z], -1)


def iris_relief(A, T):
    """Fibres, crypts, collarette, contraction furrows. Returns height (m) and masks."""
    sh = A.shape
    a, t = A.ravel(), T.ravel()
    ring = np.stack([np.cos(a), np.sin(a)], 1)
    wob = .035 * fbm(np.c_[ring * 3, t * 2], 3, seed=101)
    ar = np.stack([np.cos(a + wob), np.sin(a + wob)], 1)
    f1 = ridged(np.c_[ar * 17, t * 1.1], 3, seed=102)
    f2 = ridged(np.c_[ar * 42, t * 2.2 + 5], 3, seed=103)
    f3 = ridged(np.c_[ar * 95, t * 3 + 9], 2, seed=104)
    coll = .30 + .045 * fbm(np.c_[ring * 4, 0 * t], 3, seed=105)
    cz = gauss(t, coll, .055)
    c1, c2, cid = worley(np.c_[ar * 6.5, t * 4.2], seed=106)
    crypt = smooth(.42, .12, c1) * smooth(.22, .34, t) * smooth(.92, .6, t) * (cid > .35)
    fur = sum(gauss(t, c + .012 * np.sin(a * 5 + c * 40), .009) for c in (.60, .69, .77, .84, .90))
    h = .30 * f1 + .15 * f2 + .06 * f3 + .34 * cz - .62 * crypt - .10 * fur
    h = h * smooth(0, .05, t) * smooth(1.0, .93, t)
    # dark granules along the pupil's edge
    g1, _, gid = worley(np.c_[ring * 7, t * 9], seed=107)
    gran = smooth(.5, .2, g1) * smooth(.085, .02, t)
    return h.reshape(sh), {k: v.reshape(sh) for k, v in dict(f1=f1, f2=f2, crypt=crypt, coll=cz, gran=gran, fur=fur).items()}


def iris_graph():
    g = G("eye_iris")
    t, f1, f2, crypt, coll, gran, r = [g.attr(a) for a in ("t", "f1", "f2", "crypt", "coll", "gran", "r")]
    n1, n2 = g.noise(.55, 4, .6), g.noise(3.2, 5, .65)
    deep, mid, pale = (.006, .022, .030), (.028, .100, .108), (.19, .29, .245)
    c = g.mix(deep, mid, (f1 * .9 + n1 * .5 - .35).clamp())
    c = g.mix(c, pale, (f1 * f2).step(.34, .72) * .8)
    # old gold round the pupil, bleeding out along the fibres
    gold = g.mix((.045, .015, .003), (.46, .21, .036), (f1 * f2 * 1.5 + n2 * .35 - .28).clamp())
    c = g.mix(c, gold, (t + (.5 - f1) * .30 + (n1 - .5) * .75).step(.44, .06))
    c = g.mix(c, (.62, .30, .055), n2.step(.60, .72) * n1.step(.46, .6) * .6)     # rust freckles
    c = g.mix(c, (.004, .007, .009), crypt * .85)
    c = g.mix(c, (.75, .62, .34), coll * f2.step(.4, .8) * .5)
    c = g.mix(c, (.012, .008, .007), gran.max(t.step(.035, .0)))
    c = g.mix(c, (.004, .010, .013), t.step(.80, .985) * .93)                       # limbal ring
    g.color = c
    g.rough = .55 - f2 * .15
    # lights in the depth
    sp = g.voro(2.1).step(.105, .02) * g.voro(.6).step(.75, .35)
    sp2 = g.voro(5.2).step(.10, .02) * n1.step(.42, .62) * .7
    glow = (1 - f1).step(.42, .9) * t.step(.9, .3) * t.step(.04, .2)
    e = g.mix((0, 0, 0), (.95, .62, .20), (sp + sp2) * t.step(.05, .12) * t.step(.95, .8))
    e = g.mix(e, (.05, .24, .24), glow * .20, "ADD")
    e = g.mix(e, (.40, .17, .03), t.step(.34, .08) * t.step(.03, .1) * f1 * .30, "ADD")
    g.emit = e
    g.bump(n2 + g.noise(14, 4, .6) * .5, .05, .7)
    g.ao_dist = .6
    g.finish()
    return g


def ball_graph():
    """Sclera: old ivory gone brown towards the corners, veined, a pale ring at the limbus."""
    g = G("eye_ball")
    x, y, z = g.xyz()
    r = (x * x + z * z) ** .5
    front = y.step(-1, 3)
    n0, n1, n2 = g.noise(.22, 4, .6), g.noise(1.2, 6, .62), g.noise(6, 4, .6)
    c = g.mix((.022, .013, .008), (.072, .050, .032), (n0 * .7 + n1 * .4 - .1).clamp())
    c = g.mix(c, (.022, .011, .009), r.step(7.6, 11.4) * .85)
    c = g.mix(c, (.125, .140, .125), (r + (n1 - .5) * .7).step(7.9, 6.75) * .75)       # arcus
    warp = g.vec(x + n1 * 1.6, y + n0, z + n1 * 1.6)
    v1 = g.voro(.42, "DISTANCE_TO_EDGE", v=warp).step(.045, .0) * r.step(7.0, 9.4)
    v2 = g.voro(1.15, "DISTANCE_TO_EDGE", v=warp).step(.05, .0) * r.step(7.4, 9.8) * n0.step(.35, .6)
    c = g.mix(c, (.11, .010, .008), (v1 * .8).max(v2 * .55))
    c = g.mix(c, (.006, .010, .012), r.step(6.8, 6.55))
    g.color, g.rough = c, .22 + n2 * .1
    g.bump(v1 + v2 * .5 + n1 * .5, .05, .7)
    g.ao_dist = .5
    g.finish()
    return g


def ball():
    f = .5 if quick else 1
    a0 = math.asin(RI / R)
    # sclera from limbus to just past the equator, turned so that its pole is +Y
    na, nb = 72, 16
    A, B = np.meshgrid(np.linspace(0, TAU, na, endpoint=False), a0 + (1.95 - a0) * np.linspace(0, 1, nb) ** 1.3, indexing="ij")
    P = np.stack([np.sin(B) * np.cos(A), np.cos(B), np.sin(B) * np.sin(A)], -1) * R
    rho = .06 + .43 * (B - a0) / (1.95 - a0)
    rho = .22 + .27 * (B - a0) / (1.95 - a0)
    scl = lib.mesh("eye_ball", P.reshape(-1, 3), lib.grid_faces(na, nb, True, flip=False),
                   uv=np.stack([.5 + rho * np.cos(A), .5 + rho * np.sin(A)], -1).reshape(-1, 2))
    # cornea
    y0 = math.sqrt(R * R - RI * RI)
    hgt = R + BULGE - y0
    rc = (RI ** 2 + hgt ** 2) / (2 * hgt)
    b1 = math.asin(RI * 1.03 / rc)
    A, B = np.meshgrid(np.linspace(0, TAU, 64, endpoint=False), np.linspace(.001, b1, 18), indexing="ij")
    P = np.stack([np.sin(B) * np.cos(A) * rc, np.cos(B) * rc + R + BULGE - rc, np.sin(B) * np.sin(A) * rc], -1)
    cor = lib.mesh("eye_cornea", P.reshape(-1, 3), lib.grid_faces(64, 18, True, flip=False),
                   uv=np.stack([.5 + .5 * B / b1 * np.cos(A), .5 + .5 * B / b1 * np.sin(A)], -1).reshape(-1, 2))
    # iris
    na, nt = int(2400 * f), int(520 * f)
    A, T = np.meshgrid(np.linspace(0, TAU, na, endpoint=False), np.linspace(0, 1, nt), indexing="ij")
    P = iris_pos(A, T, REST)
    h, X = iris_relief(A, T)
    hi = lib.mesh("iris_hi", (P + grid_normals(P) * h[..., None]).reshape(-1, 3), lib.grid_faces(na, nt, True, flip=False))
    for k in ("f1", "f2", "crypt", "coll", "gran"):
        lib.put(hi, k, X[k].ravel())
    lib.put(hi, "t", T.ravel())
    lib.put(hi, "r", T.ravel())
    nl = 128
    tl = np.r_[0, .025, .055, .09, np.linspace(.13, 1, 20)]
    Al, Tl = np.meshgrid(np.linspace(0, TAU, nl, endpoint=False), tl, indexing="ij")
    hl, _ = iris_relief(Al, Tl)
    # keep only the broad part of the relief in the game mesh
    hl = (hl + np.roll(hl, 1, 0) + np.roll(hl, -1, 0)) / 3

    def pose(st):
        P = iris_pos(Al, Tl, st)
        return (P + grid_normals(P) * (hl * .8)[..., None]).reshape(-1, 3)
    Q = iris_pos(Al, Tl, REST)
    lo = lib.mesh("eye_iris", pose(REST), lib.grid_faces(nl, len(tl), True, flip=False),
                  uv=np.stack([.5 + Q[..., 0] / RI * .485, .5 + Q[..., 2] / RI * .485], -1).reshape(-1, 2))
    # the well behind the pupil
    A, B = np.meshgrid(np.linspace(0, TAU, 40, endpoint=False), np.linspace(0, 1, 9), indexing="ij")
    r = 6.4 * np.sqrt(np.clip(1 - (1 - B) ** 2, 0, 1)) + .01
    P = np.stack([r * np.cos(A), 8.9 - 6.5 * (1 - B), r * np.sin(A)], -1)
    well = lib.mesh("eye_well", P.reshape(-1, 3), lib.grid_faces(40, 9, True, flip=True),
                    uv=np.stack([.5 + r / 13 * np.cos(A), .5 + r / 13 * np.sin(A)], -1).reshape(-1, 2))
    # flecks hanging in the clear water between iris and cornea, thickest round the pupil
    rng = np.random.default_rng(11)
    v, f_ = [], []
    while len(f_) < 280 * 4:
        a, t = rng.uniform(0, TAU), rng.beta(1.3, 2.4)
        t = .06 + .86 * t
        # drawn out along two faint arms
        if rng.random() > .35 + .65 * math.cos(a * 1 - t * 5.5) ** 2:
            continue
        c = iris_pos(np.array([[a]]), np.array([[t]]), REST)[0, 0] + [0, rng.uniform(.18, .95) * (1 - t * .6), 0]
        s = .012 + .034 * rng.random() ** 4
        e1 = norm(rng.normal(size=3) * [1, .25, 1])
        e2 = np.cross(e1, [0, 1, 0])
        o = len(v)
        v += [c + s * (math.cos(k * TAU / 6) * e1 + math.sin(k * TAU / 6) * e2) for k in range(6)]
        f_ += [[o, o + k + 1, o + k] for k in range(1, 5)]
    fl = lib.mesh("eye_flecks", np.array(v), f_)
    return scl, cor, hi, lo, pose, well, fl


def nictitans():
    """Third lid: a wet sheet on the ball that turns about the vertical through the centre."""
    nu, nv = 40, 30
    U, V = np.meshgrid(np.linspace(0, 1, nu), np.linspace(-1, 1, nv), indexing="ij")
    rad = R + BULGE + .16
    lat = V * math.radians(58)
    lead = math.radians(-54) - .20 * V ** 2 + .05 * np.sin(V * 9)     # leading edge longitude from +Y, negative is the nose side
    lon = lead - U * math.radians(112)
    th = rad + .16 * np.exp(-(U / .03) ** 2) + .035 * np.sin(U * 70 + 4 * np.sin(V * 3)) * U
    P = np.stack([th * np.cos(lat) * np.sin(lon), th * np.cos(lat) * np.cos(lon), th * np.sin(lat)], -1)
    ob = lib.mesh("eye_nictitans", P.reshape(-1, 3), lib.grid_faces(nu, nv, flip=False), uv=np.stack([U, V * .5 + .5], -1).reshape(-1, 2))
    lib.put(ob, "lead", np.exp(-(U.ravel() / .035) ** 2))
    g = G("eye_nictitans")
    n0, n1 = g.noise(.5, 5, .6), g.noise(2.4, 5, .65)
    warp = g.vec(g.xyz()[0] + n1, g.xyz()[1] + n0, g.xyz()[2] * .55)
    v = g.voro(.65, "DISTANCE_TO_EDGE", v=warp).step(.05, 0).max(g.voro(1.7, "DISTANCE_TO_EDGE", v=warp).step(.05, 0) * .6)
    c = g.mix((.30, .27, .25), (.50, .44, .40), n0)
    c = g.mix(c, (.33, .055, .045), v * .75)
    c = g.mix(c, (.16, .055, .05), g.attr("lead") * .8)
    g.color, g.rough = c, .12 + n1 * .12
    g.bump(v + n1, .04, .7)
    g.finish()
    return ob, g


def smoothstep(t, a, b):
    return smooth(a, b, t)


def openness(o):
    """Weights for keys half and open so that the lid slides round the ball."""
    k = .46
    half = np.where(o < k, o / k, np.clip(1 - (o - k) / (1 - k), 0, 1))
    return np.clip(half, 0, 1), np.clip((o - k) / (1 - k), 0, 1.06)


def animate(wall_, iris, rig):
    sk = {k.name: f'key_blocks["{k.name}"].value' for k in wall_.data.shape_keys.key_blocks}
    ik = {k.name: f'key_blocks["{k.name}"].value' for k in iris.data.shape_keys.key_blocks}

    def clip(name, L, o, blink=0, closed=0, sad=0, dil=0, con=0, nict=0, yaw=0, pitch=0):
        t = np.arange(int(round(L * lib.FPS)) + 1) / lib.FPS
        z = np.zeros_like(t)
        o, blink, closed, sad, dil, con, nict, yaw, pitch = [np.broadcast_to(a(t) if callable(a) else a + z, t.shape)
                                                            for a in (o, blink, closed, sad, dil, con, nict, yaw, pitch)]
        h, op = openness(o)
        h, op = h * (1 - blink), op * (1 - blink)

        def K(v):
            return lambda _: v
        lib.track(wall_.data.shape_keys, name, {sk["half"]: K(h), sk["open"]: K(op), sk["blink"]: K(blink), sk["closed"]: K(closed),
                                                sk["sad"]: K(sad * (1 - blink))}, L)
        lib.track(iris.data.shape_keys, name, {ik["dilate"]: K(dil), ik["constrict"]: K(con)}, L)
        y, p, n = np.radians(yaw) / 2, np.radians(pitch) / 2, np.radians(nict * 112) / 2
        # quaternions: yaw about Z then pitch about X; positive yaw looks to +X
        cy, sy, cp, sp = np.cos(-y), np.sin(-y), np.cos(p), np.sin(p)
        q = [cy * cp, cy * sp, sy * sp, sy * cp]
        d = {('pose.bones["aim"].rotation_quaternion', i): K(q[i]) for i in range(4)}
        # membrane rides across from the nose side
        for i, v in enumerate((np.cos(-n), z, z, np.sin(-n))):
            d[('pose.bones["nictitate"].rotation_quaternion', i)] = K(v)
        lib.track(rig, name, d, L)

    S = smoothstep
    clip("open", 8.0,
         o=lambda t: .30 * S(t, .9, 3.3) + .16 * S(t, 2.6, 4.1) + .56 * S(t, 4.3, 7.0) ** 1.15 - .02 * S(t, 6.9, 7.9),
         closed=lambda t: .55 * S(t, .1, .7) * S(t, 1.5, .8),
         nict=lambda t: 1.0 - S(t, 4.7, 6.8),
         dil=lambda t: 1 - .92 * S(t, 6.0, 7.5), con=lambda t: .22 * S(t, 6.9, 7.6) * S(t, 8.4, 7.4),
         yaw=lambda t: 13 * (1 - S(t, 5.3, 6.9)) + .5 * np.sin(t * 2.1) * S(t, 8, 6), pitch=lambda t: -9 * (1 - S(t, 5.5, 7.0)))
    w = TAU / 10
    # small, held shifts of gaze; all return to centre
    sac = [(0, 0, 0), (1.7, 1.6, .5), (3.4, -.9, -.7), (5.2, -1.8, .3), (6.9, .7, .9), (8.6, 0, 0)]

    def step(i):
        def f(t):
            v = np.zeros_like(t)
            for a, b in zip(sac, sac[1:]):
                v = v + (b[i] - a[i]) * S(t, b[0], b[0] + .16)
            return v
        return f
    clip("idle_open", 10.0, o=lambda t: .985 + .018 * np.sin(w * t) - .0,
         dil=lambda t: .08 + .07 * np.sin(w * 2 * t + 1) - .07 * math.sin(1) + .02, yaw=step(1), pitch=step(2),
         sad=lambda t: .10 + .06 * (1 - np.cos(w * t)))
    clip("blink", 1.8, o=.985, blink=lambda t: S(t, .05, .52) * S(t, 1.62, .72), nict=lambda t: S(t, .12, .55) * S(t, 1.75, .85),
         sad=.10, dil=lambda t: .10 + .25 * S(t, .3, .6) * S(t, 1.8, 1.0), pitch=lambda t: -3.5 * S(t, .1, .5) * S(t, 1.6, .7))
    clip("sad", 7.0, o=lambda t: .985, sad=lambda t: .10 + .90 * S(t, .3, 3.0),
         yaw=lambda t: 9 * S(t, .9, 2.0) * S(t, 5.6, 4.6), pitch=lambda t: -11 * S(t, .9, 2.2) * S(t, 5.8, 4.7),
         dil=lambda t: .10 + .45 * S(t, 1.0, 5.5), nict=lambda t: .55 * S(t, 2.9, 3.4) * S(t, 4.4, 3.6))
    clip("close", 7.0, o=lambda t: .985 - .50 * S(t, .5, 3.2) - .485 * S(t, 3.0, 5.8), nict=lambda t: S(t, .9, 3.6),
         sad=lambda t: (.10 + .5 * S(t, .3, 2)) * S(t, 5.4, 3.0), dil=lambda t: .10 + .7 * S(t, .5, 4),
         closed=lambda t: .28 * S(t, 5.5, 6.1) * S(t, 6.9, 6.2), pitch=lambda t: -9 * S(t, 1.0, 5.0))


def skin_to(ob, rig, bone):
    ob.parent = rig
    ob.vertex_groups.new(name=bone).add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
    ob.modifiers.new("rig", "ARMATURE").object = rig


def main():
    lib.reset()
    hi, lo, pose, n0 = lids()
    g = skin_graph()
    lib.use(hi, g.mat)
    im = lib.bake("eye_wall", lo, [g], hi, 4096, cage=1.3, samples=dict(orm=8, color=2, normal=2))
    skin_im = im
    bpy.data.objects.remove(hi)

    # one barnacle, painted flat: rings of the disc are its height
    a, b = np.meshgrid(np.linspace(0, TAU, 24, endpoint=False), np.linspace(0, 1, 9), indexing="ij")
    tpl = lib.mesh("tpl", np.stack([b * np.cos(a), b * np.sin(a), 0 * a], -1).reshape(-1, 3), lib.grid_faces(24, 9, True, flip=True),
                   uv=np.stack([.5 + .5 * b * np.cos(a), .5 + .5 * b * np.sin(a)], -1).reshape(-1, 2))
    g = G("eye_barnacle")
    x, y, z = g.xyz()
    r = (x * x + y * y) ** .5
    ribs = (g.math("ARCTAN2", y, x) * 11).sin() * .5 + .5
    n = g.noise(6, 5, .7)
    c = g.mix((.12, .11, .085), (.40, .37, .29), (ribs * .5 + n * .7 - .1).clamp())
    c = g.mix(c, (.10, .12, .07), g.noise(2.5, 4, .6).step(.5, .7) * .6)
    c = g.mix(c, (.07, .062, .05), r.step(.86, 1.0) * .7)
    g.color, g.rough = g.mix(c, (.012, .009, .008), r.step(.36, .20)), .85
    g.bump(ribs + n, .06)
    g.finish()
    lib.use(tpl, g.mat)
    im = lib.bake("eye_barnacle", tpl, [g], None, 256)
    bpy.data.objects.remove(tpl)
    lib.use(lo, lib.pbr("eye_skin", skin_im), lib.pbr("eye_barnacle", im))
    # its coordinates were parked outside the skin atlas during the bake
    uv = np.empty(len(lo.data.loops) * 2, np.float32)
    lo.data.uv_layers.active.uv.foreach_get("vector", uv)
    lo.data.uv_layers.active.uv.foreach_set("vector", np.where(uv < -20, uv + 40, uv))
    nf = len(lo.data.polygons)
    idx = np.zeros(nf, np.int32)
    idx[nf - lo["barnacle_faces"]:] = 1
    del lo["barnacle_faces"]
    lo.data.polygons.foreach_set("material_index", idx)

    scl, cor, ihi, iris, ipose, well, fl = ball()
    g = iris_graph()
    lib.use(ihi, g.mat)
    im = lib.bake("eye_iris", iris, [g], ihi, 2048, maps=("color", "orm", "normal", "emit"), cage=.45)
    lib.use(iris, lib.pbr("eye_iris", im, emit_strength=1.0))
    bpy.data.objects.remove(ihi)
    g = ball_graph()
    lib.use(scl, g.mat)
    lib.use(scl, lib.pbr("eye_ball", lib.bake("eye_ball", scl, [g], None, 2048)))
    g = G("eye_well")
    x, y, z = g.xyz()
    r = (x * x + z * z) ** .5
    n = g.noise(.45, 6, .62, 1.5)
    g.color, g.rough = (.003, .003, .004), .9
    e = g.mix((0, 0, 0), (.030, .010, .003), n.step(.48, .78) * r.step(6, 1.5))
    e = g.mix(e, (.001, .008, .010), g.noise(.3, 5, .6, 1).step(.5, .75), "ADD")
    g.emit = g.mix(e, (.9, .7, .4), g.voro(1.6).step(.05, .01) * .5, "ADD")
    g.finish()
    lib.use(well, g.mat)
    lib.use(well, lib.pbr("eye_well", {k: v for k, v in lib.bake("eye_well", well, [g], None, 512, maps=("color", "emit")).items()}, rough=1))
    nic, g = nictitans()
    lib.use(nic, g.mat)
    im = lib.bake("eye_nictitans", nic, [g], None, 1024)
    lib.use(nic, lib.pbr("eye_nictitans", im, alpha=.48, double=True))
    lib.use(cor, lib.pbr("eye_cornea", color=(.01, .012, .014), rough=.03, alpha=.10))
    lib.use(fl, lib.pbr("eye_fleck", color=(.02, .015, .01), rough=1, emit=(1.0, .52, .14), emit_strength=1.3, double=True))

    # tear film: a bead along both lid edges, moved by the same keys
    nt = 176
    ut = ring_u(nt)

    def tear(st):
        P = np.stack([base(ut, np.full(nt, q), st) for q in (-.30, .10, .42)], 1)
        b = P[:, 0] * [1.0, 1.0, 1.0]
        mid = P[:, 1] + norm(P[:, 1]) * .10
        return np.stack([b, mid, P[:, 2]], 1).reshape(-1, 3)
    tr = lib.mesh("eye_tear", tear(HALF), lib.grid_faces(nt, 3, True))
    P, Fc, o = [], [], 0
    for sx, rx, ry, rz in ((-1, 1.25, .75, .75), (1, .85, .6, .6)):
        a, b = np.meshgrid(np.linspace(0, TAU, 18, endpoint=False), np.linspace(0, np.pi, 11), indexing="ij")
        d = np.stack([np.cos(b), np.sin(b) * np.sin(a), np.sin(b) * np.cos(a)], -1).reshape(-1, 3)
        k = 1 + .16 * fbm(d * 2.2 + 3 * sx, 3, seed=120) + .05 * fbm(d * 7, 2, seed=121)
        x0 = sx * 10.6
        c = np.array([x0, math.sqrt(12.15 ** 2 - x0 ** 2) - .25, -.085 * x0 - .010 * x0 * abs(x0)])
        P.append(c + d * [rx, ry, rz] * k[:, None])
        Fc.append(lib.grid_faces(18, 11, True) + o)
        o += len(d)
    car = lib.mesh("eye_caruncle", np.vstack(P), np.vstack(Fc))
    lib.fix_normals(car)
    lib.use(car, lib.pbr("eye_caruncle", color=(.075, .030, .030), rough=.25))
    lib.use(tr, lib.pbr("eye_tear", color=(.05, .05, .05), rough=.02, alpha=.16))

    for ob, fn in ((lo, pose), (tr, tear)):
        lib.set_co(ob, fn(CLOSED))
        ob.shape_key_add(name="Basis")
        B, O = fn(CLOSED), fn(OPEN)
        for n_, P in (("closed", fn(TIGHT)), ("half", fn(HALF)), ("open", O), ("blink", fn(BLINK)), ("sad", B + fn(SAD) - O)):
            kb = ob.shape_key_add(name=n_)
            kb.data.foreach_set("co", P.astype(np.float32).ravel())
    iris.shape_key_add(name="Basis")
    for n_, st in (("dilate", DILATE), ("constrict", CONSTRICT)):
        iris.shape_key_add(name=n_).data.foreach_set("co", ipose(st).astype(np.float32).ravel())

    # rig: both bones lie along +Y, so their rest pose is the identity in Godot
    arm = bpy.data.armatures.new("eye_rig")
    rig = bpy.data.objects.new("eye_rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    lib.select(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for n_, l_ in (("root", 3), ("aim", 6), ("nictitate", 5)):
        b = arm.edit_bones.new(n_)
        b.head, b.tail = (0, 0, 0), (0, l_, 0)
        if n_ != "root":
            b.parent = arm.edit_bones["root"]
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in (scl, cor, iris, well, fl):
        skin_to(ob, rig, "aim")
    skin_to(nic, rig, "nictitate")
    animate(lo, iris, rig)
    # the tear film shares the wall's tracks
    for trk in lo.data.shape_keys.animation_data.nla_tracks:
        a = trk.strips[0].action
        ad = tr.data.shape_keys.animation_data_create()
        t2 = ad.nla_tracks.new()
        t2.name = trk.name
        st = t2.strips.new(trk.name, 0, a)
        st.action_slot = a.slots[0]
        st.action_frame_start, st.action_frame_end = a.frame_range
        st.extrapolation = "NOTHING"
    root = lib.empty("eye")
    rig.parent = lo.parent = tr.parent = car.parent = root
    lib.empty("look_from", (0, 38, -6), root, (0, 0, math.pi))
    lib.empty("lamp_iris", (0, 11.0, 0), root)
    lib.export("eye")


if __name__ == "__main__":
    main()
