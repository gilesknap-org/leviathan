"""Light, Vance's things and everything else that is placed by hand."""
import math

import numpy as np

import kit
import props
from solids import Mesh, euler, yaw_matrix

_n = {}


def put(L, mesh, x, y, z, yaw=0.0, solid=False, name="Thing", tilt=None, scale=1.0, far=60.0):
    m = Mesh(); m.merge(mesh, (x, y, z), euler(tilt[0], yaw, tilt[1]) if tilt else yaw_matrix(yaw), scale)
    _n[name] = _n.get(name, 0) + 1
    L.mesh(m, solid=solid, name=f"{name}{_n[name]}", far=far)


def lantern(L, x, y, z, **k):
    L.node("CisternLantern", (x, y, z), name=f"Lantern{sum(n['type'] == 'CisternLantern' for n in L.nodes)}", **k)


def paper(L, pic, x, y, z, yaw=0.0, w=0.24, h=0.34, pitch=0.0, roll=0.0, curl=0.02):
    L.node("CisternPicture", (x, y, z), yaw, name=f"Paper{sum(n['type'] == 'CisternPicture' for n in L.nodes)}", picture=pic, pitch=pitch, roll=roll, curl=curl, width=w, height=h)


def card(L, word, x, y, z, yaw=0.0, **k):
    paper(L, "card_" + word, x, y, z, yaw, 0.34, 0.2125, **k)


def local(x, z, yaw, dx, dz):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); return x + c * dx + s * dz, z - s * dx + c * dz


def dress(L):
    wreck(L); pools(L); boat_camp(L); lance_camp(L); choir(L); terrace(L); ribs(L); gallery(L); laboratory(L); passage(L)


def glow(L, x, y, z, reach=9.0, energy=1.6, color="2fa8ff", kind="bio", fog=.10):
    L.light(kind, x, y, z, reach=reach, energy=energy, color=color, fog=fog)


def wreck(L):
    put(L, props.cage_wreck(), -14, 5.0, 64, 0, solid=False, name="Cage", far=90)
    L.colliders += [((-16.2, 5, 65.7), (-11.8, 8, 66.2)), ((-16.3, 5, 62.2), (-15.8, 8, 66)), ((-12.2, 5, 62.2), (-11.7, 8, 66))]
    for n, x, z, y, a in (("crate_steel", -19.2, 60.5, 0, 24), ("barrel", -18.2, 57.2, 0, 0), ("barrel", -8.6, 62.8, 0, 40), ("debris", -11, 60, 0, 30), ("debris", -16.5, 58.5, 0, 100), ("rubble", -9.8, 63.8, 0, 60), ("helmet", -16.0, 60.4, 0, 60)):
        L.piece(n, x, 5 + y, z, a, collide=n in ("crate_steel", "barrel", "rubble"))
    L.light("emergency", -14, 8.1, 62.0, 0, energy=5.0, reach=13, style="alarm")
    L.light("shaft", -14, 19, 64, energy=60, reach=20, angle=21, color="86a8c8", priority=3)
    L.light("caged", -9.4, 9.6, 58.6, energy=4.2, reach=13, style="dying"); glow(L, -19, 8, 58, 11, 2.6, "3a86b0")
    L.effect("sparks", -13.2, 8.2, 62.4); L.effect("drip", -10, 11, 57, size=(5, 1, 5)); L.effect("fog", -14, 5.4, 60, size=(12, 1.5, 12), amount=0.5)
    glow(L, -14, 5.6, 50.5, 8, 1.6, "2f9fe0"); glow(L, -11.2, 3.2, 43, 8, 1.4, "28b0d8")


