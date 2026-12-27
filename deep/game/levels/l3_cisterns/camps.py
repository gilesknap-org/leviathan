"""Light, Vance's things and everything else that is placed by hand."""
import math

import numpy as np

import collar
import groves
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


def string(L, a, b, sag, tops, name="CardCords"):
    """A string across a room, with a peg for each sheet: tops are the middles of their upper edges."""
    put(L, props.line(a, b, sag), 0, 0, 0, name=name); put(L, props.pegs(a, b, sag, tops), 0, 0, 0, name="Pegs")


def local(x, z, yaw, dx, dz):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw)); return x + c * dx + s * dz, z - s * dx + c * dz


def dress(L):
    wreck(L); pools(L); boat_camp(L); lance_camp(L); choir(L); terrace(L); ribs(L); gallery(L); laboratory(L); passage(L); puzzle_rooms(L)
    groves.everywhere(L)


def glow(L, x, y, z, reach=9.0, energy=1.6, color="2fa8ff", kind="bio", fog=.10):
    L.light(kind, x, y, z, reach=reach * 1.1, energy=energy * 1.45, color=color, fog=fog)


def wreck(L):
    put(L, props.cage_wreck(), -14, 5.0, 64, 0, solid=False, name="Cage", far=90); put(L, props.cage_cable(), -14, 5.0, 64, name="CageCords", far=90)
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
    glow(L, -28.5, 5.0, 5.8, 8, 2.4, "2f7fff"); glow(L, 30.5, 5.6, 5.2, 8, 1.3, "35ffb8", fog=0.0); glow(L, 3.6, 7.2, 25.5, 6, 1.4, "2fa8ff")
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
    """The one place down here somebody made a home of. Boat, stove, bed, washing, and a festoon over it all."""
    y = 17.9
    groves.deck(L, 3.5, y, -48.0, 2)
    # Boards from the door to the stove, a rug by the boat, and beds of things she grew where the gravel was
    L.carve_box((1.2, y - .32, -46.05), (2.7, y + .04, -40.0))
    for z in (-44.0, -41.5): L.piece("jetty_deck", 1.95, y + .03 - (.005 if z > -43 else 0), z, 0, scale=(.36, 1, 1.0 if z < -43 else .75))
    L.piece("vance_rug", -.6, y + .01, -46.9, 20, collide=False); L.piece("chair", -.4, y, -47.6, 160); L.piece("book", -.9, y + .03, -46.6, 60, collide=False)
    L.set(groves.bed, -1.6, y, -42.3, 25, ground=True, color="ff9070", tall=False); L.piece("plant_pots", .1, y, -43.4, 10); L.piece("plant_pots", 4.0, y, -42.6, -15); L.piece("plant_pots", 5.6, y, -44.6, 78)
    for x, z, top, up in ((-1.8, -47.8, 23.21, 2.4), (4.9, -45.0, 23.93, 2.6), (.4, -45.2, 23.31, 2.5)): groves.hanging(L, x, top, z, y + up)
    L.set(groves.bed, 6.4, y, -42.8, -60, ground=True, color="35d8d0", tall=False); L.piece("plant_pots", -4.4, y, -47.5, 80); L.piece("cable_reel", -3.4, y, -42.7, 30); L.piece("tarp_hanging", 8.6, y + 2.1, -50.4, -70, collide=False)
    L.piece("vance_boat", -2.6, y, -45.6, 32, tilt=(0, 3))
    bx, bz = local(-2.6, -45.6, 32, 0, -1.5); L.light("fill", bx, y + 1.25, bz, energy=1.6, reach=6, color="ffb066", fog=.1)
    put(L, props.canopy(), 6.0, y, -48.0, 8, name="Canopy")
    L.piece("vance_cot", 6.7, y, -47.9, 8); L.piece("crate_wood", 5.6, y, -49.4, 14, scale=.62); L.piece("photo_frame", 5.6, y + .56, -49.35, 200, collide=False); L.piece("jar_glow", 5.42, y + .56, -49.5, 0, collide=False); glow(L, 5.42, y + .8, -49.5, 2.4, .5, "35d8ff")
    L.piece("vance_rug", 4.3, y + .03, -47.2, 72, collide=False); L.piece("chair", 3.5, y, -46.5, 150); L.piece("boots", 5.6, y, -46.4, 200, collide=False)
    # The stove, its flue away up a crack; the kettle is always just off the boil
    L.piece("vance_stove", 3.3, y, -48.7, 200); L.light("fill", 3.2, y + .75, -48.0, energy=3.4, reach=8, color="ff9a48", fog=.12, priority=3); L.effect("steam", 3.3, y + 1.15, -48.7, size=(.1, .1, .1), amount=.12)
    L.piece("crate_wood", 4.3, y, -48.2, 30, scale=.55); L.piece("mug", 4.25, y + .5, -48.15, 40, collide=False); L.piece("sketchbook", 4.4, y + .5, -48.32, 20, collide=False)
    L.node("UpgradeBench", (-1.3, y - .045, -50.4), -10, name="Bench"); L.mark("bench", -1.2, y, -49.2)
    for n, x, z, a, h in (("crate_wood", 5.5, -50.8, 10, 0), ("crate_wood", 4.4, -51.0, 52, 0), ("tin", 5.4, -50.7, 0, .9), ("tin", 5.75, -50.9, 0, .9), ("bottle", 5.2, -51.0, 0, .9), ("jar_specimen", 4.2, -50.9, 0, .9)): L.piece(n, x, y + h, z, a, collide=n == "crate_wood")
    # Twelve bulbs at a time, corner to corner, and the washing
    for (x0, z0), (x1, z1), h in (((-4.4, -44.0), (-.6, -46.2), 3.0), ((-.6, -46.2), (2.9, -47.8), 3.0), ((2.9, -47.8), (7.6, -46.0), 2.85), ((7.6, -46.0), (6.2, -42.4), 3.0), ((-.6, -46.2), (.2, -50.6), 3.0)):
        run = math.hypot(x1 - x0, z1 - z0); yaw = -math.degrees(math.atan2(z1 - z0, x1 - x0)); L.piece("string_lights", x0, y + h, z0, yaw, scale=(run / 4.0, 1, 1), collide=False)
        L.light("fill", (x0 + x1) / 2, y + h - .6, (z0 + z1) / 2, energy=1.5, reach=6.5, color="ffc27a", fog=.06, shadow=False)
    L.piece("washing_line", 7.2, y + 2.05, -44.0, 62, collide=False)
    # Word cards on a line, for an echo
    a, b = (-4.9, y + 1.75, -46.4), (-3.5, y + 1.8, -49.8)
    yaw = -math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
    at = [(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - .16 * 4 * t * (1 - t) - .115, a[2] + (b[2] - a[2]) * t) for t in (.08 + i * .113 for i in range(7))]        # the wall takes the last of the line
    string(L, a, b, .16, [(x, h + .106, z) for x, h, z in at])
    for i, w in enumerate(("hello", "here", "please", "yes", "no", "light", "water")):
        card(L, w, *at[i], yaw + 180 + (i % 3 - 1) * 5, roll=(i % 2) * 4 - 2)
    put(L, props.horn(), -3.1, y, -48.7, 120, name="Horn"); L.piece("tape_recorder", 5.45, y + .9, -51.0, 160, scale=.9, collide=False)
    glow(L, -5.4, 19.2, -48.6, 6, 1.0, "2fa8ff"); glow(L, 1.6, 19.6, -37.6, 5, .9, "2fa8ff")


