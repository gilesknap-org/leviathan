"""Numbers for things a contact sheet can miss, over every frame of every clip:
nearest vertex inside the view (near-plane clipping) and the open shoulder end of a sleeve coming into view.

run.sh blender check.py -- fp_rivet [fp_...]
"""
import json
import math
import os
import sys
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import preview

TV = math.tan(math.radians(75 / 2))
TH = TV * 16 / 9
for wid in sys.argv[sys.argv.index('--') + 1:]:
    path = os.path.join(preview.MODELS, wid + '.glb')
    arm = preview.load(path)
    meta = json.load(open(path[:-4] + '.json'))
    obs = [o for o in bpy.data.objects if o.type == 'MESH' and o.name in ('arms_mesh', 'weapon_mesh')]
    end = {}
    for o in obs:
        if o.name == 'arms_mesh':
            names = {g.index: g.name for g in o.vertex_groups}
            n = np.zeros(len(o.data.edges), 'i')
            for p in o.data.polygons:
                for li in p.loop_indices:
                    n[o.data.loops[li].edge_index] += 1
            rim = {v for e in np.nonzero(n == 1)[0] for v in o.data.edges[e].vertices}
            end = [v for v in rim if any(names[g.group].startswith(('upper_arm', 'shoulder')) and g.weight > .5 for g in o.data.vertices[v].groups)]
    worst, bad = {}, {}
    for c, m in meta['clips'].items():
        for f in range(round(m['length'] * 30) + 1):
            preview.play(arm, c, f)
            dg = bpy.context.evaluated_depsgraph_get()
            for o in obs:
                e = o.evaluated_get(dg)
                me = e.to_mesh()
                P = np.empty(len(me.vertices) * 3, 'f')
                me.vertices.foreach_get('co', P)
                P = P.reshape(-1, 3)
                M = np.array(o.matrix_world)
                P = P @ M[:3, :3].T + M[:3, 3]
                see = (P[:, 1] > 0) & (abs(P[:, 0]) < TH * P[:, 1]) & (abs(P[:, 2]) < TV * P[:, 1])
                if see.any():
                    y = float(P[see, 1].min())
                    if y < worst.get(c, (9,))[0]:
                        worst[c] = (round(y, 3), f, o.name)
                if o.name == 'arms_mesh' and see[end].any():
                    bad.setdefault(c, []).append(f)
                e.to_mesh_clear()
    print('CHECK', wid, 'rim verts', len(end), 'nearest', worst, 'open sleeve in view', bad, flush=True)
