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
from skimage import measure

import field
import solids
from field import BOX, CARVE, CYLINDER, ELLIPSOID, FILL, NONE, SEGMENT, TERRAIN, WIDTH, P
from meshes import simplify

GRID = 4.0
FACING = {"n": 0.0, "w": 90.0, "s": 180.0, "e": -90.0}


class Level:
    def __init__(self, id, title="", seed=1, voxel=0.25, cell=20.0):
        self.id, self.title, self.seed, self.voxel, self.cell = id, title, seed, voxel, cell
        self.prims, self.boxes = [], []          # organic table rows and their bounds
        self.hards = []                          # station boxes: lo, hi, op
        self.heights, self.height_info = np.zeros((2, 2), np.float32), (0.0, 0.0, 1.0)
        self.rooms, self.openings = [], []
        self.pieces, self.colliders = [], []     # kit placements; plain box colliders
        self.lights, self.waters, self.decals, self.nodes, self.scatters = [], [], [], [], []
        self.custom, self.marks, self.floors, self.links = [], [], [], []
        self.settings = {"environment": "station"}
        self.views, self.looks, self.occluders = [], [], []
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

    def arch(self, a, b, rise, radius=0.8, **look):
        """Natural arch of rock springing from a to b."""
        a, b = np.array(a, float), np.array(b, float)
        t = np.linspace(0, 1, 9)
        pts = [(*(a + (b - a) * u + (0, rise * math.sin(math.pi * u), 0)), radius * (1.25 - 0.4 * math.sin(math.pi * u))) for u in t]
        self.tunnel(pts, floor=None, stretch=1.0, smooth=False, op=FILL, **{"blend": 1.0, **look})

    def carve_box(self, lo, hi):
        self.hards.append([*lo, *hi, CARVE])

    def fill_box(self, lo, hi):
        self.hards.append([*lo, *hi, FILL])

    # ---- Station ---------------------------------------------------------------------------
    def room(self, name, x0, z0, x1, z1, y=0.0, h=4.0, wall="wall_panel", floor="floor_plate", ceil="ceil_panel",
             upper=None, skip=(), carve=True, corners=True, margin=0.35):
        """Rectangle on the 4 m grid. wall, floor, ceil: a piece name or {name: weight}. h: a multiple of 4.
        skip: edges left as bare rock, from "nsew"."""
        assert all(abs(v / GRID - round(v / GRID)) < 1e-6 for v in (x0, z0, x1, z1)), f"{name} is off the grid"
        self.rooms.append(dict(name=name, x0=x0, z0=z0, x1=x1, z1=z1, y=y, h=h, wall=wall, floor=floor, ceil=ceil,
            upper=upper or wall, skip=skip, corners=corners))
        if carve:
            self.carve_box((x0 - margin, y - 0.3, z0 - margin), (x1 + margin, y + h + 0.35, z1 + margin))
        return self.rooms[-1]

    def door(self, x, z, axis, y=0.0, kind="door", depth=0.7, leaf=None, width=2.4, height=2.8, **node):
        """Opening in the wall segment centred on (x, z). axis: the direction the wall runs, "x" or "z".
        kind: a wall piece suffix (door, open, window, broken, vent, gap). leaf: kit piece for a working Door ("door_leaf", "blast_door"), with fields of core/level/door.gd."""
        self.openings.append(dict(x=x, z=z, axis=axis, y=y, kind=kind))
        w = {"open": 3.2, "broken": 2.8, "gap": 4.0, "vent": 0.9, "window": 3.2}.get(kind, width) / 2 + 0.05
        lo_y, hi_y = {"window": (0.9, 3.1), "vent": (0.0, 1.0), "gap": (0.0, 4.0), "open": (0, 3.2)}.get(kind, (0.0, height))
        if axis == "x":
            self.carve_box((x - w, y + lo_y - 0.02, z - depth), (x + w, y + hi_y + 0.05, z + depth))
        else:
            self.carve_box((x - depth, y + lo_y - 0.02, z - w), (x + depth, y + hi_y + 0.05, z + w))
        if leaf:
            self.node("Door", (x, y, z), 0 if axis == "x" else 90, name=node.pop("name", f"Door_{x:g}_{z:g}".replace("-", "m")), panel=leaf,
                size=(width, height, 0.3), slide=node.pop("slide", (2.35, 0, 0)), **node)

    def _pick(self, spec):
        if isinstance(spec, str):
            return spec
        names = list(spec)
        w = np.array([spec[n] for n in names], float)
        return names[self.rng.choice(len(names), p=w / w.sum())]

    def piece(self, name, x, y, z, yaw=0.0, scale=1.0, tilt=None, collide=True, group=""):
        """Place a kit piece or prop. tilt: (x, z) degrees for things knocked over."""
        self.pieces.append(dict(name=name, pos=(float(x), float(y), float(z)), yaw=float(yaw), scale=scale, tilt=tilt, collide=collide, group=group))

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
                        self.piece(self._pick(r["floor"]), cx, y, cz, 90 * int(self.rng.integers(4)), collide=False)
                        self.colliders.append(((cx - 2, y - 0.3, cz - 2), (cx + 2, y, cz + 2)))
                    if r["ceil"] and not any(o["kind"] == "skylight" and abs(o["x"] - cx) < 1 and abs(o["z"] - cz) < 1 and y < o["y"] <= y + h + 1 for o in self.openings):
                        self.piece(self._pick(r["ceil"]), cx, y + h, cz, 90 * int(self.rng.integers(4)), collide=False)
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
                        piece = "wall_" + hit[0]["kind"] + ("@" + theme if theme else "") if hit else self._pick(r["wall"] if level == 0 else r["upper"])
                        self.piece(piece, x, yy, z, yaw)
            if r["corners"]:
                for x, z, yaw in ((x0, z0, 180), (x1, z0, 90), (x1, z1, 0), (x0, z1, -90)):
                    for level in range(int(round(h / GRID))):
                        self.piece("corner", x, y + level * GRID, z, yaw, collide=False)

    # ---- Dressing --------------------------------------------------------------------------
    def light(self, kind, x, y, z, yaw=0.0, pitch=0.0, group="", **set):
        """A prefab from res://world/lights/<kind>.tscn. group "power" stays dark until the flag of that name."""
        self.lights.append(dict(kind=kind, pos=(x, y, z), yaw=yaw, pitch=pitch, group=group, set=set))

    def water(self, x0, z0, x1, z1, y, kind="water", depth=2.0, wade=True, **set):
        """Flat water over a rectangle; the rock hides what it does not need, so keep it out of other caves at that height.
        kind: water, sea, brine, acid, tidal (rises and falls with the level's tide). wade: slows and wets the player."""
        if wade and kind != "sea":
            tidal = {"groups": ["tidal"]} if kind == "tidal" else ({"damage": 14.0} if kind == "acid" else {})
            self.node("HazardVolume" if kind == "acid" else "WaterVolume", ((x0 + x1) / 2, y - (depth / 2 if kind == "acid" else 0), (z0 + z1) / 2),
                name=f"Pool{len(self.waters)}", size=(x1 - x0, depth, z1 - z0), **tidal)
        self.waters.append(dict(lo=(x0, z0), hi=(x1, z1), y=y, kind=kind, depth=depth, set=set))

    def decal(self, kind, x, y, z, size=(1.0, 1.0), facing="down", roll=0.0, depth=0.4, **set):
        """Projected picture. facing: down, up, n, s, e, w: the way the projection travels."""
        self.decals.append(dict(kind=kind, pos=(x, y, z), size=size, facing=facing, roll=roll, depth=depth, set=set))

    def scatter(self, name, density, lo=None, hi=None, up=(-1.0, 1.0), scale=(0.7, 1.3), align=0.0, sink=0.05, mask=None,
                collide=False, clear=1.0, cluster=0.0, steep=False, far=45.0):
        """Spread a prop over rock. density: per square metre. up: allowed range of the normal's y. align: 0 upright to 1
        along the normal. mask: (channel "wet"|"flesh"|"mineral", least value). cluster: 0 even to 1 patchy.
        clear: distance kept from marks, doors and paths. far: draw distance."""
        self.scatters.append(dict(name=name, density=density, lo=lo, hi=hi, up=up, scale=scale, align=align, sink=sink, mask=mask,
            collide=collide, clear=clear, cluster=cluster, far=far))

    def mesh(self, build, solid=True, name="", far=0.0, group=""):
        """A one-off solids.Mesh already in level space. solid: gives it exact collision."""
        self.custom.append(dict(mesh=build, solid=solid, name=name, far=far, group=group))
        return build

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
            self.mark("", *s[:3], reach=not (len(s) > 4 and "wall" in s[4]), kind="encounter")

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

    def link(self, a, b, both=False, kind="drop"):
        """Navigation link for a drop or a jump."""
        self.links.append(dict(a=a, b=b, both=both, kind=kind))

    def view(self, name, eye, target, fov=70):
        """A camera for `build.sh views`, and for the frame-time bench."""
        self.views.append(dict(name=name, eye=eye, target=target, fov=fov))

    def look(self, preset, lo, hi, fade=1.5):
        """Inside this box the environment eases to another preset of res://world/environments/looks.gd."""
        self.looks.append(dict(preset=preset, lo=lo, hi=hi, fade=fade))

    def floor_map(self, label, y0, y1):
        self.floors.append((label, y0, y1))

    # ---- Build -----------------------------------------------------------------------------
    def _tables(self, lo, hi):
        lo, hi = np.asarray(lo), np.asarray(hi)
        keep = [i for i, (a, b) in enumerate(self.boxes) if (np.all(b >= lo) and np.all(a <= hi)) or self.prims[i][0] == TERRAIN]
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
        self.samples = [[] for _ in self.scatters]
        for ix in range(first[0], last[0]):
            for iy in range(first[1], last[1]):
                for iz in range(first[2], last[2]):
                    org = np.array([ix, iy, iz]) * c
                    prims, hards = self._tables(org - 2, org + c + 2)
                    if not len(prims) and not len(hards):
                        continue
                    rough, _ = self.sample(org - 1, (int(c) + 3,) * 3, 1.0, False)
                    if rough.min() > 3.2 or rough.max() < -3.2:
                        continue
                    grid, prop = self.sample(org - pad * h, (n + 1 + 2 * pad,) * 3, h)
                    core = grid[pad:-pad, pad:-pad, pad:-pad]
                    if core.min() < 0 < core.max():
                        total += self._chunk(out, (ix, iy, iz), org, grid, prop, pad, h)
        out.info["rock_triangles"] = total
        print(f"rock: {len(out.chunks)} chunks, {total} triangles, {time.time() - started:.0f} s")

    def _chunk(self, out, key, org, grid, prop, pad, h):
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
        wet, fl, mi, flat = (at(prop[i], p) for i in range(4))
        world = (v * h + org).astype(np.float32)
        masks = field.paint(world, nrm.astype(np.float32), self.seed, wet, fl, mi, flat)
        col = np.concatenate([masks, ao[:, None]], 1).astype(np.float32)
        t = world[idx]
        if (np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) * nrm[idx[:, 0]]).sum() < 0:
            idx = idx[:, ::-1].copy()
        local = (v * h).astype(np.float32)
        base = simplify(local, idx, 0.004, attributes=np.concatenate([nrm, col], 1), weights=[0.02] * 3 + [0.02] * 4)
        used, inv = np.unique(base, return_inverse=True)
        base = inv.reshape(-1, 3).astype(np.int32)
        local, nrm, col, world = local[used], nrm[used].astype(np.float32), col[used], world[used]
        lods = [(err, simplify(local, base, err)) for err in (0.03, 0.09, 0.3)]
        hull = simplify(local, base, 0.045)
        deep = grid[pad % 3::3, pad % 3::3, pad % 3::3]
        out.chunk(key, org, local, nrm, col, base, lods, hull, self._occluder(deep, pad, h, org))
        self._sample_scatter(world, nrm, col, base)
        return len(base)

    def _occluder(self, grid, pad, h, org):
        if not grid.min() < 0.7 < grid.max():
            return None
        v, idx, _, _ = measure.marching_cubes(grid, 0.7)
        v = ((v * 3 + pad % 3 - pad) * h).astype(np.float32)
        idx = simplify(v, idx.astype(np.int32), 0.35, lock=False)
        return (v, idx) if len(idx) else None

    def _sample_scatter(self, v, n, col, idx):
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
