"""The smallest useful level: two rooms, a cave with a pool, a shaft with a ledge. Copy this to start a new one."""
from cavekit import Level


def make():
    L = Level("example", "Worked example", seed=4)
    L.settings["environment"] = "cave"

    # Station rooms: 4 m grid, y is the floor
    L.room("Store", -8, 0, 4, 8, wall={"wall_panel@teal": 4, "wall_pipe@teal": 1}, floor="floor_plate")
    L.door(4, 6, "z", leaf="door_leaf", name="StoreDoor")
    L.piece("shelf", -6.5, 0, 1.0, 180); L.piece("crate_steel", -6.8, 0, 6.8, 12); L.piece("workbench", -2, 0, 7.4, 0)
    L.light("caged", -2, 4, 4)

    # A cave: overlapping shapes melt together; `floor` gives flat ground
    L.tunnel([(4.6, 0, 6), (9, 0, 6), (13, -0.6, 3)], radius=1.7)
    L.chamber((22, 1.5, 0), (11, 7, 9), floor=-1.0, wet=0.5, mineral=0.7)
    L.chamber((26, -1.5, 4), (5, 2.2, 4), floor=-2.4, wet=1.0)          # the pool's bed
    L.pillar(19, -3, -1, 7, radius=1.1)
    L.ledge((14, 1.6, -6), (22, 2.4, -7.5), width=2.6)
    L.shaft(33, -4, 4.0, -12, 8, flesh=0.35)
    L.tunnel([(27, -1, -2), (30, -1, -3.5)], radius=2.0)
    L.water(20, -2, 29, 10, -1.35)

    L.light("amber", 24, 0.5, -7); L.light("caged", 11, 1.6, 5.4); L.light("fill", 20, 4, 0, reach=16, energy=1.2); L.light("flood", 15, -1, 5, yaw=-60); L.light("fill", 33, 2, -4, reach=14, energy=1.0); L.light("shaft", 33, 7, -4, reach=22); L.light("bio", 27, -1, 6)
    L.scatter("rock_b", 0.10, up=(0.8, 1), align=0.6, scale=(0.4, 1.3), collide=False, cluster=0.5)
    L.scatter("pebbles", 0.35, up=(0.8, 1), align=0.8)
    L.scatter("stalactite", 0.12, up=(-1, -0.7), scale=(0.6, 1.8), cluster=0.4)
    L.scatter("fungus", 0.25, up=(0.3, 1), mask=("wet", 0.4), cluster=0.6, align=0.5)

    L.start(-6, 0, 4, -90)
    L.zone("Store", (-8, 0, 0), (4, 4, 8), "Store", music="calm")
    L.pickup("rivets", -2, 0.96, 7.3, 12)
    L.encounter("Cave", (14, -1, -6), (28, 4, 8), ["skitter*2"], spawns=[(29, -1, -3, 90)])
    L.mark("cave", 18, -1, 2); L.mark("shaft edge", 29.5, -1, -3)
    L.link((29.5, -1, -3), (33, -12, -4))
    L.floor_map("main", -3, 3)
    L.view("store", (-7, 1.6, 7), (2, 1.4, 3)); L.view("cave", (13, 0.9, 3), (24, 1, -2)); L.view("shaft", (29.5, 0.6, -3), (34, -6, -4))
    return L
