"""What grows in the Garden: flowers, corals, fans, veils and lamps as meshes. Vertex colour as in bloom.gdshader.
Whatever has several stems goes well below its origin with each of them: on a slope the outer ones stand lower than the middle."""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.append(str(Path(__file__).resolve().parents[1] / "l4_fever"))
import field
import membranes
import solids
from membranes import sheet

MAT = "../../levels/garden/materials/"
PETAL, LAMP, STALK, RIB, VEIL, FLESH, GRASS, RIBBON = (MAT + n for n in ("petal", "lamp", "stalk", "rib", "veil", "polyp", "grass", "ribbon"))
SWAP = {membranes.VEIL: VEIL, membranes.LAMP: LAMP, membranes.RIB: RIB, membranes.VESSEL: STALK, membranes.SICK: STALK}


def ours(m):
    """A mesh of the Fever's builders in the Garden's materials."""
    return solids.Mesh().merge(m, swap=SWAP)


def grid(material, P, colour, outward=None, both=False):
    m = solids.Mesh()
    sheet(m, material, np.asarray(P, float), *colour, both=both, outward=outward)
    return m


def round_(seg, rows):
    return np.meshgrid(np.linspace(0, math.pi, rows + 1), np.linspace(0, 2 * math.pi, seg + 1), indexing="ij")


def ball(m, at, r, material=LAMP, seg=9, rows=6, long=1.15, move=0.1, tone=0.5, lit=1.0):
    T, A = round_(seg, rows); w = 1 + 0.06 * np.abs(np.sin(A * 2.5))
    P = np.stack([np.sin(T) * np.cos(A) * w, -np.cos(T) * long, np.sin(T) * np.sin(A) * w], -1) * r + np.asarray(at, float)
    sheet(m, material, P, 0.0, move, tone, lit, both=False, outward=at)


