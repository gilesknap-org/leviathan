"""Stand-ins for the last scene, at true size and in place: the Nellie, the island, its head, people in blankets."""
import math

import numpy as np

from heart import Field, noise
from parts import MAT
from play import SEATS, STAGE
from solids import Mesh, euler, smooth_path

S = np.array(STAGE)


def blanket(seed, hair, tall=1.0, tin=False):
    """Somebody sitting, wrapped up. Origin on the bench under them, facing -Z."""
    rng = np.random.default_rng(seed); m = Mesh(); k = tall
    m.lathe("fabric_blanket" if seed % 2 else "tarp", [(0.33, -0.42), (0.36, -0.1), (0.31, 0.18 * k), (0.26, 0.42 * k), (0.13, 0.55 * k), (0.0, 0.57 * k)], (0, 0, 0.0), euler(x=-5), 18, squash=0.86, grime=0.4)
    m.tube("fabric_blanket" if seed % 2 else "tarp", [(-0.2, 0.02, -0.1), (-0.17, 0.0, -0.42), (-0.15, -0.38, -0.46)], 0.115, 10); m.tube("fabric_blanket" if seed % 2 else "tarp", [(0.2, 0.02, -0.1), (0.17, 0.0, -0.42), (0.15, -0.38, -0.46)], 0.115, 10)
    m.lathe("leather", [(0, -0.13), (0.08, -0.10), (0.105, 0.0), (0.09, 0.09), (0, 0.135)], (0, 0.57 * k + 0.09, -0.02), None, 16); m.lathe(hair, [(0.115, -0.02), (0.12, 0.05), (0.08, 0.13), (0, 0.155)], (0, 0.57 * k + 0.095, 0.012), euler(x=12), 16)
    m.tube("leather", [(-0.14, 0.24, -0.28), (0.0, 0.25, -0.35), (0.14, 0.24, -0.28)], 0.04, 6)
    if seed % 3 == 0: m.cyl("ceramic", 0.045, 0.09, (0, 0.27, -0.36), seg=12)
    return m


def tully():
    """A small square machine that is glad to be sitting down."""
    m = Mesh(); m.box("paint_teal", (0.44, 0.42, 0.36), (0, 0.05, 0), bevel=0.06, grime=0.4); m.box("paint_cream", (0.34, 0.24, 0.27), (0, 0.42, -0.02), bevel=0.06, grime=0.3); m.cyl("steel", 0.06, 0.1, (0, 0.24, 0), seg=12)
    for s in (-1, 1): m.cyl("lamp_flood", 0.035, 0.02, (0.075 * s, 0.44, -0.165), euler(x=-90), 14); m.tube("steel_dark", [(0.24 * s, 0.16, 0), (0.33 * s, 0.0, -0.1), (0.27 * s, -0.12, -0.24)], 0.035, 8)
    m.rod("steel", (0.1, 0.54, 0), (0.12, 0.74, 0.02), 0.008, 6); return m


