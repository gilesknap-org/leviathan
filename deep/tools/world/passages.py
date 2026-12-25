"""The corridors' straight cells, made like fittings.py. Section, ribs and faces are where the artist's have them, so that the tees and corners
still fit: walls at 1.565, chamfer from (1.6, 2.35) to (0.9, 3.15), a rib every two metres. Along z; pipes dive back into the chamfer inside the cell."""
import math

import numpy as np

import fittings as F
import overhead as O
from fittings import BARE, CONCRETE, CREAM, RUST, TEAL, bolt, cassette, conduit, corrugated, kerb, plain, sheet, wave
from solids import Mesh, euler, fillet, look_basis, smooth_path

LINE = 1.885                    # the wall line of either side: what stands out .32 from it is at 1.565
A, B = np.array([1.6, 2.35]), np.array([.9, 3.15])
OUT = np.array([.8, .7]) / math.hypot(.8, .7)
RIB = ((1.48, 0), (1.48, 2.30), (.85, 3.03), (-.85, 3.03), (-1.48, 2.30), (-1.48, 0))


def side(v, s, box):
    """One wall between the ribs, as a wall of fittings.py."""
    m, k = Mesh(), 600 + 40 * v + 20 * (s > 0)
    rng = np.random.default_rng(k)
    for h, (x0, x1) in enumerate(((-1.9, -.1), (.1, 1.9))):
        kerb(m, CONCRETE, x0, x1, 0, .205, .355, seed=k + h, back=.28)
        corrugated(m, TEAL, x0, x1, .20, 1.105, lo=.285, hi=.328, pitch=.18, seed=k + 2 + h, dents=2)
        m.span(BARE, (x0, 1.085, -.375), (x1, 1.100, -.28), bevel=.003, wear=.7, grime=.2); m.span(BARE, (x0, 1.085, -.375), (x1, 1.182, -.363), bevel=.004, wear=.8, grime=.12)
        for x in np.arange(x0 + .2, x1, .46):
            bolt(m, x, 1.134, .375, .009)
        cut = x0 + (x1 - x0) * rng.choice((.36, .5, .64))
        for q, (a, b) in enumerate(((x0, cut), (cut, x1))):
            cassette(m, CREAM, a + F.SEAM, b - F.SEAM, 1.19, 2.345, d=.321, seed=k + 6 + 2 * h + q, fold=.03, soft=True, dents=int(rng.integers(0, 3)), foul=float(rng.choice((0, 0, .15, .7))),
                peel=(b, 1.19, .5, .055) if v == 1 and s > 0 and h == 0 and q == 1 else None)
        plain(m, BARE, (cut - .04, 1.19, -.27), (cut + .04, 2.35, -.2), .1, .6)
        m.span(BARE, (x0, 2.335, -.345), (x1, 2.375, -.26), bevel=.004, wear=.6, grime=.3)
    plain(m, "steel_dark", (-2, 0, -.20), (2, 2.36, -.10))
    if v == 1 and s < 0:
        F.patch(m, .55, 1.28, 1.42, 1.98, .322, k)
    if box:
        # The box with its red lamp, and what feeds it out of the chamfer
        F.junction(m, -.95, 1.70, .32, .42, .52, .150, "mat_steel_painted_grey")
        m.span("mat_brass", (-.775, 1.64, -.488), (-.755, 1.76, -.470), bevel=.004, wear=.8)
        m.lathe(BARE, [(.034, 0), (.034, .010), (.024, .014)], (-1.05, 1.84, -.473), euler(x=-90), 14, wear=.7); m.lathe("lamp_red", [(.024, 0), (.022, .012), (.012, .020), (0, .023)], (-1.05, 1.84, -.484), euler(x=-90), 12, wear=0)
        for x, r in ((-1.02, .016), (-.92, .012)):
            conduit(m, [(x, 1.95, -.345), (x, 2.33, -.345), (x, 2.42, -.42)], r, clips=False)
            m.rod("steel_galv", (x, 1.94, -.345), (x, 1.99, -.345), r * 1.7, 10, wear=.7)
    else:
        y = 2.22 if s > 0 else 1.27
        conduit(m, [(-1.9, y, -.334), (1.9, y, -.334)], .010, step=.6)
    return F.front(m)