def puzzle_rooms(L):
    L.puzzle("cards", 23, 33.4, 18.0, 0); put(L, props.gangway(), 23, 33.4, 18.0, solid=True, name="GangwayCards")
    L.puzzle("locks", 1.8, 17.9, -54.6, 0, lamp=False); put(L, props.gangway(), 1.8, 17.9, -54.6, solid=True, name="GangwayLocks"); L.light("caged", 1.8, 20.7, -53.3, color="ffc04a", energy=2.4, reach=6.5)
    glow(L, 1.8, 19.0, -51.6, 5, 1.3, "35d8d0")
    vx, vz, vyaw = VEIL; L.node("CisternVeil", (vx, 33.4, vz), vyaw, name="Veil"); L.node("CisternFlag", (17.5, 35.2, 26), name="InLab", size=[5, 4, 6], flag="l3_in_lab")


VEIL = (26.8, 31.9, 47.7)


def lance_camp(L):
    y = 9.9
    L.piece("workbench", -69.2, y, -6.5, -90); L.piece("crate_steel", -67.6, y, -10.4, 20); L.piece("gas_bottle", -68.3, y, -3.9, 0); L.piece("chair", -67.7, y, -5.6, 70); L.piece("boots", -64.6, y, -3.9, 30, collide=False)
    lantern(L, -69.0, y + .95, -5.7, energy=2.8, reach=9); L.piece("tape_recorder", -69.3, y + .93, -7.3, 270, scale=.9, collide=False)
    paper(L, "breath", -69.62, y + 1.5, -6.4, -90, .52, .37); paper(L, "notes_0", -69.62, y + 1.52, -7.1, -90)
    glow(L, -57.5, 8.6, -10.4, 6, 1.8, "2f8fff"); glow(L, -63.5, 11.4, -9.2, 6, 1.2, "35d0c0")
    glow(L, -35.5, 8.5, 6, 11, 1.8, "2f8fff"); glow(L, -40.8, 8.2, 2.2, 6, 1.6, "35ffc0"); glow(L, -46, 13.5, -13.5, 12, 1.9, "2f9fff"); glow(L, -46, 11.8, -21, 6, 1.8, "35ffc0"); glow(L, -49.5, 6.6, -12.7, 4.5, 2.0, "2f7fff")
    glow(L, -36, 16.0, -34, 9, 1.5, "2f9fff"); glow(L, -44, 9.2, -2, 7, 1.3, "2f9fff")


