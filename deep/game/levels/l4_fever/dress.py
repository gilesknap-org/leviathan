"""What grows in the Fever, and the light it gives. body.py carves the rock behind it."""
import math

import numpy as np

import field
import solids
import body
from membranes import LAMP, MAT, RIB, SICK, VEIL, VESSEL, Walls, bronchus, bulb, cluster, curtain, into, lobe, sheet, strand
from tissue import ring_at

SICKLAMP = MAT + "sicklamp"
BLOOD = MAT + "blood"
ROSE, BLUE, HOT, IVORY = "ff8468", "6aa0ff", "ff9434", "ffd2b4"


def glow(L, x, y, z, energy=3.0, reach=12.0, color=None, style="breathe", **kw):
    L.light("fill", x, y, z, energy=energy, reach=reach, color=color or ROSE, style=style, **kw)


def hot(L, x, y, z, energy=3.0, reach=9.0, **kw):
    glow(L, x, y, z, energy, reach, HOT, **dict(dict(fog=0.2), **kw))


def lantern(L, W, o, d, reach=4.5, spill=1.6, far=40):
    """A light behind the wall that `o` sees along `d`: the skin glows there, and a little of it falls into the room."""
    hit = W.ray(o, d, far)
    if hit:
        L.node("Marker3D", hit[0] - hit[1] * reach * 0.16, name="Lantern", meta=dict(reach=float(reach)))
        if spill:
            glow(L, *(hit[0] + hit[1] * 1.5), spill, reach * 2.4, ROSE)
    return hit


def along(L, W, path, step=9.0, height=1.8, reach=3.4, spill=1.3, seed=1):
    """Lanterns in the wall along a passage, on alternate sides."""
    p = solids.smooth_path(np.array(path, float), 0.5); g = np.random.default_rng(seed)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for i, s in enumerate(np.arange(step * 0.7, d[-1] - 1, step)):
        k = min(int(np.searchsorted(d, s)), len(p) - 2); f = p[k + 1] - p[k]; side = np.array([-f[2], 0, f[0]]) / np.linalg.norm(f) * (1 if i % 2 else -1)
        lantern(L, W, p[k] + (0, height, 0), side + (0, g.uniform(-0.1, 0.7), 0), reach * g.uniform(0.8, 1.2), spill, 9)


def vessels(L, W, centre, runs, name, seed=1, far=90):
    """Great vessels climbing the wall and parting as they go. runs: (compass angle, from, to, radius)."""
    m = solids.Mesh(); g = np.random.default_rng(seed)
    def climb(a, y0, y1, r, depth=0):
        p, q = [], a; ys = np.arange(y0, y1, 0.9)
        for y in ys:
            q += g.normal() * 1.6 + math.sin(y * 0.5 + a) * 0.8
            hit = W.ray((centre[0], y, centre[1]), ring_at((0, 0), 1, q, 0), 45)
            if hit and (not p or np.linalg.norm(hit[0] - p[-1]) < 3.2):
                p.append(hit[0] + hit[1] * r * 0.35)
            elif p:
                break
            if depth < 2 and len(p) > 4 and g.random() < 0.16:
                climb(q + (-1) ** len(p) * 5, y + 0.6, min(y1, y + g.uniform(4, 9)), r * 0.55, depth + 1)
        if len(p) > 4:
            m.tube(VESSEL, solids.smooth_path(np.array(p), 0.4), [r * 1.15, r, r * 0.8, r * 0.35], 9, cap=False, wear=0.12, grime=0.12, wet=g.uniform(0, 1))
    for a, y0, y1, r in runs:
        climb(a, y0, y1, r)
    L.mesh(m, solid=False, name=name, far=far)


# ---- Breathing hall --------------------------------------------------------------------------
LOBES = (       # compass angle, distance, radius, height, doors (angles), tilt outwards
    (32, 17.5, 4.3, 17.0, (190, 20), 1.5), (68, 18.0, 4.9, 20.0, (), 1.0), (114, 18.0, 4.5, 16.5, (300, 120), 1.0),
    (244, 18.0, 4.6, 17.5, (70, 250), 1.0), (296, 18.0, 5.0, 21.0, (), 1.0), (330, 17.5, 4.2, 15.5, (170, 350), 1.5))


