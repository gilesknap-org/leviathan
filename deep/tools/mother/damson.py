"""Build the Mother around the original 56 joint centres. +Y points forward, Z is up."""

import sys
from itertools import pairwise
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "foreman"))
sys.path.insert(0, str(Path(__file__).resolve().parent))
from envelope import load
from mathutils.bvhtree import BVHTree
from works import V, X, Y, Z, align, arc, cos, np, p, pi, rot, sin, tau

# These points are also the local handles for the existing clips in brood_anim.py.
neck = [V(x) for x in [(0, 0.50, 2.8), (0, 1.12, 3.42), (0, 1.4, 4.2), (0, 1.36, 5), (0, 1.52, 5.62), (0, 2.02, 5.98)]]
legs = {
    "f": [(0.78, 0.62, 2.8), (2.05, 1.15, 4.45), (2.62, 2.45, 1.75), (2.35, 3.3, 0)],
    "m": [(1.02, -0.3, 2.7), (2.8, -0.35, 4.05), (3.62, -0.25, 1.4), (3.7, 0.15, 0)],
    "h": [(0.95, -1.25, 2.65), (2.45, -2.55, 3.65), (3.05, -3.75, 1.25), (3.05, -4.35, 0)],
}
bags = [(0.98, 0.92, 1.22, 0.56), (1.62, -1, 1.36, 0.74)]
H = rot(X, -24 * pi / 180)
O = neck[-1] + H @ Y * 0.42
sides = [(1, "_r"), (-1, "_l")]


def spline(points, t):
    t = float(min(max(0, t), 1))
    f = t * (len(points) - 1)
    i = min(int(f), len(points) - 2)
    u = f - i
    a, b, c, d = [points[max(0, min(len(points) - 1, i + j))] for j in [-1, 0, 1, 2]]
    return 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u * u + (3 * (b - c) + d - a) * u**3)


def spine(m, points, widths, n=10, k=10, flat=1, axis=None, flute=0):
    """A shaped spar with a rounded heel and a worn edge along each side."""
    pts = list(map(V, points))
    rows = []
    prev = axis
    for t in np.linspace(0, 1, k):
        pos = spline(pts, float(t))
        d = (spline(pts, t + 0.01) - spline(pts, t - 0.01)).normalized()
        if prev is None:
            prev = d.orthogonal()
        prev = (prev - d * d.dot(prev)).normalized()
        r = max(0.0006, spline(widths, t))
        rows.append((pos, prev * r, d.cross(prev) * (r * flat), t))

    def at(row, a):
        c, x, y, t = row
        # Compress transverse folds at the throat and inside each elbow.
        roll = 1
        if m == "flex":
            roll += sin(pi * t) * (0.124 * sin(23 * t + 0.79 * cos(3 * a + t)) + 0.043 * sin(14 * t - a))
        return c + roll * (x * cos(a) + y * sin(a)) * (
            1 + flute * (0.57 * cos(4 * a + 1.3 * t) + 0.26 * sin(21 * t + 2 * a) + 0.26 * cos(7 * a))
        )

    p.grid(m, rows, arc(n), at, flip=True, wear=lambda row, a: 0.08 + 0.38 * max(0, cos(a)) ** 5 + 0.40 * row[3] ** 4)


def bend(a, b, lo, hi):
    return a, b, tuple(lo), tuple(hi)


def sac(num, s, c, r):
    bone = "sac_" + str(num)
    p.bone(bone, bone, 1.76)

    # The old fluid volume is the limit for the new membrane. Intersect rays
    # with the source skin first, then sculpt over these radial measurements.
    part = next(m for m in ref["meshes"] if m["name"] == bone)["primitives"][0]
    raw = access(part["attributes"]["POSITION"])
    volume = BVHTree.FromPolygons(raw[:, [0, 2, 1]] * [1, -1, 1], access(part["indices"]).reshape(-1, 3), all_triangles=True)

    def shell(t, a):
        x, z, y = sin(a) * cos(t), sin(t), cos(a) * cos(t)
        unit = V((s * x, y, z))
        offset = volume.ray_cast(c, unit)[3] or r
        wobble = 0.009 * sin(a * 6 + num + t * 3) + 0.012 * sin(9 * t + 3 * a)
        pad = 0
        if num in [1, 4]:
            pad = max(0, 1 - ((x - 0.46) / 0.208) ** 2 - ((z - 0.335) / 0.153) ** 2) ** 2
        return c + unit * (offset * (0.996 + wobble) + r * 0.055 * pad)

    p.grid(
        "yolk", np.linspace(-pi / 2 + 0.001, pi / 2 - 0.001, 27), np.linspace(-pi, pi, 44, endpoint=False), shell, flip=s < 0
    )
    for i in range(5):
        theta = -pi + tau * (i + 0.11 * sin(i + num)) / 5 + 0.62

        def branch(t, delta=0, theta=theta, i=i):
            a = theta + 0.31 * sin(t * 3 + i * 1.5) + delta + 0.064 * sin(13 * t + i + num)
            return shell(1.36 - (1.18 + i % 3 * 0.59) * t, a)

        p.pipe("clot", [branch(t) for t in np.linspace(0, 1, 14)], list(r * np.linspace(0.070, 0.009, 14)), 6)
        p.pipe(
            "gum", [branch(0.47 + 0.35 * u, u * 0.24) for u in np.linspace(0, 1, 7)], list(r * np.linspace(0.027, 0.004, 7)), 5
        )
    if num < 3:
        # A tapered return vein picks out the rim in front of the rear bag.
        axis = np.linspace(-1.17, 1.42, 20)
        trace = [shell(t, 1.092 + 0.122 * sin(4 * t + num) + 0.126 * cos(t)) for t in axis]
        p.pipe("clot", trace, [0.043 + 0.009 * sin(5 * t + num) - 0.011 * t * t for t in axis], 6)
    # The sling stays with the body, outside the removable mesh and clear of the target.
    p.bone("body" if num < 3 else "belly", density=1.1)

    def rim(a):
        return c + r * V((s * 0.97 * cos(a), 0.92 * sin(a), 0.28 + 0.42 * s * cos(a) + 0.18 * sin(2 * a + num)))

    p.pipe(
        "gum",
        [rim(t) for t in arc(40)],
        [r * (0.091 + 0.034 * sin(3 * t + num) + 0.014 * sin(9 * t)) for t in arc(40)],
        10,
        True,
    )
    p.pipe("silk", [rim(t) + Z * (r * 0.11) for t in arc(36)], r * 0.032, 7, True)
    for i in range(4):
        a = pi * 0.25 + i * pi / 2
        low = rim(a)
        end = V((s * 0.81, c.y - 0.12, 2.7))
        spine(
            "sinew", [low, low + Z * r * 0.48, low.lerp(end, 0.56) + X * s * 0.15, end], [0.047, 0.079, 0.11, 0.15], 8, 9, 0.72
        )


