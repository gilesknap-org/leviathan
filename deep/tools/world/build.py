"""Builds a level's raw data from its layout.py. Usage: build.py <level id> [all|rock|dress]

all    everything
dress  keep the last rock and redo rooms, props, lights and nodes (rock changes are ignored)
"""
import importlib.util
import json
import pickle
import re
import sys
import time
from pathlib import Path

import numpy as np

import maps
import names  # noqa: F401  before a level folder with a textures.py of its own comes first on the path
import rests
from export import BUILD, LevelOut
from solids import Mesh, euler, yaw_matrix

GAME = Path(__file__).resolve().parents[2] / "game"
SURFACES = {"jetty": "wood", "crate_wood": "wood", "table": "wood", "floor_grate": "grate", "floor_tile": "stone", "floor_lino": "stone",
    "floor_white": "stone", "floor_concrete": "stone", "wall_concrete": "stone", "wall_tile": "stone", "rock": "stone", "boulder": "stone",
    "stalagmite": "stone", "rubble": "stone", "container": "metal", "bunk": "metal", "pale": "stone", "growth": "flesh", "egg": "flesh", "body_bag": "flesh", "table_mess": "wood", "pallet": "wood", "sandbags": "dirt", "tarp": "wood", "rib_": "stone",
    "corridor_corner": "metal"}
HUNG = ["corner", "ceil", "duct", "ladder", "vent_grille", "door_b", "lamp_caged", "lamp_tube", "lamp_emergency", "speaker", "clock", "sink", "breaker_lever", "pale_arch", "pale_rib", "jetty_deck", "jetty_post", "cutter", "lift_cage", "pit_cage", "lift_gate_bars", "sign_", "poster_", "notice", "medicine", "fan_", "switchboard", "pipe_", "tarp_hanging", "growth_web", "boulder", "station_block", "tank_big", "radio_mast", "lighthouse", "stalactite", "beam", "catwalk", "bridge", "string_lights", "washing_line", "drift_chart", "pressed_plants", "jars_shelf", "flashcards_line", "rope_ladder"]


def surface_of(name):
    return next((s for k, s in SURFACES.items() if name.startswith(k)), "metal")


