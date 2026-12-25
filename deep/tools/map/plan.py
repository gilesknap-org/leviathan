"""Draws the map of a level from what world/build/plan_dump.gd read out of it. See map.sh.

A level is cut into storeys (pieces of floor that never lie above each other), and a storey into patches: a room, or a
stretch of cave. A patch is what the player uncovers at a time. Each storey becomes a small picture:

  shape  R  metres to the nearest wall, hidden places taken as solid; inside is over 128, STEP of a metre each
         G  the same with the hidden places open
         B  height of the floor, over the storey's own range
         A  water over the floor
  marks  R, G  number of the nearest patch, from 1, low byte first
         B  the hidden place that is near, from 1
         A  bit 0 built by people, bit 1 stairs
"""
import collections
import json
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage import draw, measure, morphology, segmentation

from rooms import ROOMS

HERE = Path(__file__).resolve().parent
WORK = HERE / ".tools"
STEP = 1 / 30
REACH = 4.0             # how far outside a wall the picture still knows whose wall it is

# paper: a printed plan of Halden's, or a page of Marlow's. cell: metres to a dot. span: how much one storey may climb.
# room: patches grow no longer than this. gap: storeys closer than this in height are one.
LEVELS = {
    "l1_station": dict(paper="plan", cell=0.3, span=5.0, room=16, gap=2.4),
    "kettle": dict(paper="plan", cell=0.2, span=3.0, room=16, gap=2.4),
    "heights": dict(paper="plan", cell=0.3, span=5.0, room=18, gap=2.6),
    "l2_workings": dict(paper="plan", cell=0.3, span=6.0, room=14, gap=3.0),
    "l3_cisterns": dict(paper="sketch", cell=0.35, span=8.0, room=12, gap=4.0),
    "topside": dict(paper="sketch", cell=0.6, span=90.0, room=22, gap=30.0),
    "l4_fever": dict(paper="sketch", cell=0.4, span=9.0, room=13, gap=5.0),
    "garden": dict(paper="sketch", cell=0.4, span=16.0, room=15, gap=8.0),
    "l5_engine": dict(paper="sketch", cell=0.4, span=8.0, room=13, gap=5.0),
}


class Floor:
    """The walkable polygons, which of them hang together, and a way to ask about places."""

    def __init__(self, d, cell):
        self.d, self.cell = d, cell
        self.V = np.array(d["verts"], float)
        self.P = d["polys"]
        n = len(self.P)
        self.lo = np.floor(self.V.min(0)[[0, 2]] / cell - 2) * cell
        names, weld = {}, []
        for v in self.V:
            weld.append(names.setdefault(tuple(np.round(v, 2)), len(names)))
        self.edges, seen = [], {}
        for i, p in enumerate(self.P):
            for a, b in zip(p, p[1:] + p[:1]):
                k = (min(weld[a], weld[b]), max(weld[a], weld[b]))
                if k in seen:
                    self.edges.append((seen[k], i, float(np.linalg.norm(self.V[a] - self.V[b]))))
                else:
                    seen[k] = i
        self.mid, self.area, self.slope = np.zeros((n, 3)), np.zeros(n), np.zeros(n)
        self.dots = []
        for i, p in enumerate(self.P):
            q = self.V[p]
            self.mid[i] = q.mean(0)
            nrm = sum((np.cross(q[k] - q[0], q[k + 1] - q[0]) for k in range(1, len(p) - 1)), np.zeros(3))
            self.area[i] = abs(nrm[1]) / 2
            self.slope[i] = np.degrees(np.arccos(min(abs(nrm[1]) / max(np.linalg.norm(nrm), 1e-9), 1)))
            self.dots.append(self._raster(q))
        g = np.array([x[1:4] for x in d["ground"]], float)
        self.tree, self.of = cKDTree(g * [1, 1.5, 1]), [x[0] for x in d["ground"]]
        made = np.zeros((n, 2))
        for x in d["ground"]:
            made[x[0], x[4]] += 1
        self.made = made[:, 1] > made[:, 0]

    def _raster(self, q):
        """Dots of the grid in a polygon, and the floor's height at each."""
        c = (q[:, [2, 0]] - self.lo[::-1]) / self.cell - 0.5
        rr, cc = draw.polygon(c[:, 0], c[:, 1])
        if len(rr) == 0:
            rr, cc = np.round(c[:, 0]).astype(int), np.round(c[:, 1]).astype(int)
        A = np.c_[q[:, 0], q[:, 2], np.ones(len(q))]
        s, *_ = np.linalg.lstsq(A - A.mean(0) * [1, 1, 0], q[:, 1], rcond=None)
        m = A.mean(0)
        x, z = self.lo[0] + (cc + .5) * self.cell - m[0], self.lo[1] + (rr + .5) * self.cell - m[1]
        return rr, cc, np.clip(s[0] * x + s[1] * z + s[2], q[:, 1].min(), q[:, 1].max())

    def near(self, p, reach=2.5):
        dist, i = self.tree.query(np.array(p, float) * [1, 1.5, 1])
        return self.of[i] if dist < reach else None


