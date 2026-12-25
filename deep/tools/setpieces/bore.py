"""Halden's bore: 45 m of drill string and the rig head that drives it. The bit's tip is the
origin and drills towards +Y (Godot -Z); everything else trails behind. The string, bit and
drive all turn about their own Blender Y (Godot Z)."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
import kit as paints
from kit import T, Kit, weathered
from lib import TAU, fbm

AX = Matrix.Rotation(math.radians(90), 4, "X")       # local z runs back from the tip along -Y
JOINT = 9.0


# left running in salt and blood: chalky paint, rust through every seam
paints.PAINT.update(orange=((.36, .088, .016), .62, 0, 1.12, .86, 0), yellow=((.44, .27, .03), .6, 0, 1.1, .8, 0), enamel=((.50, .47, .38), .5, 0, 1.0, .72, 0))


def kit():
    k = Kit()
    k.push(AX)
    return k


def flight(k, z0, z1, r0, r1, pitch, paint="steel", n=13, start=0.0, wear=0.0):
    """Auger blade from z0 to z1."""
    m = int((z1 - z0) / pitch * n) + 1
    a = start + np.linspace(0, (z1 - z0) / pitch * TAU, m)
    z = np.linspace(z0, z1, m)
    out = r1 * (1 - wear * np.clip(fbm(np.stack([a, z, 0 * a], 1) * .8, 3, seed=9), 0, 1))
    out = out * np.minimum(1, .6 + 3 * np.minimum(np.linspace(0, 1, m), np.linspace(1, 0, m)))
    rows = []
    for r, dz in ((r0 * .97, .07), (out, .045), (out, -.045), (r0 * .97, -.07)):
        rows.append(np.stack([r * np.cos(a), r * np.sin(a), z + dz], 1))
    k.grid(np.stack(rows, 1), paint, flip=False, wrap_v=True)


def pipe(k, z0, z1, r=.42, paint="steel"):
    k.lathe([(r, z0), (r, z1)], paint=paint, sides=14, cap=False)


def coupling(k, z, r=.42):
    """Tool joint: upset, wrench flats, bolts."""
    k.lathe([(r, z - .55), (r * 1.36, z - .42), (r * 1.36, z - .05), (r * 1.28, z - .02), (r * 1.28, z + .02), (r * 1.36, z + .05),
             (r * 1.36, z + .42), (r, z + .55)], paint="rust", sides=16, cap=False)
    for i in range(6):
        a = TAU * i / 6
        k.box(.16, .10, .52, r * 1.36 * math.cos(a), r * 1.36 * math.sin(a), z, "steel", .02, rz=math.degrees(a))


def bit():
    k = kit()
    k.lathe([(.0, 1.15), (.40, 1.15), (.72, 1.30), (.84, 1.60), (.84, 1.85), (.50, 2.10), (.50, 2.5)], paint="steel", sides=18)
    for i in range(3):
        with k.push(Matrix.Rotation(TAU * i / 3, 4, "Z")):
            k.box(.34, .56, 1.15, .74, 0, 1.22, "steel", .08, ry=-10, taper=.8)
            # cone cutter: base outboard, nose on the axis, set with teeth
            with k.push(T(.60, 0, .84, 0, -140, 0)):
                k.lathe([(0, -.12), (.32, -.12), (.44, -.02), (.44, .14), (.31, .42), (.15, .68), (.0, .76)], paint="bright", sides=16)
                for z, r, n in ((.56, .225, 5), (.33, .355, 8), (.07, .44, 11)):
                    for j in range(n):
                        b = TAU * (j + .3 * (n % 2)) / n
                        k.lathe([(.062, -.03), (.050, .06), (.0, .13)], r * math.cos(b), r * math.sin(b), z, "steel", 5,
                                ry=62, rz=math.degrees(b), cap=False)
            with k.push(Matrix.Rotation(TAU / 6, 4, "Z")):
                k.box(.12, .30, .9, .80, 0, 1.65, "bright", .03, rx=16)
                k.cyl(.085, .1, .46, 0, 1.17, "dark", 8)
    # what it has been drilling
    rng = np.random.default_rng(5)
    for i in range(8):
        a, z = rng.uniform(0, TAU), rng.uniform(1.2, 2.2)
        s = rng.uniform(.10, .30)
        k.pad(s * 2.2, s * 1.2, s * 2.6, .70 * math.cos(a), .70 * math.sin(a), z, "clot", 8, 6, rz=math.degrees(a) + 90, e=.8)
    return k


def final_section():
    k = kit()
    pipe(k, 2.3, JOINT - .3)
    flight(k, 2.4, 6.9, .42, .93, 1.35, wear=.35, start=.4, n=20)
    k.lathe([(.42, JOINT - 1.0), (.58, JOINT - .86), (.58, JOINT - .30), (.44, JOINT - .12), (.36, JOINT - .10), (.30, JOINT + .28)], paint="rust", sides=16)
    rng = np.random.default_rng(7)
    for i in range(11):
        z = rng.uniform(2.5, 7.0)
        a = rng.uniform(0, TAU)
        s = rng.uniform(.10, .30) * (1.2 - z / 9)
        r = .44 + rng.uniform(0, .25)
        k.pad(s * 2, s * 1.3, s * 3.2, r * math.cos(a), r * math.sin(a), z, "clot", 8, 6, rz=math.degrees(a) + 90, e=.85)
    return k


def collar():
    """The hand-pull collar: a split clamp with four grab bars and two shackles, painted to be found."""
    k = kit()
    z = JOINT - 1.75
    k.lathe([(.44, z - .30), (.66, z - .30), (.70, z - .24), (.70, z + .24), (.66, z + .30), (.44, z + .30)], paint="orange", sides=20)
    for s in (-1, 1):
        k.box(.16, .34, .50, s * .74, 0, z, "orange", .03)
        for d in (-.15, .15):
            k.cyl(.04, .46, s * .74, 0, z + d, "bright", 6, "y")
        k.ring(.13, .032, 0, s * .82, z + .02, "bright", 12, 6, "x")
    for i in range(4):
        a = TAU * (i + .5) / 4
        c, n = math.cos(a), math.sin(a)
        t = np.array([-n, c, 0])
        o = np.array([c, n, 0])
        pts = [o * .66 + t * .30 + [0, 0, z], o * 1.06 + t * .30 + [0, 0, z], o * 1.12 + t * .22 + [0, 0, z], o * 1.12 - t * .22 + [0, 0, z],
               o * 1.06 - t * .30 + [0, 0, z], o * .66 - t * .30 + [0, 0, z]]
        k.tube(pts, .036, "yellow", 8)
        k.tube([pts[2] * [1, 1, 1], pts[3]], .050, "rubber", 8)
    for i in range(10):
        a = TAU * i / 10
        k.box(.012, .10, .44, .702 * math.cos(a), .702 * math.sin(a), z, "black", rz=math.degrees(a), rx=0)
    return k


def string():
    k = kit()
    zs = np.linspace(JOINT, 37.5, 6)
    pipe(k, JOINT + .28, 38.6)
    k.lathe([(.60, JOINT - .10), (.62, JOINT + .06), (.62, JOINT + .55), (.42, JOINT + .72)], paint="rust", sides=16, cap=True)
    for z in zs[1:]:
        coupling(k, z)
    for a, b in zip(zs, zs[1:]):
        flight(k, a + .9, b - .8, .42, .80, 1.7, wear=.15, n=10)
    return k


def spider(k, z, r=2.4):
    """Guide ring with rollers, braced to the bore wall."""
    k.ring(1.22, .10, 0, 0, z - .22, "orange", 16, 5)
    k.ring(1.22, .10, 0, 0, z + .22, "orange", 16, 5)
    for i in range(3):
        with k.push(Matrix.Rotation(TAU * i / 3 + .5, 4, "Z")):
            k.cyl(.17, .5, 1.0, 0, z, "bright", 12, c=.03)
            k.box(.16, .24, .60, 1.24, 0, z, "steel", .03)
            k.cyl(.11, r - 1.35, (r + 1.25) / 2 - .05, 0, z, "steel", 8, "x")
            k.cyl(.07, .5, r - .05, 0, z, "bright", 8, "x")
            k.box(.16, .8, .8, r + .22, 0, z, "rust", .05)
            for q in (-.26, .26):
                k.box(.20, .10, .7, r + .30, q, z, "steel")


def head():
    k = kit()
    # gearbox, twin motors, bull ring
    k.lathe([(1.15, 38.9), (1.30, 39.0), (1.30, 39.5), (1.05, 39.7), (1.05, 40.6), (1.25, 40.8), (1.25, 41.3), (.9, 41.5), (.9, 43.6), (.7, 43.9), (.7, 45.0)],
            paint="orange", sides=24)
    for i in range(16):
        a = TAU * i / 16
        k.cyl(.05, .10, 1.18 * math.cos(a), 1.18 * math.sin(a), 38.87, "bright", 5)
        k.box(.05, .11, 1.0, 1.06 * math.cos(a), 1.06 * math.sin(a), 40.15, "orange", rz=math.degrees(a))
    for s in (-1, 1):
        k.cyl(.52, 2.7, s * 1.35, 0, 42.4, "steel", 16, c=.06)
        for i in range(12):
            a = TAU * i / 12
            k.box(.05, .10, 2.1, s * 1.35 + .54 * math.cos(a), .54 * math.sin(a), 42.4, "steel", rz=math.degrees(a))
        k.cyl(.40, .35, s * 1.35, 0, 43.9, "black", 14)
        k.box(.46, .30, .5, s * 1.35, .62, 42.6, "orange", .03)
        k.tube([(s * 1.35, .78, 42.7), (s * 1.3, 1.3, 43.2), (s * .8, 1.6, 44.4), (s * .5, 1.5, 45)], .09, "rubber", 6, n=7)
        k.tube([(s * 1.55, .78, 42.5), (s * 1.7, 1.4, 42.9), (s * 1.1, 1.9, 44.2), (s * .7, 1.8, 45)], .07, "rubber", 6, n=7)
    # thrust frame: four rails with rams, end plates, gripper legs
    for i in range(4):
        with k.push(Matrix.Rotation(TAU * (i + .5) / 4, 4, "Z")):
            k.box(.24, .24, 9.6, 2.05, 0, 40.2, "orange", .03)
            for z in np.arange(35.9, 44.6, 1.0):
                k.box(.06, .30, .10, 2.19, 0, z, "steel")
            k.cyl(.15, 3.2, 1.62, .0, 42.8, "steel", 10)
            k.cyl(.085, 3.0, 1.62, .0, 40.0, "bright", 10)
            k.box(.35, .3, .4, 1.68, 0, 38.45, "orange", .04)
            for z in (36.4, 43.4):
                k.cyl(.24, 1.3, 2.75, 0, z, "orange", 11, "x")
                k.cyl(.15, 1.2, 3.7, 0, z, "bright", 9, "x")
                k.box(.20, 1.25, 1.25, 4.35, 0, z, "rust", .06)
                for a in (-.38, .38):
                    for b in (-.4, 0, .4):
                        k.lathe([(.11, 0), (.0, .22)], 4.44, a, z + b, "steel", 4, ry=90, cap=False)
                k.tube([(2.3, .24, z), (2.0, .5, z + .4), (1.95, .3, z + 1.2)], .035, "rubber", 4, n=5)
    for z, r in ((35.5, 2.35), (38.45, 2.2), (44.7, 2.35)):
        k.ring(r - .18, .17, 0, 0, z, "orange", 24, 5, flat=.8)
    for i in range(8):
        a = TAU * (i + .25) / 8
        k.box(.30, .04, .30, 2.36 * math.cos(a), 2.36 * math.sin(a), 35.5, "yellow" if i % 2 else "black", rz=math.degrees(a) + 90)
    # control desk, name plate, warning lamps, cable reel
    with k.push(T(0, -2.55, 41.6)):
        k.box(1.5, .5, 1.9, 0, 0, 0, "enamel", .04)
        k.box(1.3, .08, .7, 0, -.28, .45, "black", .02)
        for i in range(4):
            k.disc(.11, -.48 + i * .32, -.325, .55, "dial", 14, rx=90)
        for i in range(8):
            k.cyl(.035, .06, -.52 + i * .15, -.33, .25, ("red", "yellow", "mint")[i % 3], 8, "y")
        k.cyl(.12, .10, .45, -.30, -.25, "red", 12, "y", c=.03)
        k.box(.34, .05, .34, .45, -.265, -.25, "yellow", .01)
    for s in (-1, 1):                                              # name plates either side, reading along the drill
        with k.push(Matrix(((0, -s, 0, s * 1.74), (0, 0, 1, 0), (-s, 0, 0, 39.85), (0, 0, 0, 1)))):
            k.box(2.9, .06, .78, 0, 0, 0, "enamel", .02)
            k.text("HALDEN", .44, y=-.05, paint="black")
    for i, (x, y) in enumerate(((1.7, 1.7), (-1.7, 1.7), (1.7, -1.7), (-1.7, -1.7))):
        k.lathe([(.12, 0), (.12, .05), (.09, .07), (.09, .24), (.0, .30)], x, y, 35.35, "lamp", 10, rx=180)
    k.lathe([(.95, -.35), (.95, -.30), (.35, -.28), (.35, .28), (.95, .30), (.95, .35)], 0, 2.0, 43.0, "steel", 20, ry=90)
    for i in range(5):
        k.ring(.42 + .02 * (i % 2), .085, -.22 + i * .11, 2.0, 43.0, "rubber", 12, 4, "x")
    k.tube([(0, 1.5, 43.0), (.1, .9, 44.2), (.1, .6, 45.2)], .08, "rubber", 6, n=7)
    spider(k, 15.2)
    spider(k, 27.0)
    # rails tying the guide rings back to the frame
    for i in range(3):
        with k.push(Matrix.Rotation(TAU * i / 3 + .5 + TAU / 6, 4, "Z")):
            k.box(.12, .20, 20.6, 1.36, 0, 25.3, "steel", .02)
            for z in np.arange(17, 35, 2.6):
                k.box(.05, .34, .08, 1.40, 0, z, "steel")
    return k


def main():
    lib.reset()
    obs = {}
    for name, k, z in (("rig_head", head(), 40), ("drill_string", string(), JOINT), ("final_section", final_section(), JOINT),
                       ("collar", collar(), JOINT - 1.75), ("bit", bit(), 2.3)):
        obs[name] = k.build(name, origin=(0, -z, 0))
    lib.log({n: lib.tris(o) for n, o in obs.items()}, sum(lib.tris(o) for o in obs.values()))
    al = list(obs.values())
    tip = [obs[n] for n in ("final_section", "collar", "bit")]
    rest = [obs[n] for n in ("rig_head", "drill_string")]
    for at, group in (("tip", tip), ("rig", rest)):
        lib.unwrap(group, 60, .003)
        g = weathered("bore_" + at, texel=1.3, chip=.11, grime=1.9, salt=.3)
        for o in group:
            lib.use(o, g.mat)
        im = lib.bake("bore_" + at, group, [g], None, 2048, maps=("color", "orm", "normal") + (("emit",) if at == "rig" else ()))
        m = lib.pbr("bore_" + at, im, emit_strength=1.5)
        for o in group:
            lib.use(o, m)
    root = lib.empty("bore")
    bpy.context.view_layer.update()
    for n, o in obs.items():
        w = o.matrix_world.copy()
        o.parent = obs["final_section"] if n in ("collar", "bit") else root
        o.matrix_world = w
        bpy.context.view_layer.update()
    for i in range(4):
        a = TAU * (i + .5) / 4
        e = lib.empty(f"grip_{'abcd'[i]}", parent=obs["collar"])
        e.location = (1.12 * math.cos(a), 0, 1.12 * math.sin(a))
    lib.empty("lamp_rig", (0, -35.0, 0), root)
    lib.empty("control_desk", (0, -41.6, -2.95), root)
    lib.export("bore")


if __name__ == "__main__":
    main()
