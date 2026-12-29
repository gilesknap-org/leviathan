"""One fictional operator. Work on the original CC0 head in human.py coordinates before fitting."""

from growth import tether
from works import V, X, Y, Z, bpy, np, p, pi, rot, sin


def head(cache, limit=22000):
    data = np.load(cache / "base/body.npz")
    v = data["v"].astype("f") * [-1.07, -1.07, 1.07] + [0, -0.045, 0.030]
    f = data["q"]
    f = f[np.min(v[f, 2], axis=1) > 1.521]
    ix, inv = np.unique(f, return_inverse=True)
    v = v[ix]
    x, y, z = v.T
    face = np.abs(x)

    def zone(a, b, c, r, t, h):
        return np.exp(-(((face - a) / r) ** 2) - ((y - b) / t) ** 2 - ((z - c) / h) ** 2)

    # A blunt bridge, a square jaw, one eyebrow raised, a long day under the eyes.
    x *= 1 + 0.092 * zone(0.045, 0.048, 1.624, 0.052, 0.09, 0.045)
    x += 0.003 * zone(0, 0.129, 1.679, 0.018, 0.021, 0.023)
    y += 0.0036 * zone(0.038, 0.096, 1.702, 0.026, 0.028, 0.006)
    y -= 0.0042 * zone(0.061, 0.073, 1.66, 0.023, 0.042, 0.023)
    y += 0.0051 * zone(0.036, 0.093, 1.736, 0.032, 0.03, 0.01)
    y += 0.004 * zone(0, 0.098, 1.604, 0.03, 0.03, 0.015)
    y -= 0.0027 * np.exp(
        -(((face - 0.022 - (1.677 - z) * 0.415) / 0.0036) ** 2) - ((z - 1.656) / 0.026) ** 2 - ((y - 0.098) / 0.045) ** 2
    )
    z += 0.004 * (x > 0) * zone(0.043, 0.093, 1.739, 0.027, 0.04, 0.02)
    z -= 0.003 * zone(0.033, 0.102, 1.636, 0.014, 0.02, 0.008)
    # Hooded lids and the shallow tear trough of an older man.
    z -= 0.00255 * zone(0.035, 0.095, 1.72, 0.019, 0.012, 0.006)
    y += 0.00145 * zone(0.035, 0.095, 1.72, 0.019, 0.012, 0.006)
    y -= 0.0025 * zone(0.039, 0.09, 1.695, 0.022, 0.016, 0.003)
    # A hollow below each zygoma, narrow temples and a slightly dislocated jaw.
    y -= 0.014 * zone(0.05, 0.068, 1.649, 0.021, 0.051, 0.022)
    y += 0.0052 * zone(0.05, 0.075, 1.682, 0.021, 0.04, 0.012)
    x -= np.sign(x) * (
        0.011 * zone(0.069, 0.055, 1.645, 0.018, 0.043, 0.022) + 0.007 * zone(0.077, 0.043, 1.721, 0.023, 0.041, 0.026)
    )
    # Flatten the temples, hollow the cheeks and the supranasal recess.
    x -= np.sign(x) * (
        0.007 * zone(0.071, 0.03, 1.722, 0.023, 0.06, 0.029)
        + 0.011 * zone(0.061, 0.054, 1.64, 0.024, 0.041, 0.031)
        + 0.007 * zone(0.051, 0.068, 1.61, 0.025, 0.048, 0.031)
    )
    y -= 0.011 * zone(0.042, 0.079, 1.649, 0.024, 0.049, 0.017)
    y += 0.005 * zone(0.047, 0.086, 1.686, 0.018, 0.038, 0.009)
    y += 0.004 * zone(0.035, 0.089, 1.728, 0.021, 0.038, 0.007)
    x -= 0.0034 * np.sign(x) * zone(0.009, 0.114, 1.68, 0.007, 0.019, 0.022)
    y -= 0.0046 * zone(0.01, 0.122, 1.684, 0.014, 0.024, 0.014)
    z -= 0.0032 * (x < 0) * zone(0.035, 0.095, 1.718, 0.015, 0.01, 0.005)
    jaw = np.clip((1.645 - z - 0.05 * x) / 0.018, 0, 1) * np.clip((y - 0.004) / 0.05, 0, 1) * np.clip((z - 1.541) / 0.046, 0, 1)
    stretch = jaw * np.clip((0.062 - face) / 0.036, 0, 1)
    z += 0.0075 * (1 - jaw) * zone(0, 0.107, 1.644, 0.028, 0.05, 0.008)
    z -= 0.013 * jaw + 0.028 * stretch
    x += 0.008 * stretch
    y -= 0.009 * stretch
    # Hollow behind two shrunken gum ridges, with one corner dragged down.
    h = (z - 1.618) / 0.026
    u = (x - 0.004 + 0.004 * h) / 0.0218
    gap = (abs(u) ** 2.72 + abs(h + 0.081 * u) ** 3.1) ** 0.345
    y -= 0.032 * np.clip((1.147 - gap) / 0.33, 0, 1) * np.clip((y - 0.02) / 0.064, 0, 1)
    x += np.sign(x) * 0.007 * zone(0.022, 0.093, 1.579, 0.018, 0.058, 0.017)
    z += 0.009 * zone(0.004, 0.089, 1.564, 0.026, 0.06, 0.017)
    y -= 0.003 * zone(0.004, 0.094, 1.564, 0.026, 0.06, 0.017)
    # End his neck within the open collar. Leave the coat carrying both shoulders.
    v[:, 0] *= 1 - 0.48 * np.clip((1.581 - z) / 0.055, 0, 1)
    v[:, 1] *= 1 - 0.24 * np.clip((1.58 - z) / 0.04, 0, 1)
    # Quadric reduction keeps the curvature at the lids and lips.
    m = bpy.data.meshes.new("Dunmore")
    m.from_pydata(v.tolist(), [], inv.reshape(-1, 4).tolist())
    m.update()
    ob = bpy.data.objects.new("Miner", m)
    bpy.context.collection.objects.link(ob)
    red = ob.modifiers.new("Portrait", "DECIMATE")
    red.ratio = limit / (len(f) * 2)
    bpy.context.view_layer.update()
    obj = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    low = obj.to_mesh()
    low.calc_loop_triangles()
    a = np.array([q.co[:] for q in low.vertices])
    t = np.array([q.vertices[:] for q in low.loop_triangles])
    print("Head bounds", v.min(0), v.max(0), len(t))
    # Duplicate the cylindrical seam along the nape under the hard hat.
    u = np.arctan2(a[:, 0], a[:, 1]) / (2 * pi) + 0.5
    tex = np.column_stack((u, (a[:, 2] - 1.502) / 0.36))
    inds = np.where(np.ptp(u[t], axis=1) > 0.5)[0]
    extra, inv = np.unique(t[inds], return_inverse=True)
    tex = np.vstack([tex, np.column_stack([u[extra] + (u[extra] < 0.5), tex[extra, 1]])])
    t[inds] = inv.reshape(-1, 3) + len(a)
    a = np.vstack([a, a[extra]])
    indices = np.arange(len(a)) + len(p.points)
    origin = V((0, 0.053, 0.992))
    p.points.extend((a + np.array(origin)).tolist())
    p.faces.extend(indices[t].tolist())
    p.charts.append(
        {
            "mat": "face",
            "skin": ("miner", "miner_head", (0, 0, 2.535), (0, 0, 2.601)),
            "part": "body",
            "grid": indices,
            "tri": t,
            "tex": tex,
            "local": a,
        }
    )
    p.bone("miner_head", density=4)
    # Sparse grey tips on a clipped moustache. Place each root on the high resolution lip.
    rng = np.random.default_rng(2907)
    lip = v[(abs(v[:, 0]) < 0.052) & (v[:, 1] > 0.079) & (v[:, 2] > 1.621) & (v[:, 2] < 1.665)]
    for sign in [-1, 1]:
        for i in range(83):
            x = (i + 0.18 * rng.random()) * 0.000443 + 0.0018
            z = 1.651 - 0.009 * (x / 0.038) ** 2 + rng.uniform(-0.003, 0.003)
            patch = lip[(abs(lip[:, 0] - x * sign) < 0.0015) & (abs(lip[:, 2] - z) < 0.0014)]
            if len(patch) == 0:
                continue
            root = origin + V((x * sign, max(patch[:, 1]), z))
            d = V(
                (
                    sign * (0.003 + 0.002 * sin(i * 0.48)),
                    0.0012,
                    -rng.uniform(0.006, 0.013),
                )
            )
            p.pipe(
                "brow" if rng.random() < 0.76 else "salt",
                [root - Y * 0.0004, root + d * 0.44 + Y * 0.0015, root + d],
                [0.00051, 0.00049, 0.00013],
                4,
            )
    eyes(origin)
    mouth(origin)
    p.bone("miner_head", density=4)
    for s in [-1, 1]:
        p.hose("leather", [(0.083 * s, 0.085, 2.762), (0.091 * s, 0.083, 2.721), (0.092 * s, 0.044, 2.679)], 0.008, 8, 9)
        p.rod("ink", (0.076 * s, 0.047, 2.698), (0.103 * s, 0.047, 2.698), 0.045, 14)
        p.rod("steel", (0.101 * s, 0.047, 2.698), (0.113 * s, 0.047, 2.698), 0.031, 12)
    p.bone("miner_head", density=2.4)
    for s in [-1, 1]:
        p.hose(
            "ochre",
            [(s * 0.052, -0.046, 2.778), (s * 0.053, 0.018, 2.834), (s * 0.046, 0.085, 2.832), (s * 0.037, 0.145, 2.787)],
            0.006,
            9,
            14,
        )
        p.rod("blue", (s * 0.104, 0.044, 2.703), (s * 0.114, 0.044, 2.703), 0.021, 14)
        p.nut((s * 0.114, 0.044, 2.703), X * s, 0.009, "silver")
        p.hose(
            "rubber",
            [(s * 0.113, 0.047, 2.7), (s * 0.113, 0.037, 2.74), (s * 0.106, 0.012, 2.773), (s * 0.083, 0.015, 2.792)],
            0.005,
            7,
            10,
        )
    at = V((0, 0.046, 2.745))
    R = rot(X, 0.074) @ rot(Y, -0.039)

    def dent(q):
        # The lamp escaped the crease. The adjacent brim folded down over one ear.
        a = np.exp(-(((q.x - 0.071) / 0.034) ** 2) - ((q.y - 0.054) / 0.068) ** 2)
        return q + V((-0.006 * a, -0.008 * a, -0.021 * a - 0.004 * abs(sin(q.x * 52)) * a))

    p.lathe(
        "yellow",
        [(-0.002, 0.101), (0.032, 0.101, 0.24), (0.07, 0.09), (0.088, 0.071), (0.101, 0.045), (0.104, 0)],
        at,
        26,
        scales=(1, 1.2, 1),
        turn=R,
        warp=dent,
    )
    p.lathe(
        "ochre",
        [(-0.004, 0.094), (-0.004, 0.122, 0.7), (0.003, 0.124, 1), (0.009, 0.098)],
        at,
        44,
        scales=(1, 1.21, 1),
        turn=R,
        warp=dent,
    )
    p.lathe("leather", [(0.009, 0.102), (0.031, 0.102)], at, 26, scales=(1, 1.204, 1), turn=R, warp=dent)
    p.hose(
        "ochre", [(0, -0.067, 2.776), (0, -0.017, 2.841), (0, 0.053, 2.858), (0, 0.118, 2.837), (0, 0.158, 2.79)], 0.011, 9, 14
    )
    for sign in [-1, 1]:
        p.nut((sign * 0.055, 0.143, 2.775 - 0.006 * sign), Y, 0.007, "brass", 10)
    at = V((0, 0.17, 2.792))
    p.rod("ink", at - Y * 0.027, at + Y * 0.021, 0.031, 28)
    p.lathe("silver", [(0.018, 0.031), (0.025, 0.03), (0.025, 0.022)], at, 20, Y)
    p.lathe("lamp", [(0.022, 0.021), (0.028, 0.015), (0.029, 0)], at, 26, Y)
    p.lathe("steel", [(0.021, 0.03), (0.028, 0.029), (0.028, 0.021)], at, 24, Y)
    for sign in [-1, 1]:
        p.lathe("brass", [(0, 0.05), (0.004, 0.05), (0.005, 0.043)], (0.101 * sign, 0.047, 2.698), 20, X * sign)


