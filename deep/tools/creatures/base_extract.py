"""Take the realistic male body and skull out of Blender Studio's Human Base Meshes (CC0).

Download https://download.blender.org/demo/asset-bundles/human-base-meshes/human-base-meshes-bundle-v1.4.1.zip,
unpack it, then: run.sh blender base_extract.py <path to human_base_meshes_bundle.blend>
The host and the corpse read the result from the build cache; nothing of it is kept in the repository."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import bpy
from lib.build import CACHE

WANT = {"GEO-body_male_realistic": "body", "Skull - Realistic": "skull"}
bpy.ops.wm.open_mainfile(filepath=sys.argv[-1], load_ui=False, use_scripts=False)
(CACHE / "base").mkdir(exist_ok=True)
for o in list(bpy.data.objects):
    if o.name not in WANT:
        continue
    for m in o.modifiers:
        if m.type == "MULTIRES":
            m.levels, m.show_viewport = min(3 if WANT[o.name] == "body" else 2, m.total_levels), True
    me = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    v, q, fs = np.zeros(len(me.vertices) * 3, np.float32), np.zeros(len(me.loops), np.int32), np.zeros(len(me.polygons), np.int32)
    me.vertices.foreach_get("co", v)
    me.loops.foreach_get("vertex_index", q)
    me.attributes[".sculpt_face_set"].data.foreach_get("value", fs)
    np.savez_compressed(CACHE / "base" / (WANT[o.name] + ".npz"), v=v.reshape(-1, 3) @ np.array(o.matrix_world.to_3x3(), np.float32).T, q=q.reshape(-1, 4), fs=fs)
