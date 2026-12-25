"""Groups of growth, wrack and Vance's belongings for the bare edges of the Cisterns. Each is a function of a Spot (tools/world/sets.py),
its back against +Z, let down on to the rock by itself."""
import math

import numpy as np

import camps
import props

BLUE, TEAL, GREEN, CORAL = "2f9fff", "35d8d0", "35ffb0", "ff9070"


def bed(s, color=TEAL, energy=1.5, tall=True):
    """Fronds round a wet stone. 4 m across; the accent of warm colour in a blue place."""
    s.piece("rock_c", 0, .5, s.rng.uniform(0, 360), loose=1, scale=1.2)
    if tall:
        s.piece("frond_tall", -.7, .5, 170, loose=1, collide=False, scale=s.rng.uniform(.8, 1.1))
    s.piece("frond_glow", .95, .1, 40, loose=1, collide=False, scale=s.rng.uniform(.8, 1.15)); s.piece("frond_glow", -1.3, -.5, 150, loose=1, collide=False, scale=s.rng.uniform(.5, .8))
    s.piece("fungus_tall", .4, .9, 0, loose=1, collide=False); s.piece("fungus", .2, -.7, 90, loose=1, collide=False); s.piece("fungus", 1.7, .7, 200, loose=1, collide=False, scale=.8)
    s.piece("shell_cluster", -.5, -1.1, 30, loose=1, collide=False); s.piece("shell_cluster", 1.5, -.8, 130, loose=1, collide=False, scale=.8)
    s.piece("pebbles", 0, -1.3, 0, loose=1, collide=False); s.piece("pebbles", -1.8, .2, 0, loose=1, collide=False)
    camps.glow(s.L, *s.to(0, -.4, 1.1), 5.5, energy, color)


def shells(s, color=BLUE):
    """What the tide sorts into a corner. 4 m."""
    s.piece("shell_cluster_large", 0, .3, 20, loose=1, scale=1.25); s.piece("shell_cluster_large", -1.6, .5, 160, loose=1, scale=.8); s.piece("stalagmite", 1.2, .8, 0, loose=1, scale=1.5); s.piece("stalagmite", 1.7, .5, 90, loose=1, scale=.8)
    for x, z, k in ((-.9, -.7, 1), (.8, -.6, 1.2), (1.6, -.3, .7), (-2.2, -.3, .8)):
        s.piece("shell_cluster", x, z, s.rng.uniform(0, 360), loose=1, scale=k, collide=False)
    s.piece("pebbles", .2, -1.2, 0, loose=1, collide=False); s.piece("pebbles", -1.4, -1.1, 70, loose=1, collide=False); s.piece("frond_glow", -.5, 1.0, 0, loose=1, scale=.7, collide=False)
    camps.glow(s.L, *s.to(0, -.3, .9), 4.5, 1.2, color)


def wrack(s):
    """Thirty years of the works, washed down and left along one line. 5 m."""
    s.piece("crate_wood_broken", -1.3, .3, 25, loose=1); s.piece("pallet", .5, .4, 70, loose=1, tilt=(0, 12)); s.piece("barrel_teal", 1.7, .5, 0, loose=1); s.piece("cable_reel", -2.6, .5, 60, loose=1)
    s.piece("helmet", -.2, -.5, 200, loose=1); s.piece("boots", .9, -.6, 100, loose=1); s.piece("tin", -.6, -.9, 0, loose=1); s.piece("bottle", .3, -.8, 0, loose=1); s.piece("tin", 1.5, -.5, 0, loose=1); s.piece("debris", .4, -.3, 0, loose=1, collide=False)
    s.piece("shell_cluster", -1.9, -.6, 0, loose=1, collide=False); s.piece("shell_cluster", 2.3, -.3, 90, loose=1, collide=False, scale=.8); s.piece("pebbles", -.6, .8, 0, loose=1, collide=False)


def seam(s):
    """Amber breaking out at the foot of a wall. 3 m."""
    s.piece("rock_a", -.8, .5, 30, loose=1, scale=1.5); s.piece("amber_cluster", .1, .3, 20, loose=1, scale=1.1, collide=False); s.piece("amber_cluster", 1.1, .5, 200, loose=1, scale=.6, collide=False)
    for x, z in ((-.5, -.5), (.7, -.6), (1.5, -.1)): s.piece("amber_lump", x, z, s.rng.uniform(0, 360), loose=1, collide=False)
    s.piece("rock_b", .4, -.9, 0, loose=1); s.piece("pebbles", -.2, -.6, 0, loose=1, collide=False)
    camps.glow(s.L, *s.to(.2, -.4, .8), 4.5, 1.1, "ff9a3c")


