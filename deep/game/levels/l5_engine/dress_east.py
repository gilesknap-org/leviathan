"""Things on the steel side: working machinery, cables, tools, and the people who left them. Fights keep clear floor in the middle; everything stands at an edge."""
import math

import numpy as np

import crew
import heart as H
import parts as P
import sets
from parts import at
from solids import Mesh, smooth_path
from steel import E60, S60, rig
from walls import arch, end, hang

POSTERS = ("poster_deeper_together", "poster_family", "poster_pump_four", "poster_red_amber", "poster_report", "poster_tidy_shaft", "poster_warm_walls")


def p3(p): return tuple(float(v) for v in p)


def build(L):
    balcony(L); gallery(L); mud_house(L); yard(L); lost(L); control(L); separator(L); vein(L); crown(L); drill(L); ring(L); runs(L)


def balcony(L):
    L.piece("crate_wood", 3.5, 24.12, 46.4, 12); L.set(crew.lookout_post, 1.5, 24.13, 45.2, 0); L.set(sets.survey_camp, -6.4, 24, 50.6, 70, ground=True, lamp=False); L.set(sets.fallen, 6.6, 24, 55.4, 30, ground=True); L.set(crew.mending, -6.8, 24, 44.6, -60, ground=True)
    L.piece("survey_post", -2.9, 24.12, 42.2, 0); L.piece("survey_post", 6.4, 24.0, 48.2, 30, tilt=(8, 4)); L.pieces[-1]["drop"] = True; L.litter((-11, 23, 38), (11, 30, 61)); L.path((0, 24, 57), (0, 24, 51), (0, 24, 45)); L.path((0, 24, 50.5), (7, 24, 50)); L.path((0, 24, 50.5), (-7, 24, 50))
    for x, yaw in ((-8, 90), (8, -90)): L.decal("tally_many", x, 26, 50, (1.6, 1.6), facing="w" if x < 0 else "e", depth=3.0)


def gallery(L):
    L.piece("toolbox", 14.0, 23.9, 39.5, 40); L.piece("cable_bundle", 15.9, 23.9, 40.0, 10); L.piece("crate_steel", 22.1, 21, 31.0, 20); L.piece("helmet", 22.1, 21.83, 31.0, 200, collide=False); L.piece("gas_bottles", 19.6, 21, 31.0, 160); L.piece("crate_wood_small", 21.0, 21, 34.3, 30); L.piece("mug", 21.0, 21.46, 34.3, 0, collide=False)
    L.piece("cable_reel", 27.4, 18, 35.2, 10); L.piece("boots", 27.7, 18, 32.8, 80)
    for phi, y in ((17, 26.2), (24, 25.8), (30, 23.6), (34, 21.6)): hang(L, "cable_clamp", at(phi, 41.0, y), at(phi, 1), sink=0.03)
    for phi, y in ((21, 27.4), (33, 23.0)): hang(L, POSTERS[int(phi) % 7], at(phi, 40.5, y), at(phi, 1), sink=-0.04)


def mud_house(L):
    L.set(crew.quarters, 31.6, 18, 38.9, 0); L.set(sets.tea_break, 36.2, 18, 36.4, 25); L.set(sets.watch, 38.9, 18, 38.4, 90); L.piece("stove", 29.1, 17.996, 36.0, -90, scale=(1, 0.87, 1)); L.piece("bunk", 38.9, 18, 30.0, 0); L.piece("locker", 31.4, 18, 28.75, 180); L.piece("locker_open", 36.8, 18, 28.75, 180); L.piece("bench", 33.6, 18, 31.0, 90)
    for x, z in ((34.0, 32.4), (35.2, 31.2)): L.piece("boots", x, 18, z, 100)
    L.piece("noticeboard", 39.72, 19.7, 32.4, 90, collide=False); L.piece("clock", 33.8, 20.5, 39.7, 0, collide=False)
    for i, (x, y, z, yaw) in enumerate(((28.28, 19.8, 38.4, -90), (35.4, 19.8, 39.72, 0), (39.72, 19.8, 35.8, 90))): L.piece(POSTERS[i * 2], x, y, z, yaw, collide=False)
    L.decal("stain", 34, 18.05, 33, (3, 3)); L.decal("claw", 28.2, 19.2, 32.4, (1.4, 1.6), facing="w"); L.decal("blood_hand", 34.9, 19.3, 28.3, (0.5, 0.5), facing="n")


