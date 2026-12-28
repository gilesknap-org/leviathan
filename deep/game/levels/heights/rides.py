"""Moving things. Each is a mesh called part__<name>, modelled round its own origin; the scripts pick them up by name (Heights.part)."""
import math

import numpy as np

from front import heart, lattice
from make import ball, box, bulbs, cone, drum, quad, rail, rod, steps, string, wall
from palette import M
from signs import sign
from solids import Mesh, euler

HUB = (-42.0, 13.0, -1.0); R = 10.5; HANG = 2.1
CAROUSEL = (-24.0, 0.0, 9.2)


def part(L, name):
    m = Mesh(); L.mesh(m, solid=False, name="part__" + name); return m


def build(L, B):
    wheel(L, B); carousel(L, B); swan(L); sun(L); car(L); gate(L); floats(L); ducks(L); haldie(L); strength(L, B); small(L); people(L); dodgems(L, B)


def wheel(L, B):
    x, y, z = HUB; s = B("wheel_stand", "metal"); m = part(L, "wheel"); a = B("wheel_air", solid=False)
    for sx in (-2.3, 2.3):
        for sz in (-5.2, 5.2):
            s.beam(M("coral"), (x + sx * 1.25, 0, z + sz), (x + sx, y, z), (0.55, 0.55)); box(s, "white", (x + sx * 1.25 - 0.6, 0, z + sz - 0.6), (x + sx * 1.25 + 0.6, 0.35, z + sz + 0.6), 0.04)
        for u in (0.3, 0.55, 0.78):
            q = 5.2 * (1 - u); rod(s, "white", (x + sx * (1.25 - 0.25 * u), y * u, z - q), (x + sx * (1.25 - 0.25 * u), y * u, z + q), 0.07, 8)
        bulbs(a, [(x + sx * 1.38, 0.6, z - 5.2 * 0.95), (x + sx * 1.1, y, z), (x + sx * 1.38, 0.6, z + 5.2 * 0.95)], 0.7, 0.07)
    s.rod(M("gold"), (x - 2.7, y, z), (x + 2.7, y, z), 0.3, 16)
    # Boarding steps either side of the lowest car
    for sx in (-1, 1):
        lo, hi = sorted((x + sx * 1.18, x + sx * 2.35)); box(s, "deck", (lo, 0, z - 2.0), (hi, 0.4, z + 2.0), 0.02); lo, hi = sorted((x + sx * 2.35, x + sx * 2.75)); box(s, "deck", (lo, 0, z - 1.2), (hi, 0.2, z + 1.2), 0.02)
    # The turning part: axis along x
    n = 12
    for sx in (-1.05, 1.05):
        for r, t in ((R, 0.09), (R - 0.75, 0.05)):
            m.tube(M("white"), [(sx, r * math.cos(k), r * math.sin(k)) for k in np.linspace(0, 2 * math.pi, 97)], t, 6)
        for i in range(n * 2):
            k = math.pi * i / n; p = np.array([sx, R * math.cos(k), R * math.sin(k)]); q = np.array([sx, (R - 0.75) * math.cos(k + 0.13), (R - 0.75) * math.sin(k + 0.13)]); rod(m, "white", p, q, 0.03, 5)
        for i in range(n):
            k = 2 * math.pi * i / n; rod(m, ["coral", "butter", "mint"][i % 3], (sx * 0.8, 0.5 * math.cos(k), 0.5 * math.sin(k)), (sx, R * math.cos(k), R * math.sin(k)), 0.06, 6)
        drum_x(m, sx, 1.4, "coral"); drum_x(m, sx * 1.06, 0.9, "butter")
        bulbs(m, [(sx * 1.12, (R + 0.02) * math.cos(k), (R + 0.02) * math.sin(k)) for k in np.linspace(0, 2 * math.pi, 97)], 0.52, 0.08)
        for i in range(n):
            k = 2 * math.pi * i / n; bulbs(m, [(sx * 1.08, 1.6 * math.cos(k), 1.6 * math.sin(k)), (sx * 1.1, (R - 0.9) * math.cos(k), (R - 0.9) * math.sin(k))], 0.95, 0.065)
    for i in range(n):
        k = 2 * math.pi * i / n; rod(m, "steel", (-1.05, R * math.cos(k), R * math.sin(k)), (1.05, R * math.cos(k), R * math.sin(k)), 0.06, 8)
    # Cars, in three colours: hung from their origin, floor at -HANG
    for c in ("coral", "butter", "mint"):
        g = part(L, "gondola_" + c); f = -HANG
        box(g, "deck_z", (-0.92, f - 0.08, -0.85), (0.92, f, 0.85), 0.02)
        for z_ in (-0.85, 0.85):
            box(g, c, (-0.92, f, z_ - 0.04), (0.92, f + 0.95, z_ + 0.04), 0.03); box(g, "white", (-0.95, f + 0.95, z_ - 0.06), (0.95, f + 1.02, z_ + 0.06), 0.02); box(g, "cream", (-0.7, f + 0.4, z_ * 0.66 - 0.18), (0.7, f + 0.46, z_ * 0.66 + 0.18), 0.02)
        for x_ in (-0.92, 0.92):
            for a0, b0 in ((-0.85, -0.45), (0.45, 0.85)):
                box(g, c, (x_ - 0.03, f, a0), (x_ + 0.03, f + 0.95, b0), 0.02)
            for z_ in (-0.8, 0.8):
                rod(g, "white", (x_, f, z_), (x_, -0.35, z_ * 0.9), 0.03, 6)
        for k in range(10):
            t0, t1 = 2 * math.pi * k / 10, 2 * math.pi * (k + 1) / 10; quad(g, [c, "white"][k % 2], [(1.35 * math.cos(t0), -0.42, 1.3 * math.sin(t0)), (1.35 * math.cos(t1), -0.42, 1.3 * math.sin(t1)), (0, 0.06, 0)], (math.cos(t0), 1, math.sin(t0)), both=True)
        bulbs(g, [(1.36 * math.cos(t), -0.45, 1.31 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 11)], 0.5, 0.05); rod(g, "steel", (-0.2, 0, 0), (0.2, 0, 0), 0.1, 8)
    # Control booth
    b = B("booth", "wood"); bx, bz = -36.0, 6.0
    box(b, "deck", (bx - 1.3, 0, bz - 1.3), (bx + 1.3, 0.16, bz + 1.3)); wall(b, "coral", (bx - 1.2, bz + 1.2), (bx + 1.2, bz + 1.2), 0.16, 2.5, 0.1, [(0.4, 2.0, 0.9, 1.9)], "white"); wall(b, "coral", (bx + 1.2, bz - 1.2), (bx + 1.2, bz + 1.2), 0.16, 1.15, 0.1); wall(b, "coral", (bx - 1.2, bz - 1.2), (bx - 0.6, bz - 1.2), 0.16, 1.15, 0.1); wall(b, "coral", (bx + 0.6, bz - 1.2), (bx + 1.2, bz - 1.2), 0.16, 1.15, 0.1)
    for sx in (-1.2, 1.2):
        for sz in (-1.2, 1.2):
            rod(b, "white", (bx + sx, 0.1, bz + sz), (bx + sx, 2.6, bz + sz), 0.06)
    for k in range(4):
        box(b, ["butter", "coral"][k % 2], (bx - 1.6 + k * 0.4, 2.55 + k * 0.22, bz - 1.6 + k * 0.4), (bx + 1.6 - k * 0.4, 2.77 + k * 0.22, bz + 1.6 - k * 0.4), 0.03)
    box(b, "steel", (bx - 0.5, 0.16, bz + 0.65), (bx + 0.5, 1.0, bz + 1.1), 0.03); sign(a, "wheel", (-42, 3.6, 5.5), back="coral"); sign(a, "restart", (bx - 1.27, 1.5, bz - 0.1), yaw=90, scale=0.8, back="white"); box(b, "coral", (bx - 1.24, 0.16, bz - 0.9), (bx - 1.16, 1.15, bz + 1.2), 0.01)
    for x_ in (-44.2, -39.8):
        rod(a, "white", (x_, 0, 5.4), (x_, 4.0, 5.4), 0.06)
    pass