def sample_stop(s, lit=True):
    """One of Vance's stops: a post with a flag of tape, a lamp in a jar, what she had not carried home. She left them all the way up."""
    s.piece("survey_post", 0, .2, 15, tilt=(3, -4)); s.piece("crate_wood_small", .75, .2, 20)
    s.piece("jar_glow" if lit else "jar_specimen", -.35, -.1, 0); s.piece("jar_specimen", -.55, .1, 60); s.piece("papers", .2, -.6, 40); s.piece("mug", .35, -.15, 0); s.piece("pebbles", -.2, -.8, 0, collide=False)
    if lit:
        camps.glow(s.L, *s.to(-.35, -.2, .5), 4.5, 1.1, "ffb066")


def cage_load(s):
    """What Lift Nine was carrying. 5 m."""
    s.piece("crate_stack", -1.7, .3, 12); s.piece("crate_wood_broken", .1, -.2, 50, loose=1); s.piece("sandbags", 1.7, .4, -10); s.piece("pallet", .8, -1.1, 30, tilt=(0, 6)); s.piece("ammo_box", -.7, -1.0, 70, loose=1); s.piece("cable_bundle", 1.6, -.8, 0, loose=1)
    for n, x, z in (("tin", .5, -.7), ("tin", .8, -.4), ("tin", -.2, -1.2), ("papers", -.5, -.5), ("papers", 1.2, -1.7), ("bottle", -1.2, -.8), ("helmet", 2.3, -.4)): s.piece(n, x, z, s.rng.uniform(0, 360), loose=1)


def lost_party(s):
    """Halden's own surveyors got as far as the loft, once. 5 m. Nobody packed."""
    s.on("crate_steel", 0, 0, 10, ("papers", -.2, 0, 15), ("mug", .35, .1), ("tin", .45, -.15), ("radio", -.5, .1, 170))
    s.piece("chair_fallen", .3, -1.2, 40); s.piece("crate_wood_small", -1.2, -.4, 30, loose=1); s.piece("survey_post", 1.7, -.9, 40, tilt=(4, 24)); s.piece("lamp_flood", 1.6, .6, 40, collide=False); s.piece("helmet", -.6, -1.2, 200, loose=1); s.piece("helmet", -.9, .8, 20, loose=1)
    s.piece("cable_bundle", -1.8, .4, 0, loose=1); s.piece("toolbox", 1.0, .5, 70); s.piece("boots", -1.7, -1.3, 30, loose=1); s.piece("fungus", .9, -.2, 0, collide=False); s.piece("frond_glow", -2.2, .9, 0, scale=.7, collide=False)
    s.light("spot", 1.5, .5, 1.8, 55, -40, energy=4, reach=8, angle=48, shadow="off", color="ffd8a0")


def library(s):
    """Months of notes, in the order she thought of them. 3 m, against a wall."""
    s.piece("shelf", 0, .1, 0, loose=0)
    # The boards lie at 1.06, 1.56 and 2.10; these places on them are free of what the shelf itself carries
    free = [(-.42, 1.06), (-.2, 1.06), (.02, 1.06), (.24, 1.06), (.35, 1.565), (-.22, 2.10), (0, 2.10), (.58, 2.10), (.80, 2.10)]
    for i in range(15):
        name, turn = s.pick("book", "book", "book", "jar_specimen", "papers"), s.rng.uniform(-30, 30)
        if i < len(free): s.piece(name, free[i][0], 0, turn, y=free[i][1], scale=.45 if name == "papers" else 1.0, collide=False)
    s.on("crate_wood", 1.5, 0, 12, ("book", -.2, 0), ("book", -.18, .02, 40), ("jar_glow", .2, .1)); s.on("crate_wood_small", -1.45, -.1, -10, ("book", 0, 0), ("mug", .15, .1))
    s.piece("book", .5, -.6, 70, loose=1); s.piece("book", .9, -.75, 10, loose=1); s.piece("papers", -.3, -.8, 0, loose=1); s.piece("papers", .2, -1.0, 80, loose=1)
    camps.glow(s.L, *s.to(1.5, -.3, 1.2), 5, 1.3, "ffb066")


