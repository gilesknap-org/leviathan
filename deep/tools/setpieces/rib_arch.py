"""Rib arches: pale, evenly jointed, fluted. Carved stone at first sight; ribs hung from a
vertebra when you know. Origin on the floor below the crown, passage along Y, and every
arch sweeps the same way (feet trail towards -Y). rib_arch.py [quick] [a b c d]"""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
import nature
from lib import TAU, fbm, gauss, mix, norm, ridged, smax, smin, smooth, worley

quick = "quick" in lib.args()
CURVE = np.array([(.470, -.07), (.525, .08), (.560, .25), (.548, .44), (.480, .63), (.355, .80), (.205, .915), (.085, .955), (.035, .955)])
#      height, span, width along Y, trail, tris, map size
SPEC = {"a": (8, 7.6, 1.30, .16, 2600, 1024), "b": (15, 14, 2.35, .17, 5200, 2048),
        "c": (25, 24, 3.7, .19, 5200, 2048), "d": (40, 38, 5.9, .18, 9600, 2048)}


def rib_path(H, W, lean, side, n=400):
    x, z = CURVE[:, 0] * W * side, CURVE[:, 1] * H
    y = -lean * H * np.clip(1 - CURVE[:, 1], 0, 1.1) ** 1.7
    return lib.spline(np.stack([x, y, z], 1), n)


def rib(name, H, W, w, lean, side, s0, s1, seed, nu, na, broken=(False, False)):
    """Part s0..s1 of a rib as a closed sweep. Returns (verts, faces, uv in strip space, attributes)."""
    P = rib_path(H, W, lean, side)
    L = np.linalg.norm(np.diff(P, axis=0), axis=1).sum()
    T = norm(np.gradient(P, axis=0))
    cap = 7 if nu < 200 else 40
    q = np.r_[np.zeros(cap), np.linspace(0, 1, nu), np.ones(cap)]
    shrink = np.r_[np.sin(np.linspace(0, 1, cap, endpoint=False) * TAU / 4), np.ones(nu), np.sin(np.linspace(1, 0, cap + 1)[1:] * TAU / 4)]
    s = s0 + (s1 - s0) * q
    i = s * (len(P) - 1)
    c = np.stack([np.interp(i, np.arange(len(P)), P[:, k]) for k in range(3)], 1)
    t = norm(np.stack([np.interp(i, np.arange(len(P)), T[:, k]) for k in range(3)], 1))
    # section axes: a across the passage direction, b towards the inside of the arch
    a = norm(np.array([0, 1.0, 0]) - t * t[:, 1:2])
    b = np.cross(t, a) * side
    # inward normal should point to the passage
    b = b * np.sign((b * (np.array([0, 0, H * .45]) - c)).sum(1, keepdims=True))
    ang = np.linspace(0, TAU, na, endpoint=False)
    S, A = np.meshgrid(s, ang, indexing="ij")
    ca, sa = np.cos(A), np.sin(A)
    wid = 1 + .42 * gauss(S, 0, .05) + .16 * gauss(S, .085, .012) + .10 * gauss(S, .40, .18) - .34 * gauss(S, .915, .045) + .30 * gauss(S, .845, .022) + .10 * gauss(S, 1.0, .03)
    thick = .56 + .12 * smooth(.5, 1, S) + .10 * gauss(S, 0, .08)
    e = .80
    da = .5 * w * wid * np.sign(ca) * np.abs(ca) ** e
    db = .5 * w * wid * thick * np.sign(sa) * np.abs(sa) ** e
    # costal groove inside the trailing edge, a keel outside, shallow flutes both faces
    along = S * L / w
    db = db - w * .15 * np.exp(-((ca + .42) / .24) ** 2) * (sa > 0) * smooth(.06, .16, S) * smooth(.93, .80, S)
    db = db - w * .07 * np.exp(-(ca / .30) ** 2) * (sa < 0)
    fl = np.cos(ca * TAU * 2.6) * smooth(.1, .5, np.abs(sa))
    r = shrink[:, None]
    base = c[:, None] + (da * r)[..., None] * a[:, None] + (db * r)[..., None] * b[:, None]
    # broken or worn ends run out of true
    endd = np.r_[-np.linspace(1, 0, cap, endpoint=False), np.zeros(nu), np.linspace(0, 1, cap + 1)[1:]]
    jag = np.where(S < (s0 + s1) / 2, broken[0], broken[1])
    base = base + t[:, None] * (endd[:, None] * w * np.where(jag, .10, .22))[..., None]
    p = base.reshape(-1, 3).astype(np.float32)
    k = 1 / w
    near = np.minimum(np.abs(S - s0) + (1 - broken[0]) * 9, np.abs(S - s1) + (1 - broken[1]) * 9).ravel() * L / w
    lift = fbm(p * k * .9, 3, seed=seed + 1)
    base = base + t[:, None] * (np.exp(-near.reshape(S.shape) / .5) * lift.reshape(S.shape) * w * .55)[..., None]
    worn = np.clip(smooth(.18, .5, fbm(p * k * .55, 4, seed=seed)) * .9 + np.exp(-near / .22) + .7 * gauss(S.ravel(), 0, .035) + .6 * gauss(S.ravel(), 1, .02)
                   + (1 - shrink[:, None] * np.ones(na)).ravel(), 0, 1)
    U = np.stack([along.ravel() * .30, np.cos(A).ravel() * 1.3, np.sin(A).ravel() * 1.3], 1)
    fibre = ridged(U * [1, 3.2, 3.2], 4, seed=seed + 2)
    # joints: growth lines so even that they pass for courses of masonry
    jn = along / 1.15 + .10 * fbm(p * k, 2, seed=seed + 3).reshape(S.shape) + .05 * sa
    joint = np.exp(-((np.abs(jn - np.round(jn))) / .018) ** 2) * smooth(.5, .1, worn.reshape(S.shape))
    f1, f2, cid = worley(p * k * [2.1, 2.1, 2.1], seed=seed + 4)
    chip = smooth(.10, .0, f2 - f1) * (cid > .45)
    foram = np.zeros(S.shape)
    hx = along / .575 + .5
    row = np.exp(-((ca - .55) / .10) ** 2 - ((hx - np.round(hx)) * .575 / .055) ** 2) * (sa > 0) * (S > .12) * (S < .86)
    foram = np.maximum(foram, row)
    d = (.050 * fl.ravel() + .055 * fbm(p * k * 1.3, 4, seed=seed + 5) + .030 * (fibre - .5) - .035 * joint.ravel() - .020 * chip
         - .07 * worn * (.4 + ridged(p * k * 3.5, 3, seed=seed + 6)) - .11 * foram.ravel()) * w
    return dict(v=base, d=d.reshape(S.shape), nu=len(s), na=na, along=(S * L).ravel(), around=(A / TAU).ravel(), worn=worn,
                groove=np.maximum(joint, foram).ravel(), L=L * (s1 - s0) + w, w=w)


