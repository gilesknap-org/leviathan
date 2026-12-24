"""UV, bake and final glTF material."""
import os
import time
import numpy as np
import bpy
import geo
import mat

CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '.cache')
os.makedirs(CACHE, exist_ok=True)


def select(*obs):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[-1]


def cycles(samples=16):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = samples
    s.cycles.use_adaptive_sampling = False
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 0
    s.render.bake.margin = 10
    s.render.bake.margin_type = 'EXTEND'


def join(parts, name):
    """Join parts, tagging vertices with their bone as a rigid vertex group."""
    for o in parts:
        o.data.materials.clear()
        o.data.materials.append(mat.get(o['mat']).m)
        g = o.vertex_groups.new(name=o['bone'])
        g.add(range(len(o.data.vertices)), 1., 'REPLACE')
        geo.finish_normals(o, o.get('sharp', 38))
        if 'aux' not in o.data.uv_layers:
            o.data.uv_layers.new(name='aux')
        for l in [l for l in o.data.uv_layers if l.name != 'aux']:
            o.data.uv_layers.remove(l)
    if len(parts) > 1:
        select(*parts)
        bpy.ops.object.join()
    ob = parts[-1]
    ob.name = ob.data.name = name
    return ob


def unwrap(ob, margin=.0025, angle=66):
    """Smart project into a second layer, packed."""
    me = ob.data
    if 'UVMap' not in me.uv_layers:
        me.uv_layers.new(name='UVMap')
    me.uv_layers.active = me.uv_layers['UVMap']
    me.uv_layers['UVMap'].active_render = True
    select(ob)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=np.radians(angle), island_margin=margin, area_weight=.2,
                             scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=margin, rotate=True, shape_method='CONVEX')
    bpy.ops.object.mode_set(mode='OBJECT')
    co = np.empty(len(me.loops) * 2, 'f')
    me.uv_layers['UVMap'].data.foreach_get('uv', co)
    return ob


def split_by_group(ob, split):
    """Copies of ob, one per bone in `split` and one for the rest, so AO ignores parts that move apart."""
    import bmesh
    names = [g.name for g in ob.vertex_groups]
    dom = np.array([max(v.groups, key=lambda g: g.weight).group for v in ob.data.vertices])
    lab = np.array([split.index(names[d]) + 1 if names[d] in split else 0 for d in dom])
    out = []
    for k in range(len(split) + 1):
        if not (lab == k).any():
            continue
        o = ob.copy()
        o.data = ob.data.copy()
        bpy.context.scene.collection.objects.link(o)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        bm.verts.ensure_lookup_table()
        bmesh.ops.delete(bm, geom=[bm.verts[i] for i in np.nonzero(lab != k)[0]], context='VERTS')
        bm.to_mesh(o.data)
        bm.free()
        out.append(o)
    return out


