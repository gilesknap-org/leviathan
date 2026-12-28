"""The town: shops, tea room, float shed, cable station, the Crescent on the roofs, and what stands behind the sky."""
import math

import numpy as np

from make import awning, ball, box, bulbs, cone, drum, lamp_post, quad, rail, rod, steps, string, wall
from palette import M
from signs import sign
from sky import dome, edge
from solids import euler

T = 3.4            # the Crescent's level: the shop roofs
F = -7.0           # shop fronts
LOW = -2.4
G = 9.2            # the gantry behind the sky


def build(L, B):
    ground(L, B); shops(L, B); tea(L, B); shed(L, B); station(L, B); crescent(L, B); backstage(L, B)


def ground(L, B):
    g = B("town_ground", "stone")
    box(g, "grass", (13, LOW, -38), (62, 0, F), 0.01); box(g, "paving", (-1, LOW, F), (13, 0, F), 0.0) if False else None
    # The hill the Crescent sits on, and the stairs up at the west end
    t = B("terrace", "stone")
    for lo, hi in (((-40, -40.5), (-1, -14)), ((-27, -14), (-24, -14))):
        if hi[1] - lo[1] > 0.1:
            box(t, "terrace", (lo[0], LOW, lo[1]), (hi[0], T, hi[1]), 0.02)
    steps(t, "cream", (-40.0, 0, -14.0), (-36.2, T, F), "n", 20)
    wall(t, "brick", (-36.1, F), (-36.1, -14), 0, T + 0.9, 0.25); wall(t, "brick", (-40.2, F + 0.1), (-40.2, -14), LOW, T + 0.9, 0.3)


def front(B, x0, x1, body, holes, deep=7.0, stripe="white", back=True, ceil=3.1):
    """Shell of one shop, roof level with the Crescent."""
    s = B("shops", "wood"); z1 = F - deep
    wall(s, body, (x0, F), (x1, F), 0, T, 0.3, holes, stripe)
    wall(s, body, (x0 + 0.13, z1), (x0 + 0.13, F), 0, T, 0.26); wall(s, body, (x1 - 0.13, z1), (x1 - 0.13, F), 0, T, 0.26)
    box(s, "cream", (x0, ceil, z1), (x1, T, F)); box(B("terrace", "stone"), "terrace", (x0, T - 0.01, z1), (x1, T + 0.02, F - 0.16), 0.005)
    box(B("terrace", "stone"), "cream", (x0, LOW, z1), (x1, 0.005, F), 0.01)
    # Parapet: waist high, so the roofs make a firing step above the prom
    wall(s, stripe, (x0, F), (x1, F), T, T + 0.95, 0.24); box(s, body, (x0, T + 0.95, F - 0.2), (x1, T + 1.05, F + 0.2), 0.03)


def window(m, x, y, z, w, h, frame="white", glow="window", bars=2):
    """Lit shop window on a south-facing front."""
    box(m, glow, (x - w / 2, y, z - 0.02), (x + w / 2, y + h, z + 0.02), 0.0)
    for a, b in (((x - w / 2 - 0.07, y - 0.07), (x + w / 2 + 0.07, y)), ((x - w / 2 - 0.07, y + h), (x + w / 2 + 0.07, y + h + 0.07)), ((x - w / 2 - 0.07, y), (x - w / 2, y + h)), ((x + w / 2, y), (x + w / 2 + 0.07, y + h))):
        box(m, frame, (a[0], a[1], z - 0.03), (b[0], b[1], z + 0.08), 0.01)
    for i in range(1, bars):
        c = x - w / 2 + w * i / bars; box(m, frame, (c - 0.02, y, z), (c + 0.02, y + h, z + 0.05), 0.005)