def rib_mesh(name, R, low=False):
    P = R["v"]
    N = np.cross(np.roll(P, -1, 1) - np.roll(P, 1, 1), np.gradient(P, axis=0))
    N = norm(N)
    out = P - P.mean(1, keepdims=True)
    N = N * np.sign((N * out).sum(-1).mean())
    ob = lib.mesh(name, (P + N * R["d"][..., None]).reshape(-1, 3), lib.grid_faces(R["nu"], R["na"], wrap_v=True))
    if lib.signed_volume(ob) < 0:
        ob.data.flip_normals()
    for k in ("along", "around", "worn", "groove"):
        lib.put(ob, k, R[k])
    return ob


def rib_uv(ob, R, rect):
    """Strip layout with a proper seam: loops at the wrap get u = 1."""
    nu, na = R["nu"], R["na"]
    me = ob.data
    li = np.empty(len(me.loops), np.int32)
    me.loops.foreach_get("vertex_index", li)
    i, j = li // na, (li % na).astype(float)
    # faces that straddle the seam
    ls = np.empty(len(me.polygons), np.int32)
    lt = np.empty(len(me.polygons), np.int32)
    me.polygons.foreach_get("loop_start", ls)
    me.polygons.foreach_get("loop_total", lt)
    f = np.repeat(np.arange(len(ls)), lt)
    mx = np.zeros(len(ls))
    np.maximum.at(mx, f, j)
    j = np.where((mx[f] == na - 1) & (j == 0), na, j)
    x0, y0, x1, y1 = rect
    lay = me.uv_layers.active or me.uv_layers.new(name="UVMap")
    lay.uv.foreach_set("vector", np.stack([x0 + (x1 - x0) * j / na, y0 + (y1 - y0) * i / (nu - 1)], 1).astype(np.float32).ravel())


