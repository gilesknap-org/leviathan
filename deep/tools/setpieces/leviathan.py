"""The creature, 1:1 (about 810 m from beak to fluke). Origin amidships at sea level, head
towards +Y, exactly under the island: back.sdf is her back. Bind pose is asleep, awash.

All bones lie along +Y with no roll, so every local frame equals the world frame: X pitches
(positive nose up), Y rolls, Z yaws (positive to port)."""
import json
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import back
import lib
import nature
from kit import Kit, weathered
from lib import TAU, fbm, gauss, mix, norm, ridged, seg_dist, smax, smin, smooth, spline, worley

quick = "quick" in lib.args()
V = lambda *a: np.array(a, np.float32)
EYE = V(42.5, 303, -50)                                      # right eyeball
EN = norm(V(.83, .53, .10))                                 # and where it looks
ER = 11.2


def ell(p, c, r):
    q = (p - c) / V(*r)
    k = np.linalg.norm(q, axis=1)
    return k * (k - 1) / np.maximum(np.linalg.norm(q / V(*r), axis=1), 1e-6)


def cap(p, a, b, ra, rb, sq=(1, 1, 1)):
    s = V(*sq)
    d, t = seg_dist(p * s, V(*a) * s, V(*b) * s)
    return d - mix(ra, rb, t)


def limb(p, path, chord, thick, lead=0.0, seed=0):
    """Flattened limb in the horizontal plane. chord and thick are half widths along the path."""
    path = np.asarray(path, np.float32)
    n = len(path)
    out = np.full(len(p), 60.0, np.float32)
    par = np.zeros(len(p), np.float32)
    m = ((p > path.min(0) - max(chord) - 12) & (p < path.max(0) + max(chord) + 12)).all(1)
    q = p[m]
    if len(q) == 0:
        return out, par
    d2 = np.full(len(q), 1e9, np.float32)
    t = np.zeros(len(q), np.float32)
    for i in range(n - 1):
        d, u = seg_dist(q[:, :2], path[i, :2], path[i + 1, :2])
        k = d < d2
        d2 = np.where(k, d, d2)
        t = np.where(k, (i + u) / (n - 1), t)
    x = t * (n - 1)
    c = np.interp(x, np.arange(n), chord)
    h = np.interp(x, np.arange(n), thick)
    ctr = np.stack([np.interp(x, np.arange(n), path[:, k]) for k in range(3)], 1)
    tan = norm(np.stack([np.interp(x, np.arange(n), np.gradient(path[:, k])) for k in range(2)], 1))
    s = (q[:, 0] - ctr[:, 0]) * tan[:, 1] - (q[:, 1] - ctr[:, 1]) * tan[:, 0]
    along = (q[:, 0] - ctr[:, 0]) * tan[:, 0] + (q[:, 1] - ctr[:, 1]) * tan[:, 1]
    side = s * np.sign(path[-1, 0]) * -1                        # positive on the leading edge
    c = c * (1 + lead * .16 * smooth(0, .6, side / c) * np.abs(np.sin(x * 2.9)) ** 1.5)
    # aerofoil: thick a third back, thin behind
    pro = 1 - .55 * smooth(.2, 1.0, -side / c)
    k = np.sqrt((s / c) ** 2 + ((q[:, 2] - ctr[:, 2]) / (h * pro)) ** 2 + (along / 14) ** 2)
    out[m] = (k - 1) * h * pro * .8
    par[m] = t
    return out, par


FLIP = spline([(84, 92, -42), (125, 96, -46), (172, 78, -50), (214, 38, -52), (240, -14, -53), (250, -62, -53)], 30)
FLIPC, FLIPH = np.interp(np.linspace(0, 1, 30), [0, .2, .45, .7, .9, 1], [31, 33, 28, 20, 11, 3]), np.interp(np.linspace(0, 1, 30), [0, .3, .7, 1], [13, 10.5, 6, 1.6])
REAR = spline([(68, -124, -42), (104, -152, -45), (128, -190, -46), (134, -226, -46)], 20)
REARC, REARH = np.interp(np.linspace(0, 1, 20), [0, .3, .7, 1], [22, 23, 16, 3]), np.interp(np.linspace(0, 1, 20), [0, 1], [10, 1.6])
FLUKE = spline([(0, -398, -29), (22, -404, -29), (48, -422, -29), (70, -448, -29), (78, -470, -29)], 20)
FLUKEC, FLUKEH = np.interp(np.linspace(0, 1, 20), [0, .3, .7, 1], [17, 21, 16, 4.5]), np.interp(np.linspace(0, 1, 20), [0, .5, 1], [7, 4, 1.5])


def mirror(p):
    return p * np.where(p[:, :1] < 0, V(-1, 1, 1), V(1, 1, 1))


def shell(p):
    """Carapace below the waterline, belly, tail and limbs."""
    m = mirror(p)
    x, y, z = m[:, 0], p[:, 1], p[:, 2]
    a = np.arctan2(x / 122, (y + 4) / 184)
    # marginal scutes: a scalloped rim, two dozen to a side
    sc = np.abs(np.sin(a * 13.5)) ** .6
    rim = 1 + .030 * sc
    r = np.hypot(x / (118 * rim), (y + 4) / (182 * rim))
    top = -14 - 9 * r ** 4 + 1.6 * sc * smooth(.80, .98, r)
    up = np.maximum((z - top) * .92, (r - 1) * 95)
    bel = (np.sqrt(np.minimum(r, 3) ** 2 * 1.04 + (np.minimum(z + 23, 0) / 66) ** 2) - 1) * 48
    d = smax(up, bel, 7)
    # keels on the plastron
    d = d + 1.6 * np.abs(np.sin(x / 17)) ** .5 * smooth(-40, -60, z) - .8
    # the mouth of the shell: a thick uneven lip the neck comes out of
    w = fbm(p * .03, 3, seed=603)
    col = np.hypot(x * .84, (z + 49) * 1.20)
    lipy = 176 + 7 * w - .10 * np.abs(z + 49)
    d = smin(d, np.maximum(np.abs(col - 47 - 1.5 * w) - 4.2 - 2.0 * smooth(26, 0, np.abs(y - lipy)), np.maximum(y - lipy, 118 - y)), 18)
    d = smax(d, -np.maximum(np.hypot(x * .84, (z + 49) * 1.20) - 43.5, 140 - y), 7)
    t = smin(cap(p, (0, -150, -46), (0, -262, -35), 47, 25, (.92, 1, 1.28)), cap(p, (0, -262, -35), (0, -345, -30), 25, 12.5, (1.0, 1, 1.05)), 8)
    t = smin(t, cap(p, (0, -345, -29), (0, -402, -29), 12.5, 7.5, (1.35, 1, .8)), 5)
    fold = np.abs(np.sin(y / 9 + 2.4 * w + .5 * np.sin(x / 11))) ** .6
    t = t + 1.6 * (.7 - fold) * smooth(-165, -200, y) * smooth(-390, -340, y)
    d = smin(d, t, 16)
    f, _ = limb(m, FLIP, FLIPC, FLIPH, 1.0)
    d = smin(d, f, 9)
    f, _ = limb(m, REAR, REARC, REARH, .6)
    d = smin(d, f, 8)
    f, _ = limb(m, FLUKE, FLUKEC, FLUKEH, .25)
    return smin(d, f, 5)


