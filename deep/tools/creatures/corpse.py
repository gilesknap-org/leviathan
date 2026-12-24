"""corpse_miner.glb: the miner before anything wore him, dead in three poses. Static."""
import json
import numpy as np
import bpy
from lib import build, mesh, noise as nz
from lib.build import Piece, smoothstep
from lib.rig import R, V, Skin
from lib.sdf import Part
from lib.anatomy import chitin_relief
import human as U
from human import M, sm
import host_model as H
import host_rig as K
import host_anim as HA

GASH = U.blob((.075, .125, 1.23), (.045, .10, .115), .024, .05, 3)
SHIN = U.blob((-.115, .06, .40), (.05, .07, .10), .022, .05, 18)
SHOULDER_T = U.blob((-.20, .02, 1.46), (.055, .08, .05), .022, .05, 24)
TEARS = [GASH, SHIN, SHOULDER_T]


def body():
    p = Part("corpse_body", .0033, H.MATS)
    U.flesh_body(p, "skin", arms=(.45, .45))
    p.cut("ball", (.075, .115, 1.23), (.030, .050, .085), k=.012, mat="flesh")
    p.paint(lambda x: sm(-.005, .02, GASH(x)) * (x[:, 1] > 0), "flesh")
    H.ribs(p, 1, 1.18, 4)
    U.suit(p, TEARS)
    U.boots(p)
    U.belt(p)
    return p


def body_masks(o, n, w, cav):
    skin = w["skin"] + w["flesh"] + w["bone"]
    return dict(blood=np.clip(H.drips(o, TEARS) * .85, 0, 1) * (1 - .4 * skin), grime=.45 * sm(.8, .1, o[:, 2]) + .3 * sm(.02, -.12, o[:, 1]) + .22)


def head():
    p = Part("corpse_head", .0019, ["skin", "hair", "gum", "tooth", "eyeball", "shellhat", "metal", "glass", "leather"])
    U.face(p, "skin", 9)
    U.helmet(p)
    return p


def head_masks(o, n, w, cav):
    b, dark = H.mouth_masks(o, w, seed=23)
    side = H.runs(o, 1.735, .12, .007, 5) * sm(.040, .055, o[:, 0]) * sm(.10, .06, o[:, 1])
    flush, stubble, dirt = U.skin_zones(o)
    return dict(blood=np.maximum(b, side) * (1 - .7 * w["shellhat"]) * (1 - .7 * w["tooth"]), grime=np.maximum(w["skin"] * dirt + .4 * w["shellhat"] + .1, dark), flush=flush, stubble=stubble)


def hand_masks(o, n, w, cav):
    m = H.hand_masks(o, n, w, cav, K.CURL["corpse"])
    return {**m, "blood": m["blood"] * .45}


def hand():
    return U.hand("corpse_hand", curl=K.CURL["corpse"], length=.12)


def _arm(p, s, wrist, pole, roll=0):
    K.arm_to(p, s, V(wrist), V(pole))
    k = "r" if s > 0 else "l"
    p.set_world("hand_" + k, p.D["forearm_" + k])


def sit(p):
    """Back against a wall that is the plane y = -0.2; chin on chest."""
    HA.torso(p, y=0, z=-.86, hip=(16, 2, 0), sp=(-14, 4, 0), ch=(-13, 6, 3), nk=(-16, 5, 0), hd=(-22, 14, 10), jaw=6, base=0)
    HA.settle(p)
    K.leg_to(p, 1, V(.24, .84, .085), R(6, 0, -34), V(.3, .1, 1))
    K.leg_to(p, -1, V(-.20, .52, .095), R(0, 0, 14), V(-.25, .2, 1))
    _arm(p, 1, (.42, .16, .055), (.6, -.6, .5))
    _arm(p, -1, (-.10, .20, .20), (-.8, -.2, .3))


