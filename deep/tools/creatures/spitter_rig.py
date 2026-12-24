"""Spitter skeleton, weights, limb solving."""
import numpy as np
from lib.rig import Rig, V, unit, two_bone, freeze, R
from spitter_model import SHOULDER, ELBOW, WRIST, KNUCK, HIP, KNEE, ANKLE, TOE, SAC, JAW, M, sm

SIDES = ((1, "r"), (-1, "l"))
N = lambda v: float(np.linalg.norm(v))
L_UP, L_FO, L_TH, L_SH = N(ELBOW - SHOULDER), N(WRIST - ELBOW), N(KNEE - HIP), N(ANKLE - KNEE)
SAC_BASE = V(.015, -.115, .88)
JAW_SCALE = 1.62


def make():
    r = Rig("Spitter")
    r.add("root", None, (0, 0, 0), (0, .3, 0))
    r.add("body", "root", (0, -.06, .70), (0, .14, .74), (0, 0, 1))
    r.add("pelvis", "body", (0, -.24, .72), (0, -.52, .64), (0, 0, 1))
    r.add("chest", "body", (0, .10, .76), (0, .32, .80), (0, 0, 1))
    r.add("neck", "chest", (0, .36, .76), (0, .55, .72), (0, 0, 1))
    r.add("head", "neck", (0, .55, .72), (0, .80, .68), (0, 0, 1))
    for s, k in SIDES:
        r.add("jaw_" + k, "head", M(JAW, s), M(JAW, s) + JAW_SCALE * V(s * .0, .19, -.02), (s, 0, 0))
    r.add("nozzle", "head", (0, .70, .655), (0, .86, .650), (0, 0, 1))
    r.add("throat", "neck", (0, .53, .64), (0, .56, .46), (0, 1, 0))
    r.add("sac", "body", SAC_BASE, SAC_BASE + [0, 0, .5], (0, 1, 0))
    for s, k in SIDES:
        r.add("shoulder_" + k, "chest", (s * .06, .22, .80), M(SHOULDER, s), (0, 0, 1))
        r.add("upperarm_" + k, "shoulder_" + k, M(SHOULDER, s), M(ELBOW, s), (s, -.6, 0))
        r.add("forearm_" + k, "upperarm_" + k, M(ELBOW, s), M(WRIST, s), (s * .45, -.9, .3))
        r.add("fist_" + k, "forearm_" + k, M(WRIST, s), M(KNUCK, s), (0, .3, 1))
    for s, k in SIDES:
        r.add("thigh_" + k, "pelvis", M(HIP, s), M(KNEE, s), (s * .5, .6, .6))
        r.add("shin_" + k, "thigh_" + k, M(KNEE, s), M(ANKLE, s), (s * .35, .8, .3))
        r.add("foot_" + k, "shin_" + k, M(ANKLE, s), M(TOE, s), (0, .3, 1))
    r.scaled = {"sac", "throat"}
    freeze(r)
    return r


def _seg(p, a, b):
    d = unit(np.asarray(b) - a)
    return (p - a) @ d, np.linalg.norm(np.cross(p - a, d), axis=1)


def body_weights(p):
    X, Y, Z = p.T
    w = {}
    rest = np.ones(len(p))
    for s, k in SIDES:
        t, _ = _seg(p, M(SHOULDER, s), M(ELBOW, s))
        e, _ = _seg(p, M(ELBOW, s), M(ELBOW, s) + unit(unit(ELBOW - SHOULDER) + unit(WRIST - ELBOW)) * [s, 1, 1])
        a = sm(-.10, .13, t) * sm(.17, .30, s * X + .25 * np.maximum(.75 - Z, 0)) * sm(-.10, .02, Y + .4 * np.maximum(.7 - Z, 0))
        f = sm(-.05, .05, e) * a
        sh = (1 - a) * sm(.10, .24, s * X) * sm(-.02, .14, Y) * sm(.60, .76, Z) * .85
        w["upperarm_" + k], w["forearm_" + k], w["shoulder_" + k] = a - f, f, sh
        t, _ = _seg(p, M(HIP, s), M(KNEE, s))
        h = sm(-.08, .12, t) * sm(.10, .21, s * X + .2 * np.maximum(.55 - Z, 0)) * sm(-.16, -.27, Y)
        e, _ = _seg(p, M(KNEE, s), M(KNEE, s) + unit(unit(KNEE - HIP) + unit(ANKLE - KNEE)) * [s, 1, 1])
        g = sm(-.045, .045, e) * h
        w["thigh_" + k], w["shin_" + k] = h - g, g
        rest = rest - a - sh - h
    rest = np.maximum(rest, 0)
    pv, ch, nk = sm(-.17, -.36, Y), sm(-.06, .18, Y), sm(.34, .50, Y)
    w["pelvis"] = rest * pv
    w["neck"] = rest * nk
    w["chest"] = rest * ch * (1 - nk)
    w["body"] = rest * (1 - pv) * (1 - ch)
    return w


def rib_weights(p):
    c = sm(.02, .20, p[:, 1]) * .5
    return {"chest": c, "body": 1 - c}


def sac_weights(p):
    k = sm(.86, .98, p[:, 2])
    return {"sac": k, "body": 1 - k}


def head_weights(p):
    X, Y, Z = p.T
    d = np.linalg.norm((p - V(0, .555, .515)) / V(.175, .20, .165), axis=1)
    t = sm(1.10, .72, d) * sm(.64, .57, Z)
    h = sm(.50, .62, Y + .3 * (Z - .70))
    return {"throat": t, "head": (1 - t) * h, "neck": (1 - t) * (1 - h)}


# Limbs --------------------------------------------------------------------------

UP = V(0, 0, 1)


def fist_rest():
    return M(KNUCK, 1) * [1, 1, 0]


def claw_room(pitch, length):
    """The claws reach past the pivot, so rolling forward lifts it."""
    return V(0, 0, .014 + length * np.sin(np.radians(np.clip(-pitch, 0, 60))))


def arm(p, s, off=(0, 0, 0), pitch=0.0, yaw=0.0, pole=None, world=None):
    """Knuckles on their rest spot + off. pitch < 0 rolls the wrist up over the knuckles."""
    k = "r" if s > 0 else "l"
    D = R(pitch, 0, yaw)
    ground = M(fist_rest(), s) + V(off) + claw_room(pitch, .20) if world is None else V(world)
    wrist = ground + D @ (M(WRIST, s) - M(fist_rest(), s))
    a = p.point("shoulder_" + k, M(SHOULDER, s))
    pl = V(s * .75, -1.0, .10) if pole is None else V(pole)
    el, wr = two_bone(a, wrist, L_UP, L_FO, pl)
    p.aim("upperarm_" + k, el - a, V(s, -.6, 0))
    p.aim("forearm_" + k, wr - el, pl + [0, 0, .4])
    p.set_world("fist_" + k, D)


def leg(p, s, off=(0, 0, 0), pitch=0.0, yaw=0.0, pole=None, world=None):
    k = "r" if s > 0 else "l"
    D = R(pitch, 0, yaw)
    g0 = M(TOE, s) * [1, 1, 0]
    ground = g0 + V(off) + claw_room(pitch, .15) if world is None else V(world)
    ankle = ground + D @ (M(ANKLE, s) - g0)
    h = p.point("pelvis", M(HIP, s))
    pl = V(s * .7, 1, .35) if pole is None else V(pole)
    kn, an = two_bone(h, ankle, L_TH, L_SH, pl)
    p.aim("thigh_" + k, kn - h, pl)
    p.aim("shin_" + k, an - kn, pl)
    p.set_world("foot_" + k, D)
