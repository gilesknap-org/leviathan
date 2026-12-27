"""What happens in the Heights. Prose is listed in the level's doc. Script: heights.gd."""
import math

import numpy as np

import dress
import golf
import rides
from make import ball, box, rod
from palette import M
from front import GATE, HELTER_LADDER, SLIDE
from town import G, T

SWANS = [[-12, 18.4], [-3, 21.5], [-1, 29], [-4, 37], [-13, 41], [-24, 40.5], [-30, 39.5], [-37.5, 39.3], [-42.8, 37.8], [-43.9, 34.8], [-43.2, 31.8], [-37.5, 30.2], [-30, 29.9], [-24, 29.5], [-20, 24.5], [-17, 19.6]]


def fight(L, name, lo, hi, waves=(), spawns=(), residents=(), **fields):
    """An encounter whose residents may carry fields: (id, x, y, z, yaw, {field: value}). An id with a capital is a class of this level."""
    c = (np.array(lo, float) + np.array(hi, float)) / 2; rel = lambda p: (np.array(p, float) - c + (0, 0.05, 0)).tolist()
    kids = [dict(type="SpawnPoint", name=f"Spawn{i}", pos=rel(s[:3]), yaw=s[3], **({"kinds": s[4]} if len(s) > 4 else {})) for i, s in enumerate(spawns)]
    for i, r in enumerate(residents):
        more = r[5] if len(r) > 5 else {}
        kids.append(dict(type=r[0], name=more.pop("name", r[0]), pos=rel(r[1:4]), yaw=r[4], **more) if r[0][0].isupper() else dict(type="Resident", name=f"{r[0].capitalize()}{i}", enemy=r[0], pos=rel(r[1:4]), yaw=r[4], **more))
    L._box("EncounterZone", name, lo, hi, "encounter", False, waves=list(waves), children=kids, **fields)
    for s in spawns:
        L.mark("", *s[:3], kind="encounter")


def build(L, B):
    L.settings["level"] = dict(theme="heights", first_objective="See the sea", test_loadout=dict(weapons=["spanner", "rivet_gun"], reserve=dict(rivets=40), loaded=dict(rivet_gun=12), injectors=2, flares=2))
    L.start(82, 0, 0, yaw=90)
    zones(L); machines(L); fights(L); things(L, B); toys(L, B); light(L); story(L)


def zones(L):
    L.zone("ZonePassage", (60, -1, -4), (84, 5, 4), "", ambience="amb_heights", music="silence")
    L.zone("ZoneProm", (-54, -1, -7), (60, 12, 6.2), "Halden Heights", music="calm", ambience="amb_heights", direct="dh_tokens", set_flag="heights_seen")
    L.zone("ZonePlaza", (-54, -1, 6.2), (-9.6, 12, 13), music="calm", ambience="amb_heights")
    L.zone("ZoneBeach", (-60, -3, 6.2), (62, 8, 25), music="calm", ambience="amb_heights")
    L.zone("ZonePier", (3, -0.2, 7.6), (39, 8, 22), "The Pier", music="calm", ambience="amb_heights")
    L.zone("ZoneArcade", (6, 0, 22), (38, 6, 42), "Amusements", ambience="amb_arcade", music="silence")
    L.zone("ZoneUnder", (2, -3, 20), (39, 0.2, 44), ambience="amb_heights", music="silence")
    L.zone("ZoneGolf", (14, 0, -31), (50.5, 9, -7.6), "Nine Holes", music="calm", ambience="amb_heights")
    L.zone("ZoneLove", (-50, -2, 25), (-24, 5, 44), "Tunnel of Love", ambience="amb_heights", music="tense")
    L.zone("ZoneCrescent", (-40, 3, -34), (13, 9, -14), "Haldie Crescent", music="calm", ambience="amb_heights")
    L.zone("ZoneBackstage", (-36, -1, -44), (52, 14, -34.5), ambience="amb_mine", music="silence")
    for name, p, flag in (("Arcade", (18, 2, 22), "heights_arcade_done"), ("Golf", (23.6, 2, -24.6), "puzzle_railway"), ("Lake", (-34, 1.2, 35), "heights_token_lake")):
        L.node("ObjectiveMarker", p, name="Bearing" + name, when_flag="heights_seen", until_flag=flag)
    L.node("ObjectiveMarker", (57, 1.5, 0), name="BearingSea", until_flag="heights_seen")
    L.node("ObjectiveMarker", (20.5, 2.3, 38.7), name="BearingCage", when_flag="heights_arcade_done", until_flag="heights_token_arcade")
    L.node("ObjectiveMarker", (26.7, 1.75, -23.1), name="BearingWindow", when_flag="puzzle_railway", until_flag="heights_token_golf")
    L.node("ObjectiveMarker", (6, 1.4, -1.5), name="BearingParade", when_flag="heights_all_tokens", until_flag="heights_parade_done")
    L.node("ObjectiveMarker", (81.6, 1.5, 0), name="BearingOut", when_flag="heights_parade_done")


