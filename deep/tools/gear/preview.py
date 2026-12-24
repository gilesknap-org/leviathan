"""Look at exported glbs. CPU Cycles, denoised.

run.sh blender preview.py -- fp <id> [clip ...] [--n 12] [--res 480] [--spp 24]   first-person stills and sheets
run.sh blender preview.py -- orbit <file.glb> <out.jpg> [clip t]                 three-quarter views
run.sh blender preview.py -- body <id> [clip ...]                                character clip sheets
run.sh blender preview.py -- board <out.jpg>                                     all pickups on one sheet
run.sh blender preview.py -- kit <module>[.function] <out.jpg>                   unbaked, for quick modelling
"""
import json
import math
import os
import sys
import time
import numpy as np
import bpy
from mathutils import Matrix, Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.normpath(os.path.join(HERE, '../../game/models/gear'))
ART = os.path.normpath(os.path.join(HERE, '../../docs/art'))


def stage(world=(.20, .24, .30), ws=.9, key=(1., .93, .82), scale=1.):
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.use_denoising = True
    s.cycles.denoiser = 'OPENIMAGEDENOISE'
    s.cycles.max_bounces = 4
    s.cycles.diffuse_bounces = 2
    s.cycles.glossy_bounces = 3
    s.view_settings.view_transform = 'AgX'
    s.view_settings.look = 'AgX - Medium High Contrast'
    s.render.image_settings.file_format = 'PNG'
    s.render.use_persistent_data = True
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    t = w.node_tree
    bg = t.nodes['Background']
    # soft gradient with two bright strips, so metal has something to reflect
    tc = t.nodes.new('ShaderNodeTexCoord')
    sp = t.nodes.new('ShaderNodeSeparateXYZ')
    t.links.new(tc.outputs['Generated'], sp.inputs[0])
    r = t.nodes.new('ShaderNodeValToRGB')
    t.links.new(sp.outputs[2], r.inputs[0])
    m = t.nodes.new('ShaderNodeMapRange')
    m.inputs[1].default_value = -1
    t.links.new(sp.outputs[2], m.inputs[0])
    t.links.new(m.outputs[0], r.inputs[0])
    e = r.color_ramp.elements
    e[0].position, e[0].color = 0, (.012, .012, .014, 1)
    e[1].position, e[1].color = 1, (.10, .12, .15, 1)
    for p, c in ((.46, (.03, .032, .036, 1)), (.55, (*world, 1)), (.63, (.06, .07, .09, 1)), (.80, (.08, .09, .12, 1)),
                 (.86, (.75, .72, .66, 1)), (.92, (.10, .12, .15, 1))):
        x = r.color_ramp.elements.new(p)
        x.color = c
    t.links.new(r.outputs[0], bg.inputs[0])
    bg.inputs[1].default_value = ws
    # the camera itself sees a plain backdrop
    bk = t.nodes.new('ShaderNodeBackground')
    bk.inputs[0].default_value = (.035, .045, .055, 1)
    lp, mx = t.nodes.new('ShaderNodeLightPath'), t.nodes.new('ShaderNodeMixShader')
    t.links.new(lp.outputs[0], mx.inputs[0])
    t.links.new(bg.outputs[0], mx.inputs[1])
    t.links.new(bk.outputs[0], mx.inputs[2])
    t.links.new(mx.outputs[0], t.nodes['World Output'].inputs[0])

    def light(p, tgt, e, size, c):
        l = bpy.data.lights.new('l', 'AREA')
        l.energy, l.size, l.color = e * scale * scale, size * scale, c
        o = bpy.data.objects.new('l', l)
        s.collection.objects.link(o)
        o.location = Vector(p) * scale
        o.rotation_euler = (Vector(tgt) * scale - o.location).to_track_quat('-Z', 'Y').to_euler()
        o.visible_camera = False
    light((-.7, -.1, .9), (.1, .4, -.15), 24, .5, key)
    light((1.1, 1.3, .5), (.1, .4, -.1), 16, .5, (.55, .72, 1.))
    light((-1.2, .9, -.3), (.0, .5, -.1), 5, .6, (1., .55, .3))


def camera(m, fov=75, vertical=True, near=.01):
    c = bpy.data.cameras.new('c')
    c.sensor_fit = 'VERTICAL' if vertical else 'AUTO'
    c.angle = math.radians(fov)
    c.clip_start = near
    o = bpy.data.objects.new('c', c)
    bpy.context.scene.collection.objects.link(o)
    o.matrix_world = m
    bpy.context.scene.camera = o
    return o


def look(p, t):
    d = Vector(t) - Vector(p)
    m = d.to_track_quat('-Z', 'Y').to_matrix().to_4x4()
    m.translation = p
    return m


