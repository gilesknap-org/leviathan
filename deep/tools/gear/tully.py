"""Tully, the salvage robot. Painted like a small ship, with what was left over from the Nellie: cream above, red lead
below, and a waterline. One big camera eye with steel lids does all the acting.

run.sh blender tully.py -- [model] [anim] [door]     Blender space: +Y forward, +Z up, origin between the feet.
"""
import json
import math
import os
import sys
import numpy as np
import bpy
import bmesh
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo
import bake
import anim
import fp
from geo import rot
from anim import Clip, V, bump, ringing, wave, curve

T = Matrix.Translation
ID = 'tully'
EMIT = 2.6
HIP, KNEE, ANK = V((.130, -.005, .400)), V((.150, .045, .245)), V((.155, -.030, .085))
SH, EL, WR = V((.305, -.010, .735)), V((.355, -.030, .500)), V((.355, .020, .275))
NECK, HEAD, EYE = V((0, .035, .850)), V((0, .060, .930)), V((0, .135, 1.005))
SQ = .86    # torso depth / width


def _bones():
    b = {'root': (None, V((0, 0, 0))), 'hips': ('root', V((0, 0, .42))), 'torso': ('hips', V((0, 0, .46))), 'neck': ('torso', NECK), 'head': ('neck', HEAD),
         'eye': ('head', EYE), 'lid_up': ('head', EYE), 'lid_lo': ('head', EYE), 'antenna': ('head', V((-.150, .000, 1.060))), 'rag': ('antenna', V((-.150, -.004, 1.235)))}
    for s, x in (('l', -1), ('r', 1)):
        m = lambda p: V((p.x * x, p.y, p.z))
        b[f'shoulder_{s}'] = ('torso', m(SH) - V((x * .06, 0, 0)))
        b[f'upper_arm_{s}'] = (f'shoulder_{s}', m(SH))
        b[f'forearm_{s}'] = (f'upper_arm_{s}', m(EL))
        b[f'hand_{s}'] = (f'forearm_{s}', m(WR))
        for i, (px, py) in enumerate(((-.026, .036), (.026, .036), (0, -.040))):
            b[f'claw_{"abc"[i]}1_{s}'] = (f'hand_{s}', m(WR) + V((px, py, -.075)))
            b[f'claw_{"abc"[i]}2_{s}'] = (f'claw_{"abc"[i]}1_{s}', m(WR) + V((px * 1.05, py + math.copysign(.016, py), -.122)))
        b[f'thigh_{s}'] = ('hips', m(HIP))
        b[f'shin_{s}'] = (f'thigh_{s}', m(KNEE))
        b[f'foot_{s}'] = (f'shin_{s}', m(ANK))
    return b


BONES = _bones()
PROF = [(.110, .350), (.200, .366), (.245, .410), (.264, .480), (.270, .560), (.268, .660), (.252, .750), (.214, .815), (.150, .850), (.095, .860)]


def prof_r(z):
    p = PROF
    if z <= p[0][1]:
        return p[0][0]
    for (r0, z0), (r1, z1) in zip(p, p[1:]):
        if z <= z1:
            u = (z - z0) / (z1 - z0)
            return r0 + (r1 - r0) * u
    return p[-1][0]


def on(a, z, off=0.):
    """Point on the hull: angle from the front (+Y) towards +X, height."""
    r = prof_r(z) + off
    a = math.radians(a)
    return V((math.sin(a) * r, math.cos(a) * r * SQ, z))


def nrm(a, z):
    d = V((math.sin(math.radians(a)), math.cos(math.radians(a)) / SQ, 0)).normalized()
    s = (prof_r(z + .01) - prof_r(z - .01)) / .02
    return (d - V((0, 0, s))).normalized()


def shell(k, a0, a1, z0, z1, off, mat, t=.004, na=8, nz=4, bone='plates', bevel=.002, rivets=0, rm='steel', corner=0.):
    """Plate lying on the hull."""
    bm = bmesh.new()
    g = []
    for lay in (off, off - t):
        rows = []
        for j in range(nz + 1):
            z = z0 + (z1 - z0) * j / nz
            rows.append([bm.verts.new(on(a0 + (a1 - a0) * i / na, z, lay)) for i in range(na + 1)])
        g.append(rows)
    for lay, fl in ((0, 0), (1, 1)):
        for j in range(nz):
            for i in range(na):
                q = (g[lay][j][i], g[lay][j][i + 1], g[lay][j + 1][i + 1], g[lay][j + 1][i])
                if fl:
                    continue  # the inside is never seen
                bm.faces.new(q)
    rim = [(0, i) for i in range(na)] + [(j, na) for j in range(nz)] + [(nz, i) for i in range(na, 0, -1)] + [(j, 0) for j in range(nz, 0, -1)]
    for n, (j, i) in enumerate(rim):
        j2, i2 = rim[(n + 1) % len(rim)]
        bm.faces.new((g[0][j][i], g[0][j2][i2], g[1][j2][i2], g[1][j][i]))
    o = k.add(bm, mat, bone, bevel, 1, 50)
    if sum(p.normal.dot(p.center - V((0, 0, p.center.z))) * p.area for p in o.data.polygons) < 0:
        o.data.flip_normals()    # open at the back, so the automatic guess can be wrong
    if rivets:
        da = math.degrees(.011 / prof_r((z0 + z1) / 2))
        w = math.radians(a1 - a0) * prof_r((z0 + z1) / 2)
        nx, ny = max(2, round(w / rivets)), max(2, round((z1 - z0) / rivets))
        pts = [(a0 + da + (a1 - a0 - 2 * da) * i / nx, z) for i in range(nx + 1) for z in (z0 + .011, z1 - .011)]
        pts += [(a, z0 + .011 + (z1 - z0 - .022) * j / ny) for j in range(1, ny) for a in (a0 + da, a1 - da)]
        for a, z in pts:
            k.bolt(on(a, z, off), nrm(a, z), .0052, rm, bone, 'rivet', .0032)
    return o


def hull_text(k, s, size, a, z, off, mat='stencil'):
    o = k.text(s, size, Matrix(), mat, 'torso', .0002)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > .022], cuts=2)
    r = prof_r(z)
    for v in bm.verts:
        p = on(a - math.degrees(v.co.x / r), z + v.co.y, off + .0006)
        v.co = p
    bm.to_mesh(o.data)
    bm.free()
    return o


