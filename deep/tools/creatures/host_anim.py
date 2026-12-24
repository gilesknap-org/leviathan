"""Host animation: a body being worn. The parasite leads, the man follows."""
import math
from pathlib import Path
import numpy as np
import bpy
from lib import build
from lib.rig import R, V, Key, Skin, wob, twitch, unit, axis_angle
from lib.clip import Clips, stance
import human as U
import host_model as H
import host_rig as K
from human import M

OUT = Path(__file__).resolve().parents[2] / "game/models/creatures"
CTX = {}
BASE = dict(hip=(-5, 3, 0), sp=(-9, 4, 3), ch=(-13, 3, 4), nk=(4, -5, -3), hd=(14, -9, -4))


def torso(p, x=0, y=0, z=0, hip=(0, 0, 0), sp=(0, 0, 0), ch=(0, 0, 0), nk=(0, 0, 0), hd=(0, 0, 0), jaw=0, base=1.0):
    """Offsets on top of the slumped base posture; angles are (pitch, roll, yaw)."""
    p.loc["hips"] = V(x, y, z)
    for b, v in (("hips", hip), ("spine", sp), ("chest", ch), ("neck", nk), ("head", hd)):
        a = V(BASE[{"hips": "hip", "spine": "sp", "chest": "ch", "neck": "nk", "head": "hd"}[b]]) * base + V(v)
        p.rot[b] = R(*a)
    p.rot["jaw"] = R(-jaw, 0, 0)


def left_arm(p, fwd=0, out=0, twist=0, elbow=22, wrist=0, grip=0, shrug=0):
    p.rot["clavicle_l"] = R(0, shrug, 0)
    p.rot["upperarm_l"] = R(fwd, out - 22, twist)
    p.rot["forearm_l"] = K.flex(M(U.UPPER, -1), elbow)
    ax = K.hand_frame(-1)[:3, 1]
    p.rot["hand_l"] = axis_angle(ax, wrist)
    p.rot["fingers_l"] = axis_angle(ax, grip)
    p.rot["fingertips_l"] = axis_angle(ax, grip * .8)
    p.rot["thumb_l"] = axis_angle(ax, grip * .4)


def hook(p, fwd=0, out=0, twist=0, elbow=18, blade=0, shrug=0):
    """blade > 0 folds the sickle toward the forearm, < 0 opens it."""
    p.rot["clavicle_r"] = R(0, -shrug, 0)
    p.rot["upperarm_r"] = R(fwd, 18 - out, twist)
    p.rot["hook_fore"] = K.flex(U.UPPER, elbow)
    p.rot["hook_blade"] = K.flex(H.HOOK_DIR, blade)


def claws(p, lift=0, spread=0, curl=0, skew=0):
    """The parasite's free limbs over the shoulders."""
    for s, k in K.SIDES:
        l = lift + s * skew
        p.rot["claw_upper_" + k] = R(l, 0, -s * spread)
        p.rot["claw_fore_" + k] = R(l * .4, 0, -s * spread * .4)
        p.rot["claw_tip_" + k] = R(-curl, 0, 0)


def para(p, pitch=0, yaw=0):
    p.rot["parasite"] = R(pitch, 0, yaw)


def planted(p, ly=0, ry=0, lx=.02, rx=.03, lyaw=10, ryaw=-16):
    K.leg(p, -1, (-lx, ly, 0), yaw=lyaw)
    K.leg(p, 1, (rx, ry, 0), yaw=ryaw)


def settle(p, contact=1.0, mask="trunk", loc="hips"):
    """Keep the trunk out of the floor; contact 1 also rests it on the floor."""
    p.fk()
    low = CTX["skin"].low(p, CTX[mask])
    p.loc[loc] = p.loc[loc] + [0, 0, max(-low, 0) - max(low, 0) * contact]
    p.fk()


def off_floor(p):
    """No arm, blade or claw goes through the ground: each segment is tipped up just enough."""
    p.fk()
    for bone, low in (("upperarm_r", .06), ("hook_fore", .06), ("hook_blade", -.02), ("deadhand", .03), ("deadhand_tip", .02), ("upperarm_l", .05), ("forearm_l", .035), ("hand_l", .02),
                      ("claw_upper_r", .04), ("claw_fore_r", .03), ("claw_tip_r", -.03), ("claw_upper_l", .04), ("claw_fore_l", .03), ("claw_tip_l", -.03)):
        b = p.rig.b[bone]
        r = b["tail"] - b["head"]
        n = float(np.linalg.norm(r))
        d = p.D[bone] @ (r / n)
        need = float(np.clip((low - p.H[bone][2]) / n, -1, .95))
        if d[2] >= need:
            continue
        h = V(d[0], d[1], 0)
        e = h / (np.linalg.norm(h) + 1e-9) * math.sqrt(1 - need ** 2) + V(0, 0, need)
        ax = np.cross(d, e)
        k = np.linalg.norm(ax)
        if k > 1e-6:
            p.set_world(bone, axis_angle(ax / k, math.degrees(math.atan2(k, float(d @ e)))) @ p.D[bone])
            p.fk()


def blend(a, b, t):
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


SOFT = [(["deadhand", "deadhand_tip"], dict(freq=1.5, damp=.16, limit=50)),
        (["claw_upper_r", "claw_fore_r", "claw_tip_r"], dict(freq=3.4, damp=.32, limit=12)),
        (["claw_upper_l", "claw_fore_l", "claw_tip_l"], dict(freq=3.0, damp=.32, limit=12)),
        (["jaw"], dict(freq=3.2, damp=.2, limit=10)),
        (["fingers_l"], dict(freq=4, damp=.3, limit=14))]


