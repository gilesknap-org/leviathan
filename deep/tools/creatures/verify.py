"""Re-import an exported glb into an empty scene and render it: verify.py <id> [turn] [sheets|clip names]"""
import json
import os
import sys
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
from lib import stage

ROOT = Path(__file__).resolve().parents[2]
VIEW = {  # target height, distance, contact-sheet yaw
    "skitter": (.27, 3.45, 48, 1.0), "host": (.93, 6.6, 40, 1.6), "spitter": (.70, 6.2, 48, 1.6), "corpse_miner": (.3, 8, 40, 1.6)}
cid, *what = sys.argv[sys.argv.index("--") + 1:]
out = Path(os.environ.get("SHEETS", ROOT / "docs/art"))
out.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(ROOT / f"game/models/creatures/{cid}.glb"))
arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
if arm:
    print("armature scale", tuple(arm.scale), "rot", tuple(round(x, 4) for x in arm.rotation_quaternion), "bones", len(arm.data.bones))
    for c in ("Icosphere",):
        if c in bpy.data.objects:
            bpy.data.objects.remove(bpy.data.objects[c])
for o in bpy.data.objects:
    if o.type == "MESH":
        print(o.name, "tris", sum(len(p.vertices) - 2 for p in o.data.polygons), "dims", tuple(round(x, 3) for x in o.dimensions),
              "max infl", max((sum(g.weight > 0 for g in v.groups) for v in o.data.vertices), default=0))
z, dist, yaw, scale = VIEW[cid]
if cid == "corpse_miner":
    # The poses share an origin; lay them out side by side.
    for o, x in zip(sorted((o for o in bpy.data.objects if o.type == "MESH"), key=lambda o: o.name), (-1.5, 0, 1.5)):
        o.location.x += x


def play(name):
    act = bpy.data.actions.get(name) or next(a for a in bpy.data.actions if a.name.startswith(name + "_") or a.name == name)
    ad = arm.animation_data
    for tr in ad.nla_tracks:
        tr.mute = True
    ad.action = act
    ad.action_slot = act.slots[0]
    return act


if arm:
    names = [tr.strips[0].action.name for tr in arm.animation_data.nla_tracks] or [a.name for a in bpy.data.actions]
    print("clips", names)
if "turn" in what:
    cam = stage.setup((520, 480), 24, scale=scale)
    if arm:
        a = play("idle" if "idle" in names else names[0])
    bpy.context.scene.frame_set(0)
    ims = []
    for y, p in ((25, 10), (90, 5), (180, 14)):
        stage.aim(cam, (0, 0, z), dist, y, p, 70)
        ims.append(stage.shoot())
    stage.sheet(ims, 3, out / f"{cid}_turnaround.jpg", 86)
    what.remove("turn")
if what and what[0] == "close":
    # close <clip> <time fraction> then any number of yaw,pitch,dist,x,y,z
    f0, f1 = play(what[1]).frame_range if arm else (0, 0)
    bpy.context.scene.frame_set(int(f0 + (f1 - f0) * float(what[2])))
    cam = stage.setup((560, 480), 16, scale=scale)
    ims = []
    for v in what[3:]:
        y, p, d, *t = map(float, v.split(","))
        stage.aim(cam, t, d, y, p, 60)
        ims.append(stage.shoot())
    stage.sheet(ims, min(3, len(ims)), out / f"{cid}_close.jpg", 88)
    what = []
if what and what[0] == "strips":
    # One row of ten small frames per clip, for quick review.
    cam = stage.setup((212, 176), 4, scale=scale)
    sc = bpy.context.scene
    ims = []
    for n in what[1:] or names:
        n, _, yw = n.partition("@")
        f0, f1 = play(n).frame_range
        for i in range(9):
            f = f0 + (f1 - f0) * i / 8
            sc.frame_set(int(f), subframe=f % 1)
            stage.aim(cam, (0, 0, z), dist * 1.0, float(yw or 60), 8, 70)
            ims.append(stage.shoot())
    stage.sheet(ims, 9, out / f"{cid}_strips.jpg", 86)
    what = []
if what and arm:
    stage.setup((300, 260), 6, scale=scale)
    sc = bpy.context.scene
    sc.render.resolution_x, sc.render.resolution_y, sc.cycles.samples = 300, 260, 6
    todo = names if what == ["sheets"] else [w for w in what if w != "sheets"]
    for n in todo:
        act = play(n)
        f0, f1 = act.frame_range
        cols = 8 if f1 - f0 >= 16 else 4
        ims = []
        for i in range(8):
            f = f0 + (f1 - f0) * i / (8 if n in ("idle", "walk", "run", "cling", "lie") else 7)
            sc.frame_set(int(f), subframe=f % 1)
            stage.aim(sc.camera, (0, 0, z), dist * 1.12, yaw, 12, 70)
            ims.append(stage.shoot())
        stage.sheet(ims, 4, out / f"{cid}_{n}.jpg", 80)
