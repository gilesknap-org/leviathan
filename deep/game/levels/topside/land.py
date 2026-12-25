"""The shape of the ground: the set piece's island (ground.npz, see survey.py) with everything a walker needs added.
She has risen in the night, so the sea stands 2.6 m below the line it kept in level 1: there is a beach where the ship's
crew saw only cliff. Metres, Godot's axes: east +x, north -z, y up."""
from pathlib import Path

import numpy as np
from scipy import ndimage

HERE = Path(__file__).resolve().parent
SEA = -2.6                     # today; 0 is where it stood until last night
BOX = (-130.0, -170.0, 130.0, 170.0)
STEP = 0.5
CRATER = (-5.0, 18.0)          # the blowhole
CRATER_FLOOR = 45.0
BORE = 2.7
HUTS = (-44.0, -88.0)
KITE = (40.0, 100.0)
RIG = (-55.0, 66.0)
SADDLE = (-29.0, 8.0)          # where the aerial mast came down
LIGHT = (60.0, -96.0)
RING = (3.0, -123.0)            # the settlers' stones: 16 x 16 m, flat
CAMP = (99.0, -21.0)
TERRACE = 17.5

# Trodden ways: x, y, z, along the middle. y None keeps the lie of the land.
WAYS = {
    "bank": [(103, -0.6, 0), (97, 0.4, 3), (92, 2.2, 5.5), (86, 4.4, 9.0), (80.5, 6.4, 9.8), (76.5, 7.8, 9.6)],
    "north": [(64, 17.6, -14), (68, 19.0, -24), (73, 21.8, -33), (76, 23.2, -42), (75, 22.6, -52), (69, 23.6, -63), (64, 26.0, -74), (60, 25.6, -84)],
    "cape": [(55, 25.4, -102), (47, 29.2, -109), (36, 31.2, -115), (22, 30.2, -123), (4, 30.0, -125), (-14, 29.0, -122), (-28, 30.0, -112), (-36, 31.0, -99)],
    "west": [(-46, 31.4, -76), (-48, 33.2, -62), (-42, 35.6, -47), (-37, 38.0, -30), (-33, 41.5, -12), (-30, 43.0, 0), (-28, 43.5, 9)],
    "south": [(61, 17.6, 36), (64, 19.6, 46), (62, 21.6, 57), (54, 22.6, 69), (45, 24.4, 80), (40, 26.2, 91)],
    "lawn": [(33, 25.2, 104), (18, 23.6, 109), (0, 24.6, 111), (-18, 26.4, 105), (-32, 28.6, 95), (-42, 29.0, 84), (-48, 29.0, 76)],
    "flank": [(-52, 30.4, 54), (-48, 34.0, 42), (-41, 38.4, 30), (-34, 42.0, 20), (-28, 43.5, 9)],
    "gate": [(-28, 43.5, 9), (-24, 45.4, 13), (-20, 48.2, 16.5), (-16.5, 49.4, 18), (-13.5, 47.6, 18.5), (-10.5, 45.6, 18.4)],
    "lip": [(-11, 45.4, 23), (-7, 47.6, 27), (-1, 51.0, 29), (5, 54.2, 26), (8.5, 55.4, 20)],
}
WIDTH = {"bank": 3.2, "gate": 1.7, "lip": 1.3}

PITS = [(22.0, 142.0), (-84.0, 19.0)]

# Two flights and a landing, from the beach road up to the yard, along z = 9.3: x, y
STEPS = [(62.4, 17.45), (68.8, 12.3), (70.6, 12.3), (76.6, 7.65)]

# Tide pools: x, z, radius across and along, and a first guess at the surface (Land.pool has the real one)
POOLS = [(96, 44, 3.4, 2.2, -0.35), (102, 50, 2.6, 3.4, -0.85), (95, 53, 2.2, 1.7, -0.25), (106, 39, 3.0, 2.0, -1.25), (99, 34, 2.4, 1.8, -0.6),
         (93, 70, 2.8, 3.6, -0.45), (99, 78, 3.2, 2.4, -1.0), (107, 58, 2.2, 2.8, -1.5)]


