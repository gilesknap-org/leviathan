"""The miner: work suit draped with a cloth simulation over real anatomy (basemesh.py), head, hands, boots.

Forward +Y, the miner's right is +X. The host and the corpse are both dressed from here."""
import numpy as np
import bpy
from lib import noise as nz, mesh
from lib.build import CACHE
from lib.sdf import Part, vec, unit, rot, spline, from_mesh
from lib.anatomy import hook
import basemesh as B

A = lambda *a: np.array(a, float)
HIP, KNEE, ANKLE, BALL, TOE = A(.095, 0, .93), A(.112, .014, .505), A(.122, -.022, .095), A(.132, .115, .025), A(.136, .195, .025)
NECK, HEAD, CROWN = A(0, -.028, 1.525), A(0, -.008, 1.635), A(0, 0, 1.85)
CLAV, SHOULDER = A(.02, -.005, 1.485), A(.170, -.022, 1.452)
UPPER, FORE = unit(A(.60, .03, -.80)), unit(A(.50, .22, -.84))
ELBOW = SHOULDER + .295 * UPPER
WRIST = ELBOW + .262 * FORE
M = lambda p, s: np.asarray(p) * [s, 1, 1]
sm = nz.smooth


def along(p, a, d):
    """Distance along a direction from a, in metres."""
    return (p - np.asarray(a, np.float32)) @ np.asarray(d, np.float32)


JOINTS = (SHOULDER, ELBOW, WRIST, HIP, KNEE, ANKLE)


def flesh_body(p, mat="skin", arms=(9, 9), k=.004):
    """Neck to ankles. arms: how far the left and right arm go, in metres from the shoulder."""
    a, lo, h = B.body_grid(JOINTS)
    g = Part("t").grid(a, lo, h).ops[0]

    def fn(x):
        d = g.fn(x) + .004 * sm(1.49, 1.52, x[:, 2])
        d = np.maximum(d, x[:, 2] - 1.60)
        for s, l in ((-1, arms[0]), (1, arms[1])):
            if l < 1:
                u = along(x, M(SHOULDER, s), M(UPPER, s))
                if l > .295:
                    u = np.where(u > .295, .295 + along(x, M(ELBOW, s), M(FORE, s)), u)
                d = np.maximum(d, np.minimum(u - l, s * x[:, 0] - .18))
        return d
    return p.add(fn, g.lo, g.hi, k=k, mat=mat)


def suit_form():
    """The suit as tailored: the body let out, with straight sleeves and legs."""
    p = Part("suit", .0085)
    a, lo, h = B.body_grid(JOINTS)
    g = Part("t").grid(a, lo, h).ops[0]
    p.add(lambda x: g.fn(x) - .017 + .006 * sm(1.47, 1.54, x[:, 2]), g.lo - .03, g.hi + .03)
    p.ball((0, -.018, 1.33), (.170, .128, .205), k=.04)
    p.ball((0, 0, 1.13), (.164, .125, .16), k=.05)
    p.ball((0, -.006, .965), (.178, .136, .135), k=.05)
    for s in (-1, 1):
        p.tube([M(HIP, s) + [0, 0, -.02], M(HIP * .5 + KNEE * .5, s), M(KNEE, s), M(KNEE * .5 + ANKLE * .5, s) + [0, -.01, 0], M(ANKLE, s) + [0, .004, 0],
                M(ANKLE, s) + [0, .008, -.10]], [.108, .094, .079, .082, .078, .078], k=.025)
        p.tube([M(SHOULDER, s) + [-s * .01, 0, -.012], M(SHOULDER * .5 + ELBOW * .5, s), M(ELBOW, s), M(ELBOW * .5 + WRIST * .5, s), M(WRIST, s) + M(FORE, s) * .08],
               [.064, .062, .057, .056, .045], k=.04)
    return p