def shops(L, B):
    a = B("shop_air", solid=False); s = B("shops", "wood")
    # The rock shop: sticks of rock, floor to ceiling
    front(B, -27, -20, "rose", [(0.6, 2.9, 0.9, 2.5), (3.4, 5.2, 0, 2.4), (5.6, 6.5, 0.9, 2.5)])
    wall(s, "white", (-27, -13.86), (-20, -13.86), 0, 3.1, 0.24); box(s, "tiles", (-26.7, 0.005, -13.7), (-20.3, 0.03, F - 0.1), 0.0)
    awning(a, -27, -20, F + 0.16, 3.25, 1.6, a="pink"); sign(a, "rock_shop", (-23.5, T + 0.5, F + 0.21), back="red")
    box(s, "pink", (-26.6, 0, -11.2), (-22.6, 0.95, -10.5)); box(s, "white", (-26.7, 0.95, -11.3), (-22.5, 1.0, -10.4))
    cols = ["pink", "red", "mint", "sky", "butter", "lilac"]
    for i in range(26):                                                         # giant rock along the back wall
        x = -26.5 + i * 0.235; rod(a, cols[i % 6], (x, 0.03, -13.68), (x, 2.5 + 0.25 * math.sin(i * 0.9), -13.68), 0.07, 8); rod(a, "white", (x, 0.02, -13.68), (x, 0.06, -13.68), 0.075, 8)
    for k in range(3):
        box(s, "white", (-20.75, 0.5 + k * 0.6, -13.4), (-20.24, 0.54 + k * 0.6, -8.4), 0.01)
        for i in range(11):
            c = cols[(i + k) % 6]; a.lathe(M("white"), [(0, 0), (0.13, 0), (0.15, 0.3), (0.1, 0.36), (0, 0.36)], (-20.54, 0.54 + k * 0.6, -13.1 + i * 0.44), seg=10, wear=0); ball(a, c, 0.13, (-20.54, 0.72 + k * 0.6, -13.1 + i * 0.44), detail=1)
    for x, h in ((-19.9, 2.6), (-27.1, 2.6)):                                    # sticks of rock either side of the door
        drum(s, ["pink", "white"], 0.24, 0, h, (x, 0, F + 0.35), 12); ball(a, "red", 0.24, (x, h, F + 0.35), (1, 0.3, 1))
    # Photographs and postcards: only a front, with its window display
    front(B, -20, -13, "sky", [], stripe="cream"); window(a, -17.9, 0.7, F + 0.17, 2.6, 1.9, bars=3); sign(a, "photo", (-16.5, T + 0.5, F + 0.21), back="navy"); awning(a, -20, -13, F + 0.16, 3.25, 1.4, a="sky")
    sign(a, "postcards", (-14.75, 1.65, F + 0.2), scale=0.95); wall(s, "navy", (-19.99, F + 0.0), (-19.5, F), 0, T, 0.36)
    # Passage up from the prom between photo shop and tea room is the cable station's stair


def table(m, x, z, y=0.0, cloth="red", yaw=0):
    m.cyl(M("white"), 0.05, 0.74, (x, y, z), seg=8); m.cyl(M("white"), 0.28, 0.03, (x, y, z), seg=14); m.lathe(M("tiles" if cloth == "red" else cloth), [(0, 0.76), (0.52, 0.76), (0.56, 0.55), (0.54, 0.55), (0.5, 0.74), (0, 0.74)], (x, y, z), seg=16, wear=0)


def chair(m, x, z, yaw, y=0.0, c="mint"):
    r = euler(y=yaw); at = lambda *p: r @ np.array(p, float) + (x, y, z)
    m.box(M(c), (0.42, 0.05, 0.42), at(0, 0.45, 0), r); m.box(M(c), (0.42, 0.3, 0.04), at(0, 0.8, 0.2), r)
    for a in (-0.18, 0.18):
        for b in (-0.18, 0.18):
            m.rod(M("white"), at(a, 0, b), at(a, 0.45 if b < 0 else 0.95, b), 0.018, 6, wear=0)


def cup(m, x, y, z):
    m.lathe(M("white"), [(0, 0), (0.07, 0.01), (0.075, 0.02), (0, 0.02)], (x, y, z), seg=10, wear=0); m.lathe(M("white"), [(0, 0.02), (0.03, 0.02), (0.045, 0.075), (0.04, 0.075), (0, 0.06)], (x, y, z), seg=10, wear=0)


def tea(L, B):
    a = B("tea_air", solid=False); s = B("tea", "wood")
    front(B, -13, -2, "mint", [(0.8, 4.0, 0.8, 2.5), (4.7, 6.5, 0, 2.4), (7.2, 10.4, 0.8, 2.5)])
    wall(s, "cream", (-13, -13.86), (-2, -13.86), 0, 3.1, 0.24); box(s, "chequer", (-12.7, 0.005, -13.7), (-2.3, 0.03, F - 0.1), 0.0)
    awning(a, -13, -2, F + 0.16, 3.25, 1.7, a="mint"); sign(a, "tea", (-7.5, T + 0.5, F + 0.21), back="jade")
    box(s, "coral", (-12.7, 0, -13.7), (-2.3, 0.95, -13.68), 0.0)
    box(s, "coral", (-12.2, 0, -12.2), (-6.6, 1.0, -11.6)); box(s, "white", (-12.3, 1.0, -12.3), (-6.5, 1.05, -11.5)); box(s, "sky", (-11.8, 1.05, -12.1), (-9.6, 1.5, -11.75), 0.03)
    a.lathe(M("brass"), [(0, 1.05), (0.24, 1.05), (0.27, 1.2), (0.25, 1.75), (0.12, 1.9), (0.05, 2.02), (0, 2.02)], (-7.5, 0, -11.9), seg=18, wear=0)        # the urn
    for i in range(7):
        cup(a, -9.2 + i * 0.2, 1.05, -11.85)
    for x, z, y in ((-11, -9.0, 20), (-4.2, -9.0, -15), (-9.15, -9.25, -8)):
        table(s, x, z); [chair(s, x + 0.78 * math.sin(math.radians(t)), z + 0.78 * math.cos(math.radians(t)), t) for t in (y, y + 180)]
        cup(a, x + 0.2, 0.77, z + 0.1); a.lathe(M("sky"), [(0, 0.77), (0.09, 0.77), (0.12, 0.86), (0.06, 0.94), (0, 0.96)], (x - 0.12, 0, z - 0.1), seg=12, wear=0); rod(a, "sky", (x - 0.02, 0.84, z - 0.1), (x + 0.07, 0.92, z - 0.1), 0.015, 6)
    sign(a, "menu_tea", (-5.2, 1.88, -13.7), back="timber"); sign(a, "p_swan", (-12.71, 1.7, -9.4), yaw=-90, back="white"); sign(a, "notice", (-2.29, 1.7, -8.6), yaw=90, back="timber")
    for x in (-11, -7.5, -4):
        rod(a, "white", (x, 3.1, -10), (x, 2.38, -10), 0.015, 6); a.lathe(M("butter"), [(0, 2.505), (0.05, 2.5), (0.3, 2.3), (0.28, 2.29), (0.04, 2.46), (0, 2.465)], (x, 0, -10), seg=16, wear=0); ball(a, "bulb", 0.09, (x, 2.33, -10), detail=1)