def hall(L, W):
    tops = []
    for i, (a, r, w, h, doors, tilt) in enumerate(LOBES):
        p = ring_at((0, 0), r, a, 0.0); out = np.array(p) / r
        p = (p[0], -0.6 if doors else -0.25, p[2])
        lit, heart = ((1.0, 0.16), (0.35, 0.45), (0.9, 0.14), (0.75, 0.20), (0.22, 0.5), (1.0, 0.18))[i]
        skin, ribs, top = lobe(p, w, h, lean=(-out[0] * tilt, -out[2] * tilt), seed=11 + i, doors=[(d, 2.3, 3.2) for d in doors], lit=lit * 1.25, heart=heart)
        L.mesh(skin, solid=True, name=f"Lobe{i}"); L.mesh(ribs, solid=False, name=f"LobeRibs{i}")
        tops.append(top)
        glow(L, p[0], max(2.4, h * heart), p[2], 4.5 * lit, 11.0, ROSE)      # inside it, and out through the arches
    # The windpipe's tree: down from the crown, a bough to each lobe
    m = bronchus([(0, 35, 0), (0.4, 31, 0.3), (0, 27.5, 0)], 2.3, 1.9, 18, seed=3)
    for i, top in enumerate(tops):
        a = np.array([0, 28.0 - (i % 2) * 1.2, 0]); out = np.array([top[0], 0, top[2]]) / 17
        m.merge(bronchus([a, a + out * 4 - (0, 0.5 + 0.4 * (i % 3), 0), (a * .35 + top * .65) + (0, 2.4, 0), top + (0, 1.0, 0), top - (0, 1.2, 0)], 1.25, 0.62, 12, seed=20 + i))
        # Twigs that end in the crown
        for k in range(2):
            s = a * 0.6 + top * 0.4 + (0, 1.2, 0); hit = W.ray(s, out * (0.6 + k * 0.5) + (0.35 * (-1) ** (i + k), 1.0, 0.3 * (-1) ** k), 25)
            if hit:
                e, n = hit
                m.merge(bronchus([s, s * 0.6 + e * 0.4 + (0, 0.8, 0), e - n * 0.3], 0.42, 0.24, 9, seed=40 + i * 2 + k))
    L.mesh(m, solid=False, name="Bronchi"); tree = m
    # Lamp organs under the fork, where everyone looks up
    m, cords = solids.Mesh(), solids.Mesh()
    cluster(m, cords, (tree, 1.9, 1.2), (0, 26.6, 0), 15, 2.8, 7.5, 0.55, 5)
    for a, r, y in ((0, 20, 26), (90, 23, 22), (180, 21, 24), (270, 22, 22)):
        x, _, z = ring_at((0, 0), r, a, 0); hit = W.ray((x, 14, z), (0, 1, 0), 30)
        if hit:
            cluster(m, cords, W, hit[0], 7, 1.5, 4.0, 0.42, a + 3); glow(L, x, hit[0][1] - 3.5, z, 2.4, 10.0, BLUE)
    L.mesh(m, solid=False, name="HallLamps"); L.mesh(cords, solid=False, name="HallLampCords")
    glow(L, 0, 22, 0, 5.0, 20.0, BLUE)
    L.light("spot", 0, 25, 0, energy=16.0, reach=42.0, angle=30.0, color=BLUE, fog=1.5, style="breathe", shadow="on", priority=4.0)      # down the windpipe
    for a in (58, 128, 244, 318):                        # low behind the lobes, so that they stand dark against it
        x, y, z = ring_at((0, 0), 26.5, a, 2.6); glow(L, x, y, z, 3.2, 11.0, ROSE)
    # Low buds before the balcony: cover, and no taller than a crouching warden
    for i, (a, r, w, h) in enumerate(((160, 15.5, 1.7, 2.3), (196, 17.0, 2.1, 2.7), (180, 11.5, 1.2, 1.5), (212, 12.5, 1.4, 1.7), (84, 11.5, 1.5, 2.0), (352, 22.5, 1.3, 1.6), (12, 21.0, 1.5, 1.9), (270, 11.8, 1.6, 2.1))):
        p = ring_at((0, 0), r, a, -0.1)
        skin, ribs, _ = lobe(p, w, h, seed=60 + i, foot=0.95, belly=0.35, free=0.35, stem=0.25, boughs=0, cell=1.0, lit=1.2 if i % 3 == 0 else 0.25, heart=0.35)
        L.mesh(skin, solid=True, name=f"Bud{i}", far=60)
        if i % 3 == 0:
            glow(L, p[0], 0.9, p[2], 1.3, 4.5, ROSE)
    # Sheets that hang from under the gallery and lean with the wind
    m = solids.Mesh()
    for i, (a, b) in enumerate(((158, 170), (188, 199), (205, 219), (262, 274), (290, 304), (344, 354), (367, 379), (424, 436), (444, 455))):
        top = W.hang([ring_at((0, 0), 26.0, a + (b - a) * q / 4, 5.0) for q in range(5)])
        if top:
            curtain(m, top, 2.6 + (i * 7 % 5) * 0.3, folds=4, seed=i)
    L.mesh(m, solid=False, name="GallerySheets", far=90)
    for a in (165, 268, 350, 430):                      # under the gallery: dark between
        x, y, z = ring_at((0, 0), 28.5, a, 4.2); glow(L, x, y, z, 2.0, 8.0, ROSE)
    for a in (212, 256, 317, 336, 40, 57, 104):          # blue where the shelves end: jump from here
        hit = W.ray((0, 12.2, 0), ring_at((0, 0), 1, a, 0), 40)
        if hit:
            m = solids.Mesh(); q = hit[0] + hit[1] * 0.15
            for k in range(3):
                bulb(m, q + (0, 0.5 * k - 0.4, 0), (0.30, 0.22, 0.16)[k], LAMP, 9, 6, 1.1, hit[1])
            L.mesh(m, solid=False, name="LedgeLamps", far=80); glow(L, *(hit[0] + hit[1] * 1.0), 2.4, 8.0, BLUE)
    vessels(L, W, (0, 0), [(a, 0.6, 24, 0.34) for a in (48, 92, 140, 222, 276, 312, 356, 18, 176)], "HallVessels")
    # Behind the skin of the vault: a high ring between the ribs, a low one that lights the floor
    for i, a in enumerate((10, 62, 100, 150, 208, 262, 305, 340)):
        lantern(L, W, (0, 17 + 3 * (i % 2), 0), ring_at((0, 0), 1, a, 0.10 + 0.2 * (i % 3)), 6.5, 2.2)
    for i, a in enumerate((20, 48, 82, 132, 186, 228, 278, 318, 350)):
        lantern(L, W, (0, 2.2, 0), ring_at((0, 0), 1, a, 0.02), 4.4, 2.2)
    # Light from the pit
    glow(L, 0, -4, 0, 5.0, 13.0, BLUE); glow(L, 0, -11, 0, 4.0, 12.0, BLUE)


