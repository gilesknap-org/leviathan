"""What people have put on her back: the settlers' huts and stones, the station, the lighthouse and the way up it, the
jetty, the drilling rig. Positions are explained in deep/docs/levels/topside.md."""
import math
from pathlib import Path

import cladding
import land
import names
import numpy as np
import solids

HERE = Path(__file__).parent
PAINT = dict(brick="paint_red", concrete="concrete", corr_red="paint_red", corrugated="steel_galv", enamel="paint_cream", lamp="lamp_off", orange="paint_orange", red="paint_red",
    render_white="paint_cream", rust="rust", steel="steel", window="window_dark", window_lit="window_lit", slate="steel_dark", planks="wood", wood="wood_wet")
GALLERY = 41.6                  # deck round the lantern
DOOR = (60.0, GALLERY, -91.5)   # door of the lens puzzle, in the middle of the deck's south side
SHED = (1.40, 13.33)         # how the workshop's north lights run, and where each begins
SHED_AT = ((48.31, 17.18), (52.29, 16.76), (56.27, 16.34), (60.25, 15.92))
MARKS = dict(Cove=(79, 20), Bluff=(82, -62), Cape=(-18, -125), South=(70, 64))     # each checked to be in sight of the gallery


def surveyed(L, name, keep=lambda paint, middle: True, label=None, solid=True):
    """A group from buildings.npz; keep(paint, triangle middles) says which triangles."""
    m = solids.Mesh()
    with np.load(HERE / "buildings.npz") as d:
        for key in d.files:
            group, paint, part = key.split("/")
            if group != name or part != "v":
                continue
            v, n, uv = d[key].reshape(-1, 3, 3), d[f"{name}/{paint}/n"].reshape(-1, 3, 3), d[f"{name}/{paint}/uv"].reshape(-1, 3, 2)
            m_ = np.broadcast_to(keep(paint, v.mean(1)), len(v))
            if m_.any():
                v = v[m_]; m.add(PAINT[paint], v, n[m_], np.arange(len(v) * 3).reshape(-1, 3), grime=0.35, uv=uv[m_])
    return L.mesh(m, solid=solid, name=label or name.capitalize())


def rock_box(L, m, a, b, width, thick):
    L.slope(a, b, width, thick, surface="stone")


def dry_wall(L, pts, height=1.1, thick=0.55, seed=1, name="DryWall", ruin=0.4, solid=True):
    """Stones laid without mortar along a line of (x, z), courses broken where years have had them."""
    rng = np.random.default_rng(seed); m = solids.Mesh(); p = np.array(pts, float); g = L.land
    seg = np.linalg.norm(np.diff(p, axis=0), axis=1); total = seg.sum(); run = np.concatenate([[0], np.cumsum(seg)])
    where = lambda t: np.array([np.interp(t, run, p[:, 0]), np.interp(t, run, p[:, 1])])
    dips = rng.uniform(0, 1, int(total / 2.2) + 2); top = lambda t: height * (1 - ruin * np.interp(t / 2.2, range(len(dips)), dips) ** 2)
    y, c = 0.0, 0
    while y < height:
        h = rng.uniform(0.17, 0.27) if c else 0.36; t = rng.uniform(-0.3, 0)
        while t < total:
            w = rng.uniform(0.28, 0.62) * (1.35 if c == 0 else 1); mid = min(max(t + w / 2, 0), total)
            if y + h * 0.5 < top(mid):
                q = where(mid); d = where(min(mid + 0.1, total)) - where(max(mid - 0.1, 0)); yaw = -math.degrees(math.atan2(d[1], d[0]))
                u, v = where(max(mid - 0.4, 0)), where(min(mid + 0.4, total)); low = min(0.25 * abs(g.at(*u) - g.at(*v)) / 0.8, 0.2)     # on a slope each course steps, so its stones go a little deeper
                m.box("old_stone", (w * 0.98, h * 0.99 + low, thick * rng.uniform(0.85, 1.1) * (1 - 0.14 * y / height)), (q[0] + rng.normal(0, .015), g.at(*q) - 0.12 + y + (h - low) / 2, q[1] + rng.normal(0, .015)),
                    solids.euler(rng.normal(0, 2.0), yaw + rng.normal(0, 3), rng.normal(0, 1.6)), bevel=0.035)
            t += w
        y += h; c += 1
    L.mesh(m, solid=False, name=name, far=140)
    if solid:
        for a, b in zip(p, p[1:]):
            n = max(1, round(np.linalg.norm(b - a) / 1.6))
            for i in range(n):
                u, v = a + (b - a) * i / n, a + (b - a) * (i + 1) / n; k = where_top = top(0) if n == 0 else height * (1 - ruin * 0.35)
                L.slope((u[0], g.at(*u) + k, u[1]), (v[0], g.at(*v) + k, v[1]), thick, k + 0.4, surface="stone")


