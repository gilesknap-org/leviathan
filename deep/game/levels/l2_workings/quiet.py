"""The two quiet puzzles (docs/PUZZLES.md) and what hangs on the first: the tubs that stand on the Sump incline until the switchyard is sorted."""
import math

import numpy as np

import crews
import holds
import parts as P
import yardfloor
from dress import sign
from solids import Mesh

YARD = (39.8, 0.0, 47.0)                    # its door; -Z of -90 is east
POST = (-1.0, 0.2, -38.0)


def rock(L):
    L.tunnel([(22, 0, 37), (31, 0, 42), (36, 0, 46)], radius=2.6, wet=0.3); L.chamber((35.4, 1.8, 47), (3.6, 3.2, 4.6), floor=0, wet=0.3)     # rock closes round the door
    L.tunnel([(-1, 0.2, -29), (-1.6, 0.2, -33), (-1, 0.2, -36.8)], radius=1.35, wet=0.6, flesh=0.1)


def build(L):
    L.puzzle("switchyard", *YARD, -90, lamp=False); L.light("caged", 38.1, 2.75, 48.7, color="ffc04a", energy=3.4, reach=8, priority=1)     # the lamp, clear of the rock
    L.carve_box((37.6, -0.02, 45.85), (39.0, 2.7, 48.15))        # level to the door: the cave leaves a lip of rock across it
    L.puzzle("post_2", *POST, 0)
    for name, lo, hi in (("SillSwitchyard", (38.7, -0.3, 46.0), (39.56, -0.003, 48.0)), ("SillPost", (-2.0, -0.1, -37.76), (0.0, 0.197, -36.9))):
        s = Mesh(); s.span("steel_dark", lo, hi, bevel=0.004); L.mesh(s, name=name)      # PuzzleRoom lays its own only over a wider gap than these
    m = Mesh()
    sign(m, "w_switch", 23.6, 2.55, 36.2, 20); sign(m, "w_switch", 38.2, 2.85, 47.0, 90, scale=0.9); sign(m, "n_incline", 13.4, 1.5, 38.0, 10, posts=1.5)
    k = Mesh()
    for x in (-1.3, 1.3):
        k.beam("wood_dark", (x, -0.4, 0.1), (x, 3.1, 0.1), (0.18, 0.18), grime=0.4)
    k.beam("wood_dark", (-1.4, 3.0, 0.1), (1.4, 3.0, 0.1), (0.12, 0.12), grime=0.4); m.merge(k, (23.6, 0, 36.2), 20)
    L.mesh(m, solid=False, name="QuietSigns")
    L.mesh(holds.bedded(L, yardfloor.SWITCHYARD, 4), solid=False, name="TrackSwitchyard")
    # Three full tubs at the head of the incline, and the props that were on them wedged down both sides. barrier.gd takes them away.
    yaw, slope = 188.0, 0.171; a = np.array((16.1, -0.12, 39.6)); d = np.array((0.139, -slope, 0.99)); load = Mesh(); rng = np.random.default_rng(4); side = np.array((0.99, 0, -0.139))
    for k in range(3):
        c = a + d * (1.1 + 2.3 * k); g = np.interp([c[2] - 0.7, c[2] + 0.7], *holds.LINES[2][:, (2, 1)].T); c[1] = g.mean() - 0.02      # wheels astride the rails, and leaning as they do
        L.node("Node3D", c, yaw, pitch=math.degrees(math.atan2(g[1] - g[0], 1.4)), name=f"Tub{k}", mesh="minecart_ore")
        for row, n in enumerate((8, 7, 6, 4)):
            for i in range(n):
                o = (i - (n - 1) / 2) * 0.62 * (1.0 if row < 3 else 0.6)
                if row < 3 and abs(o) < 0.8:
                    continue
                q = c + side * o + (0, 0.2 + row * 0.55 + (0.35 if row == 3 else 0), 0); j = rng.uniform(-0.15, 0.15, 3) * (1, 0, 1)
                load.rod(["wood", "wood_dark", "wood_wet"][rng.integers(3)], q - d * 1.15 + j, q + d * 1.15 + j[::-1], 0.15, 9, grime=0.35)
        for e in (-0.75, 0.75):                      # the crib they lie on: uprights each side, a bearer under every row
            f = c + d * e
            for s in (-1, 1):
                for o in (0.76, 2.36):
                    q = f + side * o * s; load.beam("wood_wet", (q[0], holds.foot(L, q[0], q[1] + 0.2, q[2]), q[2]), q + (0, 2.02 if o < 1 else 1.3, 0), (0.12, 0.12), grime=0.4)
                for row in range(3):
                    load.beam("wood_dark", f + side * 0.7 * s + (0, 0.035 + row * 0.55, 0), f + side * 2.42 * s + (0, 0.035 + row * 0.55, 0), (0.1, 0.1), grime=0.4)
            load.beam("wood_dark", f - side * 0.95 + (0, 2.0, 0), f + side * 0.95 + (0, 2.0, 0), (0.1, 0.12), grime=0.4)
    L.mesh(load, solid=False, name="TubLoad")
    mid = a + d * 3.4
    L.node("Barrier", tuple(mid - (0, 0.6, 0)), yaw, name="InclineTubs", flag="puzzle_switchyard", size=(6.4, 4.8, 6.4), shown="TubLoad", prompt="PushTubs")
    L.node("Interactable", tuple(a + (0, 1.2, -0.6)), 0, name="PushTubs", verb="Push", needs_flag="puzzle_switchyard", locked_text="Use the Switchyard engine to move the trucks", extra_reach=0.6)
    L.node("ObjectiveMarker", (38.0, 1.5, 47), name="BearingSwitchyard", when_flag="l2_seen_yard", until_flag="puzzle_switchyard", hush_flag="l2_carrying")
    # Sealed while there is a fight in the yard: nothing follows anybody in here. See l2_workings.gd
    L.node("Door", (39.3, 0, 47), -90, name="SwitchyardDoor", size=(2.3, 2.7, 0.14), slide=(2.2, 0, 0))
    # The culvert is bolted from the Sump side, so the back stair is a way out and not a way in
    L.mesh(P.bars((-6.3, 25.0), (-1.9, 24.4), 4.4, -9.8), solid=False, name="CulvertBars")
    L.node("Barrier", (-4.1, -9.8, 24.7), 8, name="CulvertGate", flag="l2_culvert", size=(5.0, 4.6, 0.3), shown="CulvertBars", prompt="CulvertBolt")
    L.node("Interactable", (-4.1, -8.4, 25.1), 188, name="CulvertBolt", verb="Draw the bolt", needs_flag="l2_fuse_sump", locked_text="Take the Sump fuse first", extra_reach=0.6)
    # A yellow lamp across the Bore, seen from the yard long before there is a way to it
    L.light("caged", 1.0, 2.9, -18.4, color="ffc04a", energy=4.0, reach=9, priority=1); L.light("caged", -1.4, 2.7, -34, color="ffc04a", energy=2.2, reach=6, shadow="off")
    L.link((0, 0, 3.3), (0.1, 0.2, -19.8), both=True, kind="jump", enemies=False)
    L.set(crews.nook, -3.0, 0.2, -30.4, 60, ground=True)
