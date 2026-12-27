"""What happens in the Fever: triggers, wind, ride, nodes, fights, things to find. Reasoning: deep/docs/levels/l4_fever.md."""
import math

import numpy as np

import body
import solids
from membranes import VESSEL, Walls
from tissue import ring_at


def breath(L):
    L.node("FeverBreath", (0, 0, 0), name="Breath", size=[68, 72, 68], column=6.4, depth=14.0, lift=17.0, rise=10.0, ring=[21, 34], ring_height=[8.5, 22], ring_speed=13.0)
    x, z = body.GARDEN
    L.node("FeverBreath", (x, -1, z), name="GardenBreath", size=[34, 80, 34], column=6.5, depth=1.0, lift=17.0, rise=10.0, ring=[0, 0], ring_height=[0, 0], ring_speed=0.0, spread=6.0)


def canal(L):
    lines = {n: solids.smooth_path(np.array(p, float), 1.0) for n, p in body.CANAL.items()}
    water = []
    for n, p in lines.items():
        for i in range(0, len(p) - 1, 7):
            a, b = p[i], p[min(i + 7, len(p) - 1)]
            l = math.hypot(b[0] - a[0], b[2] - a[2])
            water.append(dict(type="WaterVolume", name=f"Blood_{n}{i}", pos=[float(v) for v in (a + b) / 2], yaw=math.degrees(math.atan2(b[0] - a[0], b[2] - a[2])), size=[9.6, 1.5, l + 0.8]))
    water += [dict(type="WaterVolume", name="BloodBasin", pos=[29, -6.0, -57], yaw=0.0, size=[24, 1.6, 20]), dict(type="WaterVolume", name="BloodValve", pos=[90, -5.75, -72], yaw=0.0, size=[18, 1.6, 14])]
    s = lines["spring"]; d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(s, axis=0), axis=1))])
    dock = float(d[np.argmin(np.hypot(s[:, 0] - 59, s[:, 2] - 11.0))])
    L.node("FeverCanal", (0, 0, 0), name="Canal", paths={n: p.round(3).tolist() for n, p in lines.items()}, dock_at=dock, valve_at=9.0, basin=[29, -6.0, -57], children=water)
    k = lines["lock"]; q = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(k, axis=0), axis=1))]); i = int(np.searchsorted(q, 9.0)); f = k[i + 1] - k[i]
    L.node("FeverValve", (k[i][0], k[i][1] + 1.1, k[i][2]), math.degrees(math.atan2(f[0], f[2])), name="GreatValve", radius=4.6, on_beat=True, beat_open=4.6)


def turned(n):
    """pitch, yaw, roll in degrees for a node whose +Y is n."""
    R = solids.look_basis(np.asarray(n, float))
    return [math.degrees(v) for v in (math.asin(max(-1, min(1, -R[1, 2]))), math.atan2(R[0, 2], R[2, 2]), math.atan2(R[1, 0], R[1, 1]))]


