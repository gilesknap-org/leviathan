"""Build the host and the corpse: host.py [preview|model|anim|corpse|corpse_pose ...]"""
import os
import sys
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from lib import build
from lib.build import Piece, smoothstep
import human as U
import host_model as H
import host_rig as K

I = np.eye(4)


def claw_segments():
    from lib.sdf import Part
    from lib.anatomy import segment, talon
    a, b, c = K.CLAW
    return (lambda: segment(Part("claw1", .0018), a, .030, .039, .028, bow=.016, crest=2, spike=.036, seed=8),
            lambda: segment(Part("claw2", .0018), b, .028, .037, .025, bow=.018, crest=3, spike=.050, seed=13),
            lambda: talon(Part("claw3", .0018), c, .029, .072, serr=5, seed=9))


def pieces(rig):
    at = lambda b, o: (rig.rest_piece(b), o, b)
    hl = K.hand_frame(-1)
    df = K.dead_frame()
    c1, c2, c3 = claw_segments()
    chest = lambda v: 1 + .5 * smoothstep(.02, .10, v[:, 1]) * smoothstep(1.1, 1.2, v[:, 2])
    lr = lambda n: [at(n + "_r", "head"), at(n + "_l", "head")]
    return [
        Piece("body", H.body, 6400, [(I, "body", K.body_weights)], chest, H.body_relief, H.body_masks, chart=.24),
        Piece("hand_l", H.left_hand, 900, [(hl, "body", K.hand_weights("l", hl, K.CURL["host"]))], 1.35, H.hand_relief, H.hand_masks, chart=.10),
        Piece("head", H.head, 3000, [(I, "head", K.head_weights)], lambda v: 1.5 + .6 * smoothstep(.0, .06, v[:, 1]), H.head_relief, H.head_masks, chart=.12, fibre=H.strands,
              keep=lambda v: .35 * smoothstep(.02, .07, v[:, 1]) * smoothstep(1.6, 1.62, v[:, 2]) * smoothstep(1.84, 1.80, v[:, 2])),
        Piece("para", H.parasite, 3400, [(I, "head", K.para_weights)], 1.0, H.limb_relief, H.para_masks, chart=.15),
        Piece("claw1", c1, 200, lr("claw_upper"), 1.0, H.limb_relief),
        Piece("claw2", c2, 220, lr("claw_fore"), 1.0, H.limb_relief),
        Piece("claw3", c3, 180, lr("claw_tip"), 1.0, H.limb_relief),
        Piece("hook_upper", H.hook_upper, 700, [(I, "arm_hook", K.hook_weights)], 1.0, H.limb_relief, H.limb_masks, chart=.12),
        Piece("hook_fore", H.hook_fore, 480, [at("hook_fore", "arm_hook")], 1.0, H.limb_relief, H.limb_masks, chart=.12),
        Piece("hook_blade", H.hook_blade, 380, [at("hook_blade", "arm_hook")], 1.0, H.limb_relief, H.limb_masks, chart=.12),
        Piece("dead_hand", H.dead_hand, 640, [(df, "arm_hook", K.dead_weights)], 1.1, H.limb_relief, H.limb_masks, chart=.10),
    ]


MATS = ["cloth", "navy", "strip", "leather", "metal", "skin", "flesh", "hide", "bone", "gum", "hair", "chitin", "amber", "eye", "tooth", "eyeball", "shellhat", "glass"]
ATLAS = {"body": "host_body", "head": "host_parasite", "arm_hook": "host_parasite"}

if __name__ == "__main__":
    stages = sys.argv[sys.argv.index("--") + 1:]
    if "preview" in stages or "model" in stages:
        build.reset()
        U.suit_grid()
        rig = K.make()
        ps = pieces(rig)
        only = [s[5:] for s in stages if s.startswith("only=")]
        if only:
            ps = [p for p in ps if any(p.name.startswith(o) for o in only[0].split(","))]
        hm = build.sculpt(ps, MATS, 1.6)
        if "preview" in stages:
            c = (0, 0, .98)
            build.preview(ps, build.CACHE / "host_hi.jpg", [(20, 6, 5.6, c), (90, 4, 5.6, c), (160, 10, 5.6, c), (-20, 4, 1.9, (0, 0, 1.68)), (28, 6, 2.6, (.05, 0, 1.35)), (200, 14, 2.6, (0, -.1, 1.4))],
                          res=(430, 560), cols=3, scale=1.6, samples=10)
        if "model" in stages:
            objs = build.assemble(ps, hm, 2048, build.CACHE / "tex", "host", ATLAS, quality=86)
            arm = rig.build()
            build.attach(objs, arm)
            print(build.tri_count(objs), sum(build.tri_count(objs).values()))
            build.save("host")
    if "anim" in stages:
        import host_anim
        host_anim.run()
    if "corpse" in stages:
        import corpse
        corpse.model()
    if "corpse" in stages or "corpse_pose" in stages:
        import corpse
        corpse.pose()
