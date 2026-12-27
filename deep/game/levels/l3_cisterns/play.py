"""Zones, fights, things to find, words and the two staged scenes. Every text a player can read is in this file."""
import numpy as np

import camps

WAY_UP = "Find a way up from the water"
TO_LAB = "Climb to Vance's laboratory above the Middle Pool"


def fill(L):
    L.settings["level"] = dict(theme="l3", first_objective=WAY_UP, test_loadout=dict(
        weapons=["spanner", "rivet_gun", "breacher", "grapple"], reserve=dict(rivets=48, shells=10), loaded=dict(rivet_gun=12, breacher=2), injectors=2, flares=3))
    zones(L); hooks(L); wind(L); fights(L); grounds(L); finds(L); keepsakes(L); words(L); laboratory(L); finale(L); pair(L)


def zones(L):
    Z = L.zone
    Z("Wreck", (-26, 2.5, 46), (0, 40, 72), "", music="silence", ambience="cave")
    Z("Dip", (-20, -4, 24.5), (28, 8, 46), "", music="silence", ambience="cave")
    Z("LowerPool", (-24, -4, -26), (24, 15.4, 24.4), "Lower Pool", music="calm", direct="d3_tide", ambience="cave")
    Z("Stair", (-76, -1, -40), (-24.1, 15.4, 16), "The Drowned Stair", music="calm", ambience="cave")
    Z("Choir", (24.1, 0, -52), (66, 21, 16), "The Choir", music="silence", direct="d3_stalker", ambience="cave")
    Z("MiddlePool", (-36, 15.5, -39.4), (24, 32.4, 40), "Middle Pool", music="calm", direct="d3_lab", objective=TO_LAB, ambience="cave")
    Z("BoatCamp", (-8, 16, -56), (13, 27, -39.5), "Vance's Camp", music="calm", ambience="cave")
    Z("UpperPool", (-20, 32.5, 8), (13, 52, 34), "Upper Pool", music="calm", ambience="cave")
    Z("Laboratory", (13.1, 32.5, 18), (33, 44, 35.4), "The Laboratory", music="silence", ambience="cave")
    Z("Passage", (4, 21, 35.8), (37, 38, 83), "", music="silence", ambience="cave")
    Z("BlackLake", (-50, 15, 83.2), (50, 58, 140), "", music="silence", ambience="cave")
    C = L.checkpoint
    C("Shore", 0, 5.4, 19.6, 0, size=(8, 3, 5)); C("StairFoot", -45, 8.6, -4.5, 20, size=(4, 3, 5)); C("Lance", -65, 9.9, -7, 90, size=(6, 3, 6)); C("Loft", 34.5, 11, -33, 180, size=(8, 3, 6))
    C("ChoirDoor", 27, 2.4, 6, -90, size=(4, 3, 4.5), restore_health=60.0)
    C("Terrace", -13.5, 17.8, -28, -90, size=(7, 4, 8)); C("TerraceEast", 15.4, 17.2, -34.4, 90, size=(7, 4, 6), restore_health=60.0); C("RibFoot", -22.4, 18.6, -18.9, 150, size=(5, 4, 5), restore_health=80.0); C("Camp", 2.4, 17.9, -44, 0, size=(9, 4, 7), restore_health=70.0)
    C("Gallery", 6.5, 33.2, 23.5, 0, size=(8, 4, 7)); C("LabDoor", 17.0, 33.4, 26.5, -90, size=(5, 4, 6), restore_health=60.0); C("Lake", 12.5, 23.7, 72, 160, size=(6, 5, 7), restore_health=100.0)
    M = lambda name, x, y, z, **k: L.node("ObjectiveMarker", (x, y, z), name=name, **k)
    # The hint leads to whichever way up is nearest, and never says which is best
    for name, x, y, z in (("ToStair", -24, 3, 5), ("ToChoir", 24, 3, 5.5), ("ToThreads", -8.5, 6, -13)): M(name, x, y, z, until_flag="l3_middle")
    M("ToRibs", -15.5, 19, -24, when_flag="l3_middle", until_flag="l3_upper"); M("ToCards", 23, 34.8, 19.4, when_flag="l3_upper", until_flag="puzzle_cards"); M("ToLab", 29, 34.5, 32.4, when_flag="puzzle_cards", until_flag="l3_found"); M("ToFork", 28.9, 34, 34, when_flag="l3_found", until_flag="l3_wall_open"); M("ToLake", 6, 24, 92, when_flag="l3_wall_open")
    L.node("CisternFlag", (0, 22, -27), name="AtMiddle", size=[40, 9, 24], flag="l3_middle"); L.node("CisternFlag", (0, 36, 20), name="AtUpper", size=[36, 7, 24], flag="l3_upper")