class Play:
    def __init__(self, L):
        self.L, self.W = L, Walls(L)

    def wall(self, o, d, out=0.06):
        """A point on the wall seen from o along d, as fields of a node."""
        hit = self.W.ray(o, d, 45)
        if not hit:
            print("play: nothing from", o, "towards", d); return None
        p, y, r = turned(hit[1])
        return dict(pos=(hit[0] + hit[1] * out).tolist(), pitch=p, yaw=y, roll=r)

    def hook(self, name, at):
        """A ring for the hook, grown into the end of a tendon that comes down from the crown."""
        q = np.asarray(at, float); self.L.node("GrapplePoint", q, name=name); g = len(name) + q[0]
        up = next((h for d in ((0.10, 1, 0.06), (-0.3, 1, 0.2), (0.3, 1, -0.3)) if (h := self.W.ray(q + (0, 0.4, 0), d, 45))), None)
        a = np.linspace(-0.5 * math.pi, 0.75 * math.pi, 9); knot = [q + (0.05 * math.sin(k * 2), 0.21 + 0.07 * math.sin(k), 0.07 * math.cos(k)) for k in a[::-1]]
        if up:
            t = np.linspace(0, 1, 12)[:, None]; top = up[0] - up[1] * 0.3; end = q + (0, 0.27, 0)
            line = top + (end - top) * t + np.array([0.5, 0, 0.35]) * np.sin(t * math.pi * 2 + g) * np.sin(t * math.pi) * 0.5
            m = solids.Mesh(); m.tube(VESSEL, solids.smooth_path(np.concatenate([line, [q + (0, 0.13, 0)]]), 0.3), [0.17, 0.07, 0.05, 0.05, 0.05, 0.06], 7, cap=True, wear=0.4, grime=0.1, wet=0.4)
            self.L.mesh(m, solid=False, name="HookCords")
            m = solids.Mesh(); m.tube(VESSEL, knot, 0.035, 6, cap=True, wear=0.4, grime=0.1, wet=0.4); self.L.mesh(m, solid=False, name="HookKnot", far=60)

    def fight(self, name, lo, hi, waves, floor=(), walls=(), residents=(), **fields):
        """floor: (x, y, z, yaw[, kinds]). walls: (origin, direction), where skitters come out of the wall."""
        c = (np.array(lo, float) + np.array(hi, float)) / 2; kids = []
        for i, f in enumerate(floor):
            kids.append(dict(type="SpawnPoint", name=f"Floor{i}", pos=(np.array(f[:3]) - c + (0, 0.1, 0)).tolist(), yaw=float(f[3]), kinds=f[4] if len(f) > 4 else "skitter, host, stalker, brood"))
        for i, (o, d) in enumerate(walls):
            w = self.wall(o, d, 0.12)
            if w:
                w["pos"] = (np.array(w["pos"]) - c).tolist()
                kids.append(dict(type="SpawnPoint", name=f"Wall{i}", kinds="skitter", on_surface=True, **w))
        for i, r in enumerate(residents):
            kids.append(dict(type="Resident", name=f"{r[0].capitalize()}{i}", enemy=r[0], pos=(np.array(r[1:4]) - c + (0, 0.05, 0)).tolist(), yaw=float(r[4]), **(r[5] if len(r) > 5 else {})))
        self.L.node("EncounterZone", c, name=name, size=(np.array(hi, float) - np.array(lo, float)).tolist(), waves=list(waves), children=kids, **fields)
        self.L.mark(name, c[0], lo[1], c[2], reach=False, kind="encounter")

    def node(self, name, pos, flag, feeders, yaw=0.0):
        """An infected node and its feeders. feeders: (origin, direction[, radius])."""
        self.L.node("FeverNode", pos, yaw, name=name, flag=flag, feeders=name + "Feeders")
        self.L.mark(name, *pos, reach=False, kind="objective")
        for i, f in enumerate(feeders):
            w = self.wall(f[0], f[1], -0.05)
            if w:
                self.L.node("FeverFeeder", w.pop("pos"), w.pop("yaw"), name=f"{name}Feeder{i}", radius=f[2] if len(f) > 2 else 0.55, groups=[name + "Feeders"], **w)
        self.L.node("ObjectiveMarker", (pos[0], pos[1] + 1.5, pos[2]), name=name + "Marker", active=False, when_flag="l4_hub", until_flag=flag)


