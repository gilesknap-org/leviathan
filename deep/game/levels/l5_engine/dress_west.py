"""Her side, and the way out: folds, valves, skin closing over what was left, and further up, everything well."""
import math

import numpy as np

import crew
import heart as H
import sets
from escape import LANDINGS, bore
from parts import at
from rock import HOLE, topside
from walls import hang


def p3(p): return tuple(float(v) for v in p)


def line(pts, gap):
    """Points every gap metres along a path, with its direction and its right hand."""
    for a, b in zip(pts, pts[1:]):
        a, b = np.array(a, float), np.array(b, float); d = np.linalg.norm(b - a); f = (b - a) / d; s = np.cross(f, (0, 1, 0)); s /= np.linalg.norm(s) + 1e-9; n = max(1, round(d / gap))
        for i in range(n): yield a + (b - a) * (i + 0.5) / n, f, s


def tube(L, pts, gap=2.4, well=False, arches=True, first=0):
    """The walls of a vein: gills that breathe, a vessel cut across, folds, sacs of light in the roof."""
    for i, (p, f, s) in enumerate(line(pts, gap)):
        eye = p + (0, 1.6, 0); k = i % 6
        for side in (s, -s):
            n = ("vessel_gill", "fungus_shelf", "vessel_opening", "vessel_gill", "shell_cluster", "vessel_gill")[(k + (side is s) * 2) % 6]; hang(L, n, eye + (0, 0.35 * math.sin(i * 2.1), 0), side, sink=0.1, far=5, grow=n in ("shell_cluster",), scale=0.8 + 0.3 * abs(math.sin(i * 1.7)))
        if k in (1, 4): hang(L, "hanging_sac" if well or i % 2 else "hanging_sacs", eye, (0, 1, 0), sink=0.12, far=6, face=(0.01, 0, -1), scale=0.75)
        if arches and i % 2 == 0 and i >= first: L.piece("cartilage_arch", *p3(p - (0, 0.3, 0)), math.degrees(math.atan2(-f[0], -f[2])), scale=0.98, collide=False)


def build(L):
    arrive(L); ledges(L); shelf(L); auricle(L); garden(L); hall(L); bell(L); arches(L); shore(L)


def arrive(L):
    L.set(crew.bright, -6.4, 24.1, 82.5, -120, ground=True); L.set(crew.bright, 1.4, 24.1, 82.0, 110, ground=True); L.set(sets.garden, -3.0, 24.1, 85.0, 180, ground=True); tube(L, [(0, 24, 58.5), (1.4, 24, 62), (0.6, 24, 69), (-2, 24.1, 76)], 2.2, well=True, first=2)
    for x, z in ((-2.6, 77.2), (-0.4, 76.2)): hang(L, "thread_curtain", (x, 25.8, z), (0, 1, 0), sink=0.1, face=(0.2, 0, -1), scale=0.8)
    L.litter((-10, 23, 57), (6, 30, 88), amount=0.35, plants=1.6, rocks=0.3)


def ledges(L):
    for phi, r, y, n, k in ((-18, 47.4, 24.8, "shell_cluster", 0.9), (-25, 43.6, 25.6, "frond_glow", 1.0), (-27, 43.4, 25.9, "fungus_tall", 1.1), (-31, 42.2, 26.7, "shell_cluster_large", 0.8), (-36, 42.6, 27.4, "frond_tall", 0.9), (-37, 42.4, 27.6, "frond_glow", 0.9), (-44, 43.0, 28.6, "shell_cluster_large", 0.7), (-48, 43.4, 29.0, "frond_glow", 1.1), (-49.5, 43.2, 29.1, "fungus_tall", 1.0)):
        L.piece(n, *p3(at(phi, r, y)), phi * 7, scale=k, collide=False); L.pieces[-1]["drop"] = True
    for i, phi in enumerate(range(-24, -54, -3)): y = 26.4 + (-24 - phi) * 0.11; hang(L, ("vessel_gill", "fungus_shelf", "vessel_opening")[i % 3], at(phi, 40, y + 1.4), at(phi, 1), sink=0.1, scale=1.0 + 0.3 * (i % 2)); hang(L, "vessel_gill", at(phi + 1.5, 39, y + 3.4), at(phi, 1), sink=0.1, scale=1.8)
    tube(L, [at(-52, 42, 29.4), at(-57, 46.5, 30), at(-68, 53, 31.5), at(-83, 53.5, 33), at(-92, 49.5, 33.8)]); tube(L, [(-7, 24, 50), (-13, 24.2, 48.5), at(-19, 45, 24.8)], arches=False); L.set(crew.bright, *p3(at(-81.5, 69.0, 32.9)), -80, ground=True); L.set(sets.resting, *p3(at(-77.2, 68.4, 32.9)), -60, ground=True)
    L.litter((-75, 23, -12), (-8, 42, 52), amount=0.45, plants=1.5, rocks=0.5)


