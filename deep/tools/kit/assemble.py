"""Proof that the kit fits: rooms, a corridor loop, a stair, a mine and a hall built only from exported glbs.
assemble.py <out dir> [shot ...]"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import preview as P  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1:]
out = Path(args[0])
N, W, S, E = 0, 90, 180, -90
WARM, COLD = (1, .78, .5), (.6, .82, 1)


def put(name, i, j, yaw=0, k=0, dx=0, dy=0, dz=0):
    return P.load(name, None, (4 * i + dx, 4 * j + dy, 4 * k + dz), yaw)


def level(props=True):
    """Room cells (0..2, 0..1); corridor north of (1, 1); stair to the east."""
    for i in range(3):
        for j in range(2):
            put("floor_plate" if (i + j) % 2 else "floor_concrete", i, j)
            put(("ceiling_light", "ceiling_open", "ceiling_light")[i], i, j)
    put("wall_solid", 0, 1), put("wall_doorway", 1, 1), put("wall_pipes", 2, 1)
    put("wall_window", 0, 0, S), put("wall_breached", 1, 0, S), put("wall_concrete", 2, 0, S)
    put("wall_solid", 0, 0, W), put("wall_vent", 0, 1, W)
    put("wall_corridor", 2, 0, E), put("wall_doorway_big", 2, 1, E)
    put("wall_corner", 0, 1, W), put("wall_corner", 2, 1, 0), put("wall_corner", 0, 0, S), put("wall_corner", 2, 0, E)
    put("door_bulkhead", 1, 1, 0, dy=2)
    put("door_blast", 2, 1, E, dx=2)
    put("corridor_straight", 1, 2), put("corridor_t", 1, 3), put("corridor_straight_pipes", 1, 4), put("corridor_end", 1, 5, S)
    put("corridor_corner", 2, 3, W), put("corridor_straight", 2, 4), put("corridor_cross", 2, 5)
    put("corridor_bulkhead", 1, 4, 0, dy=2)
    put("corridor_stairs", 3, 0, E)
    for i in (0, 2):
        for j in range(2):
            P.light("AREA", (4 * i, 4 * j, 3.5), 90, WARM, .8, (4 * i, 4 * j, 0))
    P.light("POINT", (4, 4, 2.9), 25, COLD, .3)
    for i, j in ((1, 2), (2, 4)):
        P.light("POINT", (4 * i, 4 * j + 1, 2.7), 45, WARM, .25)
    P.light("POINT", (4, 12, 2.6), 14, (1, .35, .2), .2), P.light("POINT", (4, 16.5, 2.5), 25, COLD, .2)
    P.light("POINT", (8, 12, 2.6), 30, COLD, .2), P.light("POINT", (8, 20, 2.6), 30, WARM, .2)
    P.light("POINT", (15, 0, 4.4), 60, WARM, .25), P.light("AREA", (4, -4, 2.5), 80, COLD, 2, (4, 0, 1))


def shell(w, h, floors, ceils, walls, k=0):
    """Rectangular room of w x h cells; walls: {(i, j, side): name}, wall_solid elsewhere."""
    default = walls.get("default", "wall_solid")
    for i in range(w):
        for j in range(h):
            if floors:
                put(floors[(i + j) % len(floors)], i, j, k=k)
            if ceils:
                put(ceils[(i + j) % len(ceils)], i, j, k=k)
            for side, on in ((N, j == h - 1), (S, j == 0), (W, i == 0), (E, i == w - 1)):
                if on:
                    put(walls.get((i, j, side), default), i, j, side, k=k)
    for i, j, y in ((0, h - 1, W), (w - 1, h - 1, N), (0, 0, S), (w - 1, 0, E)):
        put("wall_corner_upper" if k else "wall_corner", i, j, y, k=k)


def workshop():
    shell(3, 2, ["floor_plate", "floor_concrete"], ["ceiling_light", "ceiling_open"], {(1, 1, N): "wall_pipes", (2, 0, E): "wall_doorway", (0, 0, W): "wall_vent"})
    put("door_bulkhead", 2, 0, E, dx=2)
    n = 1.6  # inner face of a wall, from the cell centre
    put("workbench", 0, 1, S, dy=n - .5), put("locker_open", 1, 1, S, dx=-1.05, dy=n - .3), put("locker_closed", 1, 1, S, dx=.3, dy=n - .3)
    put("switchboard", 2, 1, S, dy=n), put("console", 2, 1, W, dx=-.4, dy=-1.6)
    put("sign_way_workshop", 0, 1, S, dy=n, dz=2.95), put("poster_pump_four", 1, 1, S, dx=1.35, dy=n + .05, dz=1.75), put("sign_high_voltage", 2, 1, S, dx=1.6, dy=n, dz=1.7)
    put("lamp_wall", 2, 0, W, dx=n, dy=0, dz=2.9)
    put("barrel_group", 2, 0, 20, dx=.8, dy=1.35), put("barrel_explosive", 2, 0, 0, dx=-.1, dy=1.7), put("crate_stack", 0, 0, 70, dx=-.9, dy=1.3)
    put("crate_steel", 1, 0, 12, dx=-1.5, dy=.4), put("toolbox", 1, 0, 40, dx=-1.5, dy=.4, dz=.82), put("floodlight", 1, 1, 160, dx=-.4, dy=-1.8)
    put("cable_bundle", 1, 1, 30, dx=.7, dy=-1.2), put("gas_bottles", 2, 1, S, dx=1.35, dy=n - 2.4), put("chair_fallen", 2, 1, 60, dx=-1.2, dy=-1.9)
    for i, j in ((0, 0), (1, 1), (2, 0)):
        P.light("AREA", (4 * i, 4 * j, 3.5), 100, WARM, .8, (4 * i, 4 * j, 0))
    P.light("POINT", (0, 4.6, 1.9), 14, WARM, .1), P.light("POINT", (8, 4.3, 2.6), 20, COLD, .2)


def washroom():
    shell(2, 1, ["floor_tiled"], ["ceiling_light", "ceiling_plain"], {"default": "wall_tiled", (1, 0, E): "wall_tiled_doorway"})
    put("door_bulkhead", 1, 0, E, dx=2), put("medicine_cabinet", 0, 0, S, dy=1.7, dz=1.5), put("body_bag", 1, 0, 70, dx=-1.2, dy=-.2), put("eggs_small", 0, 0, 0, dx=-1.0, dy=1.0)
    put("growth_medium", 0, 0, 0, dx=-1.1, dy=1.1), put("tarp_hanging", 0, 0, W, dx=1.6, dy=.7, dz=2.5), put("lamp_cage", 1, 0, S, dy=1.68, dz=2.4)
    P.light("AREA", (0, 0, 3.5), 70, COLD, .8, (0, 0, 0)), P.light("POINT", (4, 1.4, 2.3), 25, WARM, .15)


def hall():
    """Two storeys: wall_upper above wall_solid, windows over the floor, a pump and a catwalk."""
    shell(3, 2, ["floor_concrete", "floor_plate"], None, {(0, 1, N): "wall_pipes", (2, 1, N): "wall_doorway_big"})
    shell(3, 2, None, ["ceiling_open", "ceiling_light"], {"default": "wall_upper", (1, 1, N): "wall_upper_window"}, k=1)
    put("pump", 1, 0, 0, dx=-.6, dy=1.3), put("door_blast", 2, 1, 0, dy=2), put("generator", 0, 1, S, dx=-.1, dy=.7)
    for i in range(3):
        put("catwalk_straight", i, 0, 90, k=1, dy=-.6)
    put("pillar", 1, 0, 0, dx=2, dy=2), put("sign_way_pump_hall", 1, 1, S, dy=1.6, dz=2.95), put("survey_post", 2, 0, 0, dx=-.7, dy=1.2)
    for i in range(3):
        P.light("AREA", (4 * i, 2, 7.4), 220, WARM if i != 1 else COLD, .9, (4 * i, 2, 0))
    P.light("POINT", (8, 5, 2.6), 40, WARM, .2), P.light("POINT", (0, 4.6, 2.8), 30, WARM, .2)


def mine():
    for j in range(3):
        put("mine_tunnel_straight", 0, j), put("rail_straight", 0, j)
    put("mine_tunnel_cross", 0, 3), put("rail_straight", 0, 3), put("mine_tunnel_straight", 0, 4), put("mine_tunnel_end", 0, 5, S)
    put("mine_tunnel_corner", 1, 3, 180), put("mine_tunnel_straight", -1, 3, 90)
    put("rail_buffer", 0, 4)
    for j, d, n in ((0, 1, "timber"), (1, -1, "timber"), (1, 1, "broken"), (2, -1, "steel"), (2, 1, "steel"), (4, -1, "timber")):
        put(f"mine_set_{n}", 0, j, 0, dy=d)
    put("minecart_ore", 0, 2, 0, dy=.2), put("lamp_cage", 0, 1, 90, dx=1.45, dy=-1, dz=2.1), put("eggs_medium", 1, 3, 0, dx=.4, dy=.6)
    put("rib_arch_small", 0, 3, 90, dx=-1.9), put("sandbags", 0, 1, 0, dx=-1.0, dy=1.9)
    for p, e, c in (((1.1, 3, 2.1), 30, WARM), ((-.8, 9.5, 2.5), 30, WARM), ((3.8, 12.4, 1.2), 22, (1, .5, .15)), ((-3, 12, 2.2), 20, COLD), ((0, 17, 2.4), 30, COLD), ((.6, -.6, 2.3), 18, WARM)):
        P.light("POINT", p, e * 4, c, .12)


def ground(mat, x0, y0, x1, y1, z=0, rough=.10):
    """Rough floor in one of the kit's materials."""
    import bpy
    n = 24
    vs = [(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * j / n, z + rough * math.sin(i * 1.3 + j * .7) * math.sin(j * 1.1 - i * .4)) for j in range(n + 1) for i in range(n + 1)]
    me = bpy.data.meshes.new("ground")
    me.from_pydata(vs, [], [(j * (n + 1) + i, j * (n + 1) + i + 1, (j + 1) * (n + 1) + i + 1, (j + 1) * (n + 1) + i) for j in range(n) for i in range(n)])
    uv = me.uv_layers.new()
    for l in me.loops:
        uv.data[l.index].uv = [c * .5 for c in vs[l.vertex_index][:2]]
    c = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for d in c.data:
        d.color = (0, .2, .55, 1)
    me.materials.append(bpy.data.materials.new(mat + "_ground"))
    o = bpy.data.objects.new("ground", me)
    for f in me.polygons:
        f.use_smooth = True
    bpy.context.scene.collection.objects.link(o)
    o.material_slots[0].material = P.textured(mat, o.material_slots[0].material)


