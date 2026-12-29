"""Sculpt and reduce one atlas at a time, then project, skin, and graft the source clips."""
import os
import sys
import time
from pathlib import Path
import numpy as np
import bpy
from mathutils import Matrix
from mathutils.bvhtree import BVHTree

here = Path(__file__).resolve().parent
sys.path[:0] = [str(here), str(here.parent)]
from lib import build, mesh, look
from lib.noise import smooth as sm
from transfer import transplant

cache = build.CACHE
out = here.parents[2] / "game/models/creatures"
start = time.monotonic()


def log(*a):
    print("%6.1fs" % (time.monotonic()-start), *a, flush=True)


def recipe(kind):
    if kind == "host":
        import host_rig, miner
        rig = host_rig.make()
        ps = miner.pieces(rig)
        return rig, {"host_body": ps[:2], "host_parasite": ps[2:]}
    import skitter_rig, young
    rig = skitter_rig.make()
    return rig, {"skitter": young.pieces(rig)}


def carve(ob, part):
    """Subdivide a quad sculpt once more before cutting the growth striae.
    Apply the sculpt level so the archived bake source needs no external displacement files.
    """
    bpy.context.view_layer.objects.active = ob
    # Multires allocates a sculpt grid on every corner. On dense voxel bases
    # evaluate the same Catmull-Clark level directly to keep peak memory down.
    if len(ob.data.vertices) > 65000:
        mod = ob.modifiers.new("Striae", "SUBSURF")
        mod.use_limit_surface = False
    else:
        mod = ob.modifiers.new("Striae", "MULTIRES")
        bpy.ops.object.multires_subdivide(modifier=mod.name, mode="CATMULL_CLARK")
    mod.levels = 1
    mesh.apply(ob)
    me = ob.data
    v = mesh.coords(me)
    x,y,z = v.T
    n = np.empty_like(v)
    me.vertices.foreach_get("normal", n.ravel())
    w = lambda key: mesh.take(me, "w_"+key) if "w_"+key in me.attributes else 0
    shell = w("chitin")
    if part.name in ("para", "head"):
        arc = z + .42*np.abs(x) + .28*y
        angle = np.arctan2(x, -.1-y)
    elif part.name == "body":
        arc = y + .42*np.abs(x) - .22*z
        angle = np.arctan2(x, z-.255)
    else:
        arc = z - .37*x + .1*y
        angle = np.arctan2(y,x-.018)
    ridges = (.5+.5*np.cos(arc*412 + 1.6*np.sin(8*angle)+.48*np.sin(arc*79)))**4
    flutes = np.cos(15*angle + 7*arc)
    # Narrow troughs inside shallow waves. Keep the cutting edge sharp.
    d = shell * (.00063*flutes - .00076*ridges + .00037*np.sin(arc*144+3*angle))
    d += w("bone") * (.00023*flutes - .00015*ridges)
    d += w("flesh") * .00033*np.sin(25*angle - 38*arc)
    d += w("calcite") * .00032*np.sin((z+.22*x)*1390)
    me.vertices.foreach_set("co", (v + d[:,None]*n).astype(np.float32).ravel())
    me.update()


def sculpt(atlas, ps, step):
    if step == "continue":
        build.load(atlas+"_first")
        lows = [bpy.data.objects["cage_"+ps[0].name]]
    else:
        build.reset()
        lows = []
    for i,p in enumerate(ps):
        if step == "continue" and i == 0:
            continue
        log("sculpt", p.name)
        part = p.make()
        hi = mesh.sculpt(part,p.detail,p.fibre,p.masks,crumbs=.002)
        hi.name = "source_" + p.name
        lo = mesh.lowpoly(hi,p.tris,"cage_"+p.name, presmooth=1, keep=p.keep)
        if p.name not in ("hand_l", "dead_hand") and not (atlas=="host_body" and p.name=="body"):
            carve(hi,p)
        log(p.name,len(hi.data.vertices),"high vertices",len(lo.data.polygons),"low triangles")
        # Explode pieces only during projection. A neighbouring blade must never stamp the face.
        v = mesh.coords(lo.data)
        off = np.array([i*3,0,0],np.float32)
        hi.matrix_world = Matrix.Translation(off.tolist())
        lo.data.vertices.foreach_set("co",(v+off).ravel())
        mesh.put(lo.data,"part",np.full(len(v),i))
        mesh.put(lo.data,"density", np.full(len(v),p.density) if np.isscalar(p.density) else p.density(v))
        lows.append(lo)
        if step == "first":
            build.save(atlas+"_first")
            return
    low = mesh.join(lows,"cage")
    log("unwrap")
    mesh.unwrap(low,ps[0].chart,mesh.take(low.data,"density"),.0015 if atlas!="skitter" else .002)
    chunks = unpack(low,ps)
    # Save rest geometry for assembled AO and export without loading all high meshes together.
    for i,(v,t,u) in enumerate(chunks):
        np.savez(cache/f"{atlas}_{i}.npz",v=v,t=t,u=u)
    build.save(atlas+"_sculpt")
    log("sculpt saved")


