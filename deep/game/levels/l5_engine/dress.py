"""Lamps, props, signs, small stories. Hard white where Halden works in the east, nothing but her own light in the west."""
import math

import numpy as np

import dress_east
import dress_west
import heart as H
import parts as P
from parts import MAT, at
from heart import stand
from play import HOOKS, IRONS, POST
from solids import Mesh, euler, smooth_path
from steel import S60, E60, rig

WHITE, COLD, TEAL, ROSE = "dbe8f4", "9cc4ee", "4fe0c0", "d8705a"
SIZE = dict(s_deeper=(7.2, 1.35), s_feed=(1.8, 0.6), s_=(1.3, 0.91))


def p3(p): return tuple(float(v) for v in p)


def sign(m, name, x, y, z, yaw, posts=0.0, scale=1.0):
    """A plate whose face looks along -Z of yaw. y: its middle."""
    w, h = next(v for k, v in SIZE.items() if name.startswith(k)); w *= scale; h *= scale; k = Mesh()
    k.box("steel_dark", (w + 0.06, h + 0.06, 0.03), (0, 0, 0.02)); k.quad(MAT + name, w, h, (0, 0, -0.004))
    for s in (-1, 1) if posts else ():
        k.beam("steel_dark", (s * w * 0.4, -posts, 0.06), (s * w * 0.4, h * 0.45, 0.06), (0.06, 0.06), grime=0.4)
    m.merge(k, (x, y, z), yaw)


def build(L):
    lights(L); m = Mesh(); signs(L, m); post(L, m); last_words(m); L.mesh(m, solid=False, name="Signs"); dress_east.build(L); dress_west.build(L); air(L)


def aim(p, q):
    d = np.array(q, float) - np.array(p, float); return dict(yaw=math.degrees(math.atan2(-d[0], -d[2])), pitch=math.degrees(math.atan2(d[1], math.hypot(d[0], d[2]))))


