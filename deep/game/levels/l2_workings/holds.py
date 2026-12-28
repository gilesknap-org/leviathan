"""What keeps things out of the air (docs/FLOATING.md): rods, legs, brackets and stands that reach the rock wherever it was cut, for what the
mender cannot do. Nothing here has collision, so no way changes. build() before settle.everything, down() after it."""
import math

import numpy as np
from scipy import ndimage

import parts as P
import settle
import track
from solids import Mesh, fillet, look_basis, smooth_path

at = P.at
UP, DOWN = (0, 1, 0), (0, -1, 0)


# ---- Where the rock is -----------------------------------------------------------------------
def hit(L, p, d, far=6.0, step=0.15, rock=True):
    """How far it is from p along d to the rock (or to where it ends again), or None."""
    p, d = np.array(p, float), np.array(d, float); d /= np.linalg.norm(d); q = p + d * far
    lo = np.minimum(p, q) - step; n = np.ceil((np.maximum(p, q) + step - lo) / step).astype(int) + 1
    g, _ = L.sample(tuple(lo), tuple(int(v) for v in n), step)
    if g is None:
        return None
    t = np.arange(0, far, 0.03); k = np.nonzero(ndimage.map_coordinates(g, ((p + d * t[:, None] - lo) / step).T, order=1, mode="nearest") * (1 if rock else -1) > 0)[0]
    return float(t[k[0]]) if len(k) else None


def reach(L, p, dirs, far=6.0, into=0.15, shell=True):
    """The nearest rock in any of these directions: a point just inside it, or None."""
    found = [(h, d) for d in dirs if (h := hit(L, p, d, far)) is not None]
    if not found:
        return None
    h, d = min(found, key=lambda f: f[0]); u = np.array(d, float) / np.linalg.norm(d); thin = hit(L, np.array(p, float) + u * (h + 0.06), u, into, 0.1, False) if shell else None
    if thin is not None:                            # no further than the middle of a thin shell
        into = 0.06 + thin / 2
    return np.array(p, float) + np.array(d, float) / np.linalg.norm(d) * (h + into)


def outward(p):
    d = np.array(p, float) * (1, 0, 1); return d / np.linalg.norm(d)


def brace(L, drop=2.2):
    """Struts from a walkway back to the wall of the Bore, steeper where a cave has taken the wall away."""
    def f(p):
        o = outward(p); a = p - (0, 0.15, 0); r = math.hypot(p[0], p[2])
        if hit(L, a, DOWN, 0.6) == 0.0:             # the way itself is in the rock here
            return None
        for more in (0.0, 1.0, 2.0, 3.2):
            y = p[1] - drop - more; q = reach(L, a, [o * (P.bore_r(y) + 0.3 - r) + (0, y - a[1], 0)], 6.5, 0.3)
            if q is not None:
                return q
        q = reach(L, a, [o + (0, -1.2, 0), o + (0, 0.7, 0), o, UP, DOWN], 7.0, 0.3); return o * (P.bore_r(p[1] - drop) + 0.3) + (0, p[1] - drop, 0) if q is None else q
    return f


def grounded(L, pts, every=1.6):
    """The same way over the ground, where the ground really is."""
    p = smooth_path(pts, every); y = [settle.ground(L, *q, 1.6) for q in p]
    y = np.array([q[1] if g is None else g for q, g in zip(p, y)]); soft = np.convolve(np.pad(y, 1, mode="edge"), (0.25, 0.5, 0.25), "valid")
    return [(q[0], float(h), q[2]) for q, h in zip(p, soft)]


LINES = {}      # seed: the points a track was laid along; the rails are .12 above them


def bedded(L, pts, seed, every=0.8, half=0.56):
    """Track along pts that lies in the ground: it leans as the ground does, and no end of a sleeper (.072 under the line) is above it."""
    p = smooth_path(pts, every); t = np.gradient(p, axis=0); o = np.stack([-t[:, 2], 0 * t[:, 0], t[:, 0]], 1); o *= half / np.linalg.norm(o, axis=1, keepdims=True)
    rows = np.array([[settle.ground(L, *(q + s * v), 1.6) for s in (-1, 0, 1)] for q, v in zip(p, o)])
    soft = lambda a: np.convolve(np.pad(a, 2, mode="edge"), (0.1, 0.25, 0.3, 0.25, 0.1), "valid")
    lean = soft(np.clip((rows[:, 2] - rows[:, 0]) / (2 * half), -0.35, 0.35)); hold = np.minimum(rows[:, 0] + lean * half, rows[:, 2] - lean * half) + 0.055
    mid = rows[:, 1]
    y = np.maximum(np.minimum(np.maximum(soft(mid), mid - 0.04), hold), mid - 0.1); p[:, 1] = y         # even, but the rails never go under a hump
    print("track:", [(round(float(q[0]), 1), round(float(q[2]), 1), int(1000 * (h - r[1])), int(1000 * (h - g))) for q, r, h, g in zip(p, rows, y, hold) if h > g + 0.001])
    LINES[seed] = p; return track.line(p, bed=0.0, seed=seed, lean=lean)