def bake(ob, name, size=2048, split=(), high=None, extrude=.006, ray=.014, emit=False, samples=16, mats=None, plain=()):
    """Bake ob onto itself, or `high` objects onto ob. Returns {channel: image}.
    `plain` objects are then baked onto themselves into the same images."""
    cycles(samples)
    imgs = {}
    objs = high or split_by_group(ob, list(split))
    used = {}
    for o in list(objs) + list(plain):
        for m in o.data.materials:
            for k, g in mat._cache.items():
                if g.m == m:
                    used[k] = g
    if mats:
        used.update(mats)
    ob.hide_render = not high
    targets = [ob] if high else objs
    tm = None
    if high:  # the low mesh needs an active image node of its own
        tm = bpy.data.materials.new('target')
        tm.use_nodes = True
        ob.data.materials.clear()
        ob.data.materials.append(tm)
    hidden = [o for o in bpy.context.scene.objects if o not in objs and o not in targets and o not in plain
              and not o.hide_render]
    for o in hidden:
        o.hide_render = True
    for ch in ['normal', 'color', 'orm'] + (['emit'] if emit else []):
        t0 = time.time()
        bpy.context.scene.cycles.samples = {'normal': max(6, samples // 2)}.get(ch, samples)
        img = bpy.data.images.new(f'{name}_{ch}', size, size, alpha=False)
        img.colorspace_settings.name = 'sRGB' if ch in ('color', 'emit') else 'Non-Color'
        img.generated_color = (.5, .5, 1, 1) if ch == 'normal' else (0, 0, 0, 1)
        imgs[ch] = img
        nodes = []
        for g in used.values():
            g.mode(ch)
        for tree in ([tm.node_tree] if high else [g.t for g in used.values()]):
            n = tree.nodes.new('ShaderNodeTexImage')
            n.image = img
            tree.nodes.active = n
            nodes.append((tree, n))
        for i, tgt in enumerate(targets):
            select(*(objs + [tgt] if high else [tgt]))
            bpy.ops.object.bake(type='NORMAL' if ch == 'normal' else 'EMIT', use_clear=i == 0, margin=10,
                                use_selected_to_active=bool(high), cage_extrusion=extrude if high else 0,
                                max_ray_distance=ray if high else 0)
        if plain:
            for o in objs:
                o.hide_render = True
            for g in used.values():
                n = g.t.nodes.new('ShaderNodeTexImage')
                n.image = img
                g.t.nodes.active = n
                nodes.append((g.t, n))
            for o in plain:
                select(o)
                bpy.ops.object.bake(type='NORMAL' if ch == 'normal' else 'EMIT', use_clear=False, margin=10,
                                    use_selected_to_active=False)
            for o in objs:
                o.hide_render = False
        for tree, n in nodes:
            tree.nodes.remove(n)
        p = os.path.join(CACHE, f'{name}_{ch}.png')
        img.filepath_raw = p
        img.file_format = 'PNG'
        img.save()
        print('baked', name, ch, f'{time.time() - t0:.1f}s', flush=True)
    for o in hidden:
        o.hide_render = False
    ob.hide_render = False
    if not high:
        for o in objs:
            me = o.data
            bpy.data.objects.remove(o)
            bpy.data.meshes.remove(me)
    return imgs


def final_material(name, emit=False, strength=4., size=2048):
    """glTF-friendly material from the cached bakes."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    p = t.nodes['Principled BSDF']

    def tex(ch, col):
        n = t.nodes.new('ShaderNodeTexImage')
        n.image = bpy.data.images.load(os.path.join(CACHE, f'{name}_{ch}.png'))
        n.image.name = f'{name}_{ch}'
        n.image.colorspace_settings.name = 'sRGB' if col else 'Non-Color'
        return n
    t.links.new(tex('color', 1).outputs[0], p.inputs['Base Color'])
    s = t.nodes.new('ShaderNodeSeparateColor')
    t.links.new(tex('orm', 0).outputs[0], s.inputs[0])
    t.links.new(s.outputs[1], p.inputs['Roughness'])
    t.links.new(s.outputs[2], p.inputs['Metallic'])
    gname = 'glTF Material Output'
    grp = bpy.data.node_groups.get(gname)
    if not grp:
        grp = bpy.data.node_groups.new(gname, 'ShaderNodeTree')
        grp.interface.new_socket('Occlusion', in_out='INPUT', socket_type='NodeSocketFloat')
    gn = t.nodes.new('ShaderNodeGroup')
    gn.node_tree = grp
    t.links.new(s.outputs[0], gn.inputs[0])
    nm = t.nodes.new('ShaderNodeNormalMap')
    nm.uv_map = 'UVMap'
    t.links.new(tex('normal', 0).outputs[0], nm.inputs['Color'])
    t.links.new(nm.outputs[0], p.inputs['Normal'])
    if emit:
        t.links.new(tex('emit', 1).outputs[0], p.inputs['Emission Color'])
        p.inputs['Emission Strength'].default_value = strength
    m.use_backface_culling = True
    return m


def set_final(ob, m):
    """Swap procedural slots for the baked material and drop the helper uv layer."""
    me = ob.data
    me.materials.clear()
    me.materials.append(m)
    me.polygons.foreach_set('material_index', np.zeros(len(me.polygons), 'i'))
    for l in [l for l in me.uv_layers if l.name != 'UVMap']:
        me.uv_layers.remove(l)
    for a in [a.name for a in me.color_attributes]:
        me.color_attributes.remove(me.color_attributes[a])
