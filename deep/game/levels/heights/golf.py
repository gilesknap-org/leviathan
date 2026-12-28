"""Nine holes. The same numbers draw the course here and drive the ball in golf.gd (one height function in each; keep them alike)."""
import math

import numpy as np

from make import ball, box, bulbs, cone, drum, quad, rail, rod, steps, string, wall
from palette import M
from signs import sign
from solids import euler, normals

Y = 0.6
# rects: felt. bars: extra low walls. posts: x, z, radius. along: (z, height) profile. hill: x, z, [(distance, height)]. gate: bar, period, share shut.
# shafts: x, z, radius, out x, out z, away x, away z. wet: rects that swallow the ball. mover: x, z, radius, swing, period. goal: a line instead of a cup.
HOLES = [
    dict(tee=(24, -9.9), cup=(24, -15.7), par=2, rects=[(23, -16.5, 25, -9)], along=[(-14.0, 0), (-13.3, 0.13), (-12.7, 0.13), (-12.0, 0)]),
    dict(tee=(28, -9.9), cup=(32.2, -15), par=3, rects=[(27, -16, 29, -9), (27, -16, 33, -14)], bars=[(27, -14.6, 28.4, -16)]),
    dict(tee=(36, -9.9), cup=(36, -17.2), par=3, rects=[(35, -18, 37, -9)], bars=[(35, -12.6, 35.65, -12.6), (35.65, -12.6, 35.65, -14.4), (35, -14.4, 35.65, -14.4), (36.35, -12.6, 37, -12.6), (36.35, -12.6, 36.35, -14.4), (36.35, -14.4, 37, -14.4)],
         gate=[35.65, -12.5, 36.35, -12.5, 2.2, 0.42]),
    dict(tee=(40, -9.9), cup=(40, -16.6), par=3, rects=[(39, -18, 41, -9)], along=[(-18, 0.16), (-16.6, 0.0), (-15.5, 0.24), (-14.3, 0.02), (-13.1, 0.24), (-11.9, 0.02), (-11.2, 0.0)]),
    dict(tee=(44, -17), cup=(46.4, -13.6), par=4, rects=[(43, -18, 49.5, -10)], hill=[46.4, -13.6, [(0, 0.6), (0.3, 0.62), (0.62, 0.8), (0.8, 0.8), (2.7, 0)]]),
    dict(tee=(15.6, -22), cup=(21.8, -22), par=3, rects=[(15, -23.5, 22.5, -20.5)], bars=[(19.0, -23.5, 19.0, -20.5)], shafts=[[18.4, -22, 0.27, 20.0, -22, 1.5, 0], [18.4, -20.95, 0.27, 16.2, -21, -0.7, -0.3], [18.4, -23.05, 0.27, 20.3, -23.0, 1.3, 0]]),
    dict(tee=(26.1, -20.4), cup=(30.3, -23.4), par=4, rects=[(25.5, -24, 31, -19.5)], posts=[(28.25, -21.75, 1.0)], bars=[(25.5, -22.6, 26.9, -24), (29.6, -19.5, 31, -20.9)]),
    dict(tee=(36, -22.3), cup=(34.6, -28.7), par=4, rects=[(33.5, -29.5, 38.5, -21.5)], along=[(-27.4, 0), (-25.9, 0.2), (-25.1, 0.2), (-23.6, 0)], wet=[(33.5, -26.6, 35.55, -24.4), (36.45, -26.6, 38.5, -24.4)]),
    dict(tee=(42, -21.6), cup=(42, -30.7), par=3, rects=[(41, -31.2, 43, -20.8)], along=[(-31.2, 0.5), (-30.2, 0.42), (-28.6, 0), (-20, 0)], mover=[42, -26.4, 0.42, 0.55, 3.2], goal=-30.2),
]


def height(h, x, z):
    x, z = np.asarray(x, float), np.asarray(z, float); y = np.zeros(np.broadcast(x, z).shape)
    if "along" in h:
        p = sorted(h["along"]); zs, hs = [q[0] for q in p], [q[1] for q in p]; i = np.clip(np.searchsorted(zs, z) - 1, 0, len(zs) - 2); a, b = np.array(zs)[i], np.array(zs)[i + 1]; t = np.clip((z - a) / (b - a), 0, 1); t = t * t * (3 - 2 * t); y = y + np.array(hs)[i] * (1 - t) + np.array(hs)[i + 1] * t
    if "hill" in h:
        cx, cz, prof = h["hill"]; y = y + np.interp(np.hypot(x - cx, z - cz), [q[0] for q in prof], [q[1] for q in prof])
    return y


