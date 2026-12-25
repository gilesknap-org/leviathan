"""Sculpt the salvage-diver glove and sleeve, retopologise, bake, and save .cache/arms.blend.

The glove is a signed distance field (round cones and pads) meshed at 1 mm, then panels, seams, stitches and
folds are pushed into a half-millimetre mesh per vertex.  run: run.sh blender hand.py [-- size]
"""
import os
import sys
import math
import time
import numpy as np
import bpy
import bmesh
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo
import mat
import bake
import rig

A = lambda *a: np.array(a, 'f')
CH = rig.chains()


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0) / k
    return np.minimum(a, b) - h * h * k * .25


def sstep(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cone(P, a, b, ra, rb):
    a, b = A(*a), A(*b)
    ba = b - a
    h = np.clip(((P - a) @ ba) / (ba @ ba), 0, 1)
    return np.linalg.norm(P - a - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)


def ell(P, c, r, R=None):
    q = P - A(*c)
    if R is not None:
        q = q @ np.array(R, 'f')
    r = A(*r)
    k0 = np.linalg.norm(q / r, axis=-1)
    k1 = np.linalg.norm(q / (r * r), axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-9)


WR, WRZ = .0375, .0285  # wrist half extents


def sdf(P):
    d = ell(P, (0, .004, -.002), (WR, .040, WRZ))
    # metacarpals
    for f, z0 in (('index', 0), ('middle', .002), ('ring', .001), ('pinky', -.002)):
        m = CH[f][0][0].translation
        d = smin(d, cone(P, (m.x * .55, .012, z0 - .001), (m.x * .98, m.y - .004, m.z - .0015), .0195, .0152), .012)
    d = smin(d, ell(P, (.022, .040, -.011), (.020, .038, .0165)), .012)     # hypothenar
    d = smin(d, ell(P, (-.024, .040, -.014), (.021, .034, .0185),
                    Matrix.Rotation(math.radians(24), 3, 'Z')), .014)       # thenar
    fing = None
    for f in rig.FINGERS:
        fr, tip, r = CH[f]
        j = [m.translation for m in fr] + [tip]
        e = None
        for i in range(3):
            end = j[i + 1]
            if i == 2:
                end = j[2] + (tip - j[2]) * (1 - .35 * r[3] / (tip - j[2]).length)
            c = cone(P, j[i], end, r[i], r[i + 1])
            e = c if e is None else smin(e, c, .003)
        # knuckle swelling
        e = smin(e, np.linalg.norm(P - A(*j[1]), axis=-1) - r[1] * 1.04, .004)
        fing = e if fing is None else smin(fing, e, .0025)
    d = smin(d, fing, .010)
    fr, tip, r = CH['thumb']
    j = [m.translation for m in fr] + [tip]
    t = smin(cone(P, j[0], j[1], r[0], r[1]), cone(P, j[1], j[2], r[1], r[2]), .004)
    t = smin(t, cone(P, j[2], j[2] + (tip - j[2]) * .84, r[2], r[3]), .004)
    d = smin(d, t, .016)
    # web between thumb and index
    d = smin(d, cone(P, (-.030, .050, -.010), (-.047, .062, -.014), .013, .0075), .014)
    return d


def grad(P, e=5e-4):
    g = np.stack([sdf(P + A(*(e if k == i else 0 for k in range(3)))) - sdf(P - A(*(e if k == i else 0 for k in range(3))))
                  for i in range(3)], -1)
    return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)


def mesh_from_sdf(iso=0., h=.001):
    import openvdb
    lo, hi = np.array([-.115, -.045, -.062]), np.array([.066, .220, .050])
    n = np.ceil((hi - lo) / h).astype(int)
    g = np.empty(tuple(n), 'f')
    y = lo[1] + np.arange(n[1]) * h
    z = lo[2] + np.arange(n[2]) * h
    Y, Z = np.meshgrid(y, z, indexing='ij')
    for i in range(0, n[0], 8):  # slabs keep memory flat
        x = lo[0] + np.arange(i, min(i + 8, n[0])) * h
        P = np.empty((len(x), n[1], n[2], 3), 'f')
        P[..., 0], P[..., 1], P[..., 2] = x[:, None, None], Y, Z
        g[i:i + 8] = sdf(P)
    grid = openvdb.FloatGrid(1.)
    grid.copyFromArray(np.clip(g, -.01, .01))
    v, q = grid.convertToQuads(isovalue=float(iso))
    return (v * h + lo).astype('f'), q


def to_obj(v, f, name):
    me = bpy.data.meshes.new(name)
    me.from_pydata(v.tolist(), [], f.tolist())
    me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), 'b'))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def verts(ob):
    a = np.empty(len(ob.data.vertices) * 3, 'f')
    ob.data.vertices.foreach_get('co', a)
    return a.reshape(-1, 3)


def set_verts(ob, v):
    ob.data.vertices.foreach_set('co', v.astype('f').ravel())
    ob.data.update()