def tail_crags(p):
    return np.maximum(np.where(p[:, 1] < -190, back.skerry_sdf(p), 30), -26 - p[:, 2])


_hf = None


def body(p):
    global _hf
    _hf = _hf or back.cached_height(1)
    d = shell(p)
    b = np.full(len(p), 30.0, np.float32)
    k = (np.abs(p[:, 0]) < 130) & (np.abs(p[:, 1]) < 185) & (p[:, 2] > -24)
    if k.any():
        q = p[k]
        h0 = _hf(q[:, 0], q[:, 1])
        v = np.clip((q[:, 2] - h0) * .5, -9, 9).astype(np.float32)
        n = np.abs(q[:, 2] - h0) < 28
        if n.any():
            v[n] = back.sdf(q[n])
        b[k] = np.maximum(np.maximum(v, -15 - h0), (np.hypot(q[:, 0] / 108, q[:, 1] / 164) - 1) * 90)                       # nothing where the island has no ground
    d = smin(d, b, 3.0)
    k = (p[:, 1] < -190) & (p[:, 1] > -300) & (np.abs(p[:, 0]) < 34)
    if k.any():
        d[k] = smin(d[k], tail_crags(p[k]), 10)
    return d


# ---------------------------------------------------------------- head
def eye_axes(side):
    n = EN * V(side, 1, 1)
    r = norm(np.cross(n, V(0, 0, 1)))                       # local X: her right as the eye looks out
    return r, n, np.cross(r, n), EYE * V(side, 1, 1)


def mouth_z(x, y):
    """Lip line: level at the chin, arching gently, then sinking under the eye. Grave, not grinning."""
    s = (y - 296) / 78
    return -62.5 - 8.5 * (1 - smooth(-.05, .42, s)) + 3.2 * np.exp(-((s - .62) / .22) ** 2)


def eye_local(m):
    er = norm(np.cross(EN, V(0, 0, 1)))
    E = m - EYE
    return E @ er, E @ EN, E @ np.cross(er, EN)


def socket(X, Z):
    """1 on the rim of the eye's opening: long, low, drooping at the outer end."""
    droop = 1.7 * smooth(0, 10, X)
    return np.sqrt((X / 10.2) ** 2 + ((Z + .6 + droop) / np.where(Z > -.6, 6.3, 7.0)) ** 2)


NOSE = (V(3.4, 309, -12.5), V(7.4, 323, -15.5))


def skull(p):
    m = mirror(p)
    x, y, z = m[:, 0], p[:, 1], p[:, 2]
    # neck: thick, a little deeper than wide, loose skin in broken folds
    n = cap(p, (0, 110, -48), (0, 232, -47), 43, 41, (.86, 1, 1.24))
    w = fbm(p * .022, 3, seed=600)
    fold = np.abs(np.sin(y / 8.6 + 2.6 * w + .5 * np.sin(z / 17))) ** .6
    n = n + 1.9 * (.72 - fold) * smooth(276, 236, y) * np.clip(.55 + 1.3 * fbm(p * .03, 3, seed=602) + .25 * smooth(-30, -60, z), .1, 1.2)
    d = ell(p, V(0, 283, -47), (51, 56, 33))
    # rostrum: broad and blunt, arched like a right whale's
    d = smin(d, cap(p, (0, 300, -48), (0, 358, -53), 41, 25, (.82, 1, 1.18)), 12)
    d = smin(d, ell(p, V(0, 366, -54), (27, 14, 13)), 9)
    # lower jaw, wider than the upper and lapping over it
    j = smin(cap(p, (0, 284, -76), (0, 352, -73), 37, 23, (.74, 1, 1.42)), ell(p, V(0, 362, -70.5), (27, 14, 9)), 8)
    j = smin(j, ell(m, V(30, 318, -72), (13, 34, 9.5)), 7)
    zl = mouth_z(x, y)
    d = smin(d, j, 4.0)
    on = smooth(290, 303, y)
    lip = np.exp(-((z - zl) / 1.2) ** 2) * on
    d = d + 3.3 * lip - 1.7 * np.exp(-((z - zl + 4.2) / 3.0) ** 2) * on - .8 * np.exp(-((z - zl - 3.8) / 2.6) ** 2) * on
    d = d + 1.6 * np.exp(-(((y - 291) / 5) ** 2 + ((z + 72) / 3) ** 2)) - 1.7 * np.exp(-(((y - 284) / 3.6) ** 2 + ((z + 70) / 10) ** 2))
    # the mound of the eye under a long shelf of brow
    X, Y, Z = eye_local(m)
    R = np.sqrt(X * X + Y * Y + Z * Z)
    d = smin(d, R - (ER + 2.5), 9.0)
    Q = np.stack([X, Y, Z], 1)
    brow = np.minimum(seg_dist(Q, V(-26, -3, 11.0), V(-6, 8.0, 12.2))[0] - 5.6, seg_dist(Q, V(-6, 8.0, 12.2), V(12, 6.6, 8.6))[0] - 5.6)
    brow = np.minimum(brow, seg_dist(Q, V(12, 6.6, 8.6), V(25, -4, .5))[0] - 4.6)
    d = smin(d, brow, 5.0)
    bag = seg_dist(Q, V(-13, 4.6, -9.8), V(9, 6.2, -10.6))[0] - 2.3
    d = smin(d, bag, 5.0)
    k = socket(X, Z)
    front = smooth(-3, 3, Y)
    ring = np.abs(np.sin((k + .16 * w) * 6.2)) ** .7
    d = d + 1.15 * (.62 - ring) * smooth(1.15, 1.45, k) * smooth(3.6, 2.0, k) * front * (.6 + .5 * smooth(3, -5, Z))
    d = smax(d, -np.maximum((k - 1) * 7, -Y), 2.4)
    d = np.where(Y > -2, np.minimum(d, np.where(k < 1.3, R - ER * .93, 99)), d)
    # blowholes: two slits behind a raised guard on top of the head
    q = seg_dist(np.stack([x, y, z], 1), *NOSE)[0]
    d = smin(d, q - 4.6, 6.0)
    d = smax(d, -(q - 1.35), 1.2)
    d = smin(d, seg_dist(np.stack([x, y, z], 1), V(0, 332, -17.5), V(9.5, 324, -18.5))[0] - 3.0, 4.0)
    # furrow and long bones of the rostrum
    d = d + 1.5 * np.exp(-(x / 3.2) ** 2) * smooth(330, 344, y) * smooth(-56, -42, z) - 1.2 * np.exp(-((x - 15) / 5) ** 2) * smooth(318, 334, y) * smooth(372, 352, y) * smooth(-52, -40, z)
    # throat pleats from the chin right down the neck
    pl = np.abs(np.sin(np.arctan2(x, -(z + 48)) * 17 + .5 * w)) ** .6
    d = smin(d, n, 20)
    d = d + 2.0 * (.6 - pl) * smooth(-68, -80, z) * smooth(368, 352, y) * smooth(170, 215, y)
    # a mountain for a brow: these crags are the rocks that show above water while she sleeps
    ridge = ridged(p * V(.045, .045, .06), 4, seed=601)
    top = smooth(-34, -17, z) * smooth(348, 318, y) * smooth(236, 262, y) * smooth(1.6, 2.4, k + 2 * (Y < 0)) * smooth(5, 10, q)
    d = d - (5.0 * (ridge - .33) + 2.4) * top
    c = np.where((y > 236) & (z > -40), back.skerry_sdf(p), 30)
    return smin(d, c, 6.0)


