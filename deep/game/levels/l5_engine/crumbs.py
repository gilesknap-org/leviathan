"""Takes the crumbs out of the carved rock: bits that hang on nothing, off the cliff's edge and where its formula runs on past the end of the land.
The float scan looks at things, not at the rock itself. Run after each `build.sh level l5_engine rock`, then build with "dress".

  tools/world/.tools/venv/bin/python game/levels/l5_engine/crumbs.py [--list]
"""
import json
import sys
from pathlib import Path

import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

HERE = Path(__file__).resolve().parent
DIR = HERE.parents[2] / "tools/world/.tools/build/l5_engine/rock"
SMALL = 2.0                  # cubic metres; the auricle's two platforms hang by their props and have 26 and 56
LAND = (-230.0, -118.0)      # the shore from end to end, along z; nothing of the cliff belongs beyond

table, raw = json.loads((DIR / "level.json").read_text()), np.fromfile(DIR / "data.bin", np.uint8)
read = lambda s, kind: np.frombuffer(raw[s[0]:s[0] + s[1]].tobytes(), kind)
V, I, start = [], [], [0]
for c in table["chunks"]:
    v = read(c["surface"]["v"], np.float32).reshape(-1, 3) + np.array(c["org"])
    V.append(v); I.append(read(c["surface"]["i"], np.int32).reshape(-1, 3) + start[-1]); start.append(start[-1] + len(v))
V, I = np.vstack(V), np.vstack(I)
# Chunks share the places along their edges, not the points
w = np.unique((V * 200).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel()
f = w[I]; n = w.max() + 1
part = connected_components(coo_matrix((np.ones(len(f) * 2), (np.r_[f[:, 0], f[:, 0]], np.r_[f[:, 1], f[:, 2]])), shape=(n, n)), directed=False)[1]
t = part[f[:, 0]]; m = t.max() + 1
P = V[I]; lo, hi = np.full((m, 3), np.inf), np.full((m, 3), -np.inf)
np.minimum.at(lo, t, P.min(1)); np.maximum.at(hi, t, P.max(1))
o = lo[t]; volume = -np.bincount(t, np.einsum("ij,ij->i", P[:, 0] - o, np.cross(P[:, 1] - o, P[:, 2] - o)), m) / 6
seen = np.bincount(t, minlength=m) > 0
beyond = (hi[:, 0] < -105) & (hi[:, 0] > -125) & ((lo[:, 2] > LAND[1] - 1) | (hi[:, 2] < LAND[0] + 1)) & (hi - lo < 40).all(1)
crumb = seen & ((np.abs(volume) < SMALL) | beyond)
lumps = (crumb & (volume > 0)).sum()          # the others are turned inside out: bubbles shut in the rock, which nobody ever sees
print(f"{seen.sum()} pieces of rock, {crumb.sum()} crumbs with {np.isin(t, np.flatnonzero(crumb)).sum()} triangles: {lumps} lumps in the air, {crumb.sum() - lumps} bubbles in the rock")
for k in np.flatnonzero(seen & ~crumb): print(f"  stays: {volume[k]:10.1f} m3 {lo[k].round(1)} {hi[k].round(1)}")
if "--list" in sys.argv or not crumb.any():
    raise SystemExit
bad = crumb[part[w]]
chunks = []
for c, a, b in zip(table["chunks"], start, start[1:]):
    s = c["surface"]; drop = bad[a:b]
    for q in [s["i"], c["hull_i"], *(d[1] for d in s["lods"])]:
        i = read(q, np.int32).reshape(-1, 3); i = i[~drop[i].any(1)].tobytes()
        raw[q[0]:q[0] + len(i)] = np.frombuffer(i, np.uint8); q[1] = len(i)
    s["lods"] = [d for d in s["lods"] if d[1][1]]
    c["tris"] = s["i"][1] // 12
    if c["tris"]:
        chunks.append(c)
print(f"{len(table['chunks']) - len(chunks)} of {len(table['chunks'])} blocks of rock were nothing else")
table["chunks"] = chunks
raw.tofile(DIR / "data.bin"); (DIR / "level.json").write_text(json.dumps(table))
(HERE / "rock.scn").unlink(missing_ok=True)          # so that the next build makes it anew
