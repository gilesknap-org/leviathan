"""Topside's scanned rock: the sea cliffs over the beach and the wall behind the yard (docs/LOOK.md)."""
import crags

MAT = "../../levels/topside/materials/"


def pieces(S):
    made = []

    def island():
        if not made: made.append(crags.level("topside"))
        return made[0]

    def cliff(asset, mat, tris, **how):
        face = S.one(S.scan(asset, "scan_" + asset)).thin(tris); face.mat = MAT + mat
        return [crags.cling(island(), face, **how)]
    coast, layers, blocks = ("coastal_cliff_02", "scan_coast"), ("namaqualand_cliff_01", "scan_layers"), ("namaqualand_cliff_02", "scan_blocks")
    return {
        # Over the beach, from the quay south to the sea cave
        "crags_wake": lambda: cliff(*coast, 32000, at=(90, 10, 37), yaw=-100, size=(36, 21), reach=20, foot=1.0),
        "crags_south": lambda: cliff(*blocks, 30000, at=(87, 10, 67), yaw=-102, size=(34, 21), reach=20, foot=1.0),
        "crags_head": lambda: cliff(*layers, 26000, at=(75, 11, 101), yaw=-121, size=(34, 22), reach=22, foot=1.0),
        # Behind the camp
        "crags_camp": lambda: cliff(*coast, 30000, at=(98, 10, -16), yaw=-97, size=(32, 21), reach=20, foot=0.8, flip=True),
        "crags_north": lambda: cliff(*blocks, 30000, at=(98, 10, -47), yaw=-91, size=(34, 21), reach=20, foot=0.8, flip=True),
        # Over the yard
        "crags_yard": lambda: cliff(*layers, 30000, at=(33, 29, 15), yaw=-90, size=(48, 24), reach=22, foot=17.5),
    }
