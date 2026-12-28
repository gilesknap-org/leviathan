"""Level 1, Station Nine. Plan, routes and fights: deep/docs/levels/l1_station.md.

The player comes ashore at z = 84 and works north (-Z). Station floors are at y 0, the tunnel at -6, the pump hall at -4,
the gallery at -14 and the lift at -24.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent))
import field
import fittings
import names
import pair
import sets
import solids
from cavekit import Level
from texts import LOGS

SEA = -2.2


def ground(X, Z):
    s = lambda a, b, v: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1))
    shore = 55 + 3 * np.sin(X / 9 + 0.6)
    h = np.interp(Z - shore, [-16, -5, 0, 9, 40], [0, -0.35, -1.7, -3.3, -4.2])
    west, east = s(24, 33, -X), s(25, 34, X)
    h = np.maximum(h, h + (9.5 * west + 9.0 * east) * s(66, 44, Z))
    cliff = s(5.5, 3.0, Z)
    h = np.where(cliff > 0, np.maximum(h, (13.5 + 1.2 * np.sin(X / 7)) * cliff), h)
    # The path up to the light, cut into the eastern headland
    way = np.clip((X - 18) / 22, 0, 1); near = np.exp(-((Z - 38 + 14 * way) / 3.2) ** 2)
    return h + (way * 9.0 - h) * near * (X > 17) * s(48, 42, X)


def cliffs():
    """Scenery past the end of the walkable rock: both headlands fall into the sea, with stacks further out."""
    m = solids.Mesh(); rng = np.random.default_rng(4); noise = solids.field.noise
    out = np.array([-0.7, 0.3, 1.4, 2.6, 3.3, 3.8, 4.4, 5.6, 6.2, 6.7, 7.4, 8.8, 10.0]); fall = np.array([0, 0, 0.02, 0.07, 0.17, 0.3, 0.42, 0.48, 0.6, 0.74, 0.86, 0.94, 1.0])
    t = np.linspace(0, 1, 29); out, fall = (np.interp(t, np.linspace(0, 1, 13), v) for v in (out, fall)); zs = np.arange(-70, 74, 1.0)
    for side in (1, -1):
        top = ground(np.full(len(zs), 56.0 * side), np.maximum(zs, -6)) * np.interp(zs, [-70, -40, -6], [0.1, 0.7, 1.0])
        v = np.empty((len(zs), len(t), 3))
        for i, z in enumerate(zs):
            for j in range(len(t)):
                y = top[i] + 0.05 - 0.6 * (j == 0) - fall[j] * (top[i] - SEA + 3)
                n = noise(z * 0.11, y * 0.12, side * 7.0, 3) * 3.4 + noise(z * 0.36, y * 0.42, side * 3.0, 5) * 1.3 + noise(z * 1.1, y * 1.2, 1.0, 8) * 0.35
                k = min(1.0, t[j] * 5)
                v[i, j] = side * (56 + out[j] + (n + 1.2) * k), y + noise(z * 0.5, j * 0.4, 2.0, 6) * 0.5 * k, z + noise(z * 0.4, y * 0.4, 9.0, 7) * 0.8 * k
        a = (np.arange(len(zs) - 1)[:, None] * len(t) + np.arange(len(t) - 1)).ravel(); b = a + len(t)
        idx = np.concatenate([np.stack([a, b, a + 1], 1), np.stack([a + 1, b, b + 1], 1)])[:, ::side]
        v = v.reshape(-1, 3); m.add("rock_prop", v, solids.normals(v, idx), idx, wet=np.interp(v[:, 1], [SEA, SEA + 5], [1.0, 0.5]))
        for z in np.arange(8, 50, 3.1):  # stones along the join
            z += rng.uniform(-1.2, 1.2); r = rng.uniform(0.35, 1.1); y = float(ground(np.array([56.0 * side]), np.array([z]))[0])
            m.rock("rock_prop", r, (side * rng.uniform(54.7, 56.0), y - 0.3 - 0.25 * r, z), rng.uniform(0, 360), seed=int(rng.integers(99)), detail=2, squash=(1.2, 0.8, 1.0), wet=0.6)
    for x, z, r, tall in ((84, 4, 6, 2.0), (93, 12, 3.4, 1.5), (104, 58, 7, 1.5), (76, 47, 2.6, 1.3), (140, 28, 11, 1.9), (128, -48, 13, 1.6), (70, 112, 6, 1.4), (-86, 62, 7, 1.7), (-112, 20, 11, 1.6)):
        m.rock("rock_prop", r, (x, SEA - 0.2 * r, z), rng.uniform(0, 360), seed=int(x + z) % 97, detail=3, rough=0.5, squash=(0.8, tall, 1.0), wet=0.8)
    return m


class Build:
    def __init__(self):
        self.L = Level("l1_station", "Station Nine", seed=9); self.lamps = 0

    # ---- small helpers ----
    def sign(self, name, x, y, z, yaw, w=1.2, h=0.6):
        m = solids.Mesh(); m.quad(name, w, h, (x, y, z), solids.yaw_matrix(yaw)); m.box("steel_dark", (w + 0.06, h + 0.06, 0.02), (x + 0.013 * math.sin(math.radians(yaw)), y, z + 0.013 * math.cos(math.radians(yaw))), yaw, bevel=0.004)
        self.L.mesh(m, solid=False, name="Sign", far=45)

    # ---- the three circuits: one colour each, from the board in the canteen to the breaker ----
    CIRCUITS = dict(dorms=("line_blue", "4aa2ff", "blue"), shop=("line_yellow", "ffb21e", "yellow"), tunnel=("line_green", "38e070", "green"))

    def breaker(self, circuit, x, y, z, yaw, name, verb):
        """The cabinet in a painted frame, with its name and two lamps that burn in its colour until it is thrown."""
        L = self.L; paint, glow, plate = self.CIRCUITS[circuit]; R = solids.yaw_matrix(yaw); at = lambda *p: np.array([x, y, z]) + R @ np.array(p, float); m = solids.Mesh()
        L.piece("breaker", x, y, z, yaw)
        for s in (-1, 1):
            m.box(paint, (0.14, 2.86, 0.14), at(s * 0.92, 1.43, -0.52), R, grime=0.25); m.box("steel_dark", (0.24, 0.03, 0.24), at(s * 0.92, 0.015, -0.52), R, bevel=0.004)
            m.box(paint, (0.06, 0.06, 0.6), at(s * 0.92, 2.7, -0.24), R, bevel=0.004)
        m.box(paint, (1.98, 0.5, 0.12), at(0, 2.6, -0.52), R, grime=0.2); names.board(m, "BREAKER", at(0, 2.6, -0.6), yaw, 0.42, 1.8, plate)
        m.box("steel_dark", (1.4, 0.035, 0.2), at(0, 2.87, -0.62), R, bevel=0.004); m.box("lamp_glass", (1.3, 0.02, 0.04), at(0, 2.845, -0.68), R, bevel=0.0)
        L.mesh(m, name="BreakerFrame", solid=False)
        L.node("Breaker", at(0, 1.2, -0.55), yaw, name=name, flag="l1_" + circuit, verb=verb, hold_time=0.6, children=[dict(type="Node3D", name="Lever", mesh="breaker_lever", pos=(0, 0, 0.02), yaw=0)])
        for i, s in enumerate((-1, 1)):
            L.node("PilotLamp", at(s * 0.92, 2.94, -0.52), yaw, name=f"Beacon{circuit}{i}", color=glow, until_flag="l1_" + circuit, after="e8fff0", size=0.1, reach=7.0 if i else 0.0, energy=2.4)
        L.node("PilotLamp", at(0, 1.78, -0.56), yaw, name=f"Tell{circuit}", color="ff3a20", until_flag="l1_" + circuit, after="50ff80", size=0.05)

    def log(self, id, x, y, z, yaw=0.0, **k):
        self.L.piece("papers", x, y - 0.01, z, yaw, 0.55, collide=False); self.L.log("Log_" + id, x, y + 0.03, z, *LOGS[id], yaw=yaw, **k)

    def props(self, *rows):
        for r in rows:
            self.L.piece(*r)

    def trodden(self, *ways):
        """Where feet have gone from door to door for forty years: x, z to x, z."""
        for x0, z0, x1, z1 in ways:
            l = math.hypot(x1 - x0, z1 - z0); n = max(1, round(l / 4.5))
            for i in range(n):
                t = (i + 0.5) / n
                self.L.decal("worn", x0 + (x1 - x0) * t, 0, z0 + (z1 - z0) * t, (1.9, l / n * 1.25), roll=math.degrees(math.atan2(x1 - x0, z1 - z0)) + 180 * (i % 2), depth=0.12)

    def swept(self, x0, z0, x1, z1):
        """The dirt a mop leaves along the four walls of a room."""
        for a, b, fixed, roll in ((x0, x1, z0, 0), (x0, x1, z1, 180), (z0, z1, x0, 90), (z0, z1, x1, -90)):
            n = max(1, round((b - a) / 5)); l = (b - a) / n; s = 0.62 if fixed in (x0, z0) else -0.62
            for i in range(n):
                m = a + (i + 0.5) * l
                self.L.decal("edge_dirt", *((m, 0, fixed + s) if roll in (0, 180) else (fixed + s, 0, m)), (l * 1.12, 0.9), roll=roll, depth=0.15)

    # ---- 1. Shore, jetty, yard ----
    def surface(self):
        L = self.L
        L.terrain((-56, -6, 56, 108), ground, rough=0.45, wet=0.7)
        L.carve_box((-16.4, -0.3, 3.4), (20.4, 9.0, 9.0))
        for x0, z0, x1, z1 in ((-56, 34, 56, 160), (56, -340, 400, 160), (-400, -340, -56, 160), (-400, 160, 400, 480)):
            L.water(x0, z0, x1, z1, SEA, "sea")
        L.mesh(cliffs(), solid=False, name="Cliffs")
        L.node("WaterVolume", (0, SEA, 76), name="Surf", size=(104, 3, 60))
        # Unseen edges: the open sea and the headlands
        for lo, hi in (((-56, -6, 95), (56, 6, 96)), ((-30, -6, 60), (-29, 8, 96)), ((36, -6, 60), (37, 8, 96))):
            L.colliders.append((lo, hi))
        # Jetty: sound at the sea end, broken in the middle, landing on the beach
        for z in (88, 84, 80, 76, 72):
            L.piece("jetty_deck", 2, 0, z, 0, tilt=(0, 0))
        one = dict(layer="solo_only")  # two let the middle down themselves: pair.py
        L.piece("jetty_deck", 2.3, -0.75, 67.6, 4, tilt=(-17, 7), **one); L.piece("jetty_post", 1.2, -1.75, 68.2, 40, collide=False, **one); L.piece("jetty_post", 3.5, -1.9, 67.9, 10, collide=False, **one); L.piece("jetty_deck", 1.7, -0.5, 61.4, -3, tilt=(9, -4), **one)
        for z in (57.6, 53.6):
            L.piece("jetty_deck", 2, -0.18, z, 1)
        for z in range(56, 92, 4):
            for x in (0.1, 3.9):
                if z not in (64, 68):
                    L.piece("jetty_post", x, 0.05, z)
        L.piece("jetty_post", 0.4, -0.7, 65.6, tilt=(14, 18), **one); L.piece("jetty_post", 4.3, -1.0, 64.5, tilt=(-10, -24), **one)
        L.node("NellieAshore", (11.5, SEA + 0.7, 84.0), -135, name="Nellie", pitch=2.5, roll=4)
        L.cable((5.5, 0.1, 80.8), (3.96, 0.62, 83.87), 0.2, 0.03, "rope"); L.cable((7.95, -0.11, 77.84), (4.03, 0.6, 76.06), 0.35, 0.03, "rope")
        for x, z, k, y in ((11.5, 78, 2.0, 200), (10.5, 90, 1.7, 20), (17.8, 87.2, 2.4, 100), (-9, 66, 1.6, 40), (-14, 72, 2.2, 160), (12, 62, 1.5, 300), (-7, 86, 1.3, 90)):
            L.piece("boulder", x, SEA - 0.9, z, y, k)
        # Survey posts: a line that used to be at the water's edge
        for i, x in enumerate((-16, -10, -4, 9, 15)):
            L.piece("survey_post", x, -0.32, 45.6 + 0.4 * math.sin(i * 2), 180)
        self.log("survey", -9.4, 0.02, 44.9, 20)
        L.decal("chalk_shore", -9.6, 0.0, 43.4, (2.2, 1.1))
        # Yard: containers make an S through to the door, floodlights pull the eye along it
        self.props(("container@red", -9.5, 0, 36, 14), ("container@orange", 13, 0, 33, -72), ("container@green", 17.6, 0, 27.5, 86), ("container@orange", -15, 0, 25, 92), ("container", -15.4, 2.6, 25.4, 86),
            ("crane", -19, 0, 14, 40), ("flood_mast", 9.5, 0, 38, 30), ("flood_mast", -8.6, 0, 14, 150),
            ("crate_steel", 7.4, 0, 29, 20), ("crate_steel", 8.8, 0, 30.2, 50), ("crate_wood", 7.4, 0.82, 29.0, 5), ("crate_wood", -5.5, 0, 24, 30), ("crate_wood", -4.4, 0, 23, 70),
            ("barrel_group", 6.6, 0, 8.4, 20), ("barrel", -11.2, 0, 31.5, 0), ("minecart_ore", -5.2, 0, 11.5, 0), ("minecart_tipped", -8.3, 0, 18.6, 50), ("pallet", 9.4, 0, 12.2, 15), ("tarp_covered", 9.4, 0.14, 12.2, 15), ("cable_reel", -12.8, 0, 8.6, 60), ("sandbags", 4.9, 0, 21.4, 12), ("sandbags", -0.6, 0, 20.8, -8))
        for x in range(-26, -13, 4):
            L.piece("fence", x + 2, -0.08, 41, 0)
        for x in (14, 18):
            L.piece("fence", x + 2, 0, 41.5, 4)
        L.piece("fence", 10.6, 0.05, 41.2, 10, tilt=(-62, 0), collide=False)
        # Rails from the workings, going nowhere now
        for i, z in enumerate((8, 12, 16, 20, 24, 28)):
            L.piece(("rail_straight", "rail_straight_b")[i % 2], -5.2, 0, z, 180 * (i // 2 % 2))
        L.piece("rail_buffer", -5.2, 0, 31, 180)
        # Front of the station: two storeys of concrete against the cliff
        for x in range(-14, 19, 4):
            for y in (0, 4):
                if (x, y) != (2, 0):
                    L.piece("wall_concrete" if (x + y) % 3 else "wall_window", x, y, 4, 180)
        L.piece("wall_big@red", 2, 0, 4, 180)
        front = solids.Mesh(); front.span("mat_concrete", (-16.4, -0.4, 3.6), (20.4, 0.0, 9.3), bevel=0.05, grime=0.35); front.span("concrete", (-16.4, 8, 2.6), (20.4, 8.7, 5.0), bevel=0.06, grime=0.3); front.span("concrete", (-1.4, 3.7, 4.2), (5.4, 4.05, 6.4), bevel=0.05, grime=0.3)
        for x in (-1.2, 5.2):
            front.beam("steel_dark", (x, 3.7, 6.2), (x, 5.6, 4.3), (0.08, 0.08))
        L.mesh(front, name="Front")
        self.sign("sign_station", 2, 5.7, 4.52, 180, 7.0, 1.75); self.sign("sign_halden", -7.9, 2.2, 4.5, 180, 1.8, 0.9); self.sign("sign_muster", 8.4, 1.9, 4.5, 180, 1.0, 0.7)
        L.decal("paint_keepout", 10.6, 1.8, 4.6, (3.0, 1.5), "n"); L.decal("blood_hand", 4.35, 1.3, 4.6, (0.4, 0.4), "n", 12)
        L.piece("station_block", -13, 13.4, -3.5, 4, collide=False); L.piece("station_block", 21, 13.6, -4.5, -9, collide=False); L.piece("tank_big", 4, 13.6, -4.5, 0, collide=False)
        L.piece("radio_mast", -3.5, 13.4, -2.5, 20, collide=False); L.piece("tank_big", 33, 12.5, -2, 60, 0.8, collide=False)
        L.light("mast", 9.5, 0, 38, 30, 4, energy=16, reach=42, angle=44, priority=2.0, color="ffe0b0"); L.light("mast", -8.6, 0, 14, 210, energy=13, style="dying")
        self.props(("crate_stack", 5.2, 0, 34.6, 30), ("pallet", 4.2, 0, 32.6, 70), ("barrel", 3.4, 0, 33.4, 0), ("barrel_teal", -9.4, 0, 22.6, 0), ("barrel_burst", -1.6, 0, 16.2, 40), ("cable_bundle", -2.6, 0.02, 26.2, 10),
            ("sandbags", 1.7, 0, 20.6, 4), ("crate_wood_broken", 11.4, 0, 20.4, 60), ("crate_steel", 13.2, 0, 18.4, -20), ("pipe_straight", 12.0, 0.23, 24.6, 70), ("pipe_straight", 11.6, 0.23, 25.3, 76), ("pipe_straight", 11.8, 0.535, 24.95, 73), ("generator", -8.4, 0, 6.6, 180), ("sign_authorised", 5.5, 1.7, 4.132, 180, 1.2))
        L.light("flood", -3.4, 0, 27.6, 160, 8, energy=8, reach=26, angle=34, style="flicker"); L.light("fill", 2, 5, 34, reach=20, energy=1.0, color="88a4bc")
        for a, b in (((-3.4, 0.3, 27.6), (-8.4, 0.75, 6.9)),):
            L.cable(a, b, 0.0, 0.03)
        L.light("caged", 2, 3.6, 5.4, energy=4.5, reach=13, priority=2.0); L.light("spot", 2, 8.4, 8.6, 0, 52, energy=9, reach=12, angle=46, color="ffe2b8", shadow="off"); L.light("flood", -10, 0, 9.4, -20, 24, energy=9, reach=18, angle=46, shadow="off"); L.light("flood", 14.6, 0, 9.4, 20, 24, energy=9, reach=18, angle=46, style="flicker", shadow="off"); L.light("emergency", -3.5, 42.2, -2.5, 180, energy=7, reach=26);  L.light("emergency", -11.8, 2.9, 4.5, 180); L.light("emergency", 16, 2.9, 4.5, 180)
        L.light("fill", 2, 6, 60, reach=30, energy=1.2, color="6f8ea8"); L.light("fill", 0, 7, 24, reach=26, energy=0.9, color="6f8ea8")
        L.effect("rain", 0, 12, 50, size=(112, 40, 92.0)); L.effect("fog", 0, 1.2, 70, size=(30, 2, 14), amount=0.6)
        # The light on the headland
        L.piece("lighthouse", 45.5, 8.6, 20.5, 0); beam = [dict(type="WorldEffect", name=f"Beam{i}", kind="beam", pos=(0, 0, 0), yaw=180 * i, pitch=86, size=(0.6, 110, 8.0), amount=1.1, color="dfe9ff") for i in (0, 1)]
        L.node("Spinner", (45.5, 26.9, 20.5), 200, name="Lantern", speed=0.42, children=beam + [dict(type="LightFixture", name="Sweep", kind="spot", pos=(0, 0, -1), yaw=0, pitch=78, energy=30, reach=95, angle=6, fog=2.0, shadow="off", color="dfe9ff")]); L.light("fill", 45.5, 27, 20.5, reach=9, energy=3.0, color="dfe9ff")
        L.bars("Dunnage", *(("wood_wet", (11.8 + 0.7 * s - 0.17, 0.39, 24.95 + 0.21 * s + 0.6), (11.8 + 0.7 * s + 0.17, 0.39, 24.95 + 0.21 * s - 0.6), (0.14, 0.04)) for s in (-1, 1)))
        L.rope_rail((22, 2.0, 35.6), (30, 5.2, 30.1), (38, 8.4, 23.6))
        self.props(("crate_wood", 42.2, 8.9, 23.4, 25),); self.log("light", 42.2, 9.86, 23.4, 200)
        L.pickup("amber", 42.8, 9.1, 18.6, 3, name="AmberLight"); L.secret("SecretLight", (38, 7.5, 16), (48, 13, 27), "The keeper's lamp")
        # Boat cave behind the western rocks
        L.tunnel([(-22, -0.2, 47), (-28, -0.1, 47.5), (-32, 0, 45)], radius=1.5, wet=0.9); L.chamber((-37, 1.6, 43), (5.5, 3.6, 5), floor=0.0, wet=0.9)
        self.props(("boulder", -21.2, -0.9, 44.2, 30, 1.0), ("crate_wood", -38, 0, 40.6, 10), ("crate_wood", -36.8, 0, 40.2, 40), ("boots", -36.0, 0, 42.6, 200), ("bottle", -35.6, 0, 42.0, 0), ("shroud", -39.4, 0, 43.6, 75))
        self.log("supply", -38, 0.93, 40.6, 180); L.light("desk", -36.8, 0.9, 40.2, 200, color="ffb060", style="flicker")
        L.pickup("flare", -36.6, 0.06, 41.4, 2, name="FlaresBoat"); L.secret("SecretBoat", (-41, -0.5, 39), (-33, 4, 47), "Somebody waited for a boat")
        L.scatter("rock_b", 0.05, lo=(-30, -4, 40), hi=(30, 3, 70), up=(0.7, 1), align=0.6, scale=(0.5, 1.6), cluster=0.5, far=70)
        L.scatter("pebbles", 0.10, lo=(-30, -3, 36), hi=(30, 1, 62), up=(0.8, 1), align=0.9, cluster=0.4); L.scatter("kelp", 0.05, lo=(-30, -3, 48), hi=(30, -0.2, 62), up=(0.7, 1), align=1.0, cluster=0.5)
        L.scatter("rock_c", 0.03, lo=(-56, 1, 2), hi=(56, 12, 60), up=(0.6, 1), align=0.7, sink=0.3, scale=(0.6, 1.8), far=80)
        L.start(2, 0, 86, 0)
        # The end of the world: rock and sea stop at 56 m either way, so the player stops just short
        for x in (-55.6, 55.6):
            L.colliders.append(((x - 0.5, -12, 2), (x + 0.5, 34, 97)))
        L.colliders.append(((-56, -12, 94.8), (56, 34, 95.8)))
        L.zone("Shore", (-56, -6, 41), (56, 20, 96), "Halden Landing", ambience="amb_storm", music="silence")
        L.zone("Yard", (-34, -3, 4.2), (50, 20, 41), "Surface yard", ambience="amb_storm", music="silence", direct="d1_airlock", announce=False)

    # ---- 2. Airlock and reception: nothing happens, slowly ----
    def entrance(self):
        L = self.L; teal = {"wall_panel": 4, "wall_pipe": 1}
        L.room("Airlock", -4, -4, 8, 4, wall={"wall_concrete": 1}, floor="floor_grate", ceil={"ceil_pipe": 1}, circuit="main")
        L.door(2, 4, "x", leaf="door_blast", name="DoorSurface", yaw=0, depth=0.8)
        L.door(2, -4, "x", leaf="door_bulkhead", name="DoorReception")
        self.props(("locker", 6.0, 0, 3.1, 0), ("locker_open", -2.3, 0, 3.0, 0), ("bench", -2.6, 0, -1.4, 90), ("boots", -2.6, 0, 0.3, 80), ("boots", -2.5, 0, 0.9, 100), ("helmet", -2.6, 0.48, -1.2, 60))
        self.log("gate", -2.6, 0.48, -1.9, 80); L.light("emergency", 2, 3.0, -3.55, 180); L.light("fill", 2, 2.4, 0, reach=9, energy=0.7, color="8a6a50")
        L.decal("blood_drag", 3.2, 0, 0.2, (1.4, 3.6), roll=8); L.decal("claw", 0.6, 1.5, -3.6, (1.1, 1.1), "n")
        L.room("Reception", -8, -20, 12, -4, wall=teal, floor=lambda i, k: ("floor_plate" if i == 2 else {(0, 1): "floor_lino_c", (0, 2): "floor_lino_b"}.get((i, k), "floor_lino"), 0), ceil={"ceil_light": 2, "ceil_panel": 2, "ceil_pipe": 1}, circuit="main", lit=0.9)
        for x in (-4, 8):
            for z in (-16, -8):
                L.piece("pillar", x, 0, z)
        L.light("tube", -6, 3.4, -9, 90, style="dying", energy=4.0, reach=9, shadow="on"); L.light("caged", 5.2, 3.4, -16.6, reach=10, energy=4.4, style="flicker"); L.light("fill", 2, 2.6, -12, reach=13, energy=0.35, color="7a8a90")
        self.props(("reception_desk", 2, 0, -13.5, 180), ("chair", 1.4, 0, -14.6, 160), ("cabinet", -6.9, 0, -18.9, 180), ("cabinet", -6.3, 0, -18.9, 180), ("bench", -7.2, 0, -7.4, 90), ("bench", -7.2, 0, -10.4, 90), ("radio_transmitter", -2.4, 0, -19.1, 180), ("noticeboard", 9.05, 1.9, -19.674, 180), ("poster_family", -7.676, 2.15, -10.45, -90), ("poster_deeper_together", -7.674, 1.9, -12.5, -90), ("poster_red_amber", 11.674, 1.9, -16.5, 90), ("chair_fallen", 3.2, 0, -15.6, 30), ("desk", 7.4, 0, -17.4, 90), ("cable_bundle", -0.9, 0, -18.3, 40), ("vending", 10.9, 0, -7.4, 90),
            ("speaker", 4.3, 3.0, -19.55, 180), ("clock", 6.2, 2.7, -19.6, 180), ("radio", 0.4, 1.06, -13.6, 0), ("mug", 2.7, 1.06, -13.4, 0), ("chair", 4.4, 0, -10.0, 250), ("shelf", -4.4, 0, -19.2, 180), ("book", -4.4, 1.05, -19.1, 20), ("crate_wood", -7.0, 0, -15.6, 12), ("papers", 3.3, 0.01, -8.4, 30, 0.6), ("papers", 1.0, 0.01, -9.6, 100, 0.6), ("papers", 5.9, 0.01, -16.4, 10, 0.6), ("shelf", 11.2, 0, -14.6, 90), ("crate_wood_small", -5.4, 0, -6.2, 30), ("sandbags", -1.4, 0, -6.6, 80), ("cabinet", 11.3, 0, -18.4, 90), ("cabinet", 11.3, 0, -17.8, 90))
        self.sign("sign_days", 5.2, 2.0, -19.66, 180, 2.2, 1.1);
        self.log("desk", 2.9, 1.09, -13.5, 160); self.log("radio", 7.2, 0.78, -17.0, 90); L.pickup("weapon", 1.1, 1.06, -13.345, item="spanner", name="Spanner", yaw=90, flag_on_take="l1_armed", scale=(1.3, 1.3, 1.3), still=True)
        # Its own lamp over the desk, and the red box it came out of
        L.piece("toolbox", 1.98, 1.06, -13.6, 14, collide=False); pendant = solids.Mesh(); pendant.rod("steel_dark", (1.1, 2.44, -13.3), (1.1, 3.8, -13.3), 0.012, 6); pendant.cyl("steel_dark", 0.06, 0.05, (1.1, 2.63, -13.3), seg=12); pendant.lathe("paint_red", [(0.05, 0.2), (0.24, 0.0), (0.23, 0.0), (0.04, 0.19)], (1.1, 2.44, -13.3), None, 20); pendant.cyl("lamp_glass", 0.075, 0.1, (1.1, 2.41, -13.3), seg=12); L.mesh(pendant, solid=False, name="Pendant")
        L.light("spot", 1.1, 2.42, -13.3, 0, 0, energy=16, reach=3.4, angle=44, color="ffc070", priority=2.0); L.light("fill", 1.1, 1.7, -12.7, reach=2.8, energy=2.6, color="ffb860")
        L.light("desk", 3.6, 1.06, -13.5, 200, style="flicker", energy=2.6, shadow="on"); L.light("emergency", 11.55, 2.8, -12, 90); L.light("emergency", -7.55, 2.8, -14.5, -90); L.light("screen", 10.0, 1.4, -7.4, 90, energy=0.8)
        L.decal("stain", 7, 0, -8, (3, 3)); L.decal("rust_run", -7.7, 2.6, -17, (1.5, 2.5), "w"); L.effect("drip", 7, 3.4, -8, size=(0.6, 3.4, 0.6))
        self.lobby()
        # Lost property: behind the desk, through the grille
        L.door(-8, -18, "z", kind="crawl"); L.room("LostProperty", -16, -20, -8, -12, wall="wall_concrete", floor="floor_concrete", ceil="ceil_panel")
        L.piece("vent_grille", -7.0, 0.03, -17.0, 60, tilt=(-88, 0), collide=False)
        self.props(("shelf", -12, 0, -19.2, 180), ("shelf", -10, 0, -19.2, 180), ("crate_wood", -14.8, 0, -13.4, 10), ("crate_steel", -14.7, 0, -18.4, 30), ("boots", -11, 0, -13.2, 10), ("boots", -11.6, 0, -13.1, 200), ("helmet", -12.4, 0, -13.2, 40), ("boots", -12.9, 0, -13.3, 0))
        L.pickup("amber", -14.8, 0.95, -13.4, 2, name="AmberLost"); L.pickup("injector", -12.0, 1.06, -19.0, 1, name="InjectorLost"); L.light("desk", -10, 1.05, -19.0, 180, energy=1.0)
        L.secret("SecretLost", (-15.6, 0, -19.6), (-8.6, 3, -12.4), "Lost property")
        # Sick bay
        L.door(12, -10, "z", leaf="door_bulkhead", name="DoorSick"); L.room("SickBay", 12, -16, 20, -8, wall="wall_tile", floor="floor_white", ceil={"ceil_light": 1, "ceil_panel": 1}, circuit="main")
        self.props(("bunk", 18.4, 0, -14.8, 180), ("bunk", 18.4, 0, -9.4, 0), ("cabinet", 13.0, 0, -15.1, 180), ("desk", 15.4, 0, -9.1, 0), ("chair", 15.2, 0, -10.2, 190), ("sink", 14.6, 0, -15.75, 180), ("body_bag", 15.8, 0, -12.8, 100))
        L.piece("poster_report", 14.0, 2.0, -15.684, 180); L.piece("medicine_cabinet", 16.4, 1.6, -15.66, 180); L.piece("medicine_door", 16.7, 1.6, -15.44, 290); self.log("doctor", 15.98, 0.78, -9.25, 0); L.pickup("injector", 16.4, 1.5, -15.5, 1, name="InjectorSick"); L.light("desk", 14.9, 0.75, -9.2, 0)
        L.decal("blood_pool", 16.2, 0, -12.6, (1.8, 1.6))
        L.corridor((2, -22), y=0, circuit="main", pipes=0); L.door(2, -20, "x", kind="open"); L.door(2, -24, "x", leaf="door_bulkhead", name="DoorHub", type="JammedDoor", free_flag="l1_door", past_flag="l1_hub", tried_flag="l1_jam", tried_objective="Find something to lever the canteen door open", jammed_text="Jammed. It needs a lever", lever_text="lever it open with the spanner")
        L.zone("Reception", (-16, -0.5, -23), (20, 4, 4), "Station Nine, reception", ambience="amb_station", music="silence"); L.checkpoint("CheckReception", 2, 0, -7, 0, restore_health=80.0)

    def lobby(self):
        """Everyone was told to wait here with one bag each. Some of the ceiling came down on the queue."""
        L = self.L
        L.set(sets.stores, -5.2, 0, -4.95, 0); L.set(sets.tea_break, 8.9, 0, -13.4, 60); L.set(sets.half_done, 9.4, 0, -5.4, 0, lamp=False)
        def bags(s):
            s.heap(0, 0, ("crate_wood_small", "tarp_covered"), ("crate_wood_small", "toolbox", "ammo_box", "crate_wood_small"), ("boots", "book", "tin", "papers", "bottle"), radius=0.9)
        L.set(bags, -1.0, 0, -9.4)
        def queue(s):
            s.piece("crate_stack", 0.3, 0.3, 14); s.piece("crate_wood_small", -0.8, 0.1, 40, loose=1); s.piece("crate_wood_small", -0.7, 0.05, 15, y=0.5, collide=False); s.piece("shroud", 0.1, -1.0, 70); s.piece("photo_frame", 0.95, -0.75, 150)
            s.piece("boots", -0.5, -0.8, 30); s.piece("book", 0.7, -1.2, 10); s.piece("sketchbook", -1.2, -0.7, 60); s.piece("papers", 1.4, -0.4, 20); s.piece("bottle", -1.2, 0.35)
        L.set(queue, 6.0, 0, -10.2, 90)
        def roof(s):
            s.piece("duct", 0, 0.2, 20, y=1.15, tilt=(24, 6), collide=True, loose=0); s.piece("debris", 0.3, -0.6, 10); s.piece("debris", -0.7, 0.5, 80); s.piece("rubble", 0.9, 0.9, 30, scale=0.7); s.piece("debris", 1.3, -0.3, 200); s.piece("pipe_broken", -0.6, -0.9, 40, y=0.15); s.piece("helmet", 1.2, -1.2, 30)
            for a, b in (((-0.8, 0.4, 3.6), (-0.9, 0.5, 1.2)), ((0.5, 1.0, 3.6), (0.8, 0.9, 1.7)), ((0.2, 1.4, 3.6), (0.3, 1.5, 2.2))):
                s.cable(a, b, sag=0.02)
            s.decal("stain", 0, 0, (3.4, 3.0)); s.effect("drip", 0.2, 0.2, 3.5, size=(0.8, 3.4, 0.8)); s.effect("sparks", -0.9, 0.5, 1.2, size=(0.1, 0.1, 0.1), amount=0.5)
        L.set(roof, -4.6, 0, -12.4, 0)
        for a, b, sag in (((-7.6, 3.6, -8), (-4, 3.5, -8), 0.35), ((-4, 3.5, -8), (2, 3.5, -7.2), 0.55), ((2, 3.5, -7.2), (8, 3.5, -8), 0.5), ((8, 3.5, -16), (11.6, 3.4, -12.6), 0.3)):
            L.cable(a, b, sag)
        self.props(("papers", 2.6, 0.01, -6.2, 200, 0.8), ("papers", -2.6, 0.01, -15.8, 60, 0.8), ("gas_bottles", -3.4, 0, 3.3, 0), ("sandbags", 6.4, 0, -2.9, 176), ("cable_reel", 7.2, 0, 0.6, 80), ("crate_steel", 7.3, 0, -0.9, 92))
        L.mesh(fittings.caution_board(solids.Mesh(), 4.4, -7.4, 30), solid=False, name="CautionBoard", far=40)
        self.trodden((2, -4.4, 2, -19.6), (1.0, -10.2, 11.4, -9.8)); self.swept(-8, -20, 12, -4)
        # Sick bay: curtains round the beds, the round that was not finished
        self.props(("tarp_hanging_b", 17.2, 2.35, -14.2, 90, 1.15), ("tarp_hanging_c", 17.2, 2.35, -9.8, 90, 1.15), ("shroud", 18.4, 0.02, -12.4, 95), ("bunk", 13.0, 0, -12.9, 90), ("crate_wood_small", 19.4, 0, -13.2, 12), ("boots", 17.0, 0, -13.9, 100), ("boots", 17.1, 0, -10.6, 215), ("papers", 15.0, 0.01, -11.4, 40, 0.8), ("bottle", 16.9, 0, -15.3, 0), ("gas_bottles", 19.4, 0, -15.5, 180), ("cabinet", 19.6, 0, -11.2, 90), ("jar_specimen", 14.9, 0.77, -9.0, 20), ("mug", 15.2, 0.77, -8.9, 100))
        L.decal("blood_drag", 14.4, 0, -11.6, (1.2, 3.4), roll=70); L.decal("rust_run", 19.66, 1.8, -13.6, (0.9, 2.0), "e")

    # ---- 3. The hub: canteen under a broken roof ----
    def hub(self):
        L = self.L
        L.room("Canteen", -8, -44, 12, -24, h=8, wall={"wall_panel@green": 4, "wall_pipe@green": 1}, floor=lambda i, k: ("floor_plate", 0) if k == 0 else ("floor_concrete", 0) if i in (1, 3) else ({(2, 2): "floor_lino_d", (2, 3): "floor_lino_e"}.get((i, k), "floor_lino"), 0), ceil={"ceil_light": 1, "ceil_pipe": 2, "ceil_panel": 1}, circuit="main")
        L.door(2, -34, "x", y=8, kind="skylight"); L.carve_box((0.2, 7.6, -35.8), (3.8, 30, -32.2))
        L.deck(-7.6, -43.6, 11.6, -40.4, 4, legs=0); L.deck(8.4, -40.4, 11.6, -36, 4, legs=0)
        L.rail((-7.5, 4, -40.45), (4.6, 4, -40.45)); L.rail((6.9, 4, -40.45), (8.4, 4, -40.45), (8.4, 4, -36.1), (11.5, 4, -36.1))
        # Where the rail has gone, somebody left in a hurry
        L.mesh(self._bent_rail(), solid=False, name="BentRail"); L.link((5.75, 4, -40.9), (5.75, 0, -39.0), kind="drop")
        for x, z, a in ((-3.6, -27.4, 90), (-3.4, -31, 84), (-3.5, -36.6, 90), (6.4, -28.0, 92), (6.8, -31.6, 78), (7.2, -35.4, 90)):
            L.piece("table_mess", x, 0, z, a)
        self.props(("chair", -0.9, 0, -29.4, 40), ("chair_fallen", 4.4, 0, -30.2, 200), ("chair_fallen", -1.4, 0, -33.2, 80), ("mug", 3.9, 0, -29.1, 20), ("tin", 4.2, 0, -29.6, 0), ("sign_wet_floor", 11.689, 1.8, -37.25, 90), ("noticeboard", 11.668, 1.9, -25.65, 90), ("poster_pump_four", -7.674, 1.8, -36.55, -90), ("poster_family", 11.675, 1.8, -33.1, 90))
        self.log("canteen", -3.4, 0.81, -30.7, 10)
        # Rubble under the hole in the roof
        self.props(("rubble", 1.6, 0, -34.4, 20), ("rubble", 3.0, 0, -33.2, 140), ("debris", 0.4, 0, -32.6, 60), ("rock_c", 2.4, 0.0, -35.4, 30))
        # The pictures on this floor reach deep below it: a thin box loses squares when seen from low down
        L.light("shaft", 2, 13.5, -34, reach=20, energy=46, priority=3.0); L.effect("rain_column", 2, 9, -34, size=(1.5, 9, 1.5)); L.decal("dust_fall", 1.9, -0.3, -33.9, (5.6, 5.2), roll=35, depth=0.4); L.decal("puddle", 3.7, -0.3, -30.2, (2.2, 2.7), roll=20, depth=0.4); L.decal("puddle", 3.3, -0.3, -36.2, (1.7, 2.2), roll=130, depth=0.4); L.effect("shaft", 2, 9.5, -34, size=(1.3, 9.4, 2.4), amount=0.7)
        # Servery along the west wall, sign above
        self.props(("counter", -6.9, 0, -36.2, -90), ("counter", -6.9, 0, -38.2, -90), ("stove", -6.9, 0, -34.0, -90))
        names.over(L, "CANTEEN", -8, -38, "w", back=0.32, up=3.0, h=0.62, colour="green"); self.sign("sign_menu", -7.66, 1.9, -38.6, -90, 0.9, 1.2); self.sign("sign_clock", 11.66, 2.7, -33.6, 90, 0.7, 0.7)
        # Film night: somebody's festoon, still running off a boat battery
        self.props(("string_lights", -7.5, 3.95, -32.4, 90), ("string_lights", -7.5, 3.95, -36.4, 90)); L.light("fill", -6.9, 3.5, -32.6, reach=4.2, energy=1.3, color="ffb060"); L.light("spot", -5.7, 3.95, -37.0, reach=7.5, energy=18.0, angle=70, color="ffb060", fog=0.5, priority=1.8)
        # The barricade: everything piled against the north door, from this side
        self.props(("table_long", 4.6, 0.42, -42.0, 88, 1, (0, 78)), ("crate_stack", 3.0, 0, -42.8, 10), ("locker", -1.4, 0.3, -42.4, 170, 1, (80, 0)), ("crate_steel", 5.4, 0, -42.9, 15), ("crate_wood", 5.6, 0.82, -42.8, 40), ("vending", 0.0, 0, -42.6, 200), ("bench", 0.6, 0, -41.2, 60), ("chair", 5.0, 0, -41.0, 200), ("chair", -0.8, 0.26, -41.6, 30, 1, (90, 0)), ("barrel", 6.6, 0, -42.8, 0), ("body_bag", -4.4, 0, -41.8, 6), ("body_bag", -5.6, 0, -41.9, -4))
        self.log("barricade", 5.5, 0.02, -41.8, 170); L.decal("blood_splat", 1.6, 0, -40.6, (2.4, 2.4)); L.decal("chalk_count", 7.8, 1.7, -43.62, (1.6, 0.9), "n")
        for x, y, z, yaw in ((11.5, 2.9, -28, 90), (-7.55, 2.9, -26.5, -90), (7, 2.8, -43.55, 180)):
            L.light("emergency", x, y, z, yaw)
        L.light("caged", 4.4, 3.4, -41.8, reach=8, energy=3.4, style="flicker", priority=1.6)
        for x, z, s in ((-3.4, -29.6, "steady"), (6.7, -30, "flicker")):
            L.light("caged", x, 4.6, z, style=s, reach=9, energy=11.0, angle=58)
        L.light("fill", 2, 3.4, -34, reach=10, energy=0.55, color="7fa6c4"); L.look("station_hall", (-8, -0.5, -44), (12, 9, -24.4))
        self.trodden((2, -24.4, 2, -31.2), (-7.4, -29.8, 1.6, -30.2), (2.6, -30.2, 11.4, -29.8), (5.0, -31.2, 5.0, -40.0)); self.swept(-8, -44, 12, -24)
        # Three ways out, painted large, and a light on each of the two that leave by the side walls
        for x in (-6.75, 10.75):
            L.light("fill", x, 3.75, -30, reach=3.6, energy=2.2, color="ffcf96")
        L.node("Breakable", (-1.8, 0, -26.0), 20, name="CrateHub", mesh="crate_wood", size=(1.0, 0.9, 1.0), surface="wood", drops="flare", drop_amount=1)
        L.pickup("flare", -6.9, 0.9, -36.4, 2, name="FlaresHub"); L.pickup("injector", -3.4, 0.84, -27.0, 1, name="InjectorHub")
        # Cold store, off the balcony
        L.door(10, -44, "x", y=4, kind="crawl"); L.room("ColdStore", 8, -52, 16, -44, y=4, wall="wall_tile", floor="floor_white", ceil="ceil_panel")
        self.props(("fridge", 14.8, 4, -51.1, 180), ("fridge", 13.8, 4, -51.1, 180), ("shelf", 11, 4, -51.2, 180), *[("body_bag", 9.4 + i * 1.15, 4, -47.4 + 0.12 * (i % 3), 2 - i * 1.5) for i in range(5)], ("body_bag", 14.9, 4, -48.4, 88), ("tarp_hanging", 11.6, 6.6, -49.6, 0))
        L.decal("tally", 15.6, 5.6, -48, (1.6, 1.0), "e"); L.pickup("amber", 11.2, 5.06, -51.0, 3, name="AmberCold"); L.pickup("rivets", 15.0, 4.03, -49.9, 12, name="RivetsCold"); L.light("tube", 12, 7.35, -48, 90, energy=1.4, color="b8e0ff", style="flicker"); L.secret("SecretCold", (8.5, 4, -51.5), (15.5, 7, -44.6), "The cold store")
        L.zone("Canteen", (-8, -0.5, -44), (12, 9, -24), "Canteen", ambience="amb_station", music="calm", direct="d1_hub", objective="Throw the three breakers: dormitories, workshop, service tunnel"); L.checkpoint("CheckHub", 2, 0, -26.5, 0, restore_health=80.0)
        L.encounter("HubAmbush", (-7.5, 0, -43.5), (11.5, 7, -24.5), ["skitter*3", "host, skitter"], spawns=[(-5, 4, -42, 180), (10, 4, -38, 180), (2, 0.8, -34, 180), (-10, 0, -30, -90), (14, 0, -30, 90)], trigger=1, start_flag="l1_second", next_when_left=1)

    def signs(self):
        """What lies behind each door, on both sides, in the Zones' own words."""
        L = self.L; o, h, p = (lambda *a, **k: names.over(L, *a, **(k if "back" in k else k | {"back": 0.33, "deep": 0.09}))), (lambda *a, **k: names.hung(L, *a, **k)), (lambda *a, **k: names.post(L, *a, **k))
        p("^ STATION NINE", 4.6, 0.1, 50.5, 180, h=0.46, most=3.0, sink=1.3)
        o("RECEPTION", 2, -4, "n"); h("SURFACE YARD", 2, -5.4, "s", up=2.72, h=0.4, ceiling=3.9); o("SURFACE YARD", 2, 4, "s", back=0.47, h=0.36, up=3.45)
        o("CANTEEN", 2, -20, "n", back=0.46); o("SICK BAY", 12, -10, "e", colour="cream"); o("RECEPTION", 12, -10, "w")
        # The canteen
        big = dict(back=0.46, up=3.52, h=0.68); o("RECEPTION", 2, -24, "s", **big); o("DORMITORIES", -8, -30, "w", **big); o("WORKSHOP", 12, -30, "e", **big); o("v SERVICE TUNNEL", -8, -26, "w", back=0.4, up=2.42, h=0.42); o("SHAFT OVERLOOK", 2, -44, "n", back=0.46, up=3.4, h=0.56, aside=-0.12)
        o("DORMITORIES", -8, -42, "w", y=4, back=0.46); o("WORKSHOP", 12, -38, "e", y=4, back=0.46)
        # Dormitories
        h("< WASHROOM | DORMITORY A >", -11.3, -30, "w", back_text="CANTEEN", most=2.0); h("^ COMMON ROOM | DORMITORY B >", -22.8, -30, "w", back_text="< DORMITORY A | WASHROOM >", most=2.3)
        o("< CANTEEN", -14, -32, "s"); o("< CANTEEN", -26, -32, "s"); o("CANTEEN >", -14, -28, "n"); o("CANTEEN", -28, -30, "e"); o("CANTEEN", -18, -40, "n")
        # Workshop
        h("WORKSHOP", 14.9, -30, "e", back_text="CANTEEN"); o("CANTEEN", 20, -30, "w"); o("CANTEEN", 20, -38, "w", y=4); o("PUMP HALL", 30, -40, "n")
        # Below
        o("SERVICE TUNNEL >", -3.6, -28, "n", y=-4, back=0.32, up=2.2, h=0.4); o("^ CANTEEN", -6, -28, "n", y=-4, back=0.32, up=2.75, h=0.4, most=1.8)
        o("SERVICE TUNNEL", -8, -50, "e", y=-4, back=0.62, up=3.02, h=0.4); o("^ SAFE ROOM", -20, -46.6, "w", y=-4, back=0.7, up=1.9, h=0.36)      # clear of the ladder, and of the glass wall for two
        # Past the barricade
        h("SAFE ROOM", -9.4, -46, "w", back_text="SHAFT OVERLOOK"); h("SHAFT OVERLOOK", 2, -49.4, "n", back_text="^ CANTEEN | SAFE ROOM >", most=2.3); o("SHAFT OVERLOOK", -12, -46, "e"); o("CANTEEN", 2, -44, "s", back=0.3, up=2.84, h=0.3, lamp=False)
        o("CANTEEN", 2, -52, "s", back=0.46); o("PUMP HALL", 8, -54, "e"); h("UPPER SHAFT", 2, -57.3, "n", up=2.72, h=0.4, ceiling=3.9); h("< PUMP HALL", 18.6, -54, "e", back_text="SHAFT OVERLOOK")
        o("SHAFT OVERLOOK", 22, -64, "s", back=0.46); o("WORKSHOP", 34, -64, "s", y=-4, back=0.32); o("MAIN SWITCH", 40, -88, "n", back=0.32, colour="red")
        h("SURVEY GALLERY", -2.55, -100.85, "w", y=-24, up=2.44, ceiling=2.69)      # under the duct, which hides the wall over the hole
        p("v SURVEY GALLERY", -11.7, -8, -80.75, 90, h=0.32); p("LIFT STATION >", -33.6, -14, -88.9, 180, h=0.32, sink=1.0)

    def _bent_rail(self):
        m = solids.Mesh(); m.tube("paint_yellow", solids.smooth_path([(4.6, 5.05, -40.45), (5.0, 4.9, -40.2), (5.4, 4.3, -39.6), (5.5, 3.5, -39.4)], 0.2), 0.026, 8); m.tube("paint_yellow", solids.smooth_path([(6.9, 5.05, -40.45), (6.5, 4.7, -40.3), (6.3, 4.1, -40.0)], 0.2), 0.026, 8); return m

    # ---- 4. West: dormitories, washroom, common room ----
    def dorms(self):
        L = self.L; mint = {"wall_panel@green": 3, "wall_pipe@green": 1}; c = dict(circuit="dorms")
        L.corridor((-10, -30), (-26, -30), theme="green", pipes=0.3, lit=1.0, **c)
        L.door(-8, -30, "z", kind="open"); L.door(-14, -32, "x"); L.door(-26, -32, "x"); L.door(-14, -28, "x"); L.door(-28, -30, "z", leaf="door_bulkhead", name="DoorCommon")
        L.room("DormA", -20, -40, -12, -32, wall=mint, floor="floor_lino", ceil={"ceil_light": 1, "ceil_panel": 1}, **c)
        self.props(("bunk", -18.5, 0, -33.0, 0), ("bunk", -13.0, 0, -35.8, 90), ("bunk", -13.0, 0, -38.2, 90), ("bunk", -19.0, 0, -36.2, -90), ("locker", -15.4, 0, -39.3, 180), ("locker_open", -13.9, 0, -39.2, 180), ("boots", -14.3, 0, -35.2, 90), ("boots", -17.4, 0, -33.6, 0), ("crate_wood", -16.2, 0, -36.2, 30), ("chair", -16.8, 0, -35.0, 200), ("bottle", -16.0, 0.9, -36.2, 0), ("book", -16.4, 0.9, -36.4, 50), ("poster_temple", -12.325, 1.8, -33.35, 90))
        self.props(("washing_line", -16.2, 2.35, -34.6, 0),)
        self.log("bunk", -13.1, 0.55, -35.75, 90); self.sign("poster_sleep", -19.66, 2.0, -34.0, -90, 0.8, 1.1); L.decal("chalk_goodnight", -16, 2.2, -39.62, (2.0, 1.0), "n")
        L.door(-18, -40, "x", leaf="door_bulkhead", name="DoorBalcony", needs_power="l1_dorms"); L.corridor((-18, -42), theme="green", pipes=0, ends=()); L.halls[(-18, 0.0, -42)]["open"] |= {(1, 0), (0, 1)}; L.flight(-14, -42, -90, theme="green"); L.door(-8, -42, "z", y=4, kind="open")
        L.room("DormB", -32, -40, -24, -32, wall=mint, floor="floor_lino", ceil={"ceil_panel": 2, "ceil_light": 1}, **c)
        self.props(("bunk", -25.0, 0, -35.6, 90), ("bunk", -25.0, 0, -38.2, 90), ("bunk", -28.4, 0, -39.2, 180), ("bunk", -30.8, 0, -33.6, 30, 1, (0, 84)), ("locker", -30.6, 0, -36.9, 238), ("locker", -28.9, 0, -32.9, 0), ("body_bag", -26.95, 0, -38.3, 3))
        L.decal("claw", -31.6, 1.2, -36.0, (1.4, 1.4), "w"); L.decal("blood_spray", -24.4, 1.5, -36.6, (2.2, 1.6), "e"); L.decal("blood_drag", -27.6, 0, -34.0, (1.2, 3.4), roll=20); L.pickup("rivets", -28.4, 0.6, -39.0, 8, name="RivetsDormB")
        def cards(s):
            s.on("crate_wood", 0, 0, 0, ("mug", -0.3, 0.1), ("bottle", 0.32, 0.18), ("flashcards", 0, -0.12, 20), ("lamp_desk", 0.1, 0.28, 180)); s.piece("chair_fallen", -1.1, 0.2, 60); s.piece("chair", 1.0, -0.2, 70, loose=0.6); s.piece("crate_wood_small", 0.1, -0.95, 15, loose=0.5)
            s.piece("papers", -0.7, -0.8, 30); s.piece("tin", 0.7, -0.75); s.piece("boots", 1.0, 0.65, 20); s.light("desk", 0.1, 0.28, 0.87, 180, energy=1.4, style="flicker"); s.decal("stain", 0.2, -0.3, (2.0, 1.6))
        L.set(cards, -28.6, 0, -35.8, 200)
        self.props(("washing_line", -29.6, 2.75, -37.6, 90), ("vance_rug", -26.4, 0.0, -36.6, 88), ("crate_steel", -31.0, 0, -35.0, 80), ("crate_wood_small", -31.1, 0.82, -35.1, 30), ("cabinet", -24.4, 0, -33.6, 90), ("crate_wood_small", -24.5, 0, -36.9, 5), ("photo_frame", -24.5, 0.5, -36.9, 100), ("sketchbook", -27.4, 0.01, -37.0, 40), ("shroud", -29.9, 0.02, -34.6, 60), ("debris", -31.0, 0.01, -39.2, 30), ("poster_family", -24.326, 1.95, -35.2, 90), ("boots", -26.0, 0, -35.2, 95), ("boots", -28.0, 0, -38.3, 10), ("tin", -29.9, 0, -39.4, 0), ("book", -29.8, 0.01, -38.4, 70))
        L.pipe([(-31.6, 3.5, -39.6), (-31.6, 3.5, -32.4)], 0.12, "copper"); L.pipe([(-24.4, 3.6, -39.6), (-24.4, 3.6, -33.0), (-24.4, 0.2, -33.0)], 0.08, "rust"); L.cable((-28, 3.6, -39.75), (-28.4, 3.5, -32.3), 0.5); L.effect("drip", -31.2, 3.4, -36.4, size=(0.3, 3.2, 0.3)); L.decal("stain", -31.0, 0, -36.2, (1.8, 2.2))
        # The hollow behind the wardrobe
        L.door(-32, -38, "z", kind="crawl", through=(-35.6, 0, -38.3)); L.tunnel([(-32.6, 0, -38), (-34.6, 0, -38.2)], radius=1.0, floor=0.7); L.chamber((-37.2, 1.2, -38.4), (3.0, 2.3, 2.6), floor=0.0, wet=0.5, mineral=0.35)
        for y, z, w in ((1.3, -40.5, 2.4), (1.2, -36.5, 2.2)):
            L.decal("tally_many", -37.3, y, z, (w, 1.4), "n" if z < -39 else "s")
        L.decal("tally_many", -39.8, 1.3, -38.4, (2.6, 1.5), "w"); self.props(("mug", -36.4, 0.0, -37.2, 0), ("tin", -36.2, 0, -37.0, 0), ("tin", -36.6, 0, -36.9, 0), ("tin", -36.0, 0, -37.3, 0), ("boots", -38.4, 0, -37.4, 130)); self.log("scratches", -37.4, 0.02, -38.8, 90); L.light("desk", -38.6, 0, -39.4, 200, energy=1.6)
        L.pickup("amber", -38.2, 0.1, -39.6, 2, name="AmberHollow"); L.secret("SecretHollow", (-40, -0.2, -41), (-33.4, 3, -36), "Behind the wardrobe")
        L.room("Washroom", -20, -28, -12, -20, wall="wall_tile", floor="floor_white", ceil={"ceil_panel": 1, "ceil_broken": 1}, **c)
        self.props(("sink", -19.6, 0, -26.6, -90), ("sink", -19.6, 0, -25.4, -90), ("sink", -19.6, 0, -24.2, -90), ("toilet", -13.6, 0, -20.9, 0), ("toilet", -15.2, 0, -20.9, 0), ("toilet", -16.8, 0, -20.9, 0), ("stall_door", -13.6, 0, -22.4, 0), ("stall_door", -15.3, 0, -22.3, 30), ("stall_door", -17.2, 0, -22.0, 75))
        self.props(("bench", -16.0, 0, -25.3, 4), ("locker", -12.45, 0, -24.4, 90), ("locker_open", -12.6, 0, -23.0, 90), ("boots", -16.6, 0, -24.8, 20), ("shroud", -15.2, 0.03, -25.0, 200), ("bottle", -15.4, 0.47, -25.3, 0), ("debris", -17.4, 0.02, -23.4, 60), ("debris", -14.6, 0.02, -23.6, 200), ("pipe_broken", -18.0, 0.1, -22.6, 30), ("crate_wood_small", -19.4, 0, -21.2, 10), ("barrel_teal", -19.5, 0, -20.5, 0), ("sign_wet_floor", -12.301, 1.8, -21.7, 90), ("papers", -13.4, 0.06, -26.4, 70))
        L.water(-19.6, -27.6, -12.4, -20.4, 0.05, depth=0.1, wade=False, foam=0.0); self.log("washroom", -19.4, 0.9, -24.0, -90); L.effect("steam", -19.2, 1.0, -26.6, size=(0.3, 0.6, 0.3), amount=0.5); L.decal("blood_drip", -15.2, 1.2, -21.6, (0.8, 1.2), "s"); L.light("tube", -16, 3.35, -23.4, 0, energy=3.6, reach=8)
        L.room("Common", -40, -32, -28, -20, wall={"wall_panel@mustard": 3, "wall_cable@mustard": 1}, floor={"floor_lino": 1}, ceil={"ceil_light": 1, "ceil_panel": 1, "ceil_pipe": 1}, **c)
        self.props(("table_mess", -34, 0, -25.6, 0), ("table_mess", -33.6, 0, -29.6, 8), ("poster_temple", -39.675, 1.8, -27.5, -90), ("shelf", -36.4, 0, -31.2, 180), ("shelf", -38.4, 0, -31.2, 180), ("crate_steel", -30.6, 0, -22.2, 25), ("vending", -29.1, 0, -28.05, 90), ("bottle", -34.3, 0.78, -25.5, 0), ("mug", -33.6, 0.77, -25.6, 0), ("rubble", -38.6, 0, -21.4, 40))
        for x, z in ((-36, -28), (-32, -24)):
            L.piece("pillar", x, 0, z)
        def barricade(s):  # what they piled against the wall the night something came through it
            s.piece("table_long", 1.7, -0.5, 14, y=0.42, tilt=(0, 78), loose=0); s.piece("crate_wood", 2.6, 0.2, 20); s.piece("crate_wood", 1.7, 0.35, 8); s.piece("crate_wood_small", 1.8, 0.3, 30, y=0.87, collide=False); s.piece("chair_fallen", 1.0, -1.7, 40, loose=1)
            s.piece("crate_wood_broken", -2.0, -0.4, 60); s.piece("locker", -2.9, 0.1, 4, y=0.3, tilt=(80, 0)); s.piece("chair_fallen", -1.5, -1.8, 100, loose=1); s.piece("debris", 0.0, -0.4, 40); s.piece("debris", -0.6, -1.4, 10); s.piece("debris", 0.9, -1.0, 100); s.piece("pipe_broken", -0.9, -0.6, 20); s.piece("helmet", 0.6, -2.2, 80)
            s.decal("blood_drag", 0.1, -1.4, (1.2, 3.0), roll=6); s.decal("claw", 1.9, -0.9, (1.0, 1.0))
        L.set(barricade, -34, 0, -20.7, 0)
        def evenings(s):  # a wireless, a rug, two benches: where they sat after a shift
            s.piece("bench", -1.75, 0.3, 0, loose=0.1); s.piece("bench", 1.75, 0.3, 0, loose=0.1); s.piece("vance_rug", 0.1, -0.9, 6, scale=1.4); s.on("crate_wood", 0.0, 0.25, 0, ("tape_recorder", -0.2, 0, 10), ("mug", 0.3, 0.1)); s.piece("sketchbook", 0.3, -1.0, 40)
            s.piece("bottle", 0.6, -0.4); s.piece("book", -1.4, 0.3, 30, y=0.47); s.piece("tin", 1.2, -0.3); s.piece("boots", -2.3, 0.0, 10)
        L.set(evenings, -29.4, 0, -24.4, 90)
        self.props(("noticeboard", -28.326, 1.9, -22.95, 90), ("clock", -28.34, 2.6, -25.4, 90), ("counter", -33.6, 0, -31.55, 180), ("counter", -31.6, 0, -31.55, 180), ("plate", -33.9, 0.93, -31.5, 0), ("mug", -33.2, 0.93, -31.6, 0), ("bottle", -32.0, 0.93, -31.5, 0), ("tin", -31.3, 0.93, -31.6, 0), ("sink", -35.2, 0, -31.75, 180), ("string_lights", -36, 3.5, -28, -45), ("poster_deeper_together", -33.25, 1.9, -31.675, 180), ("papers", -35.0, 0.01, -27.4, 30), ("chair", -36.9, 0, -24.4, 130), ("cable_bundle", -38.6, 0, -24.0, 40), ("toolbox", -38.4, 0, -27.4, 100), ("radio", -39.2, 0, -28.4, -90))
        L.light("fill", -30.6, 2.2, -24.4, reach=7, energy=2.6, color="ffb060"); L.light("fill", -36, 2.6, -29, reach=9, energy=1.6, color="ffc890")
        self.breaker("dorms", -39.6, 0, -26, -90, "BreakerDorms", "Throw the dormitory breaker"); L.light("spot", -37.2, 3.3, -26, 90, -40, energy=5, reach=6, color="ffd0a0"); L.decal("chalk_lights", -39.62, 2.6, -23.6, (2.0, 1.0), "w")
        L.door(-34, -20, "x", kind="broken", depth=2.6); L.tunnel([(-34, 0, -19), (-36, 0.3, -15), (-40, 0.6, -13)], radius=1.6, wet=0.6); L.scatter("growth", 0.12, lo=(-42, -1, -20), hi=(-32, 4, -11), up=(0.2, 1), align=0.9)
        for x, y, z, yaw in ((-11.9, 2.7, -31.4, 0), (-24.2, 2.7, -28.6, 180), (-12.6, 2.8, -33.6, 90), (-28.6, 2.8, -23.8, 90)):
            L.light("emergency", x, y, z, yaw)
        L.zone("Dormitories", (-42, -0.5, -41), (-8.1, 3.9, -12), "Dormitories", ambience="amb_station", music="tense")
        L.encounter("WashroomBite", (-19.6, 0, -27.6), (-12.4, 3, -20.4), residents=[("skitter", -16.0, 0, -22.9, 20)], hunting=True, direct_on_complete="d1_thump")
        # A save close before each fight the breakers start: a death there costs a minute at most
        L.checkpoint("CheckCommon", -26.2, 0, -30, 90)
        L.encounter("CommonFight", (-39, 0, -31), (-29, 3.4, -21), ["skitter*2", "host"], spawns=[(-36, 0.3, -15.4, 180), (-34, 0, -17.6, 180), (-26, 0, -34, 90), (-14, 0, -30, 90)], trigger=1, start_flag="l1_dorms", next_when_left=1)
        L.pickup("rivets", -36.4, 1.06, -31.0, 10, name="RivetsCommon"); L.pickup("injector", -30.6, 0.86, -22.2, 1, name="InjectorCommon")

    # ---- 5. East: workshop, rivet gun, gantry ----
    def workshop(self):
        L = self.L; c = dict(circuit="shop")
        L.corridor((14, -30), (18, -30), theme="mustard", pipes=0.5, **c); L.door(12, -30, "z", kind="open"); L.door(20, -30, "z", leaf="door_bulkhead", name="DoorShop")
        L.room("Workshop", 20, -40, 36, -24, h=8, wall={"wall_panel@mustard": 3, "wall_pipe@mustard": 1, "wall_cable@mustard": 1}, floor={"floor_concrete": 2, "floor_plate": 2}, ceil={"ceil_pipe": 2, "ceil_light": 1}, **c)
        self.props(("drill_rig", 23.0, 0, -36.4, 18), ("lathe_machine", 20.95, 0, -27.2, 90), ("toolbox", 25.6, 0, -38.4, 40), ("pallet", 27.8, 0, -34.2, 8), ("cable_reel", 28.9, 0, -38.4, 0), ("poster_tidy_shaft", 20.326, 1.85, -24.95, -90), ("sign_high_voltage", 30.05, 5.35, -39.69, 180), ("sign_no_flame", 35.688, 1.95, -26.05, 90), ("drill_press", 29.5, 0, -25.2, 0), ("workbench", 32.6, 0, -25.0, 0), ("workbench", 26.4, 0, -25.0, 0), ("shelf", 35.2, 0, -28.4, 90), ("shelf", 35.2, 0, -30.6, 90), ("crate_steel", 30.4, 0, -33.6, 15), ("crate_steel", 31.8, 0, -33.4, 80), ("crate_steel", 31.0, 0.82, -33.5, 40), ("crate_wood", 27.0, 0, -36.8, 25), ("barrel", 21.0, 0, -24.8, 0), ("barrel", 21.75, 0, -24.8, 30), ("gas_bottles", 20.9, 0, -32.9, -90), ("console", 34.6, 0, -34.6, 90), ("body_bag", 28.4, 0, -28.6, 40), ("body_bag", 34.2, 4, -38.6, 80))
        L.piece("sign_authorised", 19.4, 1.7, -28.427, 0); self.log("foreman", 33.2, 0.98, -24.78, 180); self.log("drill", 26.8, 0.98, -24.9, 170)
        L.pickup("weapon", 32.3, 1.02, -25.0, item="rivet_gun", name="RivetGun", flag_on_take="l1_gun"); L.pickup("rivets", 26.0, 1.02, -25.0, 24, name="RivetsShop"); L.pickup("rivets", 35.1, 1.1, -30.6, 12, name="RivetsShop2")
        L.light("caged", 32.4, 3.3, -26.6, reach=10, energy=4.5, priority=2.0); L.light("spot", 32.4, 3.6, -26.4, 180, -70, energy=4, reach=5); L.light("caged", 25, 5.4, -33, reach=13, style="flicker")
        # Gantry
        L.deck(20.4, -39.6, 35.6, -36.4, 4, legs=0); L.deck(32.4, -36.4, 35.6, -30, 4, legs=0)
        L.rail((21.6, 4, -36.45), (32.4, 4, -36.45), (32.4, 4, -32.2)); L.rail((32.4, 4, -30.05), (35.5, 4, -30.05))
        L.stairs((25.2, 0, -31.2), (32.4, 4, -31.2), 1.6)
        self.breaker("shop", 28, 4, -39.6, 180, "BreakerShop", "Throw the workshop breaker"); L.light("spot", 28, 7.2, -37.4, 0, -45, energy=5, reach=6, color="ffd0a0")
        L.door(20, -38, "z", y=4, leaf="door_bulkhead", name="DoorBridge", needs_power="l1_shop"); L.corridor((14, -38), (18, -38), y=4, theme="mustard", pipes=0, **c); L.door(12, -38, "z", y=4, kind="open")
        # Paint store, and the way the things get in
        L.door(36, -26, "z", kind="crawl"); L.room("PaintStore", 36, -32, 44, -24, wall="wall_concrete", floor="floor_concrete", ceil="ceil_pipe")
        self.props(("shelf", 40, 0, -31.2, 180), ("shelf", 42, 0, -31.2, 180), ("barrel", 38, 0, -25.6, 0), ("barrel", 38.8, 0, -25.4, 0), ("barrel", 42.8, 0, -27, 0), ("crate_steel", 42.4, 0, -25.6, 10)); L.pickup("rivets", 40, 1.06, -31.0, 12, name="RivetsPaint"); L.pickup("flare", 42.4, 0.86, -25.6, 2, name="FlaresPaint"); L.pickup("amber", 38.8, 0.95, -25.4, 1, name="AmberPaint"); L.light("bio", 41, 1.0, -28.5, energy=1.0); L.piece("growth", 41.2, 0, -28.8, 0, collide=False); L.piece("eggs_medium", 42.2, 0, -29.6, 30); L.piece("growth_web", 43.62, 0, -26, 90, collide=False)
        L.door(44, -26, "z", kind="broken", depth=2.4); L.tunnel([(45, 0, -26), (48, 0.4, -29), (52, 1.0, -30)], radius=1.7)
        L.door(30, -40, "x", leaf="door_bulkhead", name="DoorBack", needs_power="l1_power"); L.tunnel([(30, 0, -41.2), (31.5, -0.8, -47), (34, -2.8, -56), (34, -4, -62.8)], radius=2.1, wet=0.4, mineral=0.3)
        for i in range(4):
            L.light("caged", (30.4, 31.8, 33.4, 34)[i], (2.6, 1.6, 0.2, -1.3)[i], (-43, -48, -54, -60)[i], group="main", reach=8)
        L.light("emergency", 20.45, 2.9, -32.2, -90); L.light("emergency", 35.55, 2.9, -36.4, 90); L.light("fill", 28, 5, -32, reach=14, energy=0.6, color="b09070")
        L.zone("Workshop", (12.1, -0.5, -40), (45, 8, -24), "Workshop", ambience="amb_station", music="tense")
        L.checkpoint("CheckShop", 16.5, 0, -30, -90); L.checkpoint("CheckGantry", 34, 4, -33.5, 0, size=(3, 3, 4))
        L.encounter("ShopFight", (20.5, 0, -39.5), (35.5, 7.5, -24.5), ["skitter*2", "skitter*2, host"], spawns=[(35.1, 0, -26, 90), (14, 0, -30, -90), (21.8, 4, -38, 180), (34, 4, -38, 180)], trigger=1, start_flag="l1_gun", next_when_left=1)

    # ---- 6. Under the floor: the flooded service tunnel ----
    def tunnel(self):
        L = self.L; c = dict(circuit="tunnel")
        L.door(-6, -26, "x", kind="hole"); L.door(-6, -26, "x", kind="skylight")
        L.room("Sump", -8, -28, 0, -20, y=-4, wall="wall_concrete", floor="floor_grate", ceil="ceil_pipe", corners=True, **c)
        # Solid behind all four walls: skitters got into the gap under the canteen floor and could not be shot. The last two leave the tunnel door free
        for lo, hi in (((-9.5, -4.3, -29.5), (-8.35, -0.32, -18.4)), ((-9.5, -4.3, -29.5), (0.3, -0.32, -28.35)), ((-9.5, -4.3, -19.65), (1.2, -0.32, -18.4)), ((0.35, -1.2, -29.5), (1.2, -0.32, -18.4)), ((0.35, -4.3, -23.4), (1.2, -0.32, -18.4))):
            L.colliders.append((lo, hi))
        L.node("Ladder", (-6, -4, -27.4), 0, name="LadderSump", size=(0.8, 4.5, 0.8)); L.rail((-4, 0, -28), (-4, 0, -24.5)); L.rail((-7.5, 0, -28), (-6.85, 0, -28)); L.rail((-5.15, 0, -28), (-4, 0, -28))
        self.props(("crate_steel", -1.4, -4, -21.5, 20), ("barrel", -1.2, -4, -23.2, 0), ("helmet", -3, -4, -22, 60), ("pump_spare_dismantled", -5.2, -4, -21.2, 0), ("toolbox", -3.9, -4, -22.5, 70), ("cable_bundle", -6.6, -4, -22.8, 30), ("sandbags", -1.1, -4, -27.4, 176), ("sandbags", -1.2, -3.2, -27.5, 170, 0.9), ("barrel_burst", -2.6, -4, -27.2, 40), ("debris", -5.2, -3.98, -26.0, 20), ("pipe_broken", -4.6, -3.95, -25.2, 70), ("boots", -7.4, -4, -25.0, -80), ("sign_pressure", -7.62, -2.0, -23.6, -90), ("crate_wood_small", -7.4, -4, -25.9, 12), ("locker", -7.6, -4, -27.0, -90)); L.light("emergency", -4, -1.2, -20.45, 0); L.light("caged", -2.4, -0.6, -23.6, reach=9, energy=3.0, color="d8f0c8", style="flicker"); L.light("fill", -4, -2, -24, reach=8, energy=0.9, color="6a9a90")
        L.pipe([(-6.6, -3.2, -20.5), (-7.6, -3.2, -20.5), (-7.6, -0.7, -20.5), (-7.6, -0.7, -27.6)], 0.16, "rust"); L.pipe([(-3.6, -3.0, -20.45), (-2.6, -3.0, -20.45), (-2.6, -0.5, -20.45), (-0.4, -0.5, -20.45), (-0.4, -0.5, -24.2)], 0.16, "paint_red"); L.pipe([(-7.7, -3.7, -20.6), (-7.7, -3.7, -24.4)], 0.09, "copper")
        L.set(sets.plant_wall, -7.55, -4, -23.6, -90); L.effect("steam", -3.4, -2.8, -20.7, size=(0.3, 0.6, 0.3), amount=0.5); L.decal("stain", -4.6, -4, -24.4, (4.0, 3.4)); L.decal("rust_run", -2.0, -2.6, -20.34, (1.0, 2.4), "s"); L.cable((-7.75, -0.6, -21.4), (-0.4, -0.6, -23.0), 0.45)
        L.door(0, -26, "z", y=-4, kind="open", depth=1.2)
        L.tunnel([(1, -4, -26), (5, -5.2, -28.5), (8, -6, -34), (7, -6.2, -40), (2, -6.2, -46), (-3, -5.3, -49.3), (-6.2, -3.95, -50), (-9, -3.95, -50)], radius=2.2, wet=1.0, rough=0.6)
        L.water(-6, -52.2, 18.8, -25, -4.95, depth=1.6, clarity=1.1)          # runs on into the rock on all sides
        L.pipe([(1.4, -0.15, -26.8), (1.4, -2.3, -26.8), (5.6, -3.0, -29.4), (8.9, -3.9, -34), (8.0, -4.1, -40), (3, -4.0, -46.2), (-3.8, -3.2, -49.9), (-7.8, -2.4, -50.8)], 0.22, "rust"); L.pipe([(1.4, -0.15, -25.2), (1.4, -2.4, -25.2), (4.6, -3.2, -27.8), (6.8, -4.1, -34), (5.8, -4.3, -39.6), (1.4, -4.2, -45)], 0.12, "copper")
        # Both come down through the roof beside the door. The thin one is strapped to the thick one
        L.bars("PipeCollars", ("steel_dark", (1.4, -0.38, -26.8), (1.4, -0.28, -26.8), (0.62, 0.62)), ("steel_dark", (1.4, -0.38, -25.2), (1.4, -0.28, -25.2), (0.4, 0.4)))
        L.bars("PipeStraps", *(("steel_dark", a, b, (0.09, 0.09)) for a, b in (((4.8, -2.89, -29), (5.03, -3.37, -29)), ((8.18, -3.7, -33), (6.45, -3.95, -33)), ((8.3, -4.03, -38), (6.09, -4.24, -38)), ((5.58, -4.05, -43), (3.03, -4.24, -43)))))
        for x, y, z, s in ((3.0, -2.2, -27.0, "steady"), (6.6, -3.2, -31.4, "steady"), (8.6, -3.6, -36.8, "dying"), (3.6, -3.5, -44.6, "steady"), (-5.0, -2.2, -49.8, "flicker")):
            L.light("caged", x, y, z, style=s, reach=9, energy=3.4, color="e8d8a0")
        L.piece("body_bag", 6.2, -5.0, -41, 120, tilt=(0, 6), collide=False); L.effect("drip", 7.6, -3.2, -34, size=(1, 2, 1)); L.effect("drip", 0, -3.4, -47, size=(1, 2, 1))
        # Under the collapsed pipe
        L.tunnel([(9, -5.9, -38.4), (12.5, -5.6, -39)], radius=1.05, floor=0.75); L.link((8.0, -6.1, -38.2), (14.0, -5.4, -39.2), both=True, kind="crawl"); L.chamber((15.4, -4.6, -39.4), (2.8, 2.0, 2.6), floor=-5.4, wet=0.8, mineral=1.0, flesh=0.12)
        m = solids.Mesh(); m.tube("rust", [(8.8, -3.2, -36.4), (9.8, -5.6, -39.8)], 0.42, 18, grime=0.4); L.mesh(m, name="FallenPipe"); L.light("amber", 15.6, -4.2, -40, energy=2.2, reach=7); L.piece("amber_cluster", 17.4, -5.5, -40.6, 20, 1.3, collide=False); L.piece("amber_cluster", 16.6, -5.5, -41.2, 130, 0.8, collide=False)
        L.pickup("amber", 16.2, -5.3, -39.6, 4, name="AmberVein"); L.secret("SecretVein", (13.4, -6, -42), (18, -2.4, -37), "Red in the rock"); L.scatter("amber_lump", 0.22, lo=(12, -7, -43), hi=(19, -2, -36), align=0.9)
        L.room("Valves", -20, -52, -8, -44, y=-4, wall={"wall_pipe": 2, "wall_concrete": 2}, floor={"floor_grate": 1, "floor_plate": 1}, ceil={"ceil_pipe": 1, "ceil_light": 1}, **c); L.door(-8, -50, "z", y=-4, kind="open", depth=1.0)
        self.props(("switchboard", -14.6, -4, -51.62, 180), ("pipe_valve", -9.0, -2.9, -47.8, 0), ("pipe_stand", -9.0, -3.5, -47.8, 90), ("barrel", -9.2, -4, -45.2, 0), ("crate_steel", -10.4, -4, -45.4, 30), ("shelf", -15.4, -4, -51.2, 180), ("workbench", -10.8, -4, -51.0, 180))
        self.breaker("tunnel", -14, -4, -44.4, 0, "BreakerTunnel", "Throw the tunnel breaker"); L.light("spot", -14, -0.8, -46.6, 180, -45, energy=5, reach=6, color="ffd0a0"); L.light("caged", -11, -0.8, -48.6, reach=9)
        self.log("valve", -11.2, -3.02, -50.9, 200); L.pickup("rivets", -10.2, -2.98, -50.9, 10, name="RivetsValve"); L.pickup("injector", -15.4, -2.94, -51.0, 1, name="InjectorValve"); L.decal("chalk_warm", -8.4, -2.3, -46.4, (1.6, 0.8), "e")
        L.set(sets.half_done, -14.7, -4, -49.0, 8)
        self.props(("cable_reel", -18.6, -4, -50.7, 80), ("pipe_t", -17.2, -3.9, -51.2, 30), ("barrel_group", -19.0, -4, -45.2, 0), ("crate_wood", -17.0, -4, -44.9, 8), ("lamp_flood", -16.6, -4, -51.0, 200), ("pillar_steel", -12, -4, -48, 0), ("sandbags", -9.0, -4, -51.5, 180), ("chair", -11.0, -4, -49.8, 160), ("papers", -12.4, -3.99, -50.2, 70), ("cable_bundle", -10.2, -4, -47.0, 60), ("boots", -19.5, -4, -46.4, -80), ("sign_pressure", -8.313, -1.6, -45.45, 90), ("pipe_straight", -9.3, -3.8, -46.6, 4), ("tin", -10.8, -4, -49.2, 0))
        L.pipe([(-19.6, -3.9, -44.4), (-19.6, -0.8, -44.4), (-8.5, -0.8, -44.4), (-8.5, -3.8, -44.4)], 0.18, "paint_red"); L.pipe([(-19.55, -0.5, -45.2), (-19.55, -0.5, -51.6), (-19.55, -3.9, -51.6)], 0.14, "rust"); L.cable((-12, -0.5, -48), (-15.2, -1.2, -51.5), 0.5); L.decal("stain", -13.6, -4, -47.6, (3.2, 2.6)); L.decal("rust_run", -10.4, -2.2, -44.34, (0.9, 2.2), "s"); L.effect("drip", -13.0, -0.6, -47.6, size=(0.6, 3.2, 0.6))
        # No pocket between the rock and the door frame to be shoved into
        L.fill_box((-8.6, -6, -48.5), (-6.9, -1.4, -45.8)); L.fill_box((-8.6, -6, -54.2), (-6.9, -1.4, -51.5))
        # Up into the safe room
        L.door(-18, -46, "x", y=0, kind="hole"); L.door(-18, -46, "x", y=0, kind="skylight"); L.node("Ladder", (-18, -4, -47.4), 0, name="LadderSafe", size=(0.8, 4.5, 0.8)); L.rail((-16, 0, -48), (-16, 0, -44.5)); L.rail((-19.6, 0, -48), (-18.85, 0, -48)); L.rail((-17.15, 0, -48), (-16, 0, -48))
        L.look("flooded", (-3.8, -7, -52), (18, -2.2, -27)); L.zone("Tunnel", (-20, -8, -52), (19, -0.4, -20), "Service tunnel", ambience="amb_mine", music="tense")
        L.checkpoint("CheckValves", -10.2, -4, -49.8, 90, size=(3.6, 3, 3.6))
        L.encounter("TunnelFight", (-4, -7, -51), (10, -2, -36), ["host", "skitter*2"], spawns=[(-6.4, -4, -50, -90), (-3, -5.2, -49.4, -90), (2.4, -4.4, -26.6, 180)], next_when_left=0)

    # ---- 7. Safe room, overlook ----
    def middle(self):
        L = self.L
        L.door(2, -44, "x", leaf="door_bulkhead", name="DoorNorth"); L.corridor((2, -46), (2, -50), circuit="main", lit=1.0, pipes=0); L.corridor((-10, -46), (2, -46), circuit="main", pipes=0.4)
        L.door(-12, -46, "z", leaf="door_bulkhead", name="DoorSafe")
        L.room("SafeRoom", -20, -52, -12, -44, wall={"wall_panel@red": 2, "wall_concrete": 1}, floor="floor_plate", ceil="ceil_panel")
        L.node("UpgradeBench", (-14, 0, -51.05), 0, name="Bench", mesh="workbench", mesh_yaw=180); L.colliders.append(((-15.2, 0, -51.6), (-12.8, 0.95, -50.6))); self.props(("bunk", -18.6, 0, -51.0, 180), ("crate_wood", -16.4, 0, -51.0, 8), ("barrel", -12.9, 0, -48.6, 0), ("radio", -16.4, 0.9, -51.0, 180), ("tin", -16.1, 0.9, -50.7, 0), ("shelf", -13.0, 0, -44.8, 0))
        self.props(("string_lights", -19.6, 2.95, -51.6, 0), ("plant_pots", -19.4, 0, -49.6, 90)); L.light("fill", -17.8, 2.2, -50.8, reach=6, energy=2.0, color="ffb060")
        self.log("safe", -12.75, 0.95, -48.6, 90); L.decal("chalk_lights", -12.38, 1.9, -50.2, (1.8, 0.9), "e"); L.light("caged", -15, 3.35, -48.4, reach=10, energy=3.6, color="ffc07a", priority=2.0); L.light("desk", -14.8, 0.95, -51.0, 160, energy=1.4)
        L.pickup("rivets", -13.0, 1.06, -44.9, 12, name="RivetsSafe"); L.pickup("injector", -13.5, 1.5, -44.9, 1, name="InjectorSafe"); L.checkpoint("CheckSafe", -15, 0, -47.5, 180, restore_health=100.0); L.zone("SafeRoom", (-20, 0, -52), (-12, 3.9, -44), "Safe room", ambience="amb_station", music="calm")
        L.room("Overlook", -4, -60, 8, -52, wall={"wall_panel": 1}, floor="floor_plate", ceil={"ceil_light": 1, "ceil_pipe": 1}, circuit="main"); L.door(2, -52, "x", kind="open")
        L.door(-2, -60, "x", kind="window", depth=5); L.door(6, -60, "x", kind="window", depth=5); L.door(2, -60, "x", leaf="door_bulkhead", name="DoorShaft", needs_flag="puzzle_boiler", locked_text="Frozen shut. The boiler might thaw it", depth=5); L.effect("steam", 2, 0.1, -59.4, size=(1.6, 0.4, 0.4), circuit="thaw", amount=1.6)
        self.props(("console", -1.6, 0, -58.9, 180), ("console", 6.4, 0, -58.9, 180), ("crate_wood", 0.2, 0, -58.9, 12), ("chair", -1.4, 0, -57.6, 20), ("cabinet", 7.1, 0, -53.0, 90), ("bench", -3.2, 0, -55.6, 90), ("monitor_bank", 6.9, 0, -56.6, 90), ("poster_pump_four", -3.675, 1.9, -54.65, -90), ("notice_geothermal", -3.674, 1.7, -55.6, -90, 1.5), ("sign_open_shaft", 3.53, 1.9, -59.688, 180), ("poster_tidy_shaft", 7.674, 2.15, -58.1, 90), ("pillar_steel", 0, 0, -56, 0), ("pillar_steel", 4, 0, -56, 0), ("duct", 4, 2.75, -54.2, 0), ("duct", 4, 2.75, -58.2, 0), ("locker", 5.4, 0, -52.62, 0), ("locker_open", 6.7, 0, -52.62, 0), ("boots", 4.7, 0, -52.9, 10), ("noticeboard", -1.05, 1.9, -52.326, 0), ("cable_bundle", -0.4, 0.01, -58.2, 60), ("cable_bundle", 5.1, 0.01, -58.3, 200), ("cable_reel", 3.3, 0, -58.9, 70), ("plant_pots", 7.35, 0, -54.0 - 1.6, 90)); self.overlook();
        L.log("LogIri2", 0.2, 0.93, -58.9, recording="iri_02", yaw=180); L.light("screen", -1.6, 1.4, -58.3, energy=1.2); L.light("emergency", 7.55, 2.8, -55, 90); L.light("fill", 2, 2.6, -56, reach=9, energy=1.2, color="7a94a4")
        L.corridor((10, -54), (22, -54), (22, -62), circuit="main", pipes=0.5, theme="red"); L.door(8, -54, "z", leaf="door_bulkhead", name="DoorPumps", needs_flag="l1_breakers", locked_text="Throw all three breakers"); L.door(22, -64, "x", y=0, kind="open")
        L.zone("Overlook", (-12, -0.4, -60), (24, 4, -44), "Shaft overlook", ambience="amb_shaft", music="tense", direct="d1_thump")

    def overlook(self):
        """Two people were taking the shaft's pulse, and were called away from it."""
        L = self.L
        def pulse(s):
            s.on("table_long", 0, 0, 0, ("papers", -0.7, 0.05, 10), ("papers", -0.15, -0.05, 100), ("mug", 0.3, 0.2), ("tin", 0.42, 0.1), ("tape_recorder", 0.75, 0.0, 170), ("lamp_desk", -1.0, 0.2, 200), top=0.8)
            s.piece("chair", -0.5, -0.85, 170, loose=0.8); s.piece("chair_fallen", 1.2, -1.0, 40, loose=1); s.piece("papers", 0.4, -1.2, 60); s.piece("crate_wood_small", -1.6, 0.1, 20); s.piece("bottle", 1.4, 0.2)
            s.light("spot", -0.6, 0.0, 2.2, 0, -80, energy=5, reach=5, angle=62, color="ffba70", shadow="off"); s.light("desk", -1.0, 0.2, 0.8, 200, energy=1.3)
        L.light("caged", -1.7, 3.5, -55.0, reach=8, energy=2.6, color="ffc078", style="flicker")
        L.set(pulse, -1.7, 0, -56.1, 90); L.set(sets.half_done, -1.8, 0, -53.35, 0, lamp=False)
        for a, b, sag in (((-3.6, 3.5, -58.6), (0, 3.5, -56), 0.35), ((0, 3.5, -56), (4, 3.4, -56), 0.5), ((4, 3.5, -56), (7.6, 3.1, -58.4), 0.3), ((-1.6, 1.5, -59.2), (-1.4, 3.6, -59.75), 0.05)):
            L.cable(a, b, sag)
        L.pipe([(-3.65, 0.25, -52.6), (-3.65, 0.25, -59.6)], 0.09, "copper"); L.pipe([(-3.62, 3.35, -52.4), (-3.62, 3.35, -59.7)], 0.14, "paint_red")
        L.effect("drip", 3.0, 3.5, -57.4, size=(0.5, 3.4, 0.5)); L.decal("stain", 3.0, 0, -57.4, (2.2, 1.9)); L.decal("stain", -2.6, 0, -58.4, (1.6, 1.4)); L.decal("rust_run", -3.66, 1.8, -55.8, (1.2, 2.4), "w"); L.decal("blood_drag", 5.2, 0, -54.6, (1.0, 2.6), roll=80)

    # ---- 8. The pump hall ----
    def pumps(self):
        L = self.L; y = -4
        L.room("PumpHall", 20, -88, 44, -64, y=y, h=12, wall={"wall_concrete": 2, "wall_pipe@red": 1}, upper={"wall_concrete": 1}, floor={"floor_plate": 2, "floor_concrete": 2, "floor_grate": 1}, ceil={"ceil_pipe": 3, "ceil_panel": 1}, circuit="main")
        L.deck(20.4, -87.6, 24, -64.4, 0, legs=y); L.deck(24, -87.6, 43.6, -84, 0, legs=y); L.deck(36, -84, 43.6, -80, 0, grate=False, legs=y)
        L.rail((24, 0, -68.3), (24, 0, -84)); L.rail((24, 0, -84), (36, 0, -84), (36, 0, -80), (38.8, 0, -80)); L.rail((41.2, 0, -80), (43.6, 0, -80)); L.rail((24, 0, -65.9), (24, 0, -64.5))
        L.stairs((31.2, y, -67.1), (24, 0, -67.1), 2.0); L.stairs((40, y, -72.8), (40, 0, -80), 2.0)
        for which, x, z, yaw in (("pump", 28.6, -76, 0), ("pump_2", 36.0, -76, 0), ("pump_3", 39.8, -68.4, 0)):
            L.piece(which, x, y, z, yaw, 1.5); L.node("Spinner", (x + 0.525, y + 1.275, z), yaw, name=f"Shaft{x:g}".replace(".", "_"), mesh="pump_shaft", scale=(1.5, 1.5, 1.5), axis=(1, 0, 0), speed=14.0, circuit="main")
        self.props(("poster_warm_walls", 43.678, 1.9, -77.75, 90), ("sign_high_voltage", 38.2, 1.9, -87.693, 180), ("sign_pressure", 20.308, 1.7, -71.25, -90), ("sandbags", 32.4, y, -72.6, 8), ("drill_rig", 25.2, y, -78.8, 160), ("toolbox", 27.6, y, -73.4, 70), ("cable_reel", 41.6, y, -86.0, 30), ("barrel_group", 22.2, y, -69.8, 10))
        # An air shaft behind a great fan: still and dark until the power comes
        L.door(30, -88, "x", y=4, kind="open", depth=3.2); L.piece("fan_large", 30, 5.55, -88.1, 180); L.node("Spinner", (30, 5.55, -88.1), 180, name="FanBlades", mesh="fan_blades", axis=(0, 0, 1), speed=3.2, circuit="main")
        L.light("spot", 30, 7.6, -92.2, 180, 62, energy=60, reach=34, angle=30, fog=4.0, priority=4.0, color="b8d4f4", shadow="on"); L.light("caged", 22, 3.3, -66.4, reach=10, energy=3.2, style="flicker"); L.light("caged", 34, 0.6, -78.6, reach=13, energy=3.4, style="dying"); L.light("screen", 40, 1.7, -86.2, energy=1.6, reach=7)
        self.sign("sign_warm", 43.66, -1.9, -74.4, 90, 1.2, 0.8); L.piece("crate_steel", 42.8, 0, -84.9, 85); self.log("pump", 42.8, 0.84, -84.9, 90); self.props(("console", 42.4, 0, -86.9, 180), ("console", 37.6, 0, -86.9, 180), ("crate_steel", 25.4, y, -83, 15), ("crate_steel", 26.8, y, -82.4, 50), ("crate_steel", 32, y, -82.2, 0), ("crate_steel", 33.6, y, -82.6, 70), ("crate_steel", 33.4, y + 0.82, -82.5, 20), ("barrel", 30.6, y, -70.2, 0), ("barrel", 31.4, y, -70.0, 0), ("generator", 36.6, y, -86.4, 180), ("crate_wood", 26, y, -71.6, 0), ("mine_cart", 33, y, -86, 80), ("body_bag", 42.2, 0, -82.2, 20))
        L.pipe([(28.6, -0.1, -76.78), (28.6, 5.6, -76.78), (43.4, 5.6, -76.78)], 0.26, "paint_red"); L.pipe([(36.0, -0.1, -76.78), (36.0, 4.8, -76.78), (20.6, 4.8, -76.78)], 0.26, "paint_red"); L.pipe([(39.8, -0.1, -69.18), (39.8, 5.6, -69.18), (39.8, 5.6, -76.5)], 0.26, "paint_red")
        L.piece("switchboard", 40, 0, -87.62, 180); L.node("Node3D", (40, 0, -87.62), 180, name="BoardOff", mesh="switchboard_off"); L.node("Node3D", (40, 0, -87.62), 180, name="BoardOn", mesh="switchboard_on"); L.node("Switch", (40, 1.4, -87.33), 180, name="MainSwitch", mesh="switchboard_lever", flag="l1_power", verb="Throw the main switch", hold_time=1.0, needs_flag="l1_breakers", locked_text="Throw all three breakers"); L.light("spot", 40, 3.4, -85, 0, -40, energy=7, reach=8, color="ff6a40", priority=2.0)
        for x, z in ((26, -70), (36, -71), (30, -82), (42, -78)):
            L.light("caged", x, 6.4, z, group="main", reach=16, energy=5.5)
        for x, z, yaw in ((20.45, -74, -90), (43.55, -70, 90), (32, -87.55, 180)):
            L.light("emergency", x, 2.4, z, yaw, energy=3.2, reach=12)
        L.light("fill", 32, 3, -76, reach=24, energy=1.6, color="7090a0"); L.light("amber", 46.6, -2.5, -71, energy=2.0)
        L.door(34, -64, "x", y=y, kind="broken", depth=1.6); L.door(20, -82, "z", y=y, kind="open", depth=1.0); L.tunnel([(19, y, -82), (13.6, y, -82)], radius=2.0); L.piece("fence", 15.2, y, -82, 90); L.piece("sign_open_shaft", 15.32, y + 1.5, -82.2, -90)
        # Warm rock behind pump three
        L.door(44, -70, "z", y=y, kind="crawl", through=(47.2, y, -70.4)); L.tunnel([(44.6, y, -70), (46.4, y, -70.2)], radius=1.1, floor=0.8); L.chamber((48.8, y + 1.5, -71), (3.4, 2.8, 3.2), floor=y, wet=0.6, flesh=0.28, mineral=0.7)
        L.log("LogIri1", 48.6, y + 0.1, -72.2, recording="iri_01"); self.props(("crate_wood", 50.2, y, -72.4, 20), ("helmet", 47.8, y, -72.6, 0), ("tin", 50.0, y + 0.9, -72.2, 0)); L.decal("chalk_warm", 49, y + 1.5, -73.8, (2.0, 1.0), "n"); L.pickup("amber", 50.2, y + 0.95, -72.6, 4, name="AmberWarm"); L.effect("steam", 49.4, y + 0.2, -69.6, size=(0.5, 1, 0.5), amount=0.4); L.secret("SecretWarm", (46.4, y, -74.4), (52.4, y + 4, -68), "Thirty-one degrees")
        L.pickup("rivets", 37.6, 1.0, -86.7, 18, name="RivetsPump1"); L.pickup("rivets", 25.4, y + 0.86, -83, 12, name="RivetsPump2"); L.pickup("injector", 32, y + 0.86, -82.2, 1, name="InjectorPump"); L.pickup("flare", 26, y + 0.95, -71.6, 2, name="FlaresPump")
        # Twice the rivets and one more injector where the fight is: on the barrels at the foot of the stairs and on the sandbags, for on the
        # grating nobody sees them; on Nightmare they are not there
        for kind, name, x, up, z, n in (("rivets", "RivetsPump3", 31.4, 0.92, -70.0, 15), ("rivets", "RivetsPump4", 32.4, 0.78, -72.6, 15), ("injector", "InjectorPump2", 30.6, 0.92, -70.2, 1)):
            L.pickup(kind, x, y + up, z, n, name=name, not_on_nightmare=True)
        # A second rivet gun beside the way everybody goes, for whoever left the workshop without the first; owned already, it is not there
        L.piece("crate_steel", 35.9, 0, -86.9, 6); L.pickup("weapon", 35.9, 0.86, -86.9, item="rivet_gun", name="RivetGun2")
        L.zone("PumpHall", (20, -4.4, -88), (53, 8, -64), "Pump hall", ambience="amb_station", music="tense"); L.checkpoint("CheckPumps", 22, 0, -62, 0, restore_health=80.0)
        L.encounter("PumpFight", (20.5, -4, -87.5), (43.5, 7, -64.5), ["skitter*4", "skitter, host", "skitter, host", "host*2, skitter*3"], spawns=[(34, -3.6, -61.6, 180), (16.4, -4, -82, -90), (22, 0, -62, 180), (43, -4, -70, 90), (26, -4, -86, 180)], trigger=1, start_flag="l1_awake", next_when_left=1, flag_on_complete="l1_pumps_clear", objective_on_complete="Use the boiler below the main switch to thaw the shaft door")
        # Quiet after the fight: steam for the shaft door
        L.door(44, -82, "z", y=y, leaf="door_bulkhead", name="DoorBoiler", needs_flag="l1_pumps_clear", locked_text="Clear the pump hall first", depth=1.0)
        L.puzzle("boiler", 44.8, y, -82, -90, after=["PumpFight"], lamp=False); L.light("caged", 43.2, y + 3.2, -82, color="ffc04a", energy=3.0, reach=8, priority=1.5); self.sign("sign_boiler", 43.48, y + 3.72, -82, 90, 1.5, 0.45)
        L.pipe([(39.8, y + 1.2, -69.9), (39.8, y + 3.4, -69.9), (43.3, y + 3.4, -69.9), (43.3, y + 3.4, -79.6), (44.6, y + 3.4, -79.6)], 0.14, "copper")
        L.node("ObjectiveMarker", (44, y + 1.5, -82), name="MarkBoiler", when_flag="l1_pumps_clear", until_flag="puzzle_boiler")

    # ---- 9. Upper shaft, gallery, lift ----
    def shaft(self):
        L = self.L; one = dict(layer="solo_only")  # two have lost the first flight: pair.py
        L.shaft(2, -76, 15.4, -46, 15, top_radius=12.6, wet=0.6, rough=0.9); L.node("HazardVolume", (2, -42.5, -76), size=(34, 7, 34), damage=100000.0, kind="fall"); L.carve_box((-6.6, -0.3, -67.4), (7.6, 4.2, -61.6))
        L.deck(-3.6, -66, 7.6, -60.4, 0); L.rail((7.5, 0, -61), (7.5, 0, -65.9), (2.9, 0, -65.9)); L.rail((2.9, 0, -65.9), (-1.6, 0, -65.9), **one); beams = solids.Mesh()
        for x in (-3.2, 2, 7.2):
            beams.beam("rust", (x, -0.06, -65.76), (x, -7.0, -60.75), (0.18, 0.18))
        beams.beam("rust", (-3.6, -0.1, -65.79), (7.6, -0.1, -65.79), (0.1, 0.13)); L.mesh(beams, solid=False, name="Struts")
        L.stairs((-9.2, -4.0, -70.6), (-3.4, 0, -64.6), 1.9, rails="right", **one); L.rail((-7.14, -3.04, -69.81), (-2.73, 0, -65.25), **one); L.carve_box((-11.2, -4.4, -74.4), (-7.6, -0.8, -69.6)); L.deck(-10.9, -74, -7.8, -70.2, -4); L.rail((-7.9, -4, -71.5), (-7.9, -4, -73.9), **one); L.rail((-7.9, -4, -73.9), (-8.5, -4, -73.9))
        L.stairs((-9.6, -8, -80.4), (-9.6, -4, -73.9), 1.9); L.carve_box((-12.3, -8.4, -83.6), (-7.6, -4.8, -80)); L.deck(-12.2, -83.4, -7.8, -80.3, -8); L.rail((-7.9, -8, -80.4), (-7.9, -8, -83.3), (-11.6, -8, -83.3))
        for x, y, z in ((-8.0, -4, -72), (-8.0, -8, -81.8)):
            m = solids.Mesh(); m.beam("rust", (x, y - 0.2, z), (x - 4.6, y - 3.8, z), (0.16, 0.16)); m.beam("rust", (x, y - 0.2, z), (x - 4.25, y - 0.2, z), (0.18, 0.2)); m.beam("rust", (x - 2.2, y - 0.2, z), (x - 2.2, y - 2.05, z), (0.12, 0.12)); L.mesh(m, solid=False, name="Bracket")
        # Dr Vance's first listening post, off the landing: a yellow lamp in the rock
        L.puzzle("post_1", -12.0, -4, -72.4, 90)
        # The stair that used to go on
        L.piece("debris", -9.0, -7.98, -82.4, 40, collide=False); m = solids.Mesh(); m.beam("steel_dark", (-7.86, -8.1, -83.36), (-5.4, -9.88, -85.56), (0.1, 0.26)); m.tube("paint_yellow", solids.smooth_path([(-7.9, -6.97, -83.3), (-7.5, -7.1, -83.4), (-6.4, -7.95, -84.35), (-5.9, -8.9, -84.8)], 0.3), 0.026, 8); m.rod("steel_dark", (-6.6, -9.0, -84.5), (-6.5, -7.85, -84.28), 0.022, 8); L.mesh(m, solid=False, name="LostStair")
        L.tunnel([(-11.6, -8, -82), (-15.4, -9.3, -83.6), (-16.8, -11.2, -87.8), (-19.6, -13.0, -91.2), (-23.6, -13.95, -90.4), (-26, -14, -88)], radius=2.0, wet=0.7, mineral=0.3, rough=0.4)
        # Gallery of the first arch: rock, then concrete that thought better of it
        L.chamber((-31.5, -11.3, -82), (11, 6.4, 10), floor=-14, wet=0.75, mineral=0.6, flesh=0.10); L.chamber((-38, -11.5, -90), (7, 5.6, 6), floor=-14, wet=0.8, mineral=0.4)
        L.pillar(-21.8, -85.6, -15, -4, 1.0); L.pillar(-32.4, -82.8, -15, -4, 0.85); L.chamber((-35.4, -13.0, -78.8), (3.6, 1.7, 2.6), floor=-14.62, wet=1.0); L.pillar(-36.6, -76.4, -15, -4, 1.2); L.ledge((-38.6, -12.1, -77.2), (-40.2, -11.2, -82.8), 3.0, 2.4); L.ledge((-36.4, -13.1, -75.2), (-38.6, -12.1, -77.4), 2.6, 2.0)
        # Old stonework, the player should think. It leaves the floor under a mineral crust, crosses a corner and is lost in the wall again;
        # Halden poured a footing round it, hung a steel brace on it and painted a survey number
        arch = [(-35.0, -15.6, -85.3), (-35.05, -12.8, -85.7), (-35.3, -10.4, -86.9), (-35.8, -8.6, -88.8), (-36.4, -7.7, -91.2), (-37.0, -7.8, -93.8), (-37.5, -8.8, -96.2)]
        m = solids.Mesh(); m.tube("old_stone", solids.smooth_path(arch, 0.35), 0.8, 26, grime=0.35, squash=0.8, bump=0.24)
        for i, (x, y, z, k) in enumerate(((-34.6, -12.3, -85.3, 0.55), (-35.6, -11.6, -86.7, 0.5), (-35.0, -9.9, -86.7, 0.6), (-35.9, -9.6, -88.0, 0.7), (-35.3, -8.3, -88.6, 0.62), (-36.4, -8.3, -91.8, 0.75), (-36.0, -7.6, -92.0, 0.5), (-37.2, -8.2, -93.2, 0.8))):
            m.rock("rock_prop", k, (x, y, z), solids.euler(17 * i, 60 * i, 23 * i), seed=40 + i, detail=3, rough=0.5, squash=(1.0, 0.8, 1.15), wet=0.6)
        L.mesh(m, name="Arch")
        for x, y, z, k in ((-36.2, -8.5, -91.0, 0.8), (-36.6, -8.6, -92.2, 1.1), (-35.7, -9.6, -88.6, 0.7), (-36.9, -8.7, -93.0, 0.6)):
            L.piece("stalactite", x, y, z, 40 * k, k, collide=False)
        for (x, y, z, r) in ((-35.9, -14.0, -84.2, 1.5), (-36.4, -14.0, -86.2, 1.8), (-34.4, -14.2, -86.9, 1.1), (-36.3, -7.2, -89.6, 1.5), (-37.4, -7.4, -89.0, 1.6), (-37.6, -8.4, -94.6, 1.9)):
            L._prim(0, 1, [x, y, z, r, r * 0.85, r, -1e9, 1.0, 0.0], (x - r, y - r, z - r), (x + r, y + r, z + r), blend=1.1, rough=1.2, wet=0.7, mineral=0.25)
        conc = solids.Mesh(); conc.span("mat_concrete", (-36.4, -14.3, -86.6), (-33.5, -13.25, -84.1), bevel=0.06, grime=0.45); L.mesh(conc, name="ArchFooting")
        brace = solids.Mesh()
        for z0 in (-84.6, -86.7):
            brace.beam("rust", (-32.6, -14.2, z0), (-34.5, -10.3, z0 - 0.5), (0.16, 0.2))
        brace.beam("rust", (-33.75, -12.0, -84.1), (-33.75, -12.0, -87.5), (0.14, 0.24)); brace.beam("rust", (-34.2, -10.7, -84.6), (-34.2, -10.7, -88.0), (0.14, 0.24)); L.mesh(brace, name="ArchBrace")
        self.sign("sign_arch", -28.2, -12.5, -80.4, 150, 1.0, 0.7); L.light("flood", -28.6, -14, -83.4, 66, 16, energy=22, reach=20, priority=2.0, color="ffe2b8", fog=0.35); self.log("arch", -28.2, -13.98, -79.6, 150)
        L.light("amber", -40, -11, -88, energy=3.0, reach=9); L.light("bio", -37, -13, -92, energy=2.4, reach=8); L.light("fill", -31, -8.5, -81, reach=20, energy=2.2, color="6888a0"); L.light("bio", -21, -13, -82, energy=1.6); L.light("bio", -17.6, -10.6, -89.6, energy=1.6)
        self.props(("body_bag", -24.6, -14, -83.6, 60), ("crate_steel", -28.8, -14, -88.0, 30), ("crate_wood", -30.4, -14, -77.4, 10), ("barrel", -27.8, -14, -88.9, 0)); self.gallery()
        L.pickup("rivets", -28.8, -13.14, -88, 14, name="RivetsArch"); L.pickup("injector", -30.4, -13.05, -77.4, 1, name="InjectorArch"); L.pickup("flare", -23.5, -13.9, -79.9, 2, name="FlaresArch")
        L.litter((-46, -15, -100), (-14, -4, -68)); L.litter((-34, -25, -106), (-4, -14, -97), plants=0.6)
        L.scatter("stalactite", 0.10, lo=(-46, -12, -98), hi=(-18, 0, -66), up=(-1, -0.7), scale=(0.6, 1.8), cluster=0.4); L.scatter("amber_lump", 0.22, lo=(-46, -15, -100), hi=(-10, 0, -66), mask=("mineral", 0.75), align=0.9)
        # Shrine on a shelf below the steps: seen by looking back up from the lift balcony, reached by a ladder under the first landing
        L.ledge((-6.6, -12.6, -68.2), (-2.4, -12.6, -65.0), 3.2, 1.6); L.chamber((-4.2, -11.2, -64.4), (2.6, 2.0, 2.2), floor=-12.6, wet=0.5, mineral=0.5)
        self.props(("tin", -4.2, -12.6, -63.6, 0), ("tin", -3.8, -12.6, -63.5, 0), ("mug", -4.6, -12.6, -63.6, 0), ("boots", -3.4, -12.6, -64.2, 30), ("helmet", -5.0, -12.6, -64.0, 200)); L.light("desk", -4.2, -12.6, -63.4, 0, color="ffb060", energy=2.4, reach=6); L.pickup("amber", -4.1, -12.5, -64.2, 4, name="AmberShrine"); L.secret("SecretShrine", (-7, -13, -67), (-1.6, -9.4, -62), "Somebody left a light"); L.link((-8.5, -4, -70.9), (-6.9, -12.6, -70.4), both=True, kind="crawl")
        L.deck(-8.2, -72.0, -5.8, -67.6, -12.6); L.rail((-5.9, -12.6, -69.6), (-5.9, -12.6, -71.9), (-8.1, -12.6, -71.9)); L.carve_box((-8.4, -12.5, -72.2), (-5.6, -9.8, -67.4)); L.carve_box((-8.0, -12.5, -71.6), (-6.4, -3, -70.2))
        L.deck(-5.8, -68.0, -2.6, -63.0, -12.6); L.carve_box((-5.9, -12.5, -68.2), (-2.4, -10.2, -62.9))
        L.node("Ladder", (-7.2, -12.6, -70.9), 90, name="LadderShrine", size=(0.8, 9.1, 0.8))
        # Down to the lift
        n = len(L.prims)
        L.tunnel([(-33, -14, -91), (-29, -16, -98), (-20, -19.6, -103), (-11, -23.4, -103), (-5, -24, -102)], radius=2.1, wet=0.7, mineral=0.35)
        for q in L.prims[n:]:           # half way down a bed of the rock crossed the floor as a step no one could climb back over
            if -20.1 < q[field.P] < -10:
                q[field.ROUGH] = 0.2
        L.room("LiftStation", -4, -104, 4, -96, y=-24, wall={"wall_concrete": 2, "wall_pipe@red": 2, "wall_cable@red": 1}, floor=lambda i, k: ("floor_grate" if i else "floor_plate", 0), ceil="ceil_pipe", circuit="main"); L.door(-4, -102, "z", y=-24, kind="broken", depth=1.6); L.door(2, -96, "x", y=-24, kind="open", depth=9); L.deck(-1, -92, 5, -86.6, -24); L.rail((-0.9, -24, -88.6), (-0.9, -24, -86.7), (4.9, -24, -86.7), (4.9, -24, -91.9)); L.carve_box((-0.4, -24.3, -96), (4.4, -20.4, -87)); L.piece("fence", -0.96, -24, -89, 90)
        L.carve_box((0, -20.5, -104), (4, 2, -100)); L.door(2, -102, "x", y=-20, kind="skylight"); L.room("LiftHead", 0, -104, 4, -100, y=-20, wall="wall_concrete", floor=None, ceil=None); L.piece("pit_cage", 2, -24, -101.9, 0); L.piece("lift_gate", 2, -24, -100.35, 0); L.piece("lift_gate_bars", 2, -21.9, -100.35, 0, collide=False)
        guides = solids.Mesh(); hoist = solids.Mesh(); hoist.rod("steel", (2, -20.6, -101.9), (2, 2.1, -101.9), 0.03, 8); L.mesh(hoist, solid=False, name="Rope")
        for x in (0.42, 3.58):
            guides.beam("rust", (x, -24, -101.9), (x, 1.9, -101.9), (0.14, 0.14))
            for h in range(-20, 2, 3):
                guides.beam("rust", (x, h, -101.9), (2 + (x - 2) * 1.45, h, -101.9), (0.1, 0.1))
        L.mesh(guides, solid=False, name="Guides"); L.light("caged", 2, -20.9, -101.8, group="main", energy=4, reach=9, priority=2.0); L.light("emergency", 3.55, -21.0, -96.9, 90, energy=2.4); L.light("caged", -1.4, -20.5, -99.4, reach=8, energy=2.6, style="flicker"); L.light("fill", 0, -21.4, -100, reach=9, energy=0.8, color="a08060")
        self.lift_station()
        # The red lever of the cage's own control box (tools/kit/kit_mine.py, lift_cage). A child called Lever: the switch builds no box of its own
        L.node("Switch", (3.03, -22.8, -102.4), 0, name="LiftSwitch", flag="l1_lift", verb="Take the lift down", hold_time=0.5, takes_all=True, children=[dict(type="Node3D", name="Lever", pos=(0, 0, 0), yaw=0)]); L.node("ObjectiveMarker", (2, -23, -101), name="MarkLift", when_flag="l1_gallery")
        L.light("shaft", 2, 13, -76, reach=52, energy=60, angle=20, priority=3.0); L.effect("rain_column", 2, 13, -76, size=(5, 48, 5), amount=2.4); L.light("fill", 2, -12, -76, reach=26, energy=1.6, color="5c7c94"); L.light("fill", 2, -32, -76, reach=24, energy=1.4, color="506e86"); L.light("caged", -9.6, -0.6, -70, group="main", reach=9); L.light("caged", -12.4, -5.4, -80.6, group="main", reach=9); L.light("amber", 11, -26, -84, energy=3.5, reach=12); L.effect("fog", 2, -34, -76, size=(12, 5, 12))
        # Two floods washing the far wall, one near the top and one deep, so the drop has a bottom half
        L.light("flood", 6.9, 0.05, -65.4, 8, -16, energy=55, reach=48, priority=3.0, fog=0.35); L.light("flood", -8.4, -7.95, -80.9, -58, -24, energy=46, reach=44, priority=2.5, color="ffd8a8", fog=0.35)
        L.light("fill", 3, -6, -85, reach=17, energy=2.6, color="86a2b4"); L.light("fill", 5, -20, -84, reach=17, energy=2.2, color="a08a70")
        # Lamps going down the far wall, for the depth of it; ducts and cable to give it a scale
        for i, (x, y, z) in enumerate(((9.5, 3.0, -86.4), (10.6, -5.0, -85.4), (11.4, -13.0, -84.6), (12.2, -21.5, -83.6), (12.8, -30.0, -82.6), (13.0, -39.0, -81.6))):
            L.light("caged", x, y, z, reach=10, energy=3.4, color=("ffc78c", "ffb878", "ffa868")[min(i // 2, 2)], style=("steady", "flicker", "steady", "dying")[i % 4])
        L.bars("LampArm", ("steel_dark", (13.0, -38.97, -81.6), (14.1, -38.97, -81.05), (0.06, 0.06))); L.pipe([(12.6, 6, -84.0), (13.6, -20, -82.0), (14.2, -44, -80.8)], 0.3, "rust"); L.pipe([(11.8, 6, -85.2), (12.9, -20, -83.6), (13.4, -44, -82.6)], 0.16, "copper")
        for x in (-0.6, 0.8):
            L.cable((x, 12.04, -76), (x + 0.3, -46.1, -76), 0.0, 0.04)
        # The shaft is open to the sky: a girder across its mouth carries the cables
        L.bars("Headgear", ("rust", (-11.5, 11.6, -76.3), (17.5, 11.6, -76.3), (0.3, 0.8)), ("rust", (-11.5, 11.6, -75.7), (17.5, 11.6, -75.7), (0.3, 0.8)), *(("rust", (-11.0, 7.4, z), (-11.0, 11.3, z), (0.3, 0.3)) for z in (-76.3, -75.7)), *(("rust", (-11.0, h, -76.3), (-11.0, h + 1.2, -75.7), (0.1, 0.1)) for h in (8.2, 9.6)), ("steel_dark", (-1.6, 12.04, -76), (2.4, 12.04, -76), (0.9, 0.12)))
        L.piece("stalactite", 2 + 7 * math.sin(-86), 11, -86, 0, 1.4, collide=False)
        L.look("cave", (-48, -47, -106), (15.5, 14, -60.2), fade=2.5); L.look("station", (-4, -24.4, -104), (4, -20, -95)); L.zone("Shaft", (-15, -46, -90), (16, 14, -60), "Upper shaft", ambience="amb_shaft", music="tense"); L.zone("Gallery", (-46, -16, -98), (-15, -6, -68), "Survey gallery", ambience="amb_mine", music="silence"); L.zone("LiftStation", (-14, -24.5, -106), (8, -19, -90), "Lift station", ambience="amb_station", music="calm")
        L.checkpoint("CheckGallery", -9.6, -4, -71, 0, restore_health=80.0); L.encounter("ArchStalker", (-44, -14, -94), (-22, -4, -70), residents=[("stalker", -38.5, -14, -85.5, 200)], hunting=False); L.checkpoint("CheckLift", 0, -24, -98, 0, restore_health=80.0)

    def gallery(self):
        """Halden found something and camped beside it. The cave has been taking the camp back."""
        L = self.L; y = -14
        L.path((-23.6, y, -90.4), (-27, y, -89.4), (-30.6, y, -90.2), (-33, y, -91), width=1.8); L.path((-27, y, -89.4), (-28.6, y, -84.5), (-30.4, y, -80.5), (-33.2, y, -79.2), width=1.3)
        L.set(sets.survey_camp, -27.2, y, -80.6, 215, ground=True); L.set(sets.resting, -24.2, y, -78.6, 230, ground=True); L.set(sets.track_end, -30.8, y, -74.6, 0, ground=True)
        L.set(sets.garden, -23.6, y, -86.4, 0, ground=True); L.set(sets.garden, -38.6, y, -91.0, 60, ground=True); L.set(sets.garden, -40.2, y, -86.2, 200, ground=True, amber=True); L.set(sets.garden, -34.6, y, -75.2, 120, ground=True)
        L.set(sets.fallen, -32.6, y, -83.4, 30, ground=True); L.set(sets.fallen, -36.9, y, -82.6, 30, ground=True); L.set(sets.fallen, -30.4, y, -87.0, 200, ground=True, big="rock_b"); L.set(sets.fallen, -22.2, y, -82.0, 100, ground=True, big="rock_a")
        # Timber where Halden did not trust the roof, and the bore that let the water in
        for x, z, yaw, n in ((-22.6, -90.7, 80, "mine_set_timber"), (-32.6, -91.6, 40, "mine_set_timber")):
            L.piece(n, x, y - 0.05, z, yaw)
        L.water(-39.4, -82.2, -31.6, -75.6, y - 0.16, depth=0.5, clarity=1.2); L.light("bio", -35.6, y + 0.5, -78.6, energy=2.0, reach=6)
        L.bars("Poles", *(("wood_dark", (x, -14.3, z), (x, h, z), 0.05) for x, h, z in ((-24.6, -11.14, -77.6), (-28.62, -10.84, -83.02), (-33.0, -10.54, -85.0))), *(("rubber", (x, a, z), (x, b, z), 0.012) for x, a, b, z in ((-26.6, -11.4, -11.72, -80.3), (-30.8, -11.24, -11.62, -84.0))))
        # A tarpaulin roof over the samples, and a line of lamps to the stone
        L.cable((-24.6, -11.2, -77.6), (-28.6, -10.9, -83.0), 0.35, 0.02); L.cable((-28.6, -10.9, -83.0), (-33.0, -10.6, -85.0), 0.5, 0.02); L.piece("tarp_hanging", -25.4, -11.6, -77.9, 40, 1.2, collide=False)
        for x, yy, z in ((-26.6, -11.7, -80.3), (-30.8, -11.6, -84.0)):
            L.light("caged", x, yy, z, reach=9, energy=3.4, color="ffc078", style="sway", fog=0.25)
        # Two work lamps thrown up the far walls, so the cave has an end, and a cold fill along its edges
        L.light("flood", -38.2, y, -81.6, 26, 22, energy=18, reach=18, priority=1.6, color="ffd6a4", fog=0.15); L.light("flood", -25.6, y, -87.2, 24, 24, energy=9, reach=16, priority=1.4, color="ffe0b8", fog=0.15)
        for x, yy, z in ((-39.6, -9.0, -86.0), (-22.4, -9.6, -82.0), (-29.5, -8.6, -90.0), (-31.0, -9.0, -74.4)):
            L.light("fill", x, yy, z, reach=13, energy=2.6, color="7c9cb4")
        L.effect("spores", -31, -12.4, -83, size=(9, 2.5, 8), amount=0.8); L.effect("drip", -33.4, -7, -81, size=(3, 6, 3)); L.effect("drip", -26, -8, -86, size=(2, 5, 2))

    def lift_station(self):
        """The winch man's room. He kept the tally, kept the rails clear, and waited."""
        L = self.L; y = -24
        def winch_man(s):
            s.on("desk", 0, 0, 0, ("radio", 0.5, 0.08, 0), ("mug", -0.05, 0.12), ("tin", 0.12, 0.2), ("lamp_desk", -0.6, 0.1, 160), top=0.79)
            s.piece("chair", 0.15, -0.8, 165, loose=0.8); s.piece("locker_open", -1.35, 0.15, 0, loose=0); s.piece("boots", -1.0, -0.4, 10); s.piece("helmet", 0.95, -0.1, 30); s.piece("papers", 0.8, -0.9, 60)
            s.light("desk", -0.6, 0.1, 0.79, 160, energy=1.6); s.light("spot", -0.4, -0.2, 1.7, 0, -75, energy=1.8, reach=4, angle=60, color="ffb868", shadow="off")
            s.decal("tally_many", 0.2, 0.4, (1.7, 0.9), y=1.65, facing="back"); s.decal("stain", 0.4, -0.7, (1.2, 0.9))
        L.set(winch_man, -1.6, y, -96.95, 0); self.log("lift", -1.55, y + 0.82, -97.15, 10)
        # The tramway comes in from the balcony to the cage, with one load that never went down
        for z, n, yaw in ((-98.2, "rail_straight", 0), (-94.2, "rail_straight_b", 0), (-90.2, "rail_straight", 180)):
            L.piece(n, 2, y + 0.01, z, yaw, collide=False)
        L.piece("rail_buffer", 2, y + 0.01, -87.4, 0); L.piece("minecart_ore", 2, y + 0.02, -89.6, 0)
        self.props(("gas_bottles", -3.3, y, -103.3, 180), ("switchboard", -1.5, y, -103.62, 180), ("cabinet", -0.25, y, -103.2, 180), ("cable_reel", -3.1, y, -99.3, 80), ("cable_bundle", -2.6, y + 0.01, -100.2, 30), ("toolbox", -0.5, y, -102.6, 25), ("crate_steel", 3.35, y, -97.0, 88), ("crate_wood_small", 3.4, y + 0.82, -97.1, 20), ("body_bag", -3.2, y, -97.0, 4), ("shroud", 3.2, y + 0.02, -98.6, 80), ("bottle", 3.55, y, -98.0, 0))
        L.pickup("rivets", 3.35, y + 1.36, -97.1, 12, name="RivetsLift"); L.piece("sign_open_shaft", 0.35, y + 2.6, -100.25, 180, 1.1); L.piece("speaker", -3.6, y + 3.0, -100.2, -90); L.piece("clock", -0.2, y + 2.6, -96.4, 0); L.piece("poster_tidy_shaft", 3.675, y + 1.9, -97.35, 90)
        L.piece("duct", -2.6, y + 2.75, -99.6, 0, collide=False); L.pipe([(-3.7, y + 3.3, -96.3), (-3.7, y + 3.3, -101.0), (-3.7, y + 1.2, -101.0)], 0.09, "copper"); L.pipe([(3.72, y + 0.2, -99.6), (3.72, y + 3.4, -99.6), (3.72, y + 3.4, -96.3)], 0.12, "paint_red")
        for a, b, sag in (((0.4, y + 3.6, -100.2), (-1.5, y + 3.0, -103.75), 0.35), ((3.6, y + 3.6, -100.2), (3.7, y + 1.5, -100.2), 0.02), ((-3.5, y + 3.5, -98.0), (0.6, y + 3.6, -96.31), 0.4)):
            L.cable(a, b, sag)
        L.effect("drip", -0.6, y + 3.5, -100.6, size=(0.5, 3.4, 0.5)); L.decal("stain", -0.6, y, -100.7, (2.2, 1.8)); L.decal("rust_run", 3.66, y + 1.6, -99.6, (0.9, 2.2), "e"); L.decal("scorch", 2, y, -99.6, (2.4, 1.6)); L.decal("chalk_count", -3.66, y + 1.6, -98.4, (1.4, 0.8), "w")
        L.light("caged", 4.0, y + 3.2, -92.0, group="main", reach=8, energy=2.6); L.light("caged", 0.0, y + 3.2, -89.0, reach=8, energy=2.2, style="dying")

    # ---- 10. The first landing: only ever seen from the cage, as it ends ----
    def landing(self):
        """Somebody is in. Warm light round a shut door, a mat, a waltz (see l1_station.gd)."""
        L = self.L; y = -36
        L.room("Landing", 0, -104, 4, -96, y=y, wall="wall_concrete", floor="floor_concrete", ceil="ceil_beam"); L.door(2, -102, "x", y=y + 4, kind="skylight")
        L.room("LiftWell", 0, -104, 4, -100, y=y + 4, h=8, wall="wall_concrete", floor="floor_plate", ceil="ceil_panel"); L.door(2, -102, "x", y=y + 4, kind="hole")
        L.door(2, -96, "x", y=y, leaf="door_bulkhead", name="DoorKettle", needs_flag="never")
        glow = solids.Mesh()
        for lo, hi in (((1.09, y + 0.02, -96.13), (1.12, y + 2.52, -96.11)), ((2.88, y + 0.02, -96.13), (2.91, y + 2.52, -96.11)), ((1.09, y + 2.50, -96.13), (2.91, y + 2.53, -96.11)), ((1.09, y + 0.005, -96.13), (2.91, y + 0.035, -96.11))):
            glow.span("window_lit", lo, hi, bevel=0.002)
        L.mesh(glow, solid=False, name="DoorGlow")
        flags = solids.Mesh(); line = [(0.27 + 3.5 * t, y + 3.62 - 0.9 * t * (1 - t), -96.6) for t in np.linspace(0, 1, 15)]; string = solids.Mesh(); string.tube("rope", line, 0.012, 6); L.mesh(string, solid=False, name="Rope")
        for i, (x, h, z) in enumerate(line[1:-1]):
            v = [(x - 0.1, h, z), (x + 0.1, h, z), (x, h - 0.24, z + 0.02)]
            flags.add(("cable_yellow", "rubber")[i % 2], v + v, [(0, 0, -1)] * 3 + [(0, 0, 1)] * 3, [(0, 2, 1), (3, 4, 5)])
        flags.box("fabric_blanket", (1.0, 0.025, 0.55), (2.0, y + 0.013, -96.85), 3, bevel=0.01); L.mesh(flags, solid=False, name="Bunting")
        L.bars("SignArms", *(("steel_dark", (x, y + 3.02, -96.5), (x, y + 3.02, -95.9), 0.014) for x in (1.45, 2.55)))
        self.sign("sign_kettle", 2.0, y + 3.02, -96.52, 0, 1.5, 0.46)
        self.props(("boots", 3.2, y, -96.8, 14), ("boots", 3.55, y, -97.0, -20), ("plant_pots", 0.55, y, -97.7, -90), ("string_lights", 0.05, y + 3.85, -97.6, 0), ("bench", 3.4, y, -98.6, 90))
        L.light("fill", 2, y + 0.35, -96.5, reach=3.4, energy=2.6, color="ffa850"); L.light("fill", 2, y + 3.0, -97.4, reach=5, energy=0.55, color="ffb870"); L.node("Node3D", (2, y + 1.4, -95.7), name="Waltz")

    def story(self):
        """Cutscenes, bearings, world settings."""
        L = self.L; shot = lambda name, pos, look, **k: [dict(type="CameraShot", name=name, pos=pos, yaw=0, look_target="@" + name + "At", **k), dict(type="Node3D", name=name + "At", pos=look, yaw=0)]
        L.node("Cutscene", (0, 0, 0), name="CsPower", id="cs_power", children=shot("PowA", (24.6, 5.4, -66), (34, -2, -80), hold=5.0, fov=62) + shot("PowB", (30, 1.8, -83.2), (30, -2, -74), travel=5.0, hold=3.0, fov=56) + shot("PowC", (2, 5.6, -26.2), (2, 2, -38), cut=True, hold=4.0, fov=62) + shot("PowD", (36.8, 1.4, -82.6), (33.4, -3, -64.6), cut=True, hold=5.0, fov=44))
        L.node("Cutscene", (0, 0, 0), name="CsDescent", id="cs_descent", length=29.0, children=shot("DesA", (2, -21.4, -94), (2, -22.4, -101.8), hold=6.0, fov=50) + shot("DesB", (6, -18.5, -90), (0, -44, -76), cut=True, hold=5.0, fov=66) + shot("DesC", (2, -28.6, -102.6), (2, -34.7, -96.6), cut=True, hold=0.5, fov=58) + shot("DesD", (2, -34.4, -102.2), (2, -34.6, -96), travel=7.5, hold=1.0, fov=58) + shot("DesE", (2, -34.5, -99.4), (2, -34.4, -96), travel=5.0, hold=4.0, fov=60))
        for name, pos, when, until in (("MarkDoor", (2, 1.5, 4), "", "l1_inside"), ("MarkSwitch", (40, 1.2, -87), "l1_breakers", "l1_power"), ("MarkDorms", (-39, 1.2, -26), "l1_hub", "l1_dorms"), ("MarkShop", (28, 5.2, -39), "l1_hub", "l1_shop"), ("MarkHatch", (-6, 0.5, -28.6), "l1_hub", "l1_sump"), ("MarkTunnel", (-14, -2.8, -45), "l1_sump", "l1_tunnel"),
                ("MarkSpanner", (1.1, 1.1, -13.0), "l1_inside", "l1_armed"), ("MarkCanteen", (2, 1.2, -24), "l1_armed", "l1_hub"), ("MarkHold", (32, -2.6, -76), "l1_power", "l1_pumps_clear"),
                ("MarkShaft", (2, 1.2, -60), "puzzle_boiler", "l1_shaft"), ("MarkGallery", (-31, -13, -84), "l1_shaft", "l1_gallery")):
            L.node("ObjectiveMarker", pos, name=name, when_flag=when, until_flag=until)
        L.crag("crags_west", "crags_cave", "crags_east", "crags_back", "crags_points"); L.crag("strand", solid=False)
        L.settings |= dict(environment="storm", rock="rock", fx=dict(interval=9.0, thump_sound="thump_far", strength=0.35, dust=0.6), moon=dict(angle=(-34, 152, 0), color="9db8d6", energy=0.55), level=dict(theme="l1", first_objective="Get to the station", intro_cutscene="cs_landing", outro_cutscene="cs_descent"))
        L.look("station", (-44, -4.4, -106), (46, 8.4, 3.7), fade=1.2)

    def views(self):
        v = self.L.view
        v("s1_start", (2, 1.7, 86), (4, 4, 40)); v("s2_jetty", (2, 1.7, 73), (0, 3, 30)); v("s3_back", (-2, 1.5, 50), (8, 0.5, 84)); v("s4_yard", (3, 1.65, 42), (2, 4.5, 4)); v("s5_front", (2, 1.65, 20), (2, 3.5, 4)); v("s6_light", (22, 3.6, 38), (45, 16, 20)); v("s7_boatcave", (-32.4, 1.6, 45), (-38, 0.6, 41.4))
        v("e1_airlock", (2, 1.65, 2.6), (2, 1.4, -4)); v("e2_reception", (4, 1.65, -5), (0, 1.3, -18)); v("e3_desk", (-6.6, 1.65, -17.2), (4, 1.0, -11.4)); v("e6_back", (10.4, 1.65, -10.6), (-3, 1.3, -16)); v("e4_sick", (12.8, 1.65, -10.6), (18, 0.9, -13.4)); v("e5_lost", (-9, 1.2, -17.6), (-14, 0.8, -15))
        v("h1_enter", (2, 1.65, -25), (1, 2.4, -42)); v("h2_balcony", (-6, 5.65, -42), (6, 0.8, -28)); v("h3_tables", (-6.6, 1.65, -34.6), (4, 1.0, -30)); v("h4_door", (6.6, 1.65, -37), (2, 1.2, -43)); v("h5_cold", (10, 5.0, -45), (13, 4.6, -51))
        v("d1_corr", (-9, 1.65, -30), (-26, 1.4, -30)); v("d2_dorma", (-14.4, 1.65, -32.9), (-17, 0.9, -39)); v("d3_dormb", (-26, 1.65, -33), (-31, 0.9, -38)); v("d4_wash", (-13.2, 1.65, -27.2), (-18, 0.9, -21)); v("d5_common", (-29, 1.65, -30.4), (-38, 1.2, -24)); v("d6_hollow", (-34.6, 1.1, -38.2), (-39, 1.0, -38.6))
        v("w1_enter", (20.8, 1.65, -30), (33, 1.8, -27)); v("w2_gantry", (22, 5.65, -38), (33, 1, -27)); v("w3_floor", (34.4, 1.65, -25.6), (24, 3, -38)); v("w4_paint", (37, 1.2, -26.4), (42, 0.8, -30))
        v("t1_sump", (-2, -2.4, -21), (-6, -2.6, -27)); v("t2_tunnel", (4, -3.6, -28.2), (8, -4.6, -38)); v("t3_bend", (7.6, -4.4, -39), (0, -4.8, -47)); v("t4_valves", (-8.8, -2.35, -50), (-16, -2.8, -46)); v("t5_vein", (12.8, -4.7, -39), (17, -4.8, -40))
        v("m1_safe", (-12.8, 1.65, -46.4), (-17, 0.9, -51)); v("m2_overlook", (2, 1.65, -53), (2, 1.2, -62)); v("m3_window", (-2, 1.65, -58), (0, -5, -78))
        v("p1_enter", (22, 1.65, -65.2), (36, -2, -80)); v("p2_floor", (25.6, -2.35, -85), (38, -1.5, -68)); v("p3_switch", (37, 1.65, -81), (40, 1.2, -88)); v("p4_warm", (46.6, -2.6, -70.2), (50, -3, -72.6)); v("q1_boilerdoor", (35.5, -2.35, -79.0), (44, -2.3, -82)); v("q2_boiler", (45.6, -2.35, -82), (54, -2.6, -80)); v("q3_post", (-4.6, -0.9, -66.4), (-12, -3.0, -72.4)); v("q4_post", (-12.4, -2.35, -72.4), (-18, -2.6, -72.4))
        v("x1_balcony", (0.4, 1.65, -65.2), (6, -14, -86)); v("x2_stairs", (-9.2, -2.35, -70.8), (4, -8, -86)); v("x8_down", (-10.4, -6.35, -81.4), (4, -16, -78)); v("x3_gallery", (-23.8, -12.3, -90.4), (-35, -11, -88.6)); v("x4_arch", (-27.6, -12.35, -81.2), (-36, -10.4, -89.4)); v("k1_shaft", (2, -29.5, -102.4), (2, -34.7, -96.6)); v("k2_door", (2, -34.5, -99.8), (2, -34.4, -96), 60); v("x9_rail", (4, 1.65, -65.4), (4, -7, -88)); v("x5_lift", (-3, -22.35, -101.4), (3, -22.6, -99)); v("x5b_lift", (2.6, -22.35, -93.4), (0, -22.9, -101)); v("x3b_gallery", (-31.6, -12.35, -77.4), (-30, -13.2, -90)); v("x3c_camp", (-30.5, -12.35, -86.4), (-26, -13, -78)); v("m2b_overlook", (6.8, 1.65, -57.8), (-3, 0.9, -54)); v("x6_up", (2, -22.3, -87.4), (0, 2, -72)); v("x7_shrine", (-5, -11.0, -67.6), (-4, -12, -63.6))

    def make(self):
        self.surface(); self.entrance(); self.hub(); self.dorms(); self.workshop(); self.tunnel(); self.middle(); self.pumps(); self.shaft(); self.landing(); self.signs(); self.story(); self.views()
        pair.add(self.L)
        for label, a, b in (("surface", -3, 6), ("ground", -1.5, 3), ("below", -8, -2), ("deep", -26, -10)):
            self.L.floor_map(label, a, b)
        return self.L


def make():
    return Build().make()