def hooks(L):
    G = lambda name, x, y, z: L.node("GrapplePoint", (x, y, z), name=name)
    G("HookFirst", -8.2, 7.8, -10.9); G("HookSecond", 7.7, 13.0, -10.0); G("HookLip", 3.4, 20.2, -17.6); G("HookPerch", -10.0, 15.5, -1.5); G("HookPerchBack", -8.6, 20.8, -17.6)
    G("HookLight", -1.6, 28.2, 0.9); G("HookWindow", -11.6, 24.2, -3.6); G("HookLedge", -11.4, 30.2, 6.4); G("HookHollow", 11.4, 5.6, -18.6)
    # Swimming and climbing links. No enemy can climb them; see _stray in cistern_ground.gd
    for a, b in (((-31, 3.8, 6), (-34, .3, 6)), ((-38.4, .3, 4), (-39.8, 5.6, 2.4)), ((-46, 9.8, -7.4), (-46, 6.4, -10.2)), ((-46, 6.4, -17.6), (-46, 10.2, -19.6))): L.link(a, b, both=True, kind="jump", enemies=False)
    L.link((-12.9, 28.9, 10.2), (-14.0, 27.0, 7.4), kind="drop", enemies=False)
    L.link((-60.2, 8.5, -8.9), (-63.2, 9.9, -7.9), both=True, kind="crawl", enemies=False)


def wind(L):
    W = lambda name, x, y, z, size, force, **k: L.node("CisternWind", (x, y, z), name=name, size=size, force=force, masks_noise=0.22, **k)
    W("WindNave", 38, 8, 4, [21, 9, 18], [0.6, 0, -2.6]); W("WindLow", 44, 8, -13.5, [8.5, 9, 17], [-1.5, 0, -6.5]); W("WindHigh", 29, 8.5, -14.5, [7, 8, 16], [0.4, 0, -6.0]); W("WindLoft", 34.5, 13.5, -31, [18, 7, 15], [0, 0, -2.4])
    W("WindPipe", 52.5, 6.6, -12, [8, 4, 6], [5.5, 0, -1.0]); W("WindRibs", -26, 25, -2, [9, 13, 38], [-0.6, 0.4, 3.0], sound=False); W("WindMouth", 27, 4.4, 5.6, [7, 4, 4.5], [4.5, 0, 0], sound=False)


