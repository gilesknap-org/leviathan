"""Topside's scanned rock: the sea cliffs over the beach and the wall behind the yard (docs/LOOK.md)."""
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

import crags

sys.path.insert(0, str(Path(__file__).parent))
import land  # noqa: E402

MAT = "../../levels/topside/materials/"


def beach(L, x, z):
    """How high the rock stands under that spot of the beach, which near the cliff is not where the plan has it; None: too steep."""
    y = land.floor(L, x, z, 0.8, 2.0)
    around = [land.floor(L, x + a, z + b, 0.8, 2.0) - y for a, b in ((.3, 0), (-.3, 0), (0, .3), (0, -.3))]
    return None if y == 0.8 or max(map(abs, around)) > 0.2 else y


def fallen(L):
    """What has come down from the cliff over the beach: big blocks against its foot, and smaller ones in front of them."""
    rng, big, small, hills = np.random.default_rng(31), [], [], L.land
    for z in np.arange(22, 81, 1.0):
        row = hills.h[:, int((z - hills.zs[0]) * 2)]; foot = hills.xs[np.flatnonzero(row > 2.2)[-1]]
        if rng.random() < .55 * (1 + np.sin(z / 5.3)): big.append((foot + rng.uniform(-.3, 1.0), z + rng.uniform(-.5, .5), rng.uniform(.45, 1.15)))
        for _ in range(rng.integers(1, 5)): small.append((foot + abs(rng.normal(0, 1.5)) + .3, z + rng.uniform(-.5, .5), rng.uniform(.08, .3)))
    return ([q for q in row if beach(L, q[0], q[1]) is not None] for row in (big, small))


HOUSES = ((41, -4, 12, 27), (60.5, -7, 8.5, 21), (57, 23, 16, 14), (34, 18, 6, 7), (35.5, 33.4, 5, 5))     # middle, width, length; all turned by six degrees


def grit():
    """Loose stones in the yard: thrown up against the walls, and strewn where nobody drives any more."""
    rng, out = np.random.default_rng(12), []; c, s = np.cos(np.radians(6)), np.sin(np.radians(6))
    while len(out) < 340:
        x, z = rng.uniform(26, 70), rng.uniform(-24, 40); near = 9.0
        for cx, cz, w, l in HOUSES:
            a, b = (x - cx) * c - (z - cz) * s, (x - cx) * s + (z - cz) * c; near = min(near, np.hypot(max(abs(a) - w / 2, 0), max(abs(b) - l / 2, 0)))
        if near < .22 or rng.random() > .10 + np.exp(-(near - .2) / .5) + .35 * (np.sin(x * .9) * np.sin(z * .7 + 1) > .55): continue
        out.append((x, z, .028 + .10 * rng.random() ** 3))
    return out


def beds(L):
    """Slabs for the bare rock of the shelf: x, height, z, the ground's slope there, half length. None in sand, at a pool's edge or on a step."""
    rng, out, g = np.random.default_rng(77), [], L.land; at = lambda m, x, z: float(m[int(round((x - g.xs[0]) / land.STEP)), int(round((z - g.zs[0]) / land.STEP))])
    soft = ndimage.gaussian_filter(g.sand, 1.0)
    for r in [*rng.uniform(1.0, 1.7, 900), *rng.uniform(.45, .9, 1500)]:
        x, z = rng.uniform(84, 110), rng.uniform(31, 84); q = .7 * r
        if len(out) >= 135: break
        if max(at(soft, x + a, z + b) for a, b in ((0, 0), (q, 0), (-q, 0), (0, q), (0, -q))) > .45 or any(np.hypot(x - o[0], z - o[2]) < .62 * (r + o[5]) for o in out): continue
        y = [land.floor(L, x + a, z + b, 1.6, 4.2) for a, b in ((0, 0), (q, 0), (-q, 0), (0, q), (0, -q))]; sx, sz = (y[1] - y[2]) / (2 * q), (y[3] - y[4]) / (2 * q)
        if min(y) < -2.4 or max(y) > 1.5 or np.hypot(sx, sz) > .5 or max(abs(y[1] + y[2] - 2 * y[0]), abs(y[3] + y[4] - 2 * y[0])) > .35 * r: continue
        out.append((x, float(np.mean(y)), z, sx, sz, r))
    print(f"  beds: {len(out)} slabs"); return out


