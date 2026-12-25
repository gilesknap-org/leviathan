"""Station Nine's scanned rock: the sea cliffs, fallen rock on the headlands and the stones of the strand (docs/LOOK.md)."""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
from layout import ground


def points():
    """Where the headlands run into the sea: fallen rock in place of a bare slope."""
    rng, spots = np.random.default_rng(21), []
    for side in (-1, 1):
        for _ in range(64):
            z = rng.uniform(49, 67); x = side * rng.uniform(27.5 + max(0, 53 - z) * 1.2, 55)
            spots.append((x, z, rng.uniform(.5, 1.1) * (2.1 if rng.random() < .3 else 1)))
    return spots


def strand():
    """Stones the size of a fist to a head, in drifts along the old tide lines."""
    rng, spots = np.random.default_rng(22), []
    for k in range(34):
        x = rng.uniform(-24, 24)
        z = 55 + 3 * math.sin(x / 9 + .6) + rng.choice([-1.2, -5.5, -10]) + rng.normal(0, .5)
        if abs(x) < 3.2 and z > 44:
            continue
        for _ in range(rng.integers(5, 12)):
            spots.append((x + rng.normal(0, 1.1), z + rng.normal(0, .35), rng.uniform(.05, .15)))
    # There the sand has been carved away since
    return [s for s in spots if not (-24.5 < s[0] < -19.8 and 46.2 < s[1] < 47.5)]


def pieces(S):
    return {
        "crags_points": lambda: [S.lie(ground, "namaqualand_boulder_04", "scan_boulder_e", 520, points()[::2], 5), S.lie(ground, "boulder_01", "scan_boulder_b", 420, points()[1::2], 6)],
        "strand": lambda: [S.lie(ground, "namaqualand_boulder_06", "scan_boulder_d", 90, strand(), 7)],
        "crags_west": lambda: [S.one([S.drape(ground, "coastal_cliff_02", 46000, "west", (43.6, 7.0), (.9, 9.6), (-23.6, -33.4), 1.1)])],
        "crags_cave": lambda: [S.drape(ground, "namaqualand_cliff_01", 14000, "west", (53.0, 42.6), (4.3, 9.6), (-23.6, -33.4), .7)],
        "crags_east": lambda: [S.one([S.drape(ground, "coastal_cliff_02", 24000, "east", (7.0, 24.0), (.9, 9.2), (24.6, 34.4), 1.0, part=(0, .5)),
            S.drape(ground, "coastal_cliff_02", 24000, "east", (43.0, 53.0), (.9, 8.6), (24.6, 34.4), 1.0, part=(.5, .85))])],
        "crags_back": lambda: [S.one([S.drape(ground, "namaqualand_cliff_02", 24000, "back", (-36.0, -16.2), (.9, 13.6), (5.6, 2.6), .8), S.drape(ground, "namaqualand_cliff_02", 24000, "back", (20.2, 38.0), (.9, 13.6), (5.6, 2.6), .8, flip=True),
            S.drape(ground, "namaqualand_cliff_02", 24000, "back", (-17.0, 21.0), (8.4, 13.8), (5.6, 2.6), .7)])],
    }