def foot(L, x, y, z, reach_=2.5):
    """Where a post that stands at (x, z) has to end: a hand's breadth into the ground under y."""
    h = hit(L, (x, y, z), DOWN, reach_); return y - 0.2 if h is None else y - h - 0.12


# ---- Holds -----------------------------------------------------------------------------------
def stand(L, p, w=0.34, d=0.28, mat="steel_dark"):
    """A post with a plate on it, for something to be read or taken."""
    x, y, z = p; L.bars("Stand", (mat, (x, foot(L, x, y - 0.05, z), z), (x, y - 0.02, z), 0.03), (mat, (x - w / 2, y - 0.015, z), (x + w / 2, y - 0.015, z), (d, 0.02)))


def wire(L, *lines):
    """Wire rope: held at both its ends, however long it is."""
    L.bars("StayCords", *lines)


def jib(L, p, size=0.1):
    """A hook or lamp out in the Bore, on an arm from the wall with a wire stay to it."""
    p = np.array(p, float); o = outward(p); a = p + (0, 0.2, 0); q = reach(L, a, [o * (1, 0, 1) + (0, 0.05, 0), o + (0, 0.25, 0), o - (0, 0.25, 0)], 7.0, 0.25)
    size = max(size, 0.024 * np.linalg.norm(q - a)); L.bars("Jib", ("rust", a - o * 0.12, q, (size, size * 1.2)), ("steel_dark", a + (0, 0.15, 0), a - (0, 0.2, 0), 0.03))
    s = reach(L, a, [o + (0, 0.55, 0), o + (0, 0.4, 0)], 8.0, 0.25)
    if s is not None:
        wire(L, ("steel_dark", a, s, 0.022))


def hanger(L, p, far=5.0, r=0.022, mat="steel_dark"):
    """A wire from p up to the roof, or to the nearest wall if that is all there is."""
    q = reach(L, p, [UP], far, 0.35)
    if q is None:
        q = reach(L, p, [(1, 0.4, 0), (-1, 0.4, 0), (0, 0.4, 1), (0, 0.4, -1)], far, 0.35)
    if q is not None:
        wire(L, (mat, p, q, r))


def pipe_hangers(L, pts, r, bend=0.5, every=2.6, far=5.0):
    """Clamps along a pipe, each on a wire to whatever rock is nearest above or beside it."""
    p = np.array(fillet(pts, bend), float); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); m = Mesh(); lines = []
    for s in np.arange(every / 2, d[-1], every):
        i = min(int(np.searchsorted(d, s)), len(p) - 1); t = p[i] - p[i - 1]; t /= np.linalg.norm(t); side = np.cross(t, UP); q = p[i - 1] + t * (s - d[i - 1])
        if np.linalg.norm(side) < 0.2:
            side = np.array([1.0, 0, 0])
        if hit(L, q, UP, 0.3) == 0.0:               # the pipe is in the rock here
            continue
        e = reach(L, q, [UP, side + (0, 0.6, 0), -side + (0, 0.6, 0), side, -side], far, 0.35, False)
        if e is not None:
            u = (e - q) / np.linalg.norm(e - q); lines.append(("steel_dark", q + u * (r - 0.01), e, 0.022)); m.lathe("steel_dark", [(r * 0.98, -0.035), (r + 0.022, -0.035), (r + 0.022, 0.035), (r * 0.98, 0.035)], q, look_basis(t), 14)
    L.mesh(m, solid=False, name="PipeClamps", far=60); wire(L, *lines)


def bearers(L, name, tops, half):
    """Timbers across the back of an arch, under both edges of the boards that follow it, and a block down on to the bone."""
    bars = []
    for p in tops:
        o = outward(p); a = p - (0, 0.25, 0); bars += [("wood_dark", a - o * half, a + o * half, (0.14, 0.16)), ("wood_wet", a + o * 0.3 + (0, 0.02, 0), a + o * 0.3 - (0, 0.5, 0), (0.22, 0.22))]
    L.bars(name, *bars)


