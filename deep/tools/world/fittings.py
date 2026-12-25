"""The station's walls and fixed furniture, modelled close enough to stand beside scans: folded edges, gaps, bolts, chips.
Same frame, names and sizes as kit.py (a wall's front looks along -z, `d` is how far a thing stands out from the wall line), so the
collision in kit.json holds. Used by scan_models.py. mat_* names are the artist's materials: one UV is two metres.
"""
import math

import numpy as np

from solids import Mesh, euler, fillet, look_basis, normals, smooth_path, yaw_matrix

CREAM, TEAL, BARE, CONCRETE, RUST = "mat_steel_painted_cream", "mat_steel_painted_teal", "mat_steel_bare", "mat_concrete", "mat_rust"


def wave(x, y, seed, size=1.0, octaves=4):
    """Smooth noise about -1..1 without a lattice."""
    rng, out, amp = np.random.default_rng(seed), 0.0, 0.0
    for o in range(octaves):
        for _ in range(4):
            a, p, f, w = rng.uniform(0, 6.283), rng.uniform(0, 6.283), (2 ** o) * rng.uniform(.7, 1.4) * 6.283 / size, .6 ** o
            out = out + w * np.sin((x * math.cos(a) + y * math.sin(a)) * f + p); amp += w * w * .5
    return np.clip(out / math.sqrt(amp) * .5, -1.4, 1.4)


def sheet(m, mat, p, wear=0.0, grime=0.0, wet=0.0, out=(0, 0, -1), uv=None, runs=1.0):
    """A surface from a grid of points, facing `out`. runs: 0 to .9, how much water has run here (kit.gdshader); 1 leaves it to chance."""
    nu, nv = p.shape[:2]
    a = (np.arange(nu - 1)[:, None] * nv + np.arange(nv - 1)).ravel()
    i = np.vstack([np.stack([a, a + 1, a + nv + 1], 1), np.stack([a, a + nv + 1, a + nv], 1)])
    v = p.reshape(-1, 3)
    n = normals(v, i)
    if (n @ np.asarray(out, float)).sum() < 0:
        i, n = i[:, ::-1], -n
    flat = lambda q: np.broadcast_to(q, (nu, nv)).ravel() if np.ndim(q) else q
    return m.add(mat, v, n, i, flat(wear), flat(grime), flat(wet), flat(runs), uv)


def bolt(m, x, y, d, r=.013, mat=BARE):
    """Six-sided head with a domed top: sixteen triangles, for there are thousands."""
    t = np.arange(6) * math.pi / 3 + (x * 977 + y * 331) % 1
    ring = np.stack([np.cos(t), np.sin(t)], 1)
    v, n, i = [], [], []
    for k in range(6):  # sides
        q = (k + 1) % 6
        v += [(*ring[k] * r, 0), (*ring[q] * r, 0), (*ring[q] * r * .94, -r * .75), (*ring[k] * r * .94, -r * .75)]
        n += [(*ring[k], 0), (*ring[q], 0), (*ring[q] * .8, -.6), (*ring[k] * .8, -.6)]
        i += [(4 * k, 4 * k + 2, 4 * k + 1), (4 * k, 4 * k + 3, 4 * k + 2)]
    i += [(3, 4 * k + 7, 4 * k + 3) for k in range(1, 5)]
    v, n, i = np.array(v), np.array(n), np.array(i)
    m.add(mat, v + (x, y, -d), n, face(v, n, i), .7, .2)


def face(v, n, i):
    """Each triangle wound the way its normals point."""
    f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]])
    turn = (f * n[i[:, 0]]).sum(1) < 0
    return np.where(turn[:, None], i[:, ::-1], i)


def front(m, slack=.93, foot=True):
    """Leaves out what only the wall behind can see, and the undersides on the floor."""
    for mat, items in m.parts.items():
        for k, (v, n, c, uv, i) in enumerate(items):
            f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]])
            l = np.linalg.norm(f, axis=1)
            keep = (l > 1e-10) & (f[:, 2] < slack * np.maximum(l, 1e-12)) & (v[i][:, :, 2].min(1) < -.001) & ~(foot & (v[i][:, :, 1].max(1) < .002))
            use, inv = np.unique(i[keep], return_inverse=True)
            items[k] = (v[use], n[use], c[use], uv[use], inv.reshape(-1, 3).astype(np.int32))
    return m


def runs_down(X, Y, y0, y1, seed, foul):
    """Where water has run on a panel and left rust: out of the joint above, from bolts, and along the foot, where it stood. foul: 0 to 1."""
    rng, w = np.random.default_rng(seed + 900), np.zeros_like(X)
    x0, x1 = X.min(), X.max()
    def run(x, top, length, wide, much):
        t = (top - Y) / length
        return much * np.exp(-((X - x - .012 * np.sin(Y * 9 + x)) / wide) ** 2) * np.where(t < 0, 0, np.clip(1 - t, 0, 1) ** .7)
    for _ in range(round(foul * (x1 - x0) * 3.4)):
        w = np.maximum(w, run(rng.uniform(x0 + .05, x1 - .05), y1 + .01, rng.uniform(.25, 1.0) * (y1 - y0), rng.uniform(.04, .13), rng.uniform(.6, .9)))
    for x in (x0 + .045, x1 - .045):
        for y in np.linspace(y0 + .055, y1 - .055, 3)[1:]:
            if rng.random() < .15 + .6 * foul:
                w = np.maximum(w, run(x, y, rng.uniform(.12, .35), .03, rng.uniform(.4, .8)))
    foot = .06 + .16 * foul * (1 + .8 * wave(X, X * 0, seed + 901, .7, 2))
    return np.clip(np.maximum(w, (.22 + .6 * foul) * np.clip(1 - (Y - y0) / foot, 0, 1)), 0, .9)


def cassette(m, mat, x0, x1, y0, y1, d=.320, seed=0, fold=.06, bolts=True, dents=1, buckle=.0035, foul=0.0, peel=None, leak=None, soft=False):
    """A pressed panel: rolled edges turned back to its frame, its middle slightly buckled, bolted near the corners.
    foul: how much rusty water has run down it. peel: (x, y, reach, how far) of a corner that has been wrenched off the wall.
    leak: what has come down behind several of them at once, a function of (x, y). soft: a wall panel, whose
    rim is hardly darker than its middle, or every joint in the station is drawn in ink."""
    e = np.array([0, 0, .003, .010, .021, .055])
    k = np.array([fold, .015, .0055, .0013, 0, 0])
    fine = .07 if foul > .3 else .16
    nx, ny = max(3, int((x1 - x0) / fine)), max(3, int((y1 - y0) / .17))
    xs = np.r_[x0 + e, np.linspace(x0 + .12, x1 - .12, nx), x1 - e[::-1]]; ys = np.r_[y0 + e, np.linspace(y0 + .12, y1 - .12, ny), y1 - e[::-1]]
    kx, ky = np.r_[k, np.zeros(nx), k[::-1]], np.r_[k, np.zeros(ny), k[::-1]]
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    back = np.maximum(kx[:, None], ky[None])
    rng = np.random.default_rng(seed)
    inside = np.clip(np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y]) / .15, 0, 1)
    dip = buckle * wave(X, Y, seed, 1.1, 2)
    for _ in range(dents):
        cx, cy, r = rng.uniform(x0, x1), y0 + (y1 - y0) * rng.uniform(.05, .6), rng.uniform(.06, .20)
        dip = dip - .014 * np.exp(-((X - cx) ** 2 + (Y - cy) ** 2) / r ** 2)
    D = d - back + np.minimum(dip, .004) * inside
    if peel:
        q = np.clip(1 - np.hypot(X - peel[0], Y - peel[1]) / peel[2], 0, 1)
        D = D + peel[3] * q ** 1.25 + .012 * q * wave(X, Y, seed + 7, .4, 2)
    edge, spill = np.minimum.reduce([X - x0, x1 - X, Y - y0, y1 - Y]), leak(X, Y) if leak else 0 * X
    # Some have been taken off and put back so often that their rims are bare, most have not
    rim = rng.choice((.10, .25, .75), p=(.5, .3, .2)) if soft else .9
    sheet(m, mat, np.stack([X, Y, -D], -1), wear=np.where(edge < .012, rim, np.where(edge < .055, .15 * (not soft), 0)),
          grime=np.clip(rng.uniform(0, .10) + .10 * foul + .22 * np.clip(1 - (Y - y0) / .4, 0, 1) + (.08 if soft else .30) * np.clip(1 - edge / (.035 if soft else .07), 0, 1) + (back > .02) * (.35 if soft else .6) + .45 * spill, 0, 1),
          runs=np.maximum(runs_down(X, Y, y0, y1, seed, foul), .75 * spill) if mat.startswith("mat_") else 1.0)
    if bolts:
        for x in (x0 + .045, x1 - .045):
            for y in np.linspace(y0 + .055, y1 - .055, max(2, int((y1 - y0) / .5) + 1)):
                if not peel or math.hypot(x - peel[0], y - peel[1]) > peel[2]:
                    bolt(m, x, y, d - .001)


