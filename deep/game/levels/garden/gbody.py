"""The carved shape of the Garden, and the colours of its places. Plan and reasoning: deep/docs/levels/garden.md.

North is -Z and the whole way runs north: the tear, the edge, the meadow, the great hollow, the rope, the thin wall.
"""
import math
from pathlib import Path

EDGE, MEADOW, HOLLOW, ROPE, LAST = (0, 0, -13), (0, -6, -74), (0, -24, -176), (-6, -4, -246), (2, -5, -288)
LIP = -4.0                      # height of the two shelves of the hollow, and of the strider's back
WATER = -6.28                   # surface of the stream; the bed is 0.6 m lower
LAKE = -24.25                   # surface of the lake at the bottom of the hollow
STREAM = [(-23, -88), (-17, -80), (-9, -76), (-1, -68), (8, -67), (17, -71), (24, -78)]
WALK = [(0, -138.4), (0, -144.5), (-6, -150), (-13, -159), (-11, -171), (0, -178), (13, -181), (17.5, -191), (9, -201), (0, -206), (0, -213.6)]      # the strider's way over the hollow, x and z
DUET = (-36.4, -6.0, -74.0)
GATE = (0.0, -3.4, -104.0)
PAPER = (2.0, -2.4, -307.0)     # middle of the thin wall
CORAL, GOLD, SEA, VIOLET, ROSE, SKY = "ff8f74", "ffc866", "4fe6bc", "a184ff", "ff86b4", "6fc4ff"

# Colour by place: middle, reach, colour. Walls, plants and lamps all read this, so a glade is of one mind and its edges mix.
GLADES = [
    ((0, 2, 2), 9, CORAL), ((7, 3, -14), 11, GOLD), ((-10, 3, -16), 10, VIOLET), ((0, 4, -30), 9, SEA),
    ((-20, -2, -62), 16, SEA), ((8, 0, -78), 18, GOLD), ((27, 2, -76), 13, ROSE), ((-20, 0, -92), 14, SKY), ((4, 2, -98), 13, VIOLET), ((-2, 12, -54), 14, ROSE),
    ((0, -4, -122), 14, SEA), ((-24, 0, -160), 24, VIOLET), ((24, -4, -166), 22, SEA), ((0, -22, -178), 22, SKY), ((-20, -2, -200), 22, CORAL), ((18, 6, -204), 22, GOLD),
    ((-6, 2, -246), 16, GOLD), ((-8, 0, -284), 14, ROSE), ((14, 2, -288), 14, VIOLET), ((2, 0, -304), 12, CORAL),
]
# Where the bore laid her open: middle and reach. One is closed by each of light, water and song.
WOUNDS = dict(light=((34.0, -2.5, -60.0), 12.0), water=((35.5, -3.0, -77.0), 10.5), song=((33.5, -2.5, -93.0), 12.0))


def write_colours():
    """The same table for the shaders."""
    lin = lambda h: tuple(round((int(h[i:i + 2], 16) / 255) ** 2.2, 4) for i in (0, 2, 4))
    n = len(GLADES)
    text = "// Written by gbody.py from GLADES. Do not edit.\n"
    text += f"const int GLADES = {n};\nconst vec4 GLADE[{n}] = {{ " + ", ".join(f"vec4({x:.1f}, {y:.1f}, {z:.1f}, {r:.1f})" for (x, y, z), r, _ in GLADES) + " };\n"
    text += f"const vec3 HUE[{n}] = {{ " + ", ".join("vec3({}, {}, {})".format(*lin(c)) for *_, c in GLADES) + " };\n"
    path = Path(__file__).parent / "glades.gdshaderinc"
    if not path.exists() or path.read_text() != text:
        path.write_text(text)


def mound(L, x, z, y, r, up):
    """A soft rise in the ground: `up` metres over the floor at y, r across."""
    L.chamber((x, y - up * 0.9, z), (r, up * 1.9, r * 0.86), op=1, blend=2.4, wet=0.3)


def tear(L):
    burnt = dict(flesh=0.0, wet=0.25)
    L.tunnel([(3.0, 0.7, 24), (1.4, 0.4, 14), (0.4, 0.1, 5), (0, 0, 0)], radius=3.3, floor=1.9, stretch=1.0, blend=0.8, **burnt)


def edge(L):
    L.vault((0, 4.0, -13), (14, 9.5, 12.5), ribs=9, rib=0.8, floor=0.0)
    L.chamber((-11, 2.6, -18), (6.5, 5.4, 6), floor=0.25); L.chamber((11, 3.0, -9), (6, 5.6, 6), floor=0.2)
    for x, z, r, up in ((-6.5, -9, 3.6, 0.7), (7, -17, 4.4, 1.1), (12, -8, 3.0, 0.6)):
        mound(L, x, z, 0, r, up)
    L.duct([(0, 0, -22), (-2, 0.3, -30), (-3, 0.6, -38), (-3, 0.6, -42)], radius=2.9, ring=0.3)
    # The snails' larder, behind a curtain
    L.duct([(-15, 0.25, -17), (-20, 0.3, -15)], radius=1.5, ring=0.1); L.chamber((-24, 1.8, -14), (4.6, 3.4, 4.2), floor=0.3)