def drum_x(m, x, r, mat):
    m.cyl(M(mat), r, 0.12, (x + 0.06, 0, 0), rot=euler(z=90), seg=28)


def carousel(L, B):
    m = part(L, "carousel"); r = 4.5
    m.cyl(M("deck"), r, 0.26, (0, 0.04, 0), seg=36); m.lathe(M("coral"), [(r, 0.04), (r + 0.06, 0.04), (r + 0.06, 0.32), (r, 0.32)], seg=36, wear=0)
    for i in range(12):
        t0, t1 = 2 * math.pi * i / 12, 2 * math.pi * (i + 1) / 12; mid = (t0 + t1) / 2; P = lambda R_, y, t: (R_ * math.cos(t), y, R_ * math.sin(t))
        quad(m, ["cream", "rose"][i % 2], [P(1.2, 0.3, t0), P(1.2, 0.3, t1), P(1.2, 3.6, t1), P(1.2, 3.6, t0)], P(1, 0, mid)); box_c = M("gold")
        quad(m, "screen_glow" if i % 3 == 0 else "sky", [P(1.24, 1.2, t0 + 0.08), P(1.24, 1.2, t1 - 0.08), P(1.24, 2.7, t1 - 0.08), P(1.24, 2.7, t0 + 0.08)], P(1, 0, mid))
        for (a, ya), (b, yb) in (((r + 0.4, 3.6), (2.4, 4.5)), ((2.4, 4.5), (0.5, 5.9))):
            quad(m, ["coral", "cream"][i % 2], [P(a, ya, t0), P(a, ya, t1), P(b, yb, t1), P(b, yb, t0)], (math.cos(mid), 1.4, math.sin(mid)), both=True)
        quad(m, ["butter", "coral"][i % 2], [P(r + 0.4, 3.6, t0), P(r + 0.4, 3.6, t1), P(r + 0.4, 3.15, t1), P(r + 0.4, 3.15, t0)], P(1, 0, mid), both=True); m.lathe(box_c, [(0, 0), (0.28, 0.04), (0.3, 0.1), (0, 0.12)], P(r + 0.42, 3.4, mid), rot=euler(z=-90, y=-math.degrees(mid)), seg=12, wear=0)
    ball(m, "gold", 0.4, (0, 6.1, 0)); bulbs(m, [((r + 0.44) * math.cos(t), 3.12, (r + 0.44) * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 49)], 0.4, 0.06)
    for i in range(12):
        t = 2 * math.pi * i / 12; bulbs(m, [((r + 0.3) * math.cos(t), 3.7, (r + 0.3) * math.sin(t)), (2.4 * math.cos(t), 4.6, 2.4 * math.sin(t))], 0.4)
    # Pit ponies: helmets, lamps, no tails to speak of
    for c in ("white", "butter", "sky", "rose"):
        h = part(L, "pony_" + c); rod(h, "gold", (0, -1.2, 0), (0, 2.4, 0), 0.035, 10)
        ball(h, c, 0.36, (0, 0, 0.05), (0.72, 0.8, 1.5)); ball(h, c, 0.27, (0, 0.04, -0.4), (0.9, 1.1, 1)); ball(h, c, 0.3, (0, 0.02, 0.46), (0.95, 1, 1))
        h.tube(M(c), [(0, 0.1, -0.45), (0, 0.42, -0.62), (0, 0.66, -0.7)], [0.22, 0.16, 0.13], 12); ball(h, c, 0.17, (0, 0.72, -0.8), (0.85, 0.95, 1.3)); ball(h, c, 0.115, (0, 0.62, -0.99), (0.95, 0.95, 1.1)); ball(h, "ink", 0.022, (0.055, 0.63, -1.1), detail=1); ball(h, "ink", 0.022, (-0.055, 0.63, -1.1), detail=1)
        for s in (-1, 1):
            ball(h, "white", 0.05, (s * 0.12, 0.78, -0.86), (0.6, 1, 1), 1); ball(h, "ink", 0.026, (s * 0.145, 0.78, -0.88), (0.6, 1, 1), 1); cone(h, c, 0.05, 0.14, (s * 0.09, 0.86, -0.68), 8)
            for zz, bend in ((-0.42, -0.24), (0.52, 0.2)):
                h.tube(M(c), [(s * 0.15, -0.1, zz), (s * 0.17, -0.42, zz + bend * (1 if s > 0 else 0.3)), (s * 0.17, -0.72, zz + bend * (0.4 if s > 0 else 1.2))], [0.11, 0.065, 0.05], 8); ball(h, "ink", 0.075, (s * 0.17, -0.77, zz + bend * (0.4 if s > 0 else 1.2)), (1, 0.6, 1.1), 1)
        h.lathe(M("red"), [(0, 0.17), (0.08, 0.16), (0.16, 0.07), (0.17, 0.0), (0.22, -0.01), (0, -0.01)], (0, 0.84, -0.76), seg=14, wear=0); ball(h, "bulb", 0.05, (0, 0.93, -0.92), detail=1)
        h.lathe(M("coral"), [(0, 0.0), (0.3, 0.0), (0.33, 0.04), (0, 0.05)], (0, 0.27, 0.06), seg=14, squash=1.25, wear=0); h.tube(M("gold"), [(0, 0.1, 0.72), (0, 0.05, 0.95), (0, -0.25, 1.02)], [0.07, 0.09, 0.03], 8)
        for k in range(5):
            ball(h, "gold", 0.08, (0, 0.42 + k * 0.09, -0.46 - k * 0.055), detail=1)
    x, _, z = CAROUSEL; a = B("carousel_air", solid=False); s = B("carousel_step", "wood"); s.lathe(M("butter"), [(0, 0), (r + 0.3, 0), (r + 0.3, 0.05), (0, 0.05)], (x, 0, z), seg=36, wear=0)
    b = (-28.9, 0, 4.4); box(s, "coral", (b[0] - 0.4, 0, b[2] - 0.3), (b[0] + 0.4, 1.05, b[2] + 0.3), 0.04); [rod(a, "white", (b[0] + q, -0.1, 4.2), (b[0] + q, 2.6, 4.2), 0.07) for q in (-1.6, 1.6)]; sign(a, "carousel", (b[0], 2.5, 4.14), yaw=0, back="coral", scale=0.85)