def paving(S, L, tris=480):
    """The beds themselves: one scanned boulder pressed flat, laid along the ground with a common dip, a hand high at most."""
    rng, out = np.random.default_rng(5), []; base = S.one(S.scan("namaqualand_boulder_04", "scan_boulder_e")).thin(tris)
    base = base.move(at=-(base.v.min(0) + base.v.max(0)) / 2); base = base.move(scale=2 / np.ptp(base.v, axis=0))
    for x, y, z, sx, sz, r in beds(L):
        flat = base.move(S.euler(0, rng.choice((0, 180)) + rng.uniform(-22, 22), 0)).move(scale=(r * rng.uniform(.8, 1.0), .16 + .10 * r, r * rng.uniform(.55, .85)))
        up = np.array([-sx + .05, 1, -sz - .03]); up /= np.linalg.norm(up); ahead = np.cross([0, 0, 1.0], up); ahead /= np.linalg.norm(ahead); side = np.cross(ahead, up)
        out.append(flat.move(np.stack([ahead, up, side], 1), at=np.array([x, y, z]) + up * (rng.uniform(.07, .15) - .16 - .10 * r)))
    return S.one(out)


def whole(face):
    """Without the scraps that a torn edge leaves hanging in front of the rock."""
    _, spot = np.unique(face.v.round(3), axis=0, return_inverse=True); i = spot.ravel()[face.i]
    _, part = connected_components(coo_matrix((np.ones(2 * len(i)), (i[:, :2].T.ravel(), i[:, 1:].T.ravel())), (i.max() + 1,) * 2), False)
    of = part[i[:, 0]]; big = np.bincount(of) > 0.05 * len(i)
    used, i = np.unique(face.i[big[of]], return_inverse=True)
    return type(face)(face.mat, face.v[used], face.n[used], face.uv[used], i.reshape(-1, 3))


def pieces(S):
    made = []

    def island():
        if not made: made.append(crags.level("topside"))
        return made[0]

    def cliff(asset, mat, tris, **how):
        face = S.one(S.scan(asset, "scan_" + asset)).thin(tris); face.mat = MAT + mat
        return [whole(crags.cling(island(), face, **how))]
    coast, layers = ("coastal_cliff_02", "scan_coast"), ("namaqualand_cliff_01", "scan_layers")
    def stones(which, tris, seed):
        g = island(); spots = list(fallen(g))[which]
        part = S.lie(np.vectorize(lambda x, z: land.floor(g, x, z, 0.8, 2.0)), "namaqualand_boulder_04", "scan_boulder_e", tris, spots, seed); part.mat = MAT + "scan_block"
        return [part]
    def shelf():
        part = paving(S, island()); part.mat = MAT + "scan_shelf"
        return [part]

    def gravel():
        g = island(); high = lambda x, z: [land.floor(g, x + a, z + b) for a, b in ((0, 0), (.3, 0), (-.3, 0), (0, .3), (0, -.3))]
        flat = [q for q in grit() if max(high(*q[:2])) < 18.8 and np.ptp(high(*q[:2])) < .2]
        part = S.lie(np.vectorize(lambda x, z: land.floor(g, x, z)), "namaqualand_boulder_06", "scan_boulder_d", 56, flat, 9); part.mat = MAT + "scan_grit"
        return [part]
    return {
        "slabs": shelf,
        "gravel": gravel,
        "crags_fallen": lambda: stones(0, 700, 5),
        "crumbs": lambda: stones(1, 120, 6),
        # Over the beach, from the quay south, and over the mouth of the sea cave
        "crags_wake": lambda: cliff(*coast, 32000, at=(90, 10, 38.8), yaw=-100, size=(33, 21), reach=20, foot=1.0),
        "crags_south": lambda: cliff(*coast, 30000, at=(87, 10, 67), yaw=-102, size=(34, 21), reach=20, foot=1.0, part=(.05, .7), flip=True),
        "crags_head": lambda: cliff(*coast, 20000, at=(75, 14.5, 101), yaw=-121, size=(34, 15), reach=22, part=(.35, 1), flip=True),
        # The corner over the quay
        "crags_quay": lambda: cliff(*coast, 18000, at=(84, 13.5, 9), yaw=-151, size=(20, 14), reach=17, foot=6.5, part=(.1, .6)),
        # Behind the camp
        "crags_camp": lambda: cliff(*coast, 30000, at=(98, 10, -16), yaw=-97, size=(32, 21), reach=20, foot=0.8, part=(.3, 1), flip=True),
        "crags_north": lambda: cliff(*layers, 30000, at=(98, 10, -47), yaw=-91, size=(34, 21), reach=20, foot=0.8, flip=True),
        # Over the yard
        "crags_yard": lambda: cliff(*layers, 30000, at=(33, 29, 15), yaw=-90, size=(48, 24), reach=22, foot=17.5),
    }
