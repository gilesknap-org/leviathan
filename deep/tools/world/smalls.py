"""What lies on tables and floors: toolbox, mug, bottle, helmet, a coil of cable, gas bottle. Size, foot and place of the pieces they stand in for."""
import math

import numpy as np

import fittings as F
from fittings import BARE, STEEL, bolt, plain, sheet, wave
from solids import Mesh, euler, fillet, look_basis, smooth_path, yaw_matrix

RED, BRASS = "mat_steel_painted_red", "mat_brass"


def turned(m, mat, profile, pos=(0, 0, 0), rot=None, seg=28, wear=0.0, grime=.1, wobble=0.0, seed=1):
    """A smooth turned body: the profile as a curve, shaded round, not as stacked cones."""
    p = np.array(profile, float); a = np.linspace(0, 2 * math.pi, seg + 1); A, K = np.meshgrid(a, np.arange(len(p)), indexing="ij")
    r = p[K, 0] * (1 + wobble * np.sin(A * 2 + seed)); v = np.stack([r * np.cos(A), p[K, 1], r * np.sin(A)], -1).reshape(-1, 3); k = len(p)
    g = (np.arange(seg)[:, None] * k + np.arange(k - 1)).ravel(); i = np.vstack([np.stack([g, g + 1, g + k + 1], 1), np.stack([g, g + k + 1, g + k], 1)])
    f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]]); i = i[np.linalg.norm(f, axis=1) > 1e-12]
    n = F.normals(v, i).reshape(seg + 1, k, 3); n[0] = n[-1] = n[0] + n[-1]
    for e in (0, k - 1):
        if p[e, 0] < 1e-6:
            n[:, e] = n[:, e].sum(0)
    n = n.reshape(-1, 3); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    # Outward: the profile runs up its outside
    d = np.gradient(p, axis=0); want = np.stack([d[K, 1] * np.cos(A), -d[K, 0], d[K, 1] * np.sin(A)], -1).reshape(-1, 3)
    if (n * want).sum() < 0:
        n, i = -n, i[:, ::-1]
    fl = lambda q: np.broadcast_to(np.asarray(q, float), (seg + 1, k)).ravel()
    return m._place(mat, v, n, i, pos, rot, fl(wear), fl(grime))


def rounded(points, r=.004, steps=4):
    """A profile with its corners taken off. points: (radius, height)."""
    return [(max(x, 0), y) for x, y, _ in fillet([(x, y, 0) for x, y in points], r, steps)]


def mug():
    m = Mesh()
    turned(m, "ceramic", rounded([(0, .004), (.027, .004), (.028, 0), (.0335, .002), (.0355, .012), (.0355, .082), (.0345, .085), (.0322, .083), (.0318, .055)], .003), grime=.16, wobble=.006)
    turned(m, "food", [(.0318, .055), (.031, .0545), (.02, .0542), (0, .0542)], seg=24)
    a = np.linspace(-.12, math.pi + .12, 11)
    m.tube("ceramic", [(.0372 + .0178 * math.sin(q), .046 + .0245 * math.cos(q), 0) for q in a], [.0050, .0044, .0040, .0044, .0050], 8, squash=1.5, grime=.2)
    return m


def bottle():
    """Brown glass, a paper label rubbed through, somebody's cork."""
    m = Mesh()
    turned(m, "glass_green", rounded([(0, .006), (.022, .004), (.030, 0), (.0365, .003), (.0368, .160), (.0355, .185), (.017, .222), (.0135, .240), (.0135, .272), (.0165, .274), (.0165, .285), (.0135, .287), (.0115, .286), (.0112, .262)], .010, 5), seg=28)
    turned(m, "wood_dark", [(.0110, .262), (.0112, .284), (.0098, .290), (0, .290)], seg=14, grime=.3)
    a = np.linspace(.3, 5.4, 22); y = np.linspace(.050, .128, 5); A, Y = np.meshgrid(a, y, indexing="ij")
    P = np.stack([.0374 * np.cos(A), Y + .0015 * np.sin(A * 3) * (Y > .1), .0374 * np.sin(A)], -1); N = np.stack([np.cos(A), 0 * A, np.sin(A)], -1).reshape(-1, 3)
    g = (np.arange(21)[:, None] * 5 + np.arange(4)).ravel(); i = np.vstack([np.stack([g, g + 1, g + 6], 1), np.stack([g, g + 6, g + 5], 1)])
    m.add("paper", P.reshape(-1, 3), N, F.face(P.reshape(-1, 3), N, i), 0, np.clip(.3 + .5 * wave(A, Y * 12, 903, 1.2, 3), 0, 1).ravel())
    return m


