"""Second coat: signs on everything, the roofs, the platform, the rooms, the ground, and what is kept behind the sky."""
import math

import numpy as np
import sets
import sky

from dress import GAY, Spot, bear, castle, cornet, deckchair, pail, parasol, rng, stool, ticket, windbreak
from front import AX0, AX1, AZ0, AZ1, DECK, TX1, seabed
from make import ball, box, bulbs, cone, cord, drum, quad, rod, string, wall
from palette import M
from signs import sign
from solids import Mesh, euler
from town import F, G, T, chair, cup, flower, table


def post_sign(B, key, x, z, yaw, y=0.0, h=1.3, back="white", scale=1.0):
    a = B.near(x, z); r = euler(y=yaw); sign(a, key, (x, y + h, z), yaw=yaw + 180, back=back, scale=scale); thick = 0.04 if h < 1.9 else 0.07; q = r @ np.array([0, 0, -0.02 - thick]); rod(a, "white", (x + q[0], y - 0.2, z + q[2]), (x + q[0], y + h, z + q[2]), thick)


def dates(B):
    """Four repairs, four boards, one behind another up the crack. The curve is the one in painted_sky.gdshader."""
    for key, run in (("fill1", -0.728), ("fill2", -0.688), ("fill3", -0.648), ("fill4", -0.608)):
        t = (run + 1.15) / 1.9; y = 1.2 + 27.0 * t * t * (3 - 2 * t)
        p = min((sky.dome(a, y) for a in np.linspace(math.pi, 1.5 * math.pi, 900)), key=lambda q: abs(math.atan2(q[0], sky.CZ - q[2]) - (run - 0.05)))
        f = np.array([-37.0, 0, -20.0]) - (p[0], 0, p[2]); f /= np.linalg.norm(f); sign(B("dates", solid=False), key, tuple(p + f * 0.9 - (0, 0.55, 0)), yaw=math.degrees(math.atan2(-f[0], -f[2])), scale=2.4, back="timber")
        for k in (-0.6, 0.6):                                             # on two posts, behind the board
            x, z = p[0] + 0.75 * f[0] - k * f[2], p[2] + 0.75 * f[2] + k * f[0]; rod(B("dates", solid=False), "timber", (x, T - 0.1, z), (x, p[1] - 0.4, z), 0.08, 6)


def boards(L, B):
    """Every sign that hangs on something big, then the small ones on posts."""
    a = B("big_signs", solid=False)
    dates(B); post_sign(B, "to_village", 19.1, -12.4, 0, y=0.6, h=1.5)
    sign(a, "arcade", (22, DECK + 6.55, AZ0 - 0.27), yaw=0, lit=True, back="gold"); sign(a, "arcade_sub", (22, DECK + 8.62, AZ0 - 0.27), yaw=0, lit=True, back="gold")
    sign(a, "way_out", (59.16, 5.8, 0), yaw=90, scale=1.5, back="butter"); sign(a, "welcome", (66.6, 3.62, 0), yaw=-90, scale=0.5, back="butter", lit=True); sign(a, "tickets", (57.4, 0.55, -2.57), yaw=180, scale=0.9, back="butter")
    sign(a, "love", (TX1 + 1.57, 7.15, 34.5), yaw=-90, lit=True, back="gold"); [rod(a, "steel", (TX1 + 1.1, 7.15 + q, 34.5 + k), (TX1 + 1.52, 7.15 + q, 34.5 + k), 0.04, 6) for q in (-0.35, 0.35) for k in (-0.8, 0.8)]; sign(a, "helter", (50, 3.35, 11.15), yaw=0, back="red")
    for t in (0, 120, 240):                                               # round the kiosk
        r = euler(y=t); p = r @ np.array([0, 0, 2.26]) + (KIOSK[0], 2.74, KIOSK[1]); sign(a, "icecream", tuple(p), yaw=180 + t, scale=0.72, back="white")
    sign(a, "menu_ice", (KIOSK[0] - 0.9, 1.75, KIOSK[1] - 1.72), yaw=0, scale=0.75, back="timber")
    for key, x, z, yaw, h in (("lake", -14.6, 12.2, 90, 2.6), ("jetty", -11.8, 9.6, 180, 2.5), ("swan_rules", -9.9, 13.6, -90, 1.4), ("beach", -4.3, 6.3, 180, 1.35), ("tide", 0.4, 6.3, 180, 1.35), ("deckchairs", 29.6, 6.6, 180, 1.3), ("no_running", 14.4, 6.8, 180, 1.4), ("gulls", 12.3, 6.4, 180, 1.35), ("hours", 53.6, 4.9, 180, 1.4), ("no_running", -33.7, 5.6, 200, 1.3), ("beach", 23.9, 6.5, 180, 1.35), ("deckchairs", -4.4, 8.6, 200, 0.95)):
        post_sign(B, key, x, z, yaw, h=h, y=0 if z < 8 or x < -9 else 0, scale=0.55 if key in ("lake", "jetty") else 1.0)
    w = B("walls_air", solid=False)
    for key, z in (("p_wheel", -5.4), ("p_sun", -7.6), ("p_hiring", 5.4), ("p_haldie", 7.6)):
        sign(w, key, (59.36, 2.0, z), yaw=90, back="white", scale=1.25)
    for key, x in (("p_parade", 10.65), ("glass", 13.0), ("p_wheel", 23.4), ("p_hiring", 25.1), ("p_sun", 27.6), ("p_haldie", 29.3), ("p_tea", 31.0), ("p_swan", 32.7)):
        sign(w, key, (x, DECK + 2.0, AZ0 - 0.23), yaw=0, back="gold", scale=1.15)
    sign(w, "staff", (-43.8, 2.7, 24.7), yaw=0)
    # The arcade's front: stars and a sunburst over the door
    for i in range(9):
        t = math.pi * (0.08 + 0.105 * i); p = np.array([18 + 4.3 * math.cos(t), DECK + 0.6 + 3.5 * math.sin(t), AZ0 - 0.24]); rod(w, "gold", p - (0, 0, 0.004), p + (0, 0, 0.06), 0.05, 8)
        for k in range(5):
            u = math.tau * k / 5 + math.pi / 2; quad(w, ["butter", "white"][i % 2], [p, p + (0.32 * math.cos(u - 0.32) * 0.5, 0.32 * math.sin(u - 0.32) * 0.5, 0), p + (0.34 * math.cos(u), 0.34 * math.sin(u), 0), p + (0.32 * math.cos(u + 0.32) * 0.5, 0.32 * math.sin(u + 0.32) * 0.5, 0)], (0, 0, -1), both=True)
    for i in range(15):
        x = AX0 + 9.4 + i * 1.0 if i < 1 else AX0 + 15.2 + (i - 1) * 1.05; box(w, ["coral", "jade"][i % 2], (x, DECK + 0.02, AZ0 - 0.24), (x + 0.9, DECK + 0.72, AZ0 - 0.2), 0.02) if x < AX1 - 4 else None


KIOSK = (24.8, 3.0)