def drape():
    """Simulate the suit falling on the body. Returns (verts, open tris)."""
    f = CACHE / "suit.npz"
    if f.exists():
        d = np.load(f)
        return d["v"], d["t"]
    v, q, _ = suit_form().surface()
    c = v[q].mean(1)
    keep = (c[:, 2] < 1.565) & (c[:, 2] > .088)
    for s in (-1, 1):
        keep &= (along(c, M(WRIST, s), M(FORE, s)) < -.005) | (s * c[:, 0] < .36)
    q = q[keep]
    used = np.unique(q)
    re = np.zeros(len(v), int)
    re[used] = np.arange(len(used))
    v, q = v[used], re[q].astype(np.int32)
    ob = mesh.new_object("suit", v, q)
    b = Part("b", .008)
    flesh_body(b)
    for s in (-1, 1):
        b.tube([M(ANKLE, s) + [0, 0, .11], M(ANKLE, s) + [0, .01, -.04]], [.062, .064])
    bv, bq, _ = b.surface()
    col = mesh.new_object("bodycol", bv, bq)
    m = col.modifiers.new("c", "COLLISION")
    col.collision.thickness_outer, col.collision.cloth_friction = .004, 12
    pin = np.zeros(len(v))
    pin = np.maximum(pin, sm(1.52, 1.555, v[:, 2]))
    pin = np.maximum(pin, .9 * (np.abs(v[:, 2] - 1.055) < .018))
    pin = np.maximum(pin, sm(.125, .10, v[:, 2]) * .8)
    for s in (-1, 1):
        pin = np.maximum(pin, sm(-.035, -.012, along(v, M(WRIST, s), M(FORE, s))) * (s * v[:, 0] > .36))
    g = ob.vertex_groups.new(name="pin")
    for x in np.unique(np.rint(pin * 10)):
        if x:
            g.add(np.nonzero(np.rint(pin * 10) == x)[0].tolist(), float(x / 10), "REPLACE")
    cl = ob.modifiers.new("cloth", "CLOTH")
    s_, cs = cl.settings, cl.collision_settings
    s_.quality, s_.mass = 7, .35
    s_.tension_stiffness = s_.compression_stiffness = 22
    s_.shear_stiffness, s_.bending_stiffness = 6, .12
    s_.tension_damping = s_.compression_damping = 12
    s_.air_damping = 3
    s_.vertex_group_mass = "pin"
    s_.pin_stiffness = 1
    s_.shrink_min = s_.shrink_max = -.15
    cs.collision_quality, cs.distance_min, cs.use_self_collision = 3, .004, False
    n = 46
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, n
    cl.point_cache.frame_start, cl.point_cache.frame_end = 1, n
    for f_ in range(1, n + 1):
        sc.frame_set(f_)
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    out = mesh.coords(me).copy()
    t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    lap = mesh.Lap(len(out), q)
    out = out * .6 + lap.mean(out) * .4
    print("  suit moved", float(np.abs(out - v).max()), "bounds", out.min(0), out.max(0), flush=True)
    bpy.data.objects.remove(ob)
    bpy.data.objects.remove(col)
    np.savez(f, v=out.astype(np.float32), t=t)
    return out, t


def suit_grid(h=.0042):
    """Signed distance of the closed suit volume."""
    f = CACHE / "suit_grid.npz"
    if f.exists():
        d = np.load(f)
        return d["a"], d["lo"], float(d["h"])
    v, t = drape()
    # Cap the openings with fans.
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    seen = {(int(a), int(b)) for a, b in e}
    nxt = {b: a for a, b in seen if (b, a) not in seen}
    vs, ts = [v], [t]
    n = len(v)
    while nxt:
        a = next(iter(nxt))
        loop = []
        while a in nxt:
            loop.append(a)
            a = nxt.pop(a)
        vs.append(v[loop].mean(0, keepdims=True))
        ts.append(np.array([[loop[i], loop[(i + 1) % len(loop)], n] for i in range(len(loop))], np.int32))
        n += 1
    a, lo = from_mesh(np.vstack(vs), np.vstack(ts), h)
    np.savez(f, a=a, lo=lo, h=h)
    return a, lo, h


