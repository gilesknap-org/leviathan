"""Smooth pale walls of the sea caves: living stone, folded like cloth. On the 4 m grid, one-sided."""
from living import *

FOLD = dict(WALL)
FOLD.update(ao=1.2, context=[], budget=1500, origin="cell floor centre; the wall is on the -Z edge, its crests reach z = -1.2",
            sockets="same edges as every fold piece, left, right, up and down: mix freely, stack at 4 m. One-sided: rock belongs behind it")


def folds(u, z):
    """Depth of the hanging folds, 0 in a crease and 1 on a crest. Repeats every 4 m both ways."""
    c = abs(math.cos(math.pi * 5 * (u - 2) / 4 + math.pi / 2))
    big = .72 + .28 * math.sin(TAU * u / 4 + 1.1 * math.sin(TAU * z / 4))
    return c ** .62 * big


def surface(p, bump=lambda x, z: 0, nx=30, nz=14, amp=.34, mat=CARTILAGE, flat=None):
    def f(s, r):
        u, z = 4 * s - 2, 4 * r
        x = u + (.22 * math.sin(TAU * z / 4) + .10 * math.sin(TAU * z / 2 + 1)) * (1 - (u / 2) ** 4)
        y = 1.62 - amp * folds(u, z) + .07 * math.sin(TAU * z / 4 + 2) 
        if flat:
            k = flat(x, z)
            y = y * (1 - k) + 1.35 * k
        return x, y + bump(x, z), z
    p.max_angle = 80
    # crests are thin, creases are thick
    p.thin = lambda v: max(0, min(1, (1.62 - v.y) / .4)) ** 1.5 * .8
    grid(p, f, nx, nz, mat, uv=lambda s, r, v: (2 * s, 2 * r), flip=False)


@asset("kit", **FOLD)
def fold_wall(a):
    """Living stone in long pale folds, 4 x 4 m. The plain one: use it most."""
    p = a.part()
    surface(p)
    p.col((-2, 1.36, 0), (2, 2, 4))


@asset("kit", **{**FOLD, "sockets": "flat face at z = -1.35, x -1.0 to 1.0, up to y = 1.5: stand vance_body there (its wall plane at z = -1.35). " + FOLD["sockets"]})
def fold_wall_smooth(a):
    """Folds that open round a smooth, flat place, body warm. Where Dr Vance laid her hand."""
    p = a.part()

    def flat(x, z):
        d = (abs(x) / 1.3) ** 4 + (max(0, z) / 1.85) ** 4
        return max(0, min(1, (1.0 - d) * 1.6))
    surface(p, nx=32, nz=16, flat=flat)
    p.col((-2, 1.36, 0), (2, 2, 4))


@asset("kit", **{**FOLD, "budget": 2000, "sockets": "niche 1.5 m wide, 0.9 m deep, floor at y = 0.85: jars, a sleeper, a lamp. Marker `item`. " + FOLD["sockets"]})
def fold_wall_niche(a):
    """Folds parted round a niche at chest height."""
    p = a.part()

    d = lambda x, z: (((x + .1) / .92) ** 4 + ((z - 1.6) / .82) ** 4) ** .25  # 1 on the rim

    def hollow(x, z):  # a soft lip, then a bowl
        k = d(x, z)
        t = max(0, min(1, (1.12 - k) / .42))
        return .98 * t * t * (3 - 2 * t) - .10 * math.exp(-((k - 1.22) / .16) ** 2)

    def calm(x, z):
        return max(0, min(1, (1.65 - d(x, z)) / .4))
    surface(p, hollow, 38, 24, flat=calm)
    p.col((-2, 1.36, 0), (2, 2, .84)), p.col((-2, 1.36, 2.35), (2, 2, 4)), p.col((-2, 1.36, .84), (-.95, 2, 2.35)), p.col((.75, 1.36, .84), (2, 2, 2.35))
    a.marker("item", (-.1, 1.75, .9))


@asset("kit", **{**FOLD, "sockets": "ledge top at y = 1.0, 0.9 m deep: climbable. " + FOLD["sockets"]})
def fold_wall_ledge(a):
    """Folds that belly out into a smooth ledge, 3 m long and 1 m up. A way onto higher ground, or a seat."""
    p = a.part()

    def f(x, z):
        w = max(0, 1 - (abs(x) / 1.75) ** 4)
        k = 1 if z < .8 else max(0, 1 - (z - .8) / .22)
        return -.78 * w * k ** .7 * min(1, .35 + z)
    surface(p, f, 30, 20)
    p.col((-2, 1.36, 0), (2, 2, 4)), p.hull([(x, y, z) for x, y in ((-1.6, 1.4), (1.6, 1.4), (-1.25, .72), (1.25, .72)) for z in (0, .97)])


@asset("kit", **{**FOLD, "budget": 1300, "origin": "floor centre; 4 m high, stackable", "sockets": "stack at 4 m; ends match each other"})
def fold_pillar(a):
    """Column of folds, 1.7 m thick. Hides the corner where two fold walls meet, or stands alone and breaks a sight line."""
    p = a.part()
    p.max_angle = 80

    def f(s, r):
        t, z = TAU * s, 4 * r
        c = abs(math.cos(4 * t)) ** .62
        k = .50 + .24 * c * (.8 + .2 * math.sin(2 * t + math.sin(TAU * r))) + .16 * math.cos(TAU * r)
        w = t + .22 * math.sin(TAU * r)
        return math.cos(w) * k, math.sin(w) * k, z
    p.thin = lambda v: .3
    grid(p, f, 40, 12, CARTILAGE, uv=lambda s, r, v: (2 * s, 2 * r), wrap=True)
    p.hull([(math.cos(TAU * i / 10) * .72, math.sin(TAU * i / 10) * .72, z) for i in range(10) for z in (0, 4)])


@asset("kit", **{**FOLD, "yaw": 20, "budget": 1200, "origin": "cell centre, at floor height of the storey above minus 4 (place it like ceiling_* pieces)", "sockets": "edges match each other at y = 3.7. Hang threads from the low points: markers `thread_1` to `thread_4`"})
def fold_ceiling(a):
    """Ceiling of slow drapery, 4 x 4 m, for low sea caves."""
    p = a.part()
    p.max_angle = 80

    def z(x, y):
        w = (1 - (x / 2) ** 4) * (1 - (y / 2) ** 4)
        return 3.7 - w * (.30 * abs(math.cos(math.pi * (x + .5 * math.sin(y * 1.2)) * .62)) ** .7 + .22 * math.sin(math.pi * (y + 2) / 4) ** 2 + .15 * n3(x * .9, y * .9, 0, 2))
    grid(p, lambda s, r: (4 * s - 2, 4 * r - 2, z(4 * s - 2, 4 * r - 2)), 22, 20, CARTILAGE, uv=lambda s, r, v: (2 * s, 2 * r), flip=True)
    p.thin = lambda v: max(0, min(1, (3.7 - v.z) / .6))
    for i, (x, y) in enumerate(((-.9, -.6), (.7, .5), (-.2, 1.1), (1.2, -1.0))):
        a.marker(f"thread_{i + 1}", (x, y, z(x, y)))
