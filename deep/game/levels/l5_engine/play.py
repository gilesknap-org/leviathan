"""Places, fights, finds, machinery, cutscenes."""
import math

import numpy as np

import heart as H
import parts as P
import texts as T
from escape import bore
from parts import at
from rock import HOLE, SEA, topside
from steel import S60, E60, rig

SKIT, FOOT = ["skitter"], ["host", "spitter", "stalker", "skitter"]
HOOKS = [(0, 0), (1, 3), (3, 5), (4, 7), (5, 8), (6, 10), (7, 12)]    # of each note: its column in the scale (2 is the one nobody has) and semitones above the lowest
LAST = (tuple(float(v) for v in rig(14.9, -4.3, 17.0)), 75)    # the last instrument, on the drill deck beside the wound, and which way it faces
# Aboard the Nellie, seat height 0.45 over a deck at 0.97: where each sits, and which way they face (the island is to port)
SEATS = dict(olwen=(1.72, 1.42, 1.75, 78), lamb=(1.70, 1.42, 3.05, 92), dobbs=(1.72, 1.42, 3.85, 84), anselm=(1.05, 1.42, 6.25, 74), kit=(-0.75, 1.92, -4.75, 80), marlow=(-1.55, 1.42, 2.15, 92), tully=(-1.55, 1.42, 2.95, 86))
POST = (2.2, 33.1, -11.0)
STAGE = (-2000.0, SEA, 0.0)


def look(a, b):
    d = np.array(b, float) - np.array(a, float); return dict(yaw=math.degrees(math.atan2(-d[0], -d[2])), pitch=math.degrees(math.atan2(d[1], math.hypot(d[0], d[2]))))


def shot(eye, target, **f):
    return dict(type="CameraShot", pos=[float(v) for v in eye], **look(eye, target), **f)


def yaw_to(p, q):
    return look(p, q)["yaw"]


def fight(L, name, lo, hi, waves=(), spawns=(), residents=(), **fields):
    """An encounter whose residents may carry fields of their own: (id, x, y, z, yaw, {field: value})."""
    c = (np.array(lo, float) + np.array(hi, float)) / 2
    kids = [dict(type="SpawnPoint", name=f"Spawn{i}", pos=(np.array(s[:3], float) - c + (0, 0.05, 0)).tolist(), yaw=s[3], **({"kinds": s[4]} if len(s) > 4 else {})) for i, s in enumerate(spawns)]
    kids += [dict(type="Resident", name=f"{r[0].capitalize()}{i}", enemy=r[0], pos=(np.array(r[1:4], float) - c + (0, 0.05, 0)).tolist(), yaw=r[4], **(r[5] if len(r) > 5 else {})) for i, r in enumerate(residents)]
    L._box("EncounterZone", name, lo, hi, "encounter", False, waves=list(waves), children=kids, **fields)
    for s in spawns:
        L.mark("", *s[:3], reach=False, kind="encounter")


def p3(p):
    return tuple(float(v) for v in p)