def fights(L):
    E = L.encounter
    # Down at the water: things come off the walls and out of the stair once you leave the balcony
    E("ShoreFight", (-24, -3, -24), (24, 5.6, 9.5), ["skitter*2", "host, skitter", "host, skitter"], [(-27, 3.2, 5.2, -90), (17.6, 2.05, -12.6, 200), (3.2, -1.6, 17, 0), (-17.0, 2.05, 10.5, -60, "skitter")], next_when_left=1, wave_delay=5.0)
    # The threads: two that spit from their holes, each sheltering the other
    E("Threads", (-14, 4.6, -17), (13.4, 17, 3.2), [], [], [("spitter", 21.0, 8.45, -7, 90), ("spitter", -19.9, 13.0, -9, -90)])
    # The stair: drowned men on the bed of the second lock, who wake to feet
    E("Drowned", (-53, 5.5, -21), (-39.4, 14, -9.2), ["skitter*2"], [(-46.3, 11, -24, 180), (-45.5, 9.4, -6.4, 0), (-54, 6, -11.8, -90)], [("host", -48.5, 6.35, -15.5, 40), ("host", -43.8, 6.35, -11.6, 200), ("host", -46.6, 6.35, -17.0, 100)], trigger=2)
    for n in L.nodes[-1]["children"]:
        if n["type"] == "Resident": n["dormant"] = True
    # The choir: one that walks the nave, one in the loft. Neither can see
    E("Nave", (27.6, 2, -5), (49, 16, 14), [], [], [("stalker", 41.5, 3.45, 9.0, 60)], trigger=2)
    E("LoftFight", (25, 10, -39), (44, 20, -23.6), [], [], [("stalker", 38.5, 11.05, -28.0, 200)], trigger=2)
    route(L, "Nave", "NaveWalk", [(43.5, 3.4, 9.5), (46.2, 3.4, 2.5), (40.5, 3.4, -2.2), (35.2, 3.4, -1.6), (40.4, 3.4, 4.8), (37.5, 3.4, 10.5)])
    route(L, "LoftFight", "LoftWalk", [(39.8, 11, -28.0), (39.0, 11, -35.6), (30.0, 11, -34.2), (29.0, 11, -27.6)])
    # The middle terrace: a pale one tidies its south-west lip, clear of the ways round. What comes later hates it more than it hates you
    E("Keeper", (-19, 17, -38), (19, 25, -15), [], [], [("warden", -9.0, 17.85, -19.4, 60)], trigger=2)
    route(L, "Keeper", "KeeperWalk", [(-9.0, 17.8, -19.4), (-6.4, 17.8, -21.6), (-9.0, 17.8, -19.4), (-11.4, 17.8, -18.8)])
    E("TerraceFight", (-20, 16.8, -30), (-10.4, 24, -17), ["skitter*3, host", "host*2, spitter"], [(-19.6, 18.6, -21.0, -60), (-20.6, 17.7, -31.4, -60), (14.8, 17.8, -32.4, 60), (1.2, 17.9, -36.4, 180), (6.2, 14.7, -26.5, 90)], next_when_left=1, wave_delay=3.0, trigger=1, start_flag="l3_terrace_wake")
    L.node("CisternFlag", (-15.4, 20, -25), name="TerraceWake", size=[5.5, 4, 5.5], flag="l3_terrace_wake", delay=14.0)
    # The rib stair: a second pale one, old and worn. It spends half its round looking out of the lower window: go by behind it, or by the windows, or lead something to it
    E("Ribs", (-33, 17, -20), (-15, 32, 24), [], [], [("warden", -28.6, 23.75, .5, 180)], trigger=2)
    route(L, "Ribs", "RibWalk", [(-28.6, 23.7, .5), (-28.6, 24.4, 4), (-28.4, 22.1, -5.8), (-21.6, 21.6, -5.4), (-18.8, 21.5, -5.0), (-20.4, 21.5, -5.2), (-28.4, 22.1, -5.8)])
    # Nothing hunts from the rib stair's head to the lake: the gallery, the cards and Vance belong to her


def grounds(L):
    """Who keeps to their own ground, and who comes back to finish it. See cistern_ground.gd."""
    for zone, lo, hi in (("Threads", (-24, 4.8, -22), (24, 17.2, 12)), ("Nave", (24.4, 1, -26), (66, 20, 16)), ("LoftFight", (23, 9.4, -48), (46, 22, -21)), ("Keeper", (-18, 13, -39.6), (22, 30, -11)), ("Ribs", (-36, 16.4, -26), (-8, 35, 26))):
        L.node("CisternGround", tuple((a + b) / 2 for a, b in zip(lo, hi)), name=zone + "Ground", zone="@" + zone, size=[b - a for a, b in zip(lo, hi)], shy=5.0 if zone in ("Keeper", "Ribs") else 0.0, worn=.65 if zone == "Ribs" else 1.0)
    for zone in ("ShoreFight", "Drowned", "TerraceFight"):
        L.node("CisternGround", (0, 0, 0), name=zone + "Ground", zone="@" + zone, keep=False)


def route(L, zone, name, points):
    """Marker3D path under an encounter, walked by its one resident."""
    e = next(n for n in L.nodes if n.get("name") == zone and n["type"] == "EncounterZone")
    L.node("Node3D", (0, 0, 0), name=name, children=[dict(type="Marker3D", name=f"P{i}", pos=p, yaw=0.0) for i, p in enumerate(points)])
    for c in e["children"]:
        if c["type"] == "Resident": c["patrol"] = "@" + name


