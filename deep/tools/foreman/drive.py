"""Drive train. All lengths and pivot centres from creatures_b/foreman.py."""

from itertools import pairwise

from works import V, X, Y, Z, align, arc, cos, np, p, pi, rot, sin, tau


def jack(a, b, r, first, last=None, trim="ink", n=12):
    # Two pins. Linear blend between their moving frames maintains a continuous chrome stroke.
    a, b = V(a), V(b)
    d = b - a
    L = d.length
    for mat, rows in (
        (trim, [(0, 0.78), (0.025, 1, 1), (0.47, 1, 0.25), (0.50, 0.85, 1)]),
        ("rubber", [(0.43, 1.04), (0.46, 1.14), (0.49, 1.1), (0.50, 0.93), (0.53, 1.1), (0.56, 1.05), (0.57, 0.60)]),
        ("chrome", [(0.53, 0.56), (0.95, 0.56)]),
        ("steel", [(0.89, 0.72), (0.91, 0.88, 1), (0.97, 0.88, 0.55), (1, 0.54), (1, 0)]),
    ):
        p.bone((first, last, tuple(a), tuple(b)) if last else first)
        p.lathe(mat, [(u * L, t * r, *w) for u, t, *w in rows], a, n, d)


def shaft(o, d, r, w, mat="blue", n=16):
    p.rod(mat, o - d * w, o + d * w, r, n)
    end = o + d * w
    p.lathe("steel", [(0, r * 0.85), (0.013, r * 0.77, 1), (0.013, r * 0.45)], end, n, d)
    p.nut(end + d * 0.012, d, r * 0.4)


def legs(s, side):
    h, k, a = V((s * 0.40, 0, 1.50)), V((s * 0.48, 0.20, 0.88)), V((s * 0.48, -0.06, 0.25))
    out = X * s
    T, S, F = [b + side for b in ("thigh", "shin", "foot")]
    p.bone(T)
    shaft(h, out, 0.145, 0.18)
    R = rot(X, 0.31) @ rot(Y, -s * 0.12)
    mid = (h + k) * 0.5
    p.box("ink", mid, (0.31, 0.32, 0.59), 0.038, R)
    p.box(
        "ochre",
        mid + Y * 0.156 + Z * 0.04,
        (0.438, 0.108, 0.535),
        0.036,
        R,
        lambda q: V((q.x * (1 + 0.42 * q.z), q.y - 0.87 * q.x**2, q.z)),
        2,
    )
    p.box("blue", mid + Y * 0.21 + Z * 0.055, (0.265, 0.046, 0.36), 0.021, R)
    # A pale replacement strike plate on one thigh. Stamped nine in the shoe.
    Rn = R @ rot(X, pi / 2)
    plate = mid + Y * 0.249 + Z * 0.058
    p.box("ochre" if s < 0 else "yellow", plate, (0.201, 0.222, 0.024), 0.01, Rn, corners=2)
    nine = [
        (-0.031, 0.006),
        (-0.017, -0.004),
        (0.025, -0.004),
        (0.042, 0.018),
        (0.042, 0.052),
        (0.022, 0.073),
        (-0.015, 0.073),
        (-0.035, 0.056),
        (-0.035, 0.008),
        (0.012, -0.071),
    ]
    for start, end in pairwise(nine):
        p.rod("ink", plate + Rn @ V((*start, -0.013)), plate + Rn @ V((*end, -0.013)), 0.011, 6, 0.001)
    for j in [-1, 1]:
        p.nut(mid + Y * 0.235 + Z * 0.055 + R @ V((j * 0.095, 0, 0.135)), Y, 0.019)
    jack(h + out * 0.175 - Y * 0.025, k + out * 0.168 + Y * 0.026, 0.063, T, S, "blue")
    jack(h - Y * 0.144, k - Y * 0.134 - Z * 0.055, 0.059, T, S)
    p.bone(S)
    shaft(k, out, 0.153, 0.205, "iron")
    p.box("yellow", k + Y * 0.141, (0.34, 0.108, 0.265), 0.045, rot(X, -0.21), corners=2)
    p.box("ink", k + Y * 0.196, (0.21, 0.019, 0.052), 0.008, rot(X, -0.21))
    R = rot(X, -0.39)
    mid = (k + a) * 0.5
    p.box("steel", mid, (0.251, 0.266, 0.62), 0.046, R)
    p.box(
        "ochre",
        mid + Y * 0.146 - Z * 0.05,
        (0.265, 0.099, 0.51),
        0.023,
        R,
        lambda q: V((q.x * (1 + 0.5 * q.z), q.y - q.x * q.x, q.z)),
    )
    for sign in [-1, 1]:
        v = out * 0.155 * sign
        jack(k + v - Z * 0.064, a + v + Y * 0.071, 0.05, S, F, "blue", 10)
    p.bone(F)
    shaft(a, out, 0.11, 0.182)
    at = V((0.48 * s, 0.054, 0))
    # Two parts of the shoe bear the load across the heel and the toe.
    p.box("rubber", at + Z * 0.077, (0.421, 0.839, 0.091), 0.027, corners=2)
    for i in range(7):
        p.box("soot", at + Y * (i * 0.12 - 0.36) + Z * 0.027, (0.411, 0.082, 0.054), 0.012, rot(Z, 0.065 * (-1) ** i))
    p.box(
        "blue",
        at + Z * 0.177,
        (0.384, 0.798, 0.182),
        0.048,
        warp=lambda q: V((q.x, q.y, q.z - 0.082 * max(0, q.y * 2.5) ** 2)),
        corners=2,
    )
    p.box("ochre", at + Y * 0.241 + Z * 0.164, (0.414, 0.354, 0.147), 0.042, rot(X, -0.174), corners=3)
    p.box("steel", at + Y * 0.422 + Z * 0.108, (0.39, 0.046, 0.057), 0.011)
    for j in [-1, 1]:
        p.nut(at + Y * 0.415 + Z * 0.157 + X * 0.146 * j, Y, 0.019)
    p.box("iron", at - Y * 0.354 + Z * 0.158, (0.398, 0.114, 0.164), 0.027)