def turn(a, b, u):
    """Rotation part of the way from a to b."""
    from mathutils import Matrix
    qa, qb = (Matrix(m.tolist()).to_quaternion() for m in (a, b))
    return np.array(qa.slerp(qb, float(u)).to_matrix())


def fallen(s):
    """A foot lying on its side behind a man on his face."""
    return axis_angle(V(0, 1, 0), -62 if s > 0 else 58) @ R(-100, 0, 0)


FLAT = dict(sp=(2, 0, 5), ch=(1, 0, 4), nk=(-21, 8, 14), hd=(-6, 14, 44))   # face down: the head hangs to the floor


def prone(p, t=0.0, L=1.0, breath=0.0, tw=0.0):
    """Face down, one arm under him, head wrung to the side."""
    torso(p, x=.02, y=-.34, z=-.83, hip=(-88, 4, 0), jaw=10, base=0, **{**FLAT, "sp": V(FLAT["sp"]) + [breath, 0, 0], "ch": V(FLAT["ch"]) + [breath, 0, 0]})
    para(p, 2 * breath)
    settle(p, mask="torso")
    K.leg_to(p, 1, V(.20, -1.16, .065), fallen(1), V(.75, .0, -.55))
    K.leg_to(p, -1, V(-.33, -1.02, .065), fallen(-1), V(-.95, .25, -.25))
    p.set_world("toe_r", fallen(1))
    p.set_world("toe_l", fallen(-1))
    p.rot["clavicle_l"] = R(0, 0, 0)
    K.arm_to(p, -1, V(-.50, -.08, .045), V(-1, .2, .0))
    p.set_world("hand_l", p.D["forearm_l"])
    K.hook_to(p, V(.62, .02, .075), V(.35, .93, -.03), V(.3, -.4, .9), V(.8, -.3, .4))
    p.rot["deadhand"] = R(0, 0, 0)
    claws(p, lift=-38 + 3 * tw, spread=26, curl=6 + 10 * tw)