def yard(L):
    L.set(crew.spares, 41.5, 17, 4.6, 90); L.set(crew.mud_pump, 41.0, 17, 10.0, 90); L.set(sets.stores, 41.4, 17, 15.6, 90); L.set(sets.half_done, 40.6, 17, 20.6, 90)
    L.piece("drill_pipe_stack", 31.4, 17, 9.6, 0); L.piece("drill_pipe_stack", 31.3, 17, 3.2, 0); L.piece("drill_pipe_stack", 31.3, 17.70, 3.2, 0); L.piece("barrel_group", 41.4, 17, 25.3, 20); L.piece("cable_reel", 31.4, 17, 25.6, 80); L.piece("flood_mast", 41.9, 17, 1.4, 60, collide=True)
    L.piece("sandbags", 33.0, 17, 19.6, 0); L.piece("sandbags", 38.9, 17, 6.6, 90); L.piece("tarp_covered", 31.6, 17, 21.6, 90)
    for x, z, s in ((38.6, 10.4, 2.2), (39.0, 15.6, 2.6), (32.6, 14.8, 2.0)): L.decal("stain", x, 17.05, z, (s, s))
    L.decal("blood_drag", 33.4, 17.05, 22.6, (1.0, 2.4)); L.decal("blood_splat", 32.2, 17.05, 17.2, (1.4, 1.4)); L.effect("steam", 41.3, 19.4, 10, size=(0.5, 2, 0.5), amount=10); L.effect("drip", 36, 24, 14, size=(6, 1, 10))


def _lost(s):
    """Twelve left boots, forty-one hats, and one very good hat on its own cushion."""
    for i in range(6): s.piece("boots", -1.5 + i * 0.42, 0.1, 180, loose=0.25)
    for i in range(6): s.piece("boots", -1.4 + i * 0.44, -0.4, 175, loose=0.4)
    s.piece("shelf", 1.9, 0.2, 0, loose=0)
    for i in range(3): s.piece("helmet", 1.3 + i * 0.55, 0.16, 160, y=2.1)
    for x, z, n in ((-1.0, -1.2, 5), (-1.5, -0.9, 3), (-0.6, -0.95, 2)):          # stacked like bowls
        for i in range(n): s.piece("helmet", x, z, 160 + 25 * i, y=0.085 * i + (0.06 if i else 0), loose=0.1, tilt=(4, 3), collide=True)
    s.on("crate_wood_small", 0.6, -1.3, 10, ("helmet", 0, 0, 180)); s.light("spot", 0.6, -1.3, 1.9, 0, -90, energy=3, reach=3, angle=28, color="ffd9a0", shadow="off"); s.piece("book", 0.0, -0.9); s.piece("chair", -0.6, -1.4, 150)


def lost(L):
    L.set(_lost, 49.4, 18, 32.2, 0, ground=True); L.litter((44, 17, 25), (54, 22, 35), amount=0.5)


def control(L):
    L.set(crew.spares, 39.3, 20, -5.9, 90); L.set(crew.cutting, 33.0, 20, -9.4, -90); L.set(crew.winch, 33.4, 20, -15.0, -90); L.set(sets.tea_break, 37.2, 20, -20.2, 190); L.piece("speaker", 39.8, 22.6, -11.9, 90, collide=False); L.piece("cabinet", 39.5, 20, -12.2, 90); L.piece("bench", 39.3, 20, -15.9, 90)
    for i, z in enumerate((-12.6, -15.9)): L.piece(POSTERS[i + 3], 39.78, 21.7, z, 90, collide=False)
    # the room
    for x, z, yaw, n in ((41.4, -14.0, -90, "console"), (41.5, -17.4, -90, "monitor_bank"), (43.2, -14.4, 80, "chair"), (51.2, -9.6, 90, "locker_open"), (48.6, -8.75, 0, "vending"), (46.8, -14.0, 20, "table_mess"), (50.9, -13.2, 90, "shelf"), (43.0, -8.7, 0, "cabinet"), (42.3, -19.2, 180, "plant_pots")): L.piece(n, x, 20, z, yaw)
    L.set(sets.watch, 44.4, 20, -19.1, 180); L.piece("noticeboard", 49.4, 21.6, -19.72, 180, collide=False); L.piece("clock", 46.6, 23.0, -8.28, 0, collide=False); L.piece("medicine_cabinet", 51.72, 21.6, -15.0, 90, collide=False); L.piece("poster_family", 51.72, 21.8, -11.6, 90, collide=False); L.decal("chalk_count", 40.25, 21.6, -11.9, (1.6, 1.0), facing="w")
    for i, phi in enumerate((138.7, 152.4)): L.piece(("gas_bottle", "toolbox")[i], *p3(at(phi + 0.7, 38.2, (14.65, 9.3)[i])), 30); L.piece(("helmet", "mug")[i], *p3(at(phi - 0.6, 38.4, (14.65, 9.3)[i])), 120, collide=False)


