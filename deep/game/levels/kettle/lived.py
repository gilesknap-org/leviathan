"""The things people leave about when they have lived in one place for five months. Sets for L.set(...), see WORLD.md."""


def supper_over(s):
    """The end of a table somebody has just left. Origin on the floor at the middle of a place, table top at 0.775."""
    for name, x, z, yaw in (("bottle", 0.1, 0.1, 0), ("tin", -0.16, 0.12, 40), ("book", 0.28, -0.05, 25), ("sketchbook", -0.42, 0.02, -12)):
        s.piece(name, x, z, yaw, y=0.775, collide=False)


def pantry(s):
    """Everything that says PEAS. 1.2 m along a wall."""
    s.piece("crate_wood", 0.0, 0.0, 3); s.piece("crate_wood_small", -0.18, 0.0, 12, y=0.9, collide=False)
    for i in range(7):
        s.piece("tin", 0.17 + 0.09 * (i % 4), -0.12 + 0.1 * (i // 4), 0, y=0.9, collide=False, loose=0.1)


def reading(s):
    """Kit reads where Kit stops walking."""
    for i in range(6):
        s.piece("book", 0.02 * (i % 3), 0.0, 14 * i, y=0.032 * i, collide=False, loose=0.25)
    for x, z, yaw in ((0.3, -0.1, 20), (0.38, 0.22, -50), (-0.28, 0.16, 80)):
        s.piece("book", x, z, yaw)
    s.piece("mug", -0.2, -0.16, 40); s.piece("papers", 0.1, -0.4, 60)


def mending(s):
    """Anselm's corner: tools, wool, a boot with a hole."""
    s.on("crate_wood_small", 0, 0, 8, ("tin", -0.15, 0), ("mug", 0.14, 0.06), ("book", 0.02, -0.1, 30)); s.piece("toolbox", -0.55, 0.05, 25); s.piece("boots", 0.45, -0.1, 160); s.piece("cable_bundle", -0.55, -0.42, 30, scale=0.5)


def keep_warm(s):
    """What gathers round a boiler."""
    s.piece("boots", -0.2, 0, 175); s.piece("boots", 0.15, 0.02, 188); s.piece("helmet", 0.5, 0.05, 30); s.piece("mug", 0.42, -0.3, 0)


def greens(s):
    """Plants that have been told the sun is on its way."""
    s.piece("plant_pots", 0, 0, 0, loose=0.1); s.piece("bottle", 0.55, -0.2, 0); s.piece("tin", -0.5, -0.24, 0)


def fixing_radio(s):
    """A wireless in more pieces than it came in. On a bench top."""
    s.piece("tape_recorder", 0, 0, 10, collide=False); s.piece("papers", 0.35, -0.02, 80, scale=0.5, collide=False); s.piece("mug", -0.32, -0.05, 60, collide=False); s.piece("tin", -0.4, 0.08, 0, collide=False); s.piece("cable_bundle", 0.4, 0.05, 15, scale=0.28, collide=False)