def swan(L):
    m = part(L, "swan")                                                    # faces -z, deck at 0, water at -0.18
    m.lathe(M("white"), [(0, -0.55), (0.55, -0.5), (0.85, -0.2), (0.9, 0.1), (0.8, 0.42), (0.7, 0.42), (0.72, 0.05), (0, 0.0)], seg=24, squash=1.75, wear=0)
    for s in (-1, 1):                                                      # wings are the arm rests
        for k in range(4):
            ball(m, "white" if k % 2 == 0 else "cream", 0.42 - k * 0.05, (s * (0.82 + k * 0.03), 0.42 + k * 0.1, 0.1 + k * 0.36), (0.32, 0.75, 1.35))
    ball(m, "white", 0.4, (0, 0.32, 1.45), (1.1, 0.7, 0.9)); cone_at = [(0, 0.2, -1.2), (0, 0.7, -1.62), (0, 1.3, -1.56), (0, 1.85, -1.28), (0, 2.28, -1.3), (0, 2.5, -1.6)]
    from solids import smooth_path
    m.tube(M("white"), smooth_path(cone_at, 0.12), [0.46, 0.3, 0.2, 0.17, 0.17, 0.17], 16); ball(m, "white", 0.27, (0, 2.52, -1.62), (0.9, 0.88, 1.2)); m.lathe(M("orange"), [(0.15, 0), (0.14, 0.1), (0.07, 0.36), (0, 0.42)], (0, 2.46, -1.88), rot=euler(x=-100), seg=12, wear=0); ball(m, "ink", 0.1, (0, 2.55, -1.92), (1.1, 0.6, 0.6), 1)
    for s in (-1, 1):
        ball(m, "ink", 0.05, (s * 0.2, 2.62, -1.74), detail=1); ball(m, "ink", 0.018, (s * 0.24, 2.7, -1.7), detail=1); rod(m, "ink", (s * 0.22, 2.69, -1.8), (s * 0.25, 2.73, -1.6), 0.012, 5)
    box(m, "coral", (-0.62, 0.0, 0.25), (0.62, 0.4, 0.75), 0.06); box(m, "coral", (-0.62, 0.4, 0.68), (0.62, 0.98, 0.84), 0.06); heart(m, "red", 0, 0.7, 0.86, 0.2, 0)
    m.tube(M("red"), [(0.0 + 0.24 * math.cos(t), 1.32 + 0.05 * math.sin(2 * t), -1.56 + 0.24 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 20)], 0.05, 6)


def sun(L):
    m = part(L, "sun"); ball(m, "sun", 2.6, (0, 0, 0), (1, 1, 0.35), 3)       # face towards +z, then turned by the script
    for i in range(16):
        t = 2 * math.pi * i / 16; a, b = (3.0, 4.3) if i % 2 else (3.0, 3.8); d = 0.16
        quad(m, "sun", [(a * math.cos(t - d), a * math.sin(t - d), 0), (a * math.cos(t + d), a * math.sin(t + d), 0), (b * math.cos(t), b * math.sin(t), 0)], (0, 0, 1), both=True)
    f = part(L, "sun_face")
    for s in (-1, 1):
        ball(f, "ink", 0.3, (s * 0.85, 0.55, 0.88), (0.75, 1.25, 0.4)); ball(f, "coral", 0.4, (s * 1.45, -0.35, 0.72), (1, 0.7, 0.3))
    f.tube(M("ink"), [(1.15 * math.cos(t), -0.05 + 0.95 * math.sin(t), 0.9 - 0.1 * abs(math.cos(t))) for t in np.linspace(math.pi * 1.12, math.pi * 1.88, 16)], 0.09, 8); m2 = f; rod(m2, "brass", (0, 2.4, 0), (0, 5.4, 0), 0.09, 8)


