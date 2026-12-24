"""Hair as thin cards over a painted scalp: one sheet of fine tapering strands in strips from dense to a few stray hairs,
and curved cards that carry the strips. A card's v runs from the root (0) to the tips (1)."""
import numpy as np
from clay import unit
from flesh import F, sstep, lin
from hair import Piece

# name: (place on the sheet in 1024ths, strands, clumps)
STRIPS = dict(d1=(2, 152, 300, 11), d2=(156, 306, 280, 9), d3=(310, 460, 240, 8), m1=(464, 584, 80, 7), m2=(588, 708, 64, 5), s1=(712, 836, 28, 5), w1=(840, 898, 10, 3), b1=(902, 1022, 34, 0))
DENSE, MEDIUM = ('d1', 'd2', 'd3'), ('m1', 'm2')
FEATHER = 'd3'                                                      # its roots thin out gradually: for the edge of the hair
CUT = .36                                                            # alpha below this is not drawn


def sheet(dark, light, grey=.2, size=2048, seed=7, root=.55):
    """Paint the strands, finely across and coarsely along. Returns dicts of (size / 4, size) images with row 0 at the roots: albedo (linear), alpha, normal, orm."""
    rng = np.random.default_rng(seed)
    H, Z, k = size // 4, size, size / 1024
    alb, alp = np.zeros((H, Z, 3), F), np.zeros((H, Z), F)
    nx, dep, rgh = np.zeros((H, Z), F), np.zeros((H, Z), F), np.full((H, Z), .5, F)
    v = (np.arange(H) + .5) / H
    dark, light, white = lin(dark), lin(light), lin((186, 180, 172))
    for name, (x0, x1, n, clumps) in STRIPS.items():
        baby = name[0] == 'b'
        wide = x1 - x0
        cx = np.sort(rng.uniform(.12, .88, max(clumps, 1))) * wide
        tone = rng.normal(0, .11, max(clumps, 1))
        order = np.sort(rng.uniform(0, 1, n))                         # painted from the deepest up
        for z in order:
            u = np.clip(rng.beta(1.7, 1.7), .02, .98) * wide
            c = int(np.abs(cx - u).argmin())
            w = rng.uniform(.75, 1.7) * (1.25 if name[0] == 'd' and z < .45 else 1) * (.65 if baby else .85 if name[0] in 'ws' else 1)
            end = rng.uniform(.25, 1.0) if baby else np.clip(1 - abs(rng.normal(0, .09 if name[0] == 'd' else .18)) - .55 * abs(u / wide - .5) ** 1.5 * rng.uniform(0, 2), .28, .995)
            beg = rng.uniform(0, .10) if name == FEATHER else rng.uniform(0, .12) if baby or z > .35 else rng.uniform(0, .035)      # roots start one by one, not in a row
            t = np.clip((v - beg) / (end - beg), 0, 1)
            pull = 0 if baby else rng.uniform(.15, .75) * (1.0 if name[0] in 'ms' else .6)
            bow = rng.normal(0, 9 if baby else 3.4) * t ** 1.6 if name[0] != 'w' else rng.normal(0, 7) * np.sin(t * rng.uniform(2, 6)) * t
            x = u + (cx[c] - u) * pull * sstep(.1, 1, t) + bow + rng.uniform(.4, 1.8) * np.sin(v * rng.uniform(4, 13) + rng.uniform(0, 6.3)) * sstep(0, .2, t)
            x = x0 + np.clip(x, 2, wide - 2)
            half = (w / 2 * sstep(0, .07, t) * (1 - sstep(.62, 1.0, t) * .85))
            m = np.clip(.52 + rng.normal(0, .11) + tone[c] * .8 + .22 * (z - .5), 0, 1)
            col = dark + (light - dark) * m
            if rng.uniform() < grey * (1.6 if tone[c] > 0 else .6):
                col = col + (white * rng.uniform(.40, .85) - col) * rng.uniform(.45, .9)
            shade = (root + (1 - root) * sstep(0, .22, v)) * (.62 + .43 * z)     # deep strands and roots lie in shadow
            on = (v >= beg) & (v <= end)
            r = np.flatnonzero(on)
            px = np.floor(x[r] * k)[:, None].astype(int) + np.arange(-4, 5)
            d = (px + .5) / k - x[r, None]
            a = np.clip(half[r, None] + .5 / k - np.abs(d), 0, 1 / k) * k
            ok = (px >= 0) & (px < Z)
            i, j = np.nonzero((a > 0) & ok)
            R, X, A = r[i], px[i, j], a[i, j]
            alb[R, X] += (col * shade[R, None] * (1 + .10 * np.sin(v[R] * 40 + z * 60))[:, None] - alb[R, X]) * A[:, None]
            alp[R, X] = 1 - (1 - alp[R, X]) * (1 - A)
            nx[R, X] += (np.clip(d[i, j] / np.maximum(half[R], .5), -1, 1) - nx[R, X]) * A
            dep[R, X] += (z - dep[R, X]) * A
            rgh[R, X] += (rng.uniform(.40, .58) - rgh[R, X]) * A
    mean = dark * .55 + light * .25
    full = np.maximum(alp, 1e-4)[..., None]
    alb = np.where(alp[..., None] > .02, alb / full, mean)
    alb += (mean - alb) * (1 - np.clip(alp * 2, 0, 1))[..., None]
    n = np.stack([nx * .45, np.zeros_like(nx), np.sqrt(1 - (nx * .45) ** 2)], -1)
    orm = np.stack([.45 + .55 * sstep(0, .7, dep), rgh, np.zeros_like(rgh)], -1)
    return dict(albedo=np.clip(alb, .003, .9), alpha=np.clip(alp * 1.15, 0, 1), normal=n, orm=orm)