# ---------------------------------------------------------------- dressing
def paint(ob, kind):
    """Displace the high mesh and write the masks the skin shader wants."""
    p, n = lib.co(ob), lib.vnormals(ob)
    z = p[:, 2]
    m = mirror(p)
    if kind == "head":
        s, top = 1.0, smooth(-32, -16, z + 4 * fbm(p * .06, 3, seed=610))
        X, Y, Z = eye_local(m)
        k = np.where(Y > -2, socket(X, Z), 9)
        re = np.sqrt(X * X + Y * Y + Z * Z)
        nearE = smooth(3.6, 1.6, k)
        stone = np.clip(smooth(.30, .62, top * .9 + .8 * fbm(p * .05, 4, seed=611) + .30 * smooth(26, 15, re) * (Z > 6)
                                + .5 * smooth(346, 366, p[:, 1]) * smooth(-62, -50, z)), 0, 1)
        stone *= smooth(222, 246, p[:, 1])
        ell_ = k * 5
        wr = np.abs(np.sin(np.pi * (ell_ / 2.6 + 1.3 * fbm(p * .10, 3, seed=612)))) ** .55
        wr = mix(np.abs(np.sin(np.pi * (p[:, 1] / 4.4 + 1.8 * fbm(p * .05, 4, seed=613)))) ** .55, wr, nearE)
    else:
        s = 2.2
        top = smooth(-25, -18, z) * smooth(1.02, .97, np.hypot(p[:, 0] / 118, p[:, 1] / 182))
        a = np.arctan2(m[:, 0] / 122, (p[:, 1] + 4) / 184)
        stone = np.clip(smooth(.25, .6, .55 * smooth(-32, -16, z) * smooth(200, 170, np.abs(p[:, 1])) + .9 * fbm(p * .022, 4, seed=614) + .12), 0, 1)
        wr = np.abs(np.sin(np.pi * (p[:, 1] / 9 + 1.6 * fbm(p * .025, 4, seed=615)))) ** .55
    under = smooth(-62, -76, z) if kind == "head" else 0 * z
    f1, f2, cid = worley(p * V(.20, .20, .24) / s + .25 * fbm(p * .08 / s, 3, seed=616)[:, None], seed=617)
    plate = smooth(0, .16, f2 - f1)
    c1, c2, _ = worley(p * .62 / s, seed=618)
    crk = smooth(0, .2, c2 - c1)
    d = s * ((1 - stone) * ((wr - .7) * .55 + (crk - .8) * .22) + stone * ((.25 + .8 * cid) * plate - .3 + .9 * (ridged(p * .12 / s, 4, seed=619) - .5)
                                                                           + .3 * (crk - .8)) + .5 * fbm(p * .08 / s, 4, seed=620))
    d = d * (1 - .6 * under)
    barn, mouth = np.zeros(len(p)), np.zeros(len(p))
    col = smooth(.02, .3, fbm(p * .045 / s, 3, seed=621) + .30 * stone - .12 - .5 * under)
    for f, sd in ((.34, 622), (.75, 623)):
        q, _, c = worley(p * f / s, seed=sd, jitter=.75)
        q = q / (.30 + .2 * c)
        on = (c < .25 + .6 * col) * (col > .1)
        d += on * np.where(q < .34, .62 * smooth(.05, .34, q), np.clip(1 - q, 0, 1) ** .75) * .7 / f * .6
        barn = np.maximum(barn, on * smooth(1, .85, q))
        mouth = np.maximum(mouth, on * smooth(.33, .22, q))
    land = np.zeros(len(p))
    if kind == "body":
        land = top * smooth(-22, -16, z)          # the join stays under water even when she rolls
        steep = 1 - np.clip(n[:, 2], 0, 1)
        mk = back.made(p)
        dl = .55 * fbm(p * .22, 5, seed=61) + (1.1 * (ridged(p * [.16, .16, .4], 5, seed=62) - .55)) * (.25 + steep)
        d = mix(d, dl * (1 - mk * .95), land)
        lib.put(ob, "made", mk * land)
    else:
        # keep the lips, lids and nostrils clean
        clean = np.exp(-((z - mouth_z(m[:, 0], p[:, 1])) / 1.8) ** 2) * smooth(290, 302, p[:, 1])
        clean = np.maximum(clean, smooth(3.6, 2.2, seg_dist(m, *NOSE)[0]))
        clean = np.maximum(clean, smooth(1.22, 1.02, k))
        d = d * (1 - .85 * clean)
        lib.put(ob, "made", 0 * d)
        lib.put(ob, "edge", smooth(1.10, .98, k) * .9 + .55 * np.exp(-((z - mouth_z(m[:, 0], p[:, 1])) / .8) ** 2) * smooth(290, 302, p[:, 1]))
    if kind == "body":
        lib.put(ob, "edge", 0 * d)
    lib.set_co(ob, p + n * np.clip(d, -4, 5)[:, None].astype(np.float32))
    lib.put(ob, "stone", stone)
    lib.put(ob, "barn", barn * (1 - land) * (smooth(-17, -23, z) if kind == "body" else 1))
    lib.put(ob, "mouth", mouth * (1 - land))
    lib.put(ob, "crease", np.clip(mix(wr, plate, stone) * .75 + .25 * crk, 0, 1))
    lib.put(ob, "land", land)
    lib.put(ob, "pale", smooth(-58, -78, z) * (.75 + .5 * fbm(p * .04, 3, seed=625)))
    lib.put(ob, "moss", smooth(-26, -10, z) if kind == "head" else 0 * z)


