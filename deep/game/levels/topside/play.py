"""Everything that acts: where you start, zones, three fights, things to find, words, the two staged scenes. Every text a
player can read is in this file or listed in deep/docs/levels/topside.md."""
import math

import land

SMOKE = "Follow the smoke"


def shot(name, eye, to, **k):
    d = [b - a for a, b in zip(eye, to)]
    return dict(type="CameraShot", name=name, pos=eye, yaw=math.degrees(math.atan2(-d[0], -d[2])), pitch=math.degrees(math.atan2(d[1], math.hypot(d[0], d[2]))), **k)


def build(L):
    L.settings["level"] = dict(theme="topside", first_objective=SMOKE, intro_cutscene="cs_topside", test_loadout=dict(
        weapons=["spanner", "rivet_gun", "breacher", "arc_lance", "grapple"], reserve=dict(rivets=48, shells=10), loaded=dict(rivet_gun=12, breacher=2), injectors=2, flares=3))
    puzzles(L); zones(L); fights(L); finds(L); words(L); actors(L); scenes(L)


def puzzles(L):
    from buildings import DOOR
    L.puzzle("lens", *DOOR, 0, lamp=False); L.light("caged", 61.55, 44.0, -90.95, color="ffc04a", energy=2.6, reach=7)
    # The stones are read with the rising sun behind you: in from the east
    x, z = land.RING; L.puzzle("ring", x + 8, L.land.at(x + 8, z), z, 90, lamp=False); L.light("caged", x + 9, L.land.at(x + 9, z - 2.2) + 1.5, z - 2.2, color="ffc04a", energy=2.2, reach=6)
    L.node("TopsideLens", (60, 43.5, -96), name="Lens")


def zones(L):
    Z = lambda n, lo, hi, title="", **k: L.zone(n, lo, hi, title, **{"music": "calm", "ambience": "amb_topside", **k})
    Z("Island", (-130, -8, -170), (130, 95, 170)); Z("Shore", (76, -6, 32), (126, 15, 95), "Topside")
    Z("Strand", (84, -6, -6), (126, 14, 31.9), direct="dt_camp"); Z("CampZone", (88, -5, -48), (126, 13, -6.1), "The Beach Camp")
    Z("Yard", (22, 12, -27), (72, 45, 47), "Station Nine", music="tense"); Z("LightHill", (44, 20, -112), (80, 60, -70), "The Lighthouse")
    Z("Village", (-62, 24, -106), (-26, 50, -70), "The First Houses"); Z("KiteHill", (30, 20, 88), (52, 50, 114), "Kite Hill")
    Z("RigZone", (-72, 22, 50), (-38, 60, 84), "Relief Bore 1", music="tense"); Z("WestEdge", (-86, 18, -20), (-60, 45, 6), "", music="silence")
    Z("Crater", (-20, 40, 4), (12, 70, 34), "The Blowhole", music="silence", direct="dt_blowhole")
    C = L.checkpoint; g = L.land.at
    C("Camp", 100, g(100, -10), -10, 0, size=(12, 4, 6)); C("RoadTop", 64, g(64, 4), 4, 90, size=(6, 4, 14)); C("LampFoot", 61, g(61, -86), -86, 0, size=(10, 4, 5)); C("Houses", -36, g(-36, -97), -97, 60, size=(8, 4, 8))
    C("SouthRoad", 62, g(62, 57), 57, 160, size=(10, 4, 5)); C("RigEdge", -44, g(-44, 82), 82, 60, size=(8, 5, 8)); C("WestRoad", -38, g(-38, -30), -30, -170, size=(8, 4, 5)); C("Lip", -13.5, g(-13.5, 18.5), 18.5, -90, size=(5, 5, 6))
    for x, z in ((94, 3), (84, 10), (68, -24), (75, -52), (47, -109), (22, -123), (-28, -112), (-48, -62), (-33, -12), (64, 46), (54, 69), (18, 109), (-32, 95), (-48, 42), (-34, 20), (8, 20), (-68, -8)): L.mark(f"way {x} {z}", x, g(x, z), z)