def locate(P):
    """Nearest phalanx coordinates per point: finger index (0-3, 4 thumb, -1 palm), segment, s, phi, radius,
    and the distance to that finger's surface."""
    n = len(P)
    best = np.full(n, 1e9, 'f')
    F, S = np.full(n, -1), np.zeros(n, int)
    s_, phi, rad = np.zeros(n, 'f'), np.zeros(n, 'f'), np.ones(n, 'f') * .01
    for k, f in enumerate(rig.FINGERS + ('thumb',)):
        fr, tip, r = CH[f]
        for i in range(3):
            M = np.array(fr[i].inverted(), 'f')
            q = P @ M[:3, :3].T + M[:3, 3]
            L = ((fr[i + 1].translation if i < 2 else tip) - fr[i].translation).length
            s = q[:, 1] / L
            sc = np.clip(s, 0, 1)
            R = r[i] + (r[i + 1] - r[i]) * sc
            dy = q[:, 1] - sc * L
            d = np.sqrt(q[:, 0] ** 2 + q[:, 2] ** 2 + dy ** 2) - R
            m = d < best
            best[m] = d[m]
            F[m], S[m], s_[m] = k, i, s[m]
            phi[m] = np.arctan2(q[m, 0], q[m, 2])
            rad[m] = R[m]
    return F, S, s_, phi, rad, best


def vnoise(P, s, seed=0):
    """Value noise, -1..1."""
    q = P * s + 100.
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)

    def h(a):
        n = (a[:, 0] * 73856093) ^ (a[:, 1] * 19349663) ^ (a[:, 2] * 83492791) ^ (seed * 2654435)
        n = (n ^ (n >> 13)) * 1274126177 & 0x7fffffff
        return (n % 65536) / 32768. - 1
    out = 0
    for x in (0, 1):
        for y in (0, 1):
            for z in (0, 1):
                w = np.where(x, f[:, 0], 1 - f[:, 0]) * np.where(y, f[:, 1], 1 - f[:, 1]) * np.where(z, f[:, 2], 1 - f[:, 2])
                out = out + w * h(i + np.array([x, y, z]))
    return out


def rrect(u, v, hu, hv, r):
    """Signed distance to a rounded rectangle, negative inside."""
    qu, qv = np.abs(u) - hu + r, np.abs(v) - hv + r
    return np.hypot(np.maximum(qu, 0), np.maximum(qv, 0)) + np.minimum(np.maximum(qu, qv), 0) - r


MM = .001


def seam(dist, along, scale=1.):
    """Groove with a row of stitches to either side. Returns height and thread mask; all in metres."""
    g = -.75 * MM * np.exp(-(dist / (.55 * MM)) ** 2) * scale
    h = np.zeros_like(dist)
    t = np.zeros_like(dist)
    for off in (-1.9 * MM, 1.9 * MM):
        c = np.abs(((along / (3.4 * MM)) % 1) - .5) * 3.4 * MM
        d = rrect(dist - off, c, .42 * MM, 1.15 * MM, .4 * MM)
        k = 1 - sstep(d, -.25 * MM, .2 * MM)
        h += .55 * MM * k * scale
        t = np.maximum(t, k)
        h -= .25 * MM * np.exp(-((dist - off) / (1.1 * MM)) ** 2) * (1 - k) * scale
    return g + h, t


