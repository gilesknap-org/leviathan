"""What happens: places, fights, things to take, logs, switches and secrets. Script: l2_workings.gd. Prose is listed in the level's doc."""
import math

import numpy as np

import parts as P

at = P.at
F = P.FLOOR


def fight(L, name, lo, hi, waves=(), spawns=(), residents=(), **fields):
    """An encounter whose residents may carry fields of their own: (id, x, y, z, yaw, {field: value})."""
    c = (np.array(lo, float) + np.array(hi, float)) / 2
    kids = [dict(type="SpawnPoint", name=f"Spawn{i}", pos=(np.array(s[:3], float) - c + (0, 0.05, 0)).tolist(), yaw=s[3], **({"kinds": s[4]} if len(s) > 4 else {})) for i, s in enumerate(spawns)]
    kids += [dict(type="Resident", name=f"{r[0].capitalize()}{i}", enemy=r[0], pos=(np.array(r[1:4], float) - c + (0, 0.05, 0)).tolist(), yaw=r[4], **(r[5] if len(r) > 5 else {})) for i, r in enumerate(residents)]
    L._box("EncounterZone", name, lo, hi, "encounter", False, waves=list(waves), children=kids, **fields)
    for s in spawns:
        L.mark("", *s[:3], kind="encounter")


def build(L):
    L.settings["level"] = dict(theme="l2", first_objective="Reach the lift", test_loadout=dict(weapons=["spanner", "rivet_gun"], reserve=dict(rivets=48), loaded=dict(rivet_gun=12), injectors=2, flares=2))
    L.start(*at(-135, 31, 11.85), yaw=-135)
    zones(L); hub(L); east(L); timber(L); sump(L); finale(L); secrets(L)
    L.link((0, 0, 3.3), (0, F, 5), enemies=False)
    # Skitters leap on to the yard's containers, and had no way down again
    for a, b in (((19.4, 2.54, 18.6), (21.1, 0, 18.9)), ((-9.7, 2.6, 21.6), (-7.9, 0, 22.1)), ((-17.2, 5.2, 36.3), (-17.4, 0, 34.8))):
        L.link(a, b)
    L.link((11.2, 7.8, 14.9), (13.0, 5.2, 19.3), kind="jump"); L.link((13.0, 5.2, 19.3), (11.6, 0, 22.8)); L.link((-10.7, 2.5, 15.0), (-11.4, 0, 20.4))


def zones(L):
    L.zone("ZoneArrival", (-34, 8.5, -34), (-6, 22, -3), "Upper Landing", music="calm")
    L.zone("ZonePath", (-44, -1, -9), (-27.5, 12, 17), music="calm")
    L.zone("ZoneYard", (-28, -2, 17), (34, 11.5, 41.5), "Marshalling Yard", music="calm", direct="d2_hub", set_flag="l2_seen_yard")
    L.zone("ZoneBore", (-19, -14, -19), (19, 12, 16), music="calm")
    L.zone("ZoneEast", (36, -4, -34), (92, 16, 15), "East Face", music="tense")
    L.zone("ZoneTimber", (-84, -2, 19), (-31, 12, 54), "Timber Store", music="tense")
    L.zone("ZoneSump", (-24, -12, 46), (48, 0, 114), "The Sump", music="tense")
    L.zone("ZoneLedge", (-14, -12, 17), (8, -5, 44), music="calm")
    L.zone("ZoneFloor", (-20, F - 2, -28), (20, F + 10, 20), "Lift Floor", music="silence")
    # Where a bearing points: the spurs until their fuses are out, then the board, then the lift
    for name, p, until in (("East", (85.5, 6, -21.4), "l2_fuse_east"), ("Timber", (-37.4, 6.5, 36), "l2_fuse_timber"), ("Sump", (12, -7.6, 87), "l2_fuse_sump")):
        L.node("ObjectiveMarker", p, name="Bearing" + name, when_flag="puzzle_switchyard" if name == "Sump" else "l2_seen_yard", until_flag=until, hush_flag="l2_carrying")
    L.node("ObjectiveMarker", (3.4, 1.4, 22.8), name="BearingBoard", when_flag="l2_carrying", until_flag="l2_power")
    L.node("ObjectiveMarker", (0, 1.4, 0), name="BearingLift", when_flag="l2_power", until_flag="l2_riding")
    # The lift takes nobody further until the fight is won, and that begins only well away from it
    L.node("ObjectiveMarker", (0, F + 1.4, -12), name="BearingFloor", when_flag="l2_riding", until_flag="l2_foreman_dead")
    L.node("ObjectiveMarker", (0, F + 1.4, 0), name="BearingDown", when_flag="l2_foreman_dead")
    L.node("ObjectiveMarker", at(-33, 21, 1), name="BearingYard", until_flag="l2_seen_yard")