# ---- Where they are --------------------------------------------------------------------------
def build(L):
    bore(L); yard(L); east(L); timber(L); sump(L)


def bore(L):
    inward = lambda p, by=0.35: p * ((math.hypot(p[0], p[2]) - by) / math.hypot(p[0], p[2]), 1, (math.hypot(p[0], p[2]) - by) / math.hypot(p[0], p[2]))
    bearers(L, "BearersEast", [inward(P.rib_top(2, 1, p, 0.25)) for p in range(95, 33, -6)], 0.95)
    bearers(L, "BearersWest", [inward(P.rib_top(3, -1, p, 0.25)) for p in range(91, 33, -6)], 0.95)
    bearers(L, "BearersPerch", [P.rib_top(1, 1, p, 0.25) for p in range(69, 41, -6)], 1.0)
    # The bridge to the lift is a girder: a bottom chord from the rock to the gantry, tied to the deck all along
    zs = np.linspace(3.42, 20.4, 7); bars = []
    for x in (-1.18, 1.18):
        bars.append(("rust", (x, -1.2, zs[0] - 0.05), (x, -1.2, zs[-1]), (0.14, 0.16)))
        for i, z in enumerate(zs):
            bars.append(("rust", (x, -1.2, z), (x, -0.08, z), (0.1, 0.1)))
            if i:
                bars.append(("rust", (x, -1.2 if i % 2 else -0.12, zs[i - 1]), (x, -0.12 if i % 2 else -1.2, z), (0.07, 0.07)))
    bars += [("rust", (-1.18, -1.2, z), (1.18, -1.2, z), (0.08, 0.1)) for z in zs]
    L.bars("BridgeGirder", *bars)
    # Lamps on the gantry's legs, each on its bracket
    lamps = [(s * 3.3, y, 3.6 * s) for s in (-1, 1) for y in (2, 8, 14, -6, -12, 20, -18, -24, -30)]
    L.bars("LampBrackets", *[("steel_dark", (x, y + 0.012, z * 3.3 / 3.6), (x, y + 0.012, z * 3.73 / 3.6), (0.16, 0.03)) for x, y, z in lamps])
    for phi in (38, -142):
        jib(L, at(phi, 15.5, -29.4), 0.07)
    # Hooks
    L.bars("HookGantryRod", ("steel_dark", (0, 11.77, -3.3), (0, 12.05, -3.3), 0.03))
    for p in (at(47, 16.6, 13.0), P.rib_top(1, 1, 56, 1.4) * (0.86, 1, 0.86), at(180, 14.6, 3.6), at(-40, 16.4, 7.6), at(12, 14.4, -2.6), *(at(phi, 13.6, P.FLOOR + 8.6) for phi in (45, 135, -45, -135))):
        jib(L, p)
    for p in ((4.9, 31.2, 3.0), (24.0, 8.6, 32.6), (74.5, 9.6, -13), (-71, 9.2, 37)):
        hanger(L, np.add(p, (0, 0.16, 0)), 3.0, 0.03)
    h = at(-128, 14.4, 15.4); e = np.array((-12.0, 0, -7.87))              # over the edge of the balcony: on a gibbet from its corner
    L.bars("HookGibbet", ("rust", e + (0, 11.9, 0), e + (0, 15.75, 0), (0.12, 0.12)), ("rust", e + (0, 15.62, 0), h * (1, 0, 1) + (0, 15.62, 0) + (h - e) * (1, 0, 1) * 0.12, (0.1, 0.12)), ("rust", e + (0, 14.7, 0), e + (0, 15.6, 0) + (h - e) * (1, 0, 1) * 0.6, (0.06, 0.06)))
    # Survey perch: a board to stand things on, across the planks
    for p in (62, 50):
        a, b = P.rib_top(1, 1, p + 1.6, 0.25), P.rib_top(1, 1, p - 1.6, 0.25); L.bars("PerchBoard", ("wood", a, b, (0.36, 0.036)))
    c = P.rib_top(1, 1, 45, 0.27); L.bars("PerchBlocks", *[("wood_dark", c + (u, 0.02, v), c + (u, -0.4, v), (0.12, 0.12)) for u, v in ((0.5, 0), (-0.5, 0), (0, 0.5), (0, -0.5))])      # the boards slope, the crate on them does not
    stand(L, at(-126.5, 24.9, 12.95)); stand(L, at(24, 14.0, P.FLOOR + 1.1))
    # Timber bridge, slung from the roof of its tunnel
    p = smooth_path([(-44.4, 6.1, 14.6), (-42.2, 6.62, 13.55), (-38.5, 6.62, 12.6), (-33, 6.62, 11), (-28, 6.3, 7.6), (-25.6, 5.95, 5.8), (-21.6, 4.38, 2.1)], 0.9); t = np.gradient(p, axis=0) * (1, 0, 1); t /= np.linalg.norm(t, axis=1, keepdims=True)      # as in walkway()
    for q, d in list(zip(p, t))[2::3]:
        for s in (-1.05, 1.05):
            hanger(L, q + s * np.array([-d[2], 0, d[0]]) - (0, 0.1, 0), 6.5, 0.026)


