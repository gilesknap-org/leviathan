"""No bare places (docs/DRESSING.md): what grows on the floors, crosses the passages and was left lying about."""
import math

import numpy as np

import body
import sets
import solids
from dress import BLOOD, glow, ribbon
from membranes import LAMP, MAT, RIB, SICK, VEIL, VESSEL, Walls, bulb, curtain, into, nearest, sheet, strand
from tissue import ring_at

OWN = "../../levels/l4_fever/props/"


def down(W, x, y, z, far=6.0):
    hit = W.ray((x, y, z), (0, -1, 0), far)
    return hit[0] if hit else None


def ridge(m, W, points, r, material=RIB, sink=0.62):
    """Cartilage lying half in the floor along a line, tapering both ways. Low enough to walk over."""
    p = solids.smooth_path(np.array(points, float), 0.45); q = [down(W, a[0], a[1] + 1.5, a[2]) for a in p]
    q = np.array([a for a in q if a is not None])
    if len(q) > 5:
        t = np.linspace(0, 1, len(q)); f = np.gradient(q, axis=0); side = np.stack([-f[:, 2], np.zeros(len(q)), f[:, 0]], 1); side /= np.maximum(np.linalg.norm(side, axis=1, keepdims=True), 1e-6)
        q = q + side * (0.32 * np.sin(t * len(q) * 0.42 + r * 40) * np.sin(t * math.pi))[:, None]                 # nothing grows straight
        w = r * np.sin(np.clip(0.06 + t * 0.92, 0, 1) * math.pi) ** 0.8 * (1 + 0.22 * np.sin(t * len(q) * 0.9 + r * 70)) + 0.015
        m.tube(material, q - np.array([0, 1, 0]) * (w * sink)[:, None], w, 9, cap=False, wear=0.08, grime=0.1, wet=0.5)


def fan(m, W, centre, y, runs, seed=1, r=0.24, material=RIB):
    """Ridges that run out from a middle and fork. runs: (compass angle, from, to)."""
    g = np.random.default_rng(seed); at = lambda a, d: ring_at(centre, d, a, y)
    for a, r0, r1 in runs:
        bend = g.uniform(-9, 9); n = 7
        own = VESSEL if material == RIB and g.random() < 0.45 else material; thick = r * g.uniform(0.55, 1.35)
        ridge(m, W, [at(a + bend * math.sin(k / (n - 1) * 2.6), r0 + (r1 - r0) * k / (n - 1)) for k in range(n)], thick, own)
        for s in (-1, 1):
            if g.random() < 0.8:
                k = g.uniform(0.35, 0.6); d0 = r0 + (r1 - r0) * k
                ridge(m, W, [at(a + bend * math.sin(k * 2.6) + s * j * g.uniform(3, 5), d0 + (r1 - d0) * j / 4 * 0.85) for j in range(5)], thick * 0.6, own)


def horns(L, m, W, centre, y, radius, angles, height=2.6, r=0.30, lean=0.9, skip=(), seed=2):
    """Curved blades of cartilage round an opening, with skin drawn between their feet. Cover, and a shape against the light."""
    g = np.random.default_rng(seed); feet = []
    for a in angles:
        h = height * g.uniform(0.75, 1.15); p = [ring_at(centre, radius + d * lean, a + d * 4 * g.uniform(-1, 1), y + k * h) for k, d in ((-0.12, 0), (0.25, 0.35), (0.6, 0.45), (0.86, 0.15), (1.0, -0.25))]
        m.tube(RIB, solids.smooth_path(np.array(p), 0.18), [r * 1.9, r * 1.25, r, r * 0.7, 0.05], 10, squash=1.5, cap=False, wear=0.05, grime=0.05, wet=0.6)
        q = p[1]; L.colliders.append(((q[0] - 0.3, y - 0.2, q[2] - 0.3), (q[0] + 0.3, y + h * 0.7, q[2] + 0.3))); feet.append((a, p))
    for (a, p), (b, q) in zip(feet, feet[1:] + feet[:1]):
        if (b - a) % 360 > 62 or a in skip:
            continue
        u = np.linspace(0, 1, 11)[:, None]; low = np.array(ring_at(centre, radius, a, y - 0.1)) * (1 - u) + np.array(ring_at(centre, radius, b, y - 0.1)) * u
        top = low + np.array([0, 1, 0]) * (0.95 * (2 * np.abs(u - 0.5)) ** 2.2 + 0.18)
        k = np.linspace(0, 1, 5)[None, :, None]
        sheet(m, VEIL, low[:, None] * (1 - k) + top[:, None] * k, rib=np.tile((np.linspace(0, 1, 5) > 0.9) * 0.6, (11, 1)), free=0.05, tone=0.4, lit=0.8)