def sculpt(P, Nn):
    """Displacement along the normal and material masks for glove surface points."""
    F, S, s, phi, R, _ = locate(P)
    n = len(P)
    h = np.zeros(n, 'f')
    rub, thr, lea = np.zeros(n, 'f'), np.zeros(n, 'f'), np.zeros(n, 'f')
    fin = F >= 0
    # how much a point belongs to a free finger rather than the palm
    y0 = np.array([CH[f][0][0].translation.y for f in rig.FINGERS] + [.0])
    fy = np.where(F == 4, 1., sstep(P[:, 1] - y0[np.maximum(F, 0)], -.002, .012))
    fy = np.where((F == 4) & (S == 0), sstep(s, .35, .8), fy)
    arc_ = phi * R
    for k, f in enumerate(rig.FINGERS + ('thumb',)):
        fr, tip, r = CH[f]
        for i in range(3):
            m = (F == k) & (S == i)
            if not m.any() or (k == 4 and i == 0):
                continue
            L = ((fr[i + 1].translation if i < 2 else tip) - fr[i].translation).length
            y = s[m] * L
            a = arc_[m]
            top = {0: (.17, .84), 1: (.17, .83), 2: (.16, 1.02)}[i]
            if k == 4 and i == 1:
                top = (.12, .84)
            c, hv = (top[0] + top[1]) / 2 * L, (top[1] - top[0]) / 2 * L
            hu = R[m] * (.98 if i < 2 else .82)
            d = rrect(a, y - c, hu, hv, 3.2 * MM)
            pad = 1 - sstep(d, -1.5 * MM, .15 * MM)
            hh = 2.3 * MM * pad
            # raised rib on the pad and an undercut line round it
            hh += .7 * MM * (1 - sstep(rrect(a, y - c, hu - 3.4 * MM, hv - 3.2 * MM, 1.5 * MM), -.9 * MM, .1 * MM))
            nr = 3 if i == 0 else 2
            gy = np.abs(((y - c) / (hv * 2) * nr) % 1 - .5) * hv * 2 / nr if i < 2 else np.ones_like(y)
            hh -= .8 * MM * np.exp(-(gy / (.6 * MM)) ** 2) * (np.abs(a) < hu - 3.6 * MM) * pad
            hh -= .6 * MM * np.exp(-((d - .7 * MM) / (.6 * MM)) ** 2)
            h[m] += hh * fy[m]
            rub[m] = np.maximum(rub[m], pad * fy[m])
            # side seams
            for side in (-1, 1):
                dist = a - side * R[m] * 1.72
                hs, ts = seam(dist, y + i * 7 * MM, .85)
                w = fy[m] * (1 - pad) * (1 - sstep(np.abs(dist), 3 * MM, 4 * MM))
                h[m] += hs * w
                thr[m] = np.maximum(thr[m], ts * w)
            # flexion creases on the palm side and the sides
            pal = sstep(np.abs(phi[m]), .9, 1.7)
            for jy, amp in ((0., 1. if i else .4), (L, 1. if i < 2 else 0.)):
                for off, am in ((-3.4, .55), (-1.1, 1.), (1.3, .9), (3.8, .5)):
                    wob = vnoise(P[m], 260, k * 7 + i) * .7 * MM
                    h[m] -= 1.0 * MM * am * amp * pal * np.exp(-((y - jy - off * MM + wob) / (.75 * MM)) ** 2) * fy[m]
            # dorsal knuckle folds in the gap between pads
            for jy in ((0., L) if i < 2 else (0.,)):
                if i == 0 and jy == 0.:
                    continue
                for off in (-1.6, 0., 1.6):
                    h[m] -= .7 * MM * (1 - pal) * np.exp(-((y - jy - off * MM) / (.5 * MM)) ** 2) * fy[m]
            # grip ribs on the finger pads
            if i == 2:
                g = sstep(np.abs(phi[m]), 2.0, 2.4) * sstep(y, .12 * L, .3 * L) * (1 - sstep(y, 1.1 * L, 1.35 * L))
                h[m] += .45 * MM * g * np.sin(y / (1.9 * MM) * 6.283)
                rub[m] = np.maximum(rub[m], g * .9 * (np.sin(y / (1.9 * MM) * 6.283) > -.2))
            lea[m] = np.maximum(lea[m], sstep(np.abs(phi[m]), 1.78, 1.86) * fy[m])
    # -- back of the hand
    x, y, z = P.T
    up = sstep(Nn[:, 2], .05, .4) * (1 - fy)
    mx = np.array([CH[f][0][0].translation.x for f in rig.FINGERS])
    my = np.array([CH[f][0][0].translation.y for f in rig.FINGERS])
    ky = np.interp(x, mx, my)
    ln = np.interp(x, mx, my)  # knuckle line
    upk = sstep(Nn[:, 2], .02, .30)
    d = rrect(x + .0008, y - ln + .0035, .0465, .0125, 5 * MM)
    guard = (1 - sstep(d, -2.6 * MM, .1 * MM)) * upk
    dome = np.zeros(n, 'f')
    for a in mx:
        dome = np.maximum(dome, 1 - sstep(np.hypot((x - a) / 1.0, (y - ln + .003) * 1.05), 5.0 * MM, 11.0 * MM))
    fold = np.exp(-((d - .9 * MM) / (.7 * MM)) ** 2) * upk
    hk = 2.6 * MM * guard + 3.0 * MM * dome * guard - .8 * MM * fold
    slot = 0
    for a in (mx[:-1] + mx[1:]) / 2:
        slot = np.maximum(slot, np.exp(-((x - a) / (.9 * MM)) ** 2) * (np.abs(y - ln + .0035) < 8.0 * MM))
    hk -= 1.6 * MM * slot * guard
    kk = np.maximum(guard, 0)
    h = h * (1 - kk) + hk
    rub = np.maximum(rub * (1 - kk), kk)
    thr *= 1 - kk
    # quilted panel between knuckles and wrist
    yc, hv = .046, .0235
    wid = .0345 + (y - yc) * .10
    d = rrect(x - .0015, y - yc, wid, hv, 6 * MM)
    pan = (1 - sstep(d, -1.0 * MM, .1 * MM)) * up * (1 - kk)
    h += 1.6 * MM * pan
    q = np.zeros(n, 'f')
    for a in (-.0225, -.0095, .0035, .0165, .029):
        xx = a * (1 + (y - yc) * 4)
        q = np.maximum(q, np.exp(-((x - xx) / (1.1 * MM)) ** 2))
    ins = 1 - sstep(d, -5.5 * MM, -4.5 * MM)
    h += (.9 * MM * (1 - q) - .5 * MM * q) * ins * up * (1 - kk)
    ang = np.arctan2(y - yc, x - .0015)
    al = np.where(np.abs(np.abs(x - .0015) - wid) < np.abs(np.abs(y - yc) - hv), y, x)
    hs, ts = seam(d + 3.0 * MM, al, .9)
    w = up * (1 - kk) * (np.abs(d + 3 * MM) < 3.2 * MM)
    h += hs * w
    thr = np.maximum(thr, ts * w)
    lea = np.maximum(lea, pan * .55)
    # -- palm patches
    dn = sstep(-Nn[:, 2], .10, .35) * (1 - fy)
    d = rrect(x - .004, y - .055, .032, .032, 9 * MM)
    p2 = (1 - sstep(d, -1. * MM, .1 * MM)) * dn
    hs, ts = seam(d + 2.8 * MM, np.where(np.abs(x - .004) > np.abs(y - .055), y, x), .9)
    w = dn * (np.abs(d + 2.8 * MM) < 3.2 * MM)
    h += 1.2 * MM * p2 + hs * w
    thr = np.maximum(thr, ts * w)
    lea = np.maximum(lea, np.maximum(p2, dn * .8))
    # -- hand side seam and soft folds
    side = (1 - fy) * (1 - np.maximum(pan, np.maximum(p2, kk)))
    f1 = vnoise(P * A(1, .35, 1), 170, 1) * .6 + vnoise(P * A(.6, 1, 1), 90, 2)
    h += .9 * MM * f1 * side
    h += .35 * MM * (vnoise(P, 210, 3) + .5 * vnoise(P, 420, 4)) * (1 - np.maximum(rub, thr))
    # web folds radiating from the thumb
    c = P - A(-.045, .055, -.010)
    web = np.exp(-(np.linalg.norm(c, axis=1) / .017) ** 2) * (1 - rub)
    th = np.arctan2(c[:, 1], c[:, 0])
    h -= .9 * MM * web * np.abs(np.sin(th * 5 + vnoise(P, 120, 5))) ** 6
    return h, rub, thr, lea