def separator(L):
    L.piece("crate_stack", 16.9, 4.06, -39.2, 180); L.piece("cable_reel", 9.4, 4.06, -39.1, 90); L.piece("barrel_teal", 11.0, 4.06, -39.3, 0)
    L.set(sets.stores, 5.2, 4, -45.2, -90) ; L.set(sets.half_done, 26.2, 4, -45.0, 90, lamp=False); L.set(sets.plant_wall, 9.6, 4, -63.0, 180); L.set(crew.mud_pump, 16.4, 4, -62.6, 180); L.set(crew.cutting, 24.6, 4, -62.3, 180); L.piece("workbench", 22.4, 4, -40.9, 0); L.piece("toolbox", 26.4, 8, -61.0, -90); L.piece("chair", 25.4, 8, -62.9, 160); L.piece("mug", 25.0, 8, -63.1, 0, collide=False)
    for x in (9.0, 18.4): L.piece(POSTERS[int(x) % 7], x, 6.0, -40.28, 0, collide=False)
    L.decal("blood_drag", 16.0, 4.06, -48.6, (1.2, 2.8), facing="down"); L.decal("blood_splat", 16, 4.07, -51, (2.6, 2.4)); L.decal("stain", 9.5, 4.05, -47, (3, 3)); L.decal("stain", 22, 4.05, -45.5, (3, 2)); L.effect("drip", 16, 11, -46, size=(8, 1, 5)); L.effect("steam", 24, 11.0, -53, size=(1, 1.5, 1), amount=10)


def vein(L):
    """The way up to the crown: Halden's pipe and cables, bolted into her, and her own rings holding the roof."""
    q = [(46, 20, -22), (46.2, 22, -28), (40.5, 27, -36.5), (30.5, 33, -41.5), (22.5, 37.8, -42.6)]
    for a, b in zip(q, q[1:]):
        a, b = np.array(a, float), np.array(b, float); n = max(2, int(np.linalg.norm(b - a) / 2.6)); f = (b - a) / np.linalg.norm(b - a); side = np.cross(f, (0, 1, 0)); side /= np.linalg.norm(side)
        for i in range(n):
            p = a + (b - a) * (i + 0.5) / n; hang(L, "cable_clamp", p + (0, 1.7, 0), side, sink=0.02, far=4)
            if i % 2 == 0: hang(L, "vessel_gill", p + (0, 1.5, 0), -side, sink=0.05, far=4, scale=0.8)
            if i % 3 == 1: hang(L, "hanging_sac_infected" if a[1] < 30 else "hanging_sac", p + (0, 1.5, 0), (0, 1, 0), sink=0.1, far=5, face=(0.01, 0, -1), scale=0.7)
        m = (a + b) / 2; arch(L, m, f, 0.92)
    L.set(crew.mending, 34.4, 31.4, -47.6, 200, ground=True); L.set(crew.tapping, 31.6, 31.4, -47.6, 170, ground=True); L.litter((14, 19, -50), (50, 42, -20), amount=0.6)