def arrival(P):
    L = P.L
    L.start(-13, 25.05, 126.6, -11)
    # It hangs off the lip of the ledge: walk on and you slide down it, let go of the keys and you hold on, turn round and you can climb back
    L.node("Ladder", (-13, 13.6, 124.2), 180, name="Rope", size=(1.1, 11.9, 1.5), rungs=False, holds=(0, 0.2))
    L.link((-13, 25.0, 125.6), (-13, 13.45, 122.0), enemies=False)
    L.zone("Wake", (-22, 8, 86), (12, 50, 132), "", announce=False, ambience="body", music="silence")
    L.zone("Court", (-18, 8, 54), (18, 26, 86), "", announce=False, ambience="body", music="silence", objective="")
    L.zone("Mouth", (-6, 8, 30), (6, 16, 56), "", announce=False, ambience="body", music="calm")
    for i, (x, z, yaw) in enumerate(((-11.0, 73.6, -75), (11.0, 73.6, 75), (-9.0, 63.0, -130), (9.0, 63.0, 130))):
        L.node("Resident", (x, 9.55, z), yaw, name=f"Kin{'ABCD'[i]}", enemy="warden", dormant=True)
    for i, (x, z) in enumerate(((-9.4, 62.8), (9.4, 62.8))):
        L.node("Node3D", (x, 9.5, z), name=f"Tend{'CD'[i]}", children=[dict(type="Marker3D", name="A", pos=(0, 0, 0), yaw=0.0), dict(type="Marker3D", name="B", pos=(-2.4 * np.sign(x), 0, 2.0), yaw=0.0)])
    # Where Biscuit runs ahead to when the player dawdles, until the flag is set; and what it likes to sniff
    for i, (px, py, pz, flag) in enumerate(((-6, 12.8, 110, "warden_truce"), (0.5, 9.9, 80, "warden_truce"), (0, 9.9, 40, "l4_hub"), (-31, 0.3, 0.3, "l4_garden"), (-52, 10.9, 3, "l4_garden"), (31, 0.3, 0.2, "l4_canal"), (49, -2.5, 9, "l4_canal"), (-21, 0.1, -21, "l4_nursery"), (-41, -13.8, -86, "l4_nursery"), (3, 0.4, -52, "l4_bore"), (-2, -6.6, -224, "l4_end"))):
        L.node("Marker3D", (px, py, pz), name=f"Way{i}", groups=["biscuit_spot"], meta=dict(flag=flag))
    for i, p in enumerate(((-20.5, 0.4, -2.2), (13.6, 0.6, 1.2), (47, -2.5, 15), (-24.5, -14.6, -60.5), (34.9, 0.4, 21.5))):
        L.node("Marker3D", p, name=f"Likes{i}", groups=["biscuit_likes"])
    L.node("Marker3D", (0.9, 9.55, 72.9), name="BiscuitMark")          # at Marlow's feet: the companion stands here for cs_warden
    L.node("TriggerVolume", (0, 11.5, 73), name="Meeting", size=[26, 4, 6])
    # cs_warden: they close in, the fork is struck, one bows
    shots = [(-2.4, 11.2, 79.5, "Hero", 0, 3.2, True, 62), (3.6, 10.5, 70.5, "KinA", 0, 3.0, True, 48), (1.4, 10.7, 69.4, "KinA", 3.0, 1.6, False, 40), (-3.6, 10.0, 77.0, "Hero", 0, 3.4, True, 56), (-1.6, 10.1, 75.6, "BiscuitMark", 0, 3.2, True, 44), (-7.4, 11.0, 68.0, "Hero", 0, 3.0, True, 46), (0.4, 14.6, 81.0, "Hero", 0, 2.0, True, 60), (0.4, 15.6, 83.0, "Hero", 6.0, 2.0, False, 66)]
    kids = [dict(type="CameraShot", name=f"Shot{i}", pos=[x, y, z - 73], yaw=0.0, travel=t, hold=h, cut=c, fov=f, look_target="@" + w) for i, (x, y, z, w, t, h, c, f) in enumerate(shots)]
    L.node("Node3D", (0, 11.0, 73), name="Hero")
    L.node("ObjectiveMarker", (0, 11, 73), name="CourtMarker", until_flag="warden_truce"); L.node("ObjectiveMarker", (0, 11, 27), name="HallMarker", active=False, when_flag="warden_truce", until_flag="l4_hub")
    L.node("Cutscene", (0, 0, 73), name="WardenScene", id="cs_warden", flag_after="warden_truce", children=kids)
    L.checkpoint("AfterTruce", 0, 9.5, 58, 0, size=(6, 4, 4), needs_flag="warden_truce", restore_health=100)