def fights(L):
    g = L.land.at; at = lambda x, z, yaw, *k: (x, g(x, z) + 0.45, z, yaw, *k)     # the rock is coarser than the land it was cut from
    # 1. The yard: four asleep in the sunshine, and room to go round them
    L.encounter("YardFight", (34, 14, -24), (62, 26, 6), waves=["skitter*2"], next_when_left=1, min_distance=9.0, residents=[("host", 47, g(47, -14), -14, 30), ("host", 41, g(41, -3), -3, -60)],
        spawns=[at(36.5, -22, 30), at(60, -21, -40), at(35, 4, 90), at(53, 4.5, 0)], flag_on_complete="topside_yard", wake_residents=False)
    # 2. The saddle: they are after somebody small
    x, z = land.SADDLE; L.encounter("BiscuitFight", (x - 10, 40, z - 12), (x + 9, 52, z + 10), waves=["skitter*2", "skitter*2, host"], next_when_left=1, wave_delay=4.0, min_distance=6.0,
        spawns=[at(x - 7.5, z - 5, -90), at(x + 6, z - 7, 40), at(x - 6, z + 9.5, -150), at(x + 7.5, z + 1.5, 90)], flag_on_complete="topside_saddle")
    # 3. The drill, the hard one
    x, z = land.RIG; L.encounter("RigFight", (x - 11, 26, z - 11), (x + 10, 44, z + 11), waves=["skitter*2, host", "host, spitter", "skitter*3, host, spitter"], next_when_left=1, wave_delay=4.0, min_distance=8.0,
        residents=[("host", x - 3.5, g(x - 3.5, z + 3), z + 3, 40)], spawns=[at(x - 10, z + 7, -60), at(x + 9, z + 9.5, 60), at(x + 10, z - 8, 120), at(x - 10, z - 8, -130), at(x + 1, z + 12.5, 10)], flag_on_complete="topside_rig", nightmare_waves=["host*2, spitter*2"])


def finds(L):
    g = L.land.at; P = lambda kind, x, z, n=None, up=0.0, **k: L.pickup(kind, x, g(x, z) + up, z, n, **k)
    P("rivets", 102.6, 26.2, 12, 0.02); P("shells", 97.2, -24.4, 4, 0.02); P("injector", 95.2, -26.8, None, 0.5, reach=False); P("rivets", 58, 8, 18); P("shells", 38.2, -21.5, 4); P("flare", 66.5, 30, 2); P("rivets", 62.6, -81.5, 12)
    P("injector", -40.0, -84.5, None); P("rivets", -46.2, -38, 14); P("shells", -34.5, -6, 4); P("rivets", 44.5, 96.5, 12); P("injector", -40.5, 79.0, None); P("rivets", -44.0, 74.5, 20); P("shells", -60.5, 77.0, 6); P("rivets", -37.5, 31.0, 14); P("rivets", -18.5, 19.5, 18)
    # The one lance lies off the way in the Cisterns. Whoever has it will not see this one, on the crate by Olwen's stove
    P("weapon", land.CAMP[0] - 2.1, land.CAMP[1] - 2.55, None, 0.9, name="ArcLance2", item="arc_lance", yaw=30, still=True)
    # In the middle of both ways to the saddle: people come to that fight hurt
    P("injector", -41.4, 25.2, None); P("injector", -38.2, 19.6, None); P("injector", -31.6, -6.0, None)
    P("amber", 84.5, 73, 15); P("amber", 28, 103, 10); P("amber", -58, -90.5, 15); P("amber", -55, 71.5, 40, name="RigAmber")
    # Secrets
    S = lambda n, x, z, title, s=(3, 3, 3): L.secret(n, (x - s[0] / 2, g(x, z) - 0.6, z - s[2] / 2), (x + s[0] / 2, g(x, z) + s[1], z + s[2] / 2), title)
    L.secret("SeaCave", (58, 0, 87), (64, 4, 93.5), "The Sea's Own Room"); L.pickup("amber", 60, 0.95, 89.6, 40, name="CaveAmber"); L.pickup("flare", 61.8, 0.9, 91.4, 2, name="CaveFlares")
    S("QuietBench", -72, -8, "Nothing At All"); S("BathView", -14.5, 109.5, "Bath With a View"); S("HutFloor", -49.5, -92.5, "Somebody's Good Place", (4, 3, 4)); L.pickup("amber", -50.4, g(-49.5, -92.5) + 0.05, -93.4, 25, name="HutAmber")
    L.secret("Windpipe", (71, 1.6, 54.5), (76.5, 5.5, 60.5), "How You Got Here"); L.pickup("amber", 73.4, 2.4, 56.6, 20, name="PipeAmber"); L.secret("Lip", (6, 53.5, 17.5), (11, 59, 23), "The Best Seat")