def lid_shell(side, upper, hi):
    """A lid as a thick visor on the ball. Returns verts in world space for the closed pose."""
    r, n, u, c = eye_axes(side)
    nu, nv = (220, 120) if hi else (30, 11)
    az = np.linspace(-1.42, 1.42, nu)
    A, B = np.meshgrid(az, np.linspace(0, 1, nv), indexing="ij")
    seam = -.13 - .10 * np.cos(A)                                       # elevation of the closed edge
    span = 1.75 if upper else 1.35
    el = seam + (1 if upper else -1) * span * np.clip((B - .10) / .90, 0, 1)
    rad = ER + .12 + 1.55 * np.sin(np.clip(B / .16, 0, 1) * TAU / 4)
    q = np.stack([A * 9, el * 9, 0 * A + 7 * upper + 3 * side], -1)
    wr = np.abs(np.sin(np.pi * (el * (4.6 if upper else 5.4) + .9 * fbm(q * .16, 3, seed=630)))) ** .55
    f1, f2, cid = worley((q * V(.42, .52, 1)).reshape(-1, 3), seed=631)
    pl, cid = smooth(0, .18, f2 - f1).reshape(A.shape), cid.reshape(A.shape)
    sc = np.abs(np.sin(A * 13)) ** .5 * smooth(.13, .17, B) * smooth(.30, .22, B)
    lift = smooth(.12, .3, B) * ((wr - .6) * .55 + .35 * pl * cid + .3 * fbm(q * .3, 3, seed=632)) + .40 * sc
    if not hi:
        lift = smooth(.12, .3, B) * .15 + .15 * sc
    rad = rad + lift * np.cos(np.clip(np.abs(A) - .9, 0, .6))
    x, y, z = np.sin(A), np.cos(A) * np.cos(el), np.cos(A) * np.sin(el)
    P = c + rad[..., None] * (x[..., None] * r + y[..., None] * n + z[..., None] * u)
    fl = (side > 0) != upper
    ob = lib.mesh("lid", P.reshape(-1, 3), lib.grid_faces(nu, nv, flip=not fl))
    edge = smooth(.14, .07, B)
    for k, v in dict(stone=.65 * pl * smooth(.2, .4, B), barn=0 * A, mouth=0 * A, edge=edge, crease=np.clip(wr * .8 + .2 * sc, 0, 1), land=0 * A, pale=0 * A,
                     made=0 * A, moss=0 * A).items():
        lib.put(ob, k, v.ravel())
    return ob


def hide_graph(name, land):
    """Eye skin at a larger scale, paler below, weed above; the island's own ground on her back."""
    def over(g):
        stone, barn, mouth, edge, crease, pale, moss = [g.attr(a) for a in ("stone", "barn", "mouth", "edge", "crease", "pale", "moss")]
        n0, n1, n2 = g.noise(.035, 5, .6, .5), g.noise(.22, 6, .62), g.noise(1.4, 6, .65)
        c = g.mix((.030, .040, .046), (.125, .130, .125), (n1 * .9 + n0 * .5 - .2).clamp())
        c = g.mix(c, (.085, .066, .058), n0.step(.5, .72) * .5)
        c = g.mix(c, g.mix((.20, .195, .17), (.34, .32, .27), n1), pale * .7)
        st = g.mix((.075, .072, .064), (.27, .255, .215), (n1 * .7 + n2 * .5 - .1).clamp())
        st = g.mix(st, (.22, .13, .035), g.noise(.16, 5, .7).step(.57, .70) * .5)
        c = g.mix(c, st, stone)
        c = g.mix(c, g.mix((.42, .39, .31), (.25, .22, .17), n2), barn * .85)
        c = g.mix(c, (.02, .015, .012), mouth)
        weed = (moss * .75 + g.up() * .45 + n1 * .55 + n0 * .3).step(1.12, 1.45)
        c = g.mix(c, g.mix((.024, .040, .012), (.10, .115, .035), (n2 * .9 + n1 * .4 - .2).clamp()), weed * .92)
        dark = (1 - crease).max(1 - g.ao(5 if not land else 14, 10)) * (1 - edge * .8)
        c = g.mix(c, (.010, .009, .010), dark.step(.15, 1.0) * .82)
        c = g.mix(c, g.mix((.070, .032, .034), (.15, .085, .078), n1), edge * .9)
        r = (.62 + stone * .2 + barn * .1 + weed * .25 - edge * .35 - n0.step(.45, .62) * .22 + (n2 - .5) * .15).clamp()
        return c, r, n1, n2
    if land:
        def extra(g):
            back.ground_paint(g, 1.0)
            c, r, n1, n2 = over(g)
            m = g.attr("land").step(.3, .6)
            g.color = g.mix(c, g.color, m)
            g.rough = r * (1 - m) + g.rough * m
            g.bump((n1 + n2 * .4) * (1 - m), .5, .7)
        g = nature.rock(name, .35, tide=1.2, green=.8, extra=extra)
        return g
    g = lib.G(name)
    g.color, g.rough, n1, n2 = over(g)
    g.bump(n1 + n2 * .4, .45, .7)
    g.bump(n2 + g.noise(6, 4, .6) * .5, .10, .8)
    g.ao_dist = 9.0
    g.finish()
    return g


def ruins():
    """Halden's station after the sea has been over it."""
    k = Kit()
    back.station(k)
    n1 = len(k.v)
    back.lighthouse(k, *back.LIGHTHOUSE, 25.0)
    n2 = len(k.v)
    back.jetty(k)
    rng = np.random.default_rng(12)
    v, f, p, uv, o = [], [], [], [], 0
    start = np.r_[0, np.cumsum([len(x) for x in k.v])]
    part = np.searchsorted(start, [q[0] for q in k.f], "right") - 1
    c0 = V(*back.TERRACE)
    lh = np.array([*back.LIGHTHOUSE, 25.0])
    for i, x in enumerate(k.v):
        x = x.copy()
        c = x.mean(0)
        size = np.ptp(x, axis=0).max()
        r = rng.random()
        if i < n1 and size < 3 and r < .55 or size >= 3 and i < n1 and r < .20 or i >= n2 and r < .35:
            continue
        if i < n1:
            # racked, sagged, half the roofs in
            tilt = rng.normal(0, .07 if size > 6 else .22, 3)
            M = np.array(Matrix.Rotation(tilt[0], 3, "X") @ Matrix.Rotation(tilt[1], 3, "Y") @ Matrix.Rotation(tilt[2] * .5, 3, "Z"))
            x = (x - c) @ M.T + c
            h = x[:, 2] - c0[2]
            x[:, 2] -= np.clip(h, 0, 40) * (.18 + .30 * (np.sin(c[0] * .4 + c[1] * .23) > .2))
            x[:, 0] += .10 * np.clip(h, 0, 40)
        elif i < n2:
            # the tower broken above the second gallery band, its head lying below
            q = x - lh
            if c[2] - lh[2] > 10.2:
                M = np.array(Matrix.Rotation(math.radians(97), 3, "X") @ Matrix.Rotation(math.radians(12), 3, "Y"))
                x = (q - [0, 0, 10.3]) @ M.T + lh + [3.5, -4.5, 1.0]
            else:
                x = lh + q @ np.array(Matrix.Rotation(math.radians(-4), 3, "Y")).T
        else:
            x = x + rng.normal(0, .25, 3)
        fs = [k.f[j] for j in np.nonzero(part == i)[0]]
        f += [[a - start[i] + o for a in q] for q in fs]
        v.append(x)
        uv.append(k.uv[i])
        p += k.p[start[i]:start[i + 1]]
        o += len(x)
    k.v, k.f, k.uv, k.n = v, f, uv, o
    k.p = [{"window_lit": "window", "lamp": "dark", "render_white": "concrete", "red": "rust", "orange": "rust", "enamel": "concrete"}.get(q, q) for q in p]
    return k.build("levi_ruins")


