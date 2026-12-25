"""Scanned CC0 models (docs/ASSETS.md) cut, fitted and thinned to stand in for kit pieces of the same name.
Each keeps the outline of the piece it replaces, whose collision stays. Written like the raw kit, for adopt_scans.gd.
A level's own rock is in its folder: levels/<id>/scans.py has pieces(S), S being this module, and gives {name: function} (docs/LOOK.md).

  scan_models.py <scans folder> [piece | <level id> | <level id>/<piece> ...]
"""
import fnmatch
import importlib.util
import json
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

import broken
import crags
import export
import fittings
import joinery
import machines
import openings
import overhead
import passages
import steelware
import track
import smalls
import stores
import tiling
from meshes import simplify
from solids import Mesh, euler, icosphere, look_basis, normals, smooth_path, yaw_matrix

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


def ours(mesh, theme=""):
    """Something built with solids.py, to go beside a scan. The artist's materials (mat_*) want a UV: one is two metres, laid on along the axes."""
    out = []
    # Part by part: a pipe brings its own, the bracket beside it has none
    for m, items in mesh.parts.items():
        for j, (v, n, c, uv, i) in enumerate(items):
            if m.startswith("mat_") and not np.any(uv):
                k = np.abs(n).argmax(1)
                items[j] = v, n, c, (np.where((k == 0)[:, None], v[:, [2, 1]], np.where((k == 1)[:, None], v[:, [0, 2]], v[:, [0, 1]])) * (.5, -.5)).astype(np.float32), i
    for m, v, n, c, uv, i in mesh.surfaces():
        name = PAINTS.get(theme, {}).get(m, m)
        if not name.startswith("mat_"):  # to station.gdshader this is how hollow it is, not where water ran
            c = c.copy(); c[:, 3] = np.where(m.startswith("mat_"), 1.0, c[:, 3])
        out.append(Part(name, v, n, uv if uv is not None else np.zeros((len(v), 2)), i, c))
    return out


# adopt_kit.gd's THEMES
PAINTS = {k: dict(zip((fittings.TEAL, fittings.CREAM), v)) for k, v in {
    "teal": (fittings.TEAL, fittings.CREAM), "green": ("mat_lower-green", "mat_upper-mint"), "mustard": ("mat_lower-mustard", fittings.CREAM), "red": ("mat_steel_painted_red", "mat_steel_painted_grey"),
    "orange": ("mat_lower-orange", "mat_steel_painted_grey"), "raw": (fittings.BARE, "mat_steel_painted_grey"), "white": ("tile_green", "tile_white")}.items()}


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


def scatter(asset, mat, spots, tris, seed):
    """One stone many times, each turned, squashed and sunk in its own way."""
    rng, base, out = np.random.default_rng(seed), one(scan(asset, mat)).thin(tris), []
    base = base.move(scale=1 / np.ptp(base.v, axis=0).max(), at=(0, 0, 0))
    base = base.move(at=-(base.v.min(0) + base.v.max(0)) / 2)
    for x, y, z, r in spots:
        out.append(base.move(euler(*rng.uniform((-60, 0, -60), (60, 360, 60)))).move(scale=1.35 * 2 * r * rng.uniform(.8, 1.2, 3) * (1, .8, 1), at=(x, y, z)))
    return one(out)


@piece
def pebbles():
    rng, spots = np.random.default_rng(5), []
    for k in range(13):
        r = rng.uniform(.03, .10) * (1.3 if k == 0 else 1)
        spots.append((rng.uniform(-.42, .42), r * .25, rng.uniform(-.48, .32), r))
    return [scatter("namaqualand_boulder_06", "scan_boulder_d", spots, 130, 8)]


@piece
def rubble_rock():
    """A heap of boulders for caves, in the outline and shape of `rubble`, which is what falls from a building."""
    rng, spots = np.random.default_rng(12), []
    for k in range(17):
        a, d, r = rng.uniform(0, 6.283), .62 * math.sqrt(k / 17), rng.uniform(.13, .30) * (1.15 - k / 34)
        spots.append((d * math.cos(a) + .04, max(.05, .42 - d * .6) * rng.uniform(.5, 1.1), d * math.sin(a), r))
    return [scatter("namaqualand_boulder_04", "scan_boulder_e", spots, 420, 3).fit((-.82, -.10, -.89), (.90, .80, .82))]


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


