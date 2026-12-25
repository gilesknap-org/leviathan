"""corpse_miner.glb: the miner before anything wore him, dead in three poses. Static."""
import json
import numpy as np
import bmesh
import bpy
from lib import build, mesh, noise as nz
from lib.build import Piece, smoothstep
from lib.rig import R, V, Skin, unit, axis_angle
from lib.sdf import Part
from lib.anatomy import chitin_relief
import human as U
from human import M, sm
import host_model as H
import host_rig as K
import host_anim as HA

GASH = U.blob((.075, .125, 1.23), (.045, .10, .115), .024, .05, 3)
SHIN = U.blob((-.115, .06, .41), (.042, .07, .078), .016, .05, 18)
SHOULDER_T = U.blob((-.20, .02, 1.46), (.055, .08, .05), .022, .05, 24)
SUIT_TRIS = 7600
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
    return dict(blood=np.clip(H.drips(o, TEARS) * .72, 0, 1) * (1 - .4 * skin), grime=.30 * sm(.8, .1, o[:, 2]) + .3 * sm(.02, -.12, o[:, 1]) + .22)


def head():
    p = Part("corpse_head", .0018, ["skin", "hair", "gum", "tooth", "eyeball"])
    U.face(p, "skin", 9)
    return p


def helmet():
    return U.helmet(Part("corpse_helmet", .0017, ["shellhat", "metal", "glass", "leather"]), worn=False)


def helmet_masks(o, n, w, cav):
    return dict(grime=.12 + .35 * w["shellhat"], blood=.7 * sm(.05, .25, nz.fbm(o, .05, 4, .6, 17)) * sm(-.02, -.07, o[:, 1]) * sm(.02, -.03, o[:, 0]))


def head_masks(o, n, w, cav):
    b, dark = H.mouth_masks(o, w, seed=23)
    side = H.runs(o, 1.735, .12, .007, 5) * sm(.040, .055, o[:, 0]) * sm(.10, .06, o[:, 1])
    flush, stubble, dirt = U.skin_zones(o)
    return dict(blood=np.maximum(b, side) * (1 - .7 * w["tooth"]), grime=np.maximum(w["skin"] * dirt + .1, dark), flush=flush, stubble=stubble)


def hand_masks(o, n, w, cav):
    m = H.hand_masks(o, n, w, cav, K.CURL["corpse"])
    return {**m, "blood": m["blood"] * .45}


def hand():
    return U.hand("corpse_hand", curl=K.CURL["corpse"], length=.12)


# Posing: every part that should touch the floor is solved against it.

TRUNK = ("hips", "spine", "chest", "clavicle_r", "clavicle_l")
X, Y, Z = np.eye(3)
_masks = {}


def low(p, bones):
    if bones not in _masks:
        _masks[bones] = HA.CTX["skin"].subset(list(bones))
    p.fk()
    return HA.CTX["skin"].low(p, _masks[bones])


def lay_trunk(p, press=.018):
    """Weight on the floor: flesh and cloth give a little."""
    p.loc["hips"] = p.loc["hips"] - [0, 0, low(p, TRUNK) + press]
    p.fk()


def lay_head(p, a0=-40, a1=40):
    """Swing the neck about the world's X axis until the head touches."""
    p.fk()
    D = p.D["neck"].copy()
    f = lambda a: (p.set_world("neck", axis_angle(X, a) @ D), low(p, ("head", "jaw")) + .004)[1]
    up = f(a1) > f(a0)
    for _ in range(18):
        m = (a0 + a1) / 2
        if (f(m) > 0) == up:
            a1 = m
        else:
            a0 = m
    f((a0 + a1) / 2)


def rest(p, do, at, bones, touch=.004):
    """Repeat a limb placement, moving its target up or down until the given bones touch the floor."""
    at = V(at)
    for _ in range(4):
        do(at)
        at = at - [0, 0, low(p, bones) + touch]


def leg(p, s, ankle, D, pole, touch=.004):
    k = "r" if s > 0 else "l"
    rest(p, lambda a: K.leg_to(p, s, a, D, V(pole)), ankle, ("foot_" + k, "toe_" + k), touch)


def palm(p, s, along, back):
    """Turn a hand so that it points along one direction with its back toward another."""
    m = K.hand_frame(s)[:3, :3]
    z = unit(V(along))
    x = V(back) - z * (V(back) @ z)
    x = unit(x)
    p.set_world("hand_" + ("r" if s > 0 else "l"), np.stack([x, np.cross(z, x) * (1 if s < 0 else -1), z], 1) @ m.T)


