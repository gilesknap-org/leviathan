"""Who worked here: groups of things left behind, on top of the shared ones in tools/world/sets.py. Lines along the tunnels too.
A set has its back against +Z and faces -Z; on a cave floor every piece finds the rock by itself."""
import math

import numpy as np

import holds
import parts as P
import sets
import settle
from solids import Mesh, smooth_path

at = P.at


# ---- Sets ------------------------------------------------------------------------------------------
def tubs(s, full=2):
    """Tubs shunted off the running line. 5 x 2 m, along X."""
    s.piece("rail_straight", 0, 0, 90, loose=0, collide=False); s.piece("rail_buffer", 2.9, 0, 90, loose=0)
    s.piece("minecart_ore", 1.1, 0, 90, loose=0.05); s.piece("minecart_ore" if full > 1 else "mine_cart", -1.1, 0, 90, loose=0.05)
    s.heap(-0.4, -1.3, (), ("rock_b", "rock_b"), ("pebbles", "pebbles", "rock_b"), radius=0.8); s.piece("helmet", 1.9, -1.0); s.piece("toolbox", 2.3, 0.9, 40)


def drillers(s):
    """Pipe and hose for the next hole. 4.5 x 2.5 m, along X."""
    s.piece("drill_pipe_stack", 0, 0.3, 90, loose=0.1); s.piece("gas_bottles", 2.5, 0.2, 10); s.piece("cable_reel", -2.7, 0.1, 80)
    s.piece("cable_bundle", -1.6, -1.0, 0, loose=1); s.piece("toolbox", 1.2, -0.8, 160); s.piece("helmet", 0.5, -1.0, 40); s.piece("mug", 0.9, -0.7); s.piece("boots", -0.4, -0.95, 200, loose=1)
    s.decal("stain", 0.2, -0.9, (2.4, 1.6))


def welding(s):
    """A cut half made in a plate, and the man's tea beside it. 3 x 2 m."""
    s.piece("pallet", 0, 0, 8); s.piece("pipe_broken", -0.1, 0.0, 70, y=0.38); s.piece("pipe_straight", 0.3, 0.3, 85, y=0.38); s.piece("gas_bottles", 1.4, 0.4, -20); s.piece("cable_bundle", 0.9, -0.6, 0, loose=1)
    s.on("crate_wood_small", -1.3, 0.2, 20, ("mug", 0.1, 0), ("tin", -0.12, 0.05)); s.piece("toolbox", -0.9, -0.7, 110); s.piece("bottle", -1.5, -0.3); s.decal("scorch", 0, -0.8, (1.5, 1.3))
    s.piece("sandbags", 0.2, 1.1, 3)


def shift_end(s):
    """Where the shift hung up its things. 4.5 m, against a wall."""
    s.piece("locker", -1.5, 0.15, 0, loose=0.1); s.piece("locker_open", -0.2, 0.15, 0, loose=0.1); s.piece("bench", 0.2, -1.0, 4); s.piece("boots", -0.5, -0.75, 10); s.piece("boots", 0.1, -0.7, 170, loose=1); s.piece("boots", 0.9, -0.8, 20, loose=1)
    s.piece("helmet", 0.75, -1.0, 40, y=0.47, collide=False); s.piece("crate_wood_small", 1.4, 0.1, 10); s.piece("helmet", 1.4, 0.1, 100, y=0.45, collide=False); s.piece("bottle", 1.75, -0.4); s.piece("papers", -1.0, -0.9, 60); s.decal("stain", 0, -0.7, (2.6, 1.4))


def timbering(s):
    """Props cut and waiting, wedges, a saw bench. 5 x 2.5 m."""
    m = Mesh(); r = s.rng; ground_ = lambda x, z: (settle.ground(s.L, *s.to(x, z)) or s.pos[1]) - s.pos[1]; low = min(ground_(x, 0.35) for x in (-1.6, -0.45, 0.7))
    for row, n in enumerate((6, 5, 4, 2)):
        for k in range(n):
            y, z = low + 0.13 + row * 0.262, 0.35 + (k - (n - 1) / 2 - (0.5 if row == 3 else 0)) * 0.31; j = r.uniform(-0.12, 0.12)
            m.rod(["wood", "wood_dark", "wood_wet"][r.integers(3)], s.to(-1.9 + j, z, y), s.to(1.0 + j, z, y), 0.155, 10, grime=0.35)
    for _ in range(9):
        x, z = r.uniform(1.2, 2.8), r.uniform(-1.0, 0.9); a = r.uniform(0, 6.28); L = r.uniform(0.2, 0.5)
        m.beam("wood", s.to(x, z, ground_(x, z) + 0.03), s.to(x + L * math.cos(a), z + L * math.sin(a), ground_(x + L * math.cos(a), z + L * math.sin(a)) + 0.03), (0.1, 0.08), grime=0.2)
    s.L.mesh(m, solid=False, name="Timbering", far=50)
    c = Mesh(); c.box("steel", (2.9, 1.0, 1.7), s.to(-0.45, 0.35, 0.5), s.yaw, bevel=0.0); s.L.mesh(c, solid=True, name="Solid_Timbering", far=0.01)
    s.on("pallet", 2.2, 0.2, 80, ("toolbox", 0.2, 0.1), ("tin", -0.3, -0.2)); s.piece("crate_wood_small", 1.5, -1.0, 30, loose=1); s.piece("mug", -0.4, -0.85); s.piece("boots", 0.3, -0.9, 170, loose=1)


