"""Tide line materials. All variation lives in the standard glTF channels."""
import math
import time
import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from lib import build, mesh, look
from lib.nodes import Graph

cache = build.CACHE


def xyz(g, p):
    from lib.nodes import S
    node = g.t.nodes.new("ShaderNodeSeparateXYZ")
    g.put(node.inputs[0],p)
    return [S(g,s) for s in node.outputs]


def shell(g,p,f,a):
    """Prussian blue worn through to reddish horn. Leave some quiet faces beside the chalk."""
    edge = a["cav"].step(.565,.86)
    x,y,z = xyz(g,p)
    age = g.noise(p,.12,3,seed=4)
    salt = g.noise(p,.022,4,.65,seed=6)
    fret = g.noise(f,.006,3,seed=5)
    sheen = (age+.27*salt).step(.47,.77)
    c = g.mix(sheen,(.014,.020,.026),(.052,.095,.105))
    c = g.mix((age+.36*salt).step(.76,.94),c,(.16,.062,.033))
    c = g.mix(edge*(.38+.58*salt),c,(.46,.307,.155))
    c = g.mix((fret+edge*.28).step(.74,.94)*.55,c,(.42,.375,.24))
    pin = g.cells(p,.0045).step(.25,.065)
    h = salt*.00069 + fret*.00048 - pin*.00034
    return c, .43+.21*age-.21*edge+.09*pin, .015, None, h


def packing(g,p,f,a):
    edge=a["cav"].step(.53,.79)
    flake=g.noise(p,.021,4,.64,seed=11)
    age=g.noise(p,.109,4,.61,seed=9)
    fret=g.noise(f,.004,2,seed=6)
    c=g.mix((age+flake*.34).step(.40,.93),(.009,.008,.012),(.063,.018,.018))
    c=g.mix(edge*(.38+.72*flake),c,(.36,.219,.112))
    c=g.mix((age+flake*.41).step(.84,.94)*.31,c,(.145,.092,.081))
    return c,.54+.12*age-.25*edge+.08*flake,0,None,.00044*fret+.00048*flake


def calcite(g,p,f,a):
    lamina = g.noise(f,.004,3)
    wear = g.noise(p,.017,3)
    c = g.mix(wear,(.185,.102,.061),(.67,.57,.37))
    c = g.mix(a["cav"].step(.55,.69),c,(.77,.73,.59))
    return g.tint(c,.70+.4*lamina),.54+.20*wear,0,None,.00045*lamina


def canvas(g,p,f,a):
    x,y,z = xyz(g,p)
    u = x+.7*y
    slub = g.noise(p,.024,4,seed=11)
    twill = ((u*2100+z*2850).sin()*(u*2440-z*1720).sin() + 1)*.5
    fade = g.noise(p,.16,4)
    c = g.mix(fade,(.22,.045,.013),(.51,.147,.042))
    c = g.mix(a["cav"].step(.53,.82)*.58,c,(.62,.284,.111))
    # A coal tide at the shin, and a stitched centre placket.
    tide = (z+.10*slub+.075*fade).step(.53,.34)
    c = g.mix(tide*.82,c,(.036,.038,.035))
    seam = (x.abs()-.015).abs().step(.0019,.0005)*z.step(1.07,1.09)*y.step(.08,.11)
    thread = seam*(z*1240).sin().step(-.35,.20)
    c = g.mix(thread,c,(.56,.38,.15))
    c,m = look._dirt(g,p,a,c,.78)
    h = slub*.00071+twill*.00019+thread*.00046
    return g.tint(c,.87+.20*twill),.84+.09*slub-.23*tide,0,None,h


def rubber(g,p,f,a):
    bloom = g.noise(p,.038,3)
    edge = a["cav"].step(.54,.74)
    c = g.mix(bloom,(.008,.010,.013),(.041,.049,.049))
    c = g.mix(edge*.7,c,(.116,.104,.084))
    return c,.62+.12*bloom-.29*edge,0,None,.00041*g.noise(p,.006,3)


def drowned(g,p,f,a):
    x,y,z = xyz(g,p)
    eye = ((x.abs()-.035).abs()*.55+(z-1.705).abs()).step(.032,.009)*y.step(.046,.073)
    c,r,m,e,h = look._skin(g,p,a,(.315,.347,.281),(.472,.426,.329),(.236,.124,.128),
                            (.068,.044,.054),(.037,.082,.102),.44,.44)
    c = g.mix(eye*.65,c,(.048,.024,.037))
    # Warmth where light has least tissue to cross (lids, ears, finger tips).
    thin = g.attr("thin")
    return g.mix(thin*.19,c,(.44,.167,.121)),r-.19*eye,m,e,h*.51


def wet(g,p,f,a):
    c,r,m,e,h = look.flesh(g,p,f,a)
    c = g.mix(.31,c,(.125,.018,.036))
    return c,.15+.11*g.noise(p,.025,3),m,e,h*.52


def bladder(g,p,f,a):
    c,r,m,e,h = look.amber(g,p,f,a)
    thin = g.attr("thin")
    return c,.19+g.noise(p,.028,3)*.09,m,(e[0],e[1]*(1.22+thin*.28)),h*.55