def slings():
    for j, (x, y, z, r) in enumerate(bags):
        for i, (s, _) in enumerate(sides):
            sac(2 * j + 1 + i, s, V((x * s, y, z)), r)


def scab(c, axis, r, l, phase, mat="scale"):
    # A cracked and flaring chitin cuff. Sweep up at one side, bite a nick
    # out of the free edge. Adjacent cuffs never fail on the same line.
    D = align(axis)

    def wall(row, a):
        t, v, w = row
        rim = 0.64 * sin(a + phase) + 0.33 * sin(4 * a + phase) + 0.125 * sin(6 * a - phase)
        chip = max(0, cos(a * 2 + phase)) ** 6
        rad = v * r * (1 + 0.068 * sin(4 * a + phase) + 0.038 * sin(6 * a + phase) + 0.17 * w * rim)
        return c + D @ V((rad * cos(a), rad * sin(a), l * (t + w * (0.27 * rim - 0.31 * chip))))

    p.grid(
        mat,
        [(-0.33, 0.61, 0), (-0.18, 0.94, 0.13), (0.19, 1.03, 0.33), (0.48, 1.08, 1), (0.465, 0.88, 1), (0.15, 0.69, 0.4)],
        arc(13),
        wall,
        flip=True,
        wear=lambda q, a: 0.04 + 0.72 * q[2] ** 2 * (0.59 + 0.44 * sin(3 * a + phase)),
    )


def splinter(base, d, along, l, r, seed):
    h = l * (0.8 + 0.19 * sin(seed))
    broken = sin(seed * 18) > 0.49
    end = base + d * h + along * (h * (-0.43 if broken else -0.86))
    spine(
        "scale",
        [base, base + d * (h * 0.42) - along * (h * 0.08), end],
        [r, r * 0.77, r * 0.44 if broken else 0.001],
        7,
        6,
        0.66,
        along,
        0.26,
    )
    if broken:
        spine(
            "scar",
            [end - d * 0.027, end + d * 0.013 - along * 0.012, end + d * 0.028],
            [r * 0.43, r * 0.32, 0.001],
            6,
            3,
            0.63,
            along,
            0.18,
        )