def pixels(w, h, spp):
    s = bpy.context.scene
    s.render.resolution_x, s.render.resolution_y, s.render.resolution_percentage = w, h, 100
    s.cycles.samples = spp
    p = os.path.join(HERE, '.cache', f'_px{os.getpid()}.png')
    s.render.filepath = p
    bpy.ops.render.render(write_still=True)
    im = bpy.data.images.load(p)
    a = np.empty(w * h * 4, 'f')
    im.pixels.foreach_get(a)
    bpy.data.images.remove(im)
    os.remove(p)
    return a.reshape(h, w, 4)[::-1]


def save(a, path, limit=300, q=88):
    h, w = a.shape[:2]
    im = bpy.data.images.new('o', w, h)
    im.pixels.foreach_set(a[::-1].astype('f').ravel())
    im.filepath_raw = path
    im.file_format = 'JPEG' if path.endswith('.jpg') else 'PNG'
    while True:
        im.save(filepath=path, quality=q)
        if os.path.getsize(path) < limit * 1000 or q < 40 or not path.endswith('.jpg'):
            break
        q -= 6
    bpy.data.images.remove(im)
    print('wrote', path, os.path.getsize(path) // 1000, 'KB', flush=True)


def sheet(tiles, cols, gap=4):
    h, w = tiles[0].shape[:2]
    rows = -(-len(tiles) // cols)
    out = np.ones((rows * (h + gap) - gap, cols * (w + gap) - gap, 4), 'f') * (.02, .02, .02, 1)
    for i, t in enumerate(tiles):
        y, x = (i // cols) * (h + gap), (i % cols) * (w + gap)
        out[y:y + h, x:x + w] = t
    return out


def crosshair(a):
    h, w = a.shape[:2]
    a = a.copy()
    a[h // 2, w // 2 - 4:w // 2 + 5, :3] = (.2, 1, .4)
    a[h // 2 - 4:h // 2 + 5, w // 2, :3] = (.2, 1, .4)
    return a


def load(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=path)
    arm = next((o for o in bpy.context.scene.objects if o.type == 'ARMATURE'), None)
    if arm:
        if arm.animation_data:
            for t in arm.animation_data.nla_tracks:
                t.mute = True
        for o in bpy.data.objects:
            if o.name.startswith('Icosphere'):
                o.hide_render = True
    return arm


def play(arm, clip, frame):
    act = bpy.data.actions.get(clip) or next(a for a in bpy.data.actions if a.name.startswith(clip + '_') or a.name == clip)
    arm.animation_data_create()
    arm.animation_data.action = act
    if act.slots:
        arm.animation_data.action_slot = act.slots[0]
    f = int(math.floor(frame))
    bpy.context.scene.frame_set(f, subframe=frame - f)


def opt(a, k, d):
    return type(d)(a[a.index(k) + 1]) if k in a else d


def fp(a):
    wid = a[0]
    path = os.path.join(MODELS, wid + '.glb')
    clips = []
    for x in a[1:]:
        if x.startswith('--'):
            break
        clips.append(x)
    arm = load(path)
    meta = json.load(open(path[:-4] + '.json'))
    out = opt(a, '--out', ART)
    stage()
    camera(Matrix.Rotation(math.pi / 2, 4, 'X'))
    spp = opt(a, '--spp', 24)
    w = opt(a, '--res', 480)
    n = opt(a, '--n', 0)
    if not clips or 'still' in clips:
        play(arm, 'idle', 0)
        save(crosshair(pixels(1280, 720, spp * 2)), f'{out}/{wid}_view.jpg')
        clips = [c for c in clips if c != 'still'] if clips else list(meta['clips'])
        if clips == list(meta['clips']) and '--stillonly' in a:
            return
    for c in clips:
        if '@' in c:  # clip@seconds: one large frame
            c, t = c.split('@')
            play(arm, c, float(t) * 30)
            save(pixels(1280, 720, spp * 2), f'{out}/{wid}_{c}_{t}.jpg')
            continue
        ln = meta['clips'][c]['length']
        k = n or (12 if ln > .7 else 8)
        tiles = []
        for i in range(k):
            play(arm, c, ln * 30 * i / (k - 1))
            tiles.append(pixels(w, w * 9 // 16, spp))
        save(sheet(tiles, 4), f'{out}/{wid}_{c}.jpg')


def body(a):
    """Clip sheets for a standing character: body <id> [clip ...]"""
    path = os.path.join(MODELS, a[0] + '.glb')
    arm = load(path)
    meta = json.load(open(path[:-4] + '.json'))
    clips = []
    for x in a[1:]:
        if x.startswith('--'):
            break
        clips.append(x)
    stage(scale=2.4)
    for o in bpy.context.scene.objects:
        if o.type == 'LIGHT':
            o.location = (o.location.x, -o.location.y + 2.2, o.location.z + .9)
            o.rotation_euler = (Vector((0, 0, .6)) - o.location).to_track_quat('-Z', 'Y').to_euler()
    bpy.ops.mesh.primitive_plane_add(size=12)
    m = bpy.data.materials.new('floor')
    m.use_nodes = True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (.05, .055, .06, 1)
    bpy.context.object.data.materials.append(m)
    c = Vector((0, 0, .60))
    az, el = map(float, opt(a, '--ang', '58,10').split(','))
    az, el = math.radians(az), math.radians(el)
    camera(look(c + Vector((math.cos(az) * math.cos(el), math.sin(az) * math.cos(el), math.sin(el))) * 3.6, c), 26)
    w, spp, out = opt(a, '--res', 300), opt(a, '--spp', 16), opt(a, '--out', ART)
    for cl in clips or list(meta['clips']):
        ln = meta['clips'][cl]['length']
        n = opt(a, '--n', 12 if ln > .9 else 8)
        tiles = []
        for i in range(n):
            play(arm, cl, ln * 30 * i / (n - 1))
            tiles.append(pixels(w, w, spp))
        save(sheet(tiles, 6 if n > 8 else 4), f'{out}/{a[0]}_{cl}.jpg')


def board(a):
    """Every pickup side by side, each scaled to fill its tile."""
    names = sorted(json.load(open(os.path.join(MODELS, 'pickups.json'))))
    w, tiles = opt(a, '--res', 360), []
    for n in names:
        load(os.path.join(MODELS, f'pickup_{n}.glb'))
        o = next(x for x in bpy.context.scene.objects if x.type == 'MESH')
        P = np.array([o.matrix_world @ v.co for v in o.data.vertices])
        lo, hi = P.min(0), P.max(0)
        c, r = Vector((lo + hi) / 2), float(np.linalg.norm(hi - lo) / 2)
        stage(scale=r / .45)
        for l in bpy.context.scene.objects:
            if l.type == 'LIGHT':
                l.location += c
        d = Vector((-.45, .75, .62)).normalized()
        camera(look(c + d * r * 1.0 / math.tan(math.radians(14)), c), 28)
        tiles.append(pixels(w, w * 3 // 4, opt(a, '--spp', 24)))
    save(sheet(tiles, 5), a[0])


def orbit(a):
    path, out = a[0], a[1]
    arm = load(path)
    if len(a) > 3 and not a[2].startswith('--'):
        play(arm, a[2], float(a[3]) * 30)
    around(a, out)


def kit(a):
    """Unbaked model straight from its builder: kit <module>[.function] out.jpg"""
    import importlib
    import geo
    import mat
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat.FAST = True
    m, _, f = a[0].partition('.')
    k = geo.Kit(getattr(m, 'DETAIL', 1.))
    getattr(importlib.import_module(m), f or 'model')(k)
    print('tris', k.tris(), k.report())
    for o in k.parts:
        o.data.materials.clear()
        o.data.materials.append(mat.get(o['mat']).m)
        if 'aux' not in o.data.uv_layers:
            o.data.uv_layers.new(name='aux')
        geo.finish_normals(o, o.get('sharp', 38))
    around(a, a[1])


def around(a, out):
    dg = bpy.context.evaluated_depsgraph_get()
    pts = []
    for o in bpy.context.scene.objects:
        if o.type == 'MESH' and not o.hide_render and opt(a, '--focus', o.name) == o.name:
            e = o.evaluated_get(dg)
            m = e.to_mesh()
            pts += [o.matrix_world @ v.co for v in list(m.vertices)[::7]]
            e.to_mesh_clear()
    P = np.array(pts)
    lo, hi = P.min(0), P.max(0)
    c, r = Vector((lo + hi) / 2), float(np.linalg.norm(hi - lo) / 2)
    stage(scale=r / .45)
    for o in bpy.context.scene.objects:
        if o.type == 'LIGHT':
            o.location += c
    w = opt(a, '--res', 640)
    ang = [tuple(map(float, x.split(','))) for x in opt(a, '--ang', '-145,25;-35,20;90,12;180,60').split(';')]
    tiles = []
    f = opt(a, '--fov', 30)
    z = opt(a, '--zoom', 1.)
    for az, el in ang:
        d = Vector((math.cos(math.radians(az)) * math.cos(math.radians(el)),
                    math.sin(math.radians(az)) * math.cos(math.radians(el)), math.sin(math.radians(el))))
        cam = camera(look(c + d * r * 1.02 / math.tan(math.radians(f / 2)) / z, c), f)
        tiles.append(pixels(w, w * 3 // 4, opt(a, '--spp', 32)))
    save(sheet(tiles, min(2, len(tiles))), out)


if __name__ == '__main__':
    a = sys.argv[sys.argv.index('--') + 1:]
    t0 = time.time()
    {'fp': fp, 'orbit': orbit, 'kit': kit, 'body': body, 'board': board}[a[0]](a[1:])
    print(f'{time.time() - t0:.0f}s')
