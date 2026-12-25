"""The heart, 40 m from apex to the cut vessels. Origin at the apex, front towards +Y.
Two great arches, two atria, two ventricles, thin windows in the muscle and an inner
lining with valves behind them. Beats by shape keys: swell, atria, ventricle, vessels."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import G, TAU, fbm, gauss, mix, norm, ridged, seg_dist, smax, smin, smooth, spline, worley

quick = "quick" in lib.args()
V = lambda *a: np.array(a, np.float32)
LV = (V(3.2, .3, 5.2), 4.3, V(2.8, -1.2, 18.8), 9.2)
RV = (V(-1.2, 2.6, 8.6), 3.6, V(-5.6, 2.4, 18.8), 7.4)
RA, LA = V(-9.6, -.6, 25.2), V(5.6, -4.6, 26.2)
BORE = V(-6.9, 8.4, 12.6)                 # where the drill goes in
BDIR = norm(V(.62, -.66, .42))            # and which way

ARCH_L = spline([(1.6, 0, 22), (1.2, .8, 28), (2.0, 1.2, 33), (5.6, .2, 36.2), (9.8, -3.2, 35.4), (12.2, -7.4, 33.4), (13.4, -11.6, 31.4), (14.2, -18, 30.4)], 44)
ARCH_R = spline([(-1.8, -.6, 22), (-2.6, -.4, 28), (-4.2, -.6, 32.6), (-8.2, -2.2, 34.8), (-12.2, -5.4, 33.4), (-14, -10.5, 31), (-14.8, -18, 29.6)], 40)
CAVB = spline([(-9.4, -2.8, 24), (-9.8, -6.6, 19), (-9.4, -10.5, 14.6), (-9.0, -18, 12.0)], 24)
PULM = spline([(-3.6, 5.6, 21.5), (-2.6, 6.4, 26), (.4, 5.6, 30.2), (3.6, 4.2, 34), (5.6, 3.4, 40.5)], 24)
CAVA = spline([(-9.6, 1.0, 26), (-9.4, 1.8, 31), (-8.4, 2.0, 36), (-7.8, 2.2, 40.5)], 18)
NECK = [spline([(3.8, .9, 34.5), (3.6, .2, 38), (3.2, -.4, 40.5)], 10), spline([(8.4, -1.6, 35.2), (9.2, -2.0, 38), (9.8, -2.4, 40.5)], 10),
        spline([(-7.0, -1.6, 34), (-6.4, -2.4, 37.5), (-6.0, -3.0, 40.5)], 10)]
TUBES = [(ARCH_L, 2.75, 2.0), (ARCH_R, 2.45, 1.8), (PULM, 2.7, 1.9), (CAVA, 2.2, 2.0), (NECK[0], 1.2, 1.1), (NECK[1], 1.15, 1.0), (NECK[2], 1.25, 1.1), (CAVB, 2.5, 2.1)]
BACK = -16.0                              # the plane the hind vessels are cut at
WINDOWS = [(V(9.4, 5.2, 14.8), V(4.6, 4.8, 6.4)), (V(-8.6, 8.0, 19.4), V(4.8, 4.2, 4.0)), (V(3.6, 5.4, 5.6), V(3.2, 3.2, 3.0)),
           (V(4.4, -10, 14.5), V(5.0, 4.2, 5.4)), (V(-13.8, 2.6, 26), V(3.2, 3.6, 3.2)), (V(11.4, -4.4, 26), V(3.2, 3.4, 3.0))]


def cone(p, c):
    a, ra, b, rb = c
    d, t = seg_dist(p, a, b)
    return d - mix(ra, rb, t ** .8)


def tube(p, path, r0, r1, step=1):
    """Distance to a tapered tube along a polyline."""
    best = np.full(len(p), 99.0, np.float32)
    lo, hi = path.min(0) - r0 - 3, path.max(0) + r0 + 3
    m = ((p > lo) & (p < hi)).all(1)
    if not m.any():
        return best
    q, out = p[m], best[m]
    n = len(path) - 1
    for i in range(0, n, 1):
        d, t = seg_dist(q, path[i], path[i + 1])
        r = mix(r0, r1, (i + t) / n)
        out = np.minimum(out, d - r)
    best[m] = out
    return best


def body(p):
    """Smooth outside form."""
    d = smin(cone(p, LV), cone(p, RV), 1.5)
    # outflow cone leaning over the front
    d = smin(d, cone(p, (V(-5.2, 5.2, 15.5), 4.0, V(-3.4, 5.6, 22.6), 3.0)), 1.6)
    ra = np.linalg.norm((p - RA) * [1, 1.05, .92], axis=1) - 5.7
    la = np.linalg.norm((p - LA) * [.95, 1.1, 1.05], axis=1) - 5.9
    # auricles: ruffled ears that fold forwards over the root
    er = smin(cone(p, (V(-11.5, 2.2, 26.5), 3.3, V(-7.2, 7.0, 25.4), 1.7)), ra, 1.4)
    el = smin(cone(p, (V(9.8, -1.6, 26.0), 3.2, V(7.2, 5.6, 24.4), 1.6)), la, 1.4)
    fr = .38 * np.sin(p[:, 0] * 2.3 + 1.3 * np.sin(p[:, 2] * 1.1)) * smooth(.5, 4.5, p[:, 1]) * smooth(22, 24, p[:, 2])
    d = smin(d, smin(er, el, .5) + fr, .75)
    # the groove between atria and ventricles
    d = d + .55 * np.exp(-((p[:, 2] - 21.8 - .10 * p[:, 0]) / .75) ** 2) * smooth(6, 9, np.hypot(p[:, 0], p[:, 1]))
    for path, a, b in TUBES:
        d = smin(d, tube(p, path, a, b), .8)
    for y0, x1, z in ((-8, 1.5, 28), (-8, 9.5, 28.2), (-9, 2.2, 24.6), (-9, 9.0, 24.4)):      # pulmonary veins
        d = smin(d, cone(p, (V(5.5 + (x1 - 5.5) * .3, y0 * .7, z), 1.5, V(x1, y0 - 10.0, z + .8), 1.25)), .7)
    return d


def grad(f, p, e=.08):
    g = np.stack([f(p + e * np.eye(3, dtype=np.float32)[k]) - f(p - e * np.eye(3, dtype=np.float32)[k]) for k in range(3)], 1)
    return norm(g)


def project(p, f=body, n=5):
    p = np.asarray(p, np.float32).copy()
    for _ in range(n):
        p -= grad(f, p) * f(p)[:, None] * .9
    return p


def window(p):
    w = np.zeros(len(p))
    n = fbm(p * .34, 4, seed=401)
    for c, r in WINDOWS:
        w = np.maximum(w, smooth(1.02, .70, np.linalg.norm((p - c) / r, axis=1) + .50 * n + .08 * np.sin(p[:, 2] * 1.7 + 6 * n)))
    return w * smooth(3.0, 4.2, np.linalg.norm(p - BORE, axis=1))


def bore_frame(p):
    q = p - BORE
    t = q @ BDIR
    return t, np.linalg.norm(q - t[:, None] * BDIR, axis=1)


def outside(p):
    d = body(p)
    # open ends of the vessels
    for path, a, b in TUBES:
        c = path[-7:] if len(path) > 12 else path[-4:]
        d = smax(d, -(tube(p, c, b * .74, b * .74)), .15)
    d = smax(d, p[:, 2] - 40.0, .12)
    for y0, x1, z in ((-8, 1.5, 28), (-8, 9.5, 28.2), (-9, 2.2, 24.6), (-9, 9.0, 24.4)):
        d = smax(d, -(seg_dist(p, V(x1, -14, z + .8), V(x1, -19, z + .8))[0] - .95), .15)
    d = smax(d, BACK - p[:, 1], .12)
    # the wound: a torn, swollen mouth round the bore
    t, r = bore_frame(p)
    ang = fbm(p * .9, 3, seed=402)
    d = d - .75 * np.exp(-((r - 2.0 - .5 * ang) / .75) ** 2) * smooth(5, 1, np.abs(t))
    d = smax(d, -np.maximum(r - 1.05 - .16 * ang, np.maximum(t - 6.5, -t - 4)), .25)
    return d


# ---------------------------------------------------------------- vessels on the surface
def grow(rng):
    """Coronary trees as lists of (points, radii, depth)."""
    out = []

    def smoothline(pts, n):
        return project(spline(pts, n), n=6)
    roots = [([(-.6, 9.5, 22.6), (-.2, 9.6, 17.5), (1.2, 8.6, 11.5), (3.0, 5.0, 5.0), (3.6, 1.2, 1.4)], .62),
             ([(-3, 9, 22.4), (-9.5, 8.0, 21.2), (-13, 2, 20.6), (-10.5, -6.0, 19.0), (-3.4, -8.8, 14.2), (1.0, -6, 6.6), (2.6, -2.5, 2.2)], .58),
             ([(.8, 9.2, 22.6), (7.6, 7.6, 21.6), (12, 1.5, 20.8), (11.2, -6.5, 18.6), (6.8, -9.5, 11.5), (4.6, -5, 4.4)], .56)]
    queue = []
    for pts, r in roots:
        n = 70
        P = smoothline(pts, n)
        rad = r * (1 - .72 * np.linspace(0, 1, n) ** 1.2)
        out.append((P, rad, 0))
        for k in range(6, n - 8, 5):
            queue.append((P, rad, k, 1, 1 if (k // 5) % 2 else -1))
    while queue:
        P, rad, k, depth, side = queue.pop(0)
        t = norm((P[k + 1] - P[k - 1])[None])[0]
        n = grad(body, P[k:k + 1])[0]
        d = norm((t * .75 + side * np.cross(n, t) * rng.uniform(.6, 1.1))[None])[0]
        L = int(rng.uniform(13, 24) if depth == 1 else rng.uniform(7, 13))
        h = .52 if depth == 1 else .42
        q, pts = P[k].copy(), [P[k].copy()]
        for i in range(L):
            n = grad(body, q[None])[0]
            w = fbm((q * .45)[None] + 31 * depth, 2, seed=410)[0]
            d = d + .42 * w * np.cross(n, d) + np.array([0, 0, -.10])
            d = norm((d - n * (d @ n))[None])[0]
            q = project((q + d * h)[None], n=2)[0]
            pts.append(q.copy())
        r0 = rad[k] * rng.uniform(.5, .66)
        r_ = r0 * (1 - .7 * np.linspace(0, 1, L + 1))
        out.append((np.array(pts), r_, depth))
        if depth < 3:
            for j in range(3, L - 3, 4 if depth == 1 else 3):
                queue.append((np.array(pts), r_, j, depth + 1, 1 if j % 2 else -1))
    return out


# ---------------------------------------------------------------- the beat
def beat_keys(p):
    """Displacements for each key at points p."""
    p = np.asarray(p, float)
    z = p[:, 2]
    ax = np.stack([mix(3.0, -.6, np.clip((z - 3) / 18, 0, 1)), mix(1, .8, np.clip((z - 3) / 18, 0, 1)), z], 1)
    r = p - ax
    vent = smooth(24.5, 19, z)
    low = smooth(0, 6, z)
    # ventricles: wring, narrow, shorten towards the base
    a = math.radians(11) * vent * smooth(22, 3, z)
    ca, sa = np.cos(a), np.sin(a)
    rot = np.stack([r[:, 0] * ca - r[:, 1] * sa, r[:, 0] * sa + r[:, 1] * ca, 0 * z], 1)
    waist = .165 + .06 * np.exp(-((z - 13) / 5) ** 2)
    v = rot * (1 - waist * vent)[:, None] - r
    v[:, 2] += 2.6 * smooth(20, 0, z) - 1.1 * np.exp(-((z - 22) / 3.5) ** 2)
    v += .30 * vent[:, None] * norm(r) * (ridged(p * .22, 3, seed=420) - .55)[:, None]
    # atria close first
    at = np.zeros_like(p)
    for c, s in ((RA, 7.5), (LA, 7.5)):
        q = p - c
        w = smooth(s + 1.5, s - 3.5, np.linalg.norm(q * [1, 1, .95], axis=1)) * smooth(20.5, 23, z)
        at -= q * (.19 * w)[:, None]
    at[:, 2] -= .5 * smooth(20, 24, z) * smooth(33, 27, z)
    # filling: everything rounds out and settles
    s = r * (.065 * vent * low)[:, None]
    s[:, 2] -= .55 * smooth(24, 4, z)
    for c in (RA, LA):
        q = p - c
        s += q * (.05 * smooth(9, 4, np.linalg.norm(q, axis=1)))[:, None]
    # arches take the stroke
    ve = np.zeros_like(p)
    for path, a_, b_ in TUBES[:4]:
        P = np.asarray(path)
        i = np.argmin(((p[:, None] - P[None]) ** 2).sum(-1), 1)
        q = p - P[i]
        dist = np.linalg.norm(q, axis=1)
        w = smooth(a_ * 1.7, a_ * .9, dist) * smooth(23, 26, z)
        ve += norm(q) * (.42 * w)[:, None]
    ve[:, 2] += .35 * smooth(26, 36, z) * smooth(40, 38, z)
    # the cut ends are built in to the ceiling and must not move
    pin = (smooth(39.8, 35, z) * smooth(-15.8, -11.5, p[:, 1]))[:, None]
    return {"swell": s * pin, "atria": at * pin, "ventricle": v * pin, "vessels": ve * pin}


def pulse(t, a, up, down):
    """Fast squeeze starting at a, eased release."""
    x = t - a
    return np.where(x < 0, 0, np.where(x < up, smooth(0, up, x), np.exp(-np.maximum(x - up, 0) / down) * smooth(up + down * 6, up + down * 2.5, x)))


def clips(obs):
    names = ("swell", "atria", "ventricle", "vessels")
    rng = np.random.default_rng(6)

    def beat(t, k=1.0, d=0.0):
        """One double contraction starting at d; returns the four weights."""
        t = t - d
        at = pulse(t, .20, .28, .22) + .55 * pulse(t, 1.55, .22, .25)
        ve = pulse(t, .62, .24, .34) + .84 * pulse(t, 1.86, .22, .46)
        va = pulse(t, .80, .30, .55) + .8 * pulse(t, 2.04, .28, .75)
        rec = .75 * smooth(2.5, 3.6, t) * np.exp(-np.maximum(t - 3.6, 0) / 1.1) * np.cos(np.maximum(t - 3.6, 0) * 2.6)
        sw = .55 * smooth(.0, .3, t) * smooth(.75, .55, t) + rec
        return np.stack([sw, at, ve, va]) * k

    def put(name, L, fn):
        t = np.arange(int(round(L * lib.FPS)) + 1) / lib.FPS
        w = fn(t)
        for ob in obs:
            K = {f'key_blocks["{n}"].value': (lambda v: (lambda _: v))(w[i]) for i, n in enumerate(names)}
            lib.track(ob.data.shape_keys, name, K, L)
    fade = lambda t, L: smooth(L, L - .6, t)
    put("beat", 9.0, lambda t: beat(t) * fade(t, 9.0))

    def weak(t):
        w = beat(t * 1.0, .30)
        w[2] = .30 * pulse(t, .72, .42, .5) + .10 * pulse(t, 2.3, .3, .5)
        f = .035 * np.sin(t * 23 + 2 * np.sin(t * 5)) * smooth(2.2, 3.0, t) * smooth(6.5, 4.5, t)
        w[2] = w[2] + f + .02
        w[1] = w[1] * .8 + np.abs(f)
        return w * fade(t, 9.0) * smooth(-.01, .05, t)
    put("beat_weak", 9.0, weak)
    put("still", 6.0, lambda t: np.stack([-.55 + .02 * np.cos(t * TAU / 6), 0 * t, 0 * t, -.35 + 0 * t]))

    def restart(t):
        base = np.stack([-.55 * smooth(10.0, 8.8, t), 0 * t, 0 * t, -.35 * smooth(10.0, 8.8, t)])
        # first a shiver, then a catch, then the stroke
        fib = (.045 * np.sin(t * 31 + 3 * np.sin(t * 7)) + .03 * np.sin(t * 47)) * smooth(2.0, 3.2, t) * smooth(6.6, 5.6, t)
        w = base
        w[2] = w[2] + np.abs(fib) + .22 * pulse(t, 4.0, .2, .3) + .42 * pulse(t, 6.4, .30, .5)
        w[1] = w[1] + .3 * np.abs(fib) + .35 * pulse(t, 6.0, .3, .3)
        w[3] = w[3] + .30 * pulse(t, 6.6, .3, .6)
        w = w + beat(t, 1.12, 9.0) * smooth(14.0, 13.3, t)
        return w
    put("restart", 14.0, restart)


# ---------------------------------------------------------------- surface
def tissue():
    g = G("heart")
    fat, scar, win, sv, fib, raw, film = [g.attr(a) for a in ("fat", "scar", "win", "smallvein", "fibre", "raw", "film")]
    n0, n1, n2 = g.noise(.16, 5, .6, .5), g.noise(.9, 6, .62), g.noise(5.5, 5, .65)
    c = g.mix((.075, .010, .012), (.25, .034, .028), (fib * .75 + n0 * .5 - .2).clamp())
    c = g.mix(c, (.10, .020, .045), n0.step(.5, .72) * .6)                                   # venous purple
    c = g.mix(c, (.42, .23, .19), film * (n1 * .7 + fib * .5).step(.40, .95) * .38)           # fascia
    fc = g.mix((.36, .19, .10), (.55, .40, .26), g.voro(2.6).step(.65, .1) * .7 + n2 * .3)
    c = g.mix(c, fc, fat * (.6 + n1 * .5).min(1))
    v = g.mix((.13, .008, .020), (.05, .02, .075), n0.step(.4, .6))
    c = g.mix(c, v, sv * .85)
    sc = g.mix((.46, .30, .26), (.64, .50, .43), n2)
    sc = g.mix(sc, (.30, .07, .07), g.voro(1.4, "DISTANCE_TO_EDGE").step(.06, .0) * .7)
    c = g.mix(c, sc, scar * .85)
    c = g.mix(c, g.mix((.10, .006, .006), (.02, .004, .006), n1), raw)
    # thin windows: amber membrane, vessels crossing it as shadows
    cap = g.voro(1.1, "DISTANCE_TO_EDGE", v=g.scale(g.pos(), (1, 1, .8))).step(.07, .01)
    cap2 = g.voro(2.9, "DISTANCE_TO_EDGE").step(.07, .01)
    vs = (cap * .9).max(cap2 * .5).max(sv).max(fib.step(.62, .9) * .8)
    wc = g.mix(g.mix((.30, .060, .030), (.42, .15, .065), n1), (.085, .008, .010), vs)
    c = g.mix(c, wc, win)
    cav = 1 - g.ao(2.0, 10)
    c = g.mix(c, (.018, .003, .005), (cav * 1.2).step(.15, 1.05) * .85)
    g.color = c
    g.rough = (.34 + n2 * .22 + fat * .05 + scar * .16 - raw * .15 - win * .10 + (n1 - .5) * .3).clamp().max(.12)
    glow = win.step(.25, 1.0) * (1 - vs * .92) * (n0.step(.30, .78) * .85 + .12) * (.6 + n1 * .6)
    e = g.mix((0, 0, 0), g.mix((.62, .085, .016), (1.0, .34, .085), n0.step(.45, .75)), glow)
    e = g.mix(e, (.55, .035, .012), raw * .25, "ADD")
    g.emit = e
    g.alpha = 1 - win.step(.3, .9) * (.62 - vs * .52)
    g.bump(fib * .9 + n1 * .5, .14, .7)
    g.bump(n2 + g.noise(17, 4, .6) * .4 + cap2 * win * .8, .035, .8)
    g.ao_dist = 3.0
    g.finish()
    return g


def outer():
    vox = .34 if quick else .19
    lo_, hi_ = (-19, -16.4, -.6), (18, 14.5, 40.4)
    hi = lib.voxel_mesh(outside, lo_, hi_, vox, "heart_hi", cull=2.2)
    lib.keep_largest(hi)
    m = hi.modifiers.new("s", "SMOOTH")
    m.iterations = 2
    lib.apply_mods(hi)
    if not quick:
        m = hi.modifiers.new("s", "SUBSURF")
        m.levels, m.subdivision_type = 1, "SIMPLE"
        lib.apply_mods(hi)
        m = hi.modifiers.new("s", "SMOOTH")
        m.iterations = 2
        lib.apply_mods(hi)
    p, n = lib.co(hi), lib.vnormals(hi)
    z = p[:, 2]
    rng = np.random.default_rng(3)
    trees = grow(rng)
    lib.log("vessels", len(trees))
    # nearest small vessel
    S = np.vstack([q for q, r, d in trees])
    Rr = np.concatenate([r for q, r, d in trees])
    kd = KDTree(len(S))
    for i, q in enumerate(S):
        kd.insert(q, i)
    kd.balance()
    dist, rad = np.empty(len(p), np.float32), np.empty(len(p), np.float32)
    for i, q in enumerate(p):
        _, j, d = kd.find(q)
        dist[i], rad[i] = d, Rr[j]
    x = np.clip(dist / (rad * 1.15), 0, 1)
    small = np.sqrt(1 - x ** 2) * rad * .75
    near = np.exp(-(dist / (rad * 2.4 + .35)) ** 2)
    groove = np.exp(-((z - 21.8 - .10 * p[:, 0]) / 1.5) ** 2) * smooth(6, 9, np.hypot(p[:, 0], p[:, 1])) * smooth(-11, -8, p[:, 1])
    tub = np.minimum.reduce([tube(p, q, a, b) for q, a, b in TUBES])
    vessel = smooth(.55, .0, tub) * smooth(22.5, 25, z)
    # muscle runs in a helix; on the arches it runs round
    phi = np.arctan2(p[:, 1] - 1, p[:, 0] - 1.0 + .12 * z)
    helix = np.stack([np.cos(phi) * 3.2 + z * .16, np.sin(phi) * 3.2 - z * .05, z * .62 - phi * 2.2], 1)
    warp = .5 * fbm(p * .22, 3, seed=430)[:, None]
    f1 = ridged(np.stack([z * .85 + 2.2 * np.sin(phi + .35) * 2.4, p[:, 0] * .10, p[:, 1] * .10], 1) + warp * 1.6, 4, seed=431)
    f2 = ridged(p * [.55, .55, 1.5] + warp, 4, seed=432)
    fibre = np.clip(f1 * .75 + f2 * .35, 0, 1)
    win = window(p)
    strand = smooth(.64, .82, ridged(p * [.30, .30, .55] + warp, 3, seed=433))
    fine = .7 * smooth(.76, .88, ridged(p * 1.0 + warp, 3, seed=443))
    winm = np.clip(win * (1 - .9 * np.maximum(strand, fine)), 0, 1)
    fat = np.clip(smooth(.25, .62, groove * .75 + near * .5 * (rad > .22) * (dist < 2.5) + .55 * fbm(p * .3, 4, seed=434)) * (1 - win) * smooth(4, 9, z), 0, 1)
    t, r = bore_frame(p)
    away = smooth(4.8, 2.0, r) * smooth(6, 3, np.abs(t))
    e1 = norm(np.cross(BDIR, V(0, 0, 1)))
    e2 = np.cross(BDIR, e1)
    th = np.arctan2((p - BORE) @ e2, (p - BORE) @ e1)
    star = np.abs(np.sin(th * 4.5 + 1.4 * fbm(p * .5, 2, seed=435))) ** .5
    # an old gash across the front, badly healed
    gd, gt = seg_dist(p, V(-3.2, 9.4, 17.6), V(8.2, 6.8, 10.2))
    gd = gd + .7 * fbm(p * .6, 3, seed=436)
    gash = smooth(1.25, .55, gd)
    stitch = np.abs(np.sin(gt * 40 + 2 * fbm(p * .7, 2, seed=437))) ** .6
    scar = np.clip(np.maximum(away * smooth(1.4, 2.2, r), gash) + .8 * smooth(.42, .56, fbm(p * .17 + 7, 3, seed=438)), 0, 1)
    raw = np.clip(smooth(1.75, 1.15, r) * smooth(-4, -1, t) * smooth(8, 6, t), 0, 1)
    d = .42 * (fibre - .5) * (1 - .6 * vessel) * (1 - .55 * scar) * (1 - .5 * fat) - .50 * win * (1 - strand) + .22 * strand * win + .07 * fine * win
    d += small * (1 - .5 * scar) + .22 * fat * (1 + .8 * fbm(p * 1.2, 3, seed=439))
    d += .28 * np.exp(-((win - .35) / .2) ** 2)                                    # thick lip round every window
    d += away * smooth(1.4, 2.2, r) * (.55 * (1 - star) - .2) + gash * (.34 - .30 * stitch)
    d += .30 * fbm(p * .35, 4, seed=440)
    d += vessel * .10 * np.abs(np.sin(z * 2.2 + fbm(p * .4, 2, seed=441) * 2))
    lib.set_co(hi, p + n * d[:, None].astype(np.float32))
    for k, v in dict(fat=fat, scar=scar, win=winm, smallvein=smooth(.05, .5, 1 - x) * (rad < .33), fibre=fibre, raw=raw,
                     film=vessel * .8 + smooth(.1, .5, fbm(p * .13, 3, seed=442)) * .45).items():
        lib.put(hi, k, v)
    return hi, trees


def main():
    lib.reset()
    hi, trees = outer()
    lo = lib.copy(hi, "heart")
    lib.decimate(lo, 31000)
    lib.chart_uv(lo, [(0, 1, .1), (1, .2, 0), (-1, .2, 0), (0, -1, 0), (0, .2, 1)], rounds=40, margin=.003)
    g = tissue()
    lib.use(hi, g.mat)
    im = lib.bake("heart", lo, [g], hi, 2048, maps=("color", "orm", "normal", "emit"), cage=.7)
    # window colour carries alpha, in a smaller image of its own
    al = g.alpha
    keep, g.emit = g.emit, g.mix((0, 0, 0), (1, 1, 1), al)
    a = lib.bake("heart_alpha", lo, [g], hi, 2048, maps=("emit",), cage=.7)["emit"]
    a.colorspace_settings.name = "Non-Color"
    g.emit = keep
    col, alp = lib.pixels(im["color"]), lib.pixels(a)[..., 0]
    n = col.shape[0] // 2
    wc = np.concatenate([col[..., :3], np.clip(alp, 0, 1)[..., None]], -1).reshape(n, 2, n, 2, 4).mean((1, 3))
    wi = bpy.data.images.new("heart_window_color", n, n, alpha=True)
    lib.set_pixels(wi, wc)
    wi.pack()
    muscle = lib.pbr("heart_muscle", im, emit_strength=.45)
    win = lib.pbr("heart_window", dict(im, color=wi), emit_strength=1.0)
    tex = next(x for x in win.node_tree.nodes if x.type == "TEX_IMAGE" and x.image == wi)
    win.node_tree.links.new(tex.outputs[1], win.node_tree.nodes["Principled BSDF"].inputs["Alpha"])
    win.surface_render_method = "BLENDED"
    lib.use(lo, muscle, win)
    c = np.empty(len(lo.data.polygons) * 3, np.float32)
    lo.data.polygons.foreach_get("center", c)
    p = c.reshape(-1, 3)
    lo.data.polygons.foreach_set("material_index", (window(p) > .30).astype(np.int32))
    bpy.data.objects.remove(hi)

    # the great surface vessels as geometry of their own, u round and v along from the root
    from skin import vessel_texture
    vim = vessel_texture("heart_vein", 256 if quick else 1024, (.10, .010, .024), (.27, .045, .050), glow=(.5, .04, .02), rings=.25, net=.35)
    vein = lib.pbr("heart_vein", vim, emit_strength=.15)
    parts = []
    for P, r, d in trees:
        if d > 1 or r[0] < .15:
            continue
        P = np.asarray(P)[:: 2]
        r = np.maximum(np.asarray(r)[:: 2], .05)
        n = grad(body, P)
        s = 8 if d == 0 else 6
        ob = lib.sweep("v", P + n * (r * .30 - .9 * r * smooth(.82, 1, np.linspace(0, 1, len(P))))[:, None], r * (1 + .07 * np.sin(np.arange(len(P)) * 1.1)), s, caps=False)
        L = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
        lay = ob.data.uv_layers.new(name="UVMap")
        li = np.empty(len(ob.data.loops), np.int32)
        ob.data.loops.foreach_get("vertex_index", li)
        i, j = li // s, (li % s).astype(float)
        f = np.repeat(np.arange(len(ob.data.polygons)), 4)
        mx = np.zeros(len(ob.data.polygons))
        np.maximum.at(mx, f, j)
        j = np.where((mx[f] == s - 1) & (j == 0), s, j)
        lay.uv.foreach_set("vector", np.stack([j / s, L[i] / 5], 1).astype(np.float32).ravel())
        parts.append(ob)
    ves = lib.join(parts, "heart_vessels")
    lib.use(ves, vein)
    lib.log("vessel tris", lib.tris(ves))
    inn = lining()
    obs = [lo, ves, inn]
    for ob in obs:
        p = lib.co(ob)
        ob.shape_key_add(name="Basis")
        for k, d in beat_keys(p).items():
            kb = ob.shape_key_add(name=k)
            kb.slider_min = -1
            kb.slider_max = 1.5
            kb.data.foreach_set("co", (p + d).astype(np.float32).ravel())
    clips(obs)
    root = lib.empty("heart_root")
    for ob in obs:
        ob.parent = root
    q = Vector(BDIR).to_track_quat("Y", "Z")
    e = lib.empty("bore_site", Vector(BORE), root)
    e.rotation_euler = q.to_euler()
    lib.empty("light_left", (3.0, 0, 13), root)
    lib.empty("light_right", (-5.2, 2.6, 16.5), root)
    lib.empty("light_atrium", (-9.6, 0, 25), root)
    lib.export("heart")


def lining():
    """What the windows look in on: two chambers with their columns, strings and valves."""
    def cav(p):
        l = cone(p, (LV[0], LV[1] - 2.1, LV[2], LV[3] - 2.5))
        r = cone(p, (RV[0], RV[1] - 1.5, RV[2], RV[3] - 1.7))
        a = np.linalg.norm(p - RA, axis=1) - 4.4
        b = np.linalg.norm(p - LA, axis=1) - 4.6
        d = np.minimum(np.minimum(l, r), np.minimum(a, b))
        cords = ridged(p * [.45, .45, .22], 3, seed=450)
        return d + 1.5 * smooth(.62, .95, cords)
    hi = lib.voxel_mesh(cav, (-15, -11.5, 2), (13, 11, 32), .4 if quick else .22, "lin_hi", cull=2.2)
    hi.data.flip_normals()
    p = lib.co(hi)
    lib.put(hi, "cords", smooth(.55, .9, ridged(p * [.45, .45, .22], 3, seed=450)))
    lo = lib.decimate(lib.copy(hi, "lin"), 7000)
    lib.chart_uv(lo)
    g = G("lining")
    n0, n1 = g.noise(.5, 5, .6), g.noise(3, 6, .65)
    co_ = g.attr("cords")
    c = g.mix((.10, .012, .010), (.36, .085, .055), (n1 * .8 + co_ * .5 - .2).clamp())
    c = g.mix(c, (.55, .38, .30), co_ * n0.step(.45, .7) * .6)
    g.color, g.rough = c, .25 + n1 * .2
    g.emit = g.mix((0, 0, 0), (.42, .085, .018), (1 - co_) * n0)
    g.bump(n1 + co_, .15)
    g.finish()
    lib.use(hi, g.mat)
    im = lib.bake("heart_lining", lo, [g], hi, 1024, maps=("color", "orm", "normal", "emit"), cage=.8)
    lib.use(lo, lib.pbr("heart_lining", im, emit_strength=.8, double=True))
    bpy.data.objects.remove(hi)
    # valves: three sails each, tethered to columns
    parts = []
    val = lib.pbr("heart_valve", color=(.50, .32, .24), rough=.3, double=True, emit=(.30, .08, .03), emit_strength=.5)
    for c, R, drop, base in ((V(3.4, -1.0, 21.0), 4.6, 6.5, V(3.1, 0, 9.5)), (V(-6.0, 1.6, 21.2), 3.9, 5.6, V(-3.0, 2.6, 12.2))):
        for k in range(3):
            a0 = TAU * k / 3 + .3
            u, v = np.meshgrid(np.linspace(-1, 1, 11), np.linspace(0, 1, 9), indexing="ij")
            a = a0 + u * TAU / 6 * (1 - .12 * v)
            rr = R * (1 - .62 * v ** 1.3) + .35 * np.sin(u * 9 + k) * v
            zz = -drop * v * (1 - .30 * u ** 2) + .25 * np.sin(u * 12) * v
            P = np.stack([c[0] + rr * np.cos(a), c[1] + rr * np.sin(a), c[2] + zz], -1)
            parts.append(lib.mesh("s", P.reshape(-1, 3), lib.grid_faces(11, 9)))
            foot = base + V(math.cos(a0) * 2.0, math.sin(a0) * 2.0, 0)
            head = foot + V(0, 0, 3.2)
            parts.append(lib.sweep("c", spline([foot - V(0, 0, 2.5), foot, head], 9), np.array([1.4, 1.3, 1.1, 1, .9, .8, .7, .5, .25]), 7))
            for j in range(1, 10):
                e = P[j, -1]
                m = (e + head) / 2 + V(0, 0, -.25)
                parts.append(lib.sweep("t", spline([head - V(0, 0, .2), m, e], 5), .07, 3, caps=False))
    vs = lib.join(parts, "valves")
    lib.use(vs, val)
    ob = lib.join([lo, vs], "heart_inside")
    lib.log("inside", lib.tris(ob))
    return ob


if __name__ == "__main__":
    main()
