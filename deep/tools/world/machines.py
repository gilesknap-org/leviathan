"""The bench's pillar drill and the pump stripped for parts, in the frame, size and place of the artist's (kit.json, their boxes)."""
import math

import numpy as np

import fittings as F
from fittings import BARE, CONCRETE, RUST, STEEL, TEAL, bolt, sheet, wave
from smalls import rounded, spanner, turned
from solids import Mesh, euler, fillet, normals, yaw_matrix
from stores import BRASS, GREY

GREEN, IRON, INSIDE = "paint_green", GREY, "steel_dark"
X, Y = euler(z=-90), None      # a turned body lying along x; standing up


def ring(hu, hv, r, n=5):
    """A rounded oblong about the origin, (4n, 2)."""
    r = min(r, hu, hv); out = []
    for k, (a, b) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        t = np.linspace(0, math.pi / 2, n) + k * math.pi / 2
        out.append(np.stack([a * (hu - r) + r * np.cos(t), b * (hv - r) + r * np.sin(t)], 1))
    return np.vstack(out)


def skin(m, mat, rings, wear=.1, grime=.15, runs=1.0, caps=True, rim=.7):
    """A casting: closed rings of points one after another, shaded round, its ends closed. rim: how bare the arris of an end is."""
    p = np.asarray(rings, float); k, n = p.shape[:2]
    a = np.arange(k - 1)[:, None] * n; j = np.arange(n); q = (j + 1) % n
    i = np.vstack([np.stack([a + j, a + n + j, a + n + q], -1).reshape(-1, 3), np.stack([a + j, a + n + q, a + q], -1).reshape(-1, 3)])
    v = p.reshape(-1, 3); nn = normals(v, i); mid = np.repeat(p.mean(1), n, 0)
    if (nn * (v - mid)).sum() < 0:
        i, nn = i[:, ::-1], -nn
    w = np.broadcast_to(np.asarray(wear, float).reshape(-1, 1) if np.ndim(wear) else wear, (k, n)).copy()
    if caps:
        w[0] = np.maximum(w[0], rim); w[-1] = np.maximum(w[-1], rim)
    m.add(mat, v, nn, i, w.ravel(), grime, 0, runs)
    if caps:
        for e, o in ((0, 1), (-1, -2)):
            c = p[e].mean(0); out = c - p[o].mean(0)
            v = np.vstack([p[e], c + (p[e] - c) * .9, c]); t = np.vstack([np.stack([j, j + n, q + n], 1), np.stack([j, q + n, q], 1), np.stack([j + n, 0 * j + 2 * n, q + n], 1)])
            u = np.cross(p[e][n // 4] - c, p[e][0] - c); u = u / np.linalg.norm(u) * np.sign(u @ out)
            u = np.broadcast_to(u, v.shape)
            m.add(mat, v, u, F.face(v, u, t), np.r_[np.full(n, rim), np.zeros(n + 1)], grime, 0, runs)
    return m


def loft(rows, axis="y"):
    """Rings from rows of (along, u, v, half u, half v, corner). axis x: u is z, v is y. y: u is x, v is z. z: u is x, v is y."""
    out = []
    for t, cu, cv, hu, hv, r in rows:
        q = ring(hu, hv, r) + (cu, cv); f = np.full(len(q), t)
        out.append(np.stack({"x": (f, q[:, 1], q[:, 0]), "y": (q[:, 0], f, q[:, 1]), "z": (q[:, 0], q[:, 1], f)}[axis], 1))
    return out


def eased(rows, e=.006):
    """The first and last row pulled in over the last few millimetres, so that an end has a rounded arris."""
    a, b = rows[0], rows[-1]; s = 1 if b[0] > a[0] else -1
    small = lambda r, t, k: (t, r[1], r[2], r[3] - e * k, r[4] - e * k, max(r[5] - e * k, .001))
    return [small(a, a[0], 1), small(a, a[0] + s * e * .3, .3), (a[0] + s * e, *a[1:]), *rows[1:-1], (b[0] - s * e, *b[1:]), small(b, b[0] - s * e * .3, .3), small(b, b[0], 1)]


def drill():
    """A pillar drill, foot at the origin, front at -z: cast foot, table and head, belt guard, a motor behind, three-armed feed."""
    m = Mesh()
    # Foot: a casting with a planed top, two slots, the socket of the pillar
    skin(m, GREEN, loft(eased([(0, 0, -.03, .120, .170, .030), (.020, 0, -.03, .120, .170, .030), (.034, 0, -.03, .110, .160, .026)], .005)), wear=[.8, .8, .6, .35, .5, .8, .8], grime=.35)
    m.span(STEEL, (-.085, .034, -.175), (.085, .037, -.005), bevel=.001, wear=.9, grime=.3)
    for x in (-.045, .045):
        F.plain(m, "rubber", (x - .006, .0365, -.165), (x + .006, .0376, -.02), 0, .9)
    turned(m, GREEN, rounded([(.052, .030), (.052, .040), (.042, .052), (.040, .088), (.029, .090)], .004), (0, 0, .055), wear=.45, grime=.3)
    for x in (-.098, .098):
        for z in (-.175, .115):
            m.merge(bolted(.011), (x, .034, z))
    turned(m, STEEL, [(.0265, .03), (.0265, .72)], (0, 0, .055), seg=20, wear=.6, grime=.25)
    # Table on its clamp
    turned(m, GREEN, rounded([(.043, .180), (.043, .250), (.028, .251)], .004), (0, 0, .055), wear=.5); turned(m, GREEN, rounded([(.028, .179), (.043, .180), (.043, .190)], .002), (0, 0, .055), wear=.5)
    skin(m, GREEN, loft([(.030, 0, .212, .026, .022, .010), (-.01, 0, .213, .021, .016, .008), (-.045, 0, .216, .030, .012, .008)], "z"), wear=.25, grime=.3, caps=False)
    turned(m, GREEN, rounded([(0, .204), (.045, .204), (.060, .214), (.097, .216), (.100, .220), (.100, .230), (.097, .233)], .003), (0, 0, -.060), wear=[.2], seg=32, grime=.25)
    turned(m, STEEL, rounded([(.097, .2325), (.095, .2345), (.040, .2345), (.012, .2345), (.010, .228), (0, .228)], .0012), (0, 0, -.060), wear=.9, grime=.35, seg=32)
    m.rod(STEEL, (.040, .215, .060), (.078, .222, .072), .005, 8, wear=.8); m.merge(ball(.010), (.082, .223, .073))
    # Head: broad over the pillar, drawn in to the nose that carries the spindle
    skin(m, GREEN, loft(eased([(.098, 0, .620, .062, .080, .024), (.045, 0, .620, .070, .085, .028), (-.02, 0, .618, .066, .083, .028), (-.075, 0, .612, .058, .080, .030), (-.130, 0, .606, .056, .080, .038), (-.172, 0, .604, .050, .072, .040)], .008), "z"), wear=.06, grime=.2, rim=.8)
    turned(m, GREEN, rounded([(.041, .470), (.041, .545)], .004), (0, 0, -.100), wear=.5); turned(m, GREEN, rounded([(.030, .470), (.041, .470), (.041, .480)], .003), (0, 0, -.100), wear=.8)
    # Quill, chuck, bit, the depth rod beside them
    turned(m, STEEL, rounded([(.0, .418), (.021, .418), (.0225, .424), (.0225, .475)], .002), (0, 0, -.100), wear=.8, seg=24)
    turned(m, STEEL, rounded([(0, .330), (.007, .330), (.017, .352), (.019, .362), (.019, .384), (.0175, .388), (.019, .392), (.019, .408), (.013, .420)], .0018), (0, 0, -.100), wear=.75, grime=.35, seg=24)
    m.rod(STEEL, (0, .238, -.100), (0, .335, -.100), .0042, 8, wear=.9); m.rod(STEEL, (.048, .440, -.110), (.048, .600, -.110), .0045, 8, wear=.8); m.box(STEEL, (.060, .010, .016), (.026, .450, -.106), bevel=.002, wear=.8)
    for y in (.480, .496):
        turned(m, BRASS, rounded([(.009, y), (.009, y + .008)], .001), (.048, 0, -.110), seg=12, wear=.5)
    # Belt guard: pressed steel over both pulleys, a hinge and a catch
    def guard(y, o):
        t = np.linspace(-math.pi / 2, math.pi / 2, 12)
        back, nose = np.stack([(.083 - o) * np.cos(t + math.pi / 2), .112 + (.083 - o) * np.sin(t + math.pi / 2)], 1), np.stack([(.070 - o) * np.cos(t - math.pi / 2), -.105 + (.070 - o) * np.sin(t - math.pi / 2)], 1)
        q = np.vstack([back, nose]); return np.stack([q[:, 0], np.full(len(q), y), q[:, 1]], 1)
    skin(m, GREEN, [guard(.703, .002), guard(.705, 0), guard(.712, 0), guard(.713, .003), guard(.748, .003), guard(.756, .006), guard(.761, .013), guard(.7625, .024)], wear=[.7, .8, .5, .1, .1, .5, .5, .1], grime=.2, rim=.1)
    m.box(BARE, (.006, .030, .022), (-.0815, .712, -.02), bevel=.001, wear=.7); m.rod(BARE, (.080, .714, .02), (.080, .714, .09), .005, 8, wear=.6)
    # The motor hangs behind the pillar, ribbed
    turned(m, IRON, rounded([(0, .470), (.034, .470), (.047, .480), (.049, .492), (.049, .690), (.044, .702), (0, .702)], .003), (0, 0, .146), wear=.12, grime=.35, seg=28)
    for k in range(14):
        a = 2 * math.pi * (k + .5) / 14
        m.box(IRON, (.0035, .165, .008), (.050 * math.cos(a), .590, .146 + .050 * math.sin(a)), yaw_matrix(-math.degrees(a) + 90), bevel=.0008, wear=.5, grime=.35)
    # Feed: hub, three arms, black balls
    m.merge(turned(Mesh(), STEEL, rounded([(0, 0), (.022, 0), (.022, .014), (.015, .020), (.015, .034), (0, .034)], .002), seg=20, wear=.7), (-.056, .600, -.02), euler(z=90))
    for k in range(3):
        t = math.radians(120 * k + 20); a, b = np.array([-.084, .600, -.02]), np.array([-.130, .600 + .130 * math.sin(t), -.02 - .130 * math.cos(t)])
        m.rod(STEEL, a, b, .0055, 8, wear=.8); m.merge(ball(.0165), b)
    # Switch, plate
    m.box(INSIDE, (.074, .044, .012), (0, .612, -.174), bevel=.003, wear=.5)
    for x, mat, r in ((-.018, "paint_red", .012), (.018, "line_green", .010)):
        m.merge(turned(Mesh(), mat, rounded([(r, 0), (r, .008), (0, .010)], .002), seg=16, wear=.3), (x, .612, -.180), euler(x=-90))
    m.box(BRASS, (.0016, .030, .062), (.0668, .640, -.045), bevel=.0004, wear=.4, grime=.3)
    m.tube("rubber", fillet([(.03, .50, .165), (.05, .40, .175), (.07, .10, .16), (.10, .004, .12)], .06, 4), .0045, 6)
    return m


def ball(r):
    a = np.linspace(-math.pi / 2, math.pi / 2, 9)
    return turned(Mesh(), "rubber", [(max(0, r * math.cos(q)), r * math.sin(q)) for q in a], seg=14)


def bolted(r, mat=BARE, stud=0.0):
    """A nut on its washer, up along y; stud: how far the thread stands out of it."""
    m = Mesh(); turned(m, mat, rounded([(r * 1.35, 0), (r * 1.35, r * .22), (0, r * .22)], r * .08, 2), seg=14, wear=.5, grime=.4)
    b = Mesh(); bolt(b, 0, 0, 0, r, mat); m.merge(b, (0, r * .2, 0), euler(x=90))
    if stud:
        m.rod(mat, (0, 0, 0), (0, stud, 0), r * .55, 8, wear=.5, grime=.5)
    return m


def workbench():
    """Only the drill: the bench itself is the artist's (adopt_scans.gd STAYS)."""
    return Mesh().merge(drill(), (-.72, .92, .12))


def half_casing(upper=False):
    """Half of the pump's ring casing about the x axis, open side up, the split at y = 0. Painted outside, iron inside, thick at the joint."""
    m = Mesh(); t = np.radians(np.linspace(180, 360, 29)); s = .97
    f = np.radians(np.linspace(-90, 90, 13))
    prof = lambda a, b: np.r_[[(-a, b)], np.stack([a * np.sin(f), .40 + a * np.cos(f)], 1), [(a, b)]]
    def shell(p, mat, face, **kw):
        T, K = np.meshgrid(t, np.arange(len(p)), indexing="ij")
        v = np.stack([p[K, 0], p[K, 1] * np.sin(T), p[K, 1] * np.cos(T)], -1)
        c = np.stack([0 * T, .40 * np.sin(T), .40 * np.cos(T)], -1).reshape(-1, 3); g = Mesh(); sheet(g, mat, v, **kw)
        for q, items in g.parts.items():
            for a, n, col, uv, i in items:
                if ((a - c) * n).sum() * face < 0:
                    n, i = -n, i[:, ::-1]
                m.parts.setdefault(q, []).append((a, n, col, uv, i))
    foul = np.clip(.25 + .4 * wave(np.degrees(t)[:, None] / 60 * np.ones(15), np.arange(15)[None] / 6 * np.ones((29, 1)), 77, 1.0, 3), 0, 1)
    shell(prof(.240 * s, .19), TEAL, 1, wear=.10 + .25 * (foul > .45), grime=.15 + .3 * foul)
    shell(prof(.208 * s, .19), "mat_rust", -1, wear=.1, grime=.35)
    # The joint: a machined flange all round, its studs still standing
    for z in (-1, 1):
        for y0, y1, mat, g in ((-.050, -.004, TEAL, 0), (-.004, 0, BARE, .001)):
            m.span(mat, (-.300 + g, y0, min(z * .180, z * (.735 - g))), (.300 - g, y1, max(z * .180, z * (.735 - g))), bevel=.004 if mat == TEAL else .001, wear=.6, grime=.35)
        F.plain(m, "rubber", (-.200, -.001, min(z * .200, z * .600)), (.200, .0012, max(z * .200, z * .600)), 0, .9)
        for x in (-.255, 0, .255):
            for q in ((.700,) if x == 0 else (.250, .480, .700)):
                m.merge(bolted(.018, BARE if upper else STEEL, 0 if upper else .075), (x, -.052 if upper else 0, z * q), euler(x=180) if upper else None)
    # Seats of the shaft in the two end walls
    for x in (-1, 1):
        a = np.radians(np.linspace(180, 360, 17)); rr = np.array([.075, .20]); A, R = np.meshgrid(a, rr, indexing="ij")
        for d, o in ((.236, x), (.200, -x)):
            sheet(m, TEAL if o == x else "mat_rust", np.stack([0 * A + x * d, R * np.sin(A), R * np.cos(A)], -1), wear=.2, grime=.3, out=(o, 0, 0))
        A, D = np.meshgrid(a, np.array([.200, .300]), indexing="ij")
        for r, o in ((.075, 1), (.120, -1)):
            g = Mesh(); sheet(g, BARE if o > 0 else TEAL, np.stack([x * D, r * np.sin(A), r * np.cos(A)], -1), wear=.6, grime=.3, out=(0, o, 0)); m.merge(g)
        A, R = np.meshgrid(a, np.array([.075, .120]), indexing="ij"); sheet(m, BARE, np.stack([0 * A + x * .300, R * np.sin(A), R * np.cos(A)], -1), wear=.6, grime=.3, out=(x, 0, 0))
        for z in (-1, 1):
            m.span(BARE, (min(x * .238, x * .30), -.006, min(z * .075, z * .120)), (max(x * .238, x * .30), 0, max(z * .075, z * .120)), bevel=.001, wear=.7)
    return m


def flange(m, x, r, bore, t=.045, n=8, studs=False, mat=IRON):
    """A pipe flange across x, a raised face and its ring of nuts."""
    g = Mesh(); turned(g, mat, rounded([(bore, 0), (r, 0), (r, t), (bore, t)], .005), seg=36, wear=[.3], grime=.3)
    turned(g, BARE, rounded([(bore, t - .001), (bore + .045, t + .004), (bore, t + .005)], .001, 2), seg=36, wear=.7, grime=.3)
    for k in range(n):
        a = 2 * math.pi * (k + .5) / n
        if k != 5:
            g.merge(bolted(.017, BARE if k != 2 else RUST), ((r - .036) * math.cos(a), t, (r - .036) * math.sin(a)))
    return m.merge(g, (x, 0, 0), euler(z=90))


def motor():
    """Cast iron, 1.1 m long about the x axis, its far bell off and the windings showing. The origin is its middle."""
    m = Mesh(); rng = np.random.default_rng(31)
    lie = lambda mat, p, **kw: m.merge(turned(Mesh(), mat, p, seg=48, **kw), rot=X)
    # Barrel between two turned spigots; a thread of rust where the bell meets it
    lie(IRON, rounded([(.425, -.440), (.446, -.435), (.446, -.395), (.428, -.390), (.428, .470), (.452, .475), (.452, .550), (.405, .550)], .004), wear=.18, grime=.35)
    lie(RUST, [(.436, -.4460), (.4475, -.4440), (.4475, -.4380), (.436, -.4365)], wear=.1, grime=.4)
    for k in range(44):
        a = 2 * math.pi * (k + .5) / 44; s, c = math.sin(a), math.cos(a)
        if s < -.80 or (s > .93):
            continue
        l0, l1 = -.385, .465
        if k in (9, 27):         # knocked off when it was lifted out
            l1 = rng.uniform(.1, .3)
        v = [(x, r, w) for x in (l0, l1) for r, w in ((.424, .0065), (.482, .0036), (.485, 0), (.482, -.0036), (.424, -.0065))]
        p = np.array(v).reshape(2, 5, 3); p = np.stack([p[..., 0], p[..., 1] * s + p[..., 2] * c, p[..., 1] * c - p[..., 2] * s], -1)
        sheet(m, IRON, p, wear=np.array([[0, .35, .75, .35, 0]]) * np.ones((2, 1)), grime=np.array([[.85, .15, .05, .15, .85]]) * np.ones((2, 1)), out=(0, s, c))
        for x, o in ((0, -1), (1, 1)):
            e = p[x]; n = np.broadcast_to((o, 0, 0), e.shape).astype(float); i = np.array([(0, 1, 4), (1, 3, 4), (1, 2, 3)]); m.add(IRON, e, n, F.face(e, n, i), .6, .3)
    # The near bell: dished, ribbed, a cap over the bearing
    lie(IRON, rounded([(.446, -.4460), (.440, -.492), (.400, -.512), (.200, -.530), (.150, -.545), (.140, -.590), (.120, -.598), (.052, -.600)][::-1], .012, 4), wear=.10, grime=.3)
    for k in range(6):
        a = 60 * k + 30; g = Mesh(); g.prism(IRON, [(.14, -.520), (.42, -.490), (.41, -.516), (.15, -.560)], .016, wear=.6)
        m.merge(Mesh().merge(g, rot=euler(z=-90)), rot=euler(x=a))
    for k in range(6):
        a = math.radians(60 * k); g = Mesh().merge(bolted(.017, BARE if k != 4 else RUST), rot=euler(z=90)); m.merge(g, (-.5035, .405 * math.sin(a), .405 * math.cos(a)))
    lie(STEEL, rounded([(.038, -.80), (.0455, -.795), (.0455, -.55)], .003), wear=.8, grime=.3)
    # The open end: the bore, a pack of thin plates, coils bound with tape, some hacked out for the copper
    lie(INSIDE, [(.405, .550), (.402, .30)], wear=.3, grime=.6)
    lie(BARE, [(.402, .300), (.258, .300), (.256, .296), (.256, -.30)], wear=.3, grime=.6)
    lie("rubber", [(.256, -.05), (0, -.05)], wear=0, grime=.9)
    for k in range(24):
        a = 2 * math.pi * k / 24; b = a + 2 * math.pi * 3 / 24; at = lambda x, r, q: (x, r * math.sin(q), r * math.cos(q))
        if k in (4, 5, 11):     # cut
            for j in range(3):
                m.tube("copper", fillet([at(.28, .290 + .018 * j, a), at(.36, .292 + .018 * j, a), at(.36 + rng.uniform(.03, .10), .27 + .03 * j + rng.uniform(-.04, .04), a + rng.uniform(-.12, .12))], .02, 3), .0045, 6, wear=.6, grime=.2)
            continue
        m.tube("leather", fillet([at(.27, .285, a), at(.385, .290, a + .02), at(.440, .325, (a + b) / 2), at(.385, .362, b - .02), at(.27, .366, b)], .030, 4), .0205, 8, grime=.25 + .3 * rng.random(), wear=.25, squash=1.0, bump=.06, seed=k)
    for r in (.300, .362):
        q = np.linspace(0, 2 * math.pi, 41)[:-1]; m.tube("fabric_white", [(.392 + .004 * math.sin(9 * e), r * math.sin(e), r * math.cos(e)) for e in q], .006, 6, closed=True, grime=.6)
    # Lifting eye, connection box with its lid off
    m.box(IRON, (.16, .035, .12), (-.05, .440, 0), bevel=.008, wear=.6); q = np.linspace(0, 2 * math.pi, 21)[:-1]; m.tube(BARE, [(-.05 + .000 * e, .478 + .024 * math.sin(e), .026 * math.cos(e)) for e in q], .0085, 8, closed=True, wear=.7)
    b = Mesh(); F.slab(b, IRON, .24, .17, 0, .012, .018, .004)
    for w in ((.24, .012, 0, .079), (.24, .012, 0, -.079), (.012, .15, .114, 0), (.012, .15, -.114, 0)):
        b.box(IRON, (w[0], .070, w[1]), (w[2], .042, w[3]), bevel=.003, wear=.7, grime=.3)
    F.plain(b, "rubber", (-.105, .010, -.070), (.105, .014, .070), 0, .8)
    for x in (-.05, 0, .05):
        b.merge(bolted(.009, BRASS, .035), (x, .014, .02)); b.tube("cable_red" if x == 0 else "rubber", fillet([(x, .03, .02), (x * 1.3, .055, -.02), (x * 1.5, .085, -.05 - .04 * abs(x) * 10)], .02, 3), .006, 6)
    m.merge(b, (.18, .300, -.360), euler(x=-50))
    return m


def foot(m, x, w, z, y0, y1, top, mat, seat=.02):
    """A cast foot standing on the bed: broad below, drawn in, bolted down on both sides."""
    skin(m, mat, loft(eased([(y0, x, 0, w, z, .02), (y0 + .035, x, 0, w, z, .02), (y0 + .05, x, 0, w * .72, z * .86, .02), (y1 - .04, x, 0, w * .62, top, .02), (y1, x, 0, w * .7, top, .02)], .005)), wear=[.7, .7, .5, .4, .2, .05, .1, .4, .4], grime=.35)
    for s in (-1, 1):
        for q in ((-1, 1) if w > .1 else (0,)):
            m.merge(bolted(.018, BARE, .05), (x + q * w * .78, y0 + .036, s * z * .925))


def impeller():
    """Bronze, lying on its back, vanes up."""
    m = Mesh(); turned(m, BRASS, rounded([(0, 0), (.33, 0), (.335, .022), (.20, .045), (.10, .085), (.075, .170), (.045, .172), (.043, .10), (0, .10)], .005), seg=40, wear=[.35], grime=.45)
    for k in range(6):
        r = np.linspace(.085, .325, 9); a = k * math.pi / 3 + 1.9 * (r - .085) / .24 * .75; low = np.interp(r, [.08, .10, .20, .335], [.10, .08, .043, .018]); high = np.interp(r, [.08, .2, .33], [.165, .150, .095])
        def side(o):
            t = a + o * .006 / r; return np.stack([np.stack([r * np.cos(t), y, r * np.sin(t)], 1) for y in (low, high)], 1)
        c, d = side(1), side(-1); n = np.array([-math.sin(a[4]), 0, math.cos(a[4])])
        sheet(m, BRASS, c, wear=[[.1, .6]] * np.ones((9, 1)), grime=.45, out=n); sheet(m, BRASS, d, wear=[[.1, .6]] * np.ones((9, 1)), grime=.45, out=-n); sheet(m, BRASS, np.stack([c[:, 1], d[:, 1]], 1), wear=.9, grime=.2, out=(0, 1, 0))
        sheet(m, BRASS, np.stack([c[-1], d[-1]], 1), wear=.9, grime=.2, out=(math.cos(a[-1]), 0, math.sin(a[-1])))
    return m


def stripped():
    m = Mesh(); cy = .85
    # A concrete bed, two channels grouted down on it
    F.slab(m, CONCRETE, 3.3, 1.35, 0, .2, .03, .014, pos=(.1, 0), wear=.4, grime=.25, under=False)
    for s in (-1, 1):
        z = s * .45
        m.span(IRON, (-1.35, .320, z - .08), (1.65, .340, z + .08), bevel=.003, wear=.6, grime=.35); m.span(IRON, (-1.35, .200, z - .08), (1.65, .216, z + .08), bevel=.003, wear=.5, grime=.6)
        m.span(IRON, (-1.348, .210, z - s * .068 - .007), (1.648, .328, z - s * .068 + .007), bevel=.001, wear=.2, grime=.5)
        for x in (-1.2, -.1, .95):
            m.merge(bolted(.020, BARE, .045), (x, .216, z + s * .045))
    m.merge(motor(), (1.05, cy, 0))
    for x in (.72, 1.42):
        foot(m, x, .11, .52, .340, .50, .33, IRON)
    # Bearing on its pedestal, shaft, half of a coupling
    foot(m, .02, .09, .50, .340, .72, .11, TEAL)
    b = Mesh(); turned(b, TEAL, rounded([(.055, -.10), (.105, -.10), (.110, -.06), (.135, -.055), (.135, .055), (.110, .06), (.105, .10), (.055, .10)], .006), seg=32, wear=[.25], grime=.25); m.merge(b, (.02, cy, 0), X)
    for z in (-.155, .155):
        m.box(TEAL, (.10, .06, .07), (.02, cy, z), bevel=.01, wear=.6, grime=.3); m.merge(bolted(.016, BARE, .03), (.02, cy + .03, z))
    turned(m, BRASS, rounded([(.012, 0), (.012, .02), (.020, .022), (.020, .045), (0, .048)], .002), (.02, cy + .133, 0), seg=14, wear=.4)
    s = Mesh(); turned(s, STEEL, rounded([(0, -.60), (.036, -.598), (.040, -.59), (.040, -.12), (.046, -.115), (.046, .135), (0, .135)], .003), seg=24, wear=.7, grime=.3); m.merge(s, (0, cy, 0), X)
    c = Mesh(); turned(c, IRON, rounded([(.046, .125), (.075, .125), (.080, .165), (.150, .170), (.150, .205), (.046, .206)], .005), seg=32, wear=[.4], grime=.3); m.merge(c, (0, cy, 0), X)
    for k in range(6):
        a = math.pi * k / 3; m.merge(turned(Mesh(), "rubber", [(.017, 0), (.017, .03), (0, .031)], seg=12), (.205, cy + .118 * math.sin(a), .118 * math.cos(a)), X)
    # The casing's lower half on its foot
    m.merge(half_casing(), (-.62, cy, 0)); foot(m, -.62, .20, .46, .340, .42, .30, TEAL)
    # Suction: a short pipe on a leg of its own, a flange at each end
    p = Mesh(); turned(p, IRON, [(.205, -1.70), (.205, -1.08)], seg=36, wear=.15, grime=.4); turned(p, RUST, [(.178, -1.08), (.178, -1.735)], seg=36, wear=.1, grime=.55); m.merge(p, (0, cy, 0), X)
    f = Mesh(); flange(f, -1.692, .33, .178); flange(f, -1.125, .30, .178, .040); m.merge(f, (0, cy, 0))
    skin(m, IRON, loft(eased([(.200, -1.42, 0, .10, .20, .02), (.230, -1.42, 0, .10, .20, .02), (.250, -1.42, 0, .05, .16, .02), (.665, -1.42, 0, .05, .14, .02)], .005)), wear=.2, grime=.4)
    # The upper half, set down on its joint; the impeller on two courses of baulks
    m.merge(half_casing(True), (-.36, .004, -1.20), yaw_matrix(80) @ euler(x=180))
    for x in (-1.66, -1.24):
        m.box("wood_dark", (.11, .115, .62), (x, .0575, -.955), yaw_matrix(4 if x < -1.5 else -3), bevel=.006, wear=.5, grime=.4)
    for z in (-1.12, -.79):
        m.box("wood", (.60, .10, .10), (-1.45, .165, z), yaw_matrix(3 if z < -1 else -5), bevel=.006, wear=.5, grime=.35)
    m.merge(impeller(), (-1.45, .216, -.955), yaw_matrix(20))
    # Nuts nobody put in a tin, a spanner, a rag
    rng = np.random.default_rng(8)
    for x, z in ((.5, -.95), (.62, -1.05), (.45, -1.12), (.43, -.83), (.56, -.90)):
        b = Mesh(); bolt(b, 0, 0, 0, .024, BARE); m.merge(b, (x, 0, z), euler(x=90))
    spanner(m, (.78, 0, -1.0), 55, .34, y=.006)
    g = np.meshgrid(np.linspace(-.24, .24, 15), np.linspace(-.15, .15, 11), indexing="ij"); h = np.clip(.012 + .022 * wave(g[0], g[1], 5, .30, 3) * np.clip(1.2 - np.hypot(g[0] / .24, g[1] / .15), 0, 1), .002, .05)
    r = Mesh(); sheet(r, "fabric_white", np.stack([g[0] + .02 * wave(g[1], g[0], 6, .4, 2), h, g[1] + .02 * wave(g[0], g[1], 7, .4, 2)], -1), grime=.75, out=(0, 1, 0)); m.merge(r, (1.30, 0, -.86), yaw_matrix(14))
    # Number plate on the casing's foot, blank for the spare
    m.span(IRON, (-.87, .341, -.669), (-.37, .500, -.44), bevel=.006, wear=.5, grime=.3); m.span(BRASS, (-.855, .380, -.6707), (-.385, .460, -.660), bevel=.0006, wear=.3, grime=.3)     # Pump Four's lettered card stays the artist's (adopt_scans.gd STAYS)
    return m


PIECES = {"workbench": workbench, "pump_spare_dismantled": stripped, "pump_four_dismantled": stripped}