# ---- The way in ------------------------------------------------------------------------------
def nodules(L, W, path, step=5.0, height=1.5, size=0.2, energy=2.0, reach=8.0, sick=False, seed=1, color=None, lights=2):
    """Lamp organs in the wall along a passage, alternately left and right."""
    p = solids.smooth_path(np.array(path, float), 0.5); m = solids.Mesh(); g = np.random.default_rng(seed)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for i, s in enumerate(np.arange(step * 0.4, d[-1], step)):
        k = min(int(np.searchsorted(d, s)), len(p) - 2); f = p[k + 1] - p[k]; side = np.array([-f[2], 0, f[0]]); side /= np.linalg.norm(side)
        side *= 1 if i % 2 else -1
        for q in range(3):
            hit = W.ray(p[k] + (0, height + 0.3 + q * 0.4, 0), side + f / np.linalg.norm(f) * (q - 1) * 0.35 + (0, g.uniform(-.1, .35), 0), 9)
            if hit:
                r = size * g.uniform(0.6, 1.2); bulb(m, hit[0] + hit[1] * r * 0.5, r, SICKLAMP if sick else LAMP, 13, 9, 1.1, hit[1], g.uniform())
        if hit and i % lights == 0:
            q = hit[0] + hit[1] * 0.9
            glow(L, *q, energy * 0.8, reach, HOT if sick else color or BLUE, fog=0.2 if sick else 0.6)
    L.mesh(m, solid=False, name="Nodules", far=55)


def arrival(L, W):
    nodules(L, W, [(-13, 13.4, 122), (-9, 12.4, 112), (0, 11.2, 104), (4, 10.2, 94), (1, 9.5, 84)], 4.6, energy=2.6, seed=2)
    nodules(L, W, [(0, 9.5, 58), (0, 9.5, 48), (0, 9.5, 32)], 5.0, energy=2.2, seed=3)
    glow(L, -13, 15.5, 121, 2.2, 8.0, ROSE)
    # Daylight, a long way up, and the rope
    m = solids.Mesh(); q = np.linspace(0, 2 * math.pi, 25)[:-1]
    v = np.array([[-13, 47.0, 124.4]] + [[-13 + math.cos(k) * 3.4, 47.0, 124.4 + math.sin(k) * 3.4] for k in q])
    m.add(MAT + "sky", v, np.tile([0, -1, 0], (25, 1)), np.array([[0, 1 + i, 1 + (i + 1) % 24] for i in range(24)])); m.add(MAT + "sky", v, np.tile([0, -1, 0], (25, 1)), np.array([[0, 1 + (i + 1) % 24, 1 + i] for i in range(24)]))
    L.mesh(m, solid=False, name="Blowhole"); m = solids.Mesh(); t = np.linspace(0, 1, 40)
    m.tube("rope", np.stack([-13 + 0.05 * np.sin(t * 9), 47 - 33.4 * t, 124.0 + 0.05 * np.cos(t * 7)], 1), 0.028, 7, cap=True, grime=0.3)
    for y in (14.6, 17.2, 19.8, 22.4, 25.0, 27.6):
        m.tube("rope", [(-13, y - 0.06, 124.0), (-13, y + 0.06, 124.0)], 0.06, 7, cap=True)          # knots
    L.mesh(m, solid=False, name="WayDown")
    L.light("shaft", -13, 45.5, 124.4, energy=60.0, reach=40.0, angle=9.0, color="cfe2ff", fog=2.2, priority=3.0)
    glow(L, -9.6, 23.4, 109.5, 4.0, 9.0, ROSE); glow(L, -5.6, 18.6, 89.0, 7.0, 11.0, BLUE); glow(L, -2.6, 14.6, 74.0, 9.0, 16.0, BLUE)          # the throat down to the court
    glow(L, -13, 33, 124.4, 2.5, 12.0, "a8c8f0"); glow(L, -13, 27.5, 126.0, 1.4, 6.0, "a8c8f0")
    m, cords = solids.Mesh(), solids.Mesh()
    hit = W.ray((0, 14, 71), (0, 1, 0), 20)
    cluster(m, cords, W, hit[0], 13, 3.2, 5.0, 0.42, 9); L.mesh(m, solid=False, name="CourtLamps"); L.mesh(cords, solid=False, name="CourtLampCords")
    glow(L, 0, hit[0][1] - 4.5, 71, 4.0, 13.0, BLUE)
    for i, a in enumerate((25, 100, 155, 205, 260, 335)):
        lantern(L, W, (0, 12.5, 71), ring_at((0, 0), 1, a, 0.15 * (i % 3)), 4.0, 2.0)
    along(L, W, [(-9, 12.4, 112), (0, 11.2, 104), (4, 10.2, 94), (1, 9.5, 84)], 8, spill=1.5); along(L, W, [(0, 9.5, 58), (0, 9.5, 32)], 8.5, spill=1.4, seed=2)
    vessels(L, W, (0, 71), [(a, 10.2, 21, 0.22) for a in (52, 128, 232, 308, 12, 200)], "CourtVessels", 4)
    # Each niche has a sheet of light behind the one who stands in it
    for x, z in ((-11.5, 74), (11.5, 74), (-9.5, 62.5), (9.5, 62.5)):
        d = np.array([x, 0, z - 70.0]); d /= np.linalg.norm(d); s = np.array([-d[2], 0, d[0]])
        c = np.array([x, 13.6, z]) + d * 1.7
        m = solids.Mesh(); curtain(m, W.hang([c - s * 1.9 - (0, 1.5, 0), c - (0, 1.5, 0), c + s * 1.9 - (0, 1.5, 0)]) or [c - s * 1.7, c, c + s * 1.7], 3.6, folds=3, seed=int(x), lit=1.4, ragged=0.15); L.mesh(m, solid=False, name="Niche")
        glow(L, *(c + d * 0.5 - (0, 1.6, 0)), 3.6, 8.0, ROSE)
    m = solids.Mesh()
    for i in range(9):          # tendons from the ribs to the floor's edge
        a = i * 40 + 20
        if min(abs((a + 180) % 360 - 180), abs(a - 180)) < 24:
            continue
        o = ring_at((0, 71), 9.0, a, 12.5); up, dn = W.ray(o, (0, 1, 0), 15), W.ray(o, (math.sin(math.radians(a)), -0.55, -math.cos(math.radians(a))), 15)
        if up and dn:
            strand(m, into(up), into(dn), 0.13, 0.2, seed=i)
    L.mesh(m, solid=False, name="CourtTendons", far=60)