def hub(L):
    fight(L, "FightPath", (-40, 1.5, 5), (-29, 8, 15), ["skitter*2"], [(-27, 0.4, 17, 90), (-41.5, 6.65, 13.4, -90), (-37.6, 6.9, 2.4, 180)], objective_on_complete="")
    fight(L, "FightYard1", (-26, -0.5, 18.5), (26, 7, 41), ["skitter*3", "host*2, skitter"], [(33, 0, 15.6, 90), (-28, 0, 33, -90), (-23, 0, 10, 180), (23, 0, 9, 180)], trigger=2)
    fight(L, "FightYard2", (-26, -0.5, 18.5), (26, 7, 41), ["host*2, spitter", "skitter*4"], [(33, 0, 15.6, 90), (-28, 0, 33, -90), (-23, 0, 10, 180), (23, 0, 9, 180)], trigger=2)
    L.checkpoint("CheckOffice", -6, 0, 42.4, yaw=0, size=(6, 3, 4), restore_health=60)
    for k, z in (("East", 25.6), ("Timber", 25.8)):                 # a fuse in the board is kept
        L.checkpoint("CheckFit" + k, 1.6, 0, z, yaw=0, size=(9, 3, 6), needs_flag="l2_fitted_" + k.lower(), restore_health=80)
    L.checkpoint("CheckBridge", 0, 0, 24, yaw=0, size=(8, 3, 4), needs_flag="l2_power", restore_health=80)
    L.node("UpgradeBench", (-2.6, 0, 47.2), 180, name="Bench")
    L.node("Interactable", (3.4, 0, 22.36), 180, name="FuseBoardUse", verb="Fit the lift fuses", needs_flag="l2_carrying", locked_text="Check the lift fuses", extra_reach=0.6, children=[dict(type="Marker3D", name="UsePoint", pos=(0, 1.3, -0.35), yaw=0)])
    L.log("LogBrochure", *at(-126.5, 24.9, 12.95), title="Visitors' leaflet", text="THE FIRST PEOPLE'S TEMPLE\n\nStand on the balcony and look down. Those arches were old when the pyramids were a quarry. Each is a single piece. No tool marks have been found, and we have looked, with tools.\n\nWho carved them? Why in pairs? Where is the door?\n\nPlease keep left. The gift shop is now Explosives.")
    L.log("LogLift", -9.0, 0.82, 46.95, title="To whoever has the fuses", text="Three fuses out of my lift. Three.\n\nEast Face took one for the rig. Timber Store took one because it wasn't nailed down. Orme has the third in the Sump and will not say why.\n\nThe lift stays where it is until I get them back. I am not walking down.\n\nDunmore")
    L.log("LogYardRules", 4.4, 0.52, 38.86, title="Drivers, please note", text="Trucks have been rolling into the Bore on their own again.\n\nThe yard is level. I have checked it with a bubble. It is level every time I check it.\n\nChock your wheels.")
    for k, x, y, z, n in (("rivets", -3.2, 0.48, 44.2, 21), ("rivets", 4.9, 0.52, 38.9, 18), ("shells", -4.2, 0.78, 45.5, 4), ("rivets", 20.0, 0, 30.4, 15), ("injector", -11.0, 0.62, 42.9, 1), ("rivets", 8.4, 0.88, 30.6, 18), ("flare", -17.4, 0, 33.4, 1), ("rivets", -23.6, 0.88, 26.5, 15), ("rivets", -34.6, 1.8, 10.2, 12), ("shells", 21.6, 0.88, 28.6, 6)):
        L.pickup(k, x, y, z, n)
    L.pickup("amber", *(at(34, 23.3) + (0, 5.22, 0)), 1, reach=False); L.pickup("amber", -22, 0, 11.2, 1)
    # Hooks round the hub, and the way to the high places. HookGantry is the only way back from "Swept up"
    for name, p in (("HookBoardsEast", at(47, 16.6, 13.0)), ("HookPerch", P.rib_top(1, 1, 56, 1.4) * (0.86, 1, 0.86)), ("HookWinch", (4.9, 31.2, 3.0)), ("HookSwept", at(180, 14.6, 3.6)), ("HookGantry", (0, 11.62, -3.3)), ("HookNight", (24.0, 8.6, 32.6)), ("HookLanding", at(-128, 14.4, 15.4)), ("HookBoardsWest", at(-40, 16.4, 7.6))):
        L.node("GrapplePoint", p, name=name)