def edges(h):
    """Kerbs round the outside of the felt, joined into long runs."""
    s = 0.5; cells = set()
    for x0, z0, x1, z1 in h["rects"]:
        cells |= {(i, k) for i in range(round(x0 / s), round(x1 / s)) for k in range(round(z0 / s), round(z1 / s))}
    runs = {}
    for i, k in cells:
        for di, dk, a, b in ((-1, 0, (i, k), (i, k + 1)), (1, 0, (i + 1, k), (i + 1, k + 1)), (0, -1, (i, k), (i + 1, k)), (0, 1, (i, k + 1), (i + 1, k + 1))):
            if (i + di, k + dk) not in cells:
                runs[(a, b)] = 1
    out = []
    while runs:
        a, b = next(iter(runs)); runs.pop((a, b)); d = (b[0] - a[0], b[1] - a[1])
        while ((n := (b, (b[0] + d[0], b[1] + d[1]))) in runs):
            runs.pop(n); b = n[1]
        while ((n := ((a[0] - d[0], a[1] - d[1]), a)) in runs):
            runs.pop(n); a = n[0]
        out.append([a[0] * s, a[1] * s, b[0] * s, b[1] * s])
    return out


def data():
    """What golf.gd needs, as plain lists."""
    out = []
    for h in HOLES:
        bars = edges(h) + [list(map(float, b)) for b in h.get("bars", [])]
        if "goal" in h:
            bars = [b for b in bars if not (b[1] == b[3] and b[1] < h["goal"])]
        out.append(dict(tee=list(h["tee"]), cup=list(h["cup"]), par=h["par"], bars=bars, posts=[list(p) for p in h.get("posts", [])], along=[list(p) for p in sorted(h.get("along", []))], hill=[h["hill"][0], h["hill"][1], [list(q) for q in h["hill"][2]]] if "hill" in h else [],
            gate=h.get("gate", []), shafts=h.get("shafts", []), wet=[list(w) for w in h.get("wet", [])], mover=h.get("mover", []), goal=h.get("goal", 0.0), y=Y + 0.03))
    return out


def build(L, B):
    d = B("golf_deck", "grass"); g = B("golf", "wood"); a = B("golf_air", solid=False)
    box(d, "grass", (14.2, -0.4, -31.3), (50.4, Y, -7.6), 0.05); box(d, "grass", (40.6, -0.4, -35), (43.4, Y + 0.5, -31.2), 0.02); steps(d, "timber", (40.6, 0, -37), (43.4, Y + 0.5, -35), "s", 7)
    steps(d, "cream", (19.8, 0, F0), (22.2, Y, F0 + 1.1), "n", 3); box(d, "sand", (19.8, Y - 0.1, -19.4), (22.2, Y + 0.012, F0 - 0.1), 0.0); box(d, "sand", (15, Y - 0.1, -19.4), (50, Y + 0.012, -18.4), 0.0); box(d, "sand", (22.7, Y - 0.1, -24.8), (25.3, Y + 0.012, -19.4), 0.0)
    for i, h in enumerate(HOLES):
        hole(L, B, i, h)
    # Way in
    for x in (19.4, 22.6):
        drum(g, ["white", "green"], 0.24, 0, 3.6, (x, 0, F0 + 0.4), 10); ball(a, "white", 0.42, (x, 3.95, F0 + 0.4))
    sign(a, "golf", (21, 3.4, F0 + 0.88), back="green"); bulbs(a, [(19.4, 4.05, F0 + 0.84), (22.6, 4.05, F0 + 0.84)], 0.4)          # in front of the posts and their balls
    for x in (19.4, 22.6):
        box(a, "green", (x - 0.1, 2.95, F0 + 0.6), (x + 0.1, 3.8, F0 + 0.83), 0.0)
    clubhouse(B); mill(B, 36, -13.5); volcano(B, 46.4, -13.6); mine(B); light(B, 28.25, -21.75, 0.58); village(L, B)
    rail(B("golf_rails", "metal"), [(23.0, Y, -7.8), (50.2, Y, -7.8), (50.2, Y, -30)], h=0.8); rail(B("golf_rails", "metal"), [(14.4, Y, -30), (14.4, Y, -7.8), (19.2, Y, -7.8)], h=0.8)
    for x, z in ((33, -19), (45, -19.5), (32.6, -30.6), (48.6, -24), (46, -27)):
        tree(B, x, z, Y)
    sign(a, "mercy", (22.5, Y + 1.1, -11.2), yaw=90, back="white"); rod(g, "white", (22.55, Y, -11.2), (22.55, Y + 0.7, -11.2), 0.04); sign(a, "waive", (39.6, Y + 1.15, -20.2), back="white"); rod(g, "white", (39.6, Y, -20.25), (39.6, Y + 0.65, -20.25), 0.04)
    for a0, b0 in (((22.6, 3.8, F0 + 0.4), (34, 3.6, -8)), ((34, 3.6, -8), (42, 3.4, -8)), ((42, 3.4, -8), (50, 3.6, -8))):
        string(a, a0, b0, 0.8)
    for x in (34, 42, 50):
        rod(g, "white", (x, 0.6, -8), (x, 3.7, -8), 0.05)


