"""Pictures of an exported person or Biscuit, re-imported into an empty scene, lit by lamps.

run.sh blender preview.py <id> turn|clips|shot|face|shapes|art [key=value...]
  turn                        front, right, back and three-quarter
  clips [only=walk,run] [n=8] [az=60] [engine=cycles]    every pose on one sheet
  shot clip=walk t=0.5 az=30,90 el=5 [zoom=1] [at=x,y,z dist=1 lens=60] [res=900]
  face [az=0,35,90]           head close-up
  shapes                      every blend shape on the head
"""
import os
import sys
import numpy as np
import bpy
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa: F401
from build import OUT as _o, ART, TMP, save_jpg, load_img, log
import build

args = sys.argv[sys.argv.index('--') + 1:]
cid, mode = args[0], args[1]
opt = dict(a.split('=', 1) for a in args[2:])
sc = None
FPS = 30


def load():
    global sc
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.fps = FPS
    bpy.ops.import_scene.gltf(filepath=opt.get('glb', os.path.join(build.OUT, cid + '.glb')))
    for o in list(bpy.data.objects):
        if o.name.startswith('Icosphere'):
            bpy.data.objects.remove(o)
    for m in bpy.data.materials:
        m.use_backface_culling = m.name.endswith('_2')
    arm = next((o for o in bpy.data.objects if o.type == 'ARMATURE'), None)
    if arm and arm.animation_data:
        for t in arm.animation_data.nla_tracks:
            t.mute = True
    for o in bpy.data.objects:
        k = o.type == 'MESH' and o.data.shape_keys
        if k and k.animation_data:
            for t in k.animation_data.nla_tracks:
                t.mute = True
    return arm