# ---- Gardens ---------------------------------------------------------------------------------
def relay_way(L, W):
    """The hall's own way to Relay Four: lit from behind the skin, so that the door is seen from the hall."""
    lantern(L, W, (22.4, 1.2, 20.7), (0.3, 0.5, -1), 3.6, 1.8); lantern(L, W, (26.5, 1.2, 21.6), (0.1, 0.6, 1), 3.4, 1.8)
    nodules(L, W, [(18.5, -0.25, 19.2), (22.4, -0.40, 20.7), (25.5, -0.05, 21.6), (30.0, 0, 22)], 3.5, energy=1.8, seed=17)


def gardens(L, W):
    x, z = body.GARDEN
    nodules(L, W, [(-30, 0, 0), (-38, -0.4, 1.5), (-49, -1, 2.5)], 4.5, energy=2.2, seed=5)
    nodules(L, W, [(-32, 9.6, -4), (-38, 10, -7), (-49, 10.5, -4)], 4.5, energy=2.0, seed=6)
    nodules(L, W, [(-52, 26, 7), (-46, 25.2, 14), (-38, 18.2, 21), (-31, 13.4, 20.6), (-26, 9.9, 19.4), (-22.5, 9.5, 18.4)], 4.5, energy=1.8, seed=7)
    along(L, W, [(-29, 0, 0), (-38, -0.4, 1.5), (-47, -1, 2.5)], 7, seed=3); along(L, W, [(-52, 26, 7), (-46, 25.2, 14), (-38, 18.2, 21), (-31, 13.4, 20.6), (-26, 9.9, 19.4), (-22.5, 9.5, 18.4)], 9, seed=4)
    m, cords, veils = solids.Mesh(), solids.Mesh(), solids.Mesh()
    g = np.random.default_rng(8)
    # Fronds from the crown: long threads with sick lamps
    for i in range(15):
        a, r = i * 2.399, 2.5 + 7.5 * math.sqrt((i + .5) / 15); px, pz = x + math.cos(a) * r, z + math.sin(a) * r
        hit = W.ray((px, 27, pz), (0, 1, 0), 20)
        if not hit:
            continue
        y = g.uniform(9, 23)
        p = np.array([[px + math.sin(t * 5 + i) * 0.4 * t, hit[0][1] + 0.3 + (y - hit[0][1] - 0.3) * t, pz + math.cos(t * 4 + i) * 0.4 * t] for t in np.linspace(0, 1, 16)])
        cords.tube(SICK if i % 3 else VESSEL, p, [0.16, 0.05, 0.07], 6, cap=False, wear=0.3, grime=0.5, wet=0.5)
        for k in (15, 11, 7)[:1 + i % 3]:
            r = g.uniform(0.22, 0.45); bulb(m, p[k] - (0, r * 1.65, 0), r, SICKLAMP, 9, 6, 1.5)
    L.mesh(m, solid=False, name="Fronds"); L.mesh(cords, solid=False, name="FrondCords")
    # Broad sheets between the petals
    for i, (a0, a1, y, d) in enumerate(((60, 82, 8.6, 5), (0, 20, 9.3, 4.5), (-30, -8, 9.4, 5.5), (-70, -48, 14.6, 5), (-130, -112, 18, 5), (-165, -145, 21.5, 5.5), (-230, -205, 24.6, 6), (-262, -242, 24.6, 4.5))):
        top = W.hang([ring_at((x, z), 11.6, a0 + (a1 - a0) * q / 4, y - 4) for q in range(5)])
        if top:
            curtain(veils, top, d, SICK, 4, seed=30 + i, lit=1.2)
    L.mesh(veils, solid=False, name="PetalSheets")
    # The stair shows itself: lamps in the wall over every petal, and light on the underside of the next one up
    m = solids.Mesh()
    for i, (a, y) in enumerate(((215, 0.2), (180, 3.4), (145, 6.9), (112, 10.4), (70, 10.5), (25, 10.5), (-14, 10.6), (-50, 14.2), (-90, 17.9), (-110, 18.8), (-142, 21.8), (-176, 25), (-215, 26), (-255, 26))):
        o = ring_at((x, z), 9.0, a, y + 2.0); hit = W.ray(o, ring_at((0, 0), 1, a, 0), 9)
        if hit:
            for k in range(3):
                on = W.ray(np.array(o) + (0, k * 0.34 - 0.3, 0), ring_at((0, 0), 1, a, 0), 9)
                bulb(m, on[0] + on[1] * (0.10, 0.07, 0.05)[k], (0.26, 0.19, 0.13)[k], SICKLAMP, 9, 6, 1.1, on[1])
        hot(L, *ring_at((x, z), 9.6, a, y + 2.0), 3.4, 9.5)
    L.mesh(m, solid=False, name="StairLamps", far=70)
    hot(L, x, 31, z, 6.0, 16.0); hot(L, x, 5, z, 5.0, 16.0)
    for i, a in enumerate((40, 95, 160, 235, 290, 340)):          # low on the wall, so that whatever crosses the floor is seen against it
        q = ring_at((x, z), 12.6, a, 0.9 + 0.8 * (i % 2)); hot(L, *q, 3.6, 8.5)
    # Every petal curls up along its open edge: something to feel underfoot, low enough to step over
    lip, m = solids.Mesh(), solids.Mesh()          # m: what is grown on to them, with no collision
    for a0, a1, r in ((106, -8, 10.9), (-184, -268, 9.5)):
        q = []
        for a in np.arange(a0, a1, -4.0):
            y = next(y0 + (y1 - y0) * (b0 - a) / (b0 - b1) for b0, b1, y0, y1 in ((228, 114, -1, 10.5), (114, -14, 10.5, 10.5), (-14, -92, 10.5, 18), (-108, -171, 18.6, 26), (-171, -276, 26, 26)) if b0 >= a >= b1)
            hit = W.ray(ring_at((x, z), r, a, y + 1.6), (0, -1, 0), 3.5)
            if hit and abs(hit[0][1] - y) < 0.8:
                q.append(hit[0] + (0, -0.08, 0))
        if len(q) > 4:
            t = np.linspace(0, 1, len(solids.smooth_path(np.array(q), 0.5)))
            lip.tube(VESSEL, solids.smooth_path(np.array(q), 0.5), 0.25 * np.clip(np.sin(np.clip(t, 0.01, 0.99) * math.pi) * 6, 0.15, 1), 9, cap=True, bump=0.06, seed=int(a0), wear=0.2, grime=0.05, wet=0.6)
    # Every climb has a root for a banister, so that nobody slips off the edge. The first leads round to its foot; at the gap both ends are open
    for foot, a0, a1, y0, y1, b0, b1, r, seed in ((True, 228, 114, -1, 10.5, 223, 114, 10.25, 5), (False, -14, -92, 10.5, 18, -20, -80, 10.3, 6), (False, -108, -171, 18.6, 26, -123, -168, 9.25, 7)):
        q = [ring_at((x, z), r, a, y0 + (y1 - y0) * (a0 - a) / (a0 - a1) + 0.3) for a in np.arange(b0, b1, -4.0)]
        q = [ring_at((x, z), 10.0, 227, -1.35) if foot else ring_at((x, z), r + 0.2, b0 + 4, q[0][1] - 0.5)] + q + [ring_at((x, z), r + 0.3, b1 - 6, y0 + (y1 - y0) * min((a0 - b1 + 6) / (a0 - a1), 1) - 0.05)]
        lip.tube(VESSEL, solids.smooth_path(np.array(q, float), 0.4), [0.46 if foot else 0.14, 0.42, 0.38, 0.36, 0.36, 0.35, 0.36, 0.35, 0.34, 0.33, 0.32, 0.12], 11, cap=True, bump=0.08, seed=seed, wear=0.2, grime=0.05, wet=0.6)
        for e, k in ((q[0], 0.20), (q[-1], 0.19)):          # it ends in a knuckle, not in a cut
            bulb(m, np.array(e), k, VESSEL, 11, 8, 1.15)
    L.mesh(lip, solid=True, name="PetalLips", far=90)
    for k, (a, y, r) in enumerate(((225, 0.05, 0.24), (222.6, 0.35, 0.17), (223.6, 0.1, 0.13))):
        bulb(m, np.array(ring_at((x, z), 10.1 + 0.12 * k, a, y)), r, SICKLAMP, 9, 6, 1.3)
    L.mesh(m, solid=False, name="StairFoot", far=70)
    hot(L, *ring_at((x, z), 10.2, 226, 1.1), 3.0, 7.0)
    vessels(L, W, (x, z), [(a, 0, 30, 0.30) for a in (10, 75, 150, 205, 265, 330)], "GardenVessels", 6)