def crown(L):
    L.set(crew.winch, -5.4, 40, -2.2, -90); L.set(crew.spares, 9.2, 40, -8.2, 105); L.set(sets.tea_break, -4.2, 40, -8.8, 150); L.piece("barrel_teal", 9.2, 40, 1.6, 0); L.piece("gas_bottles", 9.6, 40, -1.2, 80); L.piece("cable_bundle", 6.2, 40, 6.6, 20); L.piece("cable_reel", -2.2, 40, 7.0, 10); L.piece("toolbox", 1.6, 40, 7.0, 170); L.decal("stain", -3.6, 40.05, -1, (2.4, 2)); L.decal("blood_pool", 6.4, 40.05, -8.6, (1.6, 1.4))
    L.piece("lamp_flood", 9.0, 40, 7.0, 220); L.piece("lamp_flood", -5.6, 40, 5.2, 130); L.piece("rope_ladder", 11.0, 40, -5.6, 75, collide=False)
    # Worked on for months: bolted plates over the worn places, a striped ring round the well, hoses and cable run where they were wanted
    m, falls = Mesh(), Mesh(); rng = np.random.default_rng(31)
    for i in range(28):
        a = i * 2 * math.pi / 28; b = a + math.pi / 28; u = lambda t, r: np.array([1.3 + r * math.cos(t), 40.012, -3 + r * math.sin(t)])
        m.beam("paint_yellow" if i % 2 else "steel_dark", u(a, 4.72), u(b + 0.11, 4.72), (0.34, 0.012), wear=0.7, grime=0.5)
    for x, z, yaw, w, d in ((8.0, -9.6, 8, 2.2, 1.4), (7.6, 2.4, 96, 1.8, 1.2), (-4.6, 1.8, 84, 2.0, 1.2), (3.2, 6.6, 3, 2.4, 1.2), (-3.0, -10.4, -6, 1.9, 1.3), (8.8, -4.4, 88, 1.6, 1.2)):
        m.box("floor_plate" if (x + z) > 4 else "rust", (w, 0.022, d), (x, 40.012, z), yaw, bevel=0.006, wear=0.8, grime=0.6)
        for sx in (-1, 1):
            for sz in (-1, 1): c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); q = (sx * (w / 2 - 0.1), sz * (d / 2 - 0.1)); m.lathe("steel", [(0.0, 0.02), (0.028, 0.02), (0.034, 0.0)], (x + q[0] * c + q[1] * s, 40.022, z - q[0] * s + q[1] * c), None, 6)
    for mat, r, pts in (("rubber", 0.05, [(-5.4, -3.2), (-4.4, -6.4), (-1.6, -9.2), (3.0, -9.0), (6.8, -7.0), (8.6, -7.6)]), ("rubber", 0.05, [(-5.2, -3.0), (-4.1, -6.6), (-1.4, -9.5), (3.4, -9.3), (6.4, -6.4), (6.0, -3.6), (5.5, -2.6)]), ("cable_yellow", 0.022, [(9.0, 6.8), (7.4, 5.6), (3.6, 5.4), (0.2, 4.6), (-3.6, 4.6), (-5.2, 5.0)]), ("cable_red", 0.022, [(-2.4, 6.8), (-1.2, 5.6), (2.0, 5.9), (5.8, 5.0), (7.0, 4.4)]), ("cable_red", 0.022, [(9.2, 1.4), (7.9, -0.6), (7.6, -3.4), (8.3, -6.0), (9.0, -7.9)])):
        m.tube(mat, smooth_path([np.array((x + rng.uniform(-.15, .15), 40.0 + r + 0.012, z + rng.uniform(-.15, .15))) for x, z in pts], 0.25), r, 7, grime=0.4)
    # Chain falls and work lamps slung from the deck stays
    for x, z, h in ((6.6, -7.2, 1.9), (-3.4, 3.0, 2.3), (6.9, 3.6, 2.1)):
        falls.rod("steel", (x, 40.14 + h, z), end((x, 40 + h, z), (x * 0.1, 14 - h, z * 0.1), 15, 0.1, 30), 0.014, 5); m.box("paint_orange", (0.2, 0.34, 0.2), (x, 40 + h, z), 20, bevel=0.03, wear=0.7); m.tube("steel", [(x, 39.85 + h, z), (x + 0.05, 39.72 + h, z), (x + 0.02, 39.62 + h, z), (x - 0.05, 39.64 + h, z)], 0.02, 6)
    L.mesh(m, solid=False, name="CrownWork", far=60); L.mesh(falls, solid=False, name="FallCords", far=60)
    for x, z, s in ((6.8, 1.0, 2.0), (-4.0, -5.6, 1.6), (4.0, -10.6, 2.2), (0.6, 6.4, 1.4)): L.decal("stain", x, 40.05, z, (s, s * 0.8))