def blob(c, r, amp=.022, size=.07, seed=0):
    """A ragged hole: positive (in metres) inside."""
    c, r = vec(c), vec(r)

    def fn(p):
        q = (p - c) / r
        d = (1 - np.sqrt((q ** 2).sum(1))) * r.min()
        return d + amp * nz.fbm(p, size, 4, .6, seed) + amp * .5 * nz.ridged(p * [1, 1, .35], size * .4, 2, seed=seed + 3)
    return fn


def cuffs(p):
    d = np.maximum(p[:, 2] - 1.560, .094 - p[:, 2])
    for s in (-1, 1):
        d = np.maximum(d, np.minimum(along(p, M(WRIST, s), M(FORE, s)) + .008, s * p[:, 0] - .36))
    return d


def suit(p, tears, thick=.0055):
    a, lo, h = suit_grid()
    s = Part("t").grid(a, lo, h).ops[0]

    def fn(x):
        d = s.fn(x)
        near = np.abs(d) < .0235
        t = np.full(len(x), -.1, np.float32)
        if near.any():
            y = x[near]
            t[near] = np.maximum(np.max([f(y) for f in tears], 0) if tears else -.1, cuffs(y))
        shell = np.maximum(np.abs(d + thick / 2) - thick / 2, t)
        fill = np.maximum(d + thick * .8, t + .024)
        return np.minimum(shell, fill)
    p.add(fn, s.lo, s.hi, k=.0015, mat="cloth", sharp=4)
    p.paint(lambda x: ((s.fn(x) < -thick * .62) & (s.fn(x) > -.02)).astype(np.float32) * _was(x, s, tears), "navy")
    # Reflective tape.

    def tape(x):
        X, Y, Z = np.abs(x[:, 0]), x[:, 1], x[:, 2]
        w = nz.noise(x, .15, 4) * .004
        band = lambda v, a, b: sm(a - .001, a + .001, v + w) * sm(b + .001, b - .001, v + w)
        torso = X < .22
        m = band(Z, 1.185, 1.235) * torso
        m = np.maximum(m, band(X, .078, .122) * (Z > 1.21) * torso)
        m = np.maximum(m, band(Z, .335, .385))
        for q in (-1, 1):
            u = along(x, M(ELBOW, q), M(FORE, q))
            m = np.maximum(m, band(u, .085, .13) * (q * x[:, 0] > .33) * (Z > .95))
        return m * sm(.02, .008, np.abs(s.fn(x)))
    p.paint(lambda x: tape(x) * (s.fn(x) > -thick * .6), "strip")
    return p


def _was(x, s, tears):
    """The lining shows only near an edge, where the cloth is hollow."""
    t = np.maximum(np.max([f(x) for f in tears], 0) if tears else -.1, cuffs(x))
    return (t > -.03).astype(np.float32)


def creases(p):
    """Compression folds: across the limbs, bunched at knee, crotch, elbow and waist."""
    Z = p[:, 2]
    near = lambda c, r: np.exp(-((Z - c) / r) ** 2)
    out = np.zeros(len(p), np.float32)
    warp = p + np.stack([p[:, 0] * 0, p[:, 0] * 0, .045 * nz.noise(p, .16, 61)], 1)
    amp = .25 + .9 * near(.49, .11) + .8 * near(.83, .10) + .9 * near(.99, .06) + .8 * near(1.13, .07) + 1.0 * near(.17, .09)
    body = nz.ridged(warp * [.30, .30, 1], .046, 2, seed=62) ** 2.2
    out += amp * body
    for s in (-1, 1):
        u, v = along(p, M(ELBOW, s), M(UPPER, s)), along(p, M(ELBOW, s), [s * .8, 0, .6])
        on = sm(.23, .30, s * p[:, 0]) * (Z > .95)
        q = np.stack([u + .03 * nz.noise(p, .1, 64), v * .3, p[:, 1] * .3], 1)
        out = out * (1 - on) + on * (.45 + 1.1 * np.exp(-(u / .10) ** 2)) * nz.ridged(q, .040, 2, seed=63) ** 2.2
    return .0085 * out - .002


