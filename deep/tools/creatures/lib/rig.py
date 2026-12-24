"""Skeleton, posing and inverse kinematics in numpy, written out as Blender actions.

Pose rotations are deltas about the model's own axes (X right, Y forward, Z up) relative to the
parent, so "pitch" always means the same thing whatever way a bone points."""
import math
import numpy as np
import bpy
from mathutils import Matrix, Quaternion

FPS = 30


def V(*a):
    return np.array(a if len(a) > 1 else a[0], float)


def unit(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v) + 1e-12)


def R(pitch=0, roll=0, yaw=0):
    """Degrees. +pitch lifts the front (+Y toward +Z), +roll leans right side down, +yaw turns left."""
    a, b, c = np.radians([pitch, roll, yaw])
    ca, sa, cb, sb, cc, sc = np.cos(a), np.sin(a), np.cos(b), np.sin(b), np.cos(c), np.sin(c)
    X = np.array([[1, 0, 0], [0, ca, -sa], [0, sa, ca]])
    Y = np.array([[cb, 0, sb], [0, 1, 0], [-sb, 0, cb]])
    Z = np.array([[cc, -sc, 0], [sc, cc, 0], [0, 0, 1]])
    return Z @ X @ Y


def axis_angle(ax, deg):
    x, y, z = unit(ax)
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    K = np.array([[0, -z, y], [z, 0, -x], [-y, x, 0]])
    return np.eye(3) + s * K + (1 - c) * K @ K


def between(a, b):
    """Shortest rotation taking direction a to b."""
    a, b = unit(a), unit(b)
    v, c = np.cross(a, b), float(a @ b)
    if c < -0.9999:
        return axis_angle(np.cross(a, [1, 0, 0] if abs(a[0]) < .9 else [0, 1, 0]), 180)
    K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + K + K @ K / (1 + c)


def basis(along, dorsal):
    """Bone frame: X dorsal, Y along."""
    y = unit(along)
    x = np.asarray(dorsal, float) - y * (y @ np.asarray(dorsal, float))
    if np.linalg.norm(x) < 1e-6:
        x = np.cross(y, [0, 0, 1]) + [1e-4, 0, 0]
    x = unit(x)
    return np.stack([x, y, np.cross(x, y)], 1)


def two_bone(a, c, l1, l2, pole):
    """Middle joint of a two-bone chain from a to c bending toward the pole direction."""
    d = c - a
    n = np.linalg.norm(d)
    n2 = np.clip(n, abs(l1 - l2) + 1e-4, (l1 + l2) * .9995)
    d = d / (n + 1e-12)
    p = pole - d * (pole @ d)
    p = unit(p)
    x = (l1 * l1 - l2 * l2 + n2 * n2) / (2 * n2)
    return a + d * x + p * math.sqrt(max(l1 * l1 - x * x, 0)), a + d * n2


class Rig:
    def __init__(self, name):
        self.name, self.order, self.b = name, [], {}

    def add(self, name, parent, head, tail, dorsal=(0, 0, 1)):
        head, tail = V(head), V(tail)
        self.b[name] = dict(parent=parent, head=head, tail=tail, R=basis(tail - head, dorsal),
                            len=float(np.linalg.norm(tail - head)))
        self.order.append(name)

    def rest_piece(self, name):
        """4x4 placing a part modelled along +Z with its back to +X onto a bone."""
        b = self.b[name]
        m = np.eye(4)
        m[:3, 0], m[:3, 2] = b["R"][:, 0], b["R"][:, 1]
        m[:3, 1] = np.cross(m[:3, 2], m[:3, 0])
        m[:3, 3] = b["head"]
        return m

    def build(self):
        arm = bpy.data.armatures.new(self.name)
        ob = bpy.data.objects.new(self.name, arm)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.mode_set(mode="EDIT")
        for n in self.order:
            b = self.b[n]
            e = arm.edit_bones.new(n)
            e.head, e.tail = b["head"], b["tail"]
            e.align_roll(b["R"][:, 2])
            e.use_connect = False
            if b["parent"]:
                e.parent = arm.edit_bones[b["parent"]]
        bpy.ops.object.mode_set(mode="OBJECT")
        for n in self.order:
            # Trust Blender's own rest frame from here on.
            self.b[n]["R"] = np.array(arm.bones[n].matrix_local.to_3x3())
            ob.pose.bones[n].rotation_mode = "QUATERNION"
        self.ob = ob
        return ob

    def pose(self):
        return Pose(self)


