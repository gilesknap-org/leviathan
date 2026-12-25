"""Tiled walls and floors for the wet rooms, laid tile by tile, and the curtain of the sick bay. A tile takes its face from any square of the
artist's sheet (mat_tile, 16 by 16 in two metres), mostly the sound ones; each lies a hair crooked, so that lamps break up in them."""
import functools
import math

import numpy as np
from PIL import Image

import export
import fittings as F
import joinery
from fittings import CONCRETE, STEEL, plain, sheet, wave
from solids import Mesh, euler

T, GAP = .125, .0032


@functools.cache
def squares():
    """The sheet's squares, soundest first: (column, row)."""
    im = np.asarray(Image.open(export.HERE.parents[1] / "game/world/textures/mat_tile/albedo.jpg").convert("L").resize((512, 512), Image.BOX), float)
    cell = im.reshape(16, 32, 16, 32).swapaxes(1, 2)[:, :, 4:-4, 4:-4]
    rough = cell.std((2, 3)) + .3 * np.abs(cell.mean((2, 3)) - np.median(cell)); order = np.argsort(rough, axis=None)
    return [(int(k % 16), int(k // 16)) for k in order]


def laid(m, cells, place, grime, seed, wear=0.0, broken=.10, tilt=.007):
    """cells: (i, k) of the tiles that are there. place: (u, v, up) in tiles to a point, up being how far it stands out of the bed."""
    rng, sq = np.random.default_rng(seed), squares()
    V, UV, G = [], [], []
    g = GAP / T / 2
    for i, k in cells:
        c, r = sq[int(rng.integers(150, 256)) if rng.random() < broken else int(rng.integers(0, 130))]
        lean, h = rng.normal(0, tilt, 2) * T, rng.normal(0, .0004)
        turn = rng.integers(4); q = [(0, 0), (1, 0), (1, 1), (0, 1)]
        for n, (a, b) in enumerate(q):
            u, v = i + (g if a == 0 else 1 - g), k + (g if b == 0 else 1 - g)
            V.append(place(u, v, h + lean[0] * (a - .5) + lean[1] * (b - .5))); G.append((u, v))
            ta, tb = q[(n + turn) % 4]; UV.append(((c + .045 + .91 * ta) / 16, (r + .045 + .91 * tb) / 16))
    V, G = np.array(V), np.array(G); n = len(V) // 4
    I = (np.arange(n)[:, None, None] * 4 + np.array([(0, 1, 2), (0, 2, 3)])).reshape(-1, 3)
    N = np.cross(V[1::4] - V[0::4], V[3::4] - V[0::4]); N /= np.linalg.norm(N, axis=1, keepdims=True)
    front = place(0, 0, 1) - place(0, 0, 0)
    if (N @ front).sum() < 0:
        N, I = -N, I[:, ::-1]
    m.add("mat_tile", V, np.repeat(N, 4, 0), I, wear, np.clip(grime(G[:, 0], G[:, 1]) + np.repeat(rng.normal(0, .04, n), 4), 0, 1), 0, .97, uv=UV)


def patchy(cols, rows, starts, rng, keep=()):
    """Where tiles have come away: each hole grows from a start, a tile at a time."""
    gone = set()
    for (i, k), size in starts:
        hole = {(i, k)}
        while len(hole) < size:
            a, b = list(hole)[rng.integers(len(hole))]; d = ((1, 0), (-1, 0), (0, -1), (0, -1), (0, 1))[rng.integers(5)]
            q = (a + d[0], b + d[1])
            if 0 <= q[0] < cols and 0 <= q[1] < rows and q not in keep:
                hole.add(q)
        gone |= hole
    return gone


def holes(m, gone, there, place, seed, deep=.011):
    """The edges of the tiles round a hole, and in some of its squares what stayed when the rest broke off."""
    rng = np.random.default_rng(seed); front = place(0, 0, 1) - place(0, 0, 0)
    for i, k in sorted(gone):
        for (di, dk), (a, b) in (((1, 0), ((1, 0), (1, 1))), ((-1, 0), ((0, 0), (0, 1))), ((0, 1), ((0, 1), (1, 1))), ((0, -1), ((0, 0), (1, 0)))):
            if (i + di, k + dk) in there:
                P = np.array([[place(i + a[0], k + a[1], 0), place(i + a[0], k + a[1], -deep)], [place(i + b[0], k + b[1], 0), place(i + b[0], k + b[1], -deep)]])
                out = place(i - di, k - dk, 0) - place(i, k, 0); sheet(m, "ceramic", P, out=out, wear=0, grime=.55)
        if rng.random() < .42:      # a corner of it is still stuck fast
            a, b, c = rng.uniform(.25, .85), rng.uniform(.25, .85), rng.uniform(.2, .6)
            q = [(0, 0), (a, 0), (a * c + .1, b * c + .08), (0, b)]; r = rng.integers(4)
            for _ in range(r):
                q = [(1 - y, x) for x, y in q]
            V = np.array([place(i + x, k + y, 0) for x, y in q]); W = np.array([place(i + x, k + y, -deep) for x, y in q])
            n = front / np.linalg.norm(front); I = F.face(V, np.tile(n, (4, 1)), np.array([(0, 1, 2), (0, 2, 3)]))
            m.add("mat_tile", V, np.tile(n, (4, 1)), I, 0, .2, 0, .97, uv=np.array(q) / 16 * .9 + .003)
            for j in range(4):
                o = V[j] + V[(j + 1) % 4] - V.sum(0) / 2; sheet(m, "ceramic", np.array([[V[j], W[j]], [V[(j + 1) % 4], W[(j + 1) % 4]]]), out=o, grime=.35)


def sparse(near, step=8):
    """The rows and columns of a grid that are worth keeping: all of them beside a hole, else one in `step`."""
    return np.ix_(*(np.unique(np.r_[np.arange(0, q, step), q - 1, np.where(near.max(1 - a) > 0)[0]]) for a, q in enumerate(near.shape)))


def shards(m, x0, x1, z0, z1, n, seed):
    rng = np.random.default_rng(seed)
    for _ in range(n):
        x, z, r = rng.uniform(x0, x1), z1 - (z1 - z0) * rng.random() ** 1.7, rng.uniform(.018, .055); k = rng.integers(3, 6)
        a = np.sort(rng.uniform(0, 2 * math.pi, k)); q = [(r * rng.uniform(.6, 1) * math.cos(t), r * rng.uniform(.6, 1) * math.sin(t)) for t in a]
        area = sum(q[j][0] * q[(j + 1) % k][1] - q[(j + 1) % k][0] * q[j][1] for j in range(k))
        if abs(area) > 2e-4:
            m.prism("ceramic", q, .009, (x, .006, z), euler(x=90 + rng.uniform(-9, 9), y=0, z=rng.uniform(-9, 9)), wear=0, grime=.3)


COLS, ROWS, FACE, BAND = 32, 21, .312, 10


def cladding(m, there_x, seed, starts):
    """Tiles from the cove to 2.75 m, a teal course at hand height, the wall's own bed behind them. there_x: may this column have tiles?"""
    rng = np.random.default_rng(seed)
    place = lambda u, v, up=0: np.array([-2 + u * T, .125 + v * T, -FACE - up])
    cols = [i for i in range(COLS) if there_x(i)]
    gone = {q for q in patchy(COLS, ROWS, starts, rng) if q[0] in cols}
    every = {(i, k) for i in cols for k in range(ROWS)}; there = every - gone
    foul = lambda u, v: .07 + .40 * np.clip(1 - v / 4, 0, 1) ** 1.5 + .22 * np.clip(wave(u * T, v * T * .35, seed + 1, .8, 3), 0, 1) + .12 * np.clip(v / 21 - .8, 0, 1) * 5
    laid(m, sorted(q for q in there if q[1] != BAND), place, foul, seed + 2)
    dark = Mesh(); laid(dark, sorted(q for q in there if q[1] == BAND), place, foul, seed + 3); m.merge(dark, swap={"mat_tile": "glaze_teal"})
    # The joints: mortar just behind the glaze. In the holes it lies deeper, in ribs as the trowel left it
    for run in np.split(np.array(cols), np.where(np.diff(cols) > 1)[0] + 1):
        x0, x1 = -2 + run[0] * T, -2 + (run[-1] + 1) * T
        U, V = np.meshgrid(np.linspace(run[0], run[-1] + 1, 2 * len(run) + 1), np.linspace(0, ROWS, 2 * ROWS + 1), indexing="ij")
        near = np.zeros(U.shape)
        for i, k in gone:
            near = np.maximum(near, np.clip(1.25 - np.maximum(np.abs(U - i - .5), np.abs(V - k - .5)) * 1.5, 0, 1))
        bed = -.0022 - .0088 * np.clip(near * 2, 0, 1) + .0022 * near * np.sin(V * 9 + U * 2)
        g = sparse(near); sheet(m, CONCRETE, np.stack([-2 + U * T, .125 + V * T, -FACE - bed], -1)[g], grime=np.clip(.30 + .5 * np.clip(1 - V / 5, 0, 1) - .1 * near, 0, 1)[g])
        # Cove at the foot and a bullnose along the top
        a = np.linspace(0, math.pi / 2, 6); X, A = np.meshgrid(np.linspace(x0, x1, len(run) + 1), a, indexing="ij")
        sheet(m, "ceramic", np.stack([X, .125 - .125 * np.sin(A) * .98, -(FACE + .070 * (1 - np.cos(A)) + .001)], -1), out=(0, .4, -1), wear=0, grime=.55)
        m.span("ceramic", (x0, .125 + ROWS * T, -FACE - .004), (x1, .125 + ROWS * T + .022, -.25), bevel=.004, wear=0, grime=.45)
    holes(m, gone, there, place, seed + 4)
    return gone


def wall_tile():
    m = Mesh(); F.back(m); F.post(m); F.head(m)
    F.poured(m, CONCRETE, -1.99, 1.99, 2.77, 3.63, .285, seed=17); F.conduit(m, [(-1.99, 3.47, -.306), (1.99, 3.47, -.306)], .019); F.conduit(m, [(-1.99, 3.40, -.300), (1.99, 3.40, -.300)], .011)
    cladding(m, lambda i: 0 <= i < COLS, 600, [((21, 5), 13), ((22, 4), 4), ((8, 14), 5), ((27, 17), 2), ((4, 2), 3), ((14, 19), 1), ((15, 7), 1)])
    shards(m, .2, 1.4, -.62, -.40, 9, 601); shards(m, -1.7, -1.2, -.52, -.40, 3, 602)
    return F.outside(F.front(m))


def wall_tile_door():
    m = joinery.wall_door(tiled=True)
    cladding(m, lambda i: i < 7 or i > 24, 620, [((3, 15), 3), ((28, 4), 4)])
    return joinery.backed(F.front(m))


def floor_white():
    """Four metres of floor laid to a drain, trodden from the middle outward."""
    m = Mesh(); n = 32; rng = np.random.default_rng(640)
    fall = lambda u, v: -.004 * np.clip(1 - np.hypot(u - 16, v - 16) / 12, 0, 1)
    place = lambda u, v, up=0: np.array([-2 + u * T, float(fall(u, v)) + up, -2 + v * T])
    drain = {(15, 15), (15, 16), (16, 15), (16, 16)}
    gone = patchy(n, n, [((6, 24), 7), ((26, 7), 5), ((27, 22), 1), ((11, 9), 2), ((20, 27), 2)], rng, drain) - drain
    there = {(i, k) for i in range(n) for k in range(n)} - gone - drain
    foul = lambda u, v: .10 + .26 * np.clip(wave(u * T, v * T, 641, 1.5, 3) + .25, 0, 1) + .35 * np.clip(1 - np.hypot(u - 16, v - 16) / 4, 0, 1)
    laid(m, sorted(there), place, foul, 642, broken=.16, tilt=.004)
    U, V = np.meshgrid(np.linspace(0, n, 65), np.linspace(0, n, 65), indexing="ij"); near = np.zeros(U.shape)
    for i, k in gone | drain:
        near = np.maximum(near, np.clip(1.25 - np.maximum(np.abs(U - i - .5), np.abs(V - k - .5)) * 1.5, 0, 1))
    Y = fall(U, V) - .0022 - .0100 * np.clip(near * 2, 0, 1) + .0020 * near * np.sin((U + V) * 6)
    g = sparse(near); sheet(m, CONCRETE, np.stack([-2 + U * T, Y, -2 + V * T], -1)[g], out=(0, 1, 0), grime=np.clip(.45 + .3 * wave(U * T, V * T, 643, .9, 2), 0, 1)[g])
    plain(m, "steel_dark", (-2, -.15, -2), (2, -.02, 2))
    holes(m, gone, there | drain, place, 644)
    # The drain: a brass ring, bars, the dark
    m.lathe("mat_brass", [(.118, -.016), (.118, -.0035), (.112, -.002), (.094, -.004), (.092, -.020)], seg=32, wear=.5, grime=.3); m.lathe("steel_dark", [(.093, -.0155), (0, -.0155)][::-1], seg=20, grime=1)
    for i in range(-3, 4):
        w = math.sqrt(.093 ** 2 - (i * .026) ** 2); m.span("mat_brass", (i * .026 - .005, -.011, -w), (i * .026 + .005, -.0045, w), bevel=.0015, wear=.5, grime=.35)
    sheet(m, CONCRETE, np.array([[(x, -.0085, z) for z in (-.125, .125)] for x in (-.125, .125)]), out=(0, 1, 0), grime=.7)
    return m


def tarp_hanging(v=0):
    """A curtain on rings: gathered in pleats, wider at the hem. Hangs from y 0, faces -z. v: 0 waxed canvas, torn up from below; 1 and 2 the
    sick bay's washed-out cloth, 1 torn near its other end, 2 whole and drawn closer together at one side."""
    m = Mesh(); C = ("tarp_olive", "curtain_ward", "curtain_ward")[v]; n, k, o = 81, 19, 20 * v
    s = np.linspace(0, 1, n); x = -1.06 + 2.12 * s; pleats = (9, 8, 11)[v]; at, high, wide = ((.16, .52, .11), (-.58, .38, .09), (.7, .0, .1))[v]
    tear = lambda x: high * np.exp(-(np.abs(x - at) / wide) ** 1.4) + (.10, .05, .03)[v] * np.exp(-((x + (.62, -.5, -.3)[v]) / .10) ** 2) + .02 * wave(x, x * 0, 661 + o, .12, 3)
    U, V = np.meshgrid(s, np.linspace(0, 1, k), indexing="ij"); X0 = -1.06 + 2.12 * U
    drop = .045 + V * (1.885 - tear(x)[:, None])
    ph = 2 * math.pi * ((U ** 1.35 if v == 2 else U) * pleats + .25 * wave(U * 2.1, U * 0, 662 + o, .9, 2)) + .5 * wave(X0, drop, 663 + o, 1.6, 2)
    amp = (.030 + .034 * V) * (1 + .5 * wave(X0, drop * .4, 664 + o, .7, 2)) * np.clip(V * 5 + .35, 0, 1)
    Z = amp * np.sin(ph) + .012 * wave(X0, drop, 665 + o, .5, 3) * V
    X = X0 + .35 * amp * np.sin(2 * ph) + .02 * V * np.sign(X0 - at) * (np.abs(X0 - at) < .5) * tear(x)[:, None] * 2
    Y = -drop - .012 * (1 - np.cos(ph)) * (V < .1)
    P = np.stack([X, Y, Z], -1); g = .12 + .45 * V ** 3 + .30 * np.clip(wave(X0, drop, 666 + o, .9, 3), 0, 1)
    sheet(m, C, P, out=(0, 0, -1), grime=g, wear=0); sheet(m, C, P + (0, 0, .003), out=(0, 0, 1), grime=np.clip(g + .1, 0, 1), wear=0)
    m.tube(C, P[::2, -1] + (0, .004, .0015), .0045, 5, grime=.6); m.tube(C, P[::2, 0] + (0, 0, .0015), .006, 5, grime=.3)
    # The rail between its ends, a ring at each second pleat
    m.rod(STEEL, (-1.08, 0, 0), (1.08, 0, 0), .0125, 12, wear=.5, grime=.3)
    for i in range(10):
        c = -1.03 + 2.06 * i / 9; m.tube("mat_brass", [(c, -.012 + .026 * math.cos(t), .026 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 14)[:-1]], .003, 6, closed=True, wear=.4)
    return m


PIECES = {"wall_tile": wall_tile, "wall_tile_door": wall_tile_door, "floor_white": floor_white, "tarp_hanging": tarp_hanging}