def car(L):
    m = part(L, "cablecar"); w, h, d = 1.7, 2.7, 2.0                          # floor at 0, its gate to the south
    box(m, "deck_z", (-w, -0.14, -d), (w, 0, d), 0.02); box(m, "red", (-w - 0.05, -0.5, -d - 0.05), (w + 0.05, -0.14, d + 0.05), 0.08); box(m, "cream", (-w - 0.1, h, -d - 0.1), (w + 0.1, h + 0.16, d + 0.1), 0.05); box(m, "red", (-w * 0.7, h + 0.16, -d * 0.7), (w * 0.7, h + 0.36, d * 0.7), 0.08)
    for x in (-w, w):
        box(m, "red", (x - 0.05, 0, -d), (x + 0.05, 0.95, d), 0.02); box(m, "cream", (x - 0.05, h - 0.35, -d), (x + 0.05, h, d), 0.02)
        for z in (-d, -d / 3, d / 3, d):
            rod(m, "cream", (x, 0, z), (x, h, z), 0.06, 8)
    box(m, "red", (-w, 0, -d - 0.05), (w, 0.95, -d + 0.05), 0.02); box(m, "cream", (-w, h - 0.35, -d - 0.05), (w, h, -d + 0.05), 0.02)
    for s in (-1, 1):
        box(m, "red", (s * w - (0.6 if s > 0 else 0), 0, d - 0.05), (s * w + (0 if s > 0 else 0.6), 0.95, d + 0.05), 0.02); box(m, "timber", (s * 1.15 - 0.4, 0.42, -d + 0.2), (s * 1.15 + 0.4, 0.5, -0.4), 0.02)
        for z in (-d + 0.4, -0.6):   # what the seat stands on, and what ties it to the wall
            rod(m, "steel", (s * 0.82, -0.01, z), (s * 0.82, 0.43, z), 0.022, 8); rod(m, "steel", (s * 0.82, 0.4, z), (s * (w - 0.03), 0.4, z), 0.02, 8)
    m.beam(M("steel"), (0, h + 0.3, 0), (0, h + 1.75, 0), (0.16, 0.3)); box(m, "steel", (-0.24, h + 1.55, -0.8), (0.24, h + 1.85, 0.8), 0.04)
    bulbs(m, [(-w, h + 0.1, d + 0.12), (w, h + 0.1, d + 0.12)], 0.35); bulbs(m, [(-w, h + 0.1, -d - 0.12), (w, h + 0.1, -d - 0.12)], 0.35)
    g = part(L, "cargate"); box(g, "brass", (-1.1, 0.1, -0.03), (1.1, 0.16, 0.03)); box(g, "brass", (-1.1, 0.95, -0.03), (1.1, 1.03, 0.03)); [rod(g, "brass", (-1.1 + i * 0.22, 0.1, 0), (-1.1 + i * 0.22, 1.0, 0), 0.02, 6) for i in range(11)]


def gate(L):
    """One leaf of the gate in the turnstile, from its post at z 0 to the middle, and the lamps that come on round it when it opens."""
    m = part(L, "gateleaf"); lattice(m, 0, 0, 0.95, 0.03, 4.36, 0.19); ball(m, "butter", 0.04, (-0.05, 1.05, 0.88))
    n = part(L, "gatelamps")
    for z in (-0.98, 0.98):
        rod(n, "brass", (-0.12, 1.12, z), (-0.12, 4.3, z), 0.02, 6)
        for y in np.linspace(1.3, 4.1, 9):
            ball(n, "bulb", 0.055, (-0.16, y, z), detail=1)
    rod(n, "brass", (-0.12, 4.3, -0.98), (-0.12, 4.3, 0.98), 0.02, 6)
    for z in np.linspace(-0.75, 0.75, 6):
        ball(n, "bulb", 0.055, (-0.16, 4.3, z), detail=1)


def floats(L):
    m = part(L, "float"); w, d = 1.9, 3.3                                     # deck top at 1.0, travels towards -z
    box(m, "deck_z", (-w, 0.85, -d), (w, 1.0, d), 0.03); box(m, "red", (-w - 0.05, 0.75, -d - 0.05), (w + 0.05, 0.92, d + 0.05), 0.03)
    for sgn in (-1, 1):
        for i in range(12):
            z = -d + (i + 0.5) * 2 * d / 12; quad(m, ["butter", "coral", "white"][i % 3], [(sgn * (w + 0.06), 0.8, z - 0.275), (sgn * (w + 0.06), 0.8, z + 0.275), (sgn * (w + 0.1), 0.14, z + 0.2), (sgn * (w + 0.1), 0.14, z - 0.2)], (sgn, 0, 0), both=True)
        for i in range(7):
            x = -w + (i + 0.5) * 2 * w / 7; quad(m, ["butter", "coral", "white"][i % 3], [(x - 0.27, 0.8, sgn * (d + 0.06)), (x + 0.27, 0.8, sgn * (d + 0.06)), (x + 0.2, 0.14, sgn * (d + 0.1)), (x - 0.2, 0.14, sgn * (d + 0.1))], (0, 0, sgn), both=True)
        for z in (-2.2, 2.2):
            m.cyl(M("rubber"), 0.34, 0.16, (sgn * 1.6 + (0.08), 0.34, z), rot=euler(z=90), seg=18)
        for z in (-d + 0.2, d - 0.2):
            for k in range(3):
                ball(m, ["pink", "sky", "butter"][k], 0.3, (sgn * (w - 0.25) + 0.12 * k * sgn, 1.35 + 0.42 * k, z), (1, 1.15, 1))
    bulbs(m, [(-w, 0.98, -d - 0.02), (w, 0.98, -d - 0.02), (w, 0.98, d + 0.02), (-w, 0.98, d + 0.02), (-w, 0.98, -d)], 0.36)
    m.cyl(M("gold"), 1.25, 0.18, (0, 1.0, 0), seg=28)


