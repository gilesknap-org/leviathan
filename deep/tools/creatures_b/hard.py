"""Machined shapes: chamfered extrusions, lathed solids, hoses, and masks for lettering."""
import os
import numpy as np
import sdf
from sdf import F, V
from build import Part, loft


def place(P, c, R):
    return np.asarray(P, F) @ np.asarray(R, F).T + V(c)


def offset(poly, d):
    """Move every edge of a counter-clockwise polygon inwards by d."""
    p = np.asarray(poly, np.float64)
    a, b = np.roll(p, 1, 0), np.roll(p, -1, 0)
    e0, e1 = p - a, b - p
    e0 /= np.linalg.norm(e0, axis=1, keepdims=True)
    e1 /= np.linalg.norm(e1, axis=1, keepdims=True)
    n0, n1 = np.stack([-e0[:, 1], e0[:, 0]], 1), np.stack([-e1[:, 1], e1[:, 0]], 1)
    m = n0 + n1
    m /= np.maximum((m * n0).sum(1, keepdims=True), 0.35)
    return p + m * d


def extrude(poly, z0, z1, c, R, mat, bone, bevel=.012, back=True, **kw):
    """Polygon in local x,y pushed along local z. The front cap keeps x,y as its uv, for decals."""
    p = np.asarray(poly, np.float64)
    area = 0.5 * np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1])
    if area < 0:
        p = p[::-1]
    n = len(p)
    q = offset(p, bevel)
    rings = [np.c_[q, np.full(n, z0)], np.c_[p, np.full(n, z0 + bevel)], np.c_[p, np.full(n, z1 - bevel)], np.c_[q, np.full(n, z1)]]
    v = list(np.vstack(rings))
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(p, -1, 0) - p, axis=1))])
    h = [0, bevel * 1.4, bevel * 1.4 + (z1 - z0 - 2 * bevel), (z1 - z0) + bevel * .8]
    f, uv = [], []
    for r in range(3):
        for i in range(n):
            j = (i + 1) % n
            f.append((r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i))
            uv.append(((per[i] + 100, h[r]), (per[i + 1] + 100, h[r]), (per[i + 1] + 100, h[r + 1]), (per[i] + 100, h[r + 1])))
    for ring, flip, off in ((3, False, 0), (0, True, 50)):
        if flip and not back:
            continue
        cen = q.mean(0)
        k = len(v)
        v.append(np.array([*cen, z1 if ring == 3 else z0]))
        for i in range(n):
            j = (i + 1) % n
            a, b = ring * n + i, ring * n + j
            pa, pb = q[i] + [off, 0], q[j] + [off, 0]
            cc = cen + [off, 0]
            f.append((b, a, k, -1) if flip else (a, b, k, -1))
            uv.append((pb, pa, cc, cc) if flip else (pa, pb, cc, cc))
    kw.setdefault('hard', True)
    hard = kw.pop('hard')
    P = Part(place(v, c, R), f, uv, np.zeros((len(v), 2)), mat, bone, **kw)
    P.hard = hard
    P.poly = p
    return P


def box(size, c, R, mat, bone, bevel=.012, **kw):
    x, y, z = [s / 2 for s in size]
    return extrude([(-x, -y), (x, -y), (x, y), (-x, y)], -z, z, c, np.eye(3) if R is None else R, mat, bone, bevel=min(bevel, min(x, y, z) * .6), **kw)


def lathe(prof, c, R, mat, bone, k=16, **kw):
    """Profile of (radius, height) pairs turned round local z."""
    a = np.arange(k) / k * 2 * np.pi
    rings = [np.c_[np.cos(a) * r, np.sin(a) * r, np.full(k, h)] for r, h in prof]
    P = loft([place(r, c, R) for r in rings], mat, bone, **kw)
    P.hard = True
    return P


