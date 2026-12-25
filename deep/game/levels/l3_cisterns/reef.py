"""What grows along the ways of the Cisterns. Walks each route, looks for the rock on both sides, and plants shelves,
tubes, a group of stones and growth at the wall's foot, and standing water in the hollows of the floor.
Nothing here collides or stands nearer the walking line than an arm's length. See cistern_reef.gd and cistern_puddle.gd."""
import math

import numpy as np

import camps
from sets import KIT

# name, how rich, colours (0 blue, .5 green, 1 coral), (x, y, z) along the floor in walking order
ROUTES = [
    ("dip", 1.0, (0, .35), [(-14, 5.0, 60), (-14, 5.0, 55), (-14, 4.3, 50), (-12.6, 3.0, 45.5), (-10, 1.4, 41.5), (-6.8, -1.2, 36), (-3, -.2, 31), (.8, 1.5, 29.6), (3.4, 3.1, 27.4), (3.6, 4.6, 24.6), (1.5, 6, 20)]),
    ("shore_e", 1.0, (0, .55), [(5.4, 6, 20.2), (15.5, 2, 16), (19.5, 2, 6), (19.5, 2, -4), (16, 2, -13)]),
    ("shore_w", 1.0, (.1, .45), [(-5.4, 6, 20.2), (-15.5, 2, 15.6), (-19.5, 2, 6), (-19.5, 2, -4), (-16, 2, -13)]),
    ("low_door", .8, (.2, .6), [(4.5, -1.6, 20), (9, -.8, 26), (14, 1, 31), (20.5, 2.4, 37)]),
    ("stair", 1.0, (0, .3), [(-20.5, 2, 4), (-25.5, 3, 5), (-31, 3.8, 6)]),
    ("stair_up", 1.0, (0, .3), [(-39.4, 5.5, 2.8), (-44, 7.4, -.5), (-46, 9.8, -7)]),
    ("siphon", .7, (.3, .9), [(-58.5, 7.4, -9.5), (-62, 9.9, -8), (-67, 9.9, -7)]),
    ("stair_out", 1.0, (.1, .5), [(-46, 10.2, -18.8), (-46.5, 11.2, -25), (-41, 13.4, -32.5), (-31, 15.8, -35), (-22, 17.6, -32), (-15, 17.8, -29)]),
    ("terrace", .9, (.1, .6), [(-15, 17.8, -24), (-10, 17.8, -32), (0, 17.8, -35.5), (10, 17.8, -33.5), (16, 17.8, -27), (14, 17.8, -20)]),
    ("camp", .5, (.4, .6), [(1, 17.8, -36), (2, 17.9, -41), (-2, 17.9, -46), (6, 17.9, -47)]),
    ("choir_in", 1.0, (.3, .7), [(20.5, 2, 5), (27, 2.7, 6), (31, 3.4, 5)]),
    ("nave", .9, (.2, .8), [(31, 3.4, 6), (38, 3.4, 9), (45, 3.4, 5), (44, 3.4, -1), (38, 3.4, -2)]),
    ("low_way", 1.0, (.5, 1), [(40, 3.4, -4), (45.5, 5, -12), (42, 7.6, -21), (36, 10.2, -27)]),
    ("high_way", 1.0, (0, .4), [(32, 3.5, -3), (27.6, 5.8, -10), (28.4, 8.4, -18), (31, 10.8, -25)]),
    ("fifth", .8, (.7, 1), [(45.5, 5, -12), (50, 5.2, -11), (55, 5.8, -13), (59, 6.2, -20)]),
    ("loft", .9, (.2, .7), [(31, 11, -26), (28.5, 11, -32), (35, 11, -36), (41, 11, -32), (39, 11, -27)]),
    ("loft_out", 1.0, (.2, .6), [(37, 11, -36.5), (34, 12.4, -43), (25, 15, -45), (18, 17, -38.5), (14.5, 17.8, -32)]),
    ("ribs", 1.0, (.4, 1), [(-15.5, 17.8, -24), (-23, 19.3, -18.5), (-28.5, 21.8, -8), (-28.6, 24.4, 4), (-24, 27.2, 15), (-16.5, 30.4, 22.5), (-15.0, 31.8, 26.0), (-11.6, 33.2, 28.8)]),
    ("window1", .7, (0, .3), [(-28, 21.9, -7), (-20, 21.6, -5), (-15.5, 21.5, -4.4)]),
    ("window2", .7, (0, .3), [(-24.5, 27.1, 14), (-17, 27, 9)]),
    ("gallery", .9, (.1, .6), [(-10, 33.2, 28), (0, 33.2, 29.5), (10, 33.2, 27), (14, 33.2, 20), (9, 33.2, 14), (-1, 33.2, 13), (-13, 33.2, 17)]),
    ("lab_in", .9, (.4, .7), [(12, 33.2, 23.5), (16, 33.4, 25.5)]),
    ("lab", .7, (.35, .6), [(16.5, 33.4, 26.5), (20.5, 33.4, 25), (25, 33.4, 26.5), (25, 33.4, 30.5), (20, 33.4, 31.5)]),
    ("drain", .8, (.6, 1), [(-4, 26.3, 28.5), (0, 27, 32), (4, 27, 35)]),
    ("drain_out", .7, (.3, .8), [(-9.6, 26.2, 20), (-11.6, 27.4, 15.8), (-12.6, 29, 11.6)]),
    ("passage", .8, (.8, 1), [(30, 32.6, 40), (28, 30.4, 50), (20.5, 27.6, 58), (15, 25, 67), (10, 23.6, 77)]),
]
# Kept as they are: x, y, z, radius. Puzzle rooms and doors, her corner and the opening to it, the two ways off the camp
AVOID = [(23, 33.4, 17, 6.5), (1.8, 17.9, -56, 6.5), (30, 33.4, 32.5, 3.4), (26.8, 33.4, 31.9, 2.6), (23, 33.4, 22, 2.4),
         (-12.5, 17.8, -33.2, 1.8), (-7.8, 17.8, -34.8, 2.6)]     # the ways behind the drum
