"""Scanned CC0 models (docs/ASSETS.md) cut, fitted and thinned to stand in for kit pieces of the same name.
Each keeps the outline of the piece it replaces, whose collision stays. Written like the raw kit, for adopt_scans.gd.

  scan_models.py <scans folder> [piece...]
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

import export
from meshes import simplify
from solids import Mesh, euler, normals

TYPES, WIDTH = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}, {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
TEX = export.HERE.parents[1] / "game/world/textures"
SCANS, PIECES, _files = Path(sys.argv[1]), {}, {}


class Part:
    """Triangles of one material: position, normal, uv, index."""
    def __init__(self, mat, v, n, uv, i, c=None):
        self.mat, self.v, self.n, self.uv, self.i = mat, np.asarray(v, float), np.asarray(n, float), np.asarray(uv, float), np.asarray(i, int)
        self.c = np.tile([0., 0., 0., 1.], (len(v), 1)) if c is None else c

    def move(self, rot=None, at=(0, 0, 0), scale=(1, 1, 1)):
        rot, scale = np.eye(3) if rot is None else np.asarray(rot), np.broadcast_to(scale, 3).astype(float)
        n = (self.n @ rot.T) / scale
        return Part(self.mat, (self.v @ rot.T) * scale + at, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), self.uv, self.i, self.c.copy())

    def fit(self, lo, hi):
        """Fills the box lo..hi."""
        a, b = self.v.min(0), self.v.max(0)
        s = (np.array(hi, float) - lo) / np.maximum(b - a, 1e-6)
        return self.move(scale=s, at=np.array(lo) - a * s)

    def thin(self, tris):
        """Fewer triangles, sparing the seams of the picture."""
        if len(self.i) <= tris:
            return self
        # Some scans come as loose triangles: join what shares a place and a spot in the picture
        _, first, w = np.unique(np.hstack([self.v.round(5), self.uv.round(4)]), axis=0, return_index=True, return_inverse=True)
        n = np.zeros((len(first), 3)); np.add.at(n, w.ravel(), self.n)
        v, n, uv, i = self.v[first], n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), self.uv[first], w.ravel()[self.i]
        size = np.ptp(v, axis=0).max()
        idx = simplify(v, i, float(size * .1), np.hstack([n * .3, uv]), [size * .004] * 5, lock=False, tris=tris)
        used, inv = np.unique(idx, return_inverse=True)
        return Part(self.mat, v[used], n[used], uv[used], inv.reshape(-1, 3), self.c[first][used])

    def loose(self):
        """Separate bodies, biggest first by length."""
        _, w = np.unique(self.v.round(4), axis=0, return_inverse=True)
        f = w.ravel()[self.i]
        g = coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 0]], np.r_[f[:, 1], f[:, 2]])), shape=(f.max() + 1,) * 2)
        label = connected_components(g, directed=False)[1][f[:, 0]]
        out = []
        for k in np.unique(label):
            used, inv = np.unique(self.i[label == k], return_inverse=True)
            out.append(Part(self.mat, self.v[used], self.n[used], self.uv[used], inv.reshape(-1, 3)))
        return sorted(out, key=lambda p: -np.ptp(p.v, axis=0).max())


# Repainted in the station's own colours: what is clearly blue in the scan becomes this
REPAINT = {"scan_chair": "a5402b"}


def repaint(im, to):
    a = np.asarray(im, np.float32) / 255
    blue = np.clip((a[..., 2] - a[..., 0] - .04) * 9, 0, 1)[..., None]
    grey = a @ np.array([.3, .5, .2], np.float32)
    want = np.array([int(to[k:k + 2], 16) / 255 for k in (0, 2, 4)], np.float32) * (grey / np.median(grey[blue[..., 0] > .9]))[..., None]
    return Image.fromarray((np.clip(a * (1 - blue) + want * blue, 0, 1) * 255).astype(np.uint8))


def picture(asset, stem, mat):
    """The scan's own pictures as textures/<mat>/{albedo,normal,arm}.webp."""
    to = TEX / mat
    to.mkdir(exist_ok=True)
    for key, name, args in (("diff", "albedo", dict(quality=88)), ("nor_gl", "normal", dict(quality=92)), ("arm", "arm", dict(quality=88))):
        if not (to / f"{name}.webp").exists():
            im = Image.open(next((SCANS / asset / "textures").glob(f"{stem}_{key}_*k.jpg"))).convert("RGB")
            if key == "diff" and mat in REPAINT:
                im = repaint(im, REPAINT[mat])
            im.save(to / f"{name}.webp", method=5, **args)


