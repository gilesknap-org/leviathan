"""Build the skitter: skitter.py [preview|model|anim ...]"""
import os
import sys
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from lib import build, mesh
from lib.build import Piece, smoothstep
import skitter_model as M
import skitter_rig as K

MATS = ["flesh", "chitin", "bone", "amber", "eye", "gum"]


def body_weights(p):
    y, z = p[:, 1], p[:, 2]
    head = smoothstep(.225, .305, y) * (1 - smoothstep(.305, .335, z + (y - .28) * .4) * .9)
    feel = smoothstep(.34, .42, y) * smoothstep(.225, .195, z)
    ab = smoothstep(-.03, -.115, y)
    tip = smoothstep(-.21, -.34, y) * smoothstep(.20, .33, z)
    sac = ab * smoothstep(.31, .21, z) * smoothstep(-.03, -.14, y)
    w = {"head": head * (1 - feel), "feeler": head * feel, "sac": sac * .8}
    r = ab * (1 - sac * .8)
    w["abdomen_tip"] = r * tip
    w["abdomen"] = r * (1 - tip)
    w["body"] = np.clip(1 - head - ab, 0, 1)
    return w


def pieces(rig):
    half = lambda p, n, w: M.relief(p, n, w, .5)
    at = lambda bone: (rig.rest_piece(bone), "skitter", bone)
    legs = lambda seg: [at(seg + k) for k in K.HIPS]
    J = np.eye(4)
    J[:3, 3] = K.JAW
    JL = np.diag([-1., 1, 1, 1]) @ J
    return [
        Piece("body", M.body, 4300, [(np.eye(4), "skitter", body_weights)], lambda v: 1 + .9 * smoothstep(.2, .3, v[:, 1]),
              M.relief, M.body_masks, chart=.12, keep=lambda v: .75 * smoothstep(.27, .33, v[:, 1]) * smoothstep(.2, .25, v[:, 2])),
        Piece("jaw", M.mandible, 420, [(J, "skitter", "jaw_r"), (JL, "skitter", "jaw_l")], 1.7, half, M.jaw_masks),
        Piece("coxa", M.coxa, 60, legs("coxa"), .8, half),
        Piece("femur", M.femur, 220, legs("femur"), 1.0, half),
        Piece("tibia", M.tibia, 180, legs("tibia"), 1.0, half),
        Piece("tarsus", M.tarsus, 110, legs("tarsus"), 1.0, half),
        Piece("arm1", M.arm_upper, 180, [at("arm_upper_r"), at("arm_upper_l")], 1.0, half),
        Piece("arm2", M.arm_fore, 220, [at("arm_fore_r"), at("arm_fore_l")], 1.0, half),
        Piece("arm3", M.arm_scythe, 220, [at("arm_scythe_r"), at("arm_scythe_l")], 1.0, half),
    ]


if __name__ == "__main__":
    stages = sys.argv[sys.argv.index("--") + 1:]
    if "preview" in stages or "model" in stages:
        build.reset()
        rig = K.make()
        ps = pieces(rig)
        hm = build.sculpt(ps, MATS, 1.6)
        if "preview" in stages:
            c = (0, .04, .27)
            build.preview(ps, build.CACHE / "skitter_hi.jpg", [(28, 14, 2.5, c), (90, 6, 2.5, c), (0, 5, 2.3, c), (205, 32, 2.5, c)])
        if "model" in stages:
            objs = build.assemble(ps, hm, 1024, build.CACHE / "tex", "skitter")
            arm = rig.build()
            build.attach(objs, arm)
            print(build.tri_count(objs))
            build.save("skitter")
    if "anim" in stages:
        import skitter_anim
        skitter_anim.run()