# ---- Nursery ---------------------------------------------------------------------------------
def door_skin(L, x, y, z):
    """The passage opens the rock wider than the door of the nerve's room, and that room's walls have no outside: skin grown round the frame."""
    m = solids.Mesh(); s, t = np.meshgrid(np.linspace(0, 1, 49), np.linspace(0, 1, 15), indexing="ij")
    # Round the door from foot to foot, and from the frame out into the rock
    def ring(w, h, n):
        a = math.pi * (1 - s); c, q = np.cos(a), np.sin(a); k = (np.abs(c) ** n + np.abs(q) ** n) ** (-1 / n)
        return c * k * w, q * k * h
    (ax, ay), (bx, by) = ring(1.05, 2.68, 14), ring(4.6, 5.2, 2.5); fold = np.sin(s * 21 + 2.0 * np.sin(s * 9))
    X, Y = ax + (bx - ax) * t, ay + (by - ay) * t - 0.35 * (np.minimum(s, 1 - s) < 0.012)
    Z = 0.27 + 0.17 * np.sin(np.clip(t * 9, 0, 1) * math.pi) + 0.08 * fold * np.clip(t * 5, 0, 1) + 0.16 * t
    sheet(m, VEIL, np.stack([x + X, y + Y, z + Z], -1), rib=np.clip(0.55 * np.clip(fold * 2 - 1, 0, 1) + np.clip(1 - t * 9, 0, 1), 0, 1), tone=0.5 + 0.3 * np.sin(s * 14), lit=0.55 * (1 - 0.6 * t), outward=(x, y + 1.5, z - 6))
    g = np.random.default_rng(12)
    for i in (4, 9, 15, 21, 28, 33, 39, 45):
        j = np.arange(1, 15); p = np.stack([x + X[i, j], y + Y[i, j], z + Z[i, j] + 0.01], -1); p[1:-1] += g.normal(0, 0.05, (12, 3)) * (1, 1, 0)
        m.tube(VESSEL, solids.smooth_path(p, 0.2), 0.045, 6, cap=False, wear=0.4, wet=0.5)
    L.mesh(m, solid=False, name="DoorSkin", far=60)