def wet_gear(s):
    """Waders and what is worn under them, drying in air that is never dry. 4 m."""
    s.piece("washing_line", 0, 0.1, 0, y=2.0, loose=0, collide=False)
    m = Mesh()
    for x in (-1.5, 1.5):
        q = s.to(x, 0.1, 0.3); m.beam("wood_wet", (q[0], holds.foot(s.L, *q), q[2]), s.to(x, 0.1, 2.1), (0.13, 0.13), grime=0.5)
    s.L.mesh(m, solid=False, name="LinePosts", far=50)
    s.piece("barrel_teal", -1.9, 0.4); s.piece("bench", 0.1, 0.65, 3); s.piece("boots", -0.7, 0.2, 170); s.piece("boots", 0.0, 0.25, 175, loose=0.6); s.piece("boots", 0.7, 0.2, 190); s.piece("crate_wood_small", 1.9, 0.5, 20); s.piece("bottle", 1.9, 0.5, y=0.45)


def exhibit(s):
    """A piece of the First People's Temple, roped off for visitors."""
    s.piece("rib_broken", 0, 0.2, 200, loose=0); m = Mesh(); pts = [s.to(x, z, 0.0) for x, z in ((-2.0, 0.6), (-1.7, -1.5), (0.2, -2.1), (1.9, -1.3), (2.1, 0.6))]; pts = [(x, y if (g := settle.ground(s.L, x, y, z, 1.4)) is None else g, z) for x, y, z in pts]
    for p in pts:
        m.lathe("brass", [(0.16, 0), (0.15, 0.04), (0.03, 0.07), (0.025, 0.95), (0.06, 1.0), (0, 1.05)], p, None, 14)
    c = Mesh(); s.L.mesh(m, solid=False, name="ExhibitPosts", far=50); s.L.mesh(c, solid=False, name="ExhibitCords", far=50)
    for a, b in zip(pts, pts[1:]):
        c.merge(P.cable(np.add(a, (0, 0.93, 0)), np.add(b, (0, 0.93, 0)), 0.22, 0.02, "cable_red"))
    s.light("spot", 0.8, -1.9, 3.0, 20, -52, energy=9, reach=6, angle=38, color="ffd8a0", shadow="off")


def evacuated(s):
    """They were told to bring one bag each and wait here. 4 x 2.5 m."""
    s.piece("bench", 0, 0.5, 4); s.piece("chair_fallen", 1.5, -0.2, 60, loose=1); s.on("crate_wood_small", -1.3, 0.3, 20, ("photo_frame", 0, 0, 150)); s.piece("crate_wood_small", -1.0, -0.5, 70, loose=1); s.piece("tarp_covered", -2.4, 0.5, 10)
    s.piece("boots", 0.5, 0.0, 200, loose=1); s.piece("boots", 1.9, 0.6, 80, loose=1); s.piece("book", 0.3, 0.5, 40, y=0.47, collide=False); s.piece("mug", -0.5, 0.5, 0, y=0.47, collide=False)
    for x, z in ((-0.4, -0.7), (0.4, -1.0), (1.1, -0.9), (0.0, -1.5)):
        s.piece("papers", x, z, s.rng.uniform(0, 360), loose=1)
    s.piece("helmet", 0.9, 0.5, 40, y=0.47, collide=False); s.piece("bottle", 1.0, 0.1, loose=1); s.piece("plate", -0.2, 0.0, loose=1); s.decal("stain", 0.2, -0.6, (2.2, 1.4))


def drill_crew(s):
    """A hole half drilled, and everything put down at once: beside a rig. 5 x 3 m."""
    s.piece("drill_pipe_stack", 0, 0.6, 90, loose=0.1); s.piece("drill_pipe", 1.9, -0.5, 0, y=0.12, tilt=(84, 0), collide=False); s.piece("toolbox", -0.9, -0.6, 200); s.piece("cable_bundle", 0.8, -1.0, 0, loose=1)
    s.on("crate_wood_small", -2.5, -0.2, 15, ("mug", 0.12, 0), ("mug", -0.12, 0.05)); s.piece("helmet", -1.7, -0.7, 60, loose=1); s.piece("helmet", 1.1, -0.6, 190, loose=1); s.piece("barrel_teal", 2.7, 0.7); s.piece("gas_bottles", -2.6, 0.9, 0); s.piece("papers", -0.2, -1.1)
    s.decal("stain", 0.6, -0.9, (2.6, 1.8)); s.decal("scorch", -1.6, -1.2, (1.0, 0.9))


