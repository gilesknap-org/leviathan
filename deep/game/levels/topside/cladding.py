"""What stands out from the flat walls of the yard's buildings and the keeper's cottage: lapped boards, ribbed sheet, casings,
shutters, doors, gutters and down pipes. The walls themselves come from buildings.npz and stay behind all this; the sizes here are
those of tools/setpieces/back.py, whose frame is (x, y north, z up). Nothing here stops anybody: it is a hand deep at most."""
import math

import numpy as np

import solids

BASE = 17.5      # the yard's level in back.py


class Wall:
    """One side of a house, seen from outside: s to the right from the left corner, h up from the wall's foot, d out of it."""
    def __init__(self, m, house, side):
        cx, cy, z, turn, w, l, high, ridge = house
        c, s = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        a, b = dict(east=(1, 0), west=(-1, 0), north=(0, 1), south=(0, -1))[side]
        self.n = np.array([a * c - b * s, 0, -(a * s + b * c)]); self.up = np.array([0, 1.0, 0]); self.r = np.cross(self.up, self.n)
        self.long, half = (l, w / 2) if a else (w, l / 2)
        self.high, self.ridge, self.m = high, 0 if a else ridge, m
        self.o = np.array([cx, z, -cy]) + self.n * half - self.r * self.long / 2
        self.rot = np.stack([self.r, self.up, self.n], 1)

    def at(self, s, h, d):
        s, h, d = np.broadcast_arrays(np.asarray(s, float), h, d)
        return self.o + s[..., None] * self.r + h[..., None] * self.up + d[..., None] * self.n

    def top(self, s):
        """How high the wall goes at s, under the slope of the roof."""
        s = np.asarray(s, float)
        return self.high + (self.ridge(s) if callable(self.ridge) else self.ridge * (1 - np.abs(s / self.long * 2 - 1)))

    def quads(self, mat, p, wear=0.0, grime=0.0):
        """p: n x 4 corners as (s, h, d), going round to the left as seen from in front."""
        p = np.asarray(p, float).reshape(-1, 4, 3); v = self.at(p[..., 0], p[..., 1], p[..., 2])
        n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        k = 4 * np.arange(len(p))[:, None]
        self.m.add(mat, v.reshape(-1, 3), np.repeat(n, 4, 0), np.hstack([k, k + 1, k + 2, k, k + 2, k + 3]).reshape(-1, 3),
            np.broadcast_to(np.asarray(wear, float), (len(p), 4)).ravel(), np.broadcast_to(np.asarray(grime, float), (len(p), 4)).ravel())

    def box(self, mat, s0, s1, h0, h1, d0, d1, turn=0.0, **kw):
        rot = self.rot if not turn else self.rot @ solids.euler(0, 0, turn)
        self.m.box(mat, (abs(s1 - s0), abs(h1 - h0), abs(d1 - d0)), self.at((s0 + s1) / 2, (h0 + h1) / 2, (d0 + d1) / 2), rot, **{"bevel": 0.008, "wear": 0.6, **kw})

    def tube(self, mat, path, r, seg=8):
        self.m.tube(mat, [self.at(*p) for p in path], r, seg)


def cut(w, holes, marks=()):
    """The wall round its holes (s0, s1, h0, h1), as upright strips: s0, s1, and the pieces of height that are left."""
    edges = sorted({0.0, w.long, *[min(max(e, 0.0), w.long) for q in holes for e in q[:2]], *[e for e in marks if 0 < e < w.long]})
    for a, b in zip(edges, edges[1:]):
        if b - a < 1e-3: continue
        left, low = [], 0.0
        for q in sorted((q for q in holes if q[0] < (a + b) / 2 < q[1]), key=lambda q: q[2]):
            if q[2] > low: left.append((low, q[2]))
            low = max(low, q[3])
        yield a, b, left + [(low, None)]