def shed(L, B):
    """Where the floats live. The big doors are nodes: the parade comes through them."""
    s = B("shed", "wood"); a = B("shed_air", solid=False); x0, x1, z0, h = -36, -27.02, -14.2, 6.6
    wall(s, "butter", (x0, F), (x1, F), 0, h, 0.35, [(1.7, 7.3, 0, 5.4)], "coral"); wall(s, "butter", (x0, z0), (x1, z0), 0, h, 0.35); wall(s, "butter", (x0 + 0.17, z0), (x0 + 0.17, F), 0, h, 0.35); wall(s, "butter", (x1 - 0.17, z0), (x1 - 0.17, F), 0, h, 0.35)
    box(s, "cream", (x0, LOW, z0), (x1, 0.01, F + 0.1)); 
    for k in range(3):                                                         # stepped gable
        box(s, ["butter", "coral", "butter"][k], (x0 + k * 1.2 - 0.2, h + k * 0.55, F - 0.4), (x1 - k * 1.2 + 0.2, h + 0.55 + k * 0.55, F + 0.25), 0.04)
    box(s, "jade", (x0 - 0.1, h - 0.05, z0 - 0.1), (x1 + 0.1, h + 0.12, F + 0.1), 0.03); sign(a, "floats", (-31.5, 5.95, F + 0.25), back="red"); bulbs(a, [(x0 + 1.6, 0.2, F + 0.3), (x0 + 1.6, 5.55, F + 0.3), (x0 + 7.4, 5.55, F + 0.3), (x0 + 7.4, 0.2, F + 0.3)], 0.42)


