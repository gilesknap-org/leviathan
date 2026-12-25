"""Groups of objects that say who was here. `L.set(sets.tea_break, x, y, z, yaw)`; see "Sets" in deep/docs/WORLD.md.

Every set is a function of a Spot. Inside it, positions are (x, z) from the anchor in the set's own frame, like a kit piece's:
its back is against +Z and it faces -Z. Written once, turned and shuffled anywhere: `seed` changes the small things.
"""
import json
import math
from pathlib import Path

import numpy as np

KIT = json.loads((Path(__file__).resolve().parents[2] / "game/world/kit/kit.json").read_text())


class Spot:
    def __init__(self, L, x, y, z, yaw=0.0, seed=None, ground=False):
        """ground: the place is a cave floor, so let every piece down on to the rock by itself."""
        self.L, self.pos, self.yaw, self.ground = L, (x, y, z), yaw, ground
        self.rng = np.random.default_rng(abs(hash((round(x, 2), round(z, 2), L.seed))) if seed is None else seed)

    def to(self, x, z, y=0.0):
        """Level position of a point of this set."""
        c, s = math.cos(math.radians(self.yaw)), math.sin(math.radians(self.yaw))
        return self.pos[0] + x * c + z * s, self.pos[1] + y, self.pos[2] - x * s + z * c

    def chance(self, p):
        return self.rng.random() < p

    def pick(self, *names):
        return names[self.rng.integers(len(names))]

    def piece(self, name, x, z, yaw=0.0, y=0.0, loose=0.3, scale=1.0, tilt=None, collide=None):
        """loose: 0 is exactly there; 1 is wherever it was dropped (12 cm, 25 degrees). Things under 35 cm have no collision unless you ask."""
        j = self.rng.uniform(-1, 1, 3) * loose
        px, py, pz = self.to(x + j[0] * 0.12, z + j[1] * 0.12, y)
        if collide is None:
            collide = (KIT[name]["hi"][1] - max(KIT[name]["lo"][1], 0)) * scale > 0.35
        self.L.piece(name, px, py, pz, self.yaw + yaw + j[2] * 25, scale, tilt, collide)
        if self.ground and y < 0.05:
            self.L.pieces[-1]["drop"] = True
        return KIT[name]["hi"][1] * scale + y

    def on(self, base, x, z, yaw, *small, loose=0.3, top=None, **kw):
        """A piece with small things on top: names, or (name, dx, dz[, yaw]) from its middle. top: height of the surface if not the highest point."""
        s = self.piece(base, x, z, yaw, loose=loose, **kw)
        held = self.L.pieces[-1]; bx, by, bz = held["pos"]; turn = held["yaw"]
        half = min(KIT[base]["hi"][0], 0.9) * 0.7
        c, sn = math.cos(math.radians(turn)), math.sin(math.radians(turn))
        for i, it in enumerate(small):
            it = (it,) if isinstance(it, str) else it
            dx, dz = it[1:3] if len(it) > 2 else (-half + 2 * half * (i + 0.5) / len(small), self.rng.uniform(-0.12, 0.12))
            self.L.piece(it[0], bx + dx * c + dz * sn, by + (top or s) + 0.005, bz - dx * sn + dz * c, turn + (it[3] if len(it) > 3 else self.rng.uniform(-60, 60)), collide=False)
            if held.get("drop"):
                self.L.pieces[-1]["ride"] = held
        return s

    def light(self, kind, x, z, y, yaw=0.0, pitch=0.0, **k):
        self.L.light(kind, *self.to(x, z, y), self.yaw + yaw, pitch, **k)

    def decal(self, kind, x, z, size=(1.0, 1.0), y=0.05, facing="down", roll=None, **k):
        """facing "down", or "back": on the wall behind the set (quarter turns only)."""
        if facing == "back":
            facing = {0: "s", 90: "e", 180: "n", 270: "w"}[round(self.yaw) % 360]
        self.L.decal(kind, *self.to(x, z, y), size, facing, self.rng.uniform(0, 360) if roll is None and facing == "down" else roll or 0.0, **k)

    def cable(self, a, b, **k):
        """Between two (x, z, y)."""
        self.L.cable(self.to(*a), self.to(*b), **k)

    def effect(self, kind, x, z, y, **k):
        self.L.effect(kind, *self.to(x, z, y), **k)

    def heap(self, x, z, big=(), mid=(), small=(), radius=1.5, loose=1.0):
        """Three sizes, thickest in the middle: large things at the heart, middling round them, small ones further out."""
        for names, near, far in ((big, 0.0, 0.25), (mid, 0.45, 0.75), (small, 0.6, 1.25)):
            turn = self.rng.uniform(0, math.tau)
            for i, n in enumerate(names):
                a = turn + math.tau * i / max(len(names), 1) + self.rng.uniform(-0.4, 0.4); r = radius * self.rng.uniform(near, far) if len(names) > 1 or near else 0.0
                self.piece(n, x + r * math.cos(a), z + r * math.sin(a), self.rng.uniform(0, 360), loose=loose)


