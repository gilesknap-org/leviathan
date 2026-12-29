"""Project the sculpt's tissue weights into the living shader's linear RGB map.

Run after UV packing. Each part keeps the same exploded position as build.assemble.
"""
import importlib
import sys
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
from lib import build, mesh

# Soft tissue / clear film / shell -> bone -> cloth. The ORM still controls metal.
MASK = {
    "cloth": (0, 0, 1), "navy": (0, 0, 1), "leather": (0, .05, .70),
    "rubber": (0, .04, .12), "strip": (0, .07, .21), "hair": (0, 0, .84),
    "chitin": (0, .055, 0), "shellhat": (0, .04, 0), "metal": (0, 0, 0),
    "bone": (0, 0, .5), "tooth": (.04, .27, .50), "glass": (0, 1, 0),
    "flesh": (.90, .68, 0), "gum": (1, .95, 0), "skin": (.84, .11, 0),
    "amber": (.76, 1, 0), "eye": (.64, 1, 0), "eyeball": (.8, 1, 0),
    "hide": (.56, .13, 0),
}


def project(cid, atlas, parts, size, cage):
    build.reset()
    mat = bpy.data.materials.new("Tissue")
    mat.use_nodes = True
    tree = mat.node_tree
    tree.nodes.clear()
    attr = tree.nodes.new("ShaderNodeAttribute")
    attr.attribute_name = "tissue"
    emit = tree.nodes.new("ShaderNodeEmission")
    output = tree.nodes.new("ShaderNodeOutputMaterial")
    tree.links.new(attr.outputs["Vector"], emit.inputs["Color"])
    tree.links.new(emit.outputs[0], output.inputs["Surface"])
    high = []
    for i, part in enumerate(parts):
        obj, = build.read_objects(build.CACHE / f"{cid}_{part.name}.blend")
        obj.matrix_world = Matrix.Translation((5.0 * i, 0, 0))
        me = obj.data
        mask = np.zeros((len(me.vertices), 3), np.float32)
        for key in obj["mats"].split(","):
            mask += mesh.take(me, "w_" + key)[:, None] * np.asarray(MASK[key], np.float32)
        mesh.put(me, "tissue", mask)
        me.materials.append(mat)
        high.append(obj)
    low, = build.read_objects(build.CACHE / f"{atlas}_uv.blend")
    rgb = mesh.bake(low, high, [], size, build.CACHE, atlas, cage, only=["emit"])["emit"]
    assert rgb.max() > .95 and rgb.mean() > .01
    out = bpy.data.images.new(atlas, size, size, alpha=False)
    out.colorspace_settings.name = "Non-Color"
    out.pixels.foreach_set(np.pad(rgb, ((0, 0), (0, 0), (0, 1)), constant_values=1.).ravel())
    out.file_format = "PNG"
    out.filepath_raw = str(HERE.parents[1] / "game/models/creatures" / (atlas + "_living.png"))
    out.save()
    print(atlas, size, "mean linear RGB", rgb.mean(axis=(0, 1)))


if __name__ == "__main__":
    cid = sys.argv[sys.argv.index("--") + 1]
    recipe = importlib.import_module(cid)
    atlases = {}
    for p in recipe.pieces(recipe.K.make()):
        at = getattr(recipe, "ATLAS", {}).get(p.at[0][1], cid)
        atlases.setdefault(at, []).append(p)
    for name, parts in atlases.items():
        project(cid, name, parts, 1024 if cid == "skitter" else 2048, .004 if cid == "skitter" else .006)