# --- sleeve --------------------------------------------------------------------------------------------------------
def sleeve_grid(nu, nv, y0=-.560, y1=-.058, disp=True):
    """Rubberised sleeve along -Y from the cuff ring to the shoulder. Returns verts, faces, uv, masks."""
    vv = np.linspace(0, 1, nv)
    u = np.arange(nu) / nu * 2 * np.pi
    U, W = np.meshgrid(u, vv, indexing='ij')
    y = y1 + (y0 - y1) * W
    t = -y  # metres from the wrist
    r = np.interp(t, [.055, .062, .075, .12, .20, .275, .33, .45, .57], [.0455, .0475, .0495, .0535, .0600, .0625, .0610, .0660, .0720])
    P = np.stack([np.cos(U) * r, y, np.sin(U) * r * .95], -1).reshape(-1, 3)
    n = np.stack([np.cos(U), 0 * U, np.sin(U)], -1).reshape(-1, 3)
    tt, ang = t.ravel(), U.ravel()
    h = np.zeros(len(P))
    thr, pat = np.zeros(len(P)), np.zeros(len(P))
    if True:
        q = np.stack([np.cos(ang) * 1.1, tt * 1., np.sin(ang) * 1.1], -1)
        # compression folds: warped rings with broken phases, strongest at the cuff and the elbow
        warp = vnoise(q, 1.6, 11) * .020 + vnoise(q, 4, 12) * .006
        amt = .35 + .9 * np.exp(-((tt - .085) / .035) ** 2) + 1.2 * np.exp(-((tt - .275) / .06) ** 2)
        for lam, am, sd in ((.036, 2.6, 21), (.023, 1.5, 22)):
            ph = (tt + warp * (1.3 if sd == 21 else 1.) + sd) / lam * 2 * np.pi
            brk = sstep(vnoise(q * A(1, 6, 1), 1.7, sd), -.55, .45)
            w = 1 - np.abs(np.sin(ph / 2)) ** .75
            h += MM * am * (w * 2 - .7) * amt * brk * .85
        h += 1.6 * MM * vnoise(q * A(1, 9, 1), 1.5, 31)
    fine = np.zeros(len(P))
    if disp:
        fine += .5 * MM * vnoise(P, 160, 32) + .22 * MM * vnoise(P, 420, 33)
    # reinforcement patch on the top of the forearm, taped seam underneath, cuff hem
    a = np.angle(np.exp(1j * (ang - np.pi / 2)))
    d = rrect(a * .055, tt - .168, .034, .056, 9 * MM)
    pat = 1 - sstep(d, -1.0 * MM, .1 * MM)
    hs, ts = seam(d + 3 * MM, np.where(np.abs(a * .055) / .034 > np.abs(tt - .168) / .056, tt, a * .055), .9)
    w = np.abs(d + 3 * MM) < 3.2 * MM
    fine += 1.3 * MM * pat + hs * w
    thr = np.maximum(thr, ts * w)
    b = np.angle(np.exp(1j * (ang + np.pi * .5)))
    d2 = np.abs(b * .055)
    tp = 1 - sstep(d2, 8 * MM, 9 * MM)
    fine += .8 * MM * tp
    for c in (.070, .245):
        hem = 1 - sstep(np.abs(tt - c), 5.5 * MM, 6.5 * MM)
        hs, ts = seam(tt - c, ang * .055, .8)
        w = np.abs(tt - c) < 3.2 * MM
        fine += 1.0 * MM * hem + hs * w
        thr = np.maximum(thr, ts * w)
    P = P + n * (h * (1 - pat * .55) + (fine if disp else 0))[:, None]
    f = []
    for i in range(nu):
        k = (i + 1) % nu
        a_ = i * nv + np.arange(nv - 1)
        b_ = k * nv + np.arange(nv - 1)
        f.append(np.stack([a_, b_, b_ + 1, a_ + 1], -1))   # the outside is outside
    return P, np.concatenate(f), thr, pat, tp