# ---- Station ---------------------------------------------------------------------------------------
def tea_break(s, lamp=True):
    """Two people sat down for ten minutes. 2 x 1.6 m."""
    s.on("crate_wood", 0, -0.1, 0, ("mug", -0.3, -0.1), ("mug", 0.28, 0.15), ("tin", 0.05, 0.2), ("papers", 0.0, -0.1, 70), *([("lamp_desk", -0.42, 0.3, 200)] if lamp else []))
    s.piece("chair", -1.05, -0.2, -80, loose=0.8); s.piece(s.pick("chair", "chair_fallen", "crate_wood_small"), 1.05, -0.3, 95, loose=1)
    s.piece("boots", -0.9, 0.55, 20); s.piece("bottle", 0.7, 0.45); s.piece("tin", 0.85, 0.3); s.decal("stain", 0.4, -0.5, (0.9, 0.8))
    if lamp:
        s.light("spot", -0.4, 0.2, 1.5, 0, -70, energy=1.6, reach=3.5, angle=60, color="ffb868", shadow="off")


def half_done(s, lamp=True):
    """A pump or a pipe taken apart and left. 3 x 2 m."""
    s.on("pallet", 0, 0, 5, ("pipe_valve", -0.2, 0.1, 80), ("pipe_bend", 0.4, -0.2, 30), top=0.33)
    s.piece("pipe_straight", 1.15, 0.2, 12, y=0.2, loose=0.5); s.piece("pipe_straight", 1.6, 0.0, -4, y=0.2, loose=0.5); s.piece("pipe_t", 1.4, 0.1, 50, y=0.55)
    s.piece("toolbox", -1.0, -0.2, 30); s.piece("helmet", -0.8, 0.5, 140); s.piece("papers", -0.6, -0.8, 40); s.piece("gas_bottles", -1.4, 0.7, 0); s.piece("mug", -1.05, 0.25); s.piece("tin", 0.7, -0.75)
    s.decal("stain", 0.3, -0.5, (1.8, 1.5)); s.decal("scorch", 1.2, -0.7, (0.8, 0.8))
    if lamp:
        s.piece("lamp_flood", -1.7, -0.5, -60, collide=False); s.light("spot", -1.6, -0.6, 1.8, -70, -35, energy=4, reach=6, angle=42, shadow="off")


def stores(s):
    """What was stacked here and what has been taken since. 4 x 1.6 m, against a wall."""
    s.piece("crate_stack", -1.4, 0.1, 4); s.piece("crate_wood", -0.1, 0.1, 8); s.piece("crate_wood_small", -0.2, 0.05, 30, y=0.86, collide=False); s.piece("tarp_covered", 1.4, 0.0, 180)
    s.piece("crate_wood_broken", -0.6, -1.0, 40, loose=1); s.piece("barrel", 0.65, 0.3, 0); s.piece("sandbags", 2.6, 0.2, 5); s.piece("ammo_box", 0.5, -0.5, 60); s.piece("rope" if "rope" in KIT else "cable_bundle", 0.9, -0.9, 10); s.piece("papers", 0.1, -0.8, 50); s.piece("tin", -1.3, -0.7)
    s.decal("stain", 0.3, -0.6, (2.2, 1.4))


def plant_wall(s, circuit=""):
    """The works on a wall: valves, stand-pipes, a cabinet, a leak. 4 m, against a wall."""
    s.piece("pipe_stand", -1.2, 0.05, 0, loose=0); s.piece("pipe_valve", -1.2, 0.05, 90, y=0.85, loose=0, collide=False); s.piece("pipe_straight", -0.1, 0.05, 90, y=0.85, loose=0, collide=False); s.piece("pipe_bend", 0.95, 0.05, 90, y=0.85, loose=0, collide=False)
    s.piece("cabinet", 1.75, 0.0, 90, loose=0.1); s.piece("cable_bundle", 1.0, -0.4, 20, loose=1); s.piece("toolbox", -0.3, -0.5, 25); s.piece("gas_bottle", -1.9, 0.1); s.piece("gas_bottle", -2.1, 0.05)
    s.decal("rust_run", -1.2, 0.3, (0.7, 1.6), y=0.7, facing="back"); s.decal("stain", -1.0, -0.5, (1.4, 1.0)); s.effect("drip", -1.2, -0.05, 1.4, size=(0.2, 1.0, 0.2))