class Pose:
    """One frame. rot: local deltas; loc: offsets of a bone's head; scale: per-bone (x, y, z) in bone axes."""

    def __init__(self, rig):
        self.rig = rig
        self.rot, self.loc, self.scale = {}, {}, {}
        self.D, self.H = {}, {}

    def fk(self, upto=None):
        r = self.rig
        for n in r.order:
            b = r.b[n]
            L = self.rot.get(n)
            p = b["parent"]
            o = self.loc.get(n, 0)
            if p:
                Dp = self.D[p]
                off = b["head"] - r.b[p]["head"] + o
                s = self.scale.get(p)
                if s is not None:
                    Rp = r.b[p]["R"]
                    off = Rp @ (np.asarray(s) * (Rp.T @ off))
                self.H[n] = self.H[p] + Dp @ off
                self.D[n] = Dp @ L if L is not None else Dp
            else:
                self.H[n] = b["head"] + o
                self.D[n] = L if L is not None else np.eye(3)
        return self

    def tail(self, n):
        b = self.rig.b[n]
        return self.H[n] + self.D[n] @ (b["tail"] - b["head"])

    def point(self, n, rest):
        """Where a rest-space point attached to bone n is now."""
        return self.H[n] + self.D[n] @ (V(rest) - self.rig.b[n]["head"])

    def aim(self, n, along, dorsal):
        """Point a bone in world space. Its parent must already be solved."""
        b = self.rig.b[n]
        D = basis(along, dorsal) @ b["R0"].T
        self.set_world(n, D)

    def set_world(self, n, D):
        b = self.rig.b[n]
        p = b["parent"]
        self.rot[n] = self.D[p].T @ D if p else D
        self.D[n] = D
        if p:
            off = b["head"] - self.rig.b[p]["head"] + self.loc.get(n, 0)
            self.H[n] = self.H[p] + self.D[p] @ off

    def copy(self):
        q = Pose(self.rig)
        q.rot, q.loc, q.scale = dict(self.rot), dict(self.loc), dict(self.scale)
        q.D, q.H = dict(self.D), dict(self.H)
        return q


def freeze(rig):
    """Remember the design-time bone frames used by aim()."""
    for b in rig.b.values():
        b["R0"] = b["R"].copy()


# Keyframes --------------------------------------------------------------------

class Key:
    """Eased keyframes for a number or vector.

    keys: (time, value[, ease]); ease describes how the value is approached:
    's' smooth (default), 'in' accelerates, 'out' decelerates, 'l' linear, 'h' holds then jumps,
    'o' overshoots and settles, 'c' flows through (Catmull-Rom tangents)."""

    def __init__(self, *keys):
        self.t = [k[0] for k in keys]
        self.v = [np.asarray(k[1], float) for k in keys]
        self.e = [k[2] if len(k) > 2 else "s" for k in keys]

    def __call__(self, t):
        T, W = self.t, self.v
        if t <= T[0]:
            return W[0]
        if t >= T[-1]:
            return W[-1]
        i = int(np.searchsorted(T, t, side="right"))
        a, b = T[i - 1], T[i]
        u = (t - a) / (b - a)
        e = self.e[i]
        if e == "c":
            m0 = (W[i] - W[max(i - 2, 0)]) / max(T[i] - T[max(i - 2, 0)], 1e-6) * (b - a)
            j = min(i + 1, len(T) - 1)
            m1 = (W[j] - W[i - 1]) / max(T[j] - T[i - 1], 1e-6) * (b - a)
            if i == 1:
                m0 = m0 * 0
            if i == len(T) - 1:
                m1 = m1 * 0
            u2, u3 = u * u, u * u * u
            return (2 * u3 - 3 * u2 + 1) * W[i - 1] + (u3 - 2 * u2 + u) * m0 + (3 * u2 - 2 * u3) * W[i] + (u3 - u2) * m1
        if e == "s":
            u = u * u * (3 - 2 * u)
        elif e == "in":
            u = u ** 2.4
        elif e == "out":
            u = 1 - (1 - u) ** 2.6
        elif e == "h":
            u = 0.0
        elif e == "o":
            u = 1 - math.exp(-5.2 * u) * math.cos(u * 8.5) * (1 - u)
        return W[i - 1] + (W[i] - W[i - 1]) * u


def wob(t, L, k=1, ph=0.0):
    """Loopable sine: k whole cycles in L seconds."""
    return math.sin(2 * math.pi * (k * t / L + ph))


def twitch(t, L, seed, n=3, width=.10):
    """Loopable sparse jerks, -1..1, zero at both ends."""
    rng = np.random.default_rng(seed)
    out = 0
    for i in range(n):
        c = (i + .2 + .6 * rng.random()) / n * (L - 2 * width) + width
        a = (rng.random() * .6 + .4) * rng.choice([-1, 1])
        d = (t - c) / width
        if -.35 < d < 1.6:
            out += a * (math.sin(min(max(d + .35, 0) / .5, 1) * math.pi / 2) * math.exp(-max(d, 0) * 3.2))
    return out


# Secondary motion -------------------------------------------------------------