def station(L, B):
    """Cable car: a grand stair in the middle of everything, and a platform with a hole in the sky beyond."""
    s = B("station", "stone"); a = B("station_air", solid=False)
    box(s, "terrace", (-1.02, LOW, -29.2), (13, T, -14)); box(s, "terrace", (-1.02, LOW, -14), (0.6, T, F + 0.0)); box(s, "terrace", (11.4, LOW, -14), (13, T, F))
    box(s, "mint", (-2.01, LOW, -14), (-1.0, T, F)); wall(s, "white", (-2, F), (-0.9, F), T, T + 0.95, 0.24)      # no slot between tea room and stair: people fell in
    steps(s, "white", (0.6, 0, -14), (11.4, T, F + 0.6), "n", 20); box(s, "coral", (5.2, 0.0, -14), (5.2, 0.0, F)) if False else None
    for x in (0.6, 11.4):                                                      # stepped balustrades you can shelter behind
        for k in range(4):
            box(s, ["coral", "white"][k % 2], (x - 0.45, 0, F + 0.6 - (k + 1) * 1.9), (x + 0.15 if x > 5 else x + 0.15, 0.9 + k * 0.92, F + 0.6 - k * 1.9), 0.05)
    wall(s, "white", (-0.9, F), (-0.9, -14), T, T + 0.95, 0.24); wall(s, "white", (12.9, F), (12.9, -29), T, T + 0.95, 0.24)
    # Pavilion over the platform
    top = T + 5.0
    for x in (0.2, 11.8):
        for z in (-15, -21, -27.6):
            drum(s, ["coral", "white"], 0.32, T, top, (x, 0, z), 12); ball(a, "butter", 0.42, (x, top, z), (1, 0.5, 1))
    box(s, "cream", (-0.8, top, -29), (12.8, top + 0.35, -14.2), 0.06); wall(s, "coral", (-0.8, -14.2), (12.8, -14.2), top + 0.35, top + 2.0, 0.3); box(s, "butter", (-1.0, top + 2.0, -14.5), (13, top + 2.15, -13.9), 0.04)
    sign(a, "cable", (6, top + 1.15, -14.0)); bulbs(a, [(-0.7, top + 0.5, -13.98), (12.7, top + 0.5, -13.98)], 0.4); bulbs(a, [(12.7, top + 1.85, -13.98), (-0.7, top + 1.85, -13.98)], 0.4)
    for k in range(5):
        r = 5.6 - k; box(s, ["butter", "coral"][k % 2], (6 - r, top + 0.35 + k * 0.4, -26), (6 + r, top + 0.75 + k * 0.4, -17), 0.05)
    # Edge of the platform. The car hangs behind it with its gate shut: one boards at the Kettle
    rail(B("station_rails", "metal"), [(-0.8, T, -29), (3.6, T, -29), (8.4, T, -29), (12.8, T, -29)])
    box(s, "butter", (3.6, T, -29.2), (8.4, T + 0.012, -28.8), 0.0); sign(a, "cable_shut", (3.0, T + 1.75, -26.6), yaw=180, back="gold"); rod(a, "gold", (2.5, T, -26.68), (2.5, T + 1.3, -26.68), 0.04); rod(a, "gold", (3.5, T, -26.68), (3.5, T + 1.3, -26.68), 0.04)
    # Rope from the wheelhouse out through the sky
    c = B("Cable", solid=False)
    for dx in (-0.12, 0.12):
        c.tube(M("rubber"), [(6 + dx, 8.11, -16.1), (6 + dx, 8.12, -15.4), (6 + dx, 8.0, -29), (6 + dx, 8.1, -44), (6 + dx, 8.31, -45.75)], 0.03, 6)
    box(a, "steel", (5.55, 7.95, -46.3), (6.45, 9.9, -45.7), 0.02)          # the block in the roof of the tunnel that it runs to
    a.cyl(M("red"), 1.1, 0.16, (6, 7.96, -16.6), seg=28); a.cyl(M("brass"), 0.2, 0.75, (6, 7.7, -16.6), seg=12)


def house(B, x, colour, trim, door, inside=True, deep=7.0):
    """A bungalow on the Crescent, front at z -24. Without an inside it is a flat front on props."""
    s = B("homes", "wood"); a = B("homes_air", solid=False); z0, w = -24.0, 4.0; y = T
    holes = [(0.8, 2.6, 0.9, 2.2), (3.4, 4.6, 0, 2.25), (5.4, 7.2, 0.9, 2.2)]
    wall(s, colour, (x - w, z0), (x + w, z0), y, y + 2.9, 0.22, holes if inside else [], trim)
    for i in range(6):                                                         # gable of boards
        h = 2.9 + i * 0.36; q = w + 0.35 - i * 0.72; box(s, trim if i == 0 else ("coral" if i % 2 else "orange"), (x - q, y + h, z0 - 0.12), (x + q, y + h + 0.36, z0 + 0.14), 0.02)
    if inside:
        z1 = z0 - deep; wall(s, colour, (x - w, z1), (x + w, z1), y, y + 2.9, 0.22); wall(s, colour, (x - w + 0.11, z1), (x - w + 0.11, z0), y, y + 2.9, 0.22); wall(s, colour, (x + w - 0.11, z1), (x + w - 0.11, z0), y, y + 2.9, 0.22)
        box(s, "cream", (x - w, y + 2.9, z1), (x + w, y + 3.05, z0)); box(s, "deck", (x - w + 0.2, y, z1 + 0.1), (x + w - 0.2, y + 0.03, z0 - 0.1), 0.0)
        for sgn in (-1, 1):
            quad(s, "coral", [(x + sgn * (w + 0.3), y + 2.95, z0 + 0.1), (x + sgn * (w + 0.3), y + 2.95, z1 - 0.2), (x, y + 5.05, z1 - 0.2), (x, y + 5.05, z0 + 0.1)], (sgn * 0.5, 1, 0), both=True)
    else:
        for i in (-1.9, 1.9):
            window(a, x + i, y + 0.95, z0 + 0.12, 1.7, 1.25)
        box(a, door, (x - 0.5, y, z0 + 0.1), (x + 0.5, y + 2.15, z0 + 0.16)); ball(a, "gold", 0.05, (x + 0.38, y + 1.05, z0 + 0.2))
        for i in (-3, 0, 3):                                                    # props holding it up
            s.beam(M("back"), (x + i, y, z0 - 2.0), (x + i, y + 2.6, z0 - 0.15), (0.1, 0.1)); s.beam(M("back"), (x + i, y + 0.05, z0 - 2.1), (x + i, y + 0.05, z0 - 0.1), (0.1, 0.1))
        box(s, "back", (x - w, y, z0 - 0.16), (x + w, y + 2.9, z0 - 0.11), 0.0)
    # Garden: path, picket fence, painted hedge
    box(B("terrace", "stone"), "sky", (x - 0.7, y, z0), (x + 0.7, y + 0.025, z0 + 4), 0.0)
    for sgn in (-1, 1):
        box(B("terrace", "grass"), "grass", (x + (0.7 if sgn > 0 else -4.2), y, z0 + 0.1), (x + (4.2 if sgn > 0 else -0.7), y + 0.03, z0 + 3.9), 0.0)
        for i in range(14):
            q = x + sgn * (0.95 + i * 0.25); s.box(M("white"), (0.11, 0.79, 0.03), (q, y + 0.385, z0 + 4)); s.prism(M("white"), [(-0.055, 0), (0.055, 0), (0, 0.09)], 0.03, (q, y + 0.775, z0 + 4))
        for h in (0.25, 0.6):
            box(s, "white", (x + (0.9 if sgn > 0 else -4.3), y + h, z0 + 3.95), (x + (4.3 if sgn > 0 else -0.9), y + h + 0.06, z0 + 3.997), 0.005)
        for i in range(4):
            flower(a, x + sgn * (1.4 + i * 0.75), y, z0 + 0.7, i + int(x))


