"""Real anatomy for the miner, from the CC0 base meshes that base_extract.py unpacks.

Base space is the source mesh turned to face +Y; model space is ours. Everything comes out as distance grids."""
from functools import lru_cache
import numpy as np
import openvdb
from lib import noise as nz, mesh
from lib.build import CACHE
from lib.rig import axis_angle

sm = nz.smooth
A = lambda *a: np.array(a, float)
S, OFF = 1.07, A(0, -.045, .030)
TMJ = A(0, .048, 1.55)
EYE = A(.0353, .0855, 1.714)
EYE_R = .0128
# Joints of the source body (its right side, +X).
B_SHOULDER, B_ELBOW, B_WRIST = A(.158, -.004, 1.350), A(.283, 0, 1.108), A(.3759, .0635, .8816)
B_HIP, B_KNEE, B_ANKLE = A(.090, .022, .860), A(.126, .004, .465), A(.174, -.052, .070)
PALM, FOREARM = 10, 11
FINGERS = {"thumb": (84, 85, 86, 87), "index": (88, 89, 90, 91), "middle": (92, 93, 94, 95), "ring": (96, 97, 98, 99), "little": (100, 101, 102, 103)}


@lru_cache(None)
def raw(name):
    f = CACHE / "base" / (name + ".npz")
    if not f.exists():
        raise SystemExit("run base_extract.py first (see its docstring)")
    d = np.load(f)
    return d["v"].astype(np.float64) * [-1, -1, 1], d["q"], d["fs"]


def tris(q):
    return np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])


def voxels(v, q, h, lo, hi, band=12, flip=False):
    """Distance grid of a closed quad mesh inside a box."""
    lo = np.asarray(lo, float)
    dims = np.ceil((np.asarray(hi) - lo) / h).astype(int) + 1
    t = tris(q)
    if flip:
        t = t[:, ::-1]
    g = openvdb.FloatGrid.createLevelSetFromPolygons((v - lo) / h, triangles=t.astype(np.uint32), halfWidth=band)
    a = np.full(tuple(dims), band, np.float32)
    g.copyToArray(a, ijk=(0, 0, 0))
    return a * h, lo


def cached(name, make):
    f = CACHE / "base" / (name + ".grid.npz")
    if not f.exists():
        a, lo, h = make()
        np.savez(f, a=a, lo=lo, h=h)
    d = np.load(f)
    return d["a"], d["lo"], float(d["h"])


