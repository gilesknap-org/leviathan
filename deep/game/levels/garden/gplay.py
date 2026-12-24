"""What happens in the Garden: start, places, notes to touch, the three cuts, the strider, the one fight. Reasoning: deep/docs/levels/garden.md."""
import math

import gbody
from gbloom import MAT
from membranes import Walls

PROPS = "res://levels/garden/props/"
TEXT = dict(
    picnic="Tully,\n\nTwo cheese, two egg. The flask is tea and it was hot when it left me.\n\nI have let out all the rope I own. If this has reached you, you are a good deal further down than you said you would be.\n\nEat something. Then come home.\n\nOlwen",
)


def chimes(L, W, spots, start=0):
    """Things to touch. spots: (x, z, height to look down from, note, plant, size)."""
    for i, (x, z, y, note, plant, size) in enumerate(spots):
        hit = W.ray((x, y, z), (0, -1, 0), 9)
        if hit:
            L.node("GardenChime", hit[0] - (0, 0.03, 0), (i * 77) % 360, name=f"Chime{start + i}", note=note, plant=PROPS + plant + ".res", size=float(size))


def arrival(L, W):
    L.start(0.9, 0.35, 9.5, 0)
    L.node("FeverValve", (1.3, 2.3, 13.2), 6, name="Behind", radius=3.7, sick=False)
    L.zone("Tear", (-6, -1, 0.5), (8, 7, 26), "", announce=False, ambience="amb_garden", music="silence", objective="")
    L.zone("Edge", (-31, -2, -44), (19, 16, 0.5), "The Garden", ambience="amb_garden", music="calm")
    L.node("TriggerVolume", (0, 2, -7.5), name="Arrive", size=[9, 5, 3]); L.checkpoint("Arrived", 0, 0, -11, 0, size=(8, 4, 4))
    L.secret("Larder", (-28, 0, -18), (-20.5, 5, -10), "Where the Snails Keep Their Lamps", reach=False)
    chimes(L, W, [(-3.4, -10.5, 3, 1, "bloom_a", 1.1), (3.4, -12.0, 3, 3, "bloom_a", 1.0), (-2.6, -16.5, 3, 5, "bloom_a", 1.2), (4.2, -20.5, 3, 4, "fern", 1.2), (-24, -12, 3, 8, "tubes", 1.2)])


def meadow(L, W):
    L.zone("Meadow", (-50, -9, -112), (42, 27, -44), "The Grazing", ambience="amb_garden", music="calm", objective="Close the three cuts in the east wall")
    L.checkpoint("Lip", -2, 0.6, -44, 0, size=(8, 4, 4)); L.checkpoint("CutSave", 29, -5.6, -74, -90, size=(5, 4, 24))
    # First pass: a touch closes the first two. The puzzles of light and water take their place
    for name, flag, (x, y, z), verb in (("MendLight", "garden_light", (30.6, -5.6, -60.0), "Touch the cut"), ("MendWater", "garden_water", (31.6, -5.6, -76.0), "Touch the cut")):
        L.node("Interactable", (x, y + 1.3, z), name=name, verb=verb, once=True, extra_reach=1.0)
        L.node("ObjectiveMarker", (x, y + 1.5, z), name=name + "Marker", active=True, until_flag=flag); L.mark(name, x, y, z, kind="objective")
    x, y, z = gbody.DUET
    L.node("ObjectiveMarker", (x + 2, y + 1.5, z), name="DuetMarker", active=True, until_flag="puzzle_duet")
    x, y, z = gbody.GATE
    L.node("FeverValve", (x, y, z), 0, name="Gate", radius=3.5, flag="garden_whole", sick=False, speed=0.2)
    L.node("ObjectiveMarker", (x, y - 1, z), name="GateMarker", active=False, when_flag="garden_whole", until_flag="garden_crossed")
    L.secret("Fall", (-47, -6, -106), (-38, 0, -96.5), "Behind the Falling Water", reach=False)
    chimes(L, W, [(-7, -61, -2, 1, "bloom_a", 1.3), (-3, -64, -2, 2, "bloom_a", 1.1), (1.5, -62, -2, 3, "bloom_a", 1.2), (5.5, -64.5, -2, 4, "bloom_a", 1.4), (-19, -75, -2, 5, "fern", 1.5), (4, -88, -2, 6, "bloom_a", 1.3), (-3, -92, -2, 8, "bloom_a", 1.2), (17, -72, -2, 7, "tubes_tall", 0.9), (-42, -102.5, -3, 10, "brain", 1.6)], 10)