def hub(P):
    L = P.L
    L.zone("Hall", (-34, -2, -30), (34, 36, 32), "The Breathing Hall", ambience="body", music="calm", direct="d4_breath", objective="Heal the gardens, nursery and canal. Watch the lamps above the gate")
    L.node("TriggerVolume", (0, 11.5, 27), name="HubSeen", size=[16, 5, 7])
    L.checkpoint("HallFloor", 14, 0, 21, 0, size=(9, 3, 8))
    ring = lambda r, a, y: ring_at((0, 0), r, a, y)
    walls = [((0, 6, 0), ring(1, a, 0.05)) for a in (55, 82, 125, 228, 258, 283, 312)] + [((0, 16, 0), ring(1, a, 0.2)) for a in (45, 135, 225, 315)]
    floor = [(*ring(27, 48, 0), -48), (*ring(27, 255, 0), 105), (*ring(26, 312, 0), 48), (*ring(27, 130, 0), -130)]
    high = [(*ring(26.5, a, 9.5), 180 - a, "spitter") for a in (350, 28, 75, 280, 300)]
    P.fight("Welcome", (-26, -1, -26), (26, 6, 17), ["skitter*4", "spitter*2, skitter*3"], floor=floor + high, walls=walls, min_distance=12)
    P.fight("Hold", (-32, -1, -32), (32, 14, 32), ["skitter*6, host*2", "spitter*2, host*2, skitter*4", "stalker, host*3, skitter*5"], floor=floor + high, walls=walls, trigger=1, start_flag="l4_lamps", next_when_left=2,
        flag_on_complete="l4_gate", objective_on_complete="Go through the gate", nightmare_waves=["foreman, skitter*4"], min_distance=12)
    L.node("FeverValve", (0, 1.9, -31.5), name="Gate", radius=3.3, flag="l4_gate", sick=True, speed=0.16)
    L.node("ObjectiveMarker", (0, 2, -30), name="GateMarker", active=False, when_flag="l4_healed", until_flag="l4_bore")
    # Way home from the canal and from the nursery: healed valves
    L.node("FeverValve", (25.0, -0.2, -31.0), math.degrees(math.atan2(4.5, -11)), name="CanalHome", radius=2.9, flag="l4_canal", sick=True)
    L.node("FeverValve", (-28.2, 12.4, 20.0), 105, name="SlideHome", radius=2.5, flag="l4_garden", sick=True)
    for i, (r, a, y, k, n) in enumerate(((24, 48, 0, "rivets", 18), (25, 262, 0, "shells", 6), (28, 345, 9.5, "injector", 1), (29, 285, 9.5, "rivets", 14), (28.5, 86, 9.5, "shells", 4), (25.5, 198, 0, "flare", 2), (14, 84, 0.0, "rivets", 14))):
        x, y, z = ring(r, a, y); L.pickup(k, x, y + 0.05, z, n, name=f"Hall{i}", reach=False)
    x, y, z = ring(31, 128, 11.2); L.secret("WindShelf", (x - 3, y, z - 3), (x + 3, y + 3, z + 3), "Carried", reach=False); L.pickup("amber", x, y + 0.05, z, 3, name="WindShelfAmber", reach=False)
    for i, (r, a, k, n) in enumerate(((13.5, 112, "rivets", 36), (13.5, 158, "injector", 1), (12.5, 195, "shells", 12), (16, 300, "rivets", 36), (12.5, 36, "shells", 10), (12.5, 325, "rivets", 36))):          # for the siege, clear of the pipes
        x, y, z = ring(r, a, 0.0); L.pickup(k, x, y + 0.05, z, n, name=f"Siege{i}", reach=False)
    L.secret("Nest", (2, 14, -46), (11, 19, -36), "The Small Ones", reach=False)
    for i, (dx, dz, yaw) in enumerate(((-2.2, -1.5, 160), (0.2, -2.4, 185), (2.0, -1.1, 215), (-0.6, -0.6, 120))):
        L.node("FeverInfant", (6.4 + dx, 14.82, -40.5 + dz), yaw, name=f"Infant{i}")
    L.node("Resident", (8.6, 14.85, -42.0), 200, name="Nurse", enemy="warden", dormant=True)
    L.pickup("amber", 9.2, 14.85, -38.2, 2, name="NestAmber", reach=False)
    P.hook("NestHook", ring(28.6, 9, 17.6))
    L.secret("Gulp", (0, -8.5, 10), (8, -3.5, 17), "Went Down the Wrong Way", reach=False); L.pickup("amber", 4.6, -7.95, 14.2, 2, name="GulpAmber", reach=False); L.pickup("injector", 2.8, -7.95, 13.6, 1, name="GulpInjector", reach=False)
    P.fight("Underneath", (-10, -14.5, -10), (10, -8, 10), ["skitter*3"], walls=[((0, -10.5, 0), (math.sin(a), 0.2, math.cos(a))) for a in (0.4, 1.9, 3.4, 4.9)], min_distance=3)
    # Relay Four
    L.zone("Relay", (30, -1, 15), (42, 6, 25), "Relay Four", ambience="station", music="silence")
    L.node("UpgradeBench", (33.0, 0, 18.25), 90, name="Bench"); L.checkpoint("RelaySave", 36, 0, 20, 90, size=(6, 3, 6), restore_health=70)
    L.pickup("shells", 33.0, 0.98, 19.65, 6, name="RelayShells"); L.pickup("rivets", 37.0, 0.05, 19.8, 30, name="RelayRivets"); L.pickup("injector", 35.5, 0.79, 23.0, 1, name="RelayInjector")
    L.log("LogWho", 35.42, 0.785, 23.02, "Telex, head office to Relay Four", TEXT["who"])
    L.log("LogSurvey", 34.4, 0.995, 16.9, "Site survey, first page", TEXT["survey"], pitch=21.8)