def prone(p):
    """Crawling away, one arm out ahead."""
    HA.torso(p, y=-.2, z=-.83, hip=(-88, 5, 0), sp=(5, 0, 6), ch=(8, 3, 5), nk=(8, 6, 10), hd=(6, 10, 36), jaw=6, base=0)
    HA.settle(p)
    K.leg_to(p, 1, V(.42, -.74, .085), R(-62, 0, -56), V(.9, .45, -.1))
    K.leg_to(p, -1, V(-.14, -1.02, .085), R(-70, 0, 22), V(-.7, 0, -.6))
    _arm(p, -1, (-.20, .98, .045), (-.9, .1, .25))
    _arm(p, 1, (.46, .22, .045), (.9, -.3, .2))


def back(p):
    """On his back, arm across the wound."""
    HA.torso(p, y=.0, z=-.80, hip=(86, 4, 0), sp=(3, 0, 5), ch=(4, 2, 6), nk=(4, 4, 6), hd=(6, 10, 32), jaw=12, base=0)
    HA.settle(p)
    K.leg_to(p, 1, V(.30, .88, .085), R(58, 0, -40), V(.5, 0, 1))
    K.leg_to(p, -1, V(-.24, .50, .095), R(4, 0, 22), V(-.55, .1, 1))
    _arm(p, 1, (.08, -.28, .285), (.9, .2, .25))
    _arm(p, -1, (-.70, -.72, .045), (-.4, -.3, .8))


def run():
    build.reset()
    U.suit_grid()
    rig = K.make(corpse=True)
    hr, hl = K.hand_frame(1), K.hand_frame(-1)
    ps = [
        Piece("corpse_body", body, 4300, [(np.eye(4), "miner", U.body_weights())], 1.0, H.body_relief, body_masks, chart=.24),
        Piece("corpse_head", head, 1900, [(np.eye(4), "miner", K.head_weights)], 1.8, H.head_relief_plain, head_masks, chart=.13, fibre=H.strands, keep=lambda v: .3 * smoothstep(.02, .07, v[:, 1])),
        Piece("corpse_hand", hand, 520, [(hr, "miner", K.hand_weights("r", hr, K.CURL["corpse"])), (hl, "miner", K.hand_weights("l", hl, K.CURL["corpse"]))], 1.3, lambda p, n, w: H.hand_relief(p, n, w, K.CURL["corpse"]), hand_masks, chart=.10),
    ]
    hm = build.sculpt(ps, H.MATS + ["hair", "tooth", "eyeball", "shellhat", "glass"], 1)
    objs = build.assemble(ps, hm, 2048, build.CACHE / "tex", "corpse_miner", quality=84)
    ob = objs["miner"]
    rig.build()
    skin = Skin(rig, [ob])
    HA.CTX["skin"] = skin
    limb = ("thigh", "shin", "foot", "toe", "upperarm", "forearm", "hand", "finger", "thumb")
    HA.CTX["trunk"] = skin.subset([b for b in rig.order if not b.startswith(limb)])
    for name, fn in (("corpse_sit", sit), ("corpse_prone", prone), ("corpse_back", back)):
        p = rig.pose()
        fn(p)
        p.fk()
        v = skin.at(p)
        print(name, "lowest", v[:, 2].min(), "bounds", v.min(0).round(2), v.max(0).round(2))
        me = ob.data.copy()
        me.vertices.foreach_set("co", v.astype(np.float32).ravel())
        me.update()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
    bpy.data.objects.remove(ob)
    bpy.data.objects.remove(rig.ob)
    (HA.OUT / "corpse_miner.json").write_text(json.dumps({
        "poses": {"corpse_sit": "slumped against a wall at Godot z = +0.2", "corpse_prone": "face down, reaching", "corpse_back": "on his back, hand over the wound"},
        "notes": "three separate meshes at the origin; show one"}, indent=1) + "\n")
    build.save("corpse")
    build.export(HA.OUT / "corpse_miner.glb")