def scan(asset, mat, only=None, stem=None, of=None):
    """The meshes of an asset whose node name passes `only`, as parts by the scan's own material, named mat (and mat_2...)."""
    if asset not in _files:
        g = json.loads((SCANS / asset / "model.gltf").read_text())
        _files[asset] = g, [(SCANS / asset / b["uri"]).read_bytes() for b in g["buffers"] if ".." not in b["uri"]]
    g, buf = _files[asset]

    def read(k):
        a = g["accessors"][k]
        view = g["bufferViews"][a["bufferView"]]
        w = WIDTH[a["type"]]
        return np.frombuffer(buf[view["buffer"]], TYPES[a["componentType"]], a["count"] * w, view.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, w)
    out = []
    for node in g["nodes"]:
        if "mesh" not in node or (only and not only(node["name"])):
            continue
        for p in g["meshes"][node["mesh"]]["primitives"]:
            name = g["materials"][p["material"]]["name"].split(".")[0]
            if of and name != of:
                continue
            q = node.get("rotation", [0, 0, 0, 1])
            x, y, z, w = q
            r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
            a = p["attributes"]
            # glTF winds its triangles like solids.py; Blob.index turns both for Godot
            part = Part(mat, read(a["POSITION"]) * np.array(node.get("scale", [1, 1, 1])), read(a["NORMAL"]), read(a["TEXCOORD_0"]), read(p["indices"]).reshape(-1, 3))
            out.append(part.move(r, node.get("translation", (0, 0, 0))))
    picture(asset, stem or asset, mat)
    return out


def one(parts):
    """Joined into a single part, however many nodes it had."""
    at, v, n, uv, i, c = 0, [], [], [], [], []
    for p in parts:
        v.append(p.v); n.append(p.n); uv.append(p.uv); i.append(p.i + at); c.append(p.c); at += len(p.v)
    return Part(parts[0].mat, np.vstack(v), np.vstack(n), np.vstack(uv), np.vstack(i), np.vstack(c))


def ours(mesh):
    """Something built with solids.py, to go beside a scan."""
    return [Part(m, v, n, uv if uv is not None else np.zeros((len(v), 2)), i, c) for m, v, n, c, uv, i in mesh.surfaces()]


def piece(f):
    PIECES[f.__name__] = f
    return f


# ---- Stones ----------------------------------------------------------------------------------
BOX = {"boulder": ([-1.31, -.59, -1.17], [1.6, 1.6, 1.33]), "rock_a": ([-.59, -.22, -.51], [.62, .56, .54]), "rock_b": ([-.36, -.08, -.39], [.36, .35, .36]), "rock_c": ([-.8, -.28, -.52], [.73, .82, .65])}


def stone(asset, mat, tris, box=None, rot=None, stem=None):
    s = one(scan(asset, mat, stem=stem))
    s = s.move(rot)
    s = s.fit(*BOX[box]) if box else s
    return s.thin(tris)


@piece
def boulder():
    s = stone("namaqualand_boulder_04", "scan_boulder_e", 12000, "boulder", euler(0, 0, 0))
    # It lies in the sea: a broad foot, not the narrow one it stood on in the desert
    low = np.clip((.75 - s.v[:, 1]) / 1.1, 0, 1)[:, None]
    lo, hi = np.array(BOX["boulder"])
    s.v[:, [0, 2]] = np.clip(s.v[:, [0, 2]] * (1 + .45 * low), lo[[0, 2]] * 1.12, hi[[0, 2]] * 1.12)
    return [s]


@piece
def rock_a():
    return [stone("boulder_01", "scan_boulder_b", 3000, "rock_a", euler(0, 90, 0))]


@piece
def rock_b():
    return [stone("namaqualand_boulder_06", "scan_boulder_d", 1600, "rock_b", euler(0, 20, 0))]


@piece
def rock_c():
    return [stone("namaqualand_boulder_04", "scan_boulder_e", 3600, "rock_c", euler(8, 130, 0))]


def scatter(asset, mat, spots, tris, seed):
    """One stone many times, each turned, squashed and sunk in its own way."""
    rng, base, out = np.random.default_rng(seed), one(scan(asset, mat)).thin(tris), []
    base = base.move(scale=1 / np.ptp(base.v, axis=0).max(), at=(0, 0, 0))
    base = base.move(at=-(base.v.min(0) + base.v.max(0)) / 2)
    for x, y, z, r in spots:
        out.append(base.move(euler(*rng.uniform((-60, 0, -60), (60, 360, 60)))).move(scale=1.35 * 2 * r * rng.uniform(.8, 1.2, 3) * (1, .8, 1), at=(x, y, z)))
    return one(out)