def gardens(P):
    L = P.L; x, z = body.GARDEN
    L.zone("Gardens", (x - 17, -3, z - 17), (x + 17, 42, z + 17), "The Hanging Gardens", ambience="body", music="tense", objective="Shoot the feeders, then burn the node")
    L.checkpoint("GardenDoor", -42, -0.6, 1.8, 90, size=(4, 3, 5))
    at = lambda a, y, r=12.6: ring_at((x, z), r, a, y)
    P.node("GardenNode", (-59.4, 26.0, 14.4), "l4_garden", [((x, 6, z), at(205, 0.1, 1)), ((x, 13, z), at(60, -0.02, 1)), ((x, 20, z), at(325, 0.05, 1)), ((x, 26.5, z), at(230, 0.28, 1))], 20)
    # Spitters stay where they come in and shoot, so they come in where the fight is: on the floor and the first shelf for the one, on top for the other
    every = "skitter, host, stalker, brood, spitter"; low = [(*at(300, -1, 11), 120), (*at(20, -1, 11), 200), (*at(170, -1, 9), 0), (*at(30, 10.5), 210), (*at(-6, 10.5), 174)]
    high = [(*at(-60, 15.0), 120, "skitter"), (*at(-140, 22.35, 11.6), 40, "skitter")]; top = (*at(-200, 26, 11.4), 20)
    walls = [((x, y, z), at(a, 0.1, 1)) for a, y in ((0, 5), (70, 7), (140, 9), (215, 11), (290, 14), (330, 6))]
    P.fight("GardenFight", (x - 13, -2, z - 13), (x + 11, 34, z + 13), ["skitter*4", "spitter, host, skitter*3", "host*2, spitter, skitter*3"], floor=[(*f, every) for f in low] + high + [(*top, "skitter")], walls=walls,
        residents=[("spitter", *at(-50, 14.0), 130), ("spitter", *at(-130, 20.7, 11.6), 50)], min_distance=6)
    P.fight("GardenRage", (x - 13, 24, z - 13), (x + 13, 34, z + 13), ["skitter*4, spitter"], floor=low + high + [(*top, "skitter, spitter")], walls=[((x, 28, z), at(a, 0.15, 1)) for a in (80, 170, 250, 340)], trigger=2, min_distance=4)
    for i, (a, y, r) in enumerate(((95, 14.6, 9.0), (262, 23.2, 9.0), (176, 29.8, 8.6))):
        P.hook(f"GardenHook{i}", at(a, y, r))
    for i, (a, y, k, n) in enumerate(((250, -1, "rivets", 24), (330, -1, "shells", 6), (10, 10.5, "rivets", 24), (-88, 18, "injector", 1), (-150, 22.6, "shells", 6), (-255, 26, "rivets", 30), (60, -1, "rivets", 20), (75, 10.5, "shells", 6))):
        q = (-68.5, 22.55, 12.5) if i == 4 else at(a, y, 11.0); L.pickup(k, q[0], q[1] + 0.05, q[2], n, name=f"Garden{i}", reach=False)
    d = np.array([-5.0, 0, -2.0]); L.node("FeverValve", (x - 14.2, 11.9, z - 7.5), math.degrees(math.atan2(d[0], d[2])), name="CellDoor", radius=1.9, flag="l4_garden", sick=True)
    L.secret("Cell", (x - 26.5, 10, z - 15), (x - 17.6, 16, z - 7), "What the Garden Kept", reach=False)
    L.pickup("amber", x - 23.5, 10.85, z - 12.5, 4, name="CellAmber", reach=False); L.log("LogTin", x - 21, 10.82, z - 10, "Scratched inside a ration tin", TEXT["tin"], reach=False)


def nursery(P):
    L = P.L
    L.zone("Nursery", (-50, -16, -89.9), (-9, 1, -50), "The Nursery", ambience="body", music="silence", objective="Go quietly. Something here is frightened")
    L.checkpoint("NurseryDoor", -31, -13.0, -48.5, 0, size=(5, 4, 4))
    # One of the three is healed by kindness: the puzzle `rhythm` in the room at body.NERVE. Nothing hostile lives down here.
    x, y, z = body.NERVE
    L.checkpoint("NerveSave", x, y, z + 3.5, 0, size=(5, 3, 3), restore_health=100)
    L.node("ObjectiveMarker", (x, y + 1.5, z - 5), name="NerveMarker", active=False, when_flag="l4_hub", until_flag="l4_nursery")
    for i, (px, py, pz, k, n) in enumerate(((-28.6, -14.1, -52.5, "flare", 3), (-19, -15, -62, "shells", 8), (-45.5, -15, -68, "rivets", 24), (-30, -15, -82, "injector", 1), (-46, -14.2, -86, "rivets", 24))):
        L.pickup(k, px, py + 0.05, pz, n, name=f"Nursery{i}", reach=False)
    L.secret("Crack", (-20, -16, -95.5), (-12, -11, -88.8), "The First Core", reach=False); L.log("LogIri", -16.5, -15.15, -93, "Pinned under a stone, in Vance's hand", TEXT["iri"], reach=False); L.pickup("amber", -14.4, -15.15, -92.4, 3, name="CrackAmber", reach=False)