def helmet():
    """A pressed shell with its three ridges and peak, a lamp on a bracket, the harness inside."""
    m = Mesh(); a = np.linspace(0, 2 * math.pi, 41); t = np.r_[np.linspace(0, .82, 9), .9, .96, 1.0]
    A, T = np.meshgrid(a, t, indexing="ij"); s, c = np.sin(T * math.pi / 2), np.cos(T * math.pi / 2)
    X, Z = .121 * s * np.cos(A), .150 * s * np.sin(A); Y = .030 + .122 * c ** .85
    ridge = sum(h * np.exp(-((X - x) / .010) ** 2) for x, h in ((0, .009), (-.034, .005), (.034, .005))) * np.clip((Y - .06) / .05, 0, 1); Y = Y + ridge
    brim = (T > .95) * 1.0; peak = np.clip(-np.sin(A), 0, 1) ** 2
    out = 1 + brim * np.where(T > .99, .16 + .10 * peak, .03); X, Z = X * out, Z * (1 + (out - 1) * .85); Y = Y - np.where(T > .99, .016 + .006 * peak, 0)
    sheet(m, "paint_yellow", np.stack([X, Y, Z], -1), wear=np.clip(.8 * (T > .99) + .7 * np.clip(ridge / .008, 0, 1), 0, 1), grime=.15 + .3 * np.clip(wave(X * 4, Z * 4, 905, 1, 3), 0, 1), out=(0, 1, 0))
    sheet(m, "steel_dark", np.stack([X * .985, Y - .003, Z * .985], -1)[:, 4:], grime=.8, out=(0, -1, 0))
    edge = np.stack([np.stack([X[:, -1], Y[:, -1], Z[:, -1]], -1), np.stack([X[:, -1] * .985, Y[:, -1] - .003, Z[:, -1] * .985], -1)], 1); sheet(m, "paint_yellow", edge, wear=.8, out=(0, -1, 0))
    m.span("steel_dark", (-.020, .062, -.166), (.020, .112, -.146), bevel=.004, wear=.6); r = euler(x=-84)
    turned(m, "steel_dark", [(.026, 0), (.029, .004), (.029, .020), (.035, .027), (.035, .034), (.030, .034), (.026, .022), (0, .016)], (0, .087, -.158), r, 22, wear=.3); turned(m, "lamp_off", [(.029, .031), (.018, .0335), (0, .034)], (0, .087, -.158), r, 20)
    m.tube("rubber", smooth_path([(.012, .070, -.160), (.05, .085, -.135), (.10, .062, -.06), (.118, .045, .04), (.06, .050, .146)], .03), .0032, 6, grime=.3)
    # Resting on its brim: the lowest point is the peak
    return m


def spanner(m, at, yaw, l, mat=STEEL, y=.004):
    r = yaw_matrix(yaw); p = lambda x, z, h=0: np.array(at, float) + r @ np.array([x, h, z])
    m.box(mat, (.010, .005, l), p(0, 0, y), r, bevel=.0018, wear=.9, grime=.3)
    for s in (-1, 1):
        m.cyl(mat, .013, .006, p(0, s * l / 2, y - .003), seg=12, bevel=.0015, wear=.8, grime=.3); m.box("steel_dark", (.009, .0066, .014), p(.002, s * (l / 2 + .008), y), r @ yaw_matrix(15), bevel=.0004, wear=0, grime=.8)