def smooth(a, b, v):
    t = np.clip((v - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def fbm(shape, scale, seed, octaves=4):
    """Soft noise about -1 to 1 on the grid."""
    rng = np.random.default_rng(seed); out = np.zeros(shape); total = 0
    for o in range(octaves):
        s = scale / 2 ** o / STEP; n = (int(shape[0] / s) + 5, int(shape[1] / s) + 5)
        g = rng.uniform(-1, 1, n); i = np.arange(shape[0]) / s + 1.5; k = np.arange(shape[1]) / s + 1.5
        out += ndimage.map_coordinates(g, np.meshgrid(i, k, indexing="ij"), order=3) * 0.5 ** o; total += 0.5 ** o
    return out / total * 1.6


def along(pts, X, Z):
    """Distance from a line of points, and the line's height there."""
    p = np.array(pts, float); best = np.full(X.shape, 1e9); y = np.zeros(X.shape)
    for a, b in zip(p, p[1:]):
        d = b - a; l = d[0] ** 2 + d[2] ** 2
        t = np.clip(((X - a[0]) * d[0] + (Z - a[2]) * d[2]) / l, 0, 1)
        r = np.hypot(X - a[0] - t * d[0], Z - a[2] - t * d[2]); near = r < best
        best = np.where(near, r, best); y = np.where(near, a[1] + t * d[1], y)
    return best, y


def rounded(pts):
    """More points, on a soft curve, so that ways bend instead of turning corners."""
    p = np.array(pts, float); q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]]); out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        for t in np.linspace(0, 1, 6, endpoint=False):
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    return np.array(out + [p[-1]])