def corrugated(m, mat, x0, x1, y0, y1, lo=.262, hi=.326, pitch=.2, seed=0, dents=4):
    """Trapezoid sheet with rounded folds, knocked about, its foot eaten by rust."""
    q, z = [], []
    for c in np.arange(x0, x1 - 1e-6, pitch):
        for t, h in ((0, 0), (.25, .02), (.31, .16), (.38, .93), (.44, 1), (.80, 1), (.86, .93), (.93, .16)):
            q.append(c + t * pitch); z.append(h)
    q.append(x1); z.append(0)
    q, z = np.array(q), np.array(z)
    ys = np.r_[y0, np.linspace(y0 + .08, y1 - .15, 5), y1]
    X, Y = np.meshgrid(q, ys, indexing="ij")
    D = lo + (hi - lo) * z[:, None] * np.ones_like(Y)
    rng = np.random.default_rng(seed)
    for _ in range(dents):
        cx, cy, r = rng.uniform(x0 + .2, x1 - .2), rng.uniform(y0, y0 + .75 * (y1 - y0)), rng.uniform(.07, .2)
        D -= rng.uniform(.012, .035) * np.exp(-((X - cx) ** 2 + 1.0 * (Y - cy) ** 2) / r ** 2)
    ridge = np.abs(np.gradient(z)) > .02
    sheet(m, mat, np.stack([X, Y, -D], -1), wear=.05 + .16 * ridge[:, None] * np.ones_like(Y) + .5 * np.clip(1 - (Y - y0) / .10, 0, 1), grime=.10 + .55 * (1 - z)[:, None] * .5 + .45 * np.clip(1 - (Y - y0) / .3, 0, 1),
          runs=np.clip(.75 * np.clip(1 - (Y - y0) / (.16 + .10 * wave(X, X * 0, seed + 9, .8, 2)), 0, 1) + .5 * np.clip(wave(X, X * 0, seed + 10, .6, 2) - .75, 0, 1) * np.clip((Y - y0) / (y1 - y0), 0, 1), 0, .85))
    for c in np.arange(x0 + pitch * .62, x1, pitch * 2):
        for y in (y0 + .07, y1 - .07):
            bolt(m, c, y, hi - .002, .008)


def kerb(m, mat, x0, x1, y0, y1, d, seed=0, chip=.045, top=True, back=.2):
    """A poured edge along x whose arris has been knocked off in places."""
    n = int((x1 - x0) / .055) + 1
    x = np.linspace(x0, x1, n)
    rng = np.random.default_rng(seed)
    c = .007 + .010 * np.abs(wave(x, x * 0, seed, .5, 3))
    for _ in range(max(2, int((x1 - x0) * 1.6))):
        a, w = rng.uniform(x0, x1), rng.uniform(.04, .16)
        c = np.maximum(c, rng.uniform(.35, 1) * chip * np.clip(1 - np.abs(x - a) / w, 0, 1) ** .5 * (1 + .25 * wave(x, x * 0, seed + 3, .12, 2)))
    y_edge, s = (y1, -1) if top else (y0, 1)
    far = y0 if top else y1
    rows = [(np.full(n, back), np.full(n, y_edge)), (d - c * 1.25, np.full(n, y_edge)), (d - c * .55, y_edge + s * c * .30), (d - c * .18, y_edge + s * c * .75), (np.full(n, d), y_edge + s * c * 1.45), (np.full(n, d), np.full(n, (y_edge + 3 * far) / 4)), (np.full(n, d), np.full(n, far))]
    P = np.stack([np.stack([x, y, -z], -1) for z, y in rows], 1)
    # Sharp where the break begins: split the grid at both ends of the chip
    for a, b, g in ((0, 2, .10), (1, 5, .02), (4, 7, .16)):
        sheet(m, mat, P[:, a:b], grime=g, wear=0, out=(0, .3 if top else -.3, -1))


def poured(m, mat, x0, x1, y0, y1, d, seed=0, board=.30, hole=None):
    """Shuttered concrete: board marks, a few blow holes, and maybe a patch that has come away to the bars. hole: x, y, radius."""
    xs, ys = np.linspace(x0, x1, int((x1 - x0) / .22) + 1), np.linspace(y0, y1, max(3, int((y1 - y0) / .11) + 1))
    if hole:
        hx, hy, r = hole
        xs, ys = np.unique(np.r_[xs, np.clip(np.linspace(hx - r * 1.3, hx + r * 1.3, 13), x0, x1)]), np.unique(np.r_[ys, np.clip(np.linspace(hy - r, hy + r, 10), y0, y1)])
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    step = np.floor((Y - y0) / board)
    D = d + .0035 * np.sin(step * 5.1 + seed) + .002 * wave(X, Y, seed, .6, 3)
    grime = np.full_like(X, .12)
    if hole:
        q = np.hypot((X - hx) / 1.3, Y - hy) / r + .22 * wave(X, Y, seed + 5, .22, 3)
        deep = np.clip((1 - q) * 5, 0, 1)
        D -= deep * (.045 + .012 * wave(X, Y, seed + 6, .10, 3)); grime += .5 * deep
        for i, x in enumerate(np.arange(hx - r, hx + r, .15)):
            m.rod(RUST, (x, hy - r * 1.1, -(d - .034)), (x + .012 * (i % 2), hy + r * 1.1, -(d - .030)), .008, 6)
        m.rod(RUST, (hx - r * 1.3, hy + .03, -(d - .022)), (hx + r * 1.3, hy + .02, -(d - .024)), .008, 6)
    sheet(m, mat, np.stack([X, Y, -D], -1), grime=grime)


def conduit(m, path, r=.0125, mat="steel_galv", clips=True, bend=.07, step=.7):
    p = fillet(path, bend, 5)
    m.tube(mat, p, r, 8, grime=.15)
    if not clips:
        return
    for a, b in zip(np.asarray(path, float), np.asarray(path, float)[1:]):
        l = np.linalg.norm(b - a)
        for t in np.arange(min(.18, l / 2), l, step):
            c, u = a + (b - a) * t / l, (b - a) / l
            side = np.abs(u[::-1]) if abs(u[2]) < .5 else np.array([1, 0, 0])
            side = np.array([abs(u[1]), abs(u[0]), 0]) + 1e-6
            m.box(BARE, np.maximum(np.array([.018, .018, .006]), side * .062 + (1 - side) * np.array([.018, .018, 0]) + np.array([0, 0, .006])), c + (0, 0, r * .55), bevel=.002, wear=.5)
            m.box(BARE, np.maximum(side * (2 * r + .008), .018) * (1, 1, 0) + (0, 0, r * 1.3), c - (0, 0, r * .55), bevel=.004, wear=.6)


def junction(m, x, y, d, w=.13, h=.13, t=.034, mat="paint_grey"):
    m.span(mat, (x - w / 2, y - h / 2, -d - t), (x + w / 2, y + h / 2, -d + .02), bevel=.007, wear=.8, grime=.2)
    m.span(mat, (x - w / 2 + .010, y - h / 2 + .010, -d - t - .004), (x + w / 2 - .010, y + h / 2 - .010, -d - t + .004), bevel=.003, wear=.7, grime=.1)
    for sx in (-1, 1):
        for sy in (-1, 1):
            bolt(m, x + sx * (w / 2 - .022), y + sy * (h / 2 - .022), d + t + .003, .005)


def louvre(m, mat, x0, x1, y0, y1, d, n=7):
    """A vent: frame, tilted blades, the dark behind."""
    plain(m, "steel_dark", (x0 + .01, y0 + .01, -d + .034), (x1 - .01, y1 - .01, -d + .06))
    for a, b in (((x0, y0), (x1, y0 + .025)), ((x0, y1 - .025), (x1, y1)), ((x0, y0), (x0 + .025, y1)), ((x1 - .025, y0), (x1, y1))):
        m.span(mat, (*a, -d - .010), (*b, -d + .036), bevel=.004, wear=.7, grime=.2)
    for y in np.linspace(y0 + .05, y1 - .05, n):
        m.box(mat, (x1 - x0 - .05, .004 + (y1 - y0) / n * .75, .004), ((x0 + x1) / 2, y, -d + .012), euler(x=-38), bevel=.0015, wear=.5, grime=.3)


def post(m, foot=True):
    """Half of a rolled column at either end; the next piece brings the other half. Runs along the wall pass behind its flange."""
    for s in (-1, 1):
        x = lambda a, b: (min(s * (2 - a), s * (2 - b)), max(s * (2 - a), s * (2 - b)))
        lo, hi = x(0, .095); m.span(BARE, (lo, 0, -.404), (hi, 3.63, -.386), bevel=.004, wear=.7, grime=.12)
        lo, hi = x(0, .012); plain(m, BARE, (lo, 0, -.39), (hi, 3.63, 0), .1, .45)
        lo, hi = x(0, .055); m.span(BARE, (lo, 3.30, -.418), (hi, 3.56, -.400), bevel=.003, wear=.7, grime=.15)
        for y in (3.37, 3.49):
            bolt(m, s * 1.972, y, .418, .011)
        if foot:
            lo, hi = x(0, .15); m.span(BARE, (lo, 0, -.428), (hi, .018, -.30), bevel=.004, wear=.8, grime=.4)
            bolt(m, s * 1.875, .03, .41, .012); m.prism(BARE, [(0, 0), (.055, 0), (0, .10)] if s < 0 else [(0, 0), (0, .10), (-.055, 0)], .012, (s * 1.905, .018, -.395), wear=.8)


def head(m, seed=0):
    """The rolled channel under the storey line."""
    for y in (3.62, 3.975):
        m.span(BARE, (-2, y, -.395), (2, y + .025, 0), bevel=.005, wear=.5, grime=.2)
    plain(m, BARE, (-2, 3.64, -.335), (2, 3.98, -.30), .1, .35)
    for x in (-1.0, 0, 1.0):
        m.span(BARE, (x - .006, 3.645, -.385), (x + .006, 3.976, -.33), bevel=.002, wear=.5, grime=.3)