def island(s):
    """What stands in the middle of a yard because nobody has moved it: cover on every side. 3.5 m across."""
    s.piece("crate_stack", -0.7, 0.2, 10); s.piece("barrel_group", 0.9, 0.3, 30); s.piece("cable_reel", 0.0, -1.1, 70); s.piece("sandbags", 0.1, 1.5, 6); s.piece("crate_wood_broken", -1.7, -0.6, 200)
    s.piece("cable_bundle", 1.3, -1.2, 0, loose=1); s.piece("toolbox", -0.9, -1.3, 60); s.piece("papers", 0.9, -1.8, loose=1); s.piece("helmet", 1.8, -0.4, loose=1); s.decal("stain", 0.4, -1.4, (3.2, 2.4)); s.decal("stain", -1.8, 1.0, (2.2, 2.0))


def helmets(s):
    """Four lamps still on four pegs' worth of floor, in a row. Somebody set them straight."""
    s.piece("bench", 0, 0.1, 0, loose=0)
    for i, x in enumerate((-0.85, -0.3, 0.3, 0.85)):
        s.piece("helmet", x, 0.1, 180 + (i - 1.5) * 3, y=0.47, loose=0, collide=False); s.piece("boots", x, -0.35, 180, loose=0.1)
    s.on("crate_wood_small", 1.6, 0.1, 0, ("lamp_desk", 0, 0, 150)); s.piece("photo_frame", -1.4, 0.1, 190); s.light("desk", 1.6, 0.1, 0.45, 150, energy=1.8)


def growth(s, big=True):
    """Where the red stuff has got a hold: thick in the corner, beads of amber towards the light."""
    s.piece("growth_large" if big else "growth_medium", 0, 0.4, 0, loose=1, collide=False); s.piece("growth_medium", -1.9, -0.4, 60, loose=1, collide=False); s.piece("growth_small", 1.5, -1.2, 0, loose=1, collide=False); s.piece("growth_small", -0.6, -1.7, 90, loose=1, collide=False)
    s.piece("egg_sacs", 1.6, 0.6, 0, loose=1, collide=False); s.piece("amber_cluster", 0.3, 0.6, 0, loose=1, collide=False); s.light("amber", 0.2, 0, 0.8, energy=1.3, reach=3.5)


def bank(s):
    """Shells and pale growth along the waterline."""
    s.heap(0, 0, ("shell_cluster_large", "rock_c"), ("fungus_tall", "fungus", "shell_cluster", "rock_a"), ("fungus", "shell_cluster", "pebbles", "fungus", "pebbles"), radius=1.5); s.light("bio", 0, 0, 0.8, energy=1.6, reach=4.5)


def nook(s):
    """A driller's five minutes: box, lamp, mug. 1.2 m."""
    s.on("crate_wood_small", 0, 0, 0, ("mug", 0.14, -0.05), ("tin", -0.12, 0.08)); s.piece(s.pick("toolbox", "boots", "helmet"), 0.7, -0.1, 0, loose=1); s.piece(s.pick("bottle", "papers", "helmet"), -0.6, -0.25, 0, loose=1); s.decal("stain", 0.2, -0.4, (1.1, 0.9))


def board(s, *posters):
    """Notices on two posts."""
    m = Mesh()
    for x in (-0.8, 0.8):
        m.beam("wood_dark", s.to(x, 0.05, -0.2), s.to(x, 0.05, 2.35), (0.1, 0.1), grime=0.4)
    s.L.mesh(m, solid=False, name="BoardPosts", far=60); s.piece("noticeboard", 0, 0, 0, y=1.65, loose=0, collide=False)


def trusses(L, x0, x1, zs, y, mat="wood_dark"):
    """Roof timbers from wall to wall: they bring a high roof down to where the light is."""
    m = Mesh()
    for z in zs:
        m.beam(mat, (x0, y, z), (x1, y, z), (0.24, 0.3), grime=0.5); m.beam(mat, (x0, y + 1.3, z), (x1, y + 1.3, z), (0.18, 0.2), grime=0.5); n = 6
        for i in range(n):
            a, b = x0 + (x1 - x0) * i / n, x0 + (x1 - x0) * (i + 1) / n; m.beam(mat, (a, y + 1.3 * (i % 2), z), (b, y + 1.3 * ((i + 1) % 2), z), (0.13, 0.13), grime=0.5)
    for x in (x0 + (x1 - x0) * 0.33, x0 + (x1 - x0) * 0.67):
        m.beam(mat, (x, y + 0.24, zs[0] - 1.5), (x, y + 0.24, zs[-1] + 1.5), (0.18, 0.18), grime=0.5)
    L.mesh(m, solid=False, name="Trusses", far=80)


