"""Proof that the kit fits: a room, a corridor loop and a stair built only from exported glbs.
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


SHOTS = {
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
        P.setup((1200, 700), 40, .02, exposure=.4)
        level()
        for (x, y), r in figs:
            P.figure((x, y, 2.05 if name == "stairs" else 0), r)
        P.shoot(out / f"test_{name}.png", pos, look, lens)