def ducks(L):
    for name, c, k in (("duck", "butter", 1.0), ("duck_fast", "sky", 0.85), ("duck_gold", "gold", 0.7)):
        m = part(L, name); ball(m, c, 0.27 * k, (0, 0.02, 0), (1.25, 0.85, 0.5)); ball(m, c, 0.18 * k, (0.2 * k, 0.32 * k, 0), (1, 1, 0.6)); cone(m, c, 0.1 * k, 0.24 * k, (-0.3 * k, 0.05 * k, 0), 8)
        m.lathe(M("orange"), [(0.075 * k, 0), (0.05 * k, 0.12 * k), (0, 0.14 * k)], (0.35 * k, 0.29 * k, 0), rot=euler(z=-90), seg=10, wear=0); ball(m, "ink", 0.028 * k, (0.25 * k, 0.37 * k, 0.1 * k), detail=1); ball(m, "ink", 0.028 * k, (0.25 * k, 0.37 * k, -0.1 * k), detail=1); m.cyl(M("white"), 0.13 * k, 0.012, (0, 0.03, 0.135 * k), rot=euler(x=90), seg=14); m.cyl(M("red"), 0.075 * k, 0.012, (0, 0.03, 0.142 * k), rot=euler(x=90), seg=12); rod(m, "steel", (0, -0.5, 0), (0, -0.1, 0), 0.02, 6)


