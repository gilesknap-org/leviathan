"""Mine track: rolled rail on sawn sleepers nobody laid with a ruler. Gauge, rail top, length and curves are those of tools/kit/kit_mine.py."""
import math

import numpy as np

from fittings import plain
from solids import Mesh, euler, smooth_path

GAUGE, FOOT, RUST, HEAD = .38, .040, "mat_rust", "mat_steel_bare"
# Half the section of the rail, foot to crown: x, height, and whether it is the part wheels keep bright
HALF = [(.040, 0, 0), (.045, .003, 0), (.045, .010, 0), (.018, .020, 0), (.010, .030, 0), (.0085, .046, 0), (.012, .058, 0), (.024, .065, 0), (.026, .070, 0), (.026, .084, 0), (.023, .0895, 1), (.014, .0915, 1), (0, .092, 1)]


def rail(m, path, side, seed=0, gauge=2 * GAUGE, foot=FOOT, lean=0):
    """One rail along ground points (x, z) or (x, y, z), `side` of the middle; it waves by a few millimetres, as track does that has settled."""
    p = np.asarray(path, float); p = p if p.shape[1] == 3 else np.stack([p[:, 0], 0 * p[:, 0], p[:, 1]], 1)
    t = np.gradient(p, axis=0, edge_order=2 if len(p) > 2 else 1); t /= np.linalg.norm(t, axis=1, keepdims=True)
    r = np.stack([-t[:, 2], 0 * t[:, 0], t[:, 0]], 1); r /= np.linalg.norm(r, axis=1, keepdims=True); r[:, 1] = lean; r /= np.linalg.norm(r, axis=1, keepdims=True); up = np.cross(t, r); up *= np.sign(up[:, 1:2])
    run = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    ease = np.minimum(1, np.minimum(run, run[-1] - run))[:, None]            # level and in line where the next piece joins
    mid = p + r * (gauge / 2 * side + ease * .004 * np.sin(run * 2.1 + seed)[:, None]) + up * (foot - ease * .003 * (1 + np.sin(run * 3.3 + seed * 2)[:, None]))
    sect = list(HALF) + [(-x, y, b) for x, y, b in HALF[-2::-1]]
    for (x0, y0, b0), (x1, y1, b1) in zip(sect, sect[1:]):
        flat = np.array([y1 - y0, x0 - x1]); flat /= np.linalg.norm(flat)
        v = np.vstack([mid + r * x + up * y for x, y in ((x0, y0), (x1, y1))]); n = np.vstack([r * flat[0] + up * flat[1]] * 2)
        k = np.arange(len(p) - 1); a = len(p)
        i = np.vstack([np.stack([k, k + 1, k + a + 1], 1), np.stack([k, k + a + 1, k + a], 1)])
        f = np.cross(v[i[0, 1]] - v[i[0, 0]], v[i[0, 2]] - v[i[0, 0]])
        m.add(HEAD if b0 and b1 else RUST, v, n, i if f @ n[0] > 0 else i[:, ::-1], .9 if b0 and b1 else .1, .15 if b0 and b1 else .5)
    # The sawn ends
    for e, way in ((0, -1), (-1, 1)):
        ring = np.array([mid[e] + r[e] * x + up[e] * y for x, y, _ in sect])
        v = np.vstack([ring, ring.mean(0)]); k = np.arange(len(ring)); i = np.stack([k, (k + 1) % len(ring), np.full(len(ring), len(ring))], 1)
        n = t[e] * way; f = np.cross(v[i[3, 1]] - v[i[3, 0]], v[i[3, 2]] - v[i[3, 0]])
        m.add(RUST, v, np.tile(n, (len(v), 1)), i if f @ n > 0 else i[:, ::-1], 0, .5)


def irons(rng, gauge=2 * GAUGE):
    """The plates and spikes of one sleeper that lies along x."""
    iron = Mesh()
    for s in (-1, 1):
        iron.box(RUST, (.165, .012, .105), (s * gauge / 2, .060, 0), bevel=.003, wear=.35, grime=.4)
        for e in (-1, 1):
            if rng.random() < .12:                  # one in eight has worked loose and gone
                continue
            up = rng.uniform(.004, .009) if rng.random() < .8 else rng.uniform(.014, .024); d = e * .028; x = s * gauge / 2 + e * .056
            plain(iron, RUST, (x - .008, .052, d - .008), (x + .008, .086 + up, d + .008), .2, .5)
            iron.box(RUST, (.036, .010, .024), (x - e * .006, .084 + up, d), euler(0, rng.uniform(-9, 9), e * 8), bevel=.003, wear=.6, grime=.3)
    return iron


def sleeper(m, wood, make, x, z, turn, rng, long=1.25):
    """A baulk under both rails with its plates and spikes. turn: which way it lies, degrees, 0 across z."""
    l, w = long + rng.uniform(-.11, .11), rng.uniform(.145, .20); top = .066 - rng.uniform(0, .004); push = rng.uniform(-.045, .045)
    rot = euler(rng.uniform(-1.2, 1.2), turn + rng.uniform(-3.5, 3.5), rng.uniform(-.5, .5))
    wood.append(make((push - l / 2, -.030, -w / 2), (push + l / 2, top, w / 2), 0, 2).move(rot, (x, 0, z)))
    m.merge(irons(rng), (x, 0, z), euler(0, turn, 0))