def meadow(L):
    L.vault((0, 5, -74), (35, 21, 29), ribs=13, rib=1.5, turn=0.4, floor=-6.0)
    L.chamber((-22, 0.5, -91), (10, 9, 9.5), floor=-5.7); L.chamber((21, 1.5, -94), (11, 9, 9), floor=-5.6); L.chamber((-25, -1, -57), (9, 7, 8.5), floor=-5.9)
    # The lip one arrives on, and a way down each side of it. The vault curves in here, so first room over their heads
    L.chamber((-1, 4.0, -46), (17, 6.0, 7.5), blend=2.4)
    L.tunnel([(-6, 0.6, -45.5), (-14, -2.6, -51), (-22, -5.6, -58)], radius=3.6, floor=2.0, stretch=1.1, blend=1.6)
    L.tunnel([(3, 0.6, -45.5), (17, -1.6, -51), (25, -2.0, -57), (26, -5.4, -68)], radius=3.4, floor=2.0, stretch=1.1, blend=1.6)
    L.shelf((-5.6, 0.6, -44.6), (5, 0.6, -44.6), 9.0, 3.2)
    L.shelf((-6.5, 0.6, -45.4), (-23, -5.95, -59), 5.2, 3.4)
    L.shelf((4, 0.6, -46), (17, -2.4, -51), 4.8, 3.0); L.shelf((16, -2.4, -50.6), (25, -2.4, -57), 5.0, 3.0); L.shelf((24.4, -2.4, -56), (26, -5.95, -68), 4.8, 3.4)
    # The bore came past here and took a slice of the wall with it
    L.tunnel([(31, 12, -40), (34.5, 1.5, -52), (36.0, -5.4, -64), (36.5, -5.7, -78), (34.5, -5.6, -92), (29, -4.6, -105)], radius=5.0, floor=3.0, stretch=1.0, blend=0.9, flesh=0.0, wet=0.25)
    for x, z in ((30.5, -60.5), (31.5, -76.5), (30, -92.5)):          # where it broke through to the glade: a cut one can walk up to
        L.chamber((x, -2.6, z), (5.5, 4.6, 4.6), floor=-5.7, blend=1.6, flesh=0.0, wet=0.25)
    for x, z, r, up in ((9, -82, 9, 2.0), (-10, -90, 8, 1.7), (13, -60, 6.5, 1.2), (-14, -66, 5.5, 1.1), (3, -58, 5, 0.9), (-27, -72, 4.5, 0.8), (21, -91, 7, 1.2)):
        mound(L, x, z, -6, r, up)
    # The stream: from a cleft in the north-west, a pool, and away under the wound
    L.chamber((-24, -5.4, -90), (7.6, 3.0, 6.4), floor=-6.95, blend=2.2, wet=1.0)
    L.duct([(x, WATER - 0.40, z) for x, z in STREAM], radius=2.7, floor=0.6, ring=0.0, blend=1.4, wet=1.0)
    L.chamber((26, -5.4, -80), (5.6, 2.8, 5.0), floor=-6.95, blend=2.0, wet=1.0)
    L.duct([(-30.5, 2.6, -97.0), (-28.0, 2.3, -94.0)], radius=1.6, ring=0.0, floor=0.9, wet=1.0)                # where the water comes out
    L.duct([(-29.5, -6.0, -92.5), (-34, -5.8, -96.5), (-39, -5.4, -99)], radius=2.0, ring=0.0, wet=0.9); L.chamber((-42.5, -3.6, -101), (4.8, 3.6, 4.4), floor=-5.4)     # and what it hides
    # The listening room
    x, y, z = DUET
    L.duct([(-27, -6, -74), (x + 0.8, y, z)], radius=2.3, ring=0.25); L.puzzle("duet", x, y, z, 90)
    # The way on
    L.duct([(0, -6, -98), (0, -6, -104), (1, -5.6, -112), (3, -4.6, -121), (1, LIP, -128)], radius=3.0, ring=0.4)


