"""Cradle, lids and the four independent sockets."""

from itertools import pairwise

from works import V, X, Y, Z, align, arc, cos, np, p, pi, rot, sin, sqrt, tau


def core(name, bone, center, d, r):
    at = V(center)
    p.bone(bone)
    # Fixed throat. Dark inner recess remains behind the fire after the cover comes away.
    p.lathe(
        "ink",
        [(-0.8 * r, 0), (-0.8 * r, 1.18 * r), (-0.18 * r, 1.21 * r), (0, 1.16 * r, 0.8), (0, 0.96 * r), (-0.22 * r, 0.92 * r)],
        at,
        22,
        d,
    )
    p.lathe("copper", [(-0.16 * r, 1.22 * r), (-0.06 * r, 1.22 * r, 1), (-0.025 * r, 1.08 * r, 0.53)], at, 22, d)
    p.bone("core_" + name, "core_" + name, 1.2)
    p.lathe(
        "honey",
        [
            (-0.54 * r, 0.12 * r),
            (-0.3 * r, 0.85 * r),
            (0, 0.988 * r),
            (0.26 * r, 0.91 * r),
            (0.44 * r, 0.68 * r),
            (0.54 * r, 0.29 * r),
            (0.56 * r, 0),
        ],
        at,
        24,
        d,
        warp=lambda q: q * (1 + 0.033 * sin(q.x * 91 + q.z * 12) * cos(q.y * 47)),
    )
    for i in range(3):
        path = []
        for a in np.linspace(0, tau, 21):
            a += i * 2
            rr = 0.67 + 0.15 * sin(2 * a + i * 3) + 0.044 * sin(5 * a)
            path.append(at + align(d) @ V((rr * cos(a), rr * sin(a), 0.56 * sqrt(1 - rr**2))) * r)
        p.pipe("ember", path, 0.008, 7)
    # Bonded brass shoes on the edge of the glass bulb help it stay readable under the lamp.
    for angle in np.linspace(0.1, 2 * pi - 0.48, 6):
        axis = align(d) @ V((cos(angle), sin(angle), 0))
        pos = at + axis * (r * 1.006)
        p.rod("copper", pos - d * 0.022, pos + d * 0.034, 0.019, 10)
        p.nut(pos + d * 0.034, d, 0.013, "silver")