@piece
def rubble():
    rng, spots = np.random.default_rng(12), []
    for k in range(17):
        a, d, r = rng.uniform(0, 6.283), .62 * math.sqrt(k / 17), rng.uniform(.13, .30) * (1.15 - k / 34)
        spots.append((d * math.cos(a) + .04, max(.05, .42 - d * .6) * rng.uniform(.5, 1.1), d * math.sin(a), r))
    # As high as its shape in kit.json
    return [scatter("namaqualand_boulder_04", "scan_boulder_e", spots, 420, 3).fit((-.82, -.10, -.89), (.90, .80, .82))]


@piece
def pebbles():
    rng, spots = np.random.default_rng(5), []
    for k in range(13):
        r = rng.uniform(.03, .10) * (1.3 if k == 0 else 1)
        spots.append((rng.uniform(-.42, .42), r * .25, rng.uniform(-.48, .32), r))
    return [scatter("namaqualand_boulder_06", "scan_boulder_d", spots, 130, 8)]


# ---- The jetty -------------------------------------------------------------------------------
def pier(what):
    return scan("modular_wooden_pier", "scan_pier_" + what, lambda n: n == "modular_wooden_pier_" + what, "modular_wooden_pier_" + what)


@piece
def jetty_deck():
    rng, planks, out, z = np.random.default_rng(2), [p.thin(300) for p in one(pier("planks")).loose()], [], -2.0
    k = 0
    while z < 1.97:
        p = planks[(k * 7 + rng.integers(0, 3)) % len(planks)]
        size = np.ptp(p.v, axis=0)
        w = min(size[2] * rng.uniform(.95, 1.08), 2.0 - z)
        if 2.0 - z - w < .12:
            w = 2.0 - z
        side = rng.uniform(.0, .09, 2)
        top = -rng.uniform(0, .012)
        q = p.move(euler(0, 180 * rng.integers(0, 2), 0))
        q = q.fit((-2 + side[0], top - .062, z + .006), (2 - side[1], top, z + w - .006))
        out.append(q.move(euler(0, rng.uniform(-.35, .35), rng.uniform(-.12, .12))))
        z += w; k += 1
    poles = sorted(one(pier("poles")).loose(), key=lambda p: np.ptp(p.v, axis=0)[0])
    beams = []
    for x in (-1.6, 0, 1.6):
        p = poles[0].thin(160).move(euler(90, 0, 0))
        beams.append(p.fit((x - .11, -.32, -2.0), (x + .11, -.06, 2.0)))
    return [one(out), one(beams)]


@piece
def jetty_post():
    pole = max(one(pier("poles")).loose(), key=lambda p: np.ptp(p.v, axis=0)[1])
    top = pole.thin(520).fit((-.18, -3.0, -.18), (.18, .9, .18))
    low = pole.thin(160).move(euler(0, 130, 0)).fit((-.18, -6.0, -.18), (.18, -2.9, .18))
    # Three turns of mooring rope and the loose end
    a = np.linspace(0, 2 * math.pi * 3.15, 76)
    path = np.stack([.198 * np.cos(a), .30 + a / (2 * math.pi) * .043 + .006 * np.sin(a * 1.7), .198 * np.sin(a)], 1)
    tail = path[-1] + np.array([[.02, -.01, .03], [.035, -.08, .05], [.03, -.2, .055], [.035, -.31, .045]])
    rope = Mesh(); rope.tube("rope", np.vstack([path, tail]), .022, 7)
    return [one([top, low])] + ours(rope)


# ---- Furniture -------------------------------------------------------------------------------
@piece
def boots():
    pair = [one(scan("rubber_boots", "scan_boots", lambda n, k=k: n == k, "rubber_boots_dirty")).thin(1500) for k in ("rubber_boots_dirty_l", "rubber_boots_dirt_r")]
    out = []
    for b, x, turn in zip(pair, (.085, -.085), (174, 196)):
        mid = (b.v.min(0) + b.v.max(0)) / 2
        b = b.move(at=(-mid[0], -b.v[:, 1].min(), -mid[2])).move(scale=.95)
        out.append(b.move(euler(0, turn, 0), (x, 0, 0)))
    # One of them has given up standing
    out[1] = out[1].move(euler(0, 0, 90))
    return [one([out[0], out[1].move(at=(-.02, -out[1].v[:, 1].min(), .02))])]