def choir(L):
    # A dark place, drawn by the light behind things
    for x, y, z, r, e, c in ((46.5, 10, -3, 11, 1.8, "2f9fff"), (31, 12.5, 11.5, 11, 1.8, "2f8fff"), (38, 4.4, 12.6, 8, 1.8, "35d8d0"), (33.5, 5.0, -4.6, 7, 1.7, "35ffc0"), (44.4, 6.2, -9, 8, 1.7, "2f8fff"),
            (42.6, 9.6, -21.5, 8, 1.7, "35d8d0"), (27.6, 8.6, -12, 7, 1.7, "2f8fff"), (29.2, 11.4, -20.5, 7, 1.5, "2f9fff"), (35.5, 9.2, -15.2, 6, 1.2, "35d8d0"), (41.5, 14, -36, 10, 2.2, "2f8fff"), (28.6, 13, -31.5, 9, 1.7, "35d8d0"),
            (52, 6.8, -11.6, 6, 1.3, "2f9fff"), (59.6, 8.0, -22.4, 7, 1.9, "35ffc0"), (32.5, 14.4, -43.5, 8, 1.6, "2f9fff"), (21.5, 17.8, -42, 8, 1.6, "35d8d0")):
        glow(L, x, y, z, r * 1.25, e * 2.6, c, fog=.08)
    # Pale light at the far end, so that whoever walks the nave is a shape from as far off as the shore
    glow(L, 47.6, 5.4, 4.6, 11, 11.0, "8fdcff", fog=.9)
    # Her listening post, under the mouth of the great pipe
    y = 3.4
    put(L, props.horn(), 45.8, y - .02, 2.2, 40, name="Horn"); L.piece("tape_recorder", 44.7, y + .53, 1.0, 280, scale=.9, collide=False); L.piece("bench", 44.7, y + .06, .9, 100); L.piece("mug", 44.8, y + .53, .2, 0, collide=False)
    lantern(L, 44.6, y + .53, 1.7, energy=1.7, reach=6.5)
    put(L, props.forks(), 58.0, 6.185, -22.1, 40, name="Forks"); L.piece("crate_wood", 60.4, 6.2, -22.0, 30); lantern(L, 60.4, 7.1, -22.0, energy=1.6, reach=6)
    for x, y, z, w in ((46.9, 5.2, -13.6, -80), (40.2, 8.2, -23.4, 20), (27.0, 6.4, -13.0, 95), (29.9, 9.6, -21.4, -70)): L.set(groves.sample_stop, x, y, z, w, ground=True)
    for x, y, z in ((43.7, 8.6, -14.6), (41.2, 10.6, -22.4), (28.2, 9.8, -13.2), (29.4, 12.0, -21.0)): glow(L, x, y, z, 7.5, 2.6, "6fd0ff", fog=.35)
    L.set(groves.bed, 48.0, 5.0, -10.4, -110, ground=True, color="35ffb0", tall=False); L.set(groves.seam, 26.2, 5.8, -9.8, 90, ground=True)
    for i, x in enumerate((32.6, 37.4, 42.2)): L.piece("pale_arch", x, 2.0, 4, 90, scale=(1.38, 1.22, 1.0), collide=False)


