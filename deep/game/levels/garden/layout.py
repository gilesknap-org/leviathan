"""The Garden. Map and reasoning: deep/docs/levels/garden.md. gbody.py carves it, gdress.py plants and lights it, gplay.py fills it, gviews.py looks at it."""
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
for p in (HERE.parent / "l4_fever", HERE):
    if str(p) in sys.path:
        sys.path.remove(str(p))
    sys.path.insert(0, str(p))
import gbody
import gdress
import gplay
import gviews
from tissue import Fever


def make():
    L = Fever("garden", "The Garden", seed=71)
    L.settings["level"] = dict(theme="garden", first_objective="Follow the path down", test_loadout=dict(weapons=["spanner", "rivet_gun", "breacher"],
        reserve=dict(rivets=48, shells=8), loaded=dict(rivet_gun=12, breacher=2), injectors=2, flares=1))
    L.settings["environment"] = "fever"
    L.loose = 3.0          # the carving leaves one blade of 2.5 m3 in the air beside a pillar of the hollow
    L.settings["rock"] = "../../levels/garden/materials/skin"
    L.settings["fx"] = dict(interval=9.0, strength=0.45, breath_period=24.0, dust=0.5, ceiling_dust=False)
    gbody.carve(L)
    gdress.build(L)
    gplay.build(L)
    gviews.build(L)
    for f in (("edge", -1, 6), ("meadow", -8, 3), ("hollow floor", -27, -12), ("shelves", -6, 2)):
        L.floor_map(*f)
    return L