def east(L):
    fight(L, "FightStore", (40.6, 0, 16.6), (47.6, 3, 23.6), (), [], [("host", 46.6, 0, 20.4, 90, dict(dormant=True))], wake_residents=True)
    L.pickup("weapon", 44.6, 0.56, 17.0, None, name="Breacher", item="breacher", yaw=90)
    L.pickup("shells", 42.2, 0.92, 22.9, 8); L.pickup("shells", 47.0, 0.88, 17.2, 6)
    L.checkpoint("CheckPit", 49.5, -1.6, 6.8, yaw=-90, size=(4, 4, 6), restore_health=60)
    fight(L, "FightPit", (53, -3, -10), (74, 3.5, 8), ["skitter*3", "host*2, skitter"], [(54, -2, -8.6, 180), (72.6, -2, -8.6, 180), (79, 1, -2, 90), (74, 1.1, -13.4, 180), (72, -2, 1.5, 90)], next_when_left=1)
    fight(L, "FightTerrace", (50, 4, -26), (75, 12, -12), ["skitter*2", "host, skitter"], [(50.6, 4.5, -19, -90), (79, 4.5, -23.4, 90), (79.5, 2, -7, 0), (55.5, 4.5, -25, 180)], [("host", 66, 4.5, -23.6, 180)])
    fight(L, "FightCut", (78, 4, -26), (89, 9, -16), ["skitter*4", "host"], [(70, 4.5, -25, -90), (74, 1.1, -13.4, 180), (79.8, 2.13, -7.75, 180), (62, 4.5, -24.6, -90)], trigger=1, start_flag="l2_fuse_east", min_distance=9)
    L.checkpoint("CheckBench", 79.5, 1, -3, yaw=0, size=(8, 4, 6), restore_health=80)
    L.node("Switch", (59.0, 5.6, -22.0), 30, name="SwitchRig2", flag="l2_rig2", two_way=True, verb="Start the drill", sound="switch")
    L.node("Switch", (75.4, 2.1, -0.4), 90, name="SwitchRig1", flag="l2_rig1", two_way=True, verb="Start the drill", sound="switch")
    L.node("HazardVolume", (55.4, -0.35, -3.15), 90, name="Drill1", size=(1.3, 1.6, 2.4), damage=420.0, follows_flag="l2_rig1")
    L.node("HazardVolume", (68.6, 6.15, -18.85), -90, name="Drill2", size=(1.3, 1.6, 2.4), damage=420.0, follows_flag="l2_rig2")
    L.pickup("key", 85.8, 4.55, -21.0, None, name="FuseEast", item="fuse_east", title="Fuse", flag_on_take="l2_fuse_east", yaw=30)
    L.log("LogIri03", 82.6, 5.4, -23.2, recording="iri_03"); L.log("LogDunmore01", 41.2, 0.94, 22.6, recording="dunmore_01")
    L.log("LogMeasure", 81.4, 2.0, 4.4, title="East Face, progress sheet", text="Mon: advanced 4.0 m. Good clean face.\nWed: remeasured, 3.6 m. Who let Petrie hold the tape?\nFri: 3.0 m. New tape. Same Petrie.\n\nPaint a line on the wall. Then we will see who is moving what.\n\nMon: cannot find the line.")
    L.pickup("weapon", 43.4, 6.2, -18.2, None, name="GrappleEast", item="grapple", direct_on_take="d2_grapple")
    for k, x, y, z, n in (("rivets", 56.4, -1.12, 6.2, 18), ("rivets", 46.0, 0, 21.4, 18), ("rivets", 81.6, 1.92, 4.6, 18), ("rivets", 63.4, 4.5, -24.6, 18), ("rivets", 75.6, 1.88, 1.2, 18), ("shells", 82.0, 1.88, 2.6, 7), ("injector", 81.6, 1, -8.4, 1), ("injector", 57.6, 5.42, -23.8, 1), ("rivets", 71.6, 5.38, -22.8, 18), ("shells", 56.0, 5.38, -23.6, 6), ("flare", 66.6, -1.17, -7.6, 1), ("amber", 72.4, -2, -9.2, 1), ("amber", 83.4, 1, -11.0, 1), ("amber", 53.4, 4.5, -25.6, 1)):
        L.pickup(k, x, y, z, n)
    L.node("ExplosiveBarrel", (53.4, -2, -4.6), name="BarrelPit"); L.node("ExplosiveBarrel", (69.4, 4.5, -15.4), name="BarrelTerrace"); L.node("ExplosiveBarrel", (74.0, 1, -9.6), name="BarrelBench")
    L.node("GrapplePoint", (62, 9.4, -9.6), name="HookPit"); L.node("GrapplePoint", (74.5, 9.6, -13), name="HookTerrace")