def pools(L):
    # Where to go is lit: the mouth of each way up has its own colour of light behind it
    glow(L, -28.5, 5.0, 5.8, 8, 2.4, "2f7fff"); glow(L, 30.5, 5.6, 5.2, 10, 3.0, "35ffb8", fog=0.0); glow(L, 3.6, 7.2, 25.5, 6, 1.4, "2fa8ff")
    glow(L, 1.5, -0.6, 12.5, 6, 1.6, "2f8fff"); glow(L, 13.5, 3.2, -21.8, 6, 1.8, "30ffc0"); glow(L, 20.6, 4.6, 37.4, 7, 1.8, "2fd0c0")
    glow(L, 21.5, 10.2, -7, 7, 1.7, "8ad040"); glow(L, -19, 14.8, -9, 7, 1.7, "8ad040")
    for name, x, y, z, r, tint in (("RaftA", -4.5, 0, 7.5, 1.7, .3), ("RaftB", 7.5, 0, -13.5, 2.0, .6), ("RaftC", 11.3, 0, -17.2, 1.6, .7), ("RaftD", -10.5, 0, -6.5, 1.9, .2), ("RaftStair", -37.9, 2.2, 4.4, 1.75, .15)):
        L.node("CisternRaft", (x, y, z), name=name, radius=r, tint=tint)
    L.piece("tin", 12.6, 1.76, -22.6, 0, collide=False); L.piece("bottle", 12.9, 1.76, -22.9, 0, collide=False)
    put(L, props.bedroll(), 22.3, 2.42, 38.6, 60, name="Bedroll"); L.piece("mug", 21.2, 2.42, 39.4, 0, collide=False); L.piece("book", 21.6, 2.42, 37.8, 40, collide=False)
    lantern(L, 21.0, 2.42, 38.9, lit=False)
    L.effect("spores", 0, 9, 0, size=(36, 16, 36), amount=1.4)
    L.effect("spores", 0, 22, -26, size=(32, 8, 20), amount=1.0)


def boat_camp(L):
    y = 17.9
    put(L, props.dinghy(), -2.1, y, -45.4, 32, solid=True, name="Dinghy", tilt=(0, 4))
    put(L, props.canopy(), 5.0, y, -47.6, 8, name="Canopy")
    put(L, props.bedroll(), 5.8, y, -47.9, 12, name="Bedroll")
    L.node("UpgradeBench", (1.6, y, -50.2), 180, name="Bench"); L.mark("bench", 1.6, y, -49.0)
    for n, x, z, a, h in (("crate_wood", 4.2, -49.6, 10, 0), ("crate_wood", 3.0, -50.6, 52, 0), ("chair", 3.0, -46.6, 118, 0), ("tin", 4.0, -49.5, 0, .9), ("tin", 4.35, -49.7, 0, .9), ("book", 4.4, -49.3, 30, .9), ("mug", 2.8, -50.6, 0, .9), ("bottle", 3.1, -50.7, 0, .9), ("boots", 6.7, -46.6, 200, 0)):
        L.piece(n, x, y + h, z, a, collide=n in ("crate_wood", "chair"))
    lantern(L, 4.0, y + .9, -49.8, energy=2.6, reach=9); lantern(L, 3.4, y + 1.62, -46.4, energy=1.8, reach=8, cord=.45, shadow=False)
    # Word cards on a line, for an echo
    a, b = (-1.0, y + 1.75, -48.9), (3.3, y + 1.85, -44.0)
    put(L, props.line(a, b, .22), 0, 0, 0, name="CardLine"); yaw = -math.degrees(math.atan2(b[2] - a[2], b[0] - a[0])) 
    for i, w in enumerate(("hello", "please", "yes", "no", "light", "water")):
        t = .12 + i * .15; card(L, w, a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - .22 * 4 * t * (1 - t) - .115, a[2] + (b[2] - a[2]) * t, yaw + (i % 3 - 1) * 5, roll=(i % 2) * 4 - 2)
    lantern(L, -1.7, y + .40, -44.7, energy=2.0, reach=8)
    put(L, props.horn(), -3.6, y, -49.4, 140, name="Horn"); put(L, props.jar(), 4.55, y + .9, -49.95, name="Jar")
    glow(L, -4.6, 19.2, -48.6, 6, 1.0, "2fa8ff"); glow(L, 1.6, 19.6, -37.6, 5, .9, "2fa8ff")


