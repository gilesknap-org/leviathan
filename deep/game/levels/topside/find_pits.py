"""Where could somebody land, alive, and never get out? On the open ground only (no buildings, no caves):
tools/world/.tools/venv/bin/python game/levels/topside/find_pits.py (from deep/). Walks backwards from the yard road over the
half-metre heights: up to 47 degrees on foot, or a hop of a metre on to something level, or any drop."""
import numpy as np
from scipy import ndimage

h = np.load("tools/world/.tools/build/topside/land.npz")["h"].astype(np.float32); DEEP = -4.0
gx, gz = np.gradient(h, 0.5); level = np.degrees(np.arctan(np.hypot(gx, gz))) < 46
out = np.zeros(h.shape, bool); out[int((64 + 130) * 2), int((4 + 170) * 2)] = True
out |= h < DEEP     # the sea puts people back
moves = [(1, a, b, 0.54 * np.hypot(a, b)) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b]
hops = [(2, a, b, 1.0) for a in range(-2, 3) for b in range(-2, 3) if max(abs(a), abs(b)) == 2]
while True:
    before = out.sum()
    for kind, a, b, rise in moves + hops:
        # there = here shifted by (a, b): from here one may go there when it is out already and not too high
        there = np.roll(out, (-a, -b), (0, 1)); up = np.roll(h, (-a, -b), (0, 1)) - h; ok = np.roll(level, (-a, -b), (0, 1))
        out |= there & (up <= rise) & ((kind == 1) | (ok & level))
    if out.sum() == before: break
bad, n = ndimage.label(~out & (h > DEEP)); sizes = ndimage.sum(np.ones_like(h), bad, range(1, n + 1)) if n else []
print("cells", h.size, "no way out:", int((~out).sum()), "in", n, "places")
for k in np.argsort(sizes)[::-1][:25]:
    c = np.argwhere(bad == k + 1); low = c[h[tuple(c.T)].argmin()]
    print("  %.1f m2, lowest at (%.1f, %.1f, %.1f)" % (sizes[k] / 4, low[0] / 2 - 130, h[tuple(low)], low[1] / 2 - 170))
