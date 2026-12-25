"""The long take's path, read from game/cutscenes/landing/outside_take.gd: speed, pull, turning, and where she is in the picture.
python3 take_path.py   (numpy)"""
import re, pathlib, numpy as np
src = (pathlib.Path(__file__).parents[2] / "game/cutscenes/landing/outside_take.gd").read_text()
V = r"Vector3\(([^)]*)\)"
rows = re.findall(r"^\t\[([\d.]+), " + V + ", " + V + r", ([\d.]+), ([\d.]+)\]", src, re.M)
v3 = lambda s: [float(x) for x in s.split(",")]
T = np.array([float(r[0]) for r in rows])
K = np.array([v3(r[1]) + v3(r[2]) + [float(r[3]), float(r[4])] for r in rows])
isl = np.array(v3(re.search("ISLAND := " + V, src)[1])); isl /= np.linalg.norm(isl)
even = float(re.search(r"EVEN := ([\d.]+)", src)[1])

def spline(T, K):
    """Second derivatives: free at the start, at rest at the end."""
    n = len(T); h = np.diff(T); A = np.zeros((n, n)); r = np.zeros_like(K); A[0, 0] = 1
    for i in range(1, n - 1):
        A[i, i - 1], A[i, i], A[i, i + 1] = h[i - 1], 2 * (h[i - 1] + h[i]), h[i]
        r[i] = 6 * ((K[i + 1] - K[i]) / h[i] - (K[i] - K[i - 1]) / h[i - 1])
    A[-1, -2], A[-1, -1] = h[-1], 2 * h[-1]; r[-1] = -6 * (K[-1] - K[-2]) / h[-1]
    return np.linalg.solve(A, r)
M = spline(T, K)
def raw(t):
    i = min(max(np.searchsorted(T, t, "right") - 1, 0), len(T) - 2); h = T[i + 1] - T[i]; a, b = (T[i + 1] - t) / h, (t - T[i]) / h
    return a * K[i] + b * K[i + 1] + ((a**3 - a) * M[i] + (b**3 - b) * M[i + 1]) * h * h / 6
def at(t):
    e = min(even, T[-1] - t, t - T[0]); w = np.array([1 - abs(i) / 5 for i in range(-4, 5)])
    return sum(w[i + 4] * raw(t + e * i / 5) for i in range(-4, 5)) / w.sum()
ts = np.arange(0, T[-1] + 1e-6, 1 / 60); P = np.array([at(t) for t in ts]); p = P[:, :3]
near = P[:, 3:6] - p; near /= np.linalg.norm(near, axis=1)[:, None]; w = np.clip(P[:, 6:7], 0, 1)
ang = np.arccos(np.clip(near @ isl, -1, 1))[:, None]; s = np.maximum(np.sin(ang), 1e-6)
d = (np.sin((1 - w) * ang) * near + np.sin(w * ang) * isl) / s
yaw = np.unwrap(np.arctan2(-d[:, 0], -d[:, 2])); pit = np.arcsin(d[:, 1])
vel = np.gradient(p, ts, axis=0); acc = np.gradient(vel, ts, axis=0); jerk = np.gradient(acc, ts, axis=0)
sp, ac, jk = (np.linalg.norm(x, axis=1) for x in (vel, acc, jerk))
turn = np.degrees(np.hypot(np.gradient(yaw, ts) * np.cos(pit), np.gradient(pit, ts))); tacc = np.abs(np.gradient(turn, ts))
def seen(i, q):
    f = d[i]; r = np.cross(f, [0, 1, 0]); r /= np.linalg.norm(r); u = np.cross(r, f); x = np.array(q) - p[i]; k = np.tan(np.radians(P[i, 7] / 2)); z = x @ f
    return (x @ r / z / k / 16 * 9, x @ u / z / k) if z > 0 else (9, 9)
print("  s     x     y     z   m/s  m/s2 deg/s  yaw  pitch lens  boat in picture (-1..1)")
for t in np.arange(0, T[-1] + .01, .5):
    i = min(int(round(t * 60)), len(ts) - 1); b = seen(i, (0, 2.5, -1))
    print(f"{t:5.1f} {p[i,0]:5.1f} {p[i,1]:5.1f} {p[i,2]:5.1f} {sp[i]:5.1f} {ac[i]:5.1f} {turn[i]:5.1f} {np.degrees(yaw[i]):5.0f} {np.degrees(pit[i]):5.0f} {P[i,7]:5.1f}  {b[0]:5.2f} {b[1]:5.2f}  horizon {-np.tan(pit[i]) / np.tan(np.radians(P[i, 7] / 2)):5.2f}")
c = slice(30, -30)
print(f"fastest {sp.max():.1f} at {ts[sp.argmax()]:.1f}; hardest pull {ac[c].max():.1f} at {ts[c][ac[c].argmax()]:.1f}; jerk {jk[c].max():.0f} at {ts[c][jk[c].argmax()]:.1f}; quickest turn {turn.max():.0f} at {ts[turn.argmax()]:.1f}; furthest {np.linalg.norm(p,axis=1).max():.0f}")
# What stands in the way: height over the water it was given, and the boat as boxes
BOX = {"wheelhouse": ((-1.8, .8, -4), (1.8, 4.0, .45)), "roof gear": ((-.7, 4, -3.3), (.7, 7.1, -.9)), "hull": ((-2.5, -1.6, -7.3), (2.5, 2.9, 7.4)), "crane": ((-1.3, 1.7, 3.2), (-.3, 3.4, 4.4)), "winch": ((-.4, 1.2, .6), (.4, 2, 1.9)), "stern lamp": ((1.8, 1.5, 6.8), (1.9, 3, 6.9))}
for n, (lo, hi) in BOX.items():
    g = np.linalg.norm(np.maximum(np.maximum(np.array(lo) - p, p - np.array(hi)), 0), axis=1); print(f"nearest to {n}: {g.min():.2f} m at {ts[g.argmin()]:.1f}")
