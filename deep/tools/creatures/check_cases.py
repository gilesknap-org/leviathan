"""Apply the frozen animation samples to wardrobe donors for the fit check.

Run after skitter_cases.py with the same cache. Only the test copy has clips.
"""
import sys
import bpy
import numpy as np
from mathutils import Vector
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from lib import build
from reskin import replace
from fit import check
from skitter_cases import PANELS, Skin


def gap():
    """Measure the opposed central edges in the chest frame of the posed export."""
    shape = Skin("bellows")
    shape.bellows()
    v = np.array(shape.vertices)
    weights = shape.weights(v)
    arm, = [ob for ob in bpy.data.objects if ob.type == "ARMATURE"]
    body = arm.pose.bones["body"]
    ad = arm.animation_data
    for clip, t in [("idle",0.),("leap",.24),("leap",.40),("leap",.45),("leap",.50),("leap",.72)]:
        ad.action = bpy.data.actions[clip]
        ad.action_slot = ad.action.slots[0]
        frame = t*bpy.context.scene.render.fps
        bpy.context.scene.frame_set(int(frame), subframe=frame%1)
        chest = body.bone.matrix_local @ body.matrix.inverted()
        def posed(i):
            point = Vector((0.,0.,0.))
            for name,values in weights.items():
                if values[i] > .01:
                    b = arm.pose.bones[name]
                    local = chest @ b.matrix @ b.bone.matrix_local.inverted()
                    point += (local @ Vector(v[i])) * float(values[i])
            return point
        def centre(i):
            a,b = posed(i),posed(i+1)
            return a.lerp(b, -a.x/(b.x-a.x))
        top = centre(shape.upper_edge)
        bottom = centre(shape.start_lip + 2)
        print("Leading gap",clip,t,round(1000*(top.z-bottom.z),2),"mm",flush=True)


def main(original, *names):
    images = ["case_shared_"+channel for channel in ("albedo", "normal", "orm")]
    for name in names or PANELS:
        print("Testing", name, flush=True)
        source = build.CACHE / f"shell_{name}.glb"
        subject = build.CACHE / f"posed_{name}.glb"
        subject.write_bytes(replace(source, Path(original), images))
        try:
            check(Path(original), subject)
            if name == "bellows":
                gap()
        finally:
            subject.unlink()


if __name__ == "__main__":
    main(*sys.argv[sys.argv.index("--")+1:])
