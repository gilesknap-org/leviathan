"""The longest sight from where one can stand below the open air: how far the rock is in every direction from the views and along the routes.
Rooms are built, not cut, and look too far here.   tools/world/.tools/venv/bin/python game/levels/l5_engine/test/sight.py [seconds] [skip]   (from deep/)"""
import sys, os, json, time; from pathlib import Path; HERE = Path(__file__).resolve().parents[1]; sys.path.insert(0, str(HERE / 'test')); import seats, numpy as np, numba as nb
t = seats.rock().astype(np.float32); W = 96
@nb.njit(fastmath=True, parallel=True)
def far(T, e, ax, N):
    P = np.empty((len(T), 3, 3), np.float32)
    for i in nb.prange(len(T)):
        for k in range(3):
            x, y, z = T[i, k, 0] - e[0], T[i, k, 1] - e[1], T[i, k, 2] - e[2]; Z = x * ax[2, 0] + y * ax[2, 1] + z * ax[2, 2]
            P[i, k, 0] = (x * ax[0, 0] + y * ax[0, 1] + z * ax[0, 2]) + Z; P[i, k, 1] = (x * ax[1, 0] + y * ax[1, 1] + z * ax[1, 2]) + Z; P[i, k, 2] = Z
    h = N / 2; zb = np.full((N, N), np.float32(1e9))
    for i in range(len(T)):
        a, b, c = P[i, 0], P[i, 1], P[i, 2]
        if a[2] < .05 or b[2] < .05 or c[2] < .05: continue
        ax_, ay, bx, by, cx, cy = a[0] / a[2] * h, a[1] / a[2] * h, b[0] / b[2] * h, b[1] / b[2] * h, c[0] / c[2] * h, c[1] / c[2] * h
        x0 = max(int(min(ax_, bx, cx)), 0); x1 = min(int(max(ax_, bx, cx)) + 1, N - 1); y0 = max(int(min(ay, by, cy)), 0); y1 = min(int(max(ay, by, cy)) + 1, N - 1)
        if x0 > x1 or y0 > y1: continue
        ar = (bx - ax_) * (cy - ay) - (cx - ax_) * (by - ay)
        if abs(ar) < 1e-9: continue
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px, py = x + .5, y + .5; u = ((bx - px) * (cy - py) - (cx - px) * (by - py)) / ar; v = ((cx - px) * (ay - py) - (ax_ - px) * (cy - py)) / ar
                if u < -1e-3 or v < -1e-3 or u + v > 1.001: continue
                q = 1 / (u / a[2] + v / b[2] + (1 - u - v) / c[2])
                if q < zb[y, x]: zb[y, x] = q
    return zb
AX = [np.array(m, np.float32) for m in ([[1,0,0],[0,1,0],[0,0,-1]], [[-1,0,0],[0,1,0],[0,0,1]], [[0,0,1],[0,1,0],[1,0,0]], [[0,0,-1],[0,1,0],[-1,0,0]], [[1,0,0],[0,0,1],[0,1,0]], [[1,0,0],[0,0,-1],[0,-1,0]])]
g = (np.arange(W) + .5) / W * 2 - 1; slant = np.sqrt(1 + g[None] ** 2 + g[:, None] ** 2)
lv = json.loads((seats.WORLD / '.tools/build/l5_engine/level.json').read_text()); eyes = [(v['name'], v['eye']) for v in lv['views'] if v['eye'][0] > -900 and v['eye'][1] < 157]; ways = json.loads((HERE / 'test/routes.json').read_text())
for n, w in ways.items(): eyes += [(n, (p[0], p[1] + 1.6, p[2])) for p in w[::max(1, len(w) // 8)] if p[1] < 155]
print(len(t), len(eyes), flush=True); out = []; t0 = time.time()
eyes = eyes[int(sys.argv[2]):] if len(sys.argv) > 2 else eyes
for n, e in eyes:
    m = 0
    for a in AX: z = far(t, np.array(e, np.float32), a, W); hit = z < 1e8; m = max(m, (z * slant)[hit].max() if hit.any() else 0)
    out.append((float(m), n, [round(float(v), 1) for v in e]))
    if time.time() - t0 > (float(sys.argv[1]) if len(sys.argv) > 1 else 600): print('stopped after', len(out)); break
for o in sorted(out, reverse=True)[:14]: print(round(o[0], 1), *o[1:])