def drill(L):
    """The place they did it. Cover for the last phase: pipe on both sides, low enough to stand on."""
    for r, l, y, yaw, n in ((21.4, 6.3, 0, 60, "drill_pipe_stack"), (20.6, -6.5, 0, 60, "drill_pipe_stack"), (26.6, 7.0, 0, 150, "crate_steel"), (27.6, -6.6, 0, 60, "cable_reel"), (16.0, 7.1, 0, 60, "crate_wood_small"), (24.6, -7.2, 0, 60, "barrel_teal"), (25.3, -7.3, 0, 60, "barrel"), (28.2, 6.4, 0, 60, "gas_bottles"), (16.4, -7.0, 0, 200, "toolbox"), (14.4, -5.4, 0, 60, "crate_wood_small")): L.piece(n, *p3(rig(r, l, 17.0 + y)), yaw)
    L.piece("helmet", *p3(rig(26.6, 7.0, 17.83)), 40, collide=False); L.piece("papers", *p3(rig(26.8, 6.6, 17.83)), 80, collide=False); L.decal("stain", *p3(rig(17.4, 0, 17.05)), (4.5, 4.5)); L.decal("blood_pool", *p3(rig(15.2, 1.5, 17.05)), (2.2, 2.0)); L.decal("blood_drag", *p3(rig(25.4, -1.5, 17.05)), (1.2, 3.0)); L.decal("scorch", *p3(rig(23.6, 3.8, 17.05)), (2, 2))
    m = Mesh()                  # hoses and cables from the frame, hanging into the well and away under the deck
    for k in range(7):
        a = 0.4 + k * 0.92; u = np.array([math.cos(a), 0, math.sin(a)]); t = np.array([-u[2], 0, u[0]]) * (1 if k % 2 else -1); s = rig(21, 0, 17.05) + u * 3.0; out = 1.1 + 0.7 * ((k * 5) % 3); drop = -2.6 - 1.5 * abs(math.sin(k * 2.2))
        way = smooth_path([s + u * (out + 0.5) + t * 2.4, s + u * out + t * 1.3, s + u * 0.55 + t * 0.2 + (0, 0.02, 0), s + (0, 0.13, 0), s - u * 0.22 + (0, -0.35, 0), s - u * 0.34 + (0, drop * 0.7, 0), s - u * 0.1 + t * 0.3 + (0, drop, 0), s + u * 0.3 + t * 0.6 + (0, drop * 0.6, 0), s + u * 0.8 + t * 0.7 + (0, -0.31, 0)], 0.25); low = int(np.argmin(way[:, 1])); rim = int(np.argmin(np.linalg.norm(way - s - (0, 0.13, 0), axis=1)))
        for j, part in enumerate((way[:rim + 1], way[rim:low + 1], way[low:])): m.tube("rubber" if k % 3 else "cable_red", part + (0, 0.004 * (j % 2), 0), 0.032 + 0.018 * (k % 2), 7)          # three lengths, each held at both ends
    up = np.array((0, 1, 0)) - H.AXIS * H.AXIS[1]; up /= np.linalg.norm(up)          # the upper outside chord of the boom's guides
    for l, z in ((-7.2, 0.2), (7.2, -0.2)):
        m.tube("rubber", smooth_path([rig(33.4, l * 0.72, 30.02), rig(29, l * 0.86, 24.5), rig(25, l * 0.96, 19.5), rig(24.8, l * 0.95, 17.3), rig(24.0, l * 0.88, 17.05), rig(22.6, l * 0.8, 17.05)], 0.5), 0.05, 7); s = -1 if l < 0 else 1; m.tube("cable_yellow", smooth_path([rig(33.4, l * 0.62, 30.02), rig(27, l * 0.72, 22.6), rig(20.5, l * 0.55, 20.6), H.WOUND + H.AXIS * 6 + S60 * (1.9 + 0.375) * s - (0, 0.4, 0) + up * 0.375], 0.6), 0.03, 6)
    L.mesh(m, solid=False, name="DrillCords", far=90)


