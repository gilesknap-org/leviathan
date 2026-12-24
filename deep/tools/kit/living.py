"""Helpers for things that grew: folded sheets, wandering veins, coiled shells."""
from mathutils import noise

import sdf  # noqa: F401
from fittings import *
from kitlib import asset
from kit_rooms import WALL

HEALTHY, SICK, SKIN, CARTILAGE, GLOW = "mat_flesh_healthy", "mat_flesh_infected", "mat_membrane", "mat_cartilage", "mat_thread_glow"
TAU = math.tau


def n3(x, y, z, seed=0):
    return noise.noise(V(x + seed * 7.3, y + seed * 3.1, z - seed * 1.7))


def grid(p, f, nx, ny, mat, uv=None, w=1.0, h=1.0, wrap=False, flip=False, keep=None):
    """Sheet from f(s, r) -> point, s and r in 0..1. uv(s, r, point) or its real size w x h in metres. keep(point) drops faces."""
    vs = [V(*f(i / nx, j / ny)) for j in range(ny + 1) for i in range(nx + 1)]
    if wrap:  # last column is the first one again, bit for bit
        for j in range(ny + 1):
            vs[j * (nx + 1) + nx] = vs[j * (nx + 1)].copy()
    uvs = [uv(i / nx, j / ny, vs[j * (nx + 1) + i]) if uv else (i / nx * w / 2, j / ny * h / 2) for j in range(ny + 1) for i in range(nx + 1)]
    fs = []
    for j in range(ny):
        for i in range(nx):
            q = j * (nx + 1) + i
            c = (q, q + 1, q + nx + 2, q + nx + 1)
            if keep and not keep((vs[c[0]] + vs[c[2]]) / 2):
                continue
            fs.append(c[::-1] if flip else c)
    used = sorted({i for c in fs for i in c})
    ids = {i: k for k, i in enumerate(used)}
    # unused corners would leave loose points; collapsed quads become triangles
    out, uo = [], []
    for c in fs:
        k = [i for n, i in enumerate(c) if (vs[i] - vs[c[n - 1]]).length > 1e-5]
        if len(k) > 2:
            out.append(tuple(ids[i] for i in k)), uo.append([uvs[i] for i in k])
    p.mesh([vs[i] for i in used], out, mat, uo, 0)
    return vs


def bead(p, c, r, mat=GLOW, long=1.0):
    """Eight triangles of light."""
    x, y, z = c
    vs = [(x, y, z + r * long), (x + r, y, z), (x, y + r, z), (x - r, y, z), (x, y - r, z), (x, y, z - r * long)]
    p.mesh(vs, [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 1), (5, 2, 1), (5, 3, 2), (5, 4, 3), (5, 1, 4)], mat, [(a - x + .1, c_ - z + .06) for a, _, c_ in vs], 0)


def coil(p, c, r, m=None, mat=BONE, turns=2.0, n=15, seg=6):
    """Coiled shell, mouth outward."""
    with p.at(c, m):
        pts, rad = [], []
        for i in range(n + 1):
            t = i / n
            k = math.exp(-.85 * (1 - t) * turns)
            a = TAU * turns * t
            pts.append((math.cos(a) * k * r * .7, math.sin(a) * k * r * .7, r * .7 * (1 - k))), rad.append(k)
        p.tube(pts, r * .42, mat, seg, radii=rad, wear=.2)


def cone(p, c, r, h, m, mat=BONE, hole=0.0, seg=8, seed=0):
    """Limpet, or barnacle if it has a hole."""
    with p.at(c, m):
        pts = [[(math.cos(TAU * i / seg) * r * (1 + .16 * (i % 2)), math.sin(TAU * i / seg) * r * (1 + .16 * (i % 2)), -.12 * h) for i in range(seg)]]
        top = V(r * .18, 0, h)
        vs = [V(*q) for q in pts[0]]
        if hole:
            vs += [V(math.cos(TAU * i / seg) * r * hole, math.sin(TAU * i / seg) * r * hole, h) for i in range(seg)] + [V(0, 0, h * .4)]
            fs = [(i, (i + 1) % seg, seg + (i + 1) % seg, seg + i) for i in range(seg)] + [(seg + i, seg + (i + 1) % seg, 2 * seg) for i in range(seg)]
        else:
            vs += [top]
            fs = [(i, (i + 1) % seg, seg) for i in range(seg)]
        uv = [(math.atan2(v.y, v.x) * r * .5 + seed * .13, v.length * .9) for v in vs]
        p.mesh(vs, fs, mat, uv, .15)


def scab(p, c, r, mat, seed, h=.05, n=8, m=None):
    """Irregular crust plate, domed, with a broken edge. 3 n triangles."""
    g = [r * (1 + .45 * n3(math.cos(TAU * i / n) * 1.3, math.sin(TAU * i / n) * 1.3, 0, seed)) * (1.12 if i % 2 else .94) for i in range(n)]
    with p.at(c, m):
        vs = [(math.cos(TAU * i / n) * k, math.sin(TAU * i / n) * k, -h * .6) for i, k in enumerate(g)]
        vs += [(math.cos(TAU * i / n + .1) * k * .78, math.sin(TAU * i / n + .1) * k * .78, h * (.8 + .5 * n3(i, seed, 0))) for i, k in enumerate(g)] + [(r * .1, 0, h * 1.15)]
        fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)] + [(n + i, n + (i + 1) % n, 2 * n) for i in range(n)]
        p.mesh(vs, fs, mat, [(x * .5 + seed * .17, y * .5 + seed * .31) for x, y, _ in vs], 0)
