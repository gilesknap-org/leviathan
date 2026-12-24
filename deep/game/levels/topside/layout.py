"""Topside. Plan, sight lines, fights and texts: deep/docs/levels/topside.md. The ground is land.py; what stands on it is
buildings.py, camp.py and wild.py; everything that acts is play.py."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import buildings
import camp
import land
import play
import wild
from cavekit import Level


class Island(Level):
    """An open island needs no sea bed: chunks that lie wholly under water are left out."""
    def _chunk(self, out, key, org, *rest):
        return 0 if org[1] + self.cell <= -19 else super()._chunk(out, key, org, *rest)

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
    buildings.build(L); camp.build(L); wild.build(L); play.build(L)
    look(L, ground)
    return L


def look(L, g):
    """Places to stop. Each is looked at in every direction before the level is called done."""
    def eye(name, x, z, to, up=1.7):
        L.view(name, (x, g.at(x, z) + up, z), to)
    eye("wake", 100, 61, (150, 1, 40)); eye("wake_up", 100, 61, (72, 14, 10)); eye("beach_n", 98, 40, (104, 2, -20))
    eye("beach_s", 97, 30, (92, 3, 80)); eye("camp", 97, -6, (99, 1, -30)); eye("terrace", 66, -30, (20, 24, -20)); eye("terrace_e", 60, -40, (140, 6, -60))
    eye("light_from", 40, -72, (60, 34, -96)); eye("north", 60, -84, (0, 28, -130)); eye("ring", 3, -106, (3, 32, -135)); eye("huts", -30, -92, (-60, 30, -84))
    eye("saddle", -29, 8, (-10, 46, 14)); eye("saddle_w", -29, 8, (-90, 20, 40)); eye("crater", 6, 20, (90, 10, -10)); eye("kite", 40, 100, (0, 40, 20)); eye("kite_e", 40, 100, (120, 10, 60))
    eye("rig", -40, 60, (-60, 34, 70)); eye("flank", -45, 30, (-20, 44, 5)); eye("grass", -36, 60, (-10, 40, 20), 0.9)
    L.view("air", (210, 95, 120), (0, 15, -10)); L.view("air_w", (-190, 90, -140), (0, 20, 0))