def ground(L, B):
    """Waves laid in coloured stone along the sea side, rounds in the middle, and what children chalk."""
    g = B("inlay", solid=False)
    for lo, hi in ((-32, 1.0), (10.5, 58)):
        for k, c in enumerate(("jade", "white", "sky", "white")):
            xs = np.arange(lo, hi + 0.01, 0.5); z0 = lambda x, k: 2.35 + 0.55 * k + 0.34 * math.sin(x * 0.9)
            for p, q in zip(xs, xs[1:]):
                quad(g, c, [(p, 0.007, z0(p, k)), (q, 0.007, z0(q, k)), (q, 0.007, z0(q, k + 1)), (p, 0.007, z0(p, k + 1))], (0, 1, 0))
    for x, z, r, c in ((-11, -1.6, 2.0, "coral"), (19, -1.0, 1.8, "sky"), (49, 0.2, 2.2, "coral"), (-42, 10.0, 1.9, "jade"), (-47, -9.5, 1.7, "coral")):
        for i in range(20):
            t0, t1 = math.tau * i / 20, math.tau * (i + 1) / 20; ring = lambda R, t: (x + R * math.cos(t), 0.008, z + R * math.sin(t)); quad(g, [c, "white"][i % 2], [ring(r, t0), ring(r, t1), ring(r * 0.62, t1), ring(r * 0.62, t0)], (0, 1, 0)); quad(g, ["butter", c][i % 2], [ring(r * 0.55, t0), ring(r * 0.55, t1), (x, 0.008, z)], (0, 1, 0))
    for i in range(8):                                                    # hopscotch
        x = -21.6 + i * 0.5; [box(g, "white", (x + a, 0.004, -5.9 + b), (x + c, 0.009, -5.9 + d), 0.0) for w in ((-0.25, 0.25) if i % 3 == 2 else (0,)) for a, b, c, d in ((0, w - 0.24, 0.48, w - 0.215), (0, w + 0.215, 0.48, w + 0.24), (0, w - 0.215, 0.025, w + 0.215), (0.455, w - 0.215, 0.48, w + 0.215))]
    for x, z in ((-7.4, 1.2), (28.4, 0.8), (51.6, -1.6), (-25.4, 0.2)):   # drains, with a wet patch
        g.cyl(M("steel"), 0.34, 0.012, (x, 0.0, z), seg=18); [box(g, "ink", (x - 0.24, 0.012, z - 0.21 + k * 0.1), (x + 0.24, 0.015, z - 0.17 + k * 0.1), 0.0) for k in range(5)]


def flowerbed(B, x0, x1, z0, z1, y=0.0, c="white", seed=0):
    m = B("beds", "stone"); a = B.near((x0 + x1) / 2, (z0 + z1) / 2); box(m, c, (x0, y, z0), (x1, y + 0.32, z1), 0.03); box(a, "grass", (x0 + 0.08, y + 0.3, z0 + 0.08), (x1 - 0.08, y + 0.36, z1 - 0.08), 0.0); r = rng(x0, z0, seed)
    n = max(3, int((x1 - x0) * (z1 - z0) * 5.5))
    for i in range(n):
        flower(a, r.uniform(x0 + 0.2, x1 - 0.2), y + 0.22, r.uniform(z0 + 0.15, z1 - 0.15), int(r.integers(5)))


def gnome(s, x, y, z, c, turn=0.0):
    r = euler(y=turn); s.lathe(c, [(0, 0), (0.13, 0), (0.1, 0.22), (0, 0.24)], (x, y, z), 9); s.ball("rose", 0.08, (x, y + 0.29, z)); s.lathe("red", [(0.09, 0), (0.05, 0.13), (0, 0.22)], (x, y + 0.32, z), 9); s.ball("white", 0.06, tuple(np.array([x, y + 0.23, z]) + r @ np.array([0, 0, 0.05])), (1, 1.3, 0.8))


def town_side(L, B):
    # Foot of the station stair, both flanks, and the flank walls themselves
    a = B("walls_air", solid=False)
    flowerbed(B, -0.9, 0.0, -6.8, -5.4, c="coral"); flowerbed(B, 12.0, 13.6, -6.9, -5.5, c="coral")
    # Roofs over the shops: somebody sunbathes up here
    y = T + 0.02
    for i, (x, z, w) in enumerate(((-24.6, -10.0, 0), (-17.0, -10.2, 1), (-9.4, -10.4, 2), (-4.2, -10.8, 3))):
        s = Spot(B, x, z, 0, y); c, c2 = GAY[i], GAY[(i + 3) % 6]; parasol(s, 0, 0, c, lean=0.1); deckchair(s, -0.95, 0.4, 150, c2); deckchair(s, 0.95, 0.3, 205, c); s.lathe("white", [(0, 0), (0.3, 0), (0.05, 0.04), (0.04, 0.5), (0.26, 0.52), (0, 0.55)], (0, 0, 0.75), 12); s.lathe(["red", "jade"][i % 2], [(0, 0), (0.05, 0), (0.05, 0.18), (0.02, 0.24), (0, 0.24)], (0.08, 0.55, 0.75), 8); cup(s.air, *s.at(-0.1, 0.55, 0.7))
        flowerbed(B, x - 2.6, x - 1.7, z - 2.6, z + 2.0, y, "mint" if i % 2 else "coral", i); gnome(s, -1.5, 0, 1.6, GAY[(i + 1) % 6], 160)
        s.box("white", (1.7, 0.0, -2.2), (2.7, 0.9, -1.4), 0.03, True); s.box("steel", (1.8, 0.9, -2.1), (2.6, 1.05, -1.5), 0.02)      # ventilation, painted
    # The Crescent's lane: post box, milk, washing, a pram, croquet, the dog that is a cut-out
    s = Spot(B, -25.6, -21.5, 0, T); s.solid.lathe(M("red"), [(0, 0), (0.24, 0), (0.24, 1.25), (0.29, 1.3), (0.25, 1.42), (0, 1.48)], s.at(0, 0, 0), seg=16, wear=0); s.box("ink", (-0.12, 1.08, 0.235), (0.12, 1.12, 0.26), 0.0)
    for x in (-20, -8.5, -31.5):
        s = Spot(B, x, -23.6, 0, T); [s.lathe("white", [(0, 0), (0.04, 0), (0.04, 0.15), (0.02, 0.2), (0.024, 0.23), (0, 0.23)], (0.85 + 0.1 * i, 0.03, 0.05), 8) for i in range(3)]; s.box("timber", (-0.45, 0.03, -0.0), (0.45, 0.05, 0.5), 0.0); gnome(s, -1.2, 0.03, 0.6, "blue", 180); gnome(s, 2.8, 0.03, 1.6, "green", 210); s.lathe("mint", [(0, 0), (0.12, 0), (0.14, 0.24), (0.12, 0.24), (0, 0.2)], (-2.2, 0.03, 1.4), 12); s.rod("mint", (-2.08, 0.1, 1.4), (-1.86, 0.26, 1.4), 0.018)
    s = Spot(B, -14.0, -20.6, 25, T); s.box("navy", (-0.28, 0.5, -0.45), (0.28, 0.85, 0.45), 0.1); [s.lathe("steel", [(0.17, -0.01), (0.2, -0.01), (0.2, 0.01), (0.17, 0.01)], (q, 0.2, w), 14, euler(z=90)) for q in (-0.3, 0.3) for w in (-0.32, 0.32)]; [(s.rod("steel", (-0.32, 0.2, w), (0.32, 0.2, w), 0.012), [s.rod("steel", (q, 0.2, w), (q * 0.7, 0.55, w * 0.9), 0.015) for q in (-0.28, 0.28)], [s.rod("steel", (q, 0.015, w), (q, 0.385, w), 0.008) for q in (-0.3, 0.3)], [s.rod("steel", (q, 0.2, w - 0.185), (q, 0.2, w + 0.185), 0.008) for q in (-0.3, 0.3)]) for w in (-0.32, 0.32)]; s.rod("steel", (0, 0.7, 0.45), (0, 1.0, 0.75), 0.02); s.lathe("navy", [(0.3, 0), (0.24, 0.2), (0, 0.32)], (0, 0.82, -0.22), 12)
    s = Spot(B, -34.4, -20.4, 0, T); [s.air.tube(M("white"), [s.at(dx + 0.14 * math.cos(t), 0.26 * math.sin(t), dz) for t in np.linspace(0, math.pi, 9)], 0.012, 5) for dx, dz in ((0, 0), (1.3, 1.2), (2.6, 0.2), (3.9, 1.4))]; [s.ball(c, 0.06, (dx, 0.06, dz)) for c, dx, dz in (("red", 0.6, 0.5), ("butter", 1.9, 0.9), ("sky", 3.1, 1.0))]
    s = Spot(B, -23.0, -17.0, 0, T); s.box("back", (-0.34, 0.2, 0), (0.3, 0.52, 0.02), 0.0); s.ball("timber", 0.12, (-0.42, 0.62, 0.01), (1.2, 1, 0.15)); s.box("timber", (-0.34, 0, 0), (-0.26, 0.25, 0.02), 0.0); s.box("timber", (0.2, 0, 0), (0.28, 0.25, 0.02), 0.0)
    for i, (x, z) in enumerate(((-37.2, -22.5), (-3.0, -22.0), (-26.4, -28.4), (-14.6, -28.6))):
        flowerbed(B, x - 0.9, x + 0.9, z - 0.5, z + 0.5, T, GAY[i], i + 9)