def machines(L):
    """Everything that moves or keeps score."""
    L.node("HeightsSky", (0, 0, 0), name="Sky", rooms=[
        dict(lo=[60, -1, -5], hi=[86, 5, 5], sun=0.0, ambient="ffdba8", energy=0.35, fog="6a5a48", density=0.004, mist=0.004, exposure=1.0),
        dict(lo=[6, 0.3, 22.2], hi=[38, 5.7, 41.8], sun=0.0, ambient="7b3cff", energy=0.42, fog="3a0f6a", density=0.012, mist=0.012, exposure=1.05),
        dict(lo=[-49.7, -2, 25.3], hi=[-24.3, 4.6, 43.7], sun=0.0, ambient="b0306e", energy=0.3, fog="4a0c33", density=0.022, mist=0.02, exposure=1.05),
        dict(lo=[-36, -1, -44], hi=[52, 15, -35.6], sun=0.0, ambient="8fa0b8", energy=0.4, fog="2c3038", density=0.006, mist=0.006, exposure=1.0),
        dict(lo=[16.6, 0.4, -34.9], hi=[30.6, 5.7, -24.9], sun=0.0, ambient="ffe9c0", energy=0.7, fog="ffe9c0", density=0.001, mist=0.001, exposure=1.0),
        dict(lo=[-20, 3.3, -31], hi=[-12.6, 6.4, -24.1], sun=0.15, ambient="ffd2b0", energy=0.55, fog="ffd2b0", density=0.002, mist=0.001, exposure=1.0)])
    hx, hy, hz = rides.HUB
    L.node("HeightsWheel", rides.HUB, name="Wheel", booth=[-36.0 - hx, -hy, 6.0 - hz])
    L.node("HeightsMachine", (-28.9, 1.15, 4.4), 0, name="Ponies", what="ponies", centre=list(rides.CAROUSEL), reach=[4.6, 3, 4.6])
    L.node("HeightsMachine", (27.4, 1.25, 5.0), 0, name="Rink", what="rink", centre=[35, 0.3, 11.5], reach=[6.5, 2.5, 5.0])
    L.node("HeightsSwans", (0, 0, 0), name="Swans", path=SWANS)
    L.node("HeightsGolf", (0, 0, 0), name="Course", holes=golf.data())
    L.node("HeightsGallery", (32, 1.75, 28.4), 180, name="GalleryGame")
    L.node("HeightsStrength", (52, 1.0, -4.85), 0, name="Strength", foot=[0, -0.1, -1.05])
    L.node("HeightsCableCar", (6, T, -31.05), name="CableCar")
    L.node("HeightsGate", (GATE, 0, 0), name="Gate"); L.node("TriggerVolume", (81.7, 1.5, 0), name="WayOut", size=(4.2, 3, 7.6), monitoring=False)
    # Up the stairs again later, to look round: one stands here, and the plate by the door leads down again
    L.checkpoint("CheckStairs", 81.6, 0, 0, yaw=90, size=(2, 3, 2), monitoring=False)
    L.node("WayBack", (83.665, 1.46, 0.6), 90, name="ToKettle", to="kettle", arrive="Play/StopStaff", stop="Play/CheckStairs", verb="to go down to the Kettle")
    L.node("Node3D", (0, 0, 0), name="SkyDoor", children=[dict(type="AnimatableBody3D", name="SkyPanel", pos=(42, 0.6, -31.75), yaw=0, collision_layer=1, collision_mask=0, sync_to_physics=False)])
    for i, (x, y, z, yaw, k) in enumerate(dress.CABINETS):
        first = all(c[4] % 6 != k % 6 for c in dress.CABINETS[:i])               # one of each game talks back, and says what is on its own sign
        says = ["High score: 99,999. Yours: 0", "Your lunch has been taken", "Game over. Back to work", "", "Please queue behind yourself", "The lift is not a toy. This is"][k % 6] if first else ""
        L.node("HeightsCabinet", (x, y, z), yaw + 180, name=f"Cabinet{i}", game=k % 6, tint=["ff5fa8", "5affb0", "ffd23f", "5ad1ff", "c08bff", "ff8420"][k % 6], says=says)
    L.node("HeightsGulls", (-4, 9.5, 14), name="GullsBeach"); L.node("HeightsGulls", (30, 11, 6), name="GullsPier", count=5, speed=0.7)