def flower(m, at=(0, 0, 0), height=3.0, spread=1.9, petals=8, rings=3, seed=1, droop=0.22, seg=(6, 10), stalk=True, lean=0.12, material=PETAL, ground=None):
    """Between a flower and a sea anemone: a ridged stalk that spreads at its foot, rings of ruffled petals that curl over, a throat of lamps."""
    g = np.random.default_rng(seed); at = np.asarray(at, float); t = g.uniform(-lean, lean, 2); top = at + (t[0] * height, height * 0.72, t[1] * height)
    if stalk:
        k = solids.smooth_path(np.array([at - (0, 0.15, 0), at + (0.02 * height, height * 0.22, 0), at + (t[0] * height * 0.4, height * 0.5, t[1] * height * 0.4), top]), max(0.12, height * 0.05))
        m.tube(STALK, k, np.array([0.150, 0.085, 0.060, 0.055, 0.105]) * height ** 0.85, 10, cap=False, wear=0.12, grime=0.02, wet=0.5)
        for i in range(5):                       # roots over the ground
            a = i * 1.257 + g.uniform(-.3, .3); l = height * g.uniform(0.16, 0.30)
            foot = [at + (math.cos(a) * 0.05 * height, height * 0.10, math.sin(a) * 0.05 * height), at + (math.cos(a) * l * 0.55, 0.03 * height, math.sin(a) * l * 0.55), at + (math.cos(a + .2) * l, -0.04, math.sin(a + .2) * l)]
            if ground:                           # they follow it, up and down
                foot[1][1] += ground(*foot[1][[0, 2]]) - at[1]; foot[2][1] += ground(*foot[2][[0, 2]]) - at[1] - 0.06
            m.tube(STALK, foot, [0.05 * height, 0.035 * height, 0.012 * height], 6, cap=False, wear=0.15, grime=0, wet=0.4)
        R = 0.105 * height ** 0.85; m.tube(STALK, [top - (0, 0.035 * height, 0), top + (0, 0.005 * height, 0), top + (0, 0.05 * height, 0)], [R * 0.8, R * 1.05, R * 0.15], 10, cap=False, wear=0.12, grime=0.02, wet=0.5)      # the head sits on the stalk: petals and lamps grow out of this
    for ring in range(rings):
        n = petals - ring; long = spread * (1.0, 0.72, 0.44, 0.3)[ring]; lift = (0.55, 1.15, 1.9, 2.6)[ring]
        for i in range(n):
            a = (i + 0.5 * ring) / n * 2 * math.pi + g.uniform(-.08, .08); out = np.array([math.cos(a), 0, math.sin(a)]); side = np.array([-math.sin(a), 0, math.cos(a)])
            S, T = np.meshgrid(np.linspace(-1, 1, seg[0] + 1), np.linspace(0, 1, seg[1]), indexing="ij"); r = long * g.uniform(0.9, 1.1); w = r * (0.46 if ring < 2 else 0.4) * np.sin(np.clip(T * 0.90 + 0.10, 0, 1) * math.pi) ** 0.55
            frill = 0.07 * r * np.sin(S * 7 + T * 9 + i * 2) * np.abs(S) ** 2 * T
            y = height * 0.14 * lift * np.sin(T * 2.3) - droop * r * T ** 3 + 0.12 * r * S ** 2 * (1 - T * 0.4) + frill
            P = top + out * (T * r)[..., None] + side * (S * w)[..., None] + np.array([0, 1.0, 0]) * y[..., None]
            sheet(m, material, P, 0.55 * np.exp(-(S * 6) ** 2) * (1 - T * 0.6), 0.75 * T, np.clip(0.25 + 0.30 * ring + 0.35 * T, 0, 1), 1.15 - 0.55 * T + 0.35 * (T > 0.93))
    for k in range(7):
        a = k * 2.4; q = spread * 0.13 * math.sqrt(k / 7); h = height * (0.16 + 0.10 * g.uniform())
        end = top + (math.cos(a) * q * 1.6, h, math.sin(a) * q * 1.6)
        m.tube(STALK, [top + (math.cos(a) * q * 0.4, 0, math.sin(a) * q * 0.4), end], 0.012 * spread, 4, cap=False, wear=0.0, grime=0.2, wet=0.7); ball(m, end, 0.055 * spread, seg=7, rows=5, move=0.2)
    return top