def flower(m, x, y, z, i):
    c = ["pink", "butter", "coral", "lilac", "white"][i % 5]; rod(m, "green", (x, y, z), (x, y + 0.42, z), 0.012, 5); ball(m, "orange", 0.05, (x, y + 0.46, z), detail=1)
    for k in range(6):
        t = k * math.pi / 3; ball(m, c, 0.055, (x + 0.085 * math.cos(t), y + 0.46 + 0.085 * math.sin(t), z), detail=1)


def person(m, x, z, yaw, y, top, face="rose", hair="timber", smile=True, sit=0.45):
    """A cardboard cut-out: flat, printed on one side, brown on the other."""
    r = euler(y=yaw); at = lambda p: r @ np.array(p, float) + (x, y + sit, z)
    def disc(c, cx, cy, rx, ry, d, n=16):
        t = np.linspace(0, 2 * math.pi, n + 1)
        for i in range(n):
            quad(m, c, [at((cx, cy, d)), at((cx + rx * math.cos(t[i]), cy + ry * math.sin(t[i]), d)), at((cx + rx * math.cos(t[i + 1]), cy + ry * math.sin(t[i + 1]), d))], r @ np.array([0, 0, -1.0]))
            if d == 0:
                quad(m, "hill", [at((cx, cy, 0.012)), at((cx + rx * math.cos(t[i]), cy + ry * math.sin(t[i]), 0.012)), at((cx + rx * math.cos(t[i + 1]), cy + ry * math.sin(t[i + 1]), 0.012))], r @ np.array([0, 0, 1.0]))
    disc(top, 0, 0.28, 0.27, 0.4, 0); disc(face, 0, 0.84, 0.16, 0.2, -0.004); disc(hair, 0, 0.97, 0.17, 0.12, -0.007); disc("white", 0, 0.62, 0.1, 0.04, -0.008)
    for sgn in (-1, 1):
        disc("white", sgn * 0.06, 0.87, 0.035, 0.045, -0.01, 10); disc("ink", sgn * 0.06, 0.87, 0.014, 0.022, -0.013, 8); disc("coral", sgn * 0.1, 0.78, 0.028, 0.02, -0.01, 8)
    disc("red", 0, 0.75, 0.07, 0.035 if smile else 0.012, -0.011, 10); disc("white", 0, 0.758, 0.055, 0.012, -0.014, 10)