def tended(L, W, o, d, size=1.0, seed=1):
    """A wound the wardens look after: closed with threads of cartilage, packed with cool gel, licked clean round about."""
    hit = W.ray(o, d, 14)
    if not hit:
        return
    c, n = hit; m = solids.Mesh(); g = np.random.default_rng(seed); B = solids.look_basis(n)
    s, t = B[:, 0], B[:, 2]; q = np.linspace(-1, 1, 15); wob = 0.14 * np.sin(q * 5 + seed)
    mid = c + n * 0.03 + s * (q * 1.25 * size)[:, None] + t * (wob * size)[:, None]
    for side in (-1, 1):
        m.tube(VESSEL, mid + t * side * 0.13 * size * np.cos(q * 1.4)[:, None], 0.10 * size * np.cos(q * 1.35) + 0.02, 8, cap=False, wear=0.1, grime=0.05, wet=0.8)
    for k in np.linspace(-0.85, 0.85, 7):
        a = mid[int((k + 1) * 7)]; r = 0.42 * size * math.cos(k * 1.2)
        m.tube(RIB, [a - t * r + s * g.uniform(-.08, .08) - n * 0.03, a - t * r * 0.5 + n * 0.11 * size, a + t * r * 0.5 + n * 0.11 * size, a + t * r + s * g.uniform(-.08, .08) - n * 0.03], 0.028 * size, 6, cap=True, wear=0.02, grime=0, wet=0.5)
    for k in range(6):
        p = c + s * g.uniform(-1.3, 1.3) * size + t * g.choice([-1, 1]) * g.uniform(0.42, 0.7) * size; r = g.uniform(0.07, 0.15) * size; hit = W.ray(p + n * 0.9, -n, 4)
        if hit:
            bulb(m, hit[0] + hit[1] * r * 0.5, r, LAMP, 9, 6, 0.8, hit[1])
    L.mesh(m, solid=False, name="Tended", far=45); glow(L, *(c + n * 0.8), 1.4, 4.5, "8fb8ff")


# ---- What people left ------------------------------------------------------------------------
class Set:
    """Pieces laid out round one point, turned together and stood on whatever is under them."""
    def __init__(self, L, W, x, y, z, yaw=0.0, seed=1):
        self.L, self.W, self.o, self.yaw, self.g = L, W, np.array([x, y, z], float), yaw, np.random.default_rng(seed)

    def at(self, x, z, up=0.0):
        a = math.radians(self.yaw); p = self.o + (x * math.cos(a) + z * math.sin(a), 0, -x * math.sin(a) + z * math.cos(a))
        q = down(self.W, p[0], p[1] + 1.2, p[2], 3.0)
        return np.array([p[0], (q[1] if q is not None else p[1]) + up, p[2]])

    def put(self, name, x, z, yaw=0.0, up=0.0, jitter=8.0, **kw):
        p = self.at(x, z, up); self.L.piece(name, *p, self.yaw + yaw + self.g.uniform(-jitter, jitter), **kw); return p

    def lamp(self, kind, x, z, yaw=0.0, up=0.0, **kw):
        self.L.light(kind, *self.at(x, z, up), self.yaw + yaw, **kw)