def school_chair():
    return one(scan("SchoolChair_01", "scan_chair")).thin(3000).move(euler(0, 180, 0)).fit((-.22, 0, -.23), (.22, .88, .29))


@piece
def chair():
    return [school_chair()]


@piece
def chair_fallen():
    return [school_chair().move(euler(0, 25, 90)).fit((-.47, 0, -.23), (.53, .43, .40))]


@piece
def desk():
    d = one([p for p in scan("metal_office_desk", "scan_desk")]).move(euler(0, 180, 0))
    return [d.fit((-.75, 0, -.38), (.75, .78, .38)).thin(5200)]


# ---- Station Nine's headlands ------------------------------------------------------------------
# Scanned sea cliffs bent over the steep faces of the level's own rock, which stays underneath: it keeps the collision and shows between them.
# Nothing here comes near the player: a face starts a metre above the beach and stands out only from there up.
STEP = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(v, float) - a) / (b - a), 0, 1))


def station_ground():
    sys.path.insert(0, str(export.HERE.parents[1] / "game/levels/l1_station"))
    import layout
    return layout.ground


def drape(asset, tris, face, along, heights, reach, brow=1.0, relief=1.0, flip=False, part=(0, 1), stem=None):
    """face: "west", "east" (a wall along z) or "back" (a wall along x). along: from, to. heights: from, to. reach: where the slope begins and ends."""
    ground = station_ground()
    s = one(scan(asset, "scan_" + asset, stem=stem)).thin(tris)
    x, y, z = s.v.T
    if s.n[:, 2].mean() < 0:
        x, z = -x, -z
    u, v = (x - x.min()) / np.ptp(x), (y - y.min()) / np.ptp(y)
    keep = (u >= part[0]) & (u <= part[1])
    u = (u - part[0]) / (part[1] - part[0])
    if flip:
        u = 1 - u
    # The scan's own lean goes, its ledges stay
    fit = np.stack([np.ones_like(u), u, u * u, v, v * v], 1)
    d = z - fit @ np.linalg.lstsq(fit, z, rcond=None)[0]
    d = np.clip((d - np.percentile(d, 30)) * relief, -1.2, 2.6)
    a, h = along[0] + u * (along[1] - along[0]), heights[0] + v * (heights[1] - heights[0])
    steps = np.linspace(reach[0], reach[1], 64)
    grid = np.stack([ground(np.full_like(a, q), a) if face != "back" else ground(a, np.full_like(a, q)) for q in steps], 1)
    grid = np.maximum.accumulate(grid, 1)
    first = np.argmax(grid >= np.minimum(h, grid[:, -1] - .02)[:, None], 1)
    k = np.clip(first, 1, 63)
    g0, g1 = grid[np.arange(len(a)), k - 1], grid[np.arange(len(a)), k]
    across = steps[k - 1] + (steps[k] - steps[k - 1]) * np.clip((h - g0) / np.maximum(g1 - g0, 1e-3), 0, 1)
    top = grid[:, -1]
    out = d + brow * STEP(.45, .85, v)
    out *= STEP(heights[0] + .1, heights[0] + 2.4, h)
    hide = np.minimum.reduce([STEP(0, .05, u), STEP(1, .95, u), STEP(0, .04, v)])
    out = out * hide - 1.1 * (1 - hide)
    h = np.minimum(h, top + .5 * np.clip(d, 0, 1.6))
    toward = {"west": np.array([1, 0]), "east": np.array([-1, 0]), "back": np.array([0, 1])}[face]
    side, up = .88, .47
    p = np.empty_like(s.v)
    p[:, 1] = h + out * up
    if face == "back":
        p[:, 0], p[:, 2] = a, across + out * side * toward[1]
    else:
        p[:, 0], p[:, 2] = across + out * side * toward[0], a
    i = s.i[keep[s.i].all(1)]
    # Whichever way the bending turned it, the picture faces out
    n = normals(p, i)
    want = np.array([toward[0], .3, toward[1]])
    if (n @ want).mean() < 0:
        i = i[:, ::-1]; n = normals(p, i)
    used, inv = np.unique(i, return_inverse=True)
    return Part(s.mat, p[used], n[used], s.uv[used], inv.reshape(-1, 3))