def shelf(L):
    """Where the wardens stand. They have kept it tidy; what grows here grows in rows."""
    L.piece("warden_alcove", *p3(at(-104, 51.6, 34.25)), -104, collide=False); L.piece("warden_alcove", *p3(at(-111, 51.6, 34.25)), -111, collide=False)
    for phi, r, b in ((-116, 45, crew.bright), (-98.5, 42.6, crew.mending), (-114, 40, sets.garden)): L.set(b, *p3(at(phi, r, 34.2)), phi, ground=True)
    for phi, y in ((-100, 37), (-103, 39), (-107, 38.6), (-111, 39), (-115, 37)): hang(L, "vessel_gill", at(phi, 45, y), at(phi, 1), sink=0.1, scale=2.0)
    for phi, r in ((-102, 44), (-107, 47), (-112, 44)): hang(L, "hanging_sacs", at(phi, r, 36.5), (0, 1, 0), sink=0.1, face=(0.01, 0, -1))
    tube(L, [(-66.5, 34.2, -13.2), (-62, 34.2, -14.5), (-54, 34.2, -14.5), at(-107, 49, 34.2)], well=True, arches=False)


def auricle(L):
    for i in range(16):
        a = i * 22.5; d = (math.sin(math.radians(a)), 0, math.cos(math.radians(a)))
        hang(L, ("vessel_gill", "vessel_opening", "vessel_gill", "fungus_shelf")[i % 4], (-65, 11 + (i % 3) * 1.4, 2), d, sink=0.12, far=18, scale=1.5 + 0.4 * (i % 2))
        if i % 2: hang(L, "hanging_sac_infected", (-65 + d[0] * 6, 12, 2 + d[2] * 5), (0, 1, 0), sink=0.1, far=10, face=(0.01, 0, -1), scale=1.2)
    for x, y, z, b in ((-61.8, 8, 7.8, crew.mending), (-60.6, 8.1, -5.4, sets.garden), (-75.4, 8.4, 7.4, crew.tapping), (-69.4, 8.4, -8.2, crew.mending)): L.set(b, x, y, z, 180 if z < 0 else 0, ground=True)
    L.piece("infected_node", -75.4, 8.2, 2.6, 90, scale=0.8); L.piece("eggs_medium", -66.8, 8.3, 0.6, 40, collide=False); L.piece("growth_medium", -53.6, 7.85, 6.6, 0, collide=False)