def lance_camp(L):
    y = 9.9
    L.piece("workbench", -69.2, y, -6.5, -90); L.piece("crate_steel", -67.6, y, -10.4, 20); L.piece("gas_bottle", -68.3, y, -3.9, 0); L.piece("chair", -67.7, y, -5.6, 70); L.piece("boots", -64.6, y, -3.9, 30, collide=False)
    lantern(L, -69.0, y + .95, -5.7, energy=2.8, reach=9); put(L, props.recorder(), -69.3, y + .93, -7.3, 90, name="Recorder")
    paper(L, "breath", -69.62, y + 1.5, -6.4, -90, .52, .37); paper(L, "notes_0", -69.62, y + 1.52, -7.1, -90)
    glow(L, -57.5, 8.6, -10.4, 6, 1.8, "2f8fff"); glow(L, -63.5, 11.4, -9.2, 6, 1.2, "35d0c0")
    glow(L, -35.5, 8.5, 6, 11, 1.8, "2f8fff"); glow(L, -40.8, 8.2, 2.2, 6, 1.6, "35ffc0"); glow(L, -46, 13.5, -13.5, 12, 1.9, "2f9fff"); glow(L, -46, 11.8, -21, 6, 1.8, "35ffc0"); glow(L, -49.5, 6.6, -12.7, 4.5, 2.0, "2f7fff")
    glow(L, -36, 16.0, -34, 9, 1.5, "2f9fff"); glow(L, -44, 9.2, -2, 7, 1.3, "2f9fff")


def choir(L):
    # A dark place, drawn by the light behind things
    for x, y, z, r, e, c in ((47.2, 6.5, 8.5, 11, 2.6, "2f7fff"), (46.5, 10, -3, 11, 1.8, "2f9fff"), (31, 12.5, 11.5, 11, 1.8, "2f8fff"), (38, 4.4, 12.6, 8, 1.8, "35d8d0"), (33.5, 5.0, -4.6, 7, 1.7, "35ffc0"), (44.4, 6.2, -9, 8, 1.7, "2f8fff"),
            (42.6, 9.6, -21.5, 8, 1.7, "35d8d0"), (27.6, 8.6, -12, 7, 1.7, "2f8fff"), (29.2, 11.4, -20.5, 7, 1.5, "2f9fff"), (35.5, 9.2, -15.2, 6, 1.2, "35d8d0"), (41.5, 14, -36, 10, 2.2, "2f8fff"), (28.6, 13, -31.5, 9, 1.7, "35d8d0"),
            (52, 6.8, -11.6, 6, 1.3, "2f9fff"), (59.6, 8.0, -22.4, 7, 1.9, "35ffc0"), (32.5, 14.4, -43.5, 8, 1.6, "2f9fff"), (21.5, 17.8, -42, 8, 1.6, "35d8d0")):
        glow(L, x, y, z, r * 1.25, e * 2.6, c, fog=.08)
    # Her listening post, under the mouth of the great pipe
    y = 3.4
    put(L, props.horn(), 45.9, y, -1.6, 10, name="Horn"); put(L, props.recorder(), 45.0, y + .47, -.6, 100, name="Recorder"); L.piece("bench", 45.0, y, -.7, 100); L.piece("mug", 45.1, y + .47, -1.5, 0, collide=False)
    lantern(L, 44.95, y + .47, .25, energy=1.7, reach=6.5)
    put(L, props.forks(), 58.0, 6.22, -22.1, 40, name="Forks"); L.piece("crate_wood", 60.4, 6.2, -22.0, 30); lantern(L, 60.4, 7.1, -22.0, energy=1.6, reach=6)
    for i, x in enumerate((32.6, 37.4, 42.2)): L.piece("pale_arch", x, 2.0, 4, 90, scale=(1.38, 1.22, 1.0), collide=False)


def terrace(L):
    y = 17.8
    put(L, props.drum(), -10.4, y + 1.55, -31.2, 200, solid=True, name="Drum", tilt=(0, 14))
    for x, z, s, a in ((-13.6, -32.4, 1.0, 40), (-7.2, -33.0, .8, 200), (-14.8, -29.9, .6, 100)): L.piece("rock_c", x, y - .06, z, a, scale=1.3 * s)
    lantern(L, -8.4, y, -29.4, energy=2.2, reach=8); paper(L, "rings", -8.72, y + .24, -29.7, 30, .26, .334, pitch=-18); L.piece("crate_wood", -7.4, y - .06, -29.9, 24); put(L, props.jar(), -7.5, y + .9, -29.9, name="Jar")
    glow(L, 14.6, 19.8, -31, 8, 1.8, "35ffc0"); glow(L, -16.2, 20, -25.4, 8, 1.8, "2f8fff"); glow(L, 1.2, 19.6, -35.2, 6, 1.6, "ff9a48"); glow(L, 5, 16.0, -26, 9, 1.4, "2fc0d8"); glow(L, 0, 26, -29, 13, 1.4, "2f9fff")