def shell(m, v):
    """Chamfers and ceiling: poured against boards, damp along the joint."""
    z = np.linspace(-2, 2, 23)
    for s in (-1, 1):
        t = np.linspace(0, 1, 8); Z, T = np.meshgrid(z, t, indexing="ij")
        dip = .004 * np.sin(np.floor(T * 4) * 5.1 + v) + .003 * wave(Z, T, 640 + v + s, .7, 3)
        P = np.stack([s * (A[0] + (B[0] - A[0]) * T - dip * OUT[0]), A[1] + (B[1] - A[1]) * T - dip * OUT[1], Z], -1)
        tide = np.exp(-((T - .55 - .25 * wave(Z, Z * 0, 645 + v + s, 1.4, 3)) / .07) ** 2) * (wave(Z, Z * 0, 646 + v + s, 2.4, 2) > 0)
        sheet(m, CONCRETE, P, grime=np.clip(.18 + .55 * tide + .3 * np.clip(1 - T / .12, 0, 1), 0, 1), out=(-s * OUT[0], -OUT[1], 0))
    X, Z = np.meshgrid(np.linspace(-.9, .9, 10), z, indexing="ij")
    ring = np.hypot((X + .3) / .55, Z - 1.0 + 2.1 * (v == 1)) + .3 * wave(X, Z, 650 + v, .8, 3)
    sheet(m, CONCRETE, np.stack([X, 3.15 - .003 * wave(X, Z, 651 + v, .6, 3), Z], -1), grime=np.clip(.2 + .5 * np.exp(-((ring - .8) / .14) ** 2), 0, 1), out=(0, -1, 0))


def ribs(m, v, at=((-2, -1.9), (-.1, .1), (1.9, 2))):
    """Channel section bent round the passage; at the ends of the cell the half of one."""
    prof = lambda z0, z1: [(z0, .16), (z0, .005), (z0 + .005, 0), (z1 - .005, 0), (z1, .005), (z1, .16)]
    c = np.array(RIB, float); u = np.diff(c, axis=0); u /= np.linalg.norm(u, axis=1, keepdims=True); away = np.stack([u[:, 1], -u[:, 0]], 1)
    # Outward at each bend, on the line that halves its angle, so that the lengths meet at every depth
    bend = np.vstack([away[:1], [(p + q) / (1 + p @ q) for p, q in zip(away, away[1:])], away[-1:]])
    for i, (z0, z1) in enumerate(at):
        pr = prof(z0, z1)
        for j, n in enumerate(away):
            t = np.linspace(0, 1, 7)[:, None]
            rows = [np.c_[c[j] + bend[j] * q + (c[j + 1] + bend[j + 1] * q - c[j] - bend[j] * q) * t, np.full(7, z)] for z, q in pr]
            P = np.array(rows).transpose(1, 0, 2)
            for c0, c1, out, w in ((0, 3, (0, 0, -1), .35), (1, 5, (-n[0], -n[1], 0), .75), (3, 6, (0, 0, 1), .35)):
                S = P[:, c0:c1]
                wear = np.full(S.shape[:2], .08) + w * np.array([q < .006 and (z < z0 + .006 or z > z1 - .006) for z, q in pr[c0:c1]])[None]
                sheet(m, BARE, S, wear=wear, grime=.15 + .35 * np.clip(1 - S[..., 1] / .4, 0, 1) + .2 * np.clip(wave(S[..., 1], S[..., 0], 660 + i + v, .8, 3), 0, 1), runs=np.clip(.7 * np.clip(1 - S[..., 1] / (.22 + .1 * v), 0, 1), 0, .85), out=out)
        # Knee plates and feet, bolted
        zc, half = (z0 + z1) / 2, (z1 - z0) / 2
        for s in (-1, 1):
            foot = Mesh(); foot.span(BARE, (1.455, 0, z0 - .02 * (half > .06)), (1.60, .016, z1 + .02 * (half > .06)), bevel=.004, wear=.8, grime=.35)
            for (p, q) in ((RIB[1], RIB[0]), (RIB[1], RIB[2])):
                p, q = np.array(p, float), np.array(q, float); u = (q - p) / np.linalg.norm(q - p)
                inward = np.array([-u[1], u[0]]); inward = inward if inward[0] < 0 else -inward
                for along in (.07, .20):
                    e = p + u * along
                    for dz in ((0,) if half < .06 else (-.055, .055)):
                        foot.lathe(BARE, [(.013, 0), (.013, .008), (.007, .012), (0, .012)], (e[0] + inward[0] * .001, e[1] + inward[1] * .001, zc + dz), look_basis((inward[0], inward[1], 0)), 6, wear=.8, grime=.2)
            m.merge(foot, rot=None if s > 0 else 180, pos=(0, 0, 0) if s > 0 else (0, 0, 2 * zc))


