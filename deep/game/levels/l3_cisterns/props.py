"""Things only this level has, built from solids: Vance's camps, her laboratory, Vance, the broken pillar with rings."""
import math

import numpy as np
from skimage import measure

import field
from solids import Mesh, euler, normals, smooth_path, yaw_matrix


def sheet(m, mat, corners, sag=0.3, folds=0.03, n=18, seed=3, grime=0.3):
    """Cloth between four corners, drooping in the middle. Two-sided."""
    a, b, c, d = (np.array(p, float) for p in corners)
    v = []
    for i in range(n + 1):
        for k in range(n + 1):
            s, t = i / n, k / n
            p = (a * (1 - s) + b * s) * (1 - t) + (d * (1 - s) + c * s) * t
            p[1] -= sag * 16 * s * (1 - s) * t * (1 - t) - folds * field.noise(s * 7, seed, t * 7, seed) + 0.35 * sag * (4 * s * (1 - s) * (t < .02 or t > .98) + 4 * t * (1 - t) * (s < .02 or s > .98)) * 0
            v.append(p)
    v = np.array(v); idx = []
    for i in range(n):
        for k in range(n):
            q = i * (n + 1) + k; idx += [(q, q + 1, q + n + 2), (q, q + n + 2, q + n + 1)]
    idx = np.array(idx); up = normals(v, idx, np.tile((0, 1.0, 0), (len(v), 1)))
    f = np.cross(v[idx[0, 1]] - v[idx[0, 0]], v[idx[0, 2]] - v[idx[0, 0]])
    if f[1] < 0: idx = idx[:, ::-1]
    m.add(mat, v, up, idx, grime=grime); m.add(mat, v - up * 0.006, -up, idx[:, ::-1], grime=grime)
    return m


def dinghy():
    """Clinker dinghy, 3.4 m, bow towards -Z, keel on y 0."""
    m = Mesh(); L, half = 3.4, 0.68
    def rib(t):
        w = half * (1 - max(0, (0.36 - t) / 0.36) ** 2.1) * (1 - 0.16 * max(0, (t - .6) / .4)); y0 = 0.02 + 0.34 * max(0, (0.22 - t) / 0.22) ** 2; top = 0.56 + 0.18 * (1 - t) ** 2.4 + 0.04 * t
        return max(w, 0.015), y0, top
    ts = np.linspace(0, 1, 22)
    for side in (-1, 1):
        for k in range(6):
            lo, hi, v, idx = k / 6, (k + 1) / 6 + 0.03, [], []
            for t in ts:
                w, y0, top = rib(t)
                for u, out in ((lo, 0.02), (min(hi, 1.0), 0.0)):
                    a = u * math.pi / 2 * 0.92
                    v.append((side * (w * math.sin(a) ** 0.8 + out), y0 + (top - y0) * (1 - math.cos(a)) ** 1.15, (t - .5) * L))
            for i in range(len(ts) - 1):
                q = i * 2; idx += [(q, q + 1, q + 3), (q, q + 3, q + 2)]
            v, idx = np.array(v), np.array(idx); ref = np.tile((side * 1.0, -0.5, 0), (len(v), 1)); n = normals(v, idx, ref)
            f = np.cross(v[idx[8, 1]] - v[idx[8, 0]], v[idx[8, 2]] - v[idx[8, 0]])
            if f @ n[idx[8, 0]] < 0: idx = idx[:, ::-1]
            m.add("paint_cream" if k == 5 else "wood_wet", v, n, idx, grime=0.35, wear=0.3 * (k == 5)); m.add("wood", v - n * 0.018, -n, idx[:, ::-1], grime=0.45)
        m.tube("wood_dark", [(side * (rib(t)[0] + 0.01), rib(t)[2], (t - .5) * L) for t in ts], 0.028, 6)
    w, y0, top = rib(1.0)
    m.prism("wood_wet", [(-w * .72, y0 + .06), (w * .72, y0 + .06), (w, top - .14), (w * .98, top), (-w * .98, top), (-w, top - .14)], 0.035, (0, 0, L / 2))
    for t, y in ((0.3, .36), (0.56, .34), (0.84, .36)): m.box("wood", (2 * rib(t)[0] - .06, 0.028, 0.24), (0, y, (t - .5) * L))
    m.rod("wood", (0.22, 0.42, -1.0), (0.34, 0.45, 1.1), 0.022); m.box("wood", (0.13, 0.012, 0.46), (0.21, 0.42, -1.15), 3); m.rod("wood", (-0.18, 0.42, -0.8), (-0.36, 0.45, 1.2), 0.022); m.box("wood", (0.13, 0.012, 0.46), (-0.17, 0.42, -0.95), -5)
    m.tube("rope", smooth_path([(0, .74, -1.68), (.1, .4, -1.9), (.35, .03, -2.0), (.75, .015, -1.7), (.6, .015, -1.25)]), 0.014, 6)
    return m