def fronds():
    """Weed grown long along the jaw, neck folds and shell rim: a beard."""
    rng = np.random.default_rng(21)
    P, F, bone, o = [], [], [], 0

    def add(root, L, w, ph):
        nonlocal o
        n = 8
        s = np.linspace(0, 1, n)
        c = root + np.stack([.05 * L * np.sin(s * 4 + ph) * s, -.10 * L * s ** 1.4 + .04 * L * np.sin(s * 6 + 2 * ph) * s, -L * s], 1)
        a = ph + s * rng.uniform(-1.5, 1.5)
        d = np.stack([np.cos(a), np.sin(a), 0 * a], 1) * w
        ww = smooth(1.02, .7, s) * (.75 + .25 * np.sin(s * 17 + ph))
        P.append(np.stack([c - d * ww[:, None], c + d * ww[:, None]], 1).reshape(-1, 3))
        F.append(lib.grid_faces(n, 2) + o)
        o += 2 * n
    for _ in range(46):                                           # clumps, thickest far back
        x0, y0 = rng.normal(0, 17), 352 - 105 * rng.random() ** .8
        L = rng.uniform(9, 20) * (1.2 - .5 * smooth(300, 350, y0))
        for k in range(5):
            q = np.array([[x0 + rng.normal(0, 1.3), y0 + rng.normal(0, 1.6), -125]], np.float32)
            for _ in range(60):
                q[0, 2] += max(0, float(skull(q)[0])) * .7
            if q[0, 2] < -62:
                add(q[0] + [0, 0, .5], L * rng.uniform(.5, 1.15), rng.uniform(.22, .55), rng.uniform(0, TAU))
    lo = np.vstack(P)
    return lib.mesh("levi_fronds", lo, np.vstack(F))


# ---------------------------------------------------------------- rig
NECK = [150, 172, 194, 216, 238]
BONES = {"root": (None, (0, 0, 0)), "back": ("root", (0, 0, -20))}
for i, y in enumerate(NECK):
    BONES[f"neck{i + 1}"] = ("back" if i == 0 else f"neck{i}", (0, y, -48))
BONES["head"] = ("neck5", (0, 262, -48))
BONES["jaw"] = ("head", (0, 292, -66))
TAIL = [-172, -216, -258, -298, -338, -376]
for i, y in enumerate(TAIL):
    BONES[f"tail{i + 1}"] = ("back" if i == 0 else f"tail{i}", (0, y, [-44, -40, -36, -33, -31, -30][i]))
FJ, RJ = (0, 9, 18), (0, 10)
for s, k in (("r", 1), ("l", -1)):
    for i, j in enumerate(FJ):
        BONES[f"flipper{i + 1}_{s}"] = ("back" if i == 0 else f"flipper{i}_{s}", tuple(FLIP[j] * [k, 1, 1]))
    for i, j in enumerate(RJ):
        BONES[f"paddle{i + 1}_{s}"] = ("back" if i == 0 else f"paddle{i}_{s}", tuple(REAR[j] * [k, 1, 1]))
    BONES[f"fluke_{s}"] = ("tail6", (6 * k, -402, -29))


def chain(y, joints, sign):
    """Weights along a chain: rows of points, columns joint 0 (parent) .. n."""
    n = len(joints)
    W = np.zeros((len(y), n + 1))
    s = [smooth(0, 1, (sign * (y - j)) / 22 + .5) for j in joints]
    prev = np.ones(len(y))
    for i in range(n):
        W[:, i] = prev - np.minimum(prev, s[i])
        prev = np.minimum(prev, s[i])
    W[:, n] = prev
    return W


def weights(p, kind):
    out = {}
    if kind == "head":
        W = chain(p[:, 1], NECK + [260], 1)
        names = ["back"] + [f"neck{i + 1}" for i in range(5)] + ["head"]
        for i, n in enumerate(names):
            out[n] = W[:, i]
        m = mirror(p)
        j = smooth(1.2, -1.2, p[:, 2] - mouth_z(m[:, 0], p[:, 1])) * smooth(292, 308, p[:, 1])
        # throat follows the jaw only a little
        out["jaw"] = out["head"] * j
        out["head"] = out["head"] * (1 - j)
        return out
    m = mirror(p)
    x, y = m[:, 0], p[:, 1]
    W = chain(y, TAIL, -1)
    left = p[:, 0] < 0
    _, tf = limb(m, FLIP, FLIPC * 1.5, FLIPH * 2.4)
    df, _ = limb(m, FLIP, FLIPC * 1.15, FLIPH * 1.5)
    sd = seg_dist(m[:, :2], FLIP[0, :2], FLIP[4, :2])[1]
    fl = smooth(100, 124, x + .10 * (y - 60)) * (y > -110) * smooth(-16, -30, p[:, 2])
    fl = np.where((x > 126) & (y > -112), 1, fl)
    _, tr = limb(m, REAR, REARC * 1.5, REARH * 2.4)
    rr = smooth(76, 102, x) * smooth(-138, -154, y) * smooth(-18, -30, p[:, 2])
    rr = np.where((x > 60) & (y < -186), np.maximum(rr, smooth(60, 80, x)), rr) * (y < -112) * (y > -262) * (x < 170)
    fk = smooth(5, 16, x) * smooth(-384, -396, y)
    body_ = (1 - fl) * (1 - rr)
    out["back"] = W[:, 0] * body_
    for i in range(6):
        out[f"tail{i + 1}"] = W[:, i + 1] * body_ * ((1 - fk) if i == 5 else 1)
    for s, k in (("r", ~left), ("l", left)):
        a = smooth(FJ[1] / 29 - .09, FJ[1] / 29 + .09, tf)
        b = smooth(FJ[2] / 29 - .09, FJ[2] / 29 + .09, tf)
        out[f"flipper1_{s}"] = fl * (1 - a) * k
        out[f"flipper2_{s}"] = fl * (a - np.minimum(a, b)) * k
        out[f"flipper3_{s}"] = fl * np.minimum(a, b) * k
        a = smooth(RJ[1] / 19 - .14, RJ[1] / 19 + .14, tr)
        out[f"paddle1_{s}"] = rr * (1 - a) * k
        out[f"paddle2_{s}"] = rr * a * k
        out[f"fluke_{s}"] = W[:, 6] * fk * body_ * k
    return out


