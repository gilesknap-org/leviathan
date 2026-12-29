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
    "womb": ("93524c", 0.38),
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
        if m == "resin":
            emit[:] = [112, 47, 6]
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
                emit = mix(np.array([105, 42, 8]), [42, 6, 0], corona + 0.14 * a + 0.23 * s)
                r -= 0.07
            relief += 0.25 * g + 0.36 * f
            base *= (0.81 + 0.43 * f + 0.6 * s)[..., None]
        if m == "yolk":
            # Bend the six submerged knee shadows around the lens. The remaining
            # gap is pure honey. A deeper ghost gives the silhouette an amber rim.
            x0 = (u - 0.5) * 2 * np.pi
            ht = (t - 0.5) * np.pi
            X = np.sin(x0) * np.cos(ht)
            Z = np.sin(ht) + 0.06 * np.cos(x0) + 0.016 * s
            # A second projection on each flank, more diffuse at grazing angles.
            X = np.where(abs(np.cos(x0)) < 0.71, np.cos(x0) * np.cos(ht) * 1.11, X)
            radius = X * X + Z * Z
            X *= 0.92 + 0.245 * radius
            Z *= 0.94 + 0.195 * radius
            knee = 0
            edge = 0
            thread = 0
            for sign in (-1, 1):
                for j in [-1, 0, 1]:
                    cx = sign * (0.394 - 0.097 * abs(j))
                    cz = 0.422 * j + 0.022 * sign + 0.035 * s
                    xd, zd = X - cx, Z - cz
                    k = np.hypot((xd + 0.42 * j * sign * zd) / 0.242, zd / 0.182)
                    knee = np.maximum(knee, sm(1.10, 0.71, k))
                    edge = np.maximum(edge, sm(1.33, 1.0, k))
                    link = Z - cz - (X - cx) * sign * (0.92 * j - 0.18)
                    thread = np.maximum(thread, sm(0.086, 0.018, abs(link)) * sm(0.54, 0.31, abs(X)) * sm(0.01, 0.16, X * sign))
            blood = sm(0.88, 0.99, np.cos(17 * x0 + 1.45 * np.sin(9 * ht + x0) + 1.9 * s)) * sm(0.06, 0.48, abs(Z))
            wisp = sm(0.64, 0.99, np.sin(8 * x0 + 2.6 * np.cos(6 * ht) + s)) * sm(0.71, 1, radius)
            rim = sm(0.56, 0.99, radius + 0.21 * s)
            shade = np.maximum(knee * 0.81, thread * 0.67) + 0.29 * blood + 0.32 * wisp + 0.14 * rim
            glow = np.clip(1 - shade + 0.1 * (edge - knee), 0.115, 1.02) * (0.91 + 0.25 * s + 0.16 * f + 0.074 * b)
            emit = mix(np.array([90, 22, 3]), [163, 75, 17], sm(-0.37, 0.41, s * 0.99 + 0.12 * a + 0.12 * Z)) * glow[..., None]
            base = mix(base, [55, 21, 21], np.clip(shade, 0, 1))
            relief += 0.49 * blood - 0.21 * knee + 0.22 * (edge - knee)
            r -= 0.079 * edge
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