def water(x0, y0, x1, y1, z):
    import bpy
    bpy.ops.mesh.primitive_plane_add(size=1, location=((x0 + x1) / 2, (y0 + y1) / 2, z))
    o = bpy.context.object
    o.scale = (x1 - x0, y1 - y0, 1)
    m = bpy.data.materials.new("water")
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value, b.inputs["Roughness"].default_value, b.inputs["Alpha"].default_value = (.01, .06, .07, 1), .06, .75
    o.data.materials.append(m)


def cave(camp):
    """Three by two cells of folded stone: a pool with pads, and Dr Vance's camp on the bank."""
    ground("mat_rock", -2.4, -2.4, 10.4, 6.4, 0, .012 if camp else .10)
    for i, w in enumerate(("fold_wall_niche", "fold_wall_smooth", "fold_wall")):
        put(w, i, 1)
    put("fold_wall_ledge", 0, 1, W), put("fold_wall", 0, 0, W), put("fold_wall", 2, 1, E), put("fold_wall_niche", 2, 0, E)
    put("fold_pillar", 0, 1, dx=-1.55, dy=1.55), put("fold_pillar", 2, 1, dx=1.6, dy=1.6)
    for i in range(3):
        for j in range(2):
            put("fold_ceiling", i, j, 90 * ((i + j) % 2))
    if camp:
        put("vance_body", 1, 1, 180, dy=1.35)
        put("vance_cot", 0, 1, 90, dx=.4, dy=.7), put("vance_stove", 2, 1, 160, dx=.6, dy=.7), put("vance_desk", 2, 1, 120, dx=-.6, dy=-1.5), put("microscope", 2, 1, 130, dx=-.42, dy=-1.75, dz=.755)
        put("vance_rug", 1, 0, 5, dx=.1, dy=2.2, dz=.02), put("plant_pots", 1, 1, 180, dx=2.1, dy=1.1), put("tape_recorder", 1, 1, 200, dx=-1.2, dy=.6), put("fork_hero", 0, 1, 160, dx=-.1, dy=1.75, dz=.86)
        put("jar_glow", 0, 1, 180, dx=.35, dy=1.7, dz=.86), put("string_lights", 0, 1, 12, dx=-.6, dy=.6, dz=3.1), put("string_lights", 1, 1, -8, dx=-.7, dy=1.4, dz=3.1), put("washing_line", 0, 0, 80, dx=-.8, dy=1.2, dz=2.3)
        put("drift_chart", 0, 1, 180, dx=2.1, dy=1.18, dz=2.6), put("flashcards", 1, 1, 10, dx=.1, dy=-1.8, dz=.045), put("mug", 1, 1, 0, dx=.6, dy=-1.5, dz=.045)
        P.light("POINT", (8.6, 3.9, .7), 14, (1, .45, .18), .1), P.light("POINT", (7.5, 2.9, 1.25), 14, WARM, .06), P.light("AREA", (4, .5, 3.2), 30, (1, .75, .5), 1.5, (4, 5, .5)), P.light("POINT", (5.9, 5, .95), 10, WARM, .3)
        for x in (.8, 2.6, 4.6, 6.4):
            P.light("POINT", (x, 4.8, 2.6), 9, (1, .7, .38), .06)
        P.light("POINT", (.3, 5.7, 1.1), 3, (.5, .9, 1), .08)
    else:
        water(-2.4, -2.4, 10.4, 4.2, .35)
        put("lily_pad_large", 1, 0, 200, dx=1.4, dy=.3, dz=.35), put("lily_pad_small", 0, 0, 100, dx=.6, dy=.9, dz=.35), put("lily_pad_small", 2, 0, 10, dx=.7, dy=1.8, dz=.35)
        put("vance_boat", 1, 1, 100, dx=1.2, dy=-.3, dz=.17), put("growth_stump", 2, 1, 200, dx=-.2, dy=-.1)
        put("thread_curtain", 1, 1, 180, dx=-1.0, dy=.4, dz=3.5), put("thread_curtain", 0, 0, 100, dx=-.6, dy=1, dz=3.5)
        for i, (x, y) in enumerate(((3, 0), (3.6, .8), (6, -.4), (6.6, .4), (1.6, 2.6), (8.7, 1))):
            put("thread_single", 0, 0, 50 * i, dx=x, dy=y, dz=3.45)
        put("frond_tall", 0, 1, 200, dx=.6, dy=.9, dz=.3), put("frond_glow", 2, 1, 0, dx=1.2, dy=-.9), put("frond_glow", 1, 1, 60, dx=-.3, dy=1.0)
        put("shell_cluster_large", 1, 1, 0, dx=.2, dy=1.0), put("shell_cluster", 2, 1, 90, dx=-1.3, dy=.9)
        for x, y, z, w in ((3, 0, 1.2, 16), (6, 0, 1.2, 14), (.5, 4.2, 1.8, 14), (3, 4.2, 1.6, 18), (8.6, 3, 1, 10), (5.4, .3, 1.0, 14), (0, .6, 1.2, 12)):
            P.light("POINT", (x, y, z), w, (.45, .9, 1), .25)