def bind(ob, rig, W):
    n = len(ob.data.vertices)
    names = list(W)
    M = np.stack([W[k] for k in names], 1)
    # four strongest, normalised
    order = np.argsort(-M, 1)[:, 4:]
    np.put_along_axis(M, order, 0, 1)
    M = M / np.maximum(M.sum(1, keepdims=True), 1e-9)
    M = np.round(M * 200) / 200
    for j, k in enumerate(names):
        idx = np.nonzero(M[:, j] > 0)[0]
        if len(idx) == 0:
            continue
        g = ob.vertex_groups.get(k) or ob.vertex_groups.new(name=k)
        for v in np.unique(M[idx, j]):
            g.add(idx[M[idx, j] == v].tolist(), float(v), "REPLACE")
    ob.parent = rig
    ob.modifiers.new("rig", "ARMATURE").object = rig


def armature():
    arm = bpy.data.armatures.new("leviathan_rig")
    rig = bpy.data.objects.new("leviathan_rig", arm)
    bpy.context.scene.collection.objects.link(rig)
    lib.select(rig)
    bpy.ops.object.mode_set(mode="EDIT")
    for n, (par, at) in BONES.items():
        b = arm.edit_bones.new(n)
        b.head, b.tail = at, Vector(at) + Vector((0, 8, 0))
        if par:
            b.parent = arm.edit_bones[par]
    for side, s in ((1, "r"), (-1, "l")):
        r, n, u, c = eye_axes(side)
        for nm in ("eye", "lid_upper", "lid_lower"):
            b = arm.edit_bones.new(f"{nm}_{s}")
            b.head, b.tail = Vector(c), Vector(c + n * (8 if nm == "eye" else 5))
            b.align_roll(Vector(u))
            b.parent = arm.edit_bones["head"]
    bpy.ops.object.mode_set(mode="OBJECT")
    for b in rig.pose.bones:
        b.rotation_mode = "QUATERNION"
    return rig


CHAIN = ["neck1", "neck2", "neck3", "neck4", "neck5", "head"]


def qmul(q, r):
    w, x, y, z = q
    W, X, Y, Z = r
    return (w * W - x * X - y * Y - z * Z, w * X + x * W + y * Z - z * Y, w * Y - x * Z + y * W + z * X, w * Z + x * Y - y * X + z * W)


def euler_q(rx, ry, rz):
    """Quaternion for yaw Z, then pitch X, then roll Y, arrays in degrees."""
    a, b, c = [np.radians(v) / 2 for v in (rx, ry, rz)]
    o = 0 * a
    return qmul(qmul((np.cos(c), o, o, np.sin(c)), (np.cos(a), np.sin(a), o, o)), (np.cos(b), o, np.sin(b), o))


S = lambda t, a, b: smooth(a, b, t)


def raised(k, t, ph=0.0):
    """Fully risen pose scaled by k (0..1): returns {bone: (rx, ry, rz, loc)}."""
    b = 1 + .035 * np.sin(t * TAU / 7 + ph)
    P = {}
    pitch = [11, 15, 14, 10, 3]
    for i, a in enumerate(pitch):
        P[f"neck{i + 1}"] = [a * k * b, 0 * t, 0 * t, (0, 9.5 * k, 0)]
    P["head"] = [-53 * k * b, 0 * t, 0 * t, (0, 4 * k, 0)]
    P["back"] = [2.6 * k, 0 * t, 0 * t, (0, 0, 0)]
    return P


def swim(P, t, amp=1.0, w=TAU / 12):
    for s, k in (("r", 1), ("l", -1)):
        P.setdefault(f"flipper1_{s}", [0 * t, 0 * t, 0 * t, (0, 0, 0)])
        P[f"flipper1_{s}"][1] = P[f"flipper1_{s}"][1] + k * amp * 2.2 * np.sin(w * t)
        P[f"flipper2_{s}"] = [0 * t, k * amp * 2.6 * np.sin(w * t - .8), 0 * t, (0, 0, 0)]
        P[f"flipper3_{s}"] = [0 * t, k * amp * 3.0 * np.sin(w * t - 1.6), 0 * t, (0, 0, 0)]
        P[f"paddle1_{s}"] = [0 * t, k * amp * 2.0 * np.sin(w * t + 1), 0 * t, (0, 0, 0)]
    for i in range(6):
        P.setdefault(f"tail{i + 1}", [amp * .9 * np.sin(w * t - .5 * i), 0 * t, amp * .7 * np.sin(w * t - .6 * i + 1), (0, 0, 0)])
    return P


def lids(P, up, t, gaze=(0, 0)):
    """up 0 shut .. 1 open."""
    for s, k in (("r", 1), ("l", -1)):
        P[f"lid_upper_{s}"] = [33 * up, 0 * t, 0 * t, (0, 0, 0)]
        P[f"lid_lower_{s}"] = [-15 * up, 0 * t, 0 * t, (0, 0, 0)]
        P[f"eye_{s}"] = [gaze[1] + 0 * t, 0 * t, gaze[0] + 0 * t, (0, 0, 0)]
    return P


def clip(rig, name, L, fn):
    t = np.arange(int(round(L * lib.FPS)) + 1) / lib.FPS
    P = fn(t)
    cur, tot, par = {}, np.zeros((3, len(t))), None
    P = {k: P[k] for k in CHAIN + [k for k in P if k not in CHAIN]}
    for b, (rx, ry, rz, loc) in P.items():
        q = euler_q(rx + 0 * t, ry + 0 * t, rz + 0 * t)
        if b in CHAIN:
            tot += np.stack([rx + 0 * t, ry + 0 * t, rz + 0 * t])
            w = euler_q(*tot)
            q = qmul((par[0], -par[1], -par[2], -par[3]), w) if par else w
            par = w
        for i in range(4):
            cur[(f'pose.bones["{b}"].rotation_quaternion', i)] = (lambda v: (lambda _: v))(q[i])
        for i in range(3):
            cur[(f'pose.bones["{b}"].location', i)] = (lambda v: (lambda _: v))(np.broadcast_to(loc[i], t.shape))
    lib.track(rig, name, cur, L)


