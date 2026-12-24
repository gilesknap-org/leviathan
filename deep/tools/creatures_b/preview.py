"""Render sheets from an exported creature, re-imported into an empty scene.

run.sh blender preview.py <id> turn|clips|shot [key=value...]
  turn                       front, side, back and three-quarter
  clips [only=walk,run] [n=8] [az=60]
  shot clip=roar t=0.5 az=30 el=5 [zoom=1] [at=x,y,z] [res=900]
"""
import os
import sys
import numpy as np
import bpy
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from build import OUT, ART, TMP, save_jpg, load_img, log

args = sys.argv[sys.argv.index('--') + 1:]
cid, mode = args[0], args[1]
opt = dict(a.split('=', 1) for a in args[2:])
sc = bpy.context.scene


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    global sc
    sc = bpy.context.scene
    sc.render.fps = 30
    bpy.ops.import_scene.gltf(filepath=opt.get('glb', os.path.join(OUT, cid + '.glb')))
    for o in list(bpy.data.objects):
        if o.name.startswith('Icosphere'):
            bpy.data.objects.remove(o)
    arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    for m in bpy.data.materials:
        m.use_backface_culling = True
    return arm


def light(kind, loc, energy, color, size, target=(0, 0, 1)):
    d = bpy.data.lights.new('l', kind)
    d.energy, d.color = energy, color
    if kind == 'AREA':
        d.size = size
    o = bpy.data.objects.new('l', d)
    sc.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()


def stage(scale=1.0, bright=1.0):
    s = scale
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (0.012, 0.015, 0.02, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 1.6 * bright
    t = (0, 0, s)
    light('AREA', (3 * s, 4 * s, 4.2 * s), 330 * s * s * bright, (1, 0.93, 0.84), 1.6 * s, t)
    light('AREA', (-4 * s, 2 * s, 2 * s), 130 * s * s * bright, (0.55, 0.7, 1), 2.5 * s, t)
    light('AREA', (-2.5 * s, -4 * s, 3.6 * s), 500 * s * s * bright, (0.6, 0.8, 1), 1.2 * s, t)
    light('AREA', (4 * s, -2.5 * s, 2.0 * s), 260 * s * s * bright, (1, 0.75, 0.55), 1.2 * s, t)
    me = bpy.data.meshes.new('floor')
    r = 40 * s
    me.from_pydata([(-r, -r, 0), (r, -r, 0), (r, r, 0), (-r, r, 0)], [], [(0, 1, 2, 3)])
    f = bpy.data.objects.new('floor', me)
    sc.collection.objects.link(f)
    m = bpy.data.materials.new('floor')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (0.012, 0.012, 0.014, 1)
    b.inputs['Roughness'].default_value = 0.65
    me.materials.append(m)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    sc.collection.objects.link(cam)
    sc.camera = cam
    r = sc.render
    r.engine = 'CYCLES'
    sc.cycles.samples = int(opt.get('spp', 32))
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.use_adaptive_sampling = True
    r.use_persistent_data = True
    r.image_settings.file_format = 'PNG'
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - Medium High Contrast'
    sc.view_settings.exposure = float(opt.get('exp', 0.6))
    return cam


def bounds():
    dg = bpy.context.evaluated_depsgraph_get()
    lo, hi = np.full(3, 1e9), np.full(3, -1e9)
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.name == 'floor':
            continue
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        v = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get('co', v)
        v = v.reshape(-1, 3)
        m = np.array(o.matrix_world)
        v = v @ m[:3, :3].T + m[:3, 3]
        lo, hi = np.minimum(lo, v.min(0)), np.maximum(hi, v.max(0))
        e.to_mesh_clear()
    return lo, hi


def aim(cam, at, az, el, dist, lens=60):
    """az 0 looks at the face (camera in front, +Y), 90 at its right side."""
    a, e = np.radians(az), np.radians(el)
    d = np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])
    cam.data.lens = lens
    cam.location = np.asarray(at) + d * dist
    cam.rotation_euler = (-Vector(d)).to_track_quat('-Z', 'Y').to_euler()