def pauldrons(s, side):
    bone = "uparm" + side
    core("arm" + side, bone, (s * 1.085, -0.08, 2.40), X * s, 0.153)
    p.bone(bone, "plate_arm" + side)

    # The arm lid is a hollow split casting, narrower at the crown.
    def pos(t, a):
        z, r = t[:2]
        return V((s * (0.814 + r * sin(a)), -0.07 + r * 1.005 * cos(a), z + 0.022 * cos(a)))

    def wrap(mat, profile, lo=0.055, hi=pi - 0.055, n=20):
        p.grid(
            mat,
            profile,
            np.linspace(lo, hi, n),
            pos,
            False,
            flip=s < 0,
            wear=lambda t, a: max(t[2] if len(t) > 2 else 0.18, 0.88 if min(a - lo, hi - a) < 0.04 else 0),
        )

    shell = [
        (2.002, 0.407),
        (1.99, 0.448, 1),
        (2.01, 0.467, 0.45),
        (2.17, 0.44),
        (2.51, 0.396),
        (2.73, 0.384),
        (2.87, 0.336),
        (2.985, 0.242),
        (3.017, 0.145, 0.94),
        (3.017, 0.016),
        (2.973, 0.016),
        (2.958, 0.18),
        (2.893, 0.255),
        (2.75, 0.322),
        (2.48, 0.335),
        (2.17, 0.381),
        (2.002, 0.407),
    ]
    wrap("ochre", shell)
    for a in [0.055, pi - 0.055]:
        p.hose("blue", [pos(t, a) for t in shell[1:10]], 0.027, 8, 14)
    wrap("blue", [(2.011, 0.456), (2.014, 0.482, 0.85), (2.08, 0.478, 0.68), (2.10, 0.45)])
    wrap("steel", [(2.745, 0.37), (2.754, 0.393, 1), (2.801, 0.377, 0.62), (2.806, 0.356)])
    for i in range(11):
        a = i * 0.253 + 0.225
        p.grid(
            "yellow",
            [(2.017, 0.485), (2.077, 0.482)],
            np.linspace(a, a + 0.128, 4),
            lambda t, angle: pos(t, angle + (t[0] - 2.017) * 1.16),
            False,
            flip=s < 0,
        )
    # Two bent external stays on the seam, one repaired in primer.
    for j in range(2):
        a = 0.28 + j * 0.183
        path = [pos((z, r), a) for z, r in [(2.098, 0.463), (2.276, 0.447), (2.538, 0.416), (2.727, 0.399)]]
        p.hose("wine" if s < 0 and j else "blue", path, 0.024 if j == 0 else 0.017, 8, 14)
        for v in path[1:3]:
            p.nut(v + Y * 0.014, Y, 0.018)
    wrap("blue", [(2.577, 0.391), (2.607, 0.407, 0.86), (2.717, 0.397, 0.21), (2.737, 0.376)])
    wrap("yellow", [(2.627, 0.408), (2.652, 0.406)])
    for a in [0.28, 0.69, 1.33, 1.8, 2.45, 2.86]:
        p.nut(pos((2.05, 0.477), a), V((s * sin(a), cos(a), 0.09)), 0.024)
    for a in [0.41, pi - 0.41]:
        wrap(
            "yellow",
            [(2.14, 0.441), (2.16, 0.471, 0.8), (2.53, 0.423, 0.22), (2.68, 0.402, 0.65), (2.714, 0.381)],
            a - 0.142,
            a + 0.142,
            5,
        )
    out = X * s
    at = V((s * 1.216, -0.072, 2.421))
    p.lathe("blue", [(-0.07, 0.24), (-0.012, 0.22, 0.45), (0.012, 0.206, 0.8), (0.012, 0)], at, 22, out)
    p.lathe("ochre", [(0.01, 0.164), (0.04, 0.159, 0.9), (0.052, 0.134, 0.42), (0.052, 0)], at, 22, out)
    p.box("ink", at + out * 0.06, (0.201, 0.062, 0.027), 0.009, align(out))
    for j in range(2):
        r = 0.08 * (-1 if j == 0 else 1)
        p.nut(at + out * 0.055 + Z * r, out, 0.021, "iron")
    for sign in [-1, 1]:
        p.rod(
            "steel", at + Y * sign * 0.134 + out * 0.009 - Z * 0.043, at + Y * sign * 0.134 + out * 0.009 + Z * 0.043, 0.016, 9
        )
    for a in arc(6):
        p.nut(at + out * 0.012 + V((0, 0.183 * cos(a), 0.183 * sin(a))), out, 0.019)


