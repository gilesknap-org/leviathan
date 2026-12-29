"""Run with tools/run.sh blender tools/foreman/foreman.py <scratch>."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from cab import cab
from drive import arms, clamp, drum, legs
from dunmore import head, pilot
from works import p

cache = Path(sys.argv[-1])
for s, side in [(1, "_r"), (-1, "_l")]:
    legs(s, side)
    arms(s, side)
drum()
clamp()
cab()
pilot()
head(cache)
p.pack(cache)