def load_layout(id):
    path = GAME / "levels" / id / "layout.py"
    spec = importlib.util.spec_from_file_location("layout", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    L = mod.make()
    L._finish_rooms()
    L._finish_halls()
    return L


def rows(basis, pos):
    """Godot's 3x4 row-major transform."""
    return [*basis[0], pos[0], *basis[1], pos[1], *basis[2], pos[2]]


def place(L, kit):
    """Instances per piece and cell, plus oriented box and shape colliders."""
    batches, boxes, shapes, singles, layered = {}, [], [], [], []
    size = 20.0
    spot = lambda p: tuple(round(float(v), 1) for v in p["pos"])
    trodden = {spot(p) for p in L.pieces if p["name"].startswith("floor")}
    for p in L.pieces:
        name = p["name"]
        if name not in kit:
            raise SystemExit(f"No kit piece called {name}")
        k = kit[name]
        rot = euler(p["tilt"][0], p["yaw"], p["tilt"][1]) if p["tilt"] else yaw_matrix(p["yaw"])
        old = (rot, np.array(p.get("stood", p["pos"])))
        if "lean" in p:
            rot = p["lean"] @ rot
        s = np.broadcast_to(np.asarray(p["scale"], float), 3)
        pos = np.array(p["pos"])
        mine = None
        if p.get("layer"):
            mine = dict(mesh=name, xf=rows(rot * s, pos), layer=p["layer"], surface=surface_of(name), boxes=[], shape=bool(p["collide"] and k.get("shape")))
            layered.append(mine)
        elif p["group"]:
            singles.append(dict(mesh=name, xf=rows(rot * s, pos), group=p["group"]))
        else:
            batches.setdefault((name, *np.floor(pos / size).astype(int).tolist()), []).append(rows(rot * s, pos))
        # A ceiling right under the floor of the storey above would stick up through it
        rot, pos = old
        if p["collide"] and not p["group"] and not (name.startswith("ceil") and spot(p) in trodden):
            for lo, hi in k.get("boxes", []):
                lo, hi = np.array(lo) * s, np.array(hi) * s
                c = (lo + hi) / 2
                dims = np.maximum(np.abs(hi - lo), 0.02)
                (boxes if mine is None else mine["boxes"]).append(dict(xf=rows(rot, rot @ c + pos), size=dims, surface=surface_of(name)))
            if k.get("shape") and mine is None:  # corridor_straight_b stops the player as the piece it stands in for
                shapes.append(dict(mesh=re.sub(r"^(corridor_\w+?)_[bc](?=@|$)", r"\1", name), xf=rows(rot * s, pos), surface=surface_of(name)))
    for r in L.ramps:
        box = dict(xf=rows(r["basis"], r["pos"]), size=r["size"], surface=r["surface"])
        if r.get("layer"):
            layered.append(dict(mesh="", xf=rows(np.eye(3), (0, 0, 0)), layer=r["layer"], surface=r["surface"], boxes=[box], shape=False))
        else:
            boxes.append(box)
    for lo, hi in L.colliders:
        lo, hi = np.array(lo, float), np.array(hi, float)
        boxes.append(dict(xf=rows(np.eye(3), (lo + hi) / 2), size=hi - lo, surface="metal"))
    return batches, merge_boxes(boxes), shapes, singles, layered


def merge_boxes(boxes):
    """Join floor and ceiling tiles into slabs, so feet and the navigation baker meet fewer seams."""
    flat, rest = {}, []
    for b in boxes:
        x = b["xf"]
        on_grid = all(abs((x[i] - 2) / 4 - round((x[i] - 2) / 4)) < 1e-3 for i in (3, 11))
        if on_grid and abs(b["size"][0] - 4) < 1e-6 and abs(b["size"][2] - 4) < 1e-6 and abs(x[0] - 1) < 1e-6:
            flat.setdefault((round(x[7], 3), round(float(b["size"][1]), 3), b["surface"]), set()).add((round((x[3] - 2) / 4), round((x[11] - 2) / 4)))
        else:
            rest.append(b)
    for (y, h, surface), cells in flat.items():
        while cells:
            i, k = min(cells); w = 1
            while (i + w, k) in cells:
                w += 1
            d = 1
            while all((i + a, k + d) in cells for a in range(w)):
                d += 1
            cells -= {(i + a, k + b) for a in range(w) for b in range(d)}
            rest.append(dict(xf=rows(np.eye(3), (i * 4 + w * 2, y, k * 4 + d * 2)), size=[w * 4, h, d * 4], surface=surface))
    return rest


def one_lamp(L):
    """A desk lamp is laid out twice: as a thing, which rides with its desk and has been set down on it, and as a light. The light takes the thing's place, and the thing goes."""
    kept = []
    for p in L.pieces:
        twin = min((l for l in L.lights if l["kind"] == "desk"), key=lambda l: np.linalg.norm(np.subtract(l["pos"], p["pos"])), default=None) if p["name"] == "lamp_desk" else None
        if twin and np.linalg.norm(np.subtract(twin["pos"], p["pos"])) < 0.3:
            twin["pos"], twin["yaw"] = tuple(np.asarray(p["pos"], float).tolist()), p["yaw"]
        else:
            kept.append(p)
    L.pieces[:] = kept


def main():
    id, mode = sys.argv[1], (sys.argv[2] if len(sys.argv) > 2 else "all")
    started = time.time()
    L = load_layout(id)
    out = LevelOut(id)
    cache = out.dir / "rock.pkl"
    kit = json.loads((GAME / "world/kit/kit.json").read_text())
    L.settle()
    fix = rests.Rests(GAME / "levels" / id / "rests.json")
    fix.apply(L)
    one_lamp(L)
    batches, boxes, shapes, singles, layered = place(L, kit)
    if wrong := L.check_puzzles():
        raise SystemExit("\n".join("Error: " + w for w in wrong))

    if mode == "dress" and cache.exists():
        saved = pickle.loads(cache.read_bytes())
        L.samples = saved["samples"]
        rock = "keep"
    else:
        rock_out = LevelOut(id + "/rock")
        L.build_rock(rock_out)
        rock_out.write({})
        cache.write_bytes(pickle.dumps({"samples": L.samples}))
        problems = L.check_leaks()
        (out.dir / "leaks.json").write_text(json.dumps(problems))
        for p in problems:
            print("LEAK", p)
        rock = "new"

    scatter, wide = [], {}
    for s, bag in zip(L.scatters, L.samples):
        if "cell" in s:                  # a layout may ask for fewer, wider batches: one mesh seen from equally far shares them
            for pos, basis in fix.scatter(s["name"], bag):
                wide.setdefault((s["name"], s["far"], bool(s["collide"]), *np.floor(np.asarray(pos) / s["cell"]).astype(int).tolist()), []).append(rows(basis, pos))
            continue
        cells = {}
        for pos, basis in fix.scatter(s["name"], bag):
            cells.setdefault(tuple(np.floor(pos / 20).astype(int).tolist()), []).append(rows(basis, pos))
        scatter += [dict(mesh=s["name"], xf=v, far=s["far"], solid=bool(s["collide"])) for v in cells.values()]
    scatter += [dict(mesh=k[0], xf=v, far=k[1], solid=k[2]) for k, v in wide.items()]
    customs = []
    for c in L.custom:
        lo, hi = c["mesh"].bounds()
        org = np.round((lo + hi) / 2, 2)
        customs.append(dict(name=c["name"], pos=org, solid=c["solid"], far=c["far"], group=c["group"], surfaces=out.blob.mesh(c["mesh"], org)))
    for w in fix.unused():
        print("rests.json: nothing is at", w)
    data = dict(id=L.id, title=L.title, rock=rock, settings=L.settings, custom=customs,
        kit=[dict(mesh=k[0], xf=v) for k, v in batches.items()], scatter=scatter, boxes=boxes, shapes=shapes, singles=singles, layered=layered, crags=L.crags,
        lights=L.lights, waters=L.waters, decals=L.decals, nodes=L.nodes, marks=L.marks, links=L.links, looks=L.looks, views=L.views, occluders=L.occluders, hung=HUNG, puzzles=L.puzzles)
    out.info["pieces"] = len(L.pieces)
    out.write(data)
    maps.draw(L, GAME.parent / "docs/levels")
    print(f"{id}: {len(L.pieces)} pieces in {len(batches)} batches, {sum(len(s['xf']) for s in scatter)} scattered, {len(boxes)} boxes, {time.time() - started:.0f} s")


main()