def hooks():

    for key, chain in legs.items():
        for s, side in sides:
            c, k, w, f = [V((x * s, y, z)) for x, y, z in chain]
            hip = "belly" if key == "h" else "body"
            A, B, C = [name + "_" + key + side for name in ("femur", "tibia", "claw")]
            b = {"f": 1.1, "m": 1, "h": 0.95}[key]
            out = V((k.x, 0.64 * (k.y - c.y), 0.32)).normalized()
            p.bone(hip)
            p.ball("gut", c, (0.36, 0.37, 0.36), 16, 9)
            d = (k - c).normalized()
            p.lathe(
                "ridge",
                [(-0.1, 0.24), (0, 0.39, 0.54), (0.06, 0.36), (0.16, 0.33), (0.20, 0.34, 1), (0.19, 0.28)],
                c + d * 0.13,
                16,
                d,
            )
            p.bone(A)
            mid = c.lerp(k, 0.45)
            spine("plate", [c, mid + Z * 0.054, k], [0.315 * b, 0.269 * b, 0.158], 16, 13, 0.85, Z, 0.155)
            for sign in [-1, 1]:
                spine(
                    "sinew",
                    [c - Z * 0.15, mid - Z * 0.133 + Y * sign * 0.143, k - Z * 0.06],
                    [0.089, 0.155, 0.058],
                    9,
                    10,
                    0.9,
                    Y,
                    0.101,
                )
            for i, t in enumerate([0.16, 0.49, 0.73]):
                q = c.lerp(k, t) + Z * 0.046
                r = (0.318 - 0.13 * t) * b
                scab(q, d, r, 0.76 - 0.25 * t, i * 1.7 + 3.75 * s)
                outward = (Z - d * d.z + Y * 0.39 * s).normalized()
                splinter(q + outward * r * 0.56, outward, d, 0.52 - 0.28 * t, 0.132, i * 2.187 + s + 33 * b)
            p.bone(B)
            p.ball("black", k, (0.22, 0.224, 0.215), 14, 8)
            spine(
                "spur",
                [
                    k - Z * 0.06,
                    k + Z * 0.24 + out * 0.11,
                    k + V((-0.016 * s, -0.239, 0.682)) if key == "f" else k + Z * 0.61 + out * 0.034,
                ],
                [0.162, 0.117, 0.001],
                11,
                8,
                0.8,
                out,
                0.141,
            )
            mid = k.lerp(w, 0.43) + out * 0.105
            spine("plate", [k, mid, w], [0.208 * b, 0.195 * b, 0.107], 16, 16, 0.79, out, 0.142)
            spine("gut", [k - out * 0.08, mid - out * 0.227, w - out * 0.064], [0.102, 0.085, 0.046], 9, 11, 0.8, Y, 0.057)
            for i in range(6 if key == "f" else 4):
                u = 0.125 + i * (0.117 if key == "f" else 0.158)
                at = k.lerp(w, u) - out * 0.095
                length = (0.292 if key == "f" else 0.211) * (1 - 0.52 * u)
                spine(
                    "horn",
                    [at, at - out * length * 0.62 - Z * length * 0.21, at - out * length - Z * length * 0.8],
                    [0.076, 0.047, 0.001],
                    7,
                    6,
                    0.56,
                    out,
                )
            axis = (w - k).normalized()
            for i, t in enumerate([0.051, 0.26, 0.48, 0.69, 0.89]):
                q = k.lerp(w, t) + out * 0.103 * sin(t * pi)
                r = b * (0.235 - 0.093 * t)
                scab(q, axis, r, 0.69 - 0.19 * t, i * 2.5 + 1.3 * s + 2 * b)
                outward = (out + Y * 0.56 * sin(3 * i + s + 0.4) + axis * 0.2).normalized()
                splinter(
                    q + outward * r * 0.54,
                    outward,
                    axis,
                    (0.36 - 0.175 * t) * (0.59 if key == "m" else 0.99),
                    r * 0.53,
                    i * 1.231 + s + 42 * b,
                )
            p.ball("ridge", w, (0.153, 0.161, 0.168), 13, 8)
            p.bone(C)
            front = (f - w).normalized()
            toward = V((f.x - w.x, f.y - w.y, 0)).normalized()
            spine(
                "spur",
                [w + Z * 0.101, w.lerp(f, 0.32) + toward * 0.131, w.lerp(f, 0.69) + toward * 0.16, f],
                [0.129 * b, 0.144 * b, 0.078, 0.002],
                13,
                14,
                0.67,
                toward,
                0.075,
            )
            spine(
                "horn",
                [w + front * 0.05, w.lerp(f, 0.32) - toward * 0.22, w.lerp(f, 0.51) - toward * 0.24],
                [0.095, 0.048, 0.001],
                9,
                9,
                0.71,
                toward,
            )
            for j in [-1, 1]:
                a = front.cross(toward) * j
                spine(
                    "spur",
                    [w, w.lerp(f, 0.25) + a * 0.218, w.lerp(f, 0.44) + a * 0.203 + toward * 0.11],
                    [0.069, 0.051, 0.001],
                    8,
                    7,
                    0.72,
                    toward,
                )


def throat():
    for i in range(5):
        a, b = neck[i : i + 2]
        aim = (b - a).normalized()
        radius = [0.51, 0.443, 0.424, 0.39, 0.37][i]
        L = (b - a).length
        current = "neck" + str(i + 1)
        after = "neck" + str(i + 2) if i < 4 else "head"
        p.bone(bend(current, after, a.lerp(b, 0.63), b + aim * 0.145))
        p.lathe(
            "gut",
            [(-0.2, radius), (0.26, radius * 1.03), (0.5, radius * 0.88), (L, radius * 0.84), (L + 0.131, radius * 0.74)],
            a,
            24,
            aim,
        )
        p.bone(current)
        for j in range(3):
            t = (j + 0.28) / 3
            base = a.lerp(b, t) - Y * (radius * 0.61)
            D = V((0.036 * sin(i + j), -1, 0.15 + 0.8 * max(0, i - 3))).normalized()
            end = base + D * (radius * 0.31 + 0.39 + 0.225 * sin(pi * (i + t) / 5) - 0.103 * ((i * 3 + j) % 2)) - Z * 0.20
            if i == 3 and j == 1:
                end = V((0, 0.435, 4.989))
            if i == 4 and j == 0:
                end = V((0, 0.732, 5.661))
            spine("obsidian", [base, base.lerp(end, 0.56) + Z * 0.079, end], [0.101, 0.061, 0.002], 8, 7, 0.75, X, 0.173)
        for j in range(2):
            r = radius * (1.23 - 0.129 * j)
            center = a + aim * L * (0.22 + 0.42 * j) - Y * 0.094
            p.lathe(
                "plate" if j == 0 else "ridge",
                [
                    (-0.256, r * 0.72),
                    (-0.159, r * 0.96),
                    (0.026, r),
                    (0.073, r * 1.024, 0.46),
                    (0.092, r * 1.044, 0.93),
                    (0.113, r * 0.961),
                    (0.096, r * 0.735),
                ],
                center,
                24,
                aim,
                warp=lambda q: q + Z * (0.176 * q.y - 0.032 * sin(13 * q.x)),
            )
        for s, _ in sides:
            spine(
                "sinew",
                [
                    a + X * s * radius * 0.77,
                    b.lerp(a, 0.41) + X * s * radius + 0.144 * Y,
                    b + X * s * radius * 0.69 + Y * 0.142,
                ],
                [0.082, 0.122, 0.09],
                9,
                9,
                0.8,
                Z,
                0.11,
            )
    for i, (y, z) in enumerate([(1.72, 4.05), (1.70, 4.80), (1.86, 5.36)]):
        p.bone("gul" + str(i + 1))
        center = V((0, y + 0.073, z))
        p.ball("crop", center, (0.189 - 0.012 * i, 0.143, 0.197 - i * 0.009), 16, 11)
        for s, _ in sides:
            spine(
                "clot",
                [
                    center + V((s * 0.134, 0.059, 0.173)),
                    center + V((s * 0.025, 0.147, 0.029)),
                    center + V((-s * 0.129, 0.064, -0.165)),
                ],
                [0.021, 0.029, 0.012],
                7,
                10,
            )