def floor(v):
    """Chequer plate either side of a grating with the drain under it."""
    m = Mesh(); rng = np.random.default_rng(680 + v)
    for h, (y0, y1) in enumerate(((-2, 0), (0, 2))):
        for s, (x0, x1) in enumerate(((-1.6, -.37), (.37, 1.6))):
            O.tread(m, x0, x1, y0, y1, 690 + 10 * v + 2 * h + s, bent=(x0, y1, .010) if (v, h, s) == (1, 0, 1) else None)
    plain(m, "steel_dark", (-1.6, -2, -O.FLOOR + .10), (1.6, 2, -O.FLOOR + .09), 0, 1)
    for s in (-1, 1):
        a, b = sorted((s * .332, s * .368)); m.span(BARE, (a, -2, -O.FLOOR - .001), (b, 2, -O.FLOOR + .05), bevel=.003, wear=.8, grime=.3)
    for y in np.arange(-1.96, 2, .08):
        if rng.random() < .975:
            d = rng.uniform(0, .002); plain(m, O.GRATING, (-.332, y - .005, -O.FLOOR + .0015 + d), (.332, y + .005, -O.FLOOR + .032 + d), .55, .3)
    for x in (-.17, .17):
        m.rod(O.GRATING, (x, -1.99, -O.FLOOR + .014), (x, 1.99, -O.FLOOR + .014), .005, 6, wear=.4, grime=.4)
    m.rod(RUST, (.12, -2, -O.FLOOR + .085), (.12, 2, -O.FLOOR + .085), .022, 8, grime=.7)
    return O.laid(m, False)


def lamp(m):
    """The fitting over the tube (corridor_tube), a guard of wire round it."""
    G = "mat_steel_painted_grey"
    m.span(G, (-.17, 3.118, -1.76), (.17, 3.152, -.24), bevel=.006, wear=.5, grime=.3)
    for x in (-1, 1):
        a, b = sorted((x * .17, x * .162)); m.span(G, (a, 3.075, -1.76), (b, 3.13, -.24), bevel=.002, wear=.7, grime=.2)
    for z in (-1.75, -.25):
        m.span(G, (-.17, 3.035, z - .012), (.17, 3.13, z + .012), bevel=.004, wear=.7, grime=.25)
    for z in np.linspace(-1.55, -.45, 6):
        m.tube(BARE, fillet([(-.155, 3.09, z), (-.12, 3.022, z), (.12, 3.022, z), (.155, 3.09, z)], .03, 3), .0032, 5, wear=.6)
    for x in (-.06, .06):
        m.rod(BARE, (x, 3.020, -1.74), (x, 3.020, -.26), .0032, 5, wear=.6)
    m.span("paint_grey", (-.05, 3.10, -.24), (.05, 3.15, -.12), bevel=.006, wear=.7, grime=.3)