def hut(L, x, z, radius, door, height=2.3, seed=1, roof=False):
    """Round house of the settlers. door: degrees, 0 is north, going west like a yaw."""
    a0 = math.radians(door); gap = 0.86 / radius
    ring = [(x - math.sin(a0 + t) * radius, z - math.cos(a0 + t) * radius) for t in np.linspace(gap, math.tau - gap, 22)]
    dry_wall(L, ring, height, 0.6, seed, f"Hut{seed}", 0.12 if roof else 0.45)
    g = L.land; y = g.at(x, z); m = solids.Mesh(); rng = np.random.default_rng(seed)
    if roof:    # turf on whale ribs, or what everybody took for whale ribs; none of them in the doorway
        for i in range(9):
            side = gap + 0.17; t = a0 + side + (math.tau - 2 * side) * i / 8; p, q = np.array([x - math.sin(t) * (radius - 0.13), y + height - 0.88, z - math.cos(t) * (radius - 0.13)]), np.array([x, y + height + 1.25, z])
            m.tube("bone", [p, (p + q) / 2 + (0, 0.28, 0), q], [0.09, 0.075, 0.05], 7)
        prof = [(radius + 0.55, height - 0.16), (radius + 0.5, height + 0.06), (radius * 0.55, height + 0.95), (0.42, height + 1.38), (0.34, height + 1.30)]
        m.lathe("mat_fabric", prof, (x, y, z), None, 22, grime=0.8)
        m.lathe("mat_fabric", [(max(r - 0.05, 0.30), h - 0.09) for r, h in prof[::-1]], (x, y, z), None, 22, grime=0.9)    # and from inside
        L.mesh(m, solid=True, name=f"HutRoof{seed}", far=200)
    # Lintel, on its own two stones
    c, s = -math.sin(a0) * radius, -math.cos(a0) * radius
    m2 = solids.Mesh(); m2.box("old_stone", (2.5, 0.3, 0.7), (x + c, y + 2.24, z + s), door, bevel=0.05)
    for k in (-1, 1):
        m2.box("old_stone", (0.36, 2.2, 0.62), (x + c + k * 0.98 * math.cos(a0), y + 1.02, z + s - k * 0.98 * math.sin(a0)), door + k * 3, bevel=0.05)
    L.mesh(m2, solid=True, name=f"HutDoor{seed}", far=200)


def standing(m, x, y, z, h, w, d, yaw, lean, seed, material="old_stone"):
    """A stone somebody stood on end: tapered, chipped, set a little into the turf."""
    rng = np.random.default_rng(seed)
    v = solids.icosphere(3)
    p, idx = v; q = np.sign(p) * np.abs(p) ** 0.42; q[:, 1] = (q[:, 1] + 1) / 2
    t = q[:, 1]; q[:, 0] *= w / 2 * (1 - 0.32 * t) ; q[:, 2] *= d / 2 * (1 - 0.25 * t); q[:, 1] = t * h * (1 + 0.10 * q[:, 0] / w * (seed % 2 * 2 - 1))
    q += 0.05 * np.sin(q[:, [1, 2, 0]] * 3.1 + seed) + 0.025 * np.sin(q[:, [2, 0, 1]] * 9.0 + seed * 2) + rng.normal(0, 0.006, q.shape)
    r = solids.euler(lean[0], yaw, lean[1]); q = q @ r.T + (x, y - 0.35, z)
    m.add(material, q, solids.normals(q, idx, q - (x, y + h / 2, z)), idx, cavity=np.clip(0.55 + t, 0, 1))


