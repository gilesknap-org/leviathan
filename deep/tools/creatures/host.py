"""Build the host and the corpse: host.py [preview|model|anim|corpse|corpse_pose ...]"""
import os
import sys
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from lib import build, mesh, shell
import miner
from lib.build import Piece, smoothstep
import human as U
import host_model as H
import host_rig as K

I = np.eye(4)


def claw_segments():
    a, b, c = K.CLAW
    return (lambda: shell.joint("claw1", a, .030, .039, .028, .016, 8, .036, 2),
            lambda: shell.joint("claw2", b, .028, .037, .025, .018, 13, .050, 3),
            lambda: shell.blade("claw3", c, .029, .072, 9))


def pieces(rig):
    at = lambda b, o: (rig.rest_piece(b), o, b)
    hl = K.hand_frame(-1)
    df = K.dead_frame()
    c1, c2, c3 = claw_segments()
    chest = lambda v: 1 + .5 * smoothstep(.02, .10, v[:, 1]) * smoothstep(1.1, 1.2, v[:, 2])
    lr = lambda n: [at(n + "_r", "head"), at(n + "_l", "head")]
    ps = [
        Piece("body", H.body, 22300, [(I, "body", K.body_weights)], chest, H.dressed_relief, H.body_masks, chart=.22, presmooth=2,
              keep=lambda v: .31 * smoothstep(.28,.11,v[:,2]) + .22 * np.exp(-((v[:,2]-1.055)/.051)**2)),
        Piece("hand_l", H.left_hand, 2950, [(hl, "body", K.hand_weights("l", hl, K.CURL["host"]))], 1.35, H.hand_relief, H.hand_masks, chart=.10),
        Piece("head", H.head, 11900, [(I, "head", K.head_weights)], lambda v: 1.35 + 1.15 * smoothstep(.0, .06, v[:, 1]), H.head_relief, H.head_masks, chart=.12, fibre=H.strands,
              keep=lambda v: .52 * smoothstep(.02, .07, v[:, 1]) * smoothstep(1.6, 1.62, v[:, 2]) * smoothstep(1.84, 1.80, v[:, 2])),
        Piece("para", H.parasite, 10000, [(I, "head", K.para_weights)], 1.0, H.limb_relief, H.para_masks, chart=.15, presmooth=2, keep=lambda v: .45*smoothstep(-.25,-.35,v[:,1])),
        Piece("claw1", c1, 690, lr("claw_upper"), 1.0, H.limb_relief),
        Piece("claw2", c2, 780, lr("claw_fore"), 1.0, H.limb_relief),
        Piece("claw3", c3, 650, lr("claw_tip"), 1.0, H.limb_relief),
        Piece("hook_upper", H.hook_upper, 1960, [(I, "arm_hook", K.hook_weights)], 1.0, H.limb_relief, H.limb_masks, chart=.12),
        Piece("hook_fore", H.hook_fore, 1450, [at("hook_fore", "arm_hook")], 1.0, H.limb_relief, H.limb_masks, chart=.12),
        Piece("hook_blade", H.hook_blade, 1570, [at("hook_blade", "arm_hook")], 1.0, H.limb_relief, H.limb_masks, chart=.12),
        Piece("dead_hand", H.dead_hand, 2660, [(df, "arm_hook", K.dead_weights)], 1.1, H.dead_relief, H.dead_masks, chart=.10),
    ]
    for part in ps[4:7] + ps[8:10]:
        part.fibre = mesh.axis_grain((0,0,0), (0,0,1), .19)
        part.masks, part.detail = H.hinge_masks, shell.fluting
        part.presmooth = 2
    return ps


MATS = ["cloth", "rubber", "navy", "strip", "leather", "metal", "skin", "flesh", "hide", "bone", "gum", "hair", "chitin", "amber", "eye", "tooth", "eyeball", "shellhat", "glass"]
ATLAS = {"body": "host_body", "head": "host_parasite", "arm_hook": "host_parasite"}

if __name__ == "__main__":
    stages = sys.argv[sys.argv.index("--") + 1:]
    passes = set(stages) & {"uv", "normal", "albedo", "orm", "emit", "finish"}
    atlas = next(("host_" + s[6:] for s in stages if s.startswith("atlas=")), None)
    if "drape" in stages:
        build.reset()
        U.suit_grid()
    if {"preview", "inspect", "tailoring", "sculpt", "model"} & set(stages) or passes:
        build.reset()
        shell.install()
        miner.install()
        rig = K.make()
        ps = pieces(rig)
        only = [s[5:] for s in stages if s.startswith("only=")]
        if only:
            ps = [p for p in ps if any(p.name.startswith(o) for o in only[0].split(","))]
        if atlas:
            ps = [p for p in ps if ATLAS[p.at[0][1]] == atlas]
        assert ps and (not passes or atlas and not only)
        hm = build.sculpt(ps, MATS, 1.6, shell.thickness, "host" if "cache" in stages else None)
        if "inspect" in stages:
            build.preview(ps, build.CACHE / "host_detail.jpg",
                          [(-13, 0, .92, (-.014,.035,1.699)), (37, 10, 1.16,(.01,.032,1.747)),
                           (-25, 9, 1.68,(0,.11,1.255)), (165, 12, 2.05,(0,-.17,1.33)),
                           (-48, 10, 1.25,(-.115,.11,.175)), (28, 8, 1.25,(.12,.06,.77))],
                          res=(620,512), samples=5, cols=2, scale=1.6)
        if "tailoring" in stages:
            build.preview(ps, build.CACHE / "host_tailoring.jpg",
                          [(5, -4, .53, (0,.076,1.675)), (52, 9, .82, (.015,.042,1.703)),
                           (-16, 14, 1.30, (0,.105,1.32)), (13, 13, 1.33, (.0,.112,.18)),
                           (-59, 7, 1.18, (-.50,.055,.925)), (45, -1, 1.56, (.36,.056,1.08))],
                          res=(560,480), samples=7, cols=2, scale=1.6)
        if "preview" in stages:
            c = (0, 0, .98)
            build.preview(ps, build.CACHE / "host_hi.jpg", [(20, 6, 5.6, c), (90, 4, 5.6, c), (160, 10, 5.6, c), (-20, 4, 1.9, (0, 0, 1.68)), (28, 6, 2.6, (.05, 0, 1.35)), (200, 14, 2.6, (0, -.1, 1.4))],
                          res=(430, 560), cols=3, scale=1.6, samples=10)
        if "model" in stages or passes:
            objs = build.assemble(ps, hm, 4096, build.CACHE / "tex", "host", ATLAS,
                                  quality=94, chart_margin=.00125, stages=passes, half=("orm","emit"))
            if passes and objs:
                build.write_objects(build.CACHE / (atlas + "_game.blend"), objs.values())
            elif objs:
                build.attach(objs, rig.build())
                build.save("host")
    if "join" in stages:
        build.reset()
        rig = K.make()
        objs = {o.name: o for tag in sorted(set(ATLAS.values()))
                for o in build.read_objects(build.CACHE / (tag + "_game.blend"))}
        assert objs.keys() == ATLAS.keys(), objs
        # Library appends give the second atlas a suffixed duplicate of
        # the node group the glTF exporter uses to find the AO socket.
        import bpy
        group = bpy.data.node_groups["glTF Material Output"]
        for other in list(bpy.data.node_groups):
            if other.name.startswith(group.name + "."):
                other.user_remap(group)
        build.attach(objs, rig.build())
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