F0 = -8.0


def hole(L, B, i, h):
    c = ["felt", "felt_blue", "felt", "felt_red", "felt", "felt_blue", "felt", "felt", "felt_blue"][i]; m = B(f"hole{i + 1}", "dirt"); k = B("kerbs", "wood"); a = B("golf_air", solid=False)
    done = set()
    for x0, z0, x1, z1 in h["rects"]:
        s = 0.25; xs, zs = np.arange(x0, x1 + 1e-6, s), np.arange(z0, z1 + 1e-6, s); v, idx, at = [], [], {}
        def corner(x, z):
            key = (round(x, 3), round(z, 3))
            if key not in at:
                at[key] = len(v); v.append((x, Y + 0.03 + float(height(h, x, z)), z))
            return at[key]
        for x in xs[:-1]:
            for z in zs[:-1]:
                if (x, z) in done or any(w[0] <= x + s / 2 <= w[2] and w[1] <= z + s / 2 <= w[3] for w in h.get("wet", [])):
                    continue
                done.add((x, z)); p, q, r, t = corner(x, z), corner(x, z + s), corner(x + s, z + s), corner(x + s, z); idx += [(p, q, r), (p, r, t)]
        if idx:
            idx = np.array(idx); v = np.array(v); m.add(M("lava_rock" if False else c), v, normals(v, idx, np.tile([0, 1.0, 0], (len(v), 1))), idx)
    for w in h.get("wet", []):
        box(a, "sky", (w[0], Y - 0.02, w[1]), (w[2], Y + 0.045, w[3]), 0.0)
    for n, (x0, z0, x1, z1) in enumerate(edges(h) + list(h.get("bars", []))):
        if i == 8 and z0 == z1 and z0 < -30.2:
            continue
        if i == 2 and 35 < (x0 + x1) / 2 < 37 and -14.5 < (z0 + z1) / 2 < -12.5:
            continue                                                      # the mill itself
        top = float(max(height(h, x0, z0), height(h, x1, z1), height(h, (x0 + x1) / 2, (z0 + z1) / 2))) if "along" in h and x0 == x1 else 0.0
        long = math.dist((x0, z0), (x1, z1)); parts = max(1, round(long)); p, q = np.array([x0, z0]), np.array([x1, z1])
        for j in range(parts):
            u, v_ = p + (q - p) * (j + 0.003) / parts, p + (q - p) * (j + 0.997) / parts; mid = (u + v_) / 2; o = float(height(h, *mid)) if "along" in h else 0.0
            wall(k, "white" if (j + n) % 2 else ("coral" if i % 2 == 0 else "butter"), u, v_, Y - 0.05, Y + 0.17 + o, 0.12)
    x, z = h["cup"]; y = Y + 0.035 + float(height(h, x, z))
    if "goal" not in h:
        a.cyl(M("ink"), 0.11, 0.006, (x, y, z), seg=18); a.lathe(M("white"), [(0.11, 0), (0.135, 0), (0.135, 0.008), (0.11, 0.008)], (x, y, z), seg=18, wear=0)
        rod(a, "white", (x, y, z), (x, y + 1.7, z), 0.014, 6); quad(a, "red", [(x, y + 1.7, z), (x, y + 1.35, z), (x + 0.5, y + 1.52, z)], (0, 0, 1), both=True)
    tx, tz = h["tee"]; ty = Y + 0.034 + float(height(h, tx, tz)); box(a, "ink", (tx - 0.35, ty, tz - 0.25), (tx + 0.35, ty + 0.004, tz + 0.25), 0.0)
    side = [-1.55, -1.6, -1.6, -1.6, -1.6, 0.4, -1.0, -3.1, -1.7][i]; sx, sz = tx + side, tz + (0.6 if i != 4 else 0)
    if i == 4:
        sx = 42.4
    if i == 5:
        sx, sz = 16.4, -19.9
    rod(k, "white", (sx, Y, sz), (sx, Y + 0.75, sz), 0.035); sign(a, f"hole{i + 1}", (sx, Y + 1.05, sz + 0.04), back="white")


