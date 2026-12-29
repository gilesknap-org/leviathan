"""Authoring API and builder for levels. See deep/docs/WORLD.md.

A level's layout.py makes a Level, carves it, dresses it and calls nothing else; build.py does the rest.
Metres, +Y up. Station rooms sit on a 4 m grid. Yaw is Godot's: 0 faces -Z, 90 faces -X, 180 faces +Z, -90 faces +X.
"""
import json
import math
import time
from pathlib import Path

import numpy as np
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
from skimage import measure

import field
import kit
import sets
import solids
from field import BOX, CARVE, CYLINDER, ELLIPSOID, FILL, NONE, SEGMENT, TERRAIN, WIDTH, P
from meshes import simplify

GRID = 4.0
LOOSE = 0.4          # cubic metres: a smaller piece of rock that hangs free is left out, unless a level says otherwise
FACING = {"n": 0.0, "w": 90.0, "s": 180.0, "e": -90.0}


# What else is made more than one way, and how often each turns up
MIX = {"floor_lino": ("", "_b", "", "", "_c", "", "_b", "", ""), "floor_plate": ("", "_c", "", "_b", "_c", ""), "floor_concrete": ("", "_b", "_c", "", "_c", ""),
    "ceil_panel": ("", "_b", "", "_c", "_b", ""), "ceil_light": ("", "_b"), "ceil_pipe": ("", "_b", "_b", ""), "corner": ("", "", "_b", ""), "corner_upper": ("", "", "_b", ""), "corridor_straight": ("", "_b")}
RARE = {"wall_panel": {1: "_e", 4: "_d", 7: "_e"}, "wall_upper": {1: "_e", 4: "_d", 7: "_e"}}


def varied(name, k, rare=False):
    """Walls made three ways (fittings.py) take turns, so that no two alike stand side by side. rare: here there may be a panel gone or bent."""
    base, at, theme = name.partition("@")
    if base == "ceil_panel":            # bare steel and concrete, whatever colour the walls are
        at = theme = ""
    if base in MIX:
        return base + MIX[base][k % len(MIX[base])] + at + theme
    odd = RARE.get(base, {}).get(k % 9)
    if rare and odd:
        return base + odd + at + theme
    return base + ("", "_b", "_c", "", "_c", "_b")[k % 6] * (base in ("wall_panel", "wall_pipe", "wall_upper", "wall_concrete")) + at + theme


def in_front(L, x, y, z):
    """Whether something hangs on, or stands before, the four metres of wall whose middle is at (x, z)."""
    hung = [(p["name"], p["pos"]) for p in L.pieces if p["name"].startswith(("sign", "poster", "notice", "clock", "fan_", "switchboard", "medicine", "string_lights", "vent_grille", "speaker", "stove"))]
    hung += [("", d["pos"]) for d in L.decals if d["facing"] != "down"] + [("", n["pos"]) for n in L.nodes if n["type"] in ("PaperNote", "PuzzleHost")]
    hung += [("", next(iter(c["mesh"].parts.values()))[0][0].mean(0)) for c in L.custom if c["name"] in ("Sign", "Name")]
    return any(abs(p[0] - x) < 2.3 and abs(p[2] - z) < 2.3 and y - .3 < p[1] < y + 4 for _, p in hung)


def signed(L, x, y, z):
    """Whether a sign hangs close under the ceiling tile at (x, y, z), where pipes would run across its words."""
    hung = [next(iter(c["mesh"].parts.values()))[0][0].mean(0) for c in L.custom if c["name"] in ("Sign", "Name")] + [p["pos"] for p in L.pieces if p["name"].startswith("sign")]
    return any(abs(p[0] - x) < 2.6 and abs(p[2] - z) < 2.6 and y - 1.3 < p[1] < y for p in hung)


