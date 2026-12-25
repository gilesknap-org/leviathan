"""What stands within arm's reach of Marlow in the opening: wheel, binnacle, radar, radio, gauges, throttle and the shelf
they stand on. It covers or replaces the coarser ones of nellie.py, in the boat's own space (bow to +Y, floor at F), with
rounded edges and its own two atlases. Dial faces, scope, glass and lamps get their materials in the game."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import lib
from kit import PAINT, T, Kit
from lib import G, TAU

F = 1.52
WX = 1.55
TOP = F + .834          # the lower board
SHELF = F + 1.0105      # the upper one
HUB = T(.55, 2.545, F + 1.0, rx=14)
R = .30                 # rim, as the hands are planned for it

# kind 1: varnished wood, grain along X; 13: grain along du (metres), dv round it; 14: hammered enamel; 15: knit metal
PAINT.update({
    "varnish": ((.21, .074, .024), .24, 0, .5, 0, 1), "turned": ((.23, .082, .026), .22, 0, .6, 0, 13),
    "hammer": ((.040, .062, .050), .38, 0, .6, 0, 14), "blackcast": ((.022, .023, .024), .42, 0, .7, 0, 14),
    "console": ((.17, .235, .195), .42, 0, .6, 0, 0), "ivory": ((.47, .41, .29), .4, 0, .5, 0, 0),
    "bakelite": ((.018, .014, .012), .22, 0, 0, 0, 0), "redknob": ((.36, .016, .012), .2, 0, .15, 0, 0),
    "polished": ((.56, .37, .13), .24, 1, .3, 0, 15), "nickel": ((.42, .41, .39), .27, 1, .2, 0, 15),
    "hood": ((.013, .013, .014), .72, 0, 0, 0, 0), "tin": ((.30, .030, .020), .35, 0, .8, 0, 0),
    "hide": ((.045, .022, .012), .62, 0, .4, 0, 14), "leaf": ((.60, .55, .42), .9, 0, 0, 0, 0),
    "void": ((.005, .005, .006), .9, 0, 0, 0, 0),
})

PARTS = {}      # node -> list of objects
EMPTY = {}


def fillet(prof, r=.003, seg=4):
    """A lathe profile with its corners rounded."""
    p = np.asarray(prof, float)
    out = [p[0]]
    for a, b, c in zip(p, p[1:], p[2:]):
        u, w = a - b, c - b
        lu, lw = np.linalg.norm(u), np.linalg.norm(w)
        q = min(r, lu * .45, lw * .45)
        s, e = b + u / lu * q, b + w / lw * q
        for t in np.linspace(0, 1, seg + 1):
            out.append((1 - t) ** 2 * s + 2 * t * (1 - t) * b + t * t * e)
    out.append(p[-1])
    return out


def done(node, kit, bevel=0.0, seg=3, matrix=None):
    """Finish one kit: real rounded edges, and flat faces that stay flat."""
    ob = kit.build(f"{node}_{len(PARTS.get(node, []))}", sharp=35)
    if bevel:
        ob.data.attributes.remove(ob.data.attributes["sharp_edge"]) if "sharp_edge" in ob.data.attributes else None
        m = ob.modifiers.new("b", "BEVEL")
        m.width, m.segments, m.limit_method, m.angle_limit = bevel, seg, "ANGLE", math.radians(35)
        m.use_clamp_overlap = True
        lib.apply_mods(ob)
        lib.select(ob)
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(42))
        ob.modifiers.new("n", "WEIGHTED_NORMAL").keep_sharp = True
        lib.apply_mods(ob)
    if matrix is not None:
        ob.matrix_world = matrix
    PARTS.setdefault(node, []).append(ob)
    return ob


def blocks(node, bevel, items, seg=3):
    """Boxes [(sx, sy, sz, x, y, z, paint, {turns})] that share an edge radius, each on its own so none limits another."""
    for sx, sy, sz, x, y, z, p, *k in items:
        q = Kit()
        q.box(sx, sy, sz, x, y, z, p, **(k[0] if k else {}))
        done(node, q, min(bevel, sx * .3, sy * .3, sz * .3), seg)


def turned(k, prof, paint, sides=48, r=.002, *a, **kw):
    """A lathe whose grain runs along it."""
    p = np.asarray(fillet(prof, r), float)
    n0 = k.n
    k.lathe(p, *a, paint=paint, sides=sides, **kw)
    ang = np.linspace(0, TAU, sides, endpoint=False)
    uv = np.stack([np.repeat(p[:, 1], sides), np.tile(ang * .02, len(p))], 1) + [0, n0 * .001]
    k.uv[-1] = uv


def screw(k, x, y, z, r=.005, face="y", turn=20.0):
    """A slotted head; face: the axis it looks along, towards -Y, +X or +Z."""
    rx, ry = {"y": (90, 0), "x": (0, 90), "z": (0, 0)}[face]
    with k.push(T(x, y, z, rx, ry)):
        k.lathe(fillet([(r, -.001), (r, r * .32), (r * .62, r * .62), (0, r * .66)], r * .2, 2), paint="nickel", sides=18)
        k.box(r * 1.7, r * .26, r * .2, 0, 0, r * .62, "void", rz=turn)


def knob(k, r, h, x=0, y=0, z=0, rx=0, ry=0, paint="bakelite", mark=30.0):
    """Fluted, on a skirt, with a white line."""
    with k.push(T(x, y, z, rx, ry)):
        k.lathe(fillet([(r * 1.32, 0), (r * 1.32, h * .12), (r * 1.05, h * .22), (0, h * .22)], .001, 2), paint=paint, sides=40)
        n = 112
        a = np.linspace(0, TAU, n, endpoint=False)
        fl = 1 - .055 * (.5 + .5 * np.cos(a * 14)) ** 2
        rows = [(1, .2), (.98, .82), (.93, .94), (.82, 1.0), (.0, 1.0)]
        P = np.stack([np.stack([r * s * (fl if i < 3 else 1 + 0 * fl) * np.cos(a), r * s * (fl if i < 3 else 1 + 0 * fl) * np.sin(a), 0 * a + h * q], -1)
                      for i, (s, q) in enumerate(rows)])
        k.grid(P, paint, wrap_v=True, flip=True)
        c, s = math.cos(math.radians(mark)), math.sin(math.radians(mark))
        k.box(r * .8, r * .10, .0008, c * r * .5, s * r * .5, h * 1.002, "ivory", rz=mark)


# ------------------------------------------------------------------------------------------------- the wheel
def wheel():
    k = Kit()
    n, m = 144, 24
    a, b = np.linspace(0, TAU, n, endpoint=False), np.linspace(0, TAU, m, endpoint=False)
    A, B = np.meshgrid(a, b, indexing="ij")
    # a rim a little deeper than it is wide, eased by the hands between the spokes
    r = .0172 * (1 - .035 * (.5 + .5 * np.cos(A * 6)))
    q = R + r * np.cos(B)
    P = np.stack([q * np.cos(A), r * 1.06 * np.sin(B), q * np.sin(A)], -1)
    k.grid(P, "turned", wrap_u=True, wrap_v=True, flip=True, duv=np.stack([A * R, B * .0172], -1).reshape(-1, 2))
    # brass let into its face, held by pins
    band = [(R - .0052, -.0168), (R - .0050, -.0189), (R + .0050, -.0189), (R + .0052, -.0168)]
    P = np.stack([np.stack([x * np.cos(a), 0 * a + y, x * np.sin(a)], -1) for x, y in band])
    k.grid(P, "polished", wrap_v=True)
    for i in range(12):
        t = TAU * (i + .5) / 12
        with k.push(T(R * math.cos(t), -.0186, R * math.sin(t), rx=90)):
            k.lathe([(.0022, 0), (.0020, .0006), (0, .0008)], paint="nickel", sides=12)
    # hub: a boss with a plate, six screws and a domed nut
    H = fillet([(.030, .032), (.056, .030), (.060, .018), (.060, -.018), (.052, -.026), (.034, -.030), (.030, -.036)], .004)
    k.lathe(H[::-1], paint="polished", sides=64, rx=-90, cap=False)
    k.lathe(fillet([(.030, .034), (.030, .038), (.0, .038)], .001), paint="blackcast", sides=40, rx=90)
    k.lathe(fillet([(.0165, .036), (.0165, .046), (.012, .054), (.0, .057)], .003), paint="nickel", sides=6 * 6, rx=90)
    for i in range(6):
        t = TAU * (i + .5) / 6
        screw(k, .044 * math.cos(t), -.0275, .044 * math.sin(t), .0042, "y", 40 * i)
    spoke = [(.0145, .048), (.0145, .062), (.0118, .066), (.0135, .070), (.0165, .105), (.0172, .135), (.0135, .178), (.0112, .196),
             (.0150, .202), (.0150, .208), (.0110, .213), (.0118, .240), (.0148, .284), (.0148, .300)]
    grip = [(.0118, R + .012), (.0128, R + .0185), (.0104, R + .022), (.0118, R + .026), (.0150, R + .046), (.0172, R + .072), (.0166, R + .092),
            (.0122, R + .106), (.0126, R + .111), (.0100, R + .1185), (0, R + .121)]
    for i in range(6):
        with k.push(Matrix.Rotation(TAU * i / 6, 4, "Y")):
            turned(k, spoke, "turned", 36, .002)
            k.lathe(fillet([(.0150, .046), (.0178, .047), (.0178, .056), (.0150, .058)], .001), paint="polished", sides=40, cap=False)
            k.lathe(fillet([(.0128, R + .0135), (.0158, R + .0145), (.0158, R + .0185), (.0118, R + .0200)], .001), paint="polished", sides=40, cap=False)
            if i:
                turned(k, grip, "turned", 36, .003)
            else:       # the king spoke, that a hand can find in the dark: whipped with cord
                turned(k, grip[:5], "turned", 36, .002)
                for j in range(17):
                    z = R + .040 + j * .0033
                    rr = .0150 + .0024 * math.sin(math.pi * (j + 3) / 22)
                    k.ring(rr, .0019, 0, 0, z, "leaf", 40, 8)
                turned(k, [(.0150, R + .094), (.0156, R + .098), (.0120, R + .112), (0, R + .121)], "polished", 36, .002)
    done("helm_wheel", k, matrix=HUB)


# ----------------------------------------------------------------------------------- binnacle, gear case, throttle
def binnacle():
    blocks("helm_fit", .016, [(.135, .165, .272, .55, 2.905, TOP + .136, "hammer")], 5)
    k = Kit()
    with k.push(HUB):
        k.lathe(fillet([(.034, .030), (.034, .050), (.046, .055), (.046, .068), (.030, .076), (.026, .100), (.026, .30)], .003), paint="nickel", sides=48, rx=-90)
        k.lathe(fillet([(.066, .262), (.066, .274), (.048, .284), (.040, .300)][::-1], .003), paint="blackcast", sides=48, rx=90, cap=False)
    for x in (-.052, .052):
        for z in (.035, .235):
            screw(k, .55 + x, 2.8225, TOP + z, .0062, "y", 25 + z * 300 + x * 900)
    with k.push(T(.55, 3.105, SHELF)):
        k.lathe(fillet([(.092, -.002), (.092, .008), (.074, .018), (.050, .030), (.046, .052), (.058, .062)], .004), paint="polished", sides=72)
        for i in range(4):
            t = TAU * (i + .5) / 4
            screw(k, .083 * math.cos(t), .083 * math.sin(t), .0095, .005, "z", 70 * i)
        with k.push(T(0, 0, .086, rx=38)):
            k.lathe(fillet([(.020, -.062), (.056, -.052), (.086, -.022), (.094, .002), (.094, .014), (.0885, .020), (.0805, .020), (.0785, .009), (.0785, -.004)], .003),
                    paint="blackcast", sides=96, cap=False)
            k.lathe(fillet([(.0948, .001), (.0965, .003), (.0965, .012), (.0948, .014)], .0008), paint="polished", sides=96, cap=False)
            for i in range(6):
                t = TAU * i / 6 + .3
                screw(k, .0845 * math.cos(t), .0845 * math.sin(t), .0196, .0028, "z", 55 * i)
            k.box(.0022, .012, .0012, 0, .0725, .0112, "redknob")           # lubber line
            # the little lamp that hoods over the card from the far side
            k.lathe(fillet([(.013, 0), (.014, .010), (.010, .019), (0, .021)], .002), 0, .088, .012, "polished", 32, rx=52)
        for s in (-1, 1):       # the arms it hangs in
            k.tube(lib.spline([(s * .048, 0, .040), (s * .088, 0, .046), (s * .104, 0, .070), (s * .102, 0, .088)], 18), .0055, "polished", 16)
            k.lathe(fillet([(.009, 0), (.009, .008), (0, .010)], .002), s * .100, 0, .088, "nickel", 24, ry=s * 90)
    done("helm_fit", k)
    q = Kit()
    q.disc(.0790, sides=96)
    c = done("compass_card", q, matrix=T(.55, 3.105, SHELF) @ T(0, 0, .086, rx=38) @ T(0, 0, .005))
    face(c, .0790, 7)


def throttle():
    x0, y0 = 1.02, 2.80
    blocks("helm_fit", .013, [(.165, .215, .066, x0, y0, TOP + .033, "blackcast")], 4)
    blocks("helm_fit", .002, [(.138, .186, .004, x0, y0, TOP + .067, "polished")])
    k = Kit()
    for x in (-.035, .035):
        k.box(.010, .150, .002, x0 + x, y0, TOP + .0698, "void")
        for i in range(9):
            k.box(.010 if i % 4 else .015, .0011, .0006, x0 + x + .015, y0 - .064 + i * .016, TOP + .0693, "void")
    for x in (-.060, .060):
        for y in (-.084, .084):
            screw(k, x0 + x, y0 + y, TOP + .069, .0042, "z", x * 700 + y * 300)
    a = math.radians(-8)
    foot, knob_ = np.array([x0 + .035, y0, TOP + .060]), np.array([x0 + .035, y0 + math.sin(a) * .2, TOP + .271])
    lever(k, foot, knob_, "bakelite")
    done("helm_fit", k)
    k = Kit()
    lever(k, np.array([.985, y0, F + .894]), np.array([.985, 2.894, F + 1.105]), "redknob")
    done("helm_lever", k)


def lever(k, foot, top, paint):
    way = (top - foot) / np.linalg.norm(top - foot)
    k.tube([foot, foot + (top - foot) * .5, top - way * .016], [.0062, .0052, .0046], "nickel", 20)
    L = float(np.linalg.norm(top - foot))
    m = Matrix.Translation(foot) @ (Matrix.Rotation(-math.atan2(way[1], way[2]), 4, "X"))
    with k.push(m):
        k.lathe(fillet([(.0085, L - .030), (.0085, L - .020), (.0060, L - .017)], .001), paint="polished", sides=28)
        th = np.linspace(-1.25, math.pi / 2, 16)
        k.lathe([(max(.0215 * math.cos(t), 0), L + .0195 * math.sin(t)) for t in th], paint=paint, sides=48)


# ----------------------------------------------------------------------------------------------- radar, radio
def radar():
    M = T(-.31, 2.862, TOP)
    q = Kit()
    with q.push(M):
        q.box(.336, .300, .318, 0, .052, .166, "hammer", rx=-12)
    done("helm_fit", q, .018, 5)
    k = Kit()
    with k.push(M):
        for sx in (-1, 1):          # feet
            for y in (-.07, .16):
                k.lathe(fillet([(.016, -.001), (.016, .012), (.012, .016)], .002), sx * .13, y, 0, "hood", 24)
        with k.push(T(0, -.104, .184, rx=78)):
            k.lathe(fillet([(.150, -.012), (.150, .006), (.145, .013), (.126, .014), (.121, .006), (.121, -.004)], .003), paint="blackcast", sides=128, cap=False)
            k.lathe(fillet([(.123, .010), (.1275, .030), (.1300, .080), (.1370, .098), (.1385, .106), (.1340, .111), (.1275, .107), (.1215, .080), (.1165, .030), (.1125, .004)], .003),
                    paint="hood", sides=128, cap=False)
            for i in range(3):      # ribs that let the hood fold
                k.ring(.1298 + i * .0007, .0022, 0, 0, .040 + i * .016, "hood", 128, 8)
            for i in range(8):
                t = TAU * (i + .5) / 8
                screw(k, .1405 * math.cos(t), .1405 * math.sin(t), .0132, .0055, "z", 47 * i)
        # its side towards the helm: louvres, three knobs, a riveted plate
        with k.push(T(.1690, .055, .166, rx=-12)):
            for i in range(6):
                k.box(.0036, .076, .0052, .0006, .072, .086 - i * .0135, "void")
                k.box(.0060, .080, .0030, .0020, .072, .0905 - i * .0135, "hammer", ry=28)
            for i in range(3):
                knob(k, (.017, .013, .013)[i], .021, 0, -.085 + i * .050, -.075, ry=90, mark=35 + 70 * i)
            k.box(.0022, .074, .030, .0008, -.055, .078, "polished")
            for j, w in enumerate((.048, .036, .042)):
                k.box(.0006, w, .0022, .0021, -.055 - (.048 - w) * .5, .086 - j * .0085, "void")
            for y in (-.031, .031):
                screw(k, .0016, -.055 + y, .078, .0024, "x", 30)
            # gland, and the cable that goes down through the board
            k.lathe(fillet([(.017, 0), (.017, .006), (.013, .009), (.013, .020), (.010, .026), (.007, .028)], .0015), 0, .100, -.075, "polished", 36, ry=90, cap=False)
        k.tube(lib.spline([(.170, .172, .110), (.215, .178, .104), (.236, .180, .070), (.238, .180, .020), (.238, .180, -.02)], 26), .0068, "hood", 16)
        k.lathe(fillet([(.016, 0), (.016, .005), (.009, .010)], .002), .238, .180, 0, "blackcast", 28)
    done("helm_fit", k)
    q = Kit()
    q.disc(.1145, sides=96)
    face(done("scope", q, matrix=M @ T(0, -.104, .184, rx=78) @ T(0, 0, .006)), .1145, None)


def radio():
    M = T(-.83, 2.905, TOP, rz=14)

    def b(bevel, items, seg=3):
        for sx, sy, sz, x, y, z, p, *kw in items:
            q = Kit()
            with q.push(M):
                q.box(sx, sy, sz, x, y, z, p, **(kw[0] if kw else {}))
            done("helm_desk", q, min(bevel, sx * .3, sy * .3, sz * .3), seg)
    b(.020, [(.560, .300, .322, 0, .020, .174, "ivory")], 5)
    b(.005, [(.500, .014, .262, 0, -.133, .176, "blackcast")])
    b(.0025, [(.512, .008, .006, 0, -.1345, .309, "nickel"), (.512, .008, .006, 0, -.1345, .043, "nickel"),
              (.006, .008, .262, -.253, -.1345, .176, "nickel"), (.006, .008, .262, .253, -.1345, .176, "nickel")])
    b(.0022, [(.196, .010, .0085, .118, -.1435, .128 + i * .0165, "ivory") for i in range(10)], 2)
    b(.004, [(.040, .110, .190, .302, -.015, .200, "blackcast"), (.060, .024, .030, .318, -.060, .275, "blackcast"), (.060, .024, .030, .318, .030, .275, "blackcast")])
    k = Kit()
    with k.push(M):
        k.box(.206, .004, .178, .118, -.1405, .203, "void")
        for sx in (-1, 1):
            for y in (-.09, .13):
                k.lathe(fillet([(.020, -.001), (.020, .013), (.015, .016)], .002), sx * .23, y, 0, "hood", 24)
            for z in (.058, .294):
                screw(k, sx * .238, -.1405, z, .0048, "y", 60 * z * sx * 10)
        k.lathe(fillet([(.098, .000), (.098, .010), (.092, .017), (.086, .018), (.082, .010), (.082, .002)], .002), -.137, -.1400, .216, "nickel", 96, rx=90, cap=False)
        for x, r, m in ((-.205, .020, 60), (-.137, .020, 115), (-.069, .014, 20), (.060, .014, 140), (.118, .014, 80), (.190, .022, 100)):
            knob(k, r, .026, x, -.1400, .083, rx=90, mark=m)
        for i in range(7):          # slots in the lid
            k.box(.30, .0065, .0012, -.04, -.020 + i * .020, .3350, "void")
        # handset: ear and mouth, and the grip between them
        k.tube(lib.spline([(.352, -.015, .300), (.372, -.015, .286), (.384, -.015, .250), (.386, -.015, .200), (.384, -.015, .150), (.372, -.015, .114), (.352, -.015, .100)], 40),
               np.interp(np.linspace(0, 1, 40), [0, .12, .25, .5, .75, .88, 1], [.024, .020, .0135, .0125, .0135, .020, .024]), "bakelite", 28)
        for z in (.300, .100):
            k.lathe(fillet([(.027, 0), (.029, .006), (.026, .016), (.016, .020)], .003), .346, -.015, z, "bakelite", 36, ry=-90)
        a, q = np.linspace(0, 26 * TAU, 520), np.linspace(0, 1, 520)
        pth = lib.spline([(.366, -.026, .082), (.392, -.080, .030), (.390, -.150, .012), (.330, -.186, .012), (.262, -.180, .030), (.238, -.150, .062)], 520)
        k.tube(pth + .0085 * np.stack([np.cos(a), np.sin(a) * .7, np.sin(a)], 1) * np.clip(q * 12, 0, 1)[:, None] * np.clip((1 - q) * 12, 0, 1)[:, None], .0026, "hood", 7)
        k.lathe(fillet([(.012, 0), (.012, .006), (.006, .014)], .001), .238, -.1405, .062, "nickel", 24, rx=90)
        # a leaf stuck on, one corner lifting
        u, v = np.meshgrid(np.linspace(0, 1, 10), np.linspace(0, 1, 10), indexing="ij")
        lift = .012 * np.clip(u + 1 - v - 1.35, 0, 1) ** 1.6
        with k.push(T(.118, -.1500, .306, ry=5)):
            P = np.stack([(u - .5) * .094, -.0010 - lift, (v - .5) * .066], -1)
            k.grid(P, "leaf")
            k.grid(P + [0, .0006, 0], "leaf", flip=True)
            for x in (-.030, .030):
                k.box(.026, .0006, .011, x, -.0022, .033, "ivory", ry=x * 200)
    done("helm_desk", k)
    q = Kit()
    q.disc(.0835, sides=80)
    face(done("dials", q, matrix=M @ T(-.137, -.1426, .216, rx=90)), .0835, 6)
    EMPTY["gauge_6"] = M @ T(-.137, -.1440, .216, rx=90)
    PANES.append((M @ T(-.137, -.1470, .216, rx=90), .0835))
    LAMPS.append((M @ T(.012, -.1400, .083, rx=90), .0085, 0))


# ------------------------------------------------------------------------------------------------- the desk
GAUGES = [(-.055, .050), (.105, .057), (.265, .057), (.745, .057), (.895, .057), (1.215, .050)]
PANES, LAMPS = [], []
FACE = 2.948


def desk():
    blocks("helm_desk", .007, [(2 * WX - .13, .608, .038, 0, 2.930, F + .815, "varnish"), (2 * WX - .114, .308, .031, 0, 3.130, F + .995, "varnish")], 4)
    blocks("helm_desk", .004, [(2 * WX - .14, .032, .147, 0, FACE + .016, F + .9075, "console")])
    # a fiddle along the shelf, so that what is put down stays there: open in front of the binnacle
    k = Kit()
    for x0, x1 in ((-1.44, .400), (.700, 1.44)):
        n = max(2, round((x1 - x0) / .23))
        k.cyl(.0046, x1 - x0, (x0 + x1) / 2, 2.988, SHELF + .034, "polished", 20, "x", c=.002)
        for i in range(n + 1):
            x = x0 + .012 + (x1 - x0 - .024) * i / n
            k.lathe(fillet([(.0115, -.001), (.0115, .0035), (.0055, .0065), (.0042, .016), (.0060, .026), (.0078, .034), (.0060, .0415), (0, .0425)], .0012),
                    x, 2.988, SHELF, "polished", 24)
    for i, (x, r) in enumerate(GAUGES):
        ring = [(r + .0145, 0), (r + .0145, .008), (r + .0085, .0155), (r + .0020, .0165), (r - .0015, .010), (r - .0015, .001)]
        k.lathe(fillet(ring, .0018), x, FACE, F + .908, "polished" if i in (1, 4) else "blackcast", 80, rx=90, cap=False)
        for s in (-1, 1):
            screw(k, x + s * (r + .0195) * .82, FACE, F + .908 + s * (r + .0195) * .66, .0036, "y", 80 * i + 20 * s)
        EMPTY[f"gauge_{i}"] = T(x, FACE - .0045, F + .908, rx=90)
        PANES.append((T(x, FACE - .0085, F + .908, rx=90), r))
        q = Kit()
        q.disc(r, sides=64)
        face(done("dials", q, matrix=T(x, FACE - .0022, F + .908, rx=90)), r, i)
    # telltales and toggles left and right of the gear case
    for i, z in enumerate((.940, .902)):
        k.lathe(fillet([(.0125, 0), (.0125, .004), (.0095, .008), (.0080, .008)], .001), .395, FACE, F + z, "nickel", 32, rx=90, cap=False)
        LAMPS.append((T(.395, FACE - .003, F + z, rx=90), .0085, i))
    for i in range(4):
        x = 1.02 - .052 + i * .034 if i < 0 else .640 + (i % 2) * .030
        z = F + (.940 if i < 2 else .885)
        k.lathe(fillet([(.0085, 0), (.0085, .003), (.0055, .006), (.0055, .010)], .0008), x, FACE, z, "nickel", 24, rx=90)
        with k.push(T(x, FACE - .008, z, rx=90 + (24 if i % 3 else -24))):
            k.lathe([(.0022, 0), (.0034, .017), (.0030, .020), (0, .021)], paint="nickel", sides=16)
    # night glasses, strapped into their chocks
    with k.push(T(1.07, 3.115, SHELF)):
        for s in (-1, 1):
            k.lathe(fillet([(.026, -.090), (.030, -.088), (.030, -.060), (.0255, -.050), (.0255, .010), (.0185, .034), (.0185, .062), (.0215, .066), (.0215, .084), (.017, .086)], .002),
                    s * .036, 0, .040, "hide", 48, rx=90)
            k.lathe(fillet([(.0308, -.072), (.0312, -.064), (.0262, -.056)], .001), s * .036, 0, .040, "blackcast", 48, rx=90, cap=False)
        k.cyl(.010, .060, 0, .030, .044, "blackcast", 28, "y", c=.002)
        k.cyl(.013, .016, 0, -.006, .044, "nickel", 36, "y", c=.002)
    done("helm_desk", k)
    blocks("helm_desk", .004, [(.030, .100, .012, 1.034, 3.115, SHELF + .005, "varnish"), (.030, .100, .012, 1.106, 3.115, SHELF + .005, "varnish"),
                              (.150, .018, .0045, 1.07, 3.135, SHELF + .0705, "hide"),
                              (.0045, .018, .070, .9965, 3.135, SHELF + .035, "hide"), (.0045, .018, .070, 1.1435, 3.135, SHELF + .035, "hide")])
    # a flat tin with a dented lid, and a pencil lying against the fiddle
    blocks("helm_desk", .007, [(.104, .068, .026, .245, 3.095, SHELF + .013, "tin", {"rz": 7}), (.107, .071, .012, .245, 3.095, SHELF + .030, "tin", {"rz": 7})], 4)
    k = Kit()
    with k.push(T(.085, 3.004, SHELF + .0042, ry=90, rz=2)):
        k.lathe([(.0040, -.06), (.0040, .05), (.0010, .064), (0, .066)], paint="tin", sides=6)
    done("helm_desk", k)


# ----------------------------------------------------------------------------------------------- faces and glass
def face(ob, r, cell):
    """Lay a disc on its cell of helm_dials.webp (4 by 2), or over the whole square."""
    p = lib.co(ob)[:, :2] / r * .5 + .5
    if cell is not None:
        p = (p * .97 + .015 + [cell % 4, 1 - cell // 4]) / [4, 2]
    lib.point_uv(ob, p)


def glass():
    k = Kit()
    for m, r in PANES:
        with k.push(m):
            k.lathe([(r, 0), (r * .8, .0016), (r * .45, .0030), (0, .0036)], sides=48, cap=False)
    with k.push(T(.55, 3.105, SHELF) @ T(0, 0, .086, rx=38)):
        k.lathe([(.0800, .013), (.0740, .0230), (.0600, .0330), (.0400, .0400), (.0200, .0430), (0, .0440)], sides=72, cap=False)
    done("panes", k)
    for c in range(2):
        k = Kit()
        for m, r, which in LAMPS:
            if which == c:
                with k.push(m):
                    th = np.linspace(0, math.pi / 2, 7)
                    k.lathe([(max(r * math.cos(t), 0), .004 + r * .7 * math.sin(t)) for t in th], sides=28)
        done(f"lamps_{c}", k)
    k = Kit()       # one needle for all of them, a metre long dial to be made smaller
    k.box(.030, .74, .012, 0, .31, .01, "void", taper=1.0)
    k.v[-1][:, 0] *= np.where(k.v[-1][:, 1] > .5, .35, 1.0)
    k.lathe([(.075, 0), (.075, .02), (.05, .035), (0, .036)], paint="void", sides=28)
    done("needle", k)


# ------------------------------------------------------------------------------------------------- paint
def near(name):
    """Weathering for what is seen from half a metre: small wear, fine grain, no big blotches."""
    g = G(name)
    base = g.attr("base", True)
    rough, metal, wear, kind = [g.attr(a) for a in ("rough", "metal", "wear", "kind")]
    du, dv = g.attr("du"), g.attr("dv")
    x, y, z = g.xyz()

    def is_(k):
        return (kind - k).abs().step(.5, .4)
    n1, n2, n3 = g.noise(5, 5, .6), g.noise(34, 5, .62), g.noise(210, 3, .6)
    ao, edge = g.ao(.05, 10), g.edge(.0035, 6)
    long_, round_ = is_(1), is_(13)
    wood = long_.max(round_)
    # Grain: long fibres, with a slow drift of darker figure through them
    fib = g.vec(x * long_ + du * round_, (y * long_ + dv * round_) * 14, (z * long_) * 14)
    figure = g.noise(5.5, 5, .62, 1.1, v=fib)
    fibre = g.noise(26, 4, .7, .3, v=g.scale(fib, (.55, 1.5, 1.5)))
    pores = g.noise(90, 2, .5, 0, v=g.scale(fib, (.16, 1.1, 1.1))).step(.60, .72)
    c = g.mix(base, (0, 0, 0), (n1 - .4) * .30 + (1 - n2) * .12)
    w = g.mix(g.mix(base, (0, 0, 0), .62), g.mix(base, (.50, .22, .07), .30), figure.step(.30, .70))
    w = g.mix(w, g.mix(base, (0, 0, 0), .78), fibre.step(.50, .74) * .55)
    w = g.mix(w, (.018, .007, .004), pores * .65)
    c = g.mix(c, w, wood)
    # Varnish gone dull and pale where it is handled and knocked
    rub = ((edge * .95 + n2 * .55 + n1 * .55) * (wear * 1.0 + .12)).step(.50, .74) * wood
    c = g.mix(c, g.mix(w, (.36, .22, .12), .42), rub * .8)
    # Paint off the edges, down to dull metal
    chips = ((edge * 1.15 + n2 * .55 + n3 * .22) * wear).step(.60, .68) * (1 - metal) * (1 - wood)
    c = g.mix(c, g.mix((.11, .10, .09), (.30, .28, .25), n2), chips * .9)
    scr = g.noise(8, 2, .5, 0, v=g.vec(x * 9 + z * 5, y * 2 + z * 60, x * 55 - z * 9)).step(.70, .745) * n1.step(.45, .62)
    c = g.mix(c, g.mix(c, (.42, .38, .30), .30), scr * (1 - wood) * .7)
    # Brass: brown in the hollows and in patches, bright where it is touched
    tarn = ((1 - edge) * .28 + n1 * .75 + n2 * .35 + (1 - ao) * .9).step(.62, 1.05) * is_(15)
    c = g.mix(c, g.mix(base, (.050, .030, .014), .80), tarn * .75)
    dirt = ((1 - ao) * 1.35 + (n2 - .5) * .35).clamp()
    c = g.mix(c, (.016, .013, .010), dirt.step(.18, .95) * .85)
    g.bump(g.noise(330, 2, .5) * is_(14), .0011, .55, bevel=.0016)
    g.bump((1 - chips) * .7 + (1 - scr) * .12 + n3 * .10 * (1 - wood), .0005)
    g.bump((1 - pores) * wood * .8 + fibre * wood * .35, .00035)
    g.color = c
    rr = rough + (n2 - .5) * .20 + rub * .30 + chips * .12 + tarn * .30 + dirt.step(.2, 1) * .25 + scr * .12 + pores * wood * .2
    g.rough = g.math("MAXIMUM", rr, .10)
    g.metal = metal.max(chips * .8) * (1 - dirt.step(.5, 1) * .6)
    g.emit = (0, 0, 0)
    g.ao_dist = .12
    g.finish()
    return g


if __name__ == "__main__":
    lib.reset()
    wheel()
    binnacle()
    throttle()
    radar()
    radio()
    desk()
    glass()
    nodes = {}
    for n, obs in PARTS.items():
        nodes[n] = obs[0] if len(obs) == 1 else lib.join(obs, n)
        nodes[n].name = n
    lib.log({n: lib.tris(o) for n, o in nodes.items()}, sum(lib.tris(o) for o in nodes.values()))
    atlas = {"helm_fit": ["helm_wheel", "helm_fit", "helm_lever"], "helm_desk": ["helm_desk"]}
    if "geo" not in lib.args():
        for at, names in atlas.items():
            obs = [nodes[n] for n in names]
            lib.unwrap(obs, 60, .0018)
            g = near(at)
            for o in obs:
                lib.use(o, g.mat)
            im = lib.bake(at, obs, [g], size=2048, margin=6)
            m = lib.pbr(at, im)
            for o in obs:
                lib.use(o, m)
    for n, col in (("dials", (.5, .46, .34)), ("compass_card", (.5, .46, .34)), ("scope", (.01, .05, .03)), ("panes", (.05, .05, .05)),
                   ("lamps_0", (.9, .6, .3)), ("lamps_1", (.8, .05, .03)), ("needle", (.02, .02, .02))):
        lib.use(nodes[n], lib.pbr(n, color=col, rough=.3))
    root = lib.empty("helm_station")
    bpy.context.view_layer.update()
    for o in nodes.values():
        m = o.matrix_world.copy()
        o.parent = root
        o.matrix_world = m
    for n, m in EMPTY.items():
        e = lib.empty(n, (0, 0, 0), root)
        e.matrix_world = m
    lib.export("helm_station")