def relic():
    # A dry face under the first pair of hands. Sink the skull into a
    # cradle of red tissue, with the jacket seam continuing behind the neck.
    p.bone("host", density=3.45)
    at = V((-0.018, 1.877, 2.259))
    R = rot(Z, 0.24) @ rot(Y, -0.41) @ rot(X, -0.052)

    def loc(x, y, z):
        return at + R @ V((x, y, z))

    p.ball("clot", loc(0.024, -0.061, 0.007), (0.18, 0.141, 0.213), 16, 11, R)
    profile = [
        (-0.161, 0.025, 0.055),
        (-0.15, 0.054, 0.081),
        (-0.133, 0.07, 0.088),
        (-0.109, 0.078, 0.073),
        (-0.069, 0.084, 0.064),
        (-0.04, 0.086, 0.074),
        (-0.018, 0.109, 0.101),
        (0.008, 0.123, 0.114),
        (0.027, 0.113, 0.109),
        (0.046, 0.108, 0.106),
        (0.063, 0.11, 0.125),
        (0.089, 0.113, 0.128),
        (0.12, 0.105, 0.113),
        (0.145, 0.092, 0.078),
        (0.168, 0.063, 0.048),
        (0.178, 0.008, 0.008),
    ]

    def skull(row, a):
        z, w, d = row
        x = w * sin(a)
        y = d * cos(a)
        if y > 0:

            def pull(x0, z0, w, h):
                return max(0, 1 - ((x - x0) / w) ** 2 - ((z - z0) / h) ** 2) ** 2

            y -= 0.035 * pull(-0.048, 0.036, 0.054, 0.042) + 0.023 * pull(0.05, 0.032, 0.055, 0.043)
            y += 0.021 * pull(0, 0.007, 0.031, 0.072) + 0.025 * pull(0, -0.019, 0.036, 0.026)
            y -= 0.025 * pull(-0.072, -0.039, 0.04, 0.061) + 0.018 * pull(0.072, -0.039, 0.034, 0.064)
            y += 0.036 * pull(0, -0.035, 0.073, 0.03) + 0.036 * pull(0, -0.136, 0.072, 0.031)
            y += 0.004 * sin(42 * x + z * 62) * cos(34 * z)
        return loc(x + 0.023 * max(0, -z / 0.14), y, z)

    p.grid("hide", profile, arc(28), skull)
    p.ball("tar", loc(0.014, 0.086, -0.084), (0.043, 0.018, 0.05), 15, 8, R)
    p.ball("hide", loc(0.021, 0.081, -0.144), (0.056, 0.038, 0.023), 14, 7, R)
    p.ball("hide", loc(-0.005, 0.123, -0.016), (0.019, 0.026, 0.018), 11, 7, R)
    for s in [-1, 1]:
        if s < 0:
            p.ball("tar", loc(-0.048, 0.084, 0.033), (0.035, 0.013, 0.02), 11, 7, R)
            p.ball("mist", loc(-0.048, 0.095, 0.038), (0.016, 0.008, 0.012), 9, 5, R)
        else:
            p.ball("hide", loc(0.046, 0.091, 0.03), (0.037, 0.019, 0.023), 11, 6, R)
        spine(
            "clot",
            [loc(s * 0.019, 0.102, 0.03), loc(s * 0.052, 0.109, 0.024), loc(s * 0.087, 0.069, 0.034)],
            [0.002, 0.004, 0.001],
            6,
            7,
        )
        spine(
            "hide",
            [loc(0.009 * s, 0.118, 0.064), loc(0.046 * s, 0.108, 0.072), loc(0.095 * s, 0.061, 0.061)],
            [0.014, 0.021, 0.012],
            9,
            7,
            0.56,
        )
        spine(
            "hide",
            [loc(0.1 * s, 0.067, 0.005), loc(0.085 * s, 0.083, -0.002), loc(0.049 * s, 0.093, -0.033)],
            [0.028, 0.023, 0.008],
            8,
            7,
            0.68,
        )
        spine(
            "hide",
            [
                loc(0.096 * s, 0.026, -0.014),
                loc(0.084 * s + 0.012, 0.05, -0.09),
                loc(0.05 * s + 0.023, 0.085, -0.143),
                loc(0.021, 0.106, -0.143),
            ],
            [0.029, 0.022, 0.016, 0.013],
            8,
            8,
            0.62,
        )
        p.ball("clot", loc(s * 0.009, 0.139, -0.027), (0.007, 0.006, 0.005), 7, 4, R)
        for j in range(3):
            for upper in (True, False):
                if (j == 2 and s == 1) or (j == 1 and not upper and s == -1):
                    continue
                pt = loc(
                    s * (0.007 + 0.011 * j) + (0.005 if upper else 0.023),
                    (0.112 if upper else 0.105) - 0.003 * j,
                    -0.047 if upper else -0.121,
                )
                p.ball("bone", pt, (0.006, 0.008, 0.012 + 0.004 * cos(j * 4 + s)), 6, 4, R)
        if s > 0:
            spine(
                "gut",
                [
                    loc(0.052, 0.044, 0.158),
                    loc(0.113, 0.079, 0.092),
                    loc(0.095, 0.121, 0.007),
                    loc(0.085, 0.091, -0.113),
                    loc(0.141, 0.011, -0.181),
                ],
                [0.035, 0.058, 0.044, 0.028, 0.062],
                10,
                13,
                0.68,
                X,
                0.22,
            )
            spine(
                "clot",
                [loc(0.062, 0.085, 0.144), loc(0.075, 0.097, 0.048), loc(0.07, 0.115, 0.007), loc(0.051, 0.094, -0.024)],
                [0.027, 0.017, 0.021, 0.003],
                7,
                8,
            )
        spine(
            "clot",
            [
                loc(s * 0.102, 0.038, 0.098),
                loc(s * 0.167, 0.079, 0.033),
                loc(s * 0.174, 0.059, -0.114),
                V((s * 0.294, 1.797, 2.011)),
            ],
            [0.028, 0.06, 0.032, 0.064],
            9,
            9,
            0.62,
            Y,
            0.27,
        )
        spine(
            "sinew",
            [
                loc(s * 0.059, 0.006, -0.153),
                V((s * 0.169, 1.842, 1.999)),
                V((s * 0.265, 1.639, 1.852)),
                V((s * 0.42, 1.288, 1.732)),
            ],
            [0.04, 0.065, 0.096, 0.05],
            9,
            9,
            0.56,
            Y,
            0.28,
        )
        for i in range(3):
            q = V((s * (0.34 + 0.073 * i), 1.683 - i * 0.079, 1.957 - 0.082 * i))
            spine(
                "ridge",
                [q + Y * 0.14, q + X * s * 0.19 + Z * 0.126, q + X * s * 0.29 - Y * 0.24 + Z * 0.302],
                [0.037, 0.073, 0.115],
                8,
                7,
                0.76,
                Z,
                0.19,
            )