def hollow(L):
    L.vault((0, 4, -176), (40, 22, 49), ribs=15, rib=1.9, turn=0.2)
    L.chamber((0, -10, -176), (35, 21, 43), floor=-24.0, blend=4.0)
    for z in (-131.5, -220.5):
        L.shelf((-8, LIP, z), (8, LIP, z), 9.0, 4.2)
    for x, z, r in ((0, -162, 2.0), (6.5, -192, 2.3), (-23, -190, 2.7), (24, -160, 2.4), (-25, -168, 1.6), (22, -210, 1.8)):
        L.pillar(x, z, -24, 25, radius=r, waist=0.55, blend=3.4)
    # Shelves for the hanging gardens
    for a, b, w in (((-33, -2, -160), (-34, 0, -178), 6), ((34, -8, -170), (33, -6, -188), 6), ((33, 5, -152), (36, 6, -170), 5), ((-34, 9, -184), (-29, 8, -202), 5), ((-26, -13, -200), (-18, -13, -208), 6), ((24, -14, -148), (29, -13, -160), 6)):
        L.shelf(a, b, w, 2.6, blend=1.6)
    L.chamber((1, -23.5, -180), (15, 2.8, 18), floor=-25.6, blend=2.0, wet=1.0)
    for x, z, r, up in ((-17, -160, 6, 1.6), (16, -164, 6, 1.3), (-16, -196, 6, 1.7), (15, -200, 6, 1.4), (-2, -152, 5, 0.9)):
        mound(L, x, z, -24, r, up)
    # For whoever goes over the edge: a long warm way up again
    L.duct([(-12, -24, -156), (-23, -23, -150), (-34, -20, -145), (-41, -16.5, -135), (-36, -12.8, -123), (-24, -9, -117), (-13, -6, -120), (-6, LIP, -127)], radius=2.3, ring=0.35)
    L.duct([(-42, -16.4, -134), (-47, -16.2, -131)], radius=1.5, ring=0.0); L.chamber((-51, -14.6, -129), (4.6, 3.6, 4.4), floor=-16.2)


def rope(L):
    L.duct([(0, LIP, -220), (-2, LIP, -228), (-4, LIP, -237)], radius=2.8, ring=0.35)
    L.vault((-6, 0.4, -246), (12.5, 9, 10.5), ribs=8, rib=0.7, floor=LIP); L.chamber((-15, -1, -243), (5.5, 4.6, 5.5), floor=LIP + 0.2)
    L.shaft(-9, -249, 3.0, 3, 50, top_radius=2.2, floor=False, blend=2.2)
    mound(L, -13, -251, LIP, 4.5, 0.7); mound(L, 1, -249, LIP, 3.6, 0.6)
    L.duct([(1, LIP, -254), (5, -4.3, -261), (4, -5, -270)], radius=2.7, ring=0.35)


def last(L):
    L.vault((2, 0.5, -288), (22, 14, 19), ribs=11, rib=1.0, floor=-5.0)
    L.chamber((-16, -1, -294), (7, 6, 7), floor=-4.8); L.chamber((19, -1, -283), (7, 6, 7), floor=-4.8)
    for x, z, r, up in ((-7, -282, 5, 1.0), (12, -293, 5.5, 1.2), (-11, -297, 4.5, 0.9)):
        mound(L, x, z, -5, r, up)
    # The bore ran near here too. Nothing has found it yet
    L.tunnel([(23, -4.8, -281), (30, -4.2, -278), (38, -2.6, -272)], radius=2.3, floor=1.3, flesh=0.0, wet=0.25)
    L.tunnel([(-20, -4.8, -296), (-28, -4.0, -300), (-34, -2.4, -307)], radius=2.0, floor=1.2, flesh=0.0, wet=0.25)
    L.duct([(2, -5, -303), (2, -5, -309), (2, -5, -319)], radius=4.4, floor=2.5, ring=0.0)


def paths(L):
    """Where feet have gone, hers and others': worn pale, and clear of plants."""
    for p in ([(0, 0, -3), (0.6, 0, -10), (-0.6, 0, -17), (0, 0, -23)], [(-6, 0, -16), (-13, 0.2, -17.4)], [(-3, 0.6, -42), (-5, 0.6, -45.4), (-14, -2.4, -52), (-22, -5.8, -58.6), (-14, -6, -63), (-4, -6, -64), (1, -6, -73), (1, -6, -84), (0, -6, -99)],
              [(3, 0.6, -45), (10, -0.9, -48.4), (17, -2.4, -51), (24.5, -2.4, -57), (26, -5.9, -68), (30, -5.7, -72)], [(1, -6, -66), (14, -6, -65), (27, -6, -69)], [(22, -6, -62.5), (28.4, -5.7, -57), (29.4, -5.7, -65), (31.5, -5.7, -60)], [(28.2, -5.7, -72.2), (32.8, -5.7, -73.6), (33, -5.7, -77)], [(-4, -6, -66), (-16, -6, -73), (-27, -6, -74)], [(-14, -6, -74), (-18, -6, -84)],
              [(1, LIP, -128), (0, LIP, -136)], [(0, LIP, -216), (0, LIP, -224)], [(-4, LIP, -238), (-6, LIP, -246), (0, LIP, -252)], [(4, -5, -270), (2, -5, -280), (2, -5, -302)]):
        L.path(*p, width=1.7)
        # The path itself keeps small things off; marks keep off the big ones, whose petals would close over it
        for a, b in zip(p, p[1:]):
            n = max(1, int(math.dist(a, b) / 2.0))
            for i in range(n + 1):
                L.mark("", *(a[k] + (b[k] - a[k]) * i / n for k in range(3)), reach=False, kind="way")


def carve(L):
    write_colours(); paths(L)
    for part in (tear, edge, meadow, hollow, rope, last):
        part(L)