def finds(L):
    P = L.pickup
    # On the ways
    P("rivets", -17.4, 5.0, 60.8, 12, name="RivetsWreck"); P("shells", -9.4, 5.0, 60.2, 4, name="ShellsWreck"); P("flare", -9.0, 5.0, 57.6, 2, name="FlaresWreck")
    # For whoever missed the one in the Workings: gone when they own it. On the crate of Vance's first stop, by the only way out
    P("weapon", -16.13, 5.03, 52.83, name="BreacherSpare", item="breacher", yaw=60)
    P("rivets", 17.5, 2.05, 11.5, 18, name="RivetsShore"); P("injector", -19.4, 2.05, 11.0, 1, name="InjectorShore"); P("rivets", -28.8, 3.65, 5.2, 12, name="RivetsStair"); P("shells", -45.4, 9.6, -6.2, 4, name="ShellsStair", reach=False); P("amber", -36.6, .3, 9.4, 3, name="AmberLock", reach=False)
    P("rivets", -8.6, 5.25, -13.4, 12, name="RivetsColumn", reach=False); P("amber", 10.6, 10.66, -10.4, 3, name="AmberColumn", reach=False); P("shells", -12.6, 12.95, -1.6, 4, name="ShellsPerch", reach=False); P("amber", -13.2, 12.95, .6, 3, name="AmberPerch", reach=False)
    P("rivets", 26.4, 2.25, 6.9, 24, name="RivetsChoirDoor"); P("rivets", 44.6, 3.45, 8.4, 18, name="RivetsNave"); P("rivets", 42.6, 7.3, -19.6, 12, name="RivetsLow"); P("shells", 28.2, 8.4, -17.2, 2, name="ShellsHigh"); P("flare", 35.8, 3.45, 10.8, 2, name="FlaresNave"); P("injector", 27.7, 5.9, -10.4, 1, name="InjectorChoir"); P("amber", 44.8, 6.6, -17.0, 3, name="AmberChoir"); P("shells", 29.6, 11.05, -35.6, 6, name="ShellsLoft"); P("rivets", 40.6, 11.05, -31.4, 18, name="RivetsLoft")
    P("weapon", -69.0, 10.82, -6.6, name="ArcLance", item="arc_lance", yaw=90, reach=False); P("flare", -67.6, 11.1, -10.4, 2, name="FlaresLance", reach=False); P("amber", -63.8, 9.95, -3.6, 4, name="AmberLance", reach=False); P("rivets", -68.9, 10.82, -7.55, 12, name="RivetsLance", reach=False)
    P("rivets", 9.6, 17.85, -34.0, 18, name="RivetsTerrace"); P("shells", -16.8, 17.85, -27.8, 6, name="ShellsTerrace"); P("injector", 5.2, 14.85, -25.4, 1, name="InjectorPoolBed"); P("amber", 9.2, 14.85, -24.6, 3, name="AmberPoolBed")
    P("rivets", 15.4, 17.85, -29.6, 12, name="RivetsEast"); P("rivets", 26.0, 14.9, -44.8, 12, name="RivetsLoftOut"); P("injector", 24.8, 14.95, -45.4, 1, name="InjectorLoftOut")
    P("injector", 6.4, 17.95, -50.3, 1, name="InjectorCamp"); P("rivets", -.2, 17.95, -50.6, 18, name="RivetsCamp"); P("shells", 3.7, 17.95, -50.4, 4, name="ShellsCamp"); P("amber", -1.3, 17.95, -44.2, 4, name="AmberCamp")
    P("shells", -15.4, 21.55, -4.9, 4, name="ShellsWindow", reach=False); P("injector", -20.4, 18.1, -21.4, 2, name="InjectorRibs"); P("shells", -21.2, 18.25, -21.0, 4, name="ShellsRibs"); P("rivets", -25.0, 27.0, 13.2, 12, name="RivetsRibs"); P("amber", -14.6, 27.0, 8.4, 3, name="AmberLedge")
    P("rivets", 10.6, 33.25, 24.4, 18, name="RivetsGallery"); P("injector", 11.4, 33.25, 27.6, 1, name="InjectorGallery"); P("shells", -14.2, 33.25, 18.4, 6, name="ShellsGallery"); P("amber", 7.0, 33.25, 12.4, 3, name="AmberGallery")
    P("rivets", 26.0, 33.45, 28.2, 24, name="RivetsLab"); P("shells", 14.6, 33.45, 26.9, 8, name="ShellsLab"); P("injector", 23.0, 33.45, 22.4, 1, name="InjectorLab"); P("flare", 26.8, 33.45, 29.8, 2, name="FlaresLab")
    P("rivets", 14.0, 24.6, 69.6, 24, name="RivetsLake"); P("shells", 12.4, 24.1, 74.5, 8, name="ShellsLake"); P("injector", 9.0, 23.4, 80.5, 1, name="InjectorLake")
    # Secrets
    S = L.secret
    S("LowDoor", (17, 2, 33), (25, 7, 41), "The low door", reach=False); P("amber", 23.6, 2.45, 36.0, 5, name="AmberLowDoor"); P("shells", 19.4, 2.45, 40.0, 4, name="ShellsLowDoor")
    S("HighHollow", (10.6, 1.6, -25), (17, 6, -19.4), "Above high water", reach=False); P("amber", 14.6, 1.8, -22.8, 4, name="AmberHollow", reach=False); P("injector", 12.2, 1.8, -22.0, 1, name="InjectorHollow", reach=False)
    S("InsideLight", (-2.6, 25, -2.6), (2.6, 29.5, 2.6), "Inside the light", reach=False); P("amber", -.6, 25.5, .7, 6, name="AmberLight", reach=False)
    S("Fifth", (56, 5.6, -24), (63, 11, -17.6), "A fifth below", reach=False); P("amber", 57.4, 6.25, -19.0, 5, name="AmberFifth"); P("rivets", 61.0, 6.25, -19.6, 12, name="RivetsFifth")
    S("Drain", (-1, 26.6, 31.4), (7.6, 32, 39), "Facing the wall", reach=False); P("amber", 5.6, 27.05, 36.4, 6, name="AmberDrain", reach=False); P("shells", -.4, 27.05, 33.4, 6, name="ShellsDrain", reach=False)


