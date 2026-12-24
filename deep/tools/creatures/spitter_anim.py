"""Spitter animation: a heavy thing on its knuckles, with a full bag on its back."""
import math
from pathlib import Path
import numpy as np
import bpy
from lib import build
from lib.rig import R, V, Key, Skin, FPS, wob, twitch
from lib.clip import Clips, stance
import spitter_rig as K
from spitter_model import M

OUT = Path(__file__).resolve().parents[2] / "game/models/creatures"
CTX = {}


def trunk(p, x=0, y=0, z=0, body=(0, 0, 0), pelvis=(0, 0, 0), chest=(0, 0, 0), neck=(0, 0, 0), head=(0, 0, 0), jaw=8, noz=0, throat=0.0, sac=0.0, sq=0.0, shr=(0, 0), lean=(0, 0)):
    """throat and sac are swellings (0 = rest). sq > 0 squashes the sac flat. lean tips the sac (pitch, roll)."""
    p.loc["body"] = V(x, y, z)
    for b, v in (("body", body), ("pelvis", pelvis), ("chest", chest), ("neck", neck), ("head", head)):
        p.rot[b] = R(*v)
    p.rot["jaw_r"], p.rot["jaw_l"] = R(-jaw * .10, 0, -jaw), R(-jaw * .10, 0, jaw)
    p.loc["nozzle"] = V(0, noz, 0)
    p.scale["throat"] = (1 + throat, 1 + throat * .75, 1 + throat * .85)
    p.scale["sac"] = ((1 + sac) * (1 + sq * .55), (1 + sac) * (1 - sq), (1 + sac) * (1 + sq * .55))
    p.rot["sac"] = R(lean[0], lean[1], 0)
    p.rot["shoulder_r"], p.rot["shoulder_l"] = R(0, -shr[0], 0), R(0, shr[1], 0)


def limbs(p, front=None, hind=None, contact=0.0, floor=True):
    """front/hind: {side: kwargs}. The trunk is kept out of the floor first."""
    p.fk()
    if floor:
        low = CTX["skin"].low(p, CTX["trunk"])
        p.loc["body"] = p.loc["body"] + [0, 0, max(-low, 0) - max(low, 0) * contact]
        p.fk()
    for s in (1, -1):
        K.arm(p, s, **(front or {}).get(s, {}))
        K.leg(p, s, **(hind or {}).get(s, {}))


def bag(poses, loop, freq=2.3, damp=.17, gain=.0032):
    """The sac is a water bag: it squashes and sways with the acceleration of the back."""
    n = len(poses)
    cyc = n - 1 if loop else n
    h = np.array([p.H["sac"] for p in poses])
    dt = 1 / FPS
    acc = np.zeros_like(h)
    for i in range(n):
        a, b = ((i - 1) % cyc, (i + 1) % cyc) if loop else (max(i - 1, 0), min(i + 1, n - 1))
        acc[i] = (h[a] - 2 * h[i % cyc if loop else i] + h[b]) / dt ** 2 if loop or 0 < i < n - 1 else 0
    acc = np.clip(acc, -30, 30)
    w = 2 * math.pi * freq
    x, v = np.zeros(3), np.zeros(3)
    out = [None] * n
    for _ in range(4 if loop else 1):
        for i in range(cyc):
            out[i] = x.copy()
            for _s in range(4):
                v += (-w * w * x - 2 * damp * w * v - acc[i] * w * w * gain) * dt / 4
                x += v * dt / 4
    if loop:
        out[-1] = out[0]
    for p, q in zip(poses, out):
        s = np.asarray(p.scale["sac"], float)
        k = float(np.clip(-q[2] * 2.2, -.16, .20))
        p.scale["sac"] = tuple(s * [1 + k * .5, 1 - k, 1 + k * .5])
        p.rot["sac"] = R(float(np.clip(-q[1] * 190, -16, 16)), float(np.clip(q[0] * 190, -16, 16)), 0) @ p.rot["sac"]
        p.fk()