def arm(p, s, wrist, pole, along, back, floor=True):
    k = "r" if s > 0 else "l"

    def do(a):
        K.arm_to(p, s, a, V(pole))
        palm(p, s, along, back)
    if floor:
        rest(p, do, wrist, ("hand_" + k, "fingers_" + k, "fingertips_" + k, "thumb_" + k))
    else:
        do(V(wrist))


def hat(p, at, D):
    """The helmet on the ground."""
    p.fk()
    off = p.rig.b["helmet"]["head"] - p.rig.b["head"]["head"]
    p.set_world("helmet", D)
    for _ in range(2):
        p.loc["helmet"] = p.D["head"].T @ (V(at) - p.H["head"]) - off
        at = V(at) - [0, 0, low(p, ("helmet",))]


def sit(p):
    """Back against a wall that is the plane y = -0.2; head lolled back and to one side."""
    HA.torso(p, z=-.86, hip=(14, 2, 0), sp=(-8, 4, 0), ch=(-7, 5, 4), nk=(-6, 14, 8), hd=(-7, 20, 18), jaw=2, base=0)
    p.rot["helmet"] = R(6, 7, -9)
    lay_trunk(p)
    for _ in range(3):
        leg(p, 1, (.25, .82, .09), axis_angle(Y, 38) @ R(14, 0, -10), (.4, .1, 1))
        leg(p, -1, (-.20, .52, .095), R(0, 0, 14), (-.25, .2, 1))
        p.loc["hips"] = p.loc["hips"] - [0, 0, low(p, TRUNK + ("thigh_r", "thigh_l")) + .045]
    arm(p, 1, (.44, .20, .05), (.7, -.7, .2), (.35, .9, -.12), (.2, .0, -1))
    arm(p, -1, p.point("spine", (-.050, .188, 1.185)), (-.9, .1, -.1), (1, .10, .16), (0, 1, .25), floor=False)


def prone(p):
    """Crawling away, one arm out ahead, cheek on the floor. The helmet rolled off in front of him."""
    HA.torso(p, y=-.2, z=-.83, hip=(-88, 4, 0), sp=(1, 0, 5), ch=(1, 3, 4), nk=(-2, 4, 34), hd=(4, 8, 42), jaw=2, base=0)
    lay_trunk(p, .03)
    lay_head(p)
    leg(p, 1, (.45, -.70, .06), axis_angle(Y, -68) @ R(-100), (.9, .3, -.12))
    leg(p, -1, (-.17, -1.05, .06), axis_angle(Y, 60) @ R(-108), (-.5, 0, -.5))
    arm(p, -1, (-.36, .77, .04), (-.9, .1, -.25), (.12, 1, -.02), (0, -.1, 1))
    arm(p, 1, (.42, -.12, .04), (.9, .1, -.2), (.1, -1, .0), (.35, 0, -1))
    hat(p, (.27, .92, .1), R(0, 0, 35) @ R(0, 118, 0))


def back(p):
    """On his back, one hand on the wound, the other thrown wide."""
    HA.torso(p, z=-.80, hip=(87, 3, 0), sp=(1, 0, 4), ch=(2, 2, 5), nk=(3, 4, -14), hd=(5, 6, -26), jaw=2, base=0)
    lay_trunk(p, .022)
    lay_head(p)
    leg(p, 1, (.22, .86, .09), axis_angle(Y, 44) @ R(64), (.5, 0, 1))
    leg(p, -1, (-.24, .56, .095), R(2, -4, 20), (-.45, .1, 1))
    arm(p, 1, p.point("spine", (.13, .185, 1.19)), (.95, .1, -.1), (-1, .15, .12), (0, 0, 1), floor=False)
    arm(p, -1, (-.69, -.62, .04), (-.2, .9, -.2), (-.9, -.5, 0), (0, 0, -1))
    hat(p, (-.20, -1.10, .1), R(0, 0, 150) @ R(152, 12, 0))


POSES = (("corpse_sit", sit), ("corpse_prone", prone), ("corpse_back", back))
NOTES = {"corpse_sit": "slumped against a wall at Godot z = +0.2, helmet on", "corpse_prone": "face down, reaching; helmet on the floor ahead", "corpse_back": "on his back, hand on the wound; helmet above his head"}


