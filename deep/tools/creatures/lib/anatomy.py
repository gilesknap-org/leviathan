"""Body parts the parasite family shares."""
import numpy as np
from . import noise as nz
from .sdf import Part, vec, unit, frame, spline


def hook(p, base, tip, bend, r, mat="bone", k=0.006, flat=0.7, root="chitin", n=14):
    """Curved claw from base to tip bulging by `bend` (a vector). The root wears a dark collar."""
    base, tip, bend = vec(base), vec(tip), vec(bend)
    mid = (base + tip) / 2 + bend
    pts = [base, base * .25 + tip * .25 + mid * .5 - (tip - base) * .06, mid * .55 + tip * .45 + bend * .1, tip]
    side = np.cross(tip - base, bend)
    fl = (unit(side), flat) if np.linalg.norm(side) > 1e-7 and flat < 1 else None
    p.tube(pts, [r, r * .82, r * .5, r * .05], n=n, flat=fl, k=k, mat=mat, sharp=2.5)
    if root:
        q = spline(pts, 12)
        p.tube([q[0] - (q[1] - q[0]) * .6, q[1], q[2]], [r * 1.5, r * 1.32, r * .75], n=5, k=k, mat=root,
               bump=(r * .12, r * 1.2))
    return p


def segment(p, L, r0, r1, r2, bow=0.0, flat=0.72, slit=True, crest=3, spike=0.028, knee=1.25, k=None, seed=0):
    """Chitin limb segment along +Z from the origin, dorsal side +X, flesh showing underneath (-X)."""
    c = [(0, 0, 0), (bow * .55, 0, L * .16), (bow, 0, L * .42), (bow * .7, 0, L * .74), (0, 0, L)]
    p.tube([(a[0] - r1 * .10, 0, a[2]) for a in c], [r0 * .62, r1 * .72, r1 * .66, r2 * .62, r2 * .72], n=16, k=.001, mat="flesh")
    # Strands of muscle down the open side.
    for sd in (-1, 1):
        p.tube([(-r0 * .3, sd * r0 * .3, L * .03), (bow * .5 - r1 * .62, sd * r1 * .24, L * .28), (bow * .7 - r2 * .72, sd * r2 * .16, L * .66),
                (-r2 * .5, sd * r2 * .15, L * .97)], [r0 * .3, r1 * .27, r2 * .24, r2 * .16], n=14, k=r1 * .12, mat="flesh")
    # Armour: pinched at the joints, swollen in the first third, flared at the knee.
    q = [(a[0] + r1 * .16, 0, a[2]) for a in c]
    s = Part("s")
    s.tube(q, [r0 * .78, r1, r1 * .86, r2 * .74, r2 * knee], n=18, flat=((0, 1, 0), flat), mat="chitin")
    f = s.ops[0].fn
    slot = [(a[0] - r1 * 1.02, 0, a[2]) for a in c]
    s2 = Part("s2")
    s2.tube([(slot[0][0], 0, L * .08)] + slot[1:4] + [(slot[-1][0], 0, L * .93)],
            [r1 * .25, r1 * .62, r1 * .58, r2 * .62, r1 * .10], n=16)
    g = s2.ops[0].fn
    if slit:
        def fn(x):
            a, b = f(x), -g(x)
            e = r1 * .16
            h = np.maximum(e - np.abs(a - b), 0) / e
            return np.maximum(a, b) + h * h * e * .25
    else:
        fn = f
    p.add(fn, s.ops[0].lo, s.ops[0].hi, k=r1 * .05, mat="chitin", sharp=4)
    # Knee lappet overhanging the next segment.
    p.tube([(r1 * .16, 0, L * .84), (r2 * knee * .75, 0, L * .97), (r2 * knee * 1.05, 0, L * 1.06)], [r2 * .5, r2 * .62, r2 * .10],
           n=10, flat=((1, 0, 0), .55), k=r2 * .3, mat="chitin")
    for sd in (-1, 1):
        p.ball((0, sd * r2 * knee * .62, L * .985), (r2 * .52, r2 * .36, r2 * .52), k=r2 * .25, mat="chitin")
    # Dorsal keel.
    p.tube([(a[0] + r1 * .16 + rr, 0, a[2]) for a, rr in zip(c, (r0 * .7, r1 * .98, r1 * .86, r2 * .74, r2 * .9))][1:],
           [r1 * .05, r1 * .20, r1 * .17, r1 * .06], n=12, flat=((0, 1, 0), .5), k=r1 * .3, mat="chitin")
    rng = np.random.default_rng(seed + 11)
    for i in range(crest):
        t = (i + .75 + rng.random() * .5) / (crest + .7)
        x = np.interp(t * L, [a[2] for a in c], [a[0] for a in c])
        rr = np.interp(t, [0, .16, .42, .74, 1], [r0 * .78, r1, r1 * .86, r2 * .74, r2 * knee])
        s_ = spike * (1.15 - .5 * abs(t - .4)) * (.75 + .6 * rng.random())
        b = vec(x + r1 * .16 + rr * .92, (rng.random() - .5) * rr * .3, t * L)
        hook(p, b, b + vec(s_ * .72, 0, s_ * .72), vec(s_ * .2, 0, -s_ * .16), s_ * .21, k=r1 * .2)
    return p


