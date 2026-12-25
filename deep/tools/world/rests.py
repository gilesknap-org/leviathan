"""Lays a level's rests.json (written by `build.sh mend`, see world/build/mender.gd) over its layout: what hung in the air is set down
or put on its wall, and what is fixed or goes a long way gets its brackets. Holds have no collision, so they change no way."""
import json

import numpy as np

import solids

CLOSE = 0.012
# Up to here a thing moves without its collision: nobody can tell, and the navigation stays as it was
WITH_COLLISION = (0.3, 0.25, 0.3)


class Rests:
    def __init__(self, path):
        d = json.loads(path.read_text()) if path.exists() else {}
        self.nodes, self.holds, self.at = d.get("nodes", {}), d.get("holds", []), {}
        for e in d.get("pieces", []):
            self.at.setdefault(self._key(e["what"], e["from"]), []).append(e)
        self.done = set()

    @staticmethod
    def _key(what, p):
        return what, *np.round(np.asarray(p, float), 1).tolist()

    def find(self, what, pos):
        pos = np.asarray(pos, float)
        for dx in (0, 0.05, -0.05):      # the place may round either way
            for dy in (0, 0.05, -0.05):
                for dz in (0, 0.05, -0.05):
                    for e in self.at.get(self._key(what, pos + (dx, dy, dz)), []):
                        if np.linalg.norm(np.asarray(e["from"]) - pos) < CLOSE:
                            self.done.add(id(e)); return e
        return None

    def apply(self, L):
        found = [(p, self.find(p["name"].replace("@", "-"), p["pos"])) for p in L.pieces]
        L.pieces[:] = [p for p, e in found if not e or e["by"] is not None]
        for p, e in found:
            if e and e["by"] is not None:
                if (np.abs(e["by"]) <= WITH_COLLISION).all():
                    p["stood"] = p["pos"]
                p["pos"] = tuple(np.asarray(p["pos"]) + e["by"])
                if "tilt" in e:
                    p["lean"] = np.array(e["tilt"]).T
        for l in L.lights:
            e = self.find("light:" + l["kind"], l["pos"])
            if e:
                l["pos"] = tuple((np.asarray(l["pos"]) + e["by"]).tolist())
        for n in L.nodes:
            e = self.nodes.get(n.get("name")) if n["type"] in ("Pickup", "LogEntry") else None
            if e:
                n["pos"] = tuple(e["at"]); n["pitch"], n["yaw"], n["roll"] = e["turn"]
            e = self.find("node", n["pos"])
            if e:
                n["pos"] = tuple((np.asarray(n["pos"]) + e["by"]).tolist())
        cells = {}
        for h in self.holds:
            cells.setdefault(tuple((np.asarray(h["a"]) // 24).astype(int).tolist()), []).append(h)
        for key in sorted(cells):
            m = solids.Mesh()
            for h in cells[key]:
                hold(m, h)
            L.mesh(m, solid=False, name="Holds", far=60)

    def scatter(self, name, bag):
        for pos, basis in bag:
            e = self.find("scatter:" + name, pos)
            if e and e["by"] is None:
                continue
            if e:
                pos = np.asarray(pos) + e["by"]
                if "tilt" in e:
                    basis = np.array(e["tilt"]).T @ np.asarray(basis)
            yield pos, basis

    def unused(self):
        return [f'{e["what"]} {e["from"]}' for es in self.at.values() for e in es if id(e) not in self.done]


def plate(m, p, n, r):
    """What the end is fixed with, flat on the surface."""
    m.cyl("steel_dark", r, 0.014, np.asarray(p) + np.asarray(n) * 0.004, solids.look_basis(n), seg=10, bevel=0.003)


def blind(m, a, axis, r):
    """A flange with nothing beyond it, bolted over the end of a pipe."""
    x = solids.look_basis(axis)
    m.lathe("steel_dark", [(0, -0.03), (r + 0.05, -0.03), (r + 0.05, 0.0), (r, 0.006), (r, 0.035), (r + 0.05, 0.035), (r + 0.05, 0.05), (r * 0.4, 0.062), (0, 0.062)], a, x, 14)
    for k in range(6):
        t = np.pi * k / 3; p = a + (x[:, 0] * np.cos(t) + x[:, 1] * np.sin(t)) * (r + 0.025); m.cyl("steel", 0.009, 0.022, p + axis * 0.056, x, seg=6, bevel=0.003)


def hold(m, h):
    a, b, n, r = np.array(h["a"]), np.array(h["b"]), np.array(h["n"]), h["r"]
    d = b - a; l = float(np.linalg.norm(d)); d = d / max(l, 1e-6)
    into = b + d * 0.02
    kind = h["kind"]
    if kind == "run":                    # a pipe goes on: straight, round one bend, or no further than a blind flange
        axis = np.array(h["axis"]); on = float((b - a) @ axis); c = a + axis * on; back = a - axis * 0.02
        if l < 0.02:
            blind(m, a, axis, r)
            return
        if np.linalg.norm(b - c) < 0.05:
            m.tube(h["mat"], [back, b + axis * 0.12], r, 14, grime=0.3); d = axis
        else:
            d = (b - c) / np.linalg.norm(b - c); m.tube(h["mat"], solids.fillet([back, c, b + d * 0.12], min(on * 0.9, 0.35, np.linalg.norm(b - c) * 0.8)), r, 14, grime=0.3)
            if on < r * 2:               # no room for a bend: a tee, shut off on its far side
                m.tube(h["mat"], [back, c + axis * (r + 0.05)], r, 14, grime=0.3); blind(m, c + axis * (r + 0.05), axis, r)
        if l > 0.12:                     # the joint
            m.lathe("steel_dark", [(r, -0.04), (r + 0.045, -0.04), (r + 0.045, 0.04), (r, 0.04)], a, solids.look_basis(axis), 14)
        m.lathe("steel_dark", [(r * 0.96, -0.1), (r + 0.075, -0.1), (r + 0.075, 0.022), (r + 0.06, 0.03), (r * 0.96, 0.03)], b, solids.look_basis(-d if abs(d @ n) < 0.8 else n), 14)
    elif kind == "duct":
        axis = np.array(h["axis"]); w, t = h["size"]; x = np.cross(n, axis); rot = np.stack([x, n, axis], 1)
        if l > 0.02:
            m.box("steel_galv", (w * 0.97, t * 0.97, l + 0.12), (a + into) / 2, rot, bevel=0.01, grime=0.3); m.box("steel_dark", (w + 0.1, t + 0.1, 0.04), b - axis * 0.01, rot, bevel=0.006)
        else:
            m.box("rubber", (w * 0.94, t * 0.94, 0.01), a - axis * 0.03, rot, bevel=0)
            for s in (-1, 1):
                m.box("steel_dark", (0.04, t + 0.03, 0.05), a + x * s * (w / 2), rot, bevel=0.004); m.box("steel_dark", (w + 0.03, 0.04, 0.05), a + n * s * (t / 2), rot, bevel=0.004)
            for k in range(1, int(t / 0.07)):
                m.box("steel_dark", (w, 0.012, 0.045), a + n * (k * t / int(t / 0.07) - t / 2), rot @ solids.euler(x=35), bevel=0)
    elif kind == "rod":
        m.rod(h.get("mat", "steel_dark"), a, into, r, 6); plate(m, b, n, r * 2.6)
    elif kind == "post":
        m.rod("steel_dark", a, b + d * 0.12, max(r, 0.022), 8); plate(m, b, n, 0.07)
    elif kind == "leg":                  # packing under a foot
        m.box(h["mat"], (2 * r, l + 0.25, 2 * r), (a[0], a[1] - (l + 0.25) / 2, a[2]), bevel=0.01, grime=0.3)
    elif kind == "flex":
        m.rod("rubber", a, into, r, 6); plate(m, b, n, 0.05)
    elif kind == "arm":
        m.rod("steel_dark", a, into, r, 8); plate(m, b, n, 0.07)
        if l > 0.5 and abs(d[1]) < 0.5:
            m.rod("steel_dark", a + d * min(l * 0.45, 0.5), into - np.array([0, min(l * 0.5, 0.45), 0]), r * 0.7, 6)
    elif kind == "tie":
        t = np.linspace(0, 1, 9)[:, None]; sag = 0.06 * l if abs(d[1]) < 0.8 else 0.0
        m.tube("rubber", a + (into - a) * t - np.array([0, 1, 0]) * sag * 4 * t * (1 - t), r, 6); plate(m, b, n, 0.045)
    elif kind == "clamp":
        axis = np.array(h["axis"]); w = max(r * 0.22, 0.02)
        m.lathe("steel_dark", [(r * 0.98, -w), (r + 0.022, -w), (r + 0.022, w), (r * 0.98, w)], a, solids.look_basis(axis), 14)
        bar = float(np.clip(r * 0.24, 0.018, 0.05)); start = a + d * r * 0.9
        if r > 0.13:                     # a heavy pipe has two rods to it
            for s in (-1, 1):
                off = np.cross(axis, d); off = off / max(np.linalg.norm(off), 1e-6) * s * r * 0.72
                m.rod("steel_dark", a + off, into + off, bar * 0.7, 8)
            m.box("steel_dark", (r * 2.1, 0.016, w * 3.2), b + n * 0.006, np.stack([np.cross(n, axis) / max(np.linalg.norm(np.cross(n, axis)), 1e-6), n, axis - n * (axis @ n)], 1), bevel=0.003) if abs(axis @ n) < 0.5 else plate(m, b, n, r)
        else:
            m.rod("steel_dark", start, into, bar, 8); plate(m, b, n, bar * 2.6)
    else:
        raise SystemExit(f"rests.json: no such hold as {kind}")