# ---- Lines -----------------------------------------------------------------------------------------
def along(pts, every, first=None):
    """Points and headings at even steps along a tunnel."""
    p = smooth_path(np.array([q[:3] for q in pts], float), 0.5); d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for s in np.arange(every / 2 if first is None else first, d[-1], every):
        i = min(int(np.searchsorted(d, s)), len(p) - 1); a, b = p[max(i - 1, 0)], p[i]
        yield p[i], math.degrees(math.atan2(-(b[0] - a[0]), -(b[2] - a[2])))


def drive(L, pts, every=4.0, kinds=("mine_set_timber",), scale=1.0, first=None):
    """Sets of timber or steel holding a tunnel up."""
    for i, (p, yaw) in enumerate(along(pts, every, first)):
        L.piece(kinds[i % len(kinds)], *p, yaw, scale=scale); L.pieces[-1]["drop"] = True


def services(L, pts, side=1.5, high=2.1, pipe="paint_red", lamps=0, color="ffc890", r=0.07):
    """Air pipe and cables pinned along one wall, and lamps hung from them. side: metres to the left of the way the points run (minus: right)."""
    rows = [(p + side * np.array([-math.cos(math.radians(yaw)), 0, math.sin(math.radians(yaw))]), yaw) for p, yaw in along(pts, 2.2, 0.4)]
    line = [q + (0, high, 0) for q, _ in rows]
    if len(line) < 3:
        return
    m = P.pipe_run(line, r, pipe, 0.4, 2.5)
    for a, b in zip(line, line[1:]):
        for dy, mat in ((0.24, "rubber"), (0.32, "cable_yellow")):
            m.merge(P.cable(a + (0, dy, 0), b + (0, dy, 0), 0.10 + 0.05 * (dy > 0.3), 0.018, mat))
    out = [math.copysign(0.55, side) * np.array([-math.cos(math.radians(yaw)), 0, math.sin(math.radians(yaw))]) for _, yaw in rows]
    for a, o in zip(line, out):
        m.beam("steel_dark", a + (0, 0.36, 0), a - (0, 0.1, 0), (0.05, 0.05), grime=0.4); q = holds.reach(L, a + (0, 0.34, 0), [o + (0, 0.44, 0), o, (0, 1, 0)], 4.0); q = a + o + (0, 0.44, 0) if q is None else q; t = max(0.05, 0.055 * np.linalg.norm(q - a) - 0.02); m.beam("steel_dark", a + (0, 0.34, 0), q, (t, t), grime=0.4)
    L.mesh(m, solid=False, name="Services", far=60)
    for k in range(lamps):
        q = line[int((k + 0.5) * len(line) / lamps)]; L.light("caged", *(q - (0, 0.1, 0)), energy=2.6, reach=8, color=color, shadow="off")


# ---- Where they are --------------------------------------------------------------------------------
def rock(L):
    """Ground: where feet go, and what gathers at the walls."""
    L.path(at(-135, 29), at(-135, 24)); L.path((-24, 0, 19), (-13, 0, 25), (0, 0, 24.5), (12, 0, 24), (26, 0, 16.4), width=2.0); L.path((0, 0, 24.5), (-6, 0, 33), (-6, 0, 39.6)); L.path((-24, 0, 31), (-15, 0, 27), (-8, 0, 25))
    L.path((16, 0, 39), (10, 0, 31), (3, 0, 25)); L.path((22, 0, 37), (19, 0, 32), (12, 0, 25)); L.path((52, -2, 5), (62, -2, 3.4), (66, -1.6, 6)); L.path((57, -2, 2), (64, -2, -3.4), (72, -2, -2.6)); L.path((76, 1, 6), (79.5, 1, 0), (79.5, 1, -5))
    L.path((79.5, 4.5, -17), (72, 4.5, -20.5), (60, 4.5, -21.5), (51, 4.5, -19)); L.path((-61, 0, 36), (-70, 0, 34.4), (-76, 0, 36), (-72, 0, 47)); L.path((-61, 0, 48), (-66, 0, 48), (-68, 0, 48.6))
    for phi in range(0, 360, 30):
        L.path(at(phi, 12.6, P.FLOOR), at(phi + 30, 12.6, P.FLOOR), width=2.4)
    L.litter((-46, -1, -32), (-6, 15, 18), rocks=0.8, plants=0.2); L.litter((-28, -1, 9), (29, 4, 43), rocks=0.7, plants=0.1); L.litter((26, -3, -30), (92, 8, 20), rocks=0.9, plants=0.05); L.litter((-84, -1, 20), (-28, 7, 58), rocks=0.7, plants=0.15)
    L.litter((-24, -11, 40), (48, -7, 112), rocks=0.8, plants=0.8); L.litter((-20, -37, -28), (20, -34, 20), rocks=1.0)
    L.scatter("roots", 0.05, lo=(-84, -12, -34), hi=(92, 14, 112), up=(-1, -0.6), scale=(0.6, 1.3), cluster=0.7)


