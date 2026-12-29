"""Level 2, the Workings. Map and reasoning: deep/docs/levels/l2_workings.md.

The Bore stands at the origin, 60 m deep. Angles round it (phi) start at the yard, south, and run through east.
This file carves the rock; steel.py builds what people put in it, dress.py lights and dresses it, play.py fills it.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import crews
import dress
import parts as P
import play
import quiet
import friends
import holds
import pair
import settle
import steel
import yardfloor
from cavekit import FILL, Level
from grid import LOWER, UPPER, node

at = P.at


def make():
    L = Level("l2_workings", "The Workings", seed=22)
    L.settings["environment"] = "cave"
    L.settings["rock"] = "../../levels/l2_workings/materials/red_rock"
    # Loose stones of the kit in the red of this rock
    L.settings["kit"] = {"scan_boulder_" + k: "../../levels/l2_workings/materials/red_boulder_" + k for k in "bcde"}
    # Flat, or no bigger than a shoe: up to nine lamps would draw each of them again
    L.settings["no_shadow"] = ["TrackYard", "TrackIncline", "TrackEast", "TrackSwitchyard", "Signs", "QuietSigns", "ceil_light", "ceil_light_b", "fungus_shelf",
        "toolbox", "mug", "boots", "helmet", "papers", "book", "bottle", "tin", "plate", "cable_bundle"]
    L.look("workings", (34, -8, -40), (96, 20, 14)); L.look("workings", (-30, -20, 50), (50, -2, 115))
    L.settings["fx"] = dict(interval=9.0, strength=0.55, dust=0.7)
    rock(L)
    L.crag("crags_store_e", "crags_store_s", "crags_terrace", "crags_bench", "crags_yard_s")          # scans.py
    steel.build(L)
    dress.build(L)
    friends.build(L)
    quiet.build(L)
    crews.build(L)
    yardfloor.build(L)
    play.build(L)
    pair.add(L)
    holds.build(L)
    settle.everything(L, skip=[((-81, 5.0, 23), (-62, 9, 51)), ((-30, 12.9, -30), (30, 40, 20)), ((-38.4, 6.1, 36.5), (-36.4, 7, 37.5)), ((3, -9, 20.5), (4.2, -8, 21.5))])      # the last two: on a desk and a crate, not in them
    holds.down(L)
    L.rooted((-300, -300, -300), (300, 300, 300))
    views(L)
    for label, y0, y1 in (("lift floor", -37, -30), ("sump", -14, -6), ("yard", -3, 3.2), ("upper", 3.8, 8), ("arrival", 8.5, 14)):
        L.floor_map(label, y0, y1)
    return L


def rock(L):
    # The Bore
    L.shaft(0, 0, 18.0, P.FLOOR, P.TOP, top_radius=20.5, wet=0.75, flesh=0.10, mineral=0.25)
    L.chamber((0, 25, 0), (19, 7, 19), wet=0.6)
    L.shaft(0, 0, 4.6, 28, 52, wet=0.9)
    L.shaft(0, 0, 8.6, -66, -35.5, wet=0.9, flesh=0.25)        # what the lift falls into

    friends.rock(L)
    # Arrival, north-west
    a = at(-135, 26)
    L.chamber((a[0], 14.2, a[2]), (8.0, 4.6, 6.6), floor=12.0, yaw=45, wet=0.5)
    L.tunnel([at(-135, 31, 12), at(-135, 26, 12)], radius=2.8, smooth=False, wet=0.5)
    L.tunnel([at(-135, 26, 12), at(-135, 16, 12)], radius=3.6, smooth=False, wet=0.6)
    c = at(-135, 31)
    L.shaft(c[0], c[2], 2.9, 12, 40, wet=0.5)

    # The way down behind the west wall, with a crack that looks into the Bore
    L.tunnel([(-24, 12, -15), (-32, 10.4, -8), (-37, 8.0, -2.5), (-38, 6.4, 4, 2.6), (-36, 3.6, 9, 3.6), (-32.5, 1.9, 12.5, 4.2), (-28.5, 0.6, 16, 2.8), (-24, 0, 19)], radius=2.3, wet=0.5)
    L.tunnel([(-32, 10.4, -8), (-26, 10.4, -7), (-17, 10.4, -5)], radius=1.5, wet=0.7)
    L.tunnel([(-38, 8.0, -3), (-43, 8.0, -5)], radius=1.3); L.chamber((-46, 9, -6), (3.4, 2.4, 2.6), floor=8.0)       # secret: contractor's lunch

    # The yard
    # High where it opens on the Bore, low at the back where people worked
    L.hall((0, 4.7, 26.5), (26, 5.8, 8), floor=0, round=4.0, wet=0.35, mineral=0.3)
    L.hall((0, 3.0, 34), (25, 4.4, 7.5), floor=0, round=3.0, wet=0.35, mineral=0.3)
    L.chamber((-22, 4, 17), (9, 6.2, 11), floor=0, wet=0.4)
    L.chamber((22, 4, 17), (9, 6.2, 11), floor=0, wet=0.4)
    L.tunnel([at(53.5, 17.8, -0.75), at(54.6, 19.4, -0.75), at(55.8, 21.4, -0.3)], radius=1.35, rough=0.2)      # where the stair comes up
    L.tunnel([at(54, 16.5), at(56, 23)], radius=2.2, smooth=False, wet=0.5)
    L.pillar(-14.5, 31, 0, 10, radius=1.5); L.pillar(15.5, 29.5, 0, 10, radius=1.7)
    L.tunnel([(25, 6.0, 33), (30, 6.0, 34)], radius=1.6); L.chamber((32, 7.0, 34.5), (3.2, 2.2, 2.6), floor=6.0)        # secret: night shift

    # Down from the end of the east boards on to the containers: a cleft in the rock, with the yard at the bottom of it
    L.tunnel([(12.1, 7.9, 13.4), (12.1, 7.6, 15.2), (12.6, 5.6, 17.6), (13.2, 4.9, 19.6), (13.4, 4.9, 21.4)], radius=1.7, smooth=False, rough=0.3, wet=0.4)

    # North crevice, straight across from the yard, at the spine where the arches meet
    L.tunnel([(0, 0.2, -17), (0.4, 0.2, -22), (-0.5, 0.2, -26)], radius=1.25, wet=0.7, flesh=0.2); L.chamber((-1, 1.4, -28), (4.2, 2.8, 3.2), floor=0.2, wet=0.7, flesh=0.25)

    east(L); timber(L); sump(L); arena(L)

    quiet.rock(L); crews.rock(L)
    # Only under high roofs: in a tunnel they hang in your face
    for lo, hi in (((-30, 6.5, 15), (35, 25, 46)), ((-35, 16, -35), (-5, 25, -5)), ((48, 7.5, -35), (92, 25, 15)), ((-84, 8, 20), (-58, 20, 54)), ((-24, -5.4, 68), (48, 4, 104)), ((-20, -29, -30), (20, -10, 20))):
        L.scatter("stalactite", 0.06, lo=lo, hi=hi, up=(-1, -0.7), scale=(0.6, 1.9), cluster=0.5)
    L.scatter("amber_lump", 0.35, lo=(30, -10, -45), hi=(96, 20, 14), mask=("mineral", 0.75), align=0.9, sink=0.04)
    L.scatter("fungus", 0.10, lo=(-60, -14, 50), hi=(50, -2, 115), up=(0.3, 1), mask=("wet", 0.4), cluster=0.6, align=0.5)
    L.scatter("fungus_shelf", 0.05, up=(-0.3, 0.3), mask=("wet", 0.5), cluster=0.6, align=1.0)


def east(L):
    L.tunnel([(26, 0, 16), (36, 0, 15), (45, -1, 9), (52, -2, 5)], radius=2.7, wet=0.45, mineral=0.4)
    L.tunnel([(37, 0, 16), (39.5, 0, 18)], radius=1.7)
    L.tunnel([(45, -1, 9), (43.5, -1, 4), (42, -1, 1)], radius=1.5, mineral=0.1); L.chamber((41.5, 0.2, -1.5), (3.2, 2.5, 2.8), floor=-1, mineral=0.3)     # secret: behind the fall
    look = dict(wet=0.6, mineral=0.72, rough=1.15)
    L.hall((62.5, 2.7, -1), (12.5, 6.2, 10), floor=-2, round=3, **look)          # the pit
    L.hall((78, 4.5, -5), (7.5, 6, 11), floor=1, round=3, **look)          # east bench
    L.hall((65, 7.4, -19), (17, 4.6, 7.5), floor=4.5, round=3, **look)       # north terrace
    L.pillar(70.2, -5.6, -2, 9.0, radius=1.0)
    ramp(L, (64.0, -2, 7.2), (75.6, 1, 7.0), 6.8, mineral=0.4)          # up to the wall: a slot behind it holds people
    ramp(L, (79.5, 1, -5.0), (79.5, 4.5, -16.8), 4.6, mineral=0.4)
    L.tunnel([(80, 4.5, -20), (87, 4.5, -22)], radius=2.6, wet=0.95, mineral=0.6, flesh=0.45, rough=0.6)   # the cut that closed
    out = P.rib_top(2, 1, 97, 0.25)
    L.tunnel([(50, 4.5, -19), (43, 6.0, -18), (34, 7.9, -12), (27, out[1], -6), (22, out[1], -3.4), tuple(out)], radius=1.9, wet=0.6)


def ramp(L, a, b, width, thick=3.0, **look):
    """A bank of spoil to walk up: L.ledge in steps too small to notice."""
    a, b = np.array(a, float), np.array(b, float); n = int(abs(b[1] - a[1]) / 0.12); yaw = math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
    for i in range(n):
        c = a + (b - a) * (i + 0.5) / n - (0, thick / 2, 0)
        L.hall(c, (np.linalg.norm(b - a) / n * 0.5 + 0.4, thick / 2, width / 2), yaw=yaw, round=0.2, op=FILL, blend=0.25, rough=0.35, **look)


def gallery(L, a, b, y, w=1.6, h=2.9):
    a, b = np.array(a, float), np.array(b, float); d = b - a; c = (a + b) / 2; n = np.linalg.norm(d)
    L.hall((c[0], y + h / 2, c[1]), (n / 2 + w, h / 2, w), floor=y, yaw=math.degrees(math.atan2(d[1], d[0])), round=0.5, rough=0.45, wet=0.3, blend=0.4)


def timber(L):
    L.tunnel([(-24, 0, 31), (-31, 0, 34), (-38, 0, 36)], radius=2.2, rough=0.7, wet=0.3)
    for e in LOWER:
        gallery(L, node(e[:2]), node(e[2:]), 0.0)
    for e in UPPER:
        gallery(L, node(e[:2]), node(e[2:]), 5.4, h=2.7)
    L.hall((-71, 4.8, 37), (10, 5.2, 14), floor=0, round=1.2, rough=0.8, wet=0.25)       # the store
    L.carve_box((-48.9, 0.0, 26.8), (-46.9, 8.0, 28.4))                                   # ladder hole beside b1
    # Crawlways: too low for anything that walks upright
    L.tunnel([(-44, 0, 36), (-44.5, 0, 42), (-44, 0, 48)], radius=0.85, stretch=1.0, rough=0.4)
    L.tunnel([(-51.5, 0, 25), (-56, 0, 27.5)], radius=0.85, stretch=1.0, rough=0.4); L.chamber((-57.5, 1.0, 29), (2.4, 1.9, 2.2), floor=0.0, rough=0.5)      # secret: the man who counted
    # Upper way out, over the arrival path and into the Bore
    out = P.rib_top(3, -1, 93, 0.25)
    L.tunnel([(-50, 5.4, 25), (-49, 6.0, 18), (-42, 6.6, 13.5), (-33, 6.6, 11), (-26, 5.9, 6), (-21.5, out[1], 1), tuple(out)], radius=1.8, wet=0.4, rough=0.7)


def sump(L):
    red = dict(wet=1.0, flesh=0.18, rough=0.9)
    L.tunnel([(16, 0, 39), (17, -1.2, 45), (20, -8.6, 63), (20, -8.8, 69)], radius=2.5, wet=0.6)
    L.chamber((20, -6.5, 70), (6, 4, 5), floor=-8.8, **red)
    L.tunnel([(22, -9.6, 72), (32, -10.2, 73), (37, -10.2, 80), (35, -10.2, 90)], radius=2.4, **red)
    L.chamber((35, -7.5, 92), (9, 5, 8), floor=-10.2, **red)                # settling hall, where the warden is met
    L.tunnel([(18, -9.6, 73), (8, -10.2, 74), (0, -10.2, 78), (-1, -10.2, 90), (6, -10.2, 95)], radius=2.3, **red)
    L.tunnel([(28, -10.2, 96), (20, -10.2, 100), (8, -10.2, 97)], radius=2.2, **red)
    L.chamber((-12, -7.4, 84), (7, 5, 8), floor=-10.2, **red)               # the tank behind the grating
    L.tunnel([(0, -10.2, 82), (-6, -10.2, 83)], radius=2.0, **red); L.tunnel([(-16, -10.2, 82), (-21, -10.2, 81.4), (-25, -10.2, 79)], radius=2.0, **red)
    L.tunnel([(0, -10.2, 77), (-7, -9.8, 66), (-9, -9.6, 52), (-6, -9.6, 36), (-3, -9.6, 20)], radius=1.9, **red)
    L.chamber((-1, -7.4, 19.5), (9, 3.6, 4.0), floor=-9.6, wet=0.8, flesh=0.1)
    L.room("Pump House", 8, 80, 24, 92, y=-8.8, h=8, wall={"wall_tile@white": 3, "wall_pipe@green": 1}, upper="wall_rib@green", floor="floor_concrete", ceil="ceil_pipe")
    L.door(18, 80, "x", y=-8.8, kind="open"); L.door(24, 86, "z", y=-8.8); L.door(10, 92, "x", y=-8.8)
    L.tunnel([(20, -8.8, 71), (18, -8.8, 79.6)], radius=2.0, **red)
    L.tunnel([(24.4, -8.8, 86), (30, -10.2, 89)], radius=1.8, **red)
    L.tunnel([(10, -8.8, 92.4), (9, -10.2, 97)], radius=1.8, **red)
    # secret: under a low arch, head just above the brine
    L.tunnel([(10, -10.2, 98), (9, -10.2, 104)], radius=1.15, stretch=1.0, **red); L.chamber((8, -7.6, 107), (3.6, 3.0, 3.0), floor=-8.9, **red)
    L.bank((-11, -8.93, 64.1), (-4, -8.93, 64.1), 3.4, wet=1.0, flesh=0.18)       # holds the brine out of the culvert: its edge is inside
    L.water(-29, 64.1, 46, 112, -9.15, "brine", depth=1.4); L.water(14, 62, 26, 64.1, -9.15, "brine", depth=1.4)      # and up to its shore on the way down from the yard


def arena(L):
    f = P.FLOOR
    for phi in (30, 90, 150, -30, -90, -150):
        p = at(phi, 11.8 if abs(phi) != 90 else 10.2)
        L.pillar(p[0], p[2], f, f + 6.5, radius=1.1, blend=0.8)
        if abs(phi) == 30:          # broken through at the waist, and the upper half hung in the air
            L.core(p[0], p[2], *((f + 2.7, f + 4.6) if phi > 0 else (f + 2.0, f + 3.4)))
    L.core(5.1, 10.45, f + 1.6, f + 1.65, 0.6, rough=0.0, blend=0.2)          # a cleft in the side of the first, black and sharp as a slab by the lamp
    L.chamber((0, f + 3, -19), (7, 5, 6), floor=f, wet=0.9, flesh=0.3)      # where he comes from


def views(L):
    e = 1.65
    V = lambda n, a, b, fov=74: L.view(n, tuple(np.array(a, float)), tuple(np.array(b, float)), fov)
    V("a_cage", at(-135, 31.6, 11.8 + e), (3, 6, 10)); V("a_car", at(-138, 22.5, 11.7 + e), at(-135, 31, 13.6)); V("y_hoist", (3.6, e, 33.6), (1.6, 2.0, 40)); V("t_boards", (-64.2, e, 45.5), (-65.4, 1.2, 52)); V("t_anselm", (-65.5, e, 51.4), (-65.6, 1.1, 55.5)); V("a_balcony", at(-135, 15, 12 + e), (2, -4, 12)); V("a_down", at(-135, 14.3, 12 + e + 0.2), (4, -34, 6))
    V("a_back", at(-135, 16, 12 + e), at(-135, 31, 13)); V("b_path1", (-26, 12 + e, -14), (-36, 8, 0)); V("b_path2", (-37.5, 7.0 + e, 1), (-33, 3, 13)); V("b_under", (-36, 3.7 + e, 9), (-28, 2, 15))
    V("y_west", (-25, e, 18), (10, 1, 28)); V("y_centre", (0, e, 33), (0, 4, -10)); V("y_bridge", (0, e, 19), (0, 2, -10)); V("y_east", (24, e, 20), (-10, 1, 27)); V("y_north", (0, e, 10), (0, 3, 30)); V("y_office", (-6.8, e, 46), (-6, 1.2, 38)); V("y_front", (-6, e, 34), (-6, 1.5, 44))
    V("e_haul", (30, e, 16), (45, 0, 9)); V("e_store", (41, e, 23), (47, 1, 17)); V("e_pit", (52, -0.3, 4), (66, 1, -8)); V("e_pit2", (78, 1 + e, 2), (56, 0, -4)); V("e_terrace", (54, 4.5 + e, -18), (80, 5, -20)); V("s_top", (11.4, 0.05 + e, 10.2), (18, 0.6, 12.2)); V("e_cut", (79, 4.5 + e, -20), (87, 5.5, -22)); V("e_view", tuple(P.rib_top(2, 1, 94, 0.2 + e)), (-6, 0, 14))
    V("t_in", (-31, e, 34), (-45, 1, 36)); V("t_a", (-38, e, 34), (-38, 1, 48)); V("t_store", (-62, e, 36), (-76, 4, 38)); V("t_store2", (-79, 5.4 + e, 26), (-66, 1, 46)); V("t_up", (-50, 5.4 + e, 27), (-50, 6.4, 38)); V("t_over", (-40, 6.6 + e, 13), (-26, 7, 7))
    V("s_incline", (18.2, -3.4 + e, 50), (20, -8, 63)); V("s_land", (20, -8.8 + e, 67), (18, -8, 80)); V("s_settle", (33, -10.2 + e, 84), (36, -8, 97)); V("s_pump", (22, -8.8 + e, 82), (12, -7, 89)); V("s_west", (8, -10.2 + e, 74), (-3, -9, 82)); V("s_tank", (-2.5, -10.2 + e, 82), (-14, -9, 85)); V("s_ledge", (-3, -9.6 + e, 20), (2, 4, -14)); V("s_ledge2", (2, -9.6 + e, 17), (0, -36, -6)); V("s_stair", (4, -5.6 + e, 14.6), (15, -1, 4))
    V("t_store3", (-64.5, 5.4 + e, 36), (-78, 3, 40)); V("s_four", (21.6, -6.4, 83.2), (14.4, -7.8, 87), 62); V("s_four2", (17.6, -8.8 + e, 82.4), (14.4, -8, 87)); V("s_culvert", (-8.9, -9.7 + e, 54.6), (-7, -9, 40)); V("s_culvert2", (-9, -9.7 + e, 52), (-8, -9, 60)); V("f_south", (0.8, -36 + e, 12.8), (0, -30, -14)); V("f_north", (0, -36 + e, -14), (0, -26, 14)); V("f_up", (6, -36 + e, 10), (-3, 0, -8)); V("f_gallery", at(70, 14.8, -31.6 + e), (-4, -34, -6))
    V("q_way", (24, e, 38.4), (36, 1.2, 46)); V("q_door", (33.6, e, 45), (40, 1.4, 47)); V("q_out", (38, e, 47), (26, 1.4, 39)); V("q_tubs", (13.6, e, 32.6), (16.2, 1.2, 40)); V("q_gate", (-5, -9.6 + e, 31), (-4, -8.4, 24)); V("q_post", (-1.4, 0.2 + e, -31.4), (-1, 1.5, -39)); V("q_far", (0, e, 23.4), (0.6, 1.8, -18)); V("a_exhibit", at(-128, 22.5, 12 + e), at(-116, 25, 12.8))
    V("x_lunch", (-42.6, 8 + e, -4.8), (-48, 8.6, -7)); V("x_fall", (43.0, -1 + e, 2.4), (41, -0.6, -3)); V("x_count", (-55.6, e, 27.4), (-59, 1, 30)); V("y_edge", (-6, e, 26), (-14, 2, 6)); V("x_dry", (8.8, -8.9 + e, 105.4), (6.6, -8.5, 109.4)); V("x_perch", (9, 15.4 + e, 14), (-8, 8, -10)); V("x_winch", (3.6, 28 + e, 3.6), (-4, 29, -3)); V("x_swept", (0.3, 0.2 + e, -22.5), (-1.5, 0.6, -29)); V("x_night", (28, 6 + e, 33.6), (33.5, 6.4, 35))