def station(L, B):
    """The platform: people waited here, with luggage."""
    s = Spot(B, 6, -21, 0, T); a = B("station_air", solid=False)
    for sx in (-4.2, 4.2):
        x = 6 + sx
        for k in (-1, 1):
            m = B("benches", "wood"); [box(m, ["coral", "white"][i % 2], (x - 0.22 + i * 0.11, T + 0.45, -21 + k * 1.7 - 1.0), (x - 0.13 + i * 0.11, T + 0.5, -21 + k * 1.7 + 1.0), 0.008) for i in range(5)]; [box(m, "jade", (x - 0.22, T, -21 + k * 1.7 + q - 0.04), (x + 0.28, T + 0.45, -21 + k * 1.7 + q + 0.04), 0.02) for q in (-0.8, 0.8)]
    def case(x, z, w, h, d, c, y=0.0, yaw=0):
        r = euler(y=yaw); s.box(c, (x - w / 2, y, z - d / 2), (x + w / 2, y + h, z + d / 2), 0.03, rot=r); s.box("brass", (x - w / 2 - 0.004, y + h * 0.45, z - 0.03), (x + w / 2 + 0.004, y + h * 0.55, z + 0.03), 0.0, rot=r); s.box("ink", (x - 0.08, y + h, z - 0.015), (x + 0.08, y + h + 0.05, z + 0.015), 0.01, rot=r)
    for i, q in enumerate(((3.4, 0.4, 0.7, 0.46, 0.24), (3.45, 0.75, 0.6, 0.4, 0.2), (3.3, 0.0, 0.8, 0.26, 0.5), (-3.3, -1.7, 0.7, 0.5, 0.24), (-3.0, -2.2, 0.5, 0.36, 0.2), (4.6, 3.4, 0.9, 0.5, 0.5))):
        case(*q[:2], q[2], q[3], q[4], ["timber", "navy", "red", "jade", "timber", "blue"][i], yaw=i * 9 - 20)
    case(3.3, 0.0, 0.6, 0.24, 0.4, "coral", 0.27, 12); bear(s, 4.6, 0.52, 3.4, "pink", 1.2)
    sign(a, "map", (12.72, T + 1.9, -19.0), yaw=90, back="jade"); sign(a, "p_wheel", (12.72, T + 1.75, -22.4), yaw=90, back="white"); sign(a, "p_home", (-0.72, T + 1.75, -17.8), yaw=-90, back="white"); [wall(B("station", "stone"), "white", (x, -24.2), (x, -16.8), T + 0.95, T + 3.0, 0.16) for x in (12.88, -0.88)]
    for x in (1.2, 10.8):
        flowerbed(B, x - 0.8, x + 0.8, -15.4, -14.6, T, "coral", int(x))
    for z in (-16.5, -20.5, -24.5):                                       # beams and hanging lamps
        box(a, "coral", (-0.8, T + 4.7, z - 0.12), (12.8, T + 5.0, z + 0.12), 0.02); string(a, (0.2, T + 4.6, z), (11.8, T + 4.6, z), 0.7, 0.5, kind="bulbs"); [(rod(a, "brass", (x, T + 4.7, z), (x, T + 3.7, z), 0.015, 5), ball(a, "bulb", 0.17, (x, T + 3.55, z), detail=2)) for x in (3, 9)]
    s.solid.lathe(M("red"), [(0, 0), (0.42, 0), (0.42, 0.1), (0.34, 0.16), (0.34, 1.7), (0.44, 1.78), (0, 2.0)], s.at(5.9, 0, -4.6), seg=12, wear=0); s.lathe("white", [(0, 0), (0.24, 0), (0.24, 0.02), (0, 0.02)], (5.9, 1.45, -4.24), 18, euler(x=90)); s.rod("ink", (5.9, 1.45, -4.2), (6.02, 1.56, -4.2), 0.012)     # I speak your weight