class Land:
    def __init__(self):
        kept = np.load(HERE / "ground.npz"); coarse = kept["h"].astype(float)
        self.xs, self.zs = np.arange(BOX[0], BOX[2] + 0.01, STEP), np.arange(BOX[1], BOX[3] + 0.01, STEP)
        X, Z = np.meshgrid(self.xs, self.zs, indexing="ij"); self.X, self.Z = X, Z
        h = ndimage.map_coordinates(coarse, [X - kept["x0"], Z - kept["z0"]], order=3, mode="nearest")
        self.old = h.copy(); n = lambda scale, seed, o=4: fbm(X.shape, scale, seed, o)
        self.way = np.zeros(X.shape); self.sand = np.zeros(X.shape); self.still = np.zeros(X.shape)

        # Beach: from the foot of the eastern cliffs out to the new water line and on under it
        foot = np.array([self.xs[np.flatnonzero(row > 0.6)[-1]] if (row > 0.6).any() else -200 for row in h.T])
        foot = ndimage.gaussian_filter1d(ndimage.grey_closing(foot, 31), 9)
        # The quay is made ground: the sand runs past in front of it
        foot = foot + (np.maximum(foot, 89.0) - foot) * smooth(24, 12, np.abs(self.zs - 14))
        out = X - foot[None, :]
        # It narrows to nothing at both ends, against the cliffs
        ends = smooth(-62, -30, Z + 4 * n(18, 4)) * smooth(108, 80, Z + 4 * n(18, 4)) * (X > 40)
        shore = np.interp(out / np.maximum(ends, 0.04), [-6, 0, 5, 14, 27, 40, 62], [1.9, 0.9, 0.35, -0.7, -2.55, -4.4, -11]) + 0.22 * n(16, 3) + 0.25 * np.sin(Z / 8.5 + 0.4 * np.sin(Z / 21)) * smooth(4, 20, out)
        shore = np.where(ends > 0.002, shore - 3.0 * (1 - ends) ** 2, -40)
        k = 1.4; mixing = np.clip(0.5 + 0.5 * (shore - h) / k, 0, 1)
        self.sand = mixing * (ends > 0.002)
        h = h + (shore - h) * mixing + k * mixing * (1 - mixing)
        # Folds of old hide across the southern half: ribs of rock with pools between
        ribs = smooth(28, 36, Z) * smooth(92, 80, Z) * smooth(-2, 4, out) * smooth(30, 20, out)
        fold = 1 - np.abs(np.sin((Z + 5 * np.sin(X / 9) + 3 * n(20, 8)) / 5.2)); fold = fold ** 2.2 * (0.75 + 0.5 * n(9, 9))
        h += 1.15 * fold * ribs; self.sand *= 1 - 0.9 * np.clip(fold * ribs * 2.4, 0, 1)
        self.pool = []
        for x, z, a, b, y in POOLS:
            d = np.sqrt(((X - x) / a) ** 2 + ((Z - z) / b) ** 2) + 0.10 * n(4, 12)
            # The water finds its own level, just under the lowest part of the edge
            y = float(np.percentile(h[(d > 1.0) & (d < 1.35)], 22)) - 0.04; self.pool.append(y)
            t = smooth(2.1, 1.25, d); h = h + (np.maximum(h, y + 0.12) - h) * t
            floor = y - 0.62 * (1 - np.clip(d, 0, 1) ** 2) - 0.05
            # The higher ones hold their own water; the lower ones are let down to the sea, which fills them itself
            if y > SEA + 0.9: floor = np.maximum(floor, SEA + 0.33)
            else: floor = np.minimum(floor, SEA - 0.55 * (1 - np.clip(d, 0, 1) ** 2))
            h = h + (np.minimum(h, floor) - h) * smooth(1.05, 0.9, d)
            self.sand *= 1 - 0.8 * smooth(1.6, 1.2, d)
        # Camp: level, dry, out of the wind
        d = np.hypot((X - CAMP[0]) / 1.0, (Z - CAMP[1]) / 1.7); t = smooth(8.5, 5.0, d); h = h + (0.55 + 0.05 * n(5, 13) - h) * t

        # The lawns were rough going: calm them where people walk and fight
        def level(x, z, r, y, soft=6.0, tilt=(0, 0)):
            nonlocal h
            d = np.hypot(X - x, Z - z) + 0.12 * r * n(12, int(abs(x) * 7 + abs(z)))
            t = smooth(r + soft, r, d); h = h + (y + tilt[0] * (X - x) + tilt[1] * (Z - z) - h) * t
            return t
        level(*HUTS, 13, 31.2, 9, (0.02, -0.04)); level(*RIG, 11, 28.8, 8); level(*SADDLE, 8, 43.4, 6)
        level(26, 100, 15, 24.6, 14, (0.10, 0.02)); level(-10, 108, 14, 25.2, 12, (-0.05, 0)); level(*RING, 10.5, 30.0, 8); level(-38, -30, 7, 37.8, 8)
        level(-70, -8, 6, 26.6, 8); level(74, -48, 6, 22.9, 7); level(82, -62, 4.5, 18.6, 5)
        t = np.hypot(X - KITE[0], Z - KITE[1]); h += 1.8 * np.exp(-(t / 9.0) ** 2)

        # The crater: a bowl inside the ridge, open to the west, its eastern lip over the station
        cx, cz = CRATER; r = np.hypot(X - cx, Z - cz); turn = np.arctan2(Z - cz, X - cx)
        lip = 55.5 + 2.6 * np.sin(turn * 2 + 0.8) + 1.3 * n(7, 15)
        ring = np.interp(r, [0, 6.2, 11.5, 13.5, 22], [CRATER_FLOOR, CRATER_FLOOR, 53.0, 55.0, 47.0]) + (lip - 55.0) * smooth(7, 13, r)
        w = smooth(20, 12.5, r); h = np.where(r < 13, ring, h + (np.maximum(h, ring) - h) * w)

        for name, pts in WAYS.items():
            wide = WIDTH.get(name, 1.35); d, y = along(rounded(pts), X, Z); d = d + 0.25 * n(5, len(name))
            bank = 3.2 if name in ("gate", "lip") else 6.0
            h = h + (y + 0.06 * n(3, 21) - h) * smooth(wide + bank, wide, d)
            self.way = np.maximum(self.way, smooth(wide + 0.9, wide - 0.5, d) * (0.72 + 0.35 * n(4, 22)))
        self.way *= 1 - self.sand
        # Made ground keeps its edges
        flat = (np.abs(np.abs(X - 47) / 25) ** 3 + np.abs((Z - 10) / 37) ** 3) ** (1 / 3)
        self.yard = smooth(1.0, 0.93, flat); self.yard[X > 73] = 0
        q = np.abs((X - 84.2) / 6.4) < 1; q &= np.abs(Z - 16) < 3.9; h = np.where(q, np.minimum(h, 2.9), h)
        # Under the steps from the beach road to the yard
        on = smooth(3.0, 1.5, np.abs(Z - 9.3)) * smooth(61.6, 62.4, X) * smooth(77.6, 76.8, X); h = h + (np.interp(X, [s[0] for s in STEPS], [s[1] for s in STEPS]) - 0.45 - h) * on
        # Two pockets under the cliffs that nobody could climb out of (find_pits.py finds them)
        for px, pz in PITS: h = np.where(np.hypot(X - px, Z - pz) < 4.5, ndimage.grey_closing(h, 15), h)
        # Too steep to stand on and too gentle to look it: ease the banks beside the south way, behind the quiet bench, above the lighthouse road and below the mast
        for ex, ez in ((54, 80), (-64, 8), (51, -66), (-22, 1)): h = h + (ndimage.gaussian_filter(h, 6) - h) * smooth(8.0, 3.0, np.hypot(X - ex, Z - ez))
        # So was all of the bank west of the saddle, where a fight may end: paths go to 46 degrees, feet to 47
        h = h + (ndimage.gaussian_filter(h, 8) - h) * smooth(12.0, 6.0, np.hypot(X + 53, Z - 13))
        # Nobody sees the sea bed: sink it into chunks that are never built
        h = np.where(h < -13, np.minimum(h, -13 - (-13 - h) * 6), h)
        self.h = np.maximum(h, -30).astype(np.float32); self.turf(n)

    def turf(self, n):
        """Where grass grows, what the ground is made of, and how far she lifts it when she breathes."""
        X, Z, h = self.X, self.Z, self.h
        gx, gz = np.gradient(ndimage.gaussian_filter(h, 1.2), STEP); slope = np.hypot(gx, gz)
        high = smooth(60, 50, h + 5 * n(18, 30))
        g = smooth(1.25, 0.80, slope + 0.22 * n(6, 31)) * smooth(4.0, 7.5, h + 2 * n(9, 32)) * (0.25 + 0.75 * high)
        # Bare hide shows through here and there
        bare = smooth(0.62, 0.85, n(22, 33) + 0.35 * n(5, 34) + 0.35 * smooth(0.4, 1.0, slope)); g *= 1 - 0.8 * bare
        yard = self.yard * (1 - 0.5 * smooth(0.25, 0.6, n(7, 35))); g *= 1 - np.clip(yard * 1.02, 0, 0.985)
        g *= 1 - np.clip(self.way * 1.15, 0, 1)
        for (x, z), r in ((CRATER, 9.5), (RIG, 8.0), (LIGHT, 5.0)):
            g *= smooth(r, r + 3.5, np.hypot(X - x, Z - z) + 1.2 * n(6, 36))
        self.grass = np.clip(g, 0, 1)
        still = np.zeros(X.shape)
        for x, z, r in ((47, 10, 48), (*LIGHT, 20), (*HUTS, 22), (*RIG, 18), (*KITE, 12), (*SADDLE, 14), (*CRATER, 18), (*RING, 14), (-70, -8, 8)):
            still = np.maximum(still, smooth(r + 26, r, np.hypot(X - x, Z - z)))
        self.swell = (1 - still) * smooth(14, 24, h)

    def at(self, x, z):
        return float(ndimage.map_coordinates(self.h, [[(x - BOX[0]) / STEP], [(z - BOX[1]) / STEP]], order=1)[0])

    def height(self, X, Z):
        return ndimage.map_coordinates(self.h, [(X - BOX[0]) / STEP, (Z - BOX[1]) / STEP], order=1, mode="nearest")

    def masks(self):
        """RGBA picture, one pixel to half a metre: grass, trodden, sand, swell. Rows run along z."""
        a = np.stack([self.grass, np.clip(np.maximum(self.way, 0), 0, 1), self.sand, self.swell], -1)
        return (np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8).transpose(1, 0, 2)