def outside(m):
    """The wall from behind, on the wall line itself: who comes along the rock or round a free-standing room sees this. Rooms that share a
    wall never do, for each has its own wall in front. After front(), which drops it."""
    X, Y = np.meshgrid((-2, 0, 2), (0, .5, 1.6, 2.8, 4), indexing="ij")
    sheet(m, CONCRETE, np.stack([X, Y, 0 * X], -1).astype(float), grime=.30 + .28 * np.clip(1 - Y / 1.6, 0, 1), out=(0, 0, 1))
    return m


def rail(m, y0, y1, d, lip=.022):
    """Rolled angle: a shelf on top, its lip hanging down, and shade beneath."""
    m.span(BARE, (-1.995, y1 - lip * .55, -d), (1.995, y1, -.2), bevel=.004, wear=.6, grime=.15); m.span(BARE, (-1.995, y0, -d), (1.995, y1, -d + .012), bevel=.004, wear=.8, grime=.12)
    for x in np.arange(-1.6, 1.7, .4):
        bolt(m, x, (y0 + y1) / 2, d, .010)


def back(m, y0=0.0, y1=4.0):
    plain(m, "steel_dark", (-2, y0, -.17), (2, y1, 0))


def plain(m, mat, lo, hi, wear=0.0, grime=.9):
    """A box without bevels, for what stands in the dark."""
    lo, hi = np.array(lo, float), np.array(hi, float)
    v, n = [], []
    for k in range(3):
        for s in (0, 1):
            a, b = (k + 1) % 3, (k + 2) % 3
            for p, q in ((0, 0), (1, 0), (1, 1), (0, 1)):
                c = np.empty(3); c[k] = (lo, hi)[s][k]; c[a] = (lo, hi)[p][a]; c[b] = (lo, hi)[q][b]
                v.append(c); n.append(np.eye(3)[k] * (2 * s - 1))
    v, n = np.array(v), np.array(n)
    i = np.concatenate([[(4 * f, 4 * f + 1, 4 * f + 2), (4 * f, 4 * f + 2, 4 * f + 3)] for f in range(6)])
    m.add(mat, v, n, face(v, n, i), wear, grime)


def studs(m, xs, y0, y1):
    for x in xs:
        plain(m, BARE, (x - .05, y0, -.268), (x + .05, y1, -.15), .1, .55)


def band(m, v):
    """Between the panels and the head: poured concrete and what runs along it."""
    v %= 3
    hole = {1: (.55, 3.12, .22), 2: None, 0: None}[v % 3]
    poured(m, CONCRETE, -1.99, 1.99, 2.76, 3.63, .285, seed=11 + v, hole=hole)
    m.span(BARE, (-1.995, 2.695, -.312), (1.995, 2.79, -.25), bevel=.006, wear=.7, grime=.15)
    for x in np.arange(-1.7, 1.8, .485):
        bolt(m, x, 2.742, .312, .010)
    y = 3.47
    conduit(m, [(-1.99, y, -.306), (1.99, y, -.306)], .019)
    if v % 3 == 0:
        conduit(m, [(-1.99, y - .070, -.300), (1.45, y - .070, -.300), (1.62, y - .070, -.300), (1.62, 3.06, -.300)], .011); junction(m, 1.62, 3.0, .285)
        conduit(m, [(1.62, 2.94, -.300), (1.62, 2.80, -.330)], .011, clips=False)
    elif v % 3 == 1:
        conduit(m, [(-1.99, y - .070, -.300), (1.99, y - .070, -.300)], .011)
    else:
        # Steel trunking with a lid, one length of it sprung
        m.span("paint_grey", (-1.99, 3.27, -.335), (1.99, 3.38, -.28), bevel=.004, wear=.6, grime=.2); m.span("paint_grey", (-1.99, 3.264, -.341), (-.31, 3.386, -.333), bevel=.003, wear=.8, grime=.1)
        m.box("paint_grey", (2.28, .122, .008), (.85, 3.322, -.343), euler(0, .35, -.25), bevel=.003, wear=.8, grime=.1)
        for x in (-1.5, -.9, .2, .9, 1.6):
            m.span("paint_grey", (x - .014, 3.258, -.349), (x + .014, 3.392, -.28), bevel=.003, wear=.7)
        louvre(m, "paint_grey", -.62, .02, 2.86, 3.18, .322)


SEAM = .005     # half of the joint between two panels


def leak(x, top, long, wide, seed, lean=.0):
    """Water that found its way down behind a stretch of wall: wide at the top, ragged at its sides, thinning out as it goes."""
    def f(X, Y):
        t = np.clip((top - Y) / long, 0, 1.2)
        w = wide * (1 - .45 * t) * (1 + .5 * wave(X * 0 + 1, Y, seed, .8, 3))
        s = np.clip(1.25 - np.abs(X - x - lean * t + .10 * wave(X, Y, seed + 1, .5, 3)) / np.maximum(w, .05), 0, 1)
        return s ** .6 * np.clip(1.15 - t, 0, 1) * np.clip(.75 + .6 * wave(X, Y, seed + 2, .35, 3), .2, 1)
    return f


def panels(m, mat, cells, seed, spill=None):
    """Panels of any size on their studs. cells: x0, x1, y0, y1, foul, dents and maybe more for cassette."""
    for i, (x0, x1, y0, y1, foul, dents, *more) in enumerate(cells):
        cassette(m, mat, x0 + SEAM, x1 - SEAM, y0 + SEAM, y1 - SEAM, seed=seed + i, foul=foul, dents=dents, leak=spill, fold=.03, soft=True, **(more[0] if more else {}))
        for x in (x0, x1):
            if abs(x) < 1.85:
                studs(m, (x,), y0, y1)
        for y in (y0, y1):
            plain(m, BARE, (x0, y - .05, -.268), (x1, y + .05, -.15), .1, .5)


def upper_panels(m, mat, y0, y1, v, seed):
    """The row at eye height. v: 0 a wide one and a narrow one, 1 three of three widths, 2 one large and one split with a hatch,
    3 three with the middle one gone, 4 two with one bent and one patched. One panel in three has had water down it."""
    A, B = -1.89, 1.89
    if v == 0:
        panels(m, mat, ((A, .62, y0, y1, 0, 1), (.62, B, y0, y1, .75, 0)), seed)
    elif v == 1:
        panels(m, mat, ((A, -1.12, y0, y1, 0, 0), (-1.12, .86, y0, y1, 0, 1), (.86, B, y0, y1, .8, 0)), seed, leak(.75, y1 + .05, 1.5, .42, seed + 40, -.15))
    elif v == 3:
        panels(m, mat, ((A, -.62, y0, y1, .15, 0), (.64, B, y0, y1, .5, 1)), seed); gap(m, -.602, .622, y0, y1, seed)
    elif v == 2:
        mid = y0 + (y1 - y0) * .46
        panels(m, mat, ((A, -1.30, y0, y1, .1, 0), (-1.30, .55, y0, y1, 0, 2), (.55, B, mid, y1, 0, 0), (.55, B, y0, mid, 0, 1, dict(d=.314, bolts=False))), seed)
        # Way in to what runs behind: hinges and a turned latch
        for y in (y0 + .10, mid - .13):
            m.rod(BARE, (.578, y, -.318), (.578, y + .07, -.318), .008, 8, wear=.8); m.span(BARE, (.585, y + .005, -.318), (.64, y + .065, -.31), bevel=.002, wear=.8)
        m.cyl(BARE, .024, .010, (1.80, (y0 + mid) / 2, -.312), euler(x=-90), 14, wear=.9); m.box(BARE, (.012, .036, .010), (1.80, (y0 + mid) / 2, -.326), euler(z=30), bevel=.002, wear=1)
    else:
        panels(m, mat, ((A, .25, y0, y1, .35, 2), (.25, B, y0, y1, .8, 3, dict(peel=(B, y0, .95, .104)))), seed); wool(m, .30, 1.90, y0, y1, seed)
        patch(m, -1.32, -.36, y0 + .30, y0 + .98, .322, seed)


def wool(m, x0, x1, y0, y1, seed):
    """Mineral wool in its batt, slumped."""
    X, Y = np.meshgrid(np.linspace(x0, x1, max(4, int((x1 - x0) / .075))), np.linspace(y0, y1, max(4, int((y1 - y0) / .075))), indexing="ij")
    slump = np.clip((y1 - .10 - Y + .07 * wave(X, X * 0, seed + 3, .5, 3)) / .10, 0, 1)
    D = .185 + (.045 + .028 * wave(X, Y, seed + 1, .30, 4)) * slump - .05 * (1 - slump)
    sheet(m, "wool", np.stack([X, Y, -D], -1), grime=.15 + .35 * np.clip(-wave(X, Y, seed + 2, .6, 3), 0, 1) + .4 * (1 - slump))


def gap(m, x0, x1, y0, y1, seed):
    """A panel gone: the frame it hung on, wool behind it, a wire hanging out, and the lip of one edge that tore off."""
    wool(m, x0 - .06, x1 + .06, y0, y1, seed)
    for y in (y0 + (y1 - y0) * .36, y0 + (y1 - y0) * .74):
        m.span(BARE, (x0 - .02, y - .022, -.268), (x1 + .02, y + .022, -.236), bevel=.004, wear=.5, grime=.35)
    for x in (x0 - .012, x1 + .012):
        for y in np.linspace(y0 + .055, y1 - .055, 3):
            m.cyl("steel_dark", .008, .004, (x, y, -.2685), euler(x=-90), 8, wear=0, grime=1)
    m.box(BARE, (.055, .17, .004), (x0 + .012, y1 - .15, -.285), euler(8, -28, 6), bevel=.0015, wear=.9, grime=.2)
    a = (x1 - .22, y1 - .02)
    m.tube("rubber", smooth_path([(a[0], a[1], -.235), (a[0] - .03, a[1] - .22, -.285), (a[0] - .16, a[1] - .50, -.300), (a[0] - .33, a[1] - .44, -.292), (a[0] - .37, a[1] - .30, -.296)], .05), .008, 7)
    m.tube("cable_red", smooth_path([(a[0] + .06, a[1], -.235), (a[0] + .05, a[1] - .30, -.280), (a[0] + .09, a[1] - .62, -.292)], .05), .006, 6)
    m.box("rubber", (.030, .016, .016), (a[0] - .37, a[1] - .29, -.296), euler(z=70), bevel=.004)


