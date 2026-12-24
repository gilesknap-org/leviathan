"""Infected growths: swollen pods on a mat of roots, crusted and split over amber heat. Three sizes,
sitting on z = 0. Key and clip `pulse`."""
import math
import os
import sys

import bpy
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import G, TAU, fbm, mix, norm, ridged, seg_dist, smin, smooth, spline, worley

quick = "quick" in lib.args()
#        radius, height, pods, roots, triangles, texture
SIZES = {"s": (.45, .55, 5, 6, 2000, 1024), "m": (1.1, 1.7, 9, 9, 5000, 1024), "l": (2.3, 3.8, 15, 13, 9500, 2048)}


def build(k):
    lib.reset()
    R, H, npod, nroot, ntri, tex = SIZES[k]
    rng = np.random.default_rng({"s": 3, "m": 8, "l": 14}[k])
    pods, stalks, roots = [], [], []
    for i in range(npod):
        f = (i + .5) / npod
        a, d = i * 2.399 + rng.uniform(-.3, .3), R * .62 * math.sqrt(f)
        h = H * (1 - f) ** .8 * rng.uniform(.62, 1.0) * .80
        r = R * mix(.34, .15, f) * rng.uniform(.85, 1.2)
        top = np.array([d * 1.15 * math.cos(a), d * 1.15 * math.sin(a), max(h, r * .55)])
        foot = np.array([d * .55 * math.cos(a), d * .55 * math.sin(a), -.05 * H])
        pods.append((top, r, rng.uniform(1.0, 1.55), i % 3 == 0 or i == 0, np.array([rng.normal(0, .35), rng.normal(0, .35)])))
        stalks.append((foot, (foot + top) / 2 + rng.normal(0, .07 * R, 3), top, r))
    for i in range(nroot):
        a = TAU * i / nroot + rng.uniform(-.25, .25)
        s = np.linspace(0, 1, 6)
        L = R * rng.uniform(1.1, 1.75)
        b = a + rng.uniform(-.7, .7) * s
        roots.append((np.stack([np.cos(b) * (.25 * R + s * L), np.sin(b) * (.25 * R + s * L), .11 * R * (1 - s) ** 1.5 + .012 * R], 1), .105 * R * rng.uniform(.7, 1.2)))

    def pod_field(p):
        """Nearest pod: distance, height on it (1 at the tip), angle round it, whether it has burst."""
        out = [np.full(len(p), 99., np.float32)] + [np.zeros(len(p), np.float32) for _ in range(3)]
        for c, r, tall, open_, lean in pods:
            q = p - c
            q = np.stack([q[:, 0] - lean[0] * q[:, 2], q[:, 1] - lean[1] * q[:, 2], q[:, 2] / tall], 1)
            e = np.linalg.norm(q, axis=1)
            j = e - r < out[0]
            for a, v in zip(out, (e - r, q[:, 2] / np.maximum(e, 1e-6), np.arctan2(q[:, 1], q[:, 0]), open_ * 1.0)):
                a[j] = np.broadcast_to(v, len(p))[j]
        return out

    def sdf(p):
        d = np.full(len(p), 99., np.float32)
        for a, m, b, r in stalks:
            e = np.minimum(seg_dist(p, a, m)[0] - r * .62, seg_dist(p, m, b)[0] - r * .55)
            d = smin(d, e, .10 * R)
        d = smin(d, pod_field(p)[0], .045 * R)
        for P, r in roots:
            for i in range(5):
                e, t = seg_dist(p, P[i], P[i + 1])
                d = smin(d, e - r * (1 - (i + t) / 5 * .85), .07 * R)
        mat = np.linalg.norm(p / [R * .95, R * .95, .20 * R], axis=1)
        d = smin(d, (mat - 1) * .20 * R, .10 * R)
        d = d + .11 * R * fbm(p * 2.1 / R, 4, seed=760)
        return np.maximum(d, -p[:, 2] - .04 * R)
    e = R * 2.15
    hi = lib.voxel_mesh(sdf, (-e, -e, -.1 * R), (e, e, H * 1.3 + .3 * R), R / (38 if quick else 85), "hi", cull=2.5)
    lib.keep_largest(hi)
    p, n = lib.co(hi), lib.vnormals(hi)
    d, tip, az, split = pod_field(p)
    on = smooth(.10 * R, -.02 * R, d)
    ragged = .16 * np.sin(az * 5 + 9 * fbm(p * 1.1 / R, 2, seed=767)) + .30 * fbm(p * 3 / R, 3, seed=761)
    burst = on * split * smooth(.80, .90, tip + ragged)
    lip = on * split * np.exp(-((tip + ragged - .74) / .09) ** 2)
    pucker = on * smooth(.2, .8, tip) * np.abs(np.sin(az * 6 + 3 * fbm(p * 1.4 / R, 2, seed=768))) ** .5
    f1, f2, cid = worley(p * 9 / R, seed=762, jitter=.9)
    crust = np.clip(smooth(.05, .30, fbm(p * 1.7 / R + 3, 4, seed=769) + .22 * on * tip - .06) * (1 - burst) + .8 * lip, 0, 1)
    bead = np.maximum(crust * smooth(0, .22, f2 - f1) * (.35 + cid), 0)
    vein = smooth(.72, .92, ridged(p * 2.4 / R + .3 * fbm(p * 2 / R, 3, seed=763)[:, None], 3, seed=764))
    wr = ridged(p * [3.2 / R, 3.2 / R, 1.1 / R], 4, seed=765)
    h = R * (.045 * bead + .028 * vein * (1 - burst) + .070 * (wr - .5) * (1 - burst) - .15 * burst + .06 * lip - .035 * (1 - pucker) * on * (1 - burst) + .016 * fbm(p * 9 / R, 3, seed=766))
    lib.set_co(hi, p + n * h[:, None].astype(np.float32))
    for a, v in dict(pod=on * 1.0, burst=burst, bead=bead, vein=vein * (1 - burst), wr=wr).items():
        lib.put(hi, a, v)
    lo = lib.decimate(lib.copy(hi, "growth_" + k), ntri)
    c = np.empty(len(lo.data.polygons) * 3, np.float32)
    lo.data.polygons.foreach_get("center", c)
    lib.drop_faces(lo, c.reshape(-1, 3)[:, 2] > -.03 * R)
    lib.chart_uv(lo, [(0, 0, 1), (1, 0, .2), (-.5, .87, .2), (-.5, -.87, .2)])
    g = G("growth")
    pod, bu, be, ve, w = [g.attr(a) for a in ("pod", "burst", "bead", "vein", "wr")]
    s = 1 / R
    n0, n1, n2 = g.noise(1.2 * s, 5, .6, .5), g.noise(5 * s, 6, .62), g.noise(24 * s, 5, .65)
    c = g.mix((.016, .008, .018), (.115, .034, .062), (n1 * .8 + w * .5 - .2).clamp())
    c = g.mix(c, g.mix((.055, .014, .040), (.25, .085, .095), n1), pod * (n0 * .7 + .2).min(1) * .8)
    net = g.voro(2.6 * s, "DISTANCE_TO_EDGE").step(.08, .01) * pod
    c = g.mix(c, (.018, .003, .016), ve.max(net) * .85)
    c = g.mix(c, g.mix((.20, .07, .012), (.62, .34, .07), n2), be.step(.08, .6))
    c = g.mix(c, (.30, .07, .012), bu * .9)
    c = g.mix(c, (.012, .009, .010), (1 - g.ao(.35 * R, 10)).step(.2, 1) * .75)
    g.color = c
    g.rough = (.42 - pod * .14 + be * .25 + (n2 - .5) * .35).clamp().max(.12)
    g.emit = g.mix(g.mix((0, 0, 0), (.60, .10, .012), pod * n0.step(.45, .75) * (1 - net) * .16), g.mix((.75, .13, .012), (1.0, .46, .08), n1), bu * (n1 * 1.2).min(1))
    g.bump(n1 + n2 * .4, .03 * R, .7)
    g.ao_dist = .5 * R
    g.finish()
    lib.use(hi, g.mat)
    im = lib.bake("growth_" + k, lo, [g], hi, tex, maps=("color", "orm", "normal", "emit"), cage=.05 * R)
    lib.use(lo, lib.pbr("growth_infected", im, emit_strength=2.0))
    bpy.data.objects.remove(hi)
    p = lib.co(lo)
    q = np.zeros_like(p)
    w = np.zeros(len(p))
    for i, (c, r, *_) in enumerate(pods):
        dd = np.linalg.norm(p - c, axis=1)
        a = np.exp(-(np.maximum(dd - r, 0) / (.25 * r)) ** 2)
        q += (p - c) * (a * (.16 if i % 2 else .10))[:, None]
        w += a
    q /= np.maximum(w, 1)[:, None]
    q[:, 2] += .02 * H * smooth(0, H, p[:, 2])
    lo.shape_key_add(name="Basis")
    lo.shape_key_add(name="pulse").data.foreach_set("co", (p + q).astype(np.float32).ravel())
    lib.track(lo.data.shape_keys, "pulse", {'key_blocks["pulse"].value': lambda t: np.sin(np.clip(t / 1.1, 0, 1) * np.pi / 2) ** 2 * np.exp(-np.maximum(t - 1.1, 0) / .9) * smooth(4.0, 3.2, t)}, 4.0)
    root = lib.empty("growth_infected_" + k)
    lo.parent = root
    lib.empty("light", tuple(map(float, pods[0][0] + [0, 0, pods[0][1] * 1.6])), root)
    lib.export("growth_infected_" + k)


for k in [a for a in lib.args() if a in SIZES] or SIZES:
    build(k)