def fever(sick):
    """Three by three cells of the living interior round one node, sick or healed, with Halden's plumbing in it."""
    ground("mat_flesh_healthy", -2.4, -2.4, 10.4, 10.4, 0, .08)
    w = "flesh_wall_infected" if sick else "flesh_wall"
    for i in range(3):
        for z in (0, 1):
            for n, i0, j0, y in ((w, i, 2, N), ("flesh_wall", 0, i, W), (w if i else "flesh_wall", 2, i, E)):
                if not (z == 0 and (y, i) in ((N, 0), (W, 1), (E, 1))):
                    put(n, i0, j0, y, k=z)
        for j in range(3):
            put("fold_ceiling", i, j, 90 * ((i + j) % 2), k=1)
    put("valve_door" if sick else "valve_door_open", 0, 2, 0, dy=1.75), put("warden_alcove", 2, 1, E + 180, dx=1.45), put("vessel_tunnel", 0, 1, 90, dx=-3.6), put("valve_door_open", 0, 1, 90, dx=-1.7)
    put("cartilage_arch_large", 1, 0, 0, dy=.6)
    put("infected_node" if sick else "infected_node_healed", 1, 1, 160, dx=.6, dy=1.4)
    s = "hanging_sac_infected" if sick else "hanging_sac"
    put(s, 0, 1, dx=.9, dy=.6, dz=4.6), put(s, 2, 1, dx=-.6, dy=1.6, dz=4.4), put("hanging_sacs" if not sick else s, 0, 2, dx=.4, dy=-.6, dz=5), put("membrane_curtain", 2, 2, 30, dx=-.4, dy=.2, dz=3.6)
    put("drill_pipe_wound", 1, 2, 180, dx=1.4, dy=1.25, dz=2.6), put("amber_tank", 2, 2, 200, dx=.1, dy=.3), put("sign_stake_walls", 2, 1, 165, dx=-.7, dy=-.5), put("sign_stake_bucket", 2, 2, 190, dx=-1.0, dy=-.9)
    put("cable_clamp", 0, 0, 90, dx=1.4 - 2.75, dy=1.3, dz=1.9), put("tissue_ledge", 1, 2, 180, dx=-1.2, dy=1.3, dz=1.4)
    c = (1, .5, .15) if sick else (.45, .85, 1)
    for x, y, z, e in ((4.6, 3.9, 1.6, 45), (.9, 4.6, 3.5, 20), (7.4, 5.6, 3.3, 20), (.4, 7.4, 3.4, 16)):
        P.light("POINT", (x, y, z), e, c, .3)
    P.light("POINT", (8.1, 7.2, 1), 12, (1, .5, .15), .2), P.light("POINT", (8.4, 4, 2.2), 14, (.45, .85, 1), .2), P.light("AREA", (4, -1, 5), 120, (1, .75, .65), 3, (4, 6, 1)), P.light("POINT", (-4, 4, 1.8), 40, (1, .6, .5), .3)
    P.light("POINT", (0, 11, 2), 30, (.6, .8, 1), .3)