def patch(m, x0, x1, y0, y1, d, seed):
    """Plate let over a hole by somebody in a hurry: bare steel, crooked, welded in dabs and bolted where that failed."""
    rng = np.random.default_rng(seed)
    r, c = euler(z=-2.6), np.array([(x0 + x1) / 2, (y0 + y1) / 2, 0])
    w, h = x1 - x0, y1 - y0
    m.box(RUST, (w, h, .008), c - (0, 0, d + .003), r, bevel=.003, wear=.5, grime=.55)
    at = [(x, s * (h / 2 - .045)) for x in np.linspace(-w / 2 + .05, w / 2 - .05, 5) for s in (-1, 1)] + [(s * (w / 2 - .05), 0) for s in (-1, 1)]
    for x, y in at:
        if rng.random() < .85:
            q = r @ np.array([x, y, 0]) + c
            bolt(m, q[0], q[1], d + .006, .012)
    for t in np.linspace(-.42, .42, 7):
        for s in (-1, 1):
            q = r @ np.array([t * w, s * h / 2, 0]) + c - (0, 0, d + .002)
            m.lathe("steel_dark", [(.016, 0), (.012, .005), (0, .008)], q, euler(x=-90), 8, wear=.4, grime=.4, squash=1.0)


def wall_panel(v=0):
    m = Mesh(); back(m); post(m); head(m); band(m, v)
    upper_panels(m, CREAM, 1.312, 2.688, v, 40 + 10 * v)
    rail(m, 1.2, 1.3, .382)
    corrugated(m, TEAL, -1.99, 1.99, .215, 1.205, seed=70 + v, dents=3 + 2 * (v % 3))
    kerb(m, CONCRETE, -1.995, 1.995, 0, .225, .37, seed=80 + v)
    if v == 1:  # a socket box on the wainscot rail, its conduit down behind the post
        junction(m, -1.70, 1.05, .322, .15, .11, .045); conduit(m, [(-1.70, 1.10, -.335), (-1.70, 1.21, -.335)], .011, clips=False)
    return outside(front(m))


def wall_upper(v=0):
    """Above the first storey the panels were put up by whoever had some left: tall ones, short ones, a length of ribbed sheet. v 3 is stripped
    to its frame on one side, v 4 carries two pipes."""
    m = Mesh(); back(m); post(m, foot=False); head(m); band(m, v + 1)
    A, B, lo, hi, seed = -1.89, 1.89, .118, 2.682, 140 + 10 * v
    if v == 0:
        panels(m, CREAM, ((A, -.52, lo, hi, .3, 1), (-.52, B, lo, 1.02, 0, 2), (-.52, .78, 1.02, hi, 0, 0), (.78, B, 1.02, hi, .5, 1)), seed, leak(-.35, hi + .1, 2.3, .50, seed + 40, .25))
    elif v == 1:
        panels(m, CREAM, ((A, .30, 1.62, hi, 0, 0), (A, -.85, lo, 1.62, 0, 1), (-.85, .30, lo, 1.62, .45, 0), (1.12, B, lo, hi, 0, 1)), seed)
        plain(m, BARE, (.30, lo, -.25), (1.12, hi, -.15), .1, .5); corrugated(m, TEAL, .312, 1.108, lo, hi, seed=seed + 8, dents=3, pitch=.199)
    elif v == 2:
        panels(m, CREAM, ((A, .95, lo, 1.88, 0, 2), (A, -.60, 1.88, hi, .6, 0), (-.60, .95, 1.88, hi, 0, 0), (.95, B, lo, .84, 0, 1), (.95, B, .84, hi, .7, 0)), seed, leak(1.0, hi + .1, 1.9, .62, seed + 40, -.35))
    elif v == 3:
        # Stripped: the frame, the board behind, wool only where it has held on
        panels(m, CREAM, ((A, -.92, lo, hi, .5, 2, dict(peel=(-.92, lo, 1.05, .12))), (.98, B, 1.30, hi, .2, 1)), seed)
        plain(m, BARE, (-.92, lo - .05, -.268), (B, lo + .05, -.15), .1, .5); studs(m, (-.28, .34, .98), lo, hi)
        X, Y = np.meshgrid(np.linspace(-.92, 1.89, 15), np.linspace(lo, hi, 12), indexing="ij"); sheet(m, CONCRETE, np.stack([X, Y, 0 * X - .176], -1), grime=.45 + .3 * wave(X, Y, seed + 5, .8, 3))
        wool(m, -.86, -.32, .9, hi, seed); wool(m, .40, .93, lo, 1.5, seed + 1)
        for y in (.86, 1.72):
            m.span(BARE, (-.92, y - .022, -.285), (.98, y + .022, -.262), bevel=.004, wear=.5, grime=.35)
        m.tube("rubber", smooth_path([(.05, hi, -.235), (.02, 2.1, -.30), (-.12, 1.72, -.31), (-.02, 1.35, -.30), (.10, 1.42, -.295)], .05), .008, 7)
    else:
        panels(m, CREAM, ((A, .70, lo, 1.18, .2, 0), (A, .70, 1.18, hi, 0, 1), (.70, B, lo, hi, .9, 0)), seed); riser(m); patch(m, -1.45, -.62, .36, .92, .322, seed)
    m.span(BARE, (-1.995, 0, -.30), (1.995, .10, -.2), bevel=.006, wear=.7, grime=.3)
    # A cable somebody slung from column to column, clipped where they could reach: it goes on from one length of wall to the next
    if v != 4:
        dip, at = ((.22, (-.7,)), (.12, (.2, 1.2)), (.26, (.9,)), (.40, (-1.1,)))[v]
        knots = [(-2, 2.60), *((x, 2.50) for x in at), (2, 2.60)]; path = [(-2, 2.60, -.345)]
        for (a, ya), (b, yb) in zip(knots, knots[1:]):
            path += [(a + (b - a) * t, ya + (yb - ya) * t - dip * (b - a) * 1.6 * t * (1 - t), -.345) for t in (.25, .5, .75, 1)]
        m.tube("rubber", smooth_path(path, .06), .013, 7, grime=.4)
        for x in at:
            m.span(BARE, (x - .014, 2.476, -.368), (x + .014, 2.524, -.30), bevel=.003, wear=.7)
    return outside(front(m))


def riser(m):
    """Two pipes that cross the bay in brackets and turn back into the wall."""
    for mat, y, d, r, x0, x1 in ((TEAL, 2.10, .46, .075, -1.70, 1.35), (RUST, 1.86, .43, .045, -1.35, 1.72)):
        m.tube(mat, fillet([(x0, y, -.24), (x0, y, -d), (x1, y, -d), (x1, y, -.24)], r * 2.3, 6), r, 16, grime=.25, wear=.10)
        for x in (x0, x1):
            m.lathe("steel_galv", [(r, 0), (r * 1.55, 0), (r * 1.55, .012), (r, .012)], (x, y, -.318), euler(x=-90), 16, wear=.7, grime=.3)
    flange(m, TEAL, (.35, 2.10, -.46), (1, 0, 0), .075)
    for x in (-1.0, .02, 1.0):
        m.span(BARE, (x - .021, 1.70, -.355), (x + .021, 2.26, -.312), bevel=.004, wear=.7, grime=.25)
        for y, d, r in ((2.10, .46, .075), (1.86, .43, .045)):
            m.span(BARE, (x - .021, y - r - .034, -d - r - .02), (x + .021, y - r - .002, -.33), bevel=.004, wear=.8, grime=.25)
            m.tube(BARE, [(x, y + (r + .007) * math.sin(a), -d + (r + .007) * math.cos(a)) for a in np.linspace(-.3, math.pi + .3, 9)], .006, 6)


def wall_concrete(v=0):
    """Poured, with the marks of the boards, the holes of the ties and an iron-edged kerb."""
    m = Mesh(); plain(m, CONCRETE, (-2, 0, -.2), (2, 4, 0))
    hole = [None, (-.9, 1.05, .30), (1.0, 2.2, .24)][v % 3]
    for i, (a, b) in enumerate(((-2, -.675), (-.66, .66), (.675, 2))):
        h = hole if hole and a < hole[0] < b else None
        poured(m, CONCRETE, a, b, .2, 2.68, .315, seed=200 + v * 7 + i, board=.31, hole=h); poured(m, CONCRETE, a, b, 2.70, 4, .315, seed=230 + v * 7 + i, board=.31)
        for x in (a + .33, b - .33):
            for y in (.75, 1.98, 3.25):
                m.lathe("steel_dark", [(.016, 0), (.026, .006)], (x, y, -.310), euler(x=-90), 10, wear=0, grime=.8); m.lathe(CONCRETE, [(.034, 0), (.030, .004), (.018, .003), (.016, -.02), (0, -.02)][::-1], (x, y, -.315), euler(x=-90), 12, wear=0, grime=.5)
    kerb(m, CONCRETE, -2, 2, 0, .225, .372, seed=250 + v)
    conduit(m, [(-2, 3.47, -.332), (2, 3.47, -.332)], .014)
    if v % 3 == 0:
        conduit(m, [(-2, 3.41, -.330), (-1.3, 3.41, -.330), (-1.3, 3.02, -.330)], .011); junction(m, -1.3, 2.96, .315)
    if v % 3 == 2:
        louvre(m, "paint_grey", -.32, .32, 2.95, 3.30, .352)
    return outside(front(m))


