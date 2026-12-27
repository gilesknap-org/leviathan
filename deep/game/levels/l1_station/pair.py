"""What Station Nine has for two players, and what of it one player sees as well (deep/docs/COOP_STORY.md)."""
import names
import solids

# The flooded tunnel's three bulkheads, floor centre and yaw; the way on is their -Z. pair_tunnel.gd has the same numbers.
BULKHEADS = ((6.7, -6.26, -31.6, -29), (5.8, -6.63, -41.5, 40), (-0.9, -6.3, -47.9, 57))


# What stands where two have the glass wall, the wheels, the drain and the main valve of the valve room (pair_valves.gd): (name, x, z)
CLEARED = (("pipe_valve", -9.0, -47.8), ("pipe_stand", -9.0, -47.8), ("pillar_steel", -12, -48), ("crate_steel", -10.4, -45.4), ("crate_wood", -17.0, -44.9), ("barrel_group", -19.0, -45.2), ("pipe_straight", -9.3, -46.6),
           ("cable_bundle", -10.2, -47.0), ("sandbags", -9.0, -51.5), ("cable_reel", -18.6, -50.7))
# And the pump taken apart in the middle of it: everything on the floor in here
APART = ((-16.7, -50.3), (-12.4, -47.6))


def clear(L):
    """One player keeps them, two do not have them."""
    left = set(CLEARED)
    for p in L.pieces:
        x, y, z = p["pos"]
        if not (-20 < x < -8 and -52 < z < -44 and -4.5 < y < -2.5) or p.get("layer"):
            continue
        mine = next((c for c in CLEARED if c[0] == p["name"] and abs(c[1] - x) < 0.3 and abs(c[2] - z) < 0.3), None)
        apart = APART[0][0] < x < APART[1][0] and APART[0][1] < z < APART[1][1] and not p["name"].startswith(("floor", "wall", "ceil", "shelf", "lamp_flood"))
        if mine or apart:
            left.discard(mine); p["layer"] = "solo_only"
    if left:
        raise SystemExit(f"pair.py: moved or gone from the valve room, look where it stands now: {sorted(left)}")


def add(L):
    # The Line is handed out on the jetty; the middle of it is let down from underneath (pair_jetty.gd)
    L.node("PairJetty", (0, 0, 0), name="PairJetty", groups=["coop_only"])
    # Live Wire: dead shutters in the bulkheads, which only a suit at the end of a live Line opens (pair_tunnel.gd). One player finds them gone
    for n, (x, y, z, yaw) in enumerate(BULKHEADS):
        L.piece("corridor_bulkhead", x, y, z, yaw)
        m, turn = solids.Mesh(), solids.yaw_matrix(yaw)
        # From the frame out into the rock on every side
        for lo, hi in (((-3.4, -0.7, -0.17), (-1.62, 5.2, 0.17)), ((1.62, -0.7, -0.17), (3.4, 5.2, 0.17)), ((-1.62, 3.12, -0.17), (1.62, 5.2, 0.17)), ((-1.62, -0.7, -0.17), (1.62, 0.02, 0.17))):
            mid = [(a + b) / 2 for a, b in zip(lo, hi)]
            m.box("concrete", [b - a for a, b in zip(lo, hi)], turn @ mid + (x, y, z), turn, grime=0.5, wet=0.4)
        L.mesh(m, name=f"Bulkhead{n}")
    L.node("PairTunnel", (0, 0, 0), name="PairTunnel", groups=["coop_only"])
    # Two have the water 1.3 m lower (LOW in pair_tunnel.gd). What drifts on it would hang in the second shutter
    bag, = (p for p in L.pieces if p["name"] == "body_bag" and abs(p["pos"][0] - 6.2) < 0.1 and abs(p["pos"][2] + 41) < 0.1)
    bag["layer"] = "solo_only"; L.piece("body_bag", 9.6, -6.3, -37.6, 12, tilt=(0, 6), collide=False, layer="coop_only")
    # Where two come back to once the shutters are open, short of the first. Not in the group, or whoever goes on alone from
    # this save would find it gone and begin at the jetty; the flag is only ever set by two, so one player never saves here
    L.checkpoint("CheckTunnel", 4.2, -5.5, -28.0, -45, needs_flag="l1_live")
    # The Labelled Room: a glass wall across the valve room (pair_valves.gd)
    clear(L); L.node("PairValves", (0, 0, 0), name="PairValves", groups=["coop_only"])
    # The glass wall would cut the sign over the ladder where one player has it
    names.over(L, "^ SAFE ROOM", -20, -46.6, "w", y=-4, back=0.7, up=1.9, h=0.36, group="coop_only")
    # The Window Cleaner: the first flight down the shaft has fallen, and a cradle has to be fetched up instead (pair_shaft.gd)
    L.node("PairShaft", (0, 0, 0), name="PairShaft", groups=["coop_only"])
    m = solids.Mesh()
    for s in (-0.95, 0.95):
        a, b, c = (-3.4 + 0.7 * s, -0.1, -64.6 - 0.7 * s), (-4.3 + 0.7 * s, -0.75, -65.5 - 0.7 * s), (-4.7 + 0.7 * s, -1.9 - 0.3 * s, -65.8 - 0.7 * s)
        m.beam("steel_dark", a, b, (0.06, 0.26)); m.beam("steel_dark", b, c, (0.06, 0.22))
        a, b = (-9.2 + 0.7 * s, -4.0, -70.6 - 0.7 * s), (-8.5 + 0.7 * s, -3.55, -69.9 - 0.7 * s); m.beam("steel_dark", a, b, (0.06, 0.26))
    for i in range(3):
        m.box("floor_plate", (1.9, 0.045, 0.3), (-3.6 - 0.2 * i, -0.19 * (i + 1), -64.8 - 0.21 * i), solids.euler(y=44, z=(0, 3, -14)[i]))
    m.box("floor_plate", (1.9, 0.045, 0.3), (-9.0, -3.83, -70.4), solids.euler(y=44))
    L.mesh(m, solid=False, name="FallenStair", group="coop_only")