def larva():
    p.bone("host", density=1.9)
    spine(
        "pulp",
        [(0, 0.814, 0.981), (0, 1.38, 1.44), (0, 1.51, 1.77), (0, 1.66, 2.028), (0, 1.83, 2.234)],
        [0.072, 0.219, 0.234, 0.22, 0.078],
        16,
        13,
        0.79,
        X,
        0.085,
    )
    relic()
    for s, side in sides:
        p.bone("host", density=1.9)
        spine(
            "sinew",
            [(0.10 * s, 1.67, 2.024), (0.29 * s, 1.62, 1.983), (0.49 * s, 1.415, 1.706), (0.705 * s, 0.96, 1.34)],
            [0.1, 0.09, 0.065, 0.079],
            10,
            11,
            0.84,
            Z,
        )
        for i in range(4):
            z = 1.55 + i * 0.116
            y = 1.52 + i * 0.067
            spine(
                "silk",
                [
                    (0.04 * s, y, z),
                    (0.212 * s, y + 0.04, z + 0.023),
                    (0.285 * s, y + 0.195, z + 0.052),
                    (0.153 * s, y + 0.29, z + 0.025),
                ],
                [0.026, 0.034, 0.029, 0.01],
                7,
                8,
            )
        p.bone("arm1" + side, density=1.44)
        c = V((0.36 * s, 1.02, 2.62))
        k = V((0.80 * s, 1.42, 2.20))
        end = V((0.42 * s, 1.92, 2.34))
        spine("flex", [c, c.lerp(k, 0.45) + Z * 0.075, k], [0.143, 0.128, 0.085], 12, 14, 0.81, Y, 0.14)
        p.bone("arm2" + side, density=1.44)
        spine("flex", [k, k.lerp(end, 0.53) - Z * 0.043, end], [0.09, 0.064, 0.045], 11, 13)
        for i in range(4):
            a = end + V((s * (i - 0.5) * 0.026, 0.03, -i * 0.019))
            spine(
                "horn",
                [end, a + Y * 0.088, a + Y * 0.143 - X * s * 0.114, a + Y * 0.074 - X * s * 0.223 - Z * (0.033 * i)],
                [0.023, 0.022, 0.016, 0.003],
                7,
                8,
            )
    p.bone("host", density=2.1)
    p.ball("film", (0.017, 1.715, 1.758), (0.117, 0.098, 0.225), 16, 12, rot(X, -0.284))
    for s in [-1, 1]:
        spine(
            "pulp",
            [
                (s * 0.075, 1.306, 1.304),
                (s * 0.122, 1.69, 1.716),
                (0.013 + s * 0.067, 1.793, 1.94),
                (s * 0.08, 1.808, 2.014),
                (0.02, 1.881, 2.138),
            ],
            [0.07, 0.052, 0.041, 0.053, 0.027],
            9,
            10,
            0.62,
            X,
            0.23,
        )