def boards(w, mat, holes, sills=(), seed=0, rise=0.20, nails=2.6):
    """Weatherboards, each over the one below, butted where a length ran out. sills: s0, s1, h of what the rain runs off."""
    rng, rows, face, foot, ends = np.random.default_rng(seed), int(math.ceil((w.high + (w.ridge or 0)) / rise)), [], [], []
    wear, dirt, studs = [], [], []
    strips = list(cut(w, holes))
    for k in range(rows):
        h0 = k * rise; joints = [0.0]
        while joints[-1] < w.long: joints.append(joints[-1] + rng.uniform(2.2, 4.4))
        off = {}
        for a, b, spans in strips:
            for j0, j1 in zip(joints, joints[1:]):
                s0, s1 = max(a, j0), min(b, j1)
                if s1 - s0 < 0.02: continue
                for low, high in spans:
                    lo, hi = max(h0, low), min(h0 + rise, 1e9 if high is None else high)
                    if hi - lo < 0.015: continue
                    # Under the rake the board is sawn off square and the roof hides the step
                    if w.ridge:
                        t = lo - w.high
                        if t > 0:
                            edge = w.long / 2 * t / w.ridge; s0, s1 = max(s0, edge), min(s1, w.long - edge)
                        if s1 - s0 < 0.05: continue
                    elif lo >= w.high: continue
                    hi = min(hi, w.high + (w.ridge or 0)); jog, tip = off.setdefault(j0, (rng.uniform(-.004, .004), rng.uniform(-.003, .003)))
                    d0, d1 = [0.046 - 0.030 * (h - h0) / rise + jog for h in (lo, hi)]
                    e0, e1 = s0 + 0.003 * (s0 == j0), s1 - 0.003 * (s1 == j1)
                    face.append([(e0, lo, d0 - tip), (e1, lo, d0 + tip), (e1, hi, d1 + tip), (e0, hi, d1 - tip)])
                    foot.append([(e0, lo, -0.01), (e1, lo, -0.01), (e1, lo, d0 + tip), (e0, lo, d0 - tip)])
                    for e, t in ((e0, -tip), (e1, tip)):
                        q = [(e, lo, -0.01), (e, lo, d0 + t), (e, hi, d1 + t), (e, hi, -0.01)]; ends.append(q if e == e0 else q[::-1])
                    old = rng.uniform(0, .06) + .30 * (rng.random() < .04); under = max([0.0] + [0.95 * max(0, 1 - (h - lo) / 0.9) for a_, b_, h in sills if h > lo and a_ - .05 < (s0 + s1) / 2 < b_ + .05])
                    low_dirt = 0.75 * max(0.0, 1 - lo / 0.5)
                    worn = old + .10 + .45 * under + .25 * low_dirt; wear.append([worn + .10 * (s0 == j0), worn + .10 * (s1 == j1), old + .4 * under, old + .4 * under]); dirt.append([max(under, low_dirt, .1)] * 4)
                    if lo < nails and hi - lo > 0.8 * rise:
                        for s in np.arange(math.ceil(s0 / 0.6) * 0.6, s1, 0.6): studs.append((s, lo + 0.035, d0 - .006))
    w.quads(mat, face, wear, dirt); w.quads(mat, foot, .5, .6); w.quads(mat, ends, .7, .3)
    heads(w, studs)


def heads(w, spots, r=0.008, out=0.006, mat="rust"):
    """Nail and screw heads: four-sided, a finger's tip wide."""
    if not spots: return
    q, tris = np.array(spots, float), []
    ring = np.array([(-r, -r, -.004), (r, -r, -.004), (r, r, -.004), (-r, r, -.004)]); tip = np.array([0, 0, out])
    for i in range(4): tris.append(np.stack([q + ring[i], q + ring[(i + 1) % 4], q + tip], 1))
    p = np.concatenate(tris); v = w.at(p[..., 0], p[..., 1], p[..., 2]); n = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]); n /= np.linalg.norm(n, axis=1, keepdims=True)
    w.m.add(mat, v.reshape(-1, 3), np.repeat(n, 3, 0), np.arange(len(p) * 3).reshape(-1, 3), 0.2, 0.2)