def rig():
    """Four by three decks round the bore, over a dark drop."""
    for i in range(4):
        for j in range(3):
            put("rig_deck_well" if (i, j) == (1, 1) else "rig_deck_torn" if (i, j) == (3, 0) else "rig_deck", i, j)
    for i in range(3):
        put("rig_rail", i, 2)
    put("rig_rail_corner", 3, 2), put("rig_rail", 3, 1, E), put("rig_rail", 0, 0, W), put("rig_rail_gate", 0, 1, W), put("rig_rail", 0, 2, W)
    for k in (0, 1):
        put("rig_tower", 1, 1, k=k)
        put("bore_shaft", 1, 1, 0, k=k, dz=-.8)
    put("bore_shaft", 1, 1, 0, k=-1, dz=-.8), put("bore_head", 1, 1, 0, k=-1, dz=-.8)
    put("rig_cabin", 3, 2, 150, dx=-.3, dy=-.1), put("feed_valve_1", 0, 2, 180, dx=.6, dy=.7), put("pump_bank", 2, 2, 180, dx=-1.0, dy=1.0), put("escape_capsule", 3, 1, 120, dx=.2, dy=-.6)
    put("hose_reel", 0, 1, 230, dx=-.6, dy=.2), put("floodlight_array", 0, 0, 200, dx=-1.0, dy=-1.0), put("crane_hook", 2, 0, 30, dx=.6, dy=1.6, dz=7.6), put("cargo_net", 2, 0, 0, dx=.6, dy=1.6, dz=3.02)
    put("drill_pipe_stack", 0, 1, 0, dx=.2, dy=-2.2), put("amber_tank", 2, 1, 200, dx=.4, dy=1.2)
    P.light("SPOT", (-1, -.4, 5.6), 2600, (1, .86, .66), .5, (6, 6, .5), 100), P.light("POINT", (11.8, 7.8, 2.3), 40, WARM, .2), P.light("POINT", (4, 4, -5), 500, (1, .45, .12), 1.5)
    P.light("AREA", (5, 14, 9), 900, (.4, .7, 1), 6, (5, 4, 0)), P.light("POINT", (12.0, 3.6, 3.6), 30, (1, .2, .1), .1), P.light("POINT", (6.5, 3.6, 5.5), 60, COLD, .3)