def prop(L, name, x, z, y=0.0, h=2.6, yaw=0.0):
    """A pit prop that acid and blasts bring down, and the roof with it."""
    L.node("TimberProp", (x, y, z), yaw, name=name, height=h)


def timber(L):
    L.zone("ZoneSpitter", (-46, 0, 34), (-41.5, 3, 38), music="tense", direct="d2_spitter")
    fight(L, "FightTimber1", (-41, 0, 41), (-36, 3, 50), (), [], [("host", -46.4, 0, 48.4, -90)])
    fight(L, "FightSpitter", (-50, 0, 34.4), (-42, 3, 37.6), ["skitter*2"], [(-50, 0, 28, 180), (-50, 0, 45, 0), (-60, 0, 36, -90)], [("spitter", -51.2, 0, 41.4, 0)])
    L.checkpoint("CheckTimber", -56, 0, 36, yaw=90, size=(5, 3, 3.2), restore_health=80)
    fight(L, "FightStoreHall", (-80, 0, 25), (-62.5, 5, 49), ["spitter, skitter*2", "host*2, skitter", "spitter, skitter"],
        [(-64.0, 5.45, 25.2, 90), (-65.6, 5.45, 36, 90), (-79.6, 0, 31.5, -90), (-79.4, 5.45, 44, -90), (-66, 0, 24.6, 180), (-61.4, 0, 48, 90)], next_when_left=1, flag_on_complete="l2_store_quiet")
    L.node("Marker3D", (-50, 5.4, 30), name="StalkerWalk", children=[dict(type="Marker3D", name="W0", pos=(0, 0, 5.4), yaw=0), dict(type="Marker3D", name="W1", pos=(0, 0, -4.6), yaw=0), dict(type="Marker3D", name="W2", pos=(10.6, 0, -5), yaw=0), dict(type="Marker3D", name="W3", pos=(0, 0, -4.6), yaw=0), dict(type="Marker3D", name="W4", pos=(-9, 0, -5), yaw=0)])
    fight(L, "FightStalker", (-61, 5, 23), (-36, 8.4, 38), (), [], [("stalker", -50, 5.4, 26.5, 180, dict(patrol="@StalkerWalk"))])
    fight(L, "FightTimberOut", (-39.6, 5.4, 33.6), (-36.4, 8, 37.6), ["skitter*3"], [(-50, 5.4, 30, -90), (-49.4, 5.9, 20, 180), (-60, 5.4, 25, -90)], trigger=1, start_flag="l2_fuse_timber")
    L.node("Ladder", (-47.0, 0, 27.5), -90, name="LadderUp", size=(1.0, 5.6, 0.7))
    L.pickup("key", -37.0, 6.39, 36.85, None, name="FuseTimber", item="fuse_timber", title="Fuse", flag_on_take="l2_fuse_timber")
    L.pickup("weapon", -44.6, 6.5, 15.2, None, name="GrappleTimber", item="grapple", direct_on_take="d2_grapple")
    for i, (x, z, y, yaw) in enumerate(((-45, 34.75, 0, 0), (-48.75, 42, 0, 90), (-51.2, 32.4, 0, 90), (-56, 37.25, 0, 0), (-44, 26.2, 5.4, 0), (-56, 23.8, 5.4, 0))):
        prop(L, f"Prop{i}", x, z, y, 2.6 if y == 0 else 2.4, yaw)
    for i, (x, z) in enumerate(((-69, 38.6), (-76, 38.4), (-70.6, 27.4), (-76.4, 44.4))):
        prop(L, f"PropHall{i}", x, z, 0, 4.4)
    # Boarded short cuts
    L.node("Breakable", (-44, 1.0, 46.6), 0, name="BoardsCrawlA", size=(1.9, 2.0, 0.16), health=24.0); L.node("Breakable", (-44.0, 1.0, 37.5), 0, name="BoardsCrawlB", size=(1.9, 2.0, 0.16), health=24.0)
    L.node("Breakable", (-38, 1.4, 31), 0, name="BoardsA1", size=(3.3, 2.8, 0.16), health=30.0)
    L.log("LogTally", -57.0, 0.5, 29.6, title="Scratched on a plank", text="Night 1. One thump, count of nine, another. That's Pump Four, says Orme.\nNight 9. Same. You get used to it.\nNight 14. Pump off for new seals. No thump at tea. Good.\nNight 14, later. There it is.\nNight 15. Went and looked. Pump is in bits on the floor.\nNight 15. One thump. Count of nine.\n\nThere must be another pump.", reach=False)
    L.log("LogTimber", -63.6, 0.95, 46.4, title="Timber Store, notice to all shifts", text="Props are going soft from the bottom up. It is not rot. Rot does not smoke.\n\nIf a prop has a yellow foot, do not stand by it, do not lean on it, and do not kick it to show the new lad.\n\nWe order forty a week. We are using sixty.")
    for k, x, y, z, n in (("rivets", -39.4, 0.92, 47.4, 18), ("rivets", -56.0, 0, 37.2, 18), ("rivets", -63.6, 5.43, 27.0, 18), ("shells", -76.4, 0, 48.0, 4), ("rivets", -51.0, 0.92, 47.4, 15), ("shells", -64.0, 0.92, 39.2, 7), ("injector", -57.6, 0, 34.6, 1), ("injector", -76.8, 0, 27.6, 1), ("rivets", -70.6, 0.88, 36.6, 21), ("shells", -79.0, 5.425, 25.2, 7), ("flare", -49.2, 6.32, 35.4, 1), ("rivets", -39.0, 6.28, 26.0, 18), ("amber", -77, 0, 47.6, 1), ("amber", -80.0, 5.45, 41.8, 1), ("amber", -37.2, 0, 24.6, 1)):
        L.pickup(k, x, y, z, n)
    L.node("ExplosiveBarrel", (-66.4, 0, 33.2), name="BarrelStore"); L.node("GrapplePoint", (-71, 9.2, 37), name="HookStore")


