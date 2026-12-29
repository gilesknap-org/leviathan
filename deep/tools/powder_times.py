"""Summarise tests/powder.gd cost runs, dropping each warm-up block."""
import statistics
import sys
from pathlib import Path


def blocks(path, gun):
    rows = [line.split() for line in Path(path).read_text().splitlines() if line.startswith("COST " + gun)]
    if [line[2] for line in rows] != list(map(str, range(7))):
        raise ValueError(f"incomplete run for {gun} in {path}")
    return [[float(x) for x in line[3:9]] for line in rows[1:]]


for weapon in ("rivet_gun", "breacher"):
    print(weapon, " • 6 × 120 frames, median of blocks")
    before, after = (blocks(f, weapon) for f in sys.argv[1:])
    for index, label in enumerate(("GPU ms", "Render CPU ms", "GPU p95 ms", "Fire µs per shot", "Script frame ms", "Script p95 ms")):
        a, b = (statistics.median(row[index] for row in rows) for rows in (before, after))
        print(f"{label:18}   {a:8.3f}   {b:8.3f}   {b - a:+8.3f}")