def corridor_straight(v=0, pipes=False):
    m = Mesh()
    for s in (1, -1):
        m.merge(side(v + 2 * pipes, s, pipes and s < 0), (s * LINE, 0, 0), 90 if s > 0 else -90)
    shell(m, v + 2 * pipes); ribs(m, v); m.merge(floor(v + 2 * pipes))
    if not pipes:
        lamp(m)
        for x, r, mat, sag in ((-.64, .026, "rubber", .012), (.60, .024, "rubber", .010), (.71, .014, "steel_galv", 0)):
            z = np.linspace(-2, 2, 17); m.tube(mat, np.stack([0 * z + x, 3.15 - r - .012 - sag * np.sin((z % 1) * math.pi) ** 2, z], 1), r, 8, cap=False, grime=.35)
            for q in np.arange(-1.5, 1.6, 1.0):
                m.box(BARE, (2 * r + .05, .006, .02), (x, 3.146, q), bevel=.0015, wear=.6); m.tube(BARE, [(x + (r + .003) * math.cos(a), 3.15 - r - .012 - (r + .003) * math.sin(a), q) for a in np.linspace(0, math.pi, 7)], .004, 5, wear=.6)
        return m
    n = np.array([OUT[0], OUT[1], 0])
    for (x, y), r, mat, e, joints in (((1.335, 2.40), .085, TEAL, 1.74, (-.95,)), ((1.185, 2.565), .050, RUST, 1.62, (.72,)), ((1.035, 2.735), .034, "mat_brass", 1.72, ())):
        c = np.array([x, y, 0]); gap = (A - c[:2]) @ OUT
        m.tube(mat, fillet([c + n * (gap + .03) + (0, 0, -e), c + (0, 0, -e), c + (0, 0, e), c + n * (gap + .03) + (0, 0, e)], r * 2.2, 6), r, 16, grime=.28, wear=.12)
        for z in (-e, e):
            m.lathe("steel_galv", [(r, 0), (r * 1.6, 0), (r * 1.6, .010), (r, .010)], c + n * gap + (0, 0, z), look_basis(-n), 16, wear=.7, grime=.3)
        for z in joints:
            F.flange(m, mat, c + (0, 0, z), (0, 0, 1), r)
        for z in (0, -1.35, 1.35):
            m.lathe(BARE, [(r + .001, -.016), (r + .008, -.016), (r + .008, .016), (r + .001, .016)], c + (0, 0, z), look_basis((0, 0, 1)), 16, wear=.8, grime=.2); m.beam(BARE, c + n * r + (0, 0, z), c + n * (gap + .01) + (0, 0, z), (.03, .03), wear=.6)
    for x, r in ((-.50, .030), (-.60, .024), (-.68, .024)):
        z = np.linspace(-2, 2, 13); m.tube("rubber", np.stack([0 * z + x, 3.15 - r - .010 - .010 * np.sin((z % 1) * math.pi) ** 2, z], 1), r, 8, cap=False, grime=.35)
    for q in np.arange(-1.5, 1.6, 1.0):
        m.span(BARE, (-.72, 3.075, q - .012), (-.46, 3.081, q + .012), bevel=.002, wear=.7)
        for x in (-.715, -.465):
            m.span(BARE, (x - .004, 3.076, q - .012), (x + .004, 3.15, q + .012), bevel=.0015, wear=.6)
    return m


SIDES = {"e": (1, 0, 90), "s": (0, 1, 0), "w": (-1, 0, -90), "n": (0, -1, 180)}     # the way to each side, and the turn of a wall that stands there


