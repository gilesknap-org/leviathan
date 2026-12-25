"""The Engine's scanned rock (docs/LOOK.md): the wall behind the yard, its one open face of real stone that people walk past.
The sea cliff below the rope was tried too: from the water it wins, but there nobody stands, and from the edge above one looks behind it."""
import crags

HERE = "../../levels/l5_engine/materials/"


def face(S, asset, tris, mat):
    """A scan with its shared pictures, in this level's own colours."""
    p = S.one(S.scan(asset, "scan_" + asset)).thin(tris); p.mat = HERE + mat
    return p


def pieces(S):
    L = crags.level("l5_engine")
    return {
        "crags_yard": lambda: [crags.cling(L, face(S, "namaqualand_cliff_01", 26000, "scan_yard"), at=(39.0, 23.4, 12.0), yaw=90, size=(32, 14), reach=18, foot=16.8, out=1.0)],
    }