FOOT = {
    "shell": (("shell_cluster_large", "rock_c"), ("stalagmite", "shell_cluster_large", "frond_glow"), ("shell_cluster", "shell_cluster", "pebbles", "fungus")),
    "frond": (("rock_c", "set_roots_c"), ("frond_tall", "frond_glow", "frond_glow"), ("fungus", "fungus_tall", "shell_cluster", "pebbles")),
    "stone": (("rock_c", "set_stone_b"), ("stalagmite", "rock_a", "stalagmite"), ("pebbles", "rock_b", "fungus", "pebbles")),
    "amber": (("set_crystals_a", "set_crystals_c", "rock_c"), ("amber_cluster", "rock_a", "stalagmite"), ("amber_lump", "amber_lump", "pebbles", "rock_b")),
}


class Rock:
    """The rock round one place, so that rays are cheap."""
    def __init__(self, L, at, reach=11.0, up=8.0, step=.25):
        self.lo = np.array((at[0] - reach, at[1] - 1.6, at[2] - reach)); self.step = step
        shape = (int(2 * reach / step), int((up + 1.6) / step), int(2 * reach / step))
        self.grid = L.sample(tuple(self.lo), shape, step)[0]; self.top = np.array(shape) - 1.001

    def at(self, p):
        q = np.clip((np.asarray(p, float) - self.lo) / self.step, 0, self.top); i = q.astype(int); f = q - i; x, y, z = np.moveaxis(i, -1, 0)
        out = 0.0
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    out = out + self.grid[x + a, y + b, z + c] * np.where(a, f[..., 0], 1 - f[..., 0]) * np.where(b, f[..., 1], 1 - f[..., 1]) * np.where(c, f[..., 2], 1 - f[..., 2])
        return out

    def ray(self, a, d, far):
        d = np.asarray(d, float) / np.linalg.norm(d); t = np.arange(0, far, .12); v = self.at(np.asarray(a) + d * t[:, None])
        hit = np.nonzero((v[:-1] < 0) & (v[1:] >= 0))[0]
        if v[0] >= 0 or not len(hit):
            return None
        i = hit[0]; return np.asarray(a) + d * (t[i] + .12 * v[i] / (v[i] - v[i + 1]))

    def normal(self, p):
        e = np.eye(3) * .2; n = -np.array([self.at(p + k) - self.at(p - k) for k in e]); return n / (np.linalg.norm(n) + 1e-6)


def _stops(points, every):
    p = [np.array(q, float) for q in points]; out = []; carry = 0.0
    for a, b in zip(p, p[1:]):
        run = np.linalg.norm(b - a); d = (b - a) / run; t = carry
        while t < run:
            out.append((a + d * t, d)); t += every
        carry = t - run
    return out


