"""Skitter: skeleton and limb solver, shared by the model build and the animation."""
import numpy as np
from lib.rig import axis_angle, Rig, V, unit, two_bone, freeze
from skitter_model import LEG

COXA = .058
# hip, resting foot; the right side, front to back
LEGS = [(V(.108, .205, .245), V(.375, .455, 0)), (V(.126, .095, .245), V(.515, .110, 0)), (V(.118, -.020, .250), V(.420, -.330, 0))]
SHOULDER = V(.080, .275, .235)
JAW = V(.035, .335, .262)
HIPS, FEET = {}, {}
for i, (h, f) in enumerate(LEGS):
    for s, k in ((1, "r"), (-1, "l")):
        HIPS[f"{i + 1}_{k}"] = h * [s, 1, 1]
        FEET[f"{i + 1}_{k}"] = f * [s, 1, 1]
SEGS = ("coxa", "femur", "tibia", "tarsus")


def solve_leg(H, F, up, lean=.24, lift=.32, curl=0.0, flop=0.0):
    """Joint positions hip, coxa end, knee, ankle, tip; plus the outward direction.

    curl 1 folds the leg under the belly the way a dead spider's do; flop lays the knee over sideways."""
    up = unit(up)
    u = F - H
    u = unit(u - up * (u @ up))
    m = lambda a, b: a + (b - a) * curl
    C = H + COXA * unit(u + up * m(lift, -.5))
    if flop:
        up = axis_angle(u, flop) @ up
    A = F + LEG["tarsus"] * unit(up * m(1, -.55) + u * m(lean, 1.0))
    K, A2 = two_bone(C, A, LEG["femur"], LEG["tibia"], up * m(1, -.35) + u * m(.15, 1.4))
    return [H, C, K, A2, F], u


def dorsals(J, u, up):
    """Back-of-limb direction for each segment."""
    out = []
    for a, b in zip(J[:-1], J[1:]):
        d = unit(b - a)
        n = np.cross(np.cross(d, up * 1.0 + u * .35), d)
        out.append(n)
    return out


ARM = (.17, .20, .27)


def make():
    r = Rig("Skitter")
    r.add("root", None, (0, 0, 0), (0, .2, 0))
    r.add("body", "root", (0, .02, .27), (0, .22, .27))
    r.add("head", "body", (0, .265, .265), (0, .39, .25))
    r.add("jaw_r", "head", JAW, JAW + [.02, .19, -.02], (1, 0, 0))
    r.add("jaw_l", "head", JAW * [-1, 1, 1], JAW * [-1, 1, 1] + [-.02, .19, -.02], (-1, 0, 0))
    r.add("feeler", "head", (0, .335, .212), (0, .44, .19))
    r.add("abdomen", "body", (0, -.07, .30), (0, -.25, .29))
    r.add("abdomen_tip", "abdomen", (0, -.25, .29), (0, -.45, .30))
    r.add("sac", "abdomen", (0, -.20, .28), (0, -.20, .13), (0, 1, 0))
    up = V(0, 0, 1)
    for k in HIPS:
        J, u = solve_leg(HIPS[k], FEET[k], up)
        par = "body"
        for s, a, b, d in zip(SEGS, J[:-1], J[1:], dorsals(J, u, up)):
            r.add(f"{s}{k}", par, a, b, d)
            par = f"{s}{k}"
    for s, k in ((1, "r"), (-1, "l")):
        S = SHOULDER * [s, 1, 1]
        E = S + ARM[0] * unit([s * .55, .42, .72])
        W = E + ARM[1] * unit([s * .10, .80, .58])
        T = W + ARM[2] * unit([s * -.16, .66, -.73])
        r.add("arm_upper_" + k, "body", S, E, V(s * .5, -.8, .3))
        r.add("arm_fore_" + k, "arm_upper_" + k, E, W, V(0, -.1, 1))
        r.add("arm_scythe_" + k, "arm_fore_" + k, W, T, V(0, 1, .4))
    r.scaled = {"sac", "abdomen_tip", "body"}
    r.scaled = {"sac"}
    freeze(r)
    return r
