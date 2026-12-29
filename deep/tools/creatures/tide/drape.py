"""Populate the drape cache in a separate Blender job before sculpting."""
from pathlib import Path
import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import human
from lib.build import reset

reset()
human.suit_grid()
