"""Proof that the kit fits: rooms, a corridor loop, a stair, a mine and a hall built only from exported glbs.
assemble.py <out dir> [shot ...]"""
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


SCENES = {"workshop": workshop, "bench": workshop, "washroom": washroom, "hall": hall, "mine": mine, "mine_cross": mine}
SHOTS = {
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