def suit_relief(p, n):
    """Seams, zip and pockets."""
    X, Y, Z = p[:, 0], p[:, 1], p[:, 2]
    front = sm(.1, .5, n[:, 1])
    d = .0032 * sm(.021, .018, np.abs(X)) * front * sm(.86, .88, Z)
    d -= .0045 * sm(.0035, .001, np.abs(X)) * front * sm(.86, .88, Z)

    def pocket(cx, cz, hx, hz):
        e = np.maximum(np.abs(X - cx) - hx, np.abs(Z - cz) - hz)
        flap = np.maximum(np.abs(X - cx) - hx, np.abs(Z - cz - hz * .72) - hz * .34)
        return .0042 * sm(.0015, -.0015, e) + .0035 * sm(.0015, -.0015, flap) - .0022 * sm(.0016, .0004, np.abs(e + .007))
    for s in (-1, 1):
        d += pocket(s * .108, .70, .058, .072) * front
    side = sm(.6, .9, np.abs(n[:, 0])) * sm(.0028, .0008, np.abs(Y + .004)) * (Z < 1.4)
    return d - .0022 * side + creases(p)


def boots(p):
    for s in (-1, 1):
        c = M(ANKLE, s)
        p.tube([c + [0, 0, .115], c + [0, .004, .04], c + [0, .012, -.02]], [.056, .057, .05], k=.01, mat="leather")
        p.ball((s * .124, -.032, .052), (.044, .058, .048), k=.02, mat="leather")
        p.tube([(s * .124, .0, .075), (s * .129, .07, .055), (s * .133, .13, .046)], [.047, .043, .042], k=.025, mat="leather")
        p.ball((s * .136, .158, .046), (.047, .062, .038), k=.012, mat="leather")
        # Sole and heel.
        p.tube([(s * .124, -.055, .016), (s * .127, .03, .016), (s * .134, .10, .016), (s * .137, .17, .019)], [.043, .037, .048, .042],
               flat=((0, 0, 1), .36), k=.003, mat="leather")
        p.box((s * .124, -.045, .013), (.038, .038, .013), rnd=.008, k=.004, mat="leather")
        for i in range(4):
            y, z = .035 + .021 * i - .01, .108 - .013 * i
            p.tube([(s * .128 - .024, y, z - .008), (s * .128, y + .006, z + .003), (s * .128 + .024, y, z - .008)], [.0034] * 3, k=.003, mat="navy")
    return p


def belt(p):
    a, lo, h = suit_grid()
    g = Part("t").grid(a, lo, h).ops[0].fn

    def fn(x):
        d = g(x) - .001
        return np.maximum(np.abs(d - .003) - .0045, np.abs(x[:, 2] - 1.055 + .01 * x[:, 0]) - .021)
    p.add(fn, (-.24, -.2, 1.0), (.24, .2, 1.11), k=.002, mat="leather", sharp=4)
    p.box((.01, .150, 1.055), (.026, .008, .025), rnd=.005, k=.002, mat="metal")
    # Lamp battery on the hip.
    p.box((-.175, -.02, 1.045), (.026, .048, .062), rot(0, 0, 6), rnd=.010, k=.004, mat="metal")
    p.box((-.177, -.02, 1.095), (.029, .052, .014), rot(0, 0, 6), rnd=.006, k=.003, mat="leather")
    return p


def hand(name="hand", curl=1.0, mat="skin", h=.0014, length=.115, z0=0.0):
    """Hand along +Z from the wrist at z0; back of hand +X, thumb side +Y; length of forearm behind it.

    As modelled it is a left hand; mirror it for a right one."""
    p = Part(name, h, [mat, "flesh", "bone"])
    a, lo, gh = B.hand_grid(curl)
    g = Part("t").grid(a, lo, gh).ops[0]
    up = np.array([0, 0, z0], np.float32)
    p.add(lambda x: np.maximum(g.fn(x - up), z0 - length - x[:, 2]), g.lo + up, g.hi + up, mat=mat)
    for c in B.hand_mesh(curl)[6].values():
        p.paint(lambda x, c=c + up: sm(.0062, .0046, np.linalg.norm((x - c.astype(np.float32)), axis=1)), "bone", c + up - .008, c + up + .008)
    return p