def trunk():
    axes = [
        (0, 0.67, 2.48),
        (0, 0.16, 2.528),
        (0, -0.53, 2.322),
        (0, -1.56, 2.09),
        (0, -2.78, 1.778),
        (0, -3.924, 1.31),
        (0, -4.68, 0.91),
        (0, -5.16, 0.76),
    ]
    radii = [0.65, 1.069, 1.163, 1.511, 1.416, 0.862, 0.399, 0.014]

    def row(t, a):
        c = V(spline(list(map(V, axes)), t))
        r = spline(radii, t)
        x = r * sin(a)
        # Distend the lower wall between hoops. The rear lobe continues
        # below the armoured back, nearly to the level of the anchor.
        down = max(0, -cos(a))
        load = spline([0, 0, 0.03, 0.305, 0.119, 0.073, 0.035, 0], t)
        z = r * cos(a) - load * (0.27 + 0.73 * down**0.66)
        x *= 1 + 0.24 * down * load
        return c + V((x, 0, z)) * (1 + 0.022 * cos(6 * a + 21 * t) + 0.031 * sin(24 * t + 2 * a))

    def weight(i):
        return [
            "body",
            bend("body", "belly", axes[1], axes[3]),
            "belly",
            bend("belly", "belly2", axes[3], axes[5]),
            "belly2",
            "belly2",
            "belly2",
        ][i]

    for i in range(7):
        p.bone(weight(i))
        p.grid("womb", np.linspace(i / 7, (i + 1) / 7, 7), arc(26), row, wear=lambda t, a: t)

        def saddle(t, a, i=i):
            if i > 1:
                a *= 0.762 + 0.085 * sin(3 * t + i) + 0.042 * cos(6 * a - t)
            c = row(min(1, (i + t) / 7), a)
            return (
                c
                + V((sin(a), -0.42, cos(a))) * (0.045 + 0.116 * t + 0.027 * cos(9 * a) + 0.032 * sin(15 * a + 2 * t))
                + Y * 0.08 * abs(a)
            )

        p.grid(
            "plate" if i % 3 else "ridge",
            np.linspace(-0.05 if i else 0, 1.03, 7),
            np.linspace(-1.42, 1.42, 24),
            saddle,
            False,
            wear=lambda t, a: 0.08 + 0.75 * t**6,
        )
        p.pipe("edge", [saddle(1.02, a) for a in np.linspace(-1.42, 1.42, 19)], 0.039, 6)
        if i < 6:
            for s, _ in sides:
                if i < 2:
                    v = [row((i + 0.42 + u * 0.46) / 7, s * (0.69 + 2.14 * u)) for u in np.linspace(0, 1, 6)]
                    spine("ridge", v, [0.135, 0.146, 0.134, 0.111, 0.071, 0.009], 10, 12, 0.72, Y, 0.13)
                for j in range(2):
                    base = row((i + 0.61) / 7, s * (1.03 + 0.37 * j))
                    outward = V((s * 0.93, -0.33, 0.56 - 0.43 * j)).normalized()
                    splinter(base, outward, Y, 0.47 - 0.031 * i, 0.138, 3.15 * i + 9.4 * j + s)
                q = saddle(0.71, s * 0.34)
                spine(
                    "spur",
                    [q, q + Z * 0.294 - Y * 0.103, q + Z * (0.54 - 0.035 * i) - Y * 0.35],
                    [0.124, 0.083, 0.005],
                    9,
                    7,
                    0.73,
                    X,
                )
    p.bone("body")
    spine(
        "gut",
        [(0, 0.7, 2.97), (0, 0.83, 2.4), (0, 0.78, 1.62), (0, 0.18, 0.974), (0, -0.89, 0.74)],
        [0.584, 0.607, 0.562, 0.511, 0.44],
        19,
        17,
        1,
        X,
        0.093,
    )
    for s, _ in sides:
        for j in range(5):
            z = 2.812 - j * 0.254
            spine(
                "ridge",
                [
                    (s * 0.079, 1.23, z + 0.126),
                    (s * 0.538, 1.211, z),
                    (s * 0.8, 0.764, z - 0.103),
                    (s * 0.95, 0.121, z - 0.131),
                ],
                [0.061, 0.12, 0.134, 0.072],
                9,
                9,
                0.77,
                Z,
                0.1,
            )
    # Seven half hoops. A few have snapped and pulled loose of the skin.
    for i, t in enumerate([0.296, 0.369, 0.441, 0.509, 0.57, 0.635, 0.716]):
        p.bone(weight(int(t * 7)))
        for sign, _ in sides:
            broken = (sign, i) in [(-1, 2), (1, 4), (-1, 6)]
            length = 1.26 if broken else 2.09 + 0.176 * sin(i * 3.71 + sign)

            def rib(u, t=t, sign=sign, i=i, length=length, broken=broken):
                a = sign * (0.754 + u * length)
                z = t + u * (0.048 + 0.018 * sin(i + sign)) + u**2 * 0.041 * (i / 6) + 0.005 * sin(6 * u + i)
                return row(z, a) + V((sin(a), 0, cos(a))) * (0.024 + (0.149 * u**4 if broken else 0.03 * sin(u * pi)))

            widths = [0.138, 0.132, 0.106, 0.089, 0.092 if broken else 0.062, 0.012]
            spine("obsidian", [rib(u) for u in np.linspace(0, 1, 7)], widths, 9, 13, 1.14, Y, 0.21)
            if i in (1, 2, 3, 4, 5):
                pts = [row(t - 0.014 + 0.017 * sin(6 * u + i), sign * (1.021 + 1.34 * u)) for u in np.linspace(0, 1, 11)]
                p.pipe("clot", pts, list(np.linspace(0.034, 0.004, 11)), 5)

    # A second wall rides the existing breathing bone. Its soft shapes slip
    # past the ends of the fixed ribs during the birth pulses.
    p.bone("womb")

    def ampulla(t, a):
        r = cos(t) * (1 + 0.064 * sin(7 * a + 4 * t) + 0.037 * cos(11 * a - 8 * t))
        return V((1.506 * r * sin(a), -1.76 + 1.566 * r * cos(a), 1.208 + 0.994 * sin(t)))

    p.grid("brood", np.linspace(-pi / 2 + 0.001, pi / 2 - 0.001, 16), arc(32), ampulla)
    p.bone("anchor")
    for sign, _ in sides:
        for i in range(4):
            c = V((sign * (0.64 + i * 0.082), -0.87 - i * 0.579, 0.69))
            spine(
                "black",
                [
                    c,
                    c + V((sign * 0.31, 0.18, -0.47)),
                    c + V((sign * 0.56, 0.031, -0.644)),
                    c + V((sign * 0.74, -0.412, -0.745)),
                ],
                [0.182, 0.149, 0.104, 0.005],
                8,
                8,
                0.56,
                Z,
            )