def terrace(L):
    y = 17.8
    put(L, props.drum(), -10.4, y + 1.55, -31.2, 200, solid=True, name="Drum", tilt=(0, 14))
    for x, z, s, a in ((-13.6, -32.4, 1.0, 40), (-7.2, -33.0, .8, 200), (-14.8, -29.9, .6, 100)): L.piece("rock_c", x, y - .06, z, a, scale=1.3 * s)
    lantern(L, -8.4, y, -29.4, energy=2.2, reach=8); px, pz = local(-7.4, -29.9, 24, .40, -.452); paper(L, "rings", px, y + .42, pz, 24, .26, .334, roll=3, curl=.004); L.piece("crate_wood", -7.4, y - .06, -29.9, 24); L.piece("jar_specimen", -7.5, y + .84, -29.9, 0, collide=False)
    glow(L, 14.6, 19.8, -31, 8, 1.8, "35ffc0"); glow(L, -16.2, 20, -25.4, 8, 1.8, "2f8fff"); glow(L, 1.2, 19.6, -35.2, 6, 1.6, "ff9a48"); glow(L, 5, 16.0, -26, 9, 1.4, "2fc0d8"); glow(L, 0, 26, -29, 13, 1.4, "2f9fff")


RIBS = [(-19.2, 18.5, -21.4), (-24.4, 19.8, -16.0), (-27.4, 21.3, -9.9), (-28.7, 22.9, -3.0), (-28.7, 24.2, 3.4), (-26.7, 25.8, 9.8), (-22.8, 27.8, 16.5), (-18.2, 29.8, 21.2)]


def ribs(L):
    """Pale arches, evenly spaced, always curved the same way."""
    for i, (x, y, z) in enumerate(RIBS):
        a, b = RIBS[max(0, i - 1)], RIBS[min(len(RIBS) - 1, i + 1)]; yaw = math.degrees(math.atan2(a[0] - b[0], a[2] - b[2]))
        L.piece("pale_arch", x, y - 1.3, z, yaw, scale=(.45, .78, .5), collide=False)
        if i % 2: glow(L, x, y + 3.1, z, 7, 1.5, "7fc8ff")
    # A stone to keep between you and a pale one, where the stair is widest
    L.piece("stalagmite", -24.4, 19.1, -17.4, 35, scale=(1.75, 3.6, 2.7))
    glow(L, -13.5, 23.4, -4.2, 7, 1.6, "2fa8ff"); glow(L, -14.4, 28.6, 7.2, 7, 1.6, "35d8d0"); glow(L, -12, 34.6, 24, 8, 1.7, "2fa8ff")