def fights(L):
    # The arcade: the ducks stop, the lights go, and something else starts moving. heights.gd starts it.
    fight(L, "FightArcade", (6.5, 0.6, 22.5), (37.5, 5, 41.5), ["skitter*3", "host, skitter*2"], [(36.4, 0.65, 40.9, 90), (15.0, 0.65, 40.4, 0), (7.4, 0.65, 32.0, -90), (24.6, 0.65, 40.4, 0)], trigger=2, flag_on_complete="heights_arcade_done", next_when_left=1)
    # The tunnel: one stalker, on the island when you arrive
    L.node("Marker3D", (-34, 0.19, 35), name="LoveWalk", children=[dict(type="Marker3D", name=f"W{i}", pos=p, yaw=0) for i, p in enumerate(((5.6, 0, -1.4), (-5.6, 0, -1.4), (-5.8, 0, 1.6), (5.6, 0, 1.6)))])
    fight(L, "FightLove", (-49.5, -2, 25.5), (-24.5, 4.4, 43.5), (), [], [("stalker", -30, 0.19, 36.2, 90, dict(patrol="@LoveWalk"))], flag_on_complete="heights_love_quiet")
    # The parade
    fight(L, "FightParade", (-34, -0.5, -6.4), (44, 9, 6), [], [(16, 0, -5.9, 180), (-26, 0, 5.2, 0), (21, 0, 4.0, 0), (-9, 0, -5.6, 180), (2.8, T, -17, 180)], [("HeightsHaldie", -31.5, 1.2, -10.6, 180, dict(name="Haldie"))], trigger=2)
    L.node("HeightsParade", (0, 0, 0), name="Parade", haldie="@Haldie", fight="@FightParade")
    L.node("TriggerVolume", (6, 1.4, -1.5), name="ParadeCue", size=(15, 3.4, 10))
    # Small ones that guard something, and one dinner guest
    fight(L, "FightUnder", (6, -2, 28), (24, 0.2, 40), (), [], [("skitter", 11, -1.5, 35, 0, dict(dormant=True)), ("skitter", 15.5, -1.5, 33, 90, dict(dormant=True))])
    fight(L, "FightDinner", (-23.8, T, -30.8), (-16.2, T + 2.8, -24.3), (), [], [("host", -21.75, T, -28.2, -90, dict(dormant=True))])
    # Who keeps to their own ground, whatever they hear from the attractions, and who comes back to finish it
    for zone, lo, hi in (("FightLove", (-49.8, -2.4, 25.2), (-24.2, 5, 43.8)), ("FightUnder", (4, -3, 21), (39, 0.45, 43)), ("FightDinner", (-24.2, T - 0.2, -31.2), (-15.8, T + 3, -18.5))):
        L.node("CisternGround", tuple((a + b) / 2 for a, b in zip(lo, hi)), name=zone + "Ground", zone="@" + zone, size=[b - a for a, b in zip(lo, hi)])
    L.node("HeightsGround", (0, 0, 0), name="FightParadeGround", zone="@FightParade", keep=False)
    L.node("HeightsGround", (22, 3.0, 32), name="FightArcadeGround", zone="@FightArcade", keep=False, pen=[32.4, 5.4, 20.4])
    L.checkpoint("CheckGate", 57.5, 0, 0, yaw=90, size=(3, 3, 5)); L.checkpoint("CheckTea", -8.3, 0, -9.6, yaw=180, size=(5, 3, 4), restore_health=70)
    L.checkpoint("CheckPier", 18, 0.6, 18.6, yaw=180, size=(7, 3, 3)); L.checkpoint("CheckLake", -12, -0.22, 15.8, yaw=180, size=(4, 3, 2.6)); L.checkpoint("CheckGolf", 21, 0.6, -10.6, yaw=0, size=(4, 3, 3), restore_health=60)
    L.checkpoint("CheckParade", 14.5, 0, 0, yaw=90, size=(3, 3, 11), needs_flag="heights_all_tokens", restore_health=100)
    for i, (x, z) in enumerate(((-19.4, -5.4), (-3.4, 5.4), (10.4, -6.0), (21.4, 4.4))):
        L.node("HeightsFireworks", (x, 0, z), 20 * i, name=f"Fireworks{i}")


