"""The Kettle: Olwen's canteen, three visits in one scene. East is +x, south is +z; the snug end is 0.6 m up.

Things that come and go with the story carry a group named after its condition, such as "keep_record", "!saved_dobbs"
or "stage>=2"; kettle.gd shows and hides them. See When in people/when.gd.
"""
import math
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).parent)); sys.path.append(str(Path(__file__).parent.parent / "heights"))

from cavekit import Level
import lived
import shell
import things
from shell import Mesh, boards, ceiling, checker, euler, wall

COOK = (3.5, 0.14, -1.42)   # where Olwen stands
TOP = 3.1       # ceiling
UP = 0.6        # floor of the snug
DOOR = 2.0      # head of the bunk corridor's opening, by Mr Lamb's tape (docs/HEIGHTS_REGISTER.md)
RNG = np.random.default_rng(9)
CREW = ("OLWEN KIT LAMB DOBBS ANSELM IDRIS MAGS TOVE BRAM PILAR SOREN ESTHER HAMISH RUTH OSKAR JUNE FINN WREN GRETA TAM NILS "
        "AGNES PETER BEA ROLF CLEM IVY STIG MOIRA ABEL DOT LARS HETTY GUS INGRID NED SAL VERA KARL IRI TWO-SUGARS").split()


def make():
    L = Level("kettle", "The Kettle", seed=41)
    L.settings["environment"] = "kettle"; L.settings["drops"] = False
    L.settings["level"] = {"intro_cutscene": "cs_kettle", "theme": "kettle"}
    hall(L); kitchen(L); boiler_nook(L); snug(L); lamb(L); bunks(L); radio(L); landing(L); staff(L); window_shaft(L); car_shaft(L); lived_in(L); holding_out(L)
    people(L); routes(L); views(L)
    shell.repaint(L, {"wood_dark": "timber"})
    return L


def note(L, text, x, y, z, yaw=0.0, size=(0.21, 0.15), style="card", when="", points=0, **kw):
    """Words on paper, tape, slate or tin. Faces -Z at yaw 0."""
    groups = {"groups": [when]} if when else {}
    L.node("PaperNote", (x, y, z), yaw, name="Note", text=text, wide=size[0], high=size[1], style=style, points=points, **groups, **kw)


def add(L, mesh, x, y, z, yaw=0.0, name="", when="", solid=False, box=None, scale=1.0):
    """A thing from things.py, with a plain box to bump into if it is given one (width, height, depth)."""
    m = Mesh().merge(mesh, (x, y, z), yaw, scale)
    L.mesh(m, solid=solid, name=name or "Thing", group=when)
    if box:
        turned = abs(round(yaw / 90)) % 2
        w, h, d = box
        w, d = (d, w) if turned else (w, d)
        L.colliders.append(((x - w / 2, y, z - d / 2), (x + w / 2, y + h, z + d / 2)))


def floor(L, x0, z0, x1, z1, y, name="Floor", how=boards, **kw):
    """Boards or tiles to look at, a flat slab to walk on."""
    m = Mesh(); how(m, x0, z0, x1, z1, y, **kw); L.mesh(m, solid=False, name=name)
    L.colliders.append(((x0, y - 0.3, z0), (x1, y, z1)))


def sill(L, x0, z0, x1, z1, y):
    m = Mesh(); m.span("wood_dark", (x0, y - 0.04, z0), (x1, y + 0.012, z1), bevel=0.006, grime=0.4); L.mesh(m, solid=False, name="Sill")
    L.colliders.append(((x0, y - 0.3, z0), (x1, y, z1)))


def pendant(L, x, y, z, group="", **kw):
    """An enamel shade on a flex, a warm cone under it. y: where the shade hangs."""
    L.node("Pendant", (x, y, z), name="Pendant", group=group, powered=group == "", **kw)


def clutter(L, x0, x1, y, z, kinds="tin tin tin bottle mug", yaw=0.0, gap=0.1, when=""):
    """Small kit things along a shelf that runs along x."""
    names = kinds.split(); x = x0
    while x < x1:
        name = str(RNG.choice(names))
        L.piece(name, x, y, z + RNG.uniform(-0.03, 0.03), yaw + RNG.uniform(-40, 40), collide=False, group=when)
        x += gap * RNG.uniform(0.95, 1.6) * (1.5 if name in ("book", "plate") else 1.0)