def animate(rig):
    def sleep(t):
        w = TAU / 12
        P = {"root": [0 * t, .25 * np.sin(w * t), 0 * t, (0, 0, .55 * np.sin(w * t))]}
        for i in range(5):
            P[f"neck{i + 1}"] = [.35 * np.sin(w * t - .3 * i), 0 * t, 0 * t, (0, 0, 0)]
        P["head"] = [-.9 * np.sin(w * t - .9), 0 * t, 0 * t, (0, 0, 0)]
        return lids(swim(P, t), 0 * t, t)
    clip(rig, "sleep", 12.0, sleep)

    def rise(t):
        k = S(t, 1.0, 11.5) ** 1.15 + .035 * np.exp(-((t - 11.6) / 1.1) ** 2)
        P = raised(k, t * S(t, 10, 13) + 0, 0)
        # neck leads, head hangs, then lifts as the water leaves it
        lag = S(t, 1.0, 9.0) - S(t, 3.0, 12.0)
        P["head"][0] = P["head"][0] - 24 * lag
        P["head"][1] = 3 * np.sin(t * .9) * S(t, 3, 6) * S(t, 13, 9)
        P["root"] = [0 * t, 0 * t, 0 * t, (0, 0, 2.5 * k - 2.0 * np.exp(-((t - 2.5) / 1.4) ** 2))]
        P["jaw"] = [-5 * np.exp(-((t - 11.4) / 1.2) ** 2), 0 * t, 0 * t, (0, 0, 0)]
        for s, q in (("r", 1), ("l", -1)):
            P[f"flipper1_{s}"] = [0 * t, q * (12 * S(t, 1, 4) * S(t, 9, 5)), 0 * t, (0, 0, 0)]
        op = .55 * S(t, 7.2, 9.2) + .42 * S(t, 10.2, 12.2)
        return lids(swim(P, t), op, t, (0, 0))
    clip(rig, "raise_head", 15.0, rise)

    def look(t):
        k = 1 + 0 * t
        P = raised(k, t * 0)
        y = -(S(t, .6, 5.6)) * S(t, 12.8, 9.2)                       # turns to starboard and back
        for i, a in enumerate((10, 12, 13, 13, 12)):
            P[f"neck{i + 1}"][2] = a * y
            P[f"neck{i + 1}"][0] = P[f"neck{i + 1}"][0] * (1 + .10 * y)
        P["head"][2] = 20 * y * S(t, .2, 6.2)
        P["head"][0] = P["head"][0] + 1 * -y
        P["head"][1] = -7 * -y * S(t, 3.5, 6.5) * S(t, 9.6, 8.2)
        P["root"] = [0 * t, 1.6 * -y, 0 * t, (0, 0, 2.5 + .5 * np.sin(t * TAU / 6.5))]
        bl = 1 - .97 * (S(t, 6.9, 7.6) * S(t, 8.7, 7.8))
        return lids(swim(P, t), (.97 - .10 * S(t, 6, 6.8) * S(t, 10, 9)) * bl, t, (0, -6 * S(t, 5, 6) * S(t, 9.4, 8.6)))
    clip(rig, "look_back", 13.0, look)

    def dive(t):
        k = (1 + .06 * np.exp(-((t - 1.2) / .8) ** 2)) * S(t, 6.0, 1.6)
        P = raised(k, t * 0)
        nose = S(t, 2.0, 6.0)
        for i in range(5):
            P[f"neck{i + 1}"][0] = P[f"neck{i + 1}"][0] - 11 * nose * S(t, 14, 9)
        P["head"][0] = P["head"][0] - 14 * nose * S(t, 13, 8)
        a = S(t, 2.6, 9.6)
        P["root"] = [-41 * a + 12 * S(t, 10.5, 15.5), 0 * t, 0 * t, (0, 45 * S(t, 2, 9) + 150 * S(t, 6, 16), 2.5 * S(t, 2, 0) - 58 * S(t, 2.5, 9) - 225 * S(t, 5.5, 16.5))]
        # the stock arches over like a wheel, then straightens and lifts the flukes last
        for i, v in enumerate((5, 9, 12, 12, 9, 4)):
            P[f"tail{i + 1}"] = [v * S(t, 3 + .3 * i, 7 + .3 * i) * S(t, 12.2 + .2 * i, 8.2 + .3 * i) - 3 * S(t, 9 + .3 * i, 12), 0 * t, 0 * t, (0, 0, 0)]
        for s, q in (("r", 1), ("l", -1)):
            P[f"flipper1_{s}"] = [-8 * S(t, 2, 5), q * (12 * S(t, 1.5, 5) + 16 * S(t, 5, 10)), q * -26 * S(t, 5, 10), (0, 0, 0)]
            P[f"flipper2_{s}"] = [0 * t, q * (8 * S(t, 2.4, 6) + 8 * S(t, 6, 10)), 0 * t, (0, 0, 0)]
            P[f"flipper3_{s}"] = [0 * t, q * (8 * S(t, 3, 7) + 8 * S(t, 6.6, 10.6)), 0 * t, (0, 0, 0)]
            P[f"fluke_{s}"] = [0 * t, q * (14 * S(t, 8, 10) * S(t, 13, 11)), 0 * t, (0, 0, 0)]
        return lids(P, .97 * S(t, 4.4, 2.2), t)
    clip(rig, "dive", 15.0, dive)


# ---------------------------------------------------------------- assembly
def eyeball_texture():
    """Front projection of the real Eye: iris from eye.glb, sclera round it."""
    n = 256 if quick else 1024
    src = os.path.join(lib.OUT, "eye.glb")
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=src)
    im = {k: lib.pixels(next(i for i in bpy.data.images if i.name.startswith(k))) for k in ("eye_iris_color", "eye_iris_emit")}
    for o in set(bpy.data.objects) - before:
        bpy.data.objects.remove(o)
    for x in (bpy.data.actions, bpy.data.armatures):
        for a in list(x):
            x.remove(a)
    z, x = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n), indexing="ij")
    r = np.hypot(x, z)
    out = {}
    for k, a in im.items():
        s = a.shape[0]
        f = 12 / 6.6 * .485
        i, j = np.clip(((.5 + z * f) * s).astype(int), 0, s - 1), np.clip(((.5 + x * f) * s).astype(int), 0, s - 1)
        c = a[i, j, :3] * (r < .545)[..., None]
        if "color" in k:
            p = np.stack([x * 3, z * 3, 0 * x], -1)
            sc = np.array([.30, .25, .20]) * (1 + .5 * fbm(p * 1.5, 4, seed=640))[..., None] * smooth(1.05, .6, r)[..., None]
            c = np.where((r < .545)[..., None], c, sc * smooth(.545, .59, r)[..., None])
        q = bpy.data.images.new("levi_" + k[4:], n, n, alpha=False)
        px = np.ones((n, n, 4), np.float32)
        px[..., :3] = c
        lib.set_pixels(q, px)
        q.pack()
        out[k.split("_")[-1]] = q
    return out


def eyeball(side):
    r, n, u, c = eye_axes(side)
    a, b = np.meshgrid(np.linspace(0, TAU, 28, endpoint=False), np.linspace(0, 1.75, 13), indexing="ij")
    L = np.stack([np.sin(b) * np.cos(a), np.cos(b), np.sin(b) * np.sin(a)], -1).reshape(-1, 3)
    bulge = 1 + .035 * smooth(.62, .1, b.ravel())
    P = c + ER * bulge[:, None] * (L[:, :1] * r + L[:, 1:2] * n + L[:, 2:] * u)
    q = np.minimum(b.ravel() / (TAU / 4), 1)
    q = np.sin(np.minimum(b.ravel(), TAU / 4))
    uv = np.stack([.5 + .5 * q * np.cos(a.ravel()), .5 + .5 * q * np.sin(a.ravel())], 1)
    ob = lib.mesh("eyeball", P, lib.grid_faces(28, 13, True), uv=uv)
    if ((lib.vnormals(ob) * (P - c)).sum(1)).mean() < 0:
        ob.data.flip_normals()
    return ob