class Level:
    def __init__(self, id, title="", seed=1, voxel=0.25, cell=20.0):
        self.id, self.title, self.seed, self.voxel, self.cell = id, title, seed, voxel, cell
        self.prims, self.boxes = [], []          # organic table rows and their bounds
        self.late, self._without = [], ()        # those of them that core() put in, and those not to look at just now
        self.hards = []                          # station boxes: lo, hi, op
        self.heights, self.height_info = np.zeros((2, 2), np.float32), (0.0, 0.0, 1.0)
        self.rooms, self.openings = [], []
        self.pieces, self.colliders = [], []     # kit placements; plain box colliders
        self.lights, self.waters, self.decals, self.nodes, self.scatters = [], [], [], [], []
        self.custom, self.marks, self.floors, self.links, self.rope_rails = [], [], [], [], []
        self.loose = LOOSE                       # and its measure in this level
        self.crags = []                          # scanned rock laid over the level's own
        self.puzzles, self.paths = [], []        # quiet rooms; walking lines: a, b, half width
        self.settings = {"environment": "station"}
        self.views, self.looks, self.occluders, self.ramps, self.halls = [], [], [], [], {}
        self.windows, self.doorways, self.rooting = [], [], []
        self.rng = np.random.default_rng(seed)

    # ---- Rock ------------------------------------------------------------------------------
    def _prim(self, kind, op, params, lo, hi, blend=1.0, rough=1.0, wet=0.25, flesh=0.0, mineral=0.0):
        row = np.zeros(WIDTH, np.float32)
        row[:7] = kind, op, max(blend, 0.05), rough, wet, flesh, mineral
        row[P:P + len(params)] = params
        self.prims.append(row)
        pad = 1.0 + blend
        self.boxes.append((np.asarray(lo, float) - pad, np.asarray(hi, float) + pad))

    def chamber(self, pos, size, floor=None, yaw=0.0, op=CARVE, **look):
        """Ellipsoid cave. size: radii (x, y, z). floor: absolute height of the flat ground."""
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        r = max(size[0], size[2])
        lo = (pos[0] - r, pos[1] - size[1], pos[2] - r); hi = (pos[0] + r, pos[1] + size[1], pos[2] + r)
        self._prim(ELLIPSOID, op, [*pos, *size, NONE if floor is None else floor, c, s], lo, hi, **look)

    def hall(self, pos, size, floor=None, yaw=0.0, round=1.5, op=CARVE, **look):
        """Box cave with rounded corners. size: half extents."""
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        r = math.hypot(size[0], size[2])
        self._prim(BOX, op, [*pos, *size, NONE if floor is None else floor, c, s, round],
            (pos[0] - r, pos[1] - size[1], pos[2] - r), (pos[0] + r, pos[1] + size[1], pos[2] + r), **look)

    def tunnel(self, points, radius=1.8, stretch=1.15, floor=1.2, smooth=True, op=CARVE, **look):
        """Passage along points on the *floor*. A point may carry its own radius: (x, y, z, r).
        floor: how far the ground sits below the centre line, None for a round bore."""
        p = np.array([(*q, radius) if len(q) == 3 else q for q in points], float)
        lift = floor if floor is not None else 0.0
        if smooth:
            p = solids.smooth_path(p, 2.0)
        for a, b in zip(p, p[1:]):
            steep = float(abs(b[1] - a[1]) > 1.2 * math.hypot(b[0] - a[0], b[2] - a[2]))
            r = max(a[3], b[3]) * max(1, stretch)
            if op == CARVE and floor is not None and not steep:
                self.paths.append((*a[:3], *b[:3], 0.42 * min(a[3], b[3])))
            aa, bb = a[:3] + (0, lift, 0), b[:3] + (0, lift, 0)
            self._prim(SEGMENT, op, [*aa, *bb, a[3], b[3], stretch, NONE if floor is None or steep else lift, steep],
                np.minimum(aa, bb) - r, np.maximum(aa, bb) + r, **look)

    def shaft(self, x, z, radius, y0, y1, top_radius=None, floor=True, op=CARVE, **look):
        top = top_radius or radius
        r = max(radius, top)
        self._prim(CYLINDER, op, [x, 0, z, radius, y0 - (1 if floor else 0), y1, y0 if floor else NONE, 0, 0, top],
            (x - r, y0 - 1, z - r), (x + r, y1, z + r), **look)

    def terrain(self, bounds, height, step=0.5, **look):
        """Open sky above height(x, z), a numpy function. bounds: x0, z0, x1, z1."""
        x0, z0, x1, z1 = bounds
        xs, zs = np.arange(x0, x1 + step, step), np.arange(z0, z1 + step, step)
        X, Z = np.meshgrid(xs, zs, indexing="ij")
        self.heights = height(X, Z).astype(np.float32)
        self.height_info = (x0, z0, step)
        self.ground = bounds
        self._prim(TERRAIN, CARVE, [], (x0, self.heights.min(), z0), (x1, self.heights.max() + 2, z1), **look)

    def ledge(self, a, b, width=2.0, thick=1.2, **look):
        """Solid shelf from a to b whose top is at the given heights."""
        n = max(1, int(math.dist(a, b) / 2))
        for i in range(n):
            p, q = np.array(a) + (np.array(b) - a) * i / n, np.array(a) + (np.array(b) - a) * (i + 1) / n
            c = (p + q) / 2 - (0, thick / 2, 0)
            yaw = -math.degrees(math.atan2(q[2] - p[2], q[0] - p[0]))
            self.hall(c, (math.dist(p, q) / 2 + 0.3, thick / 2, width / 2), yaw=-yaw, round=0.35, op=FILL, blend=look.get("blend", 0.5),
                **{k: v for k, v in look.items() if k != "blend"})

    def pillar(self, x, z, y0, y1, radius=1.0, waist=0.75, **look):
        for a, b, r0, r1 in ((y0 - 1, (y0 + y1) / 2, radius * 1.3, radius * waist), ((y0 + y1) / 2, y1 + 1, radius * waist, radius * 1.4)):
            self._prim(SEGMENT, FILL, [x, a, z, x + 0.01, b, z, r0, r1, 1.0, NONE, 1.0], (x - 2 * radius, a, z - 2 * radius),
                (x + 2 * radius, b, z + 2 * radius), **{"blend": 1.4, **look})

    def core(self, x, z, y0, y1, radius=1.0, **look):
        """Rock through a thin place that came out broken. Put in later than all else: the loose stones lie where they lay without it."""
        self.late.append(len(self.prims))
        self._prim(SEGMENT, FILL, [x, y0, z, x + 0.01, y1, z, radius, radius, 1.0, NONE, 1.0], (x - radius, y0 - radius, z - radius),
            (x + radius, y1 + radius, z + radius), **{"blend": 0.5, "rough": 0.3, **look})

    def bank(self, a, b, radius=5.0, **look):
        """A low back of rock across a floor, its top along a to b. The greater the radius, the gentler it is to walk over. Put in late, as a core is."""
        a, b = np.array(a, float) - (0, radius, 0), np.array(b, float) - (0, radius, 0)
        self.late.append(len(self.prims))
        self._prim(SEGMENT, FILL, [*a, *b, radius, radius, 1.0, NONE, 0.0], np.minimum(a, b) - radius, np.maximum(a, b) + radius, **{"blend": 1.0, "rough": 0.3, **look})

    def arch(self, a, b, rise, radius=0.8, **look):
        """Natural arch of rock springing from a to b."""
        a, b = np.array(a, float), np.array(b, float)
        t = np.linspace(0, 1, 9)
        pts = [(*(a + (b - a) * u + (0, rise * math.sin(math.pi * u), 0)), radius * (1.25 - 0.4 * math.sin(math.pi * u))) for u in t]
        self.tunnel(pts, floor=None, stretch=1.0, smooth=False, op=FILL, **{"blend": 1.0, **look})

    def path(self, *points, width=1.4):
        """Where feet go on a cave floor: worn smooth, clear of scatter. Tunnels bring their own; draw the lines that join them across chambers."""
        p = solids.smooth_path(np.array(points, float), 1.0) if len(points) > 2 else np.array(points, float)
        self.paths += [(*a, *b, width / 2) for a, b in zip(p, p[1:])]

    def carve_box(self, lo, hi):
        self.hards.append([*lo, *hi, CARVE])

    def window(self, lo, hi):
        """The rock hides nothing that is seen through this box. For a hole in a wall that the rock ends behind: its outline runs across there,
        and up close it would take away all that lies beyond."""
        self.windows.append((lo, hi))

    def doorway(self, lo, hi):
        """No rock at all in this box: carved room ends in a skin of rock, and here one walks on through it into a room that was never carved."""
        self.doorways.append((lo, hi)); self.window(lo, hi)

    def fill_box(self, lo, hi):
        self.hards.append([*lo, *hi, FILL])

    # ---- Station ---------------------------------------------------------------------------
    def room(self, name, x0, z0, x1, z1, y=0.0, h=4.0, wall="wall_panel", floor="floor_plate", ceil="ceil_panel",
             upper=None, skip=(), carve=True, corners=True, margin=0.35, circuit="", lit=1.0, lamp=None):
        """Rectangle on the 4 m grid. wall, floor, ceil: a piece name or {name: weight}. h: a multiple of 4. floor may also be a function (column, row) -> (piece, yaw), for laid-out floors.
        skip: edges left as bare rock, from "nsew". Every ceil_light tile brings its own lamp: circuit ties them to a power
        circuit, lit is the share that works, lamp is a dict of LightFixture fields, or a function (x, z) -> dict."""
        assert all(abs(v / GRID - round(v / GRID)) < 1e-6 for v in (x0, z0, x1, z1)), f"{name} is off the grid"
        self.rooms.append(dict(name=name, x0=x0, z0=z0, x1=x1, z1=z1, y=y, h=h, wall=wall, floor=floor, ceil=ceil,
            upper=upper or ("wall_upper" if "wall_panel" in str(wall) else wall), skip=skip, corners=corners, circuit=circuit, lit=lit, lamp=lamp or {}))
        if carve:
            self.carve_box((x0 - margin, y - 0.3, z0 - margin), (x1 + margin, y + h + 0.35, z1 + margin))
        return self.rooms[-1]

    # leaf: frame piece, moving leaves (hinge offset of the left one), and the fields of Door
    LEAVES = {"door_bulkhead": dict(size=(2.0, 2.6, 0.46), slide=(-0.92, 0, 0), hinge=(0, 0, 0)),
        "door_blast": dict(size=(3.6, 3.2, 0.6), slide=(0, 0, 0), swing=100.0, hinge=(-1.76, 0, -0.22), open_time=1.6)}
    CLEAR = {"door": (2.0, 0, 2.6), "big": (3.6, 0, 3.2), "open": (3.0, 0, 3.1), "broken": (2.6, 0, 2.6), "gap": (4.0, 0, 4.0), "crawl": (1.2, 0, 1.2), "window": (2.6, 1.1, 2.8)}

    def door(self, x, z, axis, y=0.0, kind="door", depth=0.7, leaf=None, yaw=None, through=None, **node):
        """Opening in the wall segment centred on (x, z), in every room that shares it. axis: the direction the wall runs, "x" or "z".
        kind: door 2 x 2.6 m, big 3.6 x 3.2, open (corridor throat), window, broken, crawl (1.2 m vent), gap (no wall).
        leaf: "door_bulkhead" slides in a door, "door_blast" swings in a big one, toward -Z of its yaw. Other fields go to core/level/door.gd.
        through: where a crawl lets you stand up again, if not 1.2 m beyond the wall. Only the checker uses that link; enemies are too tall."""
        leaf = {"door_leaf": "door_bulkhead", "blast_door": "door_blast"}.get(leaf, leaf)
        kind = {"vent": "crawl"}.get(kind, "big" if leaf == "door_blast" else kind)
        self.openings.append(dict(x=x, z=z, axis=axis, y=y, kind=kind))
        if kind == "crawl":
            a, b = ((x, y, z - 1.2), (x, y, z + 1.2)) if axis == "x" else ((x - 1.2, y, z), (x + 1.2, y, z))
            if through:
                a, b = max((a, b), key=lambda p: math.dist(p, through)), through
            self.link(a, b, both=True, kind="crawl")
        wide, lo_y, hi_y = self.CLEAR.get(kind, (2.0, 0, 2.6)); w = wide / 2 + 0.05
        if axis == "x":
            self.carve_box((x - w, y + lo_y - 0.02, z - depth), (x + w, y + hi_y + 0.05, z + depth))
        else:
            self.carve_box((x - depth, y + lo_y - 0.02, z - w), (x + depth, y + hi_y + 0.05, z + w))
        if leaf:
            spec = dict(self.LEAVES[leaf]); hinge = spec.pop("hinge"); yaw = (0 if axis == "x" else 90) if yaw is None else yaw
            self.piece(leaf, x, y, z, yaw)
            self.node(node.pop("type", "Door"), (x, y, z), yaw, name=node.pop("name", f"Door_{x:g}_{z:g}".replace("-", "m")), leaves=leaf, hinge=hinge, **(spec | node))

    PUZZLES = {"boiler": (12, 10, 5), "post_1": (6, 6, 4), "railway": (14, 10, 5), "switchyard": (24, 16, 7), "post_2": (8, 8, 5), "cards": (8, 6, 4),
        "locks": (16, 12, 9), "lens": (9, 9, 8), "ring": (16, 16, 12), "rhythm": (12, 10, 7), "duet": (20, 20, 10)}
    SHELL, HUSH = 0.4, 14.0

    def puzzle(self, id, x, y, z, yaw=0.0, size=None, after=(), lamp=True):
        """Keep the place of a quiet puzzle (docs/PUZZLES.md). (x, y, z): the middle of its door on the floor; -Z of yaw leads in, and yaw is a
        quarter turn. Carves the box and keeps rock, scatter and enemies out of it; the room itself is res://puzzles/<id>/<id>.tscn, or a
        stand-in with a switch until that exists. Both set the flag puzzle_<id>. Leave 0.4 m free all round for its walls, and bring your own way
        to the door. The build stops if a fight has an entrance within 14 m, unless `after` names it: a fight that is always over by then.
        lamp: hang the yellow lamp beside the door outside. size: width, depth, height, if not the one in PUZZLES.md."""
        w, d, h = size or self.PUZZLES[id]; quarter = round(yaw / 90)
        assert abs(yaw / 90 - quarter) < 1e-6, f"puzzle {id}: yaw must be a quarter turn"
        c, s = round(math.cos(math.radians(yaw))), round(math.sin(math.radians(yaw)))
        spot = lambda a, b: (x + a * c + b * s, z - a * s + b * c)
        def box(half, near, far, pad_y):
            (x0, z0), (x1, z1) = spot(-half, near), spot(half, far)
            return (min(x0, x1), y - pad_y, min(z0, z1)), (max(x0, x1), y + (h + pad_y if half > 1.1 else 2.65), max(z0, z1))
        lo, hi = box(w / 2 + self.SHELL, self.SHELL, -d - self.SHELL, self.SHELL)
        self.carve_box(lo, hi)
        self.carve_box(*box(1.05, 1.0, 0.0, 0.02))
        self.puzzles.append(dict(id=id, lo=lo, hi=hi, y=y, after=tuple(after), corners=[(*spot(a, b),) for a, b in ((-w / 2 - 0.4, 0.1), (w / 2 + 0.4, 0.1), (w / 2 + 0.4, -d - 0.4), (-w / 2 - 0.4, -d - 0.4))], height=h))
        self.node("PuzzleRoom", (x, y, z), yaw, name="Puzzle_" + id, id=id, size=(w, h, d))
        mid = spot(0, -d / 2)
        self.zone("Quiet_" + id, (lo[0], y, lo[2]), (hi[0], y + h, hi[2]), announce=False, music="calm")
        out = spot(0, 1.2); self.mark(id, out[0], y, out[1], kind="puzzle")
        if lamp:
            p = spot(1.5, self.SHELL + 0.35); self.light("caged", p[0], y + 2.7, p[1], color="ffc04a", energy=2.6, reach=7)

    def check_puzzles(self):
        """Nothing dangerous may start near a puzzle, and nothing else may stand in its place."""
        problems = []
        for q in self.puzzles:
            lo, hi = np.array(q["lo"]), np.array(q["hi"])
            gap = lambda p: float(np.linalg.norm(np.maximum(0, np.maximum(lo - p, np.array(p) - hi))))
            for n in self.nodes:
                near = [k for k in n.get("children", []) if n["type"] == "EncounterZone" and gap(np.array(n["pos"]) + k["pos"]) < self.HUSH]
                if n["type"] == "Resident" and gap(n["pos"]) < self.HUSH:
                    near = [n]
                if near and n["name"] not in q["after"]:
                    problems.append(f"{n['name']} brings enemies within {self.HUSH:g} m of the quiet puzzle {q['id']}")
            for r in self.rooms:
                if r["x0"] < hi[0] - 0.05 and r["x1"] > lo[0] + 0.05 and r["z0"] < hi[2] - 0.05 and r["z1"] > lo[2] + 0.05 and r["y"] < hi[1] and r["y"] + r["h"] > lo[1]:
                    problems.append(f"room {r['name']} overlaps the puzzle {q['id']}")
            for p in self.pieces:
                if np.all(np.array(p["pos"]) > lo + 0.05) and np.all(np.array(p["pos"]) < hi - 0.05):
                    problems.append(f"{p['name']} at {p['pos']} stands inside the puzzle {q['id']}")
        return problems

    # ---- Corridors: whole cells of the kit, joined by themselves ----------------------------
    def corridor(self, *cells, y=0.0, theme="", pipes=0.35, circuit="", lit=0.6, lamp=None, ends=()):
        """Narrow corridor through 4 m cells, given by corner points of the run (cell centres, 2 mod 4). Turns, tees and crossings
        choose themselves; call it again to branch. A run that stops at a room needs door(kind="open") there. ends: cells that are dead ends."""
        for a, b in zip(cells, cells[1:] or cells):
            n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) / GRID + 0.5)
            for i in range(n + 1):
                t = i / n if n else 0
                c = (round(a[0] + (b[0] - a[0]) * t, 2), round(a[1] + (b[1] - a[1]) * t, 2))
                self.halls.setdefault((c[0], y, c[1]), dict(theme=theme, pipes=pipes, circuit=circuit, lit=lit, lamp=lamp or {}, end=c in ends, open=set(), kind=""))
        for a, b in zip(cells, cells[1:]):
            n = int(max(abs(b[0] - a[0]), abs(b[1] - a[1])) / GRID + 0.5); dx, dz = (b[0] - a[0]) / n, (b[1] - a[1]) / n
            for i in range(n):
                p, q = ((round(a[0] + dx * k, 2), y, round(a[1] + dz * k, 2)) for k in (i, i + 1))
                self.halls[p]["open"].add((np.sign(dx), np.sign(dz))); self.halls[q]["open"].add((-np.sign(dx), -np.sign(dz)))

    def flight(self, x, z, yaw, y=0.0, ramp=False, theme=""):
        """Enclosed stair up one storey over two cells. (x, z): centre of the lower cell; climbs towards -Z of yaw."""
        f = np.array([-math.sin(math.radians(yaw)), -math.cos(math.radians(yaw))]); c = np.array([x, z]) + f * 2
        half = np.abs(f) * 4 + (1 - np.abs(f)) * 1.75
        self.carve_box((c[0] - half[0], y - 0.3, c[1] - half[1]), (c[0] + half[0], y + 7.9, c[1] + half[1]))
        self.piece(("corridor_ramp" if ramp else "corridor_stairs") + ("@" + theme if theme else ""), x, y, z, yaw)

    def _finish_halls(self):
        dirs = {(0, -1): 0, (-1, 0): 90, (0, 1): 180, (1, 0): -90}
        turn = lambda d, yaw: tuple(int(round(v)) for v in (d[0] * math.cos(math.radians(yaw)) + d[1] * math.sin(math.radians(yaw)), -d[0] * math.sin(math.radians(yaw)) + d[1] * math.cos(math.radians(yaw))))
        shapes = [("corridor_straight", {(0, -1), (0, 1)}), ("corridor_corner", {(0, -1), (1, 0)}), ("corridor_t", {(0, -1), (0, 1), (1, 0)}), ("corridor_cross", {(0, -1), (0, 1), (1, 0), (-1, 0)}), ("corridor_end", {(0, -1)})]
        for (x, y, z), h in self.halls.items():
            self.carve_box((x - 2.02, y - 0.3, z - 2.02), (x + 2.02, y + 3.9, z + 2.02))
            here = {tuple(int(v) for v in d) for d in h["open"]}
            for o in self.openings:
                for d in dirs:
                    if abs(o["y"] - y) < 0.6 and abs(o["x"] - x - d[0] * 2) < 0.6 and abs(o["z"] - z - d[1] * 2) < 0.6:
                        here.add(d)
            if len(here) == 1 and not h["end"]:
                here.add(tuple(-v for v in next(iter(here))))
            for name, want in shapes:
                yaw = next((a for a in (0, 90, 180, -90) if {turn(d, a) for d in want} == here), None)
                if yaw is not None:
                    break
            else:
                raise SystemExit(f"Corridor cell {x, y, z} opens to {here}")
            if name == "corridor_straight":
                if self.rng.random() < 0.5:
                    yaw += 180
                if self.rng.random() < h["pipes"]:
                    name = "corridor_pipes"
                elif self.rng.random() < h["lit"]:
                    self.light("corridor", x, y, z, yaw, group=h["circuit"], **h["lamp"])
            self.piece(varied(name + ("@" + h["theme"] if h["theme"] else ""), round((x + z) / GRID)), x, y, z, yaw)

    def _pick(self, spec):
        if isinstance(spec, str):
            return spec
        names = list(spec)
        w = np.array([spec[n] for n in names], float)
        return names[self.rng.choice(len(names), p=w / w.sum())]

    def piece(self, name, x, y, z, yaw=0.0, scale=1.0, tilt=None, collide=True, group="", layer=""):
        """Place a kit piece or prop. tilt: (x, z) degrees for things knocked over. layer: "coop_only" or "solo_only", for what is only there
        for two players or for one."""
        self.pieces.append(dict(name=name, pos=(float(x), float(y), float(z)), yaw=float(yaw), scale=scale, tilt=tilt, collide=collide, group=group, layer=layer))

    prop = piece

    def _finish_rooms(self):
        for r in self.rooms:
            x0, z0, x1, z1, y, h = (r[k] for k in ("x0", "z0", "x1", "z1", "y", "h"))
            name = r["name"]
            for i in range(int(round((x1 - x0) / GRID))):
                for k in range(int(round((z1 - z0) / GRID))):
                    cx, cz = x0 + (i + 0.5) * GRID, z0 + (k + 0.5) * GRID
                    if any(o["kind"] == "hole" and o["y"] == y and abs(o["x"] - cx) < 1 and abs(o["z"] - cz) < 1 for o in self.openings):
                        continue
                    if r["floor"]:
                        tile, turn = r["floor"](i, k) if callable(r["floor"]) else (self._pick(r["floor"]), 0)
                        self.piece(varied(tile, i * 5 + k * 2 + round(x0 + z0) + 1), cx, y, cz, turn, collide=False)
                        self.colliders.append(((cx - 2, y - 0.3, cz - 2), (cx + 2, y, cz + 2)))
                    if r["ceil"] and not any(o["kind"] == "skylight" and abs(o["x"] - cx) < 1 and abs(o["z"] - cz) < 1 and y < o["y"] <= y + h + 1 for o in self.openings):
                        tile, turn = self._pick(r["ceil"]), 90 * int(self.rng.integers(4))
                        if tile == "ceil_pipe" and signed(self, cx, y + h, cz):
                            tile = "ceil_panel"
                        self.piece(varied(tile, i * 3 + k * 2 + round(x0)), cx, y + h, cz, turn, collide=False)
                        if tile == "ceil_light" and self.rng.random() < r["lit"]:
                            self.light("strip", cx, y + h, cz, turn, group=r["circuit"], **(r["lamp"](cx, cz) if callable(r["lamp"]) else r["lamp"]))
                        self.colliders.append(((cx - 2, y + h, cz - 2), (cx + 2, y + h + 0.25, cz + 2)))
            edges = [("n", "x", z0, x0, x1, 180.0), ("s", "x", z1, x0, x1, 0.0), ("w", "z", x0, z0, z1, -90.0), ("e", "z", x1, z0, z1, 90.0)]
            for side, axis, at, a, b, yaw in edges:
                if side in r["skip"]:
                    continue
                for level in range(int(round(h / GRID))):
                    yy = y + level * GRID
                    for i in range(int(round((b - a) / GRID))):
                        mid = a + (i + 0.5) * GRID
                        x, z = (mid, at) if axis == "x" else (at, mid)
                        hit = [o for o in self.openings if o["axis"] == axis and abs(o["x"] - x) < 0.6 and abs(o["z"] - z) < 0.6 and abs(o["y"] - yy) < 0.6]
                        if hit and hit[0]["kind"] == "gap":
                            continue
                        if not hit:
                            nx, nz = {"n": (0, 1), "s": (0, -1), "w": (1, 0), "e": (-1, 0)}[side]
                            ax, az = (2, 0) if axis == "x" else (0, 2)
                            cx, cz = x + nx * 0.05, z + nz * 0.05
                            self.occluders.append([(cx - ax, yy, cz - az), (cx + ax, yy, cz + az), (cx + ax, yy + 4, cz + az), (cx - ax, yy + 4, cz - az)])
                        theme = r["wall"].partition("@")[2] if isinstance(r["wall"], str) else next(iter(r["wall"])).partition("@")[2]
                        if hit and "wall_tile" in str(r["wall"]) and hit[0]["kind"] == "door":
                            self.piece("wall_tile_door", x, yy, z, yaw)
                            continue
                        piece = "wall_" + hit[0]["kind"] + ("@" + theme if theme else "") if hit else varied(self._pick(r["wall"] if level == 0 else r["upper"]), i + level * 3 + round(x + z), rare=not in_front(self, x, yy, z))
                        self.piece(piece, x, yy, z, yaw)
            if r["corners"]:
                for n, (x, z, yaw) in enumerate(((x0, z0, 180), (x1, z0, 90), (x1, z1, 0), (x0, z1, -90))):
                    for level in range(int(round(h / GRID))):
                        self.piece(varied("corner_upper" if level else "corner", n + round(x0 + z0) // 4), x, y + level * GRID, z, yaw, collide=False)

    # ---- Walkways and runs, built to measure ----------------------------------------------
    def slope(self, a, b, width, thick=0.2, surface="metal", layer=""):
        """Unseen ramp collider whose top runs from a to b. layer: as for piece()."""
        a, b = np.array(a, float), np.array(b, float)
        d = b - a; l = np.linalg.norm(d); f = d / l
        side = np.cross((0, 1.0, 0), f); side /= np.linalg.norm(side); up = np.cross(f, side)
        self.ramps.append(dict(basis=np.stack([side, up, f], 1), pos=(a + b) / 2 - up * thick / 2, size=[width, thick, l], surface=surface, layer=layer))

    def stairs(self, a, b, width=2.0, rails="both", material="floor_plate", solid=False, layer=""):
        """Flight from a (foot) to b (top). solid: poured concrete instead of open steel. rails: both, left, right, none. layer: as for piece()."""
        a, b = np.array(a, float), np.array(b, float)
        d = b - a; run = math.hypot(d[0], d[2]); n = max(2, round(abs(d[1]) / 0.19)); f = np.array([d[0], 0, d[2]]) / run
        yaw = math.degrees(math.atan2(-f[0], -f[2])); side = np.array([-f[2], 0, f[0]]); m = solids.Mesh()
        for i in range(n):
            y = a[1] + d[1] * (i + 1) / n; c = a + f * run * (i + 0.5) / n; t = run / n
            if solid:
                h = d[1] / n * (i + 1) + 0.0; m.box("concrete", (width, min(h, 0.9), t + 0.01), (c[0], y - min(h, 0.9) / 2, c[2]), yaw, bevel=0.012, grime=0.3)
            else:
                m.box(material, (width, 0.045, t + 0.03), (c[0], y - 0.022, c[2]), yaw, bevel=0.008)
        if not solid:
            for s in (-1, 1):
                o = side * s * (width / 2 + 0.04); m.beam("steel_dark", a + o + (0, 0.02, 0), b + o - (0, 0.08, 0), (0.06, 0.26))
        for s, name in ((1, "right"), (-1, "left")):
            if rails in ("both", name):
                self._rail(m, [a + side * s * (width / 2 - 0.02), b + side * s * (width / 2 - 0.02)], layer=layer)
        self.mesh(m, solid=False, name="Stairs", group=layer); self.slope(a - f * 0.05, b + f * 0.02, width, layer=layer)

    def _rail(self, m, pts, height=1.05, rail="paint_yellow", mid=True, collide=True, layer=""):
        pts = [np.array(p, float) for p in pts]
        for a, b in zip(pts, pts[1:]):
            l = np.linalg.norm(b - a); n = max(1, round(l / 1.4))
            for i in range(n + 1):
                p = a + (b - a) * i / n; m.rod("steel_dark", p, p + (0, height, 0), 0.022, 8)
            for y in ((height, height * 0.52) if mid else (height,)):
                m.rod(rail, a + (0, y, 0), b + (0, y, 0), 0.026, 8, wear=0.8)
            if collide:
                self.slope(a + (0, height, 0), b + (0, height, 0), 0.06, height, layer=layer)

    def rail(self, *points, **kw):
        m = solids.Mesh(); self._rail(m, points, **kw); return self.mesh(m, solid=False, name="Rail", group=kw.get("layer", ""))

    def deck(self, x0, z0, x1, z1, y, grate=True, legs=None, edge=True):
        """Steel walkway. legs: floor height to stand posts on."""
        m = solids.Mesh(); w, d = x1 - x0, z1 - z0
        if grate:
            for k, (yy, rot) in enumerate(((-0.01, solids.euler(x=-90)), (-0.05, solids.euler(x=90)))):
                m.quad("grate", w, d, ((x0 + x1) / 2, y + yy, (z0 + z1) / 2), rot, uv=(0, 0, w * 4, d * 4))
        else:
            for i in range(max(1, round(w / 2))):
                for k in range(max(1, round(d / 2))):
                    s, t = w / max(1, round(w / 2)), d / max(1, round(d / 2)); m.span("floor_plate", (x0 + i * s + 0.006, y - 0.05, z0 + k * t + 0.006), (x0 + (i + 1) * s - 0.006, y, z0 + (k + 1) * t - 0.006), bevel=0.008)
        for z in (z0, z1):
            m.span("steel_dark", (x0, y - 0.24, z - 0.04), (x1, y - 0.004, z + 0.04)) if edge else None
        for x in (x0, x1):
            m.span("steel_dark", (x - 0.04, y - 0.24, z0), (x + 0.04, y - 0.005, z1)) if edge else None
        long_x = w > d
        for i in range(1, int(max(w, d) / 1.0)):
            t = i * 1.0
            m.span("steel_dark", (x0 + t - 0.03, y - 0.18, z0) if long_x else (x0, y - 0.18, z0 + t - 0.03), (x0 + t + 0.03, y - 0.055, z1) if long_x else (x1, y - 0.055, z0 + t + 0.03))
        if legs is not None:
            for i in range(int(max(w, d) // 4) + 1):
                for s in (0.1, min(w, d) - 0.1):
                    t = min(i * 4 + 0.1, max(w, d) - 0.1); px, pz = (x0 + t, z0 + s) if long_x else (x0 + s, z0 + t)
                    m.box("steel_dark", (0.16, y - legs, 0.16), (px, (y + legs) / 2, pz)); m.box("steel_dark", (0.34, 0.03, 0.34), (px, legs + 0.015, pz))
                    self.colliders.append(((px - 0.08, legs, pz - 0.08), (px + 0.08, y, pz + 0.08)))
        self.colliders.append(((x0, y - 0.2, z0), (x1, y, z1)))
        return self.mesh(m, solid=False, name="Deck")

    def pipe(self, points, r=0.12, material="steel", bend=0.35, flanges=3.0):
        m = solids.Mesh(); p = solids.fillet(points, bend); m.tube(material, p, r, 14, grime=0.3)
        for a, b in zip(points, points[1:]):
            a, b = np.array(a, float), np.array(b, float); l = np.linalg.norm(b - a)
            for i in range(1, int(l / flanges) + 1):
                c = a + (b - a) * (i * flanges / l) if i * flanges < l - bend else None
                if c is not None:
                    u = (b - a) / l; m.lathe("steel_dark", [(r, -0.05), (r + 0.05, -0.05), (r + 0.05, 0.05), (r, 0.05)], c, solids.look_basis(u), 14)
        return self.mesh(m, solid=False, name="Pipe", far=60)

    def cable(self, a, b, sag=0.5, r=0.022, material="rubber"):
        a, b = np.array(a, float), np.array(b, float); t = np.linspace(0, 1, 14)[:, None]
        m = solids.Mesh(); m.tube(material, a + (b - a) * t - np.array([0, 1, 0]) * sag * 4 * t * (1 - t), r, 6); return self.mesh(m, solid=False, name="Cable", far=45)

    def bars(self, name, *bars):
        """Steelwork, posts and brackets that only hold something up: (material, a, b, size) each, a round rod if size is one number. No collision."""
        m = solids.Mesh()
        for material, a, b, size in bars:
            m.beam(material, a, b, size, bevel=0.006) if isinstance(size, tuple) else m.rod(material, a, b, size, 8)
        return self.mesh(m, solid=False, name=name, far=60)

    # ---- Dressing --------------------------------------------------------------------------
    def light(self, kind, x, y, z, yaw=0.0, pitch=0.0, group="", **set):
        """A prefab from res://world/lights/<kind>.tscn. group "power" stays dark until the flag of that name."""
        self.lights.append(dict(kind=kind, pos=(x, y, z), yaw=yaw, pitch=pitch, group=group, set=set))

    def water(self, x0, z0, x1, z1, y, kind="water", depth=2.0, wade=True, seen=None, **set):
        """Flat water over a rectangle; the rock hides what it does not need, so keep it out of other caves at that height.
        kind: water, sea, brine, acid, puddle (a cheap film), tidal (rises and falls with the level's tide). wade: slows and wets the player.
        seen: (x0, z0, x1, z1) of the sheet, when it runs on into the rock further than one wades."""
        if wade and kind != "sea":
            tidal = {"groups": ["tidal"]} if kind == "tidal" else ({"damage": 14.0} if kind == "acid" else {})
            self.node("HazardVolume" if kind == "acid" else "WaterVolume", ((x0 + x1) / 2, y - (depth / 2 if kind == "acid" else 0), (z0 + z1) / 2),
                name=f"Pool{len(self.waters)}", size=(x1 - x0, depth, z1 - z0), **tidal)
        x0, z0, x1, z1 = seen or (x0, z0, x1, z1)
        self.waters.append(dict(lo=(x0, z0), hi=(x1, z1), y=y, kind=kind, depth=depth, set=set))

    def decal(self, kind, x, y, z, size=(1.0, 1.0), facing="down", roll=0.0, depth=0.4, **set):
        """Projected picture. facing: down, up, n, s, e, w: the way the projection travels."""
        self.decals.append(dict(kind=kind, pos=(x, y, z), size=size, facing=facing, roll=roll, depth=depth, set=set))

    def scatter(self, name, density, lo=None, hi=None, up=(-1.0, 1.0), scale=(0.7, 1.3), align=0.0, sink=0.05, mask=None,
                collide=False, clear=1.0, cluster=0.0, steep=False, far=45.0, edge=0.0):
        """Spread a prop over rock. density: per square metre. up: allowed range of the normal's y. align: 0 upright to 1
        along the normal. mask: (channel "wet"|"flesh"|"mineral", least value). cluster: 0 even to 1 patchy.
        clear: distance kept from marks and doors. far: draw distance. edge: 0 anywhere to 1 only at the foot of walls and big rocks;
        density is what you get there. Whatever lies on the ground thins out on worn paths by itself."""
        self.scatters.append(dict(name=name, density=density, lo=lo, hi=hi, up=up, scale=scale, align=align, sink=sink, mask=mask,
            collide=collide, clear=clear, cluster=cluster, far=far, edge=edge))

    def rooted(self, lo, hi):
        """In this box every mushroom of a cluster has its foot in the rock. On a slope some would stand on nothing: there the
        whole cluster goes deeper, or is left out if it would drown."""
        self.rooting.append((np.array(lo, float), np.array(hi, float)))

    def litter(self, lo, hi, amount=1.0, plants=1.0, rocks=1.0):
        """The usual cover of a cave floor in a box: rubble and stones banked against the walls, pebbles, growth in the damp. Tune with the factors."""
        box = dict(lo=lo, hi=hi)
        for name, density, more in (("rubble_rock", 0.10, dict(edge=1.0, scale=(0.5, 1.2), align=0.4)), ("rock_a", 0.10, dict(edge=0.9, scale=(0.4, 1.4), align=0.5, sink=0.12)), ("rock_b", 0.22, dict(edge=0.8, scale=(0.3, 1.2), align=0.6)),
                ("rock_c", 0.05, dict(edge=1.0, scale=(0.5, 1.2), align=0.4, sink=0.15)), ("pebbles", 0.55, dict(edge=0.55, scale=(0.6, 1.5), align=0.9)), ("stalagmite", 0.06, dict(edge=0.9, scale=(0.4, 1.5), align=0.1))):
            self.scatter(name, density * amount * rocks, up=(0.7, 1), **box, **more)
        for name, density, more in (("fungus", 0.30, dict(edge=0.6, cluster=0.6, align=0.5)), ("fungus_tall", 0.07, dict(edge=0.7, cluster=0.5, align=0.2)), ("shell_cluster", 0.10, dict(edge=0.8, cluster=0.4, align=0.7))):
            self.scatter(name, density * amount * plants, up=(0.5, 1), mask=("wet", 0.35), scale=(0.5, 1.4), **box, **more)
        self.scatter("fungus_shelf", 0.08 * amount * plants, up=(-0.3, 0.3), mask=("wet", 0.3), cluster=0.5, align=1.0, **box)
        self.scatter("roots", 0.05 * amount * plants, up=(-1, -0.6), scale=(0.7, 1.6), cluster=0.4, **box)

    def spot(self, x, y, z, yaw=0.0, seed=None, ground=False):
        """A little frame of its own to put a group of things in; see sets.py."""
        return sets.Spot(self, x, y, z, yaw, seed, ground)

    def set(self, build, x, y, z, yaw=0.0, seed=None, ground=False, **options):
        """Place a set: one of sets.py, or your own function of a Spot. ground: on rock, each piece finds the floor."""
        build(self.spot(x, y, z, yaw, seed, ground), **options)

    def rope_rail(self, *points, height=0.95, step=2.2):
        """A rope on posts along a way over the rock, posts driven into the ground wherever it is. No collision."""
        self.rope_rails.append((points, height, step))

    def _rope_rail(self, points, height, step):
        m = solids.Mesh(); tops = []
        for a, b in zip(points, points[1:]):
            a, b = np.array(a, float), np.array(b, float); n = max(1, round(np.linalg.norm(b - a) / step))
            tops += [a + (b - a) * i / n for i in range(0 if a is points[0] or not tops else 1, n + 1)]
        for i, p in enumerate(tops):
            g, _ = self.sample((p[0], p[1] - 3, p[2]), (2, 121, 2), 0.05); col = g[0, :, 0] if g is not None else np.array([1.0])
            hit = np.nonzero((col[:-1] >= 0) & (col[1:] < 0))[0]
            y = p[1] - 3 + min(hit, key=lambda k: abs(k * 0.05 - 3)) * 0.05 if len(hit) else p[1]
            lean = np.array([math.sin(i * 2.4) * 0.05, 0, math.cos(i * 1.7) * 0.05]); top = np.array([p[0], y + height, p[2]]) + lean; tops[i] = top
            m.rod("wood_wet", (p[0], y - 0.35, p[2]), top + lean * 0.1 + (0, 0.09, 0), 0.045, 8, wear=0.8)
            m.lathe("rope", [(0.047, -0.03), (0.062, -0.02), (0.062, 0.02), (0.047, 0.03)], top, None, 10)
        for a, b in zip(tops, tops[1:]):
            t = np.linspace(0, 1, 9)[:, None]; m.tube("rope", a + (b - a) * t - np.array([0, 1, 0]) * 0.09 * np.linalg.norm(b - a) * 4 * t * (1 - t) * 0.5, 0.02, 6)
        self.mesh(m, solid=False, name="RopeRail", far=70)

    def settle(self):
        """Let pieces marked "drop" down (or up) on to the rock, up to 1.2 m, and lean the low ones with the slope."""
        for p in self.pieces:
            if p.get("drop"):
                x, y, z = p["pos"]; h = 0.05
                g, _ = self.sample((x, y - 1.2, z), (2, 49, 2), h)
                if g is None:
                    continue
                col = g[0, :, 0]; hit = np.nonzero((col[:-1] >= 0) & (col[1:] < 0))[0]
                if len(hit):
                    i = min(hit, key=lambda k: abs(k * h - 1.2)); t = col[i] / (col[i] - col[i + 1])
                    p["pos"] = (x, float(y - 1.2 + (i + t) * h) - 0.02, z)
                p["moved"] = p["pos"][1] - y
        if self.rooting:
            pieces, self.pieces[:] = self.pieces[:], []
            for p in pieces:
                for pos, _ in self._root(p["name"], [(np.array(p["pos"]), solids.yaw_matrix(p["yaw"]) * p["scale"])]):
                    self.pieces.append(p | {"pos": tuple(pos)})
        for points, height, step in self.rope_rails:
            self._rope_rail(points, height, step)
        self.rope_rails = []
        for p in self.pieces:
            if "ride" in p:
                x, y, z = p["pos"]; p["pos"] = (x, y + p["ride"].get("moved", 0.0), z)

    def mesh(self, build, solid=True, name="", far=0.0, group=""):
        """A one-off solids.Mesh already in level space. solid: gives it exact collision."""
        self.custom.append(dict(mesh=build, solid=solid, name=name, far=far, group=group))
        return build

    def crag(self, *names, solid=True, far=0.0):
        """Scanned rock from this level's scans.py (docs/LOOK.md). It is there to see and to stop a shot; the way through is worked out without it."""
        self.crags += [dict(name=n, solid=solid, far=far) for n in names]

    def node(self, type, pos, yaw=0.0, **fields):
        """A gameplay node; build_level.gd knows the types (see WORLD.md)."""
        self.nodes.append(dict(type=type, pos=tuple(float(v) for v in pos), yaw=float(yaw), **fields))

    # Shorthand for the gameplay classes of core/level (see deep/docs/LEVEL_API.md). Each also marks the map.
    def _box(self, type, name, lo, hi, kind, reach, **fields):
        lo, hi = np.array(lo, float), np.array(hi, float)
        c = (lo + hi) / 2
        self.node(type, c, name=name, size=(hi - lo).tolist(), **fields)
        if kind:
            self.mark(fields.get("title") or name, c[0], lo[1], c[2], reach=reach, kind=kind)

    def start(self, x, y, z, yaw=0.0):
        self.node("PlayerStart", (x, y + 0.05, z), yaw)
        self.mark("start", x, y, z)

    def zone(self, name, lo, hi, title="", **fields):
        """Named place, corner to corner. Fields of Zone: ambience, music, direct, objective, set_flag, announce."""
        self._box("Zone", name, lo, hi, "place" if title else "", False, title=title, **fields)

    def secret(self, name, lo, hi, title, reach=True):
        self._box("Secret", name, lo, hi, "secret", reach, title=title)

    def checkpoint(self, name, x, y, z, yaw=0.0, size=(4, 3, 4), **fields):
        self.node("Checkpoint", (x, y + size[1] / 2, z), name=name, size=size,
            children=[dict(type="Marker3D", name="Return", pos=(0, -size[1] / 2 + 0.05, 0), yaw=yaw)], **fields)
        self.mark(name, x, y, z, kind="checkpoint")

    def encounter(self, name, lo, hi, waves=(), spawns=(), residents=(), **fields):
        """A fight in a box. spawns: (x, y, z, yaw[, kinds]). residents: (enemy id, x, y, z, yaw). Fields of EncounterZone."""
        c = (np.array(lo, float) + np.array(hi, float)) / 2
        kids = [dict(type="SpawnPoint", name=f"Spawn{i}", pos=(np.array(s[:3]) - c + (0, 0.05, 0)).tolist(), yaw=s[3], **({"kinds": s[4]} if len(s) > 4 else {})) for i, s in enumerate(spawns)]
        kids += [dict(type="Resident", name=f"{r[0].capitalize()}{i}", enemy=r[0], pos=(np.array(r[1:4]) - c + (0, 0.05, 0)).tolist(), yaw=r[4]) for i, r in enumerate(residents)]
        self._box("EncounterZone", name, lo, hi, "encounter", False, waves=list(waves), children=kids, **fields)
        for i, s in enumerate(spawns):
            self.mark("", *s[:3], reach=not (len(s) > 4 and "wall" in s[4]), kind="spawn")

    def pickup(self, kind, x, y, z, amount=None, name=None, yaw=0.0, reach=True, **fields):
        n = sum(p["type"] == "Pickup" for p in self.nodes)
        if amount is not None:
            fields["amount"] = amount
        self.node("Pickup", (x, y, z), yaw, name=name or f"Pickup_{kind}_{n}", kind=kind, **fields)
        self.mark(fields.get("item") or f"{kind}{'' if amount is None else ' ' + str(amount)}", x, y, z, reach=reach, kind="pickup")

    def log(self, name, x, y, z, title="", text="", recording="", yaw=0.0, reach=True, **fields):
        fields |= {"recording": recording} if recording else {"title": title, "text": text}
        self.node("LogEntry", (x, y, z), yaw, name=name, **fields)
        self.mark(title or recording, x, y, z, reach=reach, kind="log")

    def effect(self, kind, x, y, z, size=(1, 1, 1), yaw=0.0, pitch=0.0, **set):
        """Weather and particles: rain, rain_column, drip, spores, steam, sparks, embers, fog, shaft, haze, waterfall."""
        self.node("effect", (x, y, z), yaw, kind=kind, size=size, pitch=pitch, **set)

    def mark(self, label, x, y, z, reach=True, kind="place"):
        """A labelled point on the map. reach: the checker must find a way there on foot."""
        self.marks.append(dict(label=label, pos=(x, y, z), reach=reach, kind=kind))

    def link(self, a, b, both=False, kind="drop", enemies=True):
        """Navigation link for a drop or a jump. enemies=False: only the player takes it."""
        self.links.append(dict(a=a, b=b, both=both, kind=kind, enemies=enemies))

    def view(self, name, eye, target, fov=63, far=None):
        """A camera for `build.sh views`, and for the frame-time bench. far: how far it sees in the bench, if not as far as the player does there."""
        self.views.append(dict(name=name, eye=eye, target=target, fov=fov, **(dict(far=far) if far else {})))

    def look(self, preset, lo, hi, fade=1.5):
        """Inside this box the environment eases to another preset of res://world/environments/looks.gd."""
        self.looks.append(dict(preset=preset, lo=lo, hi=hi, fade=fade))

    def floor_map(self, label, y0, y1):
        self.floors.append((label, y0, y1))

    # ---- Build -----------------------------------------------------------------------------
    def _tables(self, lo, hi):
        lo, hi = np.asarray(lo), np.asarray(hi)
        keep = [i for i, (a, b) in enumerate(self.boxes) if (np.all(b >= lo) and np.all(a <= hi)) or self.prims[i][0] == TERRAIN]
        keep = [i for i in keep if i not in self._without]
        prims = np.array([self.prims[i] for i in keep], np.float32).reshape(-1, WIDTH)
        h = [q for q in self.hards if np.all(np.array(q[3:6]) + 2 >= lo) and np.all(np.array(q[:3]) - 2 <= hi)]
        return prims, np.array(h, np.float32).reshape(-1, 7)

    def sample(self, lo, shape, step, detail=True):
        hi = np.asarray(lo) + np.asarray(shape) * step
        prims, hards = self._tables(lo, hi)
        if not len(prims) and not len(hards):
            return None, None
        return field.evaluate(*[float(v) for v in lo], step, *shape, prims, hards, self.heights, *self.height_info, self.seed, detail)

    def bounds(self):
        lo = [b[0] for b in self.boxes] + [np.array(q[:3]) for q in self.hards]
        hi = [b[1] for b in self.boxes] + [np.array(q[3:6]) for q in self.hards]
        return np.min(lo, 0) - 1, np.max(hi, 0) + 1

    def build_rock(self, out):
        """Mesh every cell. Yields nothing; appends chunk records to out."""
        lo, hi = self.bounds()
        c, h = self.cell, self.voxel
        n, pad = int(round(c / h)), 8
        first, last = np.floor(lo / c).astype(int), np.ceil(hi / c).astype(int)
        started, total = time.time(), 0
        self.samples = [[] for _ in self.scatters]; self._coarse = (None, None)
        cells = []
        for ix in range(first[0], last[0]):
            for iy in range(first[1], last[1]):
                for iz in range(first[2], last[2]):
                    org = np.array([ix, iy, iz]) * c
                    prims, hards = self._tables(org - 2, org + c + 2)
                    if not len(prims) and not len(hards):
                        continue
                    rough, _ = self.sample(org - 1, (int(c) + 3,) * 3, 1.0, False)
                    if rough is None or rough.min() > 3.2 or rough.max() < -3.2:
                        continue
                    grid, prop = self.sample(org - pad * h, (n + 1 + 2 * pad,) * 3, h)
                    core = grid[pad:-pad, pad:-pad, pad:-pad]
                    if core.min() < 0 < core.max():
                        late = [i for i in self.late if np.all(self.boxes[i][1] >= org - 2) and np.all(self.boxes[i][0] <= org + c + 2)]
                        if late:
                            self._without = late; self._coarse = (None, None)
                            self._chunk((ix, iy, iz), org, *self.sample(org - pad * h, grid.shape, h), pad, h)
                            self._without = (); self._coarse = (None, None)
                        cells.append(self._chunk((ix, iy, iz), org, grid, prop, pad, h, stones=not late))
        cells = [x for x in cells if x]
        self._drop_loose(cells)
        self.samples = [self._root(s["name"], bag) for s, bag in zip(self.scatters, self.samples)]
        for x in cells:
            total += len(x["idx"]); out.chunk(**x)
        out.info["rock_triangles"] = total
        print(f"rock: {len(out.chunks)} chunks, {total} triangles, {time.time() - started:.0f} s")

    def _drop_loose(self, cells):
        """Leaves out small pieces of rock that hang free: the noise can eat right through a thin place. Tells of a big one, which is for the layout."""
        at = np.concatenate([x["v"] + np.asarray(x["org"], np.float32) for x in cells])
        first = np.cumsum([0] + [len(x["v"]) for x in cells])
        tri = np.concatenate([x["idx"] + f for x, f in zip(cells, first)])
        same = np.unique(np.round(at * 500).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
        t = same[tri]; n = same.max() + 1
        edges = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=1)
        of = connected_components(coo_matrix((np.ones(len(edges), bool), edges.T), (n, n)), False)[1]
        lone, times = np.unique(edges, axis=0, return_counts=True)
        torn = np.zeros(of.max() + 1, bool); torn[of[lone[times != 2][:, 0]]] = True
        p = at[tri].astype(float); mine = of[t[:, 0]]
        volume = np.bincount(mine, np.einsum("ij,ij->i", p[:, 0], np.cross(p[:, 1], p[:, 2])) / 6, len(torn))
        size = np.bincount(mine, minlength=len(torn))
        # Rock with air round it is wound one way, a hollow in the rock the other
        loose = (volume > 0) & ~torn & (size > 0) & (size < size.max())
        for i in np.flatnonzero(loose & (volume >= self.loose)):
            q = p[mine == i].reshape(-1, 3)
            print("LOOSE rock: %.1f m3 at %s, size %s" % (volume[i], q.mean(0).round(1).tolist(), np.ptp(q, axis=0).round(1).tolist()))
        gone = (loose & (volume < self.loose))[of[same]]
        for x, f in zip(cells, first):
            g = gone[f:f + len(x["v"])]
            x["idx"], x["hull"] = x["idx"][~g[x["idx"][:, 0]]], x["hull"][~g[x["hull"][:, 0]]]
            x["lods"] = [(e, i[~g[i[:, 0]]]) for e, i in x["lods"]]
        cells[:] = [x for x in cells if len(x["idx"])]
        # What lay on it goes too, and what a core has swallowed
        tree = cKDTree(at) if gone.any() else None
        boxes = [self.boxes[i] for i in self.late]
        def stays(q):
            if tree is not None and gone[tree.query(q)[1]]:
                return False
            return not any(np.all(q > a) and np.all(q < b) for a, b in boxes) or abs(self.sample(q, (1, 1, 1), 0.1)[0][0, 0, 0]) < 0.25
        before = sum(map(len, self.samples))
        self.samples = [[s for s in bag if stays(s[0])] for bag in self.samples]
        print(f"loose rock: {int((loose & (volume < self.loose)).sum())} pieces left out, and {before - sum(map(len, self.samples))} stones and plants with them")

    def _down(self, name, pos, basis):
        """How far down its own axis a cluster has to go for every foot to be in the rock, as that is meshed: between the corners of its voxel. None: it would drown."""
        def gap(q):
            o = np.floor(q / self.voxel); g, _ = self.sample(o * self.voxel, (2, 2, 2), self.voxel)
            return 9.0 if g is None else -float(ndimage.map_coordinates(g, (q / self.voxel - o)[:, None], order=1)[0])
        feet, k, down = list(kit.feet(name)), np.linalg.norm(basis[:, 1]), 0.0
        high = 0.4 * max(cap[0][:, 1].max() for cap in kit.PIECES[name][0]().parts["fungus_cap"])
        while down <= high:
            if all(gap(pos + basis @ (f - (0, down, 0))) <= room * k for f, room in feet):
                return down
            down += 0.02

    def _root(self, name, bag):
        """A bag of (place, basis): the mushrooms of it that stand in a rooted() box go down or out."""
        kept = []
        for pos, basis in bag:
            inside = name.startswith("fungus") and any(np.all(pos > a) and np.all(pos < b) for a, b in self.rooting)
            down = self._down(name, np.asarray(pos), basis) if inside else 0.0
            if inside and down != 0.0:
                print(f"mushrooms: {name} at {np.round(pos, 2).tolist()} " + ("left out" if down is None else "%.2f m deeper" % down))
            if down is not None:
                kept.append((pos - basis @ (0, down, 0) if down else pos, basis))
        return kept

    def _chunk(self, key, org, grid, prop, pad, h, stones=True):
        core = grid[pad:-pad, pad:-pad, pad:-pad]
        v, idx, _, _ = measure.marching_cubes(core, 0.0, method="lewiner")
        good = v[idx]
        area = np.linalg.norm(np.cross(good[:, 1] - good[:, 0], good[:, 2] - good[:, 0]), axis=1)
        idx = idx[area > 1e-9].astype(np.int32)
        p = v + pad
        at = lambda a, q: ndimage.map_coordinates(a, q.T, order=1, mode="nearest")
        # Air is negative, so the normal points down the gradient
        g = np.stack([at(ndimage.sobel(grid, a, mode="nearest"), p) for a in range(3)], 1)
        nrm = -g / np.maximum(np.linalg.norm(g, axis=1, keepdims=True), 1e-6)
        ao = np.ones(len(p), np.float32)
        for reach, weight in ((0.5, 0.35), (1.1, 0.45), (1.9, 0.55)):
            free = -at(grid, p + nrm * reach / h) / reach
            ao *= 1.0 - weight * np.clip(1.0 - free, 0, 1)
        # One channel, two meanings: up to 0.72 how open the place is, above that how proud an edge stands
        edge = np.zeros(len(p), np.float32)
        for reach in (0.45, 0.9):
            edge = np.maximum(edge, np.clip((0.86 - at(grid, p - nrm * reach / h) / reach) * 2.4, 0, 1))
        ao = np.where(ao > 0.86, 0.72 + 0.28 * edge, 0.72 * np.clip(ao / 0.86, 0, 1))
        wet, fl, mi, flat = (at(prop[i], p) for i in range(4))
        world = (v * h + org).astype(np.float32)
        masks = field.paint(world, nrm.astype(np.float32), self.seed, wet, fl, mi, flat)
        col = np.concatenate([masks, ao[:, None]], 1).astype(np.float32)
        foot = np.zeros((len(p), 2), np.float32); low = nrm[:, 1] > 0.35
        if low.any():
            foot[low] = np.stack([self._worn(world[low]), self._foot(world[low], org)], 1)
        t = world[idx]
        if (np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * nrm[idx[:, 0]]).sum() < 0:
            idx = idx[:, ::-1].copy()
        if hasattr(self, "ground"):
            c = world[idx].mean(1); x0, z0, x1, z1 = self.ground
            out_of = (c[:, 0] < x0) | (c[:, 0] > x1) | (c[:, 2] < z0) | (c[:, 2] > z1)
            idx = idx[~(out_of & (c[:, 1] > self._sky(c[:, 0], c[:, 2]) - 2.5))]
            if not len(idx):
                return None
        for lo, hi in self.doorways:
            c = world[idx].mean(1)
            idx = idx[~((c >= lo) & (c <= hi)).all(1)]
            if not len(idx):
                return None
        local = (v * h).astype(np.float32)
        base = simplify(local, idx, 0.004, attributes=np.concatenate([nrm, col, foot], 1), weights=[0.02] * 3 + [0.02] * 4 + [0.01] * 2)
        used, inv = np.unique(base, return_inverse=True)
        base = inv.reshape(-1, 3).astype(np.int32)
        local, nrm, col, world, foot = local[used], nrm[used].astype(np.float32), col[used], world[used], foot[used]
        lods = [(err, simplify(local, base, err)) for err in (0.03, 0.09, 0.3)]
        hull = simplify(local, base, 0.045)
        deep = grid[pad % 3::3, pad % 3::3, pad % 3::3]
        if stones:
            self._sample_scatter(world, nrm, col, base, foot)
        return dict(key=key, org=org, v=local, n=nrm, c=col, idx=base, lods=lods, hull=hull, occluder=self._occluder(deep, pad, h, org), uv=foot)

    def _worn(self, p):
        """0 to 1: how much a point lies on a walking line."""
        out = np.zeros(len(p), np.float32); lo, hi = p.min(0) - 3, p.max(0) + 3
        wander = None
        for q in self.paths:
            a, b, w = np.array(q[:3]), np.array(q[3:6]), q[6]
            if np.any(np.maximum(a, b) < lo) or np.any(np.minimum(a, b) > hi):
                continue
            if wander is None:
                wander = np.sin(p[:, 0] * 1.3 + 2 * np.sin(p[:, 2] * 0.7)) * 0.16 + np.sin(p[:, 2] * 2.1 + p[:, 0] * 0.6) * 0.10
            d = b - a; t = np.clip(((p - a) @ d) / max(d @ d, 1e-6), 0, 1)[:, None]; off = p - (a + d * t)
            r = np.hypot(off[:, 0], off[:, 2]) * (1 + wander)
            out = np.maximum(out, np.clip((w * 1.5 - r) / (w * 0.9), 0, 1) * (np.abs(off[:, 1]) < 1.4))
        return out * out * (3 - 2 * out)

    def _foot(self, p, org):
        """1 at the foot of a wall or a big rock, 0 from three metres out."""
        o = org - 4.0; h = 0.5
        if self._coarse[0] != tuple(org):
            self._coarse = (tuple(org), self.sample(o, (int((self.cell + 8) / h) + 1,) * 3, h, False)[0])
        g = self._coarse[1]; gap = np.full(len(p), 3.2, np.float32)
        if g is None:
            return np.zeros(len(p), np.float32)
        for r in (3.2, 2.6, 2.0, 1.4, 0.8):
            hit = np.zeros(len(p), bool)
            for k in range(8):
                q = p + (r * math.cos(k * math.pi / 4), 0.9, r * math.sin(k * math.pi / 4))
                hit |= ndimage.map_coordinates(g, ((q - o) / h).T, order=1, mode="nearest") > 0.1
            gap[hit] = r
        return np.clip((3.2 - gap) / 2.4, 0, 1)

    def _occluder(self, grid, pad, h, org):
        if not grid.min() < 0.7 < grid.max():
            return None
        v, idx, _, _ = measure.marching_cubes(grid, 0.7)
        v = ((v * 3 + pad % 3 - pad) * h).astype(np.float32)
        idx = simplify(v, idx.astype(np.int32), 0.35, lock=False)
        for lo, hi in self.windows:
            t = v[idx] + np.asarray(org)
            idx = idx[~((t >= lo) & (t <= hi)).all((1, 2))]
        return (v, idx) if len(idx) else None

    def _sample_scatter(self, v, n, col, idx, foot):
        if not self.scatters:
            return
        t = v[idx]
        area = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) * 0.5
        cum, whole = np.cumsum(area), area.sum()
        for s, bag in zip(self.scatters, self.samples):
            count = self.rng.poisson(whole * s["density"] * (2.2 if s["cluster"] else 1.0))
            if not count:
                continue
            tri = np.searchsorted(cum, self.rng.random(count) * whole)
            tri = np.minimum(tri, len(idx) - 1)
            a, b = np.sqrt(self.rng.random(count)), self.rng.random(count)
            w = np.stack([1 - a, a * (1 - b), a * b], 1)[:, :, None]
            pos = (v[idx[tri]] * w).sum(1); nn = (n[idx[tri]] * w).sum(1); cc = (col[idx[tri]] * w).sum(1)
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-6)
            ok = (nn[:, 1] >= s["up"][0]) & (nn[:, 1] <= s["up"][1])
            if s["lo"] is not None:
                ok &= np.all(pos >= s["lo"], 1) & np.all(pos <= s["hi"], 1)
            if s["mask"]:
                ok &= cc[:, {"wet": 0, "flesh": 1, "mineral": 2}[s["mask"][0]]] >= s["mask"][1]
            ground = nn[:, 1] > 0.5
            if ground.any():
                f = (foot[idx[tri]] * w).sum(1)
                ok &= ~ground | (self.rng.random(count) < (1 - 0.92 * f[:, 0]) * (1 - s["edge"] + s["edge"] * f[:, 1] ** 1.5))
            if s["cluster"]:
                k = np.array([field.noise(*(q * 0.22), self.seed + 90) for q in pos[ok]]) if ok.any() else np.zeros(0)
                keep = np.zeros(len(pos), bool); keep[ok] = k > (s["cluster"] - 0.5) * 0.6
                ok = keep
            for q in self.hards:
                if q[6] == CARVE:
                    ok &= ~np.all((pos > np.array(q[:3]) - 0.25) & (pos < np.array(q[3:6]) + 0.25), 1)
            if s["clear"] > 0:
                for m in self.marks:
                    d = pos - np.array(m["pos"])
                    ok &= (np.hypot(d[:, 0], d[:, 2]) > s["clear"]) | (np.abs(d[:, 1]) > 3)
            for q, m, c in zip(pos[ok], nn[ok], cc[ok]):
                up = (1 - s["align"]) * np.array([0, 1.0, 0]) * (1 if m[1] >= -0.3 or s["align"] else 1) + s["align"] * m
                basis = solids.look_basis(up) @ solids.yaw_matrix(self.rng.random() * 360)
                k = self.rng.uniform(*s["scale"])
                bag.append((q - m * s["sink"] * k, basis * k))

    def check_leaks(self, step=0.5):
        """Air must not touch the edge of the meshed world, other than open sky."""
        lo, hi = self.bounds()
        lo, hi = np.floor(lo / self.cell) * self.cell, np.ceil(hi / self.cell) * self.cell
        problems = []
        sky = lambda x, z: self._sky(x, z)
        shape = np.round((hi - lo) / step).astype(int) + 1
        for axis in range(3):
            for side in (0, 1):
                s = shape.copy(); s[axis] = 2
                o = lo.copy(); o[axis] = lo[axis] if side == 0 else hi[axis] - step
                g, _ = self.sample(o, tuple(int(v) for v in s), step)
                if g is None:
                    continue
                i = np.argwhere(g < -0.05)
                if len(i):
                    p = o + i * step
                    bad = p[:, 1] < sky(p[:, 0], p[:, 2]) - 1.0
                    if bad.any():
                        problems.append(f"open to the void near {np.round(p[bad].mean(0), 1).tolist()}")
        return problems

    def _sky(self, x, z):
        x0, z0, s = self.height_info
        if len(self.heights) <= 2:
            return np.full(len(x), 1e9)
        i = np.clip(((x - x0) / s).astype(int), 0, self.heights.shape[0] - 1)
        k = np.clip(((z - z0) / s).astype(int), 0, self.heights.shape[1] - 1)
        return self.heights[i, k]