def pilot():
    p.bone("miner", density=2.7)
    p.lathe(
        "canvas",
        [
            (2.006, 0.134),
            (2.22, 0.158),
            (2.275, 0.146),
            (2.35, 0.18),
            (2.44, 0.205),
            (2.486, 0.19),
            (2.515, 0.142),
            (2.543, 0.078),
        ],
        (0, -0.021, 0),
        22,
        scales=(1, 0.755, 1),
        warp=lambda q: q + Y * (0.021 * sin(q.z * 6 - 0.88) + 0.007 * sin(q.x * 39 + q.z * 72)),
    )
    p.lathe("navy", [(2.478, 0.105), (2.522, 0.111), (2.549, 0.109, 0.5), (2.558, 0.097), (2.555, 0.066)], (0, 0.017, 0), 22)
    for z in [2.486, 2.543]:
        p.lathe("leather", [(z - 0.004, 0.111), (z, 0.113), (z + 0.004, 0.11)], (0, 0.017, 0), 22)
    p.box("patch", (0.018, 0.136, 2.515), (0.091, 0.019, 0.053), 0.007, rot(Y, 0.077))
    p.rod("brass", (-0.009, 0.146, 2.515), (-0.009, 0.151, 2.515), 0.011, 12)

    def seam(pos, step):
        for i in range(5):
            a = V(pos) + step * i
            p.pipe("thread", [a, a + V((0.004, 0.001, -0.002)), a + V((0.009, 0, -0.004))], 0.0014, 5)

    seam((0.039, 0.146, 2.536), -Z * 0.009)
    for s in [-1, 1]:
        p.pipe(
            "thread",
            [(-0.016, 0.146, 2.515 + s * 0.004), (-0.009, 0.153, 2.515 + s * 0.002), (-0.002, 0.146, 2.515 + s * 0.004)],
            0.0011,
            5,
        )
        p.box("leather", (s * 0.1, 0.104, 2.467), (0.065, 0.028, 0.091), 0.01, rot(Y, s * 0.183))
        p.nut((s * 0.105, 0.122, 2.476), Y, 0.009, "brass")
    for s in [-1, 1]:
        p.hose(
            "canvas",
            [(s * 0.15, -0.031, 2.458), (s * 0.218, 0.028, 2.412), (s * 0.267, 0.127, 2.279), (s * 0.303, 0.24, 2.245)],
            [0.081, 0.082, 0.076, 0.073, 0.066, 0.067, 0.059, 0.063, 0.055, 0.061, 0.051, 0.046],
            12,
            12,
        )
        p.hose("navy", [(s * 0.265, 0.128, 2.288), (s * 0.285, 0.185, 2.262), (s * 0.291, 0.209, 2.252)], 0.065, 12, 4)
        p.ball("leather", (s * 0.304, 0.292, 2.248), (0.059, 0.071, 0.044), 13, 7)
        for j in range(4):
            x = s * (0.269 + j * 0.023)
            p.hose("leather", [(x, 0.314, 2.255), (x, 0.351, 2.242), (x, 0.363, 2.201), (x, 0.344, 2.182)], 0.012, 7, 7)
        p.hose("leather", [(s * 0.269, 0.269, 2.259), (s * 0.244, 0.31, 2.244), (s * 0.253, 0.334, 2.223)], 0.016, 7, 6)
        seam((s * 0.302, 0.342, 2.266), X * 0.008)
        p.hose(
            "leather",
            [
                (s * 0.117, -0.101, 2.403),
                (s * 0.131, -0.022, 2.524),
                (s * 0.12, 0.087, 2.485),
                (s * 0.104, 0.127, 2.397),
                (s * 0.085, 0.117, 2.184),
            ],
            0.027,
            8,
            12,
        )
        p.box("brass", (s * 0.094, 0.147, 2.35), (0.064, 0.015, 0.062), 0.005)
        p.box("ink", (s * 0.094, 0.155, 2.35), (0.045, 0.012, 0.043), 0.004)
        p.box("yellow", (s * 0.109, 0.149, 2.419), (0.046, 0.009, 0.025), 0.004)
        p.rod("steel", (s * 0.294, 0.278, 2.041), (s * 0.302, 0.338, 2.231), 0.016, 8)
    tether()
    p.box("ink", (0, 0.127, 2.322), (0.018, 0.011, 0.321), 0.004)
    p.box("brass", (0, 0.136, 2.455), (0.018, 0.008, 0.039), 0.003)