def garden(L):
    tube(L, [(0, 43.2, -40), (4, 46, -52.5), (11, 49.4, -62), (15, 50, -68)], well=True)
    for x, y, z, yaw in ((8.6, 51.6, -74.4, -52), (12, 50, -98, 214), (26, 50, -98.6, 165), (38, 50, -90, 110), (36, 49.4, -74, 54), (29, 51.6, -93.6, 144), (19, 50, -69.6, -12), (6, 50, -86, -97), (24, 50, -84, 0), (31, 49.2, -81.4, 60)): L.set(crew.bright, x, y, z, yaw, ground=True)
    for x, z in ((14, -76), (18, -90), (28, -86), (34, -80), (24, -72)): hang(L, "hanging_sacs", (x, 58, z), (0, 1, 0), sink=0.1, far=16, face=(0.01, 0, -1), scale=1.4)
    for x, z, yaw in ((12, -73, 30), (22, -97, 90), (33, -94, 140), (18, -72, 0)): hang(L, "thread_curtain", (x, 55, z), (0, 1, 0), sink=0.2, far=16, face=(math.sin(math.radians(yaw)), 0, math.cos(math.radians(yaw))), scale=1.6)
    L.litter((-2, 47, -104), (44, 60, -66), amount=0.5, plants=2.2, rocks=0.4); L.path((15, 50, -70), (14.6, 50, -80), (11, 50, -90), (6, 50.6, -96.5), width=2.4); tube(L, [(6, 50.6, -96.5), (0, 53.4, -103), (-7, 57, -109.5), (-14, 58, -115)], well=True)


def hall(L):
    for x, z, yaw in ((-17.6, -121.6, 60), (-18, -134, 110), (-27, -138.6, 180), (-36.4, -135.4, 220), (-39, -127, 270), (-36.4, -120, 310), (-27, -117.4, 0)): L.set(crew.bright, x, 58.1, z, yaw, ground=True)
    for i in range(10):
        a = math.radians(i * 36 + 10); hang(L, "thread_curtain" if i % 2 else "hanging_sacs", (-28 + 13 * math.cos(a), 88, -128 + 12 * math.sin(a)), (0, 1, 0), sink=0.2, far=30, face=(math.cos(a), 0, math.sin(a)), scale=2.4); hang(L, "vessel_gill", (-28, 70 + 4 * (i % 3), -128), (math.cos(a), 0, math.sin(a)), sink=0.1, far=30, scale=3.4)
    L.litter((-52, 56, -150), (-5, 62, -107), amount=0.5, plants=2.0, rocks=0.3); tube(L, [(-50, 84.2, -130.6), (-54, 84.4, -131), (-61, 85, -132)], well=True)


def bell(L):
    for x, z, yaw, b in ((-67.0, -129.4, 90, crew.mending), (-71.4, -142.4, 200, crew.mending)): L.set(b, x, 85 if x > -70 else 108, z, yaw, ground=True)
    for i in range(12):
        a = math.radians(i * 30); hang(L, ("shell_cluster_large", "vessel_opening", "shell_cluster_large")[i % 3], (-80, 88 + (i * 5) % 22, -132), (math.cos(a), 0, math.sin(a)), grow=i % 3 != 1, sink=0.05, far=22, scale=1.8)


def arches(L):
    for k, p in enumerate(LANDINGS):
        q = bore(p, 14.4, 110.0 + (p + 8) / 213 * 15); L.set((sets.tea_break, sets.half_done, sets.stores, sets.half_done)[k], *p3(q), math.degrees(math.atan2(q[0] - HOLE[0], q[2] - HOLE[1])), **({"lamp": k != 3} if k != 2 else {}))
    L.litter((-84, 103, -192), (-48, 130, -156), amount=0.6, plants=0.6); L.set(crew.mending, HOLE[0] + 9, 104.2, HOLE[1] + 6, 60, ground=True)


def shore(L):
    for x, z in ((-90, -160), (-97, -183), (-84, -186), (-103, -166), (-76, -158)): y = float(topside(np.array(x), np.array(z))); L.set(sets.fallen, x, y, z, x * 7 % 360, ground=True)
    for x, z in ((-80, -170.4), (-90, -170.6), (-100, -171.6)): L.piece("survey_post", x, float(topside(np.array(x), np.array(z))) - 0.1, z, 90, tilt=(3, 5)); L.pieces[-1]["drop"] = True
    L.path((-76, 167.5, -174), (-90, 163, -174), (-106, 157, -174), width=1.6); L.scatter("pebbles", 0.49, lo=(-122, 150, -222), hi=(-20, 186, -122), scale=(0.7, 1.4)); L.scatter("rock_a", 0.03, lo=(-122, 150, -222), hi=(-20, 186, -122), scale=(0.5, 2.0), align=0.5, sink=0.2)