def cheeks():
    ring = [("u", 0), ("a_r", 58), ("b_r", 118), ("d", 180), ("b_l", 242), ("a_l", 302), ("u", 360)]
    for i, ((name, j), (other, k)) in enumerate(pairwise(ring)):

        def web(t, u, j=j, k=k, i=i):
            a = (j + u * (k - j)) * pi / 180
            pull = sin(pi * u)
            fray = max(0, sin(12 * u + i)) ** 8
            depth = t * (0.675 - 0.249 * pull - 0.061 * fray)
            r = 0.244 + 0.275 * t - 0.082 * t * pull + 0.017 * cos(16 * u + i + 3 * t)
            return O + H @ V((sin(a) * r, 0.19 + depth, cos(a) * r))

        p.bone(bend("jaw_" + name, "jaw_" + other, web(0.66, 0), web(0.66, 1)), density=1.76)
        p.grid("veil", np.linspace(0, 1, 10), np.linspace(0, 1, 16), web, False, wear=lambda t, u: t)
        chart = p.charts[-1]
        ii, jj = np.divmod(chart["tri"], 16)
        tear = (ii.mean(1) - 7.34) ** 2 + (jj.mean(1) - 6.1 - 2.7 * sin(i)) ** 2 * 0.61 < 0.61
        chart["tri"] = chart["tri"][~tear]
        for u in [0.29, 0.64]:
            p.pipe(
                "clot",
                [web(t, u + 0.069 * sin(6 * t + i)) for t in np.linspace(0.22, 1, 8)],
                list(np.linspace(0.014, 0.002, 8)),
                5,
            )