def card(P, N, wide, strip, arch=.16, flip=False, crop=(0, 1)):
    """A strip of hair along P with its face along N: dense ones have a raised middle. Returns v, f, uv (corner), n (normals), st."""
    P, N = np.asarray(P, float), np.asarray(N, float)
    n = len(P)
    T = unit(np.gradient(P, axis=0))
    N = unit(N - T * (N * T).sum(1, keepdims=True))
    B = np.cross(T, N)
    w = np.broadcast_to(np.asarray(wide, float), n)[:, None]
    m = 3 if strip in DENSE else 2                                    # thin strips need no middle
    c = np.linspace(-1, 1, m)
    v = np.stack([P + B * w / 2 * x + N * w * arch * (1 - abs(x)) for x in c], 1).reshape(-1, 3)
    nn = np.stack([unit(N + B * .22 * x) for x in c], 1).reshape(-1, 3)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    s = crop[0] + (crop[1] - crop[0]) * s / s[-1]
    a, b = STRIPS[strip][0] / 1024, STRIPS[strip][1] / 1024
    if flip:
        a, b = b, a
    U = np.stack([np.tile(a + (b - a) * (c + 1) / 2, n), np.repeat(s, m)], 1)
    i, k = np.meshgrid(np.arange(n - 1), np.arange(m - 1), indexing='ij')
    i, k = i.reshape(-1), k.reshape(-1)
    f = np.stack([i * m + k, i * m + k + 1, i * m + m + k + 1, i * m + m + k], 1)
    if np.cross(v[f[0, 1]] - v[f[0, 0]], v[f[0, 2]] - v[f[0, 0]]) @ N[0] < 0:
        f = f[:, ::-1]
    return v, f, U[f], nn, np.stack([np.repeat(s, m), np.zeros(n * m)], 1)


def gather(cards, name='tress'):
    """Many cards as one Piece with its own normals; uv are places on the sheet."""
    p = Piece.join(name, 'tress', [(c[0], c[1], c[2], c[4]) for c in cards])
    p.nrm = np.concatenate([c[3] for c in cards])
    return p


def sweep(S, roots, way, length, m, lift, keep=.4):
    """Scalp.flow for many roots at once. way(q, t) gives directions for all, lift(t) heights. Returns P, N of (n, m, 3)."""
    q, nn = S.at(roots)
    q, nn = q.astype(float), nn.astype(float)
    length = np.broadcast_to(np.asarray(length, float), len(q))
    up = lambda t: np.broadcast_to(np.asarray(lift(t), float), len(q))[:, None]
    P, N = [q + nn * up(0.0)], [nn]
    for k in range(1, m):
        t = k / (m - 1)
        d = np.asarray(way(q, t), float)
        d = unit(d - nn * (d * nn).sum(1, keepdims=True))
        q = q + d * (length / (m - 1))[:, None]
        i = S.near(q)
        nn = unit(nn * keep + S.N[i] * (1 - keep))
        q = q - nn * ((q - S.X.v[i]) * nn).sum(1, keepdims=True)
        P.append(q + nn * up(t)), N.append(nn)
    return np.stack(P, 1), np.stack(N, 1)


def iron(P, n=2):
    """Take the kinks out of paths, ends held."""
    P = P.copy()
    for _ in range(n):
        P[..., 1:-1, :] = P[..., 1:-1, :] * .5 + (P[..., :-2, :] + P[..., 2:, :]) * .25
    return P


def clear(S, P, least, rounds=3):
    """Push paths out until they are `least` mm off the skin, ears included, and iron out the bumps that makes."""
    sh = P.shape
    least = np.broadcast_to(least, sh[:-1]).reshape(-1)                 # one number, or one per step along the hair
    for r in range(rounds):
        q = P.reshape(-1, 3)
        i = S.near(q)
        need = np.maximum(least - ((q - S.X.v[i]) * S.N[i]).sum(1), 0)
        need[np.linalg.norm(q - S.X.v[i], axis=1) > 14 + least] = 0
        d = (S.N[i] * need[:, None]).reshape(sh)
        for _ in range(2 if r < rounds - 1 else 0):                     # neighbours along the hair come along
            d[:, 1:-1] = np.maximum(np.abs(d[:, 1:-1]), .5 * np.abs(d[:, :-2] + d[:, 2:])) * np.sign(d[:, 1:-1] + d[:, :-2] + d[:, 2:])
        P = P + d
    return P


def fall(S, root, length, m, side, wave, turns, rng, drop=.0, off=6.0):
    """A strand hanging free from a place on the mean face, swinging in a slow wave, never through the skin."""
    p, nn = S.at(root)
    p, nn = p[0].astype(float), nn[0].astype(float)
    t = np.linspace(0, 1, m)
    ph = rng.uniform(0, 6.3)
    out = off * np.sin(np.pi * np.minimum(t * .75, 1)) + 1.0
    P = p + nn * out[:, None] + np.array([0, 0, -1.0]) * (length * t ** 1.15)[:, None] + np.asarray(side, float) * t[:, None]
    w = 2 * np.pi * turns * t + ph
    P += np.stack([np.sin(w) - np.sin(ph), .8 * (np.cos(w) - np.cos(ph)), t * 0], 1) * (wave * sstep(0, .5, t))[:, None]
    P = clear(S, iron(clear(S, P[None], 2.6), 3), 1.6, 1)[0]
    i = S.near(P)
    far = sstep(10, 30, np.linalg.norm(P - S.X.v[i], axis=1))[:, None]
    return P, unit(S.N[i] * (1 - far) + nn * far)