def mush(tri, a, b, n=10):
    """Delta mush: smooth the posed skin, then put the rest shape's detail back in the turned frame. Takes the
    pinches and shark fins out of plain skinning."""
    e = np.unique(np.sort(np.vstack([tri[:, [0, 1]], tri[:, [1, 2]], tri[:, [2, 0]]]), 1), axis=0)
    i, j = np.r_[e[:, 0], e[:, 1]], np.r_[e[:, 1], e[:, 0]]
    deg = np.maximum(np.bincount(i, minlength=len(a)), 1)[:, None]
    gather = lambda x: np.stack([np.bincount(i, x[:, k], len(a)) for k in range(x.shape[1])], 1)

    def soft(v):
        for _ in range(n):
            v = .5 * v + .5 * gather(v[j]) / deg
        return v
    sa, sb = soft(a), soft(b)
    # Turn of each vertex's neighbourhood from rest to pose, spread over a few rings so it is well defined.
    C = gather(np.einsum("ni,nj->nij", sb[j] - sb[i], sa[j] - sa[i]).reshape(-1, 9))
    for _ in range(4):
        C = C + gather(C[j]) / deg
    U_, _, Vt = np.linalg.svd(C.reshape(-1, 3, 3))
    d = np.linalg.det(U_ @ Vt)
    U_[:, :, 2] *= d[:, None]
    return sb + np.einsum("nij,nj->ni", U_ @ Vt, a - sa)


def model():
    build.reset()
    U.suit_grid()
    K.make(corpse=True)
    c = K.CURL["corpse"]
    hr, hl = K.hand_frame(1), K.hand_frame(-1)
    ps = [
        Piece("corpse_body", body, SUIT_TRIS, [(np.eye(4), "miner", U.body_weights())], 1.0, H.body_relief, body_masks, chart=.24),
        Piece("corpse_head", head, 3000, [(np.eye(4), "miner", K.head_weights)], 1.8, H.head_relief_plain, head_masks, chart=.13, fibre=H.strands, keep=lambda v: .3 * smoothstep(.02, .07, v[:, 1])),
        Piece("corpse_helmet", helmet, 1500, [(np.eye(4), "miner", "helmet")], 1.1, lambda p, n, w: w["shellhat"] * nz.fbm(p, .03, 3, seed=2) * .0008, helmet_masks, chart=.13),
        Piece("corpse_hand", hand, 760, [(hr, "miner", K.hand_weights("r", hr, c)), (hl, "miner", K.hand_weights("l", hl, c))], 1.3, lambda p, n, w: H.hand_relief(p, n, w, c), hand_masks, chart=.10),
    ]
    hm = build.sculpt(ps, H.MATS + ["hair", "tooth", "eyeball", "shellhat", "glass"], 1)
    build.assemble(ps, hm, 2048, build.CACHE / "tex", "corpse_miner", quality=84)
    build.save("corpse")


def pose():
    build.load("corpse")
    rig = K.make(corpse=True)
    ob = bpy.data.objects["miner"]
    HA.CTX["skin"] = skin = Skin(rig, [ob])
    _masks.clear()
    # The skin's skirt under the collar is never seen, only ever pokes out when the neck bends.
    r = skin.v
    hid = (r[:, 2] < 1.538) | ((r[:, 2] < 1.562) & (np.hypot(r[:, 0], r[:, 1] + .02) > .078))
    hid &= skin.w[:, [rig.order.index(b) for b in ("neck", "chest")]].sum(1) > .99
    f = mesh.triangles(ob.data)
    n0 = f[:SUIT_TRIS].max() + 1    # the suit comes first
    skirt = hid[f].all(1) & (f.min(1) >= n0)
    # The body has a neck of its own, up inside the head's: it goes too.
    c = r[f].mean(1)
    skirt[:SUIT_TRIS] |= (c[:SUIT_TRIS, 2] > 1.535) & (np.hypot(c[:SUIT_TRIS, 0], c[:SUIT_TRIS, 1] + .02) < np.where(c[:SUIT_TRIS, 2] > 1.563, .2, .066))
    tri = mesh.triangles(ob.data)
    main = np.array(rig.order)[skin.w.argmax(1)]
    for name, fn in POSES:
        p = rig.pose()
        fn(p)
        p.fk()
        v = mush(tri, skin.v, skin.at(p))
        print(name, "bounds", v.min(0).round(2), v.max(0).round(2), "below floor (cm):", {str(b): round(float(v[main == b, 2].min() * 100), 1) for b in np.unique(main) if v[main == b, 2].min() < -.006})
        # Whatever presses into the floor spreads on it instead.
        v[:, 2] = np.where(v[:, 2] < .001, .001 + .02 * np.minimum(v[:, 2], 0), v[:, 2])
        me = ob.data.copy()
        me.vertices.foreach_set("co", v.astype(np.float32).ravel())
        me.update()
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.faces[i] for i in np.nonzero(skirt)[0]], context="FACES")
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
    n = len(ob.data.polygons) - int(skirt.sum())
    bpy.data.objects.remove(ob)
    (HA.OUT / "corpse_miner.json").write_text(json.dumps({"poses": NOTES, "tris_each": n, "notes": "three separate meshes at the origin; show one"}, indent=1) + "\n")
    build.export(HA.OUT / "corpse_miner.glb")