def fit(cam, lo, hi, az, el, aspect=1.0, lens=60, pad=1.08):
    c = (lo + hi) / 2
    pts = np.array([[(lo, hi)[i][0], (lo, hi)[j][1], (lo, hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    a, e = np.radians(az), np.radians(el)
    d = np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])
    right = np.array([-np.cos(a), np.sin(a), 0])
    up = np.cross(d, right) * -1
    up = up if up[2] > 0 else -up
    f = lens / 18.0
    q = pts - c
    need = q @ d + np.maximum(np.abs(q @ right) * f / max(1, aspect) * max(1, 1 / 1),
                              np.abs(q @ up) * f * (1 if aspect <= 1 else 1)) * 1.0
    if aspect > 1:
        need = q @ d + np.maximum(np.abs(q @ right) * f, np.abs(q @ up) * f * aspect)
    else:
        need = q @ d + np.maximum(np.abs(q @ right) * f / aspect, np.abs(q @ up) * f)
    aim(cam, c, az, el, need.max() * pad, lens)


def shoot(w, h):
    sc.render.resolution_x, sc.render.resolution_y = w, h
    p = os.path.join(TMP, 'shot.png')
    sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    return load_img(p)


def play(arm, name):
    act = next(a for a in bpy.data.actions if a.name == name or a.name.startswith(name + '_' + arm.name))
    ad = arm.animation_data or arm.animation_data_create()
    for t in ad.nla_tracks:
        t.mute = True
    ad.action = act
    if act.slots:
        ad.action_slot = act.slots[0]
    return act


def label(cam, text):
    c = bpy.data.curves.new('t', 'FONT')
    c.body = text
    o = bpy.data.objects.new('t', c)
    sc.collection.objects.link(o)
    m = bpy.data.materials.new('t')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Emission Color'].default_value = (1, 0.8, 0.4, 1)
    b.inputs['Emission Strength'].default_value = 2
    c.materials.append(m)
    o.parent = cam
    o.location = (-0.285, 0.265, -1)
    o.scale = (0.045,) * 3
    return o


def save(path, img, limit=290000):
    q = 90
    while True:
        save_jpg(path, img, q)
        if os.path.getsize(path) < limit or q < 45:
            break
        q -= 6
    log('wrote', path, os.path.getsize(path) // 1000, 'KB')


arm = load()
lo, hi = bounds()
size = float((hi - lo).max())
cam = stage(max(0.7, size / 2.6), float(opt.get('bright', {'warden': .55}.get(cid, 1))))
os.makedirs(ART, exist_ok=True)
names = sorted(a.name for a in bpy.data.actions)

if mode == 'turn':
    if opt.get('clip', 'idle') and names:
        play(arm, opt.get('clip', 'idle'))
        sc.frame_set(int(float(opt.get('t', 0)) * 30))
    lo, hi = bounds()
    res = int(opt.get('res', 620))
    row = []
    c, half = (lo + hi) / 2, (hi - lo) / 2
    for az, el in ((0, 3), (90, 3), (180, 6), (38, 12)):
        fit(cam, lo, hi, az, el, 1.0)
        row.append(shoot(res, res))
    a = np.vstack([np.hstack(row[:2]), np.hstack(row[2:])])
    save(opt.get('out', os.path.join(ART, f'{cid}_turnaround.jpg')), a)
elif mode == 'shot':
    if 'clip' in opt:
        play(arm, opt['clip'])
        t = float(opt.get('t', 0)) * 30
        sc.frame_set(int(t), subframe=t % 1)
    lo, hi = bounds()
    res = int(opt.get('res', 900))
    rows = []
    for n in filter(None, opt.get('hide', '').split(',')):
        for o in bpy.data.objects:
            if o.name.startswith(n):
                o.hide_render = True
    for az in opt.get('az', '30').split(','):
        if 'at' in opt:
            aim(cam, [float(x) for x in opt['at'].split(',')], float(az), float(opt.get('el', 8)),
                float(opt.get('dist', 3)), float(opt.get('lens', 60)))
        else:
            fit(cam, lo, hi, float(az), float(opt.get('el', 8)), 1.0, float(opt.get('lens', 60)),
                1.08 / float(opt.get('zoom', 1)))
        rows.append(shoot(res, res))
    save(opt.get('out', os.path.join(TMP, 'shot.jpg')), np.hstack(rows), 900000)
elif mode == 'clips':
    want = [n for n in opt.get('only', '').split(',') if n] or names
    n, res = int(opt.get('n', 8)), int(opt.get('res', 230))
    sc.cycles.samples = int(opt.get('spp', 16))
    rows = []
    for name in want:
        act = play(arm, name)
        f0, f1 = act.frame_range
        fr = np.linspace(f0, f1, n + 1)[:-1] if name in ('idle', 'walk', 'run', 'charge_loop') else np.linspace(f0, f1, n)
        L, H = np.full(3, 1e9), np.full(3, -1e9)
        for f in fr:
            sc.frame_set(int(round(f)))
            a, b = bounds()
            L, H = np.minimum(L, a), np.maximum(H, b)
        fit(cam, L, H, float(opt.get('az', 62)), float(opt.get('el', 6)), 1.0, 60, 0.92)
        zs = []
        row = []
        for i, f in enumerate(fr):
            sc.frame_set(int(round(f)))
            t = label(cam, f'{name}\n{f / 30:.2f}s' if i == 0 else f'\n{f / 30:.2f}s')
            zs.append(float(bounds()[0][2]))
            row.append(shoot(res, res))
            bpy.data.objects.remove(t)
        rows.append(np.hstack(row))
        log(name, 'lowest', ' '.join(f'{z:.2f}' for z in zs), f'{(f1 - f0) / 30:.2f}s')
    per = int(opt.get('per', 5))
    for i in range(0, len(rows), per):
        tag = opt.get('tag') or str(i // per + 1)
        save(os.path.join(opt.get('dir', ART), f'{cid}_clips_{tag}.jpg'), np.vstack(rows[i:i + per]))