class C(Clips):
    def add(self, name, length, fn, loop=False, **kw):
        import lib.clip as L
        inner = L.spring
        done = []

        def both(poses, chain, lp, **k):
            if not done:
                bag(poses, lp)
                done.append(1)
            if chain:
                inner(poses, chain, lp, **k)
        L.spring = both
        try:
            super().add(name, length, fn, loop, springs=[([], {}), (["jaw_r"], dict(freq=4, damp=.22, limit=9)), (["jaw_l"], dict(freq=3.7, damp=.22, limit=9))], **kw)
        finally:
            L.spring = inner


def run():
    build.load("spitter")
    rig = K.make()
    objs = {n: bpy.data.objects[n] for n in ("body", "sac")}
    bpy.data.objects.remove(bpy.data.objects["Spitter"])
    rig.build()
    for o in objs.values():
        o.modifiers.clear()
    build.attach(objs, rig.ob)
    c = C(rig, Skin(rig, list(objs.values())))
    CTX["skin"] = c.skin
    CTX["trunk"] = c.skin.subset([b for b in rig.order if not b.startswith(("upperarm", "forearm", "fist", "thigh", "shin", "foot", "root"))])
    CTX["belly"] = c.skin.subset(["body", "pelvis", "chest", "sac", "shoulder_r", "shoulder_l"])
    pi = math.pi
    env = lambda t, a, b: math.sin(pi * np.clip((t - a) / (b - a), 0, 1))

    # idle ---------------------------------------------------------------------
    L = 4.4

    def idle(t, p):
        br = wob(t, L, 2)
        sw = Key((0, 0), (1.4, 1), (3.1, -1), (L, 0))(t)
        gulp = Key((0, 0), (2.3, 0), (2.5, 1), (2.8, 0), (L, 0))(t)
        tw = twitch(t, L, 4, 4)
        trunk(p, x=.030 * sw, y=.010 * wob(t, L, 1, .2), z=-.030 + .014 * br, body=(1.2 * br, 2.2 * sw, 1.5 * sw), pelvis=(-1.5 * br, -2 * sw, -2 * sw), chest=(2 * br, 1.5 * sw, 2 * sw),
              neck=(-2 * br - 5 + 3 * gulp, 0, 5 * sw), head=(3 * br + 4 - 9 * gulp + 4 * tw, 7 * wob(t, L, 1, .3) + 6 * tw, 9 * sw + 6 * tw), jaw=9 + 5 * br + 15 * max(tw, 0) + 9 * gulp, noz=.02 * gulp - .02,
              throat=.10 + .08 * wob(t, L, 2, -.15) + .22 * gulp, sac=.030 * wob(t, L, 2, -.1), shr=(2 * br + 2 * sw, 2 * br - 2 * sw))
        lift = env(t, 1.75, 2.1)
        limbs(p, {1: dict(off=(0, .03 * lift, .06 * lift), pitch=-22 * lift), -1: dict(off=(0, -.05, 0), yaw=8)}, {1: dict(off=(0, -.03, 0), yaw=-14), -1: dict(off=(0, .05, 0), yaw=12)})
    c.add("idle", L, idle, True)

    # walk: lateral sequence, shoulders rolling ----------------------------------
    T, sp, du = 34 / 30, .9, .66

    def quad(t, T, du, stride, lf, lh, ph, yawf=6, yawh=13):
        front, hind = {}, {}
        for s in (1, -1):
            for d, key, lift, base, pk in ((front, ("f", s), lf, 0, -30), (hind, ("h", s), lh, 0, -24)):
                f = (t / T + ph[key]) % 1
                y, z = stance(f, du, stride, lift)
                k = Key((0, 6), (.12 * du, 0), (.6 * du, -4), (du, pk, "in"), (du + (1 - du) * .35, pk * 1.35), (1, 6))(f)
                d[s] = dict(off=(0, y, z), pitch=k, yaw=-s * (yawf if key[0] == "f" else yawh))
        return front, hind

    def walk(t, p):
        a = 2 * pi * t / T
        # Left hind 0, left fore .25, right hind .5, right fore .75.
        lf, lh = math.cos(a - pi / 2 - pi * du), math.cos(a - pi * du)
        trunk(p, x=-.030 * lf, z=-.040 + .016 * math.cos(2 * a - .4), body=(2.4 * math.sin(2 * a - .4), 3.5 * lf, 3 * math.sin(a)), pelvis=(-2 * math.sin(2 * a), 5 * lh - 3.5 * lf, -6 * math.sin(a + .5)),
              chest=(2.5 * math.sin(2 * a - .9), 4 * lf, 6 * math.sin(a - .3)), neck=(-5 - 3 * math.sin(2 * a - 1.4), -3 * lf, -4 * math.sin(a - .5)), head=(5 - 4 * math.sin(2 * a - 2), -5 * lf, -5 * math.sin(a - .8)),
              jaw=11 + 4 * math.sin(2 * a), noz=-.02, throat=.12 + .07 * math.sin(2 * a - 1.6), shr=(5 * math.sin(a - pi / 2), -5 * math.sin(a - pi / 2)))
        f, h = quad(t, T, du, sp * du * T, .10, .075, {("h", -1): 0, ("f", -1): .75, ("h", 1): .5, ("f", 1): .25})
        limbs(p, f, h)
    c.add("walk", T, walk, True, speed=sp)

    # run: a lumbering bound, arms throwing the weight forward ---------------------
    T3, sp3, d3 = 18 / 30, 3.4, .30

    def running(t, p):
        a = 2 * pi * t / T3
        # Hands land at 0, feet at .5.
        trunk(p, x=.012 * math.sin(a), y=.03, z=-.035 + .055 * math.cos(2 * (a - 2.2)) * .5 + .02 * math.cos(a - .8), body=(9 * math.cos(a + 1.15), 2.5 * math.sin(a), 2 * math.sin(a)), pelvis=(-11 * math.cos(a + .6), 0, 0),
              chest=(-7 * math.cos(a + .2), 0, 0), neck=(-6 - 8 * math.cos(a + .7), 0, 0), head=(6 - 6 * math.cos(a + .1), 4 * math.sin(a), 0), jaw=20 + 8 * math.cos(a - .5), noz=-.01, throat=.14 + .10 * math.cos(a - 1),
              shr=(4 * math.cos(a), 4 * math.cos(a)))
        f, h = quad(t, T3, d3, sp3 * d3 * T3, .20, .15, {("f", 1): 0, ("f", -1): .92, ("h", 1): .46, ("h", -1): .54}, 4, 10)
        for q in (f, h):
            for s in q:
                q[s]["off"] = V(q[s]["off"]) + [0, .03, 0]
        limbs(p, f, h)
    c.add("run", T3, running, True, speed=sp3)

    # alert: hauls itself up on straight arms, sac flaring ---------------------------
    L = 1.6

    def alert(t, p):
        u = Key((0, 0), (.16, -.45, "out"), (.28, -.4), (.58, 1.06, "out"), (.74, 1), (1.16, .96), (L, 0))(t)
        roar = Key((.44, 0), (.60, 1, "out"), (1.10, .9), (1.32, 0))(t)
        sh = roar * math.sin(t * 78)
        beat = Key((.60, 0), (.66, 1, "out"), (.74, 0), (.84, 1, "out"), (.92, 0), (L, 0))(t)
        trunk(p, y=-.06 * u, z=-.03 + .085 * u, body=(11 * u + .5 * sh, 0, 0), pelvis=(-6 * u, 0, 0), chest=(9 * u + .6 * sh, 0, 3 * u), neck=(-5 + 10 * u, 0, 0), head=(4 + 9 * u - 8 * min(u, 0) + 1.5 * sh, 3 * sh, 3 * u),
              jaw=9 + 44 * roar + 4 * sh, noz=-.02 + .06 * roar, throat=.10 + .22 * roar + .03 * sh, sac=.11 * roar + .02 * sh, shr=(7 * u, 7 * u))
        s1, s2 = env(t, .28, .46), env(t, 1.16, 1.36)
        g = Key((.28, 0), (.46, 1), (1.16, 1), (1.36, 0))(t)
        limbs(p, {1: dict(off=(.05 * g, .02 * g, .10 * (s1 + s2)), pitch=-20 * (s1 + s2)), -1: dict(off=(-.05 * g, -.05 + .02 * g, 0), yaw=8)}, {1: dict(off=(0, -.03, 0), yaw=-14), -1: dict(off=(0, .05, 0), yaw=12)})
    c.add("alert", L, alert)

    # spit: 0.8 s of filling, then the whole neck is thrown behind it -------------------
    L = 1.7

    def spit(t, p):
        fill = Key((0, 0), (.14, .10), (.74, 1, "s"), (.80, 1.05), (.90, 0, "in"), (L, 0))(t)
        back = Key((0, 0), (.62, 1, "s"), (.79, 1.10), (.90, 0, "in"), (L, 0))(t)
        out = Key((.78, 0), (.90, 1, "in"), (1.02, .92, "out"), (1.16, .8), (1.55, 0), (L, 0))(t)
        throb = Key((.2, 0), (.6, 1), (.8, 1), (.86, 0))(t) * math.sin(t * 44)
        sh = Key((.5, 0), (.75, 1), (.82, 0))(t) * math.sin(t * 90)
        trunk(p, y=-.13 * back + .17 * out, z=-.03 - .045 * back + .01 * out, body=(9 * back - 8 * out, 0, 0), pelvis=(-7 * back + 5 * out, 0, 0), chest=(12 * back - 11 * out + .6 * sh, 0, 0),
              neck=(-5 + 30 * back - 15 * out + sh, 0, 0), head=(4 + 9 * back + 7 * out + 1.6 * sh, 2 * sh, 0), jaw=9 + 24 * back + 44 * out + 3 * sh, noz=-.02 - .025 * back + .10 * out,
              throat=.10 + .72 * fill + .05 * throb * fill - .16 * out, sac=-.10 * fill * .9 + .035 * throb - .07 * out, shr=(9 * back - 5 * out, 9 * back - 5 * out))
        limbs(p, {1: dict(pitch=-8 * out), -1: dict(off=(0, -.05, 0), yaw=8, pitch=-8 * out)}, {1: dict(off=(0, -.03, 0), yaw=-14, pitch=-14 * out), -1: dict(off=(0, .05, 0), yaw=12)})
    c.add("spit", L, spit, contact=.88, tell=.80, muzzle_bone="nozzle")

    # attack_a: head down, drives off both legs ---------------------------------------
    L = 1.05

    def butt(t, p):
        w = Key((0, 0), (.32, 1, "out"), (.38, 1), (.48, 0, "in"), (L, 0))(t)
        h = Key((.36, 0), (.48, 1.08, "in"), (.56, 1, "out"), (.70, .8), (L, 0))(t)
        up = Key((.44, 0), (.58, 1, "out"), (.86, 0), (L, 0))(t)
        jar = Key((.48, 0), (.50, 1), (.68, 0))(t) * math.sin((t - .48) * 60)
        trunk(p, y=-.15 * w + .32 * h, z=-.03 - .075 * w - .02 * h + .03 * up, body=(6 * w - 9 * h + 7 * up + jar, 0, -5 * w + 5 * h), pelvis=(-5 * w + 5 * h, 0, 0), chest=(4 * w - 10 * h + 12 * up, 0, -6 * w + 8 * h),
              neck=(-5 - 17 * w - 12 * h + 26 * up, 0, -8 * w + 6 * h), head=(4 - 20 * w - 16 * h + 32 * up + 2 * jar, 8 * w - 8 * h, 0), jaw=9 - 5 * w + 26 * up, noz=-.02, throat=.10 - .06 * h, shr=(7 * w, 7 * w))
        g = Key((.36, 0), (.50, 1, "out"), (.74, 1), (.96, 0))(t)
        hp = env(t, .36, .50) + .8 * env(t, .74, .96)
        limbs(p, {1: dict(off=(0, .25 * g, .09 * hp), pitch=-24 * hp), -1: dict(off=(0, -.05 + .10 * g, .04 * hp), yaw=8, pitch=-14 * hp)}, {1: dict(off=(0, -.03, 0), yaw=-14, pitch=-30 * h), -1: dict(off=(0, .05, 0), yaw=12, pitch=-24 * h)})
    c.add("attack_a", L, butt, contact=.48, reach=1.35)

    # hit ----------------------------------------------------------------------------
    L = .5

    def hit(t, p):
        a = Key((0, 0), (.08, 1, "out"), (.22, .45), (.36, -.14), (L, 0))(t)
        b = Key((0, 0), (.12, 1, "out"), (.28, .4), (.40, -.12), (L, 0))(t)
        trunk(p, x=.04 * a, y=-.09 * a, z=-.03 - .055 * a, body=(6 * a, 6 * a, -6 * a), pelvis=(-5 * a, -3 * a, 5 * a), chest=(8 * a, 5 * a, -8 * a), neck=(-5 + 12 * b, 5 * b, 14 * b), head=(4 + 16 * b, 14 * b, 16 * b), jaw=9 + 28 * abs(b), noz=-.02,
              throat=.10 + .16 * b, sac=-.05 * a, shr=(12 * a, 5 * a))
        limbs(p, {1: dict(off=(.02 * max(a, 0), -.06 * max(a, 0), .05 * max(b, 0)), pitch=-16 * max(b, 0)), -1: dict(off=(0, -.05, 0), yaw=8)}, {1: dict(off=(0, -.03, 0), yaw=-14), -1: dict(off=(0, .05, 0), yaw=12)})
    c.add("hit", L, hit)

    # stagger: an arm folds, chin hits the ground, gets the arm back under ---------------
    L = 1.6

    def stagger(t, p):
        a = Key((0, 0), (.12, 1, "out"), (.34, .4), (.6, 0), (L, 0))(t)
        f = Key((.10, 0), (.44, 1.08, "in"), (.54, .95, "out"), (.66, 1), (.96, .96), (1.34, -.06), (L, 0))(t)
        strug = Key((.6, 0), (.7, 1), (1.0, 1), (1.2, 0))(t) * math.sin(t * 24)
        trunk(p, x=.05 * a - .09 * f, y=-.10 * a + .02 * f, z=-.03 - .03 * a - .17 * f + .012 * strug, body=(7 * a - 11 * f, 8 * a - 13 * f, -6 * a + 6 * f), pelvis=(-4 * a + 7 * f, 5 * f, 0), chest=(8 * a - 5 * f + 1.5 * strug, -7 * f, 6 * f),
              neck=(-5 + 14 * a + 5 * f, 0, 12 * a), head=(4 + 18 * a + 7 * f + 4 * strug, 14 * a - 12 * f, 14 * a - 8 * f), jaw=9 + 30 * a + 18 * f, noz=-.02 + .02 * f, throat=.10 + .16 * a + .05 * strug, sac=-.04 * a, shr=(8 * a, 4 * a + 10 * f))
        re_ = Key((.96, 0), (1.22, 1), (L, 1))(t)
        fold = f * (1 - re_) if t > .96 else f
        limbs(p, {1: dict(off=(.05 * f, .05 * f, 0)), -1: dict(off=(-.02 - .12 * f, -.05 - .20 * f, .08 * env(t, .96, 1.24)), yaw=8 + 46 * fold, pitch=-34 * fold - 12 * strug * fold, pole=(-1, -.55, .5 * fold + .1))},
              {1: dict(off=(0, -.03, 0), yaw=-14), -1: dict(off=(-.02 * f, .05, 0), yaw=12)})
    c.add("stagger", L, stagger)

    # death_a: arms go, chest hits, the bag slumps forward over the head and empties --------
    L = 2.2

    def death_a(t, p):
        a = Key((0, 0), (.12, 1, "out"), (.40, 0), (L, 0))(t)
        f = Key((.12, 0), (.58, 1, "in"), (L, 1))(t)
        b = Key((.58, 0), (.70, 1, "out"), (.84, 0, "in"), (.90, .2, "out"), (.98, 0), (L, 0))(t)
        h = Key((.50, 0), (.98, 1, "in"), (L, 1))(t)
        e = Key((.62, 0), (.74, -.10), (2.0, 1, "out"), (L, 1))(t)
        k = Key((1.0, 0), (1.05, 1), (1.7, 0))(t) * math.sin(t * 34)
        trunk(p, x=-.05 * h, y=-.05 * a + .10 * f, z=-.03 + .02 * a - .40 * f + .035 * b, body=(7 * a - 9 * f + 9 * h + 3 * b, -9 * h, 5 * h), pelvis=(8 * f - 6 * h, 2 * h, 0), chest=(10 * a - 4 * f + 2 * h, -4 * h, 5 * h),
              neck=(-5 + 18 * a + 10 * f - 3 * h - 10 * b, -4 * h, 9 * h), head=(4 + 18 * a + 6 * f - 2 * h - 12 * b + 3 * k, -16 * h, 16 * h), jaw=9 + 30 * a + 30 * f - 12 * h + 8 * k, noz=-.02 + .07 * h, throat=.10 + .25 * a + .10 * f - .30 * e,
              sac=.05 * a - .16 * max(e, 0), sq=.05 * b + .34 * max(e, 0), lean=(-10 * max(e, 0), -12 * max(e, 0)), shr=(8 * f, 14 * f))
        slide = Key((.14, 0), (.56, 1, "in"), (L, 1))(t)
        limbs(p, {1: dict(off=(.20 * slide, .17 * slide, .02 * slide + .03 * abs(k)), yaw=-48 * slide, pitch=16 * slide, pole=(1, -.5, .7 * slide)), -1: dict(off=(-.16 * slide, -.36 * slide, .03 * slide), yaw=8 + 70 * slide, pitch=-30 * slide, pole=(-1, -.2, .8 * slide))},
              {1: dict(off=(.12 * h, -.13 * h, 0), yaw=-14 - 34 * h, pitch=-20 * h, pole=(1, .5, .3)), -1: dict(off=(-.12 * h, .05 - .05 * h, .02 * abs(k)), yaw=12 + 30 * h, pole=(-1, .5, .3))},
              contact=Key((.50, 0), (.60, 1), (L, 1))(t) * (1 - .8 * b))
    c.add("death_a", L, death_a)

    # death_b: thrown up and over on to its side ----------------------------------------------
    L = 2.1

    def death_b(t, p):
        up = Key((0, 0), (.24, 1, "out"), (.40, .9), (.74, 0, "in"), (L, 0))(t)
        ro = Key((.16, 0), (.80, 1, "in"), (L, 1))(t)
        b = Key((.80, 0), (.92, 1, "out"), (1.06, 0, "in"), (L, 0))(t)
        e = Key((.82, 0), (.92, -.12), (1.9, 1, "out"), (L, 1))(t)
        k = Key((1.05, 0), (1.12, 1), (1.85, 0))(t) * math.sin(t * 31)
        trunk(p, x=.34 * ro, y=-.10 * up - .05 * ro, z=-.03 + .20 * up - .05 * ro, body=(26 * up + 3 * ro, 82 * ro - 5 * b, -10 * ro), pelvis=(-7 * up - 13 * ro, 0, -8 * ro), chest=(9 * up - 7 * ro, 6 * ro, -6 * ro),
              neck=(-5 + 16 * up - 9 * ro + 8 * b, 0, 9 * ro), head=(4 + 18 * up - 14 * ro + 4 * k, 8 * ro, 13 * ro), jaw=9 + 38 * up + 20 * ro + 8 * k, noz=-.02 + .06 * ro, throat=.10 + .30 * up - .25 * max(e, 0),
              sac=.09 * up - .14 * max(e, 0), sq=.24 * max(e, 0) + .05 * b, lean=(0, 13 * max(e, 0) + 5 * b), shr=(10 * up, 10 * up))
        p.fk()
        low = CTX["skin"].low(p, CTX["belly"]) + .085 * ro
        ct = Key((.70, 0), (.80, 1), (L, 1))(t) * (1 - .8 * b)
        p.loc["body"] = p.loc["body"] + [0, 0, max(-low, 0) - max(low, 0) * ct]
        p.fk()
        cu = Key((.85, 0), (1.7, 1), (L, 1))(t)

        def carried(bone, rest, off):
            return p.point(bone, V(rest) + off)
        fr, hi = {}, {}
        for s in (1, -1):
            fl = .10 * k * (1 if s < 0 else .3)
            g0 = M(K.fist_rest(), s) + [0, -.05 * (s < 0), 0]
            w = carried("chest", g0, V(-s * .10 * cu, -.10 * cu + .5 * fl, .22 * up + .16 * cu + .10 * ro))
            u = Key((.10, 0), (.26, 1), (L, 1))(t)
            if s < 0:
                # The upper arm falls across the chest.
                w = w + V(.10, .20, -.34) * cu
            W = g0 * (1 - u) + w * u
            W[2] = max(W[2], .06 if t > .2 else 0)
            fr[s] = dict(world=W, yaw=-20 * ro, pitch=-20 * up - 50 * cu * ro, pole=V(s * .75, -1, .1) * (1 - ro) + p.D["chest"] @ V(s * .6, -1, .1) * ro)
            h0 = M(K.TOE, s) * [1, 1, 0] + [0, -.03 if s > 0 else .05, 0]
            v = Key((.36, 0), (.62, 1), (L, 1))(t)
            w = carried("pelvis", h0, V(-s * .04 * cu, .12 * cu + fl, .16 * cu + .08 * ro))
            if s < 0:
                w = w + V(.06, -.06, -.20) * cu
            W = h0 * (1 - v) + w * v
            W[2] = max(W[2], .05 if t > .5 else 0)
            hi[s] = dict(world=W, pitch=-24 * ro, yaw=-14 * s, pole=V(s * .7, 1, .35) * (1 - ro) + p.D["pelvis"] @ V(s * .5, 1, .35) * ro)
        for s in (1, -1):
            K.arm(p, s, **fr[s])
            K.leg(p, s, **hi[s])
    c.add("death_b", L, death_b)

    # spawn: a wet knot unfolds, and the bag fills -----------------------------------------------
    L = 2.6

    def spawn(t, p):
        o = Key((0, 0), (.30, .04), (.95, .55), (1.10, .50), (1.60, 1.05, "out"), (1.80, 1), (L, 1))(t)
        n = Key((.9, 0), (1.55, 1.1), (1.8, 1), (L, 1))(t)
        fill = Key((.5, 0), (2.0, 1), (L, 1))(t)
        sh = Key((1.75, 0), (1.88, 1), (2.12, 1), (2.34, 0))(t) * math.sin(t * 40)
        tr = Key((0, 0), (.15, 1), (1.4, .8), (1.7, 0))(t) * math.sin(t * 62)
        q = 1 - o
        nq = 1 - n
        trunk(p, y=-.04 * q, z=-.03 - .27 * q + .004 * tr, body=(-4 * q, 4 * sh, 2 * sh), pelvis=(14 * q, 2 * sh, 0), chest=(-16 * q + .6 * tr, 3 * sh, 2 * sh), neck=(-5 - 26 * nq, 0, 8 * sh), head=(4 - 38 * nq + tr, 9 * sh, 8 * sh + 14 * nq),
              jaw=9 - 8 * nq + 26 * Key((1.45, 0), (1.62, 1, "out"), (1.95, 0))(t) + 6 * abs(sh), noz=-.03, throat=.10 - .15 * nq + .04 * sh, sac=-.34 * (1 - fill) + .035 * fill * math.sin(t * 9) * (t < 2.2) * (1 - Key((1.6, 0), (2.2, 1))(t)), shr=(12 * q, 12 * q))
        r_, l_ = Key((.42, 0), (.66, 1), (L, 1))(t), Key((.78, 0), (1.0, 1), (L, 1))(t)
        fr = {1: dict(off=(-.13 * (1 - r_), -.30 * (1 - r_), .13 * env(t, .42, .66)), yaw=34 * (1 - r_), pitch=-40 * env(t, .42, .66)), -1: dict(off=(.13 * (1 - l_), -.30 * (1 - l_) - .05 * l_, .13 * env(t, .78, 1.0)), yaw=8 * l_ - 34 * (1 - l_), pitch=-40 * env(t, .78, 1.0))}
        a_, b_ = Key((1.02, 0), (1.18, 1), (L, 1))(t), Key((1.2, 0), (1.36, 1), (L, 1))(t)
        hi = {1: dict(off=(-.03 * (1 - a_), .12 * (1 - a_) - .03 * a_, .05 * env(t, 1.02, 1.18)), yaw=-14), -1: dict(off=(.03 * (1 - b_), .14 * (1 - b_) + .05 * b_, .05 * env(t, 1.2, 1.36)), yaw=12)}
        limbs(p, fr, hi)
    c.add("spawn", L, spawn)

    OUT.mkdir(parents=True, exist_ok=True)
    c.write(OUT / "spitter.json", height=1.5, radius=.60, weak_bones=["sac"], head_bone="head", muzzle_bone="nozzle", sac_mesh="sac",
            notes="hide mesh `sac` when it bursts: there is an open cup underneath")
    build.save("spitter_anim")
    build.export(OUT / "spitter.glb")