def measure(geometry, atlas, cage):
    """Cosine-weighted accessibility in assembly space, plus an inward ray for thickness.
    The first copy of each instanced chart owns the bake, just as for projection.
    """
    pieces = list(geometry)
    verts,faces = [],[]
    start = 0
    for at,obj,v,t,u,w,j in pieces:
        verts.append(v)
        faces.append(t+start)
        start += len(v)
    tree = BVHTree.FromPolygons(np.vstack(verts).tolist(),np.vstack(faces).tolist(),all_triangles=True)
    ao,thin = np.zeros((2,len(cage.vertices)),np.float32)
    ids = np.rint(mesh.take(cage,"part")).astype(int)
    i = 0
    count = 40
    phi = np.arange(count)*math.pi*(3-5**.5)
    r = np.sqrt((np.arange(count)+.5)/count)
    rays = [Vector(p) for p in zip(r*np.cos(phi),r*np.sin(phi),np.sqrt(1-r*r))]
    for at,obj,v,t,u,w,j in pieces:
        if at!=atlas or j:
            continue
        normal = mesh.vertex_normals(v,t)
        for k,p,n in zip(np.flatnonzero(ids==i),v,normal):
            P,N = Vector(p),Vector(n)
            if N.length < .001:
                continue
            dist = tree.ray_cast(P-N*.0006,-N,.085)[3]
            thin[k] = math.exp(-(dist if dist is not None else .085)/.024)
            mat = N.to_track_quat("Z","Y").to_matrix()
            occ = 0.
            origin = P+N*.00065
            for ray in rays:
                d = tree.ray_cast(origin,mat@ray,.17)[3]
                if d is not None:
                    occ += (1-d/.17)**2
            ao[k] = 1-occ/count
        i+=1
    return np.stack((ao,thin),1)


def support(cage,at,geo,size):
    """Project the auxiliary fields from the cage into UV space once."""
    path = cache/f"{at}_light_{size}.npy"
    if path.exists() and path.stat().st_mtime > (cache/f"{at}_sculpt.blend").stat().st_mtime:
        return np.load(path)
    data = measure(geo,at,cage.data)
    mesh.put(cage.data,"light",np.column_stack((data,np.ones(len(data)))))
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.samples = 1
    sc.render.bake.use_selected_to_active = False
    sc.render.bake.margin = size//128
    sc.render.bake.margin_type = "EXTEND"
    m = bpy.data.materials.new("Light")
    m.use_nodes = True
    g = Graph(m.node_tree)
    nodes = g.t.nodes
    em = nodes.new("ShaderNodeEmission")
    g.put(em.inputs[0],g.attr("light",True))
    g.t.links.new(em.outputs[0],nodes["Material Output"].inputs[0])
    im = bpy.data.images.new("aux",size,size,float_buffer=True,alpha=False)
    im.colorspace_settings.name = "Non-Color"
    tex = nodes.new("ShaderNodeTexImage")
    tex.image = im
    nodes.active = tex
    cage.data.materials.clear()
    cage.data.materials.append(m)
    bpy.ops.object.select_all(action="DESELECT")
    cage.select_set(True)
    bpy.context.view_layer.objects.active = cage
    bpy.ops.object.bake(type="EMIT")
    buf = np.empty((size,size,4),np.float32)
    im.pixels.foreach_get(buf.ravel())
    bpy.data.images.remove(im)
    masks = buf[:,:,:2].copy()
    np.save(path,masks)
    return masks


def project(at,ps,geo,size,channels):
    look.LOOKS.update(chitin=packing if at=="skitter" else shell,cloth=canvas,calcite=calcite,skin=drowned,
                      rubber=rubber,flesh=wet,amber=bladder)
    lo = bpy.data.objects["cage"]
    aux = support(lo,at,geo,size)
    high,mats = [],[]
    for p in ps:
        obj = bpy.data.objects["source_"+p.name]
        keys = obj["mats"].split(",")
        mat = look.material(p.name,keys)
        obj.data.materials.append(mat)
        high.append(obj)
        mats.append(mat)
    # Cycles otherwise builds a full scene and scans the entire image per source.
    # Keep the exploded offsets and per-piece materials in a single projection mesh.
    if len(high) > 2:
        high = [mesh.join(high, "projection")]
    for ch in channels:
        start = time.monotonic()
        # The large, smoothly curved sac can sit beyond a four-millimetre
        # extrusion where the last plate turns under. Keep jaws separated.
        gap = .009 if at=="skitter" else .004
        px = mesh.bake(lo,high,mats,size,cache,at,gap,only=[ch],samples=1,retry=False)[ch]
        if ch=="orm":
            px[:,:,0] *= .27+.73*aux[:,:,0]
        if ch=="albedo":
            px *= (.75+.25*aux[:,:,0,None])
            px[:,:,0] *= 1+.11*aux[:,:,1]
        if ch=="emit":
            px *= 1+.19*aux[:,:,1,None]
        if ch=="normal":
            px[:,:,:2] = .5+.88*(px[:,:,:2]-.5)
        mesh.save_image(px,cache/f"{at}_{ch}.jpg",ch in ("albedo","emit"),94)
        del px
        print("Finished",at,ch,round(time.monotonic()-start,1),"s",flush=True)