def build(L):
    arrival(L); yard(L); east(L); timber(L); sump(L); arena(L)


def ground(L, s, x, y, z, yaw=0.0, **k):
    L.set(s, x, y, z, yaw, ground=True, **k)


def arrival(L):
    q = at(-117, 24.4, 12); ground(L, exhibit, *q, -107); q = at(-150.5, 27.0, 12); ground(L, sets.stores, *q, -165); q = at(-143.5, 28.4, 12); ground(L, evacuated, *q, -150)
    path = [(-24, 12, -15), (-32, 10.4, -8), (-37, 8.0, -2.5), (-38, 6.4, 4)]
    drive(L, path, 5.2, ("mine_set_timber", "mine_set_timber", "mine_set_broken"), first=3.0); services(L, path, 1.55, 2.0)
    drive(L, [(-32.5, 1.9, 12.5), (-28.5, 0.6, 16), (-24, 0, 19)], 5.0, first=3.2, scale=1.15)
    ground(L, sets.fallen, -39.2, 4.4, 7.6, -100); ground(L, nook, -34.0, 1.3, 14.6, 20); L.piece("rope_ladder", -34.4, 6.6, 12.2, 20, collide=False)
    L.light("spot", -37.4, 7.4, 9.6, 40, -50, energy=6, reach=9, angle=50, color="a9c8e8", shadow="off")


def yard(L):
    ground(L, island, 3.2, 0, 32.4, 180, seed=7); ground(L, island, -19.6, 0, 30.4, 60, seed=9); ground(L, sets.tea_break, -12.2, 0, 32.6, 75); ground(L, drillers, 18.6, 0, 27.2, -80); ground(L, sets.half_done, 22.2, 0, 34.6, -100); ground(L, sets.stores, -27.6, 0, 22.8, -80, seed=3)
    ground(L, tubs, 25.6, 0, 24.4, -95); ground(L, welding, -20.0, 0, 39.0, 20); ground(L, shift_end, -26.0, 0, 37.4, -62); ground(L, timbering, 8.8, 0, 35.6, 190); ground(L, board, 9.6, 0, 27.0, 200)
    ground(L, evacuated, -18.6, 0, 20.4, 150); ground(L, sets.fallen, 28.0, 0, 14.0, -60); ground(L, sets.fallen, -26.4, 0, 12.6, 40, big="boulder")
    L.piece("noticeboard", -9.4, 1.75, 39.96, 0, collide=False); L.piece("poster_tidy_shaft", -3.68, 1.8, 39.979, 0, collide=False); L.piece("poster_pump_four", -11.2, 1.8, 39.979, 0, collide=False); L.piece("lamp_wall", -4.55, 3.25, 39.984, 0, collide=False)
    ground(L, lambda s: (s.piece("table_mess", 0, 0, 90), s.piece("bottle", 0.9, 0.9), s.piece("boots", -1.2, 0.5, 40)), -9.6, 0, 36.9, 0)
    for a, b in (((-12, 4.1, 39.6), (-15, 4.6, 32.4)), ((3.4, 4.5, 39.2), (15, 4.8, 30.4))):       # bulbs from the office to the pillars
        a, b = np.array(a), np.array(b); n = max(1, round(np.linalg.norm(b - a) / 4)); d = (b - a) / n; yaw = math.degrees(math.atan2(-d[2], d[0]))
        for i in range(n):
            L.piece("string_lights", *(a + d * i), yaw, scale=float(np.linalg.norm(d) / 4), collide=False)
    L.light("fill", 7, 3.4, 35.5, reach=8, energy=1.8, color="ffb868"); L.light("spot", 22.0, 3.6, 33.0, -160, -60, energy=9, reach=8, angle=52, color="ffd8a0", shadow="off")
    # Tully's office, lived in
    L.piece("plant_pots", -2.0, 0, 41.0, 180); L.piece("radio_transmitter", -5.9, 0, 47.0, 0); L.piece("noticeboard", -11.674, 1.9, 45.02, -90, collide=False); L.piece("toolbox", -4.0, 0, 47.1, 20); L.piece("vance_rug", -7.6, 0.005, 44.4, 0, collide=False); L.piece("crate_stack", -11.0, 0, 41.2, 90); L.piece("cable_bundle", -5.4, 0, 46.0, 0, collide=False)
    L.piece("string_lights", -11.4, 3.3, 47.3, 0, collide=False); L.piece("string_lights", -7.4, 3.3, 47.3, 0, collide=False); L.piece("photo_frame", -9.9, 0.79, 46.75, 170, collide=False); L.piece("toolbox", -7.0, 0, 40.9, 120)
    # The way to the switchyard
    way = [(22, 0, 37), (31, 0, 42), (37.4, 0, 47)]
    drive(L, way, 4.6, ("mine_set_timber",), scale=1.25, first=4.0); services(L, way, -1.9, 2.4, "paint_yellow", lamps=2)
    ground(L, nook, 33.6, 0, 46.4, 40); ground(L, timbering, 35.2, 0, 50.4, 0); ground(L, sets.tea_break, 36.0, 0, 43.4, 180, lamp=False)