def gallery(L):
    y = 33.2
    glow(L, -9, 35.8, 17, 10, 1.7, "2f8fff"); glow(L, 9, 36.6, 15, 10, 1.7, "35d8d0"); glow(L, -3, 32.2, 22, 8, 1.6, "35ffc0"); glow(L, 14.2, 35.0, 24.6, 7, 1.6, "ff9a48")
    lantern(L, 11.2, y - .245, 26.2, energy=2.2, reach=8); L.piece("chair", 5.6, y, 14.4, 10); L.piece("mug", 6.3, y, 14.6, 0, collide=False); paper(L, "hand", 6.6, y + .012, 14.2, 20, .24, .31, pitch=90)
    # S5: the cards that face the wall
    lantern(L, 1.2, 27.0, 36.8, energy=1.6, reach=6.5)
    for i, (w, dx) in enumerate((("sleep", -1.0), ("hello", -.6), ("here", -.2), ("please", .2), ("sorry", .6), ("yes", 1.0))): card(L, w, 3 + dx, 28.0 + .05 * (i % 2), 38.0, 180 + dx * -14, roll=(i % 3 - 1) * 3)
    string(L, (-.16, 28.4, 38.0), (5.47, 28.4, 38.0), .18, [(3 + dx, 28.106 + .05 * (i % 2), 38.0) for i, dx in enumerate((-1.0, -.6, -.2, .2, .6, 1.0))]); put(L, props.bedroll(), 5.4, 27.02, 34.4, 20, name="Bedroll")
    glow(L, -4, 27.6, 28.4, 5, 1.3, "35d8d0")