def lights(L):
    # The heart lights the room itself (EngineHeart). This is what stands against it.
    for p, q, e in ((rig(37, -4.5, 36), rig(20, -3, 17), 26), (rig(37, 4.5, 36), rig(19, 3, 17), 26)):
        L.light("flood", *p3(p), **aim(p, q), reach=46, energy=e, color=WHITE, fog=1.6, priority=4)
    for l in (-6.6, 6.6): p = rig(27.0, l, 20.2); L.light("flood", *p3(p), **aim(p, H.WOUND), reach=24, energy=12, color=COLD, fog=0.8, priority=2)
    L.light("emergency", *p3(rig(33, 0, 49.6)), reach=22, energy=4.0, style="alarm")
    # Balcony and tunnel: dim and soft, so the first look out is the bright thing
    L.light("fill", 0, 26.4, 80, reach=9, energy=1.1, color=TEAL); L.light("fill", 0.5, 26.2, 69, reach=8, energy=1.3, color="80d0a0"); L.light("fill", 0, 28.5, 52, reach=10, energy=0.8, color=ROSE)
    L.light("caged", 6.6, 26.6, 50.6, reach=9, energy=3.2, color="ffd9a0", style="dying")
    # East: cold pools with dark between
    for p, r, e in (((14.4, 26.4, 38.6), 9, 4.0), ((22.4, 23.8, 32.6), 10, 4.5), ((26.6, 20.6, 36.2), 8, 3.2)): L.light("caged", *p, reach=r, energy=e, color=WHITE)
    for z, yaw in ((3.0, -100), (13.5, -80), (24.0, -70)): p = (42.3, 22.4, z); L.light("flood", *p, **aim(p, (35, 17, z + 1)), reach=18, energy=9, color=WHITE, fog=0.7, priority=2)
    L.light("fill", 36, 21.5, 13, reach=16, energy=1.4, color=COLD)
    L.light("desk", 36.4, 18.82, 38.8, yaw=30); L.light("caged", 34, 21.2, 34, reach=9, energy=4.2, color="ffc98a", shadow="on"); L.light("caged", 49.5, 21.6, 29.5, reach=7, energy=3.0, color="ffc98a")
    # Control deck: the only calm, warm-white room
    L.light("caged", 38.0, 23.0, -9.8, reach=10, energy=4.2, color=WHITE); L.light("caged", 38.0, 23.0, -18, reach=10, energy=4.2, color=WHITE); L.light("screen", 42.0, 21.4, -14.0, yaw=-90, reach=5, energy=1.4)
    for phi, y in ((131, 20.6), (146, 14.6), (158, 9.6)): q = at(phi, 38.8, y); L.light("caged", *p3(q), reach=12, energy=4.4, color=WHITE)
    # Vein to the crown, crown
    for p in ((46, 23.4, -27), (36, 31.5, -39.5), (24, 38.6, -43)): L.light("bio", *p, reach=9, energy=2.0, color=TEAL)
    L.light("amber", 33.4, 32.0, -47, reach=6, energy=2.4)
    for x, z, r in ((9.4, -11.6, 14), (9.4, 6.8, 13), (-5.8, 5.0, 11)): L.light("caged", x, 43.4, z, reach=r, energy=6.5, color=WHITE, priority=1)
    L.light("fill", 2, 46, -30, reach=14, energy=1.6, color=COLD)
    # Separator: sodium above dark machines, white at the wheel
    L.light("caged", 13.2, 8.2, -36.5, reach=13, energy=5.5, color=WHITE); L.light("spot", 16, 11.4, -53.5, pitch=-90, reach=12, energy=14, angle=34, color="d4ecc8", fog=1.0, priority=2)
    L.light("flood", 26.6, 11.2, -61.8, **aim((26.6, 11.2, -61.8), (21, 8, -61.5)), reach=13, energy=8, color=WHITE); L.light("caged", 6.6, 9.6, -43, reach=11, energy=4, color="d4ecc8", style="flicker"); L.light("fill", 16, 8, -47, reach=13, energy=1.5, color=COLD)
    L.light("bio", -4, 5.0, -48.6, reach=9, energy=2.0, color=TEAL)
    # West: growths and nothing else
    for p, r, e in ((at(-24, 45, 27.6), 10, 2.4), (at(-37, 44.4, 29.6), 10, 2.2), (at(-51, 44.2, 32), 11, 2.4), (at(-66, 51.5, 33.6), 9, 2.2), (at(-88, 51.5, 35.4), 9, 2.2), (at(-79, 68.5, 35.4), 7, 1.8)): L.light("bio", *p3(p), reach=r, energy=e, color=TEAL)
    for phi, r, y in ((-114, 47, 37), (-101, 47, 37)): L.light("bio", *p3(at(phi, r, y)), reach=13, energy=3.0, color="58b0ff")
    # The auricle: acid green from below, violet at the back
    L.light("fill", -60, 9.6, -1, reach=12, energy=2.2, color="b8e060"); L.light("fill", -72, 10.6, 5, reach=11, energy=2.4, color="b8e060"); L.light("bio", -76, 13.5, -3, reach=12, energy=2.4, color="a070ff"); L.light("fill", -68.4, 18, -11.4, reach=12, energy=2.0, color=TEAL)
    L.light("amber", 2.4, 15.2, 47.6, reach=6, energy=1.6)
    # The ring: rim lights low on the wall so whoever stands there is a shape
    for phi, r, y in ((-160, 36, 6), (-124, 37, 6), (-84, 37, 6), (-48, 36, 5), (-12, 36, 5)): L.light("bio", *p3(at(phi, r, y)), reach=15, energy=3.0, color=TEAL if phi % 24 else "58b0ff")
    for phi in (28, 60, 92): q = at(phi, 38, 10.0); L.light("flood", *p3(q), **aim(q, at(phi, 25, 0)), reach=26, energy=11, color=COLD, fog=0.9, priority=2)
    q = at(125, 37, 8); L.light("flood", *p3(q), **aim(q, at(130, 26, 1)), reach=24, energy=9, color=COLD, fog=0.8)
    # Way out: every place in its own colour, warmer and lighter as it climbs
    for p, r, e, c in (((0, 45.6, -39), 9, 2.4, "ffb098"), ((5, 48.2, -55), 9, 2.4, TEAL), ((14, 53, -70), 10, 2.4, TEAL), ((22, 62, -84), 24, 4.0, "ffd2a0"), ((31, 54, -78), 12, 3.0, "40e0d0"), ((12, 54, -92), 12, 2.8, "ff9a70"), ((3, 53.4, -100), 9, 2.2, "a070ff"), ((-12, 60, -114), 10, 2.4, TEAL)): L.light("fill", *p, reach=r, energy=e, color=c)
    for p, r, e, c in (((-28, 62, -128), 24, 1.4, "8a78e0"), ((-28, 98, -128), 20, 3.0, "ffe0b0"), ((-55, 86.4, -131), 10, 2.4, TEAL)): L.light("fill", *p, reach=r, energy=e, color=c)
    L.light("shaft", -28, 103, -128, reach=52, energy=110, angle=16, fog=3, color="ffe0b8", priority=4); L.light("shaft", -80, 122, -132, reach=44, energy=110, angle=17, fog=3, color="bfe4ff", priority=3); L.light("fill", -80, 88, -132, reach=22, energy=3.0, color="40c8e0"); L.light("fill", -80, 108, -132, reach=22, energy=3.0, color="a0d8f0"); L.light("fill", -72.4, 111, -150, reach=10, energy=2.2, color="ffcf9a")
    L.light("fill", -66, 108, -174, reach=20, energy=1.2, color="d89a70"); L.light("fill", -66, 140, -174, reach=22, energy=2.6, color="ffc080"); L.light("shaft", -66, 166, -174, reach=62, energy=130, angle=11, fog=3, color="ffc27a", priority=4)
    for p in (0, 45, 100, 155): 
        from escape import bore
        q = bore(p, 13.5, 114.5 + (p + 8) / 213 * 15); L.light("caged", *p3(q), reach=13, energy=5, color="ffd9a0")


