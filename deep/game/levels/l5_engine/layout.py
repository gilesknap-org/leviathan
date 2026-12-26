"""Level 5, the Engine. Read deep/docs/levels/l5_engine.md first: it has the plan and the heights.

The heart's axis is the origin and the lower ring is y 0. rock.py cuts, heart.py sculpts her, steel.py builds the rig, escape.py the way out,
play.py places fights and finds, dress.py lights and tells stories. L5_VOXEL=0.5 builds a coarse rock for trying things out."""
import json
import math
import os
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import rock
from cavekit import Level

HERE = "../../levels/l5_engine/materials/"


WALL = ["vessel_gill", "vessel_opening", "fungus_shelf", "hanging_sac", "thread_", "cable_clamp", "shell_cluster", "drill_pipe_wound", "warden_alcove", "cartilage_arch"]


class Engine(Level):
    def sample(self, lo, shape, step, detail=True):
        grid, prop = super().sample(lo, shape, step, detail)
        return (np.full(shape, 9.0, np.float32), np.zeros((4, *shape), np.float32)) if grid is None else (grid, prop)


    def _air(self, x, y, z):
        """Whether a thing can stand here: rock within a stride below, and air at knee and shoulder."""
        g = self.sample((x, y - 1.0, z), (1, 11, 1), 0.25, False)[0][0, :, 0]; return g[0] > 0 and g[6] < 0 and g[10] < 0

    def set(self, build, x, y, z, yaw=0.0, seed=None, ground=False, **options):
        """On rock a set steps forward, away from the wall behind it, until all of it has floor."""
        if ground:
            a = math.radians(yaw); f = np.array([-math.sin(a), 0, -math.cos(a)]); r = np.array([math.cos(a), 0, -math.sin(a)]); best = (-1, 0.0)
            for k in range(6):
                p = np.array([x, y, z]) + f * 0.4 * k; good = sum(self._air(*(p + r * u - f * v)) for u, v in ((0, 0), (-1.3, 0), (1.3, 0), (0, 0.6), (0, -0.8)))
                if good > best[0]: best = (good, 0.4 * k)
                if good == 5: break
            if best[0] < 3: print(f"set {build.__name__} at ({x:.0f}, {y:.0f}, {z:.0f}): only {best[0]} of 5 points have floor")
            x, y, z = np.array([x, y, z]) + f * best[1]
        n = len(self.pieces); super().set(build, float(x), float(y), float(z), yaw, seed, ground, **options)
        # What a set laid on something at a fixed height goes down with whatever is under it
        new = self.pieces[n:]; low = [p for p in new if p.get("drop")]
        for p in new:
            if low and "drop" not in p and "ride" not in p: p["ride"] = min(low, key=lambda q: math.hypot(p["pos"][0] - q["pos"][0], p["pos"][2] - q["pos"][2]))

    def settle(self):
        """What found no rock to stand on is inside a wall or over an edge: take it away, and what lay on it."""
        super().settle(); gone = set()
        for p in self.pieces:
            if p.get("drop"):
                x, y, z = p["pos"]; g = self.sample((x, y - 0.2, z), (1, 9, 1), 0.05, False)[0][0, :, 0]
                if g[0] <= 0 or g[-1] >= 0.05: gone.add(id(p))
        # and nothing solid stands on a way through
        ways = [(np.array(a), np.array(b)) for w in json.loads((Path(__file__).parent / "test/routes.json").read_text()).values() for a, b in zip(w, w[1:])]; A, B = np.array([w[0] for w in ways]), np.array([w[1] for w in ways]); E = B - A
        for p in self.pieces:
            if p.get("drop") and p["collide"]:
                q = np.array(p["pos"]); t = np.clip(((q - A) * E).sum(1) / np.maximum((E * E).sum(1), 1e-6), 0, 1); d = q - A - t[:, None] * E
                if np.any((np.hypot(d[:, 0], d[:, 2]) < 1.25) & (np.abs(d[:, 1]) < 1.5)): gone.add(id(p))
        # Three that the checker found hanging where the rock curves away under one corner
        for q in ((30.0, 1.7, -15.9), (-76.9, 7.6, 7.5), (-56.5, 119.7, -185.4)): gone |= {id(p) for p in self.pieces if np.abs(np.array(p["pos"], float) - q).max() < 0.6}
        gone |= {id(p) for p in self.pieces if "ride" in p and id(p["ride"]) in gone}
        print("settled:", sum(bool(p.get("drop")) for p in self.pieces), "stand on rock,", len(gone), "taken away"); self.pieces = [p for p in self.pieces if id(p) not in gone]
        # The checker looks for floor under every piece; these hang on walls, and walls.py has found the rock behind each
        for m in ("__main__", "build"):
            if hasattr(sys.modules.get(m), "HUNG"): sys.modules[m].HUNG += [n for n in WALL if n not in sys.modules[m].HUNG]

    def check_leaks(self, step=0.5):
        """The cliff over the sea runs out through the west side of the world, which is open sky and not a leak."""
        out = []
        for p in super().check_leaks(step):
            x, y, _ = (float(v) for v in p[p.index("[") + 1:-1].split(","))
            if not (x < -95 and y > 120): out.append(p)
        return out


def make():
    L = Engine("l5_engine", "The Engine", seed=55, voxel=float(os.environ.get("L5_VOXEL", 0.4)))
    L.settings["environment"] = "engine"          # cold and dark: she is the one warm thing in it
    L.settings["rock"] = HERE + "engine_rock"
    L.settings["kit"] = {"scan_boulder_" + k: HERE + "stone_" + k for k in "bcde"}          # engine_stones.gd: other ones on the shore
    # Two kinds throw no shadow. What sways or pulses by its shader: every lamp it stands in would draw all its shadows again in every picture
    # (engine_still.gd does it for the trunk and the shell). And what is flat, or no bigger than a shoe: up to sixteen lamps would draw each of them.
    L.settings["no_shadow"] = ["Vessels", "Heart", "HallLanterns", "HallCords", "fungus", "fungus_tall", "fungus_shelf", "roots",
        "Signs", "Brackets", "ceil_light", "ceil_light_b", "toolbox", "mug", "boots", "helmet", "papers", "book", "bottle", "tin", "plate", "cable_bundle"]
    L.crag("crags_yard")          # scans.py
    L.settings["fx"] = dict(interval=9.0, strength=0.9, breath_period=0.0, dust=0.5, thump_sound="thump_near", thump_db=-3.0)
    L.settings["level"] = dict(theme="l5", first_objective="Walk up to the membrane")
    for look, lo, hi in (("cistern", (-6, 46, -104), (46, 74, -64)), ("cistern", (-12, 22, 57), (12, 34, 90)), ("cistern", (-98, 78, -150), (-60, 126, -114)), ("workings", (-86, 102, -194), (-46, 150, -152)), ("fever", (-84, 4, -14), (-49, 24, 18))): L.look(look, lo, hi, 4.0)
    rock.rock(L); rock.way_out(L)
    import steel, escape, play, dress, aboard, views
    steel.build(L); escape.build(L); play.fill(L); dress.build(L); aboard.build(L); views.build(L)
    for f in (("ring", -4, 6), ("low", 5, 13), ("bridge", 13, 19), ("deck", 19, 29), ("shelf", 29, 38), ("crown", 38, 48), ("garden", 48, 60), ("hall and bell", 82, 100), ("arches", 102, 128), ("topside", 150, 180)):
        L.floor_map(*f)
    return L
