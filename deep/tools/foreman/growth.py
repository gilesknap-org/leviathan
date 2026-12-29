"""The seat has grown its own harness. Tendons leave it in pairs and wind onto the rails."""

from works import V, Y, Z, align, cos, np, p, pi, sin, tau


def bladder(at, d, r, seed):
    # Seat the bladder under the original lip. The faint creases continue under the vessels.
    R = align(d)

    # The four open cores carry deep convolutions. The little heart under
    # the harness keeps its gentler folds and its existing glow.
    def ridge(t, a):
        x, y = cos(t) * cos(a + seed), cos(t) * sin(a + seed)
        channel = sin(7 * y + 2.2 * sin(3.35 * x + seed) + 0.74 * cos(5.8 * x + 4.3 * y))
        fork = sin(6.6 * x - 3.7 * y + 1.8 * sin(4.7 * y - seed))
        gap = min(channel, 0.43 + fork + 0.45 * y)
        return 0.04 + 0.96 * min(1, max(0, (gap + 0.95) / 1.1)) ** 0.79

    def pos(t, a):
        w = cos(t)
        fold = 0.032 * sin(5 * a + seed + t * 1.9) + 0.026 * cos(3 * a - t * 3.4) + 0.014 * cos(9 * a + 2.1 * t)
        height = (0.56 + 0.095 * sin(3 * a + seed + 4 * t) * w + 0.061 * cos(6 * a - 2 * t) * w) * sin(t)
        if r > 0.1 and t > 0:
            height -= 0.265 * (1 - ridge(t, a)) * sin(t) ** 1.38
        return at + R @ V((w * cos(a), w * sin(a), height)) * r * (0.977 + fold * w)

    rows = np.r_[[-1.55, -0.95, -0.38], np.linspace(0, 1.57, 11)] if r > 0.1 else np.linspace(-1.55, 1.57, 14)
    angles = np.arange(28) * tau / 28
    p.grid("honey", rows, angles, pos, flip=True)
    if r > 0.1:
        p.charts[-1]["ridge"] = np.array([[ridge(t, a) for a in np.r_[angles, tau]] for t in rows])
    # Asymmetrical, tapering vessels with a fork nearer the pole.
    for j in range(6):

        def branch(q, delta=0, j=j):
            a = seed + 1.036 * j + 0.32 * sin(j * 7.31 + seed) + 0.21 * sin(q * 5 + j * 5) + 0.66 * q * cos(j * 3.73) + delta
            return pos(0.05 + q * (1.19 + 0.29 * sin(seed + j * 11)), a)

        p.pipe(
            "vein" if j % 3 else "cord",
            [branch(t) for t in np.linspace(0, 1, 11)],
            list(r * np.linspace(0.069, 0.009, 11)),
            6,
        )
        if j % 2 == 0:
            p.pipe(
                "vein",
                [branch(0.41 + t * 0.42, 0.54 * t * cos(j * 3.73)) for t in np.linspace(0, 1, 6)],
                list(r * np.linspace(0.029, 0.006, 6)),
                5,
            )
    loop = []
    radii = []
    for a in np.arange(37) * tau / 37:
        dist = 0.974 + 0.06 * sin(4 * a + seed)
        loop.append(at + R @ V((cos(a) * dist, sin(a) * dist, 0.042 + 0.082 * sin(a * 3))) * r)
        radii.append(r * (0.111 + 0.037 * sin(a * 5) + 0.013 * cos(a * 11)))
    p.pipe("cord", loop, radii, 7, True)


