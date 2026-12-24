"""Sets for the Engine: groups that say what Halden's people were doing here, and what she is doing about it. See "Sets" in deep/docs/WORLD.md."""
import math

import numpy as np

import sets
from parts import MAT
from solids import Mesh, euler


def at_work(L, build, x, y, z, yaw, **o):
    L.set(build, x, y, z, yaw, **o)


def _mesh(s, m, name):
    """A made-to-measure mesh of this set, given in its own frame."""
    out = Mesh(); out.merge(m, s.pos, s.yaw); s.L.mesh(out, solid=False, name=name, far=55)


# ---- Machinery: back to +Z, 0.5 to 1 m off a wall --------------------------------------------------
def mud_pump(s):
    """Pumps the slurry. Still warm. 4 x 2 m."""
    s.piece("pump", 0, 0, 180, loose=0); s.piece("pipe_valve", 2.4, 0.2, 90, y=0.85, loose=0, collide=False); s.piece("pipe_stand", 2.4, 0.2, 90, loose=0, collide=False); s.piece("toolbox", -2.0, -0.8, 30); s.piece("tin", -1.6, -1.0); s.piece("mug", 1.1, -1.0); s.piece("bottle", 1.4, -0.9)
    s.decal("stain", 0.2, -1.0, (2.6, 1.8)); s.effect("steam", 0.6, 0.0, 2.3, size=(0.4, 1.2, 0.4), amount=8)


def spares(s):
    """Three bits on a rack, each worn smoother than the last, and a tin of grease with a hand print in it. 3 m."""
    m = Mesh()
    for x in (-1.4, 1.4): m.span("paint_red", (x - 0.05, 0, -0.3), (x + 0.05, 1.5, 0.3), bevel=0.01, grime=0.5)
    m.span("steel_dark", (-1.45, 0.42, -0.28), (1.45, 0.5, 0.28), bevel=0.01, grime=0.4)
    for i, x in enumerate((-0.95, 0.0, 0.95)):
        w = 1 - i * 0.12
        for k in range(3):
            a = k * 2.094 + i; c, sn = math.cos(a), math.sin(a); m.lathe("steel", [(0.0, 0.0), (0.09 * w, 0.03), (0.16 * w, 0.14), (0.17 * w, 0.2), (0.0, 0.24)], (x + 0.13 * c, 0.5, 0.13 * sn), euler(x=18 * sn, z=-18 * c), 9, wear=1.0 - i * 0.2, grime=0.3)
        m.lathe("paint_orange" if i < 2 else "rust", [(0.24, 0.72), (0.27, 0.8), (0.26, 0.95), (0.15, 1.02), (0.15, 1.3), (0, 1.3)], (x, 0, 0), None, 18, grime=0.5)
    _mesh(s, m, "Spares"); s.piece("barrel_teal", 1.95, 0.0, 20); s.piece("tin", 1.95, 0.0, 0, y=0.91, collide=False); s.piece("gas_bottle", -1.8, 0.1); s.piece("cable_bundle", -0.6, -0.8, 40, loose=1); s.piece("helmet", 0.5, -0.75, 100); s.piece("boots", 1.3, -0.7, 20); s.decal("stain", 1.4, -0.4, (1.6, 1.3))


def power(s):
    """Where the current comes in. 4.4 m."""
    s.piece("switchboard", 0, 0.35, 0, loose=0); s.piece("cabinet", 1.8, 0.1, 0, loose=0.05); s.piece("generator", -2.8, 0.0, 180, loose=0.1); s.piece("cable_reel", 3.0, -0.2, 70); s.piece("cable_bundle", 0.9, -0.7, 10, loose=1); s.piece("cable_bundle", -1.0, -0.8, 190, loose=1); s.piece("papers", 0.3, -0.7)
    s.effect("sparks", 1.8, -0.2, 1.7, size=(0.1, 0.1, 0.1), amount=5)
    m = Mesh()
    for i in range(5): m.tube("rubber" if i % 2 else "cable_red", [(-0.8 + i * 0.4, 2.9, 0.3), (-0.9 + i * 0.42, 3.8, 0.35), (-1.4 + i * 0.3, 4.6, 0.7)], 0.03, 6)
    _mesh(s, m, "PowerCables")