def scaffold(L, m, x, y, z, yaw, floors=2, w=2.2, d=1.5):
    k = solids.Mesh(); h = 2.1 * floors + 1.0; g = np.random.default_rng(int(x * 7 + z))
    for sx in (-w / 2, w / 2):
        for sz in (-d / 2, d / 2):
            k.rod("steel", (sx, -0.3, sz), (sx, h, sz), 0.03, 7, grime=0.5)
            L.colliders.append(tuple(tuple(np.array([x, y, z]) + solids.yaw_matrix(yaw) @ np.array([sx, 0, sz]) + np.array(q)) for q in ((-.06, 0, -.06), (.06, h, .06))))
    for f in range(floors):
        t = 2.1 * (f + 1)
        for i in range(5):
            if g.random() > 0.15:
                k.box("wood", (w + 0.5, 0.05, d / 5 - 0.03), (g.uniform(-.12, .12), t, -d / 2 + d * (i + 0.5) / 5), rot=solids.yaw_matrix(g.uniform(-2, 2)), grime=0.5)
        for sz in (-d / 2, d / 2):
            k.rod("steel", (-w / 2, t - 0.06, sz), (w / 2, t - 0.06, sz), 0.026, 6); k.rod("steel", (-w / 2, t + 0.95, sz), (w / 2, t + 0.95, sz), 0.022, 6)
            k.rod("rust", (-w / 2 * (-1) ** f, t - 2.0, sz), (w / 2 * (-1) ** f, t - 0.1, sz), 0.022, 6)
    m.merge(k, (x, y, z), solids.yaw_matrix(yaw))


def gang(L, W, x, y, z, yaw, seed=1):
    """People were mending the line, and stopped."""
    L.set(sets.half_done, x, y, z, yaw, seed=seed, ground=True)
    s = Set(L, W, x, y, z, yaw, seed)
    for n, a, b, r in (("helmet", 0.35, -1.5, 140), ("cable_reel", -5.48, -4.06, 15), ("crate_steel", -2.4, 0.3, 4), ("boots", 1.05, -1.95, -30)):
        s.put(n, a, b, r)
    s.lamp("flood", -2.9, -1.2, 60, energy=5.0, reach=14.0)


def sampling(L, W, x, y, z, yaw, seed=2):
    """The product, being bottled."""
    s = Set(L, W, x, y, z, yaw, seed)
    for n, a, b, r in (("jars_shelf", 0, -1.2, 0), ("table_long", 0, 0.2, 0), ("jar_specimen", -1.6, 0.5, 0), ("jar_specimen", -1.9, 0.1, 40), ("barrel_teal", 1.9, -0.9, 0), ("barrel_teal", 2.4, -0.4, 60), ("chair_fallen", 0.7, 1.3, 30), ("crate_wood_small", -1.8, -0.8, 12), ("papers", 0.2, 1.4, 70)):
        s.put(n, a, b, r)
    s.lamp("desk", 0.7, 0.1, 160, up=0.78)


def tea(L, W, x, y, z, yaw, seed=3, low=0.0):
    """Somebody sat here, in here, and had a cup of tea."""
    L.set(sets.tea_break, x, y, z, yaw, seed=seed, ground=True)
    s = Set(L, W, x, y, z, yaw, seed); s.put("lamp_cage", -1.7, 0.6); s.put("radio", 1.5, 0.7, 20, up=-low); s.put("crate_wood_broken", 2.0, -0.6, 40)


def spill(L, W, x, y, z, yaw, seed=4, low=0.0):
    """Left in a hurry."""
    s = Set(L, W, x, y, z, yaw, seed)
    for n, a, b, r in (("minecart_tipped", 0, 0, 0), ("debris", 1.5, 0.9, 40), ("helmet", 1.1, -0.9, 100), ("boots", -1.3, 1.0, 60), ("gas_bottle", 1.9, -0.2, 0), ("crate_wood_broken", -1.6, -0.7, 25), ("papers", 0.4, 1.5, 10)):
        s.put(n, a, b, r, up=-low if n == "boots" else 0.0)