def sump(L):
    L.checkpoint("CheckSump", 20, -8.8, 69, yaw=180, size=(6, 4, 5), restore_health=90)
    # Behind the grating, before it is met: see l2_workings.gd
    L.node("TriggerVolume", (-0.6, -8.4, 82), name="TankWatch", size=(4.4, 4.0, 9))
    L.node("Marker3D", (-17.4, -10.2, 86.6), -70, name="TankWarden")
    for i, p in enumerate(((-9.6, -10.2, 80.4), (-8.2, -10.2, 86.6), (-12.5, -10.2, 89.0), (-10.2, -10.2, 83.4))):
        L.node("Marker3D", p, 90, name=f"TankSmall{i}")
    L.node("Marker3D", (-23.6, -10.2, 80.6), 90, name="TankExit")
    fight(L, "FightWarden", (28, -11, 85), (42, -4, 99), (), [], [("warden", 36.5, -10.2, 95.5, 20)])
    fight(L, "FightPump", (8.5, -9, 80.5), (23.5, -3, 91.5), ["host*2, spitter"], [(18, -8.8, 76, 180), (28, -9.9, 88, 90), (9.6, -9.6, 95, 0), (22, -9.6, 72, 180)], trigger=1, start_flag="l2_fuse_sump")
    fight(L, "FightCulvert", (-10, -10, 40), (-5, -6, 60), ["skitter*2"], [(-5, -9.6, 32, 180), (-6.6, -9.8, 67, 0)])
    L.checkpoint("CheckPump", 18, -8.8, 82.4, yaw=180, size=(4, 4, 3), restore_health=80)
    L.node("TriggerVolume", (16, -7, 84.6), name="PumpWatch", size=(9, 3.5, 5))
    pump_scene(L)
    L.pickup("key", 12.0, -7.23, 80.62, None, name="FuseSump", item="fuse_sump", title="Fuse", flag_on_take="l2_fuse_sump")
    L.pickup("weapon", 3.5, -8.74, 20.95, None, name="GrappleSump", item="grapple", direct_on_take="d2_grapple")
    L.log("LogPump", 17.6, -8.0, 84.6, title="Pump Four, service tag", text="Stripped for seals. Seals on order.\n\nH. Orme\n\nBelow, in pencil: STILL on order.\nBelow that, in another hand: eleven years, Harold.")
    L.log("LogDunmore02", -7.85, -8.45, 58.0, recording="dunmore_02"); L.log("LogIri04", 28.4, -8.95, 90.4, recording="iri_04")
    L.log("LogOrme", 22.4, -7.85, 81.0, title="H. Orme, to the Director", text="Pump Four has not turned since I took it apart. One to Three whine. They do not thump.\n\nNext time somebody asks, give them this sheet.\n\nIt will be the tide in the lower cisterns. I have not been to look. The brine is up to my waist and it is warm.")
    for k, x, y, z, n in (("rivets", 22.8, -7.92, 69.6, 18), ("rivets", 0.6, -10.2, 84.0, 18), ("rivets", -8.6, -9.6, 60.4, 18), ("shells", -4.6, -9.6, 34.0, 4), ("shells", 9.2, -7.88, 88.6, 7), ("injector", 23.0, -7.9, 80.9, 1), ("rivets", 20.2, -8.8, 90.8, 21), ("rivets", 31.0, -10.2, 97.2, 15), ("shells", 41.4, -10.2, 90.0, 6), ("flare", 7.6, -10.2, 96.6, 1), ("amber", 37.0, -10.2, 89.6, 1), ("amber", 10.0, -8.8, 90.6, 1), ("amber", -8.6, -9.6, 44.0, 1), ("rivets", 1.4, -9.6, 20.0, 18),
            ("shells", 18.8, -8.8, 67.2, 8), ("injector", 21.6, -8.8, 67.4, 1), ("injector", 31.6, -10.2, 94.0, 1), ("shells", 38.4, -10.2, 83.6, 6)):
        L.pickup(k, x, y, z, n)
    L.node("ExplosiveBarrel", (30.6, -10.2, 86.6), name="BarrelSettling"); L.node("GrapplePoint", at(12, 14.4, -2.6), name="HookLedge")