def gangway(flat=.62, run=2.6, drop=.42, w=1.8):
    """Boards from a door's threshold down to a cave floor. Origin on the threshold; +z leads out. Closes the gap that L.puzzle leaves there."""
    m = Mesh(); tilt = math.atan2(drop, run); rng = np.random.default_rng(int(run * 10))
    for i, z in enumerate(np.arange(-.02, flat, .32)): m.box("wood", (w + rng.uniform(-.05, .05), .06, min(.31, flat - z)), (0, -.032, z + min(.32, flat - z) / 2), bevel=.006)
    n = int(run / .32) + 1; rows = Mesh()
    for i in range(n): rows.box("wood" if i % 4 else "wood_dark", (w + rng.uniform(-.08, .08), .06, .308), (rng.uniform(-.02, .02), -.032, .16 + i * .32), bevel=.006)
    for x in (-.6, .6): rows.box("wood_dark", (.1, .16, n * .32), (x, -.14, n * .16), bevel=.006); m.box("wood_dark", (.1, .3, flat), (x, -.21, flat / 2), bevel=.006)
    m.merge(rows, (0, 0, flat), euler(math.degrees(tilt), 0, 0)); return m


def canopy(w=3.6, d=3.0, h=2.15):
    """A tarpaulin on four poles, lashed."""
    m = Mesh(); q = [(-w / 2, h - .25, -d / 2), (w / 2, h, -d / 2), (w / 2, h - .1, d / 2), (-w / 2, h - .5, d / 2)]
    for p in q: m.rod("wood_dark", (p[0] * 1.04, -.12, p[2] * 1.04), (p[0], p[1] + .08, p[2]), 0.028, 8); m.tube("rope", [np.array(p) + (0.04 * math.cos(a), 0.012 * a - .05, 0.04 * math.sin(a)) for a in np.linspace(0, 19, 40)], 0.006, 5)
    sheet(m, "tarp", q, 0.34, 0.05); return m


def bedroll(folded=False):
    m = Mesh(); m.box("fabric_white", (0.78, 0.1, 1.95), (0, .06, 0), bevel=.045, grime=.4)
    sheet(m, "fabric_blanket", [(-.42, .135, -.35), (.42, .14, -.4), (.43, .13, .97), (-.42, .13, .95)], -.03, .025, 20); m.box("fabric_white", (.52, .13, .32), (.03, .16, -.74), 6, bevel=.06, grime=.3); return m


def cot():
    """Her bed: poles, canvas, a made blanket."""
    m = Mesh()
    for x in (-.4, .4): m.rod("wood", (x, .42, -1.0), (x, .42, 1.0), .022, 8)
    for z in (-.8, 0, .8): m.beam("wood", (-.42, .02, z), (.4, .42, z), (.035, .03)); m.beam("wood", (.42, .02, z), (-.4, .42, z), (.035, .03))
    b = bedroll(); m.merge(b, (0, .38, 0), None, (1, 1, 1)); return m


def board(w=1.7, h=1.2):
    """A pinboard on trestle legs; the face is at z -0.03, middle at y 1.4."""
    m = Mesh()
    for x in (-w / 2 + .05, w / 2 - .05): m.beam("wood_dark", (x, 0, -.05), (x, 1.4 + h / 2 + .05, .03), (.05, .04)); m.beam("wood_dark", (x, 0, .6), (x, 1.5, .05), (.045, .035))
    m.box("wood", (w, h, .025), (0, 1.4, 0), grime=.3)
    for y in (1.4 - h / 2, 1.4 + h / 2): m.box("wood_dark", (w + .06, .045, .045), (0, y, 0))
    return m


def line(a, b, sag=.18):
    m = Mesh(); a, b = np.array(a, float), np.array(b, float); t = np.linspace(0, 1, 20)[:, None]
    m.tube("rope", a + (b - a) * t - np.array([0, sag, 0]) * 4 * t * (1 - t), .005, 5); return m