def hairline(x):
    """Positive where hair grows, in metres past its edge."""
    y = [-.115, -.055, -.025, -.004, .010, .032, .044, .062, .085]
    z = [1.612, 1.622, 1.655, 1.690, 1.672, 1.678, 1.728, 1.772, 1.800]
    return x[:, 2] - np.interp(x[:, 1], y, z).astype(np.float32) + .010 * nz.fbm(x, .018, 3, seed=31)


def ears(x):
    q = (np.stack([np.abs(x[:, 0]) - .087, x[:, 1] + .004, x[:, 2] - 1.690], 1)) / np.array([.013, .026, .040], np.float32)
    return 1 - np.sqrt((q ** 2).sum(1))


def skin_zones(x):
    """Masks for the skin look on the head: flush (ears, nose, lids, lips), stubble, and the dirt of a working day."""
    e = lambda c, r: np.exp(-(((np.stack([np.abs(x[:, 0]), x[:, 1], x[:, 2]], 1) - np.array(c, np.float32)) / np.array(r, np.float32)) ** 2).sum(1))
    flush = np.max([.9 * sm(-.1, .35, ears(x)), .75 * e((0, .126, 1.674), (.018, .022, .016)), .95 * e((.036, .097, 1.706), (.022, .03, .011)), .6 * e((.036, .10, 1.726), (.02, .03, .008)),
                    .9 * e((0, .118, 1.638), (.028, .022, .008)), .35 * e((.050, .085, 1.675), (.022, .03, .016))], 0)
    beard = sm(1.668, 1.650, x[:, 2] - .30 * np.maximum(.06 - x[:, 1], 0)) * sm(1.560, 1.590, x[:, 2]) * sm(-.005, .025, x[:, 1])
    beard = beard * (1 - e((0, .118, 1.636), (.024, .03, .007)))
    stubble = np.maximum(beard * .9, sm(-.012, .003, hairline(x)))
    dirt = .25 + .45 * sm(1.60, 1.55, x[:, 2]) + .35 * sm(1.755, 1.785, x[:, 2]) + .3 * e((.060, .07, 1.69), (.03, .04, .02))
    return flush, stubble, dirt