def tether():
    p.bone("miner", density=2.0)
    bladder(V((0.001, 0.147, 2.336)), Y, 0.076, 3.2)
    for s in [-1, 1]:
        # A torn collar in the seat cushion. One cable passes behind his head, its
        # smaller return runs over the collarbone and under the opposite buckle.
        def tendon(points, r, mat="cord", steps=15, n=8, s=s):
            # Pinch into the upholstery and separate into flat fibres where taut.
            raw = [V((x * s, y, z)) for x, y, z in points]
            steps += 1 if r > 0.022 else 0
            for k in [0, -1]:
                if raw[k].y < -0.08:
                    raw[k].x *= 0.73
                    raw[k].y = -0.38
            radii = [
                r * (0.91 + 0.22 * cos(3 * pi * t + s) + 0.12 * sin(22 * t + s) + 0.11 * cos(37 * t)) * (1 - 0.6 * t)
                for t in np.linspace(0, 1, steps)
            ]
            radii[0] *= 0.48
            radii[-1] *= 0.13
            p.hose(mat, raw, radii, n, steps)
            part = p.charts[-1]
            grid = part["grid"][:, :-1]
            points = np.array(p.points[grid[0, 0] : grid[-1, -1] + 1]).reshape(steps, n, 3)
            center = points.mean(1, keepdims=True)
            rel = points - center
            for j, row in enumerate(grid):
                for k, ix in enumerate(row):
                    q = rel[j, k].copy()
                    q[1] *= 0.64 + 0.21 * sin(j * 0.75)
                    p.points[ix] = tuple(center[j, 0] + q * (1 + 0.121 * sin(k * 3 + j * 0.63) + 0.12 * cos(k * 5 - j * 0.6)))
            if r > 0.024:
                p.pipe(
                    "dry" if s < 0 else "vein",
                    [V(tuple(center[j, 0] + rel[j, 2] * 0.95)) for j in range(steps)],
                    [q * 0.16 for q in radii],
                    5,
                )

        # A single scalloped remnant, under tension between the seat and ear.
        def web(t, u, s=s):
            a = V((0.117 * s, -0.035, 2.703)).lerp(V((0.161 * s, 0.028, 2.511)), t)
            b = V((0.289 * s, -0.06, 2.645 + 0.032 * s)).lerp(V((0.243 * s, -0.118, 2.402)), t)
            pull = sin(pi * u)
            return (
                a.lerp(b, u)
                + Y * (0.004 * sin(24 * t + u * 3) + 0.029 * pull)
                + Z * ((0.147 * t - 0.088) * pull + 0.003 * sin(16 * u + t * 5))
            )

        p.grid("web", np.linspace(0, 1, 16), np.linspace(0, 1, 13), web, wrap=False, flip=s > 0)
        chart = p.charts[-1]
        # Trim the tear on the actual triangle edges, preserving the rest of the chart.
        ii, jj = np.divmod(chart["tri"], 13)
        v, u = ii.mean(1), jj.mean(1)
        tear = ((u - 4.7 - s) ** 2 + ((v - 6.2) / 1.6) ** 2 < 1.85) | ((u - 8.7) ** 2 + ((v - 10.5 - s) / 1.7) ** 2 < 0.87)
        chart["tri"] = chart["tri"][~tear]
        for row in (0, 1):
            p.pipe(
                "vein",
                [web(row, u) for u in np.linspace(0, 1, 10)],
                [0.002 + 0.008 * abs(2 * u - 1) ** 2 for u in np.linspace(0, 1, 10)],
                5,
            )
        tendon(
            [(0.083, 0.039, 2.681), (0.119, 0.048, 2.683), (0.155, 0.024, 2.642), (0.154, 0.075, 2.535), (0.165, 0.076, 2.47)],
            0.013,
            "vein",
        )
        tendon(
            [(0.166, -0.15, 2.638), (0.212, 0.002, 2.638), (0.18, 0.027, 2.544), (0.154, 0.131, 2.45), (0.127, 0.133, 2.42)],
            0.014,
            "dry",
        )

        tendon(
            [
                (0.30, -0.17, 2.40),
                (0.235, -0.044, 2.57),
                (0.152, 0.016, 2.55),
                (0.156, 0.116, 2.479),
                (0.091, 0.17, 2.405),
                (0.035, 0.184, 2.372),
                (-0.086, 0.146, 2.29),
            ],
            0.046 if s < 0 else 0.035,
        )
        tendon(
            [
                (0.272, -0.17, 2.53),
                (0.206, -0.063, 2.564),
                (0.145, 0.014, 2.532),
                (0.106, 0.137, 2.446),
                (0.057, 0.16, 2.425),
                (0.021, 0.182, 2.38),
            ],
            0.011,
            "sinew",
        )
        tendon(
            [
                (0.08, 0.078, 2.23),
                (0.163, 0.135, 2.31),
                (0.207, 0.133, 2.407),
                (0.288, 0.063, 2.40),
                (0.25, -0.061, 2.49),
                (0.31, -0.158, 2.686),
            ],
            0.028,
        )
        tendon(
            [
                (0.21, -0.11, 2.31),
                (0.282, 0.008, 2.385),
                (0.321, 0.108, 2.31),
                (0.27, 0.199, 2.303),
                (0.235, 0.244, 2.264),
                (0.238, 0.284, 2.236),
                (0.284, 0.356, 2.247),
            ],
            0.018,
            "dry",
        )
        tendon(
            [
                (0.38, 0.264, 2.269),
                (0.304, 0.181, 2.322),
                (0.232, 0.102, 2.369),
                (0.19, 0.076, 2.473),
                (0.179, -0.004, 2.592),
                (0.302, -0.16, 2.76),
            ],
            0.012,
            "vein",
        )
        tendon(
            [
                (0.16, -0.18, 2.809),
                (0.182, -0.06, 2.694),
                (0.219, 0.01, 2.641),
                (0.217, 0.008, 2.57),
                (0.15, 0.075, 2.50),
                (0.124, 0.128, 2.397),
            ],
            0.015,
            "cord",
        )
        tendon(
            [(0.092, -0.137, 2.598), (0.12, -0.04, 2.7), (0.15, -0.049, 2.708), (0.204, 0.002, 2.632), (0.207, 0.116, 2.471)],
            0.015,
            "dry",
            13,
            6,
        )
        tendon(
            [
                (0.11, -0.2, 2.699),
                (0.191, -0.04, 2.694),
                (0.25, 0.028, 2.634),
                (0.312, 0.114, 2.616),
                (0.407, 0.202, 2.678),
                (0.483, 0.31, 2.797),
                (0.433, 0.291, 2.855),
            ],
            0.012,
            "sinew",
            12,
            6,
        )
        # Pull lines anchored through the old cradle.
        p.bone("chest", density=1.4)
        z = 0.108 if s < 0 else -0.068
        tendon(
            [
                (0.182, -0.187, 2.552),
                (0.262, 0.002, 2.61 + z),
                (0.361, 0.178, 2.508 + z),
                (0.465, 0.343, 2.64 + z),
                (0.52, 0.276, 2.727 + z),
                (0.44, -0.065, 2.824 + z),
                (0.366, -0.238, 2.754),
            ],
            0.038,
            "cord",
            21,
            10,
        )
        tendon(
            [
                (0.261, -0.09, 2.475),
                (0.358, 0.204, 2.417 + z),
                (0.476, 0.363, 2.496 + z),
                (0.55, 0.302, 2.587 + z),
                (0.487, 0.202, 2.615 + z),
                (0.385, 0.115, 2.713 + z),
                (0.27, -0.162, 2.56),
            ],
            0.019,
            "sinew",
            22,
        )
        tendon(
            [
                (0.28, 0.30, 2.206),
                (0.411, 0.317, 2.207),
                (0.51, 0.395, 2.266),
                (0.548, 0.30, 2.355),
                (0.413, 0.187, 2.395),
                (0.221, 0.104, 2.366),
            ],
            0.024,
            "cord",
            17,
        )
        tendon(
            [
                (0.268, -0.17, 2.799),
                (0.356, 0.001, 2.909),
                (0.415, 0.13, 2.912),
                (0.489, 0.229, 2.854),
                (0.45, 0.307, 2.814),
                (0.367, 0.181, 2.666),
                (0.261, 0.03, 2.632),
                (0.226, -0.178, 2.366),
            ],
            0.014,
            "dry",
            22,
            7,
        )
        tendon(
            [
                (0.407, 0.28, 2.604 + z),
                (0.314, 0.176, 2.504 + z),
                (0.193, 0.18, 2.41),
                (0.114, 0.188, 2.317),
                (0.041, 0.202, 2.292),
                (-0.068, 0.142, 2.19),
            ],
            0.012,
            "vein",
        )
        p.bone("miner", density=2.0)