def pegs(a, b, sag, tops):
    """Pegs on such a string, one for each thing that hangs from it with its top there."""
    m = Mesh(); a, b = np.array(a, float), np.array(b, float); turn = yaw_matrix(-math.degrees(math.atan2(b[2] - a[2], b[0] - a[0])))
    for p in tops:
        s = float((np.asarray(p) - a)[[0, 2]] @ (b - a)[[0, 2]] / ((b - a)[[0, 2]] @ (b - a)[[0, 2]])); at = a + (b - a) * s - np.array([0, sag, 0]) * 4 * s * (1 - s)
        low = p[1] - .035; m.box("wood", (.014, at[1] + .012 - low, .02), (at[0], (at[1] + .012 + low) / 2, at[2]), turn, bevel=.002)
    return m


def pole(h=2.9):
    """A peeled pole, lashed at the top, standing in a ring of stones."""
    m = Mesh(); m.rod("wood_dark", (0, -.05, 0), (.02, h, .01), .04, 9); m.tube("rope", [(.05 * math.cos(a), h - .12 + .006 * a, .05 * math.sin(a)) for a in np.linspace(0, 19, 40)], .008, 5); return m


def jar(h=.24, r=.07, water=.7):
    m = Mesh(); m.lathe("glass", [(0, 0), (r, 0), (r, h * .8), (r * .72, h * .92), (r * .76, h)], seg=18); m.cyl("water" if False else "glass_green", r * .93, h * water * .8, (0, .006, 0), seg=18); m.cyl("brass", r * .78, .015, (0, h, 0), seg=18); return m


def pot(r=.11):
    m = Mesh(); m.lathe("rust", [(0, 0), (r * .75, 0), (r, r * 1.5), (r * 1.08, r * 1.5), (r * 1.08, r * 1.75), (r * .92, r * 1.75), (r * .9, r * 1.5), (0, r * 1.45)], seg=18, grime=.5); return m


def forks():
    """Tuning forks in a wooden rack, one slot empty."""
    m = Mesh(); m.box("wood_dark", (.56, .045, .12), (0, .022, 0)); m.box("wood_dark", (.56, .035, .1), (0, .16, 0))
    for i in range(6):
        if i == 3: continue
        x, l = -.22 + i * .088, .14 + .02 * (5 - i); m.rod("steel", (x, .05, 0), (x, .2, 0), .0055, 8); m.tube("steel", smooth_path([(x - .014, .2 + l, 0), (x - .014, .23, 0), (x, .205, 0), (x + .014, .23, 0), (x + .014, .2 + l, 0)], .01), .0052, 8)
    return m


def recorder():
    """Reel recorder with a hydrophone cable."""
    m = Mesh(); m.box("leather", (.42, .16, .3), (0, .08, 0), bevel=.02); m.box("steel", (.39, .012, .27), (0, .165, 0))
    for x in (-.1, .1):
        m.cyl("steel_dark", .078, .012, (x, .175, .03), seg=24)
        for k in range(3): a = k * 2.09 + x * 5; m.cyl("rubber", .02, .003, (x + .045 * math.cos(a), .187, .03 + .045 * math.sin(a)), seg=10)
    for k in range(4): m.cyl("rubber", .011, .015, (-.12 + k * .05, .17, -.1), seg=8)
    m.cyl("lamp_red", .006, .008, (.13, .171, -.1), seg=8); return m


def horn():
    """Her listening horn: a gramophone horn on a tripod, for hearing stone."""
    m = Mesh(); m.lathe("brass", [(.018, 0), (.022, .2), (.05, .38), (.13, .5), (.27, .57), (.275, .575), (.13, .51), (.045, .385), (.014, .2)], (0, 1.18, .28), euler(x=-90), 26, grime=.3)
    for a in (0.3, 2.4, 4.5): m.rod("wood", (0, 1.14, 0), (.42 * math.cos(a), 0, .42 * math.sin(a)), .015, 8)
    m.cyl("brass", .04, .07, (0, 1.12, 0)); m.tube("rubber", smooth_path([(0, 1.18, .3), (.05, .9, .5), (.12, .5, .45), (.3, .3, .6)]), .012, 6); return m