def hall(L):
    m = Mesh()
    floor(L, 0, 0, 9, 10, 0.0)
    sill(L, 5.66, -0.1, 6.96, 0, 0); sill(L, -0.1, 2.0, 0, 2.95, 0); sill(L, -0.1, 6.0, 0, 7.4, 0); measuring(L)
    wall(m, "x", 0.0, 0, 9, 0, TOP, 1, holes=[(1.7, 5.5, 1.02, 2.35), (5.66, 6.96, 0, 2.15), (7.2, 8.95, 0, 2.7)])
    wall(m, "x", 10.0, 0, 9, 0, TOP, -1, holes=[(2.35, 3.65, 0, 2.12)])
    wall(m, "z", 0.0, 0, 10, 0, TOP, 1, holes=[(2.0, 2.95, 0, 2.1), (6.0, 7.4, 0, DOOR)])
    ceiling(m, 0, 0, 9, 10, TOP, beams=(1.4, 3.7, 6.0, 8.3))
    # The step up: a low panelled front with a rail, and three broad treads in the middle
    wall(m, "z", 9.0, 0, 4.0, 0, UP, -1, dado=0.7, rail=None); wall(m, "z", 9.0, 6.0, 10, 0, UP, -1, dado=0.7, rail=None)
    treads = Mesh()
    for i in range(3):
        treads.span("wood", (8.4 + i * 0.3, 0, 4.0), (9.1, 0.2 * (i + 1), 6.0), bevel=0.015, grime=0.4)
    L.mesh(treads, solid=False, name="Steps")
    for a, b in ((0.05, 4.0), (6.0, 9.95)):
        m.span("wood_dark", (8.94, UP + 0.82, a), (9.06, UP + 0.88, b), bevel=0.02)
        for z in np.linspace(a + 0.05, b - 0.05, max(2, round((b - a) / 0.16))):
            m.rod("wood", (9.0, UP, z), (9.0, UP + 0.83, z), 0.014, seg=8)
        for z in (a + 0.04, b - 0.04):
            m.span("wood_dark", (8.95, UP - 0.02, z - 0.05), (9.05, UP + 0.95, z + 0.05), bevel=0.015)
    for z in (4.0, 6.0):   # posts that hold the big beam
        m.span("wood_dark", (8.91, 0, z - 0.09), (9.09, TOP, z + 0.09), bevel=0.02, grime=0.4)
    m.span("wood_dark", (8.88, TOP - 0.26, 0), (9.12, TOP, 10), bevel=0.02, grime=0.4)
    L.mesh(m, name="Hall")
    L.slope((8.1, 0.0, 5), (9.0, UP, 5), 2.0, surface="wood"); L.colliders.append(((9.0, 0.3, 4.0), (9.1, UP, 6.0)))   # flush with the top of the slope

    # Two long tables, laid for forty-one every night
    turned = Mesh()
    for z in (2.9, 5.6):
        for x in (3.4, 5.8):
            L.piece("table_long", x, 0, z)
            for s in (-1, 1):
                L.piece("bench", x, 0, z + s * 0.68)
        for i in range(10):
            for s in (-1, 1):
                x = 2.42 + i * 0.484
                used = z > 5 and i + s >= 9   # the warm end, by the steps: three eat there. The others' places wait face down, until there are more to feed
                when = "" if used else "stage>=2"
                L.piece("plate", x, 0.775, z + s * 0.24, RNG.uniform(0, 360), collide=False, group=when)
                L.piece("mug", x + 0.17, 0.775, z + s * 0.13, RNG.uniform(0, 360), collide=False, group=when)
                if not used:
                    things.face_down(turned, x, 0.776, z + s * 0.24, x + 0.17, z + s * 0.13)
    L.piece("chair", 7.15, 0, 2.9, 90 + 6); L.piece("plate", 6.93, 0.775, 2.9, collide=False, group="stage>=2"); L.piece("mug", 6.86, 0.775, 2.72, 40, collide=False, group="stage>=2")
    things.face_down(turned, 6.93, 0.776, 2.9, 6.86, 2.72); L.mesh(turned, solid=False, name="FaceDown", group="stage=1")
    cloth = Mesh()
    for z in (2.9, 5.6):
        cloth.box("fabric_white", (4.5, 0.004, 0.32), (4.6, 0.777, z), bevel=0.001, wear=0.0, grime=0.5)
        for x in (3.0, 4.6, 6.2):   # oil lamps down the middle, and the peas' tins as vases
            cloth.lathe("brass", [(0, 0), (0.05, 0), (0.055, 0.03), (0.02, 0.055), (0.03, 0.065)], (x, 0.779, z), seg=18)
            cloth.lathe("lamp_amber", [(0, 0.065), (0.02, 0.07), (0.013, 0.11), (0, 0.125)], (x, 0.779, z), seg=12)
            cloth.lathe("glass", [(0.028, 0.066), (0.04, 0.1), (0.024, 0.16), (0.022, 0.2)], (x, 0.779, z), seg=18)
    L.mesh(cloth, solid=False, name="Cloths")
    for z, x, on in ((2.9, 3.0, "kettle_b"), (2.9, 6.2, "kettle_b"), (5.6, 6.2, "")):
        L.light("fill", x, 1.2, z, color="ff9a48", energy=0.45 if on else 0.32, reach=2.6 if on else 1.5, style="flicker" if z > 5 else "", group=on, powered=on == "")
    note(L, "RESERVED\nNight shift", 7.0, 0.86, 2.62, 100, (0.12, 0.08), "tent")

    pendant(L, 6.3, 2.15, 5.6, energy=5.2, angle=44, spill=0.6)   # over the warm end; the rest of the tables is dark on the first visit
    pendant(L, 3.4, 2.15, 2.9, "kettle_b"); pendant(L, 5.8, 2.15, 2.9, "kettle_b"); pendant(L, 2.7, 2.15, 5.6, "kettle_b")
    pendant(L, 1.1, 2.3, 8.2, energy=3.4)   # over the measuring board, out of the first sight
    # Between the pools it is dim, darkest over the door, and by the notice board cool. The later visits get their warm room back
    L.light("fill", 1.0, 0.9, 4.6, color="9db6c8", energy=0.46, reach=3.4); L.light("fill", 4.5, 2.5, 4.2, color="ffb572", energy=1.1, reach=8.5, group="kettle_b", powered=False)
    L.light("fill", 2.4, 1.6, 7.6, color="ff9c50", energy=0.6, reach=5, group="kettle_b", powered=False)
    # What the front door keeps out: cold light from the landing through the open door, from the sill inwards. The cone is wider than the opening, so that the frame cuts its edges
    L.light("spot", 3.2, 2.7, 11.9, yaw=4, pitch=52, energy=22.0, fog=0.3, shine=0.3, angle=30, reach=9.0, color="86b2dc", shadow="on", group="kettle_cold", powered=False)

    # Mug rack left of the hatch: forty-one names, and a spare hook
    rack, spots = things.mug_rack()
    add(L, rack, 0.93, 1.12, 0.03, 180, "MugRack")
    for i, (x, y) in enumerate(spots):
        px = 0.93 - x
        if i < len(CREW):
            L.piece("mug", px, 1.12 + y - 0.095, 0.03 + 0.085, 90 + RNG.uniform(-15, 15), 0.92, tilt=(0, 18), collide=False)
            note(L, CREW[i], px, 1.12 + y + 0.048, 0.081, 180, (0.1, 0.022), "tape")
    px, py = 0.93 - spots[41][0], 1.12 + spots[41][1]   # by the second visit the spare hook is taken; Olwen ran out of paint
    L.piece("mug", px, py - 0.095, 0.115, 80, 0.92, tilt=(0, 18), collide=False, group="stage>=2"); note(L, "MAR", px, py + 0.048, 0.081, 180, (0.1, 0.022), "tape", when="stage>=2")
    # Serving hatch: the counter runs through the wall
    m = Mesh()
    m.span("wood", (1.62, 0.98, -0.34), (5.54, 1.03, 0.36), bevel=0.014, grime=0.2)
    m.span("wood_dark", (1.7, 0.0, 0.0), (5.5, 0.98, 0.06), bevel=0.01)
    for i in range(9):
        m.span(shell.OWN + "teal", (1.76 + i * 0.415, 0.16, 0.05), (2.12 + i * 0.415, 0.88, 0.075), bevel=0.012, grime=0.4)
    m.rod("brass", (1.7, 0.22, 0.2), (5.5, 0.22, 0.2), 0.02)
    for x in (1.8, 3.6, 5.4):
        m.rod("brass", (x, 0.22, 0.2), (x, 0.22, 0.05), 0.012)
    m.span("wood_dark", (1.7, 2.353, -0.1), (5.5, 2.42, 0.28), bevel=0.012)   # shelf over the hatch
    L.mesh(m, name="Hatch")
    for x in (2.2, 3.6, 5.0):
        pendant(L, x, 1.98, 0.12, "" if x == 3.6 else "kettle_b", scale_by=0.7, energy=3.4 if x == 3.6 else 2.2, reach=2.6)
    clutter(L, 1.85, 5.3, 2.42, 0.1, "tin tin tin tin bottle bottle", gap=0.11)
    note(L, "PLEASE RETURN PLATES.\nWE ARE COUNTING.", 5.05, 1.115, 0.12, 180, (0.2, 0.13), "tent")
    note(L, "TODAY\nPea soup\n\nTOMORROW\nSoup, of peas\n\nSUNDAY\nSee tomorrow", 0.03, 1.72, 1.2, -90, (0.62, 0.86), "slate")
    # Hangers-on by the front door
    L.piece("boots", 1.2, 0, 9.55, 160, collide=False); L.piece("boots", 1.65, 0, 9.6, 185, collide=False); L.piece("boots", 0.8, 0, 9.5, 170, collide=False)
    m = Mesh()
    m.span("wood", (0.4, 1.62, 9.95), (2.2, 1.74, 10.0), bevel=0.01)
    for i in range(6):
        x = 0.55 + i * 0.3
        m.tube("brass", [(x, 1.68, 9.95), (x, 1.66, 9.87), (x, 1.71, 9.85)], 0.007, 6)
        if i in (0, 2, 3):   # coats, long unworn, by their loops
            m.tube("rope", [(x, 1.665, 9.87), (x, 1.56, 9.88)], 0.004, 5)
            c = ("tarp", "fabric_blanket", "paint_mustard", "leather")[i % 4]
            m.box(c, (0.34, 0.5, 0.11), (x, 1.36, 9.88), euler(-3, 0, RNG.uniform(-3, 3)), bevel=0.05, wear=0.0, grime=0.4)
            m.box(c, (0.4, 0.55, 0.13), (x, 0.92, 9.87), euler(-2), bevel=0.05, wear=0.0, grime=0.5)
    m.merge(things.rug(1.3, 0.8, ("fabric_blanket", "rope", "fabric_blanket")), (3.0, 0.0, 9.3))
    L.mesh(m, solid=False, name="Coats")
    note(L, "WIPE YOUR FEET.\nYes, you.", 2.05, 2.02, 9.97, 0, (0.32, 0.17), "sign")
    note(L, "WASH YOUR HANDS\nMIND YOUR HEAD\nNO MONSTERS", 4.0, 2.45, 9.97, 0, (0.46, 0.36), "sign")
    L.piece("clock", 6.0, 2.35, 9.96, 0, collide=False)
    note(L, "Clock wrong by\n4 hours 10 minutes.\nNice to know.", 6.0, 2.02, 9.965, 0, (0.24, 0.12))
    L.piece("noticeboard", 0.02, 1.68, 4.6, -90, collide=False)
    note(L, "LOST\nOne accordion.\n\nFOUND\nPeace and quiet.", 0.06, 1.92, 4.15, -90, (0.2, 0.24))
    note(L, "ROTA\nWashing up: Lamb\nDrying up: Lamb\nSupervision: Lamb", 0.06, 1.62, 4.42, -90, (0.2, 0.2))
    note(L, "Whoever is whistling:\nplease stop.\n\nWhoever stopped:\nplease start again.", 0.06, 1.88, 4.86, -90, (0.22, 0.25))
    note(L, "CHESS CLUB\nis cancelled until\nI have an opponent. K.", 0.06, 1.5, 5.02, -90, (0.21, 0.14), when="stage<2")
    note(L, "CHESS CLUB\nis back on.\nHe cheats. K.", 0.06, 1.5, 5.02, -90, (0.21, 0.14), when="saved_dobbs")
    L.piece("poster_family", 0.02, 1.75, 3.45, -90, collide=False)
    L.piece("poster_warm_walls", 1.5, 2.17, 9.997, 0, collide=False)          # over the coats: the shelf hid it
    note(L, "They are, though.", 1.05, 1.92, 9.995, 0, (0.2, 0.06))
    L.piece("shelf", 0.32, 0, 9.0 - 0.2, -90, 0.9)
    # Useful things: the bench, and a tin of what the last shift left in its pockets
    L.node("UpgradeBench", (4.95, 0, 9.55), 0, name="Bench", mesh="workbench"); L.colliders.append(((3.85, 0, 9.1), (6.05, 0.95, 10)))
    L.pickup("rivets", 4.15, 0, 8.8, 12, name="Rivets"); L.pickup("rivets", 5.72, 0, 8.8, 12, name="RivetsLate", groups=["stage>=2"]); L.pickup("shells", 4.9, 0, 8.75, 4, name="Shells", groups=["stage>=3"])
    pendant(L, 4.95, 2.3, 8.9, "kettle_b", energy=2.6)
    # Little lights round the edges, more each time
    L.node("FairyLights", (0.12, 2.86, 0.14), name="Fairy", to=(8.7, 0, 0), nails=5); L.node("FairyLights", (8.874, 2.9, 0.3), name="FairyBeam", to=(0, 0, 5.64), nails=4)
    L.node("FairyLights", (8.874, 2.9, 5.94), name="FairyBeamDoor", to=(0, 0, 3.76), nails=3, circuit="kettle_b")   # by the door they are out, at first
    L.node("FairyLights", (0.12, 2.86, 9.86), name="FairySouth", to=(8.7, 0, 0), nails=5, circuit="kettle_b"); L.node("FairyLights", (0.14, 2.86, 0.2), name="FairyWest", to=(0, 0, 9.6), nails=5, circuit="kettle_c")
    # The kettle's own sign at k2, cake at k3, flags when there is something to celebrate
    note(L, "THE KETTLE", 7.45, 2.45, 9.96, 0, (1.7, 0.44), "painted", when="stage>=2")
    note(L, "CANTEEN 2", 7.45, 2.45, 9.965, 0, (1.0, 0.26), "sign", when="stage<2")
    for a, b in (((0.0, 2.85, 0.3), (8.89, 2.9, 4.2)), ((0.0, 2.85, 9.6), (8.89, 2.9, 5.8))):
        flags, rope = things.bunting(a, b, 26, 0.3); L.mesh(flags, solid=False, name="Bunting", group="stage>=3"); L.mesh(rope, solid=False, name="Rope", group="stage>=3")
    flags, rope = things.bunting((1.4, 2.87, 0.5), (8.3, 2.87, 9.5), 30, 0.34, ("paint_yellow", "rubber")); L.mesh(flags, solid=False, name="TapeBunting"); L.mesh(rope, solid=False, name="Rope")
    m = Mesh()
    for x, z in ((1.4, 0.5), (8.3, 9.5)):
        m.rod("rope", (x, 2.865, z), (x, TOP + 0.01, z), 0.004)
    L.mesh(m, solid=False, name="BuntingNails")
    L.node("Cake", (3.6, 1.03, 0.18), name="Cake", groups=["stage>=3"])