def junction(open_, seed):
    """Where passages meet: two arms of the straight cells' section, cut through each other. open_: the sides one can leave by."""
    m, shut = Mesh(), [d for d in SIDES if d not in open_]
    wide = lambda t: A[0] + (B[0] - A[0]) * t          # half the section's width, t from the foot of the chamfer to its head
    t = np.linspace(0, 1, 8); q = np.linspace(0, 1, 15); Q, T = np.meshgrid(q, t, indexing="ij")

    def slope(d, lo, hi, k):
        """The chamfer over side d, from lo(t) to hi(t) along it."""
        x, z, _ = SIDES[d]; a = lo(T) + (hi(T) - lo(T)) * Q; w = wide(T) - .003 * wave(a, T, seed + k, .7, 3); tide = np.exp(-((T - .5 - .25 * wave(a, a * 0, seed + k + 1, 1.4, 3)) / .08) ** 2) * (wave(a, a * 0, seed + k + 2, 2.4, 2) > 0)
        sheet(m, CONCRETE, np.stack([x * w + abs(z) * a, A[1] + (B[1] - A[1]) * T, z * w + abs(x) * a], -1), grime=np.clip(.18 + .5 * tide + .3 * np.clip(1 - T / .12, 0, 1), 0, 1), out=(-x * OUT[0], -OUT[1], -z * OUT[0]))

    for j, d in enumerate(shut):
        x, z, turn = SIDES[d]; along = F.yaw_matrix(turn) @ np.array([1., 0, 0])
        near = lambda sgn: next(e for e, (a, b, _) in SIDES.items() if np.allclose((a, b), sgn * along[[0, 2]], atol=1e-6))
        ends = [-1.9 if near(-1) in open_ else -1.59, 1.9 if near(1) in open_ else 1.59]
        w, k, rng = Mesh(), seed + 20 * j, np.random.default_rng(seed + j); mid = rng.uniform(-.25, .25)
        for h, (x0, x1) in enumerate(((ends[0], mid), (mid, ends[1]))):
            kerb(w, CONCRETE, x0, x1, 0, .205, .355, seed=k + h, back=.28); corrugated(w, TEAL, x0, x1, .20, 1.105, lo=.285, hi=.328, pitch=.18, seed=k + 2 + h, dents=2)
            m_ = x0 + (x1 - x0) * rng.choice((.45, .55))
            for n, (a, b) in enumerate(((x0, m_), (m_, x1))):
                cassette(w, CREAM, a + F.SEAM, b - F.SEAM, 1.19, 2.345, d=.321, seed=k + 6 + 2 * h + n, fold=.03, soft=True, dents=int(rng.integers(0, 3)), foul=float(rng.choice((0, .15, .6))))
            plain(w, BARE, (m_ - .04, 1.19, -.27), (m_ + .04, 2.35, -.2), .1, .6)
        plain(w, BARE, (mid - .04, .2, -.27), (mid + .04, 2.35, -.2), .1, .6); x0, x1 = ends
        w.span(BARE, (x0, 1.085, -.375), (x1, 1.100, -.28), bevel=.003, wear=.7, grime=.2); w.span(BARE, (x0, 1.085, -.375), (x1, 1.182, -.363), bevel=.004, wear=.8, grime=.12); w.span(BARE, (x0, 2.335, -.345), (x1, 2.375, -.26), bevel=.004, wear=.6, grime=.3)
        for b in np.arange(x0 + .2, x1, .46):
            bolt(w, b, 1.134, .375, .009)
        plain(w, "steel_dark", (-2, 0, -.20), (2, 2.36, -.10))
        m.merge(F.front(w), (x * LINE, 0, z * LINE), turn)
        lo, hi = [(lambda s_, o: (lambda t: 0 * t + 2 * s_) if o else (lambda t: s_ * wide(t)))(s_, (e in open_)) for s_, e in ((-1, "n" if x else "w"), (1, "s" if x else "e"))]
        slope(d, lo, hi, 40 + 5 * j)

    for a, (d, e) in enumerate((("n", "e"), ("e", "s"), ("s", "w"), ("w", "n"))):
        sx = SIDES[d][0] + SIDES[e][0]; sz = SIDES[d][1] + SIDES[e][1]
        if d in open_ and e in open_:       # a corner that stands out: a pier in the walls' own bands, angle iron up its edge
            c, far = 1.565, 1.905
            for mat, y0, y1, o, bev in ((CONCRETE, 0, .205, .030, .02), (TEAL, .20, 1.09, 0, .012), (BARE, 1.085, 1.182, .050, .005), (CREAM, 1.18, 2.345, .004, .012), (BARE, 2.335, 2.375, .022, .004)):
                lo, hi = np.array([sx * (c - o), y0, sz * (c - o)]), np.array([sx * far, y1, sz * far]); m.span(mat, np.minimum(lo, hi), np.maximum(lo, hi), bevel=bev, wear=.7, grime=.22)
            for y0, y1, mat in ((.215, 1.075, "mat_hazard"), (1.19, 2.33, BARE)):
                for u in (0, 1):
                    lo, hi = np.array([c - .010, c - .010]), np.array([c - .010, c - .010]); hi[u] += .085; hi[1 - u] += .008
                    lo, hi = np.array([sx * lo[0], y0, sz * lo[1]]), np.array([sx * hi[0], y1, sz * hi[1]]); m.span(mat, np.minimum(lo, hi), np.maximum(lo, hi), bevel=.003, wear=.8, grime=.2)
                    for y in np.linspace(y0 + .08, y1 - .08, 4):
                        p = np.array([c - .010, c - .010]); p[u] += .055; o = np.zeros(3); o[0 if u else 2] = -(sx if u else sz); m.lathe(BARE, [(.009, 0), (.008, .004), (0, .006)], (sx * p[0], y, sz * p[1]), look_basis(o), 8, wear=.8)
            slope("e" if sx > 0 else "w", *((wide, lambda t: 0 * t + 2) if sz > 0 else (lambda t: 0 * t - 2, lambda t: -wide(t))), 60 + 5 * a)
            slope("s" if sz > 0 else "n", *((wide, lambda t: 0 * t + 2) if sx > 0 else (lambda t: 0 * t - 2, lambda t: -wide(t))), 62 + 5 * a)
        elif d in shut and e in shut:       # one that goes in: a cover strip
            m.box(BARE, (.075, 2.14, .006), (sx * 1.545, 1.27, sz * 1.545), F.yaw_matrix(45 if sx * sz > 0 else -45), bevel=.002, wear=.6, grime=.3)

    def slab(x0, x1, z0, z1, k):
        X, Z = np.meshgrid(np.linspace(x0, x1, 9), np.linspace(z0, z1, 9), indexing="ij"); ring = np.hypot(X - .2, Z + .3) + .25 * wave(X, Z, seed + 90, .8, 3)
        sheet(m, CONCRETE, np.stack([X, 3.15 - .003 * wave(X, Z, seed + 91, .6, 3), Z], -1), grime=np.clip(.2 + .5 * np.exp(-((ring - .75) / .12) ** 2), 0, 1), out=(0, -1, 0))
    slab(-.9, .9, -.9, .9, 0)
    deck = Mesh(); hub = .37
    def grating(x0, x1, z0, z1, across):
        """across: its bars lie along x."""
        a0, a1, b0, b1 = (x0, x1, z0, z1) if across else (z0, z1, x0, x1)
        put = lambda lo, hi: ((lo[0], lo[1], lo[2]), (hi[0], hi[1], hi[2])) if across else ((lo[1], lo[0], lo[2]), (hi[1], hi[0], hi[2]))
        for y in np.arange(b0 + .04, b1, .08):
            plain(deck, O.GRATING, *put((a0 + .038, y - .005, -O.FLOOR + .002), (a1 - .038, y + .005, -O.FLOOR + .032)), .55, .3)
        for a in (a0, a1 - .036):
            deck.span(BARE, *put((a + .001, b0, -O.FLOOR - .001), (a + .035, b1, -O.FLOOR + .05)), bevel=.003, wear=.8, grime=.3)
        for a in (-.17, .17):
            plain(deck, O.GRATING, *put((a - .004, b0, -O.FLOOR + .010), (a + .004, b1, -O.FLOOR + .018)), .4, .4)
    # laid() turns the floor over: what is z here is y there
    end = {d: 2 if d in open_ else 1.6 for d in SIDES}
    grating(-hub, hub, -hub, hub, True)
    for k, d in enumerate(SIDES):
        x, z, _ = SIDES[d]; lo, hi = sorted((hub * (x + z), end[d] * (x + z)))
        if d in open_:
            slab(*((min(x * .9, x * 2), max(x * .9, x * 2), -.9, .9) if x else (-.9, .9, min(z * .9, z * 2), max(z * .9, z * 2))), k + 1)
            grating(*((lo, hi, -hub, hub, False) if x else (-hub, hub, lo, hi, True)))
            half = Mesh(); ribs(half, k % 2, ((1.9, 2),)); m.merge(half, rot={"s": 0, "e": 90, "n": 180, "w": -90}[d])
            # The cells' cables end in a box either side, and go on in pipe to the one in the middle
            arm = Mesh()
            for s in (-1, 1):
                arm.span("mat_steel_painted_grey", (min(s * .50, s * .79), 3.062, 1.74), (max(s * .50, s * .79), 3.152, 1.93), bevel=.006, wear=.7, grime=.25); arm.span("mat_steel_painted_grey", (min(s * .53, s * .76), 3.056, 1.765), (max(s * .53, s * .76), 3.064, 1.905), bevel=.003, wear=.7, grime=.2)
                conduit(arm, [(s * .60, 3.128, 1.745), (s * .60, 3.128, .55 + .05 * s), (s * .11, 3.128, .16)], .013, clips=False)
                for h in (.8, 1.4):
                    arm.box(BARE, (.06, .005, .018), (s * .60, 3.146, h), bevel=.001, wear=.6)
            m.merge(arm, rot={"s": 0, "e": 90, "n": 180, "w": -90}[d])
        else:
            O.tread(deck, *((lo, hi, -hub, hub) if x else (-hub, hub, lo, hi)), seed + 100 + k)
    for sx, dx in ((-1, "w"), (1, "e")):
        for sz, dz in ((-1, "n"), (1, "s")):
            a, b = sorted((sx * hub, sx * end[dx])), sorted((sz * hub, sz * end[dz])); O.tread(deck, *a, *b, seed + 110 + sx * 2 + sz)
    plain(deck, "steel_dark", (-2, -2, -O.FLOOR + .10), (2, 2, -O.FLOOR + .09), 0, 1); m.merge(O.laid(deck, False))
    G = "mat_steel_painted_grey"; m.span(G, (-.20, 3.050, -.20), (.20, 3.152, .20), bevel=.008, wear=.7, grime=.25); m.span(G, (-.17, 3.043, -.17), (.17, 3.052, .17), bevel=.003, wear=.7, grime=.2)
    for a in (-1, 1):
        for b in (-1, 1):
            m.lathe(BARE, [(.008, 0), (.007, .004), (0, .005)], (a * .145, 3.043, b * .145), look_basis((0, -1, 0)), 8, wear=.8)
    return m


PIECES = {"corridor_straight": corridor_straight, "corridor_straight_b": lambda: corridor_straight(1), "corridor_pipes": lambda: corridor_straight(0, True),
    "corridor_corner": lambda: junction("ne", 1000), "corridor_t": lambda: junction("nse", 1200), "corridor_cross": lambda: junction("nesw", 1400)}
THEMES = ("", "green", "mustard", "red")   # the ones a level has