def vertebra(H, w, seed, big):
    """Keystone: a waisted drum along the passage, a tall spine, and the seats of the ribs."""
    z0 = H * .955
    R = 1.02 * w

    def sdf(p):
        x, y, z = p[:, 0], p[:, 1], p[:, 2] - z0
        rad = R * (.80 + .22 * np.clip(np.abs(y) / (.95 * w), 0, 1.1) ** 2.5) + .05 * w * np.cos(y / w * 9) * smooth(.75, .95, np.abs(y) / w)
        drum = smax(np.hypot(x, z * 1.06) - rad, np.abs(y) - .98 * w, .10 * w)
        # canal arch and spine, raked back like all the rest
        yy = y + .45 * np.clip(z - .6 * w, 0, 9 * w)
        th = .20 * w * (1 + .5 * gauss(z, (2.7 if big else 2.1) * w, .35 * w))
        sp = np.maximum(np.maximum(np.abs(x) - th, np.abs(yy) - .52 * w * (1 - .10 * z / w)), np.maximum(z - (2.3 if big else 1.8) * w, -z)) - .06 * w
        d = smin(drum, sp, .30 * w)
        ax = np.abs(x)
        # transverse processes over the rib seats
        q = np.sqrt(((z - .52 * w - .20 * (ax - R)) / (.30 * w)) ** 2 + ((y + .10 * ax) / (.44 * w)) ** 2) - 1
        tp = np.maximum(q * .28 * w, ax - 1.42 * w)
        d = smin(d, tp, .34 * w)
        seat = np.sqrt(((ax - 1.0 * w) / (.42 * w)) ** 2 + (z / (.55 * w)) ** 2 + (y / (.62 * w)) ** 2) - 1
        d = smin(d, seat * .42 * w, .25 * w)
        boss = np.sqrt((x / (.52 * w)) ** 2 + ((z + R * .82) / (.24 * w)) ** 2 + (y / (.60 * w)) ** 2) - 1
        d = smin(d, boss * .25 * w, .16 * w)                                  # reads as a carved boss from below
        d = smax(d, -(np.hypot(x, (z + R * 1.02) * 1.3) - .15 * w), .06 * w)      # the slot down its middle
        # end plates: rings and rays, which is how the drum grew and how a mason would dress it
        k = p / w
        q = np.hypot(x, z * 1.06) / rad
        face = smooth(.70, .90, np.abs(y) / w) * smooth(1.05, .92, q)
        ray = np.abs(np.sin(np.arctan2(z, x) * 12)) ** .6 * smooth(.42, .56, q) * smooth(.98, .90, q)
        ring = np.exp(-((q - .40) / .035) ** 2) + np.exp(-((q - .92) / .03) ** 2) - .6 * np.exp(-(q / .16) ** 2)
        d = d - w * face * (.05 * ray + .07 * ring)
        return d - w * (.045 * fbm(k * 1.6, 4, seed=seed) + .025 * (ridged(k * 3.4, 3, seed=seed + 1) - .5))
    top = (2.7 if big else 2.2) * w
    vox = w / (11 if quick else 26)
    ob = lib.voxel_mesh(sdf, (-2.1 * w, -2.4 * w, z0 - 1.55 * w), (2.1 * w, 1.3 * w, z0 + top), vox, "vert_hi")
    lib.keep_largest(ob)
    p = lib.co(ob)
    n = lib.vnormals(ob)
    worn = smooth(.12, .45, fbm(p / w * .9, 4, seed=seed + 3) + .22 * smooth(1.8, 2.6, (p[:, 2] - z0) / w))
    lib.set_co(ob, p - n * (.035 * w * worn * ridged(p / w * 4, 3, seed=seed + 4))[:, None])
    lib.put(ob, "along", p[:, 1])
    lib.put(ob, "around", np.arctan2(p[:, 2] - z0, p[:, 0]) / TAU)
    lib.put(ob, "worn", worn)
    lib.put(ob, "groove", 0 * worn)
    return ob