def quarters():
    """Three cells by two, dressed only with ready-made groups."""
    shell(3, 2, ["floor_plate", "floor_concrete"], ["ceiling_light", "ceiling_plain"], {(1, 1, N): "wall_vent", (2, 1, E): "wall_doorway"})
    n = 1.6
    put("set_bunk_a", 0, 1, S, dx=.2, dy=n), put("set_bunk_b", 0, 0, E, dx=-n, dy=.9), put("set_notices_a", 1, 1, S, dx=.1, dy=n, dz=1.5), put("set_tea_c", 2, 1, S, dx=-.3, dy=n)
    put("set_tea_a", 1, 1, 30, dx=-.7, dy=-1.4), put("set_drying_a", 1, 0, 100, dx=-1.0, dy=.6), put("set_luggage_a", 1, 1, 160, dx=1.0, dy=.9), put("set_cables_a", 1, 1, S, dy=n, dz=3.1), put("set_cables_a", 0, 1, S, dy=n, dz=3.1)
    put("set_drying_b", 1, 0, 0, dx=0, dy=-n)
    P.light("AREA", (0, 3.4, 3.5), 110, WARM, .8, (0, 4, 0)), P.light("AREA", (8, 3, 3.5), 100, WARM, .8, (8, 4, 0)), P.light("POINT", (3.6, 2.9, 1.6), 10, WARM, .1), P.light("POINT", (7.6, 1.2, .9), 8, (1, .45, .2), .2), P.light("POINT", (4, -.6, 2.9), 25, COLD, .3)