def east(L):
    way = [(26, 0, 16), (36, 0, 15), (45, -1, 9), (52, -2, 5)]
    drive(L, way, 6.4, ("mine_set_steel",), scale=1.35, first=3.0); services(L, way, 2.0, 2.3)
    L.piece("sign_no_flame", 39.5, 1.7, 20.2, 90, collide=False); L.piece("crate_stack", 41.0, 0, 21.0, -90); L.piece("gas_bottles", 47.2, 0, 22.0, -90); L.piece("barrel_group", 43.6, 0, 23.0, 5); L.piece("ammo_box", 44.6, 0, 22.9, 10, collide=False); L.piece("ammo_box", 45.6, 0, 17.0, 170, collide=False); L.piece("noticeboard", 45.9, 1.8, 16.215, 180, collide=False); L.piece("cable_bundle", 43.0, 0, 20.4, 40, collide=False); L.piece("string_lights", 42, 3.3, 20, 0, collide=False)
    ground(L, sets.survey_camp, 54.0, -2, 7.4, 30); ground(L, drill_crew, 67.0, -2, 1.2, 200); ground(L, welding, 56.6, -2, -7.6, 160); ground(L, sets.fallen, 50.6, -2, -5.0, 60, big="boulder"); ground(L, growth, 73.2, -2, -8.0, -60); ground(L, growth, 62.6, -2, -10.0, 180, big=False); ground(L, tubs, 60.6, -2, 7.6, 5)
    L.piece("amber_tank", 73.2, -2, -4.6, -90); ground(L, island, 63.0, 4.5, -17.0, 20, seed=13); L.light("spot", 58.0, 4.6, -1.0, -120, -62, energy=11, reach=12, angle=54, color="ffd8a0", shadow="off"); L.light("fill", 66, 2.6, 0.0, reach=13, energy=3.0, color="9cc0e0"); L.light("fill", 66, 8.0, -19.5, reach=11, energy=1.6, color="9cc0e0")
    ground(L, sets.half_done, 84.4, 1, 1.0, -90); ground(L, shift_end, 84.4, 1, -5.4, -90); ground(L, sets.tea_break, 76.6, 1, -8.4, 80, lamp=False); L.piece("amber_tank", 76.0, 1, -15.0, 180)
    ground(L, sets.survey_camp, 75.4, 4.5, -23.0, 190); ground(L, drill_crew, 60.6, 4.5, -25.0, 180); ground(L, sets.fallen, 50.6, 4.5, -14.6, 60); ground(L, growth, 81.4, 4.5, -25.0, 200, big=False); ground(L, sets.tea_break, 56.4, 4.5, -13.9, 0, lamp=False)
    for x, yaw in ((67.4, 8), (68.9, -5)):
        L.piece("body_bag", x, 4.5, -25.2, yaw); L.pieces[-1]["drop"] = True
    L.piece("sign_stake_walls", 81.2, 4.5, -18.2, 40); L.piece("sign_stake_progress", 81.6, 4.5, -23.4, 130)
    out = [(50, 4.5, -19), (43, 6.0, -18), (34, 7.9, -12), (27, 9.7, -6)]
    drive(L, out, 5.6, ("mine_set_timber",), first=3.0); services(L, out, 1.4, 2.0); ground(L, nook, 40.8, 6.4, -18.4, 150)
    for a, b in (((52, 6.2, 3), (58, 6.0, 1.5)), ((58, 6.0, 1.5), (67.5, 6.2, -5.5)), ((67.5, 6.2, -5.5), (79, 7.6, -1.5)), ((57, 11.0, -19.5), (71.5, 11.0, -18.5)), ((50.4, 7.0, -14), (57, 11.0, -19.5))):
        L.cable(a, b, sag=0.7)