def haldie(L):
    """Happy Haldie, four metres of animatronic drill bit. Rigid pieces, each about its own joint; haldie_model.gd moves them."""
    b = part(L, "h_body")                                                   # origin at the hips, y up, faces -z
    b.lathe(M("butter"), [(0, -0.1), (0.62, -0.05), (0.86, 0.15), (0.95, 0.6), (0.95, 1.55), (0.88, 1.8), (0.9, 1.86), (0.0, 1.86)], seg=32, wear=0.3)
    for y in (0.12, 1.72):
        b.lathe(M("brass"), [(0.9, y - 0.08), (1.0, y - 0.06), (1.0, y + 0.06), (0.9, y + 0.08)], seg=32, wear=0.5)
    for i in range(16):
        t = 2 * math.pi * i / 16; ball(b, "steel", 0.045, (0.985 * math.cos(t), 1.72, 0.985 * math.sin(t)), detail=1); ball(b, "steel", 0.045, (0.985 * math.cos(t), 0.12, 0.985 * math.sin(t)), detail=1)
    face = lambda x, y, r=0.955: np.array([r * math.sin(x), y, -r * math.cos(x)])
    # Mouth: a wide dark grin; the jaw is separate
    for i in range(14):
        a0, a1 = -0.62 + i * 1.24 / 14, -0.62 + (i + 1) * 1.24 / 14; lo = lambda a: 0.72 - 0.1 * math.cos(a / 0.62 * math.pi / 2); quad(b, "ink", [face(a0, lo(a0) + 0.0, 0.965), face(a1, lo(a1), 0.965), face(a1, 0.92, 0.965), face(a0, 0.92, 0.965)], face((a0 + a1) / 2, 0))
    for i in range(8):
        a = -0.49 + i * 0.14; q = face(a, 0.86, 0.985); b.box(M("white"), (0.115, 0.14, 0.05), q, euler(y=-math.degrees(a)), bevel=0.02)
    for s in (-1, 1):
        q = face(s * 0.75, 0.98, 0.93); ball(b, "coral", 0.16, q, (1, 0.8, 0.5)); b.lathe(M("steel"), [(0, 0), (0.2, 0), (0.24, 0.08), (0.2, 0.2), (0, 0.22)], (s * 0.93, 1.35, 0), rot=euler(z=-90 * s), seg=16)
    # Back: the hatch the skitters use, and the works behind it
    box(b, "ink", (-0.4, 0.45, 0.8), (0.4, 1.35, 0.98), 0.04); [box(b, "steel", (-0.36 + i * 0.18, 0.5, 0.96), (-0.32 + i * 0.18, 1.3, 1.0), 0.01) for i in range(5)]
    b.tube(M("brass"), [(0.5, 1.5, 0.85), (0.6, 1.9, 1.05), (0.6, 2.4, 1.05)], 0.09, 10); b.tube(M("brass"), [(-0.5, 1.5, 0.85), (-0.6, 1.9, 1.05), (-0.6, 2.2, 1.05)], 0.09, 10)
    core = part(L, "h_core"); ball(core, "lava", 0.3, (0, 0, 0), (1, 1.1, 0.7)); [rod(core, "brass", (0.36 * math.cos(t), 0.36 * math.sin(t), -0.05), (0.36 * math.cos(t), 0.36 * math.sin(t), 0.2), 0.04, 6) for t in np.linspace(0, 2 * math.pi, 7)[:-1]]
    door = part(L, "h_hatch"); door.box(M("butter"), (0.86, 0.96, 0.07), (0.43, 0, 0), bevel=0.03); door.box(M("brass"), (0.1, 0.2, 0.1), (0.76, 0, 0.05)); heart(door, "red", 0.43, 0.05, 0.05, 0.22, 0)
    # The bit on his head, with real flutes; it turns
    d = part(L, "h_drill"); n, turns = 60, 2.4; h = 1.75; rad = lambda u: 0.86 * (1 - u) ** 0.8 + 0.02
    d.lathe(M("steel"), [(rad(u) * 0.82, u * h) for u in np.linspace(0, 1, 14)], seg=24, wear=0.6); d.lathe(M("brass"), [(0.0, -0.1), (0.93, -0.1), (0.96, 0.0), (0.86, 0.08), (0, 0.08)], seg=28)
    for arm in range(3):
        for i in range(n):
            u0, u1 = i / n, (i + 1) / n; t0, t1 = 2 * math.pi * (turns * u0 + arm / 3), 2 * math.pi * (turns * u1 + arm / 3); P = lambda u, t, k: np.array([rad(u) * k * math.cos(t), u * h, rad(u) * k * math.sin(t)])
            a0, a1, c0, c1 = P(u0, t0, 0.75), P(u1, t1, 0.75), P(u0, t0, 1.12), P(u1, t1, 1.12); up = np.array([0, 0.1 * (1 - u0) + 0.02, 0])
            quad(d, "orange", [a0 + up, a1 + up, c1, c0], (0, 1, 0)); quad(d, "orange", [a0 - up, a1 - up, c1, c0], (0, -1, 0))
    ball(d, "red", 0.07, (0, h + 0.02, 0))
    e = part(L, "h_eye"); e.lathe(M("brass"), [(0.3, -0.05), (0.36, 0), (0.3, 0.06)], rot=euler(x=-90), seg=24); ball(e, "white", 0.3, (0, 0, 0), (1, 1.15, 0.5)); p = part(L, "h_pupil"); ball(p, "ink", 0.13, (0, 0, 0), (1, 1.2, 0.4)); ball(p, "white", 0.04, (0.05, 0.07, -0.04), detail=1)
    lid = part(L, "h_lid"); lid.box(M("orange"), (0.72, 0.3, 0.12), (0, 0.15, 0), bevel=0.05)
    j = part(L, "h_jaw"); j.lathe(M("butter"), [(0.7, -0.16), (0.98, -0.16), (1.0, 0.0), (0.98, 0.1), (0.7, 0.1)], seg=32, wear=0.2); [j.box(M("white"), (0.12, 0.13, 0.05), face(-0.42 + i * 0.14, 0.13, 0.94), euler(y=-math.degrees(-0.42 + i * 0.14)), bevel=0.02) for i in range(7)]
    t = part(L, "h_bow")
    for s in (-1, 1):
        t.prism(M("red"), [(0, -0.08), (s * 0.55, -0.27), (s * 0.55, 0.27), (0, 0.08)][::s], 0.16); [ball(t, "white", 0.045, (s * (0.22 + 0.16 * (k % 2)), -0.1 + k * 0.09, -0.085), (1, 1, 0.3), 1) for k in range(3)]
    ball(t, "red", 0.13, (0, 0, -0.03))
    a = part(L, "h_arm"); a.tube(M("steel"), [(0, 0, 0), (0, -0.62, 0)], 0.1, 12); [a.lathe(M("rubber"), [(0.1, -0.03), (0.15, 0), (0.1, 0.03)], (0, -0.1 - i * 0.075, 0), seg=14, wear=0) for i in range(8)]; ball(a, "brass", 0.16, (0, 0, 0)); ball(a, "brass", 0.15, (0, -0.66, 0))
    g = part(L, "h_glove"); ball(g, "white", 0.32, (0, -0.32, 0), (1, 1.05, 0.72)); g.lathe(M("red"), [(0.17, 0.02), (0.24, 0.0), (0.25, -0.1), (0.18, -0.12)], seg=18, wear=0)
    for i in range(3):
        g.tube(M("white"), [(-0.17 + i * 0.17, -0.48, 0), (-0.21 + i * 0.21, -0.7, -0.03), (-0.21 + i * 0.21, -0.82, -0.1)], [0.11, 0.1, 0.09], 10); rod(g, "ink", (-0.12 + i * 0.12, -0.22, 0.225), (-0.12 + i * 0.12, -0.4, 0.23), 0.014, 5)
    g.tube(M("white"), [(0.22, -0.24, 0), (0.4, -0.36, -0.03), (0.44, -0.5, -0.06)], [0.11, 0.1, 0.09], 10)
    l = part(L, "h_leg"); l.tube(M("steel"), [(0, 0.05, 0), (0, -0.62, 0)], 0.13, 12); [l.lathe(M("rubber"), [(0.13, -0.03), (0.19, 0), (0.13, 0.03)], (0, -0.08 - i * 0.085, 0), seg=14, wear=0) for i in range(6)]
    f = part(L, "h_boot"); ball(f, "red", 0.36, (0, 0.12, -0.16), (0.88, 0.72, 1.35)); box(f, "white", (-0.33, -0.12, -0.62), (0.33, 0.0, 0.3), 0.05); f.lathe(M("red"), [(0.18, 0.1), (0.24, 0.12), (0.24, 0.34), (0.2, 0.36)], seg=16, wear=0)


