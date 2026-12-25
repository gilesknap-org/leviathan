"""What holds things up: lines for the hooks, arms and brackets for the lamps, posts under the levers, joists under the wall stairs. No collision
anywhere, so no way changes. Lines have meshes of their own named ...Cords: the scan (deep/docs/FLOATING.md) looks at both their ends."""
import math

import numpy as np

from parts import at
from solids import Mesh, euler, look_basis
from steel import rig
from walls import end

UP = (0, 1, 0)


def build(L):
    m, c = Mesh(), Mesh()
    hooks(L, m, c); lamps(m, c); floods(L, m, c); stairs(m); small(m); gone(L)
    L.mesh(m, solid=False, name="Brackets"); L.mesh(c, solid=False, name="HoldCords")


def hooks(L, m, c):
    """Every hook is on a hoist line with a swivel, from the rock over it or from what is there."""
    under = dict(HookRing2=16.75, HookRing4=27.65, HookRing6=47.25)          # the drill deck, and two of her vessels
    for n in L.nodes:
        if n["type"] != "GrapplePoint": continue
        p = np.array(n["pos"], float); top = p + (0, 0.42, 0); m.tube("steel", [top - (0, 0.1, 0), p + (0, 0.17, 0.0)], 0.022, 6)          # the ring stands upright, whichever way it faces
        m.lathe("paint_orange", [(0.0, -0.16), (0.055, -0.15), (0.085, -0.05), (0.085, 0.07), (0.04, 0.12), (0.0, 0.13)], top, None, 10, wear=0.8, grime=0.3)
        y = under.get(n["name"]); c.rod("steel_dark", top, (p[0], y, p[2]) if y else end(top, UP, dict(HookCrown=13.6, HookSpan=6.3, HookPump=4.2).get(n["name"], 34), 0.12, 60), 0.022, 6)


def arm(m, c, tip, out, guess, stay=1.5):
    """A lamp arm from the wall that lies towards `out`, with a line from higher up the wall to its tip."""
    tip = np.array(tip, float); w = end(tip, out, guess, 0.15); m.beam("steel_dark", tip, w, (0.07, 0.09), grime=0.5); q = tip + (0, stay, 0); c.rod("steel_dark", end(q, out, guess, 0.12), tip + (0, 0.03, 0), 0.012, 5)


def lamps(m, c):
    d = lambda deg: at(deg, 1)
    arm(m, c, (22.4, 23.83, 32.6), d(45), 4.4); arm(m, c, (*at(146, 38.8, 14.63),), d(140), 4.4)
    # Over the separator's door, from the front of the room
    p = np.array((13.2, 8.23, -36.5)); m.beam("steel_dark", p, (13.2, 8.23, -40.02), (0.07, 0.09), grime=0.5); c.rod("steel_dark", (13.2, 9.7, -40.02), p + (0, 0.03, 0), 0.012, 5)
    # On the crown they are tied to the stays of the deck
    for x, z, a, b in ((9.4, -11.6, 9.5, -12.6), (9.4, 6.8, 9.5, 8.0), (-5.8, 5.0, -6.6, 4.5)):
        top = 23 + 36 * math.sqrt(1 - ((math.hypot(a, b) * 1.15) / 44) ** 2); k = 1 + 0.15 * (43.43 - 39.9) / (top - 39.9); m.beam("steel_dark", (x, 43.43, z), (a * k, 43.45, b * k), (0.05, 0.06), grime=0.4)
    from play import POST                      # the yellow lamp on its hook
    x, y, z = POST; m.rod("steel_dark", (x + 1.05, y + 1.84, z - 0.6), (x + 1.05, y + 2.03, z - 0.6), 0.01, 6)


def stand(L, m, p, posts=(), w=1.15, back=None, c=None, tie=None):
    """A small grating for a lamp on three legs. A lamp tips forward with its legs, so the grating is tipped the same way, and
    a wire from its neck goes `back` to the wall, or up to the point `tie`."""
    p = np.array(p, float); l = min(L.lights, key=lambda k: np.linalg.norm(np.array(k["pos"]) - p) + 99 * (k["kind"] != "flood"), default=dict(yaw=0, pitch=0)); r = euler(x=l["pitch"], y=l["yaw"]); m.box("grate", (w, 0.05, w), p - r @ (0, 0.025, 0.25), r, bevel=0.01, grime=0.5)
    for s in (-1, 1): m.beam("steel_dark", p + r @ (-w / 2, -0.06, w * 0.4 * s - 0.25), p + r @ (w / 2, -0.06, w * 0.4 * s - 0.25), (0.06, 0.08), up=r @ (0, 1, 0), grime=0.4)
    if back is not None: h = p + r @ (0, 1.5, 0); c.rod("steel_dark", h, end(h, np.array(back[0]) + (0, 0.25, 0), back[1], 0.1, 24), 0.014, 5)
    if tie is not None: c.rod("steel_dark", p + r @ (0, 1.5, 0), tie, 0.014, 5)
    for a in posts: m.beam("steel_dark", a, p - (0, 0.05, 0), (0.14, 0.14), grime=0.4)