def keepsakes(L, B):
    """Two for the shelf in the Kettle; the third is on the gramophone. Keepsake hides the mesh once it is taken."""
    m = B("keep_stamp", solid=False); x, y, z = -7.7, T + 0.815, -28.6; box(m, "navy", (x - 0.09, y, z - 0.07), (x + 0.09, y + 0.012, z + 0.07), 0.004); box(m, "white", (x - 0.05, y + 0.012, z - 0.04), (x + 0.05, y + 0.016, z + 0.04), 0.0); box(m, "coral", (x - 0.042, y + 0.016, z - 0.033), (x + 0.042, y + 0.018, z + 0.033), 0.0); ball(m, "butter", 0.018, (x, y + 0.018, z), (1, 0.2, 1), 1)
    L.node("Keepsake", (x, y + 0.05, z), name="Stamp", flag="keep_stamp", shown="air__keep_stamp", verb="Take Mr Lamb's rubber stamp"); L.mark("stamp", x, y, z, kind="pickup")
    m = B("keep_darts", solid=False); x, y, z = 31.0, 1.5, 41.4; s = B("arcade", "wood"); box(s, "timber", (x - 0.35, y - 0.08, z - 0.2), (x + 0.35, y - 0.03, z + 0.3), 0.01); m.cyl(M("timber"), 0.13, 0.05, (x, y - 0.03, z), seg=16)
    for i in range(3):
        q = np.array([x - 0.06 + 0.06 * i, y + 0.02, z + 0.03 * (i % 2)]); rod(m, "brass", q, q + (0.01, 0.09, 0), 0.008, 6); rod(m, ["red", "jade", "navy"][i], q + (0.01, 0.09, 0), q + (0.02, 0.16, 0), 0.016, 5)
    L.node("Keepsake", (x, y + 0.08, z), name="Darts", flag="keep_darts", shown="air__keep_darts", verb="Take the darts, one careful owner"); L.mark("darts", x, y, z, kind="pickup")