def keepsakes(L):
    # Kit's kite came down the fall and lodged on the spire; its tail can be seen from the pool. The crew are where she slept.
    L.node("Pickup", (.35, 25.45, -.45), 25, name="KeepKite", kind="key", item="keep_kite", title="Kit's kite", flag_on_take="keep_kite")
    L.node("Pickup", (22.75, 2.42, 38.0), 230, name="KeepPhoto", kind="key", item="keep_photo", title="Photograph of the crew", flag_on_take="keep_photo")


def words(L):
    T = L.log
    T("CageNotice", -11.64, 6.35, 62.5, "Lift Nine: load notice", "MAXIMUM LOAD: 12 PERSONS OR 1 CART.\n\nIf the lift stops between levels, remain calm and remain seated.\n\nThere are no seats. A request has been submitted.", yaw=90, pitch=103, reach=False)
    T("LowDoorNote", 23.12, 2.472, 37.78, "Vance, on damp paper", "Slept here. Woke with the water at my chin and the door under it.\n\nEighteen seconds up, eighteen down. I have been to longer meetings, but none I minded so much.\n\nMove the bed.", yaw=20, pitch=-5, roll=1.2, reach=False)
    T("HighWater", 14.9, 1.78, -21.3, "Pencil on slate", "HIGH WATER\nHIGH WATER\nHIGH WATER\nHIGH WATER\n\nThe same line every time, to the width of the pencil. The sea outside has never once been this tidy.", yaw=-30, reach=False)
    T("RingsNote", -7.35, 18.64, -29.75, "Vance, under a lamp", "Broken pillar, middle pool. Cleaned the face with a wire brush.\n\nRings. Pale, dark, pale, dark, a thumbnail to the pair. I stopped counting at nine hundred.\n\nAsked Dunmore what kind of stone has rings. He said the expensive kind.", yaw=20)
    T("HouseRules", 5.3, 18.803, -50.65, "Rules of the house", "1. Low water, go by the floor. High water, go by the wall.\n\n2. When the air stops, so do you. The tall ones hunt by ear.\n\n3. Keep clear of the pale ones. They are tidying.\n\n4. Wash the cup.", yaw=-20)
    T("LanceSlip", -68.95, 10.82, -5.42, "Equipment slip", "ISSUED: 1 arc lance, 1 mask\nTO: Dr I. Vance\nREASON: Barnacles\n\nPencilled underneath:\nThere are no barnacles. The spark jumps four metres from one thing to the next. Eight if the first thing is wet.", yaw=80, reach=False)
    T("FifthNote", 60.2, 7.12, -21.7, "Vance, with a tuning fork", "The fork says A.\n\nThe pipe says D. A fifth below, every time.\n\nWind through a hole, naturally. It waits until I've finished.", yaw=30)
    T("CardsNote", 2.0, 27.02, 36.2, "Vance, on the floor", "I have hung the cards facing the wall.\n\nI was halfway back up before it struck me which of us that was for.", yaw=10, reach=False)
    L.log("Iri05", 44.7, 3.97, .75, recording="iri_05", yaw=100); L.log("Iri07", 4.4, 18.82, -50.9, recording="iri_07", yaw=20); L.log("Iri06", 16.75, 34.18, 31.55, recording="iri_06", yaw=170)
    L.node("CisternAnswer", (60.6, 8.2, -23.4), name="Answer", verb="Strike the tuning fork", children=[dict(type="Marker3D", name="UsePoint", pos=(-2.6, -1.7, 1.3), yaw=0)])