def ring(L):
    """The lower ring. All of it at the wall: the middle is hers."""
    for build_, phi, r, o in ((sets.half_done, 74, 34.2, dict(lamp=False)), (sets.stores, 48, 35.0, {}), (sets.fallen, 96, 35.6, {}), (crew.tapping, 30, 34.8, {}), (sets.fallen, 118, 35.6, {}), (crew.mending, 140, 35.2, {}), (sets.fallen, 186, 35.4, {}), (crew.mending, 8, 34.4, {}), (crew.mending, -34, 34.6, {}), (crew.mending, -76, 35.2, {}), (sets.fallen, -98, 35.4, {}), (crew.mending, -140, 33.6, {}), (sets.garden, -20, 34.8, {}), (sets.garden, 158, 35.0, {}), (sets.garden, -58, 34.6, {})):
        y = 2.2 if (92 < phi < 200) or (-114 < phi < -62) else 0.0; L.set(build_, *p3(at(phi, r, y)), phi, ground=True, **o)
    for phi, r, n, s in ((52, 31, "growth_large", 0.9), (72, 30, "growth_medium", 1.2), (40, 27, "growth_medium", 1.0), (66, 22, "growth_large", 0.8), (84, 26, "eggs_medium", 1.0), (30, 29, "eggs_small", 1.0), (57, 34, "eggs_large", 0.9)): L.piece(n, *p3(at(phi, r, 0.02)), phi * 3, scale=s, collide=False); L.pieces[-1]["drop"] = True
    L.litter((-38, -1, -38), (38, 4, 38), amount=0.8); arc = P.arc(-52, 84, 28, 0, step=8); L.path(*[p3(p) for p in arc], width=2.2); L.path(*[p3(p) for p in P.arc(94, 200, 31, 2.2, step=8)], width=2.0)
    for phi, y, n in ((22, 25.0, "drill_pipe_stack"), (36, 24.6, "crate_wood"), (39, 21.5, "gas_bottle"), (100, 25.2, "barrel_group"), (85, 25.4, "crate_steel"), (90, 25.6, "cable_bundle"), (3, 24.6, "cable_reel"), (-6, 21.4, "toolbox"), (55, 29.2, "crate_wood_small"), (68, 29.3, "crate_wood_small")): L.piece(n, *p3(at(phi, y, 8.0)), phi + 90 if "stack" in n else phi + 20)
    # Behind the ring's outer edge the floor lies two metres lower. Whoever falls in there walks out over boards: up along the edge to the rib of rock and over it,
    # and beyond the rib. Too narrow for the wardens' map (nav.res), so nothing follows anybody up them; the links are the player's alone.
    # One piece each, bent so that the head lies square on the ring, and 7 cm clear of the rock all along: a joint or a stone that shows through stops a slow walker.
    for i, way in enumerate((((24.03, 0.1, -24.43), (25.75, 2.26, -21.38), (25.74, 2.33, -20.86)), ((32.31, 0.59, -14.98), (32.62, 2.16, -12.42), (32.24, 2.25, -11.15)))):
        P.solid(L, P.walkway(way, width=0.75, rails="", plank=True), f"RingBoards{i}", far=60)
    m = Mesh()          # a hand lamp on a stake beside either foot, for it is dark down there
    for (x, y, z), tall in (((24.55, 0.19, -24.72), 1.2), ((32.9, 1.51, -15.05), 0.5)):
        q = np.array([x, y + tall - 0.32, z]); n = np.array([0.18, 0, -0.06]); g = q - n; m.beam("wood_dark", (x, y - 0.25, z), (x, y + tall, z), (0.07, 0.07), grime=0.4); m.tube("steel", [q + (0, 0.27, 0), g + (0, 0.29, 0), g + (0, 0.2, 0)], 0.008, 5)
        m.cyl("steel_dark", 0.06, 0.04, g - (0, 0.1, 0), seg=12); m.cyl("lamp_amber", 0.045, 0.15, g - (0, 0.06, 0), seg=12); m.cyl("steel_dark", 0.065, 0.04, g + (0, 0.09, 0), seg=12); m.cyl("steel_dark", 0.03, 0.08, g + (0, 0.13, 0), seg=10)
        L.light("fill", *p3(g - (0.15, -0.05, -0.1)), reach=6, energy=1.8, color="ffb868")
    L.mesh(m, solid=False, name="RingLamps", far=60)
    for foot, on in (((24.03, 0.1, -24.43), (25.6, 2.4, -19.9)), ((31.6, 0.62, -15.9), (32.1, 2.25, -10.4))): L.link(foot, on, kind="jump", enemies=False)
    for i, (phi, y) in enumerate(((-22, 1.4), (14, 6), (40, 4), (86, 5), (104, 6), (150, 7), (172, 8), (-60, 7), (-90, 8), (-130, 4), (-42, 12), (66, 9))): hang(L, ("vessel_opening", "drill_pipe_wound", "vessel_gill")[i % 3], at(phi, 30, y + 0.6), at(phi, 1), sink=0.12, scale=(1.3, 1.0, 1.8)[i % 3], far=14)


