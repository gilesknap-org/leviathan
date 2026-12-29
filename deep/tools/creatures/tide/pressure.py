"""Load the delivered GLBs in Blender and stress the costume in the three corpse poses.

Use the resting miner's torso and reach with the intact Host rig. This is a fit
test. It changes neither corpse_miner nor any in-game animation or root.
"""
from pathlib import Path
import os
import sys
import numpy as np
here=Path(__file__).resolve().parent
sys.path[:0]=[str(here),str(here.parent)]
import host_rig as K
import host_anim as HA
from lib.rig import Skin, R, axis_angle
from transfer import read

cache=Path(os.environ["CREATURE_CACHE"])/"shift"
rig=K.make()
Y=np.array([0.,1.,0.])


def pose(which):
    p=rig.pose()
    if which=="sit":
        HA.torso(p,z=-.86,hip=(14,2,0),sp=(-8,4,0),ch=(-7,5,4),nk=(-6,14,8),hd=(-7,20,18),jaw=2,base=0)
        K.leg_to(p,1,(.25,.82,.09),axis_angle(Y,38)@R(14,0,-10),(.4,.1,1))
        K.leg_to(p,-1,(-.20,.52,.095),R(0,0,14),(-.25,.2,1))
        K.arm_to(p,-1,p.point("spine",(-.050,.188,1.185)),(-.9,.1,-.1))
    elif which=="prone":
        HA.torso(p,y=-.2,z=-.83,hip=(-88,4,0),sp=(1,0,5),ch=(1,3,4),nk=(-2,4,34),hd=(4,8,42),jaw=2,base=0)
        K.leg_to(p,1,(.45,-.70,.06),axis_angle(Y,-68)@R(-100),(.9,.3,-.12))
        K.leg_to(p,-1,(-.17,-1.05,.06),axis_angle(Y,60)@R(-108),(-.5,0,-.5))
        K.arm_to(p,-1,(-.36,.77,.04),(-.9,.1,-.25))
    elif which=="supine":
        HA.torso(p,z=-.80,hip=(87,3,0),sp=(1,0,4),ch=(2,2,5),nk=(3,4,-14),hd=(5,6,-26),jaw=2,base=0)
        K.leg_to(p,1,(.22,.86,.09),axis_angle(Y,44)@R(64),(.5,0,1))
        K.leg_to(p,-1,(-.24,.56,.095),R(2,-4,20),(-.45,.1,1))
        K.arm_to(p,-1,(-.69,-.62,.04),(-.2,.9,-.2))
    else:
        raise ValueError(which)
    p.fk()
    return p


def unpack(doc,buf,key):
    a=doc["accessors"][key]
    view=doc["bufferViews"][a["bufferView"]]
    dtype={5121:"u1",5123:"<u2",5126:"<f4"}[a["componentType"]]
    n={"SCALAR":1,"VEC3":3,"VEC4":4}[a["type"]]
    start=view.get("byteOffset",0)+a.get("byteOffset",0)
    return np.frombuffer(buf,dtype,a["count"]*n,start).reshape(-1,n)


poses={name:pose(name) for name in ("sit","prone","supine")}
if "prepare" in sys.argv:
    # Save design-space transforms, in named order. No baked pose enters the game.
    frames=[]
    for q in poses.values():
        frames.append([np.column_stack((q.D[b],q.H[b]-q.D[b]@rig.b[b]["head"])) for b in rig.order])
    np.savez(cache/"pressure.npz",bones=rig.order,frames=frames)
for path in ([] if "prepare" in sys.argv else sorted(cache.glob("miner_*.glb"))):
    doc,buf=read(path)
    index=np.array([rig.order.index(doc["nodes"][j]["name"]) for j in doc["skins"][0]["joints"]])
    skin=Skin.__new__(Skin)
    skin.rig=rig
    peak=dict.fromkeys(poses,0.)
    for m in doc["meshes"]:
        p,=m["primitives"]
        attrs=p["attributes"]
        skin.v=unpack(doc,buf,attrs["POSITION"])[:,[0,2,1]]*[1,-1,1]
        w=unpack(doc,buf,attrs["WEIGHTS_0"])
        assert np.max(abs(w.sum(1)-1))<1e-5
        skin.w=np.zeros((len(w),len(rig.order)))
        np.add.at(skin.w,(np.arange(len(w))[:,None],index[unpack(doc,buf,attrs["JOINTS_0"])]),w)
        if m["name"]=="body":
            # Small edge changes alone do not detect a whole limb assigned
            # to a rigid but unrelated bone. Require the anatomical chain too.
            soles=skin.v[:,2]<.24
            assert soles.any()
            leg_bones=[i for i,b in enumerate(rig.order) if b.startswith(("thigh_","shin_","foot_","toe_"))]
            assert skin.w[soles][:,leg_bones].sum(1).min()>.98
            arm_bones=[i for i,b in enumerate(rig.order) if b.startswith(("upperarm_","forearm_","hand_"))]
            assert skin.w[skin.v[:,2]<.78][:,arm_bones].sum(1).max()<.001
        tri=unpack(doc,buf,p["indices"]).reshape(-1,3)
        a=tri.ravel()
        b=np.roll(tri,1,axis=1).ravel()
        old=np.linalg.norm(skin.v[a]-skin.v[b],axis=1)
        for name,q in poses.items():
            v=skin.at(q)
            assert np.isfinite(v).all()
            delta=np.linalg.norm(v[a]-v[b],axis=1)-old
            if np.max(delta)>.080:
                i=delta.argmax()
                print(name,m["name"],"bad",int((delta>.08).sum()),"of",len(a),"coords",skin.v[[a[i],b[i]]].round(3))
                for j in [a[i],b[i]]:
                    print("weights",[(rig.order[n],round(float(w),3)) for n,w in enumerate(skin.w[j]) if w>0])
            peak[name]=max(peak[name],float(np.max(delta)))
    print(path.name,"max edge extension mm", {k:round(x*1000,2) for k,x in peak.items()})
    assert max(peak.values())<.080
