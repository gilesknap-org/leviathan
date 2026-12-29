"""Unroll each pressing at measured arc length. Shade one densely packed atlas for both actors."""

import pickle
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from skin import write

palette = {
    "ochre": ("d38a32", 0.47, 0.10),
    "yellow": ("f6bf54", 0.43, 0.09),
    "blue": ("425767", 0.42, 0.66),
    "ink": ("242b32", 0.52, 0.46),
    "iron": ("565453", 0.52, 0.73),
    "soot": ("2e2928", 0.64, 0.55),
    "rubber": ("242329", 0.83, 0.02),
    "chrome": ("d3e0e4", 0.19, 0.91),
    "silver": ("a2adb1", 0.32, 0.83),
    "steel": ("798892", 0.39, 0.77),
    "brass": ("ddb26e", 0.38, 0.68),
    "copper": ("ab6544", 0.39, 0.72),
    "wine": ("7f3224", 0.66, 0.02),
    "glass": ("2c3842", 0.14, 0.55),
    "honey": ("ffa423", 0.26, 0.1),
    "ember": ("c6480a", 0.23, 0.2),
    "lamp": ("ffecbf", 0.2, 0.03),
    "leather": ("644332", 0.58, 0.04),
    "navy": ("35404b", 0.9, 0),
    "canvas": ("6d8184", 0.89, 0),
    "thread": ("ffe6ac", 0.78, 0),
    "patch": ("bf9c61", 0.88, 0),
    "face": ("c88b6b", 0.61, 0),
    "white": ("c4bca5", 0.33, 0),
    "iris": ("597878", 0.21, 0.16),
    "limbal": ("332f2e", 0.21, 0.1),
    "catch": ("eee9cf", 0.12, 0.2),
    "brow": ("483830", 0.86, 0),
    "salt": ("927e6c", 0.84, 0),
}


def mix(a, b, t):
    return a + (np.asarray(b) - a) * t[..., None]