def flange(m, mat, c, axis, r, t=.018, n=8, wear=.7):
    c, b = np.asarray(c, float), look_basis(axis)
    for s in (-1, 1):
        m.lathe(mat, [(r, -t), (r * 1.62, -t), (r * 1.62, 0), (r, 0)] if s < 0 else [(r, .002), (r * 1.62, .002), (r * 1.62, t), (r, t)], c, b, 18, wear=wear, grime=.25)
    for i in range(n):
        a = 6.283 * (i + .5) / n
        o = b @ np.array([math.cos(a), 0, math.sin(a)]) * r * 1.35
        m.rod(BARE, c + o - b[:, 1] * (t + .012), c + o + b[:, 1] * (t + .012), .0095, 6, wear=.8)


def wall_pipe(v=0):
    """The panel wall with the station's plumbing on it: each run comes out of the wall and goes back in."""
    m = wall_panel(v)
    def run(mat, y, d, r, x=1.74, joints=(), bend=None):
        m.tube(mat, fillet([(-x, y, -.24), (-x, y, -d), (x, y, -d), (x, y, -.24)], bend or r * 2.3, 6), r, 16, grime=.25, wear=.10)
        for s in (-1, 1):
            m.lathe("steel_galv", [(r, 0), (r * 1.55, 0), (r * 1.55, .012), (r, .012)], (s * x, y, -.312), euler(x=-90), 16, wear=.7, grime=.3)
        for j in joints:
            flange(m, mat, (j, y, -d), (1, 0, 0), r)
    run(TEAL, 3.235, .545, .080, joints=(-.55,)); run(RUST, 2.955, .50, .062, joints=(1.05,)); run("mat_brass", 2.775, .46, .024, 1.60)
    # Lagging on part of the big one, held by straps
    m.tube("fabric_white", [(x, 3.235, -.545) for x in np.linspace(.18, 1.36, 14)], .108, 16, bump=.004, seed=4, grime=.45)
    for x in np.arange(.30, 1.34, .26):
        m.lathe("steel_galv", [(.1095, -.008), (.112, -.008), (.112, .008), (.1095, .008)], (x, 3.235, -.545), look_basis((1, 0, 0)), 18, wear=.8)
    # Trapeze brackets: channel on the wall, arms, clips
    for x in (-1.25, 0.02, 1.52):
        m.span(BARE, (x - .021, 2.68, -.355), (x + .021, 3.40, -.312), bevel=.004, wear=.7, grime=.25)
        for y, d, r in ((3.235 - .099 - (.028 if x > .5 else 0), .66, .08), (2.955 - .079, .58, .062)):
            m.span(BARE, (x - .021, y - .036, -d), (x + .021, y, -.33), bevel=.004, wear=.8, grime=.25)
        if x < .5:
            m.tube(BARE, [(x, 3.235 + .088 * math.sin(a), -.545 + .088 * math.cos(a)) for a in np.linspace(-.3, math.pi + .3, 9)], .006, 6)
        m.tube(BARE, [(x, 2.955 + .069 * math.sin(a), -.50 + .069 * math.cos(a)) for a in np.linspace(-.3, math.pi + .3, 9)], .006, 6)
    # The drop, with its valve
    x = .55
    m.tube(RUST, fillet([(x, 2.955, -.50), (x, .10, -.50), (x, .10, -.30)], .10, 6), .044, 14, grime=.3, wear=.1); flange(m, RUST, (x, 2.80, -.50), (0, 1, 0), .046, n=6)
    for y in (.72, 2.1):
        m.span(BARE, (x - .05, y - .02, -.47), (x + .05, y + .02, -.315), bevel=.004, wear=.7, grime=.3); m.lathe(BARE, [(.046, -.022), (.053, -.022), (.053, .022), (.046, .022)], (x, y, -.50), seg=16, wear=.7)
    m.lathe("mat_brass", [(.046, -.12), (.066, -.10), (.066, -.07), (.054, -.05), (.076, 0), (.054, .05), (.066, .07), (.066, .10), (.046, .12)], (x, 1.12, -.50), seg=16, grime=.3)
    m.rod(BARE, (x, 1.12, -.55), (x, 1.12, -.655), .011, 8); m.rod("mat_brass", (x, 1.12, -.54), (x, 1.12, -.60), .030, 12)
    a = np.linspace(0, 6.283, 25)[:-1]
    m.tube("mat_steel_painted_red", np.stack([x + .118 * np.cos(a), 1.12 + .118 * np.sin(a), np.full_like(a, -.655)], 1), .0115, 8, closed=True, wear=.5)
    for k in range(5):
        q = 6.283 * k / 5 + .4
        m.rod("mat_steel_painted_red", (x, 1.12, -.648), (x + .116 * math.cos(q), 1.12 + .116 * math.sin(q), -.655), .007, 6, wear=.5)
    m.cyl(BARE, .022, .024, (x, 1.12, -.642), euler(x=-90), 10)
    return outside(front(m))


WALLS = {"wall_panel": wall_panel, "wall_pipe": wall_pipe, "wall_upper": wall_upper, "wall_concrete": wall_concrete}
# Three that take turns, then rare ones: a panel gone, a panel bent and one patched (or pipes across)
TAILS = ("", "_b", "_c", "_d", "_e")
COMMON = 3


# ---- Floors ------------------------------------------------------------------------------------
def floor_lino(v=0):
    """Four metres of vinyl tiles, laid to the joints station.gdshader draws (three to the metre). v: 0 sound but for a crack or two,
    1 a few cracked and one or two gone, 2 a bare patch down to the screed, 3 and 4 the two that have been rained on for a year, 4 south of 3."""
    rng, m, deep = np.random.default_rng(500 + v), Mesh(), .009
    line = np.r_[-2, (np.arange(12) + .5) / 3 - 2, 2]
    n = len(line) - 1
    state = np.full((n, n), ".")
    def put(kind, cells):
        for i, k in cells:
            state[i, k] = kind
    inner = [(i, k) for i in range(1, n - 1) for k in range(1, n - 1)]
    pick = lambda c: [inner[j] for j in rng.choice(len(inner), c, replace=False)]
    if v == 0:
        put("c", pick(2))
    elif v == 1:
        put("c", pick(6)); put("o", [(4, 7), (5, 7), (9, 2)]); put("l", [(6, 7), (4, 6)]); put("s", [(5, 6)])
    elif v == 2:
        put("c", pick(9)); hole = [(5, 4), (6, 4), (5, 5), (6, 5), (7, 5), (6, 6), (7, 6), (4, 5), (9, 9), (2, 10)]
        put("c", [(i + a, k + b) for i, k in hole for a, b in ((1, 0), (0, -1)) if rng.random() < .5]); put("o", hole); put("l", [(8, 5), (5, 6), (3, 5)]); put("s", [(8, 6), (4, 4)])
    elif v == 4:
        put("c", pick(7)); put("o", [(4, 3), (5, 3), (8, 6)]); put("l", [(6, 3), (4, 4)]); put("s", [(5, 4)])
    else:
        put("c", pick(12)); put("o", [(6, 6), (7, 6), (6, 7), (5, 8), (3, 4), (9, 8)]); put("l", [(8, 6), (5, 7), (3, 5)])
    wet = (lambda x, z: np.clip((1.05 - np.hypot((x + .2) / 1.75, (z + {3: -1.5, 4: 2.5}[v]) / 2.7)) * 2.6, 0, 1)) if v >= 3 else (lambda x, z: 0 * x)
    # The screed under them, black with old glue
    X, Z = np.meshgrid(np.linspace(-2, 2, 13), np.linspace(-2, 2, 13), indexing="ij")
    sheet(m, "concrete", np.stack([X, X * 0 - deep, Z], -1), grime=.75 + .25 * wave(X, Z, 510 + v, .7, 2), wet=wet(X, Z), out=(0, 1, 0), runs=.40)
    plain(m, "steel_dark", (-2, -.2, -2), (2, -.02, 2))
    def tile(poly, y=0.0, sides=True, grime=.1, lean=None, curl=None):
        """A piece of tile: its outline (x, z), clockwise or not, its top at y, maybe leaning or with one corner curled up."""
        q = np.array(poly, float); c = q.mean(0)
        a = q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]
        if a.sum() > 0:
            q = q[::-1]
        top = np.full(len(q), y)
        if lean is not None:
            top = top + (q - c) @ lean
        k = len(q)
        v3 = np.column_stack([q[:, 0], top, q[:, 1]])
        m.add("lino_green", v3, np.tile((0, 1, 0), (k, 1)), [(0, j, j + 1) for j in range(1, k - 1)], .03 * sides, grime, wet(q[:, 0], q[:, 1]))
        if sides:
            for j in range(k):
                b = (j + 1) % k
                o = v3[b] - v3[j]; out = np.array([-o[2], 0, o[0]]) / max(np.linalg.norm(o), 1e-6)
                if (out[[0, 2]] @ (v3[j] + v3[b] - 2 * np.array([c[0], 0, c[1]]))[[0, 2]]) < 0:
                    out = -out
                p = np.array([v3[j], v3[b], v3[b] - (0, .008, 0), v3[j] - (0, .008, 0)])
                nn = np.tile(out, (4, 1)); i = np.array([(0, 1, 2), (0, 2, 3)])
                m.add("lino_green", p, nn, face(p, nn, i), .35, min(1, grime + .35), 0)
    for i in range(n):
        for k in range(n):
            x0, x1, z0, z1 = line[i], line[i + 1], line[k], line[k + 1]
            cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
            kind = state[i, k]
            near = state[max(i - 1, 0):i + 2, max(k - 1, 0):k + 2]
            grime = float(np.clip(rng.normal(.14, .07) + .10 * wave(cx, cz, 520 + v, 2.2, 2), 0, .5))
            box = np.array([(x0, z0), (x1, z0), (x1, z1), (x0, z1)])
            if kind == "o":
                continue
            if kind == "c":
                # Broken from side to side, the parts pushed about a little
                a, b = rng.uniform(.2, .8, 2)
                turn = rng.integers(2)
                w = lambda s, t: (x0 + (x1 - x0) * (s if turn else t), z0 + (z1 - z0) * (t if turn else s))
                mid = [(a, 0), (a + (b - a) * .35 + rng.uniform(-.09, .09), .35), (a + (b - a) * .7 + rng.uniform(-.09, .09), .7), (b, 1)]
                for side in (0, 1):
                    edge = [(side, 0)] + mid + [(side, 1)] if side == 0 else mid + [(1, 1), (1, 0)]
                    if side == 0:
                        edge = [(0, 0)] + mid + [(0, 1)]
                    q = np.array([w(*e) for e in edge]); c = q.mean(0)
                    q = c + (q - c) * (1 - .0032 / .16)
                    tile(q, -rng.uniform(.0, .0025), grime=grime + .1, lean=rng.normal(0, .009, 2))
            elif kind == "l":
                # Come unstuck: one corner has curled up
                t = np.linspace(0, 1, 6); T, U = np.meshgrid(t, t, indexing="ij")
                fx, fz = rng.integers(2, size=2)
                q = np.clip((np.abs(T - fx) * -1 + 1 + np.abs(U - fz) * -1 + 1) / 2, 0, 1)
                h = .024 * np.clip((q - .35) / .65, 0, 1) ** 1.7
                P = np.stack([x0 + (x1 - x0) * T, h, z0 + (z1 - z0) * U], -1)
                sheet(m, "lino_green", P, wear=.02, grime=grime + .1, wet=wet(P[..., 0], P[..., 2]), out=(0, 1, 0))
                sheet(m, "steel_dark", P - (0, .003, 0), grime=.9, out=(0, -1, 0))
                for e in (P[0], P[-1], P[:, 0], P[:, -1]):
                    r = np.stack([e, e - (0, .003, 0)], 1); mid = e.mean(0) - (cx, 0, cz)
                    sheet(m, "lino_green", r, wear=.3, grime=.6, out=(mid[0], 0, mid[2]))
            elif kind == "s":
                # Loose, and kicked aside: it lies on its neighbours
                a = math.radians(rng.uniform(14, 34)); r = np.array([[math.cos(a), -math.sin(a)], [math.sin(a), math.cos(a)]])
                tile((box - (cx, cz)) @ r.T * .985 + (cx, cz) + rng.uniform(-.05, .05, 2), .0055, grime=grime + .15, lean=rng.normal(0, .004, 2))
            else:
                tile(box, 0.0, sides="o" in near or "s" in near or "c" in near, grime=grime)
    return m