def toolbox():
    """A cantilever box standing open: the well, a tray either side on its links, tools left in both."""
    m = Mesh()
    # Well
    t = .003
    for s in (-1, 1):
        a, b = sorted((s * .105, s * (.105 - t))); m.span(RED, (-.222, .004, a), (.222, .150, b), bevel=.0012, wear=.8, grime=.2)
        a, b = sorted((s * .222, s * (.222 - t))); m.span(RED, (a, .004, -.105), (b, .185, .105), bevel=.0012, wear=.8, grime=.2); m.span(RED, (a, .180, -.030), (b, .268, .030), bevel=.0012, wear=.8)
        a, b = sorted((s * .1085, s * .100)); m.span(RED, (-.224, .143, a), (.224, .1515, b), bevel=.002, wear=.9, grime=.15)
        for x in (-.15, 0, .15):
            m.span(RED, (x - .012, .02, min(s * .105, s * .1075)), (x + .012, .135, max(s * .105, s * .1075)), bevel=.0010, wear=.6, grime=.25)
    m.span(RED, (-.222, .002, -.105), (.222, .006, .105), bevel=.001, wear=.4, grime=.8); plain(m, "steel_dark", (-.218, .0065, -.101), (.218, .0075, .101), 0, .9)
    for x in (-.205, .205):
        m.span("rubber", (x - .012, 0, -.10), (x + .012, .004, .10), bevel=.001, grime=.4)
    # Trays swung out, on links from the well's ends
    for s in (-1, 1):
        z0, z1 = sorted((s * .110, s * .238)); y0, y1 = .196, .246
        for lo, hi in (((-.216, y0, z0), (.216, y0 + t, z1)), ((-.216, y0, z0), (.216, y1, z0 + t)), ((-.216, y0, z1 - t), (.216, y1, z1)), ((-.216, y0, z0), (-.216 + t, y1, z1)), ((.216 - t, y0, z0), (.216, y1, z1)), ((-.05, y0, z0), (-.05 + t, y1 - .012, z1))):
            m.span(RED, lo, hi, bevel=.0010, wear=.85, grime=.25)
        plain(m, "rubber", (-.211, y0 + t, z0 + .004), (.211, y0 + t + .0015, z1 - .004), 0, .7)
        for e in (-1, 1):
            for q in (0, 1):
                m.beam(STEEL, (e * .2255, .135 + .02 * q, s * (.055 + .035 * q)), (e * .2255, .222, s * (.140 + .060 * q)), (.0035, .014), (1, 0, 0), bevel=.001, wear=.8, grime=.3)
                for p in ((.135 + .02 * q, .055 + .035 * q), (.222, .140 + .060 * q)):
                    m.cyl(STEEL, .0055, .003, (e * .2262, p[0], s * p[1]), euler(z=-90 * e), 10, bevel=.001, wear=.8)
        # In them
        y = y0 + t + .0015; zc = (z0 + z1) / 2
        spanner(m, (.07, y, zc - .025), 84, .16); spanner(m, (.10, y, zc + .010), 95, .13); spanner(m, (.06, y, zc + .036), 88, .11)
        for k in range(3):
            m.rod((RED, "paint_yellow", "wood_dark")[k], (-.200 + .006 * k, y + .011, zc - .038 + .034 * k), (-.120, y + .010, zc - .034 + .034 * k), .0095, 10, wear=.4, grime=.3); m.rod(STEEL, (-.120, y + .009, zc - .034 + .034 * k), (-.060, y + .004, zc - .032 + .034 * k), .0028, 7, wear=.8)
    # In the well: a hammer across the top, a coil of wire, rags
    m.rod("wood", (-.19, .150, -.03), (.11, .158, .045), .011, 10, wear=.3, grime=.4); m.box(STEEL, (.032, .030, .100), (.125, .160, .048), 14, bevel=.006, wear=.9, grime=.2)
    turned(m, STEEL, [(.030, -.024), (.055, -.024), (.056, 0), (.055, .024), (.030, .024)], (-.12, .075, .04), euler(x=74), 20, wear=.4, grime=.4)
    X, Z = np.meshgrid(np.linspace(-.05, .20, 14), np.linspace(-.095, .0, 9), indexing="ij"); sheet(m, "linen", np.stack([X, .105 + .024 * wave(X * 5, Z * 5, 911, .7, 3), Z], -1), grime=.6 + .3 * wave(X * 5, Z * 5, 912, .8, 2), out=(0, 1, 0))
    plain(m, "steel_dark", (-.218, .008, -.101), (.218, .060, .101), 0, 1)
    # Handle: a bar on two arms
    for s in (-1, 1):
        m.tube(STEEL, fillet([(s * .218, .250, 0), (s * .214, .358, 0), (s * .10, .362, 0)], .02, 4), .0065, 8, wear=.7, grime=.2); m.cyl(STEEL, .010, .006, (s * .2215, .250, 0), euler(z=-90 * s), 12, bevel=.0015, wear=.8)
    turned(m, "wood_dark", [(.008, -.09), (.0125, -.086), (.0145, -.04), (.0148, 0), (.0145, .04), (.0125, .086), (.008, .09)], (0, .356, 0), euler(z=90), 16, wear=.4, grime=.3); m.rod(STEEL, (-.11, .360, 0), (.11, .360, 0), .0062, 8, wear=.6)
    return m