def tree(B, x, z, y):
    m = B("trees", "wood"); a = B("tree_air", solid=False); m.cyl(M("timber"), 0.14, 1.3, (x, y, z), seg=8)
    for k, (dy, r, c) in enumerate(((1.5, 0.95, "green"), (2.25, 0.75, "jade"), (2.95, 0.5, "green"))):
        ball(a, c, r, (x + 0.1 * math.sin(k * 2 + x), y + dy, z + 0.1 * math.cos(k * 3 + z)), (1, 0.72, 1))
    for k in range(7):
        t = k * 2.4; h = 1.45 + 0.1 * k; dy, r = (1.5, 0.95) if h < 1.95 else (2.25, 0.75); q = 0.97 * r * math.sqrt(1 - ((h - dy) / (0.72 * r)) ** 2); n = 0 if dy < 2 else 1; ball(a, "red", 0.07, (x + 0.1 * math.sin(n * 2 + x) + q * math.cos(t), y + h, z + 0.1 * math.cos(n * 3 + z) + q * math.sin(t)), detail=1)


def clubhouse(B):
    s = B("club", "wood"); a = B("golf_air", solid=False); x0, x1, z0, z1 = 15.2, 19.0, -13.2, -9.6
    box(s, "timber", (x0, Y, z0), (x1, Y + 0.08, z1)); wall(s, "cream", (x0, z0), (x1, z0), Y, Y + 2.7, 0.16); wall(s, "cream", (x0, z0), (x0, z1), Y, Y + 2.7, 0.16); wall(s, "cream", (x0, z1), (x1, z1), Y, Y + 2.7, 0.16)
    wall(s, "cream", (x1, z0), (x1, z1), Y, Y + 2.7, 0.16, [(0.5, 2.9, 1.0, 2.2)], "green"); box(s, "green", (x1 - 0.5, Y + 0.95, z0 + 0.4), (x1 + 0.35, Y + 1.02, z0 + 3.0), 0.02)
    for k in range(4):
        box(s, ["green", "white"][k % 2], (x0 - 0.5 + k * 0.5, Y + 2.7 + k * 0.25, z0 - 0.5 + k * 0.5), (x1 + 0.5 - k * 0.5, Y + 2.95 + k * 0.25, z1 + 0.5 - k * 0.5), 0.03)
    sign(a, "club", (x1 + 0.56, Y + 2.55, -11.4), yaw=-90, back="green")
    for i in range(6):                                                    # a rack of putters nobody took back
        rod(s, "steel", (18.2 + i * 0.12, Y - 0.02, -9.3), (18.2 + i * 0.12, Y + 0.95, -9.52), 0.012, 5); box(s, "steel", (18.18 + i * 0.12, Y - 0.01, -9.32), (18.22 + i * 0.12, Y + 0.04, -9.2), 0.005)