def tubes(seed=1, n=7, high=0.9):
    """Tube sponges leaning away from each other, with bright mouths."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(n):
        a, r = i * 2.4, 0.13 * math.sqrt(i); h = high * g.uniform(0.45, 1.0) * (1.1 - r); w = g.uniform(0.07, 0.12) * (0.7 + high * 0.4)
        T, A = np.meshgrid(np.linspace(0, 1, 9), np.linspace(0, 2 * math.pi, 11), indexing="ij")
        rad = w * np.interp(T, [0, .25, .7, .82, .88, 1], [1.0, .8, 1.0, 1.18, 1.0, .55]) * (1 + 0.05 * np.sin(A * 5)); y = h * np.interp(T, [0, .25, .7, .82, .88, 1], [0, .3, .9, 1.0, 1.0, .72])
        x, z = math.cos(a) * (r + 0.35 * r * y / h), math.sin(a) * (r + 0.35 * r * y / h)
        m.merge(grid(FLESH, np.stack([x + np.sin(A) * rad, y - 0.03 - 0.16 * (T == 0), z - np.cos(A) * rad], -1), (0.25 * (T < 0.2), 0.12 * T, g.uniform(), 0.2 + 1.3 * (T > 0.8)), None if True else 0, False))
    return m


def mound(seed=2):
    """Brain coral: a low cushion with winding valleys that glow."""
    T, A = np.meshgrid(np.linspace(0, math.pi * 0.56, 15), np.linspace(0, 2 * math.pi, 31), indexing="ij"); s = np.sin(T); lump = np.empty(T.shape); maze = np.empty(T.shape)
    for i in np.ndindex(T.shape):
        p = (s[i] * math.cos(A[i]), math.cos(T[i]), s[i] * math.sin(A[i])); lump[i] = field.noise(p[0] * 1.6, p[1] * 1.6, p[2] * 1.6, seed); maze[i] = math.sin(field.noise(p[0] * 2.4, p[1] * 2.4, p[2] * 2.4, seed + 3) * 22)
    lump[:, -1], maze[:, -1] = lump[:, 0], maze[:, 0]; r = 0.5 * (1 + 0.28 * lump + 0.035 * maze)
    return grid(FLESH, np.stack([np.cos(A) * s * r, np.cos(T) * r * 0.78 - 0.03, np.sin(A) * s * r], -1), (0.0, 0.03, 0.4 + 0.3 * lump, 0.25 + 0.75 * np.clip(-maze, 0, 1)), (0, 0, 0))


def fan(seed=3, high=1.5):
    """A sea fan: one flat tree of fine twigs, each ending in a bead of light."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    def grow(p, a, l, r, depth):
        q = p + np.array([math.sin(a) * l, math.cos(a) * l, g.uniform(-.06, .06) * l]); mid = (p + q) / 2 + (math.cos(a) * l * 0.08, 0, 0)
        m.tube(STALK if depth < 2 else FLESH, [p, mid, q], [r, r * 0.85, r * 0.7], 5 if depth < 3 else 3, cap=False, wear=0.1, grime=0.06 * depth, wet=0.3 + 0.1 * depth)
        if depth >= 5:
            ball(m, q, 0.017, seg=4, rows=3, tone=0.6); return
        for s in (-1, 1) if depth % 2 or g.random() < 0.5 else (-1, 0, 1):
            grow(q, a * 0.88 + s * g.uniform(0.24, 0.50), l * g.uniform(0.70, 0.86), r * 0.66, depth + 1)
    grow(np.array([0, -0.05, 0.0]), 0.0, high * 0.26, 0.035, 0)
    return m