def jaws():
    cheeks()
    p.bone("head", density=1.41)

    def palate(q):
        x, y, z = q
        a = np.arctan2(x, y)
        h = max(0, z - 0.10)
        return V((x, y, z + h * (0.123 * sin(5 * a + 0.7) + 0.068 * cos(9 * a)))) * (
            1 + h * (0.174 * cos(3 * a) + 0.103 * sin(6 * a))
        )

    p.lathe(
        "palate",
        [
            (-0.91, 0.006),
            (-0.865, 0.268),
            (-0.76, 0.432),
            (-0.58, 0.564),
            (-0.4, 0.668),
            (-0.19, 0.701),
            (0.01, 0.69),
            (0.151, 0.638),
            (0.27, 0.558),
            (0.378, 0.482),
            (0.414, 0.437, 0.68),
            (0.392, 0.386),
        ],
        O,
        30,
        turn=H @ align(Y),
        warp=palate,
    )

    # An interrupted gum edge with a raw fold behind each row of needles.
    def lip(a, depth):
        r = 0.364 - 0.252 * depth + 0.023 * cos(5 * a + 3 * depth) + 0.017 * sin(8 * a - 5 * depth)
        return O + H @ V((sin(a) * r, 0.529 - 0.324 * depth + 0.039 * cos(4 * a) + 0.027 * cos(9 * a - depth), cos(a) * r))

    p.grid("gullet", np.linspace(-0.104, 1, 10), arc(38), lambda t, a: lip(a, t), flip=True)
    p.pipe(
        "gum",
        [lip(a, 0.074) for a in arc(47)],
        [0.043 + 0.014 * sin(6 * a + 0.42) + 0.008 * cos(13 * a) for a in arc(47)],
        7,
        True,
    )
    p.lathe("tar", [(-0.22, 0.001), (-0.04, 0.16), (0.144, 0.176)], O, 24, turn=H @ align(Y))
    for row, count in enumerate([16, 11, 7]):
        for i in range(count):
            if (i + row * 3) % 11 in (2, 9):
                continue
            a = tau * (i + 0.3 * row + 0.106 * cos(i * 3.45)) / count
            d = 0.080 + row * 0.274 + 0.045 * cos(7 * a)
            u = H @ V((sin(a), 0, cos(a)))
            tangent = H @ V((cos(a), 0, -sin(a)))
            root = lip(a, d)
            l = (0.188 + 0.048 * cos(i * 4.3) - 0.042 * row) * (0.48 if (i + row) % 7 == 0 else 1.0)
            spine(
                "needle",
                [
                    root + u * 0.029,
                    root - u * l * 0.26 + H @ Y * 0.017,
                    root - u * l * 0.75 + tangent * 0.035,
                    root - u * l + tangent * 0.051 - H @ Y * (0.026 + 0.017 * cos(i)),
                ],
                [0.027, 0.020, 0.009, 0.001],
                7,
                6,
                0.84,
                H @ Y,
                0.069,
            )
    for j in range(7):
        a = tau * j / 7

        def pleat(t, a=a):
            angle = a + 0.73 * t + 0.074 * sin(8 * t + a)
            return O + H @ V(((0.105 + 0.154 * t) * sin(angle), 0.218 + t * 0.196, (0.105 + 0.154 * t) * cos(angle)))

        spine("resin", [pleat(t) for t in np.linspace(0, 1, 7)], [0.032, 0.031, 0.026, 0.039, 0.008], 7, 9, 0.73, H @ Y, 0.17)
    for key, ang, L in [
        ("u", 0, 1.02),
        ("a_r", 58, 1.10),
        ("a_l", -58, 1.1),
        ("b_r", 118, 0.94),
        ("b_l", -118, 0.94),
        ("d", 180, 0.78),
    ]:
        a = ang * pi / 180
        out = H @ V((sin(a), 0, cos(a)))
        tangent = H @ V((cos(a), 0, -sin(a)))
        along = H @ Y
        start = O + out * 0.30 + along * 0.22
        q = O + out * (0.56 * L) + along * (0.30 + 0.52 * L)
        k = O + out * (0.50 * L) + along * (0.30 + 1.02 * L)
        end = O + out * 0.13 + along * (0.30 + 1.38 * L)
        p.bone("jaw_" + key, density=1.46)
        spine("black", [start - along * 0.27, start + out * 0.118, q], [0.19, 0.252, 0.192], 14, 10, 0.68, tangent, 0.18)
        spine("flex", [start - out * 0.07, q - out * 0.092], [0.105, 0.156], 10, 7, 0.55, tangent, 0.14)
        spine(
            "obsidian",
            [
                start - out * 0.084,
                start + out * 0.263 - along * 0.274,
                start + out * 0.543 - along * 0.523,
                start + out * 0.736 - along * 0.746,
            ],
            [0.205, 0.224, 0.153, 0.027],
            11,
            10,
            0.68,
            tangent,
            0.25,
        )
        for i in range(3):
            q0 = start + out * (0.174 + 0.114 * i) - along * (0.13 + 0.139 * i)
            scab(q0, out - along, 0.192 - 0.029 * i, 0.246, ang + 0.9 * i)
        p.bone("jat_" + key, density=1.64)
        for i in range(4):
            base = spline([q, k, end], 0.13 + i * 0.183) + out * (0.123 - 0.013 * i)
            spine(
                "obsidian",
                [base - out * 0.07, base + out * 0.071 - along * 0.053, base + out * (0.224 - 0.028 * i) - along * 0.16],
                [0.086, 0.08, 0.003],
                7,
                6,
                0.63,
                tangent,
                0.26,
            )
        for i in range(5):
            root = spline([q, k, end], 0.08 + i * 0.157) - out * (0.119 - 0.013 * i)
            p.ball("pulp", root, (0.119 - i * 0.012, 0.061, 0.076), 9, 5, H @ rot(Y, a) @ rot(X, 1.57))

        spine("spur", [q - along * 0.097, q, k, end], [0.213, 0.196, 0.145, 0.04], 16, 15, 0.64, tangent, 0.23)
        spine("flex", [q - out * 0.102, k - out * 0.079, end - out * 0.025], [0.138, 0.107, 0.032], 12, 12, 0.55, tangent, 0.08)
        point = (end - k).normalized()
        spine(
            "obsidian",
            [
                end - point * 0.192,
                end + point * 0.04 + out * 0.03,
                end + point * 0.20 - out * 0.1,
                end + point * 0.22 - out * 0.26,
            ],
            [0.078, 0.054, 0.037, 0.002],
            10,
            10,
            0.76,
            tangent,
            0.17,
        )
        for side in [-1, 1]:
            spine(
                "horn",
                [
                    q + tangent * side * 0.192 - out * 0.022,
                    k + tangent * side * 0.147 - out * 0.033,
                    end + tangent * side * 0.04,
                ],
                [0.046, 0.04, 0.009],
                7,
                9,
                0.89,
                tangent,
            )
            for j in range(5):
                u = 0.07 + j * 0.148
                root = spline([q, k, end], u) - out * 0.058 + side * tangent * (0.132 - u * 0.077)
                length = 0.189 - 0.096 * u + 0.037 * sin(j * 4 + side)
                spine(
                    "tip",
                    [root, root - out * length * 0.58, root - out * length - along * 0.086],
                    [0.03, 0.022, 0.001],
                    6,
                    5,
                    0.71,
                    tangent,
                )

    def ray(a, t):
        L = 1.46 - 0.604 * abs(a) ** 1.25
        a = a * 1.49
        unit = V((sin(a), 0, cos(a)))
        return O + H @ spline(
            [
                unit * 0.24 - Y * 0.16,
                unit * 0.56 - Y * 0.52,
                unit * (0.98 * L) - Y * (0.62 + 0.22 * L),
                unit * (1.36 * L) - Y * (0.66 + 0.14 * L),
            ],
            t,
        )

    for s, side in sides:
        p.bone(bend("head", "crown" + side, O + X * s * 0.054, O + X * s * 1.28), density=1)
        for i in range(4):

            def sail(t, u, s=s, i=i):
                a = (i + u) * 0.25 * s
                v = t * (0.80 - 0.31 * abs(sin(u * pi)) - 0.11 * abs(sin(3 * pi * u)) ** 8)
                return ray(a, v) - H @ Y * (0.11 * sin(pi * u) * t + 0.028 * sin(6 * pi * u) * t)

            p.grid("web", np.linspace(0, 1, 11), np.linspace(0, 1, 11), sail, False, flip=s < 0, wear=lambda t, u: t**3)
            p.pipe("edge", [sail(1, u) for u in np.linspace(0, 1, 14)], 0.021, 6)
            a = (i + 1) * 0.25 * s
            spine(
                "ridge",
                [ray(a, t) for t in np.linspace(0, 1, 6)],
                [0.122, 0.114, 0.091, 0.064, 0.045, 0.001],
                12,
                15,
                0.75,
                H @ Y,
                0.103,
            )
    p.bone("head")
    spine(
        "spur", [ray(0, t) for t in np.linspace(0, 1, 6)], [0.174, 0.149, 0.113, 0.095, 0.04, 0.002], 14, 16, 0.81, H @ Y, 0.14
    )


if __name__ == "__main__":
    ref, access = load(Path(sys.argv[-1]) / "brood.glb")
    for build in [slings, hooks, trunk, throat, larva, jaws]:
        build()
        print(build.__name__, sum(len(c["tri"]) for c in p.charts), flush=True)
    p.pack(Path(sys.argv[-1]))