def mill(B, x, z):
    m = B("mill", "wood"); a = B("golf_air", solid=False); w = 0.35
    for s in (-1, 1):                                                     # a tunnel for the ball, and the tower on top
        box(m, "brick", (x + (w if s > 0 else -1.3), Y, z - 0.95), (x + (1.3 if s > 0 else -w), Y + 0.7, z + 0.95), 0.03)
    box(m, "brick", (x - 1.35, Y + 0.6, z - 1.0), (x + 1.35, Y + 1.0, z + 1.0), 0.04)
    m.lathe(M("lilac"), [(0, 1.0), (1.2, 1.0), (0.85, 3.9), (0, 3.9)], (x, Y, z), seg=8, wear=0.2); m.lathe(M("plum"), [(0, 3.86), (1.05, 3.85), (0.9, 4.2), (0.3, 5.0), (0, 5.1)], (x, Y, z), seg=8, wear=0)
    for sx in (-0.3, 0.3):                                                # the windows are eyes
        ball(a, "neon_yellow", 0.17, (x + sx, Y + 3.2, z + 0.83), (1, 1.3, 0.4)); ball(a, "ink", 0.07, (x + sx, Y + 3.17, z + 0.9), (1, 1.4, 0.5), 1)
    for i in range(7):
        box(a, "white", (x - 0.42 + i * 0.12, Y + 0.6, z + 1.0), (x - 0.34 + i * 0.12, Y + 0.72 - 0.03 * abs(i - 3), z + 1.04), 0.004)
    a.cyl(M("gold"), 0.12, 0.5, (x, Y + 2.7, z + 0.85), rot=euler(x=90), seg=12)


def volcano(B, x, z):
    m = B("volcano", "stone"); a = B("golf_air", solid=False)
    for i in range(9):                                                    # rivers of lava down the cone, inlaid level with the felt
        t = 2 * math.pi * i / 9 + 0.3; pts = [(x + r * math.cos(t + 0.16 * math.sin(r * 4)), Y + 0.036 + (0.8 * (2.7 - r) / 1.9 if r > 0.8 else 0.8), z + r * math.sin(t + 0.16 * math.sin(r * 4))) for r in np.linspace(0.78, 2.0 + 0.35 * (i % 3), 8)]
        side = np.array([-math.sin(t), 0, math.cos(t)]) * 0.055
        for p, q in zip(pts, pts[1:]):
            quad(a, "lava", [np.array(p) - side, np.array(p) + side, np.array(q) + side, np.array(q) - side], (0, 1, 0))
    for i, (dx, dz, r) in enumerate(((3.6, 1.6, 0.5), (3.5, -2.9, 0.65), (-2.6, 3.0, 0.4), (3.7, 0.2, 0.35))):
        m.rock(M("lava_rock"), r, (x + dx, Y + r * 0.4, z + dz), seed=i + 3)


def mine(B):
    """The Small Mine: headframes, spoil heap, three shafts, and one lit window."""
    m = B("minimine", "wood"); a = B("golf_air", solid=False)
    box(m, "brick", (18.9, Y, -23.4), (19.5, Y + 0.55, -20.6), 0.03)
    for z in (-23.05, -22, -20.95):
        a.cyl(M("ink"), 0.24, 0.012, (18.4, Y + 0.03, z), seg=18); a.lathe(M("butter"), [(0.24, 0), (0.29, 0), (0.29, 0.02), (0.24, 0.02)], (18.4, Y + 0.03, z), seg=18, wear=0)
        for s in (-1, 1):
            m.beam(M("steel"), (18.68, Y, z + s * 0.32), (18.86, Y + 1.5, z + s * 0.08), (0.05, 0.05)); m.beam(M("steel"), (19.2, Y, z + s * 0.32), (18.94, Y + 1.5, z + s * 0.08), (0.05, 0.05))
        a.cyl(M("red"), 0.2, 0.05, (18.9, Y + 1.5, z - 0.025), rot=euler(x=90), seg=16); rod(a, "brass", (18.9, Y + 1.5, z - 0.11), (18.9, Y + 1.5, z + 0.11), 0.03, 6)
    for z, c, w in ((-22.95, "butter", 0.5), (-22, "coral", 0.65), (-21.05, "mint", 0.5)):
        box(m, c, (19.05, Y + 0.55, z - w / 2), (19.5, Y + 1.0, z + w / 2)); m.prism(M("navy"), [(-w / 2 - 0.05, 0), (w / 2 + 0.05, 0), (0, 0.25)], 0.5, (19.27, Y + 1.0, z), euler(y=90)); box(a, "window", (19.04, Y + 0.65, z - 0.1), (19.05, Y + 0.85, z + 0.1), 0.0)


