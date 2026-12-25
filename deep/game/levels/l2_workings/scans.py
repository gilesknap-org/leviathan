"""The Workings' scanned cliffs (docs/LOOK.md): only on the faces of the big rooms, never in a tunnel.
Kept free for the puzzle rooms to come (docs/COOP_STORY.md): x 50 to 75, z -15 to 9; x -79 to -65, z 32 to 40; the Bore from -16 to 48 degrees, y -10 to 1."""
import crags

RED = "../../levels/l2_workings/materials/scan_red_"


def pieces(S):
    rooms = []

    def lay(asset, tris, *a, **k):
        rooms or rooms.append(crags.level("l2_workings"))
        face = S.one(S.scan("namaqualand_" + asset, "scan_namaqualand_" + asset)).thin(tris)
        face.mat = RED + asset          # the shared pictures in this level's colours: materials.gd
        return crags.cling(rooms[0], face, *a, **k)

    return {
        "crags_store_e": lambda: [lay("cliff_01", 24000, at=(-70, 5.0, 37), yaw=90, size=(26, 12), reach=14, foot=0.0)],
        "crags_store_s": lambda: [lay("cliff_01", 16000, at=(-70, 5.0, 41), yaw=0, size=(19, 12), reach=14, foot=0.0, flip=True)],
        "crags_terrace": lambda: [lay("cliff_02", 26000, at=(65, 8.0, -19), yaw=180, size=(32, 10), reach=12, foot=4.5)],
        "crags_bench": lambda: [lay("cliff_01", 16000, at=(79, 6.0, -4), yaw=90, size=(19, 10), reach=10, foot=1.0)],
        "crags_yard_s": lambda: [lay("cliff_02", 26000, at=(12, 3.5, 34), yaw=0, size=(24, 10), reach=12, foot=0.0)],
    }