def make(v):
    lib.reset()
    H, W, w, lean, budget, size = SPEC[v]
    # (side, from, to, broken ends), and pieces fallen to the floor
    parts = {"a": [(1, 0, 1, (0, 0)), (-1, 0, 1, (0, 0))], "c": [(1, 0, 1, (0, 0))], "d": [(1, 0, 1, (0, 0)), (-1, 0, 1, (0, 0))],
             "b": [(1, 0, 1, (0, 0)), (-1, 0, .47, (0, 1)), (-1, .78, 1, (1, 0)), (-1, .50, .76, (1, 1))]}[v]
    f = .35 if quick else 1
    his, los, rects = [], [], []
    vert = v != "c"
    tot = sum(b - a for _, a, b, _ in parts)
    share = .74 if vert else 1.0
    y0 = 0.0
    x = 0.0
    lens = [(b - a) for _, a, b, _ in parts]
    # strips stand side by side; short ones share a column
    cols = {"a": [[0], [1]], "c": [[0]], "d": [[0], [1]], "b": [[0], [1, 2, 3]]}[v]
    for ci, col in enumerate(cols):
        x0, x1 = share * ci / len(cols) + .004, share * (ci + 1) / len(cols) - .004
        tl = sum(lens[i] + .05 for i in col)
        yy = .004
        for i in col:
            h = (lens[i] + .05) / tl * .992
            rects.append((i, (x0, yy, x1, yy + h - .008)))
            yy += h
    rects = [r for _, r in sorted(rects, key=lambda q: q[0])]
    ntri = budget * (.72 if vert else 1)
    for i, (side, a, b, br) in enumerate(parts):
        seed = 200 + ord(v) * 7 + i * 13
        nh = int(1500 * f * (b - a) + 80)
        R = rib("r", H, W, w, lean, side, a, b, seed, nh, int(300 * f), br)
        na = 14 if v != "a" else 10
        nl = max(8, int(ntri * (b - a) / tot / (2 * na)) - 14)
        r = rib("r", H, W, w, lean, side, a, b, seed, nl, na, br)
        hi, lo = rib_mesh(f"hi{i}", R), rib_mesh(f"lo{i}", r)
        if v == "b" and i == 3:       # the missing length, lying where it dropped
            M = lib.Matrix.Translation((-W * .40, 2.2, w * .22)) @ lib.Matrix.Rotation(math.radians(24), 4, "Z") @ lib.Matrix.Rotation(math.radians(86), 4, "Y")
            c = lib.co(hi).mean(0)
            for o in (hi, lo):
                o.data.transform(M @ lib.Matrix.Translation(-lib.Vector(c)))
            dz = lib.co(hi)[:, 2].min() + .12 * w
            for o in (hi, lo):
                o.data.transform(lib.Matrix.Translation((0, 0, -dz)))
        rib_uv(lo, r, rects[i])
        his.append(hi)
        los.append(lo)
    if vert:
        vh = vertebra(H, w, 300 + ord(v), v == "d")
        vl = lib.decimate(lib.copy(vh, "vl"), int(budget * .28))
        lib.chart_uv(vl, margin=.006)
        uv = np.empty(len(vl.data.loops) * 2, np.float32)
        vl.data.uv_layers.active.uv.foreach_get("vector", uv)
        uv = uv.reshape(-1, 2)
        uv = (uv - uv.min(0)) / (uv.max(0) - uv.min(0)).max()
        uv = uv * [.25, .60] + [.745, .004]
        vl.data.uv_layers.active.uv.foreach_set("vector", uv.astype(np.float32).ravel())
        his.append(vh)
        los.append(vl)
    lo = lib.join(los, f"rib_arch_{v}")
    g = nature.bone("bone", 1.6 / w ** .75, moss=.55)
    lib.use(his[0], g.mat)
    for h in his:
        lib.use(h, g.mat)
    lo.data.uv_layers.active.name = "UVMap"
    im = lib.bake(f"rib_{v}", lo, [g], his, size, cage=.12 * w, dist=.3 * w)
    lib.use(lo, lib.pbr(f"rib_bone_{v}", im))
    for h in his:
        bpy.data.objects.remove(h)
    lib.export(f"rib_arch_{v}", [lo])


if __name__ == "__main__":
    for v in [a for a in lib.args() if a in SPEC] or SPEC:
        make(v)
