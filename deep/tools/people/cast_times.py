"""Compare consecutive pairs of material passes in people_survey's cost mode."""
import sys
from pathlib import Path
from statistics import median


def compare(samples, view):
    rows = [sample for sample in samples if sample[1] == view]
    if len(rows) != 16 or [r[3] for r in rows] != ["old", "new", "new", "old"] * 4:
        raise ValueError(f"Incomplete capture for {view}")
    print(view, "   old    new    paired median    min    max    (ms)")
    for index, label in enumerate(["GPU", "CPU", "GPU 17/18"], 4):
        pairs = [sorted(rows[i:i+2], key=lambda r: r[3], reverse=True) for i in range(0, 16, 2)]
        old, new = zip(*[(float(a[index]), float(b[index])) for a, b in pairs])
        delta = [b-a for a, b in zip(old, new)]
        print(f"{label:9} {median(old):6.3f} {median(new):6.3f} {median(delta):+9.3f}"
              f" {min(delta):+8.3f} {max(delta):+8.3f}")


for filename in sys.argv[1:]:
    lines = Path(filename).read_text().splitlines()
    print(Path(filename).parent.name, *(s for s in lines if s.startswith(("VIEW ", "MATERIALS "))))
    for view in ("group", "face"):
        compare([s.split() for s in lines if s.startswith("COST ")], view)