def floods(L, m, c):
    """The floodlights stand on tripods: here is what under their feet."""
    for l in (-3.6, 3.6): p = rig(34.7, l, 33.85); stand(L, m, p, [p - (0, 0.5, 0)], 1.3, c=c, tie=rig(36.2, l * 0.76, 36.66))
    for l in (-6.6, 6.6): p = rig(27.0, l, 20.2); stand(L, m, p, [p - (0, 3.25, 0)])
    out = [((42.3, 22.4, 3.0), (1, 0, 0), 4.2), ((42.3, 22.4, 13.5), (1, 0, 0), 3.2), ((42.3, 22.4, 24.0), (1, 0, 0), 3.0)]
    out += [(at(phi, r, y), at(phi, 1), g) for phi, r, y, g in ((28, 38, 10.0, 1.2), (60, 38, 10.0, 4.4), (92, 38, 10.0, 4.6), (125, 37, 8.0, 1.4))]
    for p, d, guess in out:
        p, d = np.array(p, float), np.array(d, float); s = np.array([-d[2], 0, d[0]]); stand(L, m, p, w=1.7, back=(d, guess + 1), c=c)
        for e in (-0.42, 0.42): a = p + s * e - (0, 0.17, 0); m.beam("rust", a, end(a, d, guess, 0.3), (0.2, 0.24), grime=0.5); m.beam("rust", a + d * 0.55, a + d * 0.5 + (0, 0.17 + 0.5 * 0.68, 0), (0.1, 0.1), grime=0.5)
        a = p + d * 0.1 - (0, 0.2, 0); m.beam("rust", a, end(a, d * 1.0 - (0, 0.8, 0), guess * 1.2, 0.3), (0.29 if d[0] == 1 else 0.2,) * 2, grime=0.5)


def stairs(m):
    """Raking struts out of the wall under the three flights and their landings, each with a bearer across."""
    for phi, y in ((124.8, 20.0), (132.2, 17.16), (138.4, 14.65), (145.6, 11.96), (152.1, 9.3), (158.4, 6.94)):
        a = at(phi, 37.4, y - 0.3); m.beam("rust", a, end(a, at(phi, 1) - (0, 0.8, 0), 6.0, 0.3), (0.32, 0.4), grime=0.6); m.beam("rust", at(phi, 36.4, y - 0.2), at(phi, 38.4, y - 0.2), (0.16, 0.18), grime=0.6)


def gone(L):
    """Litter over a gap between boards or in the rock, a book where the memo lies, and growths that hung
    from the wall by one corner."""
    for name, at_ in (("book", (44.5, 20.8, -18.95)), ("toolbox", (-52.6, 115.9, -169.1)), ("tin", (-67.2, 123.4, -187.6)), ("cable_clamp", (26.9, 37.1, -45.0)),
            ("vessel_opening", (-3.4, 25.7, 71.5)), ("vessel_opening", (5.0, 25.3, 63.6)), ("vessel_opening", (4.3, 49.0, -59.6)), ("vessel_opening", (16.0, 51.4, -63.0)), ("vessel_opening", (-2.1, 57.3, -109.6)), ("vessel_gill", (6.1, 50.0, -61.3)), ("vessel_opening", (-32.6, 30.5, 29.7)), ("vessel_opening", (-27.7, 29.6, 34.3)), ("vessel_opening", (-64.6, 35.9, -11.2)), ("vessel_opening", (-72.1, 11.0, -12.8)), ("vessel_opening", (3.2, 45.1, -40.2)), ("vessel_opening", (-2.2, 45.7, -46.5)), ("shell_cluster_large", (-73.8, 98.0, -121.3))):
        k = min((i for i, p in enumerate(L.pieces) if p["name"] == name), key=lambda i: math.dist(L.pieces[i]["pos"], at_), default=None)
        if k is not None and math.dist(L.pieces[k]["pos"], at_) < 1.4: del L.pieces[k]
        else: print("hold: no", name, "there any more", None if k is None else L.pieces[k]["pos"])


def small(m):
    # The gallery's landing: two struts out of the wall
    for a in ((22.3, 20.86, 33.6), (20.6, 20.86, 33.6)): m.beam("rust", a, end(a, at(32, 1) - (0, 0.9, 0), 5.0, 0.3), (0.26, 0.32), grime=0.6)
    m.beam("steel_dark", (31.0, 16.98, 24.8), (31.0, 18.05, 24.8), (0.09, 0.09), grime=0.4); m.box("steel_dark", (0.3, 0.03, 0.3), (31.0, 17.01, 24.8), 0, bevel=0.006)          # the loader's lever
    m.beam("steel_dark", (20.6, 3.98, -49.9), (20.6, 5.15, -49.9), (0.09, 0.09), grime=0.4); m.box("steel_dark", (0.3, 0.03, 0.3), (20.6, 4.01, -49.9), 0, bevel=0.006)          # the stamps'
    # A shelf in the Mud House for the lamp and the slip under it
    m.span("wood_dark", (35.95, 18.79, 39.32), (37.35, 18.82, 39.82), bevel=0.006, wear=0.6)
    for x in (36.15, 37.15): m.beam("steel_dark", (x, 18.77, 39.38), (x, 18.5, 39.8), (0.03, 0.03)); m.beam("steel_dark", (x, 18.775, 39.35), (x, 18.775, 39.82), (0.03, 0.03))
    # The third wheel's spindle, out of the end of the line it shuts
    a, b = np.array((8.6, 41.3, 5.4)), np.array((9.4, 41.0, 5.9)); m.rod("steel", a, b, 0.045, 10, wear=0.8); m.lathe("steel_dark", [(0.0, -0.1), (0.5, -0.1), (0.5, 0.06), (0.16, 0.12), (0.12, 0.3), (0.0, 0.3)], b, look_basis(a - b), 16, grime=0.4)
    # The bridge waits under the yard on two runners
    for s in (-1, 1):
        d = np.array((6.5, 0, 3.0)) / 7.16; o = np.array((-d[2], 0, d[0])) * 1.1 * s; q = np.array((34.3, 16.13, 16.95)) + o; m.beam("steel_dark", q - d * 4.2, q + d * 3.4, (0.12, 0.14), grime=0.5)
        for k in (-3.9, 3.1): m.beam("steel_dark", q + d * k, q + d * k + (0, 0.75, 0), (0.09, 0.09), grime=0.5)