VILLAGE = (23.6, Y, -24.8)                                               # the railway's door: origin of res://puzzles/railway, facing north


def village(L, B):
    """The Model Village: a hall for the puzzle, 14 x 10 x 5 m clear inside. The scene brings its own fittings."""
    s = B("village", "wood"); a = B("golf_air", solid=False); x, y, z = VILLAGE; x0, x1, z0 = x - 7.0, x + 7.0, z - 10.0; h = 5.0
    e = 0.44; h += 0.42                                                   # the room's own walls, floor and roof fit in 0.4 m outside its clear size
    box(s, "cream", (x0 - e - 0.16, y + h, z0 - e - 0.16), (x1 + e + 0.16, y + h + 0.2, z + e + 0.2), 0.02); box(s, "deck", (x - 1.0, y - 0.3, z + 0.31), (x + 1.0, y, z + e + 0.5), 0.01)
    wall(s, "cream", (x0 - e, z + e + 0.08), (x1 + e, z + e + 0.08), y - 0.3, y + h, 0.16, [(6.0 + e, 8.0 + e, 0.3, 2.9)], "red"); wall(s, "cream", (x0 - e - 0.16, z0 - e - 0.08), (x1 + e + 0.16, z0 - e - 0.08), y - 0.3, y + h, 0.16); wall(s, "cream", (x0 - e - 0.08, z0 - e), (x0 - e - 0.08, z + e), y - 0.3, y + h, 0.16); wall(s, "cream", (x1 + e + 0.08, z0 - e), (x1 + e + 0.08, z + e), y - 0.3, y + h, 0.16)
    z += 0.32
    for q in (-4.3, 4.3):                                                 # two shop windows of the village itself: a street in each
        box(a, "red", (x + q - 1.7, y + 0.75, z + 0.27), (x + q + 1.7, y + 2.6, z + 0.31), 0.0); box(a, "sky", (x + q - 1.6, y + 0.85, z + 0.3), (x + q + 1.6, y + 2.5, z + 0.32), 0.0); box(a, "grass", (x + q - 1.6, y + 0.85, z + 0.3), (x + q + 1.6, y + 0.95, z + 0.62), 0.0); box(a, "white", (x + q - 1.7, y + 0.75, z + 0.3), (x + q + 1.7, y + 0.85, z + 0.7), 0.01)
        for i in range(6):
            u = x + q - 1.3 + i * 0.52; w = 0.2; k = 0.34 + 0.12 * ((i * 5) % 3); box(a, ["butter", "coral", "mint", "rose", "white", "sky"][i], (u - w, y + 0.95, z + 0.34), (u + w, y + 0.95 + k, z + 0.5), 0.0); a.prism(M(["red", "navy", "jade"][i % 3]), [(-w - 0.03, 0), (w + 0.03, 0), (0, 0.2)], 0.18, (u, y + 0.95 + k, z + 0.42)); box(a, "window", (u - 0.05, y + 1.05, z + 0.5), (u + 0.05, y + 1.18, z + 0.505), 0.0)
    # A front of small roofs, each smaller than the last, all pretending to be far away
    for k, (dx, w, c, r) in enumerate(((-5.4, 3.0, "sky", "coral"), (-2.6, 2.4, "butter", "jade"), (2.6, 2.4, "rose", "navy"), (5.4, 3.0, "mint", "coral"))):
        q = x + dx; f = z + 0.36; box(s, c, (q - w / 2, y + 2.95, z + 0.05), (q + w / 2, y + 4.3, f), 0.02); s.prism(M(r), [(-w / 2 - 0.15, 0), (w / 2 + 0.15, 0), (0, 1.1)], 0.6, (q, y + 4.3, z + 0.15))
        for sx in (-0.5, 0.5):
            box(a, "window", (q + sx - 0.2, y + 3.35, f), (q + sx + 0.2, y + 3.85, f + 0.02), 0.0); box(a, "white", (q + sx - 0.02, y + 3.35, f), (q + sx + 0.02, y + 3.85, f + 0.04), 0.0)
    drum(s, ["red", "white"], 0.5, y + h, y + h + 1.6, (x, 0, z), 14); cone(s, "navy", 0.75, 1.1, (x, y + h + 1.6, z), 14); ball(a, "gold", 0.14, (x, y + h + 2.8, z)); a.cyl(M("white"), 0.36, 0.05, (x, y + h + 0.9, z + 0.48), rot=euler(x=90), seg=18); rod(a, "ink", (x, y + h + 0.9, z + 0.55), (x + 0.2, y + h + 1.02, z + 0.55), 0.02, 5); rod(a, "ink", (x, y + h + 0.9, z + 0.55), (x, y + h + 1.18, z + 0.55), 0.015, 5)
    # Small fittings for the railway inside, whose own parts stop just short of each other: res://puzzles/railway/railway.gd HUB, POINTS, fair
    t = B("railway_fittings", solid=False); vx, vy, vz = VILLAGE; q = np.array([vx - 2.35, vy + 0.80, vz - 3.58]); rod(t, "brass", q + (0, 0.006, 0.008), q - (0, 0.084, 0.112), 0.016, 8)
    for px, pz in ((-0.95, -5.7), (0.55, -6.5), (0.55, -4.9)):
        box(t, "brass", (vx + px + 0.02, vy + 0.81, vz + pz - 0.025), (vx + px + 0.08, vy + 0.87, vz + pz + 0.025), 0.004)
    rod(t, "coral", (vx + 0.07, vy + 0.80, vz - 5.86), (vx + 0.07, vy + 1.13, vz - 5.86), 0.012, 6)
    rod(t, "steel", (vx - 0.3, vy + 1.18, vz - 4.51), (vx - 0.3, vy + 1.18, vz - 4.39), 0.008, 6)
    sign(a, "village", (x, y + 3.55, z + 0.42)); rod(a, "steel", (x + 1.5, y + 2.72, z - 0.15), (x + 1.5, y + 2.72, z + 0.48), 0.025, 6); bulbs(a, [(x - 1.15, y + 0.1, z + 0.36), (x - 1.15, y + 2.75, z + 0.36), (x + 1.15, y + 2.75, z + 0.36), (x + 1.15, y + 0.1, z + 0.36)], 0.3)
    for sx in (-1.7, 1.7):                                                # the yellow lamps: safe in here
        rod(s, "gold", (x + sx, y, z + 0.7), (x + sx, y + 2.1, z + 0.7), 0.05); ball(a, "bulb", 0.2, (x + sx, y + 2.3, z + 0.7))