def caution_board(m, x, z, yaw, art="sign_wet_floor", w=.46, h=.36):
    """A folding board that stands on the floor by itself, the same words on both sides."""
    turn = yaw_matrix(yaw)
    for side in (0, 180):
        r = turn @ yaw_matrix(side) @ euler(x=13)
        def at(p):
            return r @ np.array(p, float) + np.array([x, .625, z])
        # The face looks outward and a little up; its top edge is the hinge
        m.quad(art, w, h, at((0, -.225, -.0085)), r)
        m.box("paint_yellow", (w + .035, .625, .014), at((0, -.3225, 0)), r, bevel=.004, wear=.6, grime=.25)
        for s in (-1, 1):
            m.rod("steel_dark", at((s * (w / 2 - .03) - .035, .002, .004)), at((s * (w / 2 - .03) + .035, .002, .004)), .007, 8, wear=.6)
        m.box("rubber", (w + .02, .02, .022), at((0, -.628, 0)), r, bevel=.003, grime=.3)
    return m


# ---- Furniture ---------------------------------------------------------------------------------
STEEL, GALV = "steel", "steel_galv"


def corners(w, d, r, seg=5):
    """Outline of a rounded rectangle, counter-clockwise seen from above (x, z)."""
    out = []
    for cx, cz, a0 in ((w / 2 - r, d / 2 - r, 0), (-w / 2 + r, d / 2 - r, 90), (-w / 2 + r, -d / 2 + r, 180), (w / 2 - r, -d / 2 + r, 270)):
        for a in np.radians(np.linspace(a0, a0 + 90, seg + 1)):
            out.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return np.array(out)


def slab(m, mat, w, d, y0, y1, r=.05, edge=.006, pos=(0, 0), grime=.1, wear=.7, under=True):
    """A board with rounded corners and a softened arris."""
    q = corners(w, d, r)
    n = len(q)
    mid = np.array([[max(-w / 2 + .10, min(w / 2 - .10, x)), max(-d / 2 + .08, min(d / 2 - .08, z))] for x, z in q])
    o = np.roll(q, -1, 0) - np.roll(q, 1, 0); o = np.stack([o[:, 1], -o[:, 0]], 1); o /= np.linalg.norm(o, axis=1, keepdims=True)
    rows = []
    if under:
        rows += [(mid, y0, (0, -1), 0), (q - o * edge, y0, (0, -1), .5)]
    rows += [(q, y0 + edge, (1, 0), 1), (q, y1 - edge, (1, 0), .8), (q - o * edge * .3, y1 - edge * .3, (.7, .7), 1), (q - o * edge, y1, (0, 1), .6), (q - o * .04, y1, (0, 1), 0), (mid, y1, (0, 1), 0)]
    v, nn, wv, i = [], [], [], []
    for p, y, (a, b), k in rows:
        v += [(x + pos[0], y, z + pos[1]) for x, z in p]; nn += [(a * ox, b, a * oz) for ox, oz in o]; wv += [k * wear] * n
    for k in range(len(rows) - 1):
        for j in range(n):
            a, b = k * n + j, k * n + (j + 1) % n
            i += [(a, a + n, b + n), (a, b + n, b)]
    for k in ((0, len(rows) - 1) if under else (len(rows) - 1,)):
        i += [(k * n, k * n + j, k * n + j + 1) for j in range(1, n - 1)]
    v, nn, i = np.array(v), np.array(nn), np.array(i)
    nn /= np.linalg.norm(nn, axis=1, keepdims=True)
    f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]])
    i = np.where(((f * nn[i].sum(1)).sum(1) < 0)[:, None], i[:, ::-1], i)[np.linalg.norm(f, axis=1) > 1e-10]
    m.add(mat, v, nn, i, np.array(wv), grime)


def square_tube(m, mat, a, b, w=.04, t=None, up=(0, 1, 0), r=.006, grime=.2):
    m.beam(mat, a, b, (w, t or w), up, bevel=r, wear=.75, grime=grime)


def screw(m, p, axis="y", r=.007, mat=BARE):
    rot = {"y": None, "-z": euler(x=-90), "x": euler(z=-90), "-x": euler(z=90), "z": euler(x=90)}[axis]
    m.lathe(mat, [(r, 0), (r * .7, r * .45), (0, r * .55)], p, rot, 6, wear=.9)


def table_top(m, w, d, y):
    """Worn laminate in a metal edge."""
    slab(m, "lino_cream", w - .012, d - .012, y - .030, y, .045, .003, wear=.9, grime=.12)
    slab(m, STEEL, w, d, y - .036, y - .004, .05, .008, wear=.4, grime=.25, under=False)
    # The strip stops short of the top: a bead, then the laminate
    slab(m, "wood_dark", w - .03, d - .03, y - .052, y - .030, .04, .003, wear=.2, grime=.4)


def table_mess(boards):
    """Six places: a laminate top, a frame of square tube and the seats on arms of the same frame."""
    m = Mesh(); P = "paint_teal"
    table_top(m, 2.0, .75, .7645)
    for z in (-.27, .27):
        square_tube(m, P, (-.86, .690, z), (.86, .690, z), .036, .045)
    for x in (-.70, .70):
        square_tube(m, P, (x, .690, -.30), (x, .690, .30), .036, .045); square_tube(m, P, (x, .026, -.70), (x, .026, .70), .052, .052)
        for z in (-.21, .21):
            square_tube(m, P, (x, .05, z), (x, .672, z), .044)
        square_tube(m, P, (x, .40, -.188), (x, .40, .188), .030)
        for s in (-1, 1):
            square_tube(m, P, (x, .05, s * .62), (x, .412, s * .62), .040); square_tube(m, P, (x, .415, s * .50), (x, .415, s * .745), .050, .018)
            m.beam(P, (x, .10, s * .40), (x, .36, s * .60), (.028, .006), (1, 0, 0), bevel=.002, wear=.7, grime=.2)
            m.box("rubber", (.066, .030, .070), (x, .015, s * .68), bevel=.006); m.box("rubber", (.066, .012, .070), (x, .006, s * .24), bevel=.004)
            for z in (.535, .705):
                screw(m, (x, .4655, s * z), "y", .008)
    m.beam(P, (-.70, .20, 0), (.70, .20, 0), (.030, .030), bevel=.004, wear=.6, grime=.35)
    for x in (-.70, .70):
        square_tube(m, P, (x, .20, -.19), (x, .20, .19), .030)
    seats = [boards((-1.0, .426, s * .62 + z - .066), (1.0, .465, s * .62 + z + .066), 0, 2) for s in (-1, 1) for z in (-.071, .071)]
    return m, seats