def measuring(L):
    """The painted board beside the bunk corridor, where everybody has been measured. Heights from docs/HEIGHTS_REGISTER.md."""
    z0, z1 = 7.5, 7.84
    m = Mesh(); m.span(shell.OWN + "cream", (0.0, 0.13, z0), (0.024, 2.2, z1), bevel=0.004); L.mesh(m, solid=False, name="MeasuringBoard")
    def mark(name, metres, when="", side=0, length=0.09, lean=0.0, size=(0.17, 0.026)):
        """A pencil line at the height itself and the words just above it. side: 0 by the opening, 1 by the far edge."""
        z = z0 + 0.012 if side == 0 else z1 - 0.012 - length
        line = Mesh(); line.beam("rubber", (0.0246, metres, z), (0.0246, metres + lean, z + length), (0.0022, 0.0006), up=(1, 0, 0), bevel=0.0002)
        L.mesh(line, solid=False, name="PencilLine", group=when)
        note(L, name, 0.0255, metres + 0.018, z0 + 0.012 + size[0] / 2 if side == 0 else z1 - 0.012 - size[0] / 2, -90, size, "pencil", when=when, roll=lean * 300)
    mark("OLWEN  1.68   day 2", 1.68); mark("Kit  1.91  (1.95!!)", 1.91, side=1, lean=0.004); mark("C. LAMB  1.62   day 2", 1.62, lean=0.001); mark("1.65 in the wellington", 1.65, side=1, size=(0.15, 0.02))
    mark("Tully  1.30", 1.30, lean=-0.003); mark("DISPUTED.  T.", 1.31, side=1, lean=0.006, size=(0.13, 0.026)); mark("Tully  1.305", 1.305, "measured_k2", side=1, length=0.05, size=(0.1, 0.02))
    mark("Dobbs  1.79  when I joined", 1.79, size=(0.19, 0.022)); mark("Dobbs  1.74", 1.74, "saved_dobbs", side=1, lean=-0.002, size=(0.12, 0.026))
    mark("ANSELM  2.04   (door 2.00)", 2.04, "saved_anselm", lean=0.002, size=(0.21, 0.026)); mark("MARLOW  1.98", 1.98, "measured_marlow", size=(0.15, 0.028)); mark("MOSS  1.80", 1.80, "measured_moss", side=1, lean=0.003, size=(0.12, 0.028))
    # A little apart, on the wall itself
    line = Mesh(); line.beam("rubber", (0.0006, 1.70, 7.93), (0.0006, 1.70, 8.0), (0.0022, 0.0006), up=(1, 0, 0), bevel=0.0002); L.mesh(line, solid=False, name="PencilLine")
    note(L, "Dr V.  1.70", 0.0015, 1.72, 7.98, -90, (0.11, 0.024), "pencil"); note(L, "(mark kept)", 0.0015, 1.675, 7.98, -90, (0.09, 0.018), "pencil")
    note(L, "MEASURING.  C. LAMB.\nFor the coffins\nlifejackets", 0.005, 2.33, 7.67, -90, (0.34, 0.15), "card")
    m = Mesh(); m.beam("rubber", (0.0085, 2.332, 7.55), (0.0085, 2.328, 7.79), (0.004, 0.0006), up=(1, 0, 0), bevel=0.0002); L.mesh(m, solid=False, name="CrossedOut")
    L.node("MeasureDoor", (0.03, 0, 7.67), -90, name="Measure", corner=(6.1, 0, 8.75), stand=(1.5, 0, 7.45))


def kitchen(L):
    m = Mesh()
    floor(L, 0.4, -3.6, 7.0, -0.1, 0.0, how=checker)
    kw = dict(lower="tile_white", upper="paint_cream", dado=1.5, rail=None, battens=0, frame="steel_dark")
    wall(m, "x", -0.1, 0.4, 7.0, 0, TOP, -1, holes=[(1.7, 5.5, 1.02, 2.35), (5.66, 6.96, 0, 2.15)], **kw)
    wall(m, "x", -3.6, 0.4, 7.0, 0, TOP, 1, **kw)
    wall(m, "z", 0.4, -3.6, -0.1, 0, TOP, 1, **kw); wall(m, "z", 7.0, -3.6, -0.1, 0, TOP, -1, **kw)
    ceiling(m, 0.4, -3.6, 7.0, -0.1, TOP, beams=(2.4, 4.8))
    L.mesh(m, name="Kitchen")
    # The range backs on to the hatch, so that Olwen cooks facing her guests
    add(L, things.cooking_range(), 3.6, 0, -0.78, 0, "Range", box=(3.46, 0.93, 0.76))
    # A wide pan, where her clip stirs: 0.41 m before her and 0.06 to her right, its rim 0.957 above her feet (models/people/olwen.json)
    add(L, things.duckboard(h=COOK[1]), COOK[0], 0, COOK[2] - 0.13, 0, "Duckboard", box=(1.1, COOK[1], 0.62))
    rim = COOK[1] + 0.957; add(L, things.pot(0.17, rim - 0.936, lid=False), COOK[0] - 0.057, 0.93, COOK[2] + 0.412, 20, "SoupPot")
    add(L, things.pot(0.17, 0.2, "copper"), 2.85, 0.93, -0.72, 90, "CopperPot"); add(L, things.kettle(), 4.62, 0.93, -0.76, 205, "TheKettle")
    L.effect("steam", 3.44, 1.2, -1.0, (0.24, 0.7, 0.24), amount=0.35); L.effect("steam", 4.3, 1.25, -0.6, (0.14, 0.5, 0.14), amount=0.25)
    L.light("fill", 4.85, 0.5, -1.5, color="ff7a2a", energy=1.3, reach=2.4, style="flicker")
    pendant(L, 3.6, 2.1, -1.5, energy=6.2, reach=3.6); pendant(L, 5.9, 2.2, -2.4, "kettle_c", energy=2.6)
    L.light("fill", 3.7, 2.4, -1.9, color="ffc890", energy=1.8, reach=5.0)
    # Back wall: worktop, sink, shelves to the ceiling
    L.piece("counter", 4.4, 0, -3.2, 180); L.piece("counter", 6.0, 0, -3.2, 180); add(L, things.sink(), 3.12, 0, -3.33, 180, "Sink", box=(0.9, 0.9, 0.52)); L.piece("fridge", 2.3, 0, -3.12, 180)
    m = Mesh()
    for y in (1.55, 1.95, 2.35):
        m.span("wood", (3.5, y - 0.03, -3.58), (6.95, y, -3.32), bevel=0.006)
        for x in (3.6, 5.2, 6.8):
            m.beam("steel_dark", (x, y - 0.03, -3.36), (x, y - 0.17, -3.58), (0.02, 0.02))
    m.rod("steel", (2.0, 2.55, -1.9), (5.2, 2.55, -1.9), 0.014)
    for x in (2.05, 3.6, 5.15):
        m.rod("steel", (x, 2.55, -1.9), (x, TOP + 0.01, -1.9), 0.007)
    for i in range(9):   # pans and ladles on a rail
        x = 2.2 + i * 0.35
        m.tube("steel", [(x, 2.56, -1.9), (x, 2.5, -1.9)], 0.004, 5)
        if i % 3 == 0:
            m.lathe("copper", [(0, 0), (0.12, 0), (0.13, 0.06), (0.127, 0.06), (0.117, 0.004), (0, 0.004)], (x, 2.2, -1.9), euler(90), seg=24); m.rod("copper", (x, 2.32, -1.9), (x, 2.5, -1.9), 0.008)
        elif i % 3 == 1:
            m.rod("steel", (x, 2.5, -1.9), (x, 2.2, -1.9), 0.005); m.lathe("steel", [(0, 0), (0.03, 0.005), (0.045, 0.03)], (x, 2.17, -1.9), seg=16)
        else:
            m.lathe("steel_dark", [(0, 0), (0.1, 0), (0.115, 0.035), (0.112, 0.035), (0.097, 0.004), (0, 0.004)], (x, 2.26, -1.9), euler(90), seg=24); m.rod("steel_dark", (x, 2.36, -1.9), (x, 2.5, -1.9), 0.008)
    L.mesh(m, solid=False, name="KitchenShelves")
    clutter(L, 3.6, 6.9, 1.55, -3.45, "tin tin tin tin tin", gap=0.082); clutter(L, 3.6, 6.9, 1.95, -3.45, "tin tin bottle tin"); clutter(L, 3.6, 5.6, 2.35, -3.45, "tin tin tin", gap=0.082)
    for i in range(7):
        add(L, things.jar(("food", "leather", "paint_mustard", "paint_red", "paper")[i % 5], 0.05, 0.13 + 0.03 * (i % 3)), 5.8 + i * 0.15, 2.35, -3.45, name="Jar")
    note(L, "PEAS", 4.3, 1.535, -3.318, 180, (0.16, 0.06), "tape"); note(L, "PEAS (OTHER)", 5.9, 1.935, -3.318, 180, (0.24, 0.06), "tape"); note(L, "NOT PEAS", 4.6, 2.335, -3.318, 180, (0.2, 0.06), "tape")
    L.light("fill", 6.31, 2.5, 0.5, color="ffc890", energy=0.5, reach=1.0)   # as from the fairy lights over it: it is to be read from the hatch
    note(L, "FED TODAY:  3", 6.31, 2.45, 0.035, 180, (0.7, 0.24), "slate", when="stage=1")
    note(L, "FED TODAY:  lost count", 6.31, 2.45, 0.035, 180, (0.7, 0.24), "slate", when="stage=2")
    note(L, "FED TODAY:  everyone", 6.31, 2.45, 0.035, 180, (0.7, 0.24), "slate", when="stage>=3")
    # Sourdough: the jar comes home, and there is bread
    L.node("KeepsakeShown", (2.2, 1.03, 0.12), 160, name="Sourdough", thing="sourdough", groups=["keep_sourdough"])
    m = Mesh()
    for i in range(3):
        m.box("cardboard", (0.3, 0.13, 0.15), (5.15 - i * 0.02, 0.985 + i * 0.115, -3.2 + 0.03 * i), 8 - i * 9, bevel=0.05, wear=1.0)
    L.mesh(m, solid=False, name="Bread", group="keep_sourdough")
    L.piece("boots", 5.2, 0, -2.6, 20, collide=False)
    # What Olwen offers. meal.gd decides when each is there.
    L.node("Meal", (2.75, 1.03, 0.16), 180, name="Soup", meal="soup"); L.node("Meal", (3.15, 1.03, 0.2), 200, name="Tea", meal="tea")
    L.node("Meal", (4.1, 1.03, 0.16), 170, name="Toast", meal="toast", needs_flag="keep_sourdough")
    L.node("FoodHoist", (1.85, 0, -2.5), -90, name="Hoist", returns=True)