def crescent(L, B):
    a = B("homes_air", solid=False); s = B("homes", "wood")
    wall(s, "white", (-40, -14.1), (-36, -14.1), T, T + 0.02, 0.2); rail(B("crescent_rails", "metal"), [(-39.9, T, -14.2), (-39.9, T, -33.6)])
    house(B, -31.5, "lemon", "white", "red", inside=False); house(B, -20, "rose", "white", "jade"); house(B, -8.5, "sky", "white", "red")
    sign(a, "crescent", (-26, T + 2.7, -15.2)); [rod(a, "white", (x, T, -15.25), (x, T + 2.4, -15.25), 0.05) for x in (-28.1, -23.9)]
    # Number two: dinner is served
    m = B("dinner", solid=False); x, z, y = -20, -28.2, T
    box(s, "timber", (x - 1.3, y + 0.7, z - 0.6), (x + 1.3, y + 0.76, z + 0.6)); [box(s, "timber", (x + i * 1.15 - 0.05, y, z + k * 0.45 - 0.05), (x + i * 1.15 + 0.05, y + 0.7, z + k * 0.45 + 0.05)) for i in (-1, 1) for k in (-1, 1)]; [box(s, "timber", (x - 1.22, y + 0.61, z + k * 0.45 - 0.015), (x + 1.22, y + 0.71, z + k * 0.45 + 0.015), 0.0) for k in (-1, 1)]
    box(m, "white", (x - 1.32, y + 0.76, z - 0.62), (x + 1.32, y + 0.768, z + 0.62), 0.0)
    m.lathe(M("hill"), [(0, 0), (0.24, 0.02), (0.26, 0.12), (0.12, 0.24), (0, 0.26)], (x, y + 0.79, z), seg=14, wear=0); m.lathe(M("white"), [(0, 0), (0.36, 0.01), (0.38, 0.03), (0, 0.03)], (x, y + 0.768, z), seg=18, wear=0)
    for i, (dx, dz, yaw, top, hair, smile) in enumerate(((-0.8, -0.95, 180, "coral", "ink", True), (0.8, -0.95, 180, "jade", "orange", True), (1.75, 0, 90, "lilac", "butter", True))):
        person(m, x + dx, z + dz, yaw, y, top, hair=hair, smile=smile); chair(s, x + dx, z + dz * (1.08 if dz else 1) + (0.0), yaw + 180, y, "white")
    chair(s, x - 1.75, z, 90, y, "white")                                         # the fourth chair has somebody else in it
    for dx, dz in ((-0.8, -0.35), (0.8, -0.35), (0.95, 0.1), (-0.95, 0.05)):
        m.lathe(M("white"), [(0, 0), (0.14, 0.01), (0.15, 0.025), (0, 0.02)], (x + dx, y + 0.768, z + dz), seg=14, wear=0); ball(m, "green", 0.03, (x + dx, y + 0.8, z + dz), detail=1); ball(m, "orange", 0.03, (x + dx + 0.05, y + 0.8, z + dz + 0.02), detail=1)
    box(s, "jade", (x + 2.4, y, -30.7), (x + 3.7, y + 0.9, -30.1)); box(m, "ink", (x + 2.6, y + 0.9, -30.6), (x + 3.5, y + 1.5, -30.2)); box(m, "screen_glow", (x + 2.68, y + 0.97, -30.2), (x + 3.3, y + 1.43, -30.18)); sign(m, "p_home", (x - 2.2, y + 1.55, -30.84), back="white"); window(m, x + 0.2, y + 1.0, -30.86, 1.6, 1.2, glow="screen_glow")
    # Number three: the committee
    SEATS = (-3.0, -2.0, 1.1, 2.1, 3.1)                                   # an aisle from the door
    x = -8.5; box(s, "timber", (x - 1.6, y, -29.0), (x + 1.2, y + 0.78, -28.2), 0.03); box(s, "red", (x - 1.54, y + 0.77, -28.94), (x + 1.14, y + 0.81, -28.26), 0.01); chair(s, x - 0.2, -29.6, 0, y, "red")
    for k in range(5):
        chair(s, x + SEATS[k], -26.0, 180, y, "mint"); 
        if k != 2:
            person(m, x + SEATS[k], -26.0, 0, y, ["coral", "jade", "", "butter", "lilac"][k], hair=["ink", "orange", "", "timber", "grey"][k], smile=k != 3)
    sign(m, "minutes", (x + 2.2, y + 1.6, -30.84), back="timber"); sign(m, "committee", (x, y + 2.62, -23.83), back="white"); sign(m, "p_haldie", (x - 2.6, y + 1.6, -30.84), back="white"); sign(m, "map", (x + 3.74, y + 1.6, -27.5), yaw=90, back="timber")
    for sx, sy, w, h in ((x - 3.55, 0, 0.6, 1.9), (x + 3.1, 0, 0.5, 1.2)):
        box(s, "steel", (sx - 0.3, y, -30.7), (sx + 0.3, y + h, -30.1), 0.02)
    # Washing between the houses, lamp posts, benches of the Crescent
    string(a, (-27.6, T + 2.4, -24.2), (-24.1, T + 2.4, -27), 0.3, 0.45, ("white", "sky", "rose", "white", "butter"), size=0.5); string(a, (-16, T + 2.6, -24), (-12.6, T + 2.6, -24.4), 0.3, 0.45, ("rose", "white", "mint"), size=0.5)
    for x in (-37.5, -26, -14, -3):
        lamp_post(B("crescent_rails", "metal"), x, -18.5, T, 3.2, "coral")
    for (p, q) in (((-37.5, -18.5), (-26, -18.5)), ((-26, -18.5), (-14, -18.5)), ((-14, -18.5), (-3, -18.5))):
        string(a, (p[0] + 0.12, T + 3.4, p[1]), (q[0] - 0.12, T + 3.4, q[1]), 0.7, 0.55)


