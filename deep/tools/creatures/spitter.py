"""Build the spitter: spitter.py [preview|model|anim ...]"""
import os
import sys
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from lib import build
from lib.build import Piece, smoothstep
import spitter_model as M
import spitter_rig as K
import skitter_model as S

I = np.eye(4)
MATS = ["flesh", "chitin", "bone", "gum", "amber", "eye", "skin", "cloth", "tooth", "hide", "ambersac"]


def pieces(rig):
    at = lambda b: (rig.rest_piece(b), "body", b)
    both = lambda b: [at(b + "_r"), at(b + "_l")]
    J = np.diag([K.JAW_SCALE] * 3 + [1.0])
    J[:3, 3] = M.JAW
    JL = np.diag([-1., 1, 1, 1]) @ J
    half = lambda p, n, w: M.big_relief(p, n, w) * .5
    return [
        Piece("body", M.body, 5000, [(I, "body", K.body_weights)], 1.0, M.body_relief, M.body_masks, chart=.26),
        Piece("ribs", M.ribs, 1400, [(I, "body", K.rib_weights)], 1.0, lambda p, n, w: M.big_relief(p, n, w) * .6, M.ribs_masks, chart=.16),
        Piece("head", M.head, 2700, [(I, "body", K.head_weights)], 1.7, lambda p, n, w: M.big_relief(p, n, w) * .75, M.head_masks, chart=.15,
              keep=lambda v: .3 * smoothstep(.66, .76, v[:, 1])),
        Piece("jaw", S.mandible, 480, [(J, "body", "jaw_r"), (JL, "body", "jaw_l")], 1.6 * K.JAW_SCALE, half, S.jaw_masks, chart=.08),
        Piece("nozzle", M.nozzle, 320, [at("nozzle")], 1.2, None, None, chart=.07),
        Piece("fore", M.forearm, 620, both("forearm"), 1.0, M.big_relief, M.limb_masks, chart=.16),
        Piece("fist", M.fist, 600, both("fist"), 1.0, M.big_relief, M.limb_masks, chart=.14),
        Piece("shin", M.shin, 380, both("shin"), 1.0, M.big_relief, M.limb_masks, chart=.14),
        Piece("foot", M.foot, 460, both("foot"), 1.0, M.big_relief, M.limb_masks, chart=.12),
        Piece("sac", M.sac, 900, [(I, "sac", K.sac_weights)], 1.0, M.sac_relief, M.sac_masks, chart=.35),
    ]


if __name__ == "__main__":
    stages = sys.argv[sys.argv.index("--") + 1:]
    if "preview" in stages or "model" in stages:
        build.reset()
        rig = K.make()
        ps = pieces(rig)
        hm = build.sculpt(ps, MATS, 1.6)
        if "preview" in stages:
            c = (0, .05, .74)
            build.preview(ps, build.CACHE / "spitter_hi.jpg", [(32, 9, 5.4, c), (90, 5, 5.4, c), (0, 5, 4.6, c), (205, 24, 5.4, c), (24, 4, 2.3, (0, .55, .66)), (-50, 40, 3.6, c)],
                          res=(520, 480), cols=3, scale=1.6, samples=10, lens=60)
        if "model" in stages:
            objs = build.assemble(ps, hm, {"spitter": 2048, "spitter_sac": 1024}, build.CACHE / "tex", "spitter", {"sac": "spitter_sac"},
                                  emit={"spitter": 2.0, "spitter_sac": 1.6}, extrude=.008, quality=87)
            arm = rig.build()
            build.attach(objs, arm)
            print(build.tri_count(objs), sum(build.tri_count(objs).values()))
            build.save("spitter")
    if "anim" in stages:
        import spitter_anim
        spitter_anim.run()