def unpack(low,ps):
    me = low.data
    v,t = mesh.coords(me),mesh.triangles(me)
    uv = np.empty((len(t),3,2),np.float32)
    me.uv_layers[0].data.foreach_get("uv",uv.ravel())
    idx = np.rint(mesh.take(me,"part")).astype(int)
    for i,p in enumerate(ps):
        sel = idx==i
        remap = np.cumsum(sel)-1
        f = sel[t].all(1)
        yield v[sel]-np.array([i*3,0,0],np.float32),remap[t[f]],uv[f]


def geometry(atlases):
    for at,ps in atlases.items():
        for i,p in enumerate(ps):
            with np.load(cache/f"{at}_{i}.npz") as d:
                v,t,u = d["v"],d["t"],d["u"]
            for j,(m,obj,weight) in enumerate(p.at):
                q = v @ m[:3,:3].T + m[:3,3]
                flip = np.linalg.det(m[:3,:3])<0
                yield at,obj,q,t[:,::-1] if flip else t,u[:,::-1] if flip else u,weight,j


def finish(kind, rig, atlases):
    build.reset()
    chunks = {}
    mats = {}
    for at,obj,v,t,u,weight,j in geometry(atlases):
        if kind=="host":
            import rider
            rider.shape(obj,v,weight)
            if at=="host_parasite":
                u = u.copy()
                u[:,:,1] = u[:,:,1]*(1-rider.BORDER/4096)+rider.BORDER/4096
        w = {weight:np.ones(len(v))} if isinstance(weight,str) else weight(v)
        chunks.setdefault(obj,[]).append((v,t,u,w,at))
    if kind=="host":
        rider.attach(chunks)
    objects = {}
    for name,cs in chunks.items():
        offsets = np.cumsum([0]+[len(c[0]) for c in cs])
        ob = mesh.new_object(name,np.vstack([c[0] for c in cs]),np.vstack([c[1]+o for c,o in zip(cs,offsets)]))
        lay = ob.data.uv_layers.new(name="UVMap")
        lay.data.foreach_set("uv",np.vstack([c[2] for c in cs]).ravel().astype(np.float32))
        build.skin(ob,cs,offsets)
        assert all(1 <= len(v.groups) <= 4 for v in ob.data.vertices)
        at = cs[0][4]
        if at not in mats:
            imgs = {}
            for ch in channels(at):
                im = bpy.data.images.load(str(cache/f"{at}_{ch}.jpg"))
                im.colorspace_settings.name = "sRGB" if ch in ("albedo","emit") else "Non-Color"
                imgs[ch] = im
            mats[at] = mesh.game_material(at,imgs,2 if "emit" in imgs else 0)
        ob.data.materials.append(mats[at])
        objects[name] = ob
    build.attach(objects,rig.build())
    counts = build.tri_count(objects)
    log(counts,sum(counts.values()))
    assert sum(counts.values()) <= (60000 if kind=="host" else 25000)
    build.export(cache/"skin.glb")
    transplant(out/(kind+".glb"),cache/"skin.glb",out/(kind+".glb"))
    log("wrote",kind)


def channels(at):
    return ["normal","albedo","orm"] + ([] if at=="host_body" else ["emit"])


kind,action,*args = sys.argv[sys.argv.index("--")+1:]
rig,atlases = recipe(kind)
if action=="sculpt":
    sculpt(args[0],atlases[args[0]], args[1] if len(args)>1 else "all")
elif action=="bake":
    import paint
    at = args[0]
    build.load(at+"_sculpt")
    paint.project(at,atlases[at],geometry(atlases),int(args[1]),args[2:] or channels(at))
elif action=="finish":
    finish(kind,rig,atlases)
else:
    raise ValueError(action)