def laboratory(L):
    y = 33.4
    # Two rooms made out of one cave: books facing the door, and behind them boards, lamps and everything within reach of the desk
    groves.deck(L, 17.4, y, 33.2, 2); groves.deck(L, 17.4, y, 29.2, 2); groves.deck(L, 27.4, y, 25.6)
    L.set(groves.library, 19.0, y, 28.0, 0); L.piece("vance_rug", 20.6, y + .03, 30.6, 95, collide=False)
    for x, z in ((17.2, 28.0), (23.2, 28.6), (23.2, 32.0), (16.0, 32.6)): put(L, props.pole(2.95), x, y, z, x * 40, name="Pole")
    P = [(17.2, y + 2.85, 28.0), (23.2, y + 2.85, 28.6), (23.2, y + 2.85, 32.0), (16.0, y + 2.85, 32.6)]
    for a, b in ((P[0], P[1]), (P[1], P[2]), (P[2], P[3]), (P[3], P[0]), (P[1], (27.6, y + 2.7, 26.6))): groves.festoon(L, a, b)
    for x, z, top, up in ((18.6, 31.2, 39.33, 2.5), (21.4, 29.2, 40.21, 2.7), (22.4, 31.0, 39.22, 2.4), (25.0, 27.2, 39.5, 2.6), (16.4, 27.0, 39.12, 2.4), (20.0, 25.2, 39.61, 2.8)): groves.hanging(L, x, top, z, y + up)
    L.piece("jars_shelf", 21.6, y + 1.6, 34.2, 0, collide=False); L.piece("jars_shelf", 19.3, y + 1.75, 33.95, 0, collide=False); glow(L, 20.6, y + 1.7, 33.7, 2.6, .5, "35d8ff")
    for w, x, h, z, a in (("hand", 18.17, 1.3, 27.815, 0), ("pale", 19.86, 1.62, 27.82, 0)): paper(L, w, x, y + h, z, a, .26, .34, roll=3, curl=.006)
    groves.bunting(L, (14.4, 36.1, 27.4), (23.6, 36.5, 33.6), ("hand", "rings", "breath", "pale", "chart", "hand", "rings")); groves.bunting(L, (20.6, 36.6, 22.6), (28.4, 36.2, 28.8), ("pale", "breath", "rings", "hand", "chart"))
    for x, z, h, w in ((14.4, 27.4, 0, 70), (28.4, 28.8, 0, 100)): put(L, props.pole(2.8), x, y, z, w, name="Pole")
    L.set(groves.library, 14.9, y, 30.0, 95); L.piece("tarp_hanging", 24.9, y + 2.1, 26.2, 75, collide=False)
    L.piece("growth_medium", 27.0, y - .55, 34.7, 40, scale=.8, collide=False)
    L.piece("vance_desk", 16.6, y, 31.6, 35); L.piece("chair", 17.3, y, 30.6, 40)
    dx, dz = local(16.6, 31.6, 35, .42, -.1); L.light("fill", dx, y + 1.15, dz, energy=2.8, reach=9, color="ffb066", fog=.12, shadow=False)
    # Her chart of drift, on its frame, and round it the drawings
    bx, bz, ba = 19.6, 22.9, 188
    put(L, props.board(2.1, 1.45), bx, y, bz, ba, solid=True, name="Board")
    px, pz = local(bx, bz, ba, .0, -.024); L.piece("drift_chart", px, y + 1.92, pz, ba, collide=False)
    lantern(L, 21.3, y - .13, 23.7, energy=2.4, reach=8, shadow=False)
    bx, bz, ba = 25.5, 23.2, 164
    put(L, props.board(1.7, 1.2), bx, y, bz, ba, solid=True, name="Board")
    for w, ax, ay, ww, hh, r in (("hand", -.55, 1.45, .42, .54, 2), ("pale", 0, 1.38, .42, .54, -2), ("rings", .55, 1.44, .42, .54, 3)): px, pz = local(bx, bz, ba, ax, -.015); paper(L, w, px, y + ay, pz, ba, ww, hh, roll=r)
    # What came back at the two listening posts, for whoever walked past them, and three of her words on a string above
    cx, cz = local(bx, bz, ba, .30, -.62); L.piece("crate_wood", cx, y - .08, cz, ba + 4); top = y + .82
    tx, tz = local(bx, bz, ba, .30, -.60); L.piece("tape_recorder", tx, top, tz, ba, scale=.9, collide=False)
    for w, dx, where in (("hello", .62, "Station Nine"), ("here", -.04, "the Workings")):
        qx, qz = local(bx, bz, ba, dx, -.34); paper(L, "copy_" + w, qx, top + .1, qz, ba, .30, .20, pitch=-14)
        L.node("CisternCopy", (qx, top + .12, qz), ba, name="Copy" + w.capitalize(), word=w, verb="Play the reel from " + where, extra_reach=.4)
    a, b = (*local(bx, bz, ba, .95, -.02), ), (*local(bx, bz, ba, -.95, -.02), ); words = [(*local(bx, bz, ba, dx, -.02), dx) for dx in (.55, 0, -.55)]
    string(L, (a[0], y + 2.33, a[1]), (b[0], y + 2.33, b[1]), .04, [(qx, y + 2.286, qz) for qx, qz, _ in words])
    for s in (-1, 1):       # sticks on the posts of the board, for the string
        (x0, z0), (x1, z1) = local(bx, bz, ba, s * .8, .01), local(bx, bz, ba, s * .952, -.02); m = Mesh(); m.rod("wood", (x0, y + 1.7, z0), (x1, y + 2.36, z1), .011, 7); put(L, m, 0, 0, 0, name="Stick")
    for w, dx, r in (("please", .55, 2), ("hello", 0, -2), ("here", -.55, 3)): qx, qz = local(bx, bz, ba, dx, -.02); card(L, w, qx, y + 2.18, qz, ba, roll=r)
    # Her bed
    L.piece("vance_cot", 26.9, y, 25.6, 62); L.piece("vance_rug", 25.4, y + .03, 26.8, 150, collide=False); L.piece("crate_wood", 28.0, y - .1, 27.0, 15); lantern(L, 28.0, y + .8, 27.0, energy=1.8, reach=7, shadow=False); L.piece("photo_frame", 27.8, y + .8, 27.15, 110, collide=False); L.piece("boots", 25.6, y, 25.4, 120, collide=False)
    # Things she grew, and what she looked at them with
    L.piece("table_long", 21.6, y, 33.3, 4); L.piece("plant_pots", 19.2, y + .02, 33.5, 0); L.light("fill", 19.2, y + .95, 33.7, energy=1.6, reach=4.5, color="fff0c8", shadow=False)
    L.piece("microscope", 20.9, y + .77, 33.2, 170, collide=False); L.piece("sketchbook", 21.45, y + .77, 33.2, 186, collide=False); L.piece("flashcards", 22.15, y + .77, 33.25, 176, collide=False)
    for i, (n, x, z) in enumerate((("jar_glow", 20.55, 33.42), ("jar_specimen", 20.7, 33.55), ("jar_glow", 21.2, 33.56), ("jar_specimen", 21.75, 33.55))): L.piece(n, x, y + .77, z, i * 60, collide=False)
    glow(L, 20.9, y + 1.1, 33.4, 2.6, .6, "35d8ff")
    L.piece("fork_box", 22.62, y + .77, 33.45, 200, collide=False)
    lantern(L, 22.7, y + .77, 33.08, energy=1.9, reach=7, shadow=False); lantern(L, 21.0, 36.2, 28.2, energy=2.2, reach=11, cord=3.51)
    L.piece("shelf", 27.6, y, 28.2, 98); put(L, props.board(1.1, .75), 24.1, y, 33.5, 48, solid=True, name="Board"); px, pz = local(24.1, 33.5, 48, 0, -.03); L.piece("pressed_plants", px, y + 1.42, pz, 48, collide=False)
    L.set(groves.listening, 23.7, y, 31.9, -90)
    # Boards in from the gallery, and what a year of living in one room adds to it
    L.carve_box((15.3, y - .32, 25.2), (23.3, y + .04, 26.6))
    for x in (17.3, 21.3): L.piece("jetty_deck", x, y + .03, 25.9, 90, scale=(.36, 1, 1))
    L.set(groves.doorway, 17.0, y, 23.2, 180, ground=True); L.set(groves.two_cups, 20.7, y + .03, 30.6, 8); L.set(groves.combed, 24.4, y, 25.8, 75)
    put(L, props.canopy(2.9, 2.3, 2.2), 26.5, y, 25.5, 62, name="Canopy")
    # Vance, at the wall. She sits with her back to the opening: hand and hair first, her face only from the far side.
    hx, hz = local(HER[0], HER[2], HER_YAW, .335, -.2); vx, vz = local(HER[0], HER[2], HER_YAW, .665, -.365)
    L.node("CisternVance", (vx, y - .06, min(vz, hz + .03)), 0, name="Vance")       # the rock bulges: as far out as its face, so that her palm lies on it
    L.node("CisternHandlight", (hx, y + 1.0, hz), HER_YAW, name="HandLight", size=2.2)
    # One low lamp before her and on the room's side, so that half her face is warm and half is the wall's
    lantern(L, 30.95, y, 32.75, energy=2.3, reach=4.6, shadow=True)
    L.light("bio", 29.7, y + 1.5, 33.55, reach=2.8, energy=1.5, color="6fd8ff", fog=.05)
    put(L, props.bedroll(), 29.0, y - .03, 33.2, 82, name="Bedroll"); L.piece("mug", 30.62, y, 33.0, 40, collide=False); L.piece("sketchbook", 30.35, y, 32.85, 200, collide=False); L.piece("book", 29.7, y, 32.75, 30, collide=False)
    cords, rim = collar.grow(L, WALL, WALL_YAW); L.mesh(cords, solid=False, name="WallRim", far=40.0)
    L.node("CisternMembrane", (*WALL,), WALL_YAW, name="Wall", rim=rim)


