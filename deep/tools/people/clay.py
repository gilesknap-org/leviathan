"""A small software renderer for judging a sculpt in a second or two, without Blender: perspective camera, one shadowed
warm lamp, cool fill and rim, soft terminator, per-point colour and gloss. Final judging still happens in Cycles and Godot."""
import numpy as np

F = np.float32
UPV = np.array([0, 0, 1.0])


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def normals(v, t):
    n = np.zeros_like(v)
    fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for c in range(3):
        n[:, 0] += np.bincount(t[:, c], fn[:, 0], len(v))
        n[:, 1] += np.bincount(t[:, c], fn[:, 1], len(v))
        n[:, 2] += np.bincount(t[:, c], fn[:, 2], len(v))
    return unit(n)


def raster(xy, z, t, w, h, cull=True, holes=None):
    """Depth-tested triangle and weights per pixel. xy in pixels, smaller z is nearer. holes(tri, u, v) is true where a texel is clear."""
    A, B, C = xy[t[:, 0]], xy[t[:, 1]], xy[t[:, 2]]
    area = (B[:, 0] - A[:, 0]) * (C[:, 1] - A[:, 1]) - (B[:, 1] - A[:, 1]) * (C[:, 0] - A[:, 0])
    lo = np.floor(np.minimum(np.minimum(A, B), C)).astype(int)
    hi = np.ceil(np.maximum(np.maximum(A, B), C)).astype(int)
    ok = (hi[:, 0] >= 0) & (hi[:, 1] >= 0) & (lo[:, 0] < w) & (lo[:, 1] < h) & (np.abs(area) > 1e-9)
    if cull:
        ok &= area < 0
    size = np.maximum(hi[:, 0] - lo[:, 0], hi[:, 1] - lo[:, 1])
    px, tr, dd = [], [], []
    left = np.flatnonzero(ok)
    for s in (2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 4096):
        m = left[size[left] <= s]
        left = left[size[left] > s]
        if not len(m):
            continue
        g = np.arange(s + 1)
        gx, gy = [a.reshape(-1) for a in np.meshgrid(g, g)]
        for q in np.array_split(m, max(1, len(m) * len(gx) // 8000000 + 1)):
            x, y = lo[q, 0, None] + gx, lo[q, 1, None] + gy
            X, Y = x + .5, y + .5
            a, b, c = A[q][:, None], B[q][:, None], C[q][:, None]
            ar = area[q, None]
            w1 = ((X - a[..., 0]) * (c[..., 1] - a[..., 1]) - (Y - a[..., 1]) * (c[..., 0] - a[..., 0])) / ar
            w2 = ((b[..., 0] - a[..., 0]) * (Y - a[..., 1]) - (b[..., 1] - a[..., 1]) * (X - a[..., 0])) / ar
            i, j = np.nonzero((w1 >= -1e-6) & (w2 >= -1e-6) & (w1 + w2 <= 1 + 1e-6) & (x >= 0) & (y >= 0) & (x < w) & (y < h))
            k = q[i]
            u, v = w1[i, j], w2[i, j]
            if holes is not None:
                g_ = ~holes(k, u, v)
                i, j, k, u, v = i[g_], j[g_], k[g_], u[g_], v[g_]
            px.append(y[i, j] * w + x[i, j])
            tr.append(np.stack([k, u, v], 1))
            dd.append(z[t[k, 0]] * (1 - u - v) + z[t[k, 1]] * u + z[t[k, 2]] * v)
    px, tr, dd = np.concatenate(px), np.concatenate(tr), np.concatenate(dd)
    depth = np.full(w * h, np.inf)
    np.minimum.at(depth, px, dd)
    m = depth[px] == dd
    tri, bar = np.full(w * h, -1), np.zeros((w * h, 3), F)
    p, r = px[m], tr[m]
    tri[p] = r[:, 0].astype(int)
    bar[p] = np.stack([1 - r[:, 1] - r[:, 2], r[:, 1], r[:, 2]], 1)
    return tri, bar, depth


def ray(az, el):
    a, e = np.radians(az), np.radians(el)
    return np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])