def light(loc, energy, color, size, target):
    d = bpy.data.lights.new('l', 'AREA')
    d.energy, d.color, d.size = energy, color, size
    o = bpy.data.objects.new('l', d)
    sc.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = (Vector(target) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()


def lamplit(at):
    """One warm lamp to the left, a breath of cold from behind, dark beyond: the Kettle, or her camp."""
    for o in [o for o in bpy.data.objects if o.type == 'LIGHT']:
        bpy.data.objects.remove(o)
    bg = sc.world.node_tree.nodes['Background'].inputs
    bg[0].default_value, bg[1].default_value = (.032, .026, .024, 1), 1.0
    at = np.asarray(at, float)
    light(at + [.95, 1.05, .55], 21, (1, .66, .36), .16, at)
    light(at + [-1.5, 1.3, .1], 5.5, (1, .70, .48), 1.2, at)
    light(at + [-.9, -1.3, .9], 16, (.55, .72, 1), .5, at)
    light(at + [1.2, -1.1, .5], 9, (1, .72, .45), .5, at)
    me = bpy.data.meshes.new('wall')
    me.from_pydata([(-1.7, -1.6, -1), (4, -1.6, -1), (4, -1.6, 4), (-1.7, -1.6, 4), (-1.7, 4, -1), (-1.7, 4, 4)], [], [(0, 1, 2, 3), (4, 0, 3, 5)])
    w = bpy.data.objects.new('wall', me)
    sc.collection.objects.link(w)
    m = bpy.data.materials.new('wall')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value, b.inputs['Roughness'].default_value = (.10, .062, .040, 1), .8
    me.materials.append(m)
    light(at + [-1.2, .1, .2], 4, (1, .62, .32), .3, at + [-1.7, .3, .1])
    light(at + [.3, -1.1, .3], 5, (1, .62, .32), .3, at + [.2, -1.6, .1])


def stage(s, bright=1.0, high=0.0):
    """A warm lamp high on one side, dim blue fill, a rim from behind."""
    w = bpy.data.worlds.new('w')
    sc.world = w
    w.use_nodes = True
    w.node_tree.nodes['Background'].inputs[0].default_value = (.050, .046, .048, 1)
    w.node_tree.nodes['Background'].inputs[1].default_value = 2.6 * bright
    t = (0, 0, s + high)
    light((2.0 * s, 3.2 * s, 2.9 * s + high), 175 * s * s * bright, (1, .80, .58), .8 * s, t)
    light((-3.4 * s, 2.0 * s, 1.6 * s + high), 60 * s * s * bright, (.62, .75, 1), 2.2 * s, t)
    light((-2.0 * s, -3.4 * s, 3.2 * s + high), 190 * s * s * bright, (1, .86, .70), 1.0 * s, t)
    light((3.4 * s, -2.5 * s, 1.8 * s + high), 90 * s * s * bright, (.6, .78, 1), 1.2 * s, t)
    me = bpy.data.meshes.new('floor')
    r = 30 * s
    me.from_pydata([(-r, -r, 0), (r, -r, 0), (r, r, 0), (-r, r, 0)], [], [(0, 1, 2, 3)])
    f = bpy.data.objects.new('floor', me)
    sc.collection.objects.link(f)
    m = bpy.data.materials.new('floor')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (.045, .038, .034, 1)
    b.inputs['Roughness'].default_value = .7
    me.materials.append(m)
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    sc.collection.objects.link(cam)
    sc.camera = cam
    r = sc.render
    r.engine = 'CYCLES'
    r.threads_mode, r.threads = 'FIXED', int(opt.get('threads', 6))
    sc.cycles.samples = int(opt.get('spp', 40))
    sc.cycles.use_denoising = True
    sc.cycles.max_bounces = 4
    sc.cycles.use_adaptive_sampling = True
    r.use_persistent_data = True
    r.image_settings.file_format = 'PNG'
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - Medium High Contrast'
    sc.view_settings.exposure = float(opt.get('exp', .35))
    return cam


def bounds():
    dg = bpy.context.evaluated_depsgraph_get()
    lo, hi = np.full(3, 1e9), np.full(3, -1e9)
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.name in ('floor', 'wall') or o.hide_render:
            continue
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        v = np.empty(len(me.vertices) * 3, np.float32)
        me.vertices.foreach_get('co', v)
        m = np.array(o.matrix_world)
        v = v.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
        lo, hi = np.minimum(lo, v.min(0)), np.maximum(hi, v.max(0))
        e.to_mesh_clear()
    return lo, hi


def ray(az, el):
    a, e = np.radians(az), np.radians(el)
    return np.array([np.sin(a) * np.cos(e), np.cos(a) * np.cos(e), np.sin(e)])


def aim(cam, at, az, el, dist, lens=60):
    """az 0 looks at the face (camera in front, +Y), 90 at its right side."""
    d = ray(az, el)
    cam.data.lens = lens
    cam.data.clip_start = .01
    cam.location = np.asarray(at) + d * dist
    cam.rotation_euler = (-Vector(d)).to_track_quat('-Z', 'Y').to_euler()
    lamp = bpy.data.objects.get('hand lamp')                 # whoever looks carries a small lamp: it puts the glint in the eyes
    if dist < 2 and 'nolamp' not in opt:
        if lamp is None:
            light((0, 0, 0), 1.0, (1, .86, .68), .11, (0, 0, 1))
            lamp = next(o for o in bpy.data.objects if o.type == 'LIGHT' and abs(o.data.size - .11) < 1e-6)
            lamp.name = 'hand lamp'
        side = np.array([-d[1], d[0], 0])
        at_ = np.asarray(at) + d * dist * .9 - side * .16 * dist + np.array([0, 0, .20 * dist])
        lamp.location = at_
        lamp.data.energy = 2.4 * dist ** 2
        lamp.rotation_euler = (Vector(at) - Vector(at_)).to_track_quat('-Z', 'Y').to_euler()


def fit(cam, lo, hi, az, el, aspect=1.0, lens=60, pad=1.06):
    """aspect is width over height."""
    c = (lo + hi) / 2
    pts = np.array([[(lo, hi)[i][0], (lo, hi)[j][1], (lo, hi)[k][2]] for i in (0, 1) for j in (0, 1) for k in (0, 1)])
    d = ray(az, el)
    right = np.array([-np.cos(np.radians(az)), np.sin(np.radians(az)), 0])
    up = np.cross(right, -d)
    q = pts - c
    f = lens / 18.0
    fx, fy = (f, f * aspect) if aspect > 1 else (f / aspect, f)
    need = q @ d + np.maximum(np.abs(q @ right) * fx, np.abs(q @ up) * fy)
    aim(cam, c, az, el, need.max() * pad, lens)


def shoot(w, h=None):
    sc.render.resolution_x, sc.render.resolution_y = w, h or w
    p = os.path.join(TMP, f'shot_{cid}_{os.getpid()}.png')
    sc.render.filepath = p
    bpy.ops.render.render(write_still=True)
    return load_img(p)


def play(arm, name):
    """Pose the rig and every blend shape from the clip."""
    span = None
    for o in bpy.data.objects:
        ad_of = [o] + ([o.data.shape_keys] if o.type == 'MESH' and o.data.shape_keys else [])
        for x in ad_of:
            if x.animation_data is None:
                continue
            for t in x.animation_data.nla_tracks:
                if t.name == name or t.name.startswith(name + '_') and t.name[len(name) + 1:] in (arm.name, o.name):
                    s = t.strips[0]
                    x.animation_data.action = s.action
                    if s.action.slots:
                        x.animation_data.action_slot = s.action_slot or s.action.slots[0]
                    if o is arm:
                        span = s.action.frame_range
    assert span is not None, name
    return span


def label(cam, text):
    c = bpy.data.curves.new('t', 'FONT')
    c.body = text
    o = bpy.data.objects.new('t', c)
    sc.collection.objects.link(o)
    m = bpy.data.materials.new('t')
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Emission Color'].default_value = (1, .8, .4, 1)
    b.inputs['Emission Strength'].default_value = 2
    c.materials.append(m)
    o.parent = cam
    k = .1
    f = 18.0 / cam.data.lens * k
    o.location = (-f * .97, f * .88, -k)
    o.scale = (f * .13,) * 3
    return o


def save(path, img, limit=290000):
    q = 90
    while True:
        save_jpg(path, img, q)
        if os.path.getsize(path) < limit or q < 45:
            break
        q -= 5
    log('wrote', path, os.path.getsize(path) // 1000, 'KB')


def names(arm):
    return sorted({t.name for t in arm.animation_data.nla_tracks}) if arm and arm.animation_data else []


def head_at(arm):
    b = arm.pose.bones['head']
    m = arm.matrix_world @ b.matrix
    return np.array(m.translation), np.array((arm.matrix_world @ b.tail))


def sheet(arm, want, n, res):
    """Every pose of every clip frozen into one scene and drawn in a single render."""
    from mathutils import Matrix
    az, el = float(opt.get('az', 50)), float(opt.get('el', 8))
    d = ray(az, el)
    right = np.array([-np.cos(np.radians(az)), np.sin(np.radians(az)), 0])
    up = np.cross(right, -d)
    src = [o for o in bpy.data.objects if o.type == 'MESH' and o.name not in ('floor', 'wall') and not o.hide_render]
    poses, lo, hi = [], np.full(2, 1e9), np.full(2, -1e9)
    for name in want:
        f0, f1 = play(arm, name)
        low, first = [], None
        for f in np.linspace(f0, f1, n):
            sc.frame_set(int(round(f)))
            dg = bpy.context.evaluated_depsgraph_get()
            cell, zmin = [], 9
            for o in src:
                e = o.evaluated_get(dg)
                me = bpy.data.meshes.new_from_object(e, preserve_all_data_layers=True, depsgraph=dg)
                m = np.array(o.matrix_world)
                v = np.empty(len(me.vertices) * 3, np.float32)
                me.vertices.foreach_get('co', v)
                v = v.reshape(-1, 3) @ m[:3, :3].T + m[:3, 3]
                q = np.stack([v @ right, v @ up], 1)
                lo, hi = np.minimum(lo, q.min(0)), np.maximum(hi, q.max(0))
                zmin = min(zmin, v[:, 2].min())
                cell.append((me, o.matrix_world.copy()))
            low.append(zmin)
            poses.append((name, f / FPS, cell))
        log(name, 'lowest', ' '.join(f'{z:.3f}' for z in low), f'{(f1 - f0) / FPS:.2f}s')
    for o in src + [arm, bpy.data.objects['floor']]:
        o.hide_render = True
    for o in [o for o in bpy.data.objects if o.type == 'LIGHT']:
        bpy.data.objects.remove(o)
    for a, e, power, color in ((az - 45, 42, 3.4, (1, .82, .62)), (az + 60, 25, .8, (.65, .78, 1)), (az + 165, 35, 3.0, (1, .90, .78))):
        l = bpy.data.lights.new('sun', 'SUN')
        l.energy, l.color, l.angle = power, color, .15
        o = bpy.data.objects.new('sun', l)
        sc.collection.objects.link(o)
        o.rotation_euler = (-Vector(ray(a, e))).to_track_quat('-Z', 'Y').to_euler()
    w, h = (hi - lo) * 1.04
    mid = (lo + hi) / 2
    aspect = w / h
    cols, rows = n, len(want)
    floor = bpy.data.objects['floor'].data.materials[0]
    ink = bpy.data.materials.new('ink')
    ink.use_nodes = True
    ink.node_tree.nodes['Principled BSDF'].inputs['Emission Color'].default_value = (1, .8, .4, 1)
    ink.node_tree.nodes['Principled BSDF'].inputs['Emission Strength'].default_value = 1.5
    face = np.eye(4)
    face[:3, 0], face[:3, 1], face[:3, 2] = right, up, d
    for i, (name, t, cell) in enumerate(poses):
        c, r = i % n, i // n
        off = right * ((c - (cols - 1) / 2) * w - mid[0]) + up * (((rows - 1) / 2 - r) * h - mid[1]) - d * r * h * 14
        for me, m in cell:
            o = bpy.data.objects.new('p', me)
            sc.collection.objects.link(o)
            o.matrix_world = Matrix.Translation(off) @ m
        if c == 0:
            g = bpy.data.meshes.new('strip')
            a, b = right * w * cols, np.array([d[0], d[1], 0]) * h * .9
            o0 = off - right * w * .5
            g.from_pydata([tuple(o0 - b * .7), tuple(o0 + a - b * .7), tuple(o0 + a + b * .5), tuple(o0 + b * .5)], [], [(0, 1, 2, 3)])
            g.materials.append(floor)
            o = bpy.data.objects.new('strip', g)
            sc.collection.objects.link(o)
        tx = bpy.data.curves.new('t', 'FONT')
        tx.body = f'{name}\n{t:.2f}' if c == 0 else f'\n{t:.2f}'
        tx.materials.append(ink)
        o = bpy.data.objects.new('t', tx)
        sc.collection.objects.link(o)
        k = h * .055
        q = face.copy()
        q[:3, :3] *= k
        q[:3, 3] = off + right * (mid[0] - w * .49) + up * (mid[1] + h * .44) + d * h * 3
        o.matrix_world = Matrix(q.tolist())
    far = h * 14 * rows + 10
    cam.data.type = 'ORTHO'
    W, H = int(res * aspect) * cols, res * rows
    cam.data.ortho_scale = max(w * cols, h * rows)
    cam.data.clip_end = far * 3
    cam.location = d * (h * 6 + 5)
    cam.rotation_euler = (-Vector(d)).to_track_quat('-Z', 'Y').to_euler()
    if opt.get('engine', 'wb') == 'wb':              # quick, and good enough to judge motion
        sc.render.engine = 'BLENDER_WORKBENCH'
        sh = sc.display.shading
        sh.light, sh.color_type, sh.show_shadows, sh.show_cavity = 'STUDIO', 'TEXTURE', False, False
        sh.show_backface_culling = True
        for m in bpy.data.materials:                 # Workbench draws the active image node
            bs = m.node_tree and m.node_tree.nodes.get('Principled BSDF')
            for l in (bs.inputs['Base Color'].links if bs else ()):
                q = [l.from_node]
                while q and q[0].type != 'TEX_IMAGE':
                    q = [k.from_node for i in q[0].inputs for k in i.links] + q[1:]
                if q:
                    m.node_tree.nodes.active = q[0]
        sc.display.light_direction = (.45, .55, .70)
        sc.view_settings.view_transform, sc.view_settings.look, sc.view_settings.exposure = 'Standard', 'None', 0
    sc.cycles.samples = int(opt.get('spp', 16))
    img = shoot(W, H)
    if rows > 7:                                     # two columns of clips
        k = -(-rows // 2) * res
        img = np.hstack([img[:k], np.pad(img[k:], ((0, 2 * k - len(img)), (0, 0), (0, 0)))])
    save(opt.get('out', os.path.join(TMP, f'{cid}_clips{opt.get("tag", "")}.jpg')), img, int(opt.get('limit', 1500000)))


if __name__ == '__main__':
    arm = load()
    clips = names(arm)
    start = opt.get('clip', 'idle')
    if start in clips:
        play(arm, start)
    sc.frame_set(0)
    lo, hi = bounds()
    size = float((hi - lo).max())
    cam = stage(max(.12, size / 2), float(opt.get('bright', 1)), max(0.0, float(lo[2])))      # a bust hangs in the air
    if opt.get('nofloor'):
        bpy.data.objects.remove(bpy.data.objects['floor'])
    os.makedirs(ART, exist_ok=True)
    if mode in ('face', 'art') or 'lamp' in opt:
        a_, b_ = head_at(arm)
        lamplit(a_ * .35 + b_ * .65)
    if mode in ('turn', 'shot', 'face') and start in clips:
        t = float(opt.get('t', 0)) * FPS
        sc.frame_set(int(t), subframe=t % 1)
        lo, hi = bounds()
    for s in [x for x in opt.get('shape', '').split(',') if x]:
        k, v = (s.split(':') + ['1'])[:2]
        for o in bpy.data.objects:
            if o.type == 'MESH' and o.data.shape_keys and k in o.data.shape_keys.key_blocks:
                o.data.shape_keys.animation_data_clear()
                o.data.shape_keys.key_blocks[k].value = float(v)
    if mode == 'turn':
        res = int(opt.get('res', 620))
        tall = float(opt.get('aspect', .56 if (hi - lo)[2] > 1.3 else 1))
        row = []
        for az, el in ((0, 3), (90, 3), (180, 6), (35, 8)):
            fit(cam, lo, hi, az, el, tall)
            row.append(shoot(int(res * tall), res))
        a = np.hstack(row) if tall < 1 else np.vstack([np.hstack(row[:2]), np.hstack(row[2:])])
        save(opt.get('out', os.path.join(TMP, f'{cid}_turn.jpg')), a, 900000)
    elif mode in ('shot', 'face'):
        res = int(opt.get('res', 700))
        rows = []
        for az in opt.get('az', '30' if mode == 'shot' else '0,35,90').split(','):
            if mode == 'face' or 'at' in opt:
                if 'at' in opt:
                    at = [float(x) for x in opt['at'].split(',')]
                else:
                    a, b = head_at(arm)
                    at = a * .35 + b * .65
                aim(cam, at, float(az), float(opt.get('el', 3)), float(opt.get('dist', .95 if mode == 'face' else 3)), float(opt.get('lens', 80 if mode == 'face' else 60)))
            else:
                fit(cam, lo, hi, float(az), float(opt.get('el', 8)), 1.0, float(opt.get('lens', 60)), 1.06 / float(opt.get('zoom', 1)))
            rows.append(shoot(res))
        save(opt.get('out', os.path.join(TMP, f'{cid}_{mode}.jpg')), np.hstack(rows), 900000)
    elif mode == 'art':                              # the picture for docs/art: whole figure beside the face
        res = int(opt.get('res', 760))
        tall = .56 if (hi - lo)[2] > 1.3 else 1
        fit(cam, lo, hi, float(opt.get('az', 32)), 6, tall)
        a = shoot(int(res * tall), res)
        x, y = head_at(arm)
        aim(cam, x * .35 + y * .65, float(opt.get('faceaz', 24)), 3, float(opt.get('dist', .95)), float(opt.get('lens', 80)))
        save(os.path.join(ART, f'{cid}.jpg'), np.hstack([a, shoot(res)]), 290000)
    elif mode == 'shapes':
        ob = next(o for o in bpy.data.objects if o.type == 'MESH' and o.data.shape_keys)
        ks = [k.name for k in ob.data.shape_keys.key_blocks[1:]]
        a, b = head_at(arm)
        aim(cam, a * .35 + b * .65, 20, 2, .95, 80)
        pics = []
        for s in ['rest'] + ks:
            for o in bpy.data.objects:
                if o.type == 'MESH' and o.data.shape_keys:
                    o.data.shape_keys.animation_data_clear()
                    for k in o.data.shape_keys.key_blocks[1:]:
                        k.value = float(k.name == s)
            t = label(cam, s)
            pics.append(shoot(int(opt.get('res', 330))))
            bpy.data.objects.remove(t)
        while len(pics) % 5:
            pics.append(pics[0] * 0)
        save(opt.get('out', os.path.join(TMP, f'{cid}_shapes.jpg')), np.vstack([np.hstack(pics[i:i + 5]) for i in range(0, len(pics), 5)]), 900000)
    elif mode == 'clips':
        want = [n for n in opt.get('only', '').split(',') if n] or clips
        sheet(arm, want, int(opt.get('n', 8)), int(opt.get('res', 200)))