class Sets:
    def __init__(self, n):
        self.up = list(range(n))

    def find(self, a):
        while self.up[a] != a:
            self.up[a] = self.up[self.up[a]]
            a = self.up[a]
        return a

    def join(self, a, b):
        if a is not None and b is not None:
            self.up[self.find(a)] = self.find(b)


def ladder_ends(k):
    x, y, z = k["pos"]
    r = np.radians(k["yaw"])
    fx, fz = -np.sin(r), -np.cos(r)
    return (x - fx * .5, y, z - fz * .5), (x + fx, y + k["size"][1] - .5, z + fz)


def inside(box, p, grow=0.0):
    """Whether points lie in a turned box."""
    p = np.atleast_2d(p) - np.array(box["pos"])
    r = np.radians(box["yaw"])
    x, z = p[:, 0] * np.cos(r) - p[:, 2] * np.sin(r), p[:, 0] * np.sin(r) + p[:, 2] * np.cos(r)
    s = np.array(box["size"]) / 2 + grow
    return (abs(x) < s[0]) & (abs(p[:, 1]) < s[1] + .3) & (abs(z) < s[2])


def used(F, d):
    """Floor the player can come to from the start, and what is on its own inside a named place."""
    S = Sets(len(F.P))
    for a, b, _ in F.edges:
        S.join(a, b)
    part = np.array([S.find(i) for i in range(len(F.P))])
    plain, ways = collections.defaultdict(set), collections.defaultdict(set)
    for k in d["links"]:
        a, b = F.near(k["a"]), F.near(k["b"])
        if a is not None and b is not None:
            for w in (ways, plain) if k["kind"] != "drop" else (ways,):
                w[part[a]].add(part[b])
                if k["both"]:
                    w[part[b]].add(part[a])
    for k in d["ladders"]:
        a, b = map(F.near, ladder_ends(k))
        if a is not None and b is not None:
            for w in (ways, plain):
                w[part[a]].add(part[b])
                w[part[b]].add(part[a])

    def reached(ways, from_):
        todo, seen = [part[i] for i in from_ if i is not None], set()
        while todo:
            p = todo.pop()
            if p not in seen:
                seen.add(p)
                todo += ways[p]
        return np.isin(part, list(seen))
    start = F.near(d["start"], 6)
    home = reached(ways, [start])
    # where people are meant to come: from any door or thing put there, without a scramble. No roofs and no cliff tops
    beside = [(k["pos"][0] + np.sin(np.radians(k["yaw"])) * t, k["pos"][1], k["pos"][2] + np.cos(np.radians(k["yaw"])) * t) for k in d["doors"] for t in (1, -1)]
    F.plain = reached(plain, [start] + [F.near(p, 2) for p in d["spots"] + beside])
    keep = home.copy()
    held = np.zeros(len(F.P), bool)
    for box in d["zones"] + d["secrets"]:
        held |= inside(box, F.mid)
    under = collections.defaultdict(list)
    for i in np.flatnonzero(home):
        rr, cc, y = F.dots[i]
        for r, c, h in zip(rr[::3], cc[::3], y[::3]):
            under[r // 3, c // 3].append(h)
    for p in np.unique(part[~home]):
        own = np.flatnonzero(part == p)
        a = F.area[own].sum()
        if a < 3 or F.area[own][held[own]].sum() < .6 * a:
            continue
        # the top of a room or of a shelf is no place
        low = [min([y - h for h in under[r // 3, c // 3] if y - h > .6] or [99]) for i in own for r, c, y in zip(*F.dots[i])]
        if np.mean(np.array(low) < 4.6) < .5:
            keep[own] = True
    return keep, home


def storeys(F, keep, cfg):
    """Joins polygons, level ones first, as long as nothing comes to lie over itself."""
    n = len(F.P)
    S = Sets(n)
    grid = {}
    for i in np.flatnonzero(keep):
        g = {}
        for r, c, y in zip(*F.dots[i]):
            k = (r // 2, c // 2)
            a = g.get(k)
            g[k] = (min(a[0], y), max(a[1], y)) if a else (y, y)
        grid[i] = g
    low, high = {i: F.V[F.P[i], 1].min() for i in grid}, {i: F.V[F.P[i], 1].max() for i in grid}

    def clash(a, b, gap=1.0):
        a, b = (a, b) if len(a) < len(b) else (b, a)
        return sum(1 for k, v in a.items() if k in b and (v[0] - b[k][1] > gap or b[k][0] - v[1] > gap)) > 1

    def merge(a, b):
        A, B = grid[a], grid[b]
        if len(A) > len(B):
            a, b, A, B = b, a, B, A
        for k, v in A.items():
            w = B.get(k)
            B[k] = (min(v[0], w[0]), max(v[1], w[1])) if w else v
        low[b], high[b] = min(low[a], low[b]), max(high[a], high[b])
        S.up[a] = b
        del grid[a]

    order = sorted((e for e in F.edges if keep[e[0]] and keep[e[1]]), key=lambda e: (round(max(F.slope[e[0]], F.slope[e[1]]) / 8), -e[2]))
    for a, b, _ in order:
        a, b = S.find(a), S.find(b)
        if a != b and max(high[a], high[b]) - min(low[a], low[b]) <= cfg["span"] and not clash(grid[a], grid[b]):
            merge(a, b)
    mean = lambda g: np.mean([(v[0] + v[1]) / 2 for v in grid[g].values()])
    # then pieces at about the same height share a sheet
    sheets = []
    for g in sorted(grid, key=lambda g: -len(grid[g])):
        y = mean(g)
        gap = cfg["gap"] * (1.8 if len(grid[g]) * F.cell ** 2 * 4 < 120 else 1)
        fit = sorted((abs(s["y"] - y), k) for k, s in enumerate(sheets) if abs(s["y"] - y) < gap and not clash(s["grid"], grid[g]))
        if fit:
            s = sheets[fit[0][1]]
            w = len(s["grid"]), len(grid[g])
            s["y"] = (s["y"] * w[0] + y * w[1]) / sum(w)
            s["grid"].update(grid[g])
            s["of"].add(g)
        else:
            sheets.append(dict(y=y, grid=dict(grid[g]), of={g}))
    sheets.sort(key=lambda s: -s["y"])
    return [[i for i in np.flatnonzero(keep) if S.find(i) in s["of"]] for s in sheets]


def disc(r):
    k = int(np.ceil(r))
    y, x = np.mgrid[-k:k + 1, -k:k + 1]
    return x * x + y * y <= r * r + .1


def corner(F, r, c):
    return F.lo[0] + (c + .5) * F.cell, F.lo[1] + (r + .5) * F.cell


def paint(F, rr, cc, size):
    m = np.zeros(size, bool)
    m[rr, cc] = True
    return m


def box_dots(F, box, size, grow=0.0):
    """Dots of the grid under a turned box."""
    r0, c0 = np.mgrid[0:size[0], 0:size[1]]
    x, z = corner(F, r0.ravel(), c0.ravel())
    flat = dict(box, size=[box["size"][0] + grow * 2, 1e6, box["size"][2] + grow * 2])
    return inside(flat, np.c_[x, 0 * x + box["pos"][1], z]).reshape(size)


def touching(lab):
    """How many dots of edge each pair of patches shares."""
    out = collections.Counter()
    for a, b in ((lab[1:], lab[:-1]), (lab[:, 1:], lab[:, :-1])):
        on = (a != b) & (a > 0) & (b > 0)
        for p, q in zip(np.minimum(a[on], b[on]), np.maximum(a[on], b[on])):
            out[int(p), int(q)] += 1
    return out


def patches(open_, held, named, cfg, cell):
    """Rooms: those that have a name are one each; the other floor is cut at its narrow places, and again where it is wide."""
    lab, n = np.zeros(open_.shape, np.int32), 0
    for m in named:
        n += 1
        lab[m] = n
    for h in np.unique(held[open_]):
        part = open_ & (held == h) & (lab == 0)
        if h > 0:
            n += 1
            lab[part] = n
            continue
        deep = ndimage.gaussian_filter(ndimage.distance_transform_edt(part), 1) * cell
        top = morphology.h_maxima(deep, .5 if cfg["paper"] == "plan" else .8)
        cut = segmentation.watershed(-deep, measure.label(top), mask=part)
        for k in range(1, cut.max() + 1):
            rr, cc = np.nonzero(cut == k)
            if len(rr) == 0:
                continue
            want = int(np.ceil(len(rr) * cell ** 2 / (cfg["room"] ** 2 * (1.0 if cfg["paper"] == "plan" else .7))))
            long = max(np.ptp(rr), np.ptp(cc)) * cell / cfg["room"]
            want = max(want, int(np.ceil(long * .8))) if long > 1.5 else want
            if want > 1:
                rng = np.random.default_rng(k)
                pts = np.c_[rr, cc].astype(float)
                mid = pts[rng.choice(len(pts), want, replace=False)]
                for _ in range(25):
                    near = cKDTree(mid).query(pts)[1]
                    mid = np.array([pts[near == j].mean(0) if (near == j).any() else mid[j] for j in range(want)])
            else:
                near = np.zeros(len(rr), int)
            for j in range(near.max() + 1):
                m = np.zeros(open_.shape, bool)
                m[rr[near == j], cc[near == j]] = True
                bits, c = ndimage.label(m)
                lab[bits > 0] = bits[bits > 0] + n
                n += c
    # scraps go to the neighbour they share most with
    small = (7 if cfg["paper"] == "plan" else 14) / cell ** 2
    while True:
        size = np.bincount(lab.ravel(), minlength=lab.max() + 1)
        kind = np.zeros(lab.max() + 1, int)
        kind[lab[open_]] = held[open_]
        pairs = touching(lab)
        best = {}
        for (a, b), w in pairs.items():
            for p, q in ((a, b), (b, a)):
                if len(named) < p and size[p] < small and kind[p] == kind[q] == 0 and w > best.get(p, (0, 0))[0]:
                    best[p] = (w, q)
        if not best:
            break
        p = min(best, key=lambda p: size[p])
        lab[lab == p] = best[p][1]
    return segmentation.relabel_sequential(lab)[0]


def above(F, d, polys, open_, size):
    """Built rooms at head height, and the thin walls between two of them."""
    cell, fine = F.cell, .2
    room, wall = np.zeros(size, bool), np.zeros(size, bool)
    clear, walls = (np.array(d[k], int).reshape(-1, n) for k, n in (("clear", 3), ("walls", 5)))
    dot = lambda x, z: (((z - F.lo[1]) / cell).astype(int), ((x - F.lo[0]) / cell).astype(int))
    q = clear[np.isin(clear[:, 2], polys)]
    for dx in (0, .1):                         # that grid is finer or coarser than this one
        for dz in (0, .1):
            room[dot(q[:, 0] * fine + dx, q[:, 1] * fine + dz)] = True
    # a wall is thin where the other side of it is stopped too, coming the other way
    w = walls[np.isin(walls[:, 4], polys)]
    hits = {tuple(e[:4]) for e in w}
    both = []
    for x, z, a, b in hits:
        for k in range(1, 5):
            if (x + a * k, z + b * k, -a, -b) in hits:
                both.append((x * fine + a * k * fine / 2, z * fine + b * k * fine / 2))
                break
    if both:
        both = np.array(both)
        r, c = (both[:, 1] - F.lo[1]) / cell - .5, (both[:, 0] - F.lo[0]) / cell - .5
        for i in (np.floor, np.ceil):
            for j in (np.floor, np.ceil):
                wall[i(r).astype(int), j(c).astype(int)] = True
        bits, _ = ndimage.label(wall, np.ones((3, 3)))
        for k, q in enumerate(ndimage.find_objects(bits)):
            if max(e.stop - e.start for e in q) * cell < 1.5:
                wall[q] &= bits[q] != k + 1
    return room, wall & ~open_


def outline(mask, cell, soft):
    d = np.where(mask, ndimage.distance_transform_edt(mask) - .5, .5 - ndimage.distance_transform_edt(~mask)) * cell
    return ndimage.gaussian_filter(d, soft)


def spread(a, mask):
    """Every dot takes the value of the nearest one in `mask`."""
    return a[tuple(ndimage.distance_transform_edt(~mask, return_distances=False, return_indices=True))]


def make(id):
    cfg = LEVELS[id]
    d = json.loads((WORK / f"{id}.json").read_text())
    F = Floor(d, cfg["cell"])
    cell = F.cell
    keep, home = used(F, d)
    sheets = storeys(F, keep, cfg)
    size = [max(F.dots[i][k].max() for i in np.flatnonzero(keep)) for k in (0, 1)]
    rooms = []
    for p in d["puzzles"]:                     # no enemy may walk there, so the navigation has none of it
        w, h, l = p["size"]
        r = np.radians(p["yaw"])
        x, y, z = p["pos"]
        rooms.append(dict(pos=[x - np.sin(r) * l / 2, y, z - np.cos(r) * l / 2], size=[w, h, l], yaw=p["yaw"], door=p["pos"]))
    pad = int(REACH / cell) + 2
    size = [size[0] + 2 * pad + int(14 / cell), size[1] + 2 * pad + int(14 / cell)]
    F.lo = F.lo - pad * cell
    F.dots = [(r + pad, c + pad, y) for r, c, y in F.dots]

    out, runs, blob = dict(id=id, paper=cfg["paper"], cell=cell, storeys=[], patches=[], ways=[], doors=[]), [], []
    secrets, zones = d["secrets"], d["zones"]
    taken = set()
    where = [None] * len(F.P)                  # storey and patch of every polygon
    for s, polys in enumerate(sheets):
        open_, y, made = np.zeros(size, bool), np.zeros(size), np.zeros(size, bool)
        for i in sorted(polys, key=lambda i: F.mid[i, 1]):
            r, c, h = F.dots[i]
            open_[r, c], y[r, c], made[r, c] = True, h, F.made[i]
        rooms_, walls_ = above(F, d, polys, open_, size) if cfg["paper"] == "plan" else (None, None)
        y, made = spread(y, open_), spread(made, open_)
        known = ndimage.distance_transform_edt(~open_) * cell
        soft_ = ndimage.binary_closing(np.pad(open_, 9), disc(.35 / cell))[9:-9, 9:-9] | (known <= .4)
        if cfg["paper"] == "plan":
            # built walls keep their corners, and what stands about in a room is not on its plan
            hard = open_ | rooms_
            full = ndimage.binary_closing(np.pad(hard, 9), np.ones((int(1.1 / cell) | 1,) * 2))[9:-9, 9:-9] & ~hard
            bits, _ = ndimage.label(full, np.ones((3, 3)))
            for k, q in enumerate(ndimage.find_objects(bits)):
                if max(e.stop - e.start for e in q) * cell < 1.5:
                    hard[q] |= bits[q] == k + 1
            hard = (ndimage.binary_opening(hard, np.ones((int(.8 / cell) | 1,) * 2)) & ~walls_) | open_
            open_ = np.where(made, hard, soft_)
        else:
            open_ = soft_
        bits, n = ndimage.label(~open_)
        hole = np.bincount(bits.ravel()) * cell ** 2 < (5 if cfg["paper"] == "plan" else 7)
        hole[0] = False
        open_ |= hole[bits]
        for room in rooms:
            at = F.near(room["door"], 6)
            if (at in polys) if at is not None else s == 0:
                m = box_dots(F, room, size, .1)
                r = np.radians(room["yaw"])    # and the bit of passage through its wall
                x, _, z = room["door"]
                m |= box_dots(F, dict(pos=[x + np.sin(r) * .7, 0, z + np.cos(r) * .7], size=[2, 1, 2.2], yaw=room["yaw"]), size)
                y[m & ~open_], made[m & ~open_] = room["pos"][1], True
                open_ |= m
        mean = float(np.average(F.mid[polys, 1], weights=F.area[polys] + .01))
        held = np.zeros(size, int)
        for j, box in enumerate(secrets):
            m = box_dots(F, box, size, .3) & (abs(y - box["pos"][1]) < box["size"][1] / 2 + .8)
            on = m & open_
            if on.sum() * cell ** 2 < 2:
                # a place reached on hands and knees, or by a rung: the box itself is the plan
                if j in taken or any(inside(box, F.mid[q]).any() and (F.area[q] * inside(box, F.mid[q])).sum() > 3 for q in sheets if q is not polys) or \
                        abs(mean - box["pos"][1]) > min(abs(float(np.average(F.mid[q, 1], weights=F.area[q] + .01)) - box["pos"][1]) for q in sheets) + .01:
                    continue
                on = box_dots(F, box, size, -.3) & ~open_
                y[on] = box["pos"][1] - box["size"][1] / 2
                open_ |= on
            taken.add(j)
            edge = ndimage.binary_dilation(on) & open_ & ~on
            rim = on & ~ndimage.binary_erosion(on)
            held[on] = j + 1 if edge.sum() < .3 * max(rim.sum(), 1) else 0
            if (held == j + 1).sum() == 0:
                secrets[j]["open"] = True
        x, z = corner(F, *np.mgrid[0:size[0], 0:size[1]])
        level_y = np.where(open_, y, spread(y, open_))
        named = [open_ & (held == 0) & (x > x0) & (x < x1) & (z > z0) & (z < z1) & (abs(level_y - y0) < .7) for _, x0, z0, x1, z1, y0 in ROOMS.get(id, [])]
        lab = patches(open_, held, [m for m in named if m.sum() * cell ** 2 > 4], cfg, cell)
        base = len(out["patches"])
        y = ndimage.gaussian_filter(np.where(open_, y, spread(y, open_)), .8 if cfg["paper"] == "plan" else 2.0)
        low, high = float(y[open_].min()), float(y[open_].max()) + .01
        deep = ndimage.distance_transform_edt(open_) * cell
        wet = np.zeros(size)
        for w in d["waters"]:
            r0, r1 = (np.array([w["z0"], w["z1"]]) - F.lo[1]) / cell
            c0, c1 = (np.array([w["x0"], w["x1"]]) - F.lo[0]) / cell
            q = slice(max(int(r0), 0), max(int(r1), 0)), slice(max(int(c0), 0), max(int(c1), 0))
            wet[q] = np.maximum(wet[q], np.where(w["y"] - y[q] < 14, np.clip(w["y"] - y[q], 0, 3), 0))
        slope = np.hypot(*np.gradient(y, cell))
        for k in range(1, lab.max() + 1):
            m = lab == k
            inner = ndimage.distance_transform_edt(np.pad(m, 1))[1:-1, 1:-1]
            # a name stands where there is the most room for it to the left and to the right
            left = np.maximum.accumulate(np.where(m, 0, np.arange(size[1])), 1)
            right = np.minimum.accumulate(np.where(m, size[1], np.arange(size[1]))[:, ::-1], 1)[:, ::-1]
            across = np.arange(size[1])
            side = np.minimum(np.minimum(across - left, right - across), 9 / cell)
            r, c = np.unravel_index(np.argmax(np.where(m, side * .6 + np.minimum(inner, 5 / cell), -1)), size)
            x, z = corner(F, r, c)
            rr, cc = np.nonzero(m)
            px, pz = corner(F, rr, cc)
            pts = np.c_[px, y[rr, cc] + .5, pz]
            best = [(inside(b, pts).mean(), -np.prod(b["size"]), j) for j, b in enumerate(zones)]
            best = [b for b in best if b[0] > .35]
            hid = np.bincount(held[m]).argmax()
            out["patches"].append(dict(storey=s, low=round(float(y[m].min()), 2), high=round(float(y[m].max()), 2), area=round(float(m.sum() * cell ** 2), 1),
                at=[round(x, 2), round(float(y[r, c]), 2), round(z, 2)], room=round(float(inner.max() * cell), 2), wide=round(float(side[r, c] * cell * 2), 1),
                zone=max(best, key=lambda b: (round(b[0], 1), b[1]))[2] if best else -1, secret=int(hid) - 1, made=bool(made[m].mean() > .5), plain=bool(hid > 0), near=[]))
            # for the view of all places together: runs of whole metres
            cells = collections.defaultdict(set)
            for a, b in zip(np.floor(px).astype(int), np.floor(pz).astype(int)):
                cells[int(b)].add(int(a))
            for b, row in cells.items():
                row = sorted(row)
                first = last = row[0]
                for a in row[1:] + [None]:
                    if a != last + 1 if a is not None else True:
                        runs.append([base + k - 1, first, b, last - first + 1])
                        first = a
                    last = a
        for i in polys:
            r, c, _ = F.dots[i]
            k = np.bincount(lab[r, c]).argmax()
            where[i] = base + int(k) - 1 if k else None
            if k and F.plain[i]:
                out["patches"][base + k - 1]["plain"] = True
        wide = (5 if cfg["paper"] == "plan" else 3.5) / cell
        for (a, b), w in touching(lab).items():
            if w > wide and out["patches"][base + a - 1]["secret"] == out["patches"][base + b - 1]["secret"] == -1:
                out["patches"][base + a - 1]["near"].append(base + b - 1)
                out["patches"][base + b - 1]["near"].append(base + a - 1)
        soft = .6 if cfg["paper"] == "plan" else 1.1
        all_open, shut = outline(open_, cell, soft), outline(open_ & (held == 0), cell, soft)
        number = np.where(spread(lab, lab > 0) > 0, spread(lab, lab > 0) + base, 0)
        hid = spread(held, held > 0) if (held > 0).any() else held
        far = ndimage.distance_transform_edt(held == 0) * 0 if not (held > 0).any() else ndimage.distance_transform_edt(~(held > 0)) * cell
        hid = np.where(far < REACH, hid, 0)
        r1, r0 = np.nonzero(open_.any(1))[0][[-1, 0]]
        c1, c0 = np.nonzero(open_.any(0))[0][[-1, 0]]
        q = slice(max(r0 - pad, 0), r1 + pad), slice(max(c0 - pad, 0), c1 + pad)
        byte = lambda a: np.clip(np.round(a), 0, 255).astype(np.uint8)
        shape = np.stack([byte(128 + shut / STEP), byte(128 + all_open / STEP), byte((y - low) / (high - low) * 255), byte(wet / 3 * 255)], -1)[q]
        built = np.array([0] + [int(p["made"]) for p in out["patches"][base:]], np.uint8)[spread(lab, lab > 0)]
        marks = np.stack([number & 255, number >> 8, hid, built + 2 * ((slope > .3) & (built > 0))], -1).astype(np.uint8)[q]
        out["storeys"].append(dict(y=round(mean, 2), low=round(low, 2), high=round(high, 2), w=shape.shape[1], h=shape.shape[0],
            x=round(float(F.lo[0] + q[1].start * cell), 3), z=round(float(F.lo[1] + q[0].start * cell), 3)))
        blob += [shape.tobytes(), marks.tobytes()]

    P = out["patches"]
    # stairs and ladders. Where a cave only goes on under the next sheet there is no mark: the sheets themselves show it
    for k in d["stairs"]:
        low, high = k["foot"], k["top"]
        out_ = np.array([high[0] - low[0], 0, high[2] - low[2]])
        out_ /= max(np.linalg.norm(out_), .1)
        ends = [F.near(np.array(e) + out_ * t, 3.5) for e, t in ((low, -.6), ([high[0], high[1] - 1, high[2]], .6))]
        ends = [where[e] if e is not None else None for e in ends]
        if None not in ends and P[ends[0]]["storey"] != P[ends[1]]["storey"]:
            out["ways"].append(dict(kind=0, x=round((low[0] + high[0]) / 2, 2), z=round((low[2] + high[2]) / 2, 2), yaw=round(float(np.degrees(np.arctan2(-out_[0], -out_[2]))), 1), low=ends[0], high=ends[1]))
    for k in d["ladders"]:
        foot, top = (F.near(e, 4) for e in ladder_ends(k))
        foot, top = (where[e] if e is not None else None for e in (foot, top))
        if foot is None and top is None:
            continue
        out["ways"].append(dict(kind=1, x=k["pos"][0], z=k["pos"][2], yaw=round(k["yaw"], 1), low=-1 if foot is None else foot, high=-1 if top is None else top))
    for k in d["doors"]:
        r = np.radians(k["yaw"])
        x, y, z = k["pos"]
        near = [F.near((x + np.sin(r) * t, y, z + np.cos(r) * t), 3) for t in (1.0, -1.0)]
        near = sorted({where[i] for i in near if i is not None and where[i] is not None})
        if near:
            out["doors"].append(dict(x=x, z=z, yaw=round(k["yaw"], 1), wide=k["size"][0], a=near[0], b=near[-1]))
    shut = {(k["a"], k["b"]) for k in out["doors"]}
    for i, p in enumerate(P):
        p["near"] = [j for j in p["near"] if P[j]["zone"] == p["zone"] and (min(i, j), max(i, j)) not in shut]
    out["rooms"] = []
    for title, x0, z0, x1, z1, y0 in ROOMS.get(id, []):
        own = [i for i, p in enumerate(P) if x0 < p["at"][0] < x1 and z0 < p["at"][2] < z1 and abs(p["at"][1] - y0) < .7 and p["secret"] < 0]
        if not own:
            print(id, "NO FLOOR for", title)
            continue
        own.sort(key=lambda i: -P[i]["area"])
        out["rooms"].append(dict(title=title, at=[(x0 + x1) / 2, y0, (z0 + z1) / 2], wide=x1 - x0, patches=own))
        for i in own:
            P[i]["named"] = True
    for p in P:
        p.setdefault("named", False)
    out["zones"] = [dict(name=z["name"], title=z["title"], announce=z["announce"]) for z in zones]
    out["secrets"] = [dict(key=z["key"], title=z["title"], at=z["pos"], open=z.get("open", False)) for z in secrets]
    out["title"] = d["title"]
    out["start"] = where[F.near(d["start"], 6)] or 0
    out["runs"] = runs
    (WORK / f"{id}.plan.json").write_text(json.dumps(out))
    (WORK / f"{id}.plan.bin").write_bytes(b"".join(blob))
    named = {p["zone"] for p in P}
    print(id, len(sheets), "storeys", len(P), "patches", sum(p["plain"] for p in P), "plain", len(runs), "runs", sum(map(len, blob)) // 1024, "kB raw; ways", len(out["ways"]), "doors", len(out["doors"]), "of", len(d["doors"]),
        "| zones with no floor:", [z["name"] for j, z in enumerate(zones) if j not in named and z["title"]], "| secrets with none:", [z["name"] for j, z in enumerate(secrets) if not z.get("open") and j not in {p["secret"] for p in P}], "open:", [z["name"] for z in secrets if z.get("open")])


if __name__ == "__main__":
    for id in sys.argv[1:]:
        make(id)