def fern(seed=4, n=9, high=1.0):
    """Feather stars: arms that rise and roll in at the tip, feathered both sides."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(n):
        a = i / n * 2 * math.pi + g.uniform(-.25, .25); h = high * g.uniform(0.75, 1.1); t = np.linspace(0, 1, 21)
        curl = np.clip((t - 0.62) / 0.38, 0, 1) * 3.9; rad = 0.42 * h * np.sin(np.minimum(t, 0.75) * 1.7) + 0.10 * h * (1 - np.cos(curl)) * -1 + 0.02; y = h * np.sin(np.minimum(t / 0.7, 1.0) * 1.45) + 0.10 * h * np.sin(curl)
        out, side = np.array([math.cos(a), 0, math.sin(a)]), np.array([-math.sin(a), 0, math.cos(a)]); spine = out * rad[:, None] + np.array([0, 1.0, 0]) * y[:, None]
        w = 0.080 * h * np.sin(np.clip(t * 0.93 + 0.05, 0, 1) * math.pi) ** 0.7 + 0.004; S = np.linspace(-1, 1, 5)[:, None]; comb = 1 - 0.24 * (np.arange(21) % 2)
        P = spine[None] + side[None, None] * (S * (w * np.where(np.abs(S) > 0.9, comb, 1.0)))[..., None] - np.array([0, 1.0, 0]) * (np.abs(S) * w * 0.35)[..., None]
        sheet(m, PETAL, P, 0.7 * (np.abs(S) < 0.1), 0.6 * t[None], 0.3 + 0.5 * t[None], 0.75 + 0.9 * np.abs(S) * t[None])
    return m


def plate(seed=5):
    """A shelf of table coral, for walls: grows along +Y, which the scatter turns out of the wall."""
    m = solids.Mesh(); g = np.random.default_rng(seed)
    for k, (r, h, dx) in enumerate(((0.75, 0.30, 0.0), (0.5, 0.62, 0.16), (0.32, 0.88, -0.10))):
        T, A = np.meshgrid(np.linspace(0, 1, 7), np.linspace(0, 2 * math.pi, 25), indexing="ij"); rim = 1 + 0.10 * np.sin(A * 5 + k) + 0.06 * np.sin(A * 11 + seed)
        y = h + 0.10 * r * T ** 2 + 0.05 * r * np.sin(A * 7) * T ** 2 - 0.30 * (1 - T) ** 4
        P = np.stack([dx + np.cos(A) * T * r * rim, y, np.sin(A) * T * r * rim], -1); sheet(m, PETAL, P, 0.25 * (1 - T), 0.12 * T, 0.2 + 0.6 * T, 0.18 + 1.1 * T ** 6)
        m.tube(STALK, [(dx * 0.3, -0.1, 0), (dx, h - 0.24, 0)], [0.09, 0.06], 7, cap=False, wear=0.2, grime=0, wet=0.4)
    return m


def star(seed=6):
    """A handful of small open flowers close to the ground."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(6):
        a, r = i * 2.4, 0.24 * math.sqrt(i); s = g.uniform(0.08, 0.15); c = np.array([math.cos(a) * r, g.uniform(0.05, 0.2), math.sin(a) * r]); tone = g.uniform()
        m.tube(STALK, [(c[0] * 0.8, -0.14, c[2] * 0.8), c + (0, s * 0.15, 0)], [0.014, 0.010], 4, cap=False, wear=0, grime=0, wet=0.4)
        for k in range(6):
            b = k / 6 * 2 * math.pi + i; out, side = np.array([math.cos(b), 0, math.sin(b)]), np.array([-math.sin(b), 0, math.cos(b)]); t = np.linspace(0, 1, 4)[None]; q = np.array([-1, 0, 1.0])[:, None]
            w = s * 0.5 * np.sin(np.clip(t * 0.85 + 0.15, 0, 1) * math.pi) ** 0.6; P = c + out * (t * s * 1.3)[..., None] + side * (q * w)[..., None] + np.array([0, 1.0, 0]) * (s * 0.55 * np.sin(t * 2.2) + 0.1 * s * np.abs(q))[..., None]
            sheet(m, PETAL, P, 0.0, 0.5 * t, tone, 0.9 - 0.3 * t)
        ball(m, c + (0, s * 0.18, 0), s * 0.22, seg=5, rows=4)
    return m


def tuft(seed=7, n=26, high=0.55, wide=0.012, mat=GRASS, glow=0.6, stiff=0.0):
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(n):
        a, r = i * 2.4, 0.42 * math.sqrt((i + 0.5) / n); h = high * g.uniform(0.45, 1.15); f = g.uniform(0, 6.28); w = wide * g.uniform(0.7, 1.3); b = high * g.uniform(0.1, 0.55); t = np.linspace(0, 1, 5)
        x = math.cos(a) * r + math.cos(f) * b * t ** 2; z = math.sin(a) * r + math.sin(f) * b * t ** 2; k = np.array([-math.sin(f), 0, math.cos(f)]); c = np.stack([x, h * t - 0.03 - 0.12 * (t == 0), z], 1); s = (w * (1 - t) ** 0.6 + 0.003)[:, None]
        v = np.concatenate([c - k * s, c + k * s]); idx = np.concatenate([[[j, j + 1, j + 5], [j + 1, j + 6, j + 5]] for j in range(4)])
        m.add(mat, v, np.tile([math.cos(f) * 0.5, 1.0, math.sin(f) * 0.5], (10, 1)) / 1.118, idx, np.tile(t, 2), g.uniform(), stiff, glow * (g.random() < 0.5) + 0.2)
    return m