def nursery(L, W):
    door_skin(L, *body.NERVE)
    nodules(L, W, [(-20, 0, -20), (-27, -2.6, -28), (-31, -8.5, -40), (-31, -14, -51)], 5.0, energy=1.5, reach=7, sick=True, seed=11)
    nodules(L, W, [(-6, -14, -4), (-15, -14.4, -20), (-19, -14.8, -36), (-20, -15, -50)], 5.5, energy=1.8, seed=12)
    nodules(L, W, [(6, -14, 4), (15, -11.6, 13), (13, -8.6, 25), (0, -6, 33), (-12, -3.4, 33), (-20, -0.8, 28)], 5.5, energy=1.8, seed=13)
    nodules(L, W, [(-45, -14.8, -64), (-58, -13, -54), (-67, -8, -40), (-69, -3, -24), (-66, -1, -10)], 5.5, energy=1.5, sick=True, seed=14)
    along(L, W, [(-6, -14, -4), (-15, -14.4, -20), (-19, -14.8, -36)], 9, seed=7); along(L, W, [(6, -14, 4), (15, -11.6, 13), (13, -8.6, 25), (0, -6, 33), (-12, -3.4, 33), (-20, -0.8, 28)], 9, seed=8)
    for a in (40, 130, 220, 310):
        lantern(L, W, (0, -12.6, 0), ring_at((0, 0), 1, a, 0.1), 3.4, 1.8)
    m = solids.Mesh()
    for i in range(16):
        a = i * 22.5; o = ring_at((-30, -70), 8 + 3 * (i % 3), a, -8)
        up, dn = W.ray(o, (0.2 * math.sin(i), 1, 0.2 * math.cos(i)), 20), W.ray(o, (math.sin(math.radians(a)), -0.35, -math.cos(math.radians(a))), 20)
        if up and dn:
            strand(m, into(up), into(dn), 0.07, 0.6, SICK, seed=i)
    L.mesh(m, solid=False, name="NurseryCords", far=50)
    L.scatter("eggs_medium", 0.04, (-52, -16, -76), (-10, -12, -50), up=(0.7, 1), cluster=0.7, clear=2.0, align=0.6)
    L.scatter("eggs_small", 0.08, (-52, -16, -76), (-10, -2, -50), up=(-1, 1), cluster=0.6, clear=1.6, align=1.0)


# ---- Canal -----------------------------------------------------------------------------------
def ribbon(points, half, flow=1.0):
    """The surface of the blood. UV: metres across, metres along. Red: how fast it runs."""
    p = solids.smooth_path(np.array(points, float), 1.0)
    f = np.gradient(p, axis=0); f[:, 1] = 0; f /= np.linalg.norm(f, axis=1, keepdims=True)
    side = np.stack([-f[:, 2], np.zeros(len(p)), f[:, 0]], 1)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    x = np.linspace(-half, half, 9)
    P = p[:, None] + side[:, None] * x[None, :, None]
    uv = np.stack(np.broadcast_arrays(x[None], s[:, None]), -1).reshape(-1, 2)
    n, k = P.shape[:2]; i = np.arange((n - 1) * k).reshape(n - 1, k)[:, :-1].ravel()
    idx = np.concatenate([np.stack([i, i + 1, i + k], 1), np.stack([i + 1, i + k + 1, i + k], 1)])
    v = P.reshape(-1, 3)
    if np.cross(v[idx[0, 1]] - v[idx[0, 0]], v[idx[0, 2]] - v[idx[0, 0]])[1] < 0:
        idx = idx[:, ::-1]
    return v, np.tile([0, 1, 0], (len(v), 1)), idx, flow, uv


