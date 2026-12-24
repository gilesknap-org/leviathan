"""Skitter animation. Everything is in metres and degrees, model facing +Y."""
import math
from pathlib import Path
import numpy as np
from lib import build
from lib.rig import R, V, Key, Skin, wob, twitch, unit, axis_angle
from lib.clip import Clips, stance
import skitter_rig as K
import bpy

Z = V(0, 0, 1)
TRIPOD = {"1_r": 0, "2_l": 0, "3_r": 0, "1_l": .5, "2_r": .5, "3_l": .5}
SIDE = {k: (1 if k.endswith("r") else -1) for k in K.HIPS}
OUT = Path(__file__).resolve().parents[2] / "game/models/creatures"


def body(p, x=0, y=0, z=0, pitch=0, roll=0, yaw=0):
    p.loc["body"] = V(x, y, z)
    p.rot["body"] = R(pitch, roll, yaw)


def head(p, pitch=0, yaw=0, roll=0, jaw=0, feel=0):
    p.rot["head"] = R(pitch, roll, yaw)
    p.rot["jaw_r"] = R(-jaw * .12, 0, -jaw)
    p.rot["jaw_l"] = R(-jaw * .12, 0, jaw)
    p.rot["feeler"] = R(feel, 0, 0)


def tailpart(p, pitch=0, yaw=0, tip=0, puff=0):
    p.rot["abdomen"] = R(pitch, 0, yaw)
    p.rot["abdomen_tip"] = R(pitch * .4 + tip, 0, yaw * .6)
    p.scale["sac"] = (1 + puff * .7, 1 + puff, 1 + puff * .7)


def arm(p, side, lift=0, out=0, curl=0, elbow=0):
    """lift raises the whole arm, out spreads it, curl folds the scythe in (negative strikes out)."""
    k, s = ("r", 1) if side > 0 else ("l", -1)
    p.rot["arm_upper_" + k] = R(lift, 0, -s * out)
    p.rot["arm_fore_" + k] = R(elbow, 0, -s * out * .3)
    p.rot["arm_scythe_" + k] = R(-curl, 0, 0)


CORE = {}


def legs(p, feet, curl=0.0, contact=0.0, floor=True, flop=None, sink=0.0):
    """Solve all legs for world-space foot positions. feet: dict, or a function called once the body is final.

    The trunk is first lifted out of the floor; contact 0..1 also lowers it on to the floor."""
    p.fk()
    if floor:
        low = CORE["skin"].low(p, CORE["trunk" if contact else "mask"]) + sink * contact
        p.loc["body"] = p.loc["body"] + [0, 0, max(-low, 0) - max(low, 0) * contact]
        p.fk()
    up = up0 = p.D["body"] @ Z
    for k, F in (feet() if callable(feet) else feet).items():
        H = p.point("body", K.HIPS[k])
        J, u = K.solve_leg(H, V(F), up0, curl=curl[k] if isinstance(curl, dict) else curl, flop=flop[k] if flop else 0.0)
        up = up0 if not flop else axis_angle(u, flop[k]) @ up0
        for s, a, b, d in zip(K.SEGS, J[:-1], J[1:], K.dorsals(J, u, up)):
            p.aim(s + k, b - a, d)


def in_body(p, k, off=(0, 0, 0)):
    """Foot position carried by the body instead of the floor; off.x is outward."""
    o = V(off) * [SIDE[k], 1, 1]
    return p.point("body", K.FEET[k] + o)


def mix(a, b, t):
    return a * (1 - t) + b * t


def gait(t, T, duty, stride, lift, spread=1.0, ripple=0.0, fwd=0.0):
    f = {}
    for k in K.HIPS:
        i = int(k[0]) - 1
        y, z = stance(t / T + TRIPOD[k] + ripple * i, duty, stride, lift)
        f[k] = K.FEET[k] * [spread, 1, 1] + [0, y + fwd, z]
    return f


SOFT = [(["abdomen", "abdomen_tip"], dict(freq=3.6, damp=.30, limit=16)), (["feeler"], dict(freq=5, damp=.2, limit=40))]


