"""What they carry: small things modelled in the hand that holds them, each its own mesh so that a clip can do without it."""
import numpy as np
import gear
from clay import unit
from flesh import F, noise
from outfits import rod
from wear import add, grid, outward, piece, ribbon, thicken


def held(m, s):
    """Grip point, thumb side, the way the fingers point, the way out of the back of the hand; and the weights of its prop bone."""
    g, across, out = [np.asarray(a, float) for a in m.palm(s)]
    W = np.zeros(len(m.names), F)
    W[m.names.index('prop' + s)] = 1
    along = unit(np.asarray(m.seg['fingers1' + s][0], float) - np.asarray(m.seg['hand' + s][0], float))
    out = -unit(out - across * (out @ across))
    return g, across, unit(along - across * (along @ across) - out * (along @ out)), out, W


def box(c, x, y, z, size, W, bevel=.12):
    """A block with softened edges about c; size along x, y, z."""
    a, b, d = np.asarray(size, float) / 2
    e = min(a, b, d) * 2 * bevel
    ring = np.array([(a - e, b), (-a + e, b), (-a, b - e), (-a, -b + e), (-a + e, -b), (a - e, -b), (a, -b + e), (a, b - e), (a - e, b)])
    rows = [(0, -d), (1 - e / a, -d), (1, -d + e), (1, d - e), (1 - e / a, d), (0, d)]
    G = np.array([[c + x * p[0] * k + y * p[1] * k + z * h for p in ring] for k, h in rows])
    v, f, uv = grid(G)
    f, uv = outward(v, f, uv, c)
    return piece(v, f, uv, np.repeat(W[None], len(v), 0))


def pencil(m):
    g, ac, al, out, W = held(m, '_r')
    return dict(pencil={**rod(g - ac * .062 - out * .002, g + ac * .088 - out * .002, .0038, W, 6, tip=.014), 'tint': (.55, .33, .04)})


def clipboard(m):
    """A board that rests on the left palm, top edge on the thumb's side; a sheaf of forms under a steel clip; and his pen."""
    g, ac, al, out, W = held(m, '_l')
    c = g + out * .004 + ac * .085 + al * .020
    board = box(c, al, ac, out, (.228, .318, .0045), W)
    n = 7
    u, t = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n + 2))
    P = np.stack([u * .101, t * .143, t * 0], -1).reshape(-1, 3).astype(F)
    lift = .0042 + .0012 * noise(P * F(60), .5, 4) + .010 * np.clip(-P[:, 1] / .143 - .55, 0, 1) ** 2 * (1 + P[:, 0] / .101)      # corners that have been turned
    G = c + P[:, :1] * al + (P[:, 1:2] - .004) * ac - lift[:, None] * out
    v, f, uv = grid(G.reshape(n + 2, n, 3))
    f, uv = outward(v, f, uv, c)
    v, f, uv = thicken(v, f, uv, .0028)
    forms = piece(v, f, uv, np.repeat(W[None], len(v), 0))
    k = c + ac * .140 - out * .0068      # bites into the sheets
    clip = add(box(k, al, ac, out, (.088, .026, .007), W, .3), rod(k - al * .036 + ac * .012 - out * .004, k + al * .036 + ac * .012 - out * .004, .0042, W, 8))
    g, ac, al, out, W = held(m, '_r')
    pen = rod(g - ac * .070 - out * .002, g + ac * .072 - out * .002, .0044, W, 8, tip=.012)
    return dict(board={**board, 'tint': (.13, .07, .035)}, forms={**forms, 'tint': (.60, .57, .48)}, clip={**clip, 'tint': (.5, .5, .5)}, pen={**pen, 'tint': (.02, .04, .16)})


def stamp(m):
    """A wooden-handled rubber stamp, face down when the thumb is up."""
    g, ac, al, out, W = held(m, '_r')
    v, f, uv = gear.lathe([(0, .052), (.010, .051), (.0155, .043), (.0135, .032), (.0085, .020), (.0085, -.022), (.013, -.034), (.0135, -.042), (0, -.042)], 12)      # the end stands in the foot, not on it
    x = np.cross(ac, out)
    v = g + v[:, :1] * out + v[:, 1:2] * x + v[:, 2:] * ac
    f, uv = outward(v, f, uv, g)
    foot = box(g - ac * .051, al, out, ac, (.058, .030, .022), W, .14)
    return dict(stamp={**piece(v, f, uv, np.repeat(W[None], len(v), 0)), 'tint': (.24, .10, .04)}, stampfoot={**foot, 'tint': (.10, .05, .03)})


def knitting(m):
    """Two needles, and a scarf that has got out of hand: hung between the fists, its weight shared by both."""
    R, L = held(m, '_r'), held(m, '_l')
    ps = []
    for (g, ac, al, out, W), k in ((R, 1), (L, -1)):
        d = unit(al * .86 + ac * .50 - out * .06)                   # out between thumb and forefinger
        a, b = g - d * .10 - out * .004, g + d * .205 - out * .004
        ps.append(rod(a, b, .0034, W, 8, tip=.016))
        v, f, uv = gear.lathe([(0, .007), (.006, .005), (.0078, 0), (.006, -.005), (0, -.007)], 8)
        f, uv = outward(v + a, f, uv, a)
        ps.append(piece(v + a, f, uv, np.repeat(W[None], len(v), 0)))
    # the scarf hangs from the left needle: down is away from the thumb in the pose he knits in
    g, ac, al, out, W = L
    r, k = 26, 9
    t, u = np.meshgrid(np.linspace(0, 1, r), np.linspace(0, 1, k), indexing='ij')
    q = np.stack([u * 3, t * 9, t * 0], -1).reshape(-1, 3).astype(F)
    wav = noise(q, .5, 3).reshape(r, k) * t * .016 + .010 * np.sin(u * 5 + t * 3) * t ** .5
    drop = t * .52 + .012 * np.sin(u * np.pi) * (t < .05)
    side = .055 + u * (.150 - .02 * np.sin(t * 7)) + .010 * np.sin(t * 5)
    G = g + (.55 * side * (1 - t) + .55 * .13 * t)[..., None] * ac - drop[..., None] * ac + side[..., None] * al - (.004 + wav + .055 * t ** 2 * 0)[..., None] * out
    v, f, uv = grid(G)
    f, uv = outward(v, f, uv, v.mean(0) + out * .3)
    v, f, uv = thicken(v, f, uv, .005)
    scarf = piece(v, f, uv, np.repeat(W[None], len(v), 0))
    scarf['tint'] = (.42, .10, .04)
    return dict(knitting=scarf, needles={**add(*ps), 'tint': (.40, .22, .08)})