def turn(a, b):
    """Shortest rotation from direction a to b."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    c = np.cross(a, b)
    n = np.linalg.norm(c)
    return np.eye(3) if n < 1e-7 else axis_angle(c / n, np.degrees(np.arctan2(n, a @ b)))


# Body ---------------------------------------------------------------------------

def lean(p):
    """Base to model space, with the trunk of a thinner man."""
    p = p * S + OFF
    t = (sm(.98, 1.08, p[:, 2]) * sm(1.56, 1.48, p[:, 2]))[:, None]
    return p * (1 - t * [.09, .17, 0]) + t * [0, .17 * .012, 0]


def limb(p, a, b, A1, B1, thin):
    """Move a limb segment onto a new pair of joints."""
    d, D = b - a, B1 - A1
    u, U = d / np.linalg.norm(d), D / np.linalg.norm(D)
    q = p - a
    ax = (q @ u)[:, None]
    return A1 + ((q - ax * u) * thin) @ turn(u, U).T + ax * (np.linalg.norm(D) / np.linalg.norm(d)) * U


def body_grid(joints, h=.0035):
    """Neck to ankle and wrist, standing in our rest pose. joints: shoulder, elbow, wrist, hip, knee, ankle."""
    def make():
        v, q, _ = raw("body")
        X, Y, Z = v.T
        out = lean(v)
        for s in (1, -1):
            m = np.array([s, 1, 1.])
            sh, el, wr, hi, kn, an = (lean((j * m)[None])[0] for j in (B_SHOULDER, B_ELBOW, B_WRIST, B_HIP, B_KNEE, B_ANKLE))
            SH, EL, WR, HI, KN, AN = (np.asarray(j) * m for j in joints)
            up = sm(1.19, 1.31, Z)
            edge = .181 - .046 * up + .085 * sm(1.12, .98, Z)
            wide = .008 + .030 * up
            arm = sm(edge - wide, edge + wide, s * X) * (Z < 1.45) * sm(1.435, 1.395, Z - .3 * np.maximum(s * X - .15, 0))
            el_d = B_ELBOW * m
            ax = (B_WRIST - B_SHOULDER) * m
            fo = sm(-.05, .05, (v - el_d) @ (ax / np.linalg.norm(ax)))
            pa = limb(out, sh, el, SH, EL, .86)
            pf = limb(out, el, wr, EL, WR, .88)
            t = (arm * (Z > .6))[:, None]
            f = fo[:, None]
            out2 = pa * (1 - f) + pf * f
            leg = sm(.95, .80, Z + .25 * (s * X - .09)) * sm(-.004, .012, s * X) * (1 - arm)
            k = sm(.52, .41, Z)[:, None]
            pl = limb(out, hi, kn, HI, KN, .88) * (1 - k) + limb(out, kn, an, KN, AN, .90) * k
            leg = leg[:, None]
            out = out * (1 - t - leg) + out2 * t + pl * leg
        a, lo = voxels(out, q, h, (-.52, -.26, .03), (.52, .24, 1.66), 8)
        return a, lo, h
    return cached("body", make)


# Head ---------------------------------------------------------------------------

def swing(p, deg):
    """Open the jaw."""
    return (p - TMJ) @ axis_angle((1, 0, 0), -deg).T + TMJ


def head_grid(open_deg, h=.0013):
    def make():
        v, q, fs = raw("body")
        keep = np.nonzero(v[:, 2] > 1.38)[0]
        idx = np.full(len(v), -1)
        idx[keep] = np.arange(len(keep))
        qq = idx[q]
        ok = (qq >= 0).all(1)
        qq, ff, p = qq[ok], fs[ok], v[keep]
        dy, dz = p[:, 1] - TMJ[1], p[:, 2] - TMJ[2]
        ang = np.degrees(np.arctan2(dz, dy))
        w = ((ang < -28.4) & (ang > -100) & (p[:, 2] > 1.473 - .327 * (p[:, 1] - .035))).astype(float)
        up, low = np.unique(qq[ff == 7]), np.unique(qq[ff == 8])
        w[up], w[low] = 0, 1
        pin = np.concatenate([up, low])
        pin = pin[np.abs(p[pin, 0]) < .021]
        val = w[pin]
        lap = mesh.Lap(len(p), qq)
        for _ in range(260):
            w = .3 * w + .7 * lap.mean(w[:, None])[:, 0]
            w[pin] = val
        full = v.copy()
        full[keep] = p + (swing(p, open_deg) - p) * w[:, None]
        a, lo = voxels(full * S + OFF, q, h, (-.125, -.145, 1.47), (.125, .165, 1.86), 14)
        return a, lo, h
    return cached(f"head{open_deg:g}", make)


def skull_grid(part, open_deg, h=.0012):
    """part: bone, upper, lower (rows of teeth)."""
    def make():
        v, q, fs = raw("skull")
        sel = {"bone": ~np.isin(fs, (34, 35)), "upper": fs == 34, "lower": fs == 35}[part]
        p = v * [.985, .94, 1.07] + [0, .064, 1.556]
        lowj = np.zeros(len(v), bool)
        lowj[np.unique(q[np.isin(fs, (33, 35))])] = True
        p[lowj] = swing(p[lowj], open_deg)
        a, lo = voxels(p * S + OFF, q[sel], h, (-.090, -.125, 1.52), (.090, .125, 1.84), 10)
        return a, lo, h
    return cached(f"skull_{part}{open_deg:g}", make)


# Hand ---------------------------------------------------------------------------

@lru_cache(None)
def hand_mesh(curl):
    """Vertices in the canonical frame: +Z along, back of the hand +X, thumb +Y. Also bone weights and joints."""
    v, q, fs = raw("body")
    keep = np.nonzero((v[:, 0] > .24) & (v[:, 2] < 1.13))[0]
    idx = np.full(len(v), -1)
    idx[keep] = np.arange(len(keep))
    qq = idx[q]
    ok = (qq >= 0).all(1)
    qq, ff = qq[ok], fs[ok]
    of = lambda a, b: v[keep][np.intersect1d(qq[ff == a], qq[ff == b])].mean(0)
    mid = of(PALM, 92)
    z = mid - B_WRIST
    z /= np.linalg.norm(z)
    x = A(.8995, .0313, .4359)
    x -= z * (x @ z)
    x /= np.linalg.norm(x)
    y = np.cross(z, x)
    y *= np.sign(y[1])
    E = np.stack([x, y, z], 1)
    k = S * .96
    can = lambda p: (p - B_WRIST) @ E * k
    P = can(v)
    p = P[keep]
    names, W, chains = ["palm", "arm"], [], {}
    for f, (a, b, c, n) in FINGERS.items():
        j1, j2, j3 = (can(of(*e)) for e in ((PALM, a), (a, b), (b, c)))
        d = (j2 - j1) / np.linalg.norm(j2 - j1)
        j1 = j1 - d * (.019 if f != "thumb" else .012)
        tv = p[np.unique(qq[np.isin(ff, (c, n))])]
        dd = (j3 - j2) / np.linalg.norm(j3 - j2)
        tip = j3 + dd * ((tv - j3) @ dd).max() * .96
        chains[f] = [j1, j2, j3, tip]
        names += [f + i for i in "123"]
    w = np.zeros((len(p), len(names)))
    w[:, 0] = 1
    for f, sets in FINGERS.items():
        i = names.index(f + "1")
        for j, st in enumerate((sets[:1], sets[1:2], sets[2:])):
            t = np.unique(qq[np.isin(ff, st)])
            w[t] = 0
            w[t, i + j] = 1
        if f != "thumb":
            a, b = chains[f][:2]
            d = (b - a) / np.linalg.norm(b - a)
            r = p - a
            u = r @ d
            t = (u > 0) & (u < .04) & (np.linalg.norm(r - u[:, None] * d, axis=1) < .0135) & (w[:, 0] == 1)
            w[t] = 0
            w[t, i] = 1
    lap = mesh.Lap(len(p), qq)
    for _ in range(40):
        w = .35 * w + .65 * lap.mean(w)
    fa = sm(.012, -.030, p[:, 2])[:, None]
    w *= 1 - fa
    w[:, 1:2] += fa
    # Forearm straight behind the hand, and leaner.
    X = np.zeros((len(names), 3, 3))
    T = np.zeros((len(names), 3))
    X[0] = np.eye(3)
    fdir = ((B_WRIST - B_ELBOW) @ E)
    X[1] = turn(fdir, A(0, 0, 1)) @ np.eye(3)
    out_j = {}
    nail = {}
    for i, (f, ch) in enumerate(chains.items()):
        c = curl * (1 if f != "thumb" else .55) * (.84 + .09 * i)
        R, t = np.eye(3), np.zeros(3)
        js = [ch[0]]
        for j, deg in enumerate((20, 34, 24)):
            d = ch[j + 1] - ch[j]
            d /= np.linalg.norm(d)
            toward = A(-1, 0, 0) if f != "thumb" else A(-.7, -.7, 0)
            ax = np.cross(d, toward)
            ax /= np.linalg.norm(ax)
            Q = R @ axis_angle(ax, deg * c)
            # x -> Q (x - joint) + posed joint
            at = R @ ch[j] + t
            R, t = Q, at - Q @ ch[j]
            n = names.index(f"{f}{j + 1}")
            X[n], T[n] = R, t
            js.append(R @ ch[j + 1] + t)
        out_j[f] = js
        nv = p[np.unique(qq[np.isin(ff, FINGERS[f][3:])])]
        nail[f] = R @ nv.mean(0) + t
    new = np.einsum("nb,bij,nj->ni", w, X, p) + w @ T
    # Bony: a little flatter across the back.
    new[:, 0] = new[:, 0] * .94
    new[:, 1] = new[:, 1] * (1 - .10 * fa[:, 0])
    new[:, 0] = new[:, 0] * (1 - .08 * fa[:, 0])
    P[keep] = new
    return P, q, new, w, names, out_j, nail


def hand_grid(curl, h=.0013):
    def make():
        P, q, *_ = hand_mesh(curl)
        a, lo = voxels(P, q, h, (-.105, -.085, -.235), (.060, .105, .215), 10, flip=True)
        return a, lo, h
    return cached(f"hand{curl:g}", make)


@lru_cache(None)
def hand_skin(curl):
    """Sample points with weights for hand, fingers (first joints), fingertips, thumb and forearm."""
    _, _, p, w, names, _, _ = hand_mesh(curl)
    s = np.random.default_rng(1).permutation(len(p))[:9000]
    s = s[p[s, 2] > -.24]
    g = lambda f: sum(w[:, names.index(n)] for n in names if f(n))
    main = lambda n: n not in ("palm", "arm") and not n.startswith("thumb")
    return p[s].astype(np.float32), {"hand": g(lambda n: n == "palm")[s], "forearm": g(lambda n: n == "arm")[s], "thumb": g(lambda n: n.startswith("thumb"))[s],
                                     "fingers": g(lambda n: main(n) and n.endswith("1"))[s], "fingertips": g(lambda n: main(n) and n[-1] in "23")[s]}


def nearest(p, q, step=400):
    """Index of the nearest q for every p."""
    out = np.empty(len(p), int)
    n = (q ** 2).sum(1)
    for i in range(0, len(p), step):
        a = p[i:i + step]
        out[i:i + step] = (n - 2 * a @ q.T).argmin(1)
    return out