def store():
    shell(3, 2, ["floor_concrete"], ["ceiling_open", "ceiling_light"], {(1, 1, N): "wall_breached", (2, 1, E): "wall_doorway"})
    n = 1.6
    put("set_bench_a", 0, 1, S, dx=.1, dy=n), put("set_tools_a", 0, 1, E, dx=-n, dy=.2, dz=1.7), put("set_pipes_a", 2, 1, S, dy=n), put("set_fall_a", 1, 1, S, dx=.2, dy=n)
    put("set_pipes_b", 0, 0, 0, dy=1.2, dz=3.62), put("set_pipes_b", 1, 0, 0, dy=1.2, dz=3.62), put("set_crates_a", 2, 1, -120, dx=.2, dy=-1.3), put("set_rubble_a", 1, 1, S, dx=1.8, dy=n), put("set_rubble_c", 2, 1, S, dx=n, dy=n)
    put("set_cables_c", 0, 1, 140, dx=1.7, dy=-1.2), put("set_crates_b", 0, 0, 70, dx=-.9, dy=.9), put("set_tools_b", 0, 0, E, dx=-n, dy=1.3)
    P.light("AREA", (0, 3.6, 3.5), 120, WARM, .8, (0, 4, 0)), P.light("POINT", (.5, 5.2, 1.7), 9, WARM, .1), P.light("POINT", (5.2, 4.6, 1.9), 22, COLD, .2), P.light("AREA", (8, 2.5, 3.5), 90, WARM, .8, (8, 4, 0)), P.light("POINT", (4, -.4, 2.8), 25, COLD, .3), P.light("POINT", (4, 7.4, 2.2), 60, (.5, .7, 1), .4)


def grotto():
    """A bare cave box: rough planes and nothing else but the rock groups."""
    import bpy
    ground("mat_rock", -2, -2, 10, 7, 0, .06)
    for loc, rx, rz in (((4, 6, 2), 90, 0), ((-1, 2, 2), 90, 90), ((9, 2, 2), 90, -90), ((4, 2, 4), 180, 0)):
        before = set(bpy.data.objects)
        ground("mat_rock", -6, -5, 6, 5, 0, .07)
        o = (set(bpy.data.objects) - before).pop()
        o.location, o.rotation_euler = loc, (math.radians(rx), 0, math.radians(rz))
    put("set_shelf_b", 0, 0, S, dx=2.2, dy=5.95), put("set_shelf_a", 0, 0, E, dx=-.95, dy=2.6), put("set_stone_a", 0, 0, 20, dx=5.0, dy=3.6, dz=4), put("set_stone_b", 0, 0, -20, dx=5.0, dy=3.6), put("set_stone_c", 0, 0, 0, dx=6.9, dy=4.7), put("set_roots_a", 0, 0, S, dx=4.9, dy=5.9, dz=4), put("set_crystals_a", 0, 0, 200, dx=7.9, dy=2.3), put("set_crystals_c", 0, 0, 160, dx=.6, dy=4.9)
    put("set_rubble_b", 0, 0, S, dx=6.6, dy=5.95), put("set_crystals_b", 0, 0, W, dx=8.9, dy=3.8, dz=1.9), put("set_shrine_b", 0, 0, 170, dx=2.4, dy=2.6), put("set_roots_b", 0, 0, 0, dx=1.6, dy=3.4, dz=4), put("set_roots_c", 0, 0, 0, dx=6.4, dy=1.6)
    P.light("POINT", (1.5, 5.3, 1.35), 25, WARM, .08), P.light("POINT", (2.6, 2.0, .5), 9, WARM, .08), P.light("POINT", (.7, 4.4, .9), 14, (1, .5, .15), .2), P.light("AREA", (7, 0, 3.6), 130, (.55, .75, 1), 2, (6, 4, .5)), P.light("POINT", (7.8, 3.2, 1.0), 14, (.6, .8, 1), .3), P.light("POINT", (4.2, 4.6, 2.9), 22, COLD, .3)


