"""Compare every field of a seeded balance batch, including a same-build repeat."""
from pathlib import Path
from statistics import mean
import json
import sys


def read(path):
    cases = json.loads(Path(path).read_text())
    return {(c["mix"], c["difficulty"], c["skill"], i): row
            for c in cases for i, row in enumerate(c["rows"])}


first = read(sys.argv[1])
assert first
for path in sys.argv[1:]:
    rows = read(path)
    assert first.keys() == rows.keys()
    print(Path(path).name, len(rows), "fights")
    for key in ("win", "time", "taken", "shots", "hits"):
        print(" ", key, round(mean(row[key] for row in rows.values()), 3))
    changed = [case for case in first if first[case] != rows[case]]
    print(" ", len(changed), "changed rows,", sum(first[c]["win"] != rows[c]["win"] for c in changed), "different winners")
    for case in changed:
        print(" ", case, [k for k in first[case] if first[case][k] != rows[case][k]])