def stand(B, x, y, z, top):
    """A small lectern: somewhere for a book to lie."""
    a = B("stands", solid=False); a.lathe(M("jade"), [(0, 0), (0.18, 0), (0.18, 0.03), (0.035, 0.07), (0.035, top - y - 0.01), (0, top - y - 0.01)], (x, y, z), seg=10, wear=0.2); box(a, "timber", (x - 0.2, top - 0.03, z - 0.16), (x + 0.2, top, z + 0.16), 0.008)


def things(L, B):
    stand(B, -34.6, 0.01, -12.9, 0.9); stand(B, -29.0, 0.19, 34.7, 1.0); stand(B, -6.6, T + 0.03, -28.6, T + 0.8)
    for x, z, lo, hi in ((20.5, 38.7, 1.67, 1.84), (26.7, -23.1, 1.57, 1.64), (-34, 35, 1.12, 1.24)):       # each token stands on a pin
        B("stands", solid=False).lathe(M("brass"), [(0, 0), (0.07, 0), (0.05, 0.02), (0.012, 0.03), (0.012, hi - lo), (0, hi - lo)], (x, lo, z), seg=10, wear=0)
    L.node("HeightsToken", (20.5, 1.95, 38.7), name="TokenArcade", which="arcade", after="heights_arcade_done")
    L.node("HeightsToken", (26.7, 1.75, -23.1), name="RailwayToken", which="golf", after="puzzle_railway")
    L.node("HeightsToken", (-34, 1.35, 35.0), name="TokenLake", which="lake")
    L.puzzle("railway", *golf.VILLAGE)
    L.node("UpgradeBench", (-3.3, 0, -13.1), 0, name="Bench")
    for k, x, y, z, n in (("rivets", 57.2, 1.1, -2.8, 8), ("rivets", 27.6, 0, 3.4, 8), ("rivets", -11.4, 1.08, -11.9, 10), ("injector", -9.0, 1.08, -11.9, 1), ("rivets", 14.6, 1.66, 28.0, 0), ("rivets", 14.0, 1.43, 40.9, 12), ("injector", 12.8, 1.43, 40.9, 1), ("rivets", 36.8, 0.65, 40.8, 10),
            ("rivets", -46.6, -0.2, 26.4, 10), ("rivets", -28.2, 0.19, 33.2, 8), ("flare", -45.6, -0.2, 42.8, 1), ("rivets", 36.6, 0.6, -18.8, 8), ("rivets", -6.6, T + 0.8, -28.6, 10), ("rivets", -33.6, 0, -12.8, 14), ("injector", 6.8, 0.46, 12.6, 1), ("rivets", 2.8, 0.46, 9.6, 12), ("rivets", -16.6, 0, 9.0, 10), ("flare", 48.6, 0, -4.2, 1), ("rivets", 34.6, 0.66, -3.5, 10), ("rivets", 11.9, T, -16.2, 14), ("injector", 0.2, T, -23.4, 1)):
        if n:
            L.pickup(k, x, y, z, n, reach=not (k == "rivets" and x == 34.6))
    for i, (x, y, z) in enumerate(((-11.6, 1.37, 28.6), (18.6, -1.6, 38.2), (-3.0, G, -40.6), (45.4, 0, -36.4), (50.6, 7.2, 15.9), (-28.6, 0, -13.2))):
        L.pickup("amber", x, y, z, 1, reach=i not in (0, 4))
    L.pickup("weapon", 31.75, 1.63, 28.47, item="rivet_gun", name="GalleryGun", still=True)     # on the counter, for whoever left Station Nine with the spanner only
    keepsakes(L, B)
    L.secret("SecretTower", (-13.8, 0.6, 27.4), (-10.2, 3.6, 30.6), "Back in Five Minutes", reach=False); L.secret("SecretUnder", (8, -2, 30), (22, 0.1, 40), "Under the Boardwalk"); L.secret("SecretControl", (-5, G, -42), (9, G + 2.6, -38.5), "Sky Control")
    L.secret("SecretHelter", (48, 7, 12.6), (52, 10, 16.4), "Top of the Slide", reach=False); L.secret("SecretDucks", (27, 0.6, 40.2), (37.6, 3, 41.8), "Behind the Ducks")
    L.node("Ladder", HELTER_LADDER[0], HELTER_LADDER[1], name="LadderHelter", size=(1.2, 7.4, 0.6)); L.link((49.4, 0.05, 14.2), (50.4, 7.2, 13.6), both=True, kind="climb", enemies=False)
    L.log("LogSky", 5.2, G + 0.92, -39.0, title="Sky Control, standing orders", text="1. Bring the sun up at eight. Smoothly.\n2. If it sticks, wait. If it still sticks, say it is evening.\n3. North sky. Crack filled 2 Mar, 14 Apr, 9 Jun, 1 Aug.\n4. Same length every time. I have measured it myself.\n5. Gulls off at six.\n\nC. Lamb, Welfare")
    L.log("LogParade", -34.6, 0.9, -12.9, title="Parade supervisor's book", text="Mon: Haldie waved.\nTue: Haldie waved. Arm still going at midnight.\nWed: asked Haldie to stop. Haldie waved.\nThu: took his fuse out. Put it in my pocket.\nFri: Haldie waved.\n\nFuse is in my pocket.")
    L.log("LogLifeguard", -12.6, 1.23, 29.4, title="Lifeguard's log", text="09:00  One bather.\n09:10  No bathers.\n09:15  Asked the bather's wife. She says he does not swim.\n09:30  The swans have gone round without being switched on. Going out to look. Back in five minutes.")
    L.log("LogDinner", -17.0, T + 0.9, -30.4, title="Show home No. 2, visitors' card", text="Do sit down! Dinner is always ready.\n\nMother, Father and Little Tom are here to show you how much room there is. The fourth chair is for you.\n\n(In pencil) Why is the chair warm?")
    L.log("LogLove", -29.0, 1.0, 34.7, title="Notice to swan operators", text="Fourteen couples went in on Saturday. Thirteen and a half came out.\n\nDo not count aloud in front of the queue.")