def doorway(s):
    """Where she took her boots off before she came in. 3 m."""
    s.piece("survey_post", -1.1, .1, 10); hx, hy, hz = s.L.pieces[-1]["pos"]; s.rng.uniform(-1, 1, 3); s.L.piece("helmet", hx, hy + 1.125, hz, s.yaw + 30, collide=False); s.on("crate_wood", .1, .2, 6, ("jar_glow", -.3, .1), ("book", .1, 0), ("tin", .35, .15)); s.piece("crate_wood_small", 1.05, .15, -20, loose=.6)
    s.piece("boots", -.55, -.55, 185); s.piece("boots", -.1, -.6, 172); s.piece("cable_bundle", 1.3, -.6, 40, loose=1, collide=False); s.piece("toolbox", -1.7, -.2, 70); s.piece("bottle", .75, -.35); s.piece("papers", .5, -.8, 60, loose=1); s.piece("frond_glow", 1.8, .4, 0, loose=1, scale=.6, collide=False)
    camps.glow(s.L, *s.to(-.2, 0, 1.2), 4, .9, "ffb066")


def two_cups(s):
    """A table laid for two. One cup has been drunk from, every day; the other chair faces the rock."""
    s.on("table_mess", 0, 0, 0, ("mug", -.6, -.35, 0), ("mug", .6, .35, 0), ("sketchbook", -.25, -.3, 10), ("jar_glow", 0, .05), ("tin", .2, .3), ("jar_specimen", .15, -.1), ("book", -.7, .25), ("book", -.68, .27, 30), ("papers", .45, -.25, 20), top=.757)
    s.piece("chair", -.55, -1.05, 175, loose=.6); s.piece("chair", .55, 1.05, 0, loose=0); s.piece("papers", -1.2, -.6, 50, loose=1); s.piece("book", 1.25, -.3, 15, loose=1)
    camps.lantern(s.L, *s.to(-.1, .32, .762), energy=2.0, reach=5.5, shadow=False)


def drawing_seat(s):
    """Where she sat to draw the water. 2.5 m; she looked towards -Z."""
    s.piece("chair", 0, .5, 180, loose=.5); s.on("crate_wood_small", .75, .35, 15, ("jar_glow", -.1, .05), ("mug", .14, -.08)); s.piece("sketchbook", -.1, -.35, 170, loose=.6); s.piece("papers", -.8, -.1, 30, loose=1); s.piece("papers", .55, -.55, 100, loose=1); s.piece("survey_post", -1.1, .6, 0, tilt=(3, 5)); s.piece("bottle", 1.05, .7); s.piece("shell_cluster", -1.0, -.7, 0, loose=1, collide=False); s.piece("shell_cluster", 1.3, -.4, 80, loose=1, collide=False, scale=.7); s.piece("book", .3, -.8, 40, loose=1)
    camps.glow(s.L, *s.to(.7, -.1, 1.0), 4.5, 1.2, "ffb066")