def spring(poses, chain, loop, freq=2.5, damp=.35, limit=35, gain=1.0, gravity=0.0):
    """Let bones lag behind and swing past their animated direction. chain: parent first."""
    dt = 1 / FPS / 4
    for n in chain:
        n_ = len(poses)
        for p in poses:
            p.fk()
        rig = poses[0].rig
        tgt = np.array([p.tail(n) for p in poses])
        head = np.array([p.H[n] for p in poses])
        x, v = tgt[0].copy(), np.zeros(3)
        w = 2 * math.pi * freq
        res = [None] * n_
        cyc = n_ - 1 if loop else n_
        for rep in range(4 if loop else 1):
            for i in range(cyc):
                a, b = tgt[i], tgt[(i + 1) % cyc if loop else min(i + 1, n_ - 1)]
                res[i] = x.copy()
                for s in range(4):
                    g = a + (b - a) * (s + 1) / 4
                    acc = w * w * (g - x) - 2 * damp * w * v + np.array([0, 0, -gravity])
                    v += acc * dt
                    x += v * dt
        if loop:
            res[-1] = res[0]
        for i, p in enumerate(poses):
            d0, d1 = tgt[i] - head[i], res[i] - head[i]
            ang = math.degrees(math.acos(np.clip(unit(d0) @ unit(d1), -1, 1))) * gain
            if ang < 1e-3:
                continue
            ang = limit * math.tanh(ang / limit)
            q = axis_angle(np.cross(d0, d1), ang)
            p.set_world(n, q @ p.D[n])
    for p in poses:
        p.fk()


def write_action(rig, name, poses):
    ob = rig.ob
    act = bpy.data.actions.new(name)
    ob.animation_data_create()
    ob.animation_data.action = act
    slot = act.slots.new(id_type="OBJECT", name=rig.name)
    ob.animation_data.action_slot = slot
    bag = act.layers.new("L").strips.new(type="KEYFRAME").channelbag(slot, ensure=True)
    n = len(poses)
    fr = np.arange(n, dtype=float)

    def curve(path, idx, vals, group):
        fc = bag.fcurves.new(path, index=idx)
        fc.keyframe_points.add(n)
        co = np.empty(2 * n)
        co[0::2], co[1::2] = fr, vals
        fc.keyframe_points.foreach_set("co", co)
        for k in fc.keyframe_points:
            k.interpolation = "LINEAR"
        fc.update()
    for b in rig.order:
        Rr = rig.b[b]["R"]
        qs, last = [], None
        for p in poses:
            L = p.rot.get(b)
            q = Quaternion() if L is None else Matrix(Rr.T @ L @ Rr).to_quaternion()
            q.normalize()
            if last and last.dot(q) < 0:
                q.negate()
            last = q
            qs.append(tuple(q))
        qs = np.array(qs)
        path = f'pose.bones["{b}"].'
        for i in range(4):
            curve(path + "rotation_quaternion", i, qs[:, i], b)
        if any(b in p.loc for p in poses) or rig.b[b]["parent"] is None:
            ls = np.array([Rr.T @ np.asarray(p.loc.get(b, np.zeros(3)), float) for p in poses])
            for i in range(3):
                curve(path + "location", i, ls[:, i], b)
        if b in rig.scaled:
            ss = np.array([np.asarray(p.scale.get(b, (1, 1, 1)), float) for p in poses])
            for i in range(3):
                curve(path + "scale", i, ss[:, i], b)
    act.use_fake_user = True
    act.frame_start, act.frame_end, act.use_frame_range = 0, n - 1, True
    tr = ob.animation_data.nla_tracks.new()
    tr.name = name
    st = tr.strips.new(name, 0, act)
    st.name = name
    tr.mute = True
    ob.animation_data.action = None
    return act


class Skin:
    """Linear blend skinning in numpy, to measure poses against the floor."""

    def __init__(self, rig, objects):
        vs, ws = [], []
        for o in objects:
            n = len(o.data.vertices)
            co = np.empty(n * 3)
            o.data.vertices.foreach_get("co", co)
            w = np.zeros((n, len(rig.order)))
            names = [g.name for g in o.vertex_groups]
            for v in o.data.vertices:
                for g in v.groups:
                    w[v.index, rig.order.index(names[g.group])] = g.weight
            vs.append(co.reshape(-1, 3))
            ws.append(w / np.maximum(w.sum(1, keepdims=True), 1e-9))
        self.rig, self.v, self.w = rig, np.vstack(vs), np.vstack(ws)

    def subset(self, bones):
        """Mask of vertices mostly carried by the given bones."""
        return self.w[:, [self.rig.order.index(b) for b in bones]].sum(1) > .6

    def at(self, pose, only=None):
        w = self.w if only is None else np.where(only[:, None], self.w, 0)
        out = np.zeros_like(self.v)
        for i, n in enumerate(self.rig.order):
            s = np.nonzero(w[:, i] > 0)[0]
            if not len(s):
                continue
            q = self.v[s] - self.rig.b[n]["head"]
            sc = pose.scale.get(n)
            if sc is not None:
                Rr = self.rig.b[n]["R"]
                q = (q @ Rr * np.asarray(sc)) @ Rr.T
            out[s] += self.w[s, i, None] * (q @ pose.D[n].T + pose.H[n])
        return out if only is None else out[only]

    def low(self, pose, only=None):
        return float(self.at(pose, only)[:, 2].min())