def ride(P):
    L = P.L
    L.zone("Dock", (40, -6, 0), (62, 8, 20), "The Canal", ambience="body", music="calm", objective="Ride a clot. Lean to steer")
    L.zone("Vein", (60, -9, -100), (150, 6, 44), "", announce=False, ambience="body", music="calm")
    L.zone("Pipes", (31, -8, -104), (72, 3, -76), "", announce=False, ambience="body", music="tense")
    L.zone("Basin", (13, -9, -72), (45, 7, -43), "The Choked Basin", ambience="body", music="tense", objective="Shoot the feeders, then burn the node")
    L.checkpoint("DockSave", 46.5, -2.8, 9.5, -90, size=(5, 3, 6), restore_health=100); L.checkpoint("BasinSave", 28, -5.2, -48.6, 0, size=(12, 3, 4), restore_health=70)
    L.pickup("rivets", 46, -2.85, 14, 30, name="DockRivets"); L.pickup("injector", 47.2, -2.85, 14.6, 1, name="DockInjector"); L.pickup("shells", 53, -2.85, 4.4, 6, name="DockShells")
    # The rapids: off the walls and onto the clot
    P.fight("Rapids", (99, -8, -56), (112, 2, -26), ["skitter*3", "skitter*2"], walls=[((104, -3, -36), (1, .2, 0)), ((105, -3, -44), (-1, .3, 0)), ((104, -3, -52), (1, .4, 0)), ((102, -3, -58), (-1, .3, .2))], floor=[], min_distance=5)
    P.fight("ValveRoom", (80, -8, -80), (100, 7, -60), ["skitter*3", "spitter, skitter*2"], floor=[(84.2, -4.95, -64.6, 0, "spitter, host"), (89.5, -5.0, -62.4, 0, "spitter, host")], walls=[((90, 0, -71), (math.sin(a), .3, math.cos(a))) for a in (.5, 1.6, 2.7, 3.9, 5.2)], min_distance=5)
    L.pickup("injector", 90.5, -4.93, -62.5, 1, name="ValveInjector", reach=False); L.pickup("rivets", 86.5, -4.88, -63.0, 24, name="ValveRivets", reach=False)
    # Pipes: a torn line blows across the blood. The bay beside it
    for i, (px, py, pz, yaw) in enumerate(((57.5, -4.4, -95.2, 180), (42.8, -4.4, -95.0, 200))):
        L.node("FeverSteam", (px, py, pz + 2.6), yaw, name=f"Jet{i}", size=[1.6, 1.8, 6.0], offset=i * 2.4)
    L.log("LogLine", 50.6, -4.72, -97.0, "Line 4 day book", TEXT["line"], reach=False); L.pickup("shells", 48.9, -4.2, -99.4, 6, name="BayShells", reach=False); L.pickup("flare", 55.0, -5.15, -97.2, 2, name="BayFlares", reach=False)
    P.fight("FineVessel", (42, -9, -76), (62, 0, -65), ["skitter*3"], walls=[((55, -4, -70.5), (0, .5, 1)), ((50, -4, -70), (0, .5, -1)), ((46, -4, -71), (.2, 1, .2))], min_distance=8)
    # The veil in the slow water
    L.secret("Veil", (140, -4, -52), (150, 3, -42), "Behind the Breath", reach=False); L.pickup("amber", 146.6, -2.55, -47.6, 3, name="VeilAmber", reach=False); L.pickup("injector", 144, -2.55, -49, 1, name="VeilInjector", reach=False)
    c = (29, -2.0, -57); d = lambda a, y=0.0: (math.sin(math.radians(a)), y, -math.cos(math.radians(a)))
    P.node("CanalNode", (17.6, -5.0, -63.0), "l4_canal", [(c, d(25, 0.05)), (c, d(100, 0.15)), (c, d(205, 0.55)), ((29, -3.4, -60), d(330, 0.1))], 110)
    floor = [(18, -5.2, -52, -60), (38, -5.2, -49, 60), (41, -4.8, -60, 90), (21, -3.2, -66.5, 180, "spitter, skitter"), (41, -4.6, -61.6, 90, "spitter")]
    walls = [(c, d(a, y)) for a, y in ((0, .3), (60, .4), (130, .3), (190, .35), (265, .4), (310, .3))]
    P.fight("BasinFight", (15, -8, -70), (43, 5, -45), ["host*2, skitter*3", "spitter*2, skitter*4", "host*2, stalker"], floor=floor, walls=walls, min_distance=6)
    P.fight("CanalRage", (15, -8, -70), (43, 5, -45), ["skitter*5, host"], floor=floor, walls=walls, trigger=2, min_distance=6)
    for i, (px, py, pz, k, n) in enumerate(((23, -5.15, -48.8, "rivets", 30), (35, -5.15, -48.4, "shells", 10), (41, -4.75, -57, "injector", 1), (17.6, -5.1, -56, "rivets", 36), (39.5, -5.0, -52, "rivets", 24))):
        L.pickup(k, px, py, pz, n, name=f"Basin{i}", reach=False)