def timber(L):
    way = [(-24, 0, 31), (-31, 0, 34), (-38, 0, 36)]; services(L, way, 1.6, 2.0); drive(L, way, 6.0, first=3.0, scale=1.1); ground(L, evacuated, -32.6, 0, 36.1, 20)
    trusses(L, -81.5, -60.5, (27.5, 32.5, 41.0, 46.0), 7.7)
    ground(L, nook, -36.9, 0, 40.6, -90); ground(L, nook, -44.6, 0, 49.1, 0); ground(L, nook, -50.0, 0, 37.2, 0); ground(L, nook, -51.1, 0, 45.4, 90); ground(L, nook, -39.1, 0, 29.4, 90)
    ground(L, nook, -44.0, 5.4, 26.1, 0); ground(L, nook, -55.6, 5.4, 26.2, 0); ground(L, nook, -51.1, 5.4, 31.4, 90); ground(L, sets.resting, -38.2, 5.4, 34.0, 90)
    ground(L, timbering, -70.2, 0, 25.0, 180); ground(L, sets.tea_break, -72.0, 0, 34.4, 30); ground(L, sets.half_done, -79.6, 0, 37.6, 90); ground(L, shift_end, -80.2, 0, 42.0, 90); ground(L, tubs, -76.0, 0, 50.0, 0, full=1)
    ground(L, sets.stores, -62.4, 0, 32.0, -90, seed=5); ground(L, welding, -67.4, 0, 30.2, 200); ground(L, sets.fallen, -81.2, 0, 48.4, 60, big="boulder"); ground(L, board, -62.0, 0, 41.4, -90)
    for a, b in (((-66, 6.6, 33), (-78.4, 6.8, 33)), ((-66, 6.8, 40), (-78.4, 6.6, 42)), ((-66.4, 6.45, 37.1), (-71, 9.4, 37))):
        L.cable(a, b, sag=0.8)
    L.piece("washing_line", -78.3, 7.2, 33.6, 90, collide=False); L.piece("tarp_hanging", -66.6, 5.2, 28.6, 90, collide=False); L.piece("tarp_hanging", -73.4, 5.2, 26.2, 0, collide=False)
    out = [(-49, 6.0, 18), (-42, 6.6, 13.5), (-33, 6.6, 11), (-26, 5.9, 6)]; services(L, out, 1.45, 2.0, lamps=1)


def sump(L):
    way = [(17, -1.2, 45), (20, -8.6, 63), (20, -8.8, 69)]
    drive(L, way, 5.0, ("mine_set_steel", "mine_set_timber"), scale=1.25, first=1.5); services(L, way, 1.9, 2.2, "paint_green")
    ground(L, wet_gear, 15.6, -8.8, 69.4, -70); ground(L, bank, 24.6, -9.6, 71.4, 0); ground(L, sets.garden, 16.6, -8.8, 66.6, 0)
    # Something was laid out along the old culvert before it was a culvert
    run = [(0, -10.2, 77), (-7, -9.8, 66), (-9, -9.6, 52), (-6, -9.6, 36), (-3, -9.6, 24)]
    drive(L, run, 5.5, ("rib_arch_small",), scale=0.97, first=6.4); services(L, run[1:], 1.35, 1.9, "paint_green")
    for x, z in ((-10.2, 50), (-7.8, 43), (-7.4, 34)):
        ground(L, bank, x, -9.6, z, 90, seed=int(z))
    L.piece("rib_curved", 29.6, -10.2, 95.4, 40); L.piece("rib_broken", 41.4, -10.2, 87.2, -80); L.piece("rib_straight", 27.6, -10.2, 90.8, 0, tilt=(12, 8)); L.piece("rib_curved", -17.6, -10.2, 90.0, 120)
    ground(L, growth, 36.6, -9.6, 98.8, 0); ground(L, growth, -17.8, -10.2, 80.4, 90, big=False); ground(L, sets.fallen, 33.0, -10.2, 99.6, 0, big="boulder"); ground(L, sets.fallen, 2.4, -10.2, 80.4, 0); ground(L, sets.fallen, -2.6, -10.2, 93.8, 60); ground(L, sets.fallen, 34.8, -10.2, 73.4, 0)
    for x, z, yaw in ((6.4, 72.7, 0), (13.6, 101.0, 180), (33.4, 78.0, 90)):
        L.piece("sign_wet_floor", x, -7.9, z, yaw, collide=False)
    # Pump House
    L.set(sets.plant_wall, 14.6, -8.8, 91.35, 0); L.set(sets.half_done, 20.6, -8.8, 83.4, -30, lamp=False); L.set(sets.tea_break, 21.4, -8.8, 88.6, -90, lamp=False); L.piece("poster_pump_four", 8.143, -7.0, 83.65, -90, collide=False); L.piece("noticeboard", 14.95, -6.9, 80.327, 180, collide=False); L.piece("lamp_flood", 10.4, -8.8, 85.6, 60, collide=False); L.light("spot", 10.6, -7.0, 85.6, -100, -14, energy=14, reach=10, angle=46, color="d8f0dc", priority=2)
    L.light("spot", 19.0, -4.9, 82.4, 135, -26, energy=12, reach=11, angle=40, color="ffe2b8", shadow="off", priority=2)      # Pump Four has to be read at a glance
    L.piece("washing_line", 9.6, -6.6, 90.4, 60, collide=False); L.piece("crate_stack", 23.2, -8.8, 90.8, -90); L.piece("barrel_group", 9.6, -8.8, 86.6, 90)
    ground(L, sets.fallen, -8.6, -9.6, 19.6, 60); ground(L, nook, 1.2, -9.6, 22.6, 0); ground(L, sets.garden, -5.0, -9.6, 22.4, 0)