def strength(L, B):
    m = B("strength", "wood"); a = B("strength_air", solid=False); x, z = 52.0, -6.1
    box(m, "red", (x - 0.55, 0, z - 0.25), (x + 0.55, 6.4, z + 0.05), 0.05); box(m, "cream", (x - 0.4, 0.9, z + 0.05), (x + 0.4, 5.9, z + 0.08), 0.0); box(m, "navy", (x - 0.035, 0.9, z + 0.08), (x + 0.035, 5.9, z + 0.1), 0.0)
    for i in range(6):
        box(a, ["green", "mint", "butter", "orange", "coral", "red"][i], (x - 0.36, 0.95 + i * 0.83, z + 0.082), (x - 0.12, 1.7 + i * 0.83, z + 0.09), 0.0)
    m.lathe(M("gold"), [(0, 0.34), (0.1, 0.32), (0.26, 0.12), (0.34, 0.0), (0.3, 0.0), (0, 0.1)], (x, 6.35, z + 0.12), seg=20, wear=0); bulbs(a, [(x - 0.55, 0.6, z + 0.08), (x - 0.55, 6.4, z + 0.08), (x + 0.55, 6.4, z + 0.08), (x + 0.55, 0.6, z + 0.08)], 0.34)
    sign(a, "strength", (x, 7.15, z + 0.1), back="red"); [rod(a, "steel", (x + q, 6.2, z + 0.03), (x + q, 7.45, z + 0.03), 0.03, 6) for q in (-0.45, 0.45)]; m.lathe(M("steel"), [(0, 0), (0.62, 0), (0.62, 0.32), (0.55, 0.4), (0, 0.4)], (x, 0, z + 1.25), seg=20); m.lathe(M("red"), [(0, 0.4), (0.4, 0.4), (0.38, 0.52), (0, 0.55)], (x, 0, z + 1.25), seg=20, wear=0); box(m, "steel", (x - 0.12, 0, z), (x + 0.12, 0.14, z + 1.2))
    p = part(L, "puck"); box(p, "red", (-0.2, -0.09, -0.11), (0.2, 0.09, 0.12), 0.03); box(p, "gold", (-0.24, -0.03, 0.02), (0.24, 0.03, 0.13), 0.01)


def small(L):
    s = part(L, "sails")                                                    # turns about z, blades point at 0, 90, 180, 270 degrees
    for k in range(4):
        r = euler(z=90 * k); at = lambda *p: r @ np.array(p, float)
        s.box(M("timber"), (0.07, 3.05, 0.05), at(0, 1.55, 0), r); s.box(M("coral" if k % 2 else "white"), (0.42, 2.2, 0.02), at(0.23, 1.95, 0.02), r)
        for i in range(5):
            s.box(M("timber"), (0.46, 0.035, 0.04), at(0.23, 0.95 + i * 0.5, 0.03), r)
    ball(s, "gold", 0.16, (0, 0, 0.05)); c = part(L, "cloud"); [ball(c, "white", q, (dx, dy, 0), (1, 0.8, 0.8)) for dx, dy, q in ((0, 0.3, 0.36), (0.3, 0.22, 0.26), (-0.3, 0.22, 0.26))]; ball(c, "ink", 0.035, (0.1, 0.34, 0.28), detail=1); ball(c, "ink", 0.035, (-0.1, 0.34, 0.28), detail=1)
    b = part(L, "golfball"); ball(b, "white", 0.065, (0, 0, 0), detail=2); t = part(L, "token"); t.cyl(M("gold"), 0.13, 0.03, (0, -0.015, 0), seg=24); t.lathe(M("brass"), [(0.11, 0.015), (0.13, 0.015), (0.13, 0.03), (0.11, 0.03)], seg=24, wear=0); heart(t, "brass", 0, 0, 0.0, 0.0001, 0) if False else None
    d = part(L, "shutter"); w, h, n = 5.6, 5.4, 12                            # the shed's door, origin at the foot
    for i in range(n):
        box(d, ["coral", "white"][i % 2], (-w / 2, i * h / n, -0.06), (w / 2, (i + 1) * h / n - 0.02, 0.06), 0.02)
    p = part(L, "skypanel"); box(p, "back", (-1.45, 0, -0.1), (1.45, 2.4, -0.04), 0.0); [quad(p, "sky", [(-1.45, 0, 0), (1.45, 0, 0), (1.45, 2.4, 0), (-1.45, 2.4, 0)], (0, 0, 1))]; sign(p, "sky_door", (0, 1.55, 0.015))
    m = part(L, "dummy")                                                    # somebody lying on a towel, head at -z. Shop-window people, sun hats, gloves crossed
    box(m, "white", (-0.55, 0, -1.15), (0.55, 0.02, 1.15), 0.0); [box(m, "coral", (-0.55, 0.02, -1.05 + i * 0.42), (0.55, 0.024, -0.84 + i * 0.42), 0.0) for i in range(5)]
    ball(m, "orange", 0.22, (0, 0.17, -0.25), (1.05, 0.62, 1.7)); ball(m, "rose", 0.13, (0, 0.17, -0.86), (0.9, 0.95, 1.1)); m.lathe(M("butter"), [(0, 0.1), (0.13, 0.08), (0.15, 0), (0.3, -0.02), (0, -0.01)], (0, 0.26, -0.98), rot=euler(x=-60), seg=16, wear=0)
    for sx in (-1, 1):
        m.tube(M("orange"), [(sx * 0.1, 0.14, 0.05), (sx * 0.13, 0.13, 0.5), (sx * 0.14, 0.11, 0.9)], [0.12, 0.09, 0.075], 10); ball(m, "ink", 0.08, (sx * 0.15, 0.12, 1.0), (0.8, 1.2, 1), 1); m.tube(M("orange"), [(sx * 0.24, 0.18, -0.5), (sx * 0.34, 0.13, -0.18), (sx * 0.08, 0.31, -0.08)], [0.075, 0.06, 0.05], 8); ball(m, "white", 0.06, (sx * 0.05, 0.33, -0.08), detail=1); box(m, "ink", (sx * 0.06 - 0.045, 0.27, -0.9), (sx * 0.06 + 0.045, 0.3, -0.84), 0.01)