def bench(boards):
    m = Mesh(); P = "steel_dark"
    for x in (-.85, .85):
        # Flat bar bent into a trestle
        for s in (-1, 1):
            m.beam(P, (x, .42, s * .055), (x, .012, s * .142), (.05, .010), (0, 0, 1), bevel=.003, wear=.8, grime=.2); m.span(P, (x - .025, 0, s * .138 - .022), (x + .025, .012, s * .138 + .022), bevel=.003, wear=.8, grime=.3)
        m.span(P, (x - .025, .418, -.145), (x + .025, .430, .145), bevel=.003, wear=.6, grime=.2); m.beam(P, (x, .17, -.105), (x, .17, .105), (.04, .008), (0, 1, 0), bevel=.002, wear=.6, grime=.3)
        for z in (-.105, .105):
            screw(m, (x, .4705, z), "y", .008)
    m.rod(P, (-.85, .17, 0), (.85, .17, 0), .009, 8, grime=.3)
    return m, [boards((-1.1, .430, z - .076), (1.1, .470, z + .076), 0, 2) for z in (-.082, .082)]


def table_long():
    """Folding table: the same laminate on two legs of bent tube with their stays."""
    m = Mesh(); table_top(m, 2.42, .82, .77)
    for z in (-.33, .33):
        m.beam(STEEL, (-1.10, .708, z), (1.10, .708, z), (.022, .022), bevel=.003, wear=.6, grime=.25)
    for s in (-1, 1):
        x = s * .92
        m.tube("steel_dark", fillet([(x, .70, -.34), (x, .70, -.31), (x + s * .05, .015, -.36), (x + s * .05, .015, .36), (x, .70, .31), (x, .70, .34)], .05, 4), .0145, 10, grime=.2, wear=.25)
        m.tube("steel_dark", [(x + s * .022, .30, -.335), (x + s * .022, .30, .335)], .011, 8, grime=.2)
        for z in (-.30, .30):
            m.beam("steel_dark", (x + s * .015, .42, z), (x - s * .30, .70, z), (.018, .004), (0, 0, 1), bevel=.001, wear=.7, grime=.2)
        for z in (-.31, .31):
            m.lathe("rubber", [(.019, -.035), (.019, .035)], (x + s * .05, .019, z), euler(x=90), 10)
    return m


def handle(m, x, y, z, w=.14, mat=STEEL):
    m.tube(mat, fillet([(x - w / 2, y, z + .004), (x - w / 2, y, z - .030), (x + w / 2, y, z - .030), (x + w / 2, y, z + .004)], .014, 4), .0055, 8, wear=.3)


def door(m, mat, x0, x1, y0, y1, z, t=.020, rim=.0):
    """A folded steel door standing off its carcass."""
    m.span(mat, (x0, y0, z - t), (x1, y1, z), bevel=.0045, wear=.45, grime=.16)
    if rim:
        m.span(mat, (x0 + rim, y0 + rim, z - t - .004), (x1 - rim, y1 - rim, z - t + .004), bevel=.003, wear=.3, grime=.1)


def carcass(m, doors=True):
    """What counter and stove share: worktop with a rolled edge and upstand, legs with a kick board behind them."""
    plain(m, GALV, (-.985, .13, -.325), (.985, .872, .345), 0, .35)
    plain(m, "steel_dark", (-.95, .012, -.262), (.95, .13, -.25), 0, .7)
    for x in (-.93, .93):
        for z in (-.29, .30):
            m.cyl(STEEL, .021, .115, (x, .018, z), seg=12, wear=.4, grime=.3); m.lathe("rubber", [(0, 0), (.030, 0), (.028, .016), (.012, .022)], (x, 0, z), seg=12)
    # A sheet folded down in front and turned up at the back
    prof = [(.355, .985), (.340, .985), (.336, .93), (.330, .921), (.318, .918), (-.355, .918), (-.372, .913), (-.380, .902), (-.380, .872), (-.376, .866), (-.350, .866)]
    X = np.linspace(-1, 1, 9)
    P = np.array([[(x, y + .0012 * math.sin(x * 5 + z * 9) * (abs(z) < .3), z) for z, y in prof] for x in X])
    for a, b in ((0, 3), (2, 11)):
        sheet(m, STEEL, P[:, a:b], out=(0, .7, -.6), wear=np.array([.6 if k in (0, 1, 7, 8, 9) else .05 for k in range(a, b)])[None], grime=np.array([.3 if k in (2, 3, 4) else .06 for k in range(a, b)])[None])
    for s in (-1, 1):
        m.span(STEEL, (s * 1 - .003 if s > 0 else -1.0, .866, -.378), (1.0 if s > 0 else -.997, .919, .34), bevel=.001, wear=.4)
        door(m, GALV, *((.985, .997) if s > 0 else (-.997, -.985)), .13, .866, .34, .66)
    # Shade under the overhang comes from a real rebate
    plain(m, "steel_dark", (-.97, .845, -.335), (.97, .868, -.32), 0, .8)


def counter():
    m = Mesh(); carcass(m)
    for i, (a, b) in enumerate(((-.978, -.336), (-.330, .312), (.318, .978))):
        if i == 1:  # three drawers between two doors
            for y0, y1 in ((.64, .838), (.40, .634), (.145, .394)):
                door(m, STEEL, a, b, y0, y1, -.325); handle(m, (a + b) / 2, y1 - .055, -.345, .22)
        else:
            door(m, STEEL, a, b, .145, .838, -.325, rim=.035); handle(m, b - .10 if i == 0 else a + .10, .74, -.349, .12)
            for y in np.linspace(.22, .30, 4):
                m.box("steel_dark", (.18, .007, .004), ((a + b) / 2, y, -.3495), bevel=.001, wear=0, grime=1)
    return m


def pan(m, x, z, y, r, h, mat=STEEL, lid=False, long=False, seg=22):
    t = .004
    m.lathe(mat, [(0, 0), (r - .012, 0), (r - .003, .004), (r, .014), (r, h - .004), (r + .005, h), (r + .003, h + .004), (r - t, h), (r - t, .012), (r - .02, .006), (0, .006)], (x, y, z), seg=seg, wear=.35, grime=.5)
    if long:
        m.tube("steel_dark", [(x + r * .7 - .01, y + h * .8, z - r * .7 + .01), (x + r * .7 + .08, y + h * .8 + .03, z - r * .7 - .08), (x + r * .7 + .17, y + h * .8 + .04, z - r * .7 - .17)], .009, 8)
    else:
        for s in (-1, 1):
            m.tube(mat, fillet([(x + s * (r - .002), y + h * .76, z - .035), (x + s * (r + .034), y + h * .79, z - .035), (x + s * (r + .034), y + h * .79, z + .035), (x + s * (r - .002), y + h * .76, z + .035)], .016, 3), .0055, 7)
    if lid:
        m.lathe(mat, [(r + .004, 0), (r + .004, .006), (r * .86, .014), (r * .3, .024), (0, .026)], (x, y + h + .003, z), euler(x=1.2), seg, wear=.4, grime=.4); m.lathe("rubber", [(0.009, 0), (.007, .012), (.018, .020), (.016, .030), (0, .032)], (x, y + h + .028, z), seg=12)