def _off_line(points, p):
    """Level distance from the walking line."""
    best = 1e9
    for a, b in zip(points, points[1:]):
        a, b = np.array(a, float), np.array(b, float); ab = (b - a)[[0, 2]]; t = np.clip(np.dot((p - a)[[0, 2]], ab) / np.dot(ab, ab), 0, 1); c = a + (b - a) * t
        if abs(c[1] - p[1]) < 6: best = min(best, math.hypot(p[0] - c[0], p[2] - c[2]))
    return best


def foot(s, kind):
    """One group at the foot of a wall, in three sizes. 3 m."""
    big, mid, small = FOOT[kind]; big = [n for n in big if n in KIT]
    n = s.pick(*big); s.piece(n, 0, .35, s.rng.uniform(0, 360), loose=1, scale=1.0 if n.startswith("set_") else s.rng.uniform(.9, 1.4))
    for i, x in enumerate((-1.0, .9)): s.piece(s.pick(*mid), x, s.rng.uniform(-.1, .45), s.rng.uniform(0, 360), loose=1, scale=s.rng.uniform(.6, 1.1), collide=False)
    for x in (-1.7, -.5, .4, 1.5): s.piece(s.pick(*small), x, s.rng.uniform(-.75, -.2), s.rng.uniform(0, 360), loose=1, scale=s.rng.uniform(.6, 1.2), collide=False)


def rim(s, kind):
    """Low growth along the edge of water or of a drop: the near thing in a wide view, never higher than a knee but for one frond. 3.5 m."""
    s.piece(*{0: ("shell_cluster_large", 0, 0), 1: ("rock_a", .1, 0), 2: ("rock_c", -.1, .1)}[kind % 3], s.rng.uniform(0, 360), loose=1, scale=(.75, .8, .55)[kind % 3])
    s.piece("frond_glow", -.75, .05, s.rng.uniform(0, 360), loose=1, scale=s.rng.uniform(.5, .8), collide=False); s.piece(("fungus_tall", "frond_glow", "stalagmite")[kind % 3], .8, .1, s.rng.uniform(0, 360), loose=1, scale=.6, collide=False)
    if kind % 4 == 1: s.piece("frond_tall", -.2, -.35, s.rng.uniform(0, 360), loose=1, scale=.6, collide=False)
    for x in (-1.7, -1.2, .5, 1.3, 1.8): s.piece(s.pick("shell_cluster", "pebbles", "fungus", "shell_cluster", "rock_b"), x, s.rng.uniform(-.4, .4), s.rng.uniform(0, 360), loose=1, scale=s.rng.uniform(.4, .9), collide=False)


