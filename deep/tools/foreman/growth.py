"""The seat has grown its own harness. Tendons leave it in pairs and wind onto the rails."""

from works import V, Y, align, cos, np, p, pi, sin, tau


def bladder(at, d, r, seed):
    # Seat the bladder under the original lip. The faint creases continue under the vessels.
    R = align(d)

    def pos(t, a):
        w = cos(t)
        fold = 0.032 * sin(5 * a + seed + t * 1.9) + 0.026 * cos(3 * a - t * 3.4) + 0.014 * cos(9 * a + 2.1 * t)
        return at + R @ V((w * cos(a), w * sin(a), 0.56 * sin(t))) * r * (0.977 + fold * w)

    p.grid("honey", np.linspace(-1.55, 1.57, 14), np.arange(28) * tau / 28, pos, flip=True)
    # Asymmetrical, tapering vessels with a fork nearer the pole.
    for j in range(6):

        def branch(q, delta=0, j=j):
            a = seed + 1.036 * j + 0.23 * sin(q * 3 + j * 5) + 0.43 * q + delta
            return pos(0.05 + q * (1.36 - 0.16 * (j % 3)), a)

        p.pipe(
            "vein" if j % 3 else "cord",
            [branch(t) for t in np.linspace(0, 1, 11)],
            list(r * np.linspace(0.069, 0.009, 11)),
            6,
        )
        if j % 2 == 0:
            p.pipe(
                "vein",
                [branch(0.41 + t * 0.42, 0.48 * t) for t in np.linspace(0, 1, 6)],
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
            radii = [
                r * (0.83 + 0.16 * cos(2.4 * pi * t + s) + 0.081 * sin(19 * t) + 0.28 * abs(t - 0.5))
                for t in np.linspace(0, 1, steps)
            ]
            p.hose(mat, [(x * s, y, z) for x, y, z in points], radii, n, steps)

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
            0.032 if s < 0 else 0.022,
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
            0.023,
            "cord",
        )
        # Pull lines anchored through the old cradle.
        p.bone("chest", density=1.4)
        z = 0.108 if s < 0 else -0.068
        tendon(
            [
                (0.182, -0.187, 2.552),
                (0.262, 0.002, 2.61 + z),
                (0.39, 0.214, 2.564 + z),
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
                (0.38, 0.242, 2.487 + z),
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
                (0.373, 0.258, 2.776),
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