def ribs(w, mat, holes=(), sills=(), seed=0, pitch=0.25, deep=0.042, tier=2.7, dents=6, d=0.008):
    """Ribbed sheet, in tiers that lap, knocked about at the height of a barrow, its foot eaten by rust."""
    rng = np.random.default_rng(seed); knocks = [(rng.uniform(.4, w.long - .4), rng.uniform(.2, 1.9), rng.uniform(.10, .28), rng.uniform(.015, .038)) for _ in range(dents)]
    turns = np.array([0, .10, .19, .55, .64, 1.0]); lifts = np.array([0, 0, 1, 1, 0, 0]); screws = []
    for a, b, spans in cut(w, holes):
        s = np.unique(np.clip(np.concatenate([[a, b]] + [(k + turns[:-1]) * pitch for k in range(int(a // pitch), int(b // pitch) + 1)]), a, b))
        lift = np.interp((s / pitch) % 1.0, turns, lifts); roof = w.top(s)
        for low, high in spans:
            most = roof if high is None else np.minimum(roof, high); t = 0
            while t * tier < most.max() - 0.01:
                lo, hi = max(low, t * tier - 0.06 * (t > 0)), (t + 1) * tier
                t += 1
                if hi <= low: continue
                f = np.array([0, .06, .3, .55, .8, 1.0]) if lo < 2 else np.array([0, 1.0])
                top = np.minimum(most, hi); keep = top > lo + 0.01
                if not keep.any(): continue
                H = lo + f[None, :] * np.maximum(top - lo, 0)[:, None]; S = np.repeat(s[:, None], len(f), 1)
                D = d + 0.010 * (t % 2) + deep * lift[:, None] * np.ones_like(H)
                for x, y, r, k in knocks: D -= k * np.exp(-((S - x) ** 2 + (H - y) ** 2) / r ** 2)
                D = np.maximum(D, 0.004)
                rust = np.clip(1 - (H - 0) / 0.22, 0, 1); shade = np.zeros_like(H)
                for x0, x1, y in sills: shade = np.maximum(shade, (S > x0 - .02) * (S < x1 + .02) * (H < y) * np.clip(1 - (y - H) / 1.1, 0, 1))
                W = 0.04 + .16 * lift[:, None] + .75 * rust + .25 * (np.abs(H - lo) < .02); G = .12 + .25 * (1 - lift[:, None]) + .5 * rust + .7 * shade
                i, j = np.meshgrid(np.arange(len(s) - 1), np.arange(len(f) - 1), indexing="ij"); i, j = i.ravel(), j.ravel(); ok = keep[i] | keep[i + 1]; i, j = i[ok], j[ok]
                pick = lambda q: np.stack([q[i, j], q[i + 1, j], q[i + 1, j + 1], q[i, j + 1]], 1)
                w.quads(mat, np.stack([pick(S), pick(H), pick(D)], -1), pick(W), pick(G))
                for h in (lo + 0.09, hi - 0.12):
                    dent = lambda x: sum(k * math.exp(-((x - x_) ** 2 + (h - y) ** 2) / r ** 2) for x_, y, r, k in knocks)
                    if lo < h < 3.2: screws += [(x, h, max(d + 0.010 * (t % 2) + deep - dent(x), .004)) for x in np.arange(math.ceil(a / pitch) * pitch + .37 * pitch, b - .03, pitch * 2) if h < np.interp(x, s, top) - .03 and a < x]
    heads(w, screws, 0.011, 0.008, "steel_dark")


def casing(w, mat, s, h, wide, high, d=0.085, t=0.11, bars=(1, 2), sill=False):
    """The frame of a window, standing out so that the glass lies in shadow; s, h: its middle."""
    a, b, lo, hi = s - wide / 2, s + wide / 2, h - high / 2, h + high / 2
    w.box(mat, a - t, a, lo - .02, hi + t, -.01, d); w.box(mat, b, b + t, lo - .02, hi + t, -.01, d)
    w.box(mat, a - t - .03, b + t + .03, hi, hi + t + .01, -.01, d + .02); w.box("steel_galv", a - t - .05, b + t + .05, hi + t, hi + t + .02, -.01, d + .06, bevel=.003)
    for k in range(bars[0]): x = a + wide * (k + 1) / (bars[0] + 1); w.box(mat, x - .022, x + .022, lo, hi, .0, .058, bevel=.004)
    for k in range(bars[1]): y = lo + high * (k + 1) / (bars[1] + 1); w.box(mat, a, b, y - .018, y + .018, .0, .052, bevel=.004)
    if sill: w.box("concrete", a - t - .04, b + t + .04, lo - .14, lo, -.01, .16)


def leaf(w, mat, s0, s1, h0, h1, d, n=5, thick=0.028, brace=1, iron="steel_dark", seed=0):
    """A shutter or a door of upright planks on three ledges. brace: 1 or -1, which way the brace leans; 0 none."""
    rng = np.random.default_rng(seed); wide = (s1 - s0) / n
    for k in range(n): j = rng.uniform(0, .005); w.box(mat, s0 + k * wide + .003, s0 + (k + 1) * wide - .003, h0 + rng.uniform(0, .012), h1 - rng.uniform(0, .008), -.005 if d < .06 else d - .03, d + thick + j, bevel=.005, wear=.45, grime=.15)
    f = d + thick; high = h1 - h0; ledges = (h0 + .14 * high, h1 - .14 * high)
    for y in ledges: w.box(mat, s0 + .02, s1 - .02, y - .055, y + .055, f - .005, f + .030, bevel=.006, wear=.8)
    if brace:
        a, b = np.array([s0 + .06, ledges[0]]), np.array([s1 - .06, ledges[1]])
        if brace < 0: a, b = np.array([s1 - .06, ledges[0]]), np.array([s0 + .06, ledges[1]])
        q = b - a; long = np.hypot(*q); w.m.box(mat, (long, .09, .030), w.at(*(a + b) / 2, f + .012), w.rot @ solids.euler(0, 0, math.degrees(math.atan2(q[1], q[0]))), bevel=.006, wear=.8)
    side = s0 if brace >= 0 else s1; way = 1 if brace >= 0 else -1
    for y in ledges:
        w.box(iron, side - way * .03, side + way * min(.55 * (s1 - s0), .7), y - .02, y + .02, f + .026, f + .037, bevel=.002)
    heads(w, [(s0 + (k + .5) * wide, y + e, f + .032) for k in range(n) for y in ledges for e in (-.03, .03)], .007, .005, iron)


def door(w, trim, s, wide, high, d=0.10, seed=0):
    """Round the plain slab from the set piece: casing, planks, a handle and a step of light under it."""
    a, b = s - wide / 2, s + wide / 2
    for x in (a - .15, b): w.box(trim, x, x + .15, 0, high + .02, -.01, .20)
    w.box(trim, a - .20, b + .20, high, high + .17, -.01, .22); w.box("concrete", a - .15, b + .15, -.06, .05, -.01, .24)
    leaf(w, "paint_orange", a + .01, b - .01, .06, high - .01, d, 6, .022, 1, seed=seed)
    w.tube("steel", [(b - .14, .95, d + .02), (b - .14, .95, d + .09), (b - .14, 1.18, d + .09), (b - .14, 1.18, d + .02)], .011, 6)


def eaves(w, wide, ridge, over, seed=0, pipes=("left",), foot=0.0, mat="steel_galv"):
    """Fascia, gutter and down pipe along the low side of a pitched roof, as back.py lays it."""
    slope = math.atan2(ridge, wide / 2); half = math.hypot(wide / 2 + .5, ridge * (1 + 1 / wide)) / 2
    out = wide / 4 + .16 + math.cos(slope) * half - wide / 2; low = w.high + ridge / 2 - .02 - math.sin(slope) * half
    a, b = -.40, w.long + .40; y = low - .05
    w.box("wood_dark", a, b, y - .11, y + .04, out - .10, out - .06, bevel=.004)
    n = 9; t = np.linspace(-math.pi, 0, n); ring = [(out + .02 + .072 * math.cos(q), y + .005 + .072 * math.sin(q)) for q in t]
    quads = [[(a, r0[1], r0[0]), (b, r0[1], r0[0]), (b, r1[1], r1[0]), (a, r1[1], r1[0])] for r0, r1 in zip(ring, ring[1:])]
    w.quads(mat, [q[::-1] for q in quads], .3, .3); w.quads(mat, [[(s, h, d - .0) for s, h, d in q] for q in quads], .1, .9)
    for s in np.arange(a + .5, b, 1.1): w.box("steel_dark", s - .012, s + .012, y - .085, y + .03, out - .10, out + .10, bevel=.002)
    for side in pipes:
        s = .22 if side == "left" else w.long - .22
        w.tube(mat, [(s, y - .03, out + .02), (s, y - .20, out + .02), (s, y - .52, .10), (s, foot + .34, .10), (s, foot + .20, .22)], .042, 9)
        for h in np.arange(foot + .7, y - .7, 1.9): w.box("steel_dark", s - .06, s + .06, h - .02, h + .02, -.01, .148, bevel=.003); w.tube(mat, [(s, h + .04, .10), (s, h + .13, .10)], .050, 9)


def corners(w, mat, d=0.062, t=0.13, high=None):
    """Upright boards that close the corners; each side does its own two."""
    for a, b in ((-d, t), (w.long - t, w.long + d)): w.box(mat, a, b, 0, high or w.high, -.01, d)


def rakes(w, mat):
    """Boards under the slope of the roof on a gable."""
    a, b, c = np.array([-.05, w.high - .13]), np.array([w.long / 2, w.high + w.ridge - .13]), np.array([w.long + .05, w.high - .13])
    for p, q in ((a, b), (b, c)):
        v = q - p; w.m.box(mat, (np.hypot(*v), .20, .07), w.at(*(p + q) / 2, .035), w.rot @ solids.euler(0, 0, math.degrees(math.atan2(v[1], v[0]))), bevel=.008, wear=.6)


def louvre(w, mat, s, h, wide=0.9, high=0.9):
    """A vent high in the gable."""
    for a, b, lo, hi in ((s - wide / 2 - .09, s - wide / 2, h - high / 2, h + high / 2), (s + wide / 2, s + wide / 2 + .09, h - high / 2, h + high / 2), (s - wide / 2 - .12, s + wide / 2 + .12, h + high / 2, h + high / 2 + .09), (s - wide / 2 - .12, s + wide / 2 + .12, h - high / 2 - .09, h - high / 2)): w.box(mat, a, b, lo, hi, -.01, .11)
    w.quads("steel_dark", [[(s - wide / 2, h - high / 2, .003), (s + wide / 2, h - high / 2, .003), (s + wide / 2, h + high / 2, .003), (s - wide / 2, h + high / 2, .003)]], 0, 1)
    for y in np.arange(h - high / 2 + .06, h + high / 2 - .02, .11): w.quads(mat, [[(s - wide / 2 - .005, y - .035, .085), (s + wide / 2 + .005, y - .035, .085), (s + wide / 2 + .005, y + .045, .012), (s - wide / 2 - .005, y + .045, .012)]], .3, .3)


def panes(w, count, floors, side):
    """Middles of the windows down a long side, in the order back.py has them, as (s, h, number)."""
    n = 0
    for f in range(floors):
        for i in range(count):
            for s in ("west", "east"):
                if s == side: b = w.long * (i + .5) / count; yield (b if side == "east" else w.long - b), w.high * (f + .55) / floors, n
                n += 1


def gabled(L, name, house, wall, trim, shutter, count, floors, seed, pipes, extra=None):
    """A long house with windows down both sides and a door in its south gable."""
    m = solids.Mesh(); w_, l_, ridge = house[4], house[5], house[7]
    rng = np.random.default_rng(seed)
    for k, side in enumerate(("east", "west", "south", "north")):
        w = Wall(m, house, side); holes, sills = [], []
        if side in ("east", "west"):
            for s, h, n in panes(w, count, floors, side):
                casing(w, trim, s, h, 1.5, 1.5); holes.append((s - .80, s + .80, h - .84, h + .80)); sills.append((s - .9, s + .9, h - .9))
                pick = rng.random()
                if h < 3 and shutter and l_ / count > 3.2 and pick < .8:
                    for e in ((-1, 1) if pick < .55 else (rng.choice((-1, 1)),)):
                        a = s + e * .90; b = a + e * .76; leaf(w, shutter, min(a, b), max(a, b), h - .74, h + .74, .045, 5, .024, e, seed=seed + n)
            eaves(w, w_, ridge, .5, pipes=pipes.get(side, ()))
        elif side == "south":
            s = w_ * .7; door(w, trim, s, 1.3, 2.2, seed=seed); holes.append((s - .78, s + .78, 0, 2.35))
            if extra: extra(w, holes, sills)
        if ridge and side in ("south", "north"):
            y = w.high + ridge * .42; louvre(w, trim, w.long / 2, y); holes.append((w.long / 2 - .50, w.long / 2 + .50, y - .50, y + .50)); rakes(w, trim)
        if wall: wall(w, holes, sills, seed + k)
        corners(w, trim)
    L.mesh(m, solid=False, name=name)


def loading(w, holes, sills):
    """The red shed's sliding door, on its rail, with nobody left to slide it."""
    a, b, hi = .55, 3.15, 2.75
    holes.append((a - .02, b + .02, 0, hi + .02))
    for x in (a - .12, b): w.box("paint_cream", x, x + .12, 0, hi, -.01, .10)
    w.box("paint_cream", a - .16, b + .16, hi - .02, hi + .16, -.01, .12)
    w.quads("steel_dark", [[(a, 0, .004), (b, 0, .004), (b, hi, .004), (a, hi, .004)]], 0, 1)
    w.box("steel_dark", a - .3, b + 1.2, hi + .16, hi + .24, .05, .17); w.box("steel_dark", a - .3, b + 1.2, hi + .17, hi + .22, -.01, .06)
    mid = a + 1.32
    for k, (s0, s1, d) in enumerate(((a + .02, mid, .05), (mid - .06 + .10, b - .02, .085))):
        leaf(w, "paint_cream", s0, s1, .06, hi - .05, d, 7, .03, 1 - 2 * k, seed=40 + k); w.box("steel_dark", (s0 + s1) / 2 - .05, (s0 + s1) / 2 + .05, hi - .25, hi + .22, d + .055, d + .075)
        w.box("steel_dark", s1 - .16 if k == 0 else s0 + .10, s1 - .10 if k == 0 else s0 + .16, 1.0, 1.32, d + .025, d + .062)


def workshop(L):
    m = solids.Mesh(); house = (57, -23, BASE + .3, 6, 16, 14, 5.4, 0)
    for k, side in enumerate(("east", "west", "south", "north")):
        w = Wall(m, house, side); holes = []
        if side == "east":
            s, wide, hi = 8.0, 5.0, 4.4; holes.append((s - 2.5, s + 2.5, 0, hi)); a, b = s - 2.5, s + 2.5     # the big orange slab, .095 out
            for x in (a - .18, b): w.box("steel_dark", x, x + .18, 0, hi + .1, -.01, .16)
            w.box("steel_dark", a - .6, b + 2.4, hi, hi + .16, -.01, .22)
            for i in range(20): x = a + .125 + i * .25; w.box("paint_orange", x - .05, x + .05, .02, hi - .04, .08, .118, bevel=.012, wear=.9, grime=.1)
            for y in (.35, 2.1, 3.9): w.box("paint_orange", a + .02, b - .02, y - .07, y + .07, .09, .140, wear=.9)
            w.box("steel_dark", s - .015, s + .015, .02, hi - .04, .09, .145); w.tube("steel", [(s + .3, 1.0, .10), (s + .3, 1.0, .20), (s + .3, 1.45, .20), (s + .3, 1.45, .10)], .014, 6)
        if side in ("south", "north"):
            # The saw-tooth: highest at the west end of every bay
            w.ridge = (lambda s: 2.3 * (1 - (np.minimum(s, 15.999) % 4) / 4)) if side == "south" else (lambda s: 2.3 * ((np.maximum(s, .001) % 4) / 4 + (np.maximum(s, .001) % 4 == 0)))
        ribs(w, "steel_galv", holes, seed=60 + k, pitch=.30, dents=9); corners(w, "steel_dark", .066, .10)
        w.box("steel_galv", 0, w.long, -.02, .05, -.01, .075)
    L.mesh(m, solid=False, name="CladWorkshop")


def boxes(L):
    """The headframe's two sheds and the three containers in the yard."""
    c, s = math.cos(math.radians(6)), math.sin(math.radians(6)); m = solids.Mesh()
    put = lambda x, y: (34 + x * c - y * s, -19 + x * s + y * c)
    for house, mat, k in (((*put(0, 1), BASE + .5, 6, 6, 7, 5.0, 0), "steel_galv", 80), ((*put(0, -14.5), BASE - .2, 6, 5, 5, 4.4, 0), "paint_red", 90)):
        for i, side in enumerate(("east", "west", "south", "north")): w = Wall(m, house, side); ribs(w, mat, seed=k + i, pitch=.30, dents=4); corners(w, "steel_dark", .06, .09); w.box("steel_dark", -.06, w.long + .06, w.high - .10, w.high + .02, -.01, .075)
    for (x, y, turn, mat, z), k in zip(((48, -37, 12, "paint_red", 1.3), (42, -38, 4, "steel_galv", 1.3), (46, -37.6, 40, "steel_galv", 3.8)), (100, 110, 120)):
        for i, side in enumerate(("east", "west", "south", "north")):
            w = Wall(m, (x, y, BASE + z - 1.25, turn, 2.4, 6, 2.5, 0), side); post = dict(d=.05, t=.13); corners(w, mat, **post)
            w.box(mat, 0, w.long, 0, .15, -.01, .05); w.box(mat, 0, w.long, 2.38, 2.5, -.01, .05)
            if side != "south": ribs(w, mat, [(0, .13, 0, 9), (w.long - .13, w.long, 0, 9), (0, w.long, 0, .15), (0, w.long, 2.38, 9)], seed=k + i, pitch=.28, deep=.034, dents=5, d=.004); continue
            for a, b in ((.14, 1.19), (1.21, 2.26)):
                w.box(mat, a, b, .17, 2.36, -.01, .035)
                for e in (.27, .73): t = a + (b - a) * e; w.tube("steel_galv", [(t, .12, .065), (t, 2.42, .065)], .016, 6); [w.box("steel_dark", t - .05, t + .05, h - .03, h + .03, .03, .085) for h in (.3, 1.25, 2.2)]; w.box("steel_dark", t - .02, t + .20, 1.02, 1.06, .055, .085)
    L.mesh(m, solid=False, name="CladSheds")


def build(L, cottage):
    """cottage: height of the foot of its walls."""
    cream = lambda w, holes, sills, seed: boards(w, "paint_cream", holes, sills, seed)
    red = lambda w, holes, sills, seed: ribs(w, "paint_red", holes, sills, seed, dents=8)
    gabled(L, "CladBlock", (41, 4, BASE + .4, 6, 12, 27, 7.2, 3.4), cream, "paint_teal", "paint_teal", 6, 2, 20, dict(east=("left", "right"), west=("left",)))
    gabled(L, "CladShed", (60.5, 7, BASE + .4, 6, 8.5, 21, 3.4, 2.4), red, "paint_cream", None, 5, 1, 30, dict(east=("right",), west=("left", "right")), loading)
    gabled(L, "CladCottage", (52, 95, cottage, 12, 5.5, 8, 2.9, 1.9), None, "paint_teal", "paint_teal", 2, 1, 50, dict(east=("left",), west=("right",)))
    workshop(L); boxes(L)