# ---- Passages --------------------------------------------------------------------------------
def passage(L, W, path, step=4.2, height=1.7, sick=False, seed=1, drips=True):
    """Breaks up a duct: vessels along the foot of a wall, tendons across a corner, skins hanging from the crown, drips."""
    p = solids.smooth_path(np.array(path, float), 0.5); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    g = np.random.default_rng(seed); m = solids.Mesh(); skin, dark = (SICK, SICK) if sick else (VEIL, VESSEL)
    def frame(s):
        k = min(int(np.searchsorted(d, s)), len(p) - 2); f = p[k + 1] - p[k]; f = f / np.linalg.norm(f); return p[k], f, np.array([-f[2], 0, f[0]])
    for i, s in enumerate(np.arange(step * 0.5, d[-1] - 1, step)):
        c, f, side = frame(s); sgn = 1 if g.random() < 0.5 else -1; kind = i % 4
        # Always: something along the wall
        for low in (0.35, 0.75, 1.9)[:2 + (i % 2)]:
            run = []
            for q in np.arange(s - step * 0.7, s + step * 0.7, 0.8):
                if 0 < q < d[-1]:
                    a, _, e = frame(q); hit = W.ray(a + (0, low + 0.22 * math.sin(q * 1.3 + i), 0), e * sgn, 8)
                    if hit and (not run or np.linalg.norm(hit[0] - run[-1]) < 1.9):
                        run.append(hit[0] + hit[1] * 0.04)
            if len(run) > 4:
                m.tube(dark, solids.smooth_path(np.array(run), 0.35), [0.02, 0.11, 0.13, 0.10, 0.02], 7, cap=False, wear=0.1, grime=0.05, wet=0.5)
        if kind == 0:
            for k in range(3):
                a = W.ray(c + (0, height + 0.4, 0) + f * (k - 1) * 0.5, side * sgn + np.array([0, 0.9 - k * 0.2, 0]), 9); b = W.ray(c + (0, 0.7, 0) + f * (k - 1) * 0.9, side * sgn + np.array([0, -0.25, 0]), 9)
                if a and b:
                    u, v = into(a), into(b); strand(m, u, v, 0.05 * max(1.0, np.linalg.norm(u - v) / 4.4), 0.05, dark, seed=i * 5 + k)
        elif kind == 2:
            top = W.hang([c + (0, height, 0) + side * w for w in (-1.7, -0.6, 0.6, 1.7)], 5)
            if top and min(t[1] for t in top) - c[1] > 3.0:
                curtain(m, top, g.uniform(0.6, 1.0), skin, 5, 0.12, seed=i + seed, lit=0.9, ragged=0.5)
        if drips and i % 3 == 1:
            hit = W.ray(c + (0, height, 0), (0, 1, 0), 8)
            if hit:
                L.effect("drip", hit[0][0], hit[0][1] - 0.1, hit[0][2], size=(1.2, 1, 1.2))
    if m.parts:
        L.mesh(m, solid=False, name="Passage", far=45)