def bellows_grid(nu, nv, disp=True):
    """Moulded rubber concertina between glove and clamp ring: a band over the glove, then five rolls."""
    U, W = np.meshgrid(np.arange(nu) / nu * 2 * np.pi, np.linspace(0, 1, nv), indexing='ij')
    U, W = U.ravel(), W.ravel()
    y = .016 - .060 * W
    k = np.clip((W - .24) / .76, 0, 1)
    roll = np.abs(np.sin(k * 5 * np.pi)) ** .8
    hem = sstep(W, 0, .03) * (1 - sstep(W, .19, .24))     # band that grips the glove
    r = .0385 + .0012 * W + .0040 * roll + .0022 * hem
    c, s = np.cos(U), np.sin(U)
    P = np.stack([c * r, y, s * r * (.86 + .11 * sstep(W, .1, .8))], -1)
    n = np.stack([c, 0 * U, s], -1)
    if disp:
        h = .45 * MM * vnoise(P * A(1, 2, 1), 130, 41) + .18 * MM * vnoise(P, 500, 42)
        h -= .5 * MM * np.exp(-(np.angle(np.exp(1j * (U + 1.9))) * .04 / (.5 * MM)) ** 2)  # mould line
        P = P + n * h[:, None]
    i = np.arange(nu)[:, None] * nv + np.arange(nv - 1)
    k = ((np.arange(nu) + 1) % nu)[:, None] * nv + np.arange(nv - 1)
    return P, np.stack([i, k, k + 1, i + 1], -1).reshape(-1, 4)


def set_attr(ob, **kw):
    for k, v in kw.items():
        a = ob.data.attributes.new(k, 'FLOAT', 'POINT')
        a.data.foreach_set('value', np.asarray(v, 'f'))


def glove_mat():
    g = mat.N('glove')
    rub, thr, lea = g.attr('rub'), g.attr('thr'), g.attr('lea')
    big, mid, fine = g.noise(22, 5, .6), g.noise(85, 6, .7), g.noise(900, 3, .7)
    grain = g.voro(620, 'DISTANCE_TO_EDGE')
    edge, cav = g.sub(1., g.ao(.0022, inside=True)), g.sub(1., g.ao(.007))
    cloth = g.mix(mat.hexc('5a534a'), mat.hexc('3b362f'), g.step(mid, .4, .62))
    leather = g.mix(mat.hexc('845e38'), mat.hexc('55391f'), g.step(g.add(g.mul(big, .5), g.mul(mid, .5)), .38, .62))
    c = g.mix(cloth, leather, g.step(lea, .35, .6))
    # rubbed pale on the high spots, dark oily hand grime in the creases
    c = g.mix(c, mat.hexc('ac8a60'), g.mul(g.mul(g.step(edge, .10, .42), g.step(mid, .42, .62)), .6))
    rc = g.mix(mat.hexc('303134'), mat.hexc('44423f'), g.step(mid, .42, .66))
    rc = g.mix(rc, mat.hexc('8d887d'), g.mul(g.step(edge, .16, .5), g.step(mid, .40, .62)))
    r01 = g.step(rub, .45, .6)
    c = g.mix(c, rc, r01)
    c = g.mix(c, mat.hexc('b09a6a'), g.step(thr, .4, .6))
    c = g.mix(c, mat.hexc('5d5243'), g.mul(g.step(big, .52, .70), .35))
    c = g.mix(c, mat.hexc('120f0c'), g.mul(g.step(g.add(cav, g.mul(g.sub(mid, .5), .3)), .25, .8), .85))
    oil = g.mul(g.step(g.noise(34, 5, .65), .56, .70), .55)
    c = g.mix(c, mat.hexc('15110e'), oil)
    r = g.lerp(g.lerp(.80, .60, lea), .50, r01)
    r = g.add(r, g.mul(g.sub(mid, .5), .35))
    r = g.sub(r, g.mul(oil, .30))
    ht = g.add(g.mul(g.step(grain, .0, .05), g.sub(1., r01)), g.mul(fine, .5))
    return g.finish(c, g.mx(r, .22), 0., ht, .00022, bevel=.0004)


def sleeve_mat():
    g = mat.N('sleeve')
    thr, pat, tp = g.attr('thr'), g.attr('pat'), g.attr('tp')
    big, mid, fine = g.noise(13, 5, .62), g.noise(60, 6, .7), g.noise(700, 3, .7)
    edge, cav = g.sub(1., g.ao(.004, inside=True)), g.sub(1., g.ao(.014))
    base = g.mix(mat.hexc('8c6a30'), mat.hexc('5e4720'), g.step(g.add(g.mul(big, .6), g.mul(mid, .4)), .38, .64))
    c = g.mix(base, mat.hexc('3a352e'), g.step(pat, .4, .6))
    c = g.mix(c, mat.hexc('4f3a1c'), g.mul(g.step(tp, .4, .6), .35))
    # cracked coating on fold crests shows the grey cloth
    c = g.mix(c, mat.hexc('b7a67e'), g.mul(g.mul(g.step(edge, .06, .30), g.step(mid, .48, .62)), .45))
    crack = g.mul(g.step(g.voro(130, 'DISTANCE_TO_EDGE'), .05, .0), g.step(big, .52, .62))
    c = g.mix(c, mat.hexc('2e2415'), g.mul(crack, .6))
    c = g.mix(c, mat.hexc('c2ab78'), g.step(thr, .4, .6))
    dirt = g.step(g.add(cav, g.mul(g.sub(mid, .5), .7)), .12, .55)
    c = g.mix(c, mat.hexc('1d160e'), g.mul(dirt, .8))
    st = g.step(g.noise(26, 6, .7, .8), .55, .68)
    c = g.mix(c, mat.hexc('241c12'), g.mul(st, .6))
    r = g.add(.46, g.add(g.mul(g.sub(mid, .5), .5), g.mul(dirt, .25)))
    ht = g.add(g.mul(fine, .5), g.sub(g.mul(mid, .7), crack))
    return g.finish(c, g.mx(r, .2), 0., ht, .0003, bevel=.0004)