def toys(L, B):
    L.node("HeightsToy", (7.6 - 0.1, 0.46 + 0.75, 10.9 - 0.2), 205, name="Piano", what="piano", extra_reach=0.3)
    L.node("HeightsToy", (27.9, 1.4, 4.9), 90, name="Telescope", what="telescope", target=[-42, 21.4, -1], extra_reach=0.3)
    L.node("HeightsToy", (-9.6, 1.3, -5.7), 0, name="PhotoBoard", what="photo", extra_reach=0.4)
    L.node("HeightsToy", (52.0, 8.0, 14.5), 0, name="Slide", what="slide", path=[p for p in SLIDE], extra_reach=0.4)
    dress.gramophone(B, -2.6, -41.6, 0, G + 0.75); L.node("HeightsToy", (-2.6, G + 1.0, -41.5), 0, name="Gramophone", what="gramophone")
    L.node("HeightsToy", (56.2, 1.3, 7.3), 180, name="Fortune", what="fortune", extra_reach=0.4)
    s = dress.Spot(B, -34, 35, 0, 0.19); s.lathe("gold", [(0, 0), (0.4, 0), (0.34, 0.12), (0.14, 0.2), (0.12, 0.8), (0.28, 0.92), (0, 0.94)], (0, 0, 0), 16)
    s = dress.Spot(B, 26.7, -23.1, 0, 0.6); s.lathe("gold", [(0, 0), (0.3, 0), (0.24, 0.1), (0.09, 0.18), (0.08, 0.86), (0.2, 0.96), (0, 0.98)], (0, 0, 0), 16)


