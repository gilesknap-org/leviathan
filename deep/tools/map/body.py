"""Draws what lies under the view of all places together, from the creature herself as she is seen from above. See map.sh.

Two pictures, turned so that she lies along the sheet with her head to the left: across is z, up is x, DOT metres to a dot.
  body_lines.png  R  metres to her outline, inside is over 128, an eighth of a metre each
                  G  metres to the nearest line within it, an eighth of a metre each
                  B  when a line is drawn: the share of its part that must have been seen, 0 to 1
  body_tone.png   R  which part it is, times 16: see PARTS
                  G  light and shade
                  B  metres to the coast of the island, inside is over 128
"""
import json
from pathlib import Path

import numpy as np
from scipy import ndimage
from skimage import draw, io

HERE = Path(__file__).resolve().parent
OUT = HERE / "../../game/ui/map"
DOT = .6
LEFT, TOP, WIDE, HIGH = -415, -280, 920, 560          # of the sheet, in metres
# What has to be walked for a part to be drawn. whole_view.gd has the same list.
PARTS = ["l1_station", "heights", "l2_workings", "l3_cisterns", "head", "l4_fever", "garden", "l5_engine", "topside"]


def above(faces):
    """How high the topmost thing is at every whole metre of the sheet."""
    f = np.array(faces).reshape(-1, 3, 3)
    m = np.full((HIGH, WIDE), -999.)
    for t in f:
        r, c = draw.polygon(-t[:, 0] - TOP, t[:, 2] - LEFT, m.shape)
        m[r, c] = np.maximum(m[r, c], t[:, 1].max())
    return m


def finer(a, order=1):
    size = int(HIGH / DOT), int(WIDE / DOT)
    r, c = np.mgrid[0:size[0], 0:size[1]]
    return ndimage.map_coordinates(a, [(r + .5) * DOT - .5, (c + .5) * DOT - .5], order=order, mode="nearest")


def signed(mask, soft):
    d = np.where(mask, ndimage.distance_transform_edt(mask) - .5, .5 - ndimage.distance_transform_edt(~mask))
    return finer(ndimage.gaussian_filter(d, soft))