def light(B, x, z, k=1.0):
    m = B("lighthouse", "stone"); a = B("golf_air", solid=False)
    m.lathe(M("lava_rock"), [(0, 0), (1.72 * k, 0), (1.72 * k, 0.25), (1.1 * k, 0.55), (0, 0.6)], (x, Y, z), seg=18, wear=0.2)
    for n in range(5):
        m.lathe(M(["white", "red"][n % 2]), [((1.0 - n * 0.09) * k, 0.5 + n * 0.8), ((0.91 - n * 0.09) * k, 1.3 + n * 0.8)], (x, Y, z), seg=20, wear=0)
    m.lathe(M("white"), [(0, 4.5), (0.85 * k, 4.5), (0.85 * k, 4.62), (0, 4.62)], (x, Y, z), seg=20, wear=0); a.lathe(M("bulb"), [(0, 4.62), (0.36 * k, 4.62), (0.36 * k, 5.2), (0, 5.2)], (x, Y, z), seg=14, wear=0); m.lathe(M("red"), [(0.5 * k, 5.2), (0.05, 5.7), (0, 5.72)], (x, Y, z), seg=16, wear=0)
    for i in range(8):
        t = i * math.pi / 4; rod(a, "white", (x + 0.8 * k * math.cos(t), Y + 4.62, z + 0.8 * k * math.sin(t)), (x + 0.8 * k * math.cos(t), Y + 5.0, z + 0.8 * k * math.sin(t)), 0.02, 5)
