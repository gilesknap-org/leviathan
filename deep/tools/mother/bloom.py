"""Pigment under a cloudy membrane. No alpha layers inside the brood sacs."""

import pickle
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "foreman"))
from coat import layout, mix, sm
from skin import write

palette = {
    "palate": ("642031", 0.485),
    "needle": ("e5c299", 0.35),
    "flex": ("851529", 0.23),
    "gullet": ("8c2424", 0.22),
    "pulp": ("731c29", 0.24),
    "veil": ("bb5d3b", 0.32),
    "film": ("793033", 0.37),
    "hide": ("ab8970", 0.62),
    "mist": ("c0c0a4", 0.32),
    "bone": ("c8a579", 0.71),
    "tooth": ("ecc690", 0.35),
    "scale": ("311e2a", 0.43),
    "pad": ("d99067", 0.25),
    "resin": ("a74d24", 0.27),
    "scar": ("c49470", 0.68),
    "obsidian": ("20172a", 0.24),
    "plate": ("362033", 0.46),
    "ridge": ("542632", 0.46),
    "edge": ("946050", 0.39),
    "spur": ("3d2736", 0.38),
    "black": ("271e2b", 0.33),
    "tar": ("180e1a", 0.48),
    "horn": ("c6986f", 0.43),
    "tip": ("e0c39c", 0.32),
    "sinew": ("96454a", 0.42),
    "web": ("773349", 0.49),
    "gut": ("793140", 0.29),
    "silk": ("b58170", 0.42),
    "yolk": ("a44821", 0.28),
    "womb": ("a54824", 0.34),
    "brood": ("893629", 0.36),
    "clot": ("642338", 0.3),
    "gum": ("9c494c", 0.28),
    "crop": ("b25e45", 0.34),
    "cloth": ("433036", 0.93),
    "stitch": ("b89d79", 0.77),
    "moss": ("746653", 0.84),
}