def carpets(L):
    """Small living things, spread by the scatter: cilia in drifts, fingers in the creases, cups on the walls."""
    well = (((-33, -2, -33), (33, 13, 33), 0.55), ((6, -9, -248), (37, 6, -222), 0.55), ((-22, -16, -48), (18, -4, 36), 0.35), ((-22, 8, 33), (14, 28, 130), 0.35), ((28, -8, -30), (60, 6, 44), 0.35), ((60, -8, -106), (150, 5, 44), 0.35), ((-46, -2, -8), (-33, 27, 27), 0.35))
    ill = (((-80, -3, -14), (-46, 32, 22), 0.4), ((-56, -17, -98), (-8, -2, -48), 0.4), ((-73, -16, -60), (-56, -2, -14), 0.3), ((12, -9, -73), (46, 5, -34), 0.4))
    for sick, boxes in (("", well), ("_sick", ill)):
        for lo, hi, k in boxes:
            L.scatter(OWN + "cilia" + sick, k * 2.2, lo, hi, up=(0.72, 1), scale=(0.6, 1.35), align=0.35, sink=0.04, cluster=0.75, clear=1.5, far=34)
            L.scatter(OWN + "villi" + sick, k * 0.45, lo, hi, up=(0.35, 1), scale=(0.6, 1.2), align=0.9, sink=0.05, cluster=0.68, clear=1.3, edge=0.5, far=30)
            L.scatter(OWN + "cups", k * 0.30, lo, hi, up=(-0.9, 0.5), scale=(0.6, 1.4), align=1.0, sink=0.03, cluster=0.7, clear=1.0, far=32)


def hall(L, W):
    m, solid = solids.Mesh(), solids.Mesh()
    fan(m, W, (0, 0), 0.0, [(a, 8.4, 24) for a in (12, 47, 88, 100, 141, 168, 188, 222, 262, 281, 313, 346)], 5, 0.26)
    horns(L, solid, W, (0, 0), 0.0, 7.7, (20, 62, 104, 146, 214, 256, 298, 340), 2.5, skip=(146, 340))
    for k, (r, th) in enumerate(((6.7, 0.24), (7.3, 0.17))):          # the lip of the windpipe
        a = np.linspace(0, 2 * math.pi, 61)[:-1]
        q = np.array([[math.sin(b) * (r + 0.12 * math.sin(b * 9)), 0.02 + 0.04 * math.sin(b * 7), -math.cos(b) * (r + 0.12 * math.sin(b * 9))] for b in a]); m.tube(VESSEL if k else RIB, q, th, 8, closed=True, cap=False, wear=0.1, grime=0.0, wet=0.5)
    g = np.random.default_rng(12)
    skin = {c["name"]: c["mesh"] for c in L.custom if c["name"].startswith("Lobe")}
    for i, (a, r, h) in enumerate(((32, 17.5, 6), (68, 18, 7.5), (114, 18, 6), (244, 18, 6.5), (296, 18, 8), (330, 17.5, 5.5))):      # guys from the lobes to the floor
        for s in (-1, 1):
            u, v = ring_at((0, 0), r - 1.5, a + s * 13, h), ring_at((0, 0), r - 3 + g.uniform(-1, 4), a + s * g.uniform(19, 25), -0.35)
            u = nearest(skin[f"Lobe{i}"], u, VEIL); c = np.array(ring_at((0, 0), r, a, h)); u = u + (c - u) / np.linalg.norm(c - u) * 0.18
            strand(m, u, v, 0.09, 0.3, VESSEL, seed=int(a + s))
    # Channels: what she sweats, running to the pit
    for i, pts in enumerate(body.CHANNELS):
        v, n, idx, flow, uv = ribbon([(x, -0.13, z) for x, z in pts], 0.95, 0.35); m.add(BLOOD, v, n, idx, flow, uv=uv)
    L.mesh(m, solid=False, name="HallFloor");
    L.mesh(solid, solid=True, name="HallHorns"); solid = solids.Mesh()
    scaffold(L, solid, 11.8, 0, -1.8, 80, 2)
    L.mesh(solid, solid=True, name="Scaffold")
    gang(L, W, 13.4, 0, 2.2, 100, 1); sampling(L, W, -9.5, 0, 18.5, 200, 2); spill(L, W, 6.0, 0, -22.5, 160, 4); tea(L, W, -21.0, 0, -1.5, 90, 3)
    tended(L, W, (0, 1.5, 0), ring_at((0, 0), 1, 272, 0.02), 1.4, 1); tended(L, W, (0, 1.6, 0), ring_at((0, 0), 1, 187, 0.02), 1.2, 2); tended(L, W, (0, 11.4, 0), ring_at((0, 0), 1, 172, 0), 1.3, 3)
    L.effect("spores", 0, 8, 0, size=(26, 9, 26), color="ffb8a0")