def run():
    build.load("skitter")
    rig = K.make()
    old = bpy.data.objects["Skitter"]
    mesh_ob = bpy.data.objects["skitter"]
    bpy.data.objects.remove(old)
    rig.build()
    mesh_ob.modifiers.clear()
    build.attach({"skitter": mesh_ob}, rig.ob)
    c = Clips(rig, Skin(rig, [mesh_ob]))
    CORE["skin"] = c.skin
    CORE["mask"] = c.skin.subset([b for b in rig.order if not b.startswith(K.SEGS)])
    CORE["trunk"] = c.skin.subset([b for b in rig.order if not b.startswith(K.SEGS + ("arm",))])

    # idle: low, breathing, never quite still ---------------------------------
    L = 4.0

    def idle(t, p):
        br = wob(t, L, 3)
        tw = twitch(t, L, 3, 4)
        shift = Key((0, 0), (1.2, 1), (2.6, -.8), (L, 0))(t)
        body(p, x=shift * .026, y=-.014 * wob(t, L, 1, .2), z=-.034 + .015 * br, pitch=-2 + 1.5 * wob(t, L, 1), roll=shift * 2.4 + tw * .8, yaw=shift * 2.5)
        head(p, pitch=4 + 3 * br + 6 * twitch(t, L, 8, 3), yaw=Key((0, 0), (.7, 15, "out"), (1.5, 13), (1.75, -17, "out"), (2.9, -13), (3.2, 5, "out"), (L, 0))(t),
             roll=7 * twitch(t, L, 21, 3), jaw=7 + 5 * br + 15 * max(0, twitch(t, L, 5, 5, .07)), feel=14 * wob(t, L, 5))
        tailpart(p, pitch=2 * br + 2, yaw=3 * wob(t, L, 1, .4), tip=-2 * br, puff=.055 * wob(t, L, 3, -.12))
        for s in (1, -1):
            arm(p, s, lift=4 * wob(t, L, 3, .1 * s) + 8 * twitch(t, L, 30 + s, 2), out=3 * wob(t, L, 1, .2 * s), curl=8 * wob(t, L, 3, .25 + .1 * s) + 14 * twitch(t, L, 40 + s, 2))
        f = {k: v.copy() for k, v in K.FEET.items()}
        for k, t0, d in (("1_l", .9, (-.05, .05)), ("3_r", 1.9, (.04, -.04)), ("2_r", 3.0, (.03, .05))):
            a = Key((t0, 0), (t0 + .16, 1), (t0 + .5, 1), (t0 + .72, 0))(t)
            h = max(math.sin(math.pi * np.clip((t - t0) / .16, 0, 1)), math.sin(math.pi * np.clip((t - t0 - .5) / .22, 0, 1)))
            f[k] += V(d[0] * a, d[1] * a, .06 * h)
        legs(p, f)
    c.add("idle", L, idle, True, SOFT)

    # walk: stalking tripod, body slung low -----------------------------------
    T, sp, du = 14 / 30, 1.2, .60
    L2 = 2 * T

    def walk(t, p):
        ph = t / T
        s = math.sin(2 * math.pi * ph)
        body(p, x=.012 * s, z=-.035 + .010 * math.cos(4 * math.pi * ph), pitch=-2 + 1.6 * math.sin(4 * math.pi * ph), roll=3.0 * s, yaw=3.5 * math.cos(2 * math.pi * ph))
        head(p, pitch=5 - 2 * math.sin(4 * math.pi * ph), yaw=-3.5 * math.cos(2 * math.pi * ph) + 6 * wob(t, L2, 1), jaw=10 + 8 * wob(t, L2, 1, .3), feel=12 * s)
        tailpart(p, pitch=2.5 * math.sin(4 * math.pi * ph - .8), yaw=-6 * math.cos(2 * math.pi * ph - .6), puff=.03 * math.sin(4 * math.pi * ph))
        for q in (1, -1):
            arm(p, q, lift=5 + 5 * math.sin(2 * math.pi * ph + q), out=4 * math.cos(2 * math.pi * ph) * q, curl=6 * math.sin(2 * math.pi * ph + q * 1.4))
        legs(p, gait(t, T, du, sp * du * T, .075, ripple=.06))
    c.add("walk", L2, walk, True, SOFT, speed=sp)

    # run: scuttle; the whole animal bounds between tripods -------------------
    T3, sp3, du3 = 8 / 30, 4.2, .33
    L3 = 3 * T3

    def running(t, p):
        ph = t / T3
        s, c2 = math.sin(2 * math.pi * ph), math.cos(4 * math.pi * ph)
        body(p, x=.02 * s, y=.02, z=-.01 + .026 * math.cos(4 * math.pi * (ph - .30)), pitch=-6 + 4.5 * math.sin(4 * math.pi * (ph - .22)), roll=6 * s,
             yaw=6 * math.cos(2 * math.pi * ph) + 3 * wob(t, L3, 1))
        head(p, pitch=10 - 4 * c2, yaw=-6 * math.cos(2 * math.pi * ph), roll=-4 * s, jaw=26 + 9 * wob(t, L3, 1) + 5 * c2, feel=-25 + 15 * s)
        tailpart(p, pitch=7 * math.sin(4 * math.pi * ph - .6) + 5, yaw=-9 * math.cos(2 * math.pi * ph - .7), puff=.06 * c2)
        for q in (1, -1):
            arm(p, q, lift=16 + 7 * math.sin(4 * math.pi * ph + q * .5), out=-3 + 5 * s * q, curl=-10 + 9 * math.sin(4 * math.pi * ph + 1), elbow=8)
        legs(p, gait(t, T3, du3, sp3 * du3 * T3, .115, spread=1.03, ripple=.05, fwd=.02))
    c.add("run", L3, running, True, SOFT, speed=sp3)

    # alert: freeze, rear, scream, sink into a hunting crouch -----------------
    L = 1.5

    def alert(t, p):
        r = Key((0, 0), (.10, -.45, "out"), (.22, -.45), (.46, 1.08, "out"), (.60, 1), (1.02, .92), (1.36, -.12), (L, 0))(t)
        scream = Key((.30, 0), (.46, 1, "out"), (1.0, .9), (1.2, 0))(t)
        sh = scream * math.sin(t * 95)
        body(p, y=-.05 * r + .05 * min(r, 0), z=-.03 + .085 * r, pitch=-2 + 27 * r + sh * .8, roll=sh * 1.6)
        head(p, pitch=4 - 9 * r + 10 * scream, yaw=Key((0, 0), (.08, 12, "out"), (.3, 0), (L, 0))(t) + sh * 2, jaw=7 + Key((.12, 0), (.24, -5), (.42, 54, "o"), (1.0, 48), (1.18, 4, "in"), (L, 0))(t) + sh * 3,
             feel=-30 * scream)
        tailpart(p, pitch=2 - 14 * r, tip=-6 * r, puff=.12 * scream + sh * .015)
        for q in (1, -1):
            d = Key((0, 0), (.14, -.15, "out"), (.26, -.15), (.50 + .03 * q, 1.1, "out"), (.62, 1), (1.02, 1), (1.36, 0))(t)
            arm(p, q, lift=44 * d + sh * 2, out=34 * d, curl=-28 * d + 10 * scream * math.sin(t * 40 + q), elbow=10 * d)
        f = {}
        for k in K.HIPS:
            i = int(k[0])
            g = Key((0, 0), (.25, 0), (.42, 1), (1.05, 1), (1.3, 0), (L, 0))(t)
            hop = .05 * (math.sin(math.pi * np.clip((t - .25) / .17, 0, 1)) + math.sin(math.pi * np.clip((t - 1.05) / .25, 0, 1))) * (i != 3)
            f[k] = K.FEET[k] + V(SIDE[k] * .04 * g * (i == 1), (-.06 if i == 1 else 0) * g, hop)
        legs(p, f)
    c.add("alert", L, alert, False, SOFT)

    # attack_a: coil back, spring over the front feet, scissor shut ------------
    L = .87

    def bite(t, p):
        a = Key((0, 0), (.26, -1, "out"), (.31, -1), (.40, 1.0, "in"), (.52, .82, "out"), (.87, 0))(t)
        back, fwd = max(-a, 0), max(a, 0)
        shake = Key((.40, 0), (.44, 1), (.66, 0))(t) * math.sin((t - .40) * 48)
        body(p, y=-.13 * back + .30 * fwd, z=-.03 - .055 * back + .05 * fwd, pitch=-2 + 13 * back - 7 * fwd, roll=5 * shake, yaw=7 * shake)
        head(p, pitch=4 + 12 * back + 3 * fwd, yaw=12 * shake, roll=9 * shake,
             jaw=7 + Key((0, 0), (.24, 46, "out"), (.36, 56), (.405, -9, "in"), (.55, -7), (.70, 14), (.87, 0))(t))
        tailpart(p, pitch=2 - 10 * back + 13 * fwd, puff=.05 * fwd)
        for q in (1, -1):
            d = Key((0, 0), (.25, 1, "out"), (.32, 1), (.41 + .012 * q, -1, "in"), (.56, -.8), (.87, 0))(t)
            u, dn = max(d, 0), max(-d, 0)
            arm(p, q, lift=36 * u - 10 * dn, out=22 * u - 16 * dn, curl=-22 * u + 26 * dn, elbow=8 * u - 12 * dn)
        f = {}
        for k in K.HIPS:
            i = int(k[0])
            g = Key((0, 0), (.30, 0), (.40, 1, "out"), (.60, 1), (.80, 0))(t)
            hop = .06 * math.sin(math.pi * np.clip((t - .30) / .10, 0, 1)) + .05 * math.sin(math.pi * np.clip((t - .60) / .20, 0, 1))
            reach = {1: .19, 2: .11, 3: .0}[i]
            f[k] = K.FEET[k] + V(0, reach * g, hop * (i < 3))
        legs(p, f)
    c.add("attack_a", L, bite, False, SOFT, contact=.40, reach=.95)

    # leap: long flat crouch with a shiver, then all legs fire -----------------
    L = 1.4

    def leap(t, p):
        cr = Key((0, 0), (.24, .85, "out"), (.45, 1), (.53, 0, "in"))(t)
        air = Key((.46, 0), (.56, 1, "out"), (.90, 1), (.99, 0, "in"))(t)
        land = Key((.92, 0), (1.03, 1, "out"), (1.38, 0))(t)
        shiver = Key((.18, 0), (.34, 1), (.45, 1), (.48, 0))(t) * math.sin(t * 88)
        body(p, x=.004 * shiver, y=-.10 * cr + .02 * air + .02 * land, z=-.03 - .070 * cr + .10 * air - .062 * land,
             pitch=-2 + 7 * cr + Key((.46, 0), (.56, 25, "out"), (.78, 4), (.94, -14), (1.05, -5), (1.4, 0))(t), roll=1.5 * shiver)
        head(p, pitch=4 + 10 * cr + 8 * air - 6 * land, yaw=2 * shiver, jaw=7 + 16 * cr + 52 * air - 5 * land, feel=-30 * air + 10 * shiver)
        tailpart(p, pitch=2 + 17 * cr - 16 * air + 14 * land, tip=8 * cr - 8 * air, puff=.06 * cr + .05 * shiver + .10 * land)
        for q in (1, -1):
            arm(p, q, lift=22 * cr + Key((.45, 0), (.56, 12, "out"), (.72, -22, "in"), (.90, -26), (1.1, 0), (1.4, 0))(t), out=16 * cr + 6 * air,
                curl=12 * cr - 36 * air + 16 * land, elbow=-6 * cr - 10 * air)
        legs_ = {}
        p.fk()
        for k in K.HIPS:
            i = int(k[0])
            g = K.FEET[k] * [1 + .10 * cr + .10 * land, 1, 1]
            stretch = Key((.45, 0), (.56, 1, "out"), (.72, .75), (.92, 0), (1.4, 0))(t)
            o = {1: V(-.02, .10 + .02 * stretch, .13), 2: V(.0, -.05 - .16 * stretch, .10), 3: V(-.14, -.10 - .16 * stretch, .10)}[i]
            legs_[k] = mix(g, in_body(p, k, o), air)
        legs(p, legs_)
    c.add("leap", L, leap, False, SOFT, contact=.72, crouch_end=.45, takeoff=.50, land=.96)

    # hit: jolted sideways, claws skating --------------------------------------
    L = .43

    def hit(t, p):
        a = Key((0, 0), (.07, 1, "out"), (.18, .55), (.30, -.14), (.43, 0))(t)
        body(p, x=.07 * a, y=-.13 * a, z=-.03 - .05 * a, pitch=-2 + 17 * a, roll=17 * a, yaw=-15 * a)
        head(p, pitch=4 + 14 * a, yaw=24 * a, roll=-10 * a, jaw=7 + 30 * abs(a), feel=20 * a)
        tailpart(p, pitch=2 - 12 * a, yaw=14 * a, puff=.10 * a)
        for q in (1, -1):
            arm(p, q, lift=24 * a, out=26 * a * (1.2 if q > 0 else .6), curl=24 * a)
        f = {}
        for k in K.HIPS:
            h = max(0, Key((0, 0), (.08, 1, "out"), (.20 + .03 * int(k[0]), 0))(t))
            f[k] = K.FEET[k] + V(.03 * a, -.045 * a, .055 * h * (1 if SIDE[k] < 0 else .25))
        legs(p, f)
    c.add("hit", L, hit, False, SOFT)

    # stagger: one flank buckles, legs scrabble for grip -----------------------
    L = 1.2

    def stagger(t, p):
        a = Key((0, 0), (.13, 1, "out"), (.40, .92), (.55, .75), (.78, .5), (1.0, -.10), (L, 0))(t)
        s = Key((.13, 0), (.22, 1), (.62, 1), (.85, 0))(t)
        w = s * math.sin(t * 27)
        body(p, x=.10 * a + .012 * w, y=-.15 * a, z=-.03 - .125 * a + .012 * s * math.sin(t * 34), pitch=-2 + 9 * a + 3 * w, roll=25 * a + 4 * w, yaw=-20 * a + 3 * w)
        head(p, pitch=4 + 18 * a, yaw=22 * a - 12 * w, roll=-16 * a, jaw=7 + 34 * a + 9 * w, feel=30 * w)
        tailpart(p, pitch=2 - 8 * a, yaw=12 * a + 5 * w, puff=.12 * a)
        for q in (1, -1):
            arm(p, q, lift=30 * a + 14 * s * math.sin(t * 25 + q * 1.4), out=30 * a, curl=20 * a + 18 * s * math.sin(t * 25 + q))
        f = {}
        for k in K.HIPS:
            i = int(k[0])
            ph = t * 4.6 + i * .37 + (.5 if SIDE[k] > 0 else 0)
            sw, up_ = math.cos(2 * math.pi * ph), max(0, math.sin(2 * math.pi * ph))
            good = 1.0 if SIDE[k] < 0 else .75
            f[k] = K.FEET[k] + V(.09 * a + SIDE[k] * .05 * a, -.09 * a + .075 * sw * s, .10 * up_ * s * good)
        legs(p, f)
    c.add("stagger", L, stagger, False, SOFT)

    # Dead-spider fist: feet meet over the belly.
    def fist(p, k, a, j=0.0):
        i = int(k[0])
        to = V(SIDE[k] * (.045 + .012 * i), {1: .15, 2: .02, 3: -.12}[i], -.005 - .02 * (i == 2))
        return p.point("body", K.FEET[k] * (1 - a) + to * a + V(0, 0, -.13 * math.sin(math.pi * min(a, 1)) + j))

    # death_a: thrown over on its back, legs clench, last kicks ---------------
    L = 1.8

    def death_a(t, p):
        roll = Key((0, 0), (.10, -14, "out"), (.46, 150, "in"), (.60, 212, "out"), (.80, 186), (1.0, 202), (L, 201))(t)
        jump = math.sin(math.pi * np.clip((t - .08) / .42, 0, 1))
        spasm = Key((.7, 0), (.8, 1), (1.5, 0))(t)
        k1 = spasm * twitch(t, L, 12, 6, .08)
        body(p, x=Key((0, 0), (.5, .26, "l"), (.8, .30), (L, .30))(t), y=Key((0, 0), (.5, -.14, "out"), (L, -.14))(t), z=.22 * jump, pitch=12 * jump + 5 * k1, roll=roll + 5 * k1, yaw=Key((0, 0), (.6, 24), (L, 27))(t))
        lim = Key((.5, 0), (1.1, 1), (L, 1))(t)
        head(p, pitch=10 * jump + 12 * lim, yaw=14 * k1 + 9 * lim, jaw=7 + Key((0, 0), (.12, 48, "out"), (.7, 50), (1.4, 24), (L, 20))(t) + 14 * k1, feel=30 * k1)
        tailpart(p, pitch=2 - 9 * lim, yaw=6 * lim, puff=.10 * jump - .10 * lim)
        for q in (1, -1):
            w = Key((0, 0), (.15, 1, "out"), (.6, .7), (1.3 + .1 * q, -.3), (L, -.35))(t)
            arm(p, q, lift=38 * w + 20 * k1 - 34 * lim, out=30 * w, curl=-26 * w + 40 * lim, elbow=-18 * lim)
        cu = {}
        for k in K.HIPS:
            i = int(k[0])
            free = Key((.06, 0), (.18, 1))(t)
            d = .035 * i + (.05 if SIDE[k] > 0 else 0)
            cl = Key((.12, 0), (.30, -.12, "out"), (.58, -.05), (.92 + d, 1.0, "s"), (1.06 + d, .66), (1.36 + d, .97), (L, .94))(t)
            fl = (Key((.12, 0), (.25, 1), (.8, 1), (1.05, 0))(t)) * .07 * math.sin(t * 24 + i * 2.1 + SIDE[k]) + .10 * k1 * math.sin(i * 5 + SIDE[k])
            cu[k] = (cl, fl, free)
        legs(p, lambda: {k: np.maximum(mix(K.FEET[k], fist(p, k, a, j), fr), [-9, -9, .02 if t > .12 else -9]) for k, (a, j, fr) in cu.items()}, Key((.18, 0), (.42, 1), (L, 1))(t),
             contact=Key((.40, 0), (.56, 1), (L, 1))(t), sink=.055)
    c.add("death_a", L, death_a, False, SOFT)

    # death_b: legs go out from under it, sac empties -------------------------
    L = 1.6

    def death_b(t, p):
        a = Key((0, 0), (.12, -.20, "out"), (.42, 1.0, "in"), (.54, .90, "out"), (.68, 1.0), (L, 1))(t)
        lim = Key((.4, 0), (1.3, 1), (L, 1))(t)
        k1 = Key((.45, 0), (.55, 1), (1.3, 0))(t) * twitch(t, L, 33, 6, .08)
        body(p, y=.10 * max(a, 0), z=-.03 - .115 * a, pitch=-2 - 7 * a + 9 * lim + 3 * k1, roll=-7 * lim + 4 * k1, yaw=-9 * a)
        head(p, pitch=4 - Key((0, 0), (.12, -16, "out"), (.48, 20, "in"), (.60, 9, "out"), (.75, 15), (L, 13))(t) + 8 * k1, yaw=-14 * lim + 10 * k1, roll=-12 * lim, jaw=7 + 34 * max(a, 0) - 18 * lim + 8 * k1, feel=-20)
        tailpart(p, pitch=2 + 6 * a - 9 * lim, puff=.08 * max(a, 0) - .22 * lim)
        for q in (1, -1):
            w = Key((0, 0), (.14, 1, "out"), (.50, -.8, "in"), (.62, -.6), (.8, -.75), (L, -.8))(t)
            arm(p, q, lift=30 * max(w, 0) + 10 * k1 + 14 * lim, out=22 * abs(w) + 8 * q, curl=-26 * max(w, 0) - 34 * lim, elbow=8 * w - 6 * lim)
        f = {}
        for k in K.HIPS:
            i = int(k[0])
            d = .03 * i + (.04 if SIDE[k] > 0 else 0)
            sl = Key((.06 + d, 0), (.40 + d, 1, "in"), (L, 1))(t)
            cu = Key((.75 + d, 0), (1.35 + d, 1), (L, 1))(t)
            hop = .10 * abs(k1) * (1 if (i + SIDE[k]) % 3 == 0 else .3)
            fwd = {1: .10, 2: .04, 3: -.10}[i]
            f[k] = K.FEET[k] * [1 + .20 * sl - .26 * cu, 1, 1] + V(0, fwd * sl - fwd * 1.2 * cu, hop + .02 * cu * math.sin(math.pi * cu))
        fall = {k: Key((.30, 0), (.62 + .04 * i, 1.12, "in"), (.76 + .04 * i, .92, "out"), (.95, 1), (L, 1))(t) * v
                for i, (k, v) in enumerate({"1_r": 48, "1_l": -62, "2_r": -58, "2_l": 40, "3_r": -72, "3_l": 66}.items())}
        legs(p, f, contact=Key((.34, 0), (.46, 1), (L, 1))(t), flop=fall)
    c.add("death_b", L, death_b, False, SOFT)

    # spawn: hooks over the rim, hauls itself out, shakes off the slime -------
    L = 1.9

    def spawn(t, p):
        up = Key((0, -1), (.30, -.86), (.62, -.52), (.72, -.56), (1.02, .06, "out"), (1.16, 0), (L, 0))(t)
        shake = Key((1.14, 0), (1.24, 1), (1.45, 1), (1.62, 0))(t)
        sh = shake * math.sin(t * 58)
        body(p, y=Key((0, -.02), (.7, .0), (1.05, .05), (L, 0))(t), z=-.03 + .58 * min(up, 0) + .5 * max(up, 0),
             pitch=-2 + Key((0, 62), (.62, 52), (.95, 24), (1.10, -6), (1.25, 0), (L, 0))(t), roll=Key((0, 0), (.35, 12), (.62, -12), (.95, 5), (1.1, 0), (L, 0))(t) + 8 * sh, yaw=5 * sh)
        head(p, pitch=4 + Key((0, -20), (.7, -8), (1.0, 14), (1.2, 0), (L, 0))(t), yaw=13 * sh + Key((0, 0), (.4, -16), (.7, 18), (1, 0), (L, 0))(t), roll=8 * sh,
             jaw=7 + Key((0, 0), (.55, 6), (.75, 42, "out"), (1.0, 34), (1.15, 4), (L, 0))(t) + 6 * abs(sh), feel=22 * sh)
        tailpart(p, pitch=2 + Key((0, 0), (.8, 16), (1.05, -10), (1.3, 0), (L, 0))(t), yaw=-10 * sh, puff=.09 * sh)
        for q in (1, -1):
            t0 = .10 if q > 0 else .34
            d = Key((0, 1), (t0, 1), (t0 + .16, 1.25, "out"), (t0 + .28, -.2, "in"), (1.0, -.15), (1.2, .3), (L, 0))(t)
            arm(p, q, lift=30 * d + 6 * sh, out=8 * d, curl=-22 * d + 10 * shake * math.sin(t * 50 + q))
        f = {}
        p.fk()
        order = {"1_r": .18, "1_l": .40, "2_r": .60, "2_l": .72, "3_l": .86, "3_r": .94}
        for k in K.HIPS:
            i = int(k[0])
            under = p.point("body", K.FEET[k] * [.42, .55, 1] + V(0, .05 * (2 - i), -.05))
            t0 = order[k]
            g = Key((t0, 0), (t0 + .20, 1, "out"), (L, 1))(t)
            rim = K.FEET[k] * [.62, .62, 1]
            step = Key((1.02 + .05 * i, 0), (1.18 + .05 * i, 1))(t)
            tgt = mix(rim, K.FEET[k], step) + V(0, 0, .16 * math.sin(math.pi * np.clip((t - t0) / .20, 0, 1)) + .05 * math.sin(math.pi * step))
            f[k] = mix(under, tgt, g)
        legs(p, f, floor=False)
    c.add("spawn", L, spawn, False, SOFT, emerge=1.02)

    # cling: flattened against a surface (z = 0 is the wall), head peeled back --
    L = 3.0

    def cling(t, p):
        br = wob(t, L, 2)
        body(p, x=.012 * wob(t, L, 1), z=-.115 + .008 * br, pitch=3 + 1.5 * wob(t, L, 1, .3), roll=3 * wob(t, L, 1), yaw=4 * wob(t, L, 1, .2))
        head(p, pitch=20 + 4 * br + 7 * twitch(t, L, 4, 3), yaw=Key((0, -8), (.5, 22, "out"), (1.3, 20), (1.55, -22, "out"), (2.4, -18), (L, -8))(t), roll=9 * twitch(t, L, 9, 3),
             jaw=8 + 6 * br + 14 * max(0, twitch(t, L, 15, 4, .07)), feel=16 * wob(t, L, 4))
        tailpart(p, pitch=-3 + 2.5 * br, yaw=4 * wob(t, L, 1, .5), puff=.06 * wob(t, L, 2, -.1))
        for q in (1, -1):
            arm(p, q, lift=-16 + 4 * br, out=22 + 4 * wob(t, L, 1, .3 * q), curl=-14 + 8 * twitch(t, L, 50 + q, 2))
        f = {}
        for k in K.HIPS:
            i = int(k[0])
            t0 = {"1_r": .6, "2_l": 1.5, "3_r": 2.3}.get(k)
            h = math.sin(math.pi * np.clip((t - t0) / .2, 0, 1)) if t0 else 0
            f[k] = K.FEET[k] * [1.12, 1.12, 1] + V(0, 0, .045 * h)
        legs(p, f)
    c.add("cling", L, cling, True, SOFT)

    OUT.mkdir(parents=True, exist_ok=True)
    c.write(OUT / "skitter.json", height=.55, radius=.45, weak_bones=["sac"], head_bone="head",
            notes="cling is authored with the wall as the floor plane: turn the model so its +Y points out of the wall")
    build.save("skitter_anim")
    build.export(OUT / "skitter.glb")