def canal(L, W):
    nodules(L, W, [(30, 0, 0), (37, -0.6, 1.5), (44, -2.2, 6)], 4.5, energy=2.2, seed=21)
    along(L, W, [(30, 0, 0), (37, -0.6, 1.5), (44, -2.2, 6)], 7, seed=5)
    for i, a in enumerate((20, 100, 160, 230, 320)):
        lantern(L, W, (51, 0.2, 10), ring_at((0, 0), 1, a, 0.1 * (i % 3)), 4.0, 2.0); lantern(L, W, (90, -2.0, -71), ring_at((0, 0), 1, a + 20, 0.2 * (i % 3)), 4.4, 2.2)
    for i, (name, pts) in enumerate(body.CANAL.items()):
        if name not in ("fine", "basin"):
            along(L, W, pts, 9.0, 1.6, 4.0, 1.6, 40 + i)
        m = solids.Mesh()
        q = [(a, b - 0.012 * (i % 3), c) for a, b, c in pts]
        v, n, idx, flow, uv = ribbon(q, 5.6, dict(rapids=1.0, slow=0.3, lock=0.6, pipes=0.8).get(name, 0.5))
        m.add(BLOOD, v, n, idx, flow, uv=uv); L.mesh(m, solid=False, name="Blood_" + name, far=140)
        sick = name in ("fine", "basin")
        nodules(L, W, pts, 7.0, 1.6, 0.26, 3.2, 12.0, sick, 30 + i, lights=1)
    m = solids.Mesh()
    a = np.linspace(0, 2 * math.pi, 29)[:-1]
    for cx, cy, cz, rx, rz in ((30, -5.99, -57, 16, 14), (90, -5.72, -71, 12.5, 11.5)):
        v = np.array([[cx, cy, cz]] + [[cx + math.cos(q) * rx, cy, cz + math.sin(q) * rz] for q in a])
        idx = np.array([[0, 1 + (i + 1) % 28, 1 + i] for i in range(28)])
        m.add(BLOOD, v, np.tile([0, 1, 0], (29, 1)), idx, 0.05, uv=v[:, [0, 2]])
    L.mesh(m, solid=False, name="BloodPools", far=120)
    # Dock, valve, basin
    m, cords = solids.Mesh(), solids.Mesh()
    hit = W.ray((51, 0, 10), (0, 1, 0), 15); cluster(m, cords, W, hit[0], 9, 2.2, 3.4, 0.34, 71)
    hit = W.ray((90, 0, -70), (0, 1, 0), 15); cluster(m, cords, W, hit[0], 11, 3.0, 3.6, 0.4, 72); L.mesh(m, solid=False, name="CanalLamps", far=70); L.mesh(cords, solid=False, name="CanalLampCords", far=70)
    glow(L, 51, 2.8, 10, 5.0, 14.0, ROSE); glow(L, 90, 2.0, -70, 6.0, 17.0, BLUE)
    for q in ((-45, -12, -62), (-15, -12, -66), (-32, -12, -84), (-28, -12.5, -57), (-46, -12, -78), (-30, -7, -70)):
        hot(L, *q, 3.6, 12.0)
    hot(L, 29, 1.5, -57, 5.0, 17.0); hot(L, 32, -4, -48, 3.2, 10.0); hot(L, 19, -3, -62, 3.2, 10.0); hot(L, 20, -3, -52, 3.0, 10.0); hot(L, 39, -3, -60, 3.0, 10.0)
    nodules(L, W, [(28, -5.2, -45), (28, -4.6, -40), (25, -2.2, -32), (20.5, 0, -21)], 4.5, energy=2.2, seed=26)
    glow(L, 145, 0.5, -47, 4.0, 9.0, BLUE)
    m = solids.Mesh()       # the veil across the secret's mouth
    curtain(m, W.hang([(131.6, -2.5, -42.0), (132.0, -2.5, -39.4), (132.2, -2.5, -36.8)]) or [(131.6, -1, -42.2), (132, -1, -39), (132.2, -1, -36.6)], 3.6, folds=5, seed=77, lit=1.3, ragged=0.06); L.mesh(m, solid=False, name="SlowVeil", far=60)


def bore(L, W):
    nodules(L, W, [(0, 0, -29), (0, 0, -36), (-1, 0, -44)], 3.5, sick=True, energy=2.0, seed=41)
    garden(L, W)


CORAL, GOLD, SEA, VIOLET = "ff8a70", "ffcf7a", "78f0c8", "b49aff"