def model(k):
    tor = 'torso'
    # -- hull: red lead below, cream above, steel waterline band
    def hull(z0, z1, mat, n=40):
        zs = [z for _, z in PROF if z0 < z < z1]
        pr = [(prof_r(z), z) for z in [z0] + zs + [z1]]
        o = k.lathe(pr, (0, 0, 0), (0, 0, 1), mat, tor, n, up=(0, 1, 0), sharp=60)
        k.xform(o, Matrix.Diagonal((1, SQ, 1, 1)))
    hull(.350, .552, 'hullred')
    hull(.552, .860, 'hull')
    b = k.lathe([(.268, -.011), (.2775, -.009), (.2775, .009), (.268, .011)], (0, 0, .552), (0, 0, 1), 'steel', tor, 40, up=(0, 1, 0), cap=False)
    k.xform(b, Matrix.Diagonal((1, SQ, 1, 1)))
    for i in range(18):
        a = 20 * i + 10
        k.bolt(on(a, .552, .0070), nrm(a, .552), .0060, 'steel', tor, 'rivet', .0040)
    # -- plates
    shell(k, -46, 46, .600, .772, .0070, 'hull', .008, 10, 5, rivets=.055)                 # chest door
    shell(k, 62, 116, .588, .720, .0055, 'patchteal', .006, 6, 4, rivets=.045)              # patches
    shell(k, -128, -84, .610, .742, .0055, 'patchochre', .006, 5, 4, rivets=.045)
    shell(k, 14, 58, .418, .520, .0055, 'patchgrey', .006, 5, 3, rivets=.045)
    shell(k, -60, -22, .440, .532, .0050, 'hullred', .006, 5, 3, rivets=.05)
    hull_text(k, '14', .125, -15, .686, .0072, 'stencil_blk')
    hull_text(k, 'NELLIE', .030, 24, .735, .0072, 'stencil_blk')
    hull_text(k, 'SALVAGE', .017, 24, .708, .0072, 'stencil_blk')
    # chest: status lamp and a small grille under the number
    p, n = on(24, .655, .0070), nrm(24, .655)
    k.lathe([(.0170, 0), (.0170, .006), (.0140, .009), (.0120, .009)], p, n, 'brass', tor, 18)
    k.lathe([(.0120, .0085), (.0100, .0130), (.0055, .0155), (0, .0160)], p, n, 'heat', tor, 14, cap=False)
    # speaker grille: slotted plate at the throat
    for i in range(6):
        z = .786 + i * .0066
        a = [on(-20 + 40 * j / 6, z, .0015) for j in range(7)]
        k.tube(a, .0022, 'dark', tor, 6, 1)
    # -- back: twin bottles, winch drum, exhaust
    for s in (-1, 1):
        x = s * .088
        k.lathe([(.020, 0), (.048, .012), (.056, .030), (.056, .250), (.048, .272), (.022, .286), (.015, .288), (.015, .305), (.021, .306), (.021, .320), (.012, .322)],
                (x, -.262, .470), (0, 0, 1), 'patchochre' if s > 0 else 'patchgrey', tor, 18, sharp=50)
        for z in (.530, .690):
            k.ring((x, -.262, z), (0, 0, 1), .0560, .0035, .018, 'steel', tor, 18)
    k.box((0, -.262, .610), (.070, .060, .210), 'dark', tor, .006, 2)
    for z in (.530, .690):
        k.box((0, -.300, z), (.090, .016, .018), 'steel', tor, .003, 1)
        k.bolt((0, -.309, z), (0, -1, 0), .0075, 'dark', tor)
    k.cyl((-.060, -.300, .425), (.060, -.300, .425), .034, 'steel', tor, 18, .002)
    for i in range(9):
        k.torus((-.044 + i * .011, -.300, .425), (1, 0, 0), .0350, .0056, 'hose', tor, 12, 4)
    for s in (-1, 1):
        k.lathe([(.046, 0), (.050, .002), (.050, .009), (.046, .011)], (s * .066 - .0055, -.300, .425), (1, 0, 0), 'patchochre', tor, 18)
    k.tube([(.165, -.200, .640), (.190, -.235, .700), (.196, -.245, .800), (.196, -.248, .930)], .0170, 'rawsteel', tor, 12, 5)
    k.lathe([(.0170, -.01), (.0225, 0), (.0225, .055), (.0190, .060), (.0165, .060), (.0165, .030)], (.196, -.248, .905), (0, -.05, 1), 'dark', tor, 14, cap=False)
    k.hose([(-.060, -.250, .790), (-.120, -.235, .830), (-.165, -.160, .820), (-.170, -.090, .800)], .0100, 'hose', tor, seg=9, n=5)
    # tool loop on the left hip with a spanner in it
    q = on(-104, .500, .012)
    k.box(q, (.018, .050, .070), 'tape', tor, .003, 1, rot(0, 0, 0))
    k.box(q + V((-.014, 0, -.035)), (.008, .017, .190), 'steel', tor, .002, 1)
    k.prism([(-.022, .055), (.022, .055), (.028, .085), (.014, .102), (.012, .080), (-.012, .080), (-.014, .102), (-.028, .085)], q.x - .018, q.x - .010, 'steel', tor, .002, 1,
            m=T((0, q.y, q.z)))
    # -- hips
    k.lathe([(.150, -.040), (.172, -.030), (.172, .010), (.120, .022)], (0, -.004, .372), (0, 0, 1), 'dark', 'hips', 28)
    k.cyl((-.185, -.005, .400), (.185, -.005, .400), .034, 'steel', 'hips', 18, .003)
    k.box((0, .125, .372), (.110, .050, .046), 'hullred', 'hips', .008, 2)
    k.torus((0, .160, .362), (1, 0, 0), .020, .0050, 'steel', 'hips', 16, 6)
    # -- neck: ribbed boot
    pr = []
    for i in range(5):
        pr += [(.082 - i * .004, .846 + i * .0165), (.094 - i * .004, .854 + i * .0165)]
    k.lathe(pr, (0, .035, 0), (0, 0, 1), 'rubber', 'neck', 24, cap=False, sharp=100)
    head(k)
    for s in (-1, 1):
        leg(k, s)
        arm(k, s)