def watch(s):
    """Somebody kept a night watch from this chair. 2 m, against a wall."""
    s.on("desk", 0, 0, 0, ("radio", 0.45, 0.05, 0), ("book", -0.1, -0.15), ("mug", -0.35, -0.1), ("lamp_desk", -0.55, 0.1, 160), top=0.79)
    s.piece("chair", 0.1, -0.75, 170, loose=0.8); s.piece("cabinet", 1.15, 0.0, 90); s.piece("boots", -1.05, -0.1); s.piece("papers", 0.7, -0.8); s.piece("bottle", -0.85, 0.15)
    s.light("desk", -0.55, 0.1, 0.79, 160, energy=1.2)


# ---- Caves -----------------------------------------------------------------------------------------
def survey_camp(s, lamp=True):
    """Two surveyors, a lamp, a box of samples. 4 x 3 m, on a cave floor."""
    s.on("crate_steel", 0, 0, 10, ("papers", -0.2, 0, 15), ("mug", 0.35, 0.1), ("tin", 0.45, -0.15), ("microscope", -0.5, 0.1, 160))
    s.piece("crate_wood_small", -0.9, -0.5, 30, loose=1); s.piece("crate_wood_small", 1.2, -0.3, 10, loose=1); s.piece("survey_post", -1.7, -0.8, 0); s.piece("survey_post", 1.9, -1.4, 40, tilt=(4, 9))
    s.piece("toolbox", 1.0, 0.5, 70); s.piece("helmet", -0.8, 0.45, 200); s.piece("cable_bundle", -1.5, 0.4, 0, loose=1); s.piece("boots", 0.55, 0.7, 170); s.piece("jar_specimen", -0.3, -0.75); s.piece("jar_specimen", -0.12, -0.8); s.piece("papers", 0.6, -1.0, 110)
    if lamp:
        s.piece("lamp_flood", 1.7, 0.5, 40, collide=False); s.light("spot", 1.6, 0.4, 1.8, 55, -40, energy=6, reach=8, angle=50, shadow="off", color="ffd8a0", fog=0.2)


def fallen(s, big="rock_c"):
    """Where the roof came down. 4 m across, on a cave floor."""
    s.heap(0, 0, (big, "rubble_rock"), ("rock_a", "rock_b", "rock_a", "rubble_rock"), ("rock_b", "pebbles", "pebbles", "pebbles", "rock_b"), radius=1.7)


def garden(s, amber=False):
    """A bed of cave growth round a wet stone, thick at the heart. 3 m across."""
    s.heap(0, 0, ("rock_c",), ("fungus_tall", "fungus_tall", "fungus", "stalagmite"), ("fungus", "fungus", "shell_cluster", "pebbles", "fungus", "pebbles"), radius=1.4)
    if amber:
        s.piece("amber_cluster", 0.4, 0.5, 40, loose=1, collide=False)
    s.light("bio", 0, 0, 0.9, energy=1.8, reach=5)


def resting(s):
    """One person's corner: a mat, a book, a light left on. 2.5 x 1.5 m."""
    s.piece("vance_cot", 0, 0.1, 90); s.on("crate_wood_small", -1.35, 0.1, 10, ("lamp_desk", 0, 0.05, 200), ("photo_frame", 0.15, -0.12, 0)); s.piece("boots", 0.4, -0.65, 10); s.piece("book", -0.8, -0.6); s.piece("mug", -1.1, -0.45); s.piece("tin", 1.2, 0.2); s.piece("bottle", 1.25, 0.05)
    s.light("desk", -1.35, 0.1, 0.5, 200, energy=1.4)


def track_end(s):
    """The end of a tramway, and what was on it. 5 x 2.5 m; runs along X."""
    s.piece("rail_straight", -1.5, 0, 90, loose=0, collide=False); s.piece("rail_buffer", 1.6, 0, 90, loose=0); s.piece("minecart_tipped", -1.2, -1.2, 70, loose=0.6); s.piece("minecart_ore", 0.2, 0, 90, loose=0.1)
    s.heap(-2.0, -1.4, (), ("rock_a", "rock_b"), ("pebbles", "pebbles", "rock_b"), radius=0.9); s.piece("helmet", 0.6, -1.0); s.piece("cable_bundle", 1.6, -0.9, 0, loose=1)