def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def layout(charts, v, n, dark, N, pad):
    for c in charts:
        rows = c["grid"]
        ix = rows.ravel()
        c.update(pos=v[ix], normal=n[ix])
        if c["mat"] == "face":
            # Planar across the face, opening out towards the nape.
            x, y, z = c["local"].T
            u = np.sign(x) * (np.abs(x) + np.maximum(0, 0.041 - y) * 1.27)
            t = np.clip(u / 0.56 + 0.5, 0.008, 0.992)
            c["tex"] = np.column_stack((t, (z - 1.502) / 0.36))
            c["size"] = np.array([3.25, 2.09])
            continue
        q = v[rows]

        def length(g):
            dl = np.linalg.norm(np.diff(g, axis=1), axis=2).mean(0)
            return np.r_[0, np.cumsum(np.maximum(dl, 0.0004))]

        a, b = length(q), length(q.transpose(1, 0, 2))
        c["size"] = np.array([a[-1], b[-1]]) * c["density"]
        c["u"], c["v"] = a / a[-1], b / b[-1]
        c["tex"] = np.stack(np.meshgrid(c["u"], c["v"]), -1).reshape(-1, 2)
        c["ao"] = dark[rows]
    # Skyline packing. Four texel columns keep BC blocks off a neighbouring island.
    for density in np.arange(N / 6, N / 26, -N / 260):
        bins = np.zeros(N // 4, dtype=int)
        for c in sorted(charts, key=lambda c: -max(c["size"])):
            w, h = np.maximum(6, np.ceil(c["size"] * density).astype(int))
            if max(w, h) + 2 * pad > N:
                break
            width = (w + 2 * pad + 3) // 4
            heights = np.lib.stride_tricks.sliding_window_view(bins, width).max(1)
            i = heights.argmin()
            y = heights[i]
            if y + h + 2 * pad > N:
                break
            bins[i : i + width] = (y + h + 2 * pad + 3) // 4 * 4
            c["rect"] = (i * 4, y, w, h)
        else:
            print("Atlas", N, "texels/m", density, "occupancy", bins.mean() / N)
            return
    raise ValueError("atlas overflow")


def portrait(u, v, grain, oil):
    x = (u - 0.5) * 0.56
    X = abs(x)
    z = 1.502 + 0.36 * v
    spot = lambda a, h, w, t: np.exp(-(((X - a) / w) ** 2) - ((z - h) / t) ** 2)
    c = np.array([194.0, 132.0, 99.0]) + np.zeros((*x.shape, 3))
    # Tired lids, ruddy cheeks, the afterimage of a mask, soot caught in the furrows.
    c = mix(c, [163, 76, 62], 0.64 * spot(0.048, 1.676, 0.025, 0.023) + 0.52 * spot(0, 1.68, 0.015, 0.014))
    c = mix(c, [98, 61, 54], 0.87 * spot(0.038, 1.711, 0.023, 0.014))
    c = mix(c, [77, 49, 38], 0.78 * spot(0.035, 1.735 + 0.002 * (x > 0), 0.026, 0.006))
    c = mix(c, [93, 52, 43], 0.72 * spot(0.008, 1.665, 0.006, 0.004))
    c = mix(c, [104, 56, 44], 0.43 * spot(0.023 + (1.674 - z) * 0.43, 1.654, 0.003, 0.024))
    beard = sm(1.664, 1.631, z - 0.5 * np.maximum(X - 0.037, 0)) * (1 - spot(0, 1.634, 0.024, 0.013))
    hair = sm(0.07, 0.102, X) * sm(1.666, 1.709, z)
    stubble = np.maximum(0.29 * beard, hair)
    c = mix(c, [51, 48, 46], stubble * (0.89 + 0.4 * grain))
    lips = spot(0, 1.634 - 0.003 * (x / 0.034) ** 2, 0.03, 0.008)
    c = mix(c, [134, 63, 55], lips)
    c = mix(c, [51, 32, 31], 0.88 * spot(0, 1.635 - 0.002 * (x / 0.034) ** 2, 0.028, 0.0018))
    c = mix(c, [41, 40, 36], 0.41 * spot(0.054, 1.69, 0.018, 0.033) * sm(-0.4, 0.31, oil + grain * 0.21))
    for i in range(3):
        c *= 1 - 0.18 * spot(0.017, 1.751 + 0.006 * i + 0.002 * np.sin(x * 88 + i), 0.038, 0.00096)[..., None]
    # A greying moustache, clipped brows and crows' feet. The two sides differ.
    a = (
        sm(0.006, 0.016, X)
        * sm(0.064, 0.048, X)
        * sm(0.006, 0.001, np.abs(z - 1.733 - 0.003 * (x > 0) - 0.005 * np.cos((X - 0.036) * 96) + 0.085 * (X - 0.034)))
    )
    c = mix(c, [49, 36, 28], a * (0.84 + 0.35 * grain + 0.32 * oil))
    beard = sm(1.66, 1.636, z) * sm(1.582, 1.61, z) * sm(0.080, 0.053, X)
    c = mix(c, [55, 51, 48], beard * (1 - 0.8 * lips) * (0.39 + 0.60 * grain + 0.51 * oil))
    moustache = sm(0.011, 0.004, abs(z - 1.649 + 0.013 * (X / 0.04) ** 2)) * sm(0.044, 0.027, X)
    fibres = 0.68 * grain + 0.34 * np.roll(grain, 1, axis=0) + 0.14 * np.roll(grain, 2, axis=0)
    c = mix(c, [65, 53, 43], moustache * (0.72 + 0.33 * grain + 0.28 * oil + 0.18 * fibres))
    c += ((grain + 0.37 * fibres) * 26 * beard + fibres * 21 * moustache)[..., None]
    c = mix(c, [43, 39, 39], 0.34 * sm(0.025, 0.069, X) * sm(1.64, 1.72, z) * sm(-0.25, 0.22, oil + grain * 0.29))
    c = mix(c, [91, 60, 45], 0.39 * spot(0.024, 1.693, 0.014, 0.014))
    for i in range(3):
        line = 1.709 + (0.22 * i - 0.29) * (X - 0.051)
        c *= 1 - 0.29 * spot(0.06, line, 0.009, 0.00095)[..., None]
    c *= 1 - 0.18 * spot(0.008 + 0.08 * (z - 1.74), 1.739, 0.0018, 0.011)[..., None]
    c *= 1 - 0.29 * sm(1.736, 1.763, z)[..., None]
    c = mix(c, [73, 59, 53], 0.59 * spot(0.077, 1.704, 0.013, 0.053) * sm(-0.35, 0.24, oil + grain * 0.7))
    c = mix(c, [62, 50, 41], 0.51 * spot(0.049, 1.741, 0.035, 0.008) * sm(-0.37, 0.24, oil + grain * 0.41))
    c = mix(c, [61, 44, 36], sm(1.735, 1.761, z) * 0.51)
    for i in [0, 1]:
        c *= 1 - 0.27 * spot(0.041, 1.698 + 0.003 * i + 9 * (X - 0.038) ** 2, 0.019, 0.0014)[..., None]
    return c * (1 + 0.128 * grain + 0.171 * oil)[..., None]


def make(cache, N):
    with open(cache / "assembly.bin", "rb") as stream:
        v, n, dark, charts = pickle.load(stream)
    pad = N // 512
    layout(charts, v, n, dark, N, pad)
    images = {k: np.zeros((N, N, 3), "u1") for k in ["albedo", "orm", "normal", "emit"]}
    images["normal"][:] = (128, 128, 255)
    rng = np.random.default_rng(3771)

    def field(k):
        a = rng.integers(0, 256, size=(k, k), dtype="u1")
        return np.asarray(Image.fromarray(a).resize((N, N), Image.Resampling.BICUBIC), dtype="f") / 255 - 0.5

    grain = field(N)
    oil = field(N // 70) * 0.54 + field(N // 24) * 0.36 + field(N // 11) * 0.2
    chips = field(N // 7) * 0.63 + field(N // 3) * 0.33 + 0.23 * grain
    scars = Image.new("L", (N, N))
    pen = ImageDraw.Draw(scars)
    for i in range(int(N * N * 0.00072)):
        x, y = rng.integers(0, N, size=2).tolist()
        tip = rng.normal(0, 14, size=2)
        pen.line((x, y, x + tip[0], y + tip[1]), int(rng.integers(52, 230)))
    scratches = np.asarray(scars, dtype="f") / 255
    for c in charts:
        mat = c["mat"]
        x, y, w, h = c["rect"]
        c["uv"] = (c["tex"] * [w - 1, h - 1] + [x + pad + 0.5, y + pad + 0.5]) / N
        rect = np.s_[y + pad : y + pad + h, x + pad : x + pad + w]
        color, r, m = palette[mat]
        c0 = np.array(list(bytes.fromhex(color)), dtype="f")
        u, vv = np.meshgrid(np.linspace(0, 1, w, dtype="f"), np.linspace(0, 1, h, dtype="f"))
        g, o, b, s = grain[rect], oil[rect], chips[rect], scratches[rect]
        if mat == "face":
            base = portrait(u, vv, g, o)
            ao, relief = 1, g * 0.042
            r += g * 0.11
        else:

            def interp(a, c=c, u=u, vv=vv):
                t = np.interp(u[0], c["u"], np.arange(len(c["u"])))
                l = np.interp(vv[:, 0], c["v"], np.arange(len(c["v"])))[:, None]
                i, j = np.minimum(t.astype(int), a.shape[1] - 2), np.minimum(l.astype(int), a.shape[0] - 2)
                return (a[j, i] * (1 - t + i) + a[j, i + 1] * (t - i)) * (1 - l + j) + (
                    a[j + 1, i] * (1 - t + i) + a[j + 1, i + 1] * (t - i)
                ) * (l - j)

            shadow = interp(c["ao"])
            ao = 1 - shadow * 0.78
            edge = interp(c["wear"])
            base = c0 * (1 + 0.235 * o + 0.074 * g - shadow * 0.47)[..., None]
            relief = g * 0.058 + b * 0.12
            r = r + o * 0.19 + g * 0.095
            if mat in ("ochre", "yellow", "blue", "iron", "steel", "ink"):
                rust = sm(0.42, 0.67, b + 0.60 * edge + 0.27 * o + 0.54 * s)
                chip = sm(0.58, 0.75, b + 0.65 * edge + 0.3 * o + 0.7 * s)
                base = mix(base, [104, 60, 34], rust)
                base = mix(base, mix(np.array([65, 74, 82]), [175, 180, 178], sm(-0.28, 0.32, o + 0.65 * g)), chip)
                m = m + (0.79 - m) * chip
                r += 0.16 * rust - 0.29 * chip
                relief -= chip * 0.23 + s * 0.13
                base *= 1 - 0.31 * sm(0.27, 0.6, shadow + 0.6 * o)[..., None]
            if mat in ("canvas", "patch", "thread", "navy"):
                relief += 0.036 * np.cos((u * w + vv * h) * 2.4)
            if mat in ("chrome", "glass", "white", "limbal", "iris", "catch"):
                relief *= 0.12
        emission = np.zeros_like(base)
        if mat == "lamp":
            emission[:] = [248, 215, 156]
        if mat == "catch":
            emission[:] = [104, 91, 74]
        if mat in ("honey", "ember"):
            light = sm(-0.48, 0.35, o + 0.6 * b + 0.4 * vv)
            emission = mix(np.array([152, 31, 1]), [245, 112, 18], light) * (0.23 if mat == "ember" else 0.91)
        dy, dx = np.gradient(relief)
        q = np.stack([-dx, dy, np.ones_like(dx)], -1)
        normal = q / np.linalg.norm(q, axis=2, keepdims=True)
        orm = np.stack(np.broadcast_arrays(ao, r, m, np.zeros_like(g))[:3], -1)
        for k, t in [("albedo", base), ("orm", orm * 255), ("normal", normal * 127 + 128), ("emit", emission)]:
            images[k][y : y + h + pad * 2, x : x + w + pad * 2] = np.pad(
                np.clip(t, 0, 255).astype("u1"), ((pad, pad), (pad, pad), (0, 0)), mode="edge"
            )
    write(cache, charts, images)


if __name__ == "__main__":
    make(Path(sys.argv[1]), int(sys.argv[2]))