def backstage(L, B):
    """Behind the sky: bare ribs, scaffold, sandbags, paint pots, and the room that runs the weather."""
    m = B("backstage", "wood"); a = B("backstage_air", solid=False)
    box(B("backstage_floor", "stone"), "back", (10, LOW, -43.5), (52, -0.02, -30), 0.0)
    # Ribs of the dome seen from behind
    for t in np.arange(math.radians(200), math.radians(342), math.radians(4.5)):
        out = np.array([math.cos(t) * 0.35, 0, math.sin(t) * 0.35]); p = [dome(t, y) + out for y in np.linspace(0, 20, 12)]
        if not (0.2 < p[2][0] < 12 or -26 < p[2][0] < -23 or 40.2 < p[2][0] < 43.8):
            a.tube(M("back"), p, 0.11, 5); [rod(a, "back", q + out * 0.5, q - out * 1.02, 0.04, 5) for q in p[1::2]]
        else:
            [rod(a, "back", dome(t, y) + out * 1.4, dome(t, y) - out * 0.02, 0.04, 5) for y in (11.5, 16) if y > 12 or not 0.2 < p[2][0] < 12]      # over the openings the rings are bolted to the sky
    ends = [math.radians(a) for a in (200, 342)]; west, east = [f(t for t in np.arange(math.radians(200), math.radians(342), math.radians(4.5)) if test(dome(t, 3.6)[0])) for f, test in ((max, lambda q: q < 0.2), (min, lambda q: q > 12))]
    for y, a0, a1 in ((11.5, ends[0], west + 0.004), (11.5, east - 0.004, ends[1]), (16, *ends)):      # the lower ring stops either side of the room that runs the weather
        a.tube(M("back"), [dome(t, y) + (math.cos(t) * 0.3, 0, math.sin(t) * 0.3) for t in np.linspace(a0, a1, max(3, int((a1 - a0) / 0.05)))], 0.07, 5)
    # Scaffold stair from the golf end up to the gantry
    x0, x1 = 21.0, 35.0; n = 48
    for i in range(n):
        x = x1 - (x1 - x0) * (i + 0.5) / n; y = G * (i + 1) / n; box(a, "timber", (x - 0.17, y - 0.05, -41.4), (x + 0.17, y, -39.8), 0.01)
    L.slope((x1 + 0.1, -0.02, -40.6), (x0, G, -40.6), 1.6, surface="wood")
    for z in (-41.45, -39.75):
        for y in (0.9, 1.4):
            rod(a, "steel", (x1, y, z), (x0, G + y, z), 0.03, 6)
        L.slope((x1, 1.1, z), (x0, G + 1.1, z), 0.06, 1.1)
        for i in range(8):
            x = x1 - 2 * i; rod(a, "steel", (x, -0.1, z), (x, G * (x1 - x) / (x1 - x0) + 1.4, z), 0.035, 6)
    box(m, "timber", (-8, G - 0.12, -42.0), (x0 + 0.02, G, -39.2), 0.01)
    # What carries the stair, the gantry and the shed on it: stringers under the treads, legs either side of the way the cable goes
    for z in (-41.42, -39.78):
        a.beam(M("back"), (x1 + 0.1, -0.12, z), (x0, G - 0.05, z), (0.07, 0.22)); a.beam(M("back"), (-17.75, T - 0.02, z), (-7.9, G - 0.02, z), (0.07, 0.22))
        for x in (-8.3, -11.2, -14.2, -17.1):
            rod(a, "steel", (x, T - 0.1, z - 0.03 * (1 if z < -40 else -1)), (x, T + 1.1 + (G - T) * (x + 17.6) / 9.6, z - 0.03 * (1 if z < -40 else -1)), 0.035, 6)
    legs = (-7.7, -4.5, -1.35, 12.3, 16.5, 20.7)
    for x in legs:
        foot = T if x < 0 else -0.1
        lifts = np.linspace(foot - 0.05, G - 0.1, 3 if x < 0 else 4)     # trestles in lifts, a collar and a rail at every joint
        for p, q in zip(lifts, lifts[1:]):
            for z in (-41.88, -39.32):
                a.beam(M("back"), (x, p + 0.03 * (p > foot), z), (x, q, z), (0.16, 0.16))
                if q < lifts[-1]:
                    box(a, "steel", (x - 0.11, q - 0.09, z - 0.11), (x + 0.11, q + 0.09, z + 0.11), 0.01)
            if q < lifts[-1]:
                a.beam(M("back"), (x, q, -41.88), (x, q, -39.32), (0.1, 0.12))
            if p > foot:
                rod(a, "steel", (x, p, -41.88), (x, q - 0.15, -39.32), 0.04, 6)
        a.beam(M("back"), (x, G - 0.22, -42.0), (x, G - 0.22, -39.2), (0.12, 0.2))
    for z in (-41.88, -39.32):
        a.beam(M("back"), (-8, G - 0.2, z), (x0, G - 0.2, z), (0.14, 0.18))
    # Arms for the caged lamps back here
    a.beam(M("back"), (40, -0.1, -38.75), (40, 4.35, -38.75), (0.2, 0.2)); rod(a, "steel", (40, 4.22, -38.8), (40, 4.22, -38.55), 0.025, 6); rod(a, "steel", (27, 6.42, -41.4), (28, 6.42, -42.42), 0.03, 6)
    a.beam(M("back"), (14, G - 0.05, -41.9), (14, 12.12, -41.9), (0.13, 0.13)); rod(a, "steel", (14, 12.02, -41.9), (14, 12.02, -40.58), 0.03, 6); a.beam(M("back"), (-12, T - 0.05, -41.6), (-12, 8.5, -41.6), (0.24, 0.24)); rod(a, "steel", (-12, 8.42, -41.6), (-12, 8.42, -42.02), 0.03, 6)
    r = B("backstage_rails", "metal"); rail(r, [(x0, G, -39.25), (13.2, G, -39.25)], "steel", top="butter"); rail(r, [(12.8, G, -39.25), (9.2, G, -39.25)], "steel", top="butter"); rail(r, [(x0, G, -41.95), (9.2, G, -41.95)], "steel", top="butter")
    # Sky Control: a shed with a window on to the whole seaside, over the cable's hole
    x0, x1, z0, z1, h = -5.0, 9.0, -42.2, -38.4, 2.7
    wall(m, "back", (x0, z0), (x1, z0), G, G + h, 0.15); wall(m, "back", (x0, z1), (x1, z1), G, G + h, 0.15, [(8.0, 11.2, 0.9, 2.2)]); wall(m, "back", (x1, z0), (x1, z1), G, G + h, 0.15, [(1.0, 2.2, 0, 2.2)]); wall(m, "back", (x0, z0), (x0, z1), G, G + h, 0.15, [(1.0, 2.2, 0, 2.2)]); box(m, "back", (x0 - 0.2, G + h, z0 - 0.2), (x1 + 0.2, G + h + 0.12, z1 + 0.2))
    sign(a, "sky_control", (x1 + 0.1, G + 2.44, -40.6), yaw=-90, scale=0.8)
    box(m, "jade", (2.8, G, -39.4), (6.4, G + 0.85, -38.6), 0.04); box(m, "cream", (2.7, G + 0.85, -39.5), (6.5, G + 0.92, -38.55), 0.02); box(m, "timber", (-3.6, G, -42.0), (-1.6, G + 0.75, -41.2), 0.02)
    for i in range(9):
        a.cyl(M(["red", "butter", "green"][i % 3]), 0.05, 0.04, (3.2 + i * 0.36, G + 0.92, -39.2), seg=10)
    sign(a, "notice", (0.4, G + 1.5, z1 - 0.13), yaw=0, back="timber"); sign(a, "hours", (7.7, G + 1.55, z1 - 0.13), yaw=0, back="timber")
    # Down to the Crescent's door
    n = 30; xa, xb = -5.4, -17.4
    box(m, "timber", (-8.02, G - 0.12, -42.0), (-5, G, -39.2), 0.01)
    for i in range(n):
        x = -8 - (17.6 - 8) * (i + 0.5) / n; y = G - (G - T) * i / n; box(a, "timber", (x - 0.18, y - 0.05, -41.4), (x + 0.18, y, -39.8), 0.01)
    L.slope((-17.7, T, -40.6), (-8.0, G, -40.6), 1.6, surface="wood")
    for z in (-41.45, -39.75):
        rod(a, "steel", (-17.6, T + 1.1, z), (-8, G + 1.1, z), 0.03, 6); L.slope((-17.6, T + 1.1, z), (-8, G + 1.1, z), 0.06, 1.1)
    box(B("terrace", "stone"), "back", (-36, LOW, -43.5), (-1, T, -40.4), 0.0)
    # Paint, brushes and a spare cloud
    for i, (x, z) in enumerate(((39, -36), (39.5, -35.6), (38.6, -35.4), (44.2, -35), (44.6, -35.5), (17, -40.2), (17.4, -40.6), (-21, -39.6), (-21.4, -39.2), (-27, -39))):
        y = G if 13 < x < 20 else (T if x < 0 else -0.02); m.lathe(M("steel"), [(0, 0), (0.15, 0), (0.15, 0.3), (0.13, 0.3), (0.13, 0.26), (0, 0.26)], (x, y, z), seg=12, wear=0); a.cyl(M(["sky", "white", "coral", "butter"][i % 4]), 0.13, 0.02, (x, y + 0.25, z), seg=12)
    for x, y, z in ((30.5, 0, -36.2), (47, 0, -34)):
        for k, (dx, dy, r) in enumerate(((0, 0.7, 0.7), (0.8, 0.6, 0.55), (-0.8, 0.55, 0.5), (0.3, 1.1, 0.5))):
            a.lathe(M("white"), [(0, 0), (r, 0), (r, 0.05), (0, 0.05)], (x + dx, y + dy, z), rot=euler(x=90), seg=18, wear=0)
