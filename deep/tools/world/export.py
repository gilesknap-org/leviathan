"""Writes meshes and level data for the Godot side (res://world/build/)."""
import json
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
BUILD = HERE / ".tools/build"


LETTERS = ("mat_papers", "mat_home", "own_", "sign_", "poster_", "name_")


def lettered(material, v, n, idx, uv):
    """Stops the build when something that is printed on would read backwards, seen from the side its face looks to."""
    if uv is None or not str(material).startswith(LETTERS) or not np.any(uv):
        return
    v, n, uv, t = np.asarray(v, float), np.asarray(n, float), np.asarray(uv, float), np.asarray(idx).reshape(-1, 3)
    a, b = v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]
    p, q = uv[t[:, 1]] - uv[t[:, 0]], uv[t[:, 2]] - uv[t[:, 0]]
    # Which way round the picture lies on the face: right and down of the picture, and the way the face looks, are left-handed
    turn = np.sign(p[:, 0] * q[:, 1] - p[:, 1] * q[:, 0]) * np.sign((np.cross(a, b) * n[t].sum(1)).sum(1))
    size = np.linalg.norm(np.cross(a, b), axis=1)
    if size @ (turn > 0) > .02 * size.sum():
        raise SystemExit(f"MIRRORED: the lettering of {material} at {v[t[turn > 0]].reshape(-1, 3).mean(0).round(2)} reads backwards")


class Blob:
    """One binary file plus the offsets into it. Flips winding for Godot."""
    def __init__(self, path):
        path.parent.mkdir(parents=True, exist_ok=True)
        self.f, self.at = open(path, "wb"), 0

    def put(self, arr, dtype):
        b = np.ascontiguousarray(arr, dtype).tobytes()
        self.f.write(b); self.at += len(b)
        return [self.at - len(b), len(b)]

    def index(self, idx):
        return self.put(np.asarray(idx)[:, ::-1], np.int32)

    def surface(self, material, v, n, c, idx, uv=None, lods=()):
        lettered(material, v, n, idx, uv)
        s = dict(m=material, v=self.put(v, np.float32), n=self.put(n, np.float32), c=self.put(np.clip(np.asarray(c) * 255 + 0.5, 0, 255), np.uint8), i=self.index(idx))
        if uv is not None and np.any(uv):
            s["uv"] = self.put(uv, np.float32)
        s["lods"] = [[float(e), self.index(i)] for e, i in lods if 0 < len(i)]
        return s

    def mesh(self, mesh, offset=(0, 0, 0)):
        return [self.surface(m, v - np.asarray(offset, np.float32), n, c, i, uv) for m, v, n, c, uv, i in mesh.surfaces()]


class LevelOut:
    def __init__(self, id):
        self.dir = BUILD / id
        self.blob = Blob(self.dir / "data.bin")
        self.chunks, self.info = [], {}

    def chunk(self, key, org, v, n, c, idx, lods, hull, occluder, uv=None):
        # Drop levels of detail that save too little to matter
        keep, last = [], len(idx)
        for err, i in lods:
            if len(i) < last * 0.75:
                keep.append((err, i)); last = len(i)
        rec = dict(key=list(key), org=[float(x) for x in org], tris=len(idx), surface=self.blob.surface("rock", v, n, c, idx, uv, lods=keep),
            hull_i=self.blob.index(hull))
        if occluder:
            rec["occ"] = [self.blob.put(occluder[0], np.float32), self.blob.index(occluder[1])]
        self.chunks.append(rec)

    def write(self, data):
        self.blob.f.close()
        (self.dir / "level.json").write_text(json.dumps(data | {"chunks": self.chunks, "info": self.info}, default=lambda o: o.tolist() if hasattr(o, "tolist") else float(o)))


def _themed(kit, name, theme):
    return bool(set(kit.build(name)[0].parts) & set(kit.THEMES[theme]))


def write_kit(names=None):
    import kit
    blob, table = Blob(BUILD / "kit/kit.bin"), {}
    if names is None:
        names = list(kit.PIECES)
        names += [f"{n}@{t}" for n in kit.PIECES if n.startswith("wall_") or n in ("door_leaf", "ceil_panel", "locker", "counter", "container") for t in kit.THEMES if _themed(kit, n, t)]
    for name in names:
        m, collide, far = kit.build(name)
        lo, hi = m.bounds()
        if collide == "box":
            collide = [(lo, hi)]
        table[name] = dict(surfaces=blob.mesh(m), lo=lo, hi=hi, far=far, tris=m.count(), collide=collide)
    blob.f.close()
    (BUILD / "kit/kit.json").write_text(json.dumps(table, default=lambda o: o.tolist() if hasattr(o, "tolist") else float(o)))