def bore(P):
    L = P.L
    p = solids.smooth_path(np.array(body.BORE, float), 1.0); s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    at = lambda q: np.array([np.interp(q, s, p[:, k]) for k in range(3)])
    even = [at(q).round(3).tolist() for q in np.arange(0, s[-1], 1.0)]
    print("bore", round(float(s[-1]), 1), "m")
    L.zone("Wound", (-14, -4, -100), (14, 9, -36), "The Wound", ambience="body", music="tense", direct="d4_rig", objective="Follow the rig", set_flag="l4_bore")
    L.zone("Deeper", (-24, -14, -266), (11, 8, -100), "", announce=False, ambience="heart", music="tense")
    L.checkpoint("BoreMouth", *at(14), 0, size=(7, 4, 5), restore_health=100)
    L.node("FeverRig", even[26], name="Rig", path=even, finish_at=float(s[-1]) - 27)
    side = lambda q, off, up=0.0: tuple(at(q) + np.array([off, up, 0]))
    # Side vessels, in the order of body.rig
    mouth = [(13.9, -0.1, -76.3), (-5.5, -0.5, -97), (14, -1.6, -116.5), (-11.5, -2.8, -138.5), (5.5, -3.8, -164.5), (-18, -4.6, -183), (7.5, -5.8, -198)]
    P.fight("Bore1", (-6, -4, -84), (14, 7, -64), ["skitter*4", "host*2, skitter*3"], floor=[(*mouth[0], -70), (*mouth[1], 70), (*side(66, 0), 0)], walls=[((6, 3, -76), (1, .6, 0)), ((6, 3, -90), (-1, .8, 0)), ((5, 3, -96), (1, .8, 0))], min_distance=10, next_when_left=2)
    P.fight("Bore2", (-8, -7, -150), (10, 5, -118), ["host, spitter, skitter*3", "host*2, skitter*4"], floor=[(*mouth[2], -70), (*mouth[3], 80), (*mouth[4], -70), (*side(122, 0), 0, "spitter, host")], walls=[((0, 0, -132), (1, .7, 0)), ((-2, 0, -140), (-1, .7, 0)), ((-4, -1, -150), (.4, 1, 0))], min_distance=10, next_when_left=2)
    P.fight("Bore3", (-16, -10, -200), (6, 3, -172), ["stalker, skitter*4", "host*3, spitter, skitter*4"], floor=[(*mouth[4], -70), (*mouth[5], 80), (*mouth[6], -80), (*side(176, 0), 0, "spitter, host")], walls=[((-8, -2, -182), (1, .7, 0)), ((-6, -3, -194), (-1, .7, 0)), ((-5, -3, -200), (.3, 1, 0))], min_distance=10, next_when_left=2, nightmare_waves=["foreman"])
    for i, (q, off, yaw) in enumerate(((84.8, 2.6, 90), (104.8, 2.6, 78), (150.6, 2.4, 95))):
        x, y, z = at(q); L.node("FeverSteam", (x + off - 2.2, y + 1.2, z), yaw, name=f"BoreJet{i}", size=[1.7, 2.4, 5.4], offset=i * 1.9, blow=2.4, rest=2.8)
    for i, q in enumerate((58, 112, 160)):
        x, y, z = at(q); f = at(q + 1) - at(q - 1); L.node("FeverValve", (x, y + 2.6, z), math.degrees(math.atan2(f[0], f[2])), name=f"Closing{i}", radius=5.4, sick=False, start_open=True, speed=0.4)
    for i, (q, off, k, n) in enumerate(((30, -1.55, "rivets", 36), (31.4, -1.45, "shells", 8), (76, 2.6, "injector", 1), (54, 2.4, "rivets", 24), (100, -2.4, "rivets", 30), (116, -2.6, "shells", 8), (139, 2.4, "rivets", 30), (164, -2.6, "injector", 1), (166, -2.4, "shells", 8), (172, 2.4, "rivets", 30))):
        x, y, z = side(q, off); L.pickup(k, x, y + 0.05, z, n, name=f"BoreFind{i}", reach=False)
    L.checkpoint("BoreSave", *at(64), 0, size=(8, 5, 4), restore_health=60); L.checkpoint("BoreSave2", *at(116), 0, size=(8, 5, 4), restore_health=100)
    L.secret("Memo", (11, -4, -121), (19, 2, -113), "Thanked for Their Patience", reach=False); L.log("LogMemo", 15.0, -1.36, -117.0, "Halden Deep staff bulletin, not for circulation", TEXT["memo"], reach=False); L.pickup("amber", 15.8, -1.36, -117.8, 3, name="MemoAmber", reach=False)
    # The way the wardens know: only a living escort opens it
    L.node("FeverValve", (-11.5, -4.6, -206), math.degrees(math.atan2(-7, -4)), name="KinWay", radius=2.5, flag="l4_side"); L.pickup("injector", -19.6, -5.35, -217, 1, name="KinInjector", reach=False); L.pickup("amber", -20.4, -5.3, -219, 3, name="KinAmber", reach=False); L.pickup("rivets", -19, -5.2, -222, 20, name="KinRivets", reach=False)
    L.node("TriggerVolume", (-6, -4.5, -202), name="KinTrigger", size=[14, 6, 8])
    z = at(s[-1] - 21); f = at(s[-1] - 20) - at(s[-1] - 22); L.node("FeverValve", (z[0], z[1] + 2.4, z[2]), math.degrees(math.atan2(f[0], f[2])), name="LastRing", radius=5.6, start_open=True, speed=0.3)
    L.zone("Torn", (11, -8, -248), (36, 8, -222), "", announce=False, ambience="body", music="calm", objective="")
    L.node("TriggerVolume", (21, -4.5, -234.5), name="TheEnd", size=[7, 5, 16]); L.mark("exit", 14, -6.5, -232, kind="objective")
    L.node("ObjectiveMarker", (13, -5, -232), name="TearMarker", active=False, when_flag="l4_bore")