def hollow(L, W):
    L.zone("Way", (-6, -8, -127), (9, 3, -112), "", announce=False, ambience="amb_garden", music="calm")
    L.zone("Hollow", (-56, -29, -224), (46, 30, -127), "The Great Hollow", ambience="amb_garden", music="calm", direct="dg_ride", objective="Cross the hollow")
    L.checkpoint("NearShelf", 0, -4, -130.5, 0, size=(12, 4, 5)); L.checkpoint("FarShelf", 0, -4, -221, 0, size=(12, 4, 5))
    L.node("GardenStrider", (gbody.WALK[0][0], gbody.LIP, gbody.WALK[0][1]), 0, name="Strider", path=[list(map(float, p)) for p in gbody.WALK])
    L.link((0, -4, -136.0), (0, -4, -216.0), both=True, kind="ride", enemies=False)
    L.node("ObjectiveMarker", (0, -2.4, -139), name="StriderMarker", active=False, when_flag="garden_whole", until_flag="garden_crossed")
    L.secret("Nest", (-56, -17, -134), (-47.5, -12, -124), "Somebody Small Was Here", reach=False)
    chimes(L, W, [(-4.6, -132.5, -1, 1, "bloom_a", 1.2), (4.8, -132.8, -1, 5, "bloom_a", 1.2), (-4.6, -221.5, -1, 3, "bloom_a", 1.2), (4.8, -221, -1, 8, "bloom_a", 1.1), (-51, -129, -13, 9, "tubes", 1.2)], 30)


def rope(L, W):
    L.zone("Rope", (-22, -6, -256), (8, 48, -224), "Where the Rope Comes Down", ambience="amb_garden", music="silence", set_flag="garden_crossed", objective="")
    p = W.ray((-9, 0, -249), (0, -1, 0), 9)[0]
    L.log("OlwensNote", p[0] + 0.5, p[1] + 0.06, p[2] + 0.5, "In a basket, on a rope", TEXT["picnic"], reach=False)
    L.pickup("injector", p[0] - 0.6, p[1] + 0.05, p[2] + 0.4, 1, name="Flask", reach=False)
    L.checkpoint("Picnic", -5, -4, -246, 180, size=(10, 4, 8), restore_health=100)


def last(L, W):
    L.zone("Last", (-36, -7, -303), (40, 16, -262), "The Thin Wall", ambience="amb_garden", music="calm", objective="")
    L.zone("Heart", (-5, -7, -324), (9, 4, -303), "", announce=False, ambience="amb_heart", music="silence")
    kids = [dict(type="SpawnPoint", name=n, pos=[x - 2, y + 4.4, z + 288], yaw=yaw, kinds="skitter, host") for n, x, y, z, yaw in (("East", 31, -4.0, -277.6, 110), ("West", -28, -3.8, -300, -110), ("EastLow", 27, -4.5, -279.4, 110))]
    L.node("EncounterZone", (2, -4.4 + 0.0, -288), name="Defend", size=[24, 6, 20], waves=["skitter*3", "skitter*3, host"], next_when_left=1, min_distance=6.0, objective_on_complete="Go through", flag_on_complete="garden_defended", children=kids)
    L.checkpoint("BeforeLast", 4, -4.9, -268, 0, size=(6, 4, 4))
    x, y, z = gbody.PAPER
    L.node("StaticBody3D", (x, y, z), name="PaperWall", groups=["nav_ignore"], collision_layer=1, collision_mask=0)
    L.node("TriggerVolume", (2, -3, -314), name="Leave", size=[8, 5, 4]); L.mark("exit", 2, -5, -300, kind="objective")
    L.node("ObjectiveMarker", (2, -3, -306), name="ExitMarker", active=False, when_flag="garden_defended")
    chimes(L, W, [(-3, -279, -1, 1, "bloom_a", 1.3), (6, -282, -1, 4, "bloom_a", 1.2), (-6, -291, -1, 6, "bloom_a", 1.3), (8, -297, -1, 10, "bloom_a", 1.1)], 50)


def build(L):
    W = Walls(L)
    for n, x, y, z, reach in (("edge", 0, 0, -10, 1), ("lip", -3, 0.6, -44, 1), ("meadow", -2, -6, -62, 1), ("meadow n", 1, -6, -95, 1), ("duet", -29, -6, -74, 1), ("near shelf", 1, -4, -129, 1), ("larder", -22.5, 0.3, -14.5, 1), ("behind the fall", -41, -5.4, -100.5, 1), ("nest", -49, -16.2, -130, 1),
            ("hollow floor", -13, -24, -155.5, 1), ("far shelf", 0, -4, -221, 1), ("picnic", -7, -4, -246, 1), ("last", 2, -5, -288, 1)):
        L.mark(n, x, y, z, reach=bool(reach))
    for part in (arrival, meadow, hollow, rope, last):
        part(L, W)
