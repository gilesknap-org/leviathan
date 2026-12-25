"""Host and corpse skeleton, skin weights and limb helpers."""
import numpy as np
from lib.rig import Rig, V, unit, two_bone, freeze, basis, R, axis_angle
import human as U
import basemesh as B
from human import M, sm
import host_model as H

SIDES = ((1, "r"), (-1, "l"))
L_THIGH, L_SHIN = float(np.linalg.norm(U.KNEE - U.HIP)), float(np.linalg.norm(U.ANKLE - U.KNEE))
CLAW = (.23, .26, .36)


def hand_frame(s):
    """Canonical hand (along +Z, back +X, thumb +Y) at the wrist; the right one is mirrored."""
    z = unit(M(U.FORE, s))
    x = V(s * .85, -.30, .35)
    x = unit(x - z * (x @ z))
    y = np.cross(z, x) * (1 if s < 0 else -1)
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, y, z, M(U.WRIST, s)
    return m


def at(m, p):
    return m[:3, :3] @ np.asarray(p, float) + m[:3, 3]


CURL = {"host": .95, "corpse": .75}


def digits(curl):
    """Joints of the rig's fingers in the canonical hand: knuckles, middle joints, ends, and the thumb's two ends."""
    j = B.hand_mesh(curl)[5]
    main = [j[f] for f in ("index", "middle", "ring", "little")]
    return [np.mean([c[i] for c in main], 0) for i in (0, 1, 3)] + [j["thumb"][0], j["thumb"][3]]


def dead_frame():
    z = H.DEAD_DIR
    x = V(.9, -.3, .2)
    x = unit(x - z * (x @ z))
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, -np.cross(z, x), z, H.DEAD_AT
    return m


def make(corpse=False):
    r = Rig("Corpse" if corpse else "Host")
    knuckle, middle, end, th0, th1 = digits(CURL["corpse" if corpse else "host"])
    r.add("root", None, (0, 0, 0), (0, .3, 0))
    r.add("hips", "root", (0, 0, .97), (0, 0, 1.08), (0, 1, 0))
    r.add("spine", "hips", (0, 0, 1.08), (0, -.005, 1.24), (0, 1, 0))
    r.add("chest", "spine", (0, -.005, 1.24), (0, -.028, 1.50), (0, 1, 0))
    r.add("neck", "chest", U.NECK, U.HEAD, (0, 1, 0))
    r.add("head", "neck", U.HEAD, U.CROWN, (0, 1, 0))
    r.add("jaw", "head", (0, .008, 1.692), (0, .092, 1.602), (0, 1, 1))
    if corpse:
        r.add("helmet", "head", (0, .002, 1.776), (0, .002, 1.876), (0, 1, 0))
    for s, k in SIDES:
        r.add("clavicle_" + k, "chest", M(U.CLAV, s), M(U.SHOULDER, s), (0, 1, 0))
        r.add("upperarm_" + k, "clavicle_" + k, M(U.SHOULDER, s), M(U.ELBOW, s), (0, 1, 0))
        if s > 0 and not corpse:
            r.add("hook_fore", "upperarm_r", U.ELBOW, H.HOOK_WRIST, (.75, -.55, .35))
            r.add("hook_blade", "hook_fore", H.HOOK_WRIST, H.HOOK_WRIST + H.BLADE_DIR * H.BLADE_L, (.10, .80, .60))
            m = dead_frame()
            r.add("deadhand", "upperarm_r", at(m, (0, 0, 0)), at(m, (0, 0, .175)), (0, 1, 0))
            r.add("deadhand_tip", "deadhand", at(m, (0, 0, .175)), at(m, (0, 0, .28)), (0, 1, 0))
            continue
        m = hand_frame(s)
        r.add("forearm_" + k, "upperarm_" + k, M(U.ELBOW, s), M(U.WRIST, s), (0, 1, 0))
        r.add("hand_" + k, "forearm_" + k, M(U.WRIST, s), at(m, knuckle), (0, 1, 0))
        r.add("fingers_" + k, "hand_" + k, at(m, knuckle), at(m, middle), (0, 1, 0))
        r.add("fingertips_" + k, "fingers_" + k, at(m, middle), at(m, end), (0, 1, 0))
        r.add("thumb_" + k, "hand_" + k, at(m, th0), at(m, th1), (0, 1, 0))
    for s, k in SIDES:
        r.add("thigh_" + k, "hips", M(U.HIP, s), M(U.KNEE, s), (0, 1, 0))
        r.add("shin_" + k, "thigh_" + k, M(U.KNEE, s), M(U.ANKLE, s), (0, 1, 0))
        r.add("foot_" + k, "shin_" + k, M(U.ANKLE, s), M(U.BALL, s), (0, 0, 1))
        r.add("toe_" + k, "foot_" + k, M(U.BALL, s), M(U.TOE, s), (0, 0, 1))
    if not corpse:
        r.add("parasite", "chest", (0, -.17, 1.27), (0, -.20, 1.50), (0, -1, 0))
        for s, k in SIDES:
            a = V(s * .085, -.185, 1.485)
            b = a + CLAW[0] * unit([s * .62, -.42, .66])
            c = b + CLAW[1] * unit([s * .22, .55, .80])
            d = c + CLAW[2] * unit([s * -.05, .80, -.60])
            r.add("claw_upper_" + k, "parasite", a, b, V(s * .3, -.8, .3))
            r.add("claw_fore_" + k, "claw_upper_" + k, b, c, V(s * .3, -.9, .3))
            r.add("claw_tip_" + k, "claw_fore_" + k, c, d, V(0, .6, .8))
    r.scaled = set()
    freeze(r)
    return r