def cutting(s):
    """Somebody was cutting through a pipe that would not stop bleeding. 3 x 2 m."""
    s.piece("gas_bottles", -1.3, 0.3, 0); s.piece("drill_pipe", -0.7, 0.0, 0, y=0.45, loose=0, tilt=(0, -90), collide=False); s.piece("crate_wood_small", -0.3, 0.0, 5); s.piece("crate_wood_small", 2.6, 0.05, 80); s.piece("helmet", 0.6, -0.7, 170); s.piece("toolbox", 1.4, -0.8, -20); s.piece("boots", -0.6, -0.9, 10)
    s.decal("scorch", 1.2, -0.1, (1.6, 1.2)); s.decal("blood_pool", 1.5, 0.1, (1.2, 0.9)); s.effect("sparks", 1.0, 0.0, 0.6, size=(0.1, 0.1, 0.1), amount=3)


def winch(s):
    """The hoist, and what it was lifting. 3.4 x 2 m."""
    s.piece("lathe_machine", 0, 0.1, 0, loose=0); s.piece("cable_reel", -2.0, 0.0, 85); s.piece("cable_reel", -2.1, -1.2, 40, loose=1); s.piece("pallet", 1.9, -0.3, 8); s.piece("tarp_covered", 1.9, -0.3, 100, y=0.14); s.piece("cable_bundle", 0.2, -0.9, 0, loose=1); s.piece("bottle", -1.1, -0.7); s.decal("stain", 0, -0.7, (2.2, 1.2))


def tapping(s, sick=True):
    """Amber drawn straight out of the wall into glass. 3 m. Back against her."""
    s.piece("amber_tank", 0, 0, 180, loose=0.05); s.piece("amber_tank", -1.5, 0.1, 186, loose=0.1); s.piece("crate_steel", 1.6, -0.3, 10); s.piece("jar_specimen", 1.4, -0.3, 0, y=0.83, collide=False); s.piece("jar_specimen", 1.7, -0.25, 0, y=0.83, collide=False); s.piece("papers", 1.55, -0.4, 60, y=0.83, collide=False)
    s.piece("cable_bundle", 0.4, -0.9, 0, loose=1); s.light("amber", -0.5, -0.3, 1.2, energy=1.8, reach=5); s.decal("stain", -0.6, -0.8, (1.8, 1.2))


def lookout_post(s):
    """Two canvas chairs, field glasses, a rug: people used to come and look at it. 2.4 m."""
    s.piece("chair", -0.55, 0, 6); s.piece("chair", 0.5, 0.05, -8); s.on("crate_wood_small", 0.0, 0.5, 0, "mug", ("book", 0.1, 0.05, 40)); s.piece("bottle", 1.0, 0.3); s.piece("vance_rug", 0, -0.2, 4, loose=0, collide=False); s.piece("sketchbook", 0.52, 0.0, 170, y=0.47, collide=False)


def quarters(s):
    """A bunk, a line of socks, half a letter. 3 x 2 m."""
    s.piece("bunk", -0.9, 0.0, 90, loose=0.1); s.piece("locker_open", 1.0, 0.3, 0, loose=0.1); s.piece("boots", -0.4, -0.9, 20); s.piece("crate_wood_small", 0.5, -0.6, 15); s.piece("mug", 0.5, -0.6, 0, y=0.46, collide=False); s.piece("papers", 0.4, -0.55, 40, y=0.46, collide=False); s.piece("washing_line", 0.0, -1.1, 4, y=2.0, collide=False); s.piece("photo_frame", 0.62, -0.7, 0, y=0.46, collide=False)


# ---- Her side ------------------------------------------------------------------------------------
def mending(s):
    """Where the skin has closed over what they left: a helmet, a lamp, a length of pipe, going under. On rock, 3 m."""
    s.piece("fungus_shelf", 0, 0.3, 0, loose=1); s.heap(0, 0, ("shell_cluster_large",), ("fungus_tall", "fungus", "shell_cluster_large"), ("shell_cluster", "fungus", "fungus", "pebbles", "shell_cluster"), radius=1.5); s.piece(s.pick("helmet", "toolbox", "boots", "lamp_caged"), 0.9, -0.7, 50, loose=1, tilt=(18, 10)); s.light("bio", 0.2, 0.2, 0.9, energy=1.6, reach=5, color="4fe0c0")


def bright(s):
    """Fronds and threads: she is well here. On rock, 4 m."""
    s.piece("frond_tall", 0.2, 0.7, 160, loose=1, collide=False); s.piece("frond_glow", -1.3, 0.0, 20, loose=1, collide=False); s.piece("frond_glow", 1.5, 0.1, 100, loose=1, collide=False)
    s.heap(0, -0.4, (), ("fungus_tall", "shell_cluster_large", "fungus"), ("fungus", "shell_cluster", "pebbles", "fungus"), radius=1.6); s.light("bio", 0, 0, 1.4, energy=2.0, reach=6, color=s.pick("40e0d0", "ff9a70", "a070ff"))