SCENES = {"quarters": quarters, "store": store, "grotto": grotto, "rig": rig, "fever": lambda: fever(True), "healed": lambda: fever(False), "lab": lambda: cave(True), "cave": lambda: cave(False), "workshop": workshop, "bench": workshop, "washroom": washroom, "hall": hall, "mine": mine, "mine_cross": mine}
SHOTS = {
    "quarters": ((9.0, .2, 1.7), (1.6, 4.2, 1.1), 18, []),
    "store": ((8.6, -1.0, 1.7), (2.2, 4.8, 1.3), 18, []),
    "grotto": ((4.6, -1.6, 1.7), (4.0, 4.6, 1.5), 17, []),
    "rig": ((3.2, -1.7, 1.75), (6.2, 5.6, 1.9), 17, [((5.0, 1.6), 200)]),
    "fever": ((3.0, -1.7, 1.8), (4.4, 7, 2.0), 17, [((6.6, 3.0), 200)]),
    "healed": ((3.0, -1.7, 1.8), (4.4, 7, 2.0), 17, [((6.6, 3.0), 200)]),
    "lab": ((3.2, -.9, 1.6), (4.3, 5, 1.0), 20, []),
    "cave": ((9.2, -1.9, 2.0), (3.0, 3.6, .9), 19, [((6.9, 4.9), 200)]),
    "workshop": ((9.3, -.9, 1.7), (1.0, 4.6, 1.2), 20, [((5.2, 2.0), 30)]),
    "bench": ((2.6, 1.6, 1.7), (-.3, 5.4, 1.1), 22, []),
    "washroom": ((5.2, -1.2, 1.7), (-.6, 1.2, 1.0), 20, []),
    "hall": ((9.2, -1.2, 1.7), (1.5, 5.6, 3.2), 17, [((6.6, 3.4), 30)]),
    "mine": ((.75, -1.6, 1.65), (-.1, 8, 1.35), 21, [((.95, 5.9), 180)]),
    "mine_cross": ((-.8, 9.9, 1.65), (2.6, 13.2, 1.3), 20, []),
    "room": ((-1.2, 5.2, 1.7), (6, -.6, 1.4), 20, [((4.6, 2.2), 200)]),
    "room_back": ((8.9, -.9, 1.7), (.5, 5.4, 1.5), 20, [((3.4, 3.4), 20)]),
    "corridor": ((4.3, 7.0, 1.7), (4, 14, 1.45), 22, [((4.5, 11.6), 180)]),
    "junction": ((4.6, 10.4, 1.7), (7.5, 13.4, 1.5), 20, []),
    "stairs": ((8.0, .3, 1.7), (16, 0, 2.2), 22, [((13.6, .5), 90)]),
    "seam": ((3.2, 12.8, 1.7), (5.8, 14.6, 1.7), 20, []),
}

if __name__ == "__main__":
    for name in args[1:] or SHOTS:
        pos, look, lens, figs = SHOTS[name]
        P.setup((1200, 700), 32, .02, exposure=.4)
        SCENES.get(name, level)()
        for (x, y), r in figs:
            P.figure((x, y, 2.05 if name == "stairs" else 0), r)
        P.shoot(out / f"test_{name}.png", pos, look, lens)