def words(L):
    g = L.land.at; T = lambda n, x, z, title, text, up=0.0, **k: L.log(n, x, g(x, z) + up, z, title, text, **k)
    T("Bottle", 98.6, 48.4, "Paper in a bottle", "HELLO. IF YOU FIND THIS I AM ON AN ISLAND. IT IS A GOOD ISLAND. YOU DO NOT NEED TO COME AND GET ME I AM ONLY SEEING HOW FAR THE BOTTLE GOES.\n\nLOVE, KIT (9)\n\nP.S. IT WENT FOUR FEET.", 0.05)
    T("Posts", 69.0, -25.2, "Surveyor's field book", "12 March. Post 7 has moved two metres east.\n\n13 March. Checked the post. The post has not moved. Checked the hill.\n\n14 March. I have told Mr Lamb the post moved.", 0.05)
    T("Match", 26.8, 107.0, "Day Shift 3, Night Shift 3", "Match abandoned at 70 minutes. The Night Shift say their goal was over there when they started.\n\nThe referee has measured it and the Night Shift are correct.\n\nThere will be no more football until somebody can explain the pitch.", 0.05)
    T("Lamp", 56.96, -93.18, "Keeper's log, the lighthouse", "Head office say we can put the light out. No rocks left, they say.\n\nThere never were any rocks.\n\nWhat the ships hit, in the old days, was always somewhere else by morning.", 0.02)
    x, z = land.HUTS; T("Carving", x - 0.6, z - 7.05, "The carved stone", "The island from above. The bay, the long hill, the two horns to the north.\n\nWhere the crater is, a closed eye. Under it a row of people holding hands.\n\nNobody looks worried.", 0.52, reach=False)
    x, z = land.KITE; T("KiteNote", x + 0.15, z - 1.05, "Pinned under a stone", "Keep the string steep and steady. K.", 0.05)
    x, z = land.RIG; T("Bore", x + 5.4, z + 6.0, "Relief Bore 1: drill record", "40 m. Good going. Hard, then soft, then hard.\n41 m. Struck water. Water is warm.\n41 m. Water is red. Iron, says Mr Lamb.\n41 m. The hill jumped. All stop.\n\nMr Lamb says resume.\n\nMr Lamb was sick behind the generator and then said resume.", 0.6, reach=False)