HER, HER_YAW = (30.6, 33.4, 33.62), 180
WALL, WALL_YAW = (27.9, 35.1, 35.4), 205


def passage(L):
    glow(L, 1.6, 28.6, 33.4, 7, 1.8, "3fa8d8"); glow(L, -4.6, 27.6, 28.0, 6, 1.4, "35d8d0"); glow(L, 28.6, 33.8, 46.5, 6, 1.4, "ff8a60"); glow(L, 17.4, 28.2, 63.0, 6, 1.3, "6fb8ff")
    for x, y, z, r, e in ((28.8, 34.4, 38.2, 8, 1.6), (30, 33, 45, 9, 1.5), (26, 31, 53, 9, 1.4), (19.5, 29.2, 60, 9, 1.2), (14.6, 26.8, 68, 9, 1.0), (9.8, 25.6, 78, 9, .8)):
        L.light("blood", x, y, z, reach=r, energy=e, color="ff8a50")
    # The lake: a luminous cavern round one dark thing. Pale mist at both sides and along the water, threads over the
    # shore, and nothing at all where the far wall is.
    for x, y, z, r, e, c, f in ((-36, 26.5, 99, 15, 8.0, "4f9fff", .5), (36, 26.5, 99, 15, 8.0, "4f9fff", .5), (-31, 27.5, 113, 22, 15.0, "7fd0ff", .5), (31, 27.5, 113, 22, 15.0, "6fe0e8", .5),
            (-24, 27, 101, 15, 7.0, "5fb8ff", .5), (24, 27, 102, 15, 7.0, "5fd8e0", .5), (-15.5, 26.5, 94.5, 10, 5.0, "7fd0ff", .3), (17, 26.5, 97, 10, 5.0, "6fe8d8", .3), (0, 45, 97, 30, 22.0, "3f9fe0", .1), (-22, 29, 87, 12, 4.0, "4fb0ff", .15), (25, 29, 84, 12, 3.0, "4fd8d0", .15)):
        glow(L, x, y, z, r, e, c, fog=f)
    for x, z, e, c in ((-6, 92, 110, "7fc4ff"), (21, 99, 70, "6fe0d8"), (2, 86, 80, "7fc4ff"), (-20, 95, 80, "7fc4ff"), (27, 95, 70, "6fe0d8")): L.light("shaft", x, 38, z, energy=e, reach=22, angle=42, color=c, fog=.10, priority=2)
    L.light("blood", 9.5, 26.8, 81.5, reach=15, energy=6.0, color="ff8a50")
    # The furthest she came: a crate, a lamp, somewhere to sit and look at it
    L.piece("crate_wood", 3.4, 23.2, 85.2, 25); lantern(L, 3.4, 24.1, 85.2, energy=4.2, reach=13, shadow=True); L.piece("chair", 4.7, 23.2, 85.9, 175); L.piece("mug", 3.1, 24.1, 85.0, 0, collide=False)
    lantern(L, -21.6, 25.27, 88.6, lit=False); L.effect("fog", 0, 23.4, 108, size=(66, 1.2, 26), amount=.3); L.effect("spores", 0, 30, 98, size=(50, 12, 24), amount=1.0)
    # Loose caps adrift on the black water, so that it reads as water, and as far across
    for i, (x, z, r) in enumerate(((-22, 99.5, 1.5), (-17.5, 103, .9), (-12.5, 100.5, .55), (-26, 106, 1.1), (-8, 106.5, .7), (13, 102, 1.2), (18.5, 105.5, .8), (23, 100.5, 1.5), (9, 108, .5), (27, 107, 1.0), (15.5, 110, .6), (-15, 111, .6))):
        L.node("CisternRaft", (x, 22.7, z), name=f"Pad{i}", radius=r, tint=(i * .37) % 1, tidal=False)
    L.node("CisternEye", (0, 37, 143), name="Eye")