RIBS = [(-19.2, 18.5, -21.4), (-24.4, 19.8, -16.0), (-27.4, 21.3, -9.9), (-28.7, 22.9, -3.0), (-28.7, 24.2, 3.4), (-26.7, 25.8, 9.8), (-22.8, 27.8, 16.5), (-18.2, 29.8, 21.2)]


def ribs(L):
    """Pale arches, evenly spaced, always curved the same way."""
    for i, (x, y, z) in enumerate(RIBS):
        a, b = RIBS[max(0, i - 1)], RIBS[min(len(RIBS) - 1, i + 1)]; yaw = math.degrees(math.atan2(a[0] - b[0], a[2] - b[2]))
        L.piece("pale_arch", x, y - 1.3, z, yaw, scale=(.45, .78, .5), collide=False)
        if i % 2: glow(L, x, y + 3.1, z, 7, 1.5, "7fc8ff")
    glow(L, -13.5, 23.4, -4.2, 7, 1.6, "2fa8ff"); glow(L, -14.4, 28.6, 7.2, 7, 1.6, "35d8d0"); glow(L, -12, 34.6, 24, 8, 1.7, "2fa8ff")


def gallery(L):
    y = 33.2
    glow(L, -9, 35.8, 17, 10, 1.7, "2f8fff"); glow(L, 9, 36.6, 15, 10, 1.7, "35d8d0"); glow(L, -3, 32.2, 22, 8, 1.6, "35ffc0"); glow(L, 14.2, 35.0, 24.6, 7, 1.6, "ff9a48")
    lantern(L, 11.2, y, 26.2, energy=2.2, reach=8); L.piece("chair", 5.6, y, 14.4, 10); L.piece("mug", 6.3, y, 14.6, 0, collide=False); paper(L, "hand", 6.6, y + .012, 14.2, 20, .24, .31, pitch=90)
    # S5: the cards that face the wall
    lantern(L, 1.2, 27.0, 36.8, energy=1.6, reach=6.5)
    for i, (w, dx) in enumerate((("sleep", -.9), ("hello", -.45), ("please", 0), ("sorry", .45), ("yes", .9))): card(L, w, 3 + dx, 28.0 + .05 * (i % 2), 38.15 - .12 * abs(dx), 180 + dx * -14, roll=(i % 3 - 1) * 3)
    put(L, props.line((1.6, 28.25, 38.0), (4.4, 28.25, 38.0), .05), 0, 0, 0, name="CardLine"); put(L, props.bedroll(), 5.4, 27.02, 34.4, 20, name="Bedroll")
    glow(L, -4, 27.6, 28.4, 5, 1.3, "35d8d0")


