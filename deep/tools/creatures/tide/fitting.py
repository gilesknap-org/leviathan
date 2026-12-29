"""Blender pass on the approved, painted host. Preserve the atlas and split boundaries."""
from pathlib import Path
import os
import sys
import bpy
import bmesh
import numpy as np
here = Path(__file__).resolve().parent
sys.path[:0] = [str(here), str(here.parent)]
from transfer import read
import host_rig as rig
import basemesh as base

cache=Path(os.environ["CREATURE_CACHE"])/"shift"
doc,data=read(cache/"blank.glb")
bpy.ops.wm.read_factory_settings(use_empty=True)


def unpack(i):
    a = doc["accessors"][i]
    view = doc["bufferViews"][a["bufferView"]]
    n={"VEC3":3,"VEC2":2,"VEC4":4,"SCALAR":1}[a["type"]]
    dtype={5121:"u1",5123:"<u2",5125:"<u4",5126:"<f4"}[a["componentType"]]
    return np.frombuffer(data,dtype,a["count"]*n,view["byteOffset"]).reshape(-1,3 if n==1 else n)


def reduce_piece(part, v, t, uv, j, w, goal):
    me=bpy.data.meshes.new(part)
    me.from_pydata(v.tolist(),[],t.tolist())
    me.update()
    ob=bpy.data.objects.new(part,me)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.objects.active=ob
    for k in doc["skins"][0]["joints"]:
        ob.vertex_groups.new(name=doc["nodes"][k]["name"])
    lay=me.uv_layers.new(name="map")
    lay.data.foreach_set("uv",uv[t].astype('f').ravel())
    bm=bmesh.new()
    bm.from_mesh(me)
    layer=bm.verts.layers.deform.verify()
    for q in bm.verts:
        for k,b in zip(j[q.index],w[q.index]):
            if b>0:
                q[layer][int(k)]=float(b)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000001)
    if part in ("left","right"):
        # Round all five digits, preserving nail, web and wrist charts.
        bmesh.ops.subdivide_edges(bm,edges=list(bm.edges),cuts=1,use_grid_fill=True,smooth=.78)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
    if part=="skull":
        # Extra support for chin and lips in the open pose.
        edges=[e for e in bm.edges if e.calc_length()>.006 and all(abs(p.co.x)<.063 and p.co.y>.026 and 1.558<p.co.z<1.66 for p in e.verts)]
        bmesh.ops.subdivide_edges(bm,edges=edges,cuts=1,use_grid_fill=True,smooth=.44)
        bmesh.ops.triangulate(bm,faces=list(bm.faces))
    bm.to_mesh(me)
    bm.free()
    me.update()
    if goal:
        protect=ob.vertex_groups.new(name="preserve")
        for p in me.vertices:
            x,y,z=p.co
            if part=="skull":
                factor = 1 if y>.04 and 1.565<z<1.768 else .11
            elif part=="suit":
                factor=.04 if (y<-.022 and z>1.12) or (x>.16 and z>1.29) else .87 if y>.04 else .4
            elif part=="back":
                factor=.08 if y>-.16 and abs(x)<.16 else .70
            else:
                factor=.65
            protect.add([p.index],factor,"REPLACE")
        mod=ob.modifiers.new("Budget","DECIMATE")
        mod.ratio=min(1.,goal/len(me.polygons))
        mod.vertex_group=protect.name
        mod.vertex_group_factor=1.35
        mod.invert_vertex_group=True
        mod.use_collapse_triangulate=True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    me=ob.data
    weights=np.zeros((len(me.vertices),35),'f')
    for i,q in enumerate(me.vertices):
        for g in q.groups:
            if g.group<35:
                weights[i,g.group]=g.weight
    assert weights.sum(1).min()>.5
    pos=np.empty((len(me.vertices),3),'f')
    me.vertices.foreach_get("co",pos.ravel())
    loop=np.empty((len(me.loops),),'i')
    me.loops.foreach_get("vertex_index",loop)
    atlas=np.empty((len(loop),2),'f')
    me.uv_layers[0].data.foreach_get("uv",atlas.ravel())
    key=np.empty((len(loop),3),'i')
    key[:,0]=loop
    key[:,1:]=atlas.view('i')
    _,ix,ti=np.unique(key,axis=0,return_index=True,return_inverse=True)
    vi=loop[ix]
    np.savez(cache/(part+".npz"),v=pos[vi],t=ti.reshape(-1,3),uv=atlas[ix],w=weights[vi])
    print(part,len(t),"to",len(loop)//3,flush=True)


for m in doc["meshes"]:
    p,=m["primitives"]
    a=p["attributes"]
    v,uv,j,w=[unpack(a[key]) for key in ("POSITION","TEXCOORD_0","JOINTS_0","WEIGHTS_0")]
    v=v[:,[0,2,1]].copy()
    v[:,1]*=-1
    t=unpack(p["indices"])
    parts={
        "body":[("suit",18400,15500),("left",3400,5550)],
        "arm_hook":[("swing",4940,3990),("right",2350,3750)],
        "head":[("skull",12800,0),("back",10000,7050),("claws",4480,3560),("leaves",1356,0)]}
    start=0
    for part,count,goal in parts[m["name"]]:
        rows=t[start:start+count]
        index,inv=np.unique(rows,return_inverse=True)
        reduce_piece(part,v[index],inv.reshape(-1,3),uv[index],j[index],w[index],goal)
        start+=count
    assert start==len(t)

for name,curl,frame,up in [("left",.95,rig.hand_frame(-1),0.),("right",1.35,rig.dead_frame(),.175)]:
    _,_,_,_,_,chains,nails=base.hand_mesh(curl)
    joints=np.array(list(chains.values()))+[0,0,up]
    tips=np.array(list(nails.values()))+[0,0,up]
    np.savez(cache/(name+"_basis.npz"),pose=frame,knuckles=joints,nails=tips)
    print(name,tips.round(3),flush=True)
