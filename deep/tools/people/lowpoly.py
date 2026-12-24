"""Subdivision and half-edge reduction. Reduced meshes use a subset of the original points, so weights,
blend shapes and texture coordinates carry over exactly."""
import heapq
import numpy as np

F = np.float32


def edges(f):
    """Unique undirected edges of quads, the edge index of each side, and the faces either side (-1 for none)."""
    n, k = f.shape
    a, b = f.reshape(-1), np.roll(f, -1, 1).reshape(-1)
    e = np.stack([np.minimum(a, b), np.maximum(a, b)], 1)
    u, inv = np.unique(e, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    side = np.full((len(u), 2), -1)
    o = np.argsort(inv, kind='stable')
    first = np.concatenate([[True], inv[o][1:] != inv[o][:-1]])
    fc = o // k
    side[inv[o][first], 0] = fc[first]
    side[inv[o][~first], 1] = fc[~first]
    return u, inv.reshape(n, k), side


def subdivide(f, uv, *attrs, smooth=True):
    """One Catmull-Clark step on quads. attrs are (n, k) arrays; returns f, uv, attrs. New points follow the old ones."""
    n = len(attrs[0])
    e, fe, side = edges(f)
    border = side[:, 1] < 0
    out = []
    val = np.bincount(e.reshape(-1), minlength=n)
    bv = np.zeros(n, bool)
    bv[e[border].reshape(-1)] = True
    for A in attrs:
        A = np.asarray(A, F)
        fp = A[f].mean(1)
        mid = A[e].mean(1)
        ep = mid.copy()
        vp = A.copy()
        if smooth:
            i = ~border
            ep[i] = (mid[i] * 2 + fp[side[i, 0]] + fp[side[i, 1]]) / 4
            sf, sm = np.zeros_like(A), np.zeros_like(A)
            cnt = np.bincount(f.reshape(-1), minlength=n)[:, None]
            for c in range(4):
                np.add.at(sf, f[:, c], fp)
            for c in range(2):
                np.add.at(sm, e[:, c], mid)
            m = (~bv) & (val > 2)
            q = val[m][:, None]
            vp[m] = (sf[m] / cnt[m] + 2 * sm[m] / q + (q - 3) * A[m]) / q
            sb, nb = np.zeros_like(A), np.zeros(n)
            for c in range(2):
                np.add.at(sb, e[border, c], A[e[border, 1 - c]])
                np.add.at(nb, e[border, c], 1)
            m = bv & (nb == 2)
            vp[m] = A[m] * .75 + sb[m] * .125
        out.append(np.concatenate([vp, ep, fp]).astype(F))
    E, P = n + fe, n + len(e) + np.arange(len(f))
    nf = np.concatenate([np.stack([f[:, c], E[:, c], P, E[:, c - 1]], 1) for c in range(4)])
    m = uv.mean(1)
    h = (uv + np.roll(uv, -1, 1)) / 2
    nuv = np.concatenate([np.stack([uv[:, c], h[:, c], m, h[:, c - 1]], 1) for c in range(4)])
    return nf, nuv.astype(F), out


def quad_tris(f, uv, v):
    """Quads to triangles along the shorter diagonal."""
    a = np.linalg.norm(v[f[:, 0]] - v[f[:, 2]], axis=1) <= np.linalg.norm(v[f[:, 1]] - v[f[:, 3]], axis=1)
    ix = np.where(a[:, None, None], np.array([[0, 1, 2], [0, 2, 3]]), np.array([[0, 1, 3], [1, 2, 3]]))
    r = np.arange(len(f))[:, None, None]
    t, u = f[r, ix].reshape(-1, 3), uv[r, ix].reshape(-1, 3, 2)
    return t, u, np.repeat(np.arange(len(f)), 2)


def collapse(poses, tris, uvc, lab, target, weight=None, lock=None, limit=.0022):
    """Reduce to `target` triangles by moving points onto a neighbour, cheapest first.

    poses: list of (n, 3) positions to respect at once (rest, mouth open, blink...). lab: chart per triangle; borders
    between charts are only ever shortened along themselves. weight: importance per point. limit: no point leaves its old surface
    by more than this (metres), even if the target is missed.
    Returns tris, uvc, lab over the original point numbers."""
    P = [p.astype(float).tolist() for p in poses]
    n = len(P[0])
    tris = [list(map(int, t)) for t in tris]
    lab = list(map(int, lab))
    w = np.ones(n) if weight is None else np.asarray(weight, float)
    locked = np.zeros(n, bool) if lock is None else np.asarray(lock, bool).copy()
    uvat = {}
    for t, u, l in zip(tris, uvc.tolist(), lab):
        for c in range(3):
            k = (t[c], l)
            if k in uvat:
                if abs(uvat[k][0] - u[c][0]) + abs(uvat[k][1] - u[c][1]) > 1e-5:
                    locked[t[c]] = True
            else:
                uvat[k] = u[c]
    if locked.any():                     # a point with two places in one chart keeps its own corner values
        fixed = {(i, c): u for i, (t, us) in enumerate(zip(tris, uvc.tolist())) for c, u in enumerate(us) if locked[t[c]]}
    else:
        fixed = {}
    at = [set() for _ in range(n)]
    for i, t in enumerate(tris):
        for x in t:
            at[x].add(i)
    Q = [[[0.0] * 10 for _ in range(n)] for _ in P]

    def plane(Qk, p, nx, ny, nz, s, pts):
        d = -(nx * p[0] + ny * p[1] + nz * p[2])
        m = (nx * nx * s, nx * ny * s, nx * nz * s, nx * d * s, ny * ny * s, ny * nz * s, ny * d * s, nz * nz * s, nz * d * s, d * d * s)
        for x in pts:
            q = Qk[x]
            for i in range(10):
                q[i] += m[i]

    def cross(a, b):
        return a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]

    def sub(a, b):
        return a[0] - b[0], a[1] - b[1], a[2] - b[2]
    side = {}
    for i, t in enumerate(tris):
        for c in range(3):
            a, b = t[c], t[(c + 1) % 3]
            side.setdefault((a, b) if a < b else (b, a), []).append(i)
    for k, p in enumerate(P):
        for i, t in enumerate(tris):
            a, b, c = p[t[0]], p[t[1]], p[t[2]]
            nn = cross(sub(b, a), sub(c, a))
            l = (nn[0] ** 2 + nn[1] ** 2 + nn[2] ** 2) ** .5
            if l > 1e-14:
                plane(Q[k], a, nn[0] / l, nn[1] / l, nn[2] / l, l * .5 * (w[t[0]] + w[t[1]] + w[t[2]]) / 3, t)
        for (a, b), fs in side.items():
            if len(fs) == 1 or lab[fs[0]] != lab[fs[1]]:
                t = tris[fs[0]]
                nn = cross(sub(p[t[1]], p[t[0]]), sub(p[t[2]], p[t[0]]))
                e = sub(p[b], p[a])
                m = cross(e, nn)
                l = (m[0] ** 2 + m[1] ** 2 + m[2] ** 2) ** .5
                if l > 1e-16:
                    s = (e[0] ** 2 + e[1] ** 2 + e[2] ** 2) * (6 if len(fs) == 1 else .6)
                    plane(Q[k], p[a], m[0] / l, m[1] / l, m[2] / l, s, (a, b))

    def charts(x):
        return {lab[i] for i in at[x]}

    def open_edge(x):
        """Border neighbours of x, if any."""
        c = {}
        for i in at[x]:
            for y in tris[i]:
                if y != x:
                    c[y] = c.get(y, 0) + 1
        return {y for y, k in c.items() if k == 1}

    def cost(u, v):
        s = 0.0
        for k, p in enumerate(P):
            x, y, z = p[v]
            q = Q[k][u]
            s += q[0] * x * x + 2 * q[1] * x * y + 2 * q[2] * x * z + 2 * q[3] * x + q[4] * y * y + 2 * q[5] * y * z + 2 * q[6] * y + q[7] * z * z + 2 * q[8] * z + q[9]
        a, b = P[0][u], P[0][v]
        return s + 1e-9 * w[u] * ((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)
    stamp = [0] * n
    heap = []

    def push(u):
        if locked[u] or not at[u]:
            return
        cu = charts(u)
        bu = open_edge(u)
        seam = len(cu) > 1 or bool(bu)
        best = None
        nb = {y for i in at[u] for y in tris[i] if y != u}
        for v in nb:
            shared = [i for i in at[u] if v in tris[i]]
            if seam:
                if bu:
                    if v not in bu or len(cu) > 1:
                        continue
                elif len(cu) != 2 or len(shared) != 2 or lab[shared[0]] == lab[shared[1]]:
                    continue
            c = cost(u, v)
            if best is None or c < best[0]:
                best = (c, v)
        # keep the runner-up too, in case the best one would fold
        if best:
            heapq.heappush(heap, (best[0], u, best[1], stamp[u]))
            return
    for u in range(n):
        push(u)
    count = len(tris)
    p0 = P[0]
    size = [0.0] * n                                              # area each point speaks for
    way = {}                                                      # which way round each chart lies on the sheet
    for t, us, l in zip(tris, uvc.tolist(), lab):
        nn = cross(sub(p0[t[1]], p0[t[0]]), sub(p0[t[2]], p0[t[0]]))
        for x in t:
            size[x] += .5 * (nn[0] ** 2 + nn[1] ** 2 + nn[2] ** 2) ** .5 * (w[t[0]] + w[t[1]] + w[t[2]]) / 3
        way[l] = way.get(l, 0) + (us[1][0] - us[0][0]) * (us[2][1] - us[0][1]) - (us[1][1] - us[0][1]) * (us[2][0] - us[0][0])
    place = lambda i, c: fixed.get((i, c)) or uvat[(tris[i][c], lab[i])]
    turn = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    tried = {}
    while count > target and heap:
        c, u, v, s = heapq.heappop(heap)
        if s != stamp[u] or not at[u] or not at[v]:
            continue
        if c > limit * limit * (size[u] + 1e-9):
            continue
        shared = [i for i in at[u] if v in tris[i]]
        nu = {y for i in at[u] for y in tris[i]} - {u, v}
        nv = {y for i in at[v] for y in tris[i]} - {u, v}
        ok = len(nu & nv) == len(shared) and len(shared) > 0
        land = {}                                                 # where v lies on the sheet, on u's side of a seam
        if ok:
            for i in shared:
                uv_ = place(i, tris[i].index(v))
                if abs(land.setdefault(lab[i], uv_)[0] - uv_[0]) + abs(land[lab[i]][1] - uv_[1]) > 1e-5:
                    ok = False
        if ok:
            for i in at[u]:
                if i in shared:
                    continue
                t = tris[i]
                q = [v if x == u else x for x in t]
                n0 = cross(sub(p0[t[1]], p0[t[0]]), sub(p0[t[2]], p0[t[0]]))
                n1 = cross(sub(p0[q[1]], p0[q[0]]), sub(p0[q[2]], p0[q[0]]))
                l0, l1 = (n0[0] ** 2 + n0[1] ** 2 + n0[2] ** 2) ** .5, (n1[0] ** 2 + n1[1] ** 2 + n1[2] ** 2) ** .5
                e = max(sum(x * x for x in sub(p0[q[a]], p0[q[(a + 1) % 3]])) for a in range(3))
                if l1 < 1e-12 or n0[0] * n1[0] + n0[1] * n1[1] + n0[2] * n1[2] < .35 * l0 * l1 or l1 < .10 * e or (v, lab[i]) not in uvat or (locked[v] and lab[i] not in land):
                    ok = False
                    break
                old = [place(i, k_) for k_ in range(3)]
                new = [(land.get(lab[i]) or uvat[(v, lab[i])]) if t[k_] == u else old[k_] for k_ in range(3)]
                a0, a1 = turn(*old), turn(*new)
                if a1 * way[lab[i]] <= 0 < a0 * way[lab[i]] or abs(a1) / l1 < .2 * abs(a0) / max(l0, 1e-12):      # folded or squashed on the sheet
                    ok = False
                    break
        if not ok:
            k = tried.get(u, 0) + 1
            tried[u] = k
            if k < 4:                     # look again later, dearer each time
                stamp[u] += 1
                heapq.heappush(heap, (c * 3 + 1e-12, u, v, stamp[u]))
                if k == 1:                # and offer the other neighbours
                    for y in nu:
                        shared = [i for i in at[u] if y in tris[i]]
                        if len(charts(u)) == 1 and not open_edge(u):
                            heapq.heappush(heap, (cost(u, y), u, y, stamp[u]))
            continue
        for k in range(len(P)):
            qa, qb = Q[k][u], Q[k][v]
            for i in range(10):
                qb[i] += qa[i]
        size[v] += size[u]
        for i in shared:
            for x in tris[i]:
                at[x].discard(i)
            tris[i] = None
            count -= 1
        for i in list(at[u]):
            if locked[v]:
                fixed[(i, tris[i].index(u))] = land[lab[i]]
            tris[i] = [v if x == u else x for x in tris[i]]
            at[v].add(i)
        at[u] = set()
        for x in {y for i in at[v] for y in tris[i]}:
            stamp[x] += 1
            tried.pop(x, None)
            push(x)
    keep = [i for i, t in enumerate(tris) if t is not None]
    T = np.array([tris[i] for i in keep], int)
    L = np.array([lab[i] for i in keep], int)
    U = np.array([[fixed.get((i, c), uvat[(tris[i][c], lab[i])]) for c in range(3)] for i in keep], F)
    return T, U, L