def face(p, mat="skin", opening=10, peel=None, low=1.512, hair=True, painted_iris=True):
    """Head and neck of a dead man, jaw hanging open by some degrees, with the skull inside.

    peel(points): how deep the skin is gone, in metres."""
    a, lo, h = B.head_grid(opening)
    g = Part("t").grid(a, lo, h).ops[0]
    X = lambda x: np.abs(x[:, 0])

    def hollow(x):
        """Sunken cheeks, temples and eyes."""
        q = np.stack([X(x), x[:, 1], x[:, 2]], 1)
        e = lambda c, r: np.exp(-(((q - np.array(c, np.float32)) / np.array(r, np.float32)) ** 2).sum(1))
        return .0075 * e((.066, .060, 1.655), (.022, .032, .024)) + .0055 * e((.078, .055, 1.748), (.02, .03, .028)) \
            + .0045 * e((.040, .092, 1.693), (.019, .02, .007)) + .0030 * e((.020, .103, 1.727), (.009, .02, .007)) + .0035 * e((.052, .015, 1.585), (.03, .03, .02))

    def fn(x):
        d = g.fn(x) + hollow(x)
        if peel:
            d = d + peel(x)
        return np.maximum(d, low - x[:, 2])
    p.add(fn, g.lo, g.hi, mat=mat)
    if hair:
        def crop(x):
            q = hairline(x)
            lock = nz.ridged(x * [1, .55, .22], .011, 3, seed=33)
            t = (.0022 + .0052 * lock) * sm(-.002, .010, q) - .0012
            return np.maximum(fn(x) - t, .02 * ears(x) + .002)
        p.add(crop, g.lo, g.hi, k=.0006, mat="hair", sharp=2)
    if peel:
        p.paint(lambda x: sm(.0004, .0016, peel(x)), "flesh")
    jaw = lambda q: B.swing((np.asarray(q, float)[None] - B.OFF) / B.S, opening)[0] * B.S + B.OFF
    lip = (A(0, .1125, 1.637) + jaw((0, .106, 1.630))) / 2
    gap = abs(1.637 - jaw((0, .106, 1.630))[2])
    # The inside of the mouth is wet.
    low_lip = jaw((0, .107, 1.6242))

    def inside(x):
        front = np.interp(x[:, 2], [low_lip[2], 1.6376], [low_lip[1], .1187]) - .0065 - 9 * x[:, 0] ** 2
        return np.sqrt((x[:, 0] / .034) ** 2 + ((x[:, 2] - lip[2]) / (gap * .5 + .012)) ** 2) * .03 - .03 + 2 * np.maximum(x[:, 1] - front, 0)
    p.paint(lambda x: sm(.003, 0, inside(x)), "gum")
    grids = {k: (lambda r: Part("t").grid(*r).ops[0])(B.skull_grid(k, opening)) for k in ("bone", "upper", "lower")}
    b = grids["bone"]
    near = lambda x: np.minimum(grids["upper"].fn(x), grids["lower"].fn(x))
    # The skull never breaks the skin except where that is gone.
    cover = lambda x: g.fn(x) + .0035
    p.add(lambda x: np.maximum(b.fn(x), cover(x)), b.lo, b.hi, k=.001, mat="bone", sharp=3)
    # Gums: the jaw bone just above and below the teeth, thickened.
    p.add(lambda x: np.maximum(np.maximum(b.fn(x) - .0016, near(x) - .0045), cover(x)), b.lo, b.hi, k=.001, mat="gum", sharp=3)
    for k in ("upper", "lower"):
        o = grids[k]
        p.add(o.fn, o.lo, o.hi, k=.0006, mat="tooth", sharp=6)
    t0, t1, t2 = (jaw(q) for q in ((0, .028, 1.604), (0, .060, 1.614), (.003, .084, 1.6165)))
    p.tube([t0, t1, t2], [.017, .0155, .009], flat=((0, 0, 1), .45), k=.004, mat="gum")
    for s in (-1, 1):
        c = M(B.EYE, s) - [0, .0008, 0]
        p.ball(c, B.EYE_R, k=.0006, mat="eyeball", sharp=6)
        if not painted_iris:
            continue
        # Clouded iris, looking nowhere.
        g_ = c + B.EYE_R * unit((s * .10 + .06, 1, -.10))
        r = lambda x, g_=g_.astype(np.float32): np.linalg.norm(x - g_, axis=1)
        p.paint(lambda x, r=r: .55 * sm(.0066, .0056, r(x)) + .40 * sm(.0030, .0022, r(x)), "navy", g_ - .008, g_ + .008)
    return p