def shot(name, at, look, travel=3.0, hold=1.0, cut=False, fov=50.0, **k):
    return dict(type="CameraShot", name=name, pos=at, yaw=0.0, look_target="@" + look, travel=travel, hold=hold, cut=cut, fov=fov, **k)


def spot(name, x, y, z):
    return dict(type="Marker3D", name=name, pos=(x, y, z), yaw=0.0)


def laboratory(L):
    x, y, z = camps.HER; yaw = camps.HER_YAW
    at = lambda dx, up, dz: (lambda q: (q[0], y + up, q[1]))(camps.local(x, z, yaw, dx, dz))
    L.node("CisternFlag", (x - .2, y + 1.4, z - 1.2), name="AtHer", size=[3.6, 2.8, 3.6], flag="l3_at_her", together=9.0)
    L.node("Pickup", at(-.42, .0, .12), 30, name="Fork", kind="key", item="tuning_fork", title="Tuning fork", flag_on_take="l3_fork", objective_on_take="Strike the fork at the wall", needs_flag="l3_found", extra_reach=.8); L.mark("fork", x - .8, y, z - 1.4, kind="pickup")
    L.log("Iri08", *at(-.62, .0, .02), recording="iri_08", yaw=yaw + 30, reach=False)
    wx, wy, wz = camps.WALL
    L.node("CisternStrike", (wx, wy - .7, wz), camps.WALL_YAW, name="Strike", verb="Strike the tuning fork", needs_flag="l3_fork", extra_reach=1.0, children=[dict(type="Marker3D", name="UsePoint", pos=(0, 0, .9), yaw=0)])
    # cs_lab. Her back and the lit hand; the hand; only then her face; then what she was listening to, and the wall alone.
    L.node("Node3D", (0, 0, 0), name="LabMarks", children=[spot("LookHand", *at(.36, .98, -.30)), spot("LookHer", *at(.42, .72, -.12)), spot("LookFace", *at(.52, .84, -.14)), spot("LookWide", *at(.1, .75, .0)), spot("LookWall", wx + .2, wy - .1, wz)])
    L.node("Cutscene", (0, 0, 0), name="CsLab", id="cs_lab", flag_after="l3_found", children=[
        shot("A", at(2.4, 1.5, 1.7), "LookHer", 0, .6, True, 44), shot("B", at(1.35, 1.2, 1.15), "LookHand", 5.4, .4, False, 38),
        shot("C", at(-.25, 1.22, .32), "LookHand", 0, .4, True, 38), shot("D", at(-.05, 1.16, .22), "LookHand", 3.4, .2, False, 34),
        shot("E", at(-1.15, 1.1, 1.75), "LookFace", 0, .5, True, 40), shot("F", at(-.8, .95, 1.05), "LookFace", 5.2, .4, False, 34),
        shot("G", at(-1.7, 1.5, 2.2), "LookWide", 0, .4, True, 50), shot("H", at(-.9, 1.45, 3.0), "LookWall", 5.0, 14.0, False, 46)])