def laboratory(L):
    y = 33.4
    L.piece("desk", 16.6, y, 31.6, 215); L.piece("chair", 17.6, y, 30.4, 40)
    dx, dz = local(16.6, 31.6, 215, .45, 0); lantern(L, dx, y + .75, dz, energy=2.6, reach=10)
    for n, ax, az in (("papers", -.25, 0), ("book", .2, -.2), ("mug", -.72, -.2)): px, pz = local(16.6, 31.6, 215, ax, az); L.piece(n, px, y + .755, pz, 215, collide=False)
    # The chart, on its board, and round it the drawings
    bx, bz, ba = 19.6, 22.9, 188
    put(L, props.board(2.1, 1.45), bx, y, bz, ba, solid=True, name="Board")
    px, pz = local(bx, bz, ba, .12, -.03); paper(L, "chart", px, y + 1.45, pz, ba, 1.54, 1.1, curl=.012)
    for w, ax, ay, r in (("notes_1", -.86, 1.62, 4), ("notes_2", -.84, 1.14, -5)): px, pz = local(bx, bz, ba, ax, -.035); paper(L, w, px, y + ay, pz, ba, .22, .31, roll=r)
    lantern(L, 21.3, y + .02, 23.7, energy=2.4, reach=8, shadow=True)
    bx, bz, ba = 15.6, 25.3, 262
    put(L, props.board(1.7, 1.2), bx, y, bz, ba, solid=True, name="Board")
    for w, ax, ay, ww, hh, r in (("hand", -.55, 1.45, .42, .54, 2), ("pale", 0, 1.38, .42, .54, -2), ("rings", .55, 1.44, .42, .54, 3)): px, pz = local(bx, bz, ba, ax, -.035); paper(L, w, px, y + ay, pz, ba, ww, hh, roll=r)
    # Her bed and the window side
    put(L, props.cot(), 25.8, y, 24.6, 28, solid=True, name="Cot"); L.piece("crate_wood", 24.2, y, 22.8, 15); lantern(L, 24.2, y + .9, 22.8, energy=1.8, reach=7, shadow=False); L.piece("book", 24.4, y + .9, 22.5, 70, collide=False); L.piece("boots", 24.9, y, 25.7, 120, collide=False)
    # Things she grew
    L.piece("table_long", 21.6, y, 33.3, 4); L.piece("shelf", 27.6, y, 28.2, 98)
    for i in range(7):
        x = 20.6 + i * .33; z = 33.25 + .1 * (i % 2)
        if i % 3 == 2: put(L, props.jar(.3 + .04 * (i % 2)), x, y + .77, z, name="Jar"); glow(L, x, y + 1.0, z, 1.6, .3, "35ffc0")
        else: put(L, props.pot(.1), x, y + .77, z, name="Pot"); L.piece(("fungus", "fungus_tall")[i % 2], x, y + .9, z, i * 77, scale=.42, collide=False)
    put(L, props.forks(), 18.6, y + .77, 33.6, 10, name="Forks", scale=1.0); L.piece("crate_wood", 18.6, y, 33.6, 10); 
    lantern(L, 22.6, y + .78, 33.5, energy=1.9, reach=7, shadow=False); lantern(L, 21.0, 36.2, 28.2, energy=2.2, reach=11, cord=1.6)
    put(L, props.horn(), 25.0, y, 31.2, -150, name="Horn"); put(L, props.recorder(), 23.9, y, 31.9, 20, name="Recorder")
    # Vance, at the wall
    put(L, props.vance(), *HER, HER_YAW, name="Vance")
    hx, hz = local(HER[0], HER[2], HER_YAW, .335, -.352); L.node("CisternHandlight", (hx, y + 1.1, hz), HER_YAW, name="HandLight", size=2.2)
    lx, lz = local(HER[0], HER[2], HER_YAW, -.75, .35); lantern(L, lx, y, lz, energy=1.9, reach=6.5)
    L.node("CisternMembrane", (*WALL,), WALL_YAW, name="Wall")


HER, HER_YAW = (30.6, 33.4, 33.62), 180
WALL, WALL_YAW = (27.9, 35.1, 35.4), 205


def passage(L):
    for x, y, z, r, e in ((28.8, 34.4, 38.2, 8, 1.6), (30, 33, 45, 9, 1.5), (26, 31, 53, 9, 1.4), (19.5, 29.2, 60, 9, 1.2), (14.6, 26.8, 68, 9, 1.0), (9.8, 25.6, 78, 9, .8)):
        L.light("blood", x, y, z, reach=r, energy=e, color="ff8a50")
    # The lake: almost nothing, and that far away
    for x, y, z, r, e, c in ((-36, 26.5, 99, 15, 9.0, "2f7fff"), (36, 26.5, 99, 15, 9.0, "2f7fff"), (-22, 28.5, 90, 9, 1.0, "2f9fff"), (15, 27, 88, 9, .8, "35d8d0"), (0, 44, 100, 34, 26.0, "1f6fd0"), (-22, 29, 116, 26, 16.0, "1f6fd0"), (22, 29, 116, 26, 16.0, "1f6fd0")): glow(L, x, y, z, r, e, c)
    L.light("shaft", -6, 41, 93, energy=70, reach=26, angle=36, color="4f9fe0", fog=.2, priority=3); L.light("shaft", 15, 40, 96, energy=45, reach=24, angle=30, color="3fc8c0", fog=.15, priority=2)
    lantern(L, -21.6, 25.42, 88.6, lit=False); L.effect("fog", 0, 23.2, 104, size=(50, .8, 34), amount=.25)
    L.node("CisternEye", (0, 37, 143), name="Eye")
