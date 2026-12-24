"""Build a first-person view model: arms + weapon + clips -> game/models/gear/<id>.glb and .json

run.sh blender fp.py -- <module> [model] [anim]      model: build, unwrap and bake; anim: clips and export
"""
import importlib
import json
import math
import os
import sys
import numpy as np
import bpy
import bmesh
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import geo
import bake
import rig
import anim

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '../../game/models/gear'))


def load_arms():
    """Both arms as one mesh in rest pose. The left glove is the right one mirrored on the same texels."""
    p = os.path.join(bake.CACHE, 'arms.blend')
    names = ['hand_low', 'sleeve_low', 'bellows', 'hardware', 'gauge']
    with bpy.data.libraries.load(p) as (a, b):
        b.objects = [n for n in a.objects if n in names]
    src = {o.name: o for o in b.objects}
    mt = bake.final_material('arms')
    parts = []
    for side in 'rl':
        at = Matrix.Translation(rig.SHOULDER[side] + Vector((0, rig.UPPER + rig.FORE, 0)))
        for n in names:
            if n == 'gauge' and side == 'r':
                continue
            o = src[n].copy()
            o.data = src[n].data.copy()
            bpy.context.scene.collection.objects.link(o)
            if n == 'sleeve_low':  # close the shoulder end
                bm = bmesh.new()
                bm.from_mesh(o.data)
                y = min(v.co.y for v in bm.verts)
                ed = [e for e in bm.edges if e.is_boundary and all(v.co.y < y + .02 for v in e.verts)]
                bmesh.ops.holes_fill(bm, edges=ed)
                for v in {v for e in ed for v in e.verts}:     # and well behind the shoulder, for long reaches
                    v.co.y -= .16
                bm.to_mesh(o.data)
                bm.free()
            if side == 'l' and n != 'gauge':
                o.data.transform(Matrix.Diagonal((-1, 1, 1, 1)))
                o.data.flip_normals()
            o.data.transform(at)
            if not o.vertex_groups:
                g = o.vertex_groups.new(name='forearm')
                g.add(range(len(o.data.vertices)), 1., 'REPLACE')
            for g in o.vertex_groups:
                g.name = f'{g.name}_{side}'
            o.data.materials.clear()
            o.data.materials.append(mt)
            parts.append(o)
    for o in src.values():
        bpy.data.objects.remove(o)
    bake.select(*parts)
    bpy.ops.object.join()
    ob = parts[-1]
    ob.name = ob.data.name = 'arms_mesh'
    return ob


def armature(hold, bones):
    ad = bpy.data.armatures.new('rig')
    ob = bpy.data.objects.new('fp_arms', ad)
    bpy.context.scene.collection.objects.link(ob)
    bake.select(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    R = rig.rest()
    if hold is not None:
        R['weapon'] = ('root', hold, .1)
        for k, (p, m) in bones.items():
            R[k] = (p, hold @ m, .03)
    for k, (p, m, ln) in R.items():
        e = ad.edit_bones.new(k)
        e.head, e.tail = (0, 0, 0), (0, ln, 0)
        e.matrix = m
        e.length = ln
        if p:
            e.parent = ad.edit_bones[p]
    bpy.ops.object.mode_set(mode='OBJECT')
    for b in ob.pose.bones:
        b.rotation_mode = 'QUATERNION'
    return ob


def skin(ob, arm):
    ob.parent = arm
    m = ob.modifiers.new('Armature', 'ARMATURE')
    m.object = arm


def empty(name, arm, bone, m):
    e = bpy.data.objects.new(name, None)
    e.empty_display_size = .02
    bpy.context.scene.collection.objects.link(e)
    e.parent, e.parent_type, e.parent_bone = arm, 'BONE', bone
    bpy.context.view_layer.update()
    e.matrix_world = m
    bpy.context.view_layer.update()
    return e


def export(path, quality=88):
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_apply=False,
        export_animations=True, export_animation_mode='ACTIONS', export_force_sampling=True,
        export_optimize_animation_size=True, export_anim_single_armature=True, export_image_format='JPEG',
        export_jpeg_quality=quality, export_image_quality=quality, export_skins=True, export_def_bones=False,
        export_influence_nb=4, export_morph=False, export_extras=False, export_cameras=False, export_lights=False,
        export_rest_position_armature=True)
    print('exported', path, f'{os.path.getsize(path) / 1e6:.2f} MB', flush=True)


