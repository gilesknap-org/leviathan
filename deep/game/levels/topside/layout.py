"""Topside. Plan, sight lines, fights and texts: deep/docs/levels/topside.md. The ground is land.py; what stands on it is
buildings.py, camp.py and wild.py; everything that acts is play.py."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import buildings
import cladding
import camp
import land
import play
import wild
import corners
from cavekit import Level


class Island(Level):
    """An open island needs no sea bed: chunks that lie wholly under water are left out."""
    def _chunk(self, key, org, *rest, **more):
        return None if org[1] + self.cell <= -19 else super()._chunk(key, org, *rest, **more)

    def check_leaks(self, *args, **more):
        "Open sky and open sea: nothing here is meant to be shut."
        return []


def make():
    ground = land.load()
    L = Island("topside", "Topside", seed=27, voxel=0.5)
    L.land = ground
    L.terrain(land.BOX, ground.height, step=land.STEP, rough=0.5, wet=0.1)
    L.settings |= dict(environment="storm", fx=dict(interval=9.0, thump_sound="thump_far", thump_db=-14.0, strength=0.12, dust=0.0, ceiling_dust=False, breath_period=27.0))
    L.start(100, ground.at(100, 61), 61, -70)
    from PIL import Image
    Image.fromarray(ground.masks()).save(Path(__file__).parent / "masks.png")
    for name, points in land.WAYS.items():
        L.path(*[(p[0], ground.at(p[0], p[2]), p[2]) for p in points], width=2.2 * land.WIDTH.get(name, 1.35))
    for name in ("wake", "south", "head", "quay", "camp", "north", "yard", "fallen"): L.crag("crags_" + name)
    L.crag("crumbs", solid=False, far=60); L.crag("gravel", solid=False, far=45); L.crag("slabs", solid=False)
    buildings.build(L); camp.build(L); wild.build(L); corners.build(L); play.build(L)
    look(L, ground)
    return L


def look(L, g):
    """Places to stop. Each is looked at in every direction before the level is called done."""
    def eye(name, x, z, to, up=1.7):
        L.view(name, (x, g.at(x, z) + up, z), to)
    eye("smoke", 99, 56, (99, 9, -20)); eye("wake", 100, 61, (150, 1, 40)); eye("wake_up", 100, 61, (72, 14, 10)); eye("beach_n", 98, 40, (104, 2, -20))
    eye("beach_s", 97, 30, (92, 3, 80)); eye("camp", 97, -6, (99, 1, -30)); eye("terrace", 66, -30, (20, 24, -20)); eye("terrace_e", 60, -40, (140, 6, -60))
    eye("light_from", 40, -72, (60, 34, -96)); eye("north", 60, -84, (0, 28, -130)); eye("ring", 3, -106, (3, 32, -135)); eye("huts", -30, -92, (-60, 30, -84))
    eye("saddle", -29, 8, (-10, 46, 14)); eye("saddle_w", -29, 8, (-90, 20, 40)); eye("crater", 6, 20, (90, 10, -10)); eye("kite", 40, 100, (0, 40, 20)); eye("kite_e", 40, 100, (120, 10, 60))
    eye("rig", -40, 60, (-60, 34, 70)); eye("flank", -45, 30, (-20, 44, 5)); eye("grass", -36, 60, (-10, 40, 20), 0.9)
    L.view("air", (210, 95, 120), (0, 15, -10)); L.view("air_w", (-190, 90, -140), (0, 20, 0))
    # The small things, from where they ask to be walked up to
    for name, x, z, tx, tz, up in (("fan", 4, -57, -2, -62, 2.4), ("ribs", -74, 22, -84, 28, 1.4), ("scope", -77.5, -41, -82, -44, 1.2), ("dinghy", 10.5, 134, 6, 139, 0.6), ("three", 33, -55, 28, -58, 1.3), ("crow", 12.5, 89.5, 8, 86, 1.4),
            ("fold", -68, -63, -76, -67, 0.8), ("surveyors", -41, 108, -46, 113, 0.6), ("nellie", 101, 14, 112, 27, 1.0), ("fire", 102.5, -13.5, 98, -19, 0.6), ("tide", 97.5, 47, 102, 51, -0.6), ("yard", 60, 10, 40, -20, 2.0), ("mast", -35.5, 13.5, -27, 7, 1.0),
            ("bath", -18, 105, -14.5, 110, 0.4), ("cave", 72, 92.6, 62, 91, 1.4), ("post", 66, -22, 71, -25.5, 0.6), ("gate", -26, 12, -14, 18, 2.0), ("carving", -42, -90, -45, -95, 1.0)):
        eye("c_" + name, x, z, (tx, (g.at(tx, tz) if name != "cave" else 0.6) + up, tz))
