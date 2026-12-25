"""Level: Halden Heights. Map and reasoning: deep/docs/levels/heights.md.

A cavern with a painted dome in it. x runs east to west along the promenade, the lake is south (+z), the town north.
front.py: ground, beach, pier, arcade, tunnel of love. town.py: shops, station, Crescent, backstage. golf.py: the course.
rides.py: everything that moves. dress.py: stalls, stock, litter. sky.py: the dome. play.py: what happens.
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import dress
import front
import golf
import make as kit
import more
import play
import rides
import sky
import town
from cavekit import Level


def make():
    L = Level("heights", "Halden Heights", seed=31, voxel=0.4)
    L.settings["environment"] = "station_lit"
    L.settings["fx"] = dict(interval=9.0, strength=0.12, dust=0.0)
    rock(L)
    B = kit.Bag(L)
    sky.build(L); front.build(L, B); town.build(L, B); golf.build(L, B); rides.build(L, B)
    dress.dress(L, B, front.seabed); dress.tower(L, B, -12, 29, -0.25); more.all(L, B, front.seabed)
    play.build(L, B)
    B.done()
    views(L)
    for label, y0, y1 in (("water", -2.4, -0.4), ("front", -0.3, 2.4), ("crescent", 3.0, 6.0), ("gantry", 8.5, 12)):
        L.floor_map(label, y0, y1)
    return L


def rock(L):
    L.hall((0, 16.8, 4), (67, 19, 50), floor=-2.3, round=16, wet=0.15)
    # The way the cable goes, and where the car is out of sight before the level ends
    L.tunnel([(6, 3.6, -40), (6, 4.6, -56), (5, 6.6, -74), (2, 8.0, -90)], radius=4.2, wet=0.3); L.chamber((2, 10, -94), (7, 6, 7), wet=0.4)
    # Staff passage: the only plain room in the level, on purpose
    L.room("Staff Passage", 68, -4, 84, 4, wall={"wall_panel@mustard": 3, "wall_pipe": 1}, floor={"floor_plate": 1, "floor_concrete": 2}, ceil={"ceil_light": 1, "ceil_pipe": 1, "ceil_panel": 1}, lit=0.7)
    L.door(68, -2, "z", kind="gap"); L.door(68, 2, "z", kind="gap"); L.door(84, 2, "z", leaf="door_bulkhead", name="DoorKettle", needs_flag="never", locked_text="Locked from the Kettle side")
    L.carve_box((59.4, -0.3, -2.7), (68.4, 4.6, 2.7))
    L.fill_box((67.2, -2.5, 2.75), (68.0, 8, 6)); L.fill_box((67.2, -2.5, -6), (68.0, 8, -2.75))
    for name, x, z, yaw in (("locker", 82.9, -3.3, 0), ("locker", 82.0, -3.3, 0), ("locker", 81.1, -3.3, 0), ("bench", 78.4, 3.2, 180), ("crate_steel", 71.2, -3.0, 20), ("crate_steel", 72.6, -3.1, -8), ("shelf", 75.5, -3.28, 0), ("workbench", 72.4, 3.1, 180)):
        L.piece(name, x, 0, z, yaw)


def views(L):
    v = L.view
    v("passage", (82, 1.65, 0.4), (60, 1.6, 0)); v("gate_in", (61, 1.65, 0.2), (20, 4.5, 2)); v("gate_out", (50, 1.65, 0), (62, 3, 0))
    v("prom_w", (44, 1.65, 0.6), (-20, 5, 1)); v("prom_e", (-14, 1.65, 0.5), (45, 4, 0)); v("prom_mid_w", (14, 1.65, 1), (-42, 9, 0)); v("prom_mid_e", (4, 1.65, 1), (45, 4, 2))
    v("station", (6, 1.65, 4.5), (6, 7, -20)); v("shops", (-6, 1.65, 1), (-24, 2.6, -8)); v("wheel", (-28, 1.65, 3), (-42, 11, -1)); v("wheel_e", (-52, 1.65, 4), (-30, 4, -3)); v("wheel_top", (-42, 23.0, -1), (6, 2, 6), 72)
    v("carousel", (-14.6, 1.65, 3.0), (-25, 2.4, 10)); v("pier", (18, 2.2, 9), (18, 5, 24)); v("pier_back", (18, 2.25, 20.6), (6, 6, -14)); v("beach", (2, 0.6, 9.5), (-14, 1.0, 24)); v("beach_n", (-4, 0.3, 17), (4, 5, -8)); v("beach_e", (34, 0.9, 19.5), (52, 4, 12))
    v("arcade", (17.8, 2.25, 23.6), (15, 1.8, 36)); v("arcade_w", (24.6, 2.25, 34.6), (8, 1.7, 26)); v("gallery", (32, 2.25, 25), (32, 2.4, 38)); v("counter", (15.7, 2.25, 38), (21, 1.8, 41)); v("under", (18, -0.05, 21.6), (10, -0.4, 36))
    v("golf", (21, 2.0, -7), (36, 1.6, -22)); v("golf_e", (43.4, 2.25, -26.4), (26, 2, -14)); v("village", (24, 2.2, -17), (23.6, 3, -26)); v("mill", (33, 1.8, -8.4), (36.4, 2.4, -14)); v("volcano", (41.8, 2.0, -9), (46.6, 1.2, -14.5))
    v("tea", (-3, 1.65, -8.2), (-11, 1.3, -13)); v("rock_shop", (-21.6, 1.65, -7.8), (-26, 1.4, -12.6)); v("crescent", (-37, 5.05, -17), (-10, 5, -22)); v("crescent_w", (-3, 5.05, -18), (-32, 6, -21)); v("dinner", (-18.6, 5.05, -25), (-20.4, 4.2, -28.6)); v("committee", (-6, 5.05, -25), (-9, 4.3, -29))
    v("platform", (2, 5.05, -16), (7, 4.6, -30)); v("platform_out", (6, 5.05, -26), (4, 3, 12)); v("backstage", (45, 1.65, -36), (24, 5, -40)); v("control", (8, 10.85, -41), (1, 10.2, -39)); v("control_view", (4.6, 10.85, -40), (4, 4, 10))
    v("dates", (-37, 5.25, -21), (-37, 5.6, -33)); v("tall", (55.4, 1.65, 2.2), (52.2, 1.2, 3.2)); v("tall_wheel", (-35.6, 1.85, 1.4), (-38.6, 1.2, 1.9)); v("jetty", (-12, 1.65, 10.4), (-24, 2.4, 34)); v("tunnel", (-25.6, 1.1, 40.2), (-36, 1.4, 36)); v("tunnel_isle", (-39.5, 1.8, 33.2), (-28, 1.6, 36)); v("tunnel_staff", (-44.6, 1.45, 26.6), (-34, 1.2, 35)); v("tower", (-20, 0.9, 25), (-12, 1.6, 29)); v("helter_top", (50, 8.85, 13.2), (0, 3, 2)); v("sunset", (30, 1.65, 2), (-60, 10, 8))


if __name__ == "__main__":
    make()