def finale(L):
    # The strip along the water, not the mouth of the passage; and only for somebody who looks out from there, or stays right at the water
    L.node("CisternFlag", (3.5, 24, 95.25), name="AtLake", size=[45, 10, 13.5], flag="l3_lake", together=26.0, gaze=1.2, stay=10.0, brink=3.75)
    ways = [("InWest", -40.5, 24.1, 102, -60), ("InEast", 40.5, 24.1, 102, 60), ("InWest2", -34, 23.7, 98, -60), ("InEast2", 34, 23.7, 98, 60)]
    L.node("CisternFinale", (0, 0, 0), name="Finale", eye="@Eye", stand="@Stand", children=[dict(type="Marker3D", name=n, pos=(x, y, z), yaw=float(a)) for n, x, y, z, a in ways] + [
        dict(type="Node3D", name="Way", pos=(0, 0, 0), yaw=0.0, children=[spot("Out", 27.6, 30.2, 51)]), spot("Watch", 3.0, 24.3, 95.5)])
    L.node("EncounterZone", (0, 27, 92), name="Stand", size=[70, 10, 18], trigger=2, waves=["skitter*2", "skitter*2, host", "host*2, skitter", "skitter*3, host", "host*2, skitter*2"], next_when_left=1, wave_delay=3.5, min_distance=9.0,
        children=[dict(type="SpawnPoint", name=f"Spawn{i}", pos=(x, y - 27, z - 92), yaw=float(a)) for i, (_, x, y, z, a) in enumerate(ways)])
    for n, x, y, z, a in ways[2:]: L.mark(n, x, y, z, kind="encounter")
    # cs_eye. Start on black water; keep the whole height of her out of frame until the lid is up; end small.
    L.node("Node3D", (0, 0, 0), name="EyeMarks", children=[spot("LookSlit", 0, 36, 119), spot("LookEye", 0, 35.0, 119), spot("LookWater", 0, 28, 119), spot("LookPupil", 0, 36.6, 119), spot("LookLow", 0, 32.0, 119)])
    L.node("Cutscene", (0, 0, 0), name="CsEye", id="cs_eye", flag_after="revealed", children=[
        shot("A", (4.5, 24.9, 88.0), "LookWater", 0, 2.6, True, 48), shot("B", (3.0, 24.3, 95.5), "LookEye", 6.4, 5.0, False, 72),
        shot("C", (-5.5, 31.0, 101.0), "LookPupil", 0, 1.0, True, 56), shot("D", (-1.5, 34.6, 106.0), "LookPupil", 13.0, 2.0, False, 44),
        shot("E", (15.5, 24.1, 90.5), "LookLow", 0, 1.0, True, 58), shot("F", (9.5, 23.75, 87.0), "LookLow", 14.0, 20.0, False, 54)])


def pair(L):
    """What two players have and one has not (deep/docs/COOP_STORY.md, section 12)."""
    # The Lock-keepers: four hand pumps between the shafts of the Drowned Stair (pair_locks.gd)
    L.node("PairLocks", (0, 0, 0), name="PairLocks", groups=["coop_only"])
    # The Threads: Vance's lamp on the shore, a mirror on the terrace, steps and curtains that fear their light (pair_threads.gd)
    L.node("PairThreads", (0, 0, 0), name="PairThreads", groups=["coop_only"])
    # The Choir: two boards of pipes to listen at and to knock on, and threads across both galleries (pair_choir.gd)
    L.node("PairChoir", (0, 0, 0), name="PairChoir", groups=["coop_only"])