def boiler_nook(L):
    m = Mesh()
    floor(L, 7.1, -2.2, 9.1, 0.0, 0.0, how=checker, size=0.4, a="concrete", b="concrete")
    kw = dict(lower="paint_red", upper="concrete", battens=0, rail=None, dado=1.0)
    wall(m, "x", -2.2, 7.1, 9.1, 0, 2.7, 1, **kw); wall(m, "z", 7.1, -2.2, -0.1, 0, 2.7, 1, **kw); wall(m, "z", 9.1, -2.2, -0.1, 0, 2.7, -1, **kw)
    m.span("wood_dark", (7.1, 2.7, -2.2), (9.1, 2.74, -0.051))
    L.mesh(m, name="Nook")
    add(L, things.boiler(), 7.85, 0, -1.55, 180, "Boiler", box=(1.05, 2.3, 1.05))
    m = Mesh()
    m.tube("copper", [(7.85, 2.28, -1.55), (7.85, 2.55, -1.55), (8.5, 2.55, -1.55), (8.95, 2.55, -1.0), (8.95, 2.55, -0.03)], 0.055, 12)
    m.tube("copper", [(8.3, 0.3, -1.5), (8.8, 0.3, -1.5), (8.95, 0.3, -1.3), (8.95, 0.3, -0.03)], 0.04, 10)
    for i in range(3):   # socks on the pipe
        m.box(("fabric_white", "fabric_blanket", "paint_mustard")[i], (0.012, 0.24, 0.09), (8.95, 2.38, -0.75 + i * 0.2), euler(0, 0, 3), bevel=0.004, wear=0.0)
        m.box(("fabric_white", "fabric_blanket", "paint_mustard")[i], (0.012, 0.08, 0.17), (8.95, 2.24, -0.79 + i * 0.2), euler(0, 0, 3), bevel=0.004, wear=0.0)
    L.mesh(m, solid=False, name="NookPipes")
    L.light("fill", 7.85, 0.65, -0.55, color="ff6a1c", energy=1.8, reach=3.4, style="flicker")
    L.effect("steam", 7.5, 1.9, -1.1, (0.2, 0.5, 0.2), amount=0.2)
    note(L, "HER NAME IS GLADYS.\nBE CIVIL.", 8.6, 1.72, -2.16, 180, (0.34, 0.18), "sign")
    note(L, "1.  Tap her twice.\n2.  Apologise.\n3.  Stand back.", 7.14, 1.6, -0.75, -90, (0.22, 0.2))
    m = Mesh()   # Anselm's props, once he is here to put them up
    for x in (7.25, 8.9):
        m.beam("wood", (x, 0, 0.32), (x, 2.68, 0.22), (0.13, 0.13), bevel=0.012); m.box("wood_dark", (0.3, 0.06, 0.24), (x, 0.03, 0.32)); m.prism("wood", [(-0.1, 0), (0.1, 0), (0.1, 0.05)], 0.12, (x, 2.68, 0.22))
    m.beam("wood", (7.1, 2.76, 0.22), (9.0, 2.76, 0.22), (0.14, 0.14), bevel=0.012)
    L.mesh(m, solid=False, name="Props", group="saved_anselm")
    note(L, "HOLDS.  A.", 7.33, 1.5, 0.19, 180, (0.09, 0.05), "tape", when="saved_anselm")


def snug(L):
    m = Mesh()
    floor(L, 9.05, 0, 14, 10, UP, along="z"); sill(L, 10.2, -0.1, 11.4, 0, UP)
    wall(m, "x", 0.0, 9.0, 14, UP, TOP, 1, holes=[(10.2, 11.4, UP, UP + 2.1)], lower="paint_red", dado=0.95)
    wall(m, "x", 10.0, 9.0, 14, UP, TOP, -1, lower="paint_red", dado=0.95)
    wall(m, "z", 14.0, 0, 10, UP, TOP, -1, holes=[(5.58, 7.22, 1.18, 2.82)], lower="paint_red", dado=0.95, frame=None)
    ceiling(m, 9, 0, 14, 10, TOP, beams=(1.6, 4.0, 6.0, 8.4), along="x", size=(0.16, 0.14))
    shell.porthole(m, 14.03, 2.0, 6.4)
    m.span("wood", (13.72, 1.12, 5.5), (14.0, 1.17, 7.3), bevel=0.012)   # sill
    for lo, hi in (((13.93, 1.1, 5.5), (14.06, 1.21, 7.3)), ((13.93, 2.79, 5.5), (14.06, 2.9, 7.3)), ((13.93, 1.21, 5.5), (14.06, 2.79, 5.61)), ((13.93, 1.21, 7.19), (14.06, 2.79, 7.3))):
        m.span("wood_dark", lo, hi, bevel=0.012)   # its frame, over the edges of the plate
    L.mesh(m, name="Snug")
    glass = Mesh(); glass.quad("glass", 1.26, 1.26, (14.03, 2.0, 6.4), 90); L.mesh(glass, solid=False, name="Glass")
    L.colliders.append(((13.98, 1.1, 5.5), (14.1, 2.9, 7.3)))
    crack = Mesh()
    for a, b in (((2.32, 6.1), (2.02, 6.32)), ((2.02, 6.32), (1.9, 6.66)), ((2.02, 6.32), (1.6, 6.2)), ((2.02, 6.32), (2.18, 6.82)), ((1.9, 6.66), (1.55, 6.78)), ((2.02, 6.32), (1.86, 5.92))):
        crack.beam("fabric_white", (14.02, a[0], a[1]), (14.02, b[0], b[1]), (0.004, 0.002), bevel=0.0005)
    L.mesh(crack, solid=False, name="Crack", group="!saved_dobbs")
    mend = Mesh()
    for a, b in (((2.45, 6.0), (1.55, 6.8)), ((2.2, 6.9), (1.7, 5.9))):
        mend.beam("steel", (13.99, a[0], a[1]), (13.99, b[0], b[1]), (0.05, 0.006), up=(1, 0, 0), bevel=0.002)
    L.mesh(mend, solid=False, name="Mend", group="saved_dobbs")
    note(L, "Mended. Do not lean.\nDo not breathe on. D.", 13.955, 1.25, 7.45, 90, (0.22, 0.1), when="saved_dobbs")
    note(L, "Please do not wave\nat it. It waves back.", 13.955, 1.72, 7.62, 90, (0.24, 0.13))
    # Chairs by the window
    add(L, things.armchair(), 12.7, UP, 5.6, -140, "Armchair", box=(0.7, 0.7, 0.7)); add(L, things.armchair("tarp"), 12.75, UP, 7.1, -50, "Armchair", box=(0.7, 0.7, 0.7))
    add(L, things.stool(0.45), 13.25, UP, 6.35, 0, "WindowTable"); L.piece("mug", 13.22, UP + 0.45, 6.3, 70, collide=False); L.piece("book", 13.32, UP + 0.45, 6.42, 30, collide=False)
    add(L, things.rug(2.4, 1.9), 12.2, UP, 6.35, 90, "Rug")
    add(L, things.standing_lamp(), 13.62, UP, 8.0, 0, "Lamp", box=(0.36, 1.85, 0.36)); pendant(L, 13.62, UP + 1.62, 8.0, flex=0.0, energy=2.6, reach=3.2)
    m = Mesh()   # Olwen's knitting takes over
    m.box("fabric_blanket", (0.5, 0.05, 0.62), (12.74, UP + 0.74, 5.35), euler(-40, -140), bevel=0.02, wear=0.0); m.box("paint_mustard", (0.44, 0.03, 0.2), (12.74, UP + 0.77, 5.35), euler(-40, -140), bevel=0.01, wear=0.0)
    L.mesh(m, solid=False, name="Knitted", group="keep_wool")
    # Kit's corner: north-east
    # The puzzle `charts` is Kit's desk. Its origin is on the floor where the player stands, 1.3 m before the board, which backs on to the east wall.
    L.node("Marker3D", (11.3, UP, 3.1), -90, name="ChartsSpot")
    add(L, things.side_flap(), 13.05, UP, 4.35, 0, "ChartsFlap", box=(0.84, 0.92, 0.34))
    pendant(L, 12.5, 2.78, 3.1, energy=2.0, reach=3.8, scale_by=0.8)   # over everybody's eyes: whoever works at the charts sees all of them
    L.piece("cabinet", 13.62, UP, 1.7, 90); L.piece("cabinet", 13.62, UP, 1.2, 90)
    m = Mesh()
    for y in (UP + 1.74, UP + 2.1):   # over the desk's own shelf and lamp
        m.span("wood", (13.76, y - 0.03, 2.2), (14.0, y, 4.6), bevel=0.006)
    n, _ = things.books(26); m.merge(n, (13.88, UP + 1.74, 2.3), -90); n, _ = things.books(20, 0.23); m.merge(n, (13.88, UP + 2.1, 3.4), -90)
    L.mesh(m, solid=False, name="KitShelves")
    note(L, "WAYS OUT\n1.  Up\n2.  Not up", 13.955, 2.53, 5.05, 90, (0.34, 0.28), "slate")
    note(L, "YESTERDAY’S CLOSURES\nHeights: weather\nMast: gulls\nCable car: Tuesday", 13.955, 2.02, 5.1, 90, (0.32, 0.2))
    L.node("KeepsakeShown", (11.9, TOP - 0.38, 3.0), 60, name="KiteSail", thing="kite", groups=["keep_kite"], pitch=62)
    # Jukebox and Tully's side of it
    L.node("Jukebox", (12.75, UP, 0.42), 180, name="Jukebox")
    note(L, "DO NOT KICK IT.\nIt remembers.", 13.45, UP + 1.45, 0.035, 180, (0.24, 0.13)); note(L, "IT STARTED IT.  T.", 13.45, UP + 1.25, 0.035, 180, (0.2, 0.07))
    L.node("PartyLights", (11.8, TOP - 0.16, 1.4), name="PartyLights", groups=["keep_record"])
    pendant(L, 10.6, 2.72, 5.0, "kettle_b", energy=5.2, reach=4.6, angle=56); pendant(L, 10.4, 2.72, 8.6, "kettle_c", energy=5.2, reach=4.6, angle=56)   # the floor is higher here: over everybody's head
    L.light("spot", 16.5, 3.6, 6.4, yaw=90, pitch=55, energy=14.0, angle=11, reach=7.0, shine=0.0, color="86b2dc", shadow="off")   # the shaft's cold light, through the round window
    L.light("fill", 11.5, 2.4, 4.5, color="d8c8b4", energy=0.4, reach=7.5); L.light("fill", 11.5, 2.4, 4.5, color="ffb068", energy=0.8, reach=7.5, group="kettle_b", powered=False)
    m = Mesh()   # a cat-flap, for Tully
    m.span("wood_dark", (9.2, UP, -0.01), (9.66, UP + 0.46, 0.03), bevel=0.008); m.span("rubber", (9.24, UP + 0.03, 0.02), (9.62, UP + 0.42, 0.036), bevel=0.01); m.rod("brass", (9.23, UP + 0.42, 0.04), (9.63, UP + 0.42, 0.04), 0.008)
    L.mesh(m, solid=False, name="CatFlap"); note(L, "T. ONLY", 9.43, UP + 0.55, 0.035, 180, (0.18, 0.055), "tape"); note(L, "No wardens.\nNo Lambs.", 9.43, UP + 0.72, 0.035, 180, (0.15, 0.08))
    L.node("FairyLights", (9.2, 2.88, 0.12), name="FairySnug", to=(4.7, 0, 0), nails=4); L.node("FairyLights", (13.9, 2.88, 0.2), name="FairyWindow", to=(0, 0, 9.6), nails=5, circuit="kettle_b")
    # Darts: oche at z 7.6
    L.node("Darts", (11.4, UP + 1.73, 9.97), 0, name="Darts", locked_text="Find the box of darts. Somebody borrowed it.")
    L.node("Scoreboard", (12.85, UP + 1.62, 9.965), 0, name="Scoreboard")
    m = Mesh(); m.span("brass", (10.95, UP, 7.58), (11.85, UP + 0.012, 7.62), bevel=0.002); m.span("wood", (10.98, 1.5, 9.94), (11.82, 1.56, 9.99)); L.mesh(m, solid=False, name="Oche")
    L.light("spot", 11.4, TOP - 0.15, 8.7, yaw=180, pitch=58, energy=4.0, angle=30, reach=3.6, color="ffe0b0", fog=0.2, shadow="off")
    note(L, "NO THROWING AT THE POSTER.\n(It is a very good poster.)", 10.35, UP + 1.02, 9.965, 0, (0.26, 0.1)); L.piece("poster_deeper_together", 10.35, UP + 1.72, 9.98, 0, collide=False)
    # The crew
    L.node("KeepsakeShown", (9.95, UP + 1.62, 0.03), 180, name="Photograph", thing="photo", groups=["keep_photo"])
    m = Mesh(); m.span("wood_dark", (9.68, UP + 1.42, 0.0), (10.05, UP + 1.44, 0.03)); L.mesh(m, solid=False, name="EmptyFrame", group="!keep_photo")
    note(L, "Space reserved.", 9.7, UP + 1.6, 0.035, 180, (0.18, 0.06), when="!keep_photo")
    L.piece("bench", 9.35, UP, 1.6, 90)