def beads(seed=8):
    """Short fat fingers with bright tips."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(15):
        a, r = i * 2.4, 0.33 * math.sqrt((i + 0.5) / 15); h = g.uniform(0.09, 0.26) * (1.35 - r * 2); w = g.uniform(0.026, 0.046); T, A = np.meshgrid(np.linspace(0, 1, 6), np.linspace(0, 2 * math.pi, 7), indexing="ij")
        q = w * (0.7 + 0.6 * T ** 2) * np.sqrt(np.clip(1 - T ** 6, 0, 1)); P = np.stack([math.cos(a) * r + np.sin(A) * q + 0.06 * math.cos(a) * T, h * T - 0.02 - 0.10 * (T == 0), math.sin(a) * r - np.cos(A) * q + 0.06 * math.sin(a) * T], -1)
        sheet(m, GRASS, P, T, g.uniform(), 0.6, 1.0, both=False, outward=(math.cos(a) * r, h / 2, math.sin(a) * r))
    return m


def kelp(seed=9, n=8, high=5.0):
    """Tall ribbons that stand in the air as if it were water."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(n):
        a, r = i * 2.4, 0.35 * math.sqrt(i); h = high * g.uniform(0.6, 1.0); f = g.uniform(0, 6.28); t = np.linspace(0, 1, 18); k = np.array([-math.sin(f), 0, math.cos(f)]); o = np.array([math.cos(f), 0, math.sin(f)])
        c = np.array([math.cos(a) * r, -0.1, math.sin(a) * r]) + np.array([0, 1.0, 0]) * (h * t - 0.55 * (t == 0))[:, None] + o * (0.28 * np.sin(t * 7 + i) * t + 0.8 * t ** 2)[:, None]; w = 0.105 * np.sin(np.clip(t * 0.9 + 0.08, 0, 1) * math.pi) ** 0.6 * (1 + 0.25 * np.sin(t * 26)) + 0.01
        P = np.stack([c - k * w[:, None], c + o * (0.05 * np.sin(t * 20))[:, None], c + k * w[:, None]]); nrm = np.tile(o * 0.8 + (0, 0.6, 0), (54, 1)); i0 = np.array([[q * 18 + j, q * 18 + j + 1, (q + 1) * 18 + j] for q in range(2) for j in range(17)]); i1 = np.array([[q * 18 + j + 1, (q + 1) * 18 + j + 1, (q + 1) * 18 + j] for q in range(2) for j in range(17)])
        m.add(RIBBON, P.reshape(-1, 3), nrm, np.concatenate([i0, i1]), np.concatenate([t * 0.85 + 0.15, t * 0.45, t * 0.85 + 0.15]), np.repeat([0.95, 0.1, 0.95], 18) * g.uniform(0.6, 1.0), 0.0, np.repeat([1.2, 0.2, 1.2], 18))
    return m