class Planter:
    def __init__(self, L):
        self.L = L; self.rng = np.random.default_rng(311); self.taken = []; self.puddles = []; self.count = dict(shelves=0, tubes=0, foot=0, puddles=0, drips=0, rim=0, pads=0, bare=[])
        self.busy = [n["pos"] for n in L.nodes if n["type"] in ("Pickup", "CisternPicture", "CisternLantern", "Checkpoint", "LogEntry", "PuzzleRoom", "Secret", "UpgradeBench")] + [m["pos"] for m in L.marks]
        self.lamps = [l["pos"] for l in getattr(L, "lights", [])]

    def clear(self, p, others, gap):
        return all(abs(o[1] - p[1]) > 4 or math.hypot(o[0] - p[0], o[2] - p[2]) > gap for o in others)

    def allowed(self, p, more=0.0):
        return all(abs(a[1] - p[1]) > 7 or math.hypot(a[0] - p[0], a[2] - p[2]) > a[3] + more for a in AVOID)

    def lamp(self, p, tint, energy=1.3):
        """The light a group gives, unless there is one near already."""
        if not self.clear(p, self.lamps, 3.6): return
        self.lamps.append(tuple(p)); camps.glow(self.L, *map(float, p), 5.5, energy, ("2f9fff", "35ffb0", "ff9070")[min(2, int(tint * 2.4))], fog=.03)

    def shelf(self, rock, line, floor, hit, r, tint, out):
        """A shelf where a ray met the wall, as large as the room beside the walking line allows."""
        n = rock.normal(hit); up = hit[1] - floor
        if n[1] < -.75 or n[1] > .55 or not self.allowed(hit): return False
        r = min(r, .95 if up > 2.3 else .34, (_off_line(line, hit) - 1.0) if up < 2.6 else 9)
        if r < .12 or any(np.linalg.norm((hit - q[:3]) * (1, 2.2, 1)) < (r + q[3]) * .62 for q in self.taken): return False
        yaw = math.atan2(n[0], n[2]); flat = np.array((n[0], 0, n[2])) / (math.hypot(n[0], n[2]) + 1e-6); mid = hit - flat * r * .42; side = np.array((flat[2], 0, -flat[0])) * r * .75
        # Its root and both its ends must be in the rock
        if min(rock.at(mid), rock.at(mid + side), rock.at(mid - side)) < .03 or rock.at(hit + flat * r * .5) > 0: return False
        q = (*mid, r, yaw, float(np.clip(tint + self.rng.normal(0, .07), 0, 1)))
        self.taken.append(q); out.extend(q); self.count["shelves"] += 1; return True

    def route(self, name, rich, tints, line, every=4.2):
        L, rng = self.L, self.rng; side_kind = int(rng.integers(4))
        for k, (at, d) in enumerate(_stops(line, every)):
            rock = Rock(L, at); eye = at + (0, 1.5, 0)
            if rock.at(eye) > 0: continue
            shelves, tubes = [], []; right = np.array((-d[2], 0, d[0])) / (math.hypot(d[0], d[2]) + 1e-6)
            for side in (-1, 1):
                tint = tints[0] + (tints[1] - tints[0]) * (.5 + .5 * math.sin(k * 1.9 + side))
                # A colony: one large, some middling, a crowd of small, on a slant up the wall
                heart = None
                for _ in range(9):
                    way = right * side + d * rng.uniform(-.5, .5); hit = rock.ray(eye, way + (0, rng.uniform(.12, .75), 0), 10.5)
                    if hit is not None and self.shelf(rock, line, at[1], hit, rng.uniform(.65, .95), tint, shelves): heart = hit; break
                if heart is not None:
                    for i in range(int(round(9 * rich))):
                        near = heart + d * rng.normal(0, .9) + (0, rng.normal(-.35, .75), 0); hit = rock.ray(eye, near - eye, 11.5)
                        if hit is not None: self.shelf(rock, line, at[1], hit, rng.uniform(.3, .55) if i < 3 else rng.uniform(.12, .28), tint, shelves)
                # The foot of the wall
                low = rock.ray(at + (0, .6, 0), right * side + d * rng.uniform(-.3, .3), 10.5)
                if low is None: self.edge(rock, line, at, d, right * side, tubes); continue
                off = _off_line(line, low); back = low - right * side * .45; n = rock.normal(low); yaw = math.degrees(math.atan2(-n[0], -n[2]))
                if off > 1.5 and self.allowed(low) and name not in ("lab", "camp"):
                    for i in range(2 if off < 3 else 3):
                        p = back + d * rng.normal(0, .8); down = rock.ray(p + (0, .5, 0), (0, -1, 0), 2.6)
                        if down is not None: tubes.extend((*down, float(rng.uniform(.45, .8 if off > 2.4 else .55)), float(rng.uniform(0, 6.28)), tint)); self.count["tubes"] += 1
                if off > 3.1 and rng.random() < rich and self.allowed(low, 1.5):
                    c = low + np.array((n[0], 0, n[2])) / (math.hypot(n[0], n[2]) + 1e-6) * .75; around = [p["pos"] for p in L.pieces]
                    if self.clear(c, self.busy, 2.4) and self.clear(c, around, 1.5):
                        side_kind += 1; kind = ("shell", "frond", "stone", "frond", "amber")[side_kind % 5]; down = rock.ray(c + (0, .9, 0), (0, -1, 0), 3)
                        if down is not None: L.set(foot, *down, yaw, ground=True, kind=kind); self.count["foot"] += 1; self.lamp(down + (0, 1, 0), 1 if kind == "amber" else tint)
                # Roots over the rock here and there, where the wall is far enough off
                if k % 3 == 1 and side == 1 and "set_roots_a" in KIT and _off_line(line, low) > 2.2:
                    high = rock.ray(at + (0, 3.4, 0), low - at - (0, .6, 0), 10.5)
                    if high is not None and self.allowed(high, 1.5) and self.clear(high, [p["pos"] for p in L.pieces], 1.6):
                        n = rock.normal(high); L.piece("set_roots_a", *map(float, high + n * .05), math.degrees(math.atan2(-n[0], -n[2])), scale=.9, collide=False); self.count["roots"] = self.count.get("roots", 0) + 1
            if len(shelves) + len(tubes) < 12: self.count["bare"].append((name, k))
            if shelves or tubes:
                L.node("CisternReef", tuple(at), name=f"Reef_{name}{k}", shelves=[round(v - (at[j % 6] if j % 6 < 3 else 0), 3) for j, v in enumerate(shelves)], tubes=[round(v - (at[j % 6] if j % 6 < 3 else 0), 3) for j, v in enumerate(tubes)])
                if self.clear(at, self.lamps, 5.0) and shelves:
                    p = np.array(shelves[:3]) * .6 + eye * .4; self.lamps.append(tuple(p)); camps.glow(L, *map(float, p), 5.0, .9, ("2f9fff", "35ffb0", "ff9070")[min(2, int(shelves[5] * 2.4))], fog=.04)
            if k % 2 == 1: self.puddle(rock, line, at, d, right)

    def edge(self, rock, line, at, d, out, tubes):
        """Where the floor ends in water or in the air, and the eye would run straight out over it."""
        rng = self.rng
        for r in np.arange(1.9, 7, .25):
            p = at + out * r; down = rock.ray(p + (0, 1.2, 0), (0, -1, 0), 2.6)
            if down is None or down[1] < at[1] - .3: break
        p = at + out * max(1.9, r - .5); down = rock.ray(p + (0, 1.2, 0), (0, -1, 0), 2.6)
        if down is None or abs(down[1] - at[1]) > .8 or _off_line(line, p) < 1.7 or not self.allowed(p, 1): return
        if not self.clear(p, self.busy, 2.2) or not self.clear(p, [q["pos"] for q in self.L.pieces], 1.4): return
        self.L.set(rim, *down, math.degrees(math.atan2(-out[0], -out[2])), ground=True, kind=self.count["rim"]); self.count["rim"] += 1; self.lamp(down + (0, .9, 0), .35 if self.count["rim"] % 2 else .1)
        for i in range(3):
            q = p + d * rng.normal(0, 1.1) + out * rng.uniform(-.3, .5); low = rock.ray(q + (0, 1.2, 0), (0, -1, 0), 2.6)
            if low is not None and self.allowed(low): tubes.extend((*low, float(rng.uniform(.4, .75)), float(rng.uniform(0, 6.28)), float(rng.uniform(.1, .5)))); self.count["tubes"] += 1

    def pads(self, name, y, centre, radii, box, many):
        """Small caps afloat in companies, thickest near the banks."""
        L, rng = self.L, self.rng; rows = []; rafts = [n["pos"] for n in L.nodes if n["type"] == "CisternRaft"]
        for _ in range(many // 7):
            for _ in range(20):
                a, r = rng.uniform(0, math.tau), rng.uniform(.45, .9); hx, hz = centre[0] + math.cos(a) * radii[0] * r, centre[1] + math.sin(a) * radii[1] * r
                if box[0] < hx < box[2] and box[1] < hz < box[3]: break
            for i in range(9):
                q = (.5, .34, .3, .24, .2, .16, .16, .12, .1)[i] * rng.uniform(.8, 1.2); a, r = rng.uniform(0, math.tau), .12 + i * .16; x, z = hx + math.cos(a) * r, hz + math.sin(a) * r
                g = L.sample((x - .1, y - .75, z - .1), (2, 9, 2), .2)[0]
                if g is None or g.max() > -.02 or any(math.hypot(x - w[0], z - w[1]) < (q + w[2]) * 1.05 for w in rows) or any(math.hypot(x - w[0], z - w[2]) < q + 2.2 for w in rafts): continue
                rows.append((x, z, q, float(rng.uniform(.05, .6))))
        if rows:
            L.node("CisternPads", (0, y, 0), name="Pads" + name, rows=[round(float(v), 3) for w in rows for v in w], groups=["tidal"]); self.count["pads"] += len(rows)

    def puddle(self, rock, line, at, d, right):
        """Water in a hollow of the floor, as wide as the hollow is, and now and then the drip that filled it."""
        rng = self.rng
        for _ in range(6):
            c = at + right * rng.uniform(-1.6, 1.6) + d * rng.uniform(-1.2, 1.2); r = np.linspace(.15, 1.7, 13); a = np.arange(28) * math.tau / 28
            if any(p["name"] == "jetty_deck" and abs(p["pos"][1] - c[1]) < 1.5 and math.hypot(p["pos"][0] - c[0], p["pos"][2] - c[2]) < 2.8 for p in self.L.pieces) or not self.allowed(c, .5) or not self.clear(c, self.puddles, 4.0): continue
            x, z = c[0] + np.cos(a)[:, None] * r, c[2] + np.sin(a)[:, None] * r; ys = at[1] + np.arange(-1.2, 1.3, .1)
            v = rock.at(np.stack(np.broadcast_arrays(x[..., None], ys, z[..., None]), -1)); solid = v >= 0; change = solid[..., :-1] & ~solid[..., 1:]
            if not change.any(-1).all(): continue
            i = change.argmax(-1); v0, v1 = (np.take_along_axis(v, (i + o)[..., None], -1)[..., 0] for o in (0, 1)); floor = ys[i] + .1 * v0 / (v0 - v1)
            y = float(np.quantile(floor[:, :8], .45)) + .015; wet = floor < y + .004; edge = np.array([r[row.argmin()] if not row.all() else r[-1] for row in wet])
            # On a slope it would run away; and one lone hollow is no puddle
            if floor[:, :8].max() - floor[:, :8].min() > .3 or (y - floor)[wet].max() > .22 or edge.mean() < .5 or any(y - w["y"] < 1.6 and y - w["y"] > -4 and w["lo"][0] < c[0] < w["hi"][0] and w["lo"][1] < c[2] < w["hi"][1] for w in self.L.waters): continue
            edge = .5 * edge + .25 * (np.roll(edge, 1) + np.roll(edge, -1))
            drip = self.count["puddles"] % 2 == 0 and self.count["drips"] < 14; self.puddles.append(tuple(c)); self.count["puddles"] += 1
            self.L.node("CisternPuddle", (c[0], y, c[2]), name=f"Puddle{self.count['puddles']}", edge=[round(float(e), 3) for e in edge], drip=drip)
            if drip:
                top = rock.ray((c[0], y + 1, c[2]), (0, 1, 0), 7); h = (top[1] if top is not None else y + 6) - y
                self.count["drips"] += 1; self.L.effect("drip", float(c[0]), y + h - .1, float(c[2]), size=(.2, h, .2))
            return


# Life that moves: kind, how many, middle, box, colour. Bells swim in the air over still water, fry in it, moths want lamps
LIFE = [
    ("bells", 9, (-7, 3.2, 35), (9, 2.4, 8), .15), ("fry", 14, (-7, -.9, 35.5), (6, .5, 6), .2),
    ("bells", 12, (12, 5.5, 3), (11, 4, 12), .3), ("bells", 10, (-13, 6, 4), (10, 4, 14), .1), ("fry", 18, (4, -1.0, 6), (8, .7, 8), .1), ("fry", 14, (-9, -1.0, -8), (7, .7, 7), .35), ("fry", 14, (9, -1.0, -14), (7, .7, 7), .1),
    ("bells", 7, (-35.5, 6.5, 6), (6, 4, 6), .1), ("bells", 7, (-46, 12.5, -13.5), (7, 4, 7), .35), ("fry", 10, (-46, 7.4, -13.5), (6, .6, 6), .3),
    ("bells", 10, (5, 20.2, -26.5), (16, 2.6, 9), .45), ("fry", 16, (5, 15.7, -26.5), (8, .7, 6), .2),
    ("bells", 9, (38, 9, 4), (14, 4, 12), .8), ("bells", 6, (35, 15, -31), (12, 3, 10), .4),
    ("bells", 9, (-3, 35.6, 22), (12, 2.4, 8), .25), ("fry", 14, (-3, 31.3, 22), (7, .5, 5), .3),
]


def life(L):
    for i, (kind, n, at, size, tint) in enumerate(LIFE):
        L.node("CisternDrift", at, name=f"Life{i}", kind=kind, count=n, size=size, tint=tint)
    lamps = [n for n in L.nodes if n["type"] == "CisternLantern" and n.get("lit", True) and n["pos"][2] < 60][:9]
    for i, n in enumerate(lamps):
        L.node("CisternDrift", tuple(np.array(n["pos"]) + (0, .3, 0)), name=f"Moths{i}", kind="moths", count=4, size=(1.1, .7, 1.1))


def grow(L, pools):
    p = Planter(L); life(L)
    for (name, y, _, c, r, box), many in zip(pools, (110, 30, 70, 28, 35, 45, 30)): p.pads(name, y, c, r, box, many)
    for name, rich, tints, line in ROUTES: p.route(name, rich, tints, line)
    return p.count