def drum(r=2.1, h=1.5):
    """A length of the fallen pillar on its side... no stone, but the way it broke shows rings. Axis along -Z, face at z -h/2."""
    m = Mesh(); rng = np.random.default_rng(4); seg, rows = 72, 64
    a = np.linspace(0, 2 * math.pi, seg + 1); wob = 1 + .05 * np.sin(3 * a + 1) + .03 * np.sin(7 * a)
    rad = np.linspace(0, 1, rows); pr = np.cumsum(rng.uniform(.4, 1.6, rows)); band = np.sin(np.linspace(0, 1, rows) * 2 * math.pi * 19 + .8 * np.sin(pr * .3))
    v, idx = [], []
    for i, q in enumerate(rad):
        for k in range(seg + 1):
            z = -h / 2 + .032 * band[i] * (q < .97) + .22 * max(0, field.noise(q * 2 * math.cos(a[k]), 0, q * 2 * math.sin(a[k]), 9) - .1) + .10 * (q > .95)
            v.append((q * r * wob[k] * math.cos(a[k]), q * r * wob[k] * math.sin(a[k]), z))
    for i in range(rows - 1):
        for k in range(seg): p = i * (seg + 1) + k; idx += [(p, p + 1, p + seg + 2), (p, p + seg + 2, p + seg + 1)]
    v, idx = np.array(v), np.array(idx); f = np.cross(v[idx[-1, 1]] - v[idx[-1, 0]], v[idx[-1, 2]] - v[idx[-1, 0]])
    if f[2] > 0: idx = idx[:, ::-1]
    n = normals(v, idx, np.tile((0, 0, -1.0), (len(v), 1)))
    m.add("bone", v, n, idx, grime=np.repeat(.35 - .35 * band, seg + 1).clip(0, .8), cavity=np.repeat(.7 + .3 * band, seg + 1))
    t = np.linspace(0, 1, 16); side, idx = [], []
    for s in t:
        for k in range(seg + 1):
            x, y = math.cos(a[k]), math.sin(a[k]); rough = .14 * field.noise(x * 3, s * 4, y * 3, 5) + .05 * field.noise(x * 11, s * 11, y * 11, 6); side.append((x * r * (wob[k] + rough), y * r * (wob[k] + rough), -h / 2 + .06 + s * h))
    for i in range(15):
        for k in range(seg): p = i * (seg + 1) + k; idx += [(p, p + seg + 1, p + seg + 2), (p, p + seg + 2, p + 1)]
    side, idx = np.array(side), np.array(idx); ref = side * (1, 1, 0); n = normals(side, idx, ref)
    f = np.cross(side[idx[0, 1]] - side[idx[0, 0]], side[idx[0, 2]] - side[idx[0, 0]])
    if f @ ref[idx[0, 0]] < 0: idx = idx[:, ::-1]
    m.add("rock_prop", side, n, idx, wet=.5); m.rock("rock_prop", r * .98, (0, 0, h / 2 - .3), seed=8, detail=3, squash=(1, 1, .35)); return m


# ---- Vance ---------------------------------------------------------------------------------
def capsule(p, a, b, ra, rb=None):
    a, b = np.array(a, float), np.array(b, float); rb = ra if rb is None else rb; ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1); return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b + (a - b) * h - k * h * (1 - h)


def skin(m, mat, f, lo, hi, step, folds=0.0, seed=1, grime=.3, wet=.0):
    lo, hi = np.array(lo, float), np.array(hi, float); n = np.ceil((hi - lo) / step).astype(int) + 1
    g = np.stack(np.meshgrid(*(lo[i] + np.arange(n[i]) * step for i in range(3)), indexing="ij"), -1); d = f(g)
    if folds:  # creases that run round the limbs
        q = g[::2, ::2, ::2]; w = np.array([field.noise(*(p * (9, 17, 9)), seed) + .5 * field.noise(*(p * 26), seed + 1) for p in q.reshape(-1, 3)]).reshape(q.shape[:3])
        from scipy import ndimage
        big = ndimage.zoom(w, [s / t for s, t in zip(d.shape, w.shape)], order=1); d = d + folds * big[:d.shape[0], :d.shape[1], :d.shape[2]]
    v, idx, _, _ = measure.marching_cubes(d, 0.0, spacing=(step,) * 3); v = v + lo; e = .004
    n_ = np.stack([f(v + np.eye(3)[i] * e) - f(v - np.eye(3)[i] * e) for i in range(3)], -1); n_ /= np.maximum(np.linalg.norm(n_, axis=1, keepdims=True), 1e-9)
    n_ = normals(v, idx, n_) if folds else n_; fc = np.cross(v[idx[:, 1]] - v[idx[:, 0]], v[idx[:, 2]] - v[idx[:, 0]])
    if (fc * n_[idx[:, 0]]).sum() < 0: idx = idx[:, ::-1]
    m.add(mat, v, n_, idx, grime=grime, wet=wet)