def flower(m, at, height, spread, material, petals=7, seed=1):
    """A thing between a flower and a sea anemone: a ridged stalk, two rings of petals that curl over, lamps in its throat."""
    g = np.random.default_rng(seed); at = np.asarray(at, float); tilt = g.uniform(-0.12, 0.12, 2); top = at + (tilt[0] * height, height * 0.72, tilt[1] * height)
    m.tube(VESSEL, solids.smooth_path(np.array([at - (0, 0.5, 0), at + (0, height * 0.3, 0), top]), 0.15), [height * 0.13, height * 0.07, height * 0.10], 10, cap=False, wear=0.3, grime=0.1, wet=0.6)
    bulb(m, top + (0, height * 0.02, 0), height * 0.135, VESSEL, 10, 7, 0.8)          # what the petals grow from
    for ring, (n, long, lift) in enumerate(((petals, 1.0, 0.75), (petals - 2, 0.6, 1.5))):
        for i in range(n):
            a = (i + 0.5 * ring) / n * 2 * math.pi + g.uniform(-.12, .12); out = np.array([math.cos(a), 0, math.sin(a)]); side = np.array([-math.sin(a), 0, math.cos(a)])
            S, T = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(0, 1, 10), indexing="ij"); r = spread * long * g.uniform(0.85, 1.1); w = r * 0.42 * np.sin(np.clip(T * 0.94 + 0.06, 0, 1) * math.pi) ** 0.6
            y = height * 0.28 * lift * np.sin(T * 2.5) - 0.18 * r * T ** 3 + 0.10 * r * S ** 2 * (1 - T * 0.4)
            P = top + out * (T * r)[..., None] + side * (S * w)[..., None] + np.array([0, 1, 0]) * y[..., None]
            sheet(m, material, P, rib=0.7 * np.exp(-(S * 5) ** 2) + 0.4 * (np.abs(S) > 0.9), free=0.6 * T, tone=0.4 + 0.4 * T, lit=1.2 - 0.7 * T)
    for k in range(4):
        bulb(m, top + g.uniform(-0.12, 0.12, 3) * spread + (0, height * 0.12, 0), 0.10 * spread, material, 8, 6)


def garden(L, W):
    """A tear in the bore's wall, and through it the edge of the Garden: every colour the sick parts have lost."""
    a, b = np.array(body.TEAR[0], float), np.array(body.TEAR[1], float); d = (b - a) / np.linalg.norm(b - a)
    side = np.array([-d[2], 0, d[0]]); c = a + d * 4.6
    flesh = solids.Mesh()
    # Torn lips, and rags of skin with the light behind them
    for k, (r, th) in enumerate(((2.5, 0.42), (3.1, 0.5))):
        q = np.linspace(0, 2 * math.pi, 41)[:-1]; w = r * (1 + 0.14 * np.sin(q * 5 + k) + 0.08 * np.sin(q * 11 + 2 * k))
        flesh.tube(VESSEL if k else RIB, (c - d * 0.5 * k)[None] + side * (np.cos(q) * w * 0.95)[:, None] + np.array([0, 1, 0]) * (np.sin(q) * w * 0.95 + 1.3)[:, None], th, 9, closed=True, cap=False, wear=0.3, grime=0.2, wet=0.6)
    for i, (s, drop, mat) in enumerate(((-1.9, 2.4, "bloom_coral"), (-1.0, 1.2, "bloom_gold"), (1.2, 1.5, "bloom_coral"), (2.0, 2.7, "bloom_violet"))):
        top = c + side * s + d * 0.3 + (0, 3.7 - abs(s) * 0.35, 0)
        curtain(flesh, [top - side * 0.55, top + (0, 0.1, 0), top + side * 0.55], drop, MAT + mat, folds=2, seed=90 + i, lit=1.4, ragged=0.6, depth=0.15)
    L.mesh(flesh, solid=False, name="Tear", far=90)
    # Light enough to see it from the far end of the last stretch
    L.light("spot", *(c + d * 5.5 + (0, 2.4, 0)), math.degrees(math.atan2(d[0], d[2])), 82, energy=26.0, reach=26.0, angle=42.0, color="ffa86a", fog=1.8, shadow="on", priority=5.0, style="breathe")
    glow(L, *(c + d * 2.5 + (0, 1.8, 0)), 6.0, 11.0, CORAL, fog=1.4); glow(L, 23, -1.5, -235, 7.0, 16.0, GOLD, fog=0.8)
    x, z = 23, -235; m, cords = solids.Mesh(), solids.Mesh(); g = np.random.default_rng(17)
    for i, (n, col, mat) in enumerate((("a", CORAL, "bloom_coral"), ("b", SEA, "bloom_sea"), ("c", GOLD, "bloom_gold"), ("d", VIOLET, "bloom_violet"))):
        for k in range(2):
            q = i * 90 + k * 47 + 20; px, _, pz = ring_at((x, z), 6.5 + k * 1.2, q, 0); hit = W.ray((px, -2, pz), (0, 1, 0), 15)
            if hit:
                cluster(m, cords, W, hit[0], 6, 1.4, 4.2, 0.36, i * 9 + k, MAT + mat); glow(L, px, hit[0][1] - 3.4, pz, 4.0, 10.0, col, fog=1.4)
        a2 = i * 90 + 62
        if abs((a2 + 90) % 360) > 40:
            for k, (r, h) in enumerate(((7.6, 2.6), (6.3, 1.5), (7.0, 0.9))):
                s = ring_at((x, z), r, a2 + (0, 14, -13)[k], -5.5); hit = W.ray(s, (0, -1, 0), 4)
                if hit:
                    flower(m, hit[0], h, h * 0.62, MAT + mat, seed=130 + i * 3 + k)
    for i in range(5):
        q = 25 + i * 72; top = W.hang([ring_at((x, z), 9.0, q + k * 7, -3) for k in range(5)])
        if top:
            curtain(m, top, 3.2 + i % 3 * 0.7, MAT + ("bloom_coral", "bloom_sea", "bloom_violet", "bloom_gold", "bloom_coral")[i], 4, seed=50 + i, lit=1.2)
    L.mesh(m, solid=False, name="GardenEdge"); L.mesh(cords, solid=False, name="GardenEdgeCords")


def build(L):
    W = Walls(L)
    for part in (hall, relay_way, arrival, gardens, nursery, canal, bore):
        part(L, W)
