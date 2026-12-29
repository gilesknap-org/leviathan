"""Project material membership from the sculpt into the living shader's RGB mask."""
from pathlib import Path
import sys
import bpy
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from lib import build,mesh
from lib.nodes import Graph

at=sys.argv[-1]
build.load(at+"_sculpt")
size=512 if at=="skitter" else 1024
low=bpy.data.objects["cage"]
hi=mesh.join([obj for obj in bpy.data.objects if obj.name.startswith("source_")],"labels")
hi.data.materials.clear()
mat=bpy.data.materials.new("Tissue")
mat.use_nodes=True
hi.data.materials.append(mat)
g=Graph(mat.node_tree)
def labels(*names):
    return sum(g.attr("w_"+name) for name in names)
blood=g.attr("blood")
soft=(labels("skin","gum","flesh","amber","hide")+.52*blood).clamp()
film=(labels("gum","amber","eye","eyeball","glass")+.86*labels("flesh")+.76*blood).clamp()
solid=(labels("cloth","strip","navy")+.5*labels("calcite","bone","tooth")).clamp()
rgb=g.t.nodes.new("ShaderNodeCombineXYZ")
for k,m in enumerate((soft,film,solid)):
    g.put(rgb.inputs[k],m)
lamp=g.t.nodes.new("ShaderNodeEmission")
lamp.label="living"
g.t.nodes.new("ShaderNodeBsdfPrincipled").label="preview"
g.t.links.new(rgb.outputs[0],lamp.inputs[0])
gap = .009 if at=="skitter" else .004
a=mesh.bake(low,[hi],[mat],size,build.CACHE,at,gap,only=["living"],samples=1,retry=False)["living"]
pixels=(np.clip(a[::-1],0,1)*255+.5).astype(np.uint8)
print("Mask coverage",at,pixels.mean((0,1)),pixels.max((0,1)))
assert min(pixels.max((0,1)))>=120
np.save(build.CACHE/(at+"_living.npy"),pixels)