def yard(L):
    L.bars("SpeakerMast", ("steel_dark", (-2.5, 3.7, 40.35), (-2.5, 5.75, 40.35), 0.045), ("steel_dark", (-2.5, 5.4, 40.35), (-2.5, 5.4, 38.89), 0.035), ("steel_dark", (-2.5, 4.6, 40.35), (-2.5, 5.38, 39.4), 0.02))
    L.bars("DoorLampArm", ("steel_dark", (-4.55, 3.25, 40.5), (-4.55, 3.25, 39.94), 0.035))
    a, b, c, d = np.array((-12, 4.1, 39.6)), np.array((-15, 4.6, 32.4)), np.array((3.4, 4.5, 39.2)), np.array((15, 4.8, 30.4)); ends = [("steel_dark", a - (0, 0, 0.02), a + (0.15, 0.02, 0.8), 0.018), ("steel_dark", b, (-14.6, 4.6, 31.2), 0.018), ("steel_dark", d, (15.5, 4.8, 29.6), 0.018), ("steel_dark", c, reach(L, c, [(0, 0.5, 1), (0, 1, 0)], 5.0), 0.018)]
    for u, v in ((a, b), (c, d)):                       # an insulator where one string of bulbs goes on into the next
        n = max(1, round(np.linalg.norm(v - u) / 4)); ends += [("ceramic", u + (v - u) * i / n - (0, 0.12, 0), u + (v - u) * i / n + (0, 0.05, 0), 0.03) for i in range(1, n)]
    L.bars("BulbTies", *ends)
    L.bars("LiftLampPost", ("paint_yellow", (1.45, 3.9, 21.17), (1.45, 4.4, 21.17), (0.1, 0.1)))
    # Bunting and the Kettle's sign, on two uprights of the hoist
    L.bars("BuntingTies", *[("paint_teal", (2.1 + s * 0.9, 3.25, 39.7 - 0.62), (2.1 + s * 0.9, 4.1, 39.7 - 0.62), (0.05, 0.06)) for s in (-1, 1)], ("steel_dark", (-0.2, 3.9, 39.58), (-0.2, 3.9, 40.4), 0.018), ("steel_dark", (6.4, 3.4, 40.18), reach(L, (6.4, 3.4, 40.2), [(0, 0.2, 1)], 4.0), 0.018))


def east(L):
    # The crate at the lip of the bench has its far corners on two props
    bars = []
    for x, z in ((75.02, 0.98), (75.3, 1.72)):
        g = settle.ground(L, 75.6, 1.0, 1.2, 0.9); bars += [("wood_dark", (x, foot(L, x, g, z, 4.0), z), (x, g + 0.01, z), (0.14, 0.14)), ("wood_dark", (x, g - 0.07, z), (x + 1.3, g - 0.07, z - 0.47), (0.12, 0.14))]
    L.bars("CrateProps", *bars)
    L.bars("SwitchPost", ("steel_dark", (75.43, foot(L, 75.43, 2.1, -0.4), -0.4), (75.43, 2.2, -0.4), (0.09, 0.09)))
    stand(L, (82.6, 5.4, -23.2))
    pipe_hangers(L, [(50.4, 1.2, 10.2), (50.4, 1.2, -9.4), (50.4, 6.4, -12.4), (50.4, 6.4, -25), (81.3, 6.4, -26.3)], 0.13)
    hanger(L, (79, 7.55, -1.5), 4.0)


def timber(L):
    # Tarps: one from the roof timbers, one on the edge of the deck behind it
    L.bars("TarpCords", *[("rubber", (-66.6, 5.21, z), (-67.4, 7.92, z), 0.012) for z in (27.56, 29.64)])
    L.bars("TarpHooks", *[("steel_dark", (x, 5.2, 26.22), (x, 5.33, 25.9), 0.014) for x in (-74.4, -73.4, -72.4)])


