"""What the Workings have for two players, and what of it one player keeps (deep/docs/COOP_STORY.md, section 8)."""

# What two do not have: there is something else in its place
ONE = ("StoreStair", "Solid_StoreStair", "LadderUp", "HookStore", "CulvertGate", "CulvertBars", "CulvertBolt")


def add(L):
    left = set(ONE)
    for c in L.custom:
        if c["name"] in ONE:
            c["group"] = "solo_only"; left.discard(c["name"])
    for n in L.nodes:
        if n.get("name") in ONE:
            n["groups"] = [*n.get("groups", []), "solo_only"]; left.discard(n["name"])
    if left:
        raise SystemExit(f"pair.py: gone from the level: {sorted(left)}")
    # Dead Weight: the ore hoist of the Timber Store (pair_store.gd)
    L.node("PairStore", (0, 0, 0), name="PairStore", groups=["coop_only"])
    # The gate in the culvert: two handles, so that both are there before the ledge (pair_culvert.gd)
    L.node("PairCulvert", (-4.1, -9.8, 24.7), 8, name="PairCulvert", groups=["coop_only"])
    # A ring on each pillar of the lift floor (pair_floor.gd)
    L.node("PairFloor", (0, 0, 0), name="PairFloor", groups=["coop_only"])