def joint(m, x, z):
    """Two bars bolted across a joint in a rail that runs along z."""
    plain(m, "steel_dark", (x - .027, FOOT + .066, z - .003), (x + .027, FOOT + .0932, z + .003), 0, .9)
    for s in (-1, 1):
        m.span(RUST, (min(x + s * .008, x + s * .021), FOOT + .022, z - .21), (max(x + s * .008, x + s * .021), FOOT + .060, z + .21), bevel=.004, wear=.45, grime=.35)
        for q in (-.155, -.055, .055, .155):
            m.rod(RUST, (x + s * .019, FOOT + .041, z + q), (x + s * .034, FOOT + .041, z + q), .0115, 6, wear=.6, grime=.3, bevel=.002)


def straight(make, seed, at, gone=None):
    """4 m along z. at: where the sleepers lie; gone: one that has rotted away and is shorter."""
    m, wood, rng = Mesh(), [], np.random.default_rng(seed); z = np.linspace(-2, 2, 13); line = np.stack([0 * z, z], 1)
    for s in (-1, 1):
        rail(m, line, s, seed + s)
    for k, q in enumerate(at):
        sleeper(m, wood, make, 0, q, 180 * (k % 2), rng, 1.08 if k == gone else 1.25)
    return m, wood


def curve(make, seed, radius, centre, count, long, a0, a1, turn):
    """An arc round `centre`, from angle a0 to a1; turn: +1 or -1, which way the sleepers go round with it."""
    m, wood, rng = Mesh(), [], np.random.default_rng(seed)
    at = lambda q: (centre[0] - math.cos(q) * radius, centre[1] + turn * math.sin(q) * radius)
    line = [at(q) for q in np.linspace(a0, a1, 13 if radius < 3 else 25)]
    for s in (-1, 1):
        rail(m, line, s, seed + s)
    for k in range(count):
        q = a0 + (a1 - a0) * (k + .5 + rng.uniform(-.16, .16)) / count
        sleeper(m, wood, make, *at(q), turn * math.degrees(q) + 180 * (k % 2), rng, long)
    return m, wood


def buffer(make):
    """Where the line ends: two raked struts, a striped beam and two rubber heads. The track comes from +z."""
    m, wood, rng = Mesh(), [], np.random.default_rng(77); line = np.stack([np.zeros(5), np.linspace(-.3, 1, 5)], 1)
    for s in (-1, 1):
        rail(m, line, s, s); x = s * GAUGE
        wood.append(make((x - .09, 0, -.38), (x + .09, 1.0 - .012 * (s > 0), -.18), 1, 3))
        wood.append(make((-.07, -.525, -.08), (.07, .525, .08), 1, 3).move(euler(38, 0, 0), (x, .42, -.62)))
        m.cyl("mat_steel_bare", .055, .10, (x, .72, -.08), euler(90, 0, 0), 14, .006, wear=.7, grime=.4); m.cyl("mat_rust", .10, .016, (x, .72, .01), euler(90, 0, 0), 18, .004, wear=.4)
        m.cyl("rubber", .12, .065, (x, .72, .020), euler(90, 0, 0), 20, .022, grime=.4)
        for y in (.64, .80):
            m.rod("mat_rust", (x, y, -.085), (x, y, -.060), .017, 6, wear=.6)
        m.box("mat_rust", (.21, .06, .012), (x, .50, -.174), bevel=.003, wear=.5, grime=.3)
    for q in (0.02, .70):
        sleeper(m, wood, make, 0, q, 0, rng)
    m.span("mat_hazard", (-.65, .57, -.18), (.65, .87, -.08), bevel=.012, wear=.9, grime=.3)
    wood.append(make((-.70, -.02, -.42), (.70, .12, -.18), 0, 2))
    return m, wood


def line(points, gauge=.62, spacing=.75, bed=.0, seed=1, lean=None):
    """Track of any length along ground points (x, y, z), for a level's own L.mesh(..., solid=False), in the station's materials.
    bed: how high the sleepers' tops lie over .028 m; -.02 sinks them to a centimetre above the ground. Rail tops are at bed + .12.
    lean: for every point, how much the ground rises per metre to the right of the way."""
    p = smooth_path(points, .8); m, rng = Mesh(), np.random.default_rng(seed * 100 + len(p))
    d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]; drop = bed - .038
    lean = np.zeros(len(p)) if lean is None else np.interp(np.linspace(0, 1, len(p)), np.linspace(0, 1, len(lean)), lean)
    for s in (-1, 1):
        rail(m, p, s, seed + s, gauge, FOOT + .026 + drop, lean)
    t = np.gradient(p, axis=0); t /= np.linalg.norm(t, axis=1, keepdims=True); q = .3
    while q < d[-1] - .1:
        at, z = (np.array([np.interp(q, d, a[:, k]) for k in range(3)]) for a in (p, t)); z /= np.linalg.norm(z)
        x = np.array([z[2], 0, -z[0]]); x /= np.linalg.norm(x); x[1] = -np.interp(q, d, lean); x -= z * (x @ z); x /= np.linalg.norm(x); y = np.cross(z, x); rot = np.stack([x, y, z], 1)
        l, w, h = gauge + .44 + rng.uniform(-.10, .12), rng.uniform(.135, .195), .10; push = rng.uniform(-.05, .05)
        m.box("wood_dark", (l, h, w), at + y * (.066 - rng.uniform(0, .005) - h / 2 + drop) + x * push, rot @ euler(rng.uniform(-1.5, 1.5), rng.uniform(-4, 4), rng.uniform(-.6, .6)), bevel=rng.uniform(.006, .014), wear=.5, grime=rng.uniform(.35, .75))
        m.merge(irons(rng, gauge), at + y * drop, rot)
        q += spacing * rng.uniform(.80, 1.20)
    out = Mesh()
    return out.merge(m, swap={RUST: "rust", HEAD: "steel"}) or out