def lamb(L):
    """The office: a desk of filing boxes, a bell, and a view of the door."""
    add(L, things.box_desk(), 7.4, 0, 8.1, 0, "BoxDesk", box=(1.96, things.DESK, 0.8))
    top = things.DESK + 0.002; add(L, things.desk_things(), 7.4, top + 0.002, 8.76, 0, "DeskThings")
    add(L, things.bell(), 6.72, top, 7.86, 0, "Bell"); L.light("desk", 8.2, top, 8.3, 150, energy=0.7)
    L.node("DeskBell", (6.72, top + 0.073, 7.86), 0, name="DeskBell")
    L.piece("chair", 7.4, 0, 9.35, 0); L.piece("cabinet", 8.62, 0, 9.55, 0)
    m = Mesh()
    for x, h in ((6.6, 0.09), (6.84, 0.03), (7.95, 0.05)):   # to do, being done, done
        for k in range(int(h / 0.01)):
            m.box("paper", (0.21, 0.009, 0.29), (x, top + 0.005 + k * 0.01, 8.3), RNG.uniform(-3, 3), bevel=0.001)
    for i in range(3):
        m.box("cardboard", (0.38, 0.25, 0.32), (8.62, 1.45 + i * 0.255, 9.6), RNG.uniform(-4, 4), bevel=0.006)
    L.mesh(m, solid=False, name="Forms")
    pendant(L, 7.4, 2.2, 8.2, "kettle_b", energy=3.0)
    note(L, "RING FOR ATTENTION.\nAttention is limited.", 6.95, top + 0.063, 7.74, 0, (0.18, 0.09), "tent")
    note(L, "MR LAMB\nActing Everything", 7.4, top + 0.068, 7.72, 0, (0.24, 0.08), "tent")
    note(L, "FORMS\nA   Arrivals\nB   Departures\nC   Regrets\nD   More forms", 7.4, 1.72, 9.965, 0, (0.36, 0.38), "sign")
    note(L, "DAYS SINCE LAST INCIDENT\n0", 6.6, 1.75, 9.965, 0, (0.4, 0.26), "sign"); note(L, "(pending)", 6.6, 1.56, 9.96, 0, (0.14, 0.05))
    L.node("DominoTable", (7.4, top + 0.002, 8.08), 0, name="Dominoes")
    # With the stamp returned, nothing is safe
    for x, y, z, yaw, r in ((3.0, 2.3, 9.93, 0, 7), (8.35, 1.62, 9.95, 0, -8), (0.05, 1.45, 5.5, -90, 12), (6.35, 1.5, 0.04, 180, -10), (12.75, UP + 0.4, 0.075, 180, 5), (13.94, 1.0, 3.6, 90, -6),
                             (9.92, UP + 1.1, 9.95, 0, 15), (4.6, 0.9, 0.08, 180, -4), (7.13, 1.9, -1.5, -90, 9)):
        note(L, "APPROVED", x, y, z, yaw, (0.34, 0.12), "stamp", when="keep_stamp", roll=r)
    note(L, "APPROVED", 0.9, 0.779, 5.6, 0, (0.3, 0.1), "stamp", when="keep_stamp", pitch=-90)