def rooms(L, B):
    """Rock shop, tea room, houses: walls and corners."""
    a = B("shop_air", solid=False); s = Spot(B, -23.5, -10, 0, 0.03)
    cols = ["pink", "red", "mint", "sky", "butter", "lilac"]
    for k in range(4):                                                    # sweet jars up the west wall
        box(a, "white", (-26.72, 0.5 + k * 0.55, -13.2), (-26.34, 0.54 + k * 0.55, -8.0), 0.01)
        for i in range(12):
            z = -13.0 + i * 0.43; c = cols[(i * 2 + k) % 6]; a.lathe(M(c), [(0, 0.02), (0.12, 0.02), (0.13, 0.24), (0, 0.27)], (-26.53, 0.52 + k * 0.55, z), seg=9, wear=0); a.lathe(M("red"), [(0, 0.28), (0.09, 0.28), (0.09, 0.34), (0, 0.35)], (-26.53, 0.52 + k * 0.55, z), seg=9, wear=0)
    for i in range(9):                                                    # counter: sticks in tubs, a till, a slab being cut
        x = -26.3 + i * 0.32
        if i < 4:
            a.lathe(M("white"), [(0, 0), (0.1, 0), (0.13, 0.18), (0.1, 0.18), (0, 0.03)], (x, 1.0, -10.8), seg=10, wear=0); [rod(a, cols[(i + q) % 6], (x + 0.05 * math.cos(q * 1.3), 1.03, -10.8 + 0.05 * math.sin(q * 1.3)), (x + 0.11 * math.cos(q * 1.3), 1.36, -10.8 + 0.11 * math.sin(q * 1.3)), 0.016, 6) for q in range(6)]
    box(a, "brass", (-23.6, 1.0, -11.15), (-23.1, 1.32, -10.7), 0.05); box(a, "white", (-23.52, 1.32, -11.05), (-23.18, 1.52, -10.95), 0.02); rod(a, "pink", (-24.9, 1.08, -10.85), (-24.1, 1.08, -10.85), 0.075, 14); [a.cyl(M("white"), 0.075, 0.03, (-24.02 + q * 0.07, 1.0, -10.6 - q * 0.06), seg=12) for q in range(3)]
    for i in range(14):                                                   # canes and lollies from the ceiling
        x, z = -26.0 + (i % 7) * 0.85, -12.2 + (i // 7) * 2.6; rod(a, "white", (x, 3.1, z), (x, 2.62, z), 0.006, 4); a.cyl(M(cols[i % 6]), 0.17, 0.05, (x, 2.45, z - 0.025), rot=euler(x=90), seg=14); a.cyl(M("white"), 0.1, 0.056, (x, 2.45, z - 0.028), rot=euler(x=90), seg=12); a.cyl(M(cols[(i + 2) % 6]), 0.05, 0.062, (x, 2.45, z - 0.031), rot=euler(x=90), seg=10)
    stool(s, 0.6, 1.6, "red"); string(a, (-26.8, 3.0, -7.4), (-20.2, 3.0, -7.4), 0.3, 0.4, size=0.2)
    # Tea room
    m = B("tea", "wood")
    for x, z in ((-11, -9.0), (-4.2, -9.0)):
        x -= 0.05; z += 0.2
        for k, (r, h) in enumerate(((0.16, 0.8), (0.11, 0.95))):          # cake stand
            a.lathe(M("white"), [(0, 0), (r, 0), (r + 0.01, 0.015), (0, 0.012)], (x, h, z), seg=14, wear=0); [ball(a, ["pink", "cream", "timber"][q % 3], 0.035, (x + r * 0.65 * math.cos(q * 1.5), h + 0.035, z + r * 0.65 * math.sin(q * 1.5)), detail=1) for q in range(4)]
        rod(a, "brass", (x, 0.77, z), (x, 1.08, z), 0.008, 5)
    rod(m, "timber", (-6.15, 0, -7.42), (-6.15, 1.85, -7.42), 0.03); [rod(a, "timber", (-6.15, 1.7, -7.42), (-6.15 + 0.16 * math.cos(q), 1.82, -7.42 + 0.16 * math.sin(q)), 0.012, 5) for q in (0, 1.57, 3.14, 4.7)]; a.lathe(M("jade"), [(0, 1.7), (0.1, 1.66), (0.2, 0.95), (0.12, 0.9), (0, 1.0)], (-6.15, 0.08, -7.52), seg=9, wear=0); a.lathe(M("ink"), [(0, 0.12), (0.1, 0.11), (0.11, 0.02), (0.19, 0), (0, 0.01)], (-6.15, 1.83, -7.42), seg=14, wear=0)
    for k in range(2):                                                    # crockery behind the counter
        box(a, "white", (-12.3, 1.45 + k * 0.45, -13.76), (-7.0, 1.48 + k * 0.45, -13.4), 0.01)
        for i in range(16):
            x = -12.1 + i * 0.33
            (cup(a, x, 1.48 + k * 0.45, -13.5) if i % 3 else a.lathe(M(GAY[(i + k) % 6]), [(0, 0), (0.08, 0), (0.1, 0.1), (0.05, 0.17), (0, 0.19)], (x, 1.48 + k * 0.45, -13.5), seg=10, wear=0))
    a.lathe(M("rose"), [(0, 0), (0.17, 0), (0.17, 0.12), (0, 0.13)], (-8.6, 1.06, -11.8), seg=14, wear=0); string(a, (-12.6, 2.95, -8.2), (-2.4, 2.95, -8.2), 0.35, 0.42, ("red", "white", "sky"), size=0.2); sign(a, "p_tea", (-12.72, 1.75, -11.8), yaw=-90, back="white"); sign(a, "lost", (-2.29, 1.7, -11.2), yaw=90, back="timber")
    # Number two: rug, curtains, lamp, ducks up the wall. Number three: rug, papers, trophy
    h = B("dinner", solid=False); x, y = -20, T
    for r0, c in ((1.9, "red"), (1.6, "butter"), (1.3, "red"), (0.9, "navy")):
        h.lathe(M(c), [(0, 0), (r0, 0), (r0, 0.004), (0, 0.004)], (x, y + 0.031 + (1.9 - r0) * 0.004, -28.2), seg=26, squash=1.0, wear=0)
    for q in (-1, 1):
        for wx, zf, sg in ((x + 0.2, -30.8, 1), (x - 2.3, -24.22, -1), (x + 2.3, -24.22, -1)):
            for i in range(4):
                h.lathe(M("coral"), [(0.07, 0), (0.05, 0.8), (0.07, 1.5)], (wx + q * (1.0 + 0.1 * i), y + 0.85, zf + 0.06 * sg), seg=6, wear=0)
            rod(h, "brass", (wx + q * 1.42, y + 2.33, zf + 0.06 * sg), (wx + q * 1.42, y + 2.33, zf - 0.13 * sg), 0.015, 5)
            if q < 0:                                                     # the curtains hang from a pole
                rod(h, "brass", (wx - 1.45, y + 2.33, zf + 0.06 * sg), (wx + 1.45, y + 2.33, zf + 0.06 * sg), 0.02, 6)
    for i in range(3):
        ball(h, "white", 0.09, (x - 3.76, y + 1.5 + i * 0.22, -28.6 + i * 0.4), (0.4, 0.8, 1.4)); ball(h, "jade", 0.05, (x - 3.76, y + 1.58 + i * 0.22, -28.76 + i * 0.4), detail=1)
    rod(h, "brass", (x - 3.2, y, -30.3), (x - 3.2, y + 1.68, -30.3), 0.028); [rod(h, "brass", (x - 3.2 - a, y + 1.66, -30.3 - b), (x - 3.2 + a, y + 1.66, -30.3 + b), 0.008, 5) for a, b in ((0.15, 0), (0, 0.15))]; h.lathe(M("butter"), [(0.24, 1.35), (0.14, 1.7), (0.13, 1.7), (0.22, 1.35)], (x - 3.2, y, -30.3), seg=14, wear=0); ball(h, "bulb", 0.06, (x - 3.2, y + 1.46, -30.3), detail=1); box(h, "coral", (x - 3.7, y, -26.6), (x - 3.0, y + 0.42, -25.0), 0.08); box(h, "coral", (x - 3.78, y + 0.3, -26.6), (x - 3.55, y + 0.95, -25.0), 0.08); rod(h, "white", (x, y + 2.9, -28.2), (x, y + 2.2, -28.2), 0.01, 5); h.lathe(M("mint"), [(0, 2.21), (0.06, 2.2), (0.34, 1.95), (0.32, 1.95), (0.05, 2.15)], (x, y, -28.2), seg=16, wear=0)
    x = -8.5; h.lathe(M("jade"), [(0, 0), (2.4, 0), (2.4, 0.004), (0, 0.004)], (x, y + 0.032, -27.3), seg=28, wear=0); h.lathe(M("butter"), [(0, 0), (2.1, 0), (2.1, 0.004), (0, 0.004)], (x, y + 0.036, -27.3), seg=28, wear=0); h.lathe(M("jade"), [(0, 0), (1.9, 0), (1.9, 0.004), (0, 0.004)], (x, y + 0.04, -27.3), seg=28, wear=0)
    r = rng(3, 3); [box(h, "white", (x - 1.4 + 0.3 * i, y + 0.812 + 0.002 * i, -28.9 + 0.08 * (i % 3)), (x - 1.2 + 0.3 * i, y + 0.815 + 0.002 * i, -28.6 + 0.08 * (i % 3)), 0.0) for i in range(8)]; h.lathe(M("gold"), [(0, 0), (0.09, 0), (0.03, 0.05), (0.03, 0.14), (0.12, 0.2), (0.13, 0.36), (0.11, 0.36), (0, 0.2)], (x + 0.9, y + 0.81, -28.5), seg=14, wear=0); h.lathe(M("steel"), [(0, 0), (0.12, 0), (0.12, 0.2), (0.05, 0.26), (0, 0.26)], (x - 3.55, y + 1.9, -30.4), seg=12, wear=0)


def arcade_more(L, B):
    y = DECK + 0.03; a = B("arcade_air", solid=False); n = B("arcade_neon", solid=False)
    for i in range(6):                                                    # strings of bulbs from the columns, a mirror ball between them
        z = 23.2 + i * 2.6; string(a, (6.6, 5.1, z), (25.6, 5.1, z), 0.75, 0.62, kind="party" if i % 2 else "bulbs")
    ball(a, "steel", 0.42, (15, 4.35, 30.6), detail=3); rod(a, "steel", (15, 4.7, 30.6), (15, 5.6, 30.6), 0.015)
    for i in range(26):
        t, p = i * 2.4, -1 + 2 * (i + 0.5) / 26; q = math.sqrt(1 - p * p); ball(a, ["screen_glow", "neon_pink", "neon_blue"][i % 3], 0.045, (15 + 0.42 * q * math.cos(t), 4.35 + 0.42 * p, 30.6 + 0.42 * q * math.sin(t)), detail=1)
    for x, z, c in ((20.5, 23.1, "neon_yellow"),):
        for k in range(3):                                                # arrow towards the gallery
            rod(n, c, (22.4 + k * 0.7, 4.3, 22.345), (22.8 + k * 0.7, 4.0, 22.345), 0.035, 6); rod(n, c, (22.4 + k * 0.7, 3.7, 22.345), (22.8 + k * 0.7, 4.0, 22.345), 0.035, 6)
    # Pinball down the middle
    for i, (x, z, yaw) in enumerate(((14.2, 24.9, 0), (15.4, 24.9, 0), (15.0, 33.6, 180), (16.2, 33.6, 180))):
        s = Spot(B, x, z, yaw, y, name="cabinets"); s.box(["red", "navy", "jade", "orange"][i], (-0.36, 0.72, -0.7), (0.36, 0.98, 0.7), 0.03, True); s.box("screen_glow", (-0.3, 0.975, -0.62), (0.3, 0.99, 0.55), 0.0); [s.rod("steel", (q * 0.32, 0, w), (q * 0.32, 0.74, w), 0.025) for q in (-1, 1) for w in (-0.62, 0.62)]; s.box(["red", "navy", "jade", "orange"][i], (-0.36, 0.98, -0.72), (0.36, 1.75, -0.52), 0.02, True); s.sign(f"cab{(i * 2 + 1) % 6}", (0, 1.45, -0.512), lit=True, scale=0.85); [s.lathe(GAY[q % 6], [(0, 0), (0.06, 0), (0.06, 0.05), (0, 0.07)], (-0.14 + 0.14 * (q % 3), 0.99, -0.35 + 0.18 * (q // 3)), 10) for q in range(6)]; [s.box("white", (q * 0.13 - 0.07, 0.99, 0.4), (q * 0.13 + 0.07, 1.01, 0.43), 0.0) for q in (-1, 1)]
    # Back room: boxes of bears, a mop, a coat, tea
    s = Spot(B, 7.2, 38.6, 90, y)
    for i, (px, pz, w, h) in enumerate(((0, 0, 0.9, 0.7), (0.05, 0, 0.7, 0.55), (-1.1, 0.1, 0.8, 0.8), (-2.2, 0.0, 0.9, 0.6), (-2.1, 0.0, 0.6, 0.5))):
        b = 0.0 if i not in (1, 4) else (0.7 if i == 1 else 0.6); s.box("timber", (px - w / 2, b, pz - 0.35), (px + w / 2, b + h, pz + 0.35), 0.01, b == 0); s.box("butter", (px - w / 2 - 0.003, b + h * 0.4, pz - 0.353), (px + w / 2 + 0.003, b + h * 0.55, pz + 0.353), 0.0)
    [bear(s, -1.1 + 0.18 * (i % 3 - 1), 0.78 + 0.1 * (i // 3), 0.1 + 0.15 * (i % 2), GAY[i], 0.9) for i in range(6)]
    s = Spot(B, 17.4, 41.4, 180, y); s.rod("timber", (0, 0, 0), (0.25, 1.5, -0.2), 0.018); s.ball("white", 0.14, (0, 0.08, 0), (1, 0.6, 1)); s.lathe("steel", [(0, 0), (0.15, 0), (0.18, 0.28), (0.16, 0.28), (0, 0.24)], (0.45, 0, 0.1), 14); a2 = B("arcade_air", solid=False); sign(a2, "p_parade", (12.2, y + 1.8, 37.22), yaw=180, scale=0.9, back="gold"); sign(a2, "notice", (22.9, y + 1.7, 37.22), yaw=180, back="timber"); sign(a2, "staff", (15.7, y + 2.78, 37.23), yaw=180, back="navy")


def pier_more(L, B):
    for i, z in enumerate((9.4, 12.6, 16.6, 19.4)):
        for x, yaw in ((14.9, 90), (21.1, -90)):
            if (i + (x > 18)) % 2 == 0:
                s = Spot(B, x, z, yaw, DECK, name="benches"); [s.box(["coral", "white"][k % 2], (-0.9, 0.45, -0.2 + k * 0.12), (0.9, 0.49, -0.1 + k * 0.12), 0.006, True) for k in range(4)]; [s.box(["white", "coral"][k % 2], (-0.9, 0.62 + k * 0.14, -0.3), (0.9, 0.73 + k * 0.14, -0.26), 0.006, True) for k in range(3)]; [s.box("jade", (q - 0.03, 0, -0.28), (q + 0.03, 0.95, 0.2), 0.01, True) for q in (-0.8, 0.8)]
                if i % 2:
                    s.box("white", (-0.5, 0.5, -0.1), (-0.1, 0.505, 0.15), 0.0); s.lathe("butter", [(0, 0.13), (0.09, 0.12), (0.1, 0.02), (0.19, 0), (0, 0.01)], (0.4, 0.5, 0.0), 12)
            else:
                s = Spot(B, x, z, yaw, DECK); s.rod("timber", (-0.2, 0.0, 0.1), (0.0, 0.94, -0.8), 0.016, 5); s.rod("timber", (0.0, 0.94, -0.8), (0.14, 1.6, -1.43), 0.013, 5); e = s.at(0.14, 0, -1.6); s.ball("steel", 0.02, (0.14, 1.6, -1.43)); cord(s.at(0.14, 1.6, -1.43), (e[0], float(seabed(e[0], e[2])) - 0.09, e[2]), r=0.004); s.box("timber", (-0.4, 0, -0.3), (0.0, 0.25, 0.0), 0.01); s.lathe("sky", [(0, 0), (0.12, 0), (0.15, 0.26), (0.13, 0.26), (0, 0.2)], (0.4, 0, -0.2), 12); s.ball("steel", 0.05, (0.4, 0.26, -0.2), (2.2, 0.6, 0.7))
    a = B("pier_air", solid=False)
    for z in (8.4, 13.0, 18.0):
        for x, q in ((14.05, -1), (21.95, 1)):                            # lifebuoys
            a.tube(M("red"), [(x + q * 0.01, DECK + 0.62 + 0.26 * math.cos(t), z + 0.26 * math.sin(t)) for t in np.linspace(0, math.tau, 18)], 0.06, 7); [ball(a, "white", 0.075, (x + q * 0.01, DECK + 0.62 + 0.26 * math.cos(t), z + 0.26 * math.sin(t)), detail=1) for t in (0.8, 2.4, 3.9, 5.5)]
    for x, z, k in ((4.6, 27.4, 0), (4.4, 36.6, 1)):                      # west deck: pots, nets, a rowing boat upside down
        s = Spot(B, x, z, 90, DECK); [s.lathe(["timber", "rope"][q % 2], [(0, 0), (0.26, 0), (0.26, 0.3), (0, 0.36)], (-0.6 + 0.6 * (q % 3), 0.33 * (q // 3), 0.0), 10) for q in range(5)]; s.lathe("rope", [(0.1, 0), (0.24, 0.02), (0.26, 0.1), (0.1, 0.12)], (1.2, 0, 0.1), 14)


def behind(L, B):
    """Backstage. Spare suns, flat clouds, a rail of Haldie heads, and where the sky crew has its tea."""
    m = B("backstage", "wood"); y = 0.0; s = Spot(B, 44.6, -37.4, 180, y)
    for i in range(5):                                                    # painted flats leaning in a stack
        s.box("back", (-1.6 + i * 0.12, 0, -0.5 + i * 0.16), (1.2 + i * 0.12, 2.6 - 0.2 * (i % 2), -0.46 + i * 0.16), 0.0, i == 4, euler(x=-7)); s.box(["sky", "coral", "sky", "lilac", "sky"][i], (-1.56 + i * 0.12, 0.05, -0.455 + i * 0.16), (1.16 + i * 0.12, 2.5 - 0.2 * (i % 2), -0.45 + i * 0.16), 0.0, rot=euler(x=-7))
    for x, z, r, c in ((38.0, -41.9, 1.0, "butter"), (39.9, -42.4, 1.25, "orange"), (36.4, -42.4, 0.8, "lemon")):      # suns that did not get the part
        a = B.near(x, z); a.cyl(M(c), r, 0.08, (x, r * 1.32, z), rot=euler(x=90), seg=26); rod(a, "timber", (x, r * 1.4, z + 0.01), (x + 0.1, -0.05, z - 0.45), 0.05, 6); [quad(a, c, [(x + r * 0.96 * math.cos(t - 0.15), r * 1.32 + r * 0.96 * math.sin(t - 0.15), z + 0.05), (x + r * 0.96 * math.cos(t + 0.15), r * 1.32 + r * 0.96 * math.sin(t + 0.15), z + 0.05), (x + r * 1.32 * math.cos(t), r * 1.32 + r * 1.32 * math.sin(t), z + 0.05)], (0, 0, 1), both=True) for t in np.linspace(0, math.tau, 13)[:-1]]; [ball(a, "ink", 0.09 * r, (x + q * 0.32 * r, r * 1.5, z + 0.1), (0.8, 1.3, 0.5), 1) for q in (-1, 1)]; a.tube(M("ink"), [(x + 0.45 * r * math.cos(t), r * 1.2 + 0.32 * r * math.sin(t) * (1 if r != 0.8 else -1) - (0 if r != 0.8 else 0.2), z + 0.1) for t in np.linspace(math.pi * 1.15, math.pi * 1.85, 9)], 0.03, 5)
    s = Spot(B, 32.0, -36.6, 0, 0.0); s.rod("steel", (-1.5, -0.03, 0), (-1.5, 1.9, 0), 0.05); s.rod("steel", (1.5, -0.03, 0), (1.5, 1.9, 0), 0.05); [s.rod("steel", (q, 0.02, -0.4), (q, 0.02, 0.4), 0.04) for q in (-1.5, 1.5)]; s.rod("steel", (-1.5, 1.85, 0), (1.5, 1.85, 0), 0.03)
    for i in range(4):                                                    # spare Haldies, heads only, all smiling
        x = -1.05 + i * 0.7; s.rod("steel", (x, 1.85, 0), (x, 1.6, 0), 0.01); s.lathe("butter", [(0, 0), (0.2, 0.02), (0.26, 0.2), (0.26, 0.5), (0.2, 0.62), (0, 0.62)], (x, 0.75, 0), 16); s.lathe("steel", [(0.2, 0), (0.12, 0.16), (0, 0.32)], (x, 1.36, 0), 12); [s.ball("white", 0.07, (x + q * 0.1, 1.2, 0.22), (1, 1.2, 0.5)) for q in (-1, 1)]; [s.ball("ink", 0.03, (x + q * 0.1 + 0.015, 1.2, 0.26)) for q in (-1, 1)]; s.box("ink", (x - 0.13, 0.93, 0.225), (x + 0.13, 1.03, 0.25), 0.02); [s.box("white", (x - 0.11 + 0.045 * q, 0.98, 0.245), (x - 0.075 + 0.045 * q, 1.03, 0.256), 0.0) for q in range(5)]
    s = Spot(B, 47.6, -39.4, -60, 0.0); s.box("timber", (-0.8, 0.7, -0.4), (0.8, 0.75, 0.4), 0.01, True); [s.rod("steel", (a, 0, b), (a, 0.7, b), 0.02) for a in (-0.7, 0.7) for b in (-0.32, 0.32)]; [cup(s.air, *s.at(-0.5 + 0.3 * i, 0.75, 0.1 * (i % 2))) for i in range(4)]; s.lathe("sky", [(0, 0), (0.11, 0), (0.14, 0.12), (0.06, 0.2), (0, 0.22)], (0.55, 0.75, 0), 12); chair(s.solid, *[s.at(-0.3, 0, 0.9)[k] for k in (0, 2)], 120, 0.0, "steel"); chair(s.solid, *[s.at(0.5, 0, 0.95)[k] for k in (0, 2)], 140, 0.0, "steel")
    for i in range(14):
        x = 18.5 + (i % 7) * 0.45; z = -42.9 + (i // 7) * 0.45; a = B.near(x, z); a.lathe(M("steel"), [(0, 0), (0.17, 0), (0.17, 0.36), (0.15, 0.36), (0.15, 0.3), (0, 0.3)], (x, -0.025, z), seg=11, wear=0); a.cyl(M(["sky", "white", "coral", "butter", "lilac"][i % 5]), 0.15, 0.02, (x, 0.3, z), seg=11)
    # On the gantry
    s = Spot(B, 17.0, -41.5, 0, G); s.box("timber", (-1.6, 0, -0.3), (-0.4, 0.5, 0.2), 0.02, True); s.lathe("steel", [(0, 0), (0.14, 0), (0.14, 0.3), (0, 0.26)], (-0.1, 0, 0), 11); s.rod("timber", (-0.1, 0.2, 0), (0.05, 0.75, -0.1), 0.012); s.box("white", (-1.3, 0.5, -0.2), (-0.9, 0.52, 0.1), 0.0)
    # Sky Control: wind-up clouds, a chart of the sun, coats
    s = Spot(B, 0, -41.9, 0, G); s.box("back", (-0.6, 1.0, -0.24), (2.6, 2.2, -0.1), 0.0); s.box("cream", (-0.5, 1.05, -0.1), (2.5, 2.15, -0.09), 0.0); s.air.tube(M("red"), [s.at(-0.3 + 2.6 * u, 1.2 + 0.8 * math.sin(math.pi * u), -0.07) for u in np.linspace(0, 1, 16)], 0.015, 5); s.lathe("butter", [(0, 0), (0.1, 0), (0.1, 0.02), (0, 0.02)], (1.98, 1.42, -0.08), 14, euler(x=90)); s.box("timber", (4.6, 0, 0.0), (6.6, 1.9, 0.35), 0.01, True); [s.box(["red", "navy", "jade", "butter", "timber"][i % 5], (4.7 + 0.12 * (i % 14), 0.2 + 0.55 * (i // 14), 0.34), (4.79 + 0.12 * (i % 14), 0.55 + 0.55 * (i // 14), 0.4), 0.0) for i in range(42)]; stool(s, 4.5, 1.7, "coral"); stool(s, 3.4, 1.8, "coral", True)


def beach_more(L, B, sea):
    for i, (x, z) in enumerate(((-2.4, 9.8), (3.0, 11.6), (11.6, 12.4), (24.0, 9.6), (47.4, 21.4), (57.0, 19.0), (52.6, 21.6), (-8.0, 13.6))):
        s = Spot(B, x, z, 0); g = lambda px, pz: float(sea(x + px, z + pz)); r = rng(x, z)
        for k in range(3):
            px, pz = r.uniform(-1.6, 1.6), r.uniform(-1.2, 1.2); u = (i + k) % 4
            if u == 0:
                castle(s, px, pz, g(px, pz), 1.0)
            elif u == 1:
                pail(s, px, g(px, pz) - 0.03, pz, GAY[(i + k) % 6], 75 * (k % 2)); s.rod("sky", (px + 0.2, g(px + 0.2, pz) + 0.006, pz), (px + 0.5, g(px + 0.5, pz + 0.1) + 0.006, pz + 0.1), 0.012, 5)
            elif u == 2:
                s.ball(["pink", "white"][k % 2], 0.06, (px, g(px, pz) + 0.02, pz), (1.3, 0.5, 1)); [s.ball("white", 0.03, (px + 0.25 * q, g(px + 0.25 * q, pz + 0.2 + 0.1 * (q % 2)) + 0.005, pz + 0.2 + 0.1 * (q % 2)), (1.2, 0.5, 1)) for q in range(4)]
            else:
                cornet(s, px, pz, g(px, pz), r.uniform(0, 6), GAY[i % 6])
        for q in range(9):                                                # footprints that go down to the water, and do not come back
            px, pz = -0.2 + 0.18 * (q % 2) + 0.05 * q, -1.2 + q * 0.42; s.box("hill", (px - 0.05, g(px, pz) - 0.04, pz - 0.12), (px + 0.05, g(px, pz) + 0.009, pz + 0.12), 0.0)
    for x, z, yaw, c in ((56.2, 16.6, 20, "coral"), (48.6, 17.6, -30, "sky")):     # pedalos drawn up
        y = float(sea(x, z)); s = Spot(B, x, z, yaw, y, name="huts"); [s.box(c, (q * 0.55 - 0.2, 0.05, -1.2), (q * 0.55 + 0.2, 0.4, 1.2), 0.12, True) for q in (-1, 1)]; s.box("white", (-0.7, 0.4, -0.6), (0.7, 0.5, 0.8), 0.03, True); s.box(c, (-0.6, 0.5, -0.6), (0.6, 1.0, -0.45), 0.05); [s.box("ink", (q * 0.3 - 0.06, 0.48, 0.45), (q * 0.3 + 0.06, 0.6, 0.65), 0.01) for q in (-1, 1)]


def under(L, B):
    """What has been collected under the pier: hats, buckets, half a swan, all hung up neatly."""
    m = B("webs", solid=False); lines = B("WebCords", solid=False, far=70); r = np.random.default_rng(21); sag = lambda a, b, d, n=11: [a + (b - a) * u - np.array([0, d * 4 * u * (1 - u), 0]) for u in np.linspace(0, 1, n)]
    piles = [(x, z) for x in np.arange(3.6, 39, 5.7) for z in np.arange(22.6, 43.6, 5.1) if not (7.5 < x < 12 and z > 36)]
    for i, (x, z) in enumerate(piles):
        near = [p for p in piles if 0 < math.dist(p, (x, z)) < 8.0]
        for k in range(4):
            p = near[(i * 3 + k) % len(near)]; a = np.array([x, r.uniform(-0.6, 0.25), z]); b = np.array([p[0], r.uniform(-0.6, 0.25), p[1]]); u = (b - a) * (1, 0, 1); u *= 0.16 / np.linalg.norm(u); lines.tube(M("web"), sag(a + u, b - u, r.uniform(0.05, 0.3)), [0.035 - 0.02 * math.sin(math.pi * u) for u in np.linspace(0, 1, 11)], 5)
        m.lathe(M("web"), [(0.2, -0.75), (0.3, -0.5), (0.24, -0.1), (0.4, 0.3)], (x, 0, z), seg=9, wear=0); [ball(m, "white", 0.05, (x + 0.2 * math.cos(q * 1.9), -0.7 - 0.09 * q, z + 0.2 * math.sin(q * 1.9)), (1, 0.7, 1), 1) for q in range(5)]
    for i in range(26):
        x, z = r.uniform(5, 30), r.uniform(24, 40); m.tube(M("web"), [(x, 0.32, z), (x + 0.02, 0.0, z), (x, -0.27, z)], 0.01, 4); s = Spot(B, x, z, r.uniform(0, 360), -0.28); u = i % 4
        if u == 0:
            s.lathe("butter", [(0, 0.16), (0.09, 0.15), (0.11, 0.03), (0.21, 0.0), (0, 0.02)], (0, 0, 0), 12)
        elif u == 1:
            pail(s, 0, 0, 0, GAY[i % 6])
        elif u == 2:
            s.ball("web", 0.16, (0, 0.1, 0), (0.8, 1.3, 0.8))
        else:
            bear(s, 0, 0, 0, GAY[i % 6])


def all(L, B, sea):
    boards(L, B); ground(L, B); town_side(L, B); station(L, B); rooms(L, B); arcade_more(L, B); pier_more(L, B); behind(L, B); beach_more(L, B, sea); under(L, B); lane(L, B); rough(L); third(L, B)


def lane(L, B):
    """The Crescent's own street: paving, a mural that is trying hard, and a backstage somebody works in."""
    g = B("inlay_up", solid=False); y = T + 0.012; r = rng(9, 9)
    for i in range(46):                                                   # a ribbon of diamonds down the middle, between two lines
        x = -38.6 + i * 1.1; c = ["coral", "butter", "sky", "mint"][i % 4]
        if x > 11.6:
            break
        quad(g, c, [(x, y, -19.6), (x + 0.5, y, -20.1), (x + 1.0, y, -19.6), (x + 0.5, y, -19.1)], (0, 1, 0))
        for z in (-20.45, -18.75):
            quad(g, "sky", [(x, y, z - 0.07), (x + 0.85, y, z - 0.07), (x + 0.85, y, z + 0.07), (x, y, z + 0.07)], (0, 1, 0))
    for i in range(170):                                                  # odd slabs in the rest
        x, z = -39 + 0.8 * int(r.integers(62)), r.choice((-22.4, -21.6, -20.9, -17.9, -17.1, -16.3)) ; c = r.choice(("cream", "mint", "rose", "butter")); quad(g, c, [(x, y - 0.004, z), (x + 0.76, y - 0.004, z), (x + 0.76, y - 0.004, z + 0.66), (x, y - 0.004, z + 0.66)], (0, 1, 0)) if x < 11.2 else None
    # Mural on the back of the float shed: the sea, by somebody who had been told about it
    a = B("mural", solid=False); x0, x1, z, y0, y1 = -35.9, -27.1, -14.4, T, T + 3.05; f = lambda k: z - 0.0018 * k
    box(a, "sky", (x0, y0, f(1)), (x1, y1, z), 0.0); N = (0, 0, -1)
    for k, (h, c, amp, w) in enumerate(((1.35, "blue", 0.0, 1), (0.95, "jade", 0.1, 3.0), (0.6, "butter", 0.12, 1.1))):
        xs = np.linspace(x0, x1, 45)
        for p, q in zip(xs, xs[1:]):
            quad(a, c, [(p, y0, f(2 + k)), (q, y0, f(2 + k)), (q, y0 + h + amp * math.sin(q * w), f(2 + k)), (p, y0 + h + amp * math.sin(p * w), f(2 + k))], N)
    disc = lambda c, cx, cy, rad, k, n=20: [quad(a, c, [(cx + rad * math.cos(t0), cy + rad * math.sin(t0), f(k)), (cx + rad * math.cos(t1), cy + rad * math.sin(t1), f(k)), (cx, cy, f(k))], N) for t0, t1 in zip(np.linspace(0, math.tau, n + 1), np.linspace(0, math.tau, n + 1)[1:])]
    disc("orange", -33.6, T + 2.3, 0.45, 5); disc("butter", -33.6, T + 2.3, 0.34, 6)
    for i in range(12):
        t = i * math.tau / 12; quad(a, "orange", [(-33.6 + 0.5 * math.cos(t - 0.09), T + 2.3 + 0.5 * math.sin(t - 0.09), f(5)), (-33.6 + 0.5 * math.cos(t + 0.09), T + 2.3 + 0.5 * math.sin(t + 0.09), f(5)), (-33.6 + 0.72 * math.cos(t), T + 2.3 + 0.72 * math.sin(t), f(5))], N)
    for cx, k in ((-30.8, 1.0), (-28.6, 0.7)):                            # boats
        quad(a, "red", [(cx - 0.5 * k, T + 1.4, f(6)), (cx + 0.5 * k, T + 1.4, f(6)), (cx + 0.35 * k, T + 1.18, f(6)), (cx - 0.35 * k, T + 1.18, f(6))], N); quad(a, "white", [(cx + 0.04, T + 1.45, f(6)), (cx + 0.04, T + 1.45 + 0.9 * k, f(6)), (cx + 0.45 * k, T + 1.5, f(6))], N); quad(a, "butter", [(cx - 0.04, T + 1.45, f(6)), (cx - 0.04, T + 1.45 + 0.7 * k, f(6)), (cx - 0.32 * k, T + 1.5, f(6))], N)
    for i, cx in enumerate((-35.0, -32.4, -31.2, -28.0)):                 # bathers, all facing away
        c = ["navy", "coral", "lilac", "red"][i]; quad(a, "rose", [(cx - 0.13, T + 0.3, f(7)), (cx + 0.13, T + 0.3, f(7)), (cx + 0.15, T + 0.85, f(7)), (cx - 0.15, T + 0.85, f(7))], N); quad(a, c, [(cx - 0.15, T + 0.36, f(8)), (cx + 0.15, T + 0.36, f(8)), (cx + 0.16, T + 0.7, f(8)), (cx - 0.16, T + 0.7, f(8))], N); disc("rose", cx, T + 1.0, 0.13, 7, 12); disc(["ink", "timber", "orange", "ink"][i], cx, T + 1.02, 0.135, 8, 12)
    # one of them is facing you
    disc("rose", -29.4, T + 1.0, 0.13, 7, 12); quad(a, "jade", [(-29.55, T + 0.3, f(7)), (-29.25, T + 0.3, f(7)), (-29.25, T + 0.85, f(7)), (-29.55, T + 0.85, f(7))], N); disc("ink", -29.45, T + 1.03, 0.02, 9, 8); disc("ink", -29.35, T + 1.03, 0.02, 9, 8)
    flowerbed(B, -35.8, -27.2, -15.1, -14.5, T, "coral", 4)
    # Terrace edge: boxes of flowers, a bench that looks at the wheel
    for x in (-24.6, -18.2, -11.8, -5.4):
        flowerbed(B, x - 1.3, x + 1.3, -15.3, -14.6, T, "mint", int(x))
    for x in (-21.4, -8.6):
        s = Spot(B, x, -15.6, 0, T, name="benches"); [s.box(["coral", "white"][k % 2], (-0.9, 0.45, -0.2 + k * 0.12), (0.9, 0.49, -0.1 + k * 0.12), 0.006, True) for k in range(4)]; [s.box("jade", (q - 0.03, 0, -0.2), (q + 0.03, 0.45, 0.24), 0.01, True) for q in (-0.8, 0.8)]; cornet(s, 0.4, 0.5, 0.0, 2, "pink")


def rough(L):
    """What the management does not show: the passage, behind the sky, and the cable's tunnel. Real things, plainly used."""
    L.set(sets.tea_break, 78.0, 0, -2.6, 180)
    L.set(sets.watch, 50.0, -0.02, -41.8, 180); L.set(sets.half_done, 25.6, -0.02, -36.8, 200)
    L.litter((-6, -3, -100), (14, 14, -46))
    for x, z in ((14, -42.8), (16.8, -42.9), (45.8, -42.6)):
        L.piece("crate_wood", x, 0, z, 10 * x % 40)
    L.piece("ladder" if "ladder" in sets.KIT else "gas_bottles", 24.0, 0, -43.0, 0)


def neon(a, c, pts, r=0.035):
    a.tube(M(c), [np.asarray(p, float) for p in pts], r, 6)


def third(L, B):
    """Third coat: no plain wall over five metres anywhere the public goes."""
    a = B("walls_air", solid=False); n = B("arcade_neon", solid=False)
    z0, k = F + 0.6, 20                                                   # the grand stair, every riser its own colour
    for i in range(k):
        z = z0 - (z0 + 14) * i / k; h = T / k; c = ["coral", "orange", "butter", "mint", "sky", "lilac", "pink"][i % 7]; box(a, c, (0.75, h * i + 0.015, z), (11.25, h * (i + 1) - 0.02, z + 0.012), 0.0)
    # Gallery counter: stripes, a scalloped skirt, targets
    y = DECK
    for i in range(27):
        x = 26.62 + i * 0.4; box(a, ["white", "red"][i % 2], (x, y + 0.04, 28.17), (x + 0.4, y + 0.93, 28.2), 0.0); ball(a, ["gold", "white"][i % 2], 0.2, (x + 0.2, y + 0.92, 28.13), (1, 0.8, 0.14), 1)
    for x in (28.2, 32.0, 35.8):
        [a.cyl(M(c), rr, 0.02 + 0.006 * q, (x, y + 0.45, 28.14 - 0.006 * q), rot=euler(x=90), seg=20) for q, (c, rr) in enumerate((("navy", 0.34), ("white", 0.26), ("red", 0.17), ("butter", 0.08)))]
    # Dado and neon round the arcade
    for lo, hi, fix, axis in ((23.0, 30.4, 6.33, "x"), (33.6, 36.6, 6.33, "x"), (6.6, 14.2, 36.83, "z"), (17.0, 25.7, 36.83, "z"), (21.2, 25.7, 22.33, "z"), (6.6, 14.8, 22.33, "z"), (29.0, 41.6, 37.67, "x-")):
        cnt = int((hi - lo) / 0.62); w = (hi - lo) / cnt
        for i in range(cnt):
            c = ["pink", "navy", "jade", "navy"][i % 4]; p, q = lo + i * w + 0.02, lo + (i + 1) * w - 0.02
            if axis == "z":
                box(a, c, (p, y + 0.05, fix - 0.015), (q, y + 1.0, fix + 0.015), 0.0)
            else:
                box(a, c, (fix - 0.015, y + 0.05, p), (fix + 0.015, y + 1.0, q), 0.0)
    star = lambda cy, cz, R, f: [f(cy + R * (1 if i % 2 == 0 else 0.42) * math.sin(math.pi / 2 + i * math.pi / 5), cz + R * (1 if i % 2 == 0 else 0.42) * math.cos(math.pi / 2 + i * math.pi / 5)) for i in range(11)]
    west = lambda yy, zz: (6.34, yy, zz); south = lambda yy, xx: (xx, yy, 36.82); north = lambda yy, xx: (xx, yy, 22.34); east = lambda yy, zz: (37.66, yy, zz)
    neon(n, "neon_yellow", star(y + 2.7, 25.0, 0.7, west)); neon(n, "neon_pink", star(y + 2.7, 27.0, 0.45, west)); neon(n, "neon_blue", star(y + 2.9, 28.6, 0.6, west))
    bit = [(1.0, 0), (0.75, 0.55), (0.6, 0.12), (0.35, 0.72), (0.2, 0.22), (-0.05, 0.9), (-0.2, 0.3), (-0.55, 0.8)]      # a drill bit with a grin
    for f, cx, cy in ((south, 9.6, y + 2.7), (south, 21.6, y + 2.8), (north, 23.6, y + 2.6)):
        neon(n, "neon_yellow", [f(cy + v, cx + u) for v, u in bit] + [f(cy + v, cx - u) for v, u in bit[::-1]]); neon(n, "neon_pink", [f(cy - 0.12 - 0.2 * math.sin(t), cx + 0.4 * math.cos(t)) for t in np.linspace(0, math.pi, 9)], 0.03)
        [neon(n, "neon_blue", [f(cy + 0.22 + 0.08 * math.sin(t), cx + q * 0.22 + 0.08 * math.cos(t)) for t in np.linspace(0, math.tau, 9)], 0.022) for q in (-1, 1)]
    neon(n, "neon_green", [south(y + 2.4 + 0.5 * math.sin(t), 24.2 + 0.32 * math.cos(t)) for t in np.linspace(0, math.tau, 13)]); neon(n, "neon_pink", star(y + 2.6, 32.5, 0.6, east)); neon(n, "neon_yellow", star(y + 2.6, 36.5, 0.6, east))
    # Outside, on the lake side: stripes, portholes with a light on, the name again
    for z in np.arange(22.4, 41.8, 2.4):
        for x in (5.77, 38.2):
            if not (x < 10 and 30.2 < z + 0.6 < 33.8):
                box(a, "coral", (x, DECK + 0.02, z), (x + 0.03, DECK + 5.0, min(z + 1.2, AZ1 + 0.2)), 0.0)
            zz = z + 1.8
            if zz < AZ1 - 0.6 and (x > 10 or not 30.3 < zz < 33.7):
                a.cyl(M("white"), 0.46, 0.06, (5.815, DECK + 2.3, zz), rot=euler(z=90), seg=20) if x < 10 else a.cyl(M("white"), 0.46, 0.06, (38.27, DECK + 2.3, zz), rot=euler(z=90), seg=20); a.cyl(M("window"), 0.36, 0.08, (5.82 if x < 10 else 38.29, DECK + 2.3, zz), rot=euler(z=90), seg=20)
    for x in np.arange(6.6, 37.4, 2.4):
        box(a, "coral", (x, DECK + 0.02, 42.2), (x + 1.2, DECK + 5.0, 42.23), 0.0)
    sign(a, "arcade", (5.71, DECK + 4.2, 27.0), yaw=90, scale=0.62, lit=True, back="gold"); sign(a, "arcade", (22, DECK + 4.0, 42.3), yaw=180, scale=0.8, lit=True, back="gold")
    # The Model Village's other three sides: the same street, painted
    gy = 0.6
    for x, s in ((15.99, -1), (31.21, 1)):
        for i, z in enumerate(np.arange(-34.4, -24.6, 1.9)):
            c = ["butter", "rose", "mint", "sky", "coral", "lilac"][i % 6]; h = 2.0 + 0.45 * ((i * 3) % 4); f = x if s < 0 else x; box(a, c, (f - 0.02, gy, z), (f + 0.02, gy + h, z + 1.75), 0.0)
            a.prism(M(["red", "navy", "jade"][i % 3]), [(-0.95, 0), (0.95, 0), (0, 0.9)], 0.05, (f, gy + h, z + 0.87), euler(y=90))
            [box(a, "window", (f - 0.03, gy + 0.9 + 0.95 * r, z + q), (f + 0.03, gy + 1.4 + 0.95 * r, z + q + 0.4), 0.0) for q in (0.28, 1.05) for r in range(2) if gy + 1.4 + 0.95 * r < gy + h]; box(a, "red", (f - 0.03, gy, z + 0.7), (f + 0.03, gy + 0.75, z + 1.02), 0.0)
    # Benches, gnomes and beds on the course
    for i, (x, z) in enumerate(((44.6, -24.8), (32.6, -24.4), (48.6, -10.2), (38.8, -26.6))):
        s = Spot(B, x, z, 40 * i, gy); [gnome(s, 0.35 * q, 0, 0.12 * (q % 2), GAY[(i + q) % 6], 180 + 20 * q) for q in range(3)]; ball(s.air, "white", 0.09, s.at(0.5, 0.09, 0.3), detail=1)
