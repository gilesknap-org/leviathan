"""Topside's scanned rock: the sea cliffs over the beach and the wall behind the yard (docs/LOOK.md)."""
import sys
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

import crags

sys.path.insert(0, str(Path(__file__).parent))
import land  # noqa: E402

MAT = "../../levels/topside/materials/"


def beach(L, x, z):
    """How high the rock stands under that spot of the beach, which near the cliff is not where the plan has it; None: too steep."""
    y = land.floor(L, x, z, 0.8, 2.0)
    return None if y == 0.8 or abs(land.floor(L, x + 0.3, z, 0.8, 2.0) - y) > 0.35 else y


def fallen(L):
    """What has come down from the cliff over the beach: big blocks against its foot, and smaller ones in front of them."""
    rng, big, small, hills = np.random.default_rng(31), [], [], L.land
    for z in np.arange(22, 81, 1.0):
        row = hills.h[:, int((z - hills.zs[0]) * 2)]; foot = hills.xs[np.flatnonzero(row > 2.2)[-1]]
        if rng.random() < .55 * (1 + np.sin(z / 5.3)): big.append((foot + rng.uniform(-.3, 1.0), z + rng.uniform(-.5, .5), rng.uniform(.45, 1.15)))
        for _ in range(rng.integers(1, 5)): small.append((foot + abs(rng.normal(0, 1.5)) + .3, z + rng.uniform(-.5, .5), rng.uniform(.08, .3)))
    return ([q for q in row if beach(L, q[0], q[1]) is not None] for row in (big, small))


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
    return {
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
        # The path to the crater goes up under this one
        "crags_gate": lambda: cliff(*coast, 12000, at=(-27, 52, 13), yaw=107, size=(16, 14), reach=16, foot=47.5, part=(.4, .8)),
        # The bank over the south lawn, and the one behind the keeper's cottage
        "crags_bank": lambda: cliff(*layers, 26000, at=(9, 37, 99), yaw=-160, size=(36, 20), reach=36, foot=26.0),
        "crags_cottage": lambda: cliff(*coast, 20000, at=(61, 33.5, -87), yaw=-90, size=(28, 14), reach=24, foot=26.0, part=(.2, .8), flip=True),
    }