def talon(p, L, r, bow, collar=1.35, serr=4, seed=0, sleeve=1.0):
    """Pale stabbing foot along +Z, dorsal side +X, ending in a point at (0, 0, L)."""
    pts = [(0, 0, 0), (bow * .75, 0, L * .28), (bow, 0, L * .55), (bow * .6, 0, L * .8), (0, 0, L)]
    p.tube(pts, [r * .9, r * .85, r * .62, r * .36, r * .04], n=16, flat=((0, 1, 0), .66), k=.002, mat="bone")
    q = spline(pts, 40)[:max(4, int(20 * sleeve))]
    p.tube(q[[0, len(q) // 2, -1]], [r * collar, r * 1.08, r * .45], n=8, flat=((0, 1, 0), .74), k=r * .15, mat="chitin",
           bump=(r * .16, r * 1.5, seed), sharp=3)
    p.tube([(-r * .9, 0, -L * .02), (-r * .55 + bow * .7, 0, L * .3)], [r * .5, r * .12], k=r * .3, mat="flesh")
    for i in range(serr):
        t = .3 + .12 * i
        c = np.array([np.interp(t, [0, .28, .55, .8, 1], [q[j] for q in pts]) for j in range(3)])
        rr = r * np.interp(t, [0, .5, 1], [.9, .62, .1])
        hook(p, c - [rr * .7, 0, 0], c - [rr * 2.1, 0, -rr * .5], vec(0, 0, -rr * .3), rr * .42, root=None, k=r * .12)
    return p


def eyes(p, spots, k=0.002):
    """spots: (centre, radius, normal). Beads set in a dark lid."""
    for c, r, n in spots:
        c, n = vec(c), unit(n)
        p.ball(c - n * r * .35, r * 1.45, k=r * .7, mat="chitin")
        p.cut("ball", c + n * r * .35, r * 1.06, k=r * .3, mat="flesh")
        p.ball(c + n * r * .12, r * .95, k=k * .3, mat="eye", sharp=4)
    return p


def chitin_relief(p, n, w, size=1.0):
    """Growth ridges, dents and worn pocks for armour; strands and lumps for flesh."""
    ch, fl = w.get("chitin", 0), w.get("flesh", 0)
    d = ch * (nz.fbm(p, .05 * size, 4, seed=3) * .004 - nz.ridged(p, .06 * size, 2, seed=5) ** 6 * .004) * size
    d += fl * (nz.fbm(p, .03 * size, 4, seed=8) * .0045 + nz.ridged(p, .035 * size, 3, seed=9) ** 3 * .0035) * size
    if "amber" in w:
        a, _ = nz.cells(p, .045 * size, 4)
        d += w["amber"] * ((.5 - a) * .009 + nz.ridged(p, .07 * size, 2, seed=2) ** 8 * .004) * size
    return d
