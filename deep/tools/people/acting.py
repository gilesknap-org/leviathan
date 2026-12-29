"""Compare the frame-by-frame trace of the Kettle scene, including the face."""
import json
from array import array
from base64 import b64decode
import sys
from collections import Counter
from pathlib import Path


def read(name):
    frames = {}
    for row in Path(name).read_text().splitlines():
        frame, who, *pose = json.loads(row)
        frames[who, frame] = pose
    return frames


a, b = map(read, sys.argv[1:])
assert a.keys() == b.keys() and len(a) >= 1139 * 3
for who in ("olwen", "kit", "lamb"):
    counts = Counter()
    peaks = Counter()
    n = 0
    print(who)
    first = {}
    for key in a:
        if key[0] != who:
            continue
        n += 1
        original, revised = a[key], b[key]
        for i, label in enumerate(("clip", "time", "bone transforms")):
            if original[i] != revised[i]:
                counts[label] += 1
                if i == 2:
                    x, y = (array("f", b64decode(r[i])) for r in (original, revised))
                    assert len(x) == len(y)
                    peaks[label] = max(peaks[label], max(abs(u-v) for u, v in zip(x, y)))
        for label, weight in original[3].items():
            delta = abs(weight-revised[3][label])
            if delta > 0.000001 and key[1] == 0:
                first[label] = delta
            elif delta > 0.000001:
                counts[label] += 1
                peaks[label] = max(peaks[label], delta)
        if key[1] in (91, 229, 260, 376, 570, 654):
            print("  %5.2f" % (key[1]/30), *[f"{x[0]} {x[1]:.3f}  lids {x[3]['blink_l']:.3f} {x[3]['blink_r']:.3f}" for x in (original, revised)])
    print("Pre-roll, before first animation update", first)
    print(n, "samples including pre-roll, subsequent weight changes and all pose changes", dict(counts), "largest differences", dict(peaks))
