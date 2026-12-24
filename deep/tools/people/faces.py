"""Clay heads of the whole cast side by side, for judging morphs before any skin is painted.
run.sh blender faces.py <out.jpg> [who=olwen,kit] [az=0,40,90] [shape=mouth_open:1] [body]"""
import os
import sys
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common  # noqa
import mh
from cast import CAST

args = sys.argv[sys.argv.index('--') + 1:]
out, opt = args[0], dict(a.split('=', 1) for a in args[1:] if '=' in a)
who = opt.get('who', ','.join(CAST)).split(',')
sys.argv = ['x', '--', 'none', 'none']
import preview as pv
bpy.ops.wm.read_factory_settings(use_empty=True)
pv.sc = bpy.context.scene
pv.opt = dict(spp=opt.get('spp', '14'), threads='6')
az = [float(a) for a in opt.get('az', '0,40,90').split(',')]
z = mh.data()
body = 'body' in args


def mat(n, c, r=.5):
    m = bpy.data.materials.new(n)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    b.inputs['Base Color'].default_value = (*c, 1)
    b.inputs['Roughness'].default_value = r
    return m


skin, white, dark = mat('s', (.42, .27, .20)), mat('w', (.7, .7, .68), .1), mat('d', (.03, .02, .02), .1)
cam = pv.stage(1)
bpy.data.objects.remove(bpy.data.objects['floor'])
for i, w in enumerate(who):
    v = mh.person(**CAST[w])
    for s in [x for x in opt.get('shape', '').split('+') if x]:
        n, k = s.split(':')
        v = v + mh.delta('expression/units/caucasian/' + n) * float(k)
    J = mh.joints(v)
    if i == 0 or True:
        print(w, 'height %.2f' % (v[:13380, 2].max() - v[:13380, 2].min()), 'head', J['head____head'], flush=True)
    for a, ang in enumerate(az):
        t = np.radians(ang)
        c = (J['eye.L____head'] + J['eye.R____head']) / 2
        c = np.array([0, c[1] - .08, c[2] - .03]) if not body else np.array([0, 0, .9])
        R = np.array([[np.cos(t), np.sin(t), 0], [-np.sin(t), np.cos(t), 0], [0, 0, 1]]).T
        cell = .30 if not body else 1.0
        q = (v - c) @ R.T + np.array([-(i - (len(who) - 1) / 2) * cell, 0, 1 - (a - (len(az) - 1) / 2) * (cell * 1.05 if not body else 2.1)])
        for g, m in ((('body',), skin), (('helper-l-eye', 'helper-r-eye'), white), (('helper-upper-teeth', 'helper-lower-teeth'), white)):
            f = z['f'][mh.group(*g)]
            if g[0] == 'body':            # heads only; bodies are judged as the plain suit
                keep = v[f][:, :, 2].min(1) > J['head____head'][2] - .13
                f = f[keep] if not body else np.concatenate([f[keep | (np.abs(v[f][:, :, 0]).min(1) > abs(J['wrist.L____head'][0]) - .02)], z['f'][mh.group('helper-tights')]])
            u, inv = np.unique(f, return_inverse=True)
            me = bpy.data.meshes.new('m')
            me.from_pydata(q[u].tolist(), [], inv.reshape(-1, 4).tolist())
            me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
            me.materials.append(m)
            o = bpy.data.objects.new('m', me)
            pv.sc.collection.objects.link(o)
            if g[0] == 'body':
                o.modifiers.new('s', 'SUBSURF').render_levels = 1
cam.data.type = 'ORTHO'
W, H = (len(who) * .30, len(az) * .315) if not body else (len(who) * 1.0, len(az) * 2.1)
cam.data.ortho_scale = max(W, H)
cam.location = (0, 6, 1)
cam.rotation_euler = (np.pi / 2, 0, np.pi)
res = float(opt.get('res', 1000 / max(W, H)))
pv.save(out, pv.shoot(int(W * res), int(H * res)), 900000)