def curve(points, n=60):
    p = np.array(points, float)
    t = np.linspace(0, len(p) - 1, n)
    q = np.pad(p, ((1, 1), (0, 0)), "edge")
    q[0], q[-1] = 2 * p[0] - p[1], 2 * p[-1] - p[-2]
    i = np.minimum(t.astype(int), len(p) - 2)
    u = (t - i)[:, None]
    a, b, c, d = q[i], q[i + 1], q[i + 2], q[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


def ring(x, z, rx, rz, turn=0, a=0, b=360):
    t = np.radians(np.linspace(a, b, 60))
    c, s = np.cos(np.radians(turn)), np.sin(np.radians(turn))
    p = np.c_[np.cos(t) * rx, np.sin(t) * rz]
    return np.c_[x + p[:, 0] * c - p[:, 1] * s, z + p[:, 0] * s + p[:, 1] * c]


def lines(inside_):
    """The lines within her, as x, z. Both sides alike."""
    half = [
        ring(38, -303, 9.5, 12, -8), ring(40, -303, 4.6, 5.6), ring(40, -303, 1.4, 4.2),     # the eye
        curve([(25, -322), (37, -318), (47, -309)]), curve([(24, -286), (35, -286), (46, -294)]),  # its lids
        curve([(0, -372), (16, -368), (27, -352), (33, -332)]),                             # the beak
        ring(7, -377, 1.6, 3, 20),
        curve([(0, -270), (9, -262), (20, -266), (24, -280), (12, -288), (0, -284)]),
        curve([(49, -262), (36, -252), (14, -247), (0, -246)]), curve([(48, -236), (30, -228), (0, -225)]),  # folds of the neck
        curve([(48, -210), (28, -203), (0, -201)]),
        curve([(66, -176), (48, -164), (22, -160), (0, -162)]),                             # the lip of the shell
        curve([(66, -172), (92, -128), (106, -86), (113, -40), (115, 6), (112, 52), (101, 96), (84, 130), (56, 160), (26, 178), (0, 184)], 200),
        curve([(0, -128), (30, -112), (26, -62), (37, -56), (28, -6), (38, 0), (28, 50), (35, 56), (22, 100), (24, 106), (0, 150)], 160),  # plates
        curve([(26, -62), (0, -70)]), curve([(28, -6), (0, -14)]), curve([(28, 50), (0, 43)]), curve([(22, 100), (0, 95)]),
        curve([(30, -112), (54, -126), (84, -128)]), curve([(37, -56), (70, -66), (106, -66)]), curve([(38, 0), (74, -4), (113, 0)]),
        curve([(35, 56), (70, 60), (108, 66)]), curve([(24, 106), (48, 120), (78, 132)]),
        curve([(120, -92), (166, -86), (208, -46), (238, 8)]), curve([(118, -80), (158, -70), (196, -36), (222, 6)]),  # fingers
        curve([(116, -68), (148, -56), (180, -28)]),
        curve([(92, 146), (112, 168), (126, 196)]), curve([(84, 154), (104, 178), (118, 204)]),
        ring(0, 212, 8, 11, 0, -90, 90), ring(0, 246, 6.5, 9, 0, -90, 90), ring(0, 276, 5, 7, 0, -90, 90),
        curve([(0, 392), (22, 398), (46, 418), (66, 446)]), curve([(0, 402), (18, 408), (38, 426), (56, 452)]),
    ]
    size = int(HIGH / DOT), int(WIDE / DOT)
    on = np.zeros(size, bool)
    for line in half:
        for side in (1, -1):
            p = np.c_[(-line[:, 0] * side - TOP) / DOT, (line[:, 1] - LEFT) / DOT].astype(int)
            for a, b in zip(p, p[1:]):
                r, c = draw.line(*a, *b)
                on[r, c] = True
    return ndimage.distance_transform_edt(~(on & inside_)) * DOT


def main():
    faces = {p["name"]: p["faces"] for p in json.loads((HERE / ".tools/body.json").read_text())["parts"]}
    top = {k: above(v) for k, v in faces.items() if "ruins" not in k and "fronds" not in k}
    high = np.max(list(top.values()), 0)
    mask = high > -900
    edge = signed(mask, 1.1)
    size = edge.shape
    r, c = np.mgrid[0:size[0], 0:size[1]]
    z, x = LEFT + (c + .5) * DOT, -(TOP + (r + .5) * DOT)
    part = np.full(size, 7)
    rim = (abs(x) < 135) & (z > -185) & (z < 125)
    part[rim & (x > 0)], part[rim & (x <= 0)] = 0, 1
    part[rim & (z < -60) & (abs(x) < 120)] = 2
    part[(z <= -160) & (abs(x) < 100)] = 3
    part[z < -262] = 4
    part[(abs(x) >= 100) & (z < -69)] = 6
    part[(abs(x) >= 124) & (z < 118)] = 6
    part[(z >= 118) & (z < 370)] = 5
    part[(z > 60) & (abs(x) > 100) & (z > 118)] = 5
    # inside the shell the plates come last of all
    shell = (x / 112) ** 2 + ((z - 4) / 172) ** 2 < 1
    part[shell & ~((z < -140) & (abs(x) < 70))] = 7

    rng = np.random.default_rng(41)

    def cloud(scale):
        a = ndimage.zoom(rng.random((int(HIGH / scale) + 4, int(WIDE / scale) + 4)), scale / DOT, order=1)[:size[0], :size[1]]
        return a
    # first beside the place itself, then further off
    near = {0: (75, 5), 1: (-75, 15), 2: (-20, -110), 3: (35, -215), 4: (42, -303), 5: (0, 160), 6: (0, -60), 7: (0, 200), 8: (60, 0)}
    away = np.zeros(size)
    for k, (x0, z0) in near.items():
        d = np.hypot(x - x0, z - z0)
        away = np.where(part == k, d / d[(part == k) & (edge > -4)].max() if ((part == k) & (edge > -4)).any() else 0, away)
    order = cloud(26) * .42 + cloud(9) * .26 + away.clip(0, 1) * .5
    rank = np.argsort(np.argsort(order.ravel()[::7]))
    order = np.interp(order, np.sort(order.ravel()[::7]), rank[np.argsort(order.ravel()[::7])] / len(rank))

    soft = ndimage.gaussian_filter(np.where(mask, high, ndimage.minimum_filter(high, 3).clip(-60)), 2.2)
    soft = np.where(mask, soft, -60)
    gy, gx = np.gradient(ndimage.gaussian_filter(soft, 1.2))
    n = np.stack([-gx, -gy, np.full(gx.shape, 1.6)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    light = np.clip(n @ (np.array([-.55, -.6, .58])), 0, 1)
    round_ = np.clip(ndimage.distance_transform_edt(mask) / 26, 0, 1) ** .6
    tone = finer(ndimage.gaussian_filter(np.where(mask, light * .55 + round_ * .45, 1), 1.0))

    byte = lambda a: np.clip(np.round(a), 0, 255).astype(np.uint8)
    within = lines(edge > 1)
    io.imsave(OUT / "body_lines.png", np.stack([byte(128 + edge * 8), byte(within * 8), byte(order * 255)], -1), check_contrast=False)
    io.imsave(OUT / "body_tone.png", np.stack([byte(part * 16), byte(tone * 255), byte(128 + signed(top["levi_back"] > -4, 1.5) * 8)], -1), check_contrast=False)


if __name__ == "__main__":
    main()