def threads(seed=10, n=9, long=3.2):
    """Beaded strings that hang from a roof. Hangs along +Y, because the scatter turns +Y out of the wall."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(n):
        a, r = i * 2.4, 0.5 * math.sqrt((i + 0.5) / n); l = long * g.uniform(0.4, 1.0); x, z = math.cos(a) * r, math.sin(a) * r; t = np.linspace(0, 1, 5)
        m.tube(STALK, np.stack([x + 0.05 * np.sin(t * 4 + i), l * t - 0.1 - 0.25 * (t == 0), z + 0.05 * np.cos(t * 5 + i)], 1), 0.007, 3, cap=False, wear=0, grime=0.0, wet=0.8)
        for k in range(int(l / 0.42)):
            q = (k + 1) * 0.42 / l; ball(m, (x + 0.05 * math.sin(q * 4 + i), l * q - 0.1, z + 0.05 * math.cos(q * 5 + i)), 0.022 + 0.035 * q ** 2, seg=5, rows=4, tone=g.uniform())
    return m


def lanterns(seed=11, n=5, long=2.2, size=0.24):
    """A bunch of lamp organs on threads, also along +Y."""
    g = np.random.default_rng(seed); m = solids.Mesh()
    for i in range(n):
        a, r = i * 2.4, 0.5 * math.sqrt(i / n); l = long * g.uniform(0.4, 1.0); x, z = math.cos(a) * r, math.sin(a) * r; s = size * g.uniform(0.6, 1.15)
        m.tube(STALK, [(x * 0.4, -0.3, z * 0.4), (x * 0.9, l * 0.6, z * 0.9), (x, l, z)], [0.04, 0.018, 0.03], 5, cap=False, wear=0.2, grime=0, wet=0.4); ball(m, (x, l + s, z), s, seg=12, rows=8, long=1.3, tone=g.uniform())
        q = np.linspace(0, 2 * math.pi, 15); T, A = np.meshgrid(np.linspace(0, 1, 4), q, indexing="ij"); rr = s * (0.35 + 0.95 * np.sin(T * 1.6)); P = np.stack([x + np.cos(A) * rr, l - s * 0.25 + s * 0.95 * T ** 1.6 + 0.08 * s * np.sin(A * 7) * T, z + np.sin(A) * rr], -1); sheet(m, PETAL, P, 0.15, 0.25 * T, 0.5, 0.4 + 0.5 * T)      # a skirt round its neck
    return m


def bush(seed, height, spread, petals=8, rings=3):
    m = solids.Mesh(); flower(m, height=height, spread=spread, seed=seed, petals=petals, rings=rings, seg=(5, 8)); return m


ALL = dict(grass=lambda: tuft(), grass_tall=lambda: tuft(17, 20, 1.15, 0.016, glow=0.9), beads=beads, star=star, tubes=tubes, tubes_tall=lambda: tubes(21, 9, 1.8), brain=mound, fan=fan, fan_big=lambda: fan(23, 2.6), fern=fern, fern_big=lambda: fern(24, 12, 1.9), plate=plate, kelp=kelp,
    threads=threads, threads_long=lambda: threads(25, 13, 6.5), lanterns=lanterns, lanterns_big=lambda: lanterns(26, 7, 4.6, 0.46), bloom_a=lambda: bush(31, 1.5, 0.95, 7, 3), bloom_b=lambda: bush(32, 2.7, 1.6, 8, 3), bloom_c=lambda: bush(33, 4.6, 2.5, 9, 4))


# ---- Small lives. Forward is -Z
def snail():
    """A lantern-snail, foot and horns: about a metre long."""
    m = solids.Mesh(); T, A = np.meshgrid(np.linspace(0, 1, 15), np.linspace(0, 2 * math.pi, 15), indexing="ij"); z = -0.62 + 1.35 * T
    w = 0.20 * np.interp(T, [0, .06, .2, .5, .85, 1], [.15, .72, .95, 1.1, .5, .02]); h = np.interp(T, [0, .06, .2, .4, .85, 1], [.05, .20, .24, .17, .06, .01]); low = np.sin(A) < 0
    y = np.where(low, 0.02 * np.sin(A), h * np.sin(A)) + 0.02; skirt = 1 + 0.35 * np.exp(-(np.sin(A) * 3) ** 2) * (1 + 0.15 * np.sin(T * 40))
    m.merge(grid(FLESH, np.stack([np.cos(A) * w * skirt, y, z], -1), (0.15 * (np.sin(T * 60) > 0.6), 0.10, 0.5, 0.5 + 0.6 * low), (0, 0.05, 0)))
    for x in (-1, 1):
        p = np.array([(0.07 * x, 0.18, -0.52), (0.13 * x, 0.36, -0.62), (0.17 * x, 0.44, -0.74)]); m.tube(STALK, solids.smooth_path(p, 0.05), [0.026, 0.016, 0.014], 6, cap=False, wear=0, grime=0.15, wet=0.5); ball(m, p[-1], 0.036, seg=8, rows=6)
        m.tube(STALK, [(0.06 * x, 0.07, -0.58), (0.10 * x, 0.06, -0.72)], [0.018, 0.010], 5, cap=True, wear=0, grime=0.1, wet=0.4)
    return m


def snail_shell():
    """Its lantern: a thin wound shell with the light inside, set on the origin of the foot."""
    m = solids.Mesh(); a = np.linspace(0, 2 * math.pi * 2.6, 84); r = 0.235 * np.exp(-0.135 * a); tube_ = 0.80 * r + 0.004; side = 0.02 * a / 2
    c = np.stack([side * 0, 0.42 + np.sin(a - 0.9) * r, 0.10 - np.cos(a - 0.9) * r], 1); T, A = np.meshgrid(np.arange(84), np.linspace(0, 2 * math.pi, 15), indexing="ij")
    out = np.stack([a * 0, np.sin(a - 0.9), -np.cos(a - 0.9)], 1); rib = 0.5 + 0.5 * np.cos(a * 7); R = tube_[:, None] * (1 + 0.05 * rib[:, None]) * (1 - 0.0 * A)
    P = c[:, None] + out[:, None] * (np.cos(A) * R)[..., None] + np.array([1.0, 0, 0]) * (np.sin(A) * R * 0.95 * np.sign(1))[..., None]
    sheet(m, VEIL, P, 0.65 * (rib[:, None] > 0.86), 0.0, 0.3 + 0.4 * (T / 84), 1.9 - 0.5 * np.cos(A) ** 2, both=True); ball(m, (0, 0.42, 0.10), 0.16, seg=12, rows=9, move=0.0, lit=0.9)
    return m


def fish():
    """A ribbon fish laid out straight: z is how far behind its nose, in body lengths. fish.gdshader bends it along its way."""
    m = solids.Mesh(); t = np.linspace(0, 1, 34); q = np.linspace(-1, 1, 9); S, T = np.meshgrid(q, t, indexing="ij")
    body = np.interp(T, [0, .03, .10, .3, .8, 1], [.015, .06, .085, .075, .03, .004]); fin = np.interp(T, [0, .08, .16, .5, .85, 1], [0, .0, .10, .13, .09, .16]) * (1 + 0.16 * np.sin(T * 70))
    y = np.sign(S) * (np.minimum(np.abs(S) * 2, 1) * body + np.clip(np.abs(S) * 2 - 1, 0, 1) * fin); x = 0.022 * np.sqrt(np.clip(1 - (S * 2) ** 2, 0, 1)) * np.interp(T, [0, .05, .3, 1], [.3, 1.2, 1, .2])
    for s in (-1, 1):
        sheet(m, MAT + "fish", np.stack([x * s, y, T], -1), 0.5 * (np.abs(np.abs(S) - 0.5) < 0.05), np.clip(np.abs(S) * 2 - 1, 0, 1), T, 0.5 + 0.8 * (np.abs(S) > 0.9) + 0.5 * (np.abs(S) < 0.1), both=False, outward=(-s * 9, 0, 0.5))
        T2, A2 = round_(7, 5); sheet(m, MAT + "fish", np.stack([0.022 * s + np.sin(T2) * np.cos(A2) * 0.007, 0.018 - np.cos(T2) * 0.013, 0.055 + np.sin(T2) * np.sin(A2) * 0.013], -1), 1.0, 1.0, 0.0, 0.0, both=False, outward=(0.022 * s, 0.018, 0.055))      # an eye
    return m


def pebble():
    m = solids.Mesh(); m.rock("rock_prop", 0.07, seed=5, detail=2, rough=0.15, squash=(1.2, 0.7, 0.9)); return m


ALL.update(snail=snail, snail_shell=snail_shell, fish=fish, pebble=pebble)


# ---- For the two cuts one mends by hand
def dish():
    """A flower that holds light: opens along +Y."""
    m = solids.Mesh(); flower(m, at=(0, -0.43, 0), height=0.6, spread=0.72, petals=8, rings=2, seed=51, droop=-0.35, stalk=False, lean=0.0); return m


def stem():
    m = solids.Mesh(); p = solids.smooth_path(np.array([(0.10, -0.1, 0), (-0.05, 0.4, 0.04), (0.04, 0.95, -0.03), (0, 1.42, 0)]), 0.1); m.tube(STALK, p, [0.17, 0.10, 0.075, 0.12], 10, cap=False, wear=0.15, grime=0.02, wet=0.5)
    for i in range(6):
        a = i * 1.047; m.tube(STALK, [(math.cos(a) * 0.08, 0.16, math.sin(a) * 0.08), (math.cos(a) * 0.32, 0.05, math.sin(a) * 0.32), (math.cos(a + .2) * 0.6, -0.05, math.sin(a + .2) * 0.6)], [0.07, 0.05, 0.015], 6, cap=False, wear=0.15, grime=0, wet=0.4)
    ball(m, (0, 1.42, 0), 0.13, RIB, 12, 8, move=0.0); return m


def pad():
    """A soft cushion to stand on, a metre and a bit across; pressed flat it sends its water on."""
    m = solids.Mesh(); T, A = np.meshgrid(np.linspace(0, 1, 12), np.linspace(0, 2 * math.pi, 37), indexing="ij"); r = 1.15 * np.sin(T * math.pi / 2) * (1 + 0.035 * np.sin(A * 9) * T); y = 0.42 * np.cos(T * math.pi / 2) ** 0.7 * (1 + 0.10 * np.cos(A * 9) * T) - 0.04
    sheet(m, FLESH, np.stack([np.cos(A) * r, y, np.sin(A) * r], -1), 0.3 * (np.cos(A * 9) < -0.8), 0.0, 0.5, 0.35 + 0.5 * T, both=False, outward=(0, -3, 0))
    for i in range(9):
        a = (i + 0.5) / 9 * 2 * math.pi; ball(m, (math.cos(a) * 1.16, 0.05, math.sin(a) * 1.16), 0.075, seg=8, rows=6, move=0.0)
    return m


def bladder():
    """What the pads fill: a clear bulb on a stalk that hangs its lip over the cut (+X). The water in it is a mesh of its own."""
    m = solids.Mesh(); m.tube(STALK, solids.smooth_path(np.array([(-0.2, -0.1, 0), (-0.1, 0.5, 0.05), (0, 1.0, 0)]), 0.1), [0.30, 0.16, 0.22], 12, cap=False, wear=0.15, grime=0.0, wet=0.5)
    T, A = np.meshgrid(np.linspace(0, 1, 17), np.linspace(0, 2 * math.pi, 25), indexing="ij"); r = np.interp(T, [0, .08, .3, .6, .85, 1], [.10, .38, .66, .60, .26, .20]) * (1 + 0.03 * np.sin(A * 8)); c = np.stack([0.75 * np.clip(T - 0.72, 0, 1) ** 1.2 * 3.2, 1.0 + 1.75 * T - 0.9 * np.clip(T - 0.85, 0, 1) * 3, T * 0], -1)
    sheet(m, VEIL, c + np.stack([np.cos(A) * r, T * 0, np.sin(A) * r], -1), 0.7 * (np.sin(A * 8) > 0.92), 0.03, 0.4, 0.35, both=True); return m


def bulb():
    """The water in the bladder, 1 m high from its own origin."""
    m = solids.Mesh(); T, A = round_(20, 12); sheet(m, LAMP, np.stack([np.sin(T) * np.cos(A) * 0.55, 0.5 - np.cos(T) * 0.5, np.sin(T) * np.sin(A) * 0.55], -1), 0.0, 0.0, 0.5, 0.6, both=False, outward=(0, 0.5, 0)); return m


def bead():
    m = solids.Mesh(); ball(m, (0, 0.06, 0), 0.09, seg=10, rows=7, move=0.0, lit=0.35); return m


ALL.update(dish=dish, stem=stem, pad=pad, bladder=bladder, bulb=bulb, bead=bead)