def build_model(w):
    """Weapon mesh, UVs and bakes, cached."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    k = geo.Kit(getattr(w, 'DETAIL', 1.))
    w.model(k)
    print('weapon tris', k.tris(), {a: b for a, b in list(k.report().items())[:14]}, flush=True)
    ob = bake.join(k.parts, 'weapon')
    bake.unwrap(ob, getattr(w, 'MARGIN', .0022))
    emit = getattr(w, 'EMIT', 0)
    size = getattr(w, 'SIZE', 2048)
    if '--small' in sys.argv:
        size = 1024
    bake.bake(ob, w.ID, size, split=list(getattr(w, 'SPLIT', w.BONES)), emit=bool(emit), samples=10)
    ob.data.materials.clear()
    for l in [l for l in ob.data.uv_layers if l.name != 'UVMap']:
        ob.data.uv_layers.remove(l)
    for im in list(bpy.data.images):
        bpy.data.images.remove(im)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(bake.CACHE, w.ID + '.blend'))


def build_anim(w):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.fps = 30
    s.frame_start = 0
    hold, bones = getattr(w, 'HOLD', None), getattr(w, 'BONES', {})
    # geometry again, only for the fingers to feel
    k = geo.Kit()
    if hasattr(w, 'model'):
        w.model(k)
    cl = w.clips(k)
    for o in k.parts:
        bpy.data.objects.remove(o)
    arm = armature(hold, bones)
    arms = load_arms()
    skin(arms, arm)
    obs = [arms]
    if hold is not None:
        with bpy.data.libraries.load(os.path.join(bake.CACHE, w.ID + '.blend')) as (a, b):
            b.objects = ['weapon']
        ob = b.objects[0]
        ob.name = ob.data.name = 'weapon_mesh'
        s.collection.objects.link(ob)
        bake.set_final(ob, bake.final_material(w.ID, bool(getattr(w, 'EMIT', 0)), getattr(w, 'EMIT', 0) or 1))
        ob.data.transform(hold)
        skin(ob, arm)
        obs.append(ob)
        for n, (b, m) in w.EMPTIES.items():
            empty(n, arm, b, hold @ m)
    an = anim.Animator(arm, hold, bones, getattr(w, 'FOLLOW', None))
    meta = {'id': w.ID, 'fps': 30, 'clips': {}, 'nodes': {n: b for n, (b, _) in getattr(w, 'EMPTIES', {}).items()}}
    if hasattr(w, 'META'):
        meta.update(w.META)
    first = None
    for c in cl:
        act = an.bake(c)
        first = first or act
        meta['clips'][c.name] = {'length': round(c.length, 4), 'loop': c.loop,
                                 **{a: round(b, 4) for a, b in c.marks.items()}}
        print('clip', c.name, f'{c.length:.2f}s', flush=True)
    arm.animation_data_create()
    arm.animation_data.action = first
    t = 0
    for o in obs:
        o.data.calc_loop_triangles()
        n = len(o.data.loop_triangles)
        t += n
        print('tris', o.name, n)
    meta['tris'] = t
    os.makedirs(OUT, exist_ok=True)
    export(os.path.join(OUT, w.ID + '.glb'))
    with open(os.path.join(OUT, w.ID + '.json'), 'w') as f:
        json.dump(meta, f, indent=1)
        f.write('\n')


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    w = importlib.import_module(a[0])
    steps = [x for x in a[1:] if not x.startswith('--')] or ['model', 'anim']
    if 'model' in steps:
        build_model(w)
    if 'anim' in steps:
        build_anim(w)
