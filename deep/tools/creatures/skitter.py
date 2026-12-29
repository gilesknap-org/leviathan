"""Build the skitter: skitter.py [preview|model|anim ...]"""
import os
import sys
from pathlib import Path
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from lib import build, mesh, shell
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
    parts = [
        Piece("body", M.body, 9380, [(np.eye(4), "skitter", body_weights)], lambda v: 1 + .9 * smoothstep(.2, .3, v[:, 1]),
              M.relief, M.body_masks, chart=.12, presmooth=3, keep=lambda v: np.maximum(
                  .50 * smoothstep(.184, .30, v[:, 1]),
                  .51 * smoothstep(.34, .435, v[:, 2]))),
        Piece("jaw", M.mandible, 1360, [(J, "skitter", "jaw_r"), (JL, "skitter", "jaw_l")], 1.7, half, M.jaw_masks),
        Piece("coxa", M.coxa, 108, legs("coxa"), .8, half),
        Piece("femur", M.femur, 572, legs("femur"), 1.0, half),
        Piece("tibia", M.tibia, 369, legs("tibia"), 1.0, half),
        Piece("tarsus", M.tarsus, 205, legs("tarsus"), 1.0, half),
        Piece("arm1", M.arm_upper, 535, [at("arm_upper_r"), at("arm_upper_l")], 1.0, half),
        Piece("arm2", M.arm_fore, 656, [at("arm_fore_r"), at("arm_fore_l")], 1.0, half),
        Piece("arm3", M.arm_scythe, 676, [at("arm_scythe_r"), at("arm_scythe_l")], 1.0, half),
    ]
    for piece in parts[2:]:
        piece.fibre = mesh.axis_grain((0,0,0), (0,0,1), .17)
        piece.detail, piece.masks = shell.fluting, M.armour_masks
        piece.presmooth = 3
    parts[1].fibre = mesh.axis_grain((0,0,0), (0,1,0), .2)
    parts.append(Piece("bladder", M.bladder, 1590, [(np.eye(4), "skitter", body_weights)],
                       1.35, masks=M.sac_masks, chart=.18, presmooth=3))
    return parts


if __name__ == "__main__":
    stages = sys.argv[sys.argv.index("--") + 1:]
    passes = set(stages) & {"uv", "normal", "albedo", "orm", "emit", "finish"}
    if {"preview", "sculpt", "model", "inspect"} & set(stages) or passes:
        build.reset()
        rig = K.make()
        ps = pieces(rig)
        shell.install()
        hm = build.sculpt(ps, MATS, 1.6, shell.thickness, "skitter" if "cache" in stages else None)
        # Darken the pharynx behind the teeth. The same control drives the
        # mouth lining on the adult. Work on the displaced surface for a clean lip.
        me = ps[0].hi.data
        x, y, z = mesh.coords(me).T
        ring = np.hypot(x, (z-.249)*1.12)
        inside = smoothstep(.046, .029, ring) * smoothstep(.307,.338,y)
        mesh.put(me, "grime", inside)
        if "inspect" in stages:
            build.preview(ps, build.CACHE / "skitter_detail.jpg",
                          [(30, 12, .94, (0,.358,.274)), (54, 31, 1.25, (.23,.21,.35)),
                           (154, 27, 1.4, (0,-.20,.29)), (0, 42, 1.28, (0,.12,.34))],
                          res=(704,512), samples=6)
        if "preview" in stages:
            c = (0, .04, .27)
            build.preview(ps, build.CACHE / "skitter_hi.jpg", [(28, 14, 2.5, c), (90, 6, 2.5, c), (0, 5, 2.3, c), (205, 32, 2.5, c)])
        if "model" in stages or passes:
            objs = build.assemble(ps, hm, 2048, build.CACHE / "tex", "skitter", quality=96, extrude=.004, chart_margin=.0018, stages=passes)
            if not objs:
                sys.exit(0)
            # The upper vane folds towards the polished channel as it dries.
            # Fit the thin distal lip after projection. Leave every joint
            # and the volume of the sac alone, even at full leap extension.
            skin = objs["skitter"].data
            v = mesh.coords(skin)
            x,y,z = v.T
            high = smoothstep(.446,.568,z)*smoothstep(.235,.155,np.abs(x))*smoothstep(.20,.12,y)
            v[:,2] -= .031*high
            v[:,0] *= 1-.073*high
            skin.vertices.foreach_set("co",v.ravel())
            skin.update()
            arm = rig.build()
            build.attach(objs, arm)
            print(build.tri_count(objs))
            build.save("skitter")
    if "anim" in stages:
        import skitter_anim
        skitter_anim.run()
