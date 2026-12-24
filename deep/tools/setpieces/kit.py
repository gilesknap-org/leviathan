"""Hard-surface kit: collects simple solids, each with its own paint, into one
mesh, and the weathering shader that turns the paints into a baked texture."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from lib import G, TAU

# name: colour, roughness, metal, wear (chipped edges), rust, special
# special: 0 none, 1 wood, 2 rope/fabric weave, 3 chart, 4 dial, 5 radar, 6 lamp, 7 hull plate, 8 chequer plate,
# 9 corrugated sheet, 10 dark window, 11 lit window (panes from du, dv)
PAINT = {
    "red_lead": ((.20, .035, .022), .75, 0, .5, .75, 7),
    "hull": ((.018, .060, .066), .5, 0, .8, .6, 7),
    "white": ((.60, .58, .50), .5, 0, .75, .5, 0),
    "deck": ((.085, .10, .095), .8, 0, .6, .7, 8),
    "steel": ((.20, .195, .185), .45, 1, .4, .45, 0),
    "bright": ((.45, .44, .42), .3, 1, .2, .15, 0),
    "rust": ((.12, .05, .024), .9, 0, .2, 1, 0),
    "orange": ((.52, .13, .018), .5, 0, .85, .55, 0),
    "yellow": ((.55, .34, .03), .5, 0, .85, .5, 0),
    "rubber": ((.016, .016, .017), .85, 0, .0, .0, 0),
    "black": ((.022, .022, .024), .5, 0, .35, .1, 0),
    "wood": ((.16, .072, .030), .55, 0, .25, 0, 1),
    "planks": ((.23, .16, .095), .8, 0, .25, 0, 1),
    "rope": ((.34, .26, .15), .95, 0, 0, 0, 2),
    "canvas": ((.13, .14, .085), .95, 0, 0, 0, 2),
    "oilskin": ((.55, .29, .02), .45, 0, 0, 0, 0),
    "brass": ((.52, .33, .10), .35, 1, .1, .08, 0),
    "vinyl": ((.15, .030, .022), .5, 0, .3, 0, 0),
    "enamel": ((.62, .60, .50), .3, 0, .5, .3, 0),
    "mint": ((.24, .33, .275), .5, 0, .55, .28, 0),
    "cream": ((.50, .44, .32), .5, 0, .5, .25, 0),
    "paper": ((.62, .54, .38), .9, 0, 0, 0, 3),
    "page": ((.62, .57, .45), .9, 0, 0, 0, 0),
    "dial": ((.5, .46, .34), .35, 0, 0, 0, 4),
    "radar": ((.004, .02, .012), .15, 0, 0, 0, 5),
    "lamp": ((.9, .72, .42), .3, 0, 0, 0, 6),
    "red": ((.42, .02, .015), .45, 0, .6, .3, 0),
    "letter": ((.72, .70, .62), .6, 0, .7, .45, 0),
    "concrete": ((.23, .22, .20), .95, 0, .1, .15, 0),
    "brick": ((.20, .085, .055), .9, 0, .1, .1, 0),
    "slate": ((.05, .055, .062), .7, 0, .1, .1, 0),
    "corrugated": ((.16, .19, .175), .6, 0, .6, .95, 9),
    "corr_red": ((.24, .055, .035), .65, 0, .6, .8, 9),
    "window": ((.012, .016, .018), .12, 0, 0, 0, 10),
    "window_lit": ((.35, .22, .10), .25, 0, 0, 0, 11),
    "render_white": ((.52, .50, .44), .85, 0, .1, .35, 0),
    "clot": ((.20, .022, .006), .22, 0, 0, .0, 0),
    "dark": ((.006, .006, .007), .9, 0, 0, 0, 0),
}


def T(x=0, y=0, z=0, rx=0, ry=0, rz=0):
    """Matrix from metres and degrees."""
    return Matrix.Translation((x, y, z)) @ Euler([math.radians(a) for a in (rx, ry, rz)]).to_matrix().to_4x4()


class Kit:
    def __init__(self):
        self.v, self.f, self.p, self.uv, self.n = [], [], [], [], 0
        self.m = [Matrix()]

    # transform stack
    def push(self, m):
        self.m.append(self.m[-1] @ m)
        return self

    def pop(self):
        self.m.pop()

    def __enter__(self):
        return self

    def __exit__(self, *a):
        self.pop()

    def add(self, v, f, paint, duv=None):
        v = np.asarray(v, float).reshape(-1, 3)
        m = np.array(self.m[-1])
        self.v.append(v @ m[:3, :3].T + m[:3, 3])
        self.f += [[i + self.n for i in q] for q in f]
        self.p += [paint] * len(v)
        self.uv.append(np.zeros((len(v), 2)) if duv is None else np.asarray(duv, float))
        self.n += len(v)

    def box(self, sx, sy, sz, x=0, y=0, z=0, paint="steel", c=0.0, rx=0, ry=0, rz=0, taper=1.0):
        """Centred box. c chamfers all edges. taper scales the top."""
        h = np.array([sx, sy, sz]) / 2
        with self.push(T(x, y, z, rx, ry, rz)):
            if c <= 0:
                v = np.array([[a, b, d] for d in (-1, 1) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) * h
                v[4:, :2] *= taper
                self.add(v, [[3, 2, 1, 0], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]], paint)
                return
            c = min(c, *(h * .95))
            v, idx = [], {}
            for sx_ in (-1, 1):
                for sy_ in (-1, 1):
                    for sz_ in (-1, 1):
                        s = np.array([sx_, sy_, sz_])
                        for a in range(3):
                            q = h - c
                            q = q.copy()
                            q[a] = h[a]
                            idx[(sx_, sy_, sz_, a)] = len(v)
                            p = q * s
                            if sz_ > 0:
                                p[:2] *= taper
                            v.append(p)
            f = []
            for a in range(3):
                b, d = (a + 1) % 3, (a + 2) % 3
                for s in (-1, 1):
                    q = []
                    for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                        k = [0, 0, 0]
                        k[a], k[b], k[d] = s, u, w
                        q.append(idx[(*k, a)])
                    f.append(q if s > 0 else q[::-1])
            for a in range(3):          # edges along axis a
                b, d = (a + 1) % 3, (a + 2) % 3
                for u in (-1, 1):
                    for w in (-1, 1):
                        k0, k1 = [0, 0, 0], [0, 0, 0]
                        k0[a], k1[a] = -1, 1
                        k0[b] = k1[b] = u
                        k0[d] = k1[d] = w
                        q = [idx[(*k0, b)], idx[(*k1, b)], idx[(*k1, d)], idx[(*k0, d)]]
                        f.append(q if u * w < 0 else q[::-1])
            for sx_ in (-1, 1):
                for sy_ in (-1, 1):
                    for sz_ in (-1, 1):
                        q = [idx[(sx_, sy_, sz_, a)] for a in range(3)]
                        f.append(q if sx_ * sy_ * sz_ > 0 else q[::-1])
            self.add(v, f, paint)

    def pad(self, sx, sy, sz, x=0, y=0, z=0, paint="vinyl", nu=16, nv=9, rx=0, ry=0, rz=0, e=.38):
        """Upholstery: a superellipsoid."""
        a, b = np.linspace(0, TAU, nu, endpoint=False), np.linspace(-TAU / 4, TAU / 4, nv)
        A, B = np.meshgrid(a, b, indexing="ij")

        def p(t):
            return np.sign(t) * np.abs(t) ** e
        P = np.stack([p(np.cos(B)) * p(np.cos(A)) * sx / 2, p(np.cos(B)) * p(np.sin(A)) * sy / 2, p(np.sin(B)) * sz / 2], -1)
        with self.push(T(x, y, z, rx, ry, rz)):
            self.grid(P, paint, wrap_u=True)

    def lathe(self, prof, x=0, y=0, z=0, paint="steel", sides=16, rx=0, ry=0, rz=0, cap=True, sweep=TAU):
        """prof: [(radius, height)...] around local Z, bottom to top for outward faces."""
        full = abs(sweep - TAU) < 1e-6
        n = sides if full else sides + 1
        a = np.linspace(0, sweep, n, endpoint=not full)
        prof = np.asarray(prof, float)
        v = np.stack([np.outer(prof[:, 0], np.cos(a)), np.outer(prof[:, 0], np.sin(a)),
                      np.repeat(prof[:, 1:2], n, 1)], -1).reshape(-1, 3)
        f = [list(q) for q in lib.grid_faces(len(prof), n, wrap_v=full, flip=True)]
        if cap and full:
            if prof[0, 0] > 1e-4:
                f.append(list(range(n))[::-1])
            if prof[-1, 0] > 1e-4:
                f.append(list(range((len(prof) - 1) * n, len(prof) * n)))
        with self.push(T(x, y, z, rx, ry, rz)):
            self.add(v, f, paint)

    def cyl(self, r, h, x=0, y=0, z=0, paint="steel", sides=12, axis="z", r2=None, c=0.0):
        """Cylinder centred on the point."""
        r2 = r if r2 is None else r2
        pr = [(r, -h / 2), (r2, h / 2)] if not c else [(r - c, -h / 2), (r, -h / 2 + c), (r2, h / 2 - c), (r2 - c, h / 2)]
        rx, ry = {"z": (0, 0), "y": (-90, 0), "x": (0, 90)}[axis]
        self.lathe(pr, x, y, z, paint, sides, rx, ry)

    def ring(self, R, r, x=0, y=0, z=0, paint="rubber", sides=20, sec=8, axis="z", flat=1.0):
        rx, ry = {"z": (0, 0), "y": (-90, 0), "x": (0, 90)}[axis]
        a, b = np.linspace(0, TAU, sides, endpoint=False), np.linspace(0, TAU, sec, endpoint=False)
        A, B = np.meshgrid(a, b, indexing="ij")
        q = R + r * np.cos(B)
        v = np.stack([q * np.cos(A), q * np.sin(A), r * flat * np.sin(B)], -1).reshape(-1, 3)
        with self.push(T(x, y, z, rx, ry)):
            self.add(v, lib.grid_faces(sides, sec, True, True).tolist(), paint)

    def tube(self, pts, r, paint="steel", sides=6, n=None, caps=True):
        """Tube through points; n resamples as a smooth spline."""
        p = np.asarray(pts, float)
        if n:
            p = lib.spline(p, n)
        rr = np.broadcast_to(r, len(p)).astype(float)
        t, nn, b = lib.frames(p)
        a = np.linspace(0, TAU, sides, endpoint=False)[None]
        v = (p[:, None] + rr[:, None, None] * (np.cos(a)[..., None] * nn[:, None]
                                               + np.sin(a)[..., None] * b[:, None])).reshape(-1, 3)
        f = [list(q) for q in lib.grid_faces(len(p), sides, wrap_v=True, flip=True)]
        if caps:
            f.append(list(range(sides))[::-1])
            f.append(list(range((len(p) - 1) * sides, len(p) * sides)))
        self.add(v, f, paint)

    def disc(self, r, x=0, y=0, z=0, paint="dial", sides=20, rx=0, ry=0, rz=0):
        """Flat disc facing local +Z carrying dial coordinates."""
        a = np.linspace(0, TAU, sides, endpoint=False)
        v = np.vstack([[0, 0, 0], np.stack([r * np.cos(a), r * np.sin(a), 0 * a], 1)])
        with self.push(T(x, y, z, rx, ry, rz)):
            self.add(v, [[0, i + 1, (i + 1) % sides + 1] for i in range(sides)], paint, v[:, :2] / r)

    def pane(self, w, h, x, y, z, rz=0, nx=2, ny=3, paint="window", tilt=0):
        """Upright glazed panel facing local -Y."""
        with self.push(T(x, y, z, tilt, 0, rz)):
            self.add([(-w / 2, 0, -h / 2), (w / 2, 0, -h / 2), (w / 2, 0, h / 2), (-w / 2, 0, h / 2)], [[0, 1, 2, 3]], paint,
                     [(0, 0), (nx, 0), (nx, ny), (0, ny)])

    STROKES = {"H": [((0, 0), (0, 1)), ((.6, 0), (.6, 1)), ((0, .5), (.6, .5))], "A": [((0, 0), (.32, 1)), ((.32, 1), (.64, 0)), ((.12, .32), (.52, .32))],
               "L": [((0, 0), (0, 1)), ((0, 0), (.5, 0))], "D": [((0, 0), (0, 1)), ((0, 1), (.38, .92)), ((.38, .92), (.58, .6)), ((.58, .6), (.58, .4)), ((.58, .4), (.38, .08)), ((.38, .08), (0, 0))],
               "E": [((0, 0), (0, 1)), ((0, 1), (.52, 1)), ((0, .52), (.42, .52)), ((0, 0), (.52, 0))], "N": [((0, 0), (0, 1)), ((0, 1), (.6, 0)), ((.6, 0), (.6, 1))],
               "P": [((0, 0), (0, 1)), ((0, 1), (.5, .95)), ((.5, .95), (.5, .55)), ((.5, .55), (0, .5))], "9": [((.5, .55), (.05, .5)), ((.05, .5), (.05, .95)), ((.05, .95), (.5, .95)), ((.5, .95), (.5, .1)), ((.5, .1), (.1, 0))]}

    def text(self, s, size, x=0, y=0, z=0, rx=0, ry=0, rz=0, paint="letter", w=.17, d=.02):
        """Raised block letters in the local XZ plane, facing -Y, centred."""
        W = sum(max(max(a[0], b[0]) for a, b in self.STROKES[c]) + .34 if c != " " else .5 for c in s) - .34
        u = -W / 2
        with self.push(T(x, y, z, rx, ry, rz)):
            for c in s:
                if c == " ":
                    u += .5
                    continue
                for i, (a, b) in enumerate(self.STROKES[c]):
                    a, b = np.array(a, float), np.array(b, float)
                    L = np.linalg.norm(b - a) + w
                    m = (a + b) / 2
                    self.box(L * size, d * (1 + .1 * i), w * size, (u + m[0]) * size, 0, (m[1] - .5) * size, paint,
                             ry=-math.degrees(math.atan2(b[1] - a[1], b[0] - a[0])))
                u += max(max(a[0], b[0]) for a, b in self.STROKES[c]) + .34

    def grid(self, P, paint, flip=False, wrap_u=False, wrap_v=False, duv=None):
        """P: (nu, nv, 3)."""
        nu, nv = P.shape[:2]
        self.add(P.reshape(-1, 3), lib.grid_faces(nu, nv, wrap_u, wrap_v, flip).tolist(), paint, duv)

    def wall(self, c, holes, out, inn, th=.06, inner=None):
        """Wall from corners c = [bl, br, tr, tl] seen from outside, with rectangular
        holes (u0, v0, u1, v1) in 0..1. Outside faces go here, inside ones to kit inner."""
        c = np.asarray(c, float)
        nrm = lib.norm(np.cross(c[1] - c[0], c[3] - c[0]))
        us = sorted({0, 1, *[h[0] for h in holes], *[h[2] for h in holes]})
        vs = sorted({0, 1, *[h[1] for h in holes], *[h[3] for h in holes]})

        def P(u, v, d=0.0):
            return (c[0] * (1 - u) + c[1] * u) * (1 - v) + (c[3] * (1 - u) + c[2] * u) * v - nrm * d
        inner = inner or self
        for a, b in zip(us, us[1:]):
            for e, g in zip(vs, vs[1:]):
                m = ((a + b) / 2, (e + g) / 2)
                if any(h[0] < m[0] < h[2] and h[1] < m[1] < h[3] for h in holes):
                    continue
                self.add([P(a, e), P(b, e), P(b, g), P(a, g)], [[0, 1, 2, 3]], out)
                inner.add([P(a, e, th), P(b, e, th), P(b, g, th), P(a, g, th)], [[3, 2, 1, 0]], inn)
        for a, e, b, g in holes:
            q = [(a, e), (b, e), (b, g), (a, g)]
            for i in range(4):
                s, t = q[i], q[(i + 1) % 4]
                self.add([P(*s), P(*t), P(*t, th), P(*s, th)], [[0, 1, 2, 3]], out)
        return P

    def frame(self, corners, w=.05, d=.02, rad=.08, paint="black", seg=4):
        """Rounded rectangular window frame lying on corners [bl, br, tr, tl]."""
        c = np.asarray(corners, float)
        X, Y = c[1] - c[0], c[3] - c[0]
        W, H = np.linalg.norm(X), np.linalg.norm(Y)
        X, Y = X / W, Y / H
        N = np.cross(X, Y)

        def loop(g, r):
            out = []
            for cx, cy, a0 in ((W - r + g, r - g, -90), (W - r + g, H - r + g, 0), (r - g, H - r + g, 90), (r - g, r - g, 180)):
                for a in np.radians(np.linspace(a0, a0 + 90, seg + 1)):
                    out.append((cx + r * math.cos(a), cy + r * math.sin(a)))
            return np.array(out)
        inn, outl = loop(-.012, rad), loop(w, rad + .02)
        rows = [(outl, 0), (outl, d), (inn, d), (inn, -.03)]
        P = np.stack([c[0] + q[:, :1] * X + q[:, 1:] * Y + N * z for q, z in rows])
        self.grid(P, paint, wrap_v=True, flip=True)

    def build(self, name, matrix=None, origin=None, sharp=38):
        """Make the object. Geometry is given in world space when origin is set."""
        v = np.vstack(self.v)
        ob = lib.mesh(name, v, self.f)
        names = sorted(set(self.p))
        idx = np.array([names.index(p) for p in self.p])
        tab = [PAINT[n] for n in names]
        lib.put(ob, "base", np.array([t[0] for t in tab])[idx])
        for k, key in enumerate(("rough", "metal", "wear", "rust", "kind"), 1):
            lib.put(ob, key, np.array([float(t[k]) for t in tab])[idx])
        uv = np.vstack(self.uv)
        lib.put(ob, "du", uv[:, 0])
        lib.put(ob, "dv", uv[:, 1])
        lib.select(ob)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(sharp))
        if origin is not None:
            lib.pivot(ob, origin)
        if matrix is not None:
            ob.matrix_world = matrix
        return ob


def weathered(name, grime=1.0, chip=.03, texel=1.0, salt=0.0):
    """The uber shader for kit meshes."""
    g = G(name)
    base = g.attr("base", True)
    rough, metal, wear, rust, kind = [g.attr(a) for a in ("rough", "metal", "wear", "rust", "kind")]
    x, y, z = g.xyz()

    def is_(k):
        return (kind - k).abs().step(.5, .4)
    n1, n2 = g.noise(1.3 * texel, 6, .6), g.noise(9 * texel, 5, .65)
    fine = g.noise(70 * texel, 3, .6)
    ao = g.ao(.35, 8)
    edge = g.edge(chip, 5)
    # drips: stretched downwards
    drip = g.noise(6 * texel, 5, .7, v=g.scale(g.pos(), (1, 1, .12)))
    chips = ((edge * 1.1 + n2 * .9 + n1 * .5) * wear).step(.72, .8) * (1 - metal)
    rusty = ((drip * .7 + n2 * .35 + (1 - ao) * .75 + edge * .35) * (rust * .8 + .2)).step(.44, .66)
    # wood grain, weave, chart, dials
    wood = g.noise(3, 6, .7, 1.2, v=g.scale(g.pos(), (6, .55, 6)))
    weave = g.wave(38, .8, 2, "DIAGONAL")
    c = g.mix(base, (0, 0, 0), (n1 - .35) * .35 + (1 - n2) * .16)
    c = g.mix(c, g.mix(base, (.5, .5, .5), .35), (fine * n2).step(.24, .5) * .35)
    c = g.mix(c, g.mix(base, (.012, .006, .004), .75), wood.step(.42, .68) * is_(1))
    c = g.mix(c, (.02, .016, .01), weave.step(.65, 1) * .7 * is_(2))
    steel = g.mix((.10, .095, .09), (.24, .23, .22), n2)
    c = g.mix(c, steel, chips * .85)
    rc = g.mix((.055, .018, .008), (.23, .075, .02), g.noise(14 * texel, 5, .7))
    c = g.mix(c, rc, rusty)
    dirt = ((1 - ao) * 1.25 + (n1 - .5) * .5).clamp() * grime
    c = g.mix(c, (.018, .015, .011), dirt.step(.1, 1) * .8)
    if salt:
        c = g.mix(c, (.45, .45, .42), (drip.step(.55, .75) * g.up().step(.4, -.1) * salt) * .4)
    # chart: depth contours over parchment, land in ochre
    cn = g.noise(5.2, 3, .5, v=g.scale(g.pos(), (1, 1, 0)))
    lines = ((cn * 26).frac() - .5).abs().step(.42, .48)
    chart = g.mix((.60, .53, .37), (.50, .37, .19), cn.step(.60, .605))
    chart = g.mix(chart, (.10, .13, .20), lines * cn.step(.60, .595) * .75)
    gridl = (((x * 9).frac() - .5).abs().step(.475, .49)).max(((y * 9).frac() - .5).abs().step(.475, .49))
    chart = g.mix(chart, (.25, .12, .10), gridl * .5)
    chart = g.mix(chart, (.16, .09, .04), (n2 - .35).step(.15, .4) * .5)
    c = g.mix(c, chart, is_(3))
    # dial: ticks, needle
    du, dv = g.attr("du"), g.attr("dv")
    r = (du * du + dv * dv) ** .5
    ang = g.math("ARCTAN2", dv, du)
    tick = (ang * 18 / 1).sin().step(.55, .8) * r.step(.66, .7) * r.step(.92, .88) * ang.max(ang * -1).step(0, .01)
    needle = (ang - 2.1).abs().step(.10, .05) * r.step(.72, .7)
    hub = r.step(.13, .11)
    dial = g.mix((.50, .45, .31), (.015, .013, .012), (tick.max(needle).max(hub)))
    c = g.mix(c, dial, is_(4))
    sweep = (((ang - .8) / TAU).frac() ** 4)
    ringl = ((r * 4).frac() - .5).abs().step(.46, .49) * .35
    blip = g.voro(23).step(.22, .1) * (r - .55).abs().step(.12, .02)
    scope = (sweep * .5 + ringl + blip + .05) * r.step(1.0, .93)
    # corrugations run up the wall; panes have bars
    corr = is_(9) * ((x + y) * TAU / .32).sin()
    c = g.mix(c, (0, 0, 0), corr.step(.2, -1) * .3 * is_(9))
    lit = is_(11)
    bars = ((du.frac() - .5).abs().step(.42, .455)).max((dv.frac() - .5).abs().step(.44, .47))
    c = g.mix(c, (.10, .10, .09), bars * is_(10).max(lit))
    # height
    seam = ((y / 1.55 + .3).frac() - .5).abs().step(.492, .4985).max(((z / .72 + .55).frac() - .5).abs().step(.488, .498))
    frames = ((y * TAU / .62).sin() * (z * TAU / .72).sin()) * .5
    k7, k8 = is_(7), is_(8)
    ch = ((x + y) * 11).frac() - .5
    chq = ((ch.abs().step(.16, .10)) * ((x - y) * 11).frac().step(.2, .3)
           ).max((((x - y) * 11 + .5).frac() - .5).abs().step(.16, .10) * ((x + y) * 11 + .5).frac().step(.2, .3) * 0)
    g.bump(k7 * (frames * 1.0 + n1 * 1.2), .02, bevel=min(.012, chip * .5))
    g.bump(seam * k7 + chq * k8 * .5, .004)
    g.bump(corr, .05)
    g.bump((1 - chips) * .5 + rusty * (n2 + fine) * .9 + fine * .12, .0025)
    g.bump(is_(1) * wood * .6 + is_(2) * weave * 1.6, .003)
    g.color = c
    rr = rough + (n2 - .5) * .22 + rusty * .35 + chips * (.45 - rough) + dirt.step(.2, 1) * .2
    glass = is_(4).max(is_(5)).max(is_(10) * (1 - bars))
    g.rough = g.math("MAXIMUM", rr * (1 - glass) + glass * .12, .08)
    g.metal = (metal * (1 - rusty)).max(chips * .85 * (1 - rusty)) * (1 - glass)
    e = g.mix((0, 0, 0), g.mix((0, 0, 0), (.10, 1.0, .45), scope), is_(5))
    e = g.mix(e, g.mix((0, 0, 0), g.mix((0, 0, 0), dial, .16), is_(4)), is_(4))
    e = g.mix(e, (1.0, .62, .26), is_(6))
    e = g.mix(e, g.mix((1.0, .50, .16), (0, 0, 0), bars.max((n1 - .3) * .8)), lit)
    g.emit = e
    g.ao_dist = .6
    g.finish()
    return g
