"""Check both animated surfaces against each other. Run in Blender with old.glb new.glb.
Distances are from every posed vertex to the other triangulated surface,
including the inside of the jaws and folds. This complements the separate
check for identical hitbox data. It does not approximate a projectile test.
"""
import sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy
import numpy as np
from mathutils.bvhtree import BVHTree
from lib import mesh
from reskin import read


def payload(doc, raw, i):
    a = doc["accessors"][i]
    view = doc["bufferViews"][a["bufferView"]]
    start = view.get("byteOffset", 0)
    return raw[start:start + view["byteLength"]]


def tracks(path):
    doc, raw = read(path)
    skin, = doc["skins"]
    for clip in doc["animations"]:
        for s in clip["samplers"]:
            for k in ("input", "output"):
                s[k] = payload(doc, raw, s[k])
    return doc["nodes"], skin["joints"], payload(doc, raw, skin["inverseBindMatrices"]), doc["animations"]


def poses(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path))
    arm, = (ob for ob in bpy.data.objects if ob.type == "ARMATURE")
    ad = arm.animation_data
    for track in ad.nla_tracks:
        track.mute = True
    scene = bpy.context.scene
    objects = sorted((ob for ob in bpy.data.objects if ob.type == "MESH" and ob.name != "Icosphere"), key=lambda ob: ob.name)
    tris = [mesh.triangles(ob.data) for ob in objects]
    for ob in objects:
        for v in ob.data.vertices:
            assert 1 <= len(v.groups) <= 4 and abs(sum(g.weight for g in v.groups)-1.) < .001, (ob.name, v.index, [g.weight for g in v.groups])
    print(path.name, "tris", sum(map(len, tris)), flush=True)
    frames = {}
    for act in bpy.data.actions:
        ad.action = act
        ad.action_slot = act.slots[0]
        start, end = act.frame_range
        for frame in np.linspace(start, end, 8):
            scene.frame_set(int(frame), subframe=frame % 1.)
            dg = bpy.context.evaluated_depsgraph_get()
            pts = []
            for ob in objects:
                deformed = ob.evaluated_get(dg)
                m = np.asarray(deformed.matrix_world, np.float32)
                pts.append(mesh.coords(deformed.data) @ m[:3, :3].T + m[:3, 3])
            frames[act.name, round(frame, 3)] = pts
    labels = []
    for ob in objects:
        names = [g.name for g in ob.vertex_groups]
        dominant = np.asarray([names[max(v.groups, key=lambda g: g.weight).group] for v in ob.data.vertices])
        labels.append(({k: np.flatnonzero(dominant == k) for k in np.unique(dominant)}, mesh.coords(ob.data)))
    return frames, tris, labels


def nearest(a, b, tris):
    tree = BVHTree.FromPolygons(b, tris, all_triangles=True)
    return np.fromiter((tree.find_nearest(p)[3] for p in a), np.float32, len(a))


def exposed(points, faces, ids):
    """Test the exterior from 26 directions. Exclude hidden faces such as
    the underside of an overlapping shell buried inside a separate sac."""
    tree = BVHTree.FromPolygons(points, faces, all_triangles=True)
    directions = np.array(list(np.ndindex(3,3,3)),np.float32)-1
    directions = directions[np.any(directions,axis=1)]
    directions /= np.linalg.norm(directions,axis=1)[:,None]
    for i in ids:
        if any(tree.ray_cast(points[i]+d*.0002,d)[0] is None for d in directions):
            return i
    return None


def check(old, new):
    assert tracks(old) == tracks(new), "rest rig or animation differs"
    print("Identical nodes, inverse binds, channels and samples")
    a, fa, la = poses(old)
    b, fb, lb = poses(new)
    peak = {}
    visible = {}
    assert a.keys() == b.keys() and len(fa) == len(fb)
    worst = 0
    for label in sorted(set(key[0] for key in a)):
        ds = []
        for k in a:
            if k[0] == label:
                for left, right, ta, tb, old_labels, new_labels in zip(a[k], b[k], fa, fb, la, lb):
                    for source, pts, target, triangles, (groups, rest) in (
                            ("old", left, right, tb, old_labels), ("new", right, left, ta, new_labels)):
                        dist = nearest(pts, target, triangles)
                        ds.append(dist)
                        for bone, ids in groups.items():
                            v = ids[dist[ids].argmax()]
                            if bone not in peak or dist[v] > peak[bone][0]:
                                peak[bone] = dist[v], source, k, rest[v]
                            if bone in ("sac","head") and dist[v] > max(.05,visible.get(bone,(0.,))[0]):
                                order = ids[np.argsort(-dist[ids])]
                                source_faces = ta if source == "old" else tb
                                outside = exposed(pts, source_faces, order[dist[order]>.05])
                                if outside is not None and dist[outside]>visible.get(bone,(0.,))[0]:
                                    visible[bone] = dist[outside],source,k,rest[outside]
        q = np.quantile(np.concatenate(ds), [.5,.95,.999,1])
        worst = max(worst, q[-1])
        print(label, "median, p95, p99.9, max (mm)", np.round(q*1000, 2), flush=True)
    for bone,(d,side,pose,point) in sorted(peak.items()):
        print("Worst by dominant bone", bone, round(d*1000,2), "mm", side, pose, "rest", np.round(point,3))
    for bone in ("sac","head"):
        if bone in peak:
            print("Exposed points above 50 mm by dominant bone",bone,visible.get(bone,"none"))
    print("Overall max mm", round(worst*1000, 2))


if __name__ == "__main__":
    check(*map(Path, sys.argv[sys.argv.index("--")+1:]))