def signs(L, m):
    sign(m, "s_lookout", -4.6, 25.3, 46.6, 200, posts=1.2); sign(m, "s_auto", *p3(rig(26.8, 7.2, 18.7)), 60 + 200, posts=1.6); sign(m, "s_hands", 33.2, 18.6, 25.9, 0, posts=1.6)
    sign(m, "s_valves", 40.0 - 0.07, 21.7, -12.0, 90, scale=0.9); sign(m, "s_feed1", 14.0, 8.05, -39.86, 180, scale=1.2); sign(m, "s_noise", 41.0, 21.6, -8.16, 0); sign(m, "s_lost", 47.4, 19.5, 33.0, 0)
    sign(m, "s_feed3", 8.6, 42.7, 6.3, 0 + 25, posts=2.7); sign(m, "s_feed2", *p3(at(-79, 40.6, 10.6)), 102, posts=2.6)


def model(L, path, x, y, z, yaw=0, glow=None, name=None, **set):
    """A piece that is not in the baked kit yet, from res://models."""
    L.node("EngineProp", (x, y, z), yaw, path=path, **({"glow": glow} if glow else {}), **set)


def post(L, m):
    """Dr Vance's last listening post, on the shoulder of the heart. The yellow lamp means what it always means."""
    x, y, z = POST; k = Mesh()
    for s in (-1, 1):
        k.rod("brass", (s * 1.05, -0.05, 0.28), (s * 1.0, 1.95, 0.0), 0.022, 8); k.rod("brass", (s * 1.05, -0.05, -0.28), (s * 1.0, 1.95, 0.0), 0.022, 8)
    k.rod("brass", (-1.08, 1.92, 0.0), (1.08, 1.92, 0.0), 0.024, 10)
    for c, up in HOOKS: k.rod("steel", ((c - 3.5) * 0.29, 1.92, 0.0), ((c - 3.5) * 0.29, 0.92 + up * 0.065, 0.0), 0.006, 5)
    k.rod("cable_yellow", (-1.5 * 0.29, 1.92, 0.0), (-1.5 * 0.29, 1.80, 0.02), 0.012, 6)    # the hook with nothing on it but wool
    k.box("wood", (1.56, 0.03, 0.12), (0, 0.16, 0.45), bevel=0.006, grime=0.3)
    for s in (-0.7, 0.7): k.rod("brass", (s, 0.15, 0.45), (s * 1.45, 0.42, 0.21), 0.012, 6); k.rod("brass", (s, 0.15, 0.42), (s, -0.05, 0.36), 0.012, 6)
    m.merge(k, POST, 180)
    on = lambda dx, dz, up=0.0: (x + dx, stand(x + dx, z + dz) + up, z + dz)
    model(L, "props/vance_rug", *on(0.3, -1.5, 0.02), 172); L.piece("chair", *on(0.2, -1.7), 172); L.piece("crate_wood_small", *on(1.5, -0.9), 20); model(L, "props/flashcards", *on(1.5, -0.85, 0.46), 14)
    model(L, "props/tape_recorder", *on(-1.5, -1.0), 160); model(L, "props/jar_glow", *on(-1.9, -0.5), 0, "58e0b0", energy=0.7, reach=3.5); L.piece("mug", *on(0.75, -1.75), 30)
    # the lamp, on a hook of its own
    m.tube("steel_dark", [(x + 1.35, y, z - 0.35), (x + 1.35, y + 1.9, z - 0.35), (x + 1.25, y + 2.1, z - 0.5), (x + 1.05, y + 2.02, z - 0.6)], 0.02, 8); L.light("caged", x + 1.05, y + 1.85, z - 0.6, color="ffcf3a", energy=3.4, reach=9, priority=3)


def last_words(m):
    """What holds the seven irons at the wound, and the shelf the cards lean on."""
    c = rig(13.6, 0, 18.2); to = lambda x, y, z: c + S60 * x + (0, y, 0) + E60 * z
    q = [to(*IRONS[i * 3:i * 3 + 3]) for i in range(7)]; arc = [to(-1.5, -0.62, 0.30)] + [p + (0, 0.17, 0) - E60 * 0.10 for p in q] + [to(0.62, 1.40, -0.1)]
    m.tube("steel_dark", smooth_path([np.array(p) for p in arc], 0.1), 0.045, 8, grime=0.4)
    for p in q: m.rod("steel_dark", p + (0, 0.17, 0) - E60 * 0.10, p + (0, 0.05, 0), 0.02, 6)
    s = to(1.55, 0.08, 0.32); m.box("steel_dark", (1.62, 0.04, 0.20), s, 48, bevel=0.01, grime=0.4)
    for l in (0.95, 2.15): m.rod("steel_dark", to(l, 0.06, 0.32), to(l * 0.86, -0.5, -0.1), 0.03, 6)


def air(L):
    for x, y, z, size, n in ((0, 20, 26, 26, 160), (24, 12, 0, 26, 120), (-26, 12, 0, 26, 160), (0, 5, 0, 30, 120)): L.effect("spores", x, y, z, size=(size, 14, size), amount=n)