def bore(L, W):
    """She is trying to close round it. Cut vessels hang from the crown, new skin creeps over the steel, and along the rail lies what forty days of work leave behind."""
    p = solids.smooth_path(np.array(body.BORE, float), 0.5); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); g = np.random.default_rng(77); m = solids.Mesh()
    def frame(s):
        k = min(int(np.searchsorted(d, s)), len(p) - 2); f = p[k + 1] - p[k]; f = f / np.linalg.norm(f); return p[k], f, np.array([-f[2], 0, f[0]])
    for i, s in enumerate(np.arange(9, d[-1] - 6, 3.4)):
        c, f, side = frame(s); sgn = 1 if g.random() < 0.5 else -1
        for k in range(1 + i % 3):                       # cut ends in the crown
            hit = W.ray(c + (0, 3, 0) + f * g.uniform(-1.4, 1.4), side * g.uniform(-0.9, 0.9) + (0, 1, 0), 8)
            if hit and hit[0][1] - c[1] > 4.2:
                l = g.uniform(0.5, 1.7); r = g.uniform(0.07, 0.2); q = np.linspace(0, 1, 7)[:, None]
                m.tube(VESSEL, hit[0] - np.array([0, 1, 0]) * (l * q - 0.15 * (1 - q)) + side * np.sin(q * 3 + i) * 0.12 * l, r * np.array([1.8, 1.1, 0.95, 0.9, 0.95, 1.1, 0.8]), 9, cap=True, wear=0.2, grime=0.3, wet=0.7)
                if k == 0 and i % 4 == 0:
                    L.effect("drip", hit[0][0], hit[0][1] - l, hit[0][2], size=(0.4, 1, 0.4))
        if i % 2:                                        # new skin across the angle of wall and floor
            foot = []
            for k in range(5):
                a = W.ray(c + (0, 1.2, 0) + f * (k - 2) * 0.7, side * sgn + (0, 0.55 - 0.08 * abs(k - 2), 0), 9)
                foot.append(a[0] + a[1] * 0.05 if a else None)
            if all(q is not None for q in foot):
                curtain(m, foot, g.uniform(0.8, 1.6), VEIL, 3, 0.10, seed=i, ragged=0.5, lit=0.7)
        if i % 5 == 2:
            hit = W.ray(c + (0, 1.6, 0), -side * sgn, 9)
            if hit:
                strand(m, hit[0], W.ray(c + (0, 3, 0), -side * sgn * 0.5 + (0, 1, 0), 9)[0], 0.12, -0.1, VESSEL, seed=i)
    L.mesh(m, solid=False, name="BoreRegrowth", far=50)
    for s, off, build, turn in ((30, -3.0, sets.half_done, 90), (47, -3.1, sets.tea_break, 90), (74, -3.0, sets.stores, 90), (103, -3.0, sets.resting, 90), (133, 3.0, sets.half_done, -90), (147, -3.0, sets.stores, 90), (165, 2.9, sets.tea_break, -90), (192, -2.8, sets.fallen, 0)):
        c, f, side = frame(s); q = c + side * off; L.set(build, *q, math.degrees(math.atan2(f[0], f[2])) + turn, seed=int(s), ground=True)
    for i, s in enumerate((36, 88, 121, 160, 205)):
        c, f, side = frame(s); tended(L, W, c + (0, 1.7, 0), side * (-1) ** i, 1.5, 40 + i)
    L.scatter(OWN + "villi", 0.18, (-22, -12, -250), (22, 4, -45), up=(0.3, 1), scale=(0.6, 1.1), align=0.9, sink=0.05, cluster=0.75, clear=1.0, edge=0.8, far=30)
    L.scatter("growth_small", 0.05, (-22, -12, -250), (22, 4, -45), up=(0.0, 1), scale=(0.6, 1.3), align=0.9, cluster=0.6, clear=1.4, edge=0.9, far=45)