def shot(parts, at, az=0, el=0, dist=1.0, lens=80, res=700, key=(38, 34), exposure=1.0, grid=None):
    """parts: dicts of v, t (triangles), col (n,3 linear), rough and spec (n,) and optional n;
    cards of hair also have uv (one per triangle corner) and img, a tress.sheet. Returns an (res,res,3) image."""
    V, T, N, C, R, Sp, at0 = [], [], [], [], [], [], 0
    img_ = next((p['img'] for p in parts if 'img' in p), None)
    UV = np.concatenate([p['uv'] if 'img' in p else np.full((len(p['t']), 3, 2), -1.0) for p in parts]).astype(F)
    for p in parts:
        n = len(p['v'])
        V.append(p['v']), T.append(p['t'] + at0), N.append(p.get('n') if p.get('n') is not None else normals(p['v'], p['t']))
        C.append(np.broadcast_to(np.asarray(p.get('col', (.45, .30, .23)), F), (n, 3)))
        R.append(np.broadcast_to(np.asarray(p.get('rough', .5), F), (n,)))
        Sp.append(np.broadcast_to(np.asarray(p.get('sss', 1.0), F), (n,)))
        at0 += n
    V, T, N, C, R, Sp = [np.concatenate(a) for a in (V, T, N, C, R, Sp)]
    texel = lambda k, u, v: (lambda q: (np.clip((q[:, 1] * img_['alpha'].shape[0]).astype(int), 0, img_['alpha'].shape[0] - 1), np.clip((q[:, 0] * img_['alpha'].shape[1]).astype(int), 0, img_['alpha'].shape[1] - 1)))(
        UV[k, 0] * (1 - u - v)[:, None] + UV[k, 1] * u[:, None] + UV[k, 2] * v[:, None])

    def clear(k, u, v):
        out = np.zeros(len(k), bool)
        m = np.flatnonzero(UV[k, 0, 0] >= 0)
        out[m] = img_['alpha'][texel(k[m], u[m], v[m])] < .36
        return out
    clear = clear if img_ else None
    d = ray(az, el)
    right = unit(np.cross(-d, UPV))
    up = np.cross(right, -d)
    cam = np.asarray(at) + d * dist
    ss = res * 2
    q = V - cam
    z = q @ -d
    f = lens / 18.0 * ss / 2
    xy = np.stack([ss / 2 + (q @ right) / z * f, ss / 2 - (q @ up) / z * f], 1)
    tri, bar, _ = raster(xy, z, T, ss, ss, holes=clear)
    hit = np.flatnonzero(tri >= 0)
    k, b = T[tri[hit]], bar[hit][:, :, None]
    P, n = (V[k] * b).sum(1), unit((N[k] * b).sum(1))
    col, rough, sss = (C[k] * b).sum(1), (R[k] * b[:, :, 0]).sum(1), (Sp[k] * b[:, :, 0]).sum(1)
    if img_:
        kt = tri[hit]
        m = np.flatnonzero(UV[kt, 0, 0] >= 0)
        rc = texel(kt[m], bar[hit][m, 1], bar[hit][m, 2])
        col[m], rough[m] = img_['albedo'][rc] * img_['orm'][rc][:, :1], img_['orm'][rc][:, 1]
        e1, e2 = V[T[kt[m], 1]] - V[T[kt[m], 0]], V[T[kt[m], 2]] - V[T[kt[m], 0]]
        d1, d2 = UV[kt[m], 1] - UV[kt[m], 0], UV[kt[m], 2] - UV[kt[m], 0]
        tu = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * np.sign(d1[:, :1] * d2[:, 1:] - d2[:, :1] * d1[:, 1:])
        n[m] = unit(n[m] + unit(tu) * img_['normal'][rc][:, :1])
    e = unit(cam - P)
    # shadow map from the key lamp
    L = ray(az + key[0], key[1])
    lr = unit(np.cross(-L, UPV))
    lu = np.cross(lr, -L)
    sm = 1400
    r = float(np.abs(np.stack([(V - at) @ lr, (V - at) @ lu])).max()) * 1.02
    sxy = np.stack([(V - at) @ lr, -(V - at) @ lu], 1) / r * sm / 2 + sm / 2
    _, _, sd = raster(sxy, -(V @ L), T, sm, sm, cull=False, holes=clear)
    sd = sd.reshape(sm, sm)
    pq = np.stack([(P - at) @ lr, -(P - at) @ lu], 1) / r * sm / 2 + sm / 2
    pz = -(P @ L)
    lit = np.zeros(len(P), F)
    rnd = np.random.default_rng(1)
    for i in range(14):
        o = rnd.normal(0, 3.2, (len(P), 2))
        ix = np.clip((pq + o).astype(int), 0, sm - 1)
        lit += pz < sd[ix[:, 1], ix[:, 0]] + dist * .0035
    lit /= 14

    def lamp(l, colr, shadow=None):
        nl = n @ l
        wrap = np.array([.42, .20, .12], F) * sss[:, None]                    # red light bleeds round the edge of skin
        dif = np.clip((nl[:, None] + wrap) / (1 + wrap), 0, 1) ** 1.25
        if shadow is not None:
            dif = dif * (shadow[:, None] ** np.array([.75, 1, 1.1], F))
        hv = unit(l + e)
        a = np.maximum(rough, .04) ** 2
        nh = np.clip((n * hv).sum(1), 0, 1)
        D = a * a / (np.pi * (nh * nh * (a * a - 1) + 1) ** 2)
        fr = .04 + .96 * (1 - np.clip((e * hv).sum(1), 0, 1)) ** 5
        s = np.clip(D * fr * .25, 0, 30) * np.clip(nl, 0, 1) * (1 if shadow is None else shadow)
        return (col * dif + s[:, None]) * np.array(colr, F)
    rgb = lamp(L, (3.6, 2.75, 2.0), lit) + lamp(ray(az - 65, 18), (.36, .46, .62)) + lamp(ray(az + 165, 38), (1.8, 1.5, 1.25)) + lamp(ray(az - 140, 25), (.8, .95, 1.2))
    rgb += col * (np.array([.20, .20, .22], F) * (.6 + .4 * n[:, 2:3]))
    fz = (1 - np.clip((n * e).sum(1), 0, 1)) ** 4
    rgb += fz[:, None] * .05
    img = np.zeros((ss * ss, 3), F) + np.array([.030, .027, .026], F)
    img[hit] = rgb
    img = img.reshape(ss, ss, 3)
    if grid:                                                                # canonical coordinates drawn as contour lines, mm
        G = np.zeros((ss * ss, 3), F)
        G[hit] = (grid[0][k] * b).sum(1)
        g = G.reshape(ss, ss, 3)[:, :, grid[1]] * 1000 / 10
        fl = np.floor(g)
        ln = (np.abs(np.diff(fl, axis=0, prepend=fl[:1])) > 0) | (np.abs(np.diff(fl, axis=1, prepend=fl[:, :1])) > 0)
        five = (np.round(g) % 5 == 0) & ln
        img[ln] = img[ln] * .3 + np.array([0, .25, .3])
        img[five] = (.9, .1, .05)
    img = img * exposure
    img = img * (1 + img / 6.0) / (1 + img)                                 # soft shoulder
    img = np.clip(img, 0, 1) ** (1 / 2.2)
    return img.reshape(res, 2, res, 2, 3).mean((1, 3))


def save(path, img):
    """JPG through Blender's image code when inside Blender, else Pillow."""
    try:
        from PIL import Image
        Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).save(path, quality=90)
    except ImportError:
        from build import save_jpg
        save_jpg(path, img, 90)