def arms(s, side):
    A, B, C = [b + side for b in ("uparm", "forearm", "hand")]
    h, e, w = V((s * 0.92, -0.06, 2.72)), V((s * 1.08, -0.14, 2.02)), V((s * 1.04, 0.34, 1.6))
    out = X * s
    p.bone(A)
    shaft(h, out, 0.175, 0.194)
    p.box("blue", (e + h) * 0.5, (0.225, 0.25, 0.686), 0.036, align(h - e))
    p.bone(B)
    shaft(e, out, 0.14, 0.18)
    jack(h - Y * 0.182, e - Y * 0.128 - Z * 0.089, 0.056, A, B)
    p.bone(B)
    d = (w - e).normalized()
    p.lathe(
        "ochre",
        [
            (0.046, 0.083),
            (0.105, 0.168, 1),
            (0.123, 0.183, 0.4),
            (0.414, 0.183, 0.5),
            (0.46, 0.145, 1),
            (0.52, 0.142),
            (0.54, 0.12),
        ],
        e,
        20,
        d,
    )
    for j in range(4):
        l = 0.18 + j * 0.052
        p.lathe("steel", [(l - 0.014, 0.18), (l, 0.20, 1), (l + 0.013, 0.2, 0.4), (l + 0.018, 0.178)], e, 16, d)
    for sign in [-1, 1]:
        v = out * 0.125 * sign + V((0, 0.106, 0.113))
        jack(e + v, w + v, 0.043, B, C, "blue", 10)
    p.bone(C)
    shaft(w, out, 0.119, 0.193)
    for j in range(2):
        v = -out * (0.114 + j * 0.043)
        p.bone((A, B, tuple(h), tuple(w)))
        p.hose(
            "rubber" if j else "wine",
            [h + v + Y * 0.11, e + v + V((0, 0.24, -0.04)), e + v + V((0, 0.24, -0.29)), w + v],
            0.03 - j * 0.006,
            8,
            13,
        )
    # Back links articulate on the old pa and pb hinges. Feed lines hang to the tool socket.
    for key, (base, knee, cap) in {
        "pa": ((0.20, -0.58, 2.92), (0.58, -0.42, 3.55), (0.50, 0.40, 2.98)),
        "pb": ((0.24, -0.72, 2.55), (0.98, -1, 3.10), (1.16, -0.44, 2.42)),
    }.items():
        q, t = key + "1" + side, key + "2" + side
        a, b, c = [V((s * x, y, z)) for x, y, z in (base, knee, cap)]
        jack(a, b, 0.069, q, trim="blue")
        p.bone(t)
        shaft(b, out, 0.083, 0.067, "ochre", 12)
        jack(b, c, 0.053, t, trim="ochre")
        p.bone(t)
        shaft(c, out, 0.052, 0.04, "iron", 10)
        p.rod("copper", b.lerp(c, 0.144), b.lerp(c, 0.181), 0.064, 14)
        p.rod("steel", b.lerp(c, 0.409), b.lerp(c, 0.436), 0.059, 14)
        p.hose("rubber", [b, c * 0.48 + b * 0.52 + out * 0.065 - Z * 0.084, c], 0.021, 7, 9)
        if key == "pb":
            p.bone((t, B, tuple(c), tuple(w)))
            p.hose(
                "rubber",
                [c, c - Y * 0.045 - Z * 0.246, e + out * 0.139 - Y * 0.196 - Z * 0.138, w + out * 0.131 - Y * 0.09],
                0.031,
                9,
                14,
            )