def stove():
    """Four rings and an oven, and over them the hood with its filters, its gutter and its duct in flanged lengths."""
    m = Mesh(); carcass(m)
    plain(m, "steel_dark", (-.93, .9165, -.30), (.62, .9215, .29), 0, .7)
    for x in (-.68, -.10):
        for z in (-.15, .15):
            m.lathe("steel_dark", [(.066, 0), (.062, .012), (.042, .018), (.042, .024), (.034, .028), (0, .028)], (x + .02, .920, z), seg=16, grime=.6, wear=.4)
        for z0 in (-.29, .005):  # cast pan supports
            for z in (z0 + .010, z0 + .275):
                m.span("rubber", (x - .25, .938, z - .006), (x + .29, .952, z + .006), bevel=.003)
            for xx in (x - .244, x + .02, x + .284):
                m.span("rubber", (xx - .006, .938, z0 + .010), (xx + .006, .953, z0 + .275), bevel=.003)
            for xx in (x - .244, x + .284):
                for z in (z0 + .010, z0 + .275):
                    m.span("rubber", (xx - .007, .920, z - .007), (xx + .007, .944, z + .007), bevel=.002)
    # Solid plate at the right, with its gutter
    m.span("steel_dark", (.66, .918, -.31), (.95, .936, .30), bevel=.006, wear=.8, grime=.5)
    pan(m, -.66, .15, .953, .165, .26, lid=True); pan(m, -.06, -.14, .953, .115, .055, "steel_dark", long=True); pan(m, .80, .10, .936, .13, .15)
    m.tube(STEEL, [(.76, .95, .06), (.88, 1.10, .18), (.905, 1.135, .205)], .005, 6)
    # Front: knobs above, oven below, cupboard beside it
    m.span(STEEL, (-.978, .742, -.348), (.978, .842, -.325), bevel=.005, wear=.4, grime=.2)
    for i, x in enumerate((-.80, -.62, -.18, 0, .28, .74)):
        m.lathe("rubber", [(.030, 0), (.028, .006), (.021, .010), (.019, .030), (0, .032)], (x, .792, -.348), euler(x=-90), 16); m.box("ceramic", (.004, .020, .003), (x + .006 * math.sin(i), .796, -.380), euler(z=i * 23), bevel=.001)
    door(m, STEEL, -.978, .30, .145, .734, -.325, .026); m.span("window_dark", (-.74, .29, -.3535), (.06, .56, -.349), bevel=.002); m.tube(STEEL, fillet([(-.86, .66, -.35), (-.86, .66, -.385), (.18, .66, -.385), (.18, .66, -.35)], .016, 4), .010, 10, wear=.4)
    door(m, STEEL, .306, .978, .145, .734, -.325, rim=.035); handle(m, .40, .62, -.349, .12)
    # ---- Hood ----
    lo, hi, rim = (-1.0, -.36), (1.0, .355), 2.20
    ring = lambda w, z0, z1, y: np.array([(-w, y, z0), (w, y, z0), (w, y, z1), (-w, y, z1)])
    def shell(a, b, grime=.2, mat=GALV, n=7):
        for k in range(4):
            p, q, r, s = a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]
            U, V = np.meshgrid(np.r_[0, .012, np.linspace(.08, .92, n), .988, 1], np.linspace(0, 1, 5), indexing="ij")
            g = ((1 - U)[..., None] * p + U[..., None] * q) * (1 - V)[..., None] + ((1 - U)[..., None] * s + U[..., None] * r) * V[..., None]
            o = np.cross(q - p, s - p); o /= np.linalg.norm(o); c = (a.mean(0) + b.mean(0)) / 2
            o = o if o @ ((p + q) / 2 - c) > 0 else -o
            g = g + o * (.0035 * wave(U * 2, V * 1.5, 7 + k, 1.4, 2) * np.minimum(U, 1 - U) * 4)[..., None]
            sheet(m, mat, g, out=o, wear=np.where((U < .02) | (U > .98), .8, .04), grime=grime + .35 * (1 - V))
            sheet(m, mat, g - o * .006, out=-o, wear=0, grime=.75)
    shell(ring(1.0, lo[1], hi[1], rim), ring(1.0, lo[1], hi[1], 2.36)); shell(ring(1.0, lo[1], hi[1], 2.36), ring(.36, -.20, .25, 2.92), n=9); shell(ring(.35, -.19, .24, 2.92), ring(.35, -.19, .24, 3.01), n=4)
    # Its duct turns back into the wall behind in a bend of five pieces
    bend = lambda q: np.array([(x, 3.01 + r * math.sin(q), .32 - r * math.cos(q)) for x, r in ((-.35, .51), (.35, .51), (.35, .08), (-.35, .08))])
    turn = [bend(q) for q in np.linspace(0, math.pi / 2, 6)]
    for one, two in zip(turn, turn[1:]):
        shell(one, two, n=2); m.tube(GALV, [tuple(p) for p in two], .006, 6, closed=True, wear=.7, grime=.3)
    shell(turn[-1], turn[-1] + (0, 0, .52), n=3)
    for z in (.36, .81):
        m.tube(GALV, [tuple(p) for p in turn[-1] + (0, 0, z - .32)], .016, 6, closed=True, wear=.7, grime=.4)
    m.tube(STEEL, [(-1, rim, lo[1]), (1, rim, lo[1]), (1, rim, hi[1]), (-1, rim, hi[1])], .009, 8, closed=True, wear=.6, grime=.4)
    m.tube(GALV, [(-1, 2.36, lo[1]), (1, 2.36, lo[1]), (1, 2.36, hi[1]), (-1, 2.36, hi[1])], .005, 6, closed=True, wear=.8)
    for y in (2.92,):  # flanged joint
        for a, b in (((-.385, y - .014, -.225), (.385, y + .014, -.185)), ((-.385, y - .014, .235), (.385, y + .014, .275)), ((-.385, y - .014, -.2), (-.345, y + .014, .25)), ((.345, y - .014, -.2), (.385, y + .014, .25))):
            m.span(GALV, a, b, bevel=.004, wear=.7, grime=.35)
        if y < 3.9:
            for x in np.linspace(-.33, .33, 5):
                bolt(m, x, y, .225, .007)
    for x in np.linspace(-.92, .92, 9):
        bolt(m, x, 2.33, .3605, .006)
    # Under it: baffle filters in a V, the gutter, a lamp that has gone
    for s in (-1, 1):
        for i in range(4):
            x0 = -.94 + i * .475
            for k in range(7):
                m.box(STEEL, (.050, .012, .30), (x0 + .045 + k * .062, 2.375, s * .165), euler(x=s * 24), bevel=.002, wear=.3, grime=.8)
            m.box(STEEL, (.462, .020, .018), (x0 + .230, 2.315, s * .315), bevel=.003, wear=.5, grime=.6); m.box(STEEL, (.462, .020, .018), (x0 + .230, 2.440, s * .028), bevel=.003, wear=.4, grime=.6)
    m.span(STEEL, (-.95, 2.28, -.02), (.95, 2.305, .02), bevel=.004, wear=.5, grime=.7)
    m.span("paint_grey", (-.42, 2.225, -.335), (.42, 2.262, -.27), bevel=.005, wear=.5, grime=.4); m.rod("lamp_off", (-.38, 2.216, -.302), (.38, 2.216, -.302), .014, 10)
    return m


def reception_desk(boards):
    """Four metres of front counter: boarded bays in a painted steel frame, a thick top; behind it drawers, pigeonholes and knee room."""
    m = Mesh(); P = "paint_teal"; out = []
    plain(m, "steel_dark", (-1.93, 0, -.255), (1.93, .10, .28), 0, .8)
    plain(m, "wood_dark", (-1.94, .10, -.262), (1.94, 1.0, -.235), 0, .5)
    n = 5; w = 3.94 / n
    for y0, y1 in ((.095, .150), (.955, 1.004)):
        m.span(P, (-1.985, y0, -.325), (1.985, y1, -.255), bevel=.005, wear=.7, grime=.25)
    m.span(STEEL, (-1.985, .100, -.333), (1.985, .235, -.322), bevel=.002, wear=.9, grime=.3)  # scuffed kick plate
    for i in range(n + 1):
        x = -1.97 + i * w
        m.span(P, (x - .028, .10, -.330), (x + .028, 1.002, -.255), bevel=.005, wear=.8, grime=.2)
        for y in (.30, .62, .94):
            bolt(m, x, y, .330, .007)
    for i in range(n):
        x = -1.97 + i * w + .033
        c = (w - .066) / 5
        for j in range(5):
            out.append(boards((x + j * c + .002, .235, -.306 + .004 * ((i * 3 + j) % 3)), (x + (j + 1) * c - .002, .957, -.278), 1, -3))
    # Top: three boards in a brass-nosed edge
    for j, (z0, z1) in enumerate(((-.352, -.150), (-.148, .050), (.052, .240))):
        out.append(boards((-1.99, 1.006, z0), (1.99, 1.060, z1), 0, 2))
    for a, b in (((-2.0, 1.010, -.360), (2.0, 1.052, -.350)), ((-2.0, 1.010, -.36), (-1.989, 1.052, .245)), ((1.989, 1.010, -.36), (2.0, 1.052, .245))):
        m.span("brass", a, b, bevel=.004, wear=.6, grime=.35)
    # Ends
    for s in (-1, 1):
        x0, x1 = sorted((s * 1.985, s * 1.955))
        m.span(P, (x0, .02, -.30), (x1, 1.004, .235), bevel=.006, wear=.7, grime=.2); m.span(P, (x0, .02, .22), (x1, .745, .345), bevel=.006, wear=.7, grime=.2)
        m.span(BARE, (x0 - .004 if s < 0 else x1 - .002, .02, -.336), (x0 + .002 if s < 0 else x1 + .004, 1.0, -.296), bevel=.002, wear=.9)
    # Staff side: worktop, drawers, pigeonholes
    m.span("wood_dark", (-1.955, .722, -.235), (1.955, .752, .335), bevel=.006, wear=.8, grime=.25)
    for x0, x1 in ((-1.94, -1.25), (1.25, 1.94), (-.22, .22)):
        plain(m, P, (x0, .10, -.23), (x1, .722, .300), 0, .3)
        for y0, y1 in ((.115, .31), (.318, .51), (.518, .712)):
            m.span(P, (x0 + .006, y0, .300), (x1 - .006, y1, .320), bevel=.005, wear=.7, grime=.15); m.tube(STEEL, fillet([((x0 + x1) / 2 - .05, y1 - .06, .318), ((x0 + x1) / 2 - .05, y1 - .06, .342), ((x0 + x1) / 2 + .05, y1 - .06, .342), ((x0 + x1) / 2 + .05, y1 - .06, .318)], .010, 3), .005, 7, wear=.3)
    for x in np.arange(-1.6, 1.7, .4):
        m.span("wood_dark", (x - .008, .752, -.235), (x + .008, 1.006, .20), bevel=.002, wear=.5, grime=.3)
    rng = np.random.default_rng(4)
    for x in np.arange(-1.8, 1.7, .4):  # what is left in them
        h = .752
        for _ in range(rng.integers(0, 5)):
            t = rng.uniform(.012, .05); m.box(["paper", "paper", "cardboard", "paint_red"][rng.integers(4)], (rng.uniform(.21, .30), t, .22), (x, h + t / 2, rng.uniform(-.03, .07)), rng.uniform(-6, 6), bevel=.002, grime=.3); h += t + .001
    # The bell nobody answers
    m.lathe("brass", [(.040, 0), (.040, .006), (.030, .010), (.006, .012)], (-.25, 1.061, -.20), seg=18, wear=.3); m.lathe("brass", [(.034, .016), (.033, .026), (.024, .040), (.008, .046), (.005, .056), (0, .057)], (-.25, 1.061, -.20), seg=20, wear=.2)
    return m, out