def fill(L):
    L.settings["level"] |= dict(test_loadout=dict(weapons=["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], reserve=dict(rivets=72, shells=14), loaded=dict(rivet_gun=12, breacher=5), injectors=2, flares=3, amber=3))
    arrival(L); east(L); hub(L); west(L); one(L); two(L); three(L); boss(L); wound(L); way_out(L); ending(L)


def arrival(L):
    L.start(-2.5, 24.1, 79.5, -4)
    L.node("EngineMembrane", (1.0, 26.4, 61.0), 0, name="Skin", half_width=2.7, half_height=3.0, flag="l5_through")
    L.zone("Threshold", (-9, 23, 62.5), (6, 32, 88), "", ambience="amb_body", music="silence")
    L.zone("Balcony", (-10, 23, 38), (10, 36, 52), "The Engine", ambience="amb_heart", music="silence", announce=False)
    L.checkpoint("Lookout", 0, 24.1, 50, 0, size=(8, 3, 5))
    eye = np.array([0.0, 25.7, 46.0]); H0 = (0, 19, 0)
    L.mark("lookout", 0, 24.1, 45)
    L.node("Marker3D", (0.0, 19.5, 0.0), name="AimHeart"); L.node("Marker3D", p3(H.WOUND), name="AimWound"); L.node("Marker3D", p3(at(60, 16, 2)), name="AimBrood")
    L.node("Cutscene", (0, 0, 0), name="SceneHeart", id="cs_heart", length=15.0, children=[
        shot((0, 25.6, 47.5), (0, 21.5, 0), travel=0.0, hold=0.6, fov=74, cut=True), shot((0, 25.3, 41.0), (0, 18, 0), travel=6.4, hold=0.4, fov=66),
        shot((21, 24, 33), p3(H.WOUND + H.AXIS * 6), travel=0.0, hold=0.2, fov=48, cut=True), shot((17, 19, 29), p3(H.WOUND), travel=3.6, hold=0.2, fov=44),
        shot((9, 7, 33), p3(at(60, 15, 4)), travel=0.0, hold=0.4, fov=42, cut=True), shot((10.5, 6.2, 31), p3(at(60, 16, 2.5)), travel=3.0, hold=1.5, fov=38)])


def east(L):
    L.zone("Gallery", (13, 16, 26), (28, 28, 45), "", ambience="amb_heart"); L.zone("MudHouse", (28, 18, 28), (40, 22, 40), "Mud House", ambience="amb_shaft")
    L.zone("Yard", (29.5, 16.5, 0), (43, 25, 27), "Pipe Yard", ambience="amb_heart")
    L.log("SiteVisit", 3.5, 25.03, 46.4, *T.SITE, yaw=200); L.log("MudLog", 36.95, 18.83, 39.55, *T.MUD, yaw=30)
    fight(L, "FightGallery", (17, 16, 26), (27, 26, 38), residents=[("host", 20.6, 21, 31.6, 30), ("host", 24.6, 17.9, 36.2, 60)])
    fight(L, "FightYard", (30, 16, 1), (43, 24, 26), waves=["host*2, skitter*2", "skitter*3, spitter", "host*2"], next_when_left=1, wave_delay=2.0,
        spawns=[(41.5, 17.0, 3.5, 90, FOOT), (31.2, 17.0, 25.4, 0, FOOT), (43.0, 21.0, 14.0, 90, SKIT), (36.5, 17.0, 1.8, 180, FOOT), (41.8, 17, 24.5, 45, FOOT), (41.6, 17.0, 14.0, 90, FOOT)], residents=[("host", 39.5, 17, 9, 200)], nightmare_waves=["host*2, spitter"])
    L.node("EngineLoader", (36, 17.0, 23.2), 0, name="Loader", travel=17.0); L.node("Switch", (31.0, 18.1, 24.8), 90, name="LoaderLever", verb="Start the pipe loader", two_way=True)
    for x, z in ((40.6, 20.5), (32.2, 7.6), (40.8, 5.8)): L.node("ExplosiveBarrel", (x, 17, z), name=f"YardBarrel{int(x)}{int(z)}")
    L.pickup("rivets", 30.2, 18.0, 38.4, 18); L.pickup("shells", 35.2, 18.0, 33.4, 6); L.pickup("injector", 31.0, 18.78, 38.4, 1); L.pickup("rivets", 39.6, 17, 11.5, 12); L.pickup("amber", 41.8, 17, 2.2, 1)
    # What one may arrive with is 36 rivets and 6 shells, and the first two fights used to eat all of it
    L.pickup("rivets", 12.6, 24.05, 46.8, 18); L.pickup("shells", 15.4, 23.9, 40.0, 6); L.pickup("rivets", 36.0, 17, 24.6, 18); L.pickup("shells", 39.4, 17, 16.6, 6)
    L.secret("LostProperty", (45.6, 17.5, 25.6), (53.6, 22, 33.5), "Lost property"); L.pickup("amber", 50.6, 18.0, 28.2, 2); L.pickup("injector", 47.8, 18.0, 28.0, 1); L.pickup("shells", 51.6, 18, 30.6, 6)


def hub(L):
    L.zone("Control", (40, 20, -20), (52, 24, -8), "Control Deck", ambience="amb_station", set_flag="l5_control", music="calm"); L.zone("ControlOut", (31, 19.5, -22), (40, 26, -3.5), "", ambience="amb_heart", set_flag="l5_control")
    L.checkpoint("ControlSafe", 43, 20, -10.5, 90, size=(5, 3, 4), restore_health=100.0)
    L.node("UpgradeBench", (50.4, 20, -17.2), -90, name="Bench"); L.log("Memo", 44.6, 20.95, -18.9, *T.MEMO, yaw=190)
    L.pickup("rivets", 49.4, 20.0, -9.0, 24); L.pickup("shells", 48.4, 20.0, -9.0, 8); L.pickup("injector", 51.0, 20.0, -11.2, 1); L.pickup("flare", 50.8, 20.0, -13.0, 2)
    L.zone("Stairs", (6, 3, -40), (32, 18, -20), "", ambience="amb_heart")


def west(L):
    L.zone("Ledges", (-42, 24, 20), (-14, 34, 48), "", ambience="amb_heart"); L.zone("Vein", (-60, 28, -10), (-38, 38, 24), "", ambience="amb_body"); L.zone("Shelf", (-52, 33, -24), (-32, 42, -2), "Wardens' Shelf", ambience="amb_heart")
    fight(L, "FightLedge", *(np.minimum(at(-30, 45, 24), at(-50, 38, 24)) - (0, 1, 0), np.maximum(at(-30, 38, 34), at(-50, 45, 34))), waves=["skitter*2"], spawns=[(*at(-49, 43, 31), 100, FOOT), (*at(-40, 41.0, 28.35), 100, SKIT), (*at(-28, 42.0, 26.25), 100, SKIT)])
    c = at(-107, 42, 34.2)
    fight(L, "FightShelf", tuple(c + (-9, -1.5, -11)), tuple(c + (9, 8, 11)), waves=["skitter*4", "spitter, skitter*3", "host*2, skitter*2"], next_when_left=1, wave_delay=2.0,
        spawns=[(*at(-116, 42, 34.2), 60, FOOT), (*at(-98, 41, 34.2), 120, FOOT), (*at(-107, 50.5, 34.3), 73, FOOT), (*at(-112, 43.5, 39), 60, SKIT), (*at(-102, 43.0, 40), 100, SKIT)], nightmare_waves=["spitter, host*2"])
    for k, (phi, r) in enumerate(((-104, 39), (-110, 40))): q = at(phi, r, 34.3); L.node("Marker3D", p3(q), yaw_to(q, (0, 34, 0)), name=f"ShelfAlly{k}")
    L.secret("SideVein", tuple(at(-79, 67.5, 34.5) - (4, 1.8, 4)), tuple(at(-79, 67.5, 34.5) + (4, 3, 4)), "Side vein"); L.node("EngineLeaf", p3(at(-70.4, 56.5, 33.3)), 110, name="SideLeaf", radius=1.75, open_for=2.4, rest_flag="l5_pulled")
    for a, k, n in ((-78, "amber", 2), (-81, "injector", 1), (-79, "rivets", 18)): L.pickup(k, *at(a, 69 if k == "amber" else 66.5, 32.9), n)
    L.pickup("amber", *at(-111, 48, 34.3), 1); L.pickup("rivets", *at(-103, 48.5, 34.3), 18); L.pickup("injector", *at(-108, 50, 34.3), 1); L.pickup("shells", *at(-46, 42.2, 28.75), 4)
    L.pickup("rivets", -26.4, 28.4, 31.6, 18); L.pickup("shells", -44.0, 33.82, -13.4, 6)
    # The shoulder of the heart, and the old scar
    L.zone("Shoulder", (-14, 32, -16), (12, 38, -3), "", ambience="amb_heart"); q = np.array([-4.4, 34.0, -8.4]); L.node("EngineHand", p3(q), name="Scar", secret="HandSecret", extra_reach=0.6)
    L.secret("HandSecret", (-80.0, -40, 0), (-79.0, -39, 1), "A hand on the wall", reach=False); L.mark("the scar", -4.4, 33, -10.6)
    L.node("GrapplePoint", (-2.0, 42.6, -13.4), name="HookCrown"); L.link((-2.5, 33.0, -11), (-0.5, 40.0, -11.4), both=False, kind="grapple", enemies=False)
    L.pickup("shells", 6.4, 33.3, -9.6, 6)
    # Dr Vance's last listening post: the quiet stretch between the feeds
    L.node("EngineChime", POST, 180, name="PostChime", brass=True); L.node("EnginePost", POST, 180, name="LastPost", chime="@PostChime", cards=[0.0, 0.385, 0.40]); L.log("PostLog", POST[0] + 1.5, 33.77, -11.9, *T.POST, yaw=200)
    L.checkpoint("NorthLedge", *at(150, 41.5, 26.8), yaw=-60, size=(5, 3, 5))


def one(L):
    L.zone("Separator", (4, 4, -64), (28, 12, -40), "Separator", ambience="amb_shaft")
    fight(L, "FightSeparator", (4.5, 3.5, -50.5), (27.5, 11, -40.5), waves=["host*3", "host*2, skitter*3"], next_when_left=1, wave_delay=2.0, spawns=[(10, 4, -62.4, 180, FOOT), (25, 4, -62.4, 180, FOOT), (17, 4, -62.4, 180, FOOT), (26.8, 9.5, -44, 90, SKIT)], nightmare_waves=["host*2, stalker"])
    fight(L, "FightSeparatorBack", (6, 8, -64), (27, 13, -57.6), waves=["host*3, skitter*2", "host*2, spitter"], trigger=1, start_flag="l5_feed_1", next_when_left=1, spawns=[(14, 4, -41.6, 0, FOOT), (6.0, 4, -46, -60, FOOT), (25.5, 4, -42, 30, FOOT)])
    L.node("EngineStamps", (16, 4.05, -53.5), 0, name="Stamps"); L.node("Switch", (20.6, 5.2, -49.9), 180, name="StampLever", verb="Run the stamps", two_way=True); L.node("Switch", (12.6, 9.2, -57.95), 0, name="StampLeverTop", verb="Run the stamps", two_way=True)
    L.node("EngineFeed", (22.0, 9.25, -62.0), 180, name="Feed1", number=1); L.mark("feed 1", 22, 8, -61.2); L.log("StampLog", 21.9, 5.0, -41.0, *T.STAMPS, yaw=10)
    L.pickup("rivets", 5.6, 4, -62.6, 18); L.pickup("injector", 26.8, 8.0, -62.8, 1); L.pickup("amber", 5.6, 4, -57.0, 1); L.pickup("shells", 26.4, 4, -61, 6); L.pickup("rivets", 26.6, 4, -41.4, 12)
    L.pickup("rivets", 10.4, 4.1, -37.3, 18); L.pickup("shells", 13.6, 4.1, -37.3, 6)    # on the porch, before one goes in


def two(L):
    L.zone("Auricle", (-80, 5, -12), (-49, 22, 16), "The Auricle", ambience="amb_body"); L.node("EngineLeaf", (-47.4, 9.9, 5.55), 87, name="Valve", radius=2.55, rest_flag="l5_feed_2")
    L.water(-81, -12, -49, 16, 7.35, "brine", depth=2.4)
    fight(L, "FightAuricle", (-78, 6, -10), (-55.5, 18, 14), waves=["spitter*2, skitter*2", "skitter*4"], next_when_left=1, wave_delay=2.5, spawns=[(-75.5, 8.4, 3.8, -90, FOOT), (-68, 8.4, -8.0, -100, FOOT), (-73, 14, -5, -90, SKIT), (-58, 13, 12, 200, SKIT), (-60, 8.1, -4.4, -90, SKIT)], nightmare_waves=["spitter*2"])
    L.node("EngineFeed", (-74.6, 9.45, 5.7), 90, name="Feed2", number=2); L.mark("feed 2", -73.2, 8.4, 5.5)
    L.node("EngineLift", (-68.5, 8.4, -11.5), name="Updraught", radius=2.3, height=27.5, speed=9.0, toss=(3.5, 0, -1.4), needs_flag="l5_feed_2"); L.link((-68, 8.4, -9.4), (-62, 34.3, -14.5), kind="lift", enemies=False)
    for a, b in (((-59, 8.05, 6.2), (-61, 8.0, 6.5)), ((-63, 8.05, 5.6), (-65, 8.3, 2.4)), ((-69, 8.3, 2.4), (-71.2, 8.4, 4.4)), ((-65, 8.3, -1.2), (-62, 8.1, -3.6)), ((-66.6, 8.3, -1.2), (-67.4, 8.4, -5.8))): L.link(a, b, both=True, kind="jump")
    L.pickup("rivets", -42.4, 7.63, 7.2, 18); L.pickup("shells", -42.4, 7.6, 4.6, 6)    # before the valve
    L.pickup("amber", -59.4, 8.2, -5.0, 1); L.pickup("rivets", -68.8, 8.45, -7.0, 18); L.pickup("injector", -74.9, 8.45, 7.6, 1)
    # Under the balcony
    L.secret("UnderBalcony", (-4, 14, 42.4), (5, 19, 49.5), "Under the balcony"); L.log("Bedroll", 2.6, 14.4, 47.2, *T.BED, yaw=160); L.pickup("amber", -2.2, 14.25, 47.0, 2); L.pickup("injector", 1.2, 14.25, 48.0, 1)
    L.link(p3(at(1, 38.0, 15.8)), (0.5, 14.2, 41.8), both=True, kind="jump")
    fight(L, "FightBridge", (-34, 9, 20), (-14, 20, 37), residents=[("host", *at(-30, 37.4, 13.05), 60), ("host", *at(-41, 37.5, 12.1), 60)])


def three(L):
    L.zone("Crown", (-9, 39.5, -15), (13, 50, 10), "The Crown", ambience="amb_heart", music="tense")
    fight(L, "FightCrown", (-7, 39, -13), (12, 45, 9), residents=[("stalker", 6.5, 40, 4.5, 40)], waves=["skitter*3"], spawns=[(-4, 40, -10.6, 180, FOOT), (9.4, 40, -11, 120, FOOT), (10, 40, 6, 60, FOOT)], nightmare_waves=["stalker"])
    fight(L, "FightCrownBack", (-7, 39, -13), (12, 45, 9), trigger=1, start_flag="l5_feed_3", waves=["skitter*4, spitter", "stalker"], next_when_left=1, spawns=[(-4, 40, -10.6, 180, FOOT), (9.4, 40, -11.4, 120, FOOT), (15.5, 40, -30, 160, FOOT)])
    L.node("EngineFeed", (8.6, 41.3, 5.4), -145, name="Feed3", number=3); L.mark("feed 3", 7.4, 40, 4.2); L.log("Tally", -5.4, 41.0, 2.4, *T.TALLY, yaw=-60)
    L.pickup("rivets", 4.2, 40, -11.6, 18); L.pickup("rivets", -4.5, 40, 6.3, 18); L.pickup("injector", 9.6, 40, -10.8, 1); L.pickup("shells", -5.2, 40, -9.4, 6); L.pickup("rivets", 14.4, 40, -28.8, 18); L.pickup("shells", 15.5, 40, -29.8, 6); L.pickup("amber", 34.4, 31.6, -47.4, 1)
    L.node("EngineMembrane", (0, 45.4, -36.0), 0, name="RoofSkin", garden_side=-1.0, half_width=2.8, half_height=3.1, opens_on="l5_answered")
    # The first pump, on the deck in front of the rig head's roof (steel.lookout)
    q = rig(36.4, 0, 36.9); L.node("GrapplePoint", p3(rig(24, 1.0, 45.0)), name="HookSpan"); L.node("GrapplePoint", p3(rig(33.8, -3.2, 39.6)), name="HookPump"); L.secret("FirstPump", tuple(q - (4.6, 0.2, 4.6)), tuple(q + (4.6, 3, 4.6)), "The first pump")
    L.log("PumpPlate", *p3(rig(37.03, 2.7, 37.37)), *T.PLATE, yaw=240, children=[dict(type="Marker3D", name="Brass", pos=(0.0, 0.0, 0.0), yaw=0.0)]); L.pickup("amber", *p3(rig(37.4, -4.1, 36.9)), 3); L.pickup("injector", *p3(rig(35.4, 4.1, 36.9)), 1)
    L.link(p3(rig(25.5, -6.8, 17.0)), p3(rig(35.6, -3.2, 36.9)), both=True, kind="grapple", enemies=False)


def boss(L):
    L.zone("Ring", (-30, -4, -33), (34, 7, 33), "The Lower Ring", ambience="amb_heart"); q = at(60, 17.6, 0)
    L.checkpoint("RingEdge", *at(178, 31.5, 2.25), yaw=-120, size=(8, 3, 6), needs_flag="l5_feed_1", restore_health=100.0); L.node("TriggerVolume", (0, 3.0, 0), name="RingWatch", size=(62, 6.5, 62))
    spawn = [(*at(170, 30, 2.2), 0, FOOT), (*at(-112, 31, 2.2), 60, FOOT), (*at(20, 30, 0.1), 180, FOOT), (*at(-35, 30, 0.1), 140, FOOT), (*at(110, 33, 2.2), -100, FOOT), (*at(84, 33.5, 9), -90, SKIT), (*at(38, 34, 8), 200, SKIT)]
    fight(L, "BroodFight", (-34, -4, -34), (34, 26, 34), spawns=spawn, residents=[("brood", *q, 180 + 60, {})], trigger=2, min_distance=9.0)
    kids = []
    for r, y in ((17.2, 8.0), (21.0, 17.05)): w = rig(r, 0, y); kids.append(dict(type="Marker3D", name=f"Perch{int(y)}", pos=p3(w), yaw=yaw_to((0, 0, 0), w)))
    L.node("EnginePerches", (0, 0, 0), name="Perches", children=kids)
    for k, (phi, r) in enumerate(((140, 27), (-60, 27), (180, 27))): L.node("Marker3D", p3(at(phi, r, 2.3 if phi in (140, 180) else 0.1)), phi, name=f"RingAlly{k}")
    # Hooks round the ring, then up
    for k, (phi, r, y) in enumerate(((-25, 21, 11.6), (28, 22.5, 12.2), (64, 27.0, 12.4), (95, 23, 12.2), (150, 22, 11), (-90, 21, 11.2), (-150, 22, 11.0))): L.node("GrapplePoint", p3(at(phi, r, y)), name=f"HookRing{k}")
    for k, (r, l, y) in enumerate(((28.4, -4.5, 20.6), (28.4, 6.6, 20.6), (15.6, 7.4, 20.8))): L.node("GrapplePoint", p3(rig(r, l, y)), name=f"HookDeck{k}")
    w = rig(29.35, -1.1, 8.0); L.node("Ladder", p3(w), yaw_to(w, (0, 8, 0)), name="DeckLadder", size=(0.8, 9.2, 0.9)); b = rig(28.97, -1.1, 8.0); L.node("EngineRungs", p3(b), yaw_to(w, (0, 8, 0)), name="DeckLadderBack"); L.link(p3(rig(29.9, -1.1, 8.0)), p3(rig(27.8, -1.1, 17.0)), both=True, kind="ladder", enemies=False)
    for a, b in (((at(-9, 23, 8)), at(17, 23, 8)), (at(41, 24.5, 8), at(51, 25.5, 8)), (at(71, 25.5, 8), at(81, 24.5, 8))): L.link(p3(a), p3(b), both=True, kind="jump")
    for phi, r, k, n in ((-20, 31, "rivets", 18), (35, 31.5, "shells", 6), (110, 33.5, "rivets", 18), (150, 34, "injector", 1), (-75, 34, "injector", 1), (-105, 34, "shells", 6), (180, 34, "rivets", 18)): L.pickup(k, *at(phi, r, 2.25 if abs(phi) > 60 else 0.05), n)
    for phi, r, k, n in ((29, 24, "injector", 1), (94, 25, "rivets", 18), (0, 24, "shells", 6), (61, 28.6, "rivets", 12)): L.pickup(k, *at(phi, r, 8.0), n)
    for l, r, k, n in ((-7, 28, "rivets", 18), (4.6, 26.0, "shells", 6), (7, 16, "injector", 1)): L.pickup(k, *p3(rig(r, l, 17.0)), n)
    for phi, r in ((45, 29), (-15, 30), (130, 29.5)): L.node("ExplosiveBarrel", p3(at(phi, r, {45: 0.05, -15: -0.07, 130: 2.33}[phi])), name=f"RingBarrel{abs(phi)}")
    b = p3(at(60, 17, 3.0)); L.node("Cutscene", (0, 0, 0), name="SceneWake", id="l5_wake", length=5.4, children=[shot(p3(at(38, 29, 1.6)), b, travel=0, hold=0.8, fov=50, cut=True), shot(p3(at(43, 25.5, 1.3)), b, travel=2.4, hold=2.2, fov=46), dict(type="CutsceneCue", name="Crack", pos=(0, 0, 0), yaw=0, at=1.5, target="@TheHeart", method="crack")])


def wound(L):
    w = H.WOUND; L.checkpoint("DrillDeck", *p3(rig(27, 5.5, 17.0)), yaw=60, size=(20, 3.4, 20), needs_flag="l5_brood_dead", restore_health=100.0); L.node("TriggerVolume", p3(rig(15.5, 0, 18.5)), name="WoundWatch", size=(9, 3.4, 9))
    R = np.stack([S60, (0, 1, 0), E60], 1)
    yaw = yaw_to((0, 0, 0), -np.array([H.AXIS[0], 0, H.AXIS[2]])); pitch = 90 - 33
    # Local +Y runs up the bore
    L.node("EngineBore", p3(w), yaw, pitch=pitch, name="TheBore"); L.node("EngineRhythm", p3(w + H.AXIS * 0.55), yaw, pitch=pitch, name="TheCollar"); L.node("EnginePull", p3(w + H.AXIS * 2.35 - (0, 0.35, 0)), name="ThePull"); L.node("EngineHeart", (0, 0, 0), name="TheHeart")
    # Dr Vance's other instrument, of iron: she had meant to come this far. Her cards stand under it, as at the post
    p, yaw = LAST; L.node("EngineChime", p, yaw, name="LastChime"); L.node("EngineWords", p3(np.array(p) + at(yaw, 0.40, 0.385)), yaw, pitch=-9, name="Words", chime="@LastChime")
    a, b = rig(29, 2.7), np.array([30.1, 17.0, 15.7]); m = (a + b) / 2; L.node("EngineBridge", p3(m), yaw_to(a, b), name="Bridge", mesh_name="DrillBridge", size=(3.6, 0.3, 6.6), away=(6.5, -0.6, 3.0), flag="l5_brood_dead"); L.link(p3(rig(27.5, 2.7, 17)), (32, 17, 15.7), both=True, kind="bridge")


WAY = [(6, 20, 10), (4, 40, 4), (-1, 40, -12.5), (0, 43, -33), (0, 43.4, -42), (4, 46, -52.5), (11, 49.4, -62), (15, 50, -70), (14, 50, -80), (11, 50, -90), (6, 50.6, -96.5), (0, 53.4, -103), (-7, 57, -109.5), (-14, 58, -115), (-24, 58, -125), (-28, 84, -129), (-46, 84, -130), (-54, 84.4, -131), (-66, 85, -132), (-72.6, 85, -133), (-72.6, 108, -138), (-72.4, 108.6, -148), (-69.5, 110, -159)]


def way_out(L):
    way = WAY + [p3(bore(p, 11.6, 110 + (p + 8) / 213 * 15)) for p in range(-4, 206, 20)] + [(HOLE[0], 126, HOLE[1]), (HOLE[0], 168, HOLE[1]), (-80, 164, -174), (-108, 157, -174)]
    L.node("EngineEscape", (0, 0, 0), name="TheEscape", way=[float(v) for q in way for v in q])
    a = "l5_answered"
    L.node("EngineLift", p3(rig(16.6, 6.2, 17.0)), name="HeartDraught", radius=2.6, height=25.5, speed=9.5, toss=(-5.5, 0, 2.5), needs_flag=a, streaks=220); L.link(p3(rig(17, 6, 17)), (9, 40, 3), kind="lift", enemies=False)
    L.node("EngineLift", (-29, 58, -128), name="HallDraught", radius=6.0, height=32.0, speed=10.0, toss=(-10.5, 0, -0.6), needs_flag=a, streaks=420); L.link((-27, 58, -126), (-44, 84, -130), kind="lift", enemies=False)
    L.node("EngineRaft", (-71.95, 84.98, -132.6), name="Slab", mesh_name="Raft", size=(5.2, 0.3, 5.2), travel=(0, 23.0, 0), speed=2.9, on_board=True, needs_flag=a); L.link((-68, 85, -132.6), (-72.6, 108, -139.5), kind="raft", enemies=False)
    L.node("EngineLift", (-80, 80.2, -132), name="BellCatch", radius=6.0, height=7.5, speed=8.0, toss=(7.5, 0, -0.4), needs_flag=a, streaks=120); L.link((-80, 80.2, -132), (-69, 85, -132.6), kind="lift", enemies=False)
    L.node("EngineLift", (HOLE[0], 104.5, HOLE[1]), name="CatchDraught", radius=8.4, height=22, speed=9.0, toss=(0, 0, 6.5), needs_flag=a, streaks=160); L.link((HOLE[0], 104.4, HOLE[1]), p3(bore(4, 11.6, 111)), kind="lift", enemies=False)
    L.node("EngineLift", (HOLE[0], 125.0, HOLE[1]), name="LastDraught", radius=6.4, height=47.5, speed=17.0, toss=(-8.5, 0, 0), needs_flag=a, streaks=500); L.link(p3(bore(204, 6, 125.2)), (-78, 167.8, -174), kind="lift", enemies=False)
    for i, (p0, p1, y) in enumerate(((40, 47, 113.4), (98, 105, 117.2), (152, 158, 121.0))): L.link(p3(bore(p0 - 0.5, 11.6, y)), p3(bore(p1 + 0.5, 11.6, y)), both=True, kind="jump")
    for name, p, yaw in (("CrownOut", (-0.6, 41.8, -25), 0), ("GardenOut", (15, 50, -74), 0), ("HallOut", (-54, 84.4, -131), 90), ("ArchesOut", (-70, 110, -158), 0), ("SunOut", (-86, 164.6, -174), 90)): L.checkpoint(name, *p, yaw=yaw, size=(6, 4, 5), needs_flag="l5_out" if name == "SunOut" else a)  # up there only once it is over: of two, one may still be below
    L.zone("ZGarden", (0, 48, -102), (44, 71, -66), "", ambience="amb_body"); L.zone("ZHall", (-50, 57, -148), (-5, 104, -108), "", ambience="amb_body"); L.zone("ZBell", (-96, 78, -148), (-62, 124, -116), "", ambience="amb_cistern"); L.zone("ZArches", (-84, 103, -192), (-50, 150, -156), "", ambience="amb_shaft"); L.zone("ZTop", (-125, 153, -225), (-20, 185, -120), "", ambience="")
    # The herd, and one small one that has come home
    for i, (x, z, yaw) in enumerate(((28, -93, 60), (31.5, -88.5, 120), (24.5, -76.5, 200))): L.node("EngineGrazer", (x, {0: 51.6, 1: 52.97, 2: 49.2}[i], z), yaw, name=f"Grazer{i}")
    L.node("EngineGrazer", (18.8, 49.97, -84.5), 110, name="BiscuitHome", small=True)
    x, y, z = L.settings.pop("rope", None) or (-109, 156, -174); L.node("Interactable", (x + 0.2, y + 1.1, z), name="RopeUse", verb="Climb down to the Nellie", extra_reach=0.8); L.mark("rope", x + 1.6, y, z)
    L.node("EngineOutdoors", (0, 0, 0), name="Outdoors", sea_level=SEA)


def ending(L):
    """A stage of its own, far to the west. The Nellie at its middle, the island 300 m off with the sun behind it."""
    S = np.array(STAGE); isle = S + (-330, 0, 40); q = lambda *v: p3(S + np.array(v, float))
    kids = [dict(type="Marker3D", name="Mark_" + n, pos=[x, y, z], yaw=yaw) for n, (x, y, z, yaw) in SEATS.items()]
    boat = dict(type="Node3D", name="BoatMark", pos=(0, 0, 0), yaw=0, children=kids + [dict(type="OmniLight3D", name="CabinGlow", pos=(0, 2.2, 3.0), yaw=0, light_color="ffb870", light_energy=0.9, omni_range=7.0)])
    L.node("EngineEnding", p3(S), name="EndingStage", outdoors="@Outdoors", island_mark="@IslandMark", head_mark="@HeadMark", boat="@BoatMark", children=[boat, dict(type="Node3D", name="IslandMark", pos=(-330, 0, 40), yaw=0), dict(type="Node3D", name="HeadMark", pos=(-330, 0, -150), yaw=0)])
    head = isle + (0, 26, -210)
    L.node("Marker3D", p3(S + (-300, 24, -95)), name="AimHead"); L.node("Marker3D", p3(isle + (0, 14, -20)), name="AimIsland")
    L.node("Cutscene", (0, 0, 0), name="SceneEnding", id="cs_ending", stage="@EndingStage", length=54.0, children=[
        shot(q(34, 5.5, 26), q(-60, 9, 2), travel=0, hold=0.5, fov=40, cut=True), shot(q(26, 4.2, 19), q(-60, 8, 0), travel=6.5, hold=0.4, fov=42),       # the boat, the island against the sun
        shot(q(-6.2, 3.9, 6.8), q(0.2, 1.5, 3.3), travel=0, hold=0.3, fov=42, cut=True), shot(q(-5.4, 3.6, 4.8), q(0.1, 1.6, 3.6), travel=5.4, hold=0.4, fov=44),   # the faces, lit by it
        shot(q(3.6, 3.0, 5.4), q(-300, 26, -70), travel=0, hold=0.4, fov=44, cut=True), shot(q(3.2, 3.1, 4.8), q(-300, 30, -90), travel=8.0, hold=0.6, fov=36),         # over their shoulders: it rises, and looks
        shot(q(-9, 3.0, -9), q(-300, 26, -96), travel=0, hold=0.4, fov=20, cut=True), shot(q(-9, 3.1, -9), q(-300, 25, -96), travel=6.6, hold=0.4, fov=17),
        shot(q(-4.9, 3.2, 0.9), q(-1.0, 1.7, 3.1), travel=0, hold=0.3, fov=38, cut=True), shot(q(-4.5, 3.1, 1.2), q(-1.1, 1.75, 3.0), travel=6.0, hold=0.4, fov=40),
        shot(q(16, 6.5, 14), q(-300, 20, -30), travel=0, hold=0.4, fov=50, cut=True), shot(q(15, 7.5, 13), q(-300, 12, -20), travel=11.0, hold=9.0, fov=46),
        dict(type="CutsceneCue", name="Begin", pos=(0, 0, 0), yaw=0, at=0.0, target="@EndingStage", method="begin"), dict(type="CutsceneCue", name="Rumble", pos=(0, 0, 0), yaw=0, at=9.0, target="@EndingStage", method="rumble_up", fire_on_skip=False)])
    L.node("Marker3D", q(15, 7.5, 13), **look(q(15, 7.5, 13), q(-300, 12, -20)), name="LastShot")