def lie(asset, mat, tris, spots, seed, sunk=.42, flat=.8):
    """One stone many times on the level's own ground. spots: x, z, radius."""
    rng, ground, out = np.random.default_rng(seed), station_ground(), []
    base = one(scan(asset, mat)).thin(tris)
    base = base.move(at=-(base.v.min(0) + base.v.max(0)) / 2)
    base = base.move(scale=2 / np.ptp(base.v, axis=0).max(), at=(0, 0, 0))
    x, z, r = np.array(spots).T
    y = ground(x, z)
    for x, y, z, r in zip(x, y, z, r):
        out.append(base.move(euler(*(rng.uniform(-14, 14), rng.uniform(0, 360), rng.uniform(-14, 14)))).move(scale=r * rng.uniform(.8, 1.2, 3) * (1, flat, 1), at=(x, y + r * flat * (.5 - sunk) * .6, z)))
    return one(out)


def points():
    """Where the headlands run into the sea: fallen rock in place of a bare slope."""
    rng, spots = np.random.default_rng(21), []
    for side in (-1, 1):
        for _ in range(64):
            z = rng.uniform(49, 67); x = side * rng.uniform(27.5 + max(0, 53 - z) * 1.2, 55)
            spots.append((x, z, rng.uniform(.5, 1.1) * (2.1 if rng.random() < .3 else 1)))
    return spots


def strand():
    """Stones the size of a fist to a head, in drifts along the old tide lines."""
    rng, spots = np.random.default_rng(22), []
    for k in range(34):
        x = rng.uniform(-24, 24)
        z = 55 + 3 * math.sin(x / 9 + .6) + rng.choice([-1.2, -5.5, -10]) + rng.normal(0, .5)
        if abs(x) < 3.2 and z > 44:
            continue
        for _ in range(rng.integers(5, 12)):
            spots.append((x + rng.normal(0, 1.1), z + rng.normal(0, .35), rng.uniform(.05, .15)))
    # There the sand has been carved away since
    return [s for s in spots if not (-24.5 < s[0] < -19.8 and 46.2 < s[1] < 47.5)]


LEVEL = {
    "l1_station/crags_points": lambda: [lie("namaqualand_boulder_04", "scan_boulder_e", 520, points()[::2], 5), lie("boulder_01", "scan_boulder_b", 420, points()[1::2], 6)],
    "l1_station/strand": lambda: [lie("namaqualand_boulder_06", "scan_boulder_d", 90, strand(), 7)],
    "l1_station/crags_west": lambda: [one([drape("coastal_cliff_02", 46000, "west", (43.6, 7.0), (.9, 9.6), (-23.6, -33.4), 1.1)])],
    "l1_station/crags_cave": lambda: [drape("namaqualand_cliff_01", 14000, "west", (53.0, 42.6), (4.3, 9.6), (-23.6, -33.4), .7)],
    "l1_station/crags_east": lambda: [one([drape("coastal_cliff_02", 24000, "east", (7.0, 24.0), (.9, 9.2), (24.6, 34.4), 1.0, part=(0, .5)),
        drape("coastal_cliff_02", 24000, "east", (43.0, 53.0), (.9, 8.6), (24.6, 34.4), 1.0, part=(.5, .85))])],
    "l1_station/crags_back": lambda: [one([drape("namaqualand_cliff_02", 24000, "back", (-36.0, -16.2), (.9, 13.6), (5.6, 2.6), .8), drape("namaqualand_cliff_02", 24000, "back", (20.2, 38.0), (.9, 13.6), (5.6, 2.6), .8, flip=True),
        drape("namaqualand_cliff_02", 24000, "back", (-17.0, 21.0), (8.4, 13.8), (5.6, 2.6), .7)])],
}
PIECES.update(LEVEL)


if __name__ == "__main__":
    out = export.BUILD / "scans"
    blob, table = export.Blob(out / "kit.bin"), {}
    for name in sys.argv[2:] or PIECES:
        # A name that is no scan is a piece of the kit, to have one made anew without the rest
        parts = PIECES[name]() if name in PIECES else ours(__import__("kit").build(name)[0])
        table[name] = [blob.surface(p.mat, p.v, p.n, p.c, p.i, p.uv) for p in parts]
        v = np.vstack([p.v for p in parts])
        print(f"{name:14s} {sum(len(p.i) for p in parts):6d} tris  {v.min(0).round(2)} {v.max(0).round(2)}  {[p.mat for p in parts]}")
    blob.f.close()
    (out / "kit.json").write_text(json.dumps(table))