def lids():
    core("chest", "chest", (0, 0.268, 1.98), Y, 0.154)
    core("back", "chest", (0, -0.618, 2.42), -Y, 0.217)
    p.bone("chest", "plate_chest", 1.21)
    at = V((0, 0.418, 1.989))
    R = rot(X, pi / 2 - 0.066)

    def corner(v):
        return V((v.x * (1 + 0.53 * min(v.y + 0.035, 0)), v.y, v.z + 0.21 * v.x**2))

    p.box("steel", at, (0.9, 0.487, 0.089), 0.043, R, corner, 3)
    p.box("ochre", at + Y * 0.043, (0.844, 0.439, 0.059), 0.028, R, corner, 3)
    p.box("blue", at + Y * 0.083, (0.541, 0.221, 0.042), 0.019, R, corners=3)
    p.box("brass", at + Y * 0.104, (0.514, 0.185, 0.03), 0.014, R, corners=2)
    for s in [-1, 1]:
        for y in [-1, 1]:
            p.nut(at + V((s * (0.338 + 0.025 * y), 0.063, y * 0.131)), Y, 0.035)
        p.rod("blue", at + V((0.31 * s, -0.146, 0.075)), at + V((0.31 * s, -0.012, 0.075)), 0.047, 10)
    # The foundry name is raised metal lettering, readable across the floor.
    letters = {
        "H": ["0600", "0333", "3630"],
        "A": ["00162630", "0333"],
        "L": ["060030"],
        "D": ["00062635312000"],
        "E": ["36060030", "0323"],
        "N": ["00063036"],
        "P": ["00062635342303"],
    }
    for j, c in enumerate("HALDEN DEEP"):
        for stroke in letters.get(c, []):
            v = [
                at + V((0.221 - j * 0.043 - int(a) * 0.0088, 0.123 + 0.00078 * int(b), int(b) * 0.012 - 0.037))
                for a, b in zip(stroke[::2], stroke[1::2])
            ]
            for start, end in pairwise(v):
                p.rod("ink", start, end, 0.0052, 6, 0.0004)
    for i in range(6):
        p.box("ink", at + V((-0.181 + i * 0.071, 0.075, -0.162)), (0.047, 0.091, 0.014), 0.006, R @ rot(Z, 0.45))
    p.bone("chest", "plate_back")
    for sign in [-1, 1]:
        p.hose(
            "steel",
            [
                (sign * 0.312, -0.81, 2.219),
                (sign * 0.319, -0.898, 2.312),
                (sign * 0.319, -0.9, 2.561),
                (sign * 0.312, -0.81, 2.624),
            ],
            0.021,
            10,
            13,
        )
    at = V((0, -0.801, 2.438))
    p.box("steel", at, (0.723, 0.742, 0.083), 0.037, R, corners=3)
    p.box("ochre", at - Y * 0.032, (0.694, 0.707, 0.055), 0.024, R, corners=3)
    p.box("soot", at - Y * 0.062 - Z * 0.023, (0.532, 0.483, 0.042), 0.016, R)
    for j in range(6):
        p.box("blue", at - Y * 0.089 + Z * (j * 0.077 - 0.215), (0.514, 0.107, 0.033), 0.01, rot(X, 0.42))
    for s in [-1, 1]:
        for z in [-0.286, 0.286]:
            p.nut(at + V((s * 0.287, -0.062, z)), -Y, 0.03)
    p.hose("silver", [(x, -0.87 - 0.078 * (abs(x) < 0.16), 2.725) for x in [-0.195, -0.133, 0.132, 0.195]], 0.022, 9, 12)