def sump(L):
    # The tank's grating goes into the rock at both ends
    bars = []
    for k in (0.05, 0.36, 0.68, 0.98):
        for z, d in ((79.6, -1), (85.6, 1)):
            p = (-3.4, -10.3 + 4.2 * k, z); q = reach(L, p, [(0, 0, d), (-1, 0, 0), (1, 0, 0)], 4.0)
            if q is not None:
                bars.append(("rust", p, q, (0.06, 0.1)))
    L.bars("TankAnchors", *bars)
    pipe_hangers(L, [(16, -5.6, 73.2), (6, -7.4, 73.6), (-0.6, -7.8, 77), (-2.6, -7.8, 91.9)], 0.22, 0.9)
    # Pump Four's name hangs from the flange of the casing; the service tag stands beside it
    bars = []
    for s in (-0.7, 0.7):
        x, z = 15.42 + s * math.cos(math.radians(30)), 85.2 + s * math.sin(math.radians(30)); a = np.array((x - 14.4, 0, z - 87.0)); a = a / np.linalg.norm(a) * 1.86; bars.append(("steel_dark", (x, -7.64, z), (14.4 + a[0], -7.05, 87.0 + a[2]), 0.016))
    L.bars("PumpSignRods", *bars); stand(L, (17.6, -8.0, 84.6))


# ---- Set down --------------------------------------------------------------------------------
def move(L, name, near, by):
    """One thing in a group of things that had its weight in the rock or over an edge."""
    p = min((p for p in L.pieces if p["name"] == name), key=lambda p: math.dist((p["pos"][0], p["pos"][2]), near)); assert math.dist((p["pos"][0], p["pos"][2]), near) < 0.6, (name, near)
    x, y, z = p["pos"]; p["pos"] = (x + by[0], y, z + by[1])
    if not p.get("ride"):
        p["drop"] = True
    return p


def down(L):
    for name, near, by in (("crate_wood_small", (-25.4, 38.7), (0.75, -0.1)), ("boots", (-25.2, 37.2), (0.6, 0)), ("tarp_covered", (-27.4, 24.2), (0.6, -0.6)), ("tin", (-11.9, -23.1), (-0.8, -0.4)),
            ("boots", (-81.0, 41.1), (0.6, 0)), ("papers", (-81.2, 43.0), (0.7, 0)), ("rock_a", (49.6, -5.8), (0.6, 0)), ("fungus_tall", (17.2, 65.8), (0.6, 0.3)), ("rock_b", (3.5, 80.6), (-0.8, -0.4))):
        move(L, name, near, by)
    heap = move(L, "rubble_rock", (-38.27, 8.43), (0, 0)); heap["pos"] = (heap["pos"][0], 2.65, heap["pos"][2]); heap["drop"] = False          # part of the slope, not on a ledge of air
    stone = move(L, "rubble_rock", (15.39, -9.62), (0, 0)); stone["pos"] = (stone["pos"][0], P.FLOOR, stone["pos"][2]); stone["drop"] = False          # not up on the lip of the wall, over the mushrooms
    cable = move(L, "cable_bundle", (-3.0, 15.86), (0, 0)); cable["pos"] = (-3.2, P.FLOOR - 0.01, 14.33); cable["drop"] = False          # clear of the container, where the ground is flat
    few = move(L, "pebbles", (-38.18, 8.0), (0, 0)); few["pos"] = (few["pos"][0], 3.6, few["pos"][2])
    crate = move(L, "crate_wood_small", (15.8, 71.3), (0, -0.9)); bottle = min((p for p in L.pieces if p["name"] == "bottle"), key=lambda p: math.dist(p["pos"], (15.8, -8.4, 71.3))); bottle["ride"] = crate; move(L, "bottle", (15.8, 71.3), (0, -0.9))
    node = {n.get("name"): n for n in L.nodes}; node["Pickup_amber_88"]["pos"] = (-3.6, 27.98, 0.0); x, _, z = node["Pickup_rivets_8"]["pos"]; node["Pickup_rivets_8"]["pos"] = (x, settle.ground(L, x, 1.8, z) + 0.01, z)
    crate = min((p for p in L.pieces if p["name"] == "crate_steel"), key=lambda p: math.dist(p["pos"], (-7.6, -9.7, 58)))["pos"]; node["LogDunmore02"]["pos"] = (-7.85, crate[1] + 0.83, 58.0)