def eyes(origin):
    # Frosted cornea, tarnished limbal ring. Amber vesicles have taken the other socket.
    eye = origin + V((-0.0353, 0.0844, 1.714))
    p.ball("white", eye, (0.0127,) * 3, 20, 10)
    for c, r, d in [
        ("limbal", 0.0066, 0.01167),
        ("iris", 0.00584, 0.0122),
        ("white", 0.00449, 0.01281),
    ]:
        p.ball(c, eye + V((0.0007, d, -0.00141)), (r, 0.00079, r), 16, 5)
    p.ball("catch", eye + V((0.00228, 0.01387, 0.0007)), (0.00097, 0.00045, 0.00084), 9, 4)
    socket = origin + V((0.035, 0.0938, 1.712))
    p.ball("vein", socket, (0.018, 0.0077, 0.0104), 18, 8, rot(Y, 0.13))
    for i, (x, z, r) in enumerate(
        [
            (-5, 2, 6.7),
            (5.2, 2.8, 4.36),
            (3, -5, 3.85),
            (11, -1, 2.73),
            (-6, -5, 2.4),
            (-11, 6, 2.3),
        ]
    ):
        at = socket + V((x, 6.1 - 0.31 * abs(x), z)) * 0.001
        p.ball("wisp", at, (r * 0.001, r * 0.00086, r * 0.00106), 13 if i == 0 else 9, 6)
        if i < 3:
            p.ball(
                "catch",
                at + V((0.001, r * 0.00084, 0.0014)),
                (0.00094, 0.00042, 0.00087),
                7,
                4,
            )
    for i in [0, 1, 2]:
        p.hose(
            "vein" if i else "cord",
            [
                socket + V((0.01 - 0.006 * i, 0.003, -0.003)),
                origin + V((0.049 - i * 0.006, 0.094, 1.703)),
                origin + V((0.051 - i * 0.009, 0.089, 1.693)),
                origin + V((0.054 - i * 0.011, 0.083, 1.68)),
            ],
            list(np.linspace(0.0024, 0.00007, 8)),
            6,
            8,
        )