def head(k):
    H = 'head'
    # helmet: a flattened casting, wider than deep, cut open at the front for the eye
    pr = [(.110, -.080), (.150, -.070), (.172, -.040), (.176, .000), (.168, .045), (.140, .085), (.090, .108), (.040, .116), (0, .118)]
    c = V((0, .045, .990))
    o = k.lathe(pr, (0, 0, 0), (0, 0, 1), 'hull', H, 32, up=(0, 1, 0), sharp=70)
    k.xform(o, T(c) @ Matrix.Diagonal((1, .82, 1, 1)))
    cut = k.cyl((0, .10, EYE.z), (0, .40, EYE.z), .1130, 'dark', H, 32, 0)
    k.cut(o, cut)
    # seam band and rivets round the brow
    b = k.lathe([(.1745, -.006), (.1800, -.005), (.1800, .005), (.1745, .006)], (0, 0, 0), (0, 0, 1), 'steel', H, 32, up=(0, 1, 0), cap=False)
    k.xform(b, T(c + V((0, 0, .004))) @ Matrix.Diagonal((1, .82, 1, 1)))
    cut = k.cyl((0, .10, EYE.z), (0, .40, EYE.z), .1130, 'dark', H, 24, 0)
    k.cut(b, cut)
    for i in range(9):
        a = math.radians(-125 + 250 * i / 8 + 180)
        k.bolt(c + V((math.sin(a) * .180, math.cos(a) * .180 * .82, .004)), (math.sin(a), math.cos(a), 0), .0062, 'steel', H, 'rivet', .004)
    # patch on the crown, with a dent under it
    k.box(c + V((.052, -.040, .098)), (.080, .062, .006), 'patchteal', H, .002, 1, rot(16, 26, 12))
    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
        r = rot(16, 26, 12)
        k.bolt(c + V((.052, -.040, .098)) + r @ V((x * .032, y * .023, .003)), r @ V((0, 0, 1)), .0046, 'steel', H, 'rivet', .003)
    # eye socket: deep steel ring with bolts, then the bezel
    k.lathe([(.1060, -.060), (.1130, -.060), (.1130, .012), (.1240, .014), (.1260, .018), (.1260, .034), (.1220, .038), (.1140, .038), (.1110, .034), (.1110, -.050)],
            EYE, (0, 1, 0), 'steel', H, 36, cap=False)
    for i in range(12):
        a = math.radians(30 * i + 15)
        k.bolt(EYE + V((math.cos(a) * .1190, .0375, math.sin(a) * .1190)), (0, 1, 0), .0052, 'dark', H, 'cap')
    # the eye itself, a ball with a stepped camera lens in it
    E = 'eye'
    def ball(r, a0, a1, n=8):
        return [(r * math.sin(math.radians(a0 + (a1 - a0) * i / n)), r * math.cos(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
    k.lathe(ball(.0980, 118, 42, 9), EYE, (0, 1, 0), 'dark', E, 32, cap=False)
    k.lathe([(.0656, .0728), (.0690, .0790), (.0690, .0880), (.0650, .0920), (.0600, .0920), (.0580, .0860)], EYE, (0, 1, 0), 'brass', E, 32, cap=False)
    k.lathe([(.0580, .0870), (.0570, .0720), (.0480, .0700), (.0480, .0640), (.0390, .0620), (.0390, .0560), (.0300, .0545)], EYE, (0, 1, 0), 'void', E, 28, cap=False, sharp=25)
    for r, y in ((.0575, .0745), (.0480, .0705), (.0390, .0625)):
        k.lathe([(r - .0012, y), (r - .0020, y + .0014), (r - .0042, y + .0002)], EYE, (0, 1, 0), 'cleansteel', E, 28, cap=False)
    # iris: glowing ring with a dark pupil and six blades
    k.lathe([(.0310, .0535), (.0140, .0520)], EYE, (0, 1, 0), 'iris', E, 28, cap=False)
    k.lathe([(.0142, .0524), (.0120, .0480), (0, .0480)], EYE, (0, 1, 0), 'void', E, 20, cap=False)
    k.lathe([(.0045, .0486), (0, .0490)], EYE + V((-.0045, 0, .0050)), (0, 1, 0), 'iris', E, 10, cap=False)
    for i in range(6):
        a = 60 * i
        k.box(EYE + rot(0, a, 0) @ V((0, .0532, .0225)), (.0020, .0010, .0150), 'void', E, 0, 1, rot(0, a + 28, 0))
    # lids: two steel shells that turn about the eye's horizontal axis, seen in the open position
    for n, s, op in (('lid_up', 1, 66), ('lid_lo', -1, 62)):
        bm = bmesh.new()
        r0, r1 = .1035, .1080
        na, nb = 14, 5
        g = [[None] * (nb + 1) for _ in range(na + 1)]
        lay = []
        for r in (r1, r0):
            rows = []
            for i in range(na + 1):      # across, ear to ear
                th = math.radians(-82 + 164 * i / na)
                row = []
                for j in range(nb + 1):  # from the lid edge back into the socket
                    ph = math.radians(s * (op + 78 * j / nb))
                    row.append(bm.verts.new(EYE + V((r * math.sin(th), r * math.cos(th) * math.cos(ph), r * math.cos(th) * math.sin(ph)))))
                rows.append(row)
            lay.append(rows)
        for i in range(na):
            for j in range(nb):
                bm.faces.new((lay[0][i][j], lay[0][i + 1][j], lay[0][i + 1][j + 1], lay[0][i][j + 1]))
                bm.faces.new((lay[1][i][j], lay[1][i][j + 1], lay[1][i + 1][j + 1], lay[1][i + 1][j]))
            bm.faces.new((lay[0][i][0], lay[1][i][0], lay[1][i + 1][0], lay[0][i + 1][0]))
        k.add(bm, 'hull' if s > 0 else 'hullred', n, 0)
    # hinge caps
    for s in (-1, 1):
        k.lathe([(.0170, 0), (.0170, .010), (.0140, .013), (0, .013)], EYE + V((s * .1240, .010, 0)), (s, 0, 0), 'brass', H, 16, cap=False)
    # visor over the eye, bent on one side
    o = k.prism([(.0, .0), (.052, -.006), (.054, -.001), (.0, .007)], -.108, .108, 'hull', H, .0015, 1)
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if abs(e.verts[0].co.x - e.verts[1].co.x) > .1], cuts=7, use_grid_fill=True)
    for v in bm.verts:   # wrapped round the socket like a cap peak
        u = v.co.x / .108
        v.co.y -= .020 * u * u
        v.co.z -= .046 * u * u
    bm.to_mesh(o.data)
    bm.free()
    k.xform(o, T(EYE + V((0, .030, .126))) @ rot(0, -4, 0))
    # side lamp, right
    p = c + V((.186, .030, .020))
    k.lathe([(.020, -.036), (.034, -.030), (.040, -.004), (.040, .022), (.036, .026), (.033, .026), (.031, .016)], p, (0, 1, 0), 'patchochre', H, 20)
    k.lathe([(.0320, .0165), (.020, .0190), (0, .0200)], p, (0, 1, 0), 'lamp', H, 18, cap=False)
    k.box(p + V((-.030, -.005, 0)), (.030, .020, .016), 'steel', H, .003, 1)
    for a in (0, 90):
        k.box(p + V((0, .0270, 0)), (.0030, .0024, .068), 'dark', H, .0006, 1, rot(0, a))
    # ear box on the left, whip aerial with a red rag
    p = V((-.160, .000, 1.020))
    k.box(p, (.040, .070, .060), 'patchgrey', H, .006, 2, rot(0, -8))
    for i in range(4):
        k.box(p + V((-.021, -.021 + i * .014, .002)), (.004, .005, .036), 'dark', H, .001, 1, rot(0, -8))
    k.lathe([(.0110, -.012), (.0110, .012), (.0070, .018), (.0050, .030)], (-.150, .000, 1.054), (0, 0, 1), 'brass', 'antenna', 12)
    k.tube([(-.150, 0, 1.070), (-.150, -.002, 1.130), (-.151, -.004, 1.190), (-.150, -.006, 1.240), (-.146, -.010, 1.290)], .0032, 'dark', 'antenna', 6, 3)
    k.lathe([(0, -.006), (.0060, 0), (0, .006)], (-.1455, -.010, 1.293), (0, 0, 1), 'dialred', 'antenna', 8, cap=False, sharp=90)
    bm = bmesh.new()   # rag: a two-sided strip
    n = 7
    for sd in (0, 1):
        rw = []
        for i in range(n + 1):
            u = i / n
            y = -.008 - .100 * u
            z = 1.238 - .030 * u + .008 * math.sin(u * 7)
            x = -.150 + .010 * math.sin(u * 5) + (.0012 if sd else 0)
            w = .021 * (1 - .35 * u) + (.004 if i % 2 else 0)
            rw.append((bm.verts.new((x, y, z + w * .5)), bm.verts.new((x + .004, y, z - w * .8))))
        for a, b in zip(rw, rw[1:]):
            bm.faces.new((a[0], b[0], b[1], a[1]) if sd else (a[1], b[1], b[0], a[0]))
    k.add(bm, 'rag', 'rag', 0)


def leg(k, s):
    sd = 'r' if s > 0 else 'l'
    m = lambda p: V((p.x * s, p.y, p.z))
    h, n, a = m(HIP), m(KNEE), m(ANK)
    th, sn, ft = f'thigh_{sd}', f'shin_{sd}', f'foot_{sd}'
    X = V((s, 0, 0))
    k.cyl(h - X * .030, h + X * .052, .052, 'hullred', th, 22, .004)
    k.lathe([(.030, 0), (.030, .006), (.020, .010), (0, .010)], h + X * .052, X, 'steel', th, 14, cap=False)
    d = (n - h)
    k.cyl(h + d * .15 + X * .006, h + d * .92 + X * .004, .036, 'dark', th, 16, .004, r2=.030)
    k.cyl(h + V((0, .040, -.030)) + X * .01, n + V((0, .028, .030)), .0105, 'cleansteel', th, 10)
    k.cyl(n - X * .040, n + X * .040, .037, 'steel', sn, 20, .004)
    k.bolt(n + X * .040, X, .014, 'dark', sn, 'hex', .008)
    # shin guard and piston
    d = a - n
    k.cyl(n + d * .12, n + d * .95, .027, 'dark', sn, 14, .003)
    g = k.box(n + d * .50 + V((0, .026, 0)), (.080, .034, .120), 'hull' if s > 0 else 'patchgrey', sn, .010, 2, rot(-25), (.86, 1))
    k.bolt(n + d * .28 + V((0, .045, .004)), (0, 1, .4), .0070, 'steel', sn, 'rivet', .004)
    k.cyl(n + V((0, -.034, -.010)), a + V((0, -.030, .020)), .0095, 'cleansteel', sn, 10)
    # foot: a stubby boot with a rubber sole
    k.cyl(a - X * .034, a + X * .034, .028, 'steel', ft, 16, .003)
    k.box(a + V((0, .024, -.030)), (.120, .180, .046), 'hullred', ft, .014, 2, None, (.80, .72))
    k.box(a + V((0, .026, -.0665)), (.134, .204, .032), 'rubber', ft, .008, 2)
    for i in range(4):
        k.box(a + V((0, -.052 + i * .052, -.0790)), (.138, .022, .012), 'rubber', ft, .003, 1)
    k.box(a + V((0, .112, -.052)), (.110, .030, .040), 'steel', ft, .008, 2)


def arm(k, s):
    sd = 'r' if s > 0 else 'l'
    m = lambda p: V((p.x * s, p.y, p.z))
    sh, el, wr = m(SH), m(EL), m(WR)
    C, U, F, H = f'shoulder_{sd}', f'upper_arm_{sd}', f'forearm_{sd}', f'hand_{sd}'
    X = V((s, 0, 0))
    k.cyl(sh - X * .100, sh - X * .030, .056, 'dark', C, 20, .005)
    # pauldron: thick dished plate
    o = k.lathe([(.030, .046), (.064, .038), (.088, .018), (.096, -.012), (.096, -.040), (.090, -.044), (.088, -.012)], sh + X * .010, X, 'patchochre' if s > 0 else 'hull', U, 24, sharp=60)
    k.lathe([(.024, .046), (.024, .054), (.014, .058), (0, .058)], sh + X * .010, X, 'steel', U, 14, cap=False)
    for i in range(6):
        a = math.radians(60 * i)
        k.bolt(sh + X * .050 + V((0, math.cos(a) * .052, math.sin(a) * .052)), X, .0056, 'steel', U, 'rivet', .004)
    d = el - sh
    k.cyl(sh + d * .10, sh + d * .92, .040, 'hullred', U, 18, .005, r2=.034)
    k.ring(sh + d * .55, d, .0365, .0050, .020, 'steel', U, 18)
    k.cyl(sh + d * .30 + V((0, .047, 0)), sh + d * .72 + V((0, .046, 0)), .0145, 'dark', U, 12, .002)
    k.cyl(sh + d * .70 + V((0, .046, 0)), el + V((0, .044, -.01)), .0080, 'cleansteel', U, 10)
    # elbow
    k.cyl(el - X * .046, el + X * .046, .043, 'steel', F, 22, .004)
    for q in (-1, 1):
        k.bolt(el + X * .046 * q, X * q, .016, 'dark', F, 'hex', .009)
    # forearm: heavier than the upper arm
    d = wr - el
    up = V((1, 0, 0))
    k.lathe([(.036, .020), (.056, .040), (.064, .070), (.064, .150), (.056, .176), (.046, .186)], el, d, 'hull' if s > 0 else 'patchteal', F, 22, up=up, sharp=50)
    k.ring(el + d.normalized() * .110, d, .0636, .0040, .016, 'steel', F, 22)
    k.lathe([(.046, .184), (.052, .188), (.052, .204), (.046, .208), (.040, .212)], el, d, 'brass', F, 20, up=up)
    k.hose([el + V((0, -.036, .050)), el + V((0, -.078, .010)), el + V((s * .010, -.082, -.060)), el + V((s * .008, -.050, -.120))], .0085, 'cable' if s < 0 else 'hose', F, seg=8, n=4, end='steel')
    if s < 0:  # welding torch folded along the left forearm
        q = el + V((-.058, .020, -.080))
        k.cyl(q, q + V((0, .016, -.120)), .0150, 'dark', F, 12, .003)
        k.cyl(q + V((0, .016, -.118)), q + V((0, .022, -.160)), .0080, 'copper', F, 10, .001)
        k.cyl(q + V((0, .0220, -.158)), q + V((0, .0235, -.172)), .0048, 'ceramic', F, 10, .001)
        k.ring(q + V((0, .008, -.060)), (0, .13, -1), .0150, .003, .012, 'brass', F, 12)
    # hand: palm block and three two-joint claws with rubber pads
    k.lathe([(.040, 0), (.046, .006), (.046, .030), (.038, .036)], wr + V((0, 0, .002)), (0, 0, -1), 'steel', H, 18)
    k.box(wr + V((0, 0, -.056)), (.096, .104, .050), 'dark', H, .012, 2)
    k.box(wr + V((s * .046, 0, -.054)), (.012, .070, .036), 'patchochre' if s < 0 else 'patchgrey', H, .004, 1)
    for i, c in enumerate('abc'):
        b1, b2 = f'claw_{c}1_{sd}', f'claw_{c}2_{sd}'
        p1, p2 = BONES[b1][1], BONES[b2][1]
        f = 1 if i < 2 else -1
        k.cyl(p1 - V((.018, 0, 0)), p1 + V((.018, 0, 0)), .0165, 'steel', b1, 14, .002)
        k.box((p1 + p2) / 2, (.026, .024, .052), 'hullred' if i < 2 else 'steel', b1, .005, 1, rot(math.degrees(math.atan2(p2.y - p1.y, p1.z - p2.z))))
        k.cyl(p2 - V((.016, 0, 0)), p2 + V((.016, 0, 0)), .0135, 'steel', b2, 12, .002)
        k.prism([(p2.y - .010 * f, p2.z), (p2.y + .012 * f, p2.z), (p2.y + .010 * f, p2.z - .030), (p2.y - .010 * f, p2.z - .064), (p2.y - .018 * f, p2.z - .062), (p2.y - .012 * f, p2.z - .030)],
                p2.x - .0125, p2.x + .0125, 'steel', b2, .003, 1)
        k.box((p2.x, p2.y - .0125 * f, p2.z - .036), (.022, .008, .034), 'rubber', b2, .002, 1, rot(-10 * f))


# --- animation -----------------------------------------------------------------------------------------------------
class FK(anim.Animator):
    """Every bone's rest frame is the world frame, so rotations read as pitch (x), yaw (z) and roll (y)."""

    def __init__(self, arm):
        super().__init__(arm, None, {})
        self.L = {n: (p, V(q)) for n, (p, q) in BONES.items()}

    def frame(self, c, t, i, sp):
        P = c.pose(t)
        W = {}
        for b in self.order:
            pa, at = self.L[b]
            v = np.zeros(6)
            q = P.get(b)
            if q is not None:
                q = np.atleast_1d(np.array(q, float))
                v[3:3 + len(q)] = q[:3] if len(q) <= 3 else q[3:6]
                if len(q) == 6:
                    v[:3], v[3:] = q[:3], q[3:]
            loc = (at - self.L[pa][1]) if pa else at
            base = W[pa] if pa else Matrix()
            ex, ey, ez = v[3:]
            if b in NOD:
                ex = -ex
            W[b] = base @ T(loc) @ T(V(v[:3])) @ (Matrix.Rotation(math.radians(ez), 4, 'Z') @ Matrix.Rotation(math.radians(ex), 4, 'X') @ Matrix.Rotation(math.radians(ey), 4, 'Y'))
        for s, x in (('l', -1), ('r', 1)):
            g = P.get(f'plant_{s}')
            if g is None:
                continue
            self.leg_ik(W, s, x, *g)
        # soles never sink
        return W

    def leg_ik(self, W, s, x, target, pitch, yaw=0, roll=0):
        """Ankle to a world target; the knee bends forwards in the plane through the hip."""
        th, sn, ft = f'thigh_{s}', f'shin_{s}', f'foot_{s}'
        h = W['hips'] @ (self.L[th][1] - self.L['hips'][1])
        a = V(target)
        l1, l2 = (KNEE - HIP).length, (ANK - KNEE).length
        d = a - h
        L = min(d.length, (l1 + l2) * .999)
        d = d.normalized()
        ca = max(-1, min(1, (l1 * l1 + L * L - l2 * l2) / (2 * l1 * L)))
        fwd = W['hips'].to_3x3() @ V((x * .15, 1, 0))
        n = (fwd - d * fwd.dot(d)).normalized()
        kn = h + d * (l1 * ca) + n * (l1 * math.sqrt(1 - ca * ca))
        an = h + d * L

        def orient(p, q, r0, r1):
            """Rotation carrying the rest direction r0->r1 onto p->q, keeping sideways sideways."""
            def fr(y, xh):
                y = y.normalized()
                z = xh.cross(y).normalized()
                return Matrix((y.cross(z), y, z)).transposed()
            side = W['hips'].to_3x3() @ V((1, 0, 0))
            m = (fr(q - p, side) @ fr(r1 - r0, V((1, 0, 0))).transposed()).to_4x4()
            m.translation = p
            return m
        mx = lambda p: V((p.x * x, p.y, p.z))
        W[th] = orient(h, kn, mx(HIP), mx(KNEE))
        W[sn] = orient(kn, an, mx(KNEE), mx(ANK))
        f = rot(pitch, roll, yaw)
        f.translation = an
        W[ft] = f


NOD = ('hips', 'torso', 'neck', 'head', 'eye', 'antenna', 'rag')     # for these, positive x in a pose means bowing forwards


class PClip(Clip):
    def __init__(self, name, length, pose, loop=False, marks=None):
        super().__init__(name, length, loop=loop, marks=marks)
        self.pose = pose


FOOT = {'l': V((-ANK.x, ANK.y, ANK.z)), 'r': V((ANK.x, ANK.y, ANK.z))}


def K(*ks):
    """Track from (time, value...) keys."""
    ks = [(k[0], k[1] if len(k) == 2 else k[1:]) for k in ks]
    return lambda t: curve(ks, t)


def blink(t, *ts):
    """0..1 lid closure for quick blinks."""
    return max([0.] + [max(0., 1 - abs(t - a) / .075) ** .6 if abs(t - a) < .075 else 0. for a in ts])


def lids(up, lo, b=0., tilt=0.):
    """up, lo: 0 open .. 1 shut. The lids meet a little below the middle of the eye."""
    u, l = up + (1 - up) * b, lo + (1 - lo) * b
    return {'lid_up': (-u * 70 - 6, tilt, 0), 'lid_lo': (l * 58, tilt * .6, 0)}


def stand(P, dz=0., dx=0., dy=0., spread=0.):
    P['hips'] = (dx, dy, dz, *P.get('hips_r', (0, 0, 0)))
    P.setdefault('plant_l', (FOOT['l'] + V((-spread, 0, 0)), 0, 6))
    P.setdefault('plant_r', (FOOT['r'] + V((spread, 0, 0)), 0, -6))
    return P


def hang(P, l=(0, 0, 0), r=(0, 0, 0), el=24, er=24, claw=18):
    """Arms at rest, a little forward and out. Offsets are added."""
    P['upper_arm_l'] = (6 + l[0], 7 + l[1], l[2])
    P['upper_arm_r'] = (6 + r[0], -7 + r[1], r[2])
    P['forearm_l'] = (el, 0, 0)
    P['forearm_r'] = (er, 0, 0)
    claws(P, 'l', claw)
    claws(P, 'r', claw)
    return P


def claws(P, s, c):
    """c: 0 open .. 40 shut."""
    for n in 'ab':
        P[f'claw_{n}1_{s}'] = (12 - c * .8, 0, 0)
        P[f'claw_{n}2_{s}'] = (-c * .8, 0, 0)
    P[f'claw_c1_{s}'] = (-12 + c * .8, 0, 0)
    P[f'claw_c2_{s}'] = (c * .8, 0, 0)


def whip(P, t, a=2., f=2.2):
    P['antenna'] = (a * math.sin(2 * math.pi * f * t), a * .7 * math.sin(2 * math.pi * f * t + 1.1), 0)
    P['rag'] = (-10 + 3 * a * math.sin(2 * math.pi * f * t - 1.2), 0, 4 * a * math.sin(2 * math.pi * f * t - .6))
    return P


def clips():
    out = []

    def add(name, L, loop=False, marks=None):
        def dec(f):
            out.append(PClip(name, L, f, loop, marks))
            return f
        return dec

    @add('idle', 4., True)
    def _(t):
        s = wave(t, 4)
        P = hang({}, (1.5 * s, 0, 0), (1.5 * wave(t, 4, 1, -.06), 0, 0), 24 + 2 * wave(t, 4, 1, -.12), 24 + 2 * wave(t, 4, 1, -.15))
        P['torso'] = (1.0 * s, 0, 0)
        P['neck'] = (0, 0, .004 * wave(t, 4, 1, -.1), -1.0 * s, 0, 0)
        P['head'] = (1.5 * wave(t, 4, 1, -.2), 1.5 * wave(t, 4, 1, .2), 3 * wave(t, 4, 1, .35))
        P['eye'] = (2 * wave(t, 4, 2, .1), 0, 3 * wave(t, 4, 1, .4))
        P.update(lids(.12 + .02 * s, .10, blink(t, 1.3, 3.35)))
        return stand(whip(P, t, 1., 2.25), -.006 + .004 * s)

    @add('idle_look', 5., True)
    def _(t):
        y = float(K((0, 0), (.55, 0), (.85, 48), (1.7, 44), (2.05, 40), (2.4, -42), (3.5, -46), (4.0, 0), (5, 0))(t)[0])
        ey = float(K((0, 0), (.45, 0), (.60, 24), (.9, 4), (2.0, 0), (2.12, -26), (2.45, -4), (3.65, 0), (3.78, 18), (4.1, 0), (5, 0))(t)[0])
        ti = float(K((0, 0), (1.0, 0), (1.35, 13), (1.95, 13), (2.3, -4), (2.9, -10), (3.5, -10), (4.0, 0), (5, 0))(t)[0])
        P = hang({}, (0, 0, y * .10), (0, 0, y * .10), 26, 26)
        P['torso'] = (0, 0, y * .28)
        P['neck'] = (0, 0, y * .30)
        P['head'] = (float(K((0, 0), (.9, -4), (1.4, 5), (2.4, -6), (3.0, 7), (4, 0), (5, 0))(t)[0]), ti, y * .42)
        P['eye'] = (0, 0, ey)
        sq = float(K((0, .10), (1.0, .10), (1.35, .38), (1.9, .38), (2.1, .05), (2.6, .05), (2.9, .30), (3.4, .30), (3.7, .1), (5, .10))(t)[0])
        P.update(lids(sq, sq * .9, blink(t, .55, 2.08, 3.72)))
        return stand(whip(P, t, 1.6, 2.2), -.006 - .006 * abs(y) / 48, .012 * y / 48)

    def gait(name, L, stride, lift, bob, lean, armsw, crouch, duty, extra):
        def f(t):
            u = t / L
            P = {}
            for s, ph in (('l', 0.), ('r', .5)):
                q = (u + ph) % 1.
                x = 1 if s == 'r' else -1
                if q < duty:                     # planted, sliding back under the body
                    k = q / duty
                    y, z = stride * (.5 - k), 0.
                    pit = 9 * max(0, 1 - k / .16) - 22 * max(0, (k - .72) / .28) ** 1.5
                    z += .040 * max(0, (k - .72) / .28) ** 1.5 + .008 * max(0, 1 - k / .16)
                else:
                    k = (q - duty) / (1 - duty)
                    e = k * k * (3 - 2 * k)
                    y, z = stride * (-.5 + e), lift * math.sin(math.pi * k) + .040 * (1 - k) ** 2 + .008 * k ** 3
                    pit = -22 * (1 - k) ** 1.4 + 9 * k ** 2 + 8 * math.sin(math.pi * k)
                P[f'plant_{s}'] = (FOOT[s] + V((-.030 * x, y, z)), pit, -5 * x)
            w1, w2 = math.sin(2 * math.pi * u), math.cos(2 * math.pi * u)
            b2 = math.cos(4 * math.pi * u + extra)
            P['hips_r'] = (lean * .3, 4.5 * math.sin(2 * math.pi * u + .5), 7 * w2)
            P['torso'] = (lean + 1.6 * b2, -5.5 * math.sin(2 * math.pi * u + .35), -13 * w2 * armsw / 24)
            P['neck'] = (-lean * .5 - 1.0 * b2, 2.0 * w1, 4 * w2)
            P['head'] = (-lean * .5 - 1.8 * math.cos(4 * math.pi * u - .7), 3.0 * w1, 5 * w2)
            P['eye'] = (0, 0, 0)
            hang(P, (-armsw * w2, 2, 0), (armsw * w2, -2, 0), 30 + armsw * .5 * max(0, -w2) + lean, 30 + armsw * .5 * max(0, w2) + lean, 26)
            P['antenna'] = (-lean * .4 + 5 * math.cos(4 * math.pi * u - 1.4), 5 * w1, 0)
            P['rag'] = (-14 + 10 * math.cos(4 * math.pi * u - 2.4), 0, 12 * w1)
            return stand(P, crouch + bob * b2, .020 * math.sin(2 * math.pi * u + .15) * -1, .0)
        return f
    wk = gait('walk', .9, .36, .055, .011, 5, 20, -.020, .60, .6)
    rn = gait('run', .56, .56, .10, .020, 17, 34, -.034, .44, 1.2)
    add('walk', .9, True, {'step_l': 0., 'step_r': .45, 'speed': round(.36 / (.9 * .60), 3)})(lambda t: {**wk(t), **lids(.10, .08)})
    add('run', .5667, True, {'step_l': 0., 'step_r': .2833, 'speed': round(.56 / (.56 * .44), 3)})(lambda t: {**rn(t * .56 / .5667), **lids(.02, .16)})

    @add('talk_a', 3., True)   # dry explanation: one hand turns over, head nods on the beats
    def _(t):
        g = float(K((0, 0), (.35, 1), (.8, .8), (1.15, 1.08), (1.7, .85), (2.2, .2), (3, 0))(t)[0])
        nod = 5 * bump(t, .3, .09) + 4 * bump(t, 1.05, .09) + 6 * bump(t, 1.95, .1)
        P = hang({}, (4 * g, 0, 0), (34 * g, -10 * g, 12 * g), 26 + 6 * g, 26 + 58 * g, 18)
        P['hand_r'] = (10 * g, -70 * g + 14 * wave(t, 3, 3) * g, 0)
        claws(P, 'r', 18 - 16 * g)
        P['torso'] = (-1.5 * g + .4 * nod, 0, -5 * g)
        P['neck'] = (-nod * .4, 0, 3 * g)
        P['head'] = (2 - nod, 5 * g, 4 * g + 3 * wave(t, 3, 2))
        P['eye'] = (0, 0, 3 * wave(t, 3, 1, .3))
        P.update(lids(.16 - .10 * bump(t, 1.05, .15), .12 + .04 * wave(t, 3, 2), blink(t, .9, 2.35)))
        return stand(whip(P, t, 2., 8 / 3), -.006, .008 * g)

    @add('talk_b', 3., True)   # objection: both hands up, shrug, lid half down
    def _(t):
        g = float(K((0, 0), (.30, 1.1), (.45, .96), (1.35, 1), (1.6, .35), (1.9, .55), (2.5, 0), (3, 0))(t)[0])
        P = hang({}, (20 * g, 24 * g, -10 * g), (20 * g, -24 * g, 10 * g), 26 + 62 * g, 26 + 62 * g, 18 - 16 * g)
        P['hand_l'] = (0, 62 * g, 0)
        P['hand_r'] = (0, -62 * g, 0)
        P['shoulder_l'] = (0, 0, .024 * g, 0, 0, 0)
        P['shoulder_r'] = (0, 0, .024 * g, 0, 0, 0)
        P['torso'] = (-4 * g, 0, 0)
        P['neck'] = (0, 0, -.016 * g, 0, 0, 0)
        P['head'] = (4 * g, -11 * g, float(K((0, 0), (.5, 0), (.72, 9), (.94, -9), (1.16, 8), (1.4, 0), (3, 0))(t)[0]))
        P['eye'] = (-4 * g, 0, 0)
        P.update(lids(.14 + .30 * g, .10 + .16 * g, blink(t, .25, 1.75), 5 * g))
        return stand(whip(P, t, 2., 8 / 3), -.006 - .006 * g)

    @add('point', 1.6, False, {'extended': .42})
    def _(t):
        g = float(K((0, 0), (.14, -.10), (.42, 1.06), (.54, .98), (1.15, 1), (1.6, 0))(t)[0])
        P = hang({}, (-6 * g, 3 * g, 0), (80 * g, -4 * g, -6 * g), 26 - 6 * g, 26 - 16 * g, 18)
        for n, c in (('a', 4), ('b', 40), ('c', 40)):   # one claw out, the others folded
            v = 18 + (c - 18) * max(0, min(1, g))
            f = 1 if n != 'c' else -1
            P[f'claw_{n}1_r'] = (f * (12 - v * .8), 0, 0)
            P[f'claw_{n}2_r'] = (-f * v * .8, 0, 0)
        P['torso'] = (3 * g, 0, 16 * g)
        P['neck'] = (0, 0, -6 * g)
        P['head'] = (-2 * g, 3 * g, -8 * g)
        P.update(lids(.10 - .08 * g, .10, blink(t, .10)))
        return stand(whip(P, t, 1 + 3 * bump(t, .4, .1), 2.5), -.006 - .010 * abs(g), .010 * g, .012 * g)

    @add('work', 4., True, {'spark_on': .5, 'spark_off': 3.2})   # crouched, left torch arm welding, right shading the eye
    def _(t):
        j = 1 if .5 < t < 3.2 else 0   # torch lit: small tremor
        w = float(K((0, 0), (.5, 0), (3.2, 1), (3.55, 0), (4, 0))(t)[0])
        fl = float(K((0, 1), (.42, 1), (.55, 0), (3.1, 0), (3.35, 1), (4, 1))(t)[0])
        P = {'hips_r': (6, 0, 0)}
        hang(P, (40 + 1.5 * wave(t, 4, 9) * j, 2, -22 + 14 * w), (56, -2, 26), 62 + 1.0 * wave(t, 4, 11) * j, 66, 30)
        P['hand_l'] = (-24, 0, 0)
        P['hand_r'] = (0, -20, 0)
        P['torso'] = (20 + .8 * wave(t, 4), 0, 4 - 6 * w)
        P['neck'] = (6, 0, 0)
        P['head'] = (12 - 14 * fl, 7 - 6 * w, 6 - 10 * w)
        P['eye'] = (6, 0, 2 - 5 * w)
        P.update(lids(.58 - .42 * fl + .03 * wave(t, 4, 17) * j, .50 - .36 * fl, blink(t, .30, 3.6)))
        P['plant_l'] = (FOOT['l'] + V((-.035, .090, 0)), 0, 10)
        P['plant_r'] = (FOOT['r'] + V((.040, -.060, .012)), -12, -12)
        return stand(whip(P, t, 1.2, 2.25), -.085, 0, -.030)

    @add('startled', 1.2, False, {'peak': .12})
    def _(t):
        g = float(K((0, 0), (.10, 1.1), (.22, .92), (.45, .95), (.95, .10), (1.2, 0))(t)[0])
        h = bump(t, 0, .10)
        P = hang({}, (52 * g, 26 * g, -14 * g), (46 * g, -26 * g, 14 * g), 26 + 64 * g, 26 + 70 * g, 18 - 18 * g)
        P['hand_l'], P['hand_r'] = (-30 * g, 0, 0), (-30 * g, 0, 0)
        P['torso'] = (-14 * g, 0, 5 * g)
        P['neck'] = (0, -.010 * g, .022 * g, -4 * g, 0, 0)
        P['head'] = (-7 * g + 2 * ringing(t, .2, 7, 5), 4 * g, -7 * g)
        P['eye'] = (0, 0, float(K((0, 0), (.30, 0), (.38, 14), (.52, -14), (.70, 6), (.9, 0))(t)[0]))
        u = float(K((0, .10), (.08, -.10), (.75, -.08), (1.2, .12))(t)[0])
        P.update(lids(u, u, blink(t, .60, .80)))
        P['plant_l'] = (FOOT['l'] + V((-.020 * g, -.075 * min(1, max(0, (t - .03) / .14)) * (1 if t < .7 else max(0, 1 - (t - .7) / .3)), .05 * bump(t, .02, .06) + .035 * bump(t, .72, .10))), 4 * g, 8)
        return stand(whip(P, t, 1 + 12 * math.exp(-4 * t), 5), -.006 + .028 * h - .030 * g * (t > .1), 0, -.035 * g)

    @add('sad', 4., True)
    def _(t):
        s = wave(t, 4)
        P = hang({}, (7, -2, 6), (7, 2, -6), 10 + 1.5 * s, 10 + 1.5 * s, 24)
        P['shoulder_l'], P['shoulder_r'] = (0, .006, -.016, 0, 4, 0), (0, .006, -.016, 0, -4, 0)
        P['torso'] = (11 + 1.2 * s, 0, 2)
        P['neck'] = (0, .012, -.012, 12, 0, 0)
        P['head'] = (20 + 1.5 * wave(t, 4, 1, -.1), -7, -6 + 2.5 * wave(t, 4, 1, .3))
        P['eye'] = (8 - 10 * bump(t, 2.3, .35), 0, -4)
        P.update(lids(.46 - .10 * bump(t, 2.3, .35), .05, blink(t, 1.0, 1.25) * .9, -12))
        P['antenna'] = (14 + 1.5 * s, 8, 0)
        P['rag'] = (-34, 0, 6 + 3 * s)
        return stand(P, -.022 + .003 * s, .004, .006)

    @add('brave_pose', 2.4, False, {'planted': .50})   # steps up, squares off, taps chest plate with a fist
    def _(t):
        g = float(K((0, 0), (.20, -.12), (.50, 1.06), (.66, .98), (2.05, 1), (2.4, 0))(t)[0])
        tap = float(K((0, 0), (.80, 0), (.98, .72), (1.06, 1), (1.14, .78), (1.24, 1), (1.40, .70), (1.7, 0), (2.4, 0))(t)[0])
        P = hang({}, (-14 * g, 30 * g, 0), (-14 * g + 50 * tap, -30 * g + 10 * tap, 58 * tap), 26 + 58 * g, 26 + 58 * g + 22 * tap, 18 + 22 * g)
        P['hand_l'] = (0, 0, 0)
        P['torso'] = (-8 * g + 2 * bump(t, 1.06, .05) + 2 * bump(t, 1.24, .05), 0, -8 * g)
        P['neck'] = (0, 0, .012 * g, -3 * g, 0, 0)
        P['head'] = (-5 * g, 0, 10 * g)
        P.update(lids(.12 + .22 * g, .10 + .10 * g, blink(t, .30), -5 * g))
        st = max(0, min(1, (t - .24) / .26)) * (1 - max(0, min(1, (t - 2.08) / .26)))
        P['plant_r'] = (FOOT['r'] + V((.055 * st, .085 * st, .06 * math.sin(math.pi * st) if 0 < st < 1 else 0)), 0, -6 - 10 * st)
        P['plant_l'] = (FOOT['l'] + V((-.030 * st, -.030 * st, 0)), 0, 8 + 6 * st)
        return stand(whip(P, t, 1 + 6 * bump(t, .5, .12), 3.3), -.006 - .018 * g + .010 * bump(t, .3, .1), .010 * g, .015 * g)

    @add('hit', .5, False)
    def _(t):
        a, r = bump(t, 0, .045), ringing(t, .12, 5, 10)
        P = hang({}, (-24 * a + 6 * r, 16 * a, 0), (-18 * a + 6 * r, -20 * a, 0), 26 + 22 * a, 26 + 26 * a, 14)
        P['torso'] = (-15 * a + 4 * r, 7 * a, 12 * a)
        P['neck'] = (8 * a, 0, 0)
        P['head'] = (13 * a - 5 * r, -9 * a, -14 * a)
        P.update(lids(.12 + .85 * bump(t, 0, .07), .10 + .85 * bump(t, 0, .07)))
        return stand(whip(P, t, 1 + 14 * math.exp(-7 * t), 6), -.006 - .030 * a, -.012 * a, -.040 * a)

    # -- down: knocked on his back against his own bottles, lids fall. revive reverses with effort
    def fallen(g, t, twitch=0.):
        """g 0 standing .. 1 slumped sitting on the ground, legs out."""
        e = max(0, min(1.05, g))
        P = hang({}, (-6 * e, 34 * e, 0), (4 * e, -30 * e, 0), 26 + 4 * e, 26 - 12 * e, 18 - 10 * e)
        P['hips_r'] = (-20 * e, 6 * e, 5 * e)
        P['torso'] = (13 * e, 5 * e, 0)
        P['neck'] = (12 * e, 0, 0)
        P['head'] = (26 * e + twitch * 3, 15 * e, -8 * e)
        for s, x in (('l', -1), ('r', 1)):
            P[f'plant_{s}'] = (FOOT[s] + V((x * .075 * e, (.200 if s == 'l' else .150) * e, .030 * math.sin(math.pi * min(1, e)) + .012 * e)), 34 * e, -5 * x - x * 20 * e)
        return stand(P, -.006 - .255 * e, .0, -.075 * e)

    @add('down', 1.5, False, {'land': .62})
    def _(t):
        g = float(K((0, 0), (.12, .10), (.30, .22), (.62, 1.0), (.72, .965), (.84, 1.), (1.5, 1.))(t)[0])
        P = fallen(g, t)
        k_ = bump(t, 0, .07)
        P['torso'] = tuple(np.array(P['torso']) + np.array((-18 * k_ + 5 * ringing(t, .62, 5, 7), 0, 10 * k_)))
        P['head'] = tuple(np.array(P['head']) + np.array((-16 * bump(t, .10, .16) + 8 * ringing(t, .64, 4, 5), 0, 0)))
        u = float(K((0, .10), (.08, .9), (.20, .1), (.75, .15), (.95, .75), (1.05, .5), (1.35, 1.0), (1.5, 1.))(t)[0])
        P.update(lids(u, u * .9))
        fl = max(0., 1 - g * .7)
        P['upper_arm_l'] = tuple(np.array(P['upper_arm_l']) + np.array((60 * bump(t, .12, .18), 30 * bump(t, .1, .2), 0)))
        P['upper_arm_r'] = tuple(np.array(P['upper_arm_r']) + np.array((52 * bump(t, .16, .18), -30 * bump(t, .1, .2), 0)))
        return whip(P, t, 1 + 10 * bump(t, .62, .12) if t < 1.3 else 10 * bump(t, .62, .12) * max(0, 1.5 - t) / .2, 4)

    @add('revive', 2.2, False, {'eye_open': .45, 'stand': 1.75})
    def _(t):
        g = float(K((0, 1), (.75, 1.0), (.95, 1.03), (1.25, .55), (1.40, .58), (1.78, -.03), (1.95, .02), (2.2, 0))(t)[0])
        P = fallen(max(g, 0), t)
        if g < 0:
            P['hips'] = (0, 0, -.006 + .03 * -g, 0, 0, 0)
        ju = ringing(t, .28, 9, 6)
        P['head'] = tuple(np.array(P['head']) * float(K((0, 1), (.40, 1), (.62, .35), (2.2, .35))(t)[0] if t < .62 else .35 + .65 * 0) + np.array((5 * ju, 0, float(K((0, 0), (.62, 0), (.75, 16), (.95, -14), (1.15, 0))(t)[0]))))
        push = float(K((0, 0), (.75, 0), (.98, 1), (1.35, .85), (1.75, 0), (2.2, 0))(t)[0])
        P['upper_arm_l'] = tuple(np.array(P['upper_arm_l']) + np.array((-22 * push, 0, 0)))
        P['upper_arm_r'] = tuple(np.array(P['upper_arm_r']) + np.array((-26 * push, 0, 0)))
        P['torso'] = tuple(np.array(P['torso']) + np.array((14 * push + 4 * ju, 0, 0)))
        u = float(K((0, 1), (.28, 1), (.34, .6), (.40, .95), (.50, .15), (.70, .35), (.9, .05), (2.2, .12))(t)[0])
        P.update(lids(u, u * .9, blink(t, .82, 1.9)))
        return whip(P, t, 6 * math.exp(-3 * abs(t - 1.75)) + 5 * bump(t, .28, .1), 5)

    @add('sit', 4., True)      # on a crate-high ledge (0.26 m), forearms on knees, feet flat
    def _(t):
        s = wave(t, 4)
        P = {'hips_r': (-4, 0, 0)}
        hang(P, (24, -2, 4), (28, 2, -8), 34 + 1.0 * s, 30 + 1.2 * wave(t, 4, 1, -.1), 24)
        P['torso'] = (15 + 1.0 * s, 0, 0)
        P['neck'] = (-4, 0, 0)
        P['head'] = (-4 + 1.5 * wave(t, 4, 1, -.15), 3 * wave(t, 4, 1, .1), 9 * float(K((0, 0), (.8, 0), (1.2, 1), (2.4, .9), (2.9, -.4), (3.6, 0), (4, 0))(t)[0]))
        P['eye'] = (0, 0, 8 * float(K((0, 0), (.75, 0), (.95, 1), (1.4, 0), (2.35, 0), (2.55, -1), (3, 0), (4, 0))(t)[0]))
        P.update(lids(.22, .12, blink(t, .9, 2.5)))
        P['plant_l'] = (FOOT['l'] + V((-.030, .150, 0)), 0, 8)
        P['plant_r'] = (FOOT['r'] + V((.030, .185, 0)), 0, -10)
        return stand(whip(P, t, .8, 2.25), -.115, 0, -.060)
    return out


def door_clips():
    """For the measuring door in the Kettle. They go into a file of their own, tully_door.glb, so that tully.glb need not be built again."""
    out = []

    def add(name, L, marks=None):
        def dec(f):
            out.append(PClip(name, L, f, False, marks))
            return f
        return dec

    @add('tall', 3.2)      # one metre thirty, if everything helps
    def _(t):
        g = float(K((0, 0), (.16, -.35), (.62, 1.08), (.80, 1), (3.2, 1))(t)[0])
        P = hang({}, (-8 * g, -3 * g, 0), (-8 * g, 3 * g, 0), 24 - 16 * g, 24 - 16 * g, 18 + 10 * g)
        P['torso'] = (-5 * g, 0, 0)
        P['neck'] = (0, 0, .022 * g, -4 * g, 0, 0)
        P['head'] = (-5 * g, 0, 0)
        P.update(lids(.12 - .10 * g, .10 - .06 * g, blink(t, .10, 2.1)))
        P['plant_l'] = (FOOT['l'] + V((.030 * g, 0, 0)), 0, 6 - 6 * g)
        P['plant_r'] = (FOOT['r'] + V((-.030 * g, 0, 0)), 0, -6 + 6 * g)
        return stand(whip(P, t, 1 + 3 * bump(t, .62, .12), 2.5), -.006 + .010 * g)

    @add('foot', 4.4, {'down': 2.75})      # looks at it, lifts it, turns it to be seen, points, and puts it down
    def _(t):
        look = float(K((0, 0), (.40, 1), (2.95, 1), (3.35, 0), (4.4, 0))(t)[0])
        w = float(K((0, 0), (.30, 0), (.62, 1), (2.70, 1), (3.10, 0), (4.4, 0))(t)[0])      # weight on the left leg
        up = float(K((0, 0), (.55, 0), (.72, .15), (1.10, 1.06), (1.25, 1), (2.35, 1), (2.60, .45), (2.75, 0), (4.4, 0))(t)[0])
        show = float(K((0, 0), (1.15, 0), (1.45, 1), (1.85, -1), (2.20, 0), (4.4, 0))(t)[0])
        pt = float(K((0, 0), (.80, 0), (1.25, 1.05), (1.40, 1), (2.45, 1), (2.90, 0), (4.4, 0))(t)[0])
        clank = ringing(t, 2.75, 6, 9)
        P = {'hips_r': (3 * w, -5 * w, 0)}
        hang(P, (-6 * w, 14 * w, 0), (34 * pt, -9 * pt, 10 * pt), 26 + 8 * w, 26 - 14 * pt, 18)
        for n, c in (('a', 4), ('b', 40), ('c', 40)):   # one claw out, the others folded
            v = 18 + (c - 18) * max(0, min(1, pt))
            f = 1 if n != 'c' else -1
            P[f'claw_{n}1_r'] = (f * (12 - v * .8), 0, 0)
            P[f'claw_{n}2_r'] = (-f * v * .8, 0, 0)
        P['torso'] = (12 * look, 4 * w, -5 * w)
        P['neck'] = (5 * look, 0, 0)
        P['head'] = (22 * look + 2 * clank, 0, -9 * look)
        P['eye'] = (6 * look, 0, -4 * show)
        P.update(lids(.14, .10, blink(t, .20, 2.95, 3.9)))
        P['plant_r'] = (FOOT['r'] + V((.035 * up, .205 * up, .150 * up)), 26 * up, -6 - 8 * up + 24 * show)
        return stand(whip(P, t, 1.5 + 5 * bump(t, 2.78, .10), 2.5), -.006 - .012 * w, -.055 * w, -.012 * w)
    return out


def armature():
    ad = bpy.data.armatures.new('tully_rig')
    ob = bpy.data.objects.new('tully', ad)
    bpy.context.scene.collection.objects.link(ob)
    bake.select(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, (p, q) in BONES.items():
        e = ad.edit_bones.new(n)
        e.head, e.tail = q, q + V((0, .06, 0))
        e.roll = 0
        if p:
            e.parent = ad.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    for b in ob.pose.bones:
        b.rotation_mode = 'QUATERNION'
    return ob


class W:   # what fp.build_model expects
    ID, EMIT, SIZE, MARGIN = ID, EMIT, 2048, .0018
    BONES = {n: 0 for n in BONES}
    DETAIL = .58
    SPLIT = [*BONES, 'plates']    # baked apart from the hull just under them, which would read as wear
    model = staticmethod(model)


def build_anim():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    arm = armature()
    with bpy.data.libraries.load(os.path.join(bake.CACHE, ID + '.blend')) as (a, b):
        b.objects = ['weapon']
    ob = b.objects[0]
    ob.name = ob.data.name = 'tully_mesh'
    bpy.context.scene.collection.objects.link(ob)
    bake.set_final(ob, bake.final_material(ID, True, EMIT))
    gp, gt = ob.vertex_groups['plates'], ob.vertex_groups['torso']
    gt.add([v.index for v in ob.data.vertices if any(g.group == gp.index for g in v.groups)], 1., 'REPLACE')
    ob.vertex_groups.remove(gp)
    fp.skin(ob, arm)
    fp.empty('eye_light', arm, 'eye', T(EYE + V((0, .10, 0))))
    fp.empty('torch_tip', arm, 'forearm_l', T(V((-EL.x - .058, EL.y + .0435, EL.z - .255))) @ rot(-90))
    fp.empty('chest', arm, 'torso', T((0, .26, .68)))
    an = FK(arm)
    cl = clips()
    first = None
    meta = {'id': ID, 'fps': 30, 'height': 1.2, 'radius': .34, 'head_bone': 'head', 'clips': {}, 'nodes': {'eye_light': 'eye', 'torch_tip': 'forearm_l', 'chest': 'torso'}, 'seat_height': .26}
    for c in cl:
        act = an.bake(c)
        first = first or act
        m = c.marks
        meta['clips'][c.name] = {'length': round(c.length, 4), 'loop': c.loop, **{a: round(b, 4) for a, b in m.items()}}
        print('clip', c.name, c.length)
    arm.animation_data_create()
    arm.animation_data.action = first
    ob.data.calc_loop_triangles()
    meta['tris'] = len(ob.data.loop_triangles)
    print('tris', meta['tris'])
    fp.export(os.path.join(fp.OUT, ID + '.glb'))
    with open(os.path.join(fp.OUT, ID + '.json'), 'w') as f:
        json.dump(meta, f, indent=1)
        f.write('\n')


def build_door():
    """The skeleton and the clips of door_clips() alone; one triangle keeps the skeleton a skeleton."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    arm = armature()
    me = bpy.data.meshes.new('none')
    me.from_pydata([(0, 0, .4), (.001, 0, .4), (0, .001, .4)], [], [(0, 1, 2)])
    ob = bpy.data.objects.new('none', me)
    bpy.context.scene.collection.objects.link(ob)
    for n in BONES:
        ob.vertex_groups.new(name=n).add([0, 1, 2], 1. if n == 'hips' else 0., 'REPLACE')
    fp.skin(ob, arm)
    an = FK(arm)
    acts = [an.bake(c) for c in door_clips()]
    arm.animation_data_create()
    arm.animation_data.action = acts[0]
    fp.export(os.path.join(fp.OUT, 'tully_door.glb'))


if __name__ == '__main__':
    a = [x for x in sys.argv[sys.argv.index('--') + 1:] if not x.startswith('--')] or ['model', 'anim']
    if 'model' in a:
        fp.build_model(W)
    if 'anim' in a:
        build_anim()
    if 'door' in a:
        build_door()