def rod(a, b, r, mat, bone, k=10, bevel=.15, **kw):
    a, b = V(a), V(b)
    L = float(np.linalg.norm(b - a))
    e = r * bevel
    R = sdf.look(b - a, (0.13, .21, 1) if abs(sdf.unit(b - a)[2]) < .9 else (0, 1, 0))
    R = np.stack([R[:, 0], -R[:, 2], R[:, 1]], 1)       # local z along the rod
    return lathe([(r - e, 0), (r, e), (r, L - e), (r - e, L)], a, R, mat, bone, k=k, **kw)


def hose(pts, r, mat, bone, n=10, k=7, **kw):
    p = sdf.crom(pts, n)
    t, s, m = sdf.frames(p, (.3, .2, 1))
    a = np.arange(k) / k * 2 * np.pi
    rings = [(p[i] + (np.outer(np.cos(a), s[i]) + np.outer(np.sin(a), m[i])) * r)[::-1] for i in range(n + 1)]
    return loft(rings, mat, bone, cap0=False, cap1=False, **kw)


def bent(outline, nu, nv, fn, th, mat, bone, mat2=None, **kw):
    """Curved armour: outline(u, v) in -1..1 gives local (x, y); fn(x, y) lifts it to 3d. Closed rim."""
    from build import sheet
    G = np.zeros((nu, nv, 3), F)
    T = np.full((nu, nv), th, F)
    for i, u in enumerate(np.linspace(-1, 1, nu)):
        for j, v in enumerate(np.linspace(-1, 1, nv)):
            G[i, j] = fn(*outline(u, v))
    T[[0, -1]] = 0
    T[:, [0, -1]] = 0
    return sheet(G, T, mat, bone, mat2=mat2, **kw)


# --- lettering ------------------------------------------------------------------------

def text_mask(text, h=256, stencil=True, font=None):
    """Bitmap of a line of text, 1 inside; returns (mask, aspect). Row 0 is the bottom."""
    import bpy
    from build import raster
    c = bpy.data.curves.new('t', 'FONT')
    c.body = text
    c.space_character = 1.12
    o = bpy.data.objects.new('t', c)
    bpy.context.collection.objects.link(o)
    dg = bpy.context.evaluated_depsgraph_get()
    me = o.evaluated_get(dg).to_mesh()
    me.calc_loop_triangles()
    v = np.array([x.co[:2] for x in me.vertices])
    t = np.array([x.vertices[:] for x in me.loop_triangles])
    lo, hi = v.min(0), v.max(0)
    asp = float((hi[0] - lo[0]) / (hi[1] - lo[1]))
    w = int(h * asp)
    size = max(w, h)
    uv = (v - lo) / max(hi[0] - lo[0], hi[1] - lo[1])
    tri, _ = raster(uv[t], size)
    m = (tri.reshape(size, size)[:h, :w] >= 0).astype(F)
    bpy.data.objects.remove(o)
    # thicken, then cut stencil bridges
    for _ in range(max(1, h // 64)):
        m = np.maximum.reduce([m, np.roll(m, 1, 0), np.roll(m, -1, 0), np.roll(m, 1, 1), np.roll(m, -1, 1)])
    if stencil:
        m[int(h * .47):int(h * .53)] *= 0
    return m, asp


def stamp(mask, uv, centre, height, asp, angle=0, k=0):
    """Sample a mask laid on a face at `centre` with the given letter height."""
    a = np.radians(angle)
    d = uv - np.array(centre, F)
    x = d[:, 0] * np.cos(a) + d[:, 1] * np.sin(a)
    y = -d[:, 0] * np.sin(a) + d[:, 1] * np.cos(a)
    h, w = mask.shape
    u = (x / (height * asp) + .5) * w
    r = (y / height + .5) * h
    ok = (u >= 0) & (u < w) & (r >= 0) & (r < h)
    out = np.zeros(len(uv), F)
    out[ok] = mask[r[ok].astype(int), u[ok].astype(int)]
    return out