def light(L):
    a = dict(group="arcade")
    for x, z, c, e in ((9, 25, "ff3f9c", 3.2), (16, 31, "8a5bff", 3.4), (22.4, 26, "35c4ff", 3.0), (10, 34.4, "35c4ff", 3.0), (22, 34.4, "ff3f9c", 3.2), (17.6, 23.8, "ffd070", 2.6)):
        L.light("fill", x, 4.0, z, color=c, energy=e, reach=9.5, powered=True, **a)
    L.light("spot", 32, 5.3, 29.6, yaw=180, color="fff0c0", energy=9.0, reach=15, angle=52, pitch=52, powered=True, **a); L.light("fill", 32, 3.4, 25.4, color="ffc24a", energy=2.2, reach=8, powered=True, **a); L.light("fill", 32, 4.6, 36, color="7d9cff", energy=3.0, reach=11, powered=True, **a)
    L.light("fill", 20.4, 3.4, 39.6, color="ffd48a", energy=2.6, reach=8); L.light("fill", 12, 3.2, 39.6, color="ff9a4a", energy=1.4, reach=6); L.light("fill", 34, 2.4, 41, color="ff5a30", energy=1.0, reach=6)
    for x, y, z, c, e in ((-30, 2.6, 27, "ff2f6e", 2.6), (-42, 2.6, 27, "ff2f6e", 2.4), (-47.5, 2.6, 34.8, "ff3a4a", 2.6), (-40, 2.6, 41.5, "ff4fa0", 2.6), (-29, 2.8, 41.5, "ff4fa0", 2.4), (-34, 3.4, 35, "ffb0c8", 2.6)):
        L.light("fill", x, y, z, color=c, energy=e, reach=9)
    for x, y, z in ((-11, 2.4, -10), (-5, 2.4, -10), (-23.5, 2.6, -10.4), (-31.5, 5, -10.6), (-20, T + 2.4, -27.6), (-8.5, T + 2.4, -27)):
        L.light("fill", x, y, z, color="ffc887", energy=1.8, reach=7)
    L.light("caged", 40, 4.2, -38.6); L.light("caged", 28, 6.4, -42.4); L.light("caged", 14, 12, -40.6); L.light("desk", 6.0, G + 0.92, -39.2, 160); L.light("fill", 2, G + 2.2, -40.4, color="bfe0ff", energy=1.4, reach=7); L.light("caged", -12, 8.4, -42); L.light("fill", 6, 7, -46, color="ffb060", energy=2.0, reach=14); L.light("fill", 5, 9, -64, color="6a86a8", energy=1.6, reach=16)


def story(L):
    L.node("TriggerVolume", (58.2, 1.5, 0), name="FirstLook", size=(1.2, 3, 5))
    shot = lambda name, pos, look, **k: dict(type="CameraShot", name=name, pos=pos, yaw=math.degrees(math.atan2(-(look[0] - pos[0]), -(look[2] - pos[2]))), pitch=math.degrees(math.atan2(look[1] - pos[1], math.hypot(look[0] - pos[0], look[2] - pos[2]))), **k)
    L.node("Cutscene", (0, 0, 0), name="CsHeights", id="cs_heights", length=15.0, flag_after="heights_seen_sea", children=[
        shot("Gate", (57.0, 1.9, 0.0), (20, 5, 2), travel=0.0, hold=1.2, fov=70, cut=True), shot("Rise", (43, 7.0, 1.5), (-10, 5.5, 3), travel=5.0, hold=0.4, fov=62),
        shot("Lake", (4, 6.0, 12.5), (-30, 4, 30), travel=0.0, hold=2.6, fov=55, cut=True), shot("WheelTop", (-26, 13.5, 6.5), (-42, 22.6, -1), travel=0.0, hold=1.0, fov=34, cut=True), shot("WheelIn", (-30, 19.5, 4.5), (-42, 21.8, -1), travel=3.4, hold=1.0, fov=34)])