def combed(s):
    """Threads she has drawn out and hung up to look at, longest first, each with its note. 2.2 m."""
    a, b = s.to(-1.15, 0, 2.35), s.to(1.15, 0, 2.35); camps.string(s.L, a, b, .05, [s.to(-.73 + i * .34, 0, 2.185) for i in (1, 3, 5)], "RailCords")
    for x in (-1.15, 1.15): camps.put(s.L, props.pole(2.42), *s.to(x, 0), x * 50, name="Pole")
    for i in range(6):
        x = -.85 + i * .34; s.L.piece("thread_single", *s.to(x, 0, 2.32), s.yaw + i * 50, .62 - i * .06, collide=False)
        if i % 2: camps.paper(s.L, ("pale", "breath", "rings")[i // 2], *s.to(x + .12, -.004, 2.05), s.yaw, .2, .27, roll=2 * i - 5)
    s.on("bench", 0, .12, 0, ("jar_specimen", -.8, 0), ("jar_glow", -.5, 0), ("jar_specimen", -.2, 0), ("papers", .2, 0, 10), ("jar_specimen", .55, 0), ("mug", .85, 0), y=-.065, tilt=(0, -2.4)); s.piece("crate_wood_small", 1.5, .1, 25)
    camps.glow(s.L, *s.to(0, -.4, 1.5), 3.6, .9, "35d8ff")


def listening(s):
    """Her ear on the rock: the horn, the reels, a seat, and a tin for the stubs of pencils."""
    s.on("crate_wood", 0, 0, 0, ("tape_recorder", -.1, .05, 0), ("mug", .42, -.2)); camps.put(s.L, props.horn(), *s.to(-.95, .1), s.yaw - 150, name="Horn")
    s.piece("crate_wood_small", -.1, -.95, 12); s.piece("cable_bundle", -.8, -.1, 30, loose=1, collide=False); s.piece("papers", -.55, -.75, 0, loose=1); s.piece("papers", .5, -.7, 70, loose=1); s.piece("tin", .3, -.55); s.piece("book", -.4, -1.4, 40, loose=1); s.piece("crate_wood_small", 1.0, .3, 40)


def festoon(L, a, b, warm=1.3):
    """A string of small lamps between two points, and the light they give."""
    run = math.dist((a[0], a[2]), (b[0], b[2])); yaw = -math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
    L.piece("string_lights", *a, yaw, scale=(run / 4.0, 1, 1), collide=False)
    L.light("fill", (a[0] + b[0]) / 2, a[1] - .6, (a[2] + b[2]) / 2, energy=warm, reach=5.5, color="ffc27a", fog=.05, shadow=False)


def hanging(L, x, top, z, y, scale=.42):
    """Something she grew, in a pot at height y on a cord from the roof at `top`."""
    camps.put(L, props.line((x, top, z), (x + .01, y + .2, z), 0), 0, 0, 0, name="PotCords"); camps.put(L, props.pot(.13), x, y, z, 0, name="Pot")
    L.piece("frond_glow" if (x * 7) % 2 < 1.3 else "frond_tall", x, y + .18, z, (x * 97) % 360, scale=scale, collide=False)


def deck(L, x, y, z, bays=1, along="x"):
    """Boards let into the floor, 4 m to a bay: she lived on these."""
    for i in range(bays):
        cx, cz = (x + 4 * i, z) if along == "x" else (x, z + 4 * i)
        L.carve_box((cx - 2, y - .32, cz - 2), (cx + 2, y + .04, cz + 2)); L.piece("jetty_deck", cx, y + .03, cz, 0 if along == "x" else 90)


def bunting(L, a, b, pics, sag=.35):
    """Her drawings on a string across a room."""
    yaw = -math.degrees(math.atan2(b[2] - a[2], b[0] - a[0]))
    at = [[a[k] + (b[k] - a[k]) * t - (sag * 4 * t * (1 - t) + .2 if k == 1 else 0) for k in range(3)] for t in ((i + .7) / (len(pics) + .4) for i in range(len(pics)))]
    camps.string(L, a, b, sag, [(x, y + .17, z) for x, y, z in at], "BuntingCords")
    for i, w in enumerate(pics):
        camps.paper(L, w, *at[i], yaw + 180 * ((i + 1) % 2) + (i % 3 - 1) * 6, .26, .34, roll=(i % 2) * 5 - 2)


PLACES = [
    # The lift wreck and the dip
    (cage_load, -8.6, 5.0, 64.2, -115), (bed, -19.6, 5.0, 56.4, 125, dict(color=BLUE)), (wrack, -11.4, 5.0, 66.6, 185), (shells, -8.0, 5.0, 56.4, -120, dict(color=TEAL)), (sample_stop, -16.2, 5.0, 53.6, 100),
    (bed, -10.9, -1.2, 32.4, 100, dict(tall=False, color=TEAL)), (shells, -2.2, -1.2, 37.4, -130),
    # The shore of the lower pool, all round it
    (wrack, 20.6, 2.0, 11.0, -115), (bed, -20.6, 2.0, 11.4, 120, dict(color=TEAL)), (seam, 21.4, 2.0, -2.4, -85), (bed, 17.6, 2.0, -14.4, -50, dict(color=GREEN)), (shells, -17.8, 2.0, -13.8, 55), (wrack, -21.6, 2.0, -4.6, 85), (bed, 11.2, 2.0, 19.6, 205, dict(color=BLUE, tall=False)), (shells, -11.4, 2.0, 19.4, 150), (sample_stop, 18.9, 2.0, 7.4, -60), (sample_stop, -19.0, 2.0, 6.4, 70),
    # The middle terrace
    (bed, -5.4, 17.8, -36.8, 10, dict(color=TEAL, tall=False)), (bed, 10.6, 17.8, -35.6, -15, dict(color=BLUE)), (seam, 17.6, 17.8, -23.6, -90), (bed, -14.6, 17.8, -18.6, 130, dict(color=BLUE)), (shells, 14.0, 17.8, -18.4, -130), (shells, -6.4, 17.8, -24.6, 90, dict(color=TEAL)), (sample_stop, 3.4, 17.8, -35.4, -20), (sample_stop, -13.4, 17.8, -25.8, 80),
    # The choir and its loft
    (bed, 47.0, 3.4, 8.6, -130, dict(color=BLUE)), (bed, 31.0, 3.4, 9.8, 140, dict(color=GREEN)), (seam, 47.4, 3.4, -1.6, -75), (shells, 38.4, 3.4, 12.0, 180, dict(color=TEAL)), (bed, 36.6, 3.4, -4.4, 0, dict(color=TEAL, tall=False)),
    (lost_party, 40.6, 11.0, -34.4, -35), (bed, 27.6, 11.0, -33.4, 60, dict(color=TEAL)), (shells, 29.4, 11.0, -26.2, 130), (seam, 41.8, 11.0, -27.4, -110), (sample_stop, 35.0, 11.0, -36.4, 0),
    # The rib stair and the gallery
    (seam, -29.9, 21.6, -11.4, 80), (bed, -31.0, 24.2, 5.0, 90, dict(tall=False)), (sample_stop, -25.6, 26.6, 12.0, 60),
    (bed, -14.0, 33.2, 17.0, 90, dict(color=BLUE)), (bed, 12.4, 33.2, 15.6, -120, dict(color=TEAL)), (shells, -5.4, 33.2, 30.4, 10), (bed, 4.4, 33.2, 30.6, 5, dict(color=GREEN)), (sample_stop, 13.4, 33.2, 20.6, -90),
    (drawing_seat, 6.6, 33.2, 23.6, 95), (drawing_seat, -9.4, 17.8, -28.6, 60), (shells, 8.6, 33.2, 16.6, 200, dict(color=BLUE)),
    # The way down to the lake, and the ends of the shore
    (seam, 30.9, 32.3, 42.0, -90), (bed, 17.4, 26.0, 63.4, -60, dict(tall=False, color=CORAL)), (bed, -25.0, 23.2, 90.0, 60, dict(color=BLUE)), (bed, 24.6, 23.2, 91.0, -60, dict(color=TEAL)), (shells, -17.6, 23.2, 83.6, 20), (shells, 18.8, 23.2, 83.8, -20),
]


def everywhere(L):
    for build, x, y, z, yaw, *more in PLACES:
        L.set(build, x, y, z, yaw, ground=True, **(more[0] if more else {}))
    # Some sets hang over a beach or a ledge: what has no floor under it goes
    L.pieces[:] = [p for p in L.pieces if not p.get("drop") or (L.sample(tuple(np.add(p["pos"], (-.05, -.8, -.05))), (2, 10, 2), .1)[0] > 0).any()]
    for x, y, z, w, k in ((1.6, 1.0, 12.8, 5, .95), (11.4, 6.4, -18.4, 25, .8), (-18.4, 22.9, -20.6, -35, 1.1), (12.6, 36.6, 23.6, 80, 1.2), (-2.6, 30.2, 30.6, 20, .8)):
        # Its root belongs in the roof
        col = L.sample((x - .1, y - .5, z - .1), (2, 60, 2), .2)[0][0, :, 0]; hit = np.nonzero((col[:-1] < 0) & (col[1:] >= 0))[0]
        if len(hit): L.piece("thread_curtain", x, y - .5 + .2 * float(hit[0]) + .25, z, w, scale=(k, k * 1.25, k), collide=False)
    # Where feet have gone
    for p in (((-14, 5, 61), (-13, 5, 57), (-14, 5, 54)), ((-15, 17.8, -28), (-9, 17.8, -28.6), (-3, 17.8, -33.6), (1, 17.8, -36)), ((14.5, 17.8, -32), (9, 17.8, -33.6), (1, 17.8, -36)), ((2, 17.9, -40), (2.4, 17.9, -43.6), (1.4, 17.9, -48.0)), ((-15.5, 17.8, -24), (-13, 17.8, -27)),
            ((31, 3.4, 5), (37, 3.4, 4), (40, 3.4, -4)), ((36, 11, -27), (35, 11, -31), (37, 11, -36)), ((-11.6, 33.2, 28.8), (-6, 33.2, 28), (2, 33.2, 28.6), (12, 33.2, 23.5)), ((16, 33.4, 25.5), (21.6, 33.4, 26.2), (25.2, 33.4, 29.4), (26.8, 33.4, 31.9)), ((22.6, 33.4, 28), (23, 33.4, 24), (23, 33.4, 18.2)), ((1.4, 17.9, -48), (1.8, 17.9, -51), (1.8, 17.9, -54)), ((8, 23.2, 84), (4, 23.2, 89), (0, 23.2, 94))):
        L.path(*p, width=1.7)
    # Swept ground: round her stove and boat, and all the way to where she sits
    L.path((-2.0, 17.9, -43.4), (5.6, 17.9, -43.8), width=3.6); L.path((26.8, 33.4, 31.9), (28.7, 33.4, 31.7), (30.6, 33.4, 32.0), (31.4, 33.4, 32.9), width=2.8)