def coat(cache, N):
    with open(cache / "assembly.bin", "rb") as stream:
        v, n, dark, charts = pickle.load(stream)
    pad = N // 512
    layout(charts, v, n, dark, N, pad)
    images = {k: np.zeros((N, N, 3), "u1") for k in ("albedo", "normal", "orm", "emit")}
    images["normal"][:] = (128, 128, 255)
    rng = np.random.default_rng(53041)

    def field(sz):
        return (
            np.asarray(
                Image.fromarray(rng.integers(0, 256, (sz, sz), dtype="u1")).resize((N, N), Image.Resampling.BICUBIC), dtype="f"
            )
            / 255
            - 0.5
        )

    grain = field(N)
    freckle = field(N // 4) * 0.6 + field(N // 9) * 0.4
    salt = field(N // 21) * 0.5 + field(N // 47) * 0.45 + field(N // 12) * 0.3
    for c in charts:
        x, y, w, h = c["rect"]
        c["uv"] = (c["tex"] * [w - 1, h - 1] + [x + pad + 0.5, y + pad + 0.5]) / N
        rect = np.s_[y + pad : y + pad + h, x + pad : x + pad + w]
        u, t = np.meshgrid(np.linspace(0, 1, w, dtype="f"), np.linspace(0, 1, h, dtype="f"))
        U = np.interp(u[0], c["u"], np.arange(len(c["u"])))
        T = np.interp(t[:, 0], c["v"], np.arange(len(c["v"])))[:, None]

        def interp(a, U=U, T=T):
            i, j = np.minimum(U.astype(int), a.shape[1] - 2), np.minimum(T.astype(int), a.shape[0] - 2)
            return (
                (a[j, i] * (1 - U + i) + a[j, i + 1] * (U - i)) * (1 - T + j)
                + (a[j + 1, i] * (1 - U + i) + a[j + 1, i + 1] * (U - i)) * (T - j)
            ).astype("f")

        A = interp(c["ao"])
        E = interp(c["wear"])
        m = c["mat"]
        hexcolor, r = palette[m]
        tint = np.array(list(bytes.fromhex(hexcolor)), dtype="f")
        g, f, s = grain[rect], freckle[rect], salt[rect]
        # growth lines follow longitudinal curvature rather than atlas axes
        b = np.cos(44 * u + 1.5 * np.sin(10 * t) + 1.7 * s + 0.45 * f)
        a = np.sin(15 * t + 2.2 * np.sin(u * 12) + 1.55 * s)
        q = sm(0.17, 0.44, f * 0.72 + s + 0.21 * g)
        base = tint * (1 + 0.33 * s + 0.25 * f + 0.092 * g + 0.092 * a + 0.09 * b)[..., None]
        relief = 0.40 * f + 0.12 * g + 0.113 * b + 0.37 * s
        r = r + 0.16 * s + 0.12 * f + 0.055 * g
        emit = np.zeros_like(base)
        if m == "palate":
            patch = sm(0.09, 0.42, s + f + 0.4 * g)
            base = mix(base, [54, 17, 28], 0.72 * patch)
            r += 0.12 * f
            relief += 0.42 * patch + 0.28 * g
        if m == "needle":
            base = mix(np.array([68, 20, 23]), base, sm(0.05, 0.41, t + s * 0.139))
            relief *= 0.27
        if m in ("pulp", "film", "flex", "gullet"):
            fold = sm(0.45, 0.94, np.sin(38 * t + 2.6 * np.sin(11 * u) + s * 1.13 + f * 1.14))
            base = mix(base, [59, 11, 26], fold * 0.5)
            base *= (0.79 + 0.4 * g + 0.39 * f + 0.53 * s)[..., None]
            relief += fold * 0.52 + 0.38 * f + 0.22 * g
            r = 0.21 + 0.12 * s + 0.081 * f
            if m == "flex":
                valley = sm(0.28, 0.99, -np.sin(23 * t + 0.82 * np.cos(6 * np.pi * u + t) + 0.67 * s))
                base *= (1.12 - 0.64 * valley)[..., None]
                relief -= 0.7 * valley
                r += 0.04 * valley
            if m == "gullet":
                light = sm(0.012, 0.245, t + s * 0.17) * (1 - 0.52 * fold)
                light *= 1 - sm(0.56, 0.91, t + 0.066 * a + 0.087 * s)
                emit = mix(np.array([50, 10, 2]), [121, 48, 7], light)
            if m == "film":
                vessels = sm(0.89, 0.99, np.cos(17 * u + 3 * np.sin(7 * t + u * 5) + 2 * f + 1.8 * s))
                base = mix(base, [75, 17, 23], vessels)
                emit = mix(np.array([40, 9, 1]), [101, 43, 9], sm(-0.3, 0.3, s + 0.18 * b)) * (1 - vessels)[..., None]
        if m == "veil":
            vessels = sm(0.75, 0.99, np.cos(19 * u + 2 * np.sin(8 * t + u * 6) + 2.6 * s + 0.52 * f))
            rim = sm(0.7, 0.965, t)
            emit = mix(np.array([99, 31, 2]), [149, 68, 12], sm(-0.26, 0.37, f * 0.5 + s + 0.21 * a))
            emit *= (1 - 0.46 * vessels - 0.42 * rim)[..., None]
            base = mix(base, [81, 23, 15], vessels)
            relief += 0.39 * vessels + 0.35 * f + 0.1 * g
        if m == "resin":
            emit = mix(np.array([34, 6, 1]), [92, 31, 3], sm(0.25, 0.72, t + 0.12 * s))
        if m in ("plate", "ridge", "edge", "black", "horn", "tip", "spur", "scale", "obsidian"):
            flakes = sm(0.13, 0.33, s + 0.71 * f + 0.3 * g - 0.17 * b)
            ridges = sm(0.68, 0.99, np.sin(90 * u + 2.25 * np.sin(t * 7) + 2.4 * s) + 0.76 * f)
            r += flakes * 0.26 + ridges * 0.11 - 0.144
            relief += 0.42 * flakes + 0.25 * ridges + 0.11 * g
            base *= (0.83 + 0.73 * s + 0.47 * f + 0.18 * ridges + 0.31 * flakes)[..., None]
            lip = sm(0.14, 0.88, E + 0.21 * f + 0.235 * s)
            base = mix(base, [188, 131, 89], (0.58 if m != "obsidian" else 0.09) * lip)
            base = mix(base, [201, 152, 118], q * (0.16 + 0.19 * E))
            base = mix(base, [51, 38, 59], 0.10 * sm(-0.35, 0.14, s - 0.3 * a))
            relief += 0.21 * q + 0.3 * lip
            r += 0.09 * q - 0.082 * lip
            if m in ("horn", "spur"):
                base = mix(base, [229, 200, 157], sm(0.61, 0.99, t) * 0.82)
                r -= 0.15 * t
        if m in ("sinew", "gut", "gum", "web", "clot", "crop", "womb", "silk"):
            cord = sm(0.87, 0.99, np.sin(36 * u + 2.2 * np.sin(11 * t) + 0.8 * s) + f * 0.17)
            base = mix(base, [58, 23, 43], 0.62 * cord)
            base = mix(base, [204, 130, 88], q * 0.21)
            relief += 0.4 * cord + 0.08 * b
            if m == "crop":
                corona = sm(0.67, 0.96, np.cos(26 * u + 6 * np.sin(t * 6) + s))
                emit = mix(np.array([99, 40, 8]), [32, 5, 0], np.clip(corona + 0.33 * a + 0.76 * s, 0, 1))
                r -= 0.07
            relief += 0.25 * g + 0.36 * f
            base *= (0.81 + 0.43 * f + 0.6 * s)[..., None]
        if m in ("womb", "brood"):
            mantle = m == "womb"
            angle = 2 * np.pi * u
            long = E if mantle else 0.433 + 0.19 * np.cos(angle)
            high = np.cos(angle) if mantle else -np.cos(t * np.pi)
            wave = high + 0.16 * np.sin(21 * long + np.sin(angle) * 3) + 0.09 * s
            # Off-centre curve of one long shadow with a softer reflected edge.
            coil = np.sqrt(((long - 0.545) * 5.52) ** 2 + ((wave + 0.24) * 1.42) ** 2)
            shade = (1 - sm(0.13, 0.51, np.abs(coil - 0.71))) * sm(-0.34, 0.2, wave + np.sin(angle) * 0.32)
            shade += 0.77 * (1 - sm(0.24, 0.67, np.hypot((long - 0.655) * 6.8, (wave + 0.33) * 2.62)))
            thick = sm(-0.27, 0.38, s + f * 0.36 + 0.198 * np.cos(high * 14 + long * 35 + 2 * s))
            vein = sm(0.894, 0.997, np.cos(61 * long + 1.73 * np.sin(angle * 6 + 17 * long) + 2.33 * s + f))
            vein *= sm(-0.33, 0.38, high + 0.68 + 0.30 * np.cos(19 * long))
            # The fine branches fade into the amber between the dark hoops.
            trail = 9.3 * angle + 1.63 * np.sin(51 * long + angle) + 14 * long + 1.9 * s
            roots = sm(0.96, 1.0, np.sin(trail)) * sm(-0.18, 0.32, s + 0.28 * np.cos(long * 61 - angle))
            vein = np.maximum(vein, roots)
            thick = np.clip(thick + 0.42 * np.sin(2.2 * trail + f) * s, 0, 1)
            transmission = np.clip(1 - 0.34 * shade - 0.62 * vein - 0.25 * thick + 0.81 * s + 0.47 * f, 0.084, 1.26)
            if mantle:
                transmission *= sm(0.211, 0.326, long) * (1 - sm(0.735, 0.942, long))
            emit = mix(np.array([59, 19, 3]), [103, 46, 9], 1 - thick) * transmission[..., None]
            base = mix(base, [59, 12, 18], np.clip(0.58 * shade + 0.65 * vein, 0, 1))
            relief += 0.39 * vein + 0.33 * thick
            r -= 0.085 * (1 - thick)
        if m == "hide":
            stain = sm(0.08, 0.54, s + f * 0.8 + g * 0.3)
            base = mix(base, [104, 71, 68], 0.68 * stain)
            r += 0.09 * stain
            relief *= 0.46
        if m == "yolk":
            # A single curled body beneath the resin. The nearer leg crosses
            # the far pair. The lens bends it as it reaches the thick edge.
            number = int(c["skin"][-1])
            a0 = (u - 0.5) * 2 * np.pi
            ht = (t - 0.5) * np.pi
            theta = a0 - [0.31, 0.99, 0.70, 1.18][number - 1]
            X = np.sin(theta) * np.cos(ht)
            Z = np.sin(ht) + 0.054 * np.cos(theta) + 0.027 * s
            radius = X * X + Z * Z
            X = X * (0.92 + 0.275 * radius) + 0.03 * s + 0.064 * np.cos(Z * 4 + number)
            Z = Z * (0.95 + 0.21 * radius) + 0.03 * s

            turn = [-0.65, 0.53, 0.88, -0.37][number - 1]
            X, Z = X * np.cos(turn) - Z * np.sin(turn), Z * np.cos(turn) + X * np.sin(turn)

            def shadow(points, radii, blur=0.074, X=X, Z=Z):
                field = 0.0
                for (x1, z1), (x2, z2), r1, r2 in zip(points, points[1:], radii, radii[1:]):
                    dx, dz = x2 - x1, z2 - z1
                    w = np.clip(((X - x1) * dx + (Z - z1) * dz) / (dx * dx + dz * dz), 0, 1)
                    dist = np.hypot(X - x1 - w * dx, Z - z1 - w * dz)
                    rad = r1 + (r2 - r1) * w
                    field = np.maximum(field, sm(rad + blur, rad * 0.47, dist))
                return field

            trunk = shadow(
                [
                    (-0.22, 0.32),
                    (-0.13, 0.417),
                    (0.153, 0.333),
                    (0.287, 0.143),
                    (0.28, -0.135),
                    (0.094, -0.31),
                    (-0.119, -0.361),
                    (-0.221, -0.309),
                ],
                [0.128, 0.087, 0.094, 0.131, 0.141, 0.098, 0.063, 0.018],
            )
            leg = 0.0
            for j, path in enumerate(
                [
                    [(0.183, 0.247), (0.03, 0.218), (-0.53, 0.435), (-0.405, 0.026), (0.01, -0.224)],
                    [(0.264, 0.059), (-0.12, -0.186), (-0.535, 0.09), (-0.11, 0.294), (0.161, 0.255)],
                    [(0.177, -0.18), (-0.048, -0.19), (-0.37, -0.505), (-0.504, -0.041), (0.011, 0.079)],
                    [(0.12, 0.359), (0.388, 0.513), (0.522, 0.318), (0.173, -0.062), (-0.169, -0.17)],
                    [(0.249, 0.007), (0.461, -0.224), (0.647, 0.146), (0.369, 0.487), (0.028, 0.436)],
                    [(0.115, -0.299), (0.182, -0.508), (0.428, -0.337), (0.311, 0.02), (-0.097, 0.224)],
                ]
            ):
                near = j == number % 3
                leg = np.maximum(
                    leg,
                    (0.79 if near else 0.50)
                    * shadow(path, [0.021, 0.042, 0.076 if near else 0.045, 0.023, 0.008], 0.038 if near else 0.113),
                )
            blood = sm(0.92, 0.993, np.cos(7 * a0 + 1.36 * np.sin(8 * ht + a0) + 2.22 * s)) * sm(0.13, 0.96, Z + 0.29)
            edge = sm(0.69, 1.1, radius + 0.32 * s)
            thick = sm(-0.28, 0.29, s + 0.36 * f + 0.31 * np.cos(a0 * 4 + ht * 6))
            shade = np.maximum(0.74 * trunk, leg) + 0.51 * blood + 0.21 * edge + 0.14 * thick
            glow = np.clip(1 - shade, 0.12, 1) * (1.05 + 0.55 * s + 0.28 * f - 0.15 * thick)
            emit = (
                mix(np.array([94, 27, 2]), [172, 88, 19], sm(-0.44, 0.44, s + 0.14 * Z + 0.16 * np.sin(ht * 6 + theta * 3)))
                * glow[..., None]
            )
            # The packed front sacs shade their neighbours. Keep a dark
            # rolled edge against the more distant layer when seen head-on.
            facing = np.cos(a0) * np.cos(ht)
            if number <= 2:
                flank = sm(0.11, 0.63, np.sin(a0) * np.cos(ht) + 0.40 * np.sin(ht))
                shadow_edge = flank * (1 - sm(0.098, 0.293, np.abs(facing - 0.206 + 0.091 * s + 0.053 * np.sin(9 * ht))))
            else:
                shadow_edge = 0.81 * sm(0.012, 0.52, -np.sin(a0)) * sm(0.24, 0.77, facing)
            emit *= (1 - 0.92 * shadow_edge)[..., None]
            shade += 0.81 * shadow_edge
            base = mix(base, [62, 18, 19], np.clip(shade, 0, 1))
            relief += 0.47 * blood - 0.051 * leg + 0.47 * thick
            r -= 0.11 * (1 - thick)
        base *= (1 - 0.54 * A)[..., None]
        dy, dx = np.gradient(relief)
        q = np.stack([-dx, dy, np.ones_like(dx)], -1)
        norm = q / np.linalg.norm(q, axis=2, keepdims=True)
        orm = np.stack([1 - A * 0.81, r, np.zeros_like(g)], -1)
        for k, data in [("albedo", base), ("normal", norm * 127 + 128), ("orm", orm * 255), ("emit", emit)]:
            images[k][y : y + h + pad * 2, x : x + w + pad * 2] = np.pad(
                np.clip(data, 0, 255).astype("u1"), ((pad, pad), (pad, pad), (0, 0)), mode="edge"
            )
    write(cache, charts, images, model="brood", finish="damson", emission_size=2048)


if __name__ == "__main__":
    coat(Path(sys.argv[1]), int(sys.argv[2]))