KEEP = HERE.parents[2] / "tools/world/.tools/build/topside/land.npz"


def floor(L, x, z, y=None, far=1.2):
    """Height of the rock itself at (x, z), which is a few decimetres rougher than Land.at: what small things are set down on."""
    y = L.land.at(x, z) if y is None else y; h = 0.05
    g, _ = L.sample((x, y - far, z), (2, int(2 * far / h) + 1, 2), h); c = g[0, :, 0]; hit = np.nonzero((c[:-1] >= 0) & (c[1:] < 0))[0]
    if not len(hit):
        return float(y)
    i = min(hit, key=lambda k: abs(k * h - far)); return float(y - far + (i + c[i] / (c[i] - c[i + 1])) * h)


def lie(L, x, z, d=0.25):
    """That place, and how a flat thing lies there: a basis whose middle column stands off the rock."""
    a, b = [np.array([2 * d if k == 0 else 0, floor(L, x + d * (k == 0), z + d * (k == 2)) - floor(L, x - d * (k == 0), z - d * (k == 2)), 2 * d if k == 2 else 0]) for k in (0, 2)]
    a /= np.linalg.norm(a); up = np.cross(b, a); up /= np.linalg.norm(up)
    return np.array([x, floor(L, x, z), z]), np.stack([a, up, np.cross(a, up)], 1)


def load():
    """The finished ground, from the last run when nothing that shapes it has changed."""
    made = max((HERE / f).stat().st_mtime for f in ("land.py", "ground.npz"))
    land = Land.__new__(Land)
    if KEEP.exists() and KEEP.stat().st_mtime > made:
        with np.load(KEEP) as d:
            land.__dict__ = {k: d[k] for k in d.files}
    else:
        land.__init__(); KEEP.parent.mkdir(parents=True, exist_ok=True); np.savez(KEEP, **{k: v for k, v in land.__dict__.items()})
    return land


if __name__ == "__main__":
    load()
