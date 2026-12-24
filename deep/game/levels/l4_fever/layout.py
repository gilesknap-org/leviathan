"""Level 4, the Fever. Map and reasoning: deep/docs/levels/l4_fever.md. body.py carves it, dress.py grows and lights it, ground.py covers the floors,
works.py builds what Halden left, play.py fills it."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import body
from tissue import Fever


def make():
    L = Fever("l4_fever", "The Fever", seed=44)
    L.settings["environment"] = "fever"
    L.settings["rock"] = "../../levels/l4_fever/materials/tissue"
    L.settings["fx"] = dict(interval=9.0, strength=0.6, breath_period=27.0, dust=0.4, ceiling_dust=False)
    body.carve(L)
    for name in ("dress", "works", "ground", "play", "views"):
        try:
            mod = __import__(name)
        except ModuleNotFoundError as e:
            if e.name != name:
                raise
            print("no", name, "yet"); continue
        mod.build(L)
    for f in (("hall", -1.5, 3), ("gallery", 9, 12), ("under", -16, -8), ("canal", -8, -2), ("bore", -10, 1.5), ("garden high", 17, 30)):
        L.floor_map(*f)
    return L