def look(a, b):
    """Yaw and pitch of a camera at a that faces b."""
    d = np.array(b, float) - np.array(a, float); return dict(yaw=math.degrees(math.atan2(-d[0], -d[2])), pitch=math.degrees(math.atan2(d[1], math.hypot(d[0], d[2]))))


def shot(eye, target, **f):
    return dict(type="CameraShot", pos=eye, **look(eye, target), **f)


def pump_scene(L):
    L.node("Cutscene", (0, 0, 0), name="ScenePump", id="cs_pump_four", children=[
        dict(name="Wide", **shot((21.6, -6.4, 83.2), (14.4, -7.8, 87), hold=1.0, cut=True, fov=62.0)),
        dict(name="Bucket", **shot((18.6, -7.9, 83.0), (17.4, -8.7, 85.0), travel=5.0, hold=2.5, fov=46.0)),
        dict(name="Rotor", **shot((20.8, -7.0, 89.6), (18.6, -7.8, 87.0), cut=True, hold=2.0, fov=50.0)),
        dict(name="Casing", **shot((15.4, -5.4, 82.6), (14.2, -7.9, 87.2), travel=6.0, hold=30.0, fov=52.0))])


def finale(L):
    L.node("WorkingsLift", (0, 0, 0), name="Lift")
    L.node("Interactable", (2.4, 1.0, 0.5), 90, name="LiftLever", verb="Take the lift down", needs_flag="l2_power", locked_text="No power", extra_reach=0.4)
    L.checkpoint("CheckFloor", 0, F, 6.6, yaw=0, size=(9, 4, 7), restore_health=80)
    fight(L, "FightForeman", (-17, F - 1, -17), (17, F + 9, 17), (), [(0, F, -21, 180), (at(150, 15.6)[0], F, at(150, 15.6)[2], 0), (at(-150, 15.6)[0], F, at(-150, 15.6)[2], 0), (at(60, 16)[0], F, at(60, 16)[2], 90), (at(-60, 16)[0], F, at(-60, 16)[2], -90)],
        [("foreman", 0, F, -19.5, 180, dict(dormant=True))], trigger=2, flag_on_complete="l2_foreman_dead", objective_on_complete="Take the lift down")
    for z, name, phi in ((-11.5, "North", 112), (11.5, "South", -112)):
        q = at(phi, 14.2, F + 5.5)
        L.node("Interactable", q, 0, name="PullSkip" + name, verb="Swing the load", extra_reach=0.4)
        L.node("SkipSwing", (0, F + 9.5, z), name="Swing" + name, load_mesh="Skip" + name, side=1.0 if name == "North" else -1.0)
    for i, phi in enumerate((45, 135, -45, -135)):
        L.node("GrapplePoint", at(phi, 13.6, F + 8.6), name=f"HookArena{i}")
    for k, phi, r, y, n in (("shells", 58, 13.0, 1.22, 8), ("shells", -62, 12.6, 1.22, 8), ("rivets", 26.4, 15.5, 0, 27), ("rivets", -28, 15.6, 0, 27), ("injector", 96, 14.6, 4.42, 1), ("injector", -96, 14.6, 4.42, 1), ("rivets", 74, 14.8, 4.42, 21), ("rivets", -74, 14.8, 4.42, 21), ("shells", 160, 15.6, 0, 8), ("amber", 176, 23, 0, 2)):
        q = at(phi, r, F + y); L.pickup(k, *q, n)
    L.node("Cutscene", (0, 0, 0), name="SceneForeman", id="cs_foreman", children=[
        dict(name="Dark", **shot((0.6, F + 1.5, -8.6), (0, F + 1.8, -20), hold=2.6, cut=True, fov=50.0)),
        dict(name="Rise", **shot((1.6, F + 0.8, -13.8), (0, F + 2.2, -19), travel=3.6, hold=1.2, fov=58.0)),
        dict(name="Back", **shot((-3.4, F + 2.6, -7.0), (0.4, F + 1.6, -19), cut=True, hold=20.0, fov=62.0))])
    L.log("LogFloor", *(at(24, 14.0, F + 1.1)), title="Lift floor, last shift", text="Petrie first. Then Holt and both the Finches. They don't shout. They go on working.\n\nDunmore put the cutting suit on this morning to have it out with them. He has been stood at the back of the cave since dinner with his face to the wall.\n\nHe is still cutting. There's nothing left there to cut.")