def girth(far):
    """How thick a square arm must be that reaches so far out of the wall."""
    return max(0.14, 0.3925 * (math.sqrt(1.16 + 0.4 * far) - 1.2))


def runs(L):
    """Pipes and cables that tie the rooms of the rig together, on the wall and overhead."""
    m, slung = Mesh(), Mesh()
    for i, (y, r, mat) in enumerate(((21.6, 0.16, "paint_red"), (22.1, 0.11, "steel"), (22.5, 0.08, "paint_teal"))):
        x = 42.0 - (y - 21.6) * 0.5; e = 39.4 - 0.45 * i; m.merge(P.pipe_run([(e, 21.45, 28.1), (e, 21.45, 27.3 - 0.2 * i), (x, y, 26.0), (x, y, 14), (x - 0.4, y, 7), (x - 1.2, y, 1.2), (39.6, y + 1.2, -3.4), (39.6, y + 1.2, -6.4), (40.5 + 0.35 * i, y + 1.2, -7.2), (40.5 + 0.35 * i, y + 1.2, -8.1)], r=r, mat=mat))
    for z in (5, 9, 11.5, 17, 21, 25.4):          # arms out of the wall, with an upright for the two thin ones
        x = 41.6 - (0.4 * (14 - z) / 7 if 7 < z < 14 else 0.4 + 0.8 * (7 - z) / 5.8 if z <= 7 else 0.0); m.beam("steel_dark", (x - 0.12, 21.38, z), (w := end((x, 21.38, z), (1, 0, 0), 4.5, 0.2)), (girth(w[0] - x),) * 2, grime=0.5); m.beam("steel_dark", (x, 21.35, z), (x, 23.0, z), (0.06, 0.08))
    for x, y, z in ((40.3, 21.7, 0.0), (39.42, 22.58, -4.0)): q = end((x, y, z), (1, 0, 0), 6.0, 0.2); m.beam("steel_dark", (x - 0.05, y, z), q, (girth(q[0] - x),) * 2, grime=0.5); x = 39.52 if z < 0 else 40.2; m.beam("steel_dark", (x, y, z), (x, y + 1.25, z), (0.06, 0.08))
    for k in range(6):          # slung from the engine house to the control deck and the yard
        a = rig(34 + k * 0.6, 4.2 + 0.3 * k, 30.02); b = np.array([40.02, 23.45 + 0.06 * (k % 3), -8.4 - k * 0.22]); mid = (a + b) / 2 - (0, 2.0 + 0.5 * k, 0); slung.tube(("rubber", "cable_red", "rubber", "cable_yellow", "rubber", "rubber")[k], [a, (a + mid) / 2 - (0, 0.5, 0), mid, (b + mid) / 2 - (0, 0.4, 0), b], 0.035, 6)
        c = np.array([30.6 + k * 1.3, 21.7, 28.1]); a = rig(34 + k * 0.6, -4.2 - 0.3 * k, 30.02); mid = (a + c) / 2 - (0, 1.6 + 0.4 * k, 0); slung.tube(("cable_red", "rubber", "rubber")[k % 3], [a, mid, c], 0.035, 6)
    L.mesh(m, solid=False, name="RigRuns", far=120); L.mesh(slung, solid=False, name="SlungCords", far=120)
    for phi in range(-40, 20, 6): hang(L, "cable_clamp", at(phi, 39.5, 17.4 - abs(phi - 14) * 0.09), at(phi, 1), sink=0.03)
