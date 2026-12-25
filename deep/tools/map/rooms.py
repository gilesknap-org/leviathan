"""Names for rooms that are no zone of their own, so that the map can say which room is which. Only what is built.

level: [(title, x0, z0, x1, z1, height of the floor)]. A room shows its name once any of its floor has been seen. Titles are read by players.
"""
ROOMS = {
    "l1_station": [
        # zones, for the sake of a name in the middle
        ("Reception", -8, -20, 12, -4, 0), ("Canteen", -8, -44, 12, -24, 0), ("Workshop", 20, -40, 36, -24, 0),
        ("Airlock", -4, -4, 8, 4, 0), ("Sick bay", 12, -16, 20, -8, 0), ("Dormitory A", -20, -40, -12, -32, 0), ("Dormitory B", -32, -40, -24, -32, 0),
        ("Washroom", -20, -28, -12, -20, 0), ("Common room", -40, -32, -28, -20, 0), ("Paint store", 36, -32, 44, -24, 0),
        ("Boiler room", 44.5, -87, 55, -77, -4),
    ],
    "kettle": [
        ("Lift landing", .8, 10.2, 5.2, 14.7, 0), ("Kitchen", .4, -3.6, 7, -.1, 0), ("Snug", 9, 0, 14, 10, .6), ("Bunks", -7, 6, -.1, 7.4, 0), ("Staff corridor", 10, -8, 11.6, -.1, .6),
    ],
    "heights": [("Staff passage", 68, -4, 84, 4, 0)],
    "l2_workings": [("Pump house", 8, 80, 24, 92, -8.8), ("Shift office", -12, 40, 0, 48, 0), ("Blasting store", 40, 16, 48, 24, 0)],
}