def station(L):
    # The aerial by the canteen came down in the storm: the script stands it at the saddle instead
    fallen = lambda p, c: ~((np.hypot(c[:, 0] - 28, c[:, 2] + 18) < 1.8) & (c[:, 1] > 18.4)) & ~((p == "steel") & (np.hypot(c[:, 0] - 28, c[:, 2] + 18) < 17) & (c[:, 1] > 19) & (np.hypot(c[:, 0] - 34, c[:, 2] - 19) > 9) & (np.hypot(c[:, 0] - 41, c[:, 2] + 4) > 8.5))
    surveyed(L, "station", fallen)
    # What is left of the old steps' handrail stands by itself in front of the cliff now: leave it out
    surveyed(L, "jetty", lambda p, c: ~((p == "planks") & (c[:, 0] < 80)))
    # The planks lie on two long timbers, and the last pile that is too short has a block on it
    L.bars("JettyTimbers", ("wood_wet", (89.8, 2.91, 14.0), (113.0, 2.91, 14.0), (0.2, 0.2)), ("wood_wet", (89.8, 2.91, 18.0), (110.4, 2.91, 18.0), (0.2, 0.2)), ("wood_wet", (112.8, 2.2, 14.0), (112.8, 2.85, 14.0), (0.3, 0.3)))
    # The crane's wire is hooked to its own weight, which stands on the deck: so nothing swings in a storm
    m = solids.Mesh(); m.tube("steel", [(93.6, 3.3, 17.4), (93.6, 5.3, 17.4)], 0.025, 6); m.box("paint_orange", (0.42, 0.40, 0.42), (93.6, 3.24, 17.4), 12, bevel=0.05); L.mesh(m, solid=True, name="CraneWeight", far=120)
    # Two lamp posts at the edge of the yard: the ground went, so they were given longer legs
    L.bars("LampLegs", *[("steel_galv", (x, 17.3, z), (x, land.floor(L, x, z, 16.0, 2.6) - 0.8, z), 0.1) for x, z in ((66.01, 7.0), (67.01, 11.5))])
    # Sills under the north lights of the workshop
    L.bars("ShedSills", *[("steel_dark", (x, 23.26, z), (x + SHED[0], 23.26, z + SHED[1]), (0.16, 0.26)) for x, z in SHED_AT])
    # Two holes in the planking, on the way to the winch, and what Dobbs laid across them
    m = solids.Mesh()
    for x in (96.9, 101.0):
        for i in range(4): m.box("wood", (3.0, 0.05, 0.36), (x + 0.12 * (i % 2), 3.15, 16.85 + 0.38 * i), 2 * (i % 3 - 1), bevel=0.008)
        L.slope((x - 1.45, 3.17, 17.42), (x + 1.5, 3.17, 17.42), 1.5, 0.12, surface="wood")
    L.mesh(m, solid=False, name="Planks", far=120); L.mark("winch", 103.2, 3.12, 16.6)
    # Stub of the aerial, bent
    m = solids.Mesh(); y = 18.5
    for sx, sz in ((-.5, -.5), (.5, -.5), (.5, .5), (-.5, .5)):
        m.rod("paint_red", (28 + sx, y - 0.6, -18 + sz), (28 + sx * .9 - 0.5, y + 1.7 + sx, -18 + sz * .9), 0.05, 6)
    m.box("concrete", (2.2, 0.8, 2.2), (28, y - 0.4, -18), 8); L.mesh(m, name="AerialStub")
    # Fence round the seaward edge of the yard, with a gap everybody used
    for a, b in (((70, 34), (70, 12)), ((70, -4), (68, -24))):
        n = int(math.dist(a, b) // 4)
        for i in range(n):
            t = (i + 0.5) / n; x, z = a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t
            if 6 < z < 16: continue     # the steps
            L.piece("fence", x, L.land.at(x, z) - 0.08, z, 90 + math.degrees(math.atan2(b[0] - a[0], abs(b[1] - a[1]))) * -1)


def lighthouse(L):
    x, z, y = 60.0, -96.0, 25.0
    lantern = lambda p, c: (np.hypot(c[:, 0] - x, c[:, 2] - z) < 2.2) & (c[:, 1] > GALLERY - 0.02)
    rail = lambda p, c: (np.hypot(c[:, 0] - x, c[:, 2] - z) < 3.4) & (c[:, 1] > GALLERY - 0.02) & ~lantern(p, c)
    surveyed(L, "lighthouse", lambda p, c: ~lantern(p, c) & ~rail(p, c) & ~((p == "window") & (np.hypot(c[:, 0] - x, c[:, 2] - z) < 2.8) & (c[:, 1] < 29)))    # a pane that lay inside the wall
    surveyed(L, "lighthouse", lantern, label="Lantern", solid=False)
    # Gallery: Halden Deep widened it for the instruments, in steel, and got the paint wrong
    L.deck(x - 4.9, z - 4.9, x + 4.9, z + 4.9, GALLERY - 0.05, grate=False)     # the lamp room lays its own boards on this
    m = solids.Mesh()
    for i in range(8):
        if i == 3: continue     # the stair comes up through here
        a = math.tau * (i + 0.5) / 8; c, s = math.cos(a), math.sin(a); r = 4.7 / max(abs(c), abs(s))
        m.beam("paint_red", (x + 2.2 * c, y + 12.0, z + 2.2 * s), (x + r * 0.93 * c, GALLERY - 0.08, z + r * 0.93 * s), (0.14, 0.14))
    for r in (2.6, 4.0):
        m.lathe("steel_dark", [(r - 0.05, 0), (r + 0.05, 0), (r + 0.05, 0.16), (r - 0.05, 0.16)], (x, GALLERY - 0.36, z), None, 32)
    # The iron stair: once round the tower on the outside, foot beside the door, clear of the plinth (3.6)
    R, wide, y0, y1 = 4.62, 1.6, L.land.at(x + 2.3, z + 3.9) + 0.02, GALLERY - 2.6
    a0, a1 = math.radians(62), math.radians(-217); n = 24
    spot = lambda t, r=R: np.array([x + r * math.cos(a0 + (a1 - a0) * t), y0 + (y1 - y0) * t, z + r * math.sin(a0 + (a1 - a0) * t)])
    steps = round((y1 - y0) / 0.2)
    for i in range(steps):
        t = (i + 0.5) / steps; p = spot(t); a = a0 + (a1 - a0) * t
        m.box("steel_galv", (wide, 0.04, 0.36), (p[0], y0 + (y1 - y0) * (i + 1) / steps - 0.02, p[2]), -math.degrees(a), bevel=0.008, wear=0.7)
    for r in (R - wide / 2, R + wide / 2):
        run = [spot(t, r) + (0, -0.08, 0) for t in np.linspace(0, 1, 60)]
        if r < R: e = a1 - math.radians(13); run += [np.array([x + r * math.cos(e), y1 - 0.08, z + r * math.sin(e)]), np.array([x + r * math.cos(e), y1 - 0.08, z + 3.32])]     # on into the landing
        m.tube("paint_red", run, 0.075, 6)
    for i in range(n):
        L.slope(spot(i / n), spot((i + 1) / n), wide + 0.06, 0.16)
        t = (i + 0.5) / n; a = a0 + (a1 - a0) * t; p = spot(t, 2.4 - 0.1 * t); m.beam("steel_dark", spot(t, R + wide / 2) - (0, 0.1, 0), (p[0], p[1] - 0.9, p[2]), (0.14, 0.14))
    L._rail(m, [spot(t, R + wide / 2) for t in np.linspace(0.03, 1, 26)], rail="paint_red")
    # Half landing, last flight, top landing. The stair ends in a level wedge that turns it square to the landing, which
    # starts clear of the stair: over it, the landing's edge would be a wall across the top steps
    zl = z + 3.28; wedge = [np.array([x + r * math.cos(a), y1, z + r * math.sin(a)]) for a in (a1, a1 - math.radians(13)) for r in (R - wide / 2, R + wide / 2)]
    L.slope((wedge[0] + wedge[1]) / 2, (wedge[2] + wedge[3]) / 2, wide + 0.06, 0.16)
    for t in np.linspace(0, 1, 5): m.beam("steel_galv", wedge[0] + (wedge[2] - wedge[0]) * t - (0, 0.026, 0), wedge[1] + (wedge[3] - wedge[1]) * t - (0, 0.026, 0), (0.36, 0.04))
    # The flight stands clear of the lamp room's door (x - 1 to x + 1), with a landing the whole width of it between
    L.deck(x - 5.7, zl, x - 2.3, z + 8.2, y1, grate=True)
    L._rail(m, [spot(1, R + wide / 2), (x - 5.7, y1, zl), (x - 5.7, y1, z + 8.2), (x - 2.35, y1, z + 8.2)], rail="paint_red")
    L._rail(m, [spot(t, R - wide / 2) for t in np.linspace(0.03, 1, 26)] + [(x - 2.3, y1, zl), (x - 2.3, y1, z + 6.6)], rail="paint_red")
    L.stairs((x - 2.4, y1, z + 7.45), (x + 0.6, GALLERY, z + 7.45), 1.3, rails="both", material="steel_galv")
    L.deck(x - 1.5, z + 4.9, x + 3.4, z + 6.7, GALLERY, grate=True); L.deck(x + 0.45, z + 6.7, x + 3.4, z + 8.2, GALLERY, grate=True)
    L._rail(m, [(x - 1.5, GALLERY, z + 4.9), (x - 1.5, GALLERY, z + 6.7), (x + 0.5, GALLERY, z + 6.7)], rail="paint_red")
    L._rail(m, [(x + 0.6, GALLERY, z + 8.2), (x + 3.4, GALLERY, z + 8.2), (x + 3.4, GALLERY, z + 4.9)], rail="paint_red")
    # Each takes a corner of its landing
    for a, b in (((x - 5.7, y1 - 0.2, z + 8.2), (x - 1.6, y + 7.0, z + 1.9)), ((x - 2.3, y1 - 0.2, z + 8.2), (x - 0.8, y + 7.0, z + 2.3)), ((x + 3.4, GALLERY - 0.2, z + 8.2), (x + 0.9, y + 10.0, z + 2.1)), ((x + 0.45, GALLERY - 0.2, z + 8.2), (x + 0.2, y + 10.0, z + 2.1))):
        m.beam("steel_dark", a, b, (0.22, 0.22))
    c = GALLERY; e = 4.86
    L._rail(m, [(x + 3.4, c, z + e), (x + e, c, z + e), (x + e, c, z - e), (x - e, c, z - e), (x - e, c, z + e), (x - 1.5, c, z + e)], rail="paint_red")
    kerb = [(x + 3.4, z + e), (x + e, z + e), (x + e, z - e), (x - e, z - e), (x - e, z + e), (x - 1.5, z + e)]
    for a, b in zip(kerb, kerb[1:]): m.beam("steel_dark", (a[0], c - 0.02, a[1]), (b[0], c - 0.02, b[1]), (0.08, 0.1))     # what the rail stands on
    L.mesh(m, solid=False, name="IronStair")
    # A sill over the gap between the landing and the lamp room's floor
    m = solids.Mesh(); m.box("steel_galv", (2.3, 0.05, 0.5), (x, GALLERY - 0.018, z + 4.88), bevel=0.006, wear=0.6); L.mesh(m, solid=True, name="LampSill")
    L.mark("stair", x + 2.2, y0, z + 5.4)


def marks(L):
    """Four pale stones along the coast, each with a polished disc: older than the lighthouse, and it was built to see them."""
    for i, (name, (x, z)) in enumerate(MARKS.items()):
        y = L.land.at(x, z); a = math.degrees(math.atan2(-(60 - x), -(-96 - z))); m = solids.Mesh()
        standing(m, x, y, z, 3.5, 1.25, 0.6, a, (0, (-2, 3, -1, 2)[i]), 11 + i)
        f = np.array([-math.sin(math.radians(a)), 0, -math.cos(math.radians(a))]); c = np.array([x, y + 2.35, z]) + f * 0.27
        m.lathe("brass", [(0.0, -0.03), (0.40, -0.03), (0.43, 0.0), (0.40, 0.035), (0.0, 0.05)], c, solids.look_basis(f), 28)
        L.mesh(m, solid=True, name=f"stone_Mark{name}"); L.node("Marker3D", (*c[:1], c[1], c[2]), a, name=f"Mark{i + 1}")
        for k in range(5):
            if (i, k) == (0, 3): continue     # over the edge
            t = k * 2.3 + i; L.piece("rock_b", x + 1.1 * math.cos(t), land.floor(L, x + 1.1 * math.cos(t), z + 1.1 * math.sin(t)) - 0.08, z + 1.1 * math.sin(t), k * 70, 0.55 + 0.1 * (k % 3), collide=False)


def settlement(L):
    x, z = land.HUTS
    hut(L, x - 5.5, z - 4.5, 2.7, -120, seed=1, roof=True); hut(L, x + 5.8, z - 6.2, 2.4, 170, seed=2); hut(L, x + 7.5, z + 4.0, 2.9, 80, seed=3); hut(L, x - 4.0, z + 7.2, 2.3, -30, seed=4, roof=True)
    dry_wall(L, [(x + 12.5, z - 10), (x + 14, z - 3), (x + 13.6, z + 2)], 1.1, seed=7, ruin=0.6); dry_wall(L, [(x + 13, z + 6.5), (x + 9, z + 11), (x + 1, z + 13), (x - 6, z + 12)], 1.1, seed=8, ruin=0.7)
    dry_wall(L, [(x - 11, z + 7), (x - 13, z), (x - 12, z - 7)], 1.0, seed=9, ruin=0.75)
    # Hearth in the middle, and the carved stone that shows the island with an eye
    m = solids.Mesh()
    for i in range(11):
        a = math.tau * i / 11; px, pz = x + 1.0 * math.cos(a), z + 1.0 * math.sin(a); m.rock("old_stone", 0.27, (px, L.land.at(px, pz) + 0.06, pz), i * 40, i, squash=(1.2, 0.8, 0.9))
    L.mesh(m, name="stone_Hearth", far=120)
    m = solids.Mesh(); px, pz = x - 0.6, z - 7.6; standing(m, px, L.land.at(px, pz), pz, 2.7, 2.2, 0.6, 180, (-4, 0), 21); L.mesh(m, name="stone_Carving")
    # The stone in front of it that people have always put things down on
    m = solids.Mesh(); m.box("old_stone", (0.62, 0.7, 0.42), (px, land.floor(L, px, pz + 0.62) + 0.15, pz + 0.62), 4, bevel=0.05); L.mesh(m, solid=False, name="stone_Offering", far=80)


def ring(L):
    """The settlers' ring as it looks until the puzzle itself is here. Seven stones; the tallest casts the shadow."""
    x, z = land.RING; m = solids.Mesh()
    for i in range(7):
        a = math.radians(-90 + 360 / 7 * i); h = (3.6, 1.7, 2.5, 1.4, 2.9, 2.0, 2.3)[i]; px, pz = x + 6.3 * math.cos(a), z + 6.3 * math.sin(a)
        standing(m, px, L.land.at(px, pz), pz, h, 1.1 + 0.1 * h, 0.55, 90 - math.degrees(a), ((-3, 2), (2, -4), (1, 1), (6, 3), (-2, -2), (0, 5), (3, 0))[i], 31 + i)
    L.mesh(m, name="stone_Ring", group="own_ring")
    # The way in is level: a flat stone where the ground was cut back for the ring
    y = L.land.at(x + 8, z); m = solids.Mesh(); m.box("rock_prop", (1.2, 0.3, 2.3), (x + 8.72, y - 0.142, z), 1.5, bevel=0.04, grime=0.4); L.mesh(m, name="stone_Sill")


def rig(L):
    """Where Halden Deep went through her back. A derrick, a crawler, and the thing it woke."""
    x, z = land.RIG; y = L.land.at(x, z); m = solids.Mesh()
    a, b, h = 2.6, 0.7, 15.0
    c = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    P = [[np.array([x + sx * w, y + h * i / 6, z + sz * w]) for sx, sz in c] for i in range(7) for w in [a + (b - a) * i / 6]]
    for j in range(4):
        k = (j + 1) % 4; m.beam("rust", P[0][j] - (0, 0.8, 0), P[-1][j], (0.2, 0.2))
        for i in range(6):
            if i: m.beam("rust", P[i][j], P[i][k], (0.11, 0.11))
            if not (i == 0 and j in (0, 2)): m.beam("steel_dark", P[i][j], P[i + 1][k], (0.07, 0.07))
        m.box("concrete", (1.0, 0.7, 1.0), P[0][j] - (0, 0.15, 0), 8)
    m.box("rust", (2.2, 0.3, 2.2), (x, y + h, z)); m.lathe("steel", [(0.5, 0), (0.62, 0.05), (0.5, 0.1), (0.5, 0.24), (0.62, 0.29), (0.5, 0.34)], (x - 0.17, y + h + 0.6, z), solids.euler(z=-90), 24)
    m.cyl("steel", 0.16, h - 1.2, (x, y - 1.0, z), None, 14); m.beam("rust", P[3][0], P[3][2], (0.16, 0.16)); m.beam("rust", P[3][1], P[3][3], (0.16, 0.16))     # guides, and the block it hangs from
    m.box("rust", (0.5, 0.7, 0.4), (x, y + h - 2.1, z), bevel=0.03)
    for s in (-0.12, 0.12): m.rod("steel_dark", (x + s, y + h - 1.9, z), (x + s, y + h - 0.1, z), 0.02, 6)
    m.cyl("steel_dark", 0.34, 1.6, (x, y + 4.2, z), None, 16); m.cyl("rust", 0.75, 0.35, (x, y - 0.05, z), None, 22)
    L.mesh(m, name="Derrick")
    L.piece("drill_rig", x + 7.5, L.land.at(x + 7.5, z - 4.5), z - 4.5, 118); L.piece("generator", x - 7, L.land.at(x - 7, z + 4.5), z + 4.5, 24)
    L.piece("flood_mast", x + 6.6, L.land.at(x + 6.6, z + 7.2) - 0.05, z + 7.2, 35); L.piece("container", x - 6.8, L.land.at(x - 6.8, z - 5.6) - 0.06, z - 5.6, 62)


def beach_steps(L):
    """Up from the beach road, where the slope is too steep for anybody carrying a teapot."""
    (ax, ay), (bx, by), (cx, cy), (dx, dy) = land.STEPS; z = 9.3
    L.stairs((dx, dy, z), (cx, cy, z), 2.2, rails="both", material="wood"); L.stairs((bx, by, z), (ax, ay, z), 2.2, rails="both", material="wood")
    L.deck(bx - 0.05, z - 1.15, cx + 0.05, z + 1.15, by, grate=False); m = solids.Mesh()
    for s in (-1.1, 1.1): L._rail(m, [(bx, by, z + s), (cx, cy, z + s)], rail="paint_red")
    for x in (bx + 0.1, cx - 0.1):
        for s in (-1.0, 1.0): m.box("wood", (0.14, 1.4, 0.14), (x, by - 0.75, z + s))
    # The ground dips behind the last step: a boarded landing carries on to the yard
    top = solids.Mesh()
    for i in range(5): top.box("wood", (0.205, 0.07, 2.24), (ax - 0.88 + 0.215 * i, ay - 0.015, z), bevel=0.008)
    for s in (-0.95, 0.95): top.box("wood_wet", (1.1, 0.14, 0.12), (ax - 0.46, ay - 0.115, z + s)); top.box("wood_wet", (0.14, 0.9, 0.14), (ax - 0.12, ay - 0.6, z + s))
    L.mesh(top, name="StepLanding")
    L.mesh(m, solid=False, name="StepRails"); L.mark("steps top", ax - 1.2, ay, z)
    legs = []
    for (hx, hy), (lx, ly) in (((ax, ay), (bx, by)), ((cx, cy), (dx, dy))):
        for t in (0.04, 0.35, 0.65, 0.96):
            for s in (-1.14, 1.14): px, py = hx + (lx - hx) * t, hy + (ly - hy) * t - 0.1; legs.append(("wood_wet", (px, py, z + s), (px, min(land.floor(L, px, z + s, py - 1.5, 2.6), py) - 0.3, z + s), (0.12, 0.12)))
    L.bars("StepLegs", *legs)
    # Nothing scattered may lie where the flights begin and end
    for i, (x, y) in enumerate(((ax - 0.2, ay), (dx + 0.9, dy))):
        for s in (-0.7, 0.7): L.mark(f"steps end {i} {s}", x, y, z + s)


def service_stair(L):
    """The door in the foot of the cliff that Kettle's people came out of, laughing or crying, some of them both."""
    x, z = 91.5, -19.0; y = L.land.at(95.5, z); m = solids.Mesh()
    L.carve_box((x - 6, y, z - 1.25), (x + 4.5, y + 2.7, z + 1.25))
    for s in (-1, 1):
        m.span("concrete", (x - 6, y - 0.6, z + s * 1.25 - (0.5 if s < 0 else 0)), (x + 3.2, y + 2.9, z + s * 1.25 + (0.5 if s > 0 else 0)), bevel=0.04, grime=0.5)
    m.span("concrete", (x - 6, y + 2.7, z - 1.75), (x + 3.6, y + 3.3, z + 1.75), bevel=0.04, grime=0.5); m.span("concrete", (x - 6, y - 0.6, z - 1.3), (x + 3.4, y + 0.02, z + 1.3), bevel=0.02, grime=0.6)
    m.span("steel_dark", (x - 6.2, y, z - 1.3), (x - 5.6, y + 2.8, z + 1.3))
    L.mesh(m, name="ServiceStair")
    L.piece("door_leaf", x + 2.0, y + 0.02, z - 1.05, 78); L.light("caged", x + 3.72, y + 3.0, z + 1.3, -90, energy=1.6, reach=6)
    L.piece("sign_way_service_tunnel", x + 3.62, y + 3.0, z - 0.0, -90, collide=False)


def ways(L):
    """Two names, where somebody comes in from a path. They are the zones' own."""
    for text, x, z, yaw in (("STATION NINE", 57.6, 12.6, -90), ("RELIEF BORE 1", -43.6, 80.6, -80)):
        names.post(L, text, x, L.land.at(x, z), z, yaw, colour="wood")


def carve(L):
    "Holes in her: the bore under the crater, and the windpipe she sneezed you out of."
    cx, cz = land.CRATER; L.shaft(cx, cz, land.BORE, 27.0, 46.5, top_radius=land.BORE + 0.5, flesh=0.8, wet=0.8)
    L.tunnel([(91, 0.2, 57.5, 2.0), (84, 0.5, 58, 1.9), (78, 1.0, 59.5, 1.7), (73, 2.4, 57, 2.0)], radius=1.9, floor=1.1, stretch=1.0, wet=0.7, flesh=0.7)
    # The south beach ends in a cave the sea made, its mouth to the sunrise
    L.tunnel([(69, 0.2, 93.4, 1.9), (65, 0.6, 92.6, 2.1), (60.5, 0.8, 90, 2.7)], radius=2.0, floor=1.2, stretch=1.0, wet=0.8)


def build(L):
    carve(L); station(L); lighthouse(L); marks(L); settlement(L); ring(L); rig(L); cladding.build(L, 26.0); beach_steps(L); service_stair(L); ways(L)