TEXT = dict(
    who="RE YOUR QUERY OF THE 9TH.\n\nPLEASE STOP ASKING WHO IS KNOCKING. THE CORRECT WORD IS WHAT.\n\nCONTINUE DRILLING.\n\nHEAD OFFICE",
    survey="Prepared for Halden Deep before Station Nine was built.\n\nDensity: as sea water.\nTemperature at depth: 37 degrees, summer and winter.\nInterval between tremors: nine seconds.\nPosition: see attached. Then see attached again a week later.\n\nOur advice is not to dig.\n\n(Stamped across the page: SITE APPROVED)",
    tin="Day 6 in here. The sick wall shut behind me. The clean wall hasn't.\n\nPut my cut hand on it to sleep. Woke up and the cut was gone.\n\nShe mends whatever she is allowed to. Tell the doctor she was right.\n\nPetrie",
    line="Mon  2,000 litres\nTue  2,000 litres\nWed  1,400. Pressure dropping.\nThu  Turned the pump up as instructed.\nFri  900. It has gone a funny colour.\nSat  Turned the pump up as instructed.\nSun  Nothing. Then a lot of something else.",
    iri="Red amber is her blood, clotted hard enough to blunt a drill.\n\nThe infection came in through our boreholes. It leads back to the drill.\n\nPull the drill out and I think she can do the rest. I've seen her close a wound the size of a church.\n\nI. Vance",
    memo="The new rig needs nobody aboard. That was rather the point of it.\n\nIt will carry on to the bottom whatever happens on the surface, and the bottom is where the value is.\n\nStaff on Station Nine are thanked for their patience. There is no need to tell them.",
)


def build(L):
    P = Play(L)
    for n, x, y, z, reach in (("court", 0, 9.5, 71, 1), ("balcony", 0, 9.5, 26, 1), ("hall floor", 3, 0, 14, 1), ("hall north", 0, 0, -22, 1), ("foot of windpipe", 0, -14, 3, 1), ("garden floor", -62, -1, 4, 1), ("garden shelf", -50, 10.5, -4, 1),
            ("nursery", -30, -15, -62, 1), ("nursery deep", -41, -14.2, -80, 1), ("dock", 49, -2.9, 9, 1), ("basin bank", 28, -5.2, -49, 1), ("relay", 36, 0, 20, 1), ("bore start", 4, 0, -56, 1), ("bore middle", 0, -3, -130, 1), ("gallery w", -25.5, 9.5, -8, 1), ("gallery n", 2, 9.5, -27, 0), ("gallery e", 27, 9.5, -2, 0)):
        L.mark(n, x, y, z, reach=bool(reach))
    breath(L); canal(L)
    for part in (arrival, hub, gardens, nursery, ride, bore):
        part(P)