def hardware(k):
    """Clamp ring and latch in hand space, right arm."""
    # glove cuff hem that overlaps the bellows
    ringy = -.050
    k.lathe([(.0425, -.0085), (.0478, -.0085), (.0492, -.007), (.0492, -.003), (.0476, -.0018), (.0476, .0018),
             (.0492, .003), (.0492, .007), (.0478, .0085), (.0425, .0085)][:], (0, ringy, 0), (0, -1, 0), 'steel',
            'forearm', 24, up=(0, 0, 1), cap=False)
    k.ring((0, ringy, 0), (0, 1, 0), .0474, .0014, .0030, 'brass', 'forearm', 24, up=(0, 0, 1))
    for i in range(6):
        a = math.radians(30 + 60 * i)
        d = (math.cos(a), 0, math.sin(a))
        k.bolt((d[0] * .0490, ringy - .005, d[2] * .0490), d, .0021, 'dark', 'forearm', 'cap', .0016)
    # over-centre latch on the back of the wrist, thumb side
    r = geo.rot(0, -38, 0)
    k.box(r @ Vector((0, ringy, .0520)), (.014, .024, .0050), 'steel', 'forearm', .0012, 2, r)
    k.box(r @ Vector((0, ringy - .001, .0560)), (.0100, .030, .0028), 'brass', 'forearm', .0009, 2, r)
    k.cyl(r @ Vector((-.0085, ringy + .0085, .0535)), r @ Vector((.0085, ringy + .0085, .0535)), .0022, 'dark',
          'forearm', 10)


def gauge(k):
    """Depth gauge strapped to the left wrist (built for the left arm, not mirrored)."""
    c = Vector((0, -.112, .0555))
    k.ring((0, -.112, 0), (0, 1, 0), .0545, .0030, .019, 'rubber', 'forearm', 18, up=(0, 0, 1))
    k.lathe([(.0205, -.004), (.0215, -.002), (.0215, .0055), (.0225, .0065), (.0225, .0100), (.0208, .0118),
             (.0182, .0118), (.0176, .0095)], c, (0, 0, 1), 'brass', 'forearm', 22, cap=False)
    k.lathe([(.0174, .0098), (0, .0098)], c, (0, 0, 1), 'dial', 'forearm', 18, cap=False)
    for i in range(13):
        a = math.radians(-135 + 270 * i / 12)
        r = geo.rot(0, 0, math.degrees(a))
        k.box(c + r @ Vector((0, .0146, .0100)), (.0007 if i % 3 else .0013, .0032 if i % 3 else .0046, .0003),
              'dialred' if i > 9 else 'ink', 'forearm', 0, 1, r)
    r = geo.rot(0, 0, 62)
    k.box(c + r @ Vector((0, .0050, .0106)), (.0012, .0170, .0005), 'dialred', 'forearm', 0, 1, r)
    k.cyl(c + Vector((0, 0, .0100)), c + Vector((0, 0, .0116)), .0022, 'brass', 'forearm', 10, .0004)
    for a in (45, 135, 225, 315):
        d = geo.rot(0, 0, a) @ Vector((0, .0202, .0112))
        k.bolt(c + d, (0, 0, 1), .0013, 'dark', 'forearm', 'cap', .0011)


def weights(P):
    """Smooth finger weights for glove vertices, right hand. Returns {bone: array}."""
    n = len(P)
    W = {}
    D = {}
    for f in rig.FINGERS + ('thumb',):
        fr, tip, r = CH[f]
        j = [m.translation for m in fr] + [tip]
        d = np.min([cone(P, j[i], j[i + 1], r[i], r[i + 1]) for i in range(3)], 0)
        D[f] = d
    names = list(D)
    dd = np.stack([D[f] for f in names], -1)
    own = np.exp(-(dd - dd.min(-1, keepdims=True)) / .0011)
    own /= own.sum(-1, keepdims=True)
    palm = np.zeros(n)
    for k, f in enumerate(names):
        fr, tip, r = CH[f]
        L = [((fr[i + 1].translation if i < 2 else tip) - fr[i].translation).length for i in range(3)]
        q = []
        for i in range(3):
            M = np.array(fr[i].inverted())
            q.append(P @ M[:3, :3].T + M[:3, 3])
        if f == 'thumb':
            t0 = sstep(q[0][:, 1], -.004, .024) * (1 - sstep(D[f], .000, .016))
            b0, b1, b2 = .011, .0075, .007
        else:
            t0 = sstep(q[0][:, 1], -.0085, .0095) * (1 - sstep(D[f], .003, .010))
            b1, b2 = .0068, .0060
        t1 = sstep(q[1][:, 1], -b1, b1)
        t2 = sstep(q[2][:, 1], -b2, b2)
        o = own[:, k]
        W[f'{f}_1'] = o * t0 * (1 - t1)
        W[f'{f}_2'] = o * t0 * t1 * (1 - t2)
        W[f'{f}_3'] = o * t0 * t1 * t2
        palm += o * (1 - t0)
    wr = sstep(P[:, 1], -.034, -.004)
    W['hand'] = palm * wr
    W['forearm'] = palm * (1 - wr)
    return W