def bunks(L):
    m = Mesh()
    floor(L, -7.0, 6.0, -0.1, 7.4, 0.0, mats=("wood_dark",))
    kw = dict(lower="paint_blue", upper="paint_cream", dado=1.0)
    wall(m, "x", 6.0, -7.0, -0.1, 0, 2.6, 1, holes=[(-5.2, -4.35, 0, 2.02)], **kw)
    wall(m, "x", 7.4, -7.0, -0.1, 0, 2.6, -1, holes=[(-6.6, -4.5, 0.0, 2.2), (-3.9, -1.8, 0.0, 2.2)], **kw)
    wall(m, "z", -7.0, 6.0, 7.4, 0, 2.6, 1, holes=[(6.15, 7.25, 0, 2.12)], **kw)
    wall(m, "z", -0.1, 6.0, 7.4, DOOR, 2.6, -1, lower=None)
    ceiling(m, -7.0, 6.0, -0.1, 7.4, 2.6, beams=(-5.6, -4.2, -1.4))
    for x0 in (-6.6, -3.9):   # an alcove round each pair of bunks
        floor(L, x0, 7.4, x0 + 2.1, 8.5, 0.0, mats=("wood_dark",))
        wall(m, "x", 8.5, x0, x0 + 2.1, 0, 2.2, -1, lower="paint_blue", upper="paint_blue", battens=0.35, rail=None)
        for x, s in ((x0, 1), (x0 + 2.1, -1)):
            wall(m, "z", x, 7.4, 8.5, 0, 2.2, s, lower="paint_blue", upper="paint_blue", battens=0, rail=None)
        m.span("wood_dark", (x0, 2.2, 7.4), (x0 + 2.1, 2.24, 8.5))
    m.span("paint_green", (-5.2, 0, 5.9), (-4.35, 2.02, 5.96), bevel=0.01); m.lathe("brass", [(0, 0), (0.03, 0), (0.02, 0.05), (0, 0.05)], (-4.45, 1.0, 5.96), euler(90), seg=14)
    L.mesh(m, name="Bunks")
    for x in (-5.55, -2.85):
        L.piece("bunk", x, 0, 7.93, 0)
    m = Mesh()
    for i, (x, half) in enumerate(((-6.35, 0.45), (-4.72, 0.24), (-3.6, 0.6), (-2.1, 0.35))):   # curtains, part drawn
        for k in range(int(half / 0.07)):
            m.box(("fabric_blanket", "tarp")[i // 2], (0.075, 1.95, 0.05), (x + (k if i % 2 == 0 else -k) * 0.068, 1.12, 7.46 + 0.02 * (k % 2)), (k % 2) * 30 - 15, bevel=0.02, wear=0.0, grime=0.3)
    for x0 in (-6.6, -3.9):
        m.rod("brass", (x0, 2.12, 7.46), (x0 + 2.1, 2.12, 7.46), 0.012)
    sags = lambda x: 2.385 - 0.05 * math.sin(math.pi * (-0.3 - x) / 4.1)   # washing, along the wall and out of everybody's eyes
    line = Mesh(); line.tube("rope", [(-0.08, 2.43, 6.2)] + [(x, sags(x), 6.2) for x in np.linspace(-0.3, -4.22, 14)] + [(-4.22, 2.41, 6.2)], 0.004, 5); L.mesh(line, solid=False, name="Rope")
    for i, (c, w, h) in enumerate((("fabric_white", 0.46, 0.38), ("fabric_blanket", 0.3, 0.3), ("fabric_white", 0.22, 0.24), ("fabric_blanket", 0.46, 0.38), ("tarp", 0.36, 0.42), ("fabric_white", 0.1, 0.24), ("fabric_blanket", 0.1, 0.24))):
        x = -0.8 - i * 0.55; shell.cloth(m, c, w, h, x, sags(x), 6.2, RNG.uniform(-6, 6), seed=i)
    m.box("fabric_white", (0.4, 0.09, 0.3), (-6.2, 0.63, 7.95), 90, bevel=0.04, wear=0.0)
    L.mesh(m, solid=False, name="Curtains")
    L.light("fill", -5.4, 1.0, 7.75, color="ffa458", energy=0.8, reach=2.6); pendant(L, -3.2, 2.2, 6.7, energy=2.2, reach=3.0, scale_by=0.75); pendant(L, -6.0, 2.2, 6.2, "kettle_c", energy=2.2, reach=3.0, scale_by=0.75)
    note(L, "OLWEN\nKnock. Then think.\nThen knock again.", -4.78, 1.55, 5.972, 180, (0.24, 0.15))
    note(L, "NIGHT SHIFT SLEEPING", -4.25, 1.72, 7.375, 0, (0.3, 0.08), "sign"); note(L, "NIGHT SHIFT STILL SLEEPING.\nWe have checked.", -4.2, 1.56, 7.37, 0, (0.2, 0.08))
    note(L, "This bunk:  KIT\nThat bunk:  also Kit\n(books)", -1.55, 1.6, 7.375, 0, (0.22, 0.14))
    n, _ = things.books(14); add(L, n, -3.4, 1.55, 8.2, 0, "BunkBooks")
    m = Mesh(); m.span("wood_dark", (-3.9, 1.525, 8.1), (-2.85, 1.55, 8.5), bevel=0.005); L.mesh(m, solid=False, name="BunkShelf")
    L.piece("boots", -4.1, 0, 7.2, 10, collide=False); L.piece("poster_red_amber", -2.2, 1.6, 6.02, 180, collide=False)
    note(L, "TO THE CABLE CAR", -6.96, 2.32, 6.7, -90, (0.8, 0.18), "sign")
    note(L, "CABLE CAR\nDown to the Workings.\nThree tokens. No stairs.", -6.6, 1.72, 6.02, 180, (0.44, 0.24), "sign")
    L.node("KettleSlot", (-6.6, 1.2, 6.0), 180, name="TokenSlot")
    L.node("KettleExit", (-7.0, 0, 6.7), -90, name="ToCableCar", way="down")


def radio(L):
    """Dobbs's cupboard. Dark, with a note on the curtain, until he is back in it."""
    m = Mesh()
    floor(L, -2.6, 1.3, -0.1, 3.9, 0.0, mats=("wood_dark",))
    kw = dict(lower="cardboard", upper="cardboard", battens=0, rail=None, dado=1.4)
    wall(m, "x", 1.3, -2.6, -0.1, 0, 2.5, 1, **kw); wall(m, "x", 3.9, -2.6, -0.1, 0, 2.5, -1, **kw); wall(m, "z", -2.6, 1.3, 3.9, 0, 2.5, 1, **kw)
    wall(m, "z", -0.1, 1.3, 3.9, 0, 2.5, -1, holes=[(2.0, 2.95, 0, 2.1)], **kw)
    m.span("wood_dark", (-2.6, 2.5, 1.3), (-0.1, 2.54, 3.9))
    for i in range(6):   # egg boxes on the ceiling, for the acoustics
        for k in range(6):
            m.lathe("cardboard", [(0.17, 0), (0.06, -0.09), (0, -0.09)], (-2.4 + i * 0.4, 2.5, 1.5 + k * 0.42), euler(0), seg=4)
    m.span("wood", (-2.6, 0.72, 1.32), (-1.95, 0.76, 3.88), bevel=0.008)
    for z in (1.4, 3.8):
        m.span("wood_dark", (-2.55, 0, z - 0.04), (-2.0, 0.72, z + 0.04))
    L.mesh(m, name="Cupboard")
    L.piece("radio", -2.3, 0.76, 1.75, -90, 0.6, collide=False); L.piece("monitor", -2.35, 0.76, 3.5, -115, collide=False)
    add(L, things.tape_deck(), -2.28, 0.76, 2.2, -90, "TapeDeck"); add(L, things.receiver(), -2.17, 0.76, 2.643, -90, "Receiver"); add(L, things.stool(0.48), -1.45, 0, 1.75, 0, "Stool")
    m = Mesh()
    for i in range(16):
        m.box("cardboard" if i % 3 else "paint_red", (0.025, 0.19, 0.19), (-2.48, 1.5, 1.45 + i * 0.032), euler(0, 0, 2), bevel=0.002)
    m.span("wood", (-2.6, 1.37, 1.35), (-2.36, 1.4, 3.85))
    for i in range(7):
        m.lathe("steel", [(0, 0), (0.09, 0), (0.09, 0.014), (0, 0.014)], (-2.47, 1.4 + i * 0.016, 2.3), seg=24)
    L.mesh(m, solid=False, name="Tapes")
    pendant(L, -1.6, 2.2, 2.6, "dobbs", energy=2.6, reach=2.8, scale_by=0.75); L.light("screen", -2.0, 1.1, 3.4, group="dobbs"); L.light("fill", -1.4, 1.3, 2.6, color="ff9a50", energy=0.8, reach=2.6, group="dobbs")
    curtain = Mesh()
    for k in range(13):
        curtain.box("fabric_blanket", (0.05, 1.98, 0.08), (0.01 + 0.02 * (k % 2), 1.06, 2.03 + k * 0.072), (k % 2) * 30 - 15, bevel=0.02, wear=0.0, grime=0.3)
    L.mesh(curtain, solid=False, name="Curtain", group="!saved_dobbs")
    L.node("Blocker", (0.0, 1.05, 2.48), name="CurtainBlock", size=[0.2, 2.1, 0.95], groups=["!saved_dobbs"])
    drawn = Mesh()
    for k in range(5):
        drawn.box("fabric_blanket", (0.05, 1.98, 0.06), (0.02 + 0.03 * (k % 2), 1.06, 2.0 + k * 0.035), (k % 2) * 40 - 20, bevel=0.02, wear=0.0, grime=0.3)
    L.mesh(drawn, solid=False, name="CurtainOpen", group="saved_dobbs")
    note(L, "ON AIR\n\nBack in ten minutes.  D.", 0.06, 1.55, 2.48, -90, (0.24, 0.17), when="!saved_dobbs")
    note(L, "143 days", 0.06, 1.42, 2.52, -90, (0.1, 0.045), "tape", when="!saved_dobbs")
    note(L, "ON AIR", 0.05, 2.25, 2.48, -90, (0.42, 0.14), "lit", when="saved_dobbs")
    note(L, "Eleven minutes.\nLet us not make a thing of it.  D.", -2.56, 1.95, 2.6, -90, (0.26, 0.1), when="saved_dobbs")


def landing(L):
    """Outside: cold, wet, concrete, so that inside is inside."""
    m = Mesh()
    m.span("concrete", (0.8, -0.2, 10.0), (5.2, 0.0, 14.8), grime=0.7)
    kw = dict(lower="paint_teal", upper="concrete", battens=0, rail=None, dado=1.3, grime=0.8, frame="steel_dark")
    wall(m, "x", 10.2, 0.8, 5.2, 0, 3.2, 1, holes=[(2.35, 3.65, 0, 2.12)], **kw)
    wall(m, "x", 14.7, 0.8, 5.2, 0, 3.2, -1, holes=[(1.6, 4.4, 0, 2.72)], **kw)
    wall(m, "z", 0.8, 10.2, 14.7, 0, 3.2, 1, **kw); wall(m, "z", 5.2, 10.2, 14.7, 0, 3.2, -1, **kw)
    m.span("concrete", (0.8, 3.2, 10.1), (5.2, 3.3, 14.8), grime=0.8)
    for x in (2.35, 3.65):
        m.span("steel_dark", (x - 0.04, 0, 9.98), (x + 0.04, 2.12, 10.22))
    m.span("steel_dark", (2.31, 2.12, 9.98), (3.69, 2.2, 10.22)); m.span("steel_dark", (2.35, -0.01, 9.98), (3.65, 0.012, 10.22))
    m.tube("steel_galv", [(0.95, 2.8, 14.7), (0.95, 2.8, 10.6), (0.95, 2.8, 10.2)], 0.09, 12); m.tube("rust", [(5.05, 2.95, 14.7), (5.05, 2.95, 10.2)], 0.06, 10)
    L.mesh(m, name="Landing")
    L.piece("lift_gate", 3.0, 0, 14.75); L.piece("lift_gate_bars", 3.0, 0, 14.75); L.piece("lift_cage", 3.0, 0, 16.9, 0, collide=False)
    L.colliders.append(((1.4, 0, 14.72), (4.6, 2.8, 14.85)))
    L.light("caged", 4.3, 3.2, 12.4, energy=1.4, color="b8c8c0", style="flicker"); L.light("emergency", 1.1, 2.6, 13.6, -90, energy=0.5); L.light("fill", 3.0, 2.5, 12.6, color="a9c0c8", energy=1.3, reach=6); L.light("fill", 1.5, 1.4, 11.3, color="ffd0a0", energy=0.5, reach=1.8)
    L.effect("drip", 1.6, 3.1, 12.8, (0.6, 3.0, 0.6)); L.decal("stain", 1.6, 0.0, 12.8, (1.6, 1.6)); L.decal("rust_run", 5.18, 2.2, 13.2, (0.9, 1.5), "e")
    L.decal("claw", 3.9, 1.3, 10.22, (0.8, 0.9), "n"); L.decal("tally_many", 0.83, 2.35, 12.2, (0.9, 0.7), "w")
    L.piece("barrel_teal", 1.3, 0, 14.2, 20); L.piece("set_luggage_c", 0.84, 0, 12.4, -90); L.piece("set_drying_b", 5.17, 0, 12.4, 90); L.piece("vending", 1.4, 0, 10.65, 180)
    note(L, "CANTEEN 2", 3.0, 2.42, 10.235, 180, (1.0, 0.26), "sign")
    note(L, "LIFT\nUp and down.\nNever at the same time.", 4.8, 1.62, 14.665, 0, (0.36, 0.2))
    L.node("KettleDoor", (3.0, 0, 10.1), 180, name="FrontDoor")


def lived_in(L):
    """Five months of five people. Sets from lived.py, then what hangs on the walls."""
    def pic(name, x, y, z, yaw, when=""):
        L.piece(name, x, y, z, yaw, collide=False, group=when)
    for x, z, yaw in ((3.1, 2.9, 0), (5.9, 2.9, 180), (3.9, 5.6, 180), (6.5, 5.6, 0)):
        L.set(lived.supper_over, x, 0, z, yaw, when="" if x > 6 else "stage>=2")
    L.set(lived.pantry, 0.92, 0, -0.95, -90); L.set(lived.keep_warm, 8.55, 0, -0.75, 90)
    L.set(lived.reading, 9.5, UP, 3.3, 30); L.set(lived.reading, 13.72, UP, 5.2, 200); L.set(lived.reading, -3.0, 0, 7.15, 80)
    L.set(lived.greens, 13.45, UP, 9.3, 0); L.set(lived.greens, 0.45, 0, 5.35, -90)
    L.set(lived.fixing_radio, -2.25, 0.76, 3.0, 90)
    L.piece("set_tea_b", 10.05, UP, 8.55, 90); L.piece("set_notices_a", -3.4, 1.55, 6.02, 180, collide=False); L.piece("set_notices_b", 11.98, UP + 1.6, -1.35, 90, collide=False)
    # Round the window: things to look at while not looking out
    for i, (name, dz) in enumerate((("plant_pots", 5.72), ("bottle", 6.15), ("photo_frame", 6.5), ("tin", 6.75), ("shell_cluster", 7.05))):
        L.piece(name, 13.86, 1.17, dz, 90 + i * 9, {"plant_pots": 0.34, "shell_cluster": 0.35}.get(name, 0.9), collide=False)
    pic("photo_frame", 0.32, 1.405, 9.11, -70); pic("photo_frame", 13.62, UP + 1.33, 1.25, 80); pic("sketchbook", 13.6, UP + 1.33, 1.72, 60); pic("pressed_plants", 13.97, 1.95, 9.05, 90); pic("washing_line", 7.95, 2.62, 0.62, 0)
    pic("sketchbook", 12.62, UP + 0.455, 7.05, 30); pic("vance_rug", 7.95, 0.0, 1.3, 0)
    # Kit's three theories, one a visit, under the bookshelf. Each is crossed out by the next
    for i, (text, when) in enumerate((("THE THUMP\n\nSecret railway.\nEvery 9 seconds.\nQ.E.D.", "stage>=1"), ("THE THUMP\n\nNot a railway.\nVery big clock.\nQ.E.D.", "stage>=2"), ("THE THUMP\n\nNot a clock.\nWaterwheel, 31 m.\nQ.E.D.", "stage>=3"))):
        note(L, text, 13.955, 2.14, 2.5 + i * 0.52, 90, (0.44, 0.34), "sign", when=when)
        if i < 2:
            m = Mesh(); z = 2.5 + i * 0.52
            m.beam("paint_red", (13.94, 1.99, z - 0.19), (13.94, 2.29, z + 0.19), (0.014, 0.003), up=(1, 0, 0), bevel=0.0005); m.beam("paint_red", (13.94, 2.29, z - 0.19), (13.94, 1.99, z + 0.19), (0.014, 0.003), up=(1, 0, 0), bevel=0.0005)
            L.mesh(m, solid=False, name="CrossedOut", group=f"stage>={i + 2}")
    L.piece("chair", 8.35, 0, 0.95, 35, group="saved_anselm")
    # Anselm knits. By the third visit he has been at the chairs
    m = Mesh()
    for i, (x, z) in enumerate(((3.0, 2.22), (5.4, 3.58), (4.2, 4.92), (6.2, 6.28))):
        m.box(("fabric_blanket", "paint_mustard", "fabric_white", "paint_teal")[i], (0.42, 0.03, 0.34), (x, 0.485, z), RNG.uniform(-9, 9), bevel=0.012, wear=0.0)
    m.lathe("paint_mustard", [(0.0, 0.0), (0.17, 0.0), (0.18, 0.05), (0.12, 0.17), (0.02, 0.22), (0, 0.22)], (3.6, 1.03, -0.12), seg=20)   # a cosy
    L.mesh(m, solid=False, name="Knitting", group="saved_anselm")
    m = Mesh()
    for i in range(5):
        m.rock(("fabric_blanket", "paint_mustard", "fabric_white", "paint_teal", "fabric_blanket")[i], 0.055, (12.2 + 0.09 * i, UP + 0.06, 5.0 + 0.05 * (i % 2)), seed=i + 3, detail=2, rough=0.05, facet=0.0)
    m.lathe("wood", [(0, 0), (0.2, 0), (0.25, 0.2), (0.24, 0.2), (0.19, 0.02)], (12.35, UP, 4.72), seg=16); L.mesh(m, solid=False, name="WoolBasket", group="keep_wool")
    # Tide marks, spills and forty years of boots
    for x, z, w in ((3.0, 8.6, 2.2), (4.4, 1.0, 2.6), (8.0, 0.6, 1.6), (6.0, 4.3, 1.8)):
        L.decal("stain", x, 0.02, z, (w, w * 0.8), roll=RNG.uniform(0, 360))
    L.decal("tally_many", 0.03, 2.35, 5.2, (0.9, 0.5), "w"); L.decal("chalk_goodnight", -5.9, 1.8, 6.02, (0.7, 0.4), "n"); L.decal("chalk_lights", 11.98, UP + 1.5, -1.2, (0.6, 0.4), "e")
    note(L, "GROWTH CHART\n(peas)", 0.03, 1.15, 5.35, -90, (0.2, 0.1)); note(L, "Please water.\nPlease do not talk\nabout the sun.", 13.45, UP + 1.32, 9.965, 0, (0.22, 0.15))


def holding_out(L):
    """What five months down here have come to (docs/levels/kettle_look.md). Each thing for a reason, and beside the ways to walk."""
    rng = np.random.default_rng(5)
    # A bed where the warmth is: two benches by the boiler
    for x in (8.47, 8.78):
        L.piece("bench", x, 0, 2.5, 90)
    add(L, things.bedding(), 8.62, 0.47, 2.5, 0, "Bed", box=(0.62, 0.16, 1.96))
    # Odd socks and tea cloths, along the beam to the steps
    m = Mesh(); a, b = np.array((8.97, 2.62, 0.0)), np.array((8.97, 2.62, 3.92))
    at = lambda t: a + (b - a) * t - np.array((0, 0.32 * t * (1 - t), 0))
    m.tube("rope", [at(t) for t in np.linspace(0, 1, 16)], 0.004, 5)
    wool = ("fabric_white", "paint_mustard", "tarp", "paint_teal", "fabric_blanket", "leather")
    for i, t in enumerate((0.09, 0.13, 0.2, 0.24, 0.44, 0.48, 0.55, 0.595, 0.64, 0.86, 0.9)):
        things.sock(m, wool[(i * 5 + i // 4) % 6], at(t), rng.uniform(-8, 8), 0.2 + 0.03 * (i % 3))
    for t, mat, w, h in ((0.34, "fabric_white", 0.44, 0.4), (0.75, "tarp", 0.5, 0.46)):
        x, y, z = at(t); shell.cloth(m, mat, w, h, x, y + 0.004, z, 90, seed=int(t * 100))
    for t in (0.31, 0.68):   # held up to the beam on the way
        x, y, z = at(t); m.rod("rope", (x, y, z), (x, TOP - 0.255, z), 0.004)
    L.mesh(m, solid=False, name="Socks")
    # The ceiling drips: two buckets and a pan
    m = Mesh()
    for x, z, turn in ((0.5, 3.72, 20), (0.86, 3.5, 75)):
        m.merge(things.bucket(), (x, 0, z), turn)
    m.lathe("copper", [(0, 0), (0.12, 0), (0.135, 0.08), (0.131, 0.08), (0.116, 0.005), (0, 0.005)], (0.42, 0, 4.1), seg=24)
    m.box("fabric_white", (0.42, 0.012, 0.3), (0.86, 0.006, 3.92), 24, bevel=0.005, wear=0.0, grime=0.7)
    L.mesh(m, solid=False, name="Buckets"); L.colliders.append(((0.34, 0, 3.34), (1.02, 0.29, 3.88)))
    L.effect("drip", 0.5, TOP - 0.05, 3.72, (0.1, 2.8, 0.1)); L.decal("stain", 0.55, TOP, 3.7, (1.3, 1.0), "up"); L.decal("stain", 0.62, 0.02, 3.75, (1.2, 1.0), roll=70)
    # What there is left to eat, and the count of it
    for x, y, z, yaw in ((0.32, 0, 0.42, 90), (0.31, 0.45, 0.43, 93), (0.33, 0, 1.12, 86)):
        L.piece("crate_wood_small", x, y, z, yaw)
    for i in range(11):
        L.piece("tin", 0.17 + 0.1 * (i % 4), 0.9, 0.24 + 0.1 * (i // 4), rng.uniform(0, 360), collide=False)
    for i in range(5):
        L.piece("tin", 0.2 + 0.1 * (i % 3), 0.45, 0.98 + 0.1 * (i // 3), rng.uniform(0, 360), collide=False)
    note(L, "TINS\n\n412\n371\n330\n288", 0.03, 1.42, 0.45, -90, (0.3, 0.52), "slate")
    m = Mesh()
    for y in (1.475, 1.405, 1.335):
        m.beam("fabric_white", (0.0235, y - 0.012, 0.36), (0.0235, y + 0.012, 0.54), (0.006, 0.002), up=(1, 0, 0), bevel=0.0005)
    L.mesh(m, solid=False, name="CrossedOut")
    # By the armchair: a shirt half mended, and the basket it came out of
    add(L, things.mending(), 12.75, UP + 0.462, 7.1, -50, "Mending")
    m = Mesh(); m.lathe("wood", [(0, 0), (0.13, 0), (0.17, 0.17), (0.16, 0.17), (0.12, 0.02), (0, 0.02)], (13.5, UP, 6.88), seg=18)
    for i in range(5):
        m.rock(wool[i], 0.055, (13.44 + 0.07 * (i % 3), UP + 0.15 + 0.03 * (i // 3), 6.83 + 0.09 * (i // 2)), seed=i + 11, detail=2, rough=0.08, squash=(1.2, 0.8, 0.8), facet=0.0)
    L.mesh(m, solid=False, name="MendingBasket")
    # Only for whoever turns round: what the door is barred with at night, and a vent that somebody has seen to
    m = Mesh()
    for x, w in ((2.0, 0.055), (2.085, 0.05), (2.17, 0.055)):
        m.beam("steel_dark", (x, 0.0, 9.62), (x + 0.01, 1.68, 9.93), (w, 0.022), up=(0, 0, 1), bevel=0.004, grime=0.3)
    m.beam("wood", (1.91, 0.0, 9.5), (1.915, 1.86, 9.89), (0.1, 0.1), up=(0, 0, 1), bevel=0.01, grime=0.4); m.box("wood_dark", (0.2, 0.07, 0.16), (1.91, 1.8, 9.86), euler(12), bevel=0.01)
    for x in (2.27, 3.8):
        for y in (0.3, 0.72, 1.36):
            m.span("steel_dark", (x - 0.035, y - 0.05, 9.9), (x + 0.035, y - 0.035, 10.0), bevel=0.004); m.span("steel_dark", (x - 0.035, y - 0.05, 9.9), (x + 0.035, y + 0.04, 9.912), bevel=0.004)
    L.mesh(m, solid=False, name="Bars")
    add(L, things.stuffed_vent(), 0.68, 2.5, 9.985, 0, "StuffedVent")


def staff(L):
    m = Mesh(); y = UP
    floor(L, 10.0, -8.0, 12.0, -0.1, y, how=checker, size=0.4, a="lino_green", b="lino_cream")
    kw = dict(lower="paint_green", upper="paint_cream", battens=0.8, frame="steel_dark")
    wall(m, "z", 10.0, -8.0, -0.1, y, 2.95, 1, **kw); wall(m, "z", 12.0, -8.0, -0.1, y, 2.95, -1, **kw)
    wall(m, "x", -8.0, 10.0, 12.0, y, 2.95, 1, holes=[(10.25, 11.35, y, y + 2.12)], **kw); wall(m, "x", -0.1, 10.0, 12.0, y, 2.95, -1, holes=[(10.2, 11.4, y, y + 2.1)], **kw)
    ceiling(m, 10.0, -8.0, 12.0, -0.1, 2.95, beams=(-6.4, -4.3, -2.2), along="x", size=(0.14, 0.1))
    m.tube("copper", [(10.09, 2.75, -8.03), (10.09, 2.75, -0.07)], 0.035, 10); m.tube("steel_galv", [(10.08, 2.62, -8.03), (10.08, 2.62, -0.07)], 0.025, 8)
    for z in (-7.0, -5.2, -3.4, -1.4):   # brackets
        m.span("steel_dark", (9.99, 2.56, z - 0.02), (10.012, 2.8, z + 0.02), bevel=0.002)
        for y1, x1 in ((2.594, 10.115), (2.714, 10.135)):
            m.span("steel_dark", (10.0, y1 - 0.012, z - 0.015), (x1, y1 + 0.002, z + 0.015), bevel=0.002)
    L.mesh(m, name="Staff")
    pendant(L, 10.8, 2.72, -1.6, energy=3.4, reach=3.6, scale_by=0.75); pendant(L, 10.8, 2.72, -5.8, "kettle_b", energy=3.2, reach=3.6, scale_by=0.75)
    L.light("fill", 10.8, 1.7, -7.2, color="8fb0c8", energy=0.6, reach=3.4)
    L.piece("locker", 10.29, y, -3.4, -90); L.piece("locker", 10.29, y, -4.7, -90); L.piece("helmet", 10.3, y + 1.83, -3.2, 60, collide=False); L.piece("poster_tidy_shaft", 11.98, y + 1.55, -2.9, 90, collide=False)
    L.piece("sign_days", 11.98, y + 1.6, -4.6, 90, collide=False); L.piece("crate_wood_small", 11.68, y, -7.62, 90)
    note(L, "TO THE HEIGHTS\nHats on. Hold everything.", 10.8, y + 2.24, -7.965, 180, (0.9, 0.16), "sign")
    note(L, "STAFF ONLY\n(we are all staff now)", 10.8, UP + 2.23, 0.035, 180, (0.6, 0.18), "sign")
    note(L, "Umbrella: do not.\nWe have lost two umbrellas\nand Umbrella Dave.", 11.965, y + 1.4, -7.0, 90, (0.24, 0.16))
    note(L, "HALDEN HEIGHTS\nUpstairs for games\nand prizes", 11.68, y + 1.62, -7.965, 180, (0.5, 0.27), "sign")
    L.node("KettleExit", (10.8, y, -8.0), 180, name="ToHeights", way="up")


def window_shaft(L):
    """What the round window looks into: the great shaft, with other people's lights in it."""
    L.shaft(22.5, 6.4, 5.4, -16, 13, flesh=0.0, wet=0.6)
    L.carve_box((14.25, 1.0, 5.3), (18.5, 3.1, 7.5)); L.window((13.3, 0.4, 4.9), (14.3, 3.4, 7.9))
    m = Mesh()
    for z in (4.6, 8.2):
        m.tube("steel_dark", [(20.0, -16, z), (20.0, 13, z)], 0.11, 8)
        for y in range(-14, 13, 2):
            m.beam("steel_dark", (20.0, y, z), (16.9, y + 0.72, z), (0.15, 0.15))
    rope = Mesh(); rope.tube("steel", [(21.6, -17.5, 6.4), (21.6, 15, 6.4)], 0.025, 6); L.mesh(rope, solid=False, name="Rope")
    for y, z in ((3.6, 3.0), (3.6, 4.4), (-1.0, 8.6), (6.4, 8.9), (-5.5, 5.0), (0.8, 5.4), (0.8, 6.8), (-1.0, 4.0), (2.4, 8.0), (-2.6, 6.2), (3.6, 7.0)):   # windows across the way, some still lit
        x = 26.9 if z == 3.0 else 27.35   # the wall comes round sooner there
        m.box("window_lit" if y != 3.6 or z < 4 else "window_dark", (0.2, 0.9, 0.7), (x, y, z), bevel=0.01); m.box("steel_dark", (1.5, 1.06, 0.86), (x + 0.7, y, z), bevel=0.02)
    L.mesh(m, solid=False, name="ShaftWorks")
    L.light("shaft", 22.5, 12.5, 6.4, reach=30, energy=26); L.light("fill", 20.0, 3.4, 9.2, color="8fb4d0", energy=2.0, reach=11); L.light("fill", 24.5, 0.0, 4.0, color="ff9a4a", energy=1.4, reach=9)
    L.light("caged", 19.0, 4.6, 4.7, energy=2.6); L.light("amber", 23.0, -11, 6.4, energy=4.0, reach=12)
    L.effect("fog", 22.5, -10, 6.4, (10, 6, 10), amount=0.2); L.effect("drip", 21.0, 12, 5.0, (3, 24, 3))
    L.scatter("stalactite", 0.05, up=(-1, -0.7), scale=(0.6, 1.4)); L.scatter("fungus_shelf", 0.05, up=(-0.3, 0.3), align=1.0, scale=(0.8, 1.6))
    L.node("PalePasser", (20.8, 2.0, 6.4), name="Pale")


def car_shaft(L):
    """Behind the west door: a few boards, the cable car of the Heights, and the way it goes, down through the rock to the Workings."""
    import rides
    m = Mesh(); x0, z0, z1 = -9.05, 5.0, 8.4
    floor(L, x0, z0, -7.12, z1, 0.0, mats=("wood_dark",))
    kw = dict(lower="paint_red", upper="paint_cream", dado=1.0, battens=0)
    wall(m, "x", z0, x0, -7.12, 0, 2.9, 1, **kw); wall(m, "x", z1, x0, -7.12, 0, 2.9, -1, **kw)
    wall(m, "z", -7.12, z0, z1, 0, 2.9, -1, holes=[(6.15, 7.25, 0, 2.12)], **kw)
    ceiling(m, x0, z0, -7.12, z1, 2.9, beams=())
    m.span("wood_dark", (x0 - 0.06, -0.3, z0), (x0, 0.0, z1), bevel=0.01)
    L.mesh(m, name="CarHall")
    L.light("fill", -8.0, 2.2, 6.7, color="ffb068", energy=1.6, reach=4.0); pendant(L, -8.05, 2.5, 7.75, energy=2.6, reach=3.4, scale_by=0.75)
    # The rock: room for the car, then down at the slope of its rope
    # and under it, since the back of the car hangs level over ground that rises. The boards stand in the open as far as the door.
    L.carve_box((-14.0, -4.4, 4.3), (-9.15, 5.6, 9.1)); L.carve_box((-9.5, -0.4, 4.8), (-7.06, 3.1, 8.6)); L.doorway((-7.6, -0.6, 5.7), (-6.4, 2.5, 7.7)); L.window((-8.0, -1.2, 4.0), (-6.2, 3.9, 9.4))
    L.tunnel([(-13.0, -3.4, 6.7), (-16.0, -5.7, 6.7), (-25.0, -12.4, 6.7), (-34.0, -19.0, 6.7)], radius=3.8, floor=3.2, rough=0.4, wet=0.5)
    m = Mesh()
    slope = lambda x: -0.75 * (-11.1 - x)
    for z in (6.1, 7.3):
        m.tube("steel", [(-8.7, 5.2, z), (-11.1, 4.62, z)] + [(x, slope(x) + 4.62, z) for x in (-20.0, -30.0, -42.0)], 0.03, 6)
    L.mesh(m, solid=False, name="Rope"); m = Mesh()
    for x in (-14.6, -19.0, -23.4):   # frames, with a lamp on each
        y = slope(x)
        for z in (4.35, 9.05):
            m.beam("steel_dark", (x, y - 3.4, z), (x, y + 5.1, z), (0.2, 0.2))
        m.beam("steel_dark", (x, y + 5.0, 2.4), (x, y + 5.0, 11.0), (0.2, 0.24))
        L.light("caged", x + 0.1, y + 3.2, 4.35, energy=3.0, reach=8, color="ffb860")
    L.mesh(m, solid=False, name="CarFrames")
    L.light("fill", -26.0, -8.0, 6.7, color="a9c8e8", energy=2.4, reach=9); L.effect("fog", -28.0, -12.0, 6.7, (8, 7, 7), amount=0.3)
    rides.car(L)
    L.node("HeightsCableCar", (-11.1, 0, 6.7), 90, name="CableCar", travel=(0, -9.75, -13.0), speed=3.4)


def people(L):
    def who(name, x, y, z, yaw, when="", **kw):
        L.node("Survivor", (x, y, z), yaw, name=name.capitalize(), who=name, **({"groups": [when]} if when else {}), **kw)
    who("olwen", *COOK, 180, turn=12)
    who("kit", 13.05, UP, 4.80, 0, turn=60)   # at the end of the desk, drawing on its flap: near edge 0.28 m away
    who("lamb", 7.4, 0, 8.76, 0, turn=25)     # the desk's edge is 0.26 m before him
    who("dobbs", -1.65, 0, 2.75, 90, "saved_dobbs", turn=150)   # the bench 0.3 m before him, his dial under his fingers
    who("anselm", 8.35, 0, 0.95, 35, "saved_anselm", seated=True)
    who("tully", 11.95, UP, 0.75, -75, turn=170, section="jukebox", pastime="idle", shyness=3.0)


def routes(L):
    L.start(3.0, 0, 13.3, 0)
    # Where each visit arrives. Saved as soon as the player stands there.
    L.checkpoint("StopDoor", 3.0, 0, 8.9, 0, (1.6, 2.4, 1.2)); L.checkpoint("StopStaff", 10.8, UP, -6.6, 180, (1.4, 2.2, 1.6)); L.checkpoint("StopCar", -8.4, 0, 6.7, -90, (0.9, 2.2, 1.6)); L.checkpoint("StopHoist", 2.5, 0, -2.5, -90, (1.0, 2.2, 1.0))
    L.zone("Kettle", (-7, -0.2, -8), (14, 3.4, 10), "", music="calm", ambience="amb_kettle"); L.zone("Outside", (0.8, -0.2, 10.4), (5.2, 3.4, 14.8), "", music="silence", ambience="amb_station")
    for label, x, y, z in (("hatch", 3.6, 0, 0.8), ("boiler", 8.0, 0, -0.5), ("snug", 11, UP, 5), ("jukebox", 12.5, UP, 1.4), ("oche", 11.4, UP, 7.5), ("Lamb", 7.4, 0, 7.2), ("bunks", -4, 0, 6.7), ("cable car", -6.4, 0, 6.7),
                           ("heights", 10.8, UP, -7.4), ("hoist", 2.5, 0, -2.5), ("window", 13.2, UP, 4.6)):
        L.mark(label, x, y, z)


def views(L):
    v = L.view
    v("arrive", (3.0, 1.62, 8.9), (4.9, 1.2, 2.0), 75); v("hatch", (3.6, 1.62, 1.9), (3.6, 1.3, -1.6), 60); v("whole", (0.5, 2.4, 9.5), (8.5, 0.9, 2.5), 78)
    v("snug", (9.6, UP + 1.62, 5.0), (13.6, UP + 1.0, 2.6), 72); v("window", (11.0, UP + 1.55, 5.4), (14.0, 1.95, 6.5), 55); v("outlook", (13.0, 1.95, 6.4), (20.0, 1.7, 6.5), 60); v("jukebox", (11.2, UP + 1.6, 3.0), (12.7, UP + 0.8, 0.4), 60)
    v("darts", (11.4, UP + 1.62, 7.0), (11.8, UP + 1.6, 10.0), 62); v("lamb", (6.6, 1.62, 6.6), (7.6, 1.05, 9.4), 62); v("boiler", (7.6, 1.6, 2.4), (8.0, 1.1, -1.5), 62)
    v("tables", (1.2, 1.5, 7.4), (6.5, 0.8, 3.2), 65); v("mugs", (1.0, 1.62, 1.7), (0.95, 1.75, 0.0), 60); v("bunks", (-0.6, 1.62, 6.7), (-6.5, 1.2, 6.9), 65); v("cupboard", (0.9, 1.6, 2.9), (-2.4, 1.1, 2.5), 60)
    v("landing", (3.2, 1.62, 14.2), (3.0, 1.35, 10.1), 68); v("staff", (10.8, UP + 1.62, -1.0), (10.8, UP + 1.3, -8.0), 65); v("kitchen", (6.2, 1.62, -1.6), (2.2, 1.1, -2.6), 70); v("from_snug", (12.0, UP + 1.62, 8.2), (3.0, 0.8, 2.0), 72)