def cable_bundle():
    """Mains cable thrown down in a coil, taped twice, both ends free with their plugs."""
    m = Mesh(); rng = np.random.default_rng(920)
    def coil(mat, turns, R, r, y, seed, cx, cz):
        q = np.linspace(0, 2 * math.pi * turns, int(26 * turns) + 1); g = np.random.default_rng(seed); p1, p2 = g.uniform(0, 6, 2)
        rr = R + .028 * np.sin(q * .37 + p1) + .016 * np.sin(q * 1.13 + p2)
        return mat, r, np.stack([cx + rr * np.cos(q), y + r + (q / q[-1]) * r * 1.7 * (turns - 1) + .004 * np.sin(q * 2.3 + p2), cz + rr * .94 * np.sin(q)], 1)
    for mat, r, p in (coil("rubber", 2.6, .255, .0165, 0, 1, 0, 0), coil("cable_red", 1.9, .235, .0125, .066, 2, -.03, .01), coil("rubber", 1.6, .27, .0150, .062, 3, .02, .0), coil("cable_yellow", 1.4, .225, .0105, .108, 4, -.01, .02)):
        m.tube(mat, p, r, 8, grime=.35)
    for a, b, plug in (((.255, .016, .02), [(.30, .016, .16), (.42, .016, .24), (.62, .016, .20), (.74, .016, .33), (.62, .016, .47), (.50, .016, .50)], (-1, 0, .22)), ((-.20, .016, -.15), [(-.34, .016, -.22), (-.42, .016, -.38), (-.30, .016, -.54), (-.10, .016, -.57), (.02, .016, -.555)], (1, 0, .10))):
        p = smooth_path([a, *b], .04); m.tube("rubber", p, .0150, 8, grime=.35)
        d = np.array(plug, float); d /= np.linalg.norm(d); r = look_basis(d); e = np.array(b[-1]) + (0, .010, 0)
        turned(m, "rubber", [(.014, -.012), (.020, .0), (.0235, .030), (.0235, .034)], e, r, 16, grime=.3); turned(m, BRASS, [(.0235, .030), (.026, .032), (.026, .075), (.0235, .078), (.020, .078), (.019, .060), (0, .060)], e, r, 20, wear=.7, grime=.3)
        for k in range(3):
            o = r @ np.array([.009 * math.cos(k * 2.09), .058, .009 * math.sin(k * 2.09)]); m.rod(BRASS, e + o, e + o + d * .014, .0022, 6, wear=.8)
    for q in (.6, 3.4):
        c = np.array([.252 * math.cos(q), .0, .240 * math.sin(q)]); o = np.array([math.cos(q), 0, math.sin(q)]); al = np.linspace(0, 2 * math.pi, 17)[:-1]
        for w in np.linspace(-.02, .02, 5):
            side = np.array([-o[2], 0, o[0]]) * w; m.tube("fabric_white" if q < 1 else "plastic_orange", [c + side + o * .055 * math.cos(x) + np.array([0, .070 + .070 * math.sin(x), 0]) for x in al], .0052, 5, closed=True, squash=.5, grime=.5)
    return m


PIECES = {f.__name__: f for f in (mug, bottle, helmet, toolbox, cable_bundle)}