def closed(L, f):
    """Along the west wall, behind its crates and lockers, and the east wall one could creep in under the great rib, or fall in behind it
    from the boulder on the east, stand up and be held.
    Stones lie in front of it now, and what is behind them is solid. Nobody has room to stand there, so the fight loses nothing."""
    L.piece("rock_c", -16.25, f - 0.05, -7.0, 20, scale=1.15); L.piece("rubble_rock", -17.05, f - 0.05, -7.05, 200)
    # Between the rib and what stands before it: crates, lockers, the cable reel
    for name, x, z, yaw, scale in (("rubble_rock", -16.4, -5.75, 90, 1.0), ("rock_c", -16.85, -4.35, 100, 1.0), ("rock_a", -17.2, -3.1, 30, 1.1), ("rock_a", -17.25, 0.8, 200, 1.1), ("rock_a", 16.95, -2.5, 80, 1.15)):
        L.piece(name, x, f - 0.05, z, yaw, scale=scale)
    for phi, r, name, yaw, scale in ((-117.5, 18.1, "rubble_rock", 40, 1.0), (-122.5, 18.15, "rock_c", 130, 1.1), (-127.5, 18.15, "rubble_rock", 285, 0.95), (-132, 18.2, "rock_c", 15, 1.0),
            (117.5, 18.1, "rock_c", 75, 1.0), (122, 18.15, "rubble_rock", 170, 0.95), (126.5, 18.15, "rock_c", 220, 1.05), (136.5, 18.15, "rubble_rock", 20, 1.0), (141.5, 18.15, "rock_c", 310, 1.15), (146.5, 18.15, "rubble_rock", 100, 0.95), (151, 18.1, "rock_c", 60, 1.05)):
        x, _, z = at(phi, r); L.piece(name, x, f - 0.05, z, yaw, scale=scale)
    # As high as the rib, which comes down towards the south: lower, and whoever climbs over it from the boulder is held behind it
    for side, first, last in ((-1, -12.3, 1.5), (1, -16.0, 11.4)):
        for z in np.arange(first, last, 0.5):
            x = math.sqrt(17.65 ** 2 - min(abs(z), abs(z + 0.5)) ** 2); top = np.interp(z + 0.25, (-12.5, -10, -8, -6, -4, -2, 0, 2, 4, 6, 8, 10, 11.5), (2.73, 2.64, 2.55, 2.34, 2.2, 1.97, 1.77, 1.55, 1.4, 1.27, 1.1, 0.9, 0.8)) - 0.06
            L.colliders.append(((min(side * x, side * (x + 2.5)), f - 0.4, z), (max(side * x, side * (x + 2.5)), f + top, z + 0.5)))


def arena(L):
    f = P.FLOOR
    def put(s, phi, r, **k):
        q = at(phi, r, f); ground(L, s, *q, phi, **k)
    put(sets.half_done, 88, 16.4); put(sets.stores, 72, 16.6); put(drillers, 108, 16.0); put(shift_end, -90, 16.6); put(sets.stores, -108, 16.2); put(helmets, -74, 16.4); put(tubs, 16, 16.6); put(welding, -14, 16.6); put(sets.fallen, 130, 16.4, big="boulder"); put(sets.fallen, -132, 16.2, big="boulder"); put(sets.fallen, -40, 16.8)
    closed(L, f)
    ground(L, growth, 4.6, f, -21.6, 215); ground(L, growth, -4.8, f, -21.4, 150); L.piece("eggs_large", 0.4, f, -23.8, 180, collide=False); L.piece("infected_node", -4.6, f, -23.6, 150, scale=0.55)
    L.light("amber", 0, f + 1.4, -22.6, energy=4, reach=8)