def secrets(L):
    L.secret("SecretLunch", (-49, 7.8, -8.5), (-43.4, 11, -3.6), "Long lunch"); L.node("Breakable", (-41.2, 9.1, -4.3), 68, name="BoardsLunch", size=(2.8, 2.4, 0.16), health=20.0)
    L.pickup("amber", -48.0, 8.0, -7.0, 1); L.pickup("rivets", -44.8, 8.0, -4.6, 18)
    L.log("LogLunch", -46.9, 8.52, -7.6, title="Contractor's timesheet", text="Mon 8 hrs. Tue 8 hrs. Wed 8 hrs.\nThu 8 hrs. Fri 8 hrs.\n\nBoarded up the side passage as instructed. Found it comfortable. Did not say which side of the boards I was on.")
    L.secret("SecretFall", (38.6, -1.2, -4.4), (44.0, 2, 1.0), "Behind the fall"); L.node("Breakable", (43.6, -0.1, 4.4), 14, name="RockFall", size=(3.4, 2.6, 1.0), health=60.0, only="blast", surface="stone"); L.node("ExplosiveBarrel", (44.2, -1, 6.6), name="BarrelFall")
    L.pickup("amber", 40.4, -1, -0.6, 1); L.pickup("amber", 42.0, -1, -3.8, 1); L.pickup("shells", 42.9, -0.08, -3.2, 8)
    L.secret("SecretCount", (-60, 0, 27), (-55, 2.6, 31.4), "The man who counted", reach=False); L.pickup("amber", -58.6, 0, 28.0, 1, reach=False); L.pickup("injector", -56.6, 0, 30.6, 1, reach=False)
    L.secret("SecretDry", (4.6, -9.2, 104.8), (11.4, -5, 110), "Dry socks", reach=False); L.pickup("amber", 6.0, -8.9, 107.0, 2, reach=False); L.pickup("shells", 9.3, -8.84, 108.4, 6, reach=False)
    L.log("LogDry", 7.72, -8.4, 107.49, title="Found this place first", text="It is dry, it is warm, and nobody asks you anything. I bring my sandwiches.\n\nPut your mug down. Count the seconds between ripples.\n\nThe pumps, I suppose.", reach=False)
    q = P.rib_top(1, 1, 54, 1.4); L.secret("SecretPerch", tuple(q - (3.5, 1.4, 3.5)), tuple(q + (3.5, 1.6, 3.5)), "Surveyor's perch", reach=False); L.pickup("amber", *P.rib_top(1, 1, 62, 0.3), 1, reach=False)
    L.log("LogPerch", *(P.rib_top(1, 1, 45.4, 0.27) + (0, 0.91, 0)), title="Survey note, arch spacing", text="Arch to arch, top to bottom: 5.50 m. Every one. I would sack a mason who was that regular; nobody is that regular.\n\nEach pair is a shade smaller than the pair above it. Drawn on paper it looks like something, and I cannot think what.\n\nCharged the Heritage people for a second day.", reach=False)
    L.secret("SecretWinch", (-4.6, 28, -4.6), (4.6, 32, 4.6), "Head for heights", reach=False); L.pickup("amber", -3.6, 28.02, 0, 2, reach=False); L.pickup("injector", -3.4, 28.02, -3.4, 1, reach=False)
    L.secret("SecretSwept", (-5.4, 0.2, -31.4), (3.4, 4, -24.6), "Swept up", reach=False); L.pickup("amber", 1.4, 0.2, -29.0, 2, reach=False)
    L.secret("SecretNight", (29, 6, 32), (35.4, 9.4, 37.2), "Night shift", reach=False); L.pickup("amber", 34.4, 6.92, 33.4, 1, reach=False); L.pickup("shells", 31.0, 6.0, 33.0, 6, reach=False)
    L.log("LogNight", 33.0, 6.58, 36.0, title="Holt's diary", text="You can see the whole yard from here and Dunmore cannot see you.\n\nWorked out why I sleep better down here than up top. It's the breeze in the big shaft. In for a bit, out for a bit. Mum's house had a clock like that.", reach=False)
