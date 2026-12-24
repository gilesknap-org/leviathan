"""Boots and hand props, as sheets of quads in metres. Boots come in pairs, on the figure's own feet."""
import numpy as np
import lowpoly
from clay import unit
from flesh import F, sstep
from wear import add, grid, outward, piece, ribbon


def closed(G, c=None):
    """A tube of rings with its two ends drawn shut."""
    G = np.asarray(G, float)
    G = np.concatenate([np.repeat(G[:1].mean(1, keepdims=True), G.shape[1], 1) * .985 + G[:1] * .015, G, np.repeat(G[-1:].mean(1, keepdims=True), G.shape[1], 1) * .985 + G[-1:] * .015])
    v, f, uv = grid(G)
    return (v, *outward(v, f, uv, v.mean(0) if c is None else c))


# back or bottom point (y, z), front or top point, half width, for a foot .29 long with the ankle over y = 0
UPPER = [((-.047, .205), (.047, .212), .049), ((-.045, .155), (.046, .165), .047), ((-.046, .112), (.053, .131), .045), ((-.053, .076), (.070, .114), .044), ((-.057, .046), (.090, .101), .042),
         ((-.050, .024), (.112, .090), .042), ((-.010, .020), (.134, .081), .045), ((.050, .020), (.158, .076), .050), ((.100, .020), (.180, .074), .0535), ((.142, .020), (.200, .070), .053), ((.178, .021), (.217, .060), .046), ((.205, .024), (.227, .047), .031)]


def boots(m, tall=1.0, long=1.0, wide=1.0, laces=5):
    """Returns (upper, sole, laces) pieces, both feet each."""
    out = [[], [], []]
    n = m.names.index
    for s, k in (('_r', 1), ('_l', -1)):
        a, b = np.asarray(m.seg['foot' + s][0]), np.asarray(m.seg['toe' + s][0])
        d = unit((b - a) * [1, 1, 0])
        side = np.array([d[1], -d[0], 0]) * k                        # toward the outer side
        L = np.linalg.norm((b - a)[:2]) / .125 * long
        put = lambda x, y, z: np.array([a[0], a[1], 0]) + side * np.asarray(x)[..., None] * wide + d * np.asarray(y)[..., None] * L + np.array([0, 0, 1.0]) * np.asarray(z)[..., None]
        t = np.linspace(0, 2 * np.pi, 19)
        G = []
        for i, (B, T, w) in enumerate(UPPER):
            B, T = np.array(B), np.array(T)
            if i < 2:
                B, T = B * [1, tall], T * [1, tall]
            c, h = (B + T) / 2, (T - B) / 2
            foot = sstep(3, 7, i)
            q = np.cos(t)
            q = np.sign(q) * np.abs(q) ** (1 - .35 * foot * (q < 0))    # flat under the foot
            x = w * np.sin(t) * (1 + .16 * foot * (q < 0)) + .004 * foot * np.sin(np.pi * i / 11)
            G.append(put(x, c[0] + h[0] * q, c[1] + h[1] * q))
        v, f, uv = closed(G)
        W = np.zeros((len(v), len(m.names)), F)
        y = (v - a) @ d / L
        toe = sstep(.105, .165, y) * sstep(.13, .09, v[:, 2])
        shin = sstep(.085, .150, v[:, 2]) * sstep(.09, .03, y)
        W[:, n('toe' + s)], W[:, n('shin' + s)] = toe, shin * (1 - toe)
        W[:, n('foot' + s)] = 1 - W.sum(1)
        out[0].append(piece(v, f, uv, W))
        # the sole: an outline with a welt, a heel block and a shallow arch
        yy = np.array([-.064, -.060, -.045, -.015, .03, .08, .125, .165, .20, .226, .237, .240])
        ww = np.array([.006, .023, .035, .037, .034, .041, .0505, .0525, .0465, .033, .015, .004])
        ox = np.r_[ww, -ww[::-1]] * wide
        oy = np.r_[yy, yy[::-1]]
        ox, oy = [np.append(q, q[0]) for q in (ox, oy)]
        arch = np.where((oy > -.012) & (oy < .062), .011, 0) * sstep(-.016, -.008, oy) * sstep(.085, .05, oy)
        R = [(.90, 0), (.97, 0), (1.0, .004), (1.0, .018), (1.045, .020), (1.045, .026), (.96, .028)]
        G = [put(ox * r, .088 + (oy - .088) * (1 + (r - 1) * .4), np.where(z < .01, z + arch, z)) for r, z in R]
        v, f, uv = closed(G)
        W = np.zeros((len(v), len(m.names)), F)
        y = (v - a) @ d / L
        W[:, n('toe' + s)] = sstep(.105, .165, y)
        W[:, n('foot' + s)] = 1 - W[:, n('toe' + s)]
        out[1].append(piece(v, f, uv, W))
        for i in range(laces):
            u = i / max(laces - 1, 1)
            row = np.interp(u, [0, 1], [2.0, 7.0])
            j = int(row)
            q = [np.array([np.interp(row, [j, j + 1], [UPPER[j][e][c], UPPER[min(j + 1, 11)][e][c]]) for c in (0, 1)]) for e in (0, 1)]
            w = np.interp(row, [j, j + 1], [UPPER[j][2], UPPER[min(j + 1, 11)][2]])
            c, h = (q[0] + q[1]) / 2, (q[1] - q[0]) / 2
            for sgn in (1, -1):
                al = np.linspace(-.55, .55, 7)
                P = put(w * np.sin(al) * 1.0, c[0] + h[0] * np.cos(al) + sgn * al * .010, c[1] + h[1] * np.cos(al) + sgn * al * -.010 + .0018 + .0012 * (sgn > 0))
                N = unit(P - put(0 * al, c[0] + 0 * al, c[1] + 0 * al))
                r = ribbon(P, N, .0042, .0018)
                W = np.zeros((len(r[0]), len(m.names)), F)
                W[:, n('foot' + s)] = 1
                out[2].append(piece(*r, W))
    return [add(*p) for p in out]