def actors(L):
    from buildings import MARKS
    g = L.land.at; X, Z = land.CAMP; M = lambda who, dx, dz, yaw, **k: L.node("SurvivorMark", (X + dx, g(X + dx, Z + dz), Z + dz), yaw, name=who.capitalize(), who=who, **k)
    # Olwen has her back to you and a ladle in the pot
    M("olwen", -1.12, -1.53, -38, pastime="work", turn=125.0); M("kit", 3.6, 11.0, -120); M("lamb", 8.0, -8.6, -95); M("dobbs", -6.3, -7.6, 105); M("anselm", -1.6, 3.0, -120)
    L.pickup("key", X + 1.3, g(X + 1.3, Z + 3.4) + 0.03, Z + 3.4, name="Rope", item="rope", title="Rope", flag_on_take="topside_rope")
    L.node("TopsideNellie", (112, -2.45, 27), -8, name="Nellie"); L.node("Marker3D", (103.5, 3.12, 17.6), name="WinchPost"); L.piece("barrel", 101.8, 3.1, 17.8, 0)
    x, z = land.KITE; L.node("TopsideKite", (x, g(x, z), z), name="Kite")
    x, z = land.CRATER; L.node("TopsideBlowhole", (x, land.CRATER_FLOOR, z), name="Blowhole")
    x, z = land.SADDLE; L.node("Marker3D", (x + 1.4, g(x + 1.4, z + 0.9), z + 0.9), 35, name="Trapped"); L.node("Interactable", (x + 0.85, g(x + 0.85, z + 2.35) + 1.0, z + 2.35), name="Lift", verb="Lift the mast", hold_time=2.2, once=True, enabled=False, extra_reach=0.6)
    # For two, a bar at each end of it (pair_mast.gd; deep/docs/COOP_STORY.md, section 13)
    L.node("PairMast", (0, 0, 0), name="PairMast", groups=["coop_only"])
    x, z = land.RIG; L.node("Interactable", (x + 1.0, g(x, z) + 1.3, z + 0.9), name="DrillStop", verb="Draw the drill out of her", hold_time=2.5, once=True, needs_flag="topside_rig", locked_text="Clear the drill site first", extra_reach=0.5)
    # Things for Biscuit: worth pointing at, and worth a sniff
    for n, x, z, flag in (("Bath", -14.5, 109.5, ""), ("Hut", -49.5, -92.5, ""), ("Seat", 8.0, 19.5, ""), ("West", -71, -8, ""), ("KiteString", 40, 100, "topside_kite"), ("Eye", -44.6, -95.2, "")): L.node("Marker3D", (x, g(x, z) + 0.4, z), name="Spot" + n, groups=["biscuit_spot"], meta=dict(flag=flag))
    for i, (x, z) in enumerate(((29.5, 95), (-39, -44), (52, 73), (-44, -88), (-16.8, 16.6), (-34, -14), (9.5, 24.5), (-52, 60), (24, -118))): L.node("Marker3D", (x, g(x, z) + 0.3, z), name=f"Likes{i}", groups=["biscuit_likes"])
    O = lambda n, x, z, until, when="", up=1.5: L.node("ObjectiveMarker", (x, g(x, z) + up, z), name="Aim" + n, active=True, until_flag=until, **({"when_flag": when} if when else {}))
    O("Camp", X, Z, "topside_rope"); O("Lamp", 60, -90, "puzzle_lens", "topside_rope", 16.0); O("Drill", *land.RIG, "topside_drill", "topside_rope", 6.0); O("Saddle", *land.SADDLE, "topside_biscuit", "topside_open"); O("Hole", *land.CRATER, "", "topside_biscuit")


def scenes(L):
    g = L.land.at
    L.node("Cutscene", (0, 0, 0), name="CsTopside", id="cs_topside", children=[
        shot("A", (99.6, g(99.6, 61.4) + 0.24, 61.4), (118, 13.5, 53), hold=5.0, fov=66), shot("B", (99.6, g(99.6, 61.4) + 0.42, 61.4), (150, 2.0, 45), travel=5.0, hold=2.5, fov=62),
        shot("C", (107.5, g(107.5, 47) + 1.0, 47), (97, 2.6, 0), cut=True, hold=1.0, fov=50), shot("D", (108.5, g(108.5, 42) + 1.5, 42), (90, 10.0, -20), travel=5.5, hold=1.5, fov=52),
        shot("E", (101, g(101, 61) + 1.5, 61), (150, 5.0, 40), cut=True, hold=5.0, fov=70)])
    x, z = land.SADDLE; bx, bz = x + 1.4, z + 0.9; y = g(bx, bz)
    L.node("Cutscene", (0, 0, 0), name="CsBiscuit", id="cs_biscuit", flag_after="topside_biscuit", children=[
        shot("A", (bx - 2.6, y + 0.55, bz + 1.6), (bx, y + 0.35, bz), hold=4.5, fov=38), shot("B", (bx - 2.0, y + 0.45, bz + 1.9), (bx, y + 0.35, bz), travel=6.0, hold=3.0, fov=32),
        shot("C", (bx + 1.7, y + 0.8, bz + 2.4), (bx - 0.2, y + 0.4, bz + 0.1), cut=True, hold=6.0, fov=40), shot("D", (bx - 3.4, y + 1.6, bz + 3.4), (bx + 0.6, y + 0.9, bz - 1.0), cut=True, hold=2.0, fov=52), shot("E", (bx - 4.4, y + 2.2, bz + 4.0), (bx + 6, y + 2.6, bz - 6), travel=6.0, hold=3.0, fov=58)])