def dodgem(m, pos, yaw, c):
    r = euler(y=yaw); q = Mesh(); q.lathe(M("rubber"), [(0, -0.005), (0.6, -0.005), (0.72, 0.1), (0.8, 0.18), (0.8, 0.3), (0.72, 0.38), (0, 0.38)], seg=20, squash=1.35, wear=0); q.lathe(M(c), [(0.72, 0.36), (0.7, 0.55), (0.6, 0.68), (0.5, 0.68), (0.5, 0.4), (0, 0.4)], seg=20, squash=1.35, wear=0)
    ball(q, c, 0.42, (0, 0.48, -0.62), (1.15, 0.6, 0.95)); box(q, "white", (-0.09, 0.62, -1.0), (0.09, 0.76, -0.4), 0.03); box(q, "ink", (-0.42, 0.42, 0.1), (0.42, 0.55, 0.55), 0.04); box(q, "ink", (-0.42, 0.55, 0.5), (0.42, 1.0, 0.62), 0.04); q.tube(M("ink"), [(0.16 * math.cos(t), 0.86 + 0.13 * math.sin(t), -0.2 + 0.08 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 14)], 0.02, 6)
    rod(q, "steel", (0, 0.4, 0.6), (0, 3.995, 0.85), 0.035, 6); [rod(q, "steel", (-u, 3.99, 0.85 - v), (u, 3.99, 0.85 + v), 0.016, 5) for u, v in ((0.5, 0), (0, 0.5))]; rod(q, "ink", (0, 0.45, -0.5), (0, 0.8, -0.24), 0.025, 6); [ball(q, "bulb", 0.09, (s * 0.42, 0.52, -0.92), detail=1) for s in (-1, 1)]; m.merge(q, pos, r)


CARS = [((30.4, 0.3, 9.2), 70, "red"), ((33.2, 0.3, 13.6), -30, "sky"), ((36.8, 0.3, 8.6), 160, "butter"), ((39.6, 0.3, 14.2), 20, "jade"), ((36.0, 0.3, 11.8), 100, "lilac")]


def dodgems(L, B):
    m = B("dodgem_cars", "metal"); [dodgem(m, *c) for c in CARS]
    a = B("dodgem_air", solid=False); sign(a, "dodgems", (35, 5.35, 5.35), yaw=0, back="white"); s = B("rink", "metal"); box(s, "steel", (27.1, 0, 5.0), (27.7, 1.2, 5.6), 0.04); sign(a, "rinkpower", (27.4, 1.75, 5.2), yaw=0, back="butter", scale=0.9); rod(s, "steel", (27.4, 1.2, 5.3), (27.4, 1.5, 5.3), 0.03)


def people(L):
    """Mr Dobbs until his model arrives, seated, origin on the seat, facing -z; and a crate of fireworks."""
    m = part(L, "dobbs"); m.lathe(M("jade"), [(0, 0), (0.17, 0.0), (0.2, 0.25), (0.17, 0.52), (0.07, 0.6), (0, 0.6)], (0, 0, 0), seg=16, wear=0); ball(m, "rose", 0.125, (0, 0.74, -0.02), (0.88, 1.15, 1), 2); ball(m, "grey", 0.13, (0, 0.8, 0.03), (0.95, 0.85, 0.95)); m.tube(M("grey"), [(-0.08, 0.69, -0.13), (0, 0.71, -0.15), (0.08, 0.69, -0.13)], 0.02, 6)
    m.tube(M("ink"), [(0.14 * math.cos(t), 0.55 + 0.03 * math.sin(t), -0.02 + 0.13 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 16)], 0.018, 6); [ball(m, "ink", 0.055, (s * 0.13, 0.55, -0.09), (0.6, 1, 1)) for s in (-1, 1)]; [ball(m, "ink", 0.015, (s * 0.045, 0.77, -0.135)) for s in (-1, 1)]
    for s in (-1, 1):
        m.tube(M("navy"), [(s * 0.09, 0.05, -0.05), (s * 0.1, 0.07, -0.44), (s * 0.1, -0.38, -0.46)], [0.09, 0.08, 0.06], 10); ball(m, "timber", 0.08, (s * 0.1, -0.41, -0.52), (0.8, 0.6, 1.5))
    m.tube(M("jade"), [(-0.2, 0.5, 0), (-0.27, 0.25, -0.08), (-0.14, 0.14, -0.3)], [0.065, 0.055, 0.045], 8); ball(m, "rose", 0.05, (-0.13, 0.13, -0.33)); a = part(L, "dobbs_arm"); a.tube(M("jade"), [(0, 0, 0), (0.03, -0.26, -0.02), (0.0, -0.46, -0.1)], [0.065, 0.055, 0.045], 8); ball(a, "rose", 0.055, (0, -0.51, -0.12))
    c = part(L, "crate"); box(c, "timber", (-0.45, 0, -0.35), (0.45, 0.62, 0.35), 0.02); [box(c, "red", (-0.47, 0.1 + k * 0.3, -0.37), (0.47, 0.18 + k * 0.3, 0.37), 0.01) for k in range(2)]; sign(c, "fireworks", (0, 0.36, 0.385), scale=0.55); sign(c, "fireworks", (0, 0.36, -0.385), yaw=0, scale=0.55)
    for i in range(12):
        x, z = -0.33 + (i % 4) * 0.22, -0.22 + (i // 4) * 0.22; h = 0.72 + 0.12 * ((i * 5) % 3); col = ["red", "sky", "butter", "mint"][i % 4]; c.cyl(M(col), 0.045, h - 0.5, (x, 0.5, z), seg=9); cone(c, ["white", "red"][i % 2], 0.06, 0.12, (x, h, z), 9)
    d = part(L, "gull")                                                    # flat tin, wings out; hangs on the wire above it
    quad(d, "white", [(0, 0, -0.3), (0.07, 0, 0.0), (0, 0, 0.32), (-0.07, 0, 0.0)], (0, 1, 0), both=True); [quad(d, "white", [(s * 0.05, 0, -0.1), (s * 0.45, 0.14, -0.14), (s * 0.8, 0.02, 0.02), (s * 0.05, 0, 0.1)], (0, 1, 0), both=True) for s in (-1, 1)]; [quad(d, "ink", [(s * 0.66, 0.066, -0.055), (s * 0.8, 0.022, 0.02), (s * 0.62, 0.062, 0.03)], (0, 1, 0), both=True) for s in (-1, 1)]; cone(d, "orange", 0.025, 0.1, (0, -0.01, -0.33), 6); rod(d, "steel", (0, 0, 0), (0, 0.9, 0), 0.008, 4)
