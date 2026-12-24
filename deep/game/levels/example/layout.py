"""The smallest useful level: two rooms, a cave with a pool, a shaft with a ledge. Copy this to start a new one."""
import sets
from cavekit import Level


def make():
    L = Level("example", "Worked example", seed=4)
    L.settings["environment"] = "cave"

    # Station rooms: 4 m grid, y is the floor
    L.room("Store", -8, 0, 4, 8, wall={"wall_panel": 4, "wall_pipe": 1}, floor={"floor_plate": 1, "floor_concrete": 2}, ceil={"ceil_light": 1, "ceil_pipe": 1, "ceil_panel": 1}, lit=0.7)
    L.door(4, 6, "z", leaf="door_bulkhead", name="StoreDoor")
    L.room("Bay", -8, -12, 4, -4, wall="wall_panel@mustard", ceil="ceil_pipe")
    L.door(-2, -4, "x", kind="open"); L.door(2, 0, "x", kind="open"); L.door(-6, -4, "x", leaf="door_blast")
    L.corridor((-2, -2), (2, -2))
    # Walls are 0.4 m deep at the ribs: a prop against one has its back 0.4 m from the grid line
    L.piece("shelf", -5.5, 0, 0.72, 180); L.piece("crate_steel", -6.6, 0, 6.6, 12); L.piece("workbench", -2, 0, 7.1, 0)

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
    L.path((13, -1, 3), (18, -1, 1), (24, -1, -3), (28, -1, -2.6))      # where people walk: joins the ends of the tunnels
    L.litter((10, -4, -12), (34, 8, 12))
    L.set(sets.survey_camp, 17.5, -1, -4.2, 200, ground=True); L.set(sets.fallen, 27.5, -1, -6.2, ground=True)
    L.set(sets.tea_break, 1.6, 0, 1.6, 180); L.set(sets.stores, -5.0, 0, -11.2, 180)
    L.scatter("stalactite", 0.12, up=(-1, -0.7), scale=(0.6, 1.8), cluster=0.4)
    L.scatter("amber_lump", 0.25, mask=("mineral", 0.75), align=0.9, sink=0.04)

    L.light("caged", -2, 3.6, -8)
    L.start(-6, 0, 4, -90)
    L.zone("Store", (-8, 0, 0), (4, 4, 8), "Store", music="calm")
    L.pickup("rivets", -2, 0.96, 7.05, 12)
    L.encounter("Cave", (14, -1, -6), (28, 4, 8), ["skitter*2"], spawns=[(29, -1, -3, 90)])
    L.mark("cave", 18, -1, 2); L.mark("shaft edge", 29.5, -1, -3)
    L.link((29.5, -1, -3), (33, -12, -4), enemies=False)
    L.floor_map("main", -3, 3)
    L.view("store", (-7, 1.6, 7), (2, 1.4, 3)); L.view("bay", (3, 1.6, -5), (-6, 1.3, -8)); L.view("cave", (13, 0.9, 3), (24, 1, -2)); L.view("fungi", (21.5, -0.6, 3.6), (24, -1, 2)); L.view("camp", (21, 0.65, 0.5), (17, -0.8, -5)); L.view("floor", (24.5, 0.65, 2.0), (22, -1.0, -7)); L.view("wall", (22, 1, 0), (18, 2, -9)); L.view("shaft", (29.5, 0.6, -3), (34, -6, -4))
    return L