# ---- Boards: every plank of the scanned pier is a different one ----------------------------------
_planks = []


def boards(tris, mat="scan_board"):
    """Returns a maker of boards: lo, hi, the axis it runs along, the way its good face looks (1 up, -3 towards -z)."""
    if not _planks:
        for p in one(pier("planks")).loose():
            _planks.append(p)
    count, cache = [0], {}

    def make(lo, hi, along, out):
        k = count[0] = count[0] + 1
        q = (k * 7 + k // 5) % len(_planks)
        if q not in cache:
            cache[q] = _planks[q].thin(tris)
        a, o = np.eye(3)[along] * (1 if k % 2 else -1), np.eye(3)[abs(out) - 1] * (1 if out > 0 else -1)
        turned = cache[q].move(np.stack([a, o, np.cross(a, o)], 1)).fit(lo, hi)
        return Part(mat, turned.v, turned.n, turned.uv, turned.i, turned.c)
    return make


def crate(m, w, h, d, rows, seed, at=(0, 0, 0), yaw=0, tris=70, handles=True):
    """A packing case: boards with daylight between them on battens, nailed, banded, a rope at either end. m takes the ironwork."""
    make, wood, iron, rng = boards(tris), [], Mesh(), np.random.default_rng(seed)
    x, z, t, bat = w / 2, d / 2, .021, .075
    fittings.plain(iron, "wood_dark", (-x + .07, .03, -z + .07), (x - .07, h - .05, z - .07), 0, .95)
    y0, y1 = .012, h - .030
    step = (y1 - y0) / rows
    slack = lambda: rng.uniform(.002, .007)
    for r in range(rows):
        a, b = y0 + r * step + slack(), y0 + (r + 1) * step - slack()
        for s in (-1, 1):
            f = s * (z - .0235)
            wood.append(make((-x + .008 + slack(), a, min(f, f - s * t)), (x - .008 - slack(), b, max(f, f - s * t)), 0, 3 * s))
            g = s * (x - .010)
            wood.append(make((min(g, g - s * t), a, -z + .047), (max(g, g - s * t), b, z - .047), 2, s))
    for s in (-1, 1):  # battens
        for q in (-1, 1):
            f = s * z
            wood.append(make((q * (x - bat / 2 - .004) - bat / 2, .004, min(f, f - s * .0225)), (q * (x - bat / 2 - .004) + bat / 2, h - .028, max(f, f - s * .0225)), 1, 3 * s))
            for r in range(rows):
                for e in (-.018, .018):
                    fittings.screw(iron, (q * (x - bat / 2 - .004) + e, y0 + (r + .5) * step + e * .7, f), "z" if s > 0 else "-z", .0045, "mat_rust")
    n = max(3, round(d / .19))
    for r in range(n):
        a, b = -z + d * r / n + slack(), -z + d * (r + 1) / n - slack()
        wood.append(make((-x - .002, h - .024 - .003 * (r % 2), a), (x + .002, h, b), 0, 2))
        for q in (-1, 1):
            for e in (-.03, .03):
                fittings.screw(iron, (q * (x - .045), h - .001, (a + b) / 2 + e), "y", .0045, "mat_rust")
    # Steel band round each end, with its seal
    for q in (-1, 1):
        c = q * (x - bat - .050)
        for lo, hi in (((c - .010, .004, -z + .0205), (c + .010, h, -z + .0225)), ((c - .010, .004, z - .0225), (c + .010, h, z - .0205)), ((c - .010, h, -z + .02), (c + .010, h + .0018, z - .02))):
            fittings.plain(iron, "mat_rust", lo, hi, .4, .2)
        iron.box("mat_rust", (.028, .030, .006), (c, h * .62, -z + .020), bevel=.002, wear=.6)
        if handles:
            g = q * (x - .008)
            iron.tube("rope", fittings.fillet([(g - q * .02, h * .70, -.105), (g + q * .010, h * .70, -.105), (g + q * .012, h * .56, -.06), (g + q * .014, h * .56, .06), (g + q * .010, h * .70, .105), (g - q * .02, h * .70, .105)], .04, 4), .0085, 7)
    rot = euler(0, yaw, 0)
    m.merge(iron, at, rot)
    return [p.move(rot, at) for p in wood]


@piece
def crate_wood():
    m = Mesh(); wood = crate(m, 1.12, .90, .928, 5, 1)
    return [one(wood)] + ours(m)


@piece
def crate_wood_small():
    m = Mesh(); wood = crate(m, .64, .45, .528, 3, 2)
    return [one(wood)] + ours(m)


@piece
def crate_stack():
    m = Mesh()
    # The two on top stand as the artist's did, whose labels stay
    wood = crate(m, 1.12, .90, .928, 5, 3, handles=False)
    for size, rows, seed, at, yaw in STACK:
        wood += crate(m, *size, rows, seed, at, yaw, 60)
    return [one(wood)] + ours(m)


STACK = [((.77, .50, .728), 4, 4, (-.18, .90, -.04), 9), ((.578, .40, .488), 3, 5, (-.12, 1.40, -.02), -14)]


@piece
def table_mess():
    m, seats = fittings.table_mess(boards(150, "scan_seat")); return [one(seats)] + ours(m)


@piece
def bench():
    m, seats = fittings.bench(boards(170, "scan_seat")); return [one(seats)] + ours(m)


@piece
def pallet():
    m, wood = stores.pallet(boards(90)); return [one(wood)] + ours(m)


@piece
def barrel_group():
    m, wood = stores.barrel_group(boards(90)); return [one(wood)] + ours(m)


@piece
def tin():
    m = Mesh(); tinned(m, 1, 0, 0, 0, .6, .0405, .110); return ours(m)


@piece
def table_long():
    return ours(fittings.table_long())


@piece
def counter():
    return ours(fittings.counter())


@piece
def stove():
    return ours(fittings.stove())


@piece
def reception_desk():
    m, wood = fittings.reception_desk(boards(90, "scan_seat")); return [one(wood)] + ours(m)


def thin_mesh(m, tris):
    """Fewer triangles for what was built finer than it need be, material by material."""
    parts = ours(m)
    total = sum(len(p.i) for p in parts)
    return [p if len(p.i) < 60 else p.thin(int(tris * len(p.i) / total)) for p in parts]


# ---- Mine track --------------------------------------------------------------------------------------
def laid(made):
    return [one(made[1])] + ours(made[0])


@piece
def rail_straight():
    return laid(track.straight(boards(90, "scan_sleeper"), 41, (-1.72, -1.02, -.29, .33, 1.06, 1.68)))


@piece
def rail_straight_b():
    """The same length with a joint in one rail, a sleeper that has slid and one that is short."""
    m, wood = track.straight(boards(90, "scan_sleeper"), 58, (-1.64, -1.08, -.41, .46, .97, 1.71), gone=3); track.joint(m, track.GAUGE, -.75)
    return laid((m, wood))


@piece
def rail_curve():
    return laid(track.curve(boards(90, "scan_sleeper"), 43, 2, (2, -2), 5, 1.15, 0, math.pi / 2, 1))


@piece
def rail_curve_wide():
    return laid(track.curve(boards(90, "scan_sleeper"), 47, 6, (6, 2), 14, 1.25, 0, math.pi / 2, -1))


@piece
def rail_buffer():
    return laid(track.buffer(boards(90, "scan_sleeper")))


# ---- What came down ------------------------------------------------------------------------------
@piece
def rubble():
    """A heap of slab and beam with its bars, on the grit that came with it."""
    m = Mesh(); top = broken.mound(m, "grit", 1.02, .34, 6)
    for k, (size, seed, flat, bars) in enumerate(broken.HEAP):
        at = broken.settled(f"heap{k}")
        broken.chunk(m, size, seed, "concrete", "concrete_broken", flat, bars=bars, at=at[3], rot=at[:3], step=.055 if k < 7 else .05)
    # The bars that held it together, torn out with it: out of the heap, up, and over where they gave way
    for x, z, a, long, lean, r in ((-.42, .10, 200, .95, .55, .010), (-.30, -.12, 150, .70, .25, .008), (.05, .16, 60, .62, .70, .008), (.18, -.10, 330, .88, .35, .010), (.44, .06, 20, .74, .60, .008), (.36, .24, 75, .46, .85, .008)):
        d = np.array([math.cos(math.radians(a)), 0, math.sin(math.radians(a))]); o = np.array([x, .06, z]); q = np.array([-d[2], 0, d[0]])
        m.tube("mat_rust", smooth_path([o, o + (0, long * .38, 0) + d * long * lean * .25, o + (0, long * .66, 0) + d * long * lean * .75 + q * .03, o + (0, long * .74, 0) + d * long * (lean + .30) + q * .09], .05), r, 7)
    broken.crumbs(m, ("concrete_broken", "concrete"), 60, 1.0, 9, top); broken.crumbs(m, ("grit", "grit", "concrete_broken"), 110, 1.28, 12, top, size=(.006, .02))
    return ours(m)


@piece
def debris():
    """What lies round about: splinters, flakes of paint and plaster, a bent bar, a bracket."""
    m, make, rng = Mesh(), boards(60), np.random.default_rng(21)
    broken.mound(m, "grit", .62, .012, 3, squash=.8); wood = []
    for k in range(6):
        l, a = rng.uniform(.16, .52), rng.uniform(0, 360)
        p = make((-l / 2, 0, -.028), (l / 2, rng.uniform(.012, .022), rng.uniform(.0, .03)), 0, 2)
        wood.append(p.move(euler(0, a, 0), (rng.uniform(-.5, .55), .006, rng.uniform(-.42, .55))))
    for k in range(9):
        s = rng.uniform(.07, .17)
        broken.chunk(m, (s, rng.uniform(.015, .04), s * rng.uniform(.6, 1)), 70 + k, ("concrete", "paint_cream")[k % 2], "concrete_broken", 2, step=.05, rough=.004, at=(rng.uniform(-.55, .6), .018, rng.uniform(-.45, .6)), rot=euler(rng.uniform(-5, 5), rng.uniform(0, 360), rng.uniform(-5, 5)))
    m.tube("mat_rust", smooth_path([(-.62, .012, .30), (-.25, .013, .12), (.02, .05, .10), (.35, .014, -.12), (.52, .013, -.35)], .05), .0075, 6)
    m.box("steel_galv", (.20, .003, .05), (.32, .010, .42), euler(3, 40, 2), bevel=.001); m.box("steel_galv", (.003, .045, .05), np.array((.32, .030, .42)) + euler(0, 40, 0) @ (.10, 0, 0), euler(3, 40, 2), bevel=.001)
    broken.crumbs(m, ("concrete_broken", "concrete", "paint_cream"), 46, .74, 5, size=(.008, .026)); broken.crumbs(m, ("grit",), 50, .8, 6, size=(.005, .014))
    return [one(wood)] + ours(m)


@piece
def rock_c():
    return [stone("namaqualand_boulder_03", "scan_boulder_c", 3600, "rock_c", euler(0, 40, 0))]


# ---- Cloth: settle.py let it fall ------------------------------------------------------------------
def draped(name, mat, tris, hem=.0045):
    """Both sides of a tarpaulin with its hem, thinned where it lies flat."""
    p = broken.settled(name).astype(float); nx, nz = p.shape[:2]
    p[..., 1] = np.maximum(p[..., 1], .004)
    m = Mesh()
    u, v = np.meshgrid(np.arange(nx) / (nx - 1), np.arange(nz) / (nz - 1), indexing="ij")
    edge = np.minimum.reduce([u * nx, (1 - u) * nx, v * nz, (1 - v) * nz])
    low = np.clip(1 - p[..., 1] / .05, 0, 1)
    fittings.sheet(m, mat, p, out=(0, 1, 0), wear=0, grime=.12 + .35 * low + .3 * (edge < 1.5))
    part = ours(m)[0]
    part = Part(mat, part.v, part.n, np.stack([u.ravel(), v.ravel()], 1), part.i, part.c)
    idx = simplify(part.v, part.i, .05, np.hstack([part.n * .35]), [.02] * 3, lock=True, tris=tris)
    use, inv = np.unique(idx, return_inverse=True)
    top = Part(mat, part.v[use], part.n[use], np.zeros((len(use), 2)), inv.reshape(-1, 3), part.c[use])
    under = Part(mat, top.v - top.n * hem, -top.n, top.uv, top.i[:, ::-1], np.clip(top.c + (0, .5, 0, 0), 0, 1))
    # The hem is folded over a rope; brass eyelets along it
    m = Mesh(); rim = np.vstack([p[:, 0], p[-1, 1:], p[-2::-1, -1], p[0, -2:0:-1]])
    m.tube(mat, rim[::2] + (0, .003, 0), .006, 6, closed=True, grime=.35)
    for e in range(4, len(rim), 13):
        c = rim[e]; q = p.reshape(-1, 3)[np.argsort(((p.reshape(-1, 3) - c) ** 2).sum(1))[:14]]
        n = np.linalg.svd(q - q.mean(0))[2][2]; n = n if n[1] > 0 else -n
        inward = q.mean(0) - c; inward /= max(np.linalg.norm(inward), 1e-6)
        m.lathe("brass", [(.007, .002), (.014, .0025), (.013, .005), (.008, .006), (.006, .002)], c + inward * .026 + n * .001, look_basis(n), 10, wear=.5)
    return [top, under] + ours(m)


@piece
def shroud():
    """Somebody under a tarpaulin. The boots are all that shows."""
    out = draped("shroud", "tarp", 5600)
    b = one([one(scan("rubber_boots", "scan_boots", lambda n, k=k: n == k, "rubber_boots_dirty")).thin(900) for k in ("rubber_boots_dirty_l", "rubber_boots_dirt_r")])
    feet = []
    for q, z, turn, lean in zip(b_split(b), (-.10, .10), (-14, 9), (-28, 34)):
        mid = (q.v.min(0) + q.v.max(0)) / 2
        # On its heel: sole towards +x, toe up
        q = q.move(at=(-mid[0], -q.v[:, 1].min(), -mid[2])).move(euler(-90, 0, 0)).move(euler(0, 90, 0))
        q = q.move(euler(lean, turn, 0))
        q = q.move(at=(.86 - q.v[:, 0].min() + .02, .004 - q.v[:, 1].min(), z - (q.v[:, 2].min() + q.v[:, 2].max()) / 2))
        feet.append(q)
    return out + [one(feet)]


def b_split(b):
    bodies = b.loose(); mid = [(p.v[:, 0].min() + p.v[:, 0].max()) / 2 for p in bodies]
    cut = np.mean([min(mid), max(mid)])
    return [one([p for p, x in zip(bodies, mid) if x < cut]), one([p for p, x in zip(bodies, mid) if x >= cut])]


@piece
def tarp_covered():
    return draped("covered", "tarp_olive", 6000)


# ---- Paper ---------------------------------------------------------------------------------------
# Spots on the artist's sheet of papers (mat_papers): u0, v0, u1, v1, width in metres
PRINTED = {"news": (.002, .002, .248, .342, .27), "rota": (.253, .002, .497, .342, .21), "letter": (.755, .605, .997, .745, .21), "lost": (.755, .408, .997, .60, .19), "words": (.253, .636, .497, .978, .21), "living": (.002, .636, .248, .978, .21), "home": (.503, .002, .745, .248, .25)}


def leaf(m, spot, x, z, turn, seed, y=.002, curl=.022, plain=None):
    """A sheet that has been wet, trodden on and dried."""
    rng = np.random.default_rng(seed); u0, v0, u1, v1, w = PRINTED[spot]; h = w * (v1 - v0) / (u1 - u0)
    nu, nv = 9, 12
    U, V = np.meshgrid(np.linspace(0, 1, nu), np.linspace(0, 1, nv), indexing="ij")
    X, Z = (U - .5) * w, (V - .5) * h
    a, b = rng.uniform(0, 6.283), rng.uniform(.35, .75)
    along = (X * math.cos(a) + Z * math.sin(a)) / (w * .6)
    Y = curl * np.clip(along - .15, 0, 1) ** 1.6 * 1.6 + .0022 * (1 + fittings.wave(X, Z, seed, .16, 3)) + .5 * curl * np.clip(-along - b, 0, 1)
    fold = np.abs(V - .5) < .06
    Y = Y + np.where(fold, .0025 * rng.choice([-0.5, 1.5]), 0)
    X = X * (1 - .02 * V) + rng.uniform(-.002, .002, X.shape) * (U % 1 == 0)
    p = np.stack([X, Y - Y.min() + y, Z], -1) @ yaw_matrix(turn).T + (x, 0, z)
    uv = np.stack([u0 + (u1 - u0) * U, v0 + (v1 - v0) * V], -1).reshape(-1, 2)
    g = .10 + .25 * np.clip(fittings.wave(X, Z, seed + 1, .2, 2), 0, 1)
    fittings.sheet(m, plain or "mat_papers", p, out=(0, 1, 0), grime=g, uv=None if plain else uv)
    fittings.sheet(m, "paper", p - (0, .0007, 0), out=(0, -1, 0), grime=.4)


@piece
def papers():
    m = Mesh()
    spots = (("news", -.02, -.16, 24, None), ("letter", .21, .10, -38, None), ("words", -.17, .17, 74, None), ("rota", .17, -.26, 160, "paper"), ("lost", .05, .30, 8, None), ("letter", -.12, -.02, 118, "paper"), ("rota", .30, -.10, 63, None))
    for k, (s, x, z, turn, plain) in enumerate(spots):
        leaf(m, s, x, z, turn, 40 + k, .0015 + .0022 * k, .020 + .008 * (k % 3), plain)
    # And one screwed up
    v, i = icosphere(2); r = np.random.default_rng(6); v = v * (.030 + .008 * r.uniform(-1, 1, len(v)))[:, None]
    n = normals(v, i); f = v[i]; fn = np.cross(f[:, 1] - f[:, 0], f[:, 2] - f[:, 0]); fn /= np.linalg.norm(fn, axis=1, keepdims=True); fn *= np.sign((fn * f.mean(1)).sum(1))[:, None]
    m.add("paper", (f + (-.30, .030, -.20)).reshape(-1, 3), np.repeat(fn, 3, 0), np.arange(len(f) * 3).reshape(-1, 3), 0, .2)
    return ours(m)


# ---- Shelves -------------------------------------------------------------------------------------
def tinned(m, k, x, y, z, turn, r=.037, h=.105):
    """A tin with one of the artist's labels: beans, peaches, tea, soup."""
    m.lathe("steel", [(r - .001, 0), (r + .001, .004), (r, .007)], (x, y, z), seg=14, wear=.5); m.lathe("steel", [(r, h - .007), (r + .001, h - .004), (r - .001, h), (r - .004, h - .003), (0, h - .003)], (x, y, z), seg=14, wear=.5)
    # The label goes round it twice, each time with its own beginning and end
    for half in (0, 1):
        a = np.linspace(0, math.pi, 9); U, V = np.meshgrid(a, np.array([.006, h - .006]), indexing="ij"); A = U + turn + half * math.pi
        p = np.stack([x + r * np.cos(A), y + V, z + r * np.sin(A)], -1); n = np.stack([np.cos(A), 0 * U, np.sin(A)], -1).reshape(-1, 3)
        uv = np.stack([.5 + .125 * (k % 4 + 1 - U / math.pi), np.where(V > h / 2, .902, .985)], -1).reshape(-1, 2)
        i = np.array([t for j in range(8) for t in ((2 * j, 2 * j + 1, 2 * j + 3), (2 * j, 2 * j + 3, 2 * j + 2))])
        m.add("mat_papers", p.reshape(-1, 3), n, fittings.face(p.reshape(-1, 3), n, i), 0, .25, uv=uv)


@piece
def shelf():
    """A scanned rack made as wide as the old one: its posts at the ends, its boards in two lengths, the second one up where the layouts put
    things. The middle of that board stays clear for them."""
    bodies, out, m, rng = one(scan("worn_metal_rack", "scan_rack")).loose(), [], Mesh(), np.random.default_rng(8)
    up, tall = 2.10 / 1.90, lambda y: y * 2.10 / 1.90 + .040 * (abs(y - .90) < .06)
    for p in bodies:
        x, y = p.v[:, 0].mean(), p.v[:, 1].mean()
        if np.ptp(p.v[:, 0]) > .7:  # a board: one length each side of the middle
            q = p.thin(150)
            for s in (-1, 1):
                r = q.move(euler(0, 0 if s > 0 else 180, 0)); c = (r.v.min(0) + r.v.max(0)) / 2; h = np.ptp(r.v[:, 1])
                out.append(r.fit((min(s * .002, s * .962), tall(y) - h / 2, -.272), (max(s * .002, s * .962), tall(y) + h / 2, .272)))
        else:
            s, post = 1 if x > 0 else -1, np.ptp(p.v[:, 1]) > 1
            q = p.thin(170 if post else 40); c = (q.v.min(0) + q.v.max(0)) / 2
            at = np.array([s * (.975 - (.46 - abs(c[0]))), tall(c[1]) if not post else 1.05, c[2] * .28 / .30])
            out.append(q.move(scale=(1, up if post else 1, 1), at=at - c * (1, up if post else 1, 1)))
    # A strip over the joint of each pair of boards, or small things in the middle would stand over a slit
    levels = sorted({round(float(o.v[:, 1].max()), 3) for o in out if np.ptp(o.v[:, 0]) > .7})
    assert len(levels) == 4, levels
    for y in levels:
        m.box("steel_dark", (.044, .004, .53), (0, y + .001, 0), bevel=.001, wear=.7, grime=.3)
    # Stays across the back
    for a, b in (((-.95, .12, .275), (.95, 1.98, .275)), ((.95, .12, .279), (-.95, 1.98, .279))):
        m.beam("steel_dark", a, b, (.022, .003), (0, 0, 1), bevel=.001, wear=.6, grime=.3)
    tops = levels
    box = one(scan("cardboard_box_01", "scan_box")).thin(620); box = box.move(at=-(box.v.min(0) + box.v.max(0)) / 2 * (1, 0, 1) - (0, box.v[:, 1].min(), 0))
    case = one(scan("vintage_suitcase", "scan_case", lambda n: "_02_" in n, "vintage_suitcase_02", "vintage_suitcase_02")).thin(900)
    case = case.move(euler(90, 0, 0)); case = case.move(at=-(case.v.min(0) + case.v.max(0)) / 2 * (1, 0, 1) - (0, case.v[:, 1].min(), 0))
    def put(p, x, y, z, turn, size=1.0):
        out.append(p.move(euler(0, turn, 0), scale=1).move(scale=size, at=(x, y, z)))
    put(box, -.62, tops[0], .0, 84, 1.0); put(box, -.17, tops[0], .02, 97, .82); put(case, .52, tops[0], .0, 4, .92); put(box, .60, tops[0] + .165 * .92, .0, 12, .55)
    put(box, -.70, tops[1], .0, 6, .86); put(box, .70, tops[2], .0, 92, .92); put(box, -.38, tops[2], -.01, 80, .74); put(box, -.55, tops[3], .02, 88, .70)
    for k in range(13):
        x, z = .52 + .088 * (k % 5) + rng.uniform(-.01, .01), -.17 + .095 * (k // 5) + rng.uniform(-.01, .01)
        tinned(m, k * 3 % 7, x, tops[1], z, rng.uniform(0, 6))
    for k in range(6):
        tinned(m, k % 4, .02 + .09 * (k % 3) + rng.uniform(-.01, .01), tops[2], -.10 + .11 * (k // 3), rng.uniform(0, 6))
    x = -.93
    for k in range(9):  # files standing together, the last one leaning
        t = rng.uniform(.03, .055); m.box(("paint_red", "paint_teal", "cardboard", "paint_mustard")[int(rng.integers(4))], (t - .003, rng.uniform(.24, .30), .22), (x + t / 2, tops[2] + .15, .03), euler(0, 0, 0 if k < 8 else -9), bevel=.002, wear=.4, grime=.35); x += t
        if x > -.60:
            break
    for x, r in ((.30, .055), (.45, .048)):  # a jug and a jar at the top
        m.lathe("steel_galv" if r > .05 else "ceramic", [(0, .002), (r, 0), (r + .004, .01), (r, .14), (r * .7, .17), (r * .72, .20), (r * .66, .20), (r * .62, .17), (0, .17)], (x, tops[3], .04), seg=18, wear=.4, grime=.4)
    return [one([p for p in out if p.mat == t]) for t in ("scan_rack", "scan_box", "scan_case")] + ours(m)


# ---- Station Nine's headlands ------------------------------------------------------------------
# Scanned sea cliffs bent over the steep faces of the level's own rock, which stays underneath: it keeps the collision and shows between them.
# Nothing here comes near the player: a face starts a metre above the beach and stands out only from there up.
STEP = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((np.asarray(v, float) - a) / (b - a), 0, 1))


def drape(ground, asset, tris, face, along, heights, reach, brow=1.0, relief=1.0, flip=False, part=(0, 1), stem=None):
    """A scanned cliff on open ground, whose height is ground(x, z). face: "west", "east" (a wall along z) or "back" (a wall along x). along: from, to. heights: from, to. reach: where the slope begins and ends."""
    s = one(scan(asset, "scan_" + asset, stem=stem)).thin(tris)
    u, v, d, keep = crags.relief(s, part, flip)
    d = np.clip(d * relief, -1.2, 2.6)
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


def lie(ground, asset, mat, tris, spots, seed, sunk=.42, flat=.8):
    """One stone many times on ground(x, z). spots: x, z, radius."""
    rng, out = np.random.default_rng(seed), []
    base = one(scan(asset, mat)).thin(tris)
    base = base.move(at=-(base.v.min(0) + base.v.max(0)) / 2)
    base = base.move(scale=2 / np.ptp(base.v, axis=0).max(), at=(0, 0, 0))
    x, z, r = np.array(spots).T
    y = ground(x, z)
    for x, y, z, r in zip(x, y, z, r):
        out.append(base.move(euler(*(rng.uniform(-14, 14), rng.uniform(0, 360), rng.uniform(-14, 14)))).move(scale=r * rng.uniform(.8, 1.2, 3) * (1, flat, 1), at=(x, y + r * flat * (.5 - sunk) * .6, z)))
    return one(out)


# Walls come three ways, name, name_b and name_c, and panels two rare ways more, _d and _e; cavekit.py deals them out
for _n, _f in fittings.WALLS.items():
    for _v, _tail in enumerate(fittings.TAILS[:fittings.COMMON if _n in ("wall_concrete", "wall_pipe") else None]):
        for _t in ("", *PAINTS) if _n in ("wall_panel", "wall_pipe") or (_n == "wall_upper" and not _v) else ("",):
            PIECES[_n + _tail + ("@" + _t if _t else "")] = lambda f=_f, v=_v, t=_t: ours(f(v), t)
for _t in ("", *PAINTS):
    PIECES["wall_door" + ("@" + _t if _t else "")] = lambda t=_t: ours(joinery.wall_door(), t)
for _n, _f in {**steelware.PIECES, **joinery.PIECES, **tiling.PIECES, **overhead.PIECES, **smalls.PIECES, **stores.PIECES, **machines.PIECES}.items():
    PIECES[_n] = lambda f=_f: ours(f())
for _n, _f in {**passages.PIECES, **openings.PIECES}.items():
    for _t in passages.THEMES:
        PIECES[_n + ("@" + _t if _t else "")] = lambda f=_f, t=_t: ours(f(), t)
# Tiles: sound, a few gone, a bare patch, and the two under the hole in the roof
for _v, _tail in enumerate(fittings.TAILS):
    PIECES["floor_lino" + _tail] = lambda v=_v: ours(fittings.floor_lino(v))
# Curtains: canvas in the camps; round the beds hospital cloth, one torn and one whole
for _v, _tail in enumerate(("", "_b", "_c")):
    PIECES["tarp_hanging" + _tail] = lambda v=_v: ours(tiling.tarp_hanging(v))


if __name__ == "__main__":
    out = export.BUILD / "scans"
    blob, table = export.Blob(out / "kit.bin"), {}
    # wall_* takes in every wall
    asked = [n for a in sys.argv[2:] for n in (fnmatch.filter(PIECES, a) or [a])] or [*PIECES, *(f.parent.name for f in sorted(crags.LEVELS.glob("*/scans.py")))]
    for id in {n.split("/")[0] for n in asked if (crags.LEVELS / n.split("/")[0] / "scans.py").exists()}:
        spec = importlib.util.spec_from_file_location(id + "_scans", crags.LEVELS / id / "scans.py")
        mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
        own = {f"{id}/{n}": f for n, f in mod.pieces(sys.modules[__name__]).items()}
        PIECES.update(own)
        asked = [q for n in asked for q in (own if n == id else [n])]
    for name in asked:
        # A name that is no scan is a piece of the kit, to have one made anew without the rest
        parts = PIECES[name]() if name in PIECES else ours(__import__("kit").build(name)[0])
        table[name] = [blob.surface(p.mat, p.v, p.n, p.c, p.i, p.uv) for p in parts]
        v = np.vstack([p.v for p in parts])
        print(f"{name:14s} {sum(len(p.i) for p in parts):6d} tris  {v.min(0).round(2)} {v.max(0).round(2)}  {[p.mat for p in parts]}")
    blob.f.close()
    (out / "kit.json").write_text(json.dumps(table))