def helmet(p, broken=None, worn=True):
    """Miner's hard hat with a front lamp. broken: optional ragged removal mask (positive = gone)."""
    H = Part("h")
    c = vec(0, .002, 1.776)
    H.ball(c, (.103, .124, .098))
    dome = H.ops[0].fn
    H.ball(c, (.096, .117, .091))
    inner = H.ops[1].fn

    def fn(x):
        q = x - c
        d = np.maximum(np.maximum(dome(x), -inner(x)), -(q[:, 2] + .012 + .10 * q[:, 1]))
        r = np.sqrt((q[:, 0] / .1) ** 2 + (q[:, 1] / .122) ** 2)
        rim_z = -.010 - .10 * q[:, 1] - .10 * np.maximum(r - 1, 0) * .1
        reach = 1.14 + .16 * sm(.02, .10, q[:, 1])
        brim = np.maximum(np.abs(q[:, 2] - rim_z) - .0032, np.maximum(r - reach, .93 - r) * .1)
        ridge = np.maximum(np.maximum(dome(x) - .006, -dome(x) - .002), np.maximum(np.abs(q[:, 0]) - .009, -(q[:, 2] - .03)))
        for a in (-.036, .036):
            ridge = np.minimum(ridge, np.maximum(np.maximum(dome(x) - .0045, -dome(x) - .002), np.maximum(np.abs(q[:, 0] - a) - .004, -(q[:, 2] - .03))))
        out = np.minimum(np.minimum(d, brim), ridge)
        return np.maximum(out, broken(x)) if broken else out
    p.add(fn, c - [.135, .165, .06], c + [.135, .175, .115], k=.0015, mat="shellhat", sharp=5)
    # Lamp.
    a, b = A(0, .108, 1.798), A(0, .158, 1.795)
    p.box((0, .118, 1.797), (.020, .012, .026), rnd=.004, k=.002, mat="metal")
    p.tube([a, b], [.026, .031], curve=False, k=.003, mat="metal")
    p.cut("tube", [b - [0, .006, 0], b + [0, .05, 0]], [.026, .03], curve=False, k=.001, mat="metal")
    p.ball((0, .153, 1.795), (.0255, .010, .0255), k=.001, mat="glass", sharp=6)
    p.tube([(0, .100, 1.818), (-.035, .06, 1.866), (-.055, -.03, 1.862), (-.06, -.10, 1.80), (-.055, -.125, 1.72)][:5 if worn else 4], [.0038] * 2, k=.002, mat="leather")
    return p


def body_weights(rig_has_arm_r=True):
    """Hand-placed joint blends for everything below the head."""
    def fn(p, base=None):
        X, Y, Z = p.T
        w = {}
        sp, ch, nk = sm(1.02, 1.15, Z), sm(1.19, 1.35, Z), sm(1.505, 1.575, Z) * sm(.13, .09, np.abs(X))
        rest = np.ones(len(p))
        arms = {}
        for s, k in ((1, "r"), (-1, "l")):
            sx = s * X
            u = along(p, M(SHOULDER, s), M(UPPER, s))
            # A line between sleeve and trunk: soft in the armpit, sharp where they hang side by side.
            edge = np.interp(Z, [.90, .95, 1.05, 1.20, 1.30, 1.38, 1.48], [.42, .36, .305, .232, .200, .157, .140])
            wide = np.interp(Z, [1.20, 1.38], [.012, .034])
            ua = sm(-.045, .055, u) * sm(edge - wide, edge + wide, sx)
            cl = sm(.05, .17, sx) * sm(1.33, 1.46, Z) * .75
            e = along(p, M(ELBOW, s), M(unit(UPPER + FORE), s))
            fa = sm(-.045, .045, e) * (ua > .5)
            hd = sm(-.012, .020, along(p, M(WRIST, s), M(FORE, s))) * (ua > .5)
            w["upperarm_" + k] = ua * (1 - fa)
            w["forearm_" + k] = ua * fa * (1 - hd)
            w["hand_" + k] = ua * hd
            w["clavicle_" + k] = (1 - ua) * cl
            rest = rest - ua - (1 - ua) * cl
        rest = np.maximum(rest, 0)
        legs = 0
        for s, k in ((1, "r"), (-1, "l")):
            side = sm(-.02, .03, s * X)
            th = sm(.985, .845, Z + .35 * Y * (Y < 0) - .10 * (np.abs(X) - .09)) * side
            kn = sm(.56, .445, Z)
            ft = sm(.165, .105, Z)
            to = sm(.085, .135, Y) * ft
            w["thigh_" + k] = th * (1 - kn)
            w["shin_" + k] = th * kn * (1 - ft)
            w["foot_" + k] = th * ft * (1 - to)
            w["toe_" + k] = th * to
            legs = legs + th
        rest = np.maximum(rest - legs, 0)
        w["hips"] = rest * (1 - sp)
        w["spine"] = rest * sp * (1 - ch)
        w["chest"] = rest * sp * ch * (1 - nk)
        w["neck"] = rest * sp * ch * nk
        return w
    return fn