# Weights ------------------------------------------------------------------------

_bw = U.body_weights()


def body_weights(p):
    w = _bw(p)
    # The stump has no forearm.
    w["upperarm_r"] = w["upperarm_r"] + w.pop("forearm_r") + w.pop("hand_r")
    return w


def hand_weights(k, m, curl):
    inv = np.linalg.inv(m)

    def fn(p):
        q = (p @ inv[:3, :3].T + inv[:3, 3]).astype(np.float32)
        pts, w = B.hand_skin(curl)
        i = B.nearest(q, pts)
        return {f"{n}_{k}": v[i] for n, v in w.items()}
    return fn


def para_weights(p):
    b = _bw(p)
    X, Y, Z = p.T
    front = sm(-.10, .02, Y)
    up = sm(1.54, 1.63, Z)
    hd = sm(1.63, 1.72, Z)
    w = {"chest": front * sm(1.17, 1.33, Z), "spine": front * (1 - sm(1.17, 1.33, Z))}
    r = 1 - front
    w["parasite"] = r * (1 - up)
    w["neck"] = r * up * (1 - hd)
    w["head"] = r * up * hd
    return w


def head_weights(p):
    X, Y, Z = p.T
    h = sm(1.585, 1.685, Z + .35 * np.minimum(Y, 0) * 0)
    c = 1 - sm(1.505, 1.575, Z) * sm(.13, .09, np.abs(X))   # the collar's own blend, so the neck stays inside it
    jaw = sm(1.660, 1.640, Z) * sm(.012, .045, Y) * sm(1.578, 1.602, Z)
    jaw = np.maximum(jaw, sm(1.665, 1.645, Z) * sm(.05, .065, Y) * sm(1.574, 1.594, Z))
    return {"jaw": jaw, "head": (1 - jaw) * h, "neck": (1 - jaw) * (1 - h) * (1 - c), "chest": (1 - jaw) * (1 - h) * c}


def hook_weights(p):
    f = sm(-.05, .045, U.along(p, U.ELBOW, unit(U.UPPER + H.HOOK_DIR)))
    return {"upperarm_r": 1 - f, "hook_fore": f}


def dead_weights(p):
    q = sm(.150, .195, U.along(p, H.DEAD_AT, H.DEAD_DIR))
    return {"deadhand": 1 - q, "deadhand_tip": q}


# Posing ---------------------------------------------------------------------------

HEEL = V(.124, -.075, 0)
YA = V(0, 1, 0)


def flex(d, deg):
    """Bend a limb segment forward about the axis across it."""
    return axis_angle(np.cross(d, YA), deg)


def leg(p, s, off=(0, 0, 0), pitch=0.0, yaw=0.0, roll=0.0, out=.12, toe=None, pole=None):
    """Foot planted at its rest spot + off (world). pitch > 0 lifts the toes, < 0 the heel."""
    k = "r" if s > 0 else "l"
    D = R(pitch, roll, yaw)
    piv = M(HEEL, s) if pitch > 0 else M(U.BALL, s) * [1, 1, 0]
    a = piv + V(off) + D @ (M(U.ANKLE, s) - piv)
    leg_to(p, s, a, D, V(s * out, 1, 0) if pole is None else pole)
    if toe is None:
        toe = max(0, -pitch) if off[2] < .02 else max(0, -pitch) * .35
    p.set_world("toe_" + k, D @ R(min(toe, 60)))


def leg_to(p, s, ankle, D, pole):
    k = "r" if s > 0 else "l"
    p.fk()
    h = p.point("hips", M(U.HIP, s))
    q = unit(p.D["hips"] @ V(pole) * .5 + V(pole) * .5)
    kn, an = two_bone(h, V(ankle), L_THIGH, L_SHIN, q)
    p.aim("thigh_" + k, kn - h, q)
    p.aim("shin_" + k, an - kn, q)
    p.set_world("foot_" + k, D)


def arm_to(p, s, wrist, pole):
    """Left arm (or either arm of the corpse) reaching for a world point."""
    k = "r" if s > 0 else "l"
    p.fk()
    a = p.point("clavicle_" + k, M(U.SHOULDER, s))
    e, w = two_bone(a, V(wrist), .295, .262, V(pole))
    n = np.cross(e - a, w - e)
    if np.linalg.norm(n) < 1e-6:
        n = V(1, 0, 0)
    # The elbow opens toward the inner side of the bend.
    d = lambda v: np.cross(n, v)
    p.aim("upperarm_" + k, e - a, d(e - a))
    p.aim("forearm_" + k, w - e, d(w - e))


def hook_to(p, wrist, tip_dir, pole, dorsal=(0, 0, 1)):
    """Hook limb: its wrist to a world point, blade pointing along tip_dir."""
    p.fk()
    a = p.point("clavicle_r", U.SHOULDER)
    e, w = two_bone(a, V(wrist), .295, H.HOOK_L, V(pole))
    n = np.cross(e - a, w - e)
    p.aim("upperarm_r", e - a, np.cross(n, e - a))
    p.aim("hook_fore", w - e, V(pole))
    p.aim("hook_blade", tip_dir, dorsal)