def run():
    build.load("host")
    rig = K.make()
    objs = {n: bpy.data.objects[n] for n in ("body", "head", "arm_hook")}
    bpy.data.objects.remove(bpy.data.objects["Host"])
    rig.build()
    for o in objs.values():
        o.modifiers.clear()
    build.attach(objs, rig.ob)
    c = Clips(rig, Skin(rig, list(objs.values())))
    CTX["skin"] = c.skin
    add = c.add
    c.add = lambda name, L, fn, *a, **k: add(name, L, lambda t, p: (fn(t, p), off_floor(p)), *a, **k)
    legs = ("thigh", "shin", "foot", "toe")
    arms = ("upperarm", "forearm", "hand", "finger", "thumb", "hook", "deadhand", "claw")
    CTX["trunk"] = c.skin.subset([b for b in rig.order if not b.startswith(legs + arms)])

    CTX["torso"] = c.skin.subset(["hips", "spine", "chest", "clavicle_r", "clavicle_l"])

    # idle: slack, upright only because something is holding him up -----------
    L = 4.0

    def idle(t, p):
        br = wob(t, L, 2)
        sw = Key((0, 0), (1.3, 1), (2.9, -.9), (L, 0))(t)
        jerk = Key((0, 0), (2.02, 0), (2.08, 1, "out"), (2.16, -.5), (2.26, .35), (2.5, 0), (L, 0))(t)
        tw = twitch(t, L, 6, 4)
        torso(p, x=.028 * sw, y=.008 * br, z=-.055 - .008 * br - .02 * abs(jerk), hip=(2 * br * .4, 2.0 * sw, 3 * sw), sp=(1.6 * br, -2.5 * sw, 2 * sw), ch=(2.6 * br + 7 * jerk, -3 * sw + 5 * jerk, -3 * sw),
              nk=(-3 * br - 6 * jerk, 3 * sw, 4 * tw), hd=(-3 * br + 5 * wob(t, L, 1, .3) - 14 * jerk, -5 * sw + 16 * jerk, 7 * sw + 11 * tw + 24 * jerk), jaw=4 + 4 * br + 13 * abs(jerk))
        para(p, 3.0 * wob(t, L, 4), 2 * tw)
        left_arm(p, fwd=4 + 4 * sw + 12 * max(jerk, 0), out=3 + 2 * br, elbow=24 + 5 * br + 16 * jerk, wrist=-8, grip=10 * wob(t, L, 1, .1) + 30 * max(0, twitch(t, L, 17, 4)))
        hook(p, fwd=-3 + 3 * sw, out=5, elbow=10 + 3 * br + 14 * jerk, blade=8 * twitch(t, L, 11, 3) + 5 * br)
        claws(p, lift=6 * wob(t, L, 2, .1) + 10 * twitch(t, L, 23, 5), spread=5 * wob(t, L, 1, .2), curl=9 * wob(t, L, 2, .35) + 18 * twitch(t, L, 31, 5), skew=6 * wob(t, L, 1))
        planted(p, ly=.10, ry=-.08)
    c.add("idle", L, idle, True, SOFT)

    # walk: the left leg steps, the right leg is dragged ------------------------
    T, sp = 38 / 30, 1.0
    dl, dr = .60, .66

    def cycle(ph, duty, stride, lift, heel, drag=0.0):
        """Foot offset and pitch through one step."""
        ph %= 1
        y, z = stance(ph, duty, stride, lift)
        pitch = Key((0, heel), (.10 * duty, 0, "out"), (.55 * duty, 0), (duty, -38 + 8 * drag, "in"), (duty + (1 - duty) * .30, -46 + 6 * drag, "out"),
                    (duty + (1 - duty) * .75, heel * .7 - 14 * drag), (1, heel))(ph)
        return y, z, pitch

    def walk(t, p):
        ph = t / T
        a = 2 * math.pi * ph
        # Weight falls on the left foot just after its plant at phase 0.
        load = math.cos(a - .9)
        drop = -.030 * math.cos(2 * a - .7) - .022 * max(0, math.cos(a - math.pi - .7))
        torso(p, x=-.040 * load, y=.02 * math.sin(2 * a), z=-.085 + drop, hip=(-3 + 3 * math.sin(2 * a), 5 * load, 9 * math.cos(a)), sp=(-4 + 2.5 * math.sin(2 * a - .5), -5 * load, -6 * math.cos(a - .2)),
              ch=(-5 + 4.5 * math.sin(2 * a - 1.0), -5 * math.cos(a - 1.3), -10 * math.cos(a - .45)), nk=(3 - 4 * math.sin(2 * a - 1.4), 4 * load, 4 * math.cos(a)),
              hd=(3 - 7 * math.sin(2 * a - 1.9), 9 * math.cos(a - 1.9), 6 * math.cos(a - .6)), jaw=7 + 5 * math.sin(2 * a - 2))
        para(p, 3 * math.sin(2 * a - 1.5), 3 * math.cos(a))
        left_arm(p, fwd=8 - 17 * math.cos(a - .5), out=4, elbow=26 - 9 * math.cos(a - 1.1), wrist=-10 - 8 * math.cos(a - 1.5), grip=8)
        hook(p, fwd=-2 + 10 * math.cos(a - .6), out=6, elbow=12 + 8 * math.cos(a - 1.2), blade=8 * math.cos(a - 1.7))
        claws(p, lift=7 * math.sin(2 * a - 1.2), spread=4 * math.cos(a), curl=8 * math.sin(2 * a - 2), skew=5 * math.cos(a - .8))
        y, z, k = cycle(ph, dl, sp * dl * T, .085, 13)
        K.leg(p, -1, (.012, y + .03, z), pitch=k, yaw=9)
        y, z, k = cycle(ph + .5, dr, sp * dr * T, .030, 3, 1)
        K.leg(p, 1, (.030, y - .03, z), pitch=k, yaw=-22 - 8 * (z > 0), out=.35)
    c.add("walk", T, walk, True, SOFT, speed=sp)

    # run: a lurching sprint, thrown forward, one long stride and one short -----
    T3, sp3 = 18 / 30, 5.0
    d3 = .25

    def running(t, p):
        ph = t / T3
        a = 2 * math.pi * ph
        left, right = math.cos(a - .75), math.cos(a - math.pi - .75)
        torso(p, x=-.035 * left, y=.05, z=-.115 - .050 * math.cos(2 * a - 1.5) - .030 * max(0, right), hip=(-15 + 5 * math.sin(2 * a), 6 * left, 14 * math.cos(a)), sp=(-10 + 5 * math.sin(2 * a - .5), -5 * left, -9 * math.cos(a - .15)),
              ch=(-10 + 7 * math.sin(2 * a - .9), -8 * math.cos(a - 1.0), -15 * math.cos(a - .3)), nk=(14 - 5 * math.sin(2 * a - 1.2), 5 * left, 6 * math.cos(a)),
              hd=(20 - 9 * math.sin(2 * a - 1.6), 11 * math.cos(a - 1.5), 9 * math.cos(a - .4)), jaw=17 + 7 * math.sin(2 * a - 1.8))
        para(p, 5 * math.sin(2 * a - 1.2), 4 * math.cos(a))
        left_arm(p, fwd=58 - 30 * math.cos(a - .4), out=13, elbow=52 - 24 * math.cos(a - 1.0), wrist=-26 - 12 * math.cos(a - 1.3), grip=-14, shrug=4)
        hook(p, fwd=-26 + 24 * math.cos(a - .5), out=22, elbow=20 + 16 * math.cos(a - 1.2), blade=-10 + 14 * math.cos(a - 1.6), shrug=5)
        claws(p, lift=14 + 12 * math.sin(2 * a - .9), spread=10 + 5 * math.cos(a), curl=-8 + 14 * math.sin(2 * a - 1.7), skew=8 * math.cos(a - .6))
        for s, off, lift in ((-1, 0, .27), (1, .5, .20)):
            f = (ph + off) % 1
            y, z = stance(f, d3, sp3 * d3 * T3, lift)
            k = Key((0, 5), (.05, 0), (.45 * d3, -4), (d3, -44, "in"), (d3 + .22, -74, "out"), (d3 + .50, -28), (1, 5))(f)
            K.leg(p, s, (s * -.015, y + .05, z), pitch=k, yaw=6 if s < 0 else -15, out=.1 if s < 0 else .3)
    c.add("run", T3, running, True, SOFT, speed=sp3)

    # alert: the head goes up last; the parasite unfolds first ------------------
    L = 1.6

    def alert(t, p):
        pr = Key((0, 0), (.22, 1, "out"), (1.15, 1), (L, 0))(t)
        up = Key((0, 0), (.16, -.35, "out"), (.30, -.3), (.62, 1.08, "out"), (.80, 1), (1.18, .95), (L, 0))(t)
        snap = Key((0, 0), (.44, -.25), (.56, 1.15, "in"), (.68, 1), (1.2, 1), (L, 0))(t)
        howl = Key((.52, 0), (.66, 1, "out"), (1.12, .9), (1.32, 0))(t)
        sh = howl * math.sin(t * 84)
        torso(p, y=-.03 * up, z=-.055 + .045 * up, hip=(8 * up, 0, 6 * up), sp=(10 * up + sh, -3 * up, 2 * up), ch=(17 * up + 1.5 * sh, -4 * up, 5 * sh * .4),
              nk=(6 * snap, 4 * snap, 0), hd=(20 * snap - 8 * min(up, 0) + 2 * sh, 7 * snap, 5 * snap + 3 * sh), jaw=4 + 24 * howl + 3 * sh)
        para(p, 7 * pr + 2 * sh)
        d = Key((0, 0), (.30, .1), (.66, 1.1, "out"), (.8, 1), (1.2, .95), (L, 0))(t)
        left_arm(p, fwd=4 + 20 * d, out=3 + 32 * d, elbow=24 + 46 * d, wrist=-8 - 26 * d, grip=-18 * d + 4 * sh, shrug=7 * d)
        hook(p, fwd=-3 + 24 * d, out=5 + 34 * d, elbow=10 + 34 * d, blade=-20 * d + 3 * sh, shrug=9 * d)
        claws(p, lift=30 * pr + 3 * sh, spread=26 * pr, curl=-30 * pr + 6 * sh)
        planted(p, ly=.10 + .03 * up, ry=-.08)
    c.add("alert", L, alert, False, SOFT)

    # attack_a: backhand sweep of the hook, right to left -----------------------
    L = 1.2

    def swipe(t, p):
        w = Key((0, 0), (.34, 1, "out"), (.42, 1.05), (.60, 0, "in"), (L, 0))(t)
        s = Key((0, 0), (.42, 0), (.54, .62, "in"), (.64, 1.08, "l"), (.78, 1, "out"), (.90, .85), (L, 0))(t)
        torso(p, x=.05 * w - .05 * s, y=-.06 * w + .19 * s, z=-.055 - .035 * w - .075 * s, hip=(4 * w - 8 * s, 6 * w - 5 * s, -24 * w + 22 * s), sp=(3 * w - 7 * s, 4 * w, -16 * w + 18 * s),
              ch=(6 * w - 13 * s, 10 * w - 12 * s, -22 * w + 30 * s), nk=(0, -4 * w, 16 * w - 16 * s), hd=(3 * w + 9 * s, -8 * w + 6 * s, 26 * w - 26 * s), jaw=4 + 16 * w + 12 * s)
        para(p, 4 * w - 5 * s, 6 * w - 6 * s)
        hook(p, fwd=Key((0, -3), (.36, 26, "out"), (.44, 30), (.60, 76, "in"), (.76, 62), (L, -3))(t), out=5 + 74 * w - 8 * s, twist=-24 * w + 50 * s,
             elbow=Key((0, 10), (.36, 66, "out"), (.44, 70), (.62, 10, "in"), (.8, 24), (L, 10))(t), blade=Key((0, 0), (.36, 26), (.46, 28), (.60, -34, "in"), (.8, -6), (L, 0))(t), shrug=14 * w - 4 * s)
        left_arm(p, fwd=4 + 26 * w - 34 * s, out=3 + 18 * w + 20 * s, elbow=24 + 36 * w - 4 * s, wrist=-8 - 12 * w, grip=-10 * w)
        claws(p, lift=16 * w + 4 * s, spread=12 * w, curl=-16 * w + 20 * s, skew=-6 * w + 8 * s)
        st = Key((0, 0), (.36, 0), (.56, 1, "out"), (.90, 1), (1.10, 0))(t)
        hop = math.sin(math.pi * np.clip((t - .36) / .20, 0, 1)) + .8 * math.sin(math.pi * np.clip((t - .90) / .20, 0, 1))
        K.leg(p, -1, (-.02, .10 + .26 * st, .07 * hop), yaw=10, pitch=10 * hop * (t < .6))
        K.leg(p, 1, (.03, -.08, 0), yaw=-16 + 10 * s, pitch=-24 * s)
    c.add("attack_a", L, swipe, False, SOFT, contact=.60, reach=1.55)

    # attack_b: both arms and the claws hauled up overhead, then he falls on you --
    L = 1.55

    def slam(t, p):
        w = Key((0, 0), (.46, 1, "out"), (.62, 1.06), (.80, 0, "in"), (L, 0))(t)
        s = Key((0, 0), (.62, 0), (.80, 1.05, "in"), (.90, 1, "out"), (1.08, .96), (L, 0))(t)
        q = .5 * math.sin(t * 70) * Key((.40, 0), (.55, 1), (.64, 0))(t)
        torso(p, y=-.12 * w + .34 * s, z=-.055 - .03 * w - .20 * s, hip=(11 * w - 24 * s, 0, 0), sp=(14 * w - 19 * s + q, -2 * s, 0), ch=(20 * w - 24 * s + q, 0, -4 * s), nk=(-4 * w + 14 * s, 2 * w, 0),
              hd=(4 * w + 18 * s, 6 * w, 4 * w), jaw=4 + 22 * w + 9 * s + 2 * q)
        para(p, 9 * w - 9 * s)
        hook(p, fwd=Key((0, -3), (.24, 22), (.50, 154, "out"), (.62, 160), (.80, 64, "in"), (.92, 50, "out"), (1.12, 48), (L, -3))(t), out=5 + 15 * w + 4 * s,
             elbow=Key((0, 10), (.50, 62, "out"), (.62, 66), (.80, 8, "in"), (.95, 20), (L, 10))(t), blade=Key((0, 0), (.50, 24), (.62, 30), (.80, -26, "in"), (1.0, -10), (L, 0))(t), shrug=16 * w)
        left_arm(p, fwd=Key((0, 4), (.24, 20), (.54, 140, "out"), (.62, 146), (.82, 60, "in"), (.95, 44, "out"), (1.12, 44), (L, 4))(t), out=3 + 12 * w + 6 * s,
                 elbow=Key((0, 24), (.52, 62, "out"), (.62, 66), (.82, 14, "in"), (1.0, 32), (L, 24))(t), wrist=-8 - 20 * w + 8 * s, grip=-18 * w + 22 * s, shrug=12 * w)
        claws(p, lift=30 * w - 14 * s, spread=18 * w - 6 * s, curl=-34 * w + 34 * s)
        st = Key((0, 0), (.60, 0), (.79, 1, "out"), (1.16, 1), (1.42, 0))(t)
        hop = math.sin(math.pi * np.clip((t - .60) / .19, 0, 1)) + .7 * math.sin(math.pi * np.clip((t - 1.16) / .26, 0, 1))
        K.leg(p, -1, (-.03, .10 + .44 * st, .10 * hop), yaw=9, pitch=12 * hop * (t < .8))
        K.leg(p, 1, (.03, -.08 + .04 * st, 0), yaw=-14, pitch=-38 * s - 10 * w)
    c.add("attack_b", L, slam, False, SOFT, contact=.80, reach=1.75)

    # hit: struck in the shoulder ------------------------------------------------
    L = .47

    def hit(t, p):
        a = Key((0, 0), (.07, 1, "out"), (.20, .55), (.33, -.15), (L, 0))(t)
        b = Key((0, 0), (.11, 1, "out"), (.26, .4), (.38, -.12), (L, 0))(t)
        torso(p, x=.02 * a, y=-.085 * a, z=-.055 - .03 * a, hip=(6 * a, 3 * a, 10 * a), sp=(10 * a, 4 * a, 12 * a), ch=(16 * a, 8 * a, 22 * a), nk=(-10 * b, 6 * b, -12 * b), hd=(-24 * b, 16 * b, -22 * b), jaw=4 + 22 * abs(b))
        para(p, 8 * a)
        left_arm(p, fwd=4 + 42 * b, out=3 + 26 * a, elbow=24 + 34 * b, wrist=-8 - 20 * b, grip=-12 * b)
        hook(p, fwd=-3 - 24 * a, out=5 + 24 * a, elbow=10 + 26 * b, blade=-16 * b)
        claws(p, lift=22 * a, spread=20 * a, curl=-26 * b)
        K.leg(p, -1, (-.02, .10, 0), yaw=10, pitch=9 * max(a, 0))
        K.leg(p, 1, (.03, -.08 - .05 * max(b, 0), .02 * max(b, 0)), yaw=-16)
    c.add("hit", L, hit, False, SOFT)

    # stagger: driven back three steps, folds, is hauled upright again ------------
    L = 1.5

    def stagger(t, p):
        a = Key((0, 0), (.10, 1, "out"), (.34, .8), (.60, .3), (1.05, -.1), (L, 0))(t)
        f = Key((0, 0), (.22, 0), (.62, 1), (.92, .95), (1.28, .1), (L, 0))(t)
        haul = Key((.86, 0), (1.04, 1, "out"), (1.34, 0))(t)
        torso(p, x=.05 * math.sin(t * 8) * f, y=Key((0, 0), (.34, -.20, "out"), (.70, -.26), (1.0, -.22), (L, 0))(t), z=-.055 - .05 * a - .15 * f, hip=(12 * a - 15 * f, 6 * a, 12 * a), sp=(15 * a - 14 * f, -5 * f, 6 * a),
              ch=(20 * a - 19 * f + 10 * haul, 8 * a - 6 * f, 14 * a), nk=(-8 * a - 9 * f, 0, 0), hd=(-22 * a - 15 * f - 18 * haul, 13 * a + 8 * f, -15 * a + 8 * f), jaw=4 + 20 * a + 9 * f)
        para(p, 9 * a + 9 * haul)
        left_arm(p, fwd=4 + 56 * a + 14 * f, out=3 + 42 * a, elbow=24 + 24 * a - 10 * f, wrist=-8 - 24 * a, grip=-14 * a + 10 * f)
        hook(p, fwd=-3 + 30 * a + 18 * f, out=5 + 46 * a + 6 * f, elbow=10 + 20 * a, blade=-20 * a)
        claws(p, lift=26 * a + 24 * haul - 10 * f, spread=26 * a + 14 * haul, curl=-26 * a - 26 * haul + 12 * f)

        def step(s, t0, y0, t1, y1, t2, y2, x):
            y = Key((0, 0), (t0, 0), (t0 + .20, y0), (t1, y0), (t1 + .24, y1), (t2, y1), (t2 + .24, y2), (L, y2))(t)
            h = sum(math.sin(math.pi * np.clip((t - q) / d, 0, 1)) for q, d in ((t0, .20), (t1, .24), (t2, .24)))
            return x, y, .065 * h
        x, y, z = step(1, .03, -.30, .55, -.42, 1.12, 0, .05)
        K.leg(p, 1, (.03 + x * (z > 0), -.08 + y, z), yaw=-16, pitch=-14 * (z > .01), out=.3)
        x, y, z = step(-1, .26, -.40, .80, -.40, 1.02, 0, .03)
        K.leg(p, -1, (-.02 - x * (z > 0), .10 + y, z), yaw=10, pitch=-14 * (z > .01) + 8 * a * (z < .01), out=.3)
    c.add("stagger", L, stagger, False, SOFT)

    # lie: the corpse, with something moving under its own shell -------------------
    L = 3.0

    def lie(t, p):
        prone(p, breath=.8 * wob(t, L, 1), tw=twitch(t, L, 3, 2) * .8)
    c.add("lie", L, lie, True)

    # spawn: the parasite plants its claws and lifts him by the spine ---------------
    L = 2.9

    def spawn(t, p):
        lift = Key((0, 0), (.50, .0), (1.05, 1, "s"), (L, 1))(t)      # chest hauled up off the floor
        kneel = Key((.62, 0), (1.30, 1), (L, 1))(t)                   # hips up, legs drawn in
        rise = Key((1.36, 0), (2.05, 1), (L, 1))(t)                   # stands
        uncurl = Key((1.60, 0), (2.22, 1), (L, 1))(t)                 # spine stacks up
        head_ = Key((2.02, 0), (2.18, 1.25, "in"), (2.34, .9), (2.55, 1), (L, 1))(t)
        sh = Key((2.10, 0), (2.2, 1), (2.5, 0))(t) * math.sin(t * 72)
        tw = twitch(t, .62, 5, 3, .06) * (t < .62)
        hipz = Key((.0, -.83), (.55, -.80), (1.30, -.52), (1.50, -.50), (2.05, -.075), (2.30, -.045), (L, -.055))(t)
        hipy = Key((0, -.34), (.6, -.34), (1.30, -.30), (2.0, -.05), (2.5, 0), (L, 0))(t)
        m = lambda a, b, u: tuple(blend(a, b, u))
        hp = m((-88, 4, 0), (-60, 5, 0), kneel)
        hp = m(hp, BASE["hip"], rise)
        sp = m(m(FLAT["sp"], (24, 4, 2), lift), (-30, 4, 2), kneel)
        sp = m(sp, BASE["sp"], uncurl)
        ch = m(m(V(FLAT["ch"]) + [4 * tw, 0, 0], (26, 5, 2), lift), (-30, 4, 2), kneel)
        ch = m(ch, BASE["ch"], uncurl)
        nk = m(m(FLAT["nk"], (-24, 2, 4), lift), BASE["nk"], head_)
        hd = m(m(V(FLAT["hd"]) + [0, 0, 6 * tw], (-28, 6, 10), lift), BASE["hd"], head_)
        torso(p, x=.02 * (1 - rise), y=hipy, z=hipz, hip=hp, sp=sp, ch=V(ch) + [1.6 * sh, 0, 0], nk=nk, hd=V(hd) + [2 * sh, 3 * sh, 4 * sh],
              jaw=10 - 6 * uncurl + Key((2.0, 0), (2.16, 26, "out"), (2.46, 20), (2.7, 0))(t), base=0)
        para(p, 6 * tw + 10 * lift * (1 - uncurl))
        settle(p, contact=1 - Key((.5, 0), (.62, 1))(t), mask="torso")
        # Legs.
        g = Key((.70, 0), (1.18, 1), (L, 1))(t)
        gl = Key((.95, 0), (1.42, 1), (L, 1))(t)
        for s, u, yaw1, start, poleA, ry in ((1, g, -16, V(.20, -1.16, .065), V(.75, 0, -.55), -.08), (-1, gl, 10, V(-.33, -1.02, .065), V(-.95, .25, -.25), .10)):
            stand = M(U.ANKLE, s) + V(s * .025, ry, 0)
            curl_ = stand + V(s * .05, -.32 * (1 - rise), .05 * (1 - rise))
            pos = blend(start, curl_, u) + V(0, 0, .10 * math.sin(math.pi * u))
            pitch = -34 * (1 - rise)
            K.leg_to(p, s, pos + V(0, 0, .03 * (1 - rise) * u), turn(fallen(s), R(pitch, 0, yaw1), u), blend(poleA, V(s * .25, 1, 0), min(1, u * 1.6)))
            p.set_world("toe_" + ("r" if s > 0 else "l"), turn(fallen(s), R(pitch * .25, 0, yaw1), u))
        # Arms: flat, then trailing, then swinging in to rest.
        q = p.copy()
        left_arm(p, fwd=4 + 28 * (1 - uncurl), out=3, elbow=24 - 12 * (1 - uncurl), wrist=-8, grip=0)
        hook(p, fwd=-3 + 26 * (1 - uncurl), out=5, elbow=10, blade=0)
        p.fk()
        fl = Key((.42, 1), (.95, 0), (L, 0))(t)
        if fl > 0:
            K.arm_to(q, -1, V(-.50, -.08, .045 + .30 * (1 - fl)), V(-1, .2, .0))
            q.set_world("hand_l", q.D["forearm_l"])
            K.hook_to(q, V(.62, .02, .075 + .30 * (1 - fl)), V(.35, .93, -.03 - .3 * (1 - fl)), V(.3, -.4, .9), V(.8, -.3, .4))
            from mathutils import Matrix
            for b in ("upperarm_l", "forearm_l", "hand_l", "upperarm_r", "hook_fore", "hook_blade"):
                A_, B_ = (Matrix(z.rot.get(b, np.eye(3))).to_quaternion() for z in (p, q))
                p.rot[b] = np.array(A_.slerp(B_, float(fl)).to_matrix())
        # Claws: flick up, stab down either side, push.
        push = Key((0, 0), (.24, -1, "out"), (.40, 1, "in"), (1.15, 1), (1.55, 0), (L, 0))(t)
        u_, d_ = max(-push, 0), max(push, 0)
        wave = Key((2.0, 0), (2.18, 1, "out"), (2.45, .8), (2.75, 0))(t)
        claws(p, lift=Key((0, -38), (1.2, -38), (1.6, 0), (L, 0))(t) + 60 * u_ + 14 * d_ + 24 * wave, spread=26 * (1 - uncurl) + 30 * u_ + 18 * wave, curl=6 * (1 - uncurl) - 44 * u_ - 34 * d_ * (1 - .3 * lift) - 24 * wave + 8 * sh)
    c.add("spawn", L, spawn, False, SOFT)

    # death_a: the parasite is hit; he arches, drops to his knees, goes down on his face --
    L = 2.1

    def death_a(t, p):
        arch = Key((0, 0), (.14, 1, "out"), (.42, .85), (.70, 0), (L, 0))(t)
        kn = Key((.22, 0), (.70, 1, "in"), (L, 1))(t)
        fall = Key((.66, 0), (1.18, 1, "in"), (L, 1))(t)
        bump = Key((1.18, 0), (1.26, 1, "out"), (1.40, 0), (L, 0))(t)
        sh = Key((.06, 0), (.15, 1), (.55, 0))(t) * math.sin(t * 80)
        die = Key((1.1, 0), (1.9, 1), (L, 1))(t)
        kick = Key((1.25, 0), (1.3, 1), (1.8, 0))(t) * math.sin(t * 38)
        hp = blend(blend(V(BASE["hip"]) + [10 * arch, 0, 0], (-14, 6, 6), kn), (-88, 4, 0), fall)
        sp = blend(blend(V(BASE["sp"]) + [17 * arch + sh, 0, 0], (-4, 5, 3), kn), FLAT["sp"], fall)
        ch = blend(blend(V(BASE["ch"]) + [26 * arch + 2 * sh, 0, 0], (-16, 5, 3), kn), V(FLAT["ch"]) + [9 * bump, 0, 0], fall)
        nk = blend(blend(V(BASE["nk"]) + [12 * arch, 0, 0], (-14, 0, 0), kn), FLAT["nk"], fall)
        hd = blend(blend(V(BASE["hd"]) + [16 * arch, 8 * sh, 0], (-20, -8, 0), kn), V(FLAT["hd"]) + [14 * bump, 0, 0], fall)
        torso(p, x=.02 * fall, y=Key((0, 0), (.18, .06), (.70, .06), (1.18, -.12), (L, -.12))(t), z=blend(blend(-.055, -.50, kn), -.82, fall) + .03 * arch, hip=hp, sp=sp, ch=ch, nk=nk, hd=hd,
              jaw=4 + 24 * arch + 6 * fall, base=0)
        para(p, 12 * arch + 2 * sh - 6 * die)
        settle(p, contact=Key((1.05, 0), (1.18, 1), (L, 1))(t), mask="torso")
        for s, yaw0, yaw1, end, ry in ((1, -16, -30, V(.18, -.92, .065), -.08), (-1, 10, 42, V(-.27, -.82, .065), .10)):
            stand = M(U.ANKLE, s) + V(s * .025, ry, 0)
            knee_ = V(s * .15, -.40 + .05 * s, .13)
            u = kn
            pos = blend(blend(stand, knee_, u), end, fall)
            pit = -62 * u
            K.leg_to(p, s, pos, turn(R(float(pit), 0, float(blend(yaw0, yaw1, u))), fallen(s), fall), blend(V(s * .2, 1, 0), V(s * .7, .1, -.6), fall))
            p.set_world("toe_" + ("r" if s > 0 else "l"), turn(R(float(pit) * .2, 0, float(blend(yaw0, yaw1, u))), fallen(s), fall))
        left_arm(p, fwd=4 + 18 * arch + 10 * kn, out=3 + 46 * arch, elbow=24 + 30 * arch - 14 * kn, wrist=-8 - 26 * arch, grip=24 * arch)
        hook(p, fwd=-3 - 12 * arch + 12 * kn, out=5 + 48 * arch, elbow=10 + 34 * arch, blade=-24 * arch)
        p.fk()
        if fall > 0:
            q = p.copy()
            K.arm_to(q, -1, V(-.50, .14, .045), V(-1, .2, .0))
            q.set_world("hand_l", q.D["forearm_l"])
            K.hook_to(q, V(.60, .28, .075), V(.30, .95, -.03), V(.3, -.4, .9), V(.8, -.3, .4))
            _slerp(p, q, fall ** 1.5)
        claws(p, lift=40 * arch - 30 * die + 14 * kick, spread=34 * arch + 30 * die, curl=-40 * arch + 34 * die + 20 * kick, skew=8 * kick)
    c.add("death_a", L, death_a, False, SOFT)

    # death_b: blown off his feet on to his back ------------------------------------
    L = 1.9

    def death_b(t, p):
        blow = Key((0, 0), (.10, 1, "out"), (.40, .8), (.7, 0), (L, 0))(t)
        fall = Key((.05, 0), (.58, 1, "in"), (L, 1))(t)
        bnc = Key((.58, 0), (.70, 1, "out"), (.86, 0, "in"), (.93, .25, "out"), (1.02, 0), (L, 0))(t)
        roll = Key((.60, 0), (1.15, 1), (L, 1))(t)
        die = Key((.9, 0), (1.7, 1), (L, 1))(t)
        kick = Key((.95, 0), (1.0, 1), (1.6, 0))(t) * math.sin(t * 36)
        hp = blend(V(BASE["hip"]) + [6 * blow, 0, 0], (78, 34 * roll, 10), fall)
        sp = blend(V(BASE["sp"]) + [-8 * blow, 0, 0], (-10 - 8 * bnc, 8 * roll, 6), fall)
        ch = blend(V(BASE["ch"]) + [-22 * blow, 0, 10 * blow], (-14 - 10 * bnc, 6 * roll, 8), fall)
        nk = blend(V(BASE["nk"]) + [-16 * blow, 0, 0], (4 - 20 * bnc, 4, 8), fall)
        hd = blend(V(BASE["hd"]) + [-26 * blow, 0, 0], (12 - 24 * bnc, 6, 26), fall)
        torso(p, y=Key((0, 0), (.10, -.12, "out"), (.58, -.52, "l"), (.8, -.60, "out"), (L, -.60))(t), z=blend(-.055, -.76, fall) + .10 * math.sin(math.pi * np.clip((t - .04) / .5, 0, 1)) + .05 * bnc,
              hip=hp, sp=sp, ch=ch, nk=nk, hd=hd, jaw=4 + 24 * blow + 14 * fall, base=0)
        para(p, -8 * fall)
        settle(p, contact=Key((.50, 0), (.60, 1), (L, 1))(t) * (1 - .8 * bnc))
        p.loc["hips"] = p.loc["hips"] - [0, 0, .11 * roll]
        for s, yaw1, end, ry, dl_, hop in ((1, -44, V(.24, .20, .085), -.08, .05, .30), (-1, 30, V(-.20, .10, .11), .10, .0, .42)):
            stand = M(U.ANKLE, s) + V(s * .025, ry, 0)
            u = Key((.04 + dl_, 0), (.62 + dl_, 1), (L, 1))(t)
            pos = blend(stand, end + V(0, 0, .04 * abs(kick) * (s < 0)), u) + V(0, .10 * math.sin(math.pi * u), hop * math.sin(math.pi * min(u, 1)))
            K.leg_to(p, s, pos, R(float(blend(0, 38 if s > 0 else 14, u)) + 26 * math.sin(math.pi * u), 0, float(blend(-16 if s > 0 else 10, yaw1, u))), blend(V(s * .2, 1, 0), V(s * .7, .1, 1) if s > 0 else V(-.35, .2, 1), u))
            p.rot["toe_" + ("r" if s > 0 else "l")] = R(-12 * u, 0, 0)
        left_arm(p, fwd=4 + 78 * blow, out=3 + 34 * blow, elbow=24 + 10 * blow, wrist=-8 - 20 * blow, grip=-14 * blow)
        hook(p, fwd=-3 + 70 * blow, out=5 + 40 * blow, elbow=10 + 14 * blow, blade=-20 * blow)
        p.fk()
        if fall > 0:
            q = p.copy()
            K.arm_to(q, -1, V(-.62, -1.05, .05 + .10 * bnc), V(-.3, -.3, .8))
            q.set_world("hand_l", q.D["forearm_l"])
            K.hook_to(q, V(.60, -.86, .09 + .12 * bnc), V(.75, .62, -.05), V(.3, -.2, .9), V(-.5, .6, .5))
            _slerp(p, q, fall ** 1.6)
        claws(p, lift=24 * blow - 26 * die + 16 * kick, spread=30 * blow + 24 * die, curl=-30 * blow + 44 * die + 20 * kick, skew=10 * kick)
    c.add("death_b", L, death_b, False, SOFT)

    OUT.mkdir(parents=True, exist_ok=True)
    c.write(OUT / "host.json", height=1.85, radius=.42, weak_bones=["parasite", "head"], head_bone="head",
            dismember={"head": "mesh `head` (head and whole parasite)", "arm_hook": "mesh `arm_hook`"})
    build.save("host_anim")
    build.export(OUT / "host.glb")


def _slerp(p, q, u):
    from mathutils import Matrix
    for b in ("upperarm_l", "forearm_l", "hand_l", "upperarm_r", "hook_fore", "hook_blade"):
        a, b_ = (Matrix(z.rot.get(b, np.eye(3))).to_quaternion() for z in (p, q))
        p.rot[b] = np.array(a.slerp(b_, float(u)).to_matrix())
    p.fk()