def assign(ob, W, only=None):
    names = list(W)
    a = np.stack([W[k] for k in names], -1)
    idx = np.argsort(-a, 1)[:, :4]
    keep = np.take_along_axis(a, idx, 1)
    nc = keep.shape[1]
    keep[keep < .01] = 0
    keep /= keep.sum(1, keepdims=True)
    for k in names:
        if k not in ob.vertex_groups:
            ob.vertex_groups.new(name=k)
    gi = {k: ob.vertex_groups[k] for k in names}
    for v in range(len(a)):
        for c in range(nc):
            if keep[v, c] > 0:
                gi[names[idx[v, c]]].add([v], float(keep[v, c]), 'REPLACE')


def main():
    size = int(sys.argv[sys.argv.index('--') + 1]) if '--' in sys.argv and len(sys.argv) > sys.argv.index('--') + 1 else 2048
    bpy.ops.wm.read_factory_settings(use_empty=True)
    t0 = time.time()
    v, f = mesh_from_sdf()
    keep = v[:, 1].min()
    print('voxel mesh', len(v), 'verts', f'{time.time() - t0:.1f}s', flush=True)
    # low mesh first, on the plain surface pushed out to sit mid-way through the relief
    base = to_obj(v, f, 'hand_low')
    bake.select(base)
    geo.Kit.mod(base, 'REMESH', mode='VOXEL', voxel_size=.0011)
    bm = bmesh.new()
    bm.from_mesh(base.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=5e-5)  # quadriflow rejects tiny edges, hence also the scale
    bmesh.ops.scale(bm, vec=(100, 100, 100), verts=bm.verts)
    bm.to_mesh(base.data)
    bm.free()
    r = bpy.ops.object.quadriflow_remesh(target_faces=2000, use_mesh_symmetry=False, use_preserve_sharp=False, seed=3)
    assert len(base.data.polygons) < 4000, 'quadriflow failed'
    print('quadriflow', r, len(base.data.polygons), f'{time.time() - t0:.1f}s', flush=True)
    P = verts(base).astype('f') / 100
    for _ in range(4):  # back onto the surface
        P = P - grad(P) * sdf(P)[:, None]
    set_verts(base, P + grad(P) * .0011)
    # high mesh
    hi = to_obj(v, f, 'hand_high')
    hi.data.materials.append(glove_mat().m)
    geo.Kit.mod(hi, 'SUBSURF', levels=1, subdivision_type='CATMULL_CLARK')
    P = verts(hi)
    for _ in range(2):
        P = P - grad(P) * sdf(P)[:, None]
    n = grad(P, .0008)
    h, rub, thr, lea = sculpt(P, n)
    set_verts(hi, P + n * h[:, None])
    set_attr(hi, rub=rub, thr=thr, lea=lea)
    hi.data.polygons.foreach_set('use_smooth', np.ones(len(hi.data.polygons), 'b'))
    print('sculpt', len(P), f'{time.time() - t0:.1f}s', flush=True)
    # push the low mesh towards the sculpted height
    LP = verts(base)
    ln = grad(LP)
    lh = sculpt(LP - ln * .0011, ln)[0]
    set_verts(base, LP + ln * (np.clip(lh, -.001, .005) - .0007)[:, None])
    # sleeves
    sv, sf, thr, pat, tp = sleeve_grid(420, 1100)
    sh = to_obj(sv, sf, 'sleeve_high')
    sh.data.materials.append(sleeve_mat().m)
    set_attr(sh, thr=thr, pat=pat, tp=tp)
    sv, sf, *_ = sleeve_grid(20, 28, disp=False)
    sl = to_obj(sv, sf, 'sleeve_low')
    bv, bf = bellows_grid(320, 260)
    bh = to_obj(bv, bf, 'bellows_high')
    bh.data.materials.append(glove_cache['glove'].m)
    set_attr(bh, rub=np.ones(len(bv)), thr=np.zeros(len(bv)), lea=np.zeros(len(bv)))
    bl = to_obj(*bellows_grid(18, 25, False), 'bellows')
    # hardware is its own high mesh
    k = geo.Kit()
    hardware(k)
    hw = bake.join(k.parts, 'hardware')
    k = geo.Kit()
    gauge(k)
    gg = bake.join(k.parts, 'gauge')

    # uv: glove cut along the finger sides like a real one, sleeve as one strip, hardware smart projected
    bake.select(base)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode='OBJECT')
    base.data.polygons.foreach_set('use_smooth', np.ones(len(base.data.polygons), 'b'))
    uv_glove(base)
    uv_sleeve(sl, 20, 28)
    uv_sleeve(bl, 18, 25)
    for o in (hw, gg):
        bake.unwrap(o, .004)
    pack({base: (0, .27, .74, .73), sl: (0, 0, 1., .262), hw: (.74, .27, .26, .30), bl: (.74, .54, .26, .155), gg: (.74, .70, .26, .29)})
    weights_all(base, sl, bl)
    # bake
    lows = [base, sl, bl, hw, gg]
    # the glove runs on inside the bellows, so bake the bellows well away from it
    away = Matrix.Translation((1, 0, 0))
    bh.data.transform(away)
    bl.data.transform(away)
    low = joined_copy([base, sl, bl])
    bl.data.transform(away.inverted())
    for o in (base, sl, bl):
        o.hide_render = True
    bake.bake(low, 'arms', size, high=[hi, sh, bh], extrude=.0045, ray=.012, samples=20,
              mats={'glove': glove_cache['glove'], 'sleeve': glove_cache['sleeve']}, plain=[hw, gg])
    for o in (low, hi, sh, bh):
        bpy.data.objects.remove(o)
    for o in lows:
        o.hide_render = False
        for l in [l for l in o.data.uv_layers if l.name != 'UVMap']:
            o.data.uv_layers.remove(l)
        o.data.materials.clear()
    for im in list(bpy.data.images):
        bpy.data.images.remove(im)
    for o in lows:
        o.data.calc_loop_triangles()
        print(o.name, len(o.data.loop_triangles))
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(bake.CACHE, 'arms.blend'))