def lathe(prof, n=16):
    """(radius, height) points turned about z; closed when the first and last radius are 0."""
    t = np.linspace(0, 2 * np.pi, n + 1)
    G = np.array([np.stack([max(r, 1e-5) * np.cos(t), max(r, 1e-5) * np.sin(t), np.full(n + 1, z)], 1) for r, z in prof])
    return grid(G)


def ladle(m):
    """Olwen's: a long steel ladle with a hooked end, in its own space: grip at the origin, handle along +z, bowl below, opening to +y."""
    prof = [(0, -.034), (.018, -.032), (.032, -.024), (.041, -.010), (.0435, .004), (.0455, .0055), (.0445, .0075), (.0415, .006), (.0385, -.009), (.030, -.021), (.017, -.029), (0, -.0308)]
    v, f, uv = lathe(prof, 18)
    bowl = v + [0, .040, -.225]
    t = np.linspace(0, 1, 9)
    path = np.array([[0, -.002, -.219], [0, -.006, -.205], [0, -.004, -.17], [0, 0, -.11], [0, 0, -.03], [0, 0, .05], [0, .001, .086], [0, .008, .104], [0, .020, .108], [0, .028, .098], [0, .027, .086]])
    wide = np.array([.024, .016, .010, .0085, .0100, .0125, .0125, .010, .008, .007, .005])
    del t
    N = np.cross(np.gradient(path, axis=0), [1.0, 0, 0])
    r = ribbon(path, unit(N), wide, .0022)
    W = np.zeros((len(v), len(m.names)), F)
    W2 = np.zeros((len(r[0]), len(m.names)), F)
    i = m.names.index('ladle')
    W[:, i] = W2[:, i] = 1
    f, uv = outward(bowl, f, uv, bowl.mean(0) + [0, 0, .02])
    return add(piece(bowl, f, uv, W), piece(*r, W2))


def button(at, normal, W, r=.0075):
    v, f, uv = lathe([(0, .0032), (r * .55, .0030), (r * .75, .0044), (r, .0032), (r * .98, .0002)], 10)
    z = unit(np.asarray(normal, float))
    x = unit(np.cross([0, 0, 1.0], z))
    M = np.stack([x, np.cross(z, x), z], 1)
    v = v @ M.T + at
    f, uv = outward(v, f, uv, np.asarray(at) - z * .02)
    return piece(v, f, uv, np.repeat(W[None], len(v), 0))