def vance():
    """Sitting on the floor with her side against the wall (the wall is the plane z = -0.36), face to it, right hand flat on it."""
    m = Mesh()
    def coat(p):
        d = capsule(p, (0, .17, .02), (.02, .55, -.10), .185, .165); d = smin(d, capsule(p, (-.16, .67, -.08), (.18, .69, -.13), .085), .09); d = smin(d, capsule(p, (.03, .60, -.10), (.04, .74, -.14), .11, .07), .06)
        d = smin(d, capsule(p, (.18, .68, -.13), (.33, .80, -.20), .072, .062), .05); d = smin(d, capsule(p, (.33, .80, -.20), (.33, .97, -.28), .062, .05), .03)
        d = smin(d, capsule(p, (-.17, .66, -.07), (-.25, .42, .06), .074, .064), .05); d = smin(d, capsule(p, (-.25, .42, .06), (-.10, .27, .20), .062, .05), .03)
        for a, b, r in (((.05, .15, .02), (.36, .15, .17), .115), ((-.05, .15, .06), (.18, .13, .28), .12)): d = smin(d, capsule(p, a, b, r, r * .9), .08)
        # collar, belt and the long skirt of an oilskin spread on the floor
        d = smin(d, np.maximum(np.abs(np.linalg.norm((p - (.035, .755, -.135)) / (.115, 1, .105), axis=-1) - 1) * .105 - .012, np.abs(p[..., 1] - .755) - .05), .02)
        ang = np.arctan2(p[..., 2] - .05, p[..., 0] - .06); flare = 1 + .07 * np.sin(ang * 9 + 1) + .05 * np.sin(ang * 17)
        r = np.linalg.norm((p[..., [0, 2]] - (.05, .07)) / (.40, .33), axis=-1) / flare; h = np.clip((p[..., 1]) / .42, 0, 1); d = smin(d, (r - (1.0 - .50 * h ** .6)) * .26 + np.maximum(p[..., 1] - .40, 0), .06)
        crease = .010 * np.sin(p[..., 1] * 46 + 5 * p[..., 0] + 3 * np.sin(p[..., 2] * 13)) * np.clip((p[..., 1] - .25) * 4, 0, 1) + .008 * np.sin(p[..., 0] * 55 + p[..., 1] * 21); d = d + crease * .8; return np.maximum(d, .004 - p[..., 1])
    skin(m, "plastic_orange", coat, (-.5, 0, -.36), (.62, 1.1, .56), .012, .014, 2, .75)
    def legs(p):
        d = capsule(p, (.36, .13, .17), (.10, .08, .42), .068, .05); d = np.minimum(d, capsule(p, (.18, .12, .28), (-.14, .07, .50), .07, .052)); return np.maximum(d, .004 - p[..., 1])
    skin(m, "tarp", legs, (-.32, 0, .0), (.56, .32, .66), .013, .007, 4, .5)
    def boots(p):
        d = np.minimum(smin(capsule(p, (.12, .08, .41), (.05, .07, .45), .064), capsule(p, (.05, .06, .45), (-.05, .045, .58), .055, .042), .04), smin(capsule(p, (-.12, .07, .49), (-.19, .06, .53), .066), capsule(p, (-.19, .05, .53), (-.33, .045, .60), .055, .042), .04)); return np.maximum(d, .002 - p[..., 1])
    skin(m, "leather", boots, (-.45, 0, .3), (.25, .2, .7), .011)
    head = np.array((.085, .885, -.215))
    def face(p):
        q = (p - head) @ euler(8, 24, -14); d = np.linalg.norm(q / (.078, .108, .094), axis=-1) * .085 - .085; d = smin(d, capsule(q, (0, -.05, -.05), (0, -.085, -.062), .036, .026), .04); d = smin(d, capsule(q, (0, .0, -.092), (0, -.026, -.108), .008, .011), .014)
        d = smin(d, capsule(p, (.04, .72, -.14), (.07, .84, -.19), .05), .03); d = smin(d, capsule(q, (-.03, .022, -.082), (.03, .022, -.082), .012), .016); return d
    skin(m, "paper", face, (-.08, .68, -.36), (.24, 1.02, -.05), .0075, 0, 1, .12)
    def hair(p):
        q = (p - head) @ euler(8, 24, -14); d = np.linalg.norm((q - (0, .016, .018)) / (.09, .108, .098), axis=-1) * .095 - .095; d = np.maximum(d, -(np.linalg.norm((q - (0, -.03, -.10)) / (.068, .092, .075), axis=-1) * .08 - .08))
        d = smin(d, capsule(q, (0, .0, .095), (.0, .02, .14), .044), .03); return smin(d, capsule(q, (.03, -.05, .08), (.05, -.13, .07), .018, .008), .03)
    skin(m, "wood_dark", hair, (-.1, .68, -.38), (.3, 1.1, .05), .0085, .007, 7, .5)
    def hand(p):
        w = np.array((.335, 1.035, -.325)); d = capsule(p, (.33, .95, -.27), w, .03, .027); d = smin(d, np.maximum(capsule(p, w + (0, .02, -.008), w + (0, .065, -.012), .038), np.abs(p[..., 2] + .336) - .013), .015)
        for k, (dx, l) in enumerate(((-.030, .066), (-.011, .080), (.010, .076), (.030, .058))): b = w + (dx, .085, -.013); d = smin(d, capsule(p, b, b + (dx * .55, l, .001), .0098, .0078), .009)
        d = smin(d, capsule(p, w + (-.028, .03, -.01), w + (-.078, .062, -.013), .0115, .009), .012); return d
    skin(m, "paper", hand, (.2, .92, -.36), (.46, 1.24, -.22), .0055, 0, 1, .1)
    def left(p):
        w = np.array((-.085, .255, .215)); d = capsule(p, (-.10, .27, .20), w + (.04, -.015, .02), .028, .03)
        for k in range(4): b = w + (.055, -.02 + .004 * k, -.012 + .02 * k); d = smin(d, capsule(p, b, b + (.05, -.012, .012), .010, .008), .01)
        return d
    skin(m, "paper", left, (-.2, .15, .1), (.12, .36, .36), .0065, 0, 1, .1); m.tube("fabric_blanket", [(.035 + .095 * math.cos(a), .765 + .02 * math.sin(a * 2), -.145 + .085 * math.sin(a)) for a in np.linspace(0, 6.28, 30)], .03, 10, bump=.012); return m