# for whoever stages her; Godot axes, metres, seconds into the clip
META = {
    "scale": 1.0, "waterline": 0.0, "facing": "-Z", "origin": "amidships at sea level, same frame as island.glb",
    "bounds_asleep": {"min": [-259, -125, -385], "max": [258, 67, 480]}, "head_bone": "head", "eye_bones": ["eye_l", "eye_r"], "jaw_bone": "jaw",
    "back_bone": "back", "clips_move_her": True, "nellie_at": [300, 0, -40],
    "sleep": {"length": 12.0, "loop": True},
    "raise_head": {"from": "sleep", "breaks_water": 4.0, "eyes_open": [7.2, 12.2], "settled": 12.5, "length": 15.0, "loop": False},
    "look_back": {"from": "raise_head", "turn": [0.6, 5.6], "gaze": [5.6, 9.2], "blink": [6.9, 8.7], "side": "starboard", "length": 13.0, "loop": False},
    "dive": {"from": "raise_head", "head_under": 4.5, "back_under": 9.0, "flukes_up": [9.5, 13.0], "gone": 15.0, "length": 15.0, "loop": False},
}


def main():
    lib.reset()
    if "shape" in lib.args():
        body_hi = lib.voxel_mesh(body, (-268, -480, -98), (268, 206, 66), 3.0, "levi_body", cull=1.6)
        head_hi = lib.voxel_mesh(skull, (-72, 130, -118), (72, 392, 14), .9, "levi_head", cull=1.6)
        for side in (1, -1):
            for up in (True, False):
                lid_shell(side, up, True)
            eyeball(side)
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(lib.CACHE, "levi_shape.blend"))
        return
    bh = lib.voxel_mesh(body, (-268, -480, -98), (268, 206, 66), 2.4 if quick else .85, "body_hi", cull=1.6)
    lib.keep_largest(bh)
    paint(bh, "body")
    bl = lib.decimate(lib.copy(bh, "body_low"), 38000)
    hh = lib.voxel_mesh(skull, (-72, 122, -118), (72, 392, 14), .9 if quick else .36, "head_hi", cull=1.6)
    lib.keep_largest(hh)
    paint(hh, "head")
    hl = lib.decimate(lib.copy(hh, "levi_head"), 27000)
    nh = len(hl.data.vertices)
    lh, ll, tags = [], [], []
    for side, s in ((1, "r"), (-1, "l")):
        for up in (True, False):
            lh.append(lid_shell(side, up, True))
            o = lid_shell(side, up, False)
            ll.append(o)
            tags.append((f"lid_{'upper' if up else 'lower'}_{s}", len(o.data.vertices)))
    W = weights(lib.co(hl), "head")
    hl = lib.join([hl] + ll, "levi_head")
    n = len(hl.data.vertices)
    W = {k: np.r_[v, np.zeros(n - nh)] for k, v in W.items()}
    at = nh
    for name, c in tags:
        W[name] = np.zeros(n)
        W[name][at:at + c] = 1
        at += c
    lib.chart_uv(hl, [(0, .2, 1), (0, .1, -1), (1, .25, 0), (-1, .25, 0), (0, 1, 0), (0, -1, 0)], rounds=30)
    # her back and her hide each get a map of their own; the join runs under water
    g = hide_graph("levi_body", True)
    lib.use(bh, g.mat)
    c = np.empty(len(bl.data.polygons) * 3, np.float32)
    bl.data.polygons.foreach_get("center", c)
    c = c.reshape(-1, 3)
    land = (c[:, 2] > -13) & (np.hypot(c[:, 0] / 118, c[:, 1] / 178) < 1)
    bl.hide_render = True                                   # or it shadows the high mesh in every occlusion ray
    skin, WB = [], []
    for name, keep in (("levi_back", land), ("levi_body", ~land)):
        o = lib.copy(bl, name)
        o.hide_render = False
        lib.drop_faces(o, keep)
        lib.chart_uv(o, [(0, 0, 1), (0, 0, -1), (1, 0, .1), (-1, 0, .1), (0, 1, .1), (0, -1, .1)], rounds=30)
        im = lib.bake(name, o, [g], bh, 2048, cage=4.5, samples=dict(orm=8))
        lib.use(o, lib.pbr(name, im))
        o.hide_render = True
        skin.append(o)
        WB.append(weights(lib.co(o), "body"))
    bpy.data.objects.remove(bl)                             # hides stay hidden for the head: the neck will leave the shell
    bpy.data.objects.remove(bh)
    g = hide_graph("levi_head", False)
    for o in [hh] + lh:
        lib.use(o, g.mat)
    im = lib.bake("levi_head", hl, [g], [hh] + lh, 4096, cage=1.7, samples=dict(orm=6, color=2, normal=2))
    lib.use(hl, lib.pbr("levi_head", im))
    for o in [hh] + lh:
        bpy.data.objects.remove(o)
    for o in skin:
        o.hide_render = False
    et = eyeball_texture()
    em = lib.pbr("levi_eye", et, rough=.06, emit_strength=1.2)
    eyes = [eyeball(1), eyeball(-1)]
    for o, s in zip(eyes, "rl"):
        o.name = f"levi_eye_{s}"
        lib.use(o, em)
    ru = ruins()
    lib.log("ruins", lib.tris(ru))
    lib.unwrap(ru, 60, .002)
    g = weathered("ruins", texel=.5, chip=.08, grime=1.4)
    lib.use(ru, g.mat)
    lib.use(ru, lib.pbr("levi_ruins", lib.bake("levi_ruins", ru, [g], None, 1024)))
    fr = fronds()
    lib.use(fr, lib.pbr("levi_fronds", color=(.040, .036, .014), rough=.45, double=True))
    rig = armature()
    for o, w in zip(skin, WB):
        bind(o, rig, w)
    bind(hl, rig, W)
    for o, s in zip(eyes, "rl"):
        bind(o, rig, {f"eye_{s}": np.ones(len(o.data.vertices))})
    bind(ru, rig, {"back": np.ones(len(ru.data.vertices))})
    p = lib.co(fr)
    bind(fr, rig, {"jaw": smooth(292, 308, p[:, 1]), "head": 1 - smooth(292, 308, p[:, 1])})
    animate(rig)
    root = lib.empty("leviathan")
    rig.parent = root
    lib.empty("nellie_at", (300, 40, 0), root)
    e = lib.empty("blowhole", (0, 316, -11))
    e.parent, e.parent_type, e.parent_bone = rig, "BONE", "head"
    e.matrix_world = Matrix.Translation((0, 316, -11))
    lib.export("leviathan")
    with open(os.path.join(lib.OUT, "leviathan.json"), "w") as f:
        json.dump(META, f, indent="\t")
        f.write("\n")


if __name__ == "__main__":
    main()