def cab():
    p.bone("hips")
    p.box("ink", (0, 0, 1.548), (0.721, 0.539, 0.325), 0.038)
    p.box(
        "blue",
        (0, 0.25, 1.519),
        (0.569, 0.073, 0.429),
        0.029,
        rot(X, -0.199),
        lambda q: V((q.x * (1 + 0.38 * q.z), q.y - 0.65 * q.x**2, q.z)),
    )
    p.lathe("steel", [(1.642, 0.266), (1.708, 0.344, 0.66), (1.741, 0.352, 0.8), (1.759, 0.275), (1.83, 0.277)], n=26)
    p.box("ochre", (0, -0.273, 1.516), (0.564, 0.094, 0.392), 0.035, rot(X, 0.028), corners=2)
    for s in [-1, 1]:
        for sign in [-1, 1]:
            p.nut((s * 0.221, -0.324, 1.53 + sign * 0.114), -Y, 0.023)
    for i in range(4):
        p.box("ink", (-0.142 + 0.093 * i, -0.331, 1.504), (0.044, 0.021, 0.227), 0.008, rot(Y, -0.43))
    p.bone("chest")
    p.box("blue", (0, -0.056, 1.929), (1.048, 0.654, 0.19), 0.046, corners=2)
    p.box("ink", (0, -0.34, 2.469), (0.602, 0.18, 0.966), 0.05)
    p.box("leather", (0, -0.192, 2.454), (0.47, 0.182, 0.707), 0.055, corners=3)
    p.box("steel", (0, -0.531, 2.868), (0.583, 0.465, 0.25), 0.046)
    p.box("steel", (0, -0.536, 2.045), (0.57, 0.448, 0.207), 0.045)
    p.box("ochre", (0, 0.012, 3.112), (0.89, 0.371, 0.082), 0.031, rot(X, -0.12), corners=2)
    p.box("navy", (0, -0.231, 2.702), (0.551, 0.1, 0.538), 0.042, corners=3)
    # Scuffed lip inside the cab, where the helmet rubs the paint.
    p.hose("iron", [(0.19 * cos(a), -0.148, 2.706 + 0.186 * sin(a)) for a in np.linspace(-0.64, pi + 0.64, 17)], 0.045, 12, 26)
    p.hose("steel", [(0.19 * cos(a), -0.104, 2.706 + 0.186 * sin(a)) for a in np.linspace(0.35, pi + 0.18, 18)], 0.006, 8, 24)
    p.hose(
        "blue",
        [(-0.48, 0.313, 2.349), (-0.25, 0.403, 2.267), (0, 0.427, 2.246), (0.25, 0.403, 2.267), (0.48, 0.313, 2.349)],
        0.025,
        10,
        20,
    )
    for side in [-1, 1]:
        p.rod("blue", (side * 0.184, -0.134, 2.66), (side * 0.174, -0.13, 2.421), 0.044, 12)
        p.rod("steel", (side * 0.185, -0.105, 2.636), (side * 0.185, -0.077, 2.636), 0.029, 20)
        p.nut((side * 0.185, -0.077, 2.636), Y, 0.021, "iron")
        p.box("ink", (side * 0.185, -0.065, 2.636), (0.023, 0.005, 0.004), 0.001, rot(Y, 0.34 * side))
    for s, side in [(1, "_r"), (-1, "_l")]:
        p.bone("chest")
        p.box("blue", (s * 0.404, -0.48, 2.486), (0.328, 0.633, 1.018), 0.056, corners=2)
        p.box("blue", (s * 0.557, -0.501, 2.431), (0.07, 0.44, 0.665), 0.032)
        for i in range(5):
            p.box("steel", (s * 0.606, -0.5, 2.24 + 0.089 * i), (0.054, 0.347, 0.04), 0.009, rot(Y, 0.3 * s))
        p.box("iron", (s * 0.674, -0.081, 2.732), (0.36, 0.431, 0.421), 0.051)
        at = V((s * 0.34, -0.617, 2.993))
        d = V((s * 0.112, -0.109, 1))
        p.lathe(
            "iron",
            [
                (0, 0.071),
                (0.045, 0.083, 0.65),
                (0.249, 0.083),
                (0.31, 0.059),
                (0.497, 0.059, 0.83),
                (0.497, 0.043),
                (0.331, 0.043),
            ],
            at,
            18,
            d,
        )
        p.lathe("soot", [(0.319, 0), (0.328, 0.053)], at, 14, d)
        p.lathe("copper", [(0.192, 0.082), (0.195, 0.091, 0.43), (0.235, 0.091, 0.52), (0.24, 0.081)], at, 16, d)
        pts = [
            (s * x, y, z)
            for x, y, z in [
                (0.442, 0.245, 1.947),
                (0.487, 0.321, 2.272),
                (0.491, 0.33, 2.547),
                (0.44, 0.234, 2.87),
                (0.379, 0.045, 3.071),
                (0.356, -0.389, 3.017),
            ]
        ]
        p.hose("yellow", pts, 0.046, 12, 24)
        p.hose("blue", [(s * 0.532, -0.265, 2.892), (s * 0.465, 0.125, 2.794), (s * 0.44, 0.272, 2.505)], 0.032, 9, 10)
        for z, y in [(2.263, 0.32), (2.557, 0.325)]:
            p.rod("steel", (s * 0.484, y, z - 0.036), (s * 0.484, y, z + 0.036), 0.057)
        # Side ribs tuck into the leather at the small of his back. Keep his face clear.
        for j in range(3):
            p.hose(
                "steel",
                [
                    (s * 0.354, -0.245, 2.20 + j * 0.096),
                    (s * 0.264, -0.036, 2.265 + j * 0.116),
                    (s * 0.224, 0.092, 2.20 + j * 0.115),
                    (s * 0.155, 0.127, 2.19 + j * 0.101),
                ],
                0.019,
                8,
                9,
            )
        at = V((s * 0.27, 0.141, 3.182))
        p.lathe("ink", [(-0.111, 0.03), (-0.06, 0.084, 0.5), (0.046, 0.092, 0.9), (0.069, 0.075), (0.036, 0.069)], at, 18, Y)
        p.lathe("lamp" if s > 0 else "glass", [(0.033, 0.076), (0.051, 0.051), (0.063, 0)], at, 18, Y)
        for j in range(2):
            p.hose(
                "rubber" if j else "wine",
                [
                    (s * 0.17, -0.64, 2.049),
                    (s * (0.45 + 0.067 * j), -0.839, 2.17 + 0.21 * j),
                    (s * (0.589 + 0.044 * j), -0.615, 2.65 + 0.12 * j),
                    (s * 0.689, -0.215, 2.753),
                ],
                0.031 - j * 0.006,
                9,
                20,
            )
        p.bone(("hips", "chest", (0, 0, 1.52), (0, 0, 1.95)))
        p.hose("rubber", [(s * 0.272, 0.155, 1.518), (s * 0.408, 0.123, 1.778), (s * 0.384, 0.269, 1.964)], 0.042, 9, 11)
        for j in range(2):
            p.hose(
                "wine",
                [(s * 0.193, -0.129, 1.445), (s * (0.406 + j * 0.053), -0.243, 1.689), (s * 0.469, -0.562, 2.032)],
                0.028,
                7,
                12,
            )
        pauldrons(s, side)
    # A field repair. Cold black hose, red oxide clamps and a spare feed loop over the shoulder.
    p.bone("chest")
    for i in range(3):
        p.hose(
            "wine" if i == 0 else "rubber",
            [
                (-0.5 - i * 0.033, -0.603, 2.086),
                (-0.499 - i * 0.036, -0.826, 2.456),
                (-0.586 - i * 0.041, -0.703, 2.836),
                (-0.638 - i * 0.046, -0.436, 3.031),
                (-0.503 - i * 0.049, -0.093, 2.941),
            ],
            0.031 + i * 0.0018,
            10,
            23,
        )
    for z in [2.318, 2.649]:
        p.box("ochre", (-0.539, -0.807, z), (0.206, 0.098, 0.063), 0.014, rot(Y, -0.133))
        for x in [-0.607, -0.47]:
            p.nut((x, -0.862, z), -Y, 0.019)
    p.box("blue", (0.464, -0.823, 2.47), (0.161, 0.094, 0.62), 0.024)
    for j in range(5):
        p.box("steel", (0.464, -0.881, 2.273 + j * 0.104), (0.136, 0.055, 0.038), 0.008, rot(X, 0.35))
    # The split down the pack was welded and plated over.
    p.box("ochre", (0.023, -0.762, 2.955), (0.452, 0.074, 0.156), 0.017, rot(Y, -0.086))
    for j in range(5):
        x = -0.13 + j * 0.081
        p.nut((x, -0.806, 2.946 + x * 0.086), -Y, 0.025)
    # Reinforcement at the cracked side of the frame. One pad is still on the old primer.
    for j in range(3):
        a = V((-0.49, 0.326, 2.357 + j * 0.044))
        p.rod("wine", a - Z * 0.018, a + Z * 0.015, 0.053, 16)
    p.hose(
        "wine",
        [
            (-0.486, 0.307, 2.46),
            (-0.454, 0.298, 2.759),
            (-0.408, 0.18, 2.972),
            (-0.45, -0.137, 3.093),
            (-0.526, -0.374, 3.047),
        ],
        0.029,
        9,
        18,
    )
    for y in [-0.01, -0.095]:
        p.rod("copper", (-0.42, y, 3.075), (-0.42, y - 0.035, 3.075), 0.06, 14)
    lids()