def worn(L):
    """Where wardens have always walked, and lately people."""
    for q in ([(0, 0, 25), (6.5, 0, 14), (10.5, 0, 2), (9, 0, -9), (2, 0, -17), (0, 0, -27)], [(0, 0, 25), (-7, 0, 14), (-10.5, 0, 2), (-8, 0, -10), (0, 0, -19)], [(-28, 0, 0), (-18, 0, 1.5), (-10.5, 0, 2)], [(28, 0, 0), (18, 0, 1), (10.5, 0, 2)], [(19, 0, 19.5), (12, 0, 14), (6.5, 0, 14)],
              [(-20, 0, -20), (-13, 0, -14), (-8, 0, -10)], [(0, 9.5, 83), (4.2, 9.5, 75), (4.2, 9.5, 67), (0, 9.5, 59)], [(0, 9.5, 83), (-4.2, 9.5, 75), (-4.2, 9.5, 67), (0, 9.5, 59)], [(-30, -15, -57), (-27, -15, -70), (-34, -14.8, -78), (-41, -14.2, -84)], [(48, -2.8, 9), (55, -2.9, 9)],
              [(-50, -1, 2.5), (-58, -1, 9), (-67, -1, 8), (-66, -1, -7)]):
        L.path(*q)


def build(L):
    W = Walls(L); hall(L, W); carpets(L); worn(L); bore(L, W)
    # The court: ridges that lead to the middle, where the wardens have worn the floor smooth
    m = solids.Mesh(); fan(m, W, (0, 71), 9.5, [(a, 4.0, 11) for a in (30, 62, 98, 128, 158, 205, 232, 262, 298, 332)], 8, 0.2)
    for k, r in enumerate((3.6, 4.2)):
        a = np.linspace(0, 2 * math.pi, 41)[:-1]; m.tube(RIB, np.array([[math.sin(b) * r, 9.5, 71 - math.cos(b) * r] for b in a]), 0.13 - 0.04 * k, 7, closed=True, cap=False, wear=0.1, grime=0.0, wet=0.6)
    L.mesh(m, solid=False, name="CourtFloor", far=60)
    for i, a in enumerate((62, 118, 242, 298)):
        tended(L, W, (0, 11.2, 71), ring_at((0, 0), 1, a, 0), 1.3, 10 + i)
    L.effect("spores", 0, 14, 71, size=(10, 4, 10), color="a8c8ff"); L.effect("spores", -13, 18, 122, size=(4, 6, 4), color="cfe2ff")
    # Every duct
    for i, (path, sick) in enumerate((([(-12, 13.0, 118), (-9, 12.4, 112), (0, 11.2, 104), (4, 10.2, 94), (1, 9.5, 85)], 0), ([(0, 9.5, 58), (0, 9.5, 48), (0, 9.5, 38), (0, 9.5, 32)], 0), ([(-30, 0, 0), (-38, -0.4, 1.5), (-47, -1, 2.5)], 0),
            ([(-31, 9.5, -4), (-38, 10, -7), (-48, 10.5, -4)], 0), ([(-52, 26, 7), (-46, 25.2, 14), (-38, 18.2, 21), (-31, 13.4, 20.6), (-26, 9.9, 19.4), (-22.5, 9.5, 18.4)], 0), ([(-21, -0.4, -21), (-27, -2.6, -28), (-31, -8.5, -40), (-31, -14, -51)], 1),
            ([(-7, -14, -6), (-15, -14.4, -20), (-19, -14.8, -36), (-20, -15, -50)], 0), ([(7, -13.6, 5), (15, -11.6, 13), (13, -8.6, 25), (0, -6, 33), (-12, -3.4, 33), (-20, -0.8, 28)], 0), ([(-47, -14.6, -62), (-58, -13, -54), (-67, -8, -40), (-69, -3, -24), (-66.5, -1.4, -13)], 1),
            ([(30, 0, 0.2), (37, -0.6, 1.5), (44, -2.2, 6)], 0), ([(28, -5, -44), (28, -4.6, -40), (25, -2.2, -32), (21.5, -0.4, -23)], 0), ([(21, 0, 20.2), (25, 0, 21.6), (30, 0, 22)], 0), ([(-9, -6.6, -204.5), (-15, -6.2, -208), (-20, -5.4, -216), (-19, -5.6, -225), (-11, -6.7, -229)], 0))):
        passage(L, W, path, sick=bool(sick), seed=20 + i)
    for i, (name, pts) in enumerate(body.CANAL.items()):
        passage(L, W, [(a, b, c) for a, b, c in pts], 6.5, 2.4, name in ("fine", "basin"), 60 + i)
    # Dock, garden floor, nursery, basin
    m = solids.Mesh(); fan(m, W, (51, 10), -2.9, [(a, 3.0, 8) for a in (20, 195, 250, 318)], 9, 0.18); L.mesh(m, solid=False, name="DockFloor", far=50)
    sampling(L, W, 47.0, -2.9, 15.2, 30, 5); x, z = body.GARDEN
    m, solid = solids.Mesh(), solids.Mesh(); fan(m, W, (x, z), -1.0, [(a, 3.0, 12.5) for a in (10, 58, 95, 150, 188, 240, 300)], 10, 0.24, SICK); horns(L, solid, W, (x, z), -1.0, 6.4, (30, 75, 150, 250, 285, 320), 2.0, seed=6)
    L.mesh(m, solid=False, name="GardenFloor", far=60); L.mesh(solid, solid=True, name="GardenHorns", far=70)
    spill(L, W, x + 8, -1, z + 7.5, 40, 7, low=0.04); L.effect("spores", x, 10, z, size=(12, 12, 12), color="ffb060"); L.effect("spores", x, 28, z, size=(10, 6, 10), color="ffb060")
    m = solids.Mesh(); fan(m, W, (-30, -70), -15.0, [(a, 2.0, 14) for a in range(0, 360, 36)], 11, 0.22, SICK); L.mesh(m, solid=False, name="NurseryFloor", far=45)
    tea(L, W, -24.5, -15, -60.5, 200, 8, low=0.03); L.effect("spores", -30, -11, -70, size=(15, 4, 13), color="ffb060"); L.effect("spores", 29, -2, -57, size=(12, 4, 11), color="ffb060")
    m = solids.Mesh(); fan(m, W, (0, 0), -14.0, [(a, 1.6, 7.5) for a in (20, 75, 120, 165, 230, 275, 330)], 12, 0.2); L.mesh(m, solid=False, name="PitFloor", far=40)
    s = Set(L, W, 2.4, -14, -3.6, 30, 9)      # what has fallen down the windpipe over the months
    for n, a, b, r in (("pipe_bend", 0, 0, 10), ("helmet", 1.0, 0.4, 60), ("crate_wood_broken", -0.9, 0.9, 30), ("debris", 0.5, -1.0, 0), ("mug", 1.3, -0.6, 0)):
        s.put(n, a, b, r)
    tended(L, W, (0, -12.4, 0), ring_at((0, 0), 1, 200, 0.05), 1.1, 30)
    # The edge of the Garden, soft underfoot
    m = solids.Mesh(); fan(m, W, (23, -235), -6.5, [(a, 2.5, 10) for a in range(15, 360, 40)], 13, 0.2); L.mesh(m, solid=False, name="GardenEdgeFloor", far=50); L.effect("spores", 23, -3, -235, size=(10, 4, 8), color="ffe0a0")