def head():
    """As much of it as anyone sees: a brow, a jaw, plates worn like a cliff, and one eye. Origin at the waterline where the neck leaves the sea; it looks along -Z."""
    f = Field((-34, -60, -92), (34, 66, 40), 1.1)
    f.tube([(0, -58, 30), (0, -20, 12), (0, 8, -8), (0, 24, -28)], [24, 21, 17, 15], 8); f.blob((0, 28, -40), (17, 13, 24), 7, euler(x=-8)); f.blob((0, 21, -60), (12, 8.5, 20), 6, euler(x=-6)); f.blob((0, 14, -52), (11, 6, 22), 4, euler(x=-10))
    f.blob((0, 38, -36), (11, 6, 16), 4, euler(x=-10))
    for s in (-1, 1):
        f.tube([(s * 16, 31, -30), (s * 15.4, 33.5, -42), (s * 10.5, 30, -56)], [4.2, 3.4, 1.8], 3); f.blob((s * 16.6, 26.0, -45), (3.6, 3.0, 4.2), 1.2, cut=True)
        for k in range(5): f.tube([(s * (17 - k), 20 - k * 6, -18 + k * 7), (s * (22 - k), 24 - k * 6, -8 + k * 8), (s * (21 - k), 27 - k * 6, 3 + k * 8)], [2.0, 1.6, 0.7], 2.0)
    f.tube([(-9, 17.0, -76), (-13, 17.4, -58), (-14, 19, -42)], 0.9, 0.8, cut=True); f.tube([(9, 17.0, -76), (13, 17.4, -58), (14, 19, -42)], 0.9, 0.8, cut=True)
    f.rough(0.045, 3.2); f.rough(0.14, 1.3); f.rough(0.33, 0.6); v, n, i = f.surface()
    m = Mesh(); m.add(MAT + "hide", v, n, i, wear=0.3, grime=0.5, wet=np.clip((6 - v[:, 1]) / 14, 0, 1), cavity=np.clip(f.at(v + n * 3) / 2.8, 0, 1))
    for s in (-1, 1): m.rock(MAT + "eye", 1.0, (s * 14.9, 26.0, -45), None, seed=2, detail=3, rough=0.0, squash=(2.9, 2.6, 3.2), facet=99)
    return m


def island():
    """Used only while models/setpieces/island.glb is missing."""
    x = np.linspace(-120, 120, 60); z = np.linspace(-175, 175, 84); X, Z = np.meshgrid(x, z, indexing="ij"); r = np.sqrt((X / 118) ** 2 + (Z / 172) ** 2); p = np.stack([X, np.zeros_like(X), Z], -1)
    h = 52 * np.clip(1 - r ** 2.2, -0.5, 1) + 7 * noise(p, 0.03) + 3 * noise(p, 0.09); v = np.stack([X, h, Z], -1).reshape(-1, 3); n = len(z); a = np.array([i * n + j for i in range(len(x) - 1) for j in range(n - 1)]); idx = np.concatenate([np.stack([a, a + 1, a + n], 1), np.stack([a + 1, a + n + 1, a + n], 1)])
    from solids import normals
    nn = normals(v, idx); nn = nn if nn[:, 1].mean() > 0 else -nn; m = Mesh(); m.add(MAT + "hide", v, nn, idx, wear=0.3, grime=0.5); return m


def build(L):
    def put(name, m, pos, yaw=0): out = Mesh(); out.merge(m, S + pos, yaw); L.mesh(out, solid=False, name=name)
    import kit
    put("NellieStand", kit.cutter(), (0, 0, 0)); put("IslandStand", island(), (-330, 0, 40)); put("HeadStand", head(), (-330, 0, -150))
    b = Mesh()          # fish boxes and planks to sit on
    for x0, x1, z0, z1 in ((1.42, 1.98, 1.35, 4.25), (0.72, 1.38, 5.95, 6.55), (-1.85, -1.27, 1.8, 3.3)):
        b.span("wood_wet", (x0, 1.32, z0), (x1, 1.40, z1), bevel=0.012, grime=0.4)
        for z in ((z0 + 0.35, z1 - 0.35) if z1 - z0 > 1 else ((z0 + z1) / 2,)): b.span("wood", (x0 + 0.05, 0.95, z - 0.26), (x1 - 0.05, 1.32, z + 0.26), bevel=0.012, grime=0.5)
    put("NellieBench", b, (0, 0, 0))
    looks = dict(olwen=(1, "fabric_white", 1.0), lamb=(2, "wood_dark", 0.95), dobbs=(3, "ceramic", 0.98), kit=(4, "wood_wet", 1.03), anselm=(5, "leather", 1.2), marlow=(7, "wood_dark", 1.02))
    for who, (seed, hair, tall) in looks.items():
        x, y, z, yaw = SEATS[who]
        k = Mesh(); k.merge(blanket(seed, hair, tall), scale=1.12 if who == "anselm" else 1.0); put("Shape_" + who, k, (x, y, z), yaw)
    x, y, z, yaw = SEATS["tully"]; put("Shape_tully", tully(), (x, y, z), yaw)