def mouth(origin):
    # The mandible trails the nod. The heavy upper teeth are still fixed to the skull.
    lag = ("miner", "miner_head", (0, 0, 2.43), (0, 0, 2.608))
    p.bone("miner_head", density=4.5)
    p.ball("throat", origin + V((0.004, 0.081, 1.618)), (0.024, 0.009, 0.028), 18, 11, rot(Y, 0.154))
    p.hose(
        "vein",
        [origin + V((-0.012, 0.103, 1.639)), origin + V((-0.010, 0.094, 1.621)), origin + V((-0.006, 0.093, 1.594))],
        0.00085,
        6,
        8,
    )
    for top in [True, False]:
        if not top:
            p.bone(lag, density=4.1)
            p.ball("tongue", origin + V((0.009, 0.089, 1.600)), (0.013, 0.0068, 0.0068), 12, 7, rot(Y, 0.22))
        for j in range(6):
            if (top and j == 1) or (not top and j == 4):
                continue
            f = (j - 2.5) / 3
            w = (0.0037 if top else 0.0031) * (1 - 0.22 * abs(f))
            h = (0.0126 if top else 0.0116) - 0.0034 * abs(f) + 0.0021 * sin(j * 2.73 + int(top))
            x = 0.019 * f + 0.0008 if top else 0.0167 * f + 0.0076
            y = (0.11 if top else 0.104) - 0.009 * f * f
            z = (1.644 - 0.004 * f * f if top else 1.593 + 0.003 * f * f) - 0.0016 * f
            R = rot(Z, -0.5 * f) @ rot(Y, 0.117 * sin(4 * j) - 0.141 * f) @ rot(X, pi if top else 0)
            p.lathe(
                "ivory",
                [(-0.002, w * 0.64), (0, w * 0.93), (0.57 * h, w), (0.88 * h, w * 0.89), (h, w * 0.68), (h, 0.0001)],
                origin + V((x, y, z)),
                9,
                scales=(1, 0.82, 1),
                turn=R,
            )