glove_cache = {}
_gm, _sm = glove_mat, sleeve_mat


def glove_mat():  # noqa: F811
    glove_cache['glove'] = _gm()
    return glove_cache['glove']


def sleeve_mat():  # noqa: F811
    glove_cache['sleeve'] = _sm()
    return glove_cache['sleeve']


def joined_copy(obs):
    cs = []
    for o in obs:
        c = o.copy()
        c.data = o.data.copy()
        bpy.context.scene.collection.objects.link(c)
        for l in [l for l in c.data.uv_layers if l.name != 'UVMap']:
            c.data.uv_layers.remove(l)
        c.data.uv_layers.active = c.data.uv_layers['UVMap']
        cs.append(c)
    bake.select(*cs)
    bpy.ops.object.join()
    return cs[-1]


def uv_glove(ob):
    """Seams between the back and the palm, then two islands."""
    me = ob.data
    P = verts(ob)
    F, S, s, phi, R, dist = locate(P)
    G = grad(P)
    # per-face: dorsal or palmar
    pv = np.empty(len(me.loops), 'i')
    me.loops.foreach_get('vertex_index', pv)
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    ref = np.zeros((len(P), 3), 'f')
    ref[:, 2] = 1
    td = np.array(rig.THUMB_DORSAL.normalized())
    ch = CH['thumb'][0]
    tb = (F == 4) & (dist < .004)
    k = np.where(S == 0, sstep(s, .3, .9), 1.)[:, None]
    ref = np.where(tb[:, None], ref * (1 - k) + td * k, ref)
    val = (G * ref).sum(1)
    for _ in range(2):  # smooth the classifier so the cut line is clean
        nv = val.copy()
        for v in bm.verts:
            nb = [e.other_vert(v).index for e in v.link_edges]
            nv[v.index] = .5 * val[v.index] + .5 * val[nb].mean()
        val = nv
    side = {}
    for f in bm.faces:
        side[f.index] = bool(np.mean([val[v.index] for v in f.verts]) > -.06)
    for _ in range(3):  # remove single-face bumps
        for f in bm.faces:
            nb = [side[g.index] for e in f.edges for g in e.link_faces if g is not f]
            if nb and sum(x != side[f.index] for x in nb) >= 3:
                side[f.index] = not side[f.index]
    for e in bm.edges:
        lf = e.link_faces
        e.seam = len(lf) < 2 or side[lf[0].index] != side[lf[1].index]
    bm.to_mesh(me)
    bm.free()
    if not me.uv_layers:
        me.uv_layers.new(name='UVMap')
    bake.select(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.unwrap(method='ANGLE_BASED', margin=.004)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=.004, rotate=True, shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')


def uv_sleeve(ob, nu, nv):
    me = ob.data
    l = me.uv_layers.new(name='UVMap')
    uv = np.empty(len(me.loops) * 2, 'f')
    vi = np.empty(len(me.loops), 'i')
    me.loops.foreach_get('vertex_index', vi)
    i, j = vi // nv, vi % nv
    # faces that wrap from the last column to the first
    i = i.reshape(-1, 4)
    wrap = (i.max(1) - i.min(1)) > 1
    i = np.where(wrap[:, None] & (i == 0), nu, i).ravel()
    uv[0::2], uv[1::2] = j / (nv - 1), i / nu
    l.data.foreach_set('uv', uv)


def pack(areas):
    for o, (x, y, w, h) in areas.items():
        lay = o.data.uv_layers['UVMap']
        uv = np.empty(len(o.data.loops) * 2, 'f')
        lay.data.foreach_get('uv', uv)
        a = uv.reshape(-1, 2)
        lo, hi = a.min(0), a.max(0)
        s = (hi - lo)
        p = .003
        if o.name.startswith('hand_low') or o.name in ('hardware', 'gauge'):
            k = min((w - 2 * p) / s[0], (h - 2 * p) / s[1])
            a = (a - lo) * k + (x + p, y + p)
        else:
            a = (a - lo) / s * (w - 2 * p, h - 2 * p) + (x + p, y + p)
        print('uv', o.name, a.min(0), a.max(0))
        lay.data.foreach_set('uv', a.astype('f').ravel())


def weights_all(base, sl, bl):
    assign(base, weights(verts(base)))
    P = verts(sl)
    e = sstep(-P[:, 1], rig.FORE - .055, rig.FORE + .055)
    assign(sl, {'forearm': 1 - e, 'upper_arm': e})
    w = sstep(verts(bl)[:, 1], -.040, -.001)
    assign(bl, {'forearm': 1 - w, 'hand': w})


if __name__ == '__main__':
    main()