def drum():
    c, w = V((1.02, 0.84, 1.26)), V((1.04, 0.34, 1.6))
    p.bone("hand_r")
    p.box("ink", w, (0.42, 0.18, 0.22), 0.024)
    for s in [-1, 1]:
        d = X * s
        p.box(
            "ochre",
            (c + w) * 0.5 + d * 0.213,
            (0.063, 0.214, 0.78),
            0.022,
            rot(X, 0.973),
            lambda q: V((q.x, q.y * (0.87 + 2 * q.z**2), q.z)),
        )
        mid = (c + w) * 0.5 + d * 0.249
        R = rot(X, 0.973)
        p.box("blue", mid, (0.024, 0.127, 0.53), 0.011, R)
        p.box("yellow", mid, (0.029, 0.072, 0.44), 0.012, R)
        for j in [-1, 1]:
            p.nut(mid + d * 0.02 + R @ (Z * j * 0.192), d, 0.022)
        p.rod("iron", c + d * 0.152, c + d * 0.266, 0.125, 20)
        p.nut(c + d * 0.266, d, 0.071, "steel")
    for mat, x in [("blue", 0.225), ("ochre", 0.234)]:
        # Reinforced rolled deflector. An open arc leaves a view of all three rows.
        path = (
            [(-x, 0.606), (-x, 0.644), (x, 0.644), (x, 0.606)]
            if mat == "blue"
            else [(-x, 0.635), (-x, 0.658), (-x + 0.023, 0.658), (-x + 0.023, 0.639)]
        )
        p.grid(
            mat,
            path,
            np.linspace(2.025, 3.11, 22),
            lambda k, a: c + V((k[0], k[1] * cos(a), k[1] * sin(a))),
            False,
            wear=lambda k, a: 0.48,
        )
    p.bone("cutter")
    p.lathe(
        "iron",
        [
            (-0.172, 0.081),
            (-0.172, 0.303, 0.7),
            (-0.14, 0.38, 1),
            (-0.13, 0.404, 0.4),
            (0.13, 0.404, 0.55),
            (0.14, 0.38, 1),
            (0.172, 0.303),
            (0.172, 0.081),
        ],
        c,
        36,
        X,
    )
    for s in [-1, 1]:
        p.lathe("steel", [(0.145, 0.362), (0.17, 0.34, 1), (0.18, 0.325, 0.64), (0.18, 0.302), (0.168, 0.292)], c, 28, X * s)
        for a in arc(8):
            p.nut(c + V((s * 0.172, 0.248 * cos(a), 0.248 * sin(a))), X * s, 0.027)
    for j in [-1, 0, 1]:
        for a in arc(9):
            a += j * tau / 27
            n = V((0, cos(a), sin(a)))
            d = (n + V((0.19 * j, -0.48 * sin(a), 0.48 * cos(a)))).normalized()
            base = c + X * (j * 0.099) + n * 0.392
            p.lathe("steel", [(0, 0.053), (0.041, 0.056, 0.6), (0.068, 0.048, 1), (0.068, 0.029)], base, 8, d)
            p.lathe(
                "silver", [(0.06, 0.029), (0.095, 0.032, 0.6), (0.11, 0.028, 0.8), (0.178, 0.014), (0.19, 0.005)], base, 8, d
            )
            p.lathe("ink", [(0.065, 0.041), (0.075, 0.041), (0.08, 0.03)], base, 8, d)


def clamp():
    p.bone("hand_l")
    p.box("blue", (-1.03, 0.475, 1.477), (0.337, 0.34, 0.282), 0.051)
    for up in [1, -1]:
        o = V((-1.03, 0.58 if up > 0 else 0.55, 1.50 if up > 0 else 1.34))
        p.bone("claw_a" if up > 0 else "claw_b")
        shaft(o, X, 0.083, 0.204, "steel")
        R = rot(X, -0.07 if up > 0 else -0.455)
        for offset in [-0.125, 0.125] if up > 0 else [0]:
            width = 0.052 if up > 0 else 0.079
            path = [
                (-0.065, 0, 0.056),
                (0, 0, 0.116),
                (0.21, 0.012, 0.137),
                (0.418, 0.104, 0.118),
                (0.534, 0.061, 0.122),
                (0.637, -0.037, 0.114),
                (0.7, -0.191, 0.072),
                (0.704, -0.365, 0.007),
            ]

            def jaw(t, a, o=o, offset=offset, R=R, width=width, up=up):
                y, z, r = t
                return o + X * offset + R @ V((a[0] * width, y, up * (z + a[1] * r)))

            cross = [(-1, -0.76), (-0.75, -1), (0.75, -1), (1, -0.76), (1, 0.76), (0.75, 1), (-0.75, 1), (-1, 0.76)]
            p.grid("soot", path, cross, jaw, flip=up < 0, wear=lambda t, a: 0.75 if a[1] < 0 else 0.22)
            for s in [-1, 1]:
                p.grid(
                    "ochre",
                    path[:-1],
                    [(s * 0.93, -0.57), (s * 1.09, -0.48), (s * 1.09, 0.77), (s * 0.94, 0.92)],
                    jaw,
                    False,
                    flip=up * s < 0,
                    wear=lambda t, a: 0.62 if a[1] > 0.7 else 0.15,
                )
                for t in [path[2], path[4]]:
                    p.nut(jaw(t, (s * 1.09, 0.12)), s * X, 0.024)
            for j in range(4):
                pt = o + X * offset + R @ V((0, 0.23 + 0.09 * j, up * (-0.099 + 0.017 * j)))
                p.lathe("steel", [(0, 0.042), (0.057, 0.028), (0.092, 0.007)], pt, 7, R @ V((0, 0.25, -up)))
