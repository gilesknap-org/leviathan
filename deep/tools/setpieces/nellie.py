"""The salvage cutter Nellie, whole and wrecked. Waterline at z = 0, bow to +Y.
Every turning part turns about its own Blender Y (Godot Z), except crane and
searchlight, which slew about Blender Z (Godot Y)."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from kit import T, Kit, weathered
from lib import TAU, fbm, gauss, smooth

RNG = np.random.default_rng(14)


class Fine(Kit):
    """For what fills the screen from the helm seat: everything round has twice the sides."""

    def lathe(self, prof, x=0, y=0, z=0, paint="steel", sides=16, *a, **k):
        super().lathe(prof, x, y, z, paint, max(sides * 2, 14), *a, **k)

    def ring(self, R, r, x=0, y=0, z=0, paint="rubber", sides=20, sec=8, *a, **k):
        super().ring(R, r, x, y, z, paint, max(sides * 2, 32), sec * 2, *a, **k)

    def tube(self, pts, r, paint="steel", sides=6, *a, **k):
        super().tube(pts, r, paint, sides if sides < 5 else sides * 2, *a, **k)

    def disc(self, r, x=0, y=0, z=0, paint="dial", sides=20, *a, **k):
        super().disc(r, x, y, z, paint, sides * 2, *a, **k)


hull, house, cabin, gear = Kit(), Kit(), Fine(), Kit()   # static parts
NODES = {}                                              # name -> (kit, matrix, atlas)

# ---------------------------------------------------------------- hull form
Y0, Y1 = -7.0, 7.0


def half(t):
    """Half breadth at the rail, t = y / 7."""
    aft = 2.42 - .22 * np.clip(-t, 0, 1) ** 2.5
    fwd = 2.42 * (1 - np.clip((t - .05) / .95, 0, 1) ** 2.9) ** .62
    return np.where(t < .05, aft, fwd)


def deck_z(t):
    return .92 + .14 * np.clip(-t, 0, 1) ** 2 + .95 * np.clip(t, 0, 1) ** 2.1


def rail_z(t):
    return deck_z(t) + .72 + .28 * smooth(.35, .95, t)


def keel_z(t):
    return -1.45 + .35 * np.clip(-t, 0, 1) ** 3 + 1.9 * np.clip((t - .72) / .28, 0, 1) ** 2.4


def shell(t, h):
    """Hull surface at station t and height fraction h (0 keel, 1 rail), starboard."""
    z = keel_z(t) + (rail_z(t) - keel_z(t)) * h
    b = half(t)
    n = 3.4 - 1.9 * smooth(.1, .95, t)
    x = b * (1 - (1 - h) ** n) ** (1 / n)
    flare = smooth(.25, .95, t)
    x = x * (1 - flare * .38 * (1 - h) ** 1.2)
    y = 7 * t + flare * (.62 * (h - .55)) - .28 * (1 - smooth(-1, -.9, t)) * (1 - h)
    return np.stack([x, y, z], -1)


def dent(p):
    """Honest knocks: inward dishing between frames plus a few real dents."""
    d = .018 * fbm(p * 1.1, 3, seed=3)
    for c, r, a in (((2.4, 1.9, 1.0), .7, .07), ((2.4, -4.1, .8), .9, .06), ((-2.4, 3.3, 1.2), .8, .08),
                    ((-2.4, -1.4, .7), .6, .05), ((1.2, 6.3, 1.6), .6, .06)):
        d = d - a * np.exp(-((p - np.array(c)) ** 2).sum(-1) / r ** 2)
    return d


def build_hull():
    t = np.r_[np.linspace(-1, .4, 22), np.linspace(.4, 1, 20)[1:]]
    h = np.r_[0, np.linspace(.09, 1, 13)]
    for s in (1, -1):
        P = shell(t[:, None], h[None])
        P[-1, :, 0] = np.minimum(P[-1, :, 0], .02)
        q = P.reshape(-1, 3) * [s, 1, 1]
        d = dent(q).reshape(P.shape[:2])
        P[..., 0] += d * np.clip(P[..., 0] / .4, 0, 1)
        P[..., 0] *= s
        # split at the boot line so that each paint owns its vertices
        k = int(np.argmin(np.abs(P[7, :, 2] - .05)))
        hull.grid(P[:, :k + 1], "red_lead", flip=s < 0)
        hull.grid(P[:, k:], "hull", flip=s < 0)
        # inside of the bulwark, and the deck
        top = shell(t, np.ones_like(t))
        dz = deck_z(t)
        hd = (dz - keel_z(t)) / (rail_z(t) - keel_z(t))
        low = shell(t, hd)
        inn = np.stack([low, low * .35 + top * .65, top], 1)
        inn[..., 0] = np.maximum(inn[..., 0] - .09, 0) * s
        inn[..., 1] -= .10 * smooth(.6, 1, t)[:, None]
        hull.grid(inn, "white", flip=s > 0)
        cap = np.stack([top + [.045, 0, -.02], top + [.045, 0, .05], top + [-.13, 0, .05], top + [-.13, 0, -.02]], 1)
        cap[..., 0] = np.maximum(cap[..., 0], 0) * s
        hull.grid(cap, "hull", flip=s < 0)
        dk = np.stack([low, low * [.5, 1, 1], low * [0, 1, 1]], 1)
        dk[..., 0] = np.maximum(dk[..., 0] - np.array([.09, .04, 0]), 0) * s
        dk[:, 1, 2] += .04
        dk[:, 2, 2] += .055
        hull.grid(dk, "deck", flip=s < 0)
        # rubbing strakes
        for hh, r in ((.80, .085), (.60, .06)):
            q = shell(t[:-1], np.full(len(t) - 1, hh)) * [s, 1, 1]
            hull.tube(q, r, "rubber" if hh > .7 else "hull", 6)
        # bulwark stays and freeing ports
        for y in np.arange(-6.2, 4.2, .92):
            tt = y / 7
            b0, z0 = float(half(tt)), float(deck_z(tt))
            hull.box(.20, .05, .62, s * (b0 - .16), y, z0 + .31, "white")
        for y in (-5.3, -2.55, -.7, 2.05):
            tt = y / 7
            hd = (float(deck_z(tt)) + .13 - float(keel_z(tt))) / float(rail_z(tt) - keel_z(tt))
            q = shell(np.array(tt), np.array(hd))
            hull.box(.05, .62, .16, s * (q[0] + .012), y, q[2], "dark", .02)
            hull.box(.05, .72, .035, s * (q[0] + .022), y, q[2] + .10, "hull")
    # transom
    n = 13
    a = shell(np.array(-1.0), np.r_[0, np.linspace(.09, 1, n - 1)])
    P = np.stack([a * [1, 1, 1], a * [.4, 1, 1], a * [-.4, 1, 1], a * [-1, 1, 1]], 1)
    P[:, 1:3, 1] -= .10
    k = int(np.argmin(np.abs(a[:, 2] - .05)))
    hull.grid(P[:k + 1], "red_lead")
    hull.grid(P[k:], "hull")
    zt, zd = float(rail_z(-1.0)), float(deck_z(-1.0))
    hull.box(4.2, .06, zt - zd, 0, -6.9, (zt + zd) / 2, "white")
    hull.box(4.5, .22, .06, 0, -7.0, zt + .03, "hull", .015)
    # keel bar, skeg, rudder and screw
    ks = np.stack([0 * t, 7 * t - .2, keel_z(t) - .03], 1)[:-3]
    hull.tube(ks, .09, "red_lead", 4)
    hull.box(.10, 1.9, .7, 0, -5.2, -1.25, "red_lead", .03)
    hull.box(.07, .75, 1.25, 0, -7.05, -.95, "red_lead", .03)
    hull.cyl(.05, 1.4, 0, -6.8, -.6, "steel")
    hull.cyl(.11, .4, 0, -6.35, -1.1, "brass", axis="y", r2=.07)
    for i in range(4):
        with hull.push(T(0, -6.4, -1.1) @ Matrix.Rotation(i * TAU / 4, 4, "Y")):
            hull.box(.24, .035, .42, 0, 0, .27, "brass", .015, rz=35, taper=.7)


LETTERS = {"N": [((0, 0), (0, 1)), ((0, 1), (.62, 0)), ((.62, 0), (.62, 1))],
           "E": [((0, 0), (0, 1)), ((0, 1), (.55, 1)), ((0, .52), (.46, .52)), ((0, 0), (.55, 0))],
           "L": [((0, 0), (0, 1)), ((0, 0), (.55, 0))],
           "I": [((0, 0), (0, 1))]}


def lettering(place, size, w=.17):
    """Raised, welded letters. place(u, v) -> (point, normal) in metres."""
    u = 0.0
    for ch in "NELLIE":
        for i, (a, b) in enumerate(LETTERS[ch]):
            a, b = np.array(a, float), np.array(b, float)
            d = (b - a) / np.linalg.norm(b - a)
            nrm = np.array([-d[1], d[0]])
            e = d * w / 2
            n = 4
            rows = []
            for k in range(n + 1):
                c = (a - e) * (1 - k / n) + (b + e) * k / n
                row = []
                for o, lift in ((-w / 2, 0), (-w / 2, .02 + i * .0015), (w / 2, .02 + i * .0015), (w / 2, 0)):
                    q = c + nrm * o
                    p, m = place(u + q[0] * size, q[1] * size)
                    row.append(p + m * (lift - .004))
                rows.append(row)
            P = np.array(rows)
            hull.grid(P, "letter")
            hull.add(P[[0, -1]].reshape(-1, 3), [[0, 1, 2, 3], [7, 6, 5, 4]], "letter")
        u += (max(max(s[0][0], s[1][0]) for s in LETTERS[ch]) + .36) * size
    return u


def names():
    size = .40
    for s in (1, -1):
        def place(u, v, s=s):
            # starboard reads towards the bow, port away from it
            y = (3.55 + u) if s > 0 else (5.72 - u)

            def at(y, z):
                tt = np.array(y / 7 - .02)
                h = np.clip((z - keel_z(tt)) / (rail_z(tt) - keel_z(tt)), 0, 1)
                q = shell(tt, h) * np.array([s, 1, 1])
                q[0] += s * float(dent(q[None])[0])
                return q
            z = float(keel_z(y / 7) + (rail_z(y / 7) - keel_z(y / 7)) * .845) + v
            p = at(y, z)
            m = np.cross(at(y + .05, z) - p, at(y, z + .05) - p) * s
            return p, m / np.linalg.norm(m)
        lettering(place, size)
    w = 6 * .34 * .9
    lettering(lambda u, v: (np.array([-w / 2 + u, -7.13 + .03 * abs(-w / 2 + u), .78 + v]), np.array([0, -1.0, 0])), .34)


# ---------------------------------------------------------------- wheelhouse
F = 1.52                         # cabin floor
WX, WA, WF = 1.55, .35, 3.25     # half width, aft face, front face (at the sill)
ROOF = 3.80


def build_house():
    # trunk under the cabin, with a step round it
    house.box(2 * WX + .1, WF - WA + .1, .75, 0, (WA + WF) / 2, F - .36, "white", .03)
    rake = .30
    zt = ROOF
    fl, fr = np.array([-WX, WF, F]), np.array([WX, WF, F])
    tl, tr = np.array([-WX + .05, WF + rake, zt]), np.array([WX - .05, WF + rake, zt])
    al, ar = np.array([-WX, WA, F]), np.array([WX, WA, F])
    atl, atr = np.array([-WX + .05, WA, zt]), np.array([WX - .05, WA, zt])
    panes = []

    def wall(c, holes, open_=()):
        P = house.wall(c, holes, "white", "mint", .06, cabin)
        for i, (a, e, b, g) in enumerate(holes):
            q = [P(a, e), P(b, e), P(b, g), P(a, g)]
            house.frame(q)
            qi = [P(b, e, .06), P(a, e, .06), P(a, g, .06), P(b, g, .06)]
            cabin.frame(qi, .05, .018, paint="black")
            if i not in open_:
                panes.append([P(a, e, .03), P(b, e, .03), P(b, g, .03), P(a, g, .03)])
        return P
    lo, hi = .47, .87
    wall([fr, fl, tl, tr], [(.045, lo, .33, hi), (.36, lo, .64, hi), (.67, lo, .955, hi)])
    # sides: starboard seen from outside runs from aft to front
    wall([ar, fr, tr, atr], [(.12, lo, .46, hi), (.56, lo, .90, hi)])
    wall([fl, al, atl, tl], [(.10, lo, .44, hi), (.54, lo, .88, hi)])
    # aft wall with the door to starboard
    P = wall([al, ar, atr, atl], [(.10, .50, .46, .86), (.60, .015, .84, .86)], open_=(1,))
    d0, d1 = P(.60, .015), P(.84, .86)
    # door, ajar
    dk = Kit()
    w, h = d1[0] - d0[0] - .03, d1[2] - d0[2] - .02
    dk.wall([(0, 0, 0), (w, 0, 0), (w, 0, h), (0, 0, h)], [(.24, .60, .76, .88)], "orange", "mint", .045)
    dk.frame([(w * .24, 0, h * .60), (w * .76, 0, h * .60), (w * .76, 0, h * .88), (w * .24, 0, h * .88)], .04, .02, .12)
    dk.box(w - .12, .02, .05, w / 2, -.012, h * .52, "orange")
    dk.box(w - .12, .02, .05, w / 2, -.012, h * .08, "orange")
    for q in (.2, .8):
        dk.cyl(.022, .14, 0, -.01, h * q, "steel", 8)
    dk.tube([(w - .1, -.01, h * .47), (w - .1, -.07, h * .47), (w - .24, -.075, h * .465)], .013, "bright")
    dk.tube([(w - .1, .05, h * .47), (w - .1, .1, h * .47), (w - .24, .105, h * .465)], .013, "bright")
    NODES["door"] = (dk, Matrix.Translation(d0 + [.015, .02, .01]) @ Matrix.Rotation(math.radians(-24), 4, "Z"), "house")
    # roof slab, with eaves, camber and a gutter
    ys = [WA - .22, (WA + WF) / 2, WF + rake + .22]
    xs = np.linspace(-WX - .14, WX + .14, 7)
    top = np.array([[[x, y, zt + .10 - .05 * (x / WX) ** 2] for y in ys] for x in xs])
    house.grid(top, "white", flip=False)
    house.box(2 * WX + .28, ys[2] - ys[0], .07, 0, ys[1], zt + .015, "white", .02)
    cabin.box(2 * WX - .1, WF - WA + rake, .02, 0, (WA + WF + rake) / 2, zt - .03, "cream")
    house.tube([(xs[0], ys[0], zt + .06), (xs[0], ys[2], zt + .06), (xs[-1], ys[2], zt + .06), (xs[-1], ys[0], zt + .06),
                (xs[0], ys[0], zt + .06)], .025, "orange", 6)
    # visor over the front panes
    house.box(2 * WX + .1, .28, .025, 0, WF + rake + .26, zt - .06, "white", rx=-14)
    # grab rails
    for s in (1, -1):
        house.tube([(s * (WX + .0), .7, 2.28), (s * (WX + .09), .72, 2.3), (s * (WX + .09), 3.0, 2.3), (s * WX, 3.02, 2.28)], .018, "yellow")
        # side lamps on boards
        house.box(.05, .5, .26, s * (WX + .06), 2.75, 3.52, "black", .01)
        house.cyl(.07, .15, s * (WX + .15), 2.85, 3.5, "red" if s < 0 else "mint", 10)
        house.cyl(.08, .03, s * (WX + .15), 2.85, 3.59, "black", 10)
        # fuel and air vents
        house.box(.03, .5, .34, s * (WX + .055), 1.0, 1.95, "steel")
        for i in range(5):
            house.box(.05, .46, .03, s * (WX + .065), 1.0, 1.83 + i * .06, "white", ry=s * 30)
    # step and handrail at the door
    house.box(.62, .34, .05, .67, WA - .24, 1.27, "deck")
    house.box(.62, .30, .04, .67, WA - .5, 1.08, "deck")
    # life ring on the aft wall, port, and one on the starboard side
    house.ring(.30, .075, -1.12, WA - .06, 1.98, "red", 20, 8, "y")
    for i in range(4):
        with house.push(T(-1.12, WA - .06, 1.98) @ Matrix.Rotation(TAU * (i + .5) / 4, 4, "Y")):
            house.box(.17, .17, .10, .30, 0, 0, "enamel", .03)
    # roof ladder
    for x in (-.45, -.13):
        house.tube([(x, WA - .12, 1.0), (x, WA - .12, zt + .1), (x, WA + .12, zt + .4), (x, WA + .4, zt + .1)], .02, "yellow")
    for z in np.arange(1.25, zt, .3):
        house.cyl(.014, .32, -.29, WA - .12, z, "yellow", 6, "x")
    # roof: mast, radar, horn, raft, exhaust
    for x, y in ((-.32, 1.0), (.32, 1.0), (0, 1.6)):
        house.tube([(x, y, zt), (x * .25, 1.2 + (y - 1.2) * .3, zt + 2.1)], .035, "orange")
    house.cyl(.05, 1.3, 0, 1.2, zt + 2.5, "orange", 8, r2=.03)
    house.box(.42, .42, .03, 0, 1.2, zt + 1.35, "steel")
    house.cyl(.16, .18, 0, 1.2, zt + 1.46, "enamel", 14, c=.03)
    house.box(1.3, .03, .04, 0, 1.2, zt + 2.35, "orange")
    for x, z in ((-.6, 2.44), (.6, 2.44), (0, 3.2)):
        house.cyl(.05, .11, x, 1.2, zt + z, "lamp", 10)
        house.cyl(.06, .025, x, 1.2, zt + z + .065, "black", 10)
    for x, h_ in ((-1.35, 2.3), (1.3, 1.7)):
        house.tube([(x, .7, zt + .08), (x, .7, zt + .3), (x + .05, .62, zt + h_)], [.022, .018, .006], "enamel", 5)
    house.lathe([(.025, 0), (.03, .25), (.05, .33), (.12, .42), (.115, .42), (.04, .32), (0, .25)], -.75, 3.3, zt + .2, "brass", 12, rx=-90, cap=False)
    house.box(.06, .08, .14, -.75, 3.3, zt + .13, "steel")
    house.cyl(.24, 1.0, .95, 1.55, zt + .36, "enamel", 14, "y", c=.05)
    for y in (1.25, 1.85):
        house.ring(.245, .02, .95, y, zt + .36, "black", 14, 5, "y")
        house.box(.5, .06, .12, .95, y, zt + .12, "steel")
    # funnel beside the aft wall, port side
    house.cyl(.14, 2.9, -1.20, -.10, 2.5, "black", 14)
    house.lathe([(.15, 0), (.17, .02), (.17, .3), (.15, .32)], -1.2, -.1, 3.1, "orange", 14)
    house.tube([(-1.2, -.1, 3.9), (-1.2, -.12, 4.1), (-1.2, -.34, 4.28)], .12, "rust", 12)
    house.cyl(.10, .02, -1.2, -.345, 4.283, "dark", 12, "y")
    house.box(.4, .4, .5, -1.2, -.1, 1.1, "white", .03)
    # deck floods under the aft eave
    for x in (-.95, 1.15):
        house.box(.20, .10, .15, x, WA - .26, zt - .13, "black", .02, rx=-30)
        house.box(.16, .012, .11, x, WA - .305, zt - .165, "lamp", rx=-30)
    # glass
    g = Kit()
    for q in panes:
        g.add(q, [[0, 1, 2, 3]], "enamel")
    gl = np.vstack(g.v)
    NODES["glass"] = (g, None, "glass")
    # wipers on the two outer front panes: pivot at the foot of the pane, axis out of it
    nrm = Vector((0, (zt - F), -rake)).normalized()
    up = Vector((0, rake, zt - F)).normalized()
    for name, u in (("wiper_r", .19), ("wiper_l", .81)):
        p = Vector(fr * (1 - u) + fl * u) * (1 - .44) + Vector(tr * (1 - u) + tl * u) * .44 + nrm * .045
        # local axes: Y along the normal, Z up the pane
        X = nrm.cross(up)
        M = Matrix((X, nrm, up)).transposed().to_4x4()
        M.translation = p
        k = Kit()
        k.cyl(.028, .05, 0, 0, 0, "black", 8, "y")
        k.box(.018, .012, .42, 0, .02, .21, "steel")
        k.box(.02, .022, .5, 0, .004, .36, "rubber")
        NODES[name] = (k, M @ Matrix.Rotation(math.radians(34), 4, "Y"), "house")
    return gl


def build_cabin():
    c = cabin
    z = F
    # floor, planked, over a raised sill
    for i in range(9):
        x = -1.33 + i * .3325
        c.box(.326, WF - WA - .1, .02, x, (WA + WF) / 2, z + .01, "planks", .003)
    # tongue and groove below the windows
    for s in (1, -1):
        for i in range(17):
            c.box(.014, .155, .96, s * (WX - .072), WA + .15 + i * .166, z + .50, "wood")
        c.box(.05, WF - WA, .045, s * (WX - .09), (WA + WF) / 2, z + .995, "wood", .01)
        c.tube([(s * (WX - .22), WA + .25, ROOF - .13), (s * (WX - .22), WF, ROOF - .13)], .016, "brass", 8)
        for y in (.7, 1.8, 2.9):
            c.cyl(.012, .1, s * (WX - .22), y, ROOF - .08, "brass", 6)
    for i in range(12):
        x = -1.42 + i * .17
        if x < .33:
            c.box(.155, .014, .96, x, WA + .072, z + .50, "wood")
    # deckhead beams and conduit
    for y in (.95, 1.85, 2.75):
        c.box(2 * WX - .12, .06, .07, 0, y, ROOF - .07, "cream", .01)
    c.tube([(-1.3, .5, ROOF - .06), (-1.3, 3.1, ROOF - .06), (-.8, 3.38, ROOF - .1)], .014, "steel", 6)
    c.tube([(.9, .45, ROOF - .06), (.88, 2.0, ROOF - .055), (.9, 3.36, ROOF - .1), (.9, 3.37, ROOF - .16)], .011, "black", 6)
    c.box(.07, .05, .06, .9, 3.37, ROOF - .17, "steel")
    # console: a cabinet, a sloped panel and a flat top under the glass
    cy = 2.93
    c.box(2 * WX - .16, .56, .80, 0, cy, z + .40, "mint", .012)
    c.box(2 * WX - .14, .60, .035, 0, cy, z + .815, "wood", .01)
    c.box(2 * WX - .16, .26, .16, 0, 3.12, z + .905, "mint", .012)
    c.box(2 * WX - .12, .30, .025, 0, 3.13, z + .995, "wood", .008)
    for x in (-1.08, -.36, .36, 1.08):
        c.box(.62, .02, .62, x, cy - .285, z + .43, "mint", .008)
        c.box(.09, .025, .018, x + (.22 if x < 0 else -.22), cy - .305, z + .66, "brass", .005)
    # gauges in the upright strip
    for x, r in ((-.10, .062), (.06, .062), (.21, .05), (.72, .062), (.88, .062), (1.02, .05)):
        c.lathe([(r + .014, 0), (r + .014, .022), (r, .024), (r - .004, .012)], x, 2.99, z + .91, "brass", 18, rx=90, cap=False)
        c.disc(r, x, 2.978, z + .91, "dial", 18, rx=90)
    # switch rows and warning lamps
    for i in range(9):
        c.box(.018, .03, .03, -.62 + i * .05, 2.975, z + .935, "bright", .004, rx=20 if i % 3 else -25)
        c.cyl(.009, .012, -.62 + i * .05, 2.986, z + .88, "red" if i in (2, 6) else "black", 8, "y")
    for i, p in enumerate(("lamp", "red", "mint")):
        c.cyl(.013, .02, .40 + i * .05, 2.985, z + .93, p, 8, "y")
    # radar: a hooded round scope on the console top
    with c.push(T(-.14, 2.86, z + .83)):
        c.box(.36, .30, .30, 0, .06, .15, "black", .02, rx=-12)
        c.lathe([(.15, 0), (.15, .10), (.135, .10), (.128, .012)], 0, -.10, .185, "rubber", 20, rx=78, cap=False)
        c.disc(.130, 0, -.112, .187, "radar", 24, rx=78)
        for i in range(4):
            c.cyl(.013, .03, -.12 + i * .08, -.13, .03, "bright", 8, "y")
    # compass binnacle ahead of the wheel
    with c.push(T(.55, 3.12, z + 1.0)):
        c.lathe([(.10, 0), (.085, .05), (.10, .08), (.115, .09), (.11, .11)], paint="brass", sides=20)
        c.lathe([(.10, .10), (.088, .14), (.05, .165), (0, .172)], paint="enamel", sides=18)
        c.disc(.095, 0, 0, .113, "dial", 20)
    # throttle and gear levers
    with c.push(T(1.02, 2.80, z + .83)):
        c.box(.16, .20, .09, 0, 0, .045, "black", .02)
        for x, a in ((-.035, 28), (.035, -8)):
            c.box(.012, .02, .20, x, math.sin(math.radians(a)) * .1, .17, "bright", rx=-a)
            c.lathe([(0, -.022), (.018, -.012), (.022, 0), (.018, .012), (0, .022)], x, math.sin(math.radians(a)) * .2, .275,
                    "red" if a > 0 else "black", 10)
    # radio set to port: a heavy cream receiver with handset on a coiled lead
    with c.push(T(-.82, 2.90, z + .83, rz=14)):
        c.box(.56, .30, .34, 0, .02, .18, "cream", .025)
        c.box(.50, .012, .28, 0, -.135, .18, "black", .004)
        c.disc(.085, -.14, -.143, .215, "dial", 24, rx=90)
        c.lathe([(.098, 0), (.098, .016), (.085, .018)], -.14, -.14, .215, "bright", 24, rx=90, cap=False)
        for i in range(8):
            c.box(.16, .012, .009, .10, -.142, .13 + i * .022, "steel")
        for x, zz, r in ((-.2, .08, .022), (-.13, .08, .022), (-.06, .08, .016), (.21, .08, .026)):
            c.cyl(r, .035, x, -.155, zz, "bright" if r < .02 else "black", 12, "y", c=.004)
            c.box(.004, .01, r * 1.6, x, -.175, zz, "enamel")
        c.cyl(.011, .02, .06, -.15, .075, "lamp", 8, "y")
        # cradle and handset on the side
        c.box(.05, .10, .18, .315, -.02, .2, "black", .01)
        c.tube([(.35, -.02, .30), (.385, -.02, .27), (.39, -.02, .19), (.385, -.02, .11), (.35, -.02, .08)],
               [.028, .02, .017, .02, .028], "black", 8)
        a = np.linspace(0, 15 * TAU, 100)
        q = np.linspace(0, 1, 100)
        pth = lib.spline([(.37, -.03, .07), (.43, -.10, -.02), (.40, -.19, .01), (.30, -.19, .02), (.23, -.15, .06)], 100)
        c.tube(pth + .011 * np.stack([np.cos(a), np.sin(a), 0 * a], 1), .0035, "black", 3)
        # a note taped to it
        c.box(.10, .003, .07, .10, -.146, .325, "page", rx=0, ry=4)
    # helm seat and mate's seat
    for x, y, r in ((.55, 1.72, 0), (-.72, 1.78, -9)):
        with c.push(T(x, y, z + .02, rz=r)):
            c.lathe([(.21, 0), (.21, .02), (.06, .05), (.045, .09), (.045, .46), (.09, .50)], paint="steel", sides=14)
            c.ring(.17, .012, 0, 0, .20, "bright", 18, 6)
            c.box(.44, .42, .05, 0, 0, .52, "black", .02)
            c.pad(.47, .46, .13, 0, .01, .605)
            c.box(.06, .05, .40, 0, -.22, .72, "steel", .01, rx=8)
            c.pad(.45, .12, .50, 0, -.245, .98, rx=9)
            for s in (-1, 1):
                c.pad(.065, .33, .05, s * .27, -.02, .80, "black", 10, 7)
                c.box(.03, .04, .26, s * .26, -.14, .67, "steel")
            c.box(.05, .004, .17, .1, -.176, 1.0, "bright", rx=9, ry=30)     # tape over a tear
    # chart table to port, aft
    with c.push(T(-1.05, .88, z)):
        c.box(.78, .86, .04, 0, 0, .92, "wood", .008)
        c.box(.78, .03, .06, 0, .43, .94, "wood", .006)
        c.box(.03, .86, .06, .385, 0, .94, "wood", .006)
        c.box(.70, .78, .34, -.02, 0, .73, "wood", .008)
        for i in range(3):
            c.box(.02, .70, .09, .34, 0, .62 + i * .11, "wood", .006)
            c.box(.03, .12, .015, .355, 0, .62 + i * .11, "brass", .004)
        for y in (-.36, .36):
            c.box(.06, .06, .58, .30, y, .29, "wood", .006)
        # chart, one corner curled
        u, v = np.meshgrid(np.linspace(0, 1, 12), np.linspace(0, 1, 12), indexing="ij")
        px, py = -.35 + u * .66, -.36 + v * .72
        lift = .0025 + .07 * np.clip(u + v - 1.62, 0, 1) ** 1.5 + .02 * np.clip(1 - u - v - .7, 0, 1)
        q = np.stack([px - .3 * np.clip(u + v - 1.62, 0, 1) ** 2, py, .941 + lift], -1)
        c.grid(q, "paper")
        c.grid(q - [0, 0, .001], "page", flip=True)
        # mug, half drunk, parked on the chart; pencil, dividers, parallel rule
        c.lathe([(0, 0), (.036, 0), (.040, .006), (.040, .088), (.0415, .092), (.037, .092), (.036, .07), (0, .07)],
                .17, -.20, .946, "enamel", 18, cap=False)
        c.disc(.0362, .17, -.20, 1.0165, "wood", 16)
        c.tube(lib.spline([(.208, -.20, 1.022), (.236, -.20, 1.02), (.240, -.20, .992), (.208, -.20, .968)], 10), .006, "enamel", 6)
        c.cyl(.004, .17, -.02, .10, .950, "yellow", 6, "x")
        c.box(.36, .035, .006, -.05, -.02, .9475, "black", .002, rz=24)
        c.tube([(-.2, .2, .95), (-.12, .13, .954)], .003, "brass", 5)
        c.tube([(-.2, .2, .95), (-.10, .17, .954)], .003, "brass", 5)
        # gooseneck lamp
        c.cyl(.05, .02, -.32, .36, .955, "black", 14)
        c.tube(lib.spline([(-.32, .36, .96), (-.33, .36, 1.18), (-.26, .30, 1.32), (-.15, .20, 1.30)], 14), .008, "brass", 6)
        c.lathe([(0, .065), (.02, .06), (.03, .05), (.065, 0), (.062, 0), (.028, .045), (0, .05)][::-1], -.13, .185, 1.25, "black", 16, rx=-22, ry=20)
        c.cyl(.022, .03, -.135, .19, 1.262, "lamp", 10)
    # shelf of almanacs over the table, on the aft wall under the window
    x = -1.40
    c.box(.62, .16, .02, -1.08, WA + .16, z + 1.03, "wood", .004)
    for i in range(11):
        w, h = RNG.uniform(.022, .05), RNG.uniform(.13, .19)
        c.box(w, .12, h, x + w / 2, WA + .15, z + 1.04 + h / 2, ["vinyl", "hull", "canvas", "cream", "wood"][i % 5], .003)
        x += w + .002
    # oilskin on its hook, spanner in its clips, extinguisher, lamp, notices
    n, m = 14, 9
    a, b = np.linspace(0, TAU, n, endpoint=False), np.linspace(0, 1, m)
    A, B = np.meshgrid(a, b, indexing="ij")
    R = .03 + .15 * smooth(0, .16, B) + .05 * B
    R = R * (1 + .20 * np.sin(A * 5 + 1) * B)
    c.grid(np.stack([1.26 + R * np.cos(A) * .95, WA + .17 + R * .48 * np.sin(A), z + 1.78 - .98 * B], -1), "oilskin", wrap_u=True, flip=True)
    c.tube([(1.26, WA + .06, z + 1.80), (1.26, WA + .14, z + 1.78), (1.26, WA + .15, z + 1.83)], .008, "brass", 6)
    with c.push(T(.20, WA + .10, z + 1.45, ry=8)):
        c.box(.045, .018, .42, 0, 0, 0, "bright", .007)
        for s in (-1, 1):
            c.lathe([(.05, -.012), (.056, 0), (.05, .012)], 0, 0, s * .24, "bright", 12, rx=90)
            c.box(.034, .05, .07, 0, 0, s * .28, "dark")
        for s in (-.12, .12):
            c.box(.08, .03, .02, 0, -.01, s, "steel", .004)
    c.lathe([(.06, 0), (.065, .02), (.065, .32), (.045, .37), (.02, .39)], -1.36, 2.35, z + .03, "red", 14)
    c.tube([(-1.36, 2.35, z + .41), (-1.30, 2.32, z + .44), (-1.28, 2.33, z + .2)], .01, "black", 6)
    for x, y0, w, h, a in ((-.05, 1.62, .14, .18, 3), (.02, 1.36, .10, .08, -7)):
        c.box(w, .003, h, x, WA + .066, z + y0, "page", ry=a)
    for y, w in ((2.02, .12), (.46, .09)):
        c.box(.003, w, .16, WX - .07, y, z + 1.5, "page", rx=4)
    # cabin lamp, caged, on the middle beam
    c.lathe([(.07, 0), (.07, -.03), (.055, -.04)][::-1], .0, 1.85, ROOF - .10, "brass", 14)
    c.lathe([(0, -.10), (.03, -.09), (.045, -.05), (.04, 0)], .0, 1.85, ROOF - .135, "lamp", 12)
    for i in range(3):
        a = TAU * i / 6
        d = np.array([math.cos(a), math.sin(a), 0]) * .062
        o = np.array([0, 1.85, ROOF - .13])
        c.tube([o + d, o + d * [1, 1, 0] - [0, 0, .08], o - [0, 0, .125], o - d * [1, 1, 0] - [0, 0, .08], o - d], .004, "brass", 5)
    # charts rolled overhead in a rack
    for i in range(3):
        c.cyl(.025 + .004 * i, .8, -1.12 + i * .075, 1.35, ROOF - .19, "page", 10, "y")
    for y in (1.05, 1.65):
        c.box(.30, .02, .015, -1.04, y, ROOF - .225, "brass")
        c.cyl(.006, .13, -.90, y, ROOF - .16, "brass", 6)


def wheel():
    k = Fine()
    R = .30
    k.ring(R, .017, 0, 0, 0, "wood", 36, 8, "y")
    k.cyl(.055, .06, 0, 0, 0, "brass", 14, "y", c=.012)
    for i in range(6):
        with k.push(Matrix.Rotation(TAU * i / 6, 4, "Y")):
            k.lathe([(.013, .04), (.016, .12), (.011, .2), (.015, R)], paint="wood", sides=7)
            k.lathe([(.014, R + .012), (.011, R + .03), (.018, R + .08), (.013, R + .115), (.0, R + .12)], paint="wood" if i else "brass", sides=7)
    M = T(.55, 2.545, F + 1.0, rx=14)
    NODES["wheel"] = (k, M, "cabin")
    with cabin.push(M):
        cabin.cyl(.03, .16, 0, .09, 0, "bright", 10, "y")
        cabin.lathe([(.05, .0), (.055, .03), (.045, .10), (.055, .30)], 0, .05, 0, "black", 14, rx=-90)


def winch():
    y, z = -1.25, 1.62
    g = gear
    for s in (-1, 1):
        g.box(.07, .72, .86, s * .66, y, 1.40, "orange", .015, taper=.82)
        g.box(.13, .9, .06, s * .66, y, .98, "orange", .01)
        g.cyl(.13, .05, s * .72, y, z, "steel", 14, "x", c=.01)
        for dy in (-.36, .36):
            g.cyl(.025, .04, s * .66, y + dy, 1.03, "steel", 6)
    g.box(1.3, .08, .08, 0, y - .28, 1.12, "orange", .01)
    g.box(1.3, .08, .08, 0, y + .28, 1.12, "orange", .01)
    g.cyl(.20, .46, 1.0, y, z, "steel", 14, "x", c=.03)
    for i in range(7):
        g.ring(.205, .012, .85 + i * .05, y, z, "steel", 14, 4, "x")
    g.box(.24, .3, .24, .98, y, 1.12, "orange", .02)
    g.tube([(-.86, y, z), (-.92, y + .1, z + .1), (-.92, y + .22, z + .42)], .016, "bright")
    g.cyl(.022, .1, -.92, y + .23, z + .46, "red", 8, c=.005)
    d = Kit()
    # spool along local Y, turned athwartships by its matrix
    d.lathe([(.36, -.58), (.36, -.54), (.15, -.52)], paint="steel", sides=22, rx=-90)
    d.lathe([(.15, .52), (.36, .54), (.36, .58)], paint="steel", sides=22, rx=-90)
    n, turns = 118, 13
    a = np.linspace(0, turns * TAU, n)
    d.tube(np.stack([.275 * np.cos(a), np.linspace(-.5, .5, n), .275 * np.sin(a)], 1), .04, "steel", 4)
    d.cyl(.25, 1.02, 0, 0, 0, "rust", 14, "y")
    for i in range(6):
        with d.push(Matrix.Rotation(TAU * i / 6, 4, "Y")):
            for s in (-1, 1):
                d.box(.05, .03, .2, 0, s * .595, .24, "steel", .008)
    NODES["winch_drum"] = (d, T(0, y, z, rz=90), "gear")


CR = (-.9, -4.0)       # crane foot
BOOM = 5.0


def crane():
    zd = float(deck_z(CR[1] / 7))
    gear.box(1.0, 1.0, .10, CR[0], CR[1], zd + .08, "orange", .02)
    gear.lathe([(.36, 0), (.36, .06), (.27, .08), (.25, .55), (.31, .58), (.31, .64)], CR[0], CR[1], zd + .12, "orange", 18)
    for i in range(8):
        a = TAU * i / 8
        gear.cyl(.03, .05, CR[0] + .43 * math.cos(a), CR[1] + .43 * math.sin(a), zd + .15, "steel", 6)
    z0 = zd + .76
    k = Kit()      # slewing column; origin on the slew axis
    k.lathe([(.32, 0), (.32, .08), (.23, .10), (.21, 1.0)], paint="steel", sides=18)
    k.box(.36, .40, .95, 0, 0, .62, "orange", .04)
    k.box(.50, .30, .30, 0, .06, 1.15, "orange", .03)
    k.cyl(.07, .60, 0, .10, 1.18, "steel", 12, "x", c=.01)
    # seat and levers for the operator
    k.pad(.38, .36, .08, .42, -.12, .52)
    k.pad(.38, .08, .34, .42, -.32, .72, rx=8)
    for i in range(4):
        k.cyl(.009, .26, .32 + i * .06, .26, .86, "bright", 6)
        k.cyl(.016, .04, .32 + i * .06, .26, 1.0, "red" if i == 0 else "black", 8)
    k.box(.30, .16, .3, .42, .26, .60, "steel", .02)
    k.tube(lib.spline([(-.18, -.1, .3), (-.28, .1, .8), (-.2, .3, 1.35), (-.16, .8, 1.65)], 12), .02, "rubber")
    M = Matrix.Translation((CR[0], CR[1], z0))
    NODES["crane"] = (k, M, "gear")
    # boom: child of the crane, hinges about local X. Points aft over the stern at rest.
    b = Kit()
    L = BOOM
    n = 2
    b.box(.22, L * .56, .30, 0, L * .28, 0, "orange", .03)
    b.box(.15, L * .52, .21, 0, L * .74, .0, "orange", .02)
    b.box(.27, .16, .36, 0, L * .555, 0, "orange", .03)
    for s in (-1, 1):
        b.box(.02, L * .5, .09, s * .118, L * .28, 0, "steel", .006)
        b.box(.05, .40, .34, s * .10, L, -.06, "orange", .015)
    b.cyl(.15, .10, 0, L + .06, -.02, "steel", 16, "x", c=.02)
    b.cyl(.03, .32, 0, L + .06, -.02, "bright", 8, "x")
    b.cyl(.09, .34, 0, 0, 0, "steel", 12, "x")
    for i in range(4):
        b.box(.24, .10, .012, 0, L * (.62 + i * .09), .108, "black", rz=0)
    b.tube([(.06, .1, .19), (.06, L * .55, .21), (.05, L + .0, .15)], .014, "steel", 5)
    b.tube([(-.14, .1, .1), (-.16, L * .3, .14), (-.13, L * .55, .12)], .02, "rubber", 6)
    NODES["crane_boom"] = (b, M @ T(0, .10, 1.18) @ Matrix.Rotation(math.radians(180), 4, "Z")
                           @ Matrix.Rotation(math.radians(24), 4, "X"), "gear")
    # ram under the boom
    r = Kit()
    r.cyl(.07, 1.0, 0, .5, 0, "steel", 12, "y", c=.01)
    r.cyl(.035, .9, 0, 1.35, 0, "bright", 10, "y")
    r.cyl(.055, .14, 0, 0, 0, "steel", 10, "x")
    r.cyl(.055, .14, 0, 1.8, 0, "steel", 10, "x")
    a = Vector((0, -.25, .42))
    e = Vector((0, .10 - 1.85 * math.cos(math.radians(24)), 1.18 + 1.85 * math.sin(math.radians(24)))) - Vector((0, 0, .15))
    q = (e - a).normalized().to_track_quat("Y", "Z").to_matrix().to_4x4()
    k.box(.2, .25, .16, 0, -.22, .42, "orange", .02)
    NODES["crane_ram"] = (r, M @ Matrix.Translation(a) @ q @ Matrix.Diagonal((1, (e - a).length / 1.8, 1, 1)), "gear")
    # fall and hook, hanging from the head
    h = Kit()
    for s in (-1, 1):
        h.cyl(.010, 1.5, s * .05, 0, -.75, "steel", 5)
    h.box(.16, .12, .22, 0, 0, -1.58, "yellow", .03)
    h.cyl(.09, .13, 0, 0, -1.55, "steel", 14, "x")
    a = np.linspace(math.radians(100), math.radians(-160), 16)
    pts = np.vstack([[[0, 0, -1.68], [0, 0, -1.76]], np.stack([0 * a, .10 * np.cos(a), -1.88 + .10 * np.sin(a)], 1)])
    h.tube(pts, np.r_[.03, .032, np.linspace(.036, .014, 16)], "steel", 8)
    NODES["crane_hook"] = (h, None, "gear")


def searchlight():
    z = ROOF + .10
    house.lathe([(.12, 0), (.12, .03), (.05, .06), (.04, .30)], .45, 3.05, z - .02, "steel", 14)
    k = Kit()          # pans about Blender Z, tilt it about X; beam along +Y
    for s in (-1, 1):
        k.box(.02, .05, .26, s * .19, 0, .02, "steel", .005)
    k.box(.40, .05, .02, 0, 0, -.11, "steel", .005)
    k.lathe([(.05, -.19), (.10, -.17), (.155, -.05), (.17, .10), (.18, .10), (.18, .13), (.165, .13), (.16, .09), (.10, -.02), (.0, -.06)],
            0, 0, .06, "enamel", 22, rx=-90, cap=False)
    k.cyl(.05, .09, 0, 0, .06, "lamp", 12, "y")
    k.cyl(.164, .008, 0, .112, .06, "lamp", 22, "y")
    k.tube([(-.13, -.12, .09), (-.05, -.24, .10), (.05, -.24, .10), (.13, -.12, .09)], .011, "black")
    NODES["searchlight"] = (k, T(.45, 3.05, z + .42), "house")


def deck_gear():
    g = gear
    # towing hook, bitts, fairleads
    for s in (-1, 1):
        for y in (-6.2, 4.3):
            t = y / 7
            x = s * (float(half(t)) - .42)
            zz = float(deck_z(t))
            for dy in (-.14, .14):
                g.cyl(.065, .42, x, y + dy, zz + .21, "steel", 10, c=.012)
                g.cyl(.085, .04, x, y + dy, zz + .42, "steel", 10, c=.01)
            g.box(.24, .5, .04, x, y, zz + .02, "steel")
    # anchor windlass on the foredeck
    zf = float(deck_z(5.1 / 7)) + .05
    g.box(.62, .5, .12, 0, 5.0, zf + .06, "orange", .02)
    for s in (-1, 1):
        g.lathe([(.08, 0), (.13, .03), (.08, .10), (.08, .16), (.14, .22), (.14, .24)], s * .22, 5.0, zf + .28, "steel", 14, ry=s * 90)
        g.box(.05, .34, .36, s * .2, 5.0, zf + .24, "orange", .015)
    g.cyl(.12, .34, 0, 5.0, zf + .28, "rust", 14, "x")
    for i in range(12):        # chain to the stem roller
        q = i / 11
        g.ring(.045, .013, 0, 5.12 + 1.45 * q, zf + .33 - .13 * math.sin(q * 3.1) + .34 * q, "rust", 8, 5, "x" if i % 2 else "z", 1)
    # anchor on the stem
    g.box(.30, .34, .10, 0, 6.72, zf + .62, "steel", .02)
    g.cyl(.10, .2, 0, 6.95, zf + .64, "steel", 12, "x", c=.02)
    with g.push(T(0, 7.15, zf + .36, rx=8)):
        g.box(.07, .06, .85, 0, 0, .0, "rust", .015)
        g.box(.62, .09, .12, 0, 0, -.42, "rust", .03)
        for s in (-1, 1):
            g.box(.12, .05, .46, s * .26, .06, -.24, "rust", .02, rx=-18, ry=s * 10, taper=.35)
    # fore hatch and vents
    g.box(.85, .8, .24, 0, 4.0, float(deck_z(4 / 7)) + .15, "white", .03)
    g.box(.95, .9, .06, 0, 4.0, float(deck_z(4 / 7)) + .30, "orange", .02)
    for s in (-1, 1):
        g.lathe([(.09, 0), (.09, .32), (.15, .34), (.15, .40), (.05, .45), (0, .455)], s * 1.15, 3.75, float(deck_z(.53)), "white", 14)
    # salvage hold hatch aft, half open grating
    zd = .97
    g.box(1.5, 1.5, .22, .85, -3.55, zd + .10, "steel", .02)
    g.box(1.32, 1.32, .02, .85, -3.55, zd + .215, "dark")
    for i in range(8):
        g.box(.03, 1.32, .05, .27 + i * .165, -3.55, zd + .22, "steel")
    for i in range(4):
        g.box(1.32, .03, .04, .85, -4.05 + i * .33, zd + .215, "steel")
    # oxygen and acetylene bottles for cutting, lashed to the house
    for i, p in enumerate(("mint", "red", "black")):
        g.lathe([(.11, 0), (.115, .02), (.115, .95), (.06, 1.08), (.03, 1.10), (.03, 1.17), (.045, 1.18), (.045, 1.23)],
                1.38, .10 - i * .245, 1.02, p, 14)
    g.box(.04, .82, .05, 1.52, -.14, 1.75, "steel")
    g.box(.28, .82, .05, 1.38, -.14, 1.0, "steel")
    # crates, a drum, tarpaulin over something square
    for x, y, zz, s, r, p in ((-1.65, -.55, 0, .60, 8, "planks"), (-1.62, -.5, .61, .42, 27, "yellow"), (1.75, -1.4, 0, .52, -6, "planks"),
                              (1.7, -5.55, 0, .62, 4, "planks")):
        t = y / 7
        b = float(deck_z(t)) + .03 + zz
        with g.push(T(x, y, b + s * .5 * .8, rz=r)):
            g.box(s, s * 1.15, s * .8, paint=p, c=.012)
            if p == "planks":
                for q in (-.36, .36):
                    g.box(s + .03, .07, s * .8 + .02, 0, q * s, 0, "wood", .006)
            else:
                for q in (-.3, .3):
                    g.box(.05, .02, .07, q * s, -.60 * s, .08, "bright", .005)
    for x, y in ((-1.85, -5.6), (-1.35, -5.95)):
        g.lathe([(.26, 0), (.285, .01), (.285, .03), (.27, .05), (.27, .28), (.285, .30), (.27, .32), (.27, .56), (.285, .58), (.285, .61), (.265, .61), (.265, .595), (0, .595)],
                x, y, float(deck_z(y / 7)) + .05, "yellow" if x < -1.5 else "hull", 16, cap=False)
    # rope: coils and a bight
    for x, y, r, turns in ((.35, -5.5, .30, 6), (1.9, .95, .20, 5), (-1.95, 1.4, .22, 6), (-.75, 4.9, .2, 4)):
        n = turns * 9
        a = np.linspace(0, turns * TAU, n)
        zz = float(deck_z(y / 7)) + .055 + np.linspace(0, turns * .038, n)
        rr = r + .02 * np.sin(a * .37) + .01 * np.sin(a * 1.7)
        g.tube(np.stack([x + rr * np.cos(a), y + rr * np.sin(a), zz], 1), .026, "rope", 4)
    g.tube(lib.spline([(.65, -5.5, 1.08), (.95, -5.9, 1.04), (.55, -6.4, 1.05), (.9, -6.75, 1.3), (1.0, -7.02, 1.86), (1.0, -7.2, 1.5)], 30), .024, "rope", 5)
    # tyres and floats along the topsides
    for s in (-1, 1):
        for y, hh in ((-5.7, .74), (-3.6, .74), (-1.5, .74), (.6, .74), (2.6, .755)):
            q = shell(np.array(y / 7), np.array(hh)) * [s, 1, 1]
            with g.push(T(q[0] + s * .10, q[1], q[2] - .06, rz=-6 if y < 2 else -s * 14)):
                g.ring(.27, .115, 0, 0, 0, "rubber", 12, 6, "x", .85)
                g.tube([(0, .0, .3), (-s * .06, 0, .62), (-s * .16, 0, .85)], .014, "rope", 5)
        g.lathe([(0, 0), (.09, .03), (.13, .14), (.12, .34), (.05, .46), (.03, .52)], s * (float(half(-.05)) + .16), -.45, .85, "orange", 12)
    # boathook and a sounding pole on the bulwark, stern roller
    g.cyl(.02, 3.0, 2.18, -3.2, 1.72, "wood", 6, "y")
    g.cyl(.09, 1.7, .25, -6.98, float(rail_z(-1.0)) + .14, "steel", 14, "x", c=.015)
    for x in (-.65, 1.15):
        g.box(.06, .3, .28, x, -6.98, float(rail_z(-1.0)) + .1, "orange", .015)
    # stern light on its post
    g.cyl(.03, 1.3, 1.85, -6.75, 2.2, "orange", 8)
    g.cyl(.05, .1, 1.85, -6.75, 2.9, "lamp", 10)
    g.cyl(.06, .025, 1.85, -6.75, 2.965, "black", 10)


EMPTIES = {
    # name: (position, Blender rotation in degrees); -Z in Godot is the way they look
    "lamp_mast": ((0, 1.2, ROOF + 3.2), 0), "lamp_mast_port": ((-.6, 1.2, ROOF + 2.44), 0),
    "lamp_mast_starboard": ((.6, 1.2, ROOF + 2.44), 0),
    "lamp_port": ((-WX - .24, 2.85, 3.5), 0), "lamp_starboard": ((WX + .24, 2.85, 3.5), 0),
    "lamp_stern": ((1.85, -6.85, 2.9), 180), "lamp_deck_port": ((-.95, WA - .36, ROOF - .2), 180),
    "lamp_deck_starboard": ((1.15, WA - .36, ROOF - .2), 180),
    "lamp_cabin": ((0, 1.85, ROOF - .28), 0), "lamp_chart": ((-1.185, 1.07, F + 1.22), 0),
    "lamp_radar": ((-.14, 2.70, F + 1.02), 180), "lamp_radio": ((-.80, 2.72, F + 1.02), 180),
    "seat_helm": ((.55, 1.76, F + .67), 0), "seat_mate": ((-.72, 1.82, F + .67), 9),
    "cam_helm": ((.55, 1.80, F + 1.28), 0), "cam_mate": ((-.72, 1.86, F + 1.28), 0),
    "mug": ((-.88, .68, F + .95), 0), "radio": ((-.82, 2.9, F + 1.0), 180), "spanner_clip": ((.20, WA + .13, F + 1.45), 0),
}


def make():
    """Build every node; returns {name: object}, atlas lists."""
    build_hull()
    names()
    build_house()
    build_cabin()
    wheel()
    winch()
    crane()
    searchlight()
    deck_gear()
    obs, atlas = {}, {"hull": [], "house": [], "cabin": [], "gear": [], "glass": []}

    def reg(name, ob, at):
        obs[name] = ob
        atlas[at].append(ob)
    reg("hull", hull.build("hull"), "hull")
    reg("wheelhouse", house.build("wheelhouse"), "house")
    reg("wheelhouse_interior", cabin.build("wheelhouse_interior"), "cabin")
    reg("deck_gear", gear.build("deck_gear"), "gear")
    for n, (k, m, at) in NODES.items():
        if n == "crane_hook":
            b = obs["crane_boom"].matrix_world @ Vector((0, BOOM + .20, -.05))
            m = Matrix.Translation(b)
        reg(n, k.build(n, matrix=m), at)
    return obs, atlas


def parent(a, b):
    m = a.matrix_world.copy()
    a.parent = b
    a.matrix_world = m


def texture(atlas):
    mats = {}
    for at, size, mg in (("hull", 2048, .003), ("house", 2048, .003), ("cabin", 2048, .0025), ("gear", 2048, .003)):
        lib.unwrap(atlas[at], 60, mg)
        g = weathered(at, grime=.8 if at == "cabin" else 1.0, chip=.014 if at == "cabin" else .035,
                      texel=2.2 if at == "cabin" else 1.0, salt=0 if at == "cabin" else .8)
        for o in atlas[at]:
            lib.use(o, g.mat)
        maps = ["color", "orm", "normal"] + (["emit"] if at != "hull" else [])
        im = lib.bake("nellie_" + at, atlas[at], [g], size=size, maps=maps)
        mats[at] = lib.pbr("nellie_" + at, im, emit_strength=1.0)
        for o in atlas[at]:
            lib.use(o, mats[at])
    mats["glass"] = lib.pbr("nellie_glass", color=(.035, .05, .05), rough=.06, alpha=.22, double=True)
    for o in atlas["glass"]:
        lib.use(o, mats["glass"])
    return mats


def assemble(obs):
    root = lib.empty("nellie")
    bpy.context.view_layer.update()
    for n, o in obs.items():
        parent(o, {"crane_boom": obs["crane"], "crane_ram": obs["crane"], "crane_hook": obs["crane_boom"]}.get(n, root))
    for n, (p, r) in EMPTIES.items():
        lib.empty(n, p, root, (0, 0, math.radians(r)))
    b = lib.empty("searchlight_beam", (0, .16, .06), obs["searchlight"])
    b.parent = obs["searchlight"]
    return root


if __name__ == "__main__":
    lib.reset()
    obs, atlas = make()
    lib.log({n: lib.tris(o) for n, o in obs.items()}, sum(lib.tris(o) for o in obs.values()))
    if "geo" not in lib.args():
        texture(atlas)
        os.makedirs(lib.CACHE, exist_ok=True)
        bpy.ops.file.pack_all()
        bpy.ops.wm.save_as_mainfile(filepath=os.path.join(lib.CACHE, "nellie.blend"))
        assemble(obs)
        lib.export("nellie")
