"""Sets loose things down on the rock as it was really cut: floors carry up to 20 cm of noise and blending."""
import numpy as np

FLOORS = [12.0, 8.0, 6.0, 5.4, 4.5, 1.0, 0.2, 0.0, -1.0, -2.0, -8.8, -8.9, -9.6, -10.2, -36.0]
LOOSE = {"Pickup", "LogEntry", "ExplosiveBarrel", "TimberProp"}
STEP = 0.08


def ground(L, x, y, z, reach=0.9):
    """Height of the rock floor near y, or None."""
    n = int(2 * reach / STEP) + 1
    d, _ = L.sample((x, y - reach, z), (1, n, 1), STEP)
    if d is None:
        return None
    c = d[0, :, 0]; best = None
    for i in range(n - 1):
        if c[i] > 0 >= c[i + 1]:
            h = y - reach + STEP * (i + c[i] / (c[i] - c[i + 1])); best = h if best is None or abs(h - y) < abs(best - y) else best
    return best


def everything(L, skip=()):
    def shift(x, y, z):
        if any(r["x0"] <= x <= r["x1"] and r["z0"] <= z <= r["z1"] and r["y"] - 0.2 <= y <= r["y"] + r["h"] for r in L.rooms) or any(np.all(np.array(a) <= (x, y, z)) and np.all((x, y, z) <= np.array(b)) for a, b in skip):
            return 0.0
        base = max((f for f in FLOORS if f <= y + 0.12 and y - f < 3.0), default=None)
        if base is None:
            return 0.0
        g = ground(L, x, base, z)
        return 0.0 if g is None else float(np.clip(g - base, -0.7, 0.7))
    for p in L.pieces:
        x, y, z = p["pos"]; p["pos"] = (x, y + shift(x, y, z), z)
    for n in L.nodes:
        if n["type"] in LOOSE:
            x, y, z = n["pos"]; n["pos"] = (x, y + shift(x, y, z), z)