def cage_wreck():
    """The lift that brought Marlow: down, bent, open to the south-west of the shaft."""
    import kit
    m = Mesh(); c = kit.build("lift_cage")[0]; cut = Mesh()
    for mat, items in c.parts.items():
        for v, n, col, uv, i in items:
            keep = v[i].max(1)[:, 1] < 4.7
            if not keep.any(): continue
            v = v.copy(); h = np.clip(v[:, 1] / 3.3, 0, 1); v[:, 0] += .45 * h ** 2 + .10 * np.sin(v[:, 1] * 3 + v[:, 2]); v[:, 1] *= 1 - .10 * h * (1 + .5 * np.sin(v[:, 0] * 1.3)); v[:, 2] += .2 * h * np.sin(v[:, 0] * 1.1)
            cut.parts.setdefault(mat, []).append((v, n, col, uv, i[keep]))
    m.merge(cut, (0, 0, 0), euler(4, 0, -7)); rng = np.random.default_rng(2)
    for k in range(4):  # the cable, in loops where it fell
        a = np.linspace(0, 7 + k, 60); r = rng.uniform(.5, 1.1); c0 = np.array((rng.uniform(-1.5, 1.5), -.32, rng.uniform(-3.4, -2.2))); m.tube("steel_dark", c0 + np.stack([r * np.cos(a), .06 + .10 * (a / 7) + .03 * np.sin(a * 3), r * .7 * np.sin(a)], 1), .024, 6)
    return m


def cage_cable():
    """What is left of its cable: from its roof to the top of the shaft."""
    m = Mesh(); m.tube("steel_dark", smooth_path([(.5, 2.98, 0), (.95, 5, .3), (.5, 9, .1), (.7, 14, 0), (.6, 31.39, 0)]), .035, 6); return m
